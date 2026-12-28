// Menu delle miniature: taglia, copia, duplica, elimina, colore e modello, «conta come prima pagina»
import SwiftUI
import PDFKit
import PencilKit

/// Una pagina copiata, con tutto ciò che l'app ci aveva messo sopra
struct PaginaCopiata {
    let pagina: PDFPage
    let tratti: PKDrawing?
    let immagini: [ElementoImmagine]
    let testi: [ElementoTesto]
    let originale: CGRect?
    let modello: ModelloPagina?
}

/// Appunti delle pagine: valgono per tutti i documenti aperti (schede e vista doppia)
final class AppuntiPagine: ObservableObject {
    static let condivisi = AppuntiPagine()
    @Published var pagine: [PaginaCopiata] = []
}

extension NotesModel {
    static let nomeModello = "AptModello"                              // annotazione nascosta: colore e modello della pagina
    static let chiaveModello = PDFAnnotationKey(rawValue: "/AptModello")
    static let nomePrima = "AptPrima"                                  // annotazione nascosta: da qui si conta 1
    static let chiavePrima = PDFAnnotationKey(rawValue: "/AptPrima")

    static func annotazioneNascosta(nome: String, chiave: PDFAnnotationKey, valore: String, box: CGRect) -> PDFAnnotation {
        let a = PDFAnnotation(bounds: CGRect(x: box.minX, y: box.minY, width: 1, height: 1), forType: .square, withProperties: nil)
        a.userName = nome
        a.shouldDisplay = false
        a.shouldPrint = false
        _ = a.setValue(valore, forAnnotationKey: chiave)
        return a
    }

    // MARK: Numerazione

    /// Posizione (da 0) della pagina che conta come prima, se c'è e sta ancora nel documento
    var indicePrima: Int? {
        guard let document, let p = paginaUno else { return nil }
        let i = document.index(for: p)
        return i == NSNotFound ? nil : i
    }

    /// Numero mostrato per la pagina in posizione `i`: dalla pagina «uno» in poi 1, 2, 3…; prima di essa i, ii, iii…
    static func etichetta(_ i: Int, inizio: Int?) -> String {
        guard let inizio else { return "\(i + 1)" }
        return i >= inizio ? "\(i - inizio + 1)" : romano(i + 1)
    }

    static func romano(_ n: Int) -> String {
        let tabella: [(Int, String)] = [(1000, "m"), (900, "cm"), (500, "d"), (400, "cd"), (100, "c"), (90, "xc"),
                                        (50, "l"), (40, "xl"), (10, "x"), (9, "ix"), (5, "v"), (4, "iv"), (1, "i")]
        var resto = n
        var testo = ""
        for (valore, simbolo) in tabella {
            while resto >= valore { testo += simbolo; resto -= valore }
        }
        return testo
    }

    func eLaPrima(_ i: Int) -> Bool { indicePrima == i }

    func contaComePrima(_ i: Int) {
        guard let p = document?.page(at: i) else { return }
        if paginaUno === p {
            paginaUno = nil
            avviso("Si torna a contare dalla prima pagina del documento.")
        } else {
            paginaUno = p
            avviso(i == 0 ? "La pagina 1 è la prima." : "Da questa pagina si conta 1; le precedenti in numeri romani.")
        }
        strutturaCambiata = true
        modificato = true
        versionePagine += 1
    }

    // MARK: Pagine di sola scrittura

    func modello(della i: Int) -> ModelloPagina? {
        guard let p = document?.page(at: i) else { return nil }
        return modelli[p]
    }

    func eDiScrittura(_ i: Int) -> Bool { modello(della: i) != nil }

    /// Quante pagine del documento sono fogli bianchi dell'app
    var numeroPagineDiScrittura: Int {
        guard let document else { return 0 }
        return (0..<document.pageCount).filter { eDiScrittura($0) }.count
    }

    /// Cambia colore e modello: la pagina si rifà con il nuovo sfondo, tratti, immagini e testi restano. Annullabile.
    func applicaModello(_ nuovo: ModelloPagina, allaPagina i: Int) {
        guard let document, let vecchia = document.page(at: i) else { return }
        applicaModelli([(vecchia, nuovo)])
    }

    /// Lo stesso sfondo per tutti i fogli bianchi del documento (in un quaderno: tutte le pagine). Un solo «Annulla».
    func applicaModelloATutte(_ nuovo: ModelloPagina) {
        guard let document else { return }
        let scelte: [(PDFPage, ModelloPagina)] = (0..<document.pageCount).compactMap { i in
            guard let p = document.page(at: i), modelli[p] != nil else { return nil }
            return (p, nuovo)
        }
        if quaderno != nil { quaderno?.modello = nuovo }       // le pagine aggiunte dopo seguono il nuovo sfondo
        applicaModelli(scelte)
    }

    /// Cambia lo sfondo di più pagine insieme, con un solo «Annulla»
    func applicaModelli(_ scelte: [(PDFPage, ModelloPagina)]) {
        guard let document else { return }
        var precedenti: [(PDFPage, ModelloPagina)] = []
        var prima: PDFPage?
        lazo?.deseleziona()
        controlloImmagini?.annullaSelezione()
        controlloTesto?.resetta()
        for (vecchia, nuovo) in scelte {
            let ex = modelli[vecchia] ?? .bianca
            guard let nuovaPagina = sostituisciSfondo(di: vecchia, con: nuovo, in: document) else { continue }
            precedenti.append((nuovaPagina, ex))
            if prima == nil { prima = nuovaPagina }
        }
        guard let prima else { return }
        strutturaCambiata = true
        modificato = true
        versionePagine += 1
        pdfView?.layoutDocumentView()
        pdfView?.go(to: prima)
        undoGenerale.registerUndo(withTarget: self) { s in s.applicaModelli(precedenti) }
        avviso(precedenti.count == 1 ? "Pagina cambiata." : "\(precedenti.count) pagine cambiate.")
    }

    /// Rifà la pagina con il nuovo sfondo (tratti, immagini e testi passano alla pagina nuova). Nil se non serve o non riesce.
    private func sostituisciSfondo(di vecchia: PDFPage, con nuovo: ModelloPagina, in document: PDFDocument) -> PDFPage? {
        let i = document.index(for: vecchia)
        guard i != NSNotFound else { return nil }
        guard nuovo != (modelli[vecchia] ?? .bianca) || modelli[vecchia] == nil else { return nil }
        let box = vecchia.bounds(for: .cropBox)
        guard let nuovaPagina = ModelloPagina.creaPagina(nuovo, box: box) else { message = "Non riesco a cambiare lo sfondo."; return nil }
        let dati = istantanea(vecchia)

        document.removePage(at: i)
        document.insert(nuovaPagina, at: i)
        trattiSalvati[vecchia] = nil
        immagini[vecchia] = nil
        testi[vecchia] = nil
        azzeraStrati(vecchia)
        canvases[vecchia] = nil
        contenitori[vecchia] = nil
        scartaUndo(vecchia)
        trattiSalvati[nuovaPagina] = dati.tratti
        if !dati.immagini.isEmpty { immagini[nuovaPagina] = dati.immagini }
        if !dati.testi.isEmpty { testi[nuovaPagina] = dati.testi }
        if let o = originali[vecchia] { originali[nuovaPagina] = o }
        originali[vecchia] = nil
        modelli[vecchia] = nil
        modelli[nuovaPagina] = nuovo
        if paginaUno === vecchia { paginaUno = nuovaPagina }
        return nuovaPagina
    }

    // MARK: Taglia, copia, duplica, elimina, incolla

    /// La pagina com'è adesso, con i tratti in punti di pagina (anche quelli ancora sulla tela)
    func istantanea(_ page: PDFPage) -> DatiPagina {
        var disegno: PKDrawing?
        if let canvas = canvases[page], canvas.bounds.width > 0 {
            let f = page.bounds(for: .cropBox).width / canvas.bounds.width
            disegno = PKDrawing(strokes: tuttiITratti(page)).transformed(using: CGAffineTransform(scaleX: f, y: f))
        } else {
            disegno = trattiSalvati[page]
        }
        if let d = disegno, d.strokes.isEmpty { disegno = nil }
        return DatiPagina(pagina: page, tratti: disegno, immagini: immagini[page] ?? [], testi: testi[page] ?? [])
    }

    private func copiaDi(_ i: Int) -> PaginaCopiata? {
        guard let document, let page = document.page(at: i), let copia = page.copy() as? PDFPage else { return nil }
        let d = istantanea(page)
        return PaginaCopiata(pagina: copia, tratti: d.tratti, immagini: d.immagini, testi: d.testi,
                             originale: originali[page], modello: modelli[page])
    }

    /// Una pagina nuova (copia indipendente) pronta per essere inserita nel documento
    private func nuovaDa(_ c: PaginaCopiata) -> DatiPagina? {
        guard let nuova = c.pagina.copy() as? PDFPage else { return nil }
        if let o = c.originale { originali[nuova] = o }
        if let m = c.modello { modelli[nuova] = m }
        let immagini = c.immagini.map { e -> ElementoImmagine in var x = e; x.id = UUID(); return x }
        let testi = c.testi.map { e -> ElementoTesto in var x = e; x.id = UUID(); return x }
        return DatiPagina(pagina: nuova, tratti: c.tratti, immagini: immagini, testi: testi)
    }

    /// Una pagina incollata da un altro documento prende la larghezza di questo (con tutto ciò che ha sopra)
    private func portaInLarghezza(_ d: DatiPagina) -> DatiPagina {
        guard estensione.lati == .nessuno, let document, let larghezza = Self.larghezzaComune(document) else { return d }
        trattiSalvati[d.pagina] = d.tratti
        immagini[d.pagina] = d.immagini
        testi[d.pagina] = d.testi
        let p = allaLarghezza(d.pagina, larghezza) ?? d.pagina
        let esito = DatiPagina(pagina: p, tratti: trattiSalvati[p], immagini: immagini[p] ?? [], testi: testi[p] ?? [])
        trattiSalvati[p] = nil
        immagini[p] = nil
        testi[p] = nil
        return esito
    }

    func copia(_ i: Int) {
        guard let c = copiaDi(i) else { message = "Non riesco a copiare la pagina."; return }
        AppuntiPagine.condivisi.pagine = [c]
        avviso("Pagina copiata.")
    }

    /// Copia più pagine insieme (dalla selezione della griglia): «Incolla dopo» le rimette tutte, nell'ordine del documento
    func copiaPagine(_ indici: [Int]) {
        let copie = indici.sorted().compactMap { copiaDi($0) }
        guard !copie.isEmpty else { message = "Non riesco a copiare le pagine."; return }
        AppuntiPagine.condivisi.pagine = copie
        avviso(copie.count == 1 ? "Pagina copiata." : "\(copie.count) pagine copiate.")
    }

    func taglia(_ i: Int) {
        guard let document, document.pageCount > 1 else { avviso("Il documento deve avere almeno una pagina."); return }
        guard let c = copiaDi(i), let page = document.page(at: i) else { message = "Non riesco a tagliare la pagina."; return }
        AppuntiPagine.condivisi.pagine = [c]
        togliPagine([istantanea(page)])
        avviso("Pagina tagliata.")
    }

    func elimina(_ i: Int) {
        guard let document, document.pageCount > 1 else { avviso("Il documento deve avere almeno una pagina."); return }
        guard let page = document.page(at: i) else { return }
        togliPagine([istantanea(page)])
        avviso("Pagina eliminata.")
    }

    func duplica(_ i: Int) {
        guard let c = copiaDi(i), let d = nuovaDa(c) else { message = "Non riesco a duplicare la pagina."; return }
        rimettiPagine([d], da: i + 1)
        avviso("Pagina duplicata.")
    }

    func incolla(dopo i: Int) {
        let nuove = AppuntiPagine.condivisi.pagine.compactMap { nuovaDa($0) }.map { portaInLarghezza($0) }
        guard !nuove.isEmpty else { return }
        rimettiPagine(nuove, da: i + 1)
        avviso(nuove.count == 1 ? "Pagina incollata." : "\(nuove.count) pagine incollate.")
    }
}

/// I tre pallini al centro di ogni miniatura
struct MenuPaginaMiniatura: View {
    @ObservedObject var model: NotesModel
    @ObservedObject private var appunti = AppuntiPagine.condivisi
    let indice: Int

    var body: some View {
        Menu {
            Button { model.taglia(indice) } label: { Label("Taglia", systemImage: "scissors") }
            Button { model.copia(indice) } label: { Label("Copia", systemImage: "doc.on.doc") }
            Button { model.duplica(indice) } label: { Label("Duplica", systemImage: "plus.square.on.square") }
            Button(role: .destructive) { model.elimina(indice) } label: { Label("Elimina", systemImage: "trash") }
            if model.eDiScrittura(indice) {
                Button { model.modelliRichiesti = RichiestaModelli(modo: .modifica(indice)) } label: { Label("Colore e modello pagina", systemImage: "paintbrush") }
            }
            Menu {
                Button { model.modelliRichiesti = RichiestaModelli(modo: .inserisci(dopo: indice)) } label: { Label("Pagina di appunti", systemImage: "doc") }
                Button { model.inserisciDopo = indice; model.origine = .aggiungiPDF } label: { Label("Da Files", systemImage: "folder") }
                Button { model.inserisciDopo = indice; model.origine = .aggiungiAnnotato } label: { Label("Files annotati", systemImage: "pencil.and.scribble") }
                Button { model.inserisciDopo = indice; model.origine = .immaginiPagine } label: { Label("Da immagini", systemImage: "photo.on.rectangle") }
            } label: { Label("Aggiungi pagina dopo", systemImage: "doc.badge.plus") }
            Button { model.contaComePrima(indice) } label: {
                Label(model.eLaPrima(indice) ? "Non contare come prima pagina" : "Conta come prima pagina", systemImage: "1.square")
            }
            if !appunti.pagine.isEmpty {
                Button { model.incolla(dopo: indice) } label: { Label("Incolla dopo", systemImage: "doc.on.clipboard") }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(AptTema.testo)
                .frame(width: 38, height: 38)
                .background(Circle().fill(AptTema.carta.opacity(0.88)))
                .overlay(Circle().stroke(AptTema.linea, lineWidth: 1))
                .contentShape(Circle())
        }
        .accessibilityLabel("Azioni della pagina")
    }
}

// MARK: Selezione di più pagine (griglia): esporta ed elimina

extension NotesModel {
    /// Un PDF nuovo con solo le pagine indicate (con tratti, immagini e testi ben visibili in ogni lettore), in una cartella temporanea.
    /// Qui, sul thread principale, si prepara solo il documento nuovo (copie delle pagine); il disegno dei tratti, la creazione del file
    /// e la scrittura avvengono in sottofondo (prima bloccavano l'app e ne gonfiavano la memoria). `fine` parte sul principale (nil = errore).
    func esportaPagine(_ indici: [Int], conAnnotazioni: Bool = true, suffisso: String? = "pagine scelte", fine: @escaping (URL?) -> Void) {
        guard let document else { fine(nil); return }
        let nuovo = PDFDocument()
        // Documento a segnalini: l'esportazione con le annotazioni conserva i blocchi (tratti, foto e testi nel contenuto delle pagine,
        // riapribili dall'app). Con una pagina ruotata il formato non è ancora gestito: si ripiega sulle annotazioni di sempre.
        let conSegnalini = formatoSegnalini && conAnnotazioni && !indici.contains { (document.page(at: $0)?.rotation ?? 0) % 360 != 0 }
        let tagSegnalini = Self.nuovoTagSegnalini()
        var lavoriSegnalini: [LavoroPagina] = []
        for i in indici.sorted() {
            guard let page = document.page(at: i), let copia = page.copy() as? PDFPage else { continue }
            if conSegnalini {
                lavoriSegnalini.append(lavoroEsportazione(pagina: page, nuovoIndice: nuovo.pageCount, tag: tagSegnalini))
                nuovo.insert(copia, at: nuovo.pageCount)
                continue
            }
            let box = copia.bounds(for: .cropBox)
            let d = istantanea(page)
            var voci: [(Date, PDFAnnotation)] = []
            if !conAnnotazioni {
                // niente tratti, immagini e testi dell'app
            } else if let dis = d.tratti, !dis.strokes.isEmpty {
                let confini = d.immagini.map { $0.creazione } + d.testi.map { $0.creazione }
                voci += creaAnnotazioni(from: dis, canvasSize: box.size, page: copia, confini: confini, pixelPerPunto: 4)
            }
            for e in d.immagini where conAnnotazioni { voci.append((e.creazione, ImmagineControllo.annotazione(da: e, origine: box.origin))) }
            for e in d.testi where conAnnotazioni { voci.append((e.creazione, TestoControllo.annotazione(da: e, origine: box.origin))) }
            voci.sort { $0.0 < $1.0 }
            for (_, a) in voci { copia.addAnnotation(a) }
            nuovo.insert(copia, at: nuovo.pageCount)
        }
        guard nuovo.pageCount > 0 else { fine(nil); return }
        let base = (fileName as NSString).deletingPathExtension
        let nome = (base.isEmpty ? "Pagine" : base) + (suffisso.map { " - " + $0 } ?? "") + (conAnnotazioni ? "" : " (senza annotazioni)") + ".pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(nome)
        var compito = UIBackgroundTaskIdentifier.invalid
        compito = UIApplication.shared.beginBackgroundTask(withName: "Esporta PDF") {
            if compito != .invalid { UIApplication.shared.endBackgroundTask(compito); compito = .invalid }
        }
        Diagnostica.nota("esporta-inizio", "\(nuovo.pageCount) pagine")
        Self.codaSalvataggio.async { [weak self] in
            var errore: String?
            autoreleasepool {
                if let dati = nuovo.dataRepresentation() {
                    do { try dati.write(to: url, options: .atomic) } catch { errore = "Errore di scrittura: \(error.localizedDescription)" }
                } else {
                    errore = "Non riesco a preparare il PDF."
                }
                // Blocchi a segnalini in fondo al file nuovo, verificati: se qualcosa non torna non si consegna un file senza disegni
                if errore == nil, !lavoriSegnalini.isEmpty {
                    let totale = nuovo.pageCount
                    do {
                        let s = try ScritturaSegnalini.applica(url: url, lavori: lavoriSegnalini, congela: true, marcatore: nil) {
                            PDFDocument(url: url)?.pageCount == totale
                        }
                        Diagnostica.nota("esporta-segnalini", "\(s.pagine) pagine, \(s.byte.count) byte aggiunti")
                    } catch {
                        try? FileManager.default.removeItem(at: url)
                        errore = "Esportazione con i segnalini non riuscita: \(error)"
                    }
                }
            }
            Diagnostica.nota("esporta-fine", errore == nil ? "ok" : "ERRORE")
            DispatchQueue.main.async {
                if compito != .invalid { UIApplication.shared.endBackgroundTask(compito); compito = .invalid }
                if let errore { self?.message = errore; fine(nil) } else { fine(url) }
            }
        }
    }

    /// Toglie più pagine insieme; un solo «Annulla» le rimette tutte
    func eliminaPagine(_ indici: [Int]) {
        guard let document else { return }
        let da = Array(Set(indici)).filter { (0..<document.pageCount).contains($0) }.sorted(by: >)
        guard !da.isEmpty else { return }
        guard da.count < document.pageCount else { avviso("Il documento deve avere almeno una pagina."); return }
        let gestore = undoGenerale
        gestore.beginUndoGrouping()
        for i in da {
            if let page = document.page(at: i) { togliPagine([istantanea(page)]) }
        }
        gestore.endUndoGrouping()
        avviso(da.count == 1 ? "Pagina eliminata." : "\(da.count) pagine eliminate.")
    }
}

struct CondivisionePagine: Identifiable {
    let id = UUID()
    let url: URL
}
