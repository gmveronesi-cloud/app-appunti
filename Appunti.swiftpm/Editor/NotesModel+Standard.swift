// Editor: pagine tutte della stessa larghezza. Ogni pagina tiene la propria altezza (e quindi il proprio formato):
// una pagina orizzontale tra pagine verticali resta orizzontale, solo rimpicciolita fino alla larghezza comune.
// Niente bordi bianchi aggiunti per far diventare le pagine tutte A4.
import SwiftUI
import PDFKit
import PencilKit

extension NotesModel {
    /// Larghezza di partenza per i documenti nuovi (foto): quella di un A4 verticale o orizzontale
    static func larghezzaStandard(orizzontale: Bool) -> CGFloat {
        orizzontale ? 842 : 595
    }

    /// Misura della pagina come si vede (con la rotazione)
    static func misuraVista(_ p: PDFPage) -> CGSize {
        let s = p.bounds(for: .cropBox).size
        return (p.rotation % 180 == 90) ? CGSize(width: s.height, height: s.width) : s
    }

    /// Le pagine con annotazioni di altri programmi (a parte i link) non si toccano: ridisegnarle le perderebbe
    private static func siPuoRifare(_ p: PDFPage) -> Bool {
        for a in p.annotations {
            if let n = a.userName, [nomeDati, nomeTratto, nomeEstensione, ImmagineControllo.nome, TestoControllo.nome].contains(n) { return false }
            if a.type != "Link" { return false }
        }
        return p.pageRef != nil
    }

    /// La larghezza delle pagine di un documento: la più comune (a parità vince quella che compare prima)
    static func larghezzaComune(_ doc: PDFDocument) -> CGFloat? {
        var conteggi: [Int: Int] = [:]
        var esempio: [Int: CGFloat] = [:]
        var ordine: [Int] = []
        for i in 0..<doc.pageCount {
            guard let p = doc.page(at: i) else { continue }
            let w = misuraVista(p).width
            guard w > 0 else { continue }
            let chiave = Int(sicuro: w.rounded())
            if conteggi[chiave] == nil { esempio[chiave] = w; ordine.append(chiave) }
            conteggi[chiave, default: 0] += 1
        }
        var scelta: Int?
        var massimo = 0
        for c in ordine where (conteggi[c] ?? 0) > massimo { massimo = conteggi[c] ?? 0; scelta = c }
        return scelta.flatMap { esempio[$0] }
    }

    /// Ridisegna una pagina alla larghezza indicata (stessa proporzione: contenuto intero, nessuno spazio bianco aggiunto).
    /// Restituisce nil se la pagina è già larga così o non si può rifare.
    static func paginaStandard(da p: PDFPage, larghezza: CGFloat) -> PDFPage? {
        guard larghezza > 0, siPuoRifare(p), let ref = p.pageRef else { return nil }
        let vista = misuraVista(p)
        guard vista.width > 0, vista.height > 0, abs(vista.width - larghezza) >= 1 else { return nil }
        let scala = larghezza / vista.width
        let altezza = vista.height * scala
        let area = CGRect(origin: .zero, size: CGSize(width: larghezza, height: altezza))
        let dati = UIGraphicsPDFRenderer(bounds: area).pdfData { ctx in
            ctx.beginPage()
            let g = ctx.cgContext
            g.setFillColor(UIColor.white.cgColor)
            g.fill(area)
            g.translateBy(x: 0, y: altezza)
            g.scaleBy(x: 1, y: -1)
            // `getDrawingTransform` rimpicciolisce ma NON ingrandisce mai (la pagina restava piccola in mezzo al bianco):
            // la scala si applica a parte e gli si chiede solo di sistemare la pagina nella sua misura vera.
            g.scaleBy(x: scala, y: scala)
            g.concatenate(ref.getDrawingTransform(.cropBox, rect: CGRect(origin: .zero, size: vista), rotate: 0, preserveAspectRatio: true))
            g.drawPDFPage(ref)
        }
        return PDFDocument(data: dati)?.page(at: 0)
    }

    /// La pagina portata alla larghezza indicata, con tratti, immagini e testi ingranditi o rimpiccioliti insieme a lei
    /// (proporzioni invariate, niente tagliato né bordi aggiunti). Nil se è già larga così o non si può rifare.
    func allaLarghezza(_ p: PDFPage, _ larghezza: CGFloat) -> PDFPage? {
        let haDati = !(trattiSalvati[p]?.strokes.isEmpty ?? true) || !(immagini[p] ?? []).isEmpty || !(testi[p] ?? []).isEmpty
        // le coordinate dei dati su pagine ruotate o allargate non si convertono con la sola scala
        if haDati && p.rotation % 360 != 0 { return nil }
        if originali[p] != nil { return nil }
        // i fogli «giganti» restano giganti
        let vista = Self.misuraVista(p)
        if modelli[p] != nil && (FormatoPagina.simile(a: vista) == .gigante || larghezza > 1500) { return nil }
        let origine = p.bounds(for: .cropBox).origin
        guard let nuova = Self.paginaStandard(da: p, larghezza: larghezza) else { return nil }
        let k = larghezza / vista.width
        let sposta = { (q: CGPoint) in CGPoint(x: (q.x - origine.x) * k, y: (q.y - origine.y) * k) }
        for a in p.annotations where a.type == "Link" {          // i collegamenti seguono la pagina
            guard let c = a.copy() as? PDFAnnotation else { continue }
            let r = a.bounds
            c.bounds = CGRect(origin: sposta(r.origin), size: CGSize(width: r.width * k, height: r.height * k))
            nuova.addAnnotation(c)
        }
        if let d = trattiSalvati[p] { trattiSalvati[nuova] = d.transformed(using: CGAffineTransform(scaleX: k, y: k)); trattiSalvati[p] = nil }
        if let v = immagini[p] {
            immagini[nuova] = v.map { e in var x = e; x.centro = sposta(e.centro); x.larghezza = e.larghezza * k; return x }
            immagini[p] = nil
        }
        if let v = testi[p] {
            testi[nuova] = v.map { e in var x = e; x.punto = sposta(e.punto); x.corpo = e.corpo * k; x.larghezza = e.larghezza.map { $0 * k }; return x }
            testi[p] = nil
        }
        if let m = modelli[p] { modelli[nuova] = m; modelli[p] = nil }
        if paginaUno === p { paginaUno = nuova }
        return nuova
    }

    /// Porta tutte le pagine alla stessa larghezza: quella più comune nel documento. Restituisce quante ne ha cambiate.
    /// Va chiamata DOPO aver letto tratti, immagini e testi, che così seguono la pagina.
    @discardableResult
    func uniformaPagine(in doc: PDFDocument) -> Int {
        // un documento già allargato con «Estendi pagina» non si tocca
        guard originali.isEmpty, let larghezza = Self.larghezzaComune(doc) else { return 0 }
        larghezzaPagina = larghezza
        var cambiate = 0
        for i in 0..<doc.pageCount {
            guard let p = doc.page(at: i), let nuova = allaLarghezza(p, larghezza) else { continue }
            doc.removePage(at: i)
            doc.insert(nuova, at: i)
            cambiate += 1
        }
        return cambiate
    }
}
