// Da dove arrivano le immagini dello strumento Immagine: foto, file immagine, PDF o documenti di testo
// (convertiti in immagini, una per pagina) e scansione di un foglio con la fotocamera.
import SwiftUI
import PDFKit
import VisionKit

enum OrigineImmagine { case foto, file, documento, scansione, aggiungiPDF, aggiungiAnnotato, immaginiPagine }

/// PDF (o testo, RTF, HTML) aperto per scegliere le pagine da mettere sulla pagina attuale
struct DocumentoScelto: Identifiable {
    let id = UUID()
    /// Uno o più file scelti insieme
    let documenti: [PDFDocument]
    let nome: String
    /// true = le pagine vengono aggiunte in fondo al documento aperto (invece di diventare immagini)
    var aggiungeAlDocumento = false

    init(documenti: [PDFDocument], nome: String, aggiungeAlDocumento: Bool = false) {
        self.documenti = documenti
        self.nome = nome
        self.aggiungeAlDocumento = aggiungeAlDocumento
    }

    init(documento: PDFDocument, nome: String, aggiungeAlDocumento: Bool = false) {
        self.init(documenti: [documento], nome: nome, aggiungeAlDocumento: aggiungeAlDocumento)
    }

    /// Tutte le pagine di tutti i file, in ordine: (file, pagina nel file)
    var pagine: [(file: Int, pagina: Int)] {
        documenti.enumerated().flatMap { f, d in (0..<d.pageCount).map { (file: f, pagina: $0) } }
    }
}

enum ConvertitoreDocumento {
    /// Apre un PDF; testo semplice, RTF e HTML vengono impaginati in un PDF A4 temporaneo.
    static func pdf(da url: URL) -> PDFDocument? {
        let accesso = url.startAccessingSecurityScopedResource()
        defer { if accesso { url.stopAccessingSecurityScopedResource() } }
        guard let dati = try? Data(contentsOf: url) else { return nil }
        switch url.pathExtension.lowercased() {
        case "pdf":
            return PDFDocument(data: dati)
        case "rtf":
            guard let a = try? NSAttributedString(data: dati, options: [.documentType: NSAttributedString.DocumentType.rtf],
                                                  documentAttributes: nil) else { return nil }
            return paginato(a)
        case "html", "htm":
            guard let a = try? NSAttributedString(data: dati, options: [.documentType: NSAttributedString.DocumentType.html,
                                                                       .characterEncoding: String.Encoding.utf8.rawValue],
                                                  documentAttributes: nil) else { return nil }
            return paginato(a)
        default:
            let testo = String(data: dati, encoding: .utf8) ?? String(data: dati, encoding: .isoLatin1) ?? ""
            return paginato(NSAttributedString(string: testo, attributes: [
                .font: UIFont.systemFont(ofSize: 11),
                .foregroundColor: UIColor.black]))
        }
    }

    /// Testo su pagine A4 con margini
    static func paginato(_ testo: NSAttributedString) -> PDFDocument? {
        let pagina = CGRect(x: 0, y: 0, width: 595, height: 842)
        let margine: CGFloat = 48
        let fs = CTFramesetterCreateWithAttributedString(testo)
        let dati = UIGraphicsPDFRenderer(bounds: pagina).pdfData { ctx in
            var inizio = 0
            repeat {
                ctx.beginPage()
                let c = ctx.cgContext
                c.saveGState()
                c.translateBy(x: 0, y: pagina.height)
                c.scaleBy(x: 1, y: -1)
                let path = CGPath(rect: CGRect(x: margine, y: margine, width: pagina.width - 2 * margine,
                                               height: pagina.height - 2 * margine), transform: nil)
                let frame = CTFramesetterCreateFrame(fs, CFRange(location: inizio, length: 0), path, nil)
                CTFrameDraw(frame, c)
                let visibile = CTFrameGetVisibleStringRange(frame)
                c.restoreGState()
                if visibile.length == 0 { break }
                inizio += visibile.length
            } while inizio < testo.length
        }
        return PDFDocument(data: dati)
    }

    /// Una pagina come immagine JPEG, su fondo bianco
    static func immagine(_ page: PDFPage, lato: CGFloat = 2000) -> Data? {
        let r = page.bounds(for: .cropBox)
        guard r.width > 0, r.height > 0 else { return nil }
        let s = lato / max(r.width, r.height)
        let misura = CGSize(width: r.width * s, height: r.height * s)
        let formato = UIGraphicsImageRendererFormat.ottoBit()
        formato.scale = 1
        formato.opaque = true
        let img = UIGraphicsImageRenderer(size: misura, format: formato).image { c in
            UIColor.white.setFill()
            c.fill(CGRect(origin: .zero, size: misura))
            let g = c.cgContext
            g.translateBy(x: 0, y: misura.height)
            g.scaleBy(x: s, y: -s)
            g.translateBy(x: -r.minX, y: -r.minY)
            page.draw(with: .cropBox, to: g)
        }
        return img.jpegData(compressionQuality: 0.9)
    }
}

/// Scansione di un foglio con la fotocamera (strumento di sistema)
struct ScannerDocumento: UIViewControllerRepresentable {
    let alTermine: ([Data]) -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let v = VNDocumentCameraViewController()
        v.delegate = context.coordinator
        return v
    }

    func updateUIViewController(_ v: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinatore { Coordinatore(alTermine: alTermine) }

    final class Coordinatore: NSObject, VNDocumentCameraViewControllerDelegate {
        let alTermine: ([Data]) -> Void
        init(alTermine: @escaping ([Data]) -> Void) { self.alTermine = alTermine }

        func documentCameraViewController(_ c: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            let pagine = (0..<scan.pageCount).compactMap { scan.imageOfPage(at: $0).jpegData(compressionQuality: 0.9) }
            alTermine(pagine)
        }

        func documentCameraViewControllerDidCancel(_ c: VNDocumentCameraViewController) { alTermine([]) }

        func documentCameraViewController(_ c: VNDocumentCameraViewController, didFailWithError error: Error) { alTermine([]) }
    }
}

/// Miniature delle pagine del documento: si toccano quelle da aggiungere
struct SceltaPagine: View {
    let scelto: DocumentoScelto
    let aggiungi: ([(documento: PDFDocument, indici: [Int])]) -> Void
    let annulla: () -> Void
    @State private var selezionate: Set<Int>

    init(scelto: DocumentoScelto, aggiungi: @escaping ([(documento: PDFDocument, indici: [Int])]) -> Void, annulla: @escaping () -> Void) {
        self.scelto = scelto
        self.aggiungi = aggiungi
        self.annulla = annulla
        // Aggiunta al documento: di base tutte le pagine; come immagini: la prima di ogni file
        let tutte = scelto.pagine
        _selezionate = State(initialValue: Set(tutte.indices.filter { scelto.aggiungeAlDocumento || tutte[$0].pagina == 0 }))
    }

    var body: some View {
        let numero = scelto.pagine.count
        return VStack(spacing: 0) {
            HStack {
                Text(scelto.nome).font(AptTema.titoloMedio).foregroundColor(AptTema.testo).lineLimit(1)
                Spacer()
                if numero > 1 {
                    let tutte = selezionate.count == numero
                    Button(tutte ? "Deseleziona tutte" : "Seleziona tutte") {
                        selezionate = tutte ? [] : Set(0..<numero)
                    }
                    .buttonStyle(AptStileSecondario())
                }
                Button("Annulla", action: annulla).buttonStyle(AptStileSecondario())
                Button("Aggiungi \(selezionate.count)") { aggiungi(scelte()) }
                    .buttonStyle(AptStilePrimario())
                    .disabled(selezionate.isEmpty)
            }
            .padding(16)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 12)], spacing: 12) {
                    ForEach(0..<scelto.pagine.count, id: \.self) { i in
                        Button {
                            if selezionate.contains(i) { selezionate.remove(i) } else { selezionate.insert(i) }
                        } label: {
                            VStack(spacing: 4) {
                                miniatura(i)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 4)
                                            .strokeBorder(selezionate.contains(i) ? AptTema.accento : AptTema.linea,
                                                          lineWidth: selezionate.contains(i) ? 3 : 1)
                                    )
                                Text("\(i + 1)").font(AptTema.dettaglio)
                                    .foregroundColor(selezionate.contains(i) ? AptTema.accentoTesto : AptTema.testo2)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
        }
        .frame(minWidth: 420, minHeight: 480)
    }

    /// Le pagine selezionate, raggruppate per file
    private func scelte() -> [(documento: PDFDocument, indici: [Int])] {
        let tutte = scelto.pagine
        return scelto.documenti.enumerated().compactMap { f, d in
            let indici = selezionate.sorted().map { tutte[$0] }.filter { $0.file == f }.map { $0.pagina }
            return indici.isEmpty ? nil : (documento: d, indici: indici)
        }
    }

    private func miniatura(_ i: Int) -> some View {
        let voce = scelto.pagine[i]
        let img = scelto.documenti[voce.file].page(at: voce.pagina)?.thumbnail(of: CGSize(width: 220, height: 300), for: .cropBox)
        return Group {
            if let img { Image(uiImage: img).resizable().scaledToFit() } else { Color.gray.opacity(0.2) }
        }
        .frame(height: 140)
        .background(Color.white)
    }
}
