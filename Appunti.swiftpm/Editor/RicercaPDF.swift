// Ricerca del testo digitato dentro il PDF aperto (PDFKit). Non cerca nella scrittura a mano.
import SwiftUI
import PDFKit
import PencilKit

@MainActor
final class RicercaPDF: ObservableObject {
    @Published var testo = "" { didSet { if testo != oldValue { programma() } } }
    @Published private(set) var risultati: [PDFSelection] = []
    @Published private(set) var indice = 0
    @Published var attiva = false { didSet { if attiva { tastiera = true } else { pulisci() } } }
    /// Tastiera a schermo visibile (si può nascondere per vedere tutto il PDF).
    @Published var tastiera = true

    private weak var pdfView: PDFView?
    private var attesa: Task<Void, Never>?

    var conteggio: Int { risultati.count }
    var haCercato: Bool { testo.trimmingCharacters(in: .whitespaces).count >= 2 }

    func collega(_ v: PDFView?) { pdfView = v }

    /// Vista doppia: la ricerca passa all'altro riquadro. Toglie le evidenziazioni dal vecchio e, se c'è un testo, cerca nel nuovo.
    func sposta(su v: PDFView?) {
        guard v !== pdfView else { return }
        pulisci()
        pdfView = v
        if haCercato { cerca(testo.trimmingCharacters(in: .whitespaces)) }
    }

    /// Da chiamare quando cambia il documento (cambio scheda): azzera la ricerca.
    func azzera() {
        attesa?.cancel()
        testo = ""
        pulisci()
    }

    func prossimo() { muovi(+1) }
    func precedente() { muovi(-1) }

    private func programma() {
        attesa?.cancel()
        let q = testo.trimmingCharacters(in: .whitespaces)
        guard q.count >= 2 else { pulisci(); return }
        attesa = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            self?.cerca(q)
        }
    }

    private func cerca(_ q: String) {
        guard let v = pdfView, let doc = v.document else { pulisci(); return }
        let trovati = doc.findString(q, withOptions: [.caseInsensitive, .diacriticInsensitive])
        risultati = trovati
        indice = 0
        if trovati.isEmpty { v.highlightedSelections = nil }
        mostraCorrente()
    }

    private func muovi(_ passo: Int) {
        guard !risultati.isEmpty else { return }
        indice = (indice + passo + risultati.count) % risultati.count
        mostraCorrente()
    }

    private func mostraCorrente() {
        guard let v = pdfView, risultati.indices.contains(indice) else {
            pdfView?.setCurrentSelection(nil, animate: false)
            return
        }
        let s = risultati[indice]
        // Il risultato su cui si è: arancione; gli altri: giallo
        for (i, r) in risultati.enumerated() {
            r.color = i == indice ? UIColor.systemOrange.withAlphaComponent(0.65) : UIColor.systemYellow.withAlphaComponent(0.45)
        }
        v.highlightedSelections = risultati
        porta(a: s, in: v)
    }

    /// `go(to:)` di PDFKit spesso cambia solo il numero di pagina senza arrivare al punto: si va alla pagina e poi si scorre
    /// la vista fino a mettere la parola trovata nella parte alta, al centro.
    private func porta(a s: PDFSelection, in v: PDFView) {
        guard let pagina = s.pages.first else { return }
        if !v.visiblePages.contains(pagina) { v.go(to: pagina) }
        let atteso = indice
        for ritardo in [0.0, 0.25] {
            DispatchQueue.main.asyncAfter(deadline: .now() + ritardo) { [weak self, weak v] in
                guard let self, let v, self.indice == atteso, self.risultati.indices.contains(atteso) else { return }
                guard let scorrimento = Self.scorrimento(in: v) else { v.go(to: s); return }
                v.layoutIfNeeded()
                let r = v.convert(v.convert(s.bounds(for: pagina), from: pagina), to: scorrimento)
                let margini = scorrimento.adjustedContentInset
                let minimo = CGPoint(x: -margini.left, y: -margini.top)
                let massimo = CGPoint(x: max(minimo.x, scorrimento.contentSize.width + margini.right - scorrimento.bounds.width),
                                      y: max(minimo.y, scorrimento.contentSize.height + margini.bottom - scorrimento.bounds.height))
                var punto = scorrimento.contentOffset
                // In orizzontale ci si sposta solo se la parola è fuori vista (pagina ingrandita)
                if r.minX < punto.x || r.maxX > punto.x + scorrimento.bounds.width { punto.x = r.midX - scorrimento.bounds.width / 2 }
                punto.y = r.midY - scorrimento.bounds.height * 0.3
                punto.x = min(max(punto.x, minimo.x), massimo.x)
                punto.y = min(max(punto.y, minimo.y), massimo.y)
                scorrimento.setContentOffset(punto, animated: false)
            }
        }
    }

    private static func scorrimento(in v: UIView) -> UIScrollView? {
        for f in v.subviews {
            if f is PKCanvasView { continue }
            if let s = f as? UIScrollView { return s }
            if let s = scorrimento(in: f) { return s }
        }
        return nil
    }

    private func pulisci() {
        attesa?.cancel()
        risultati = []
        indice = 0
        pdfView?.highlightedSelections = nil
        pdfView?.setCurrentSelection(nil, animate: false)
    }
}

// Striscia di ricerca sotto la barra in alto
struct BarraRicerca: View {
    @ObservedObject var ricerca: RicercaPDF

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(AptTema.testo2)
            AptCampo(testo: ricerca.testo, segnaposto: "Cerca nel testo del PDF", attivo: ricerca.tastiera)
                .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { ricerca.tastiera = true }
            if !ricerca.testo.isEmpty {
                Button { ricerca.testo = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(AptTema.testo2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancella il testo")
            }
            if ricerca.haCercato {
                Text(ricerca.conteggio == 0 ? "Nessun risultato"
                     : "\(ricerca.indice + 1) di \(ricerca.conteggio)")
                    .font(AptTema.dettaglio)
                    .foregroundStyle(AptTema.testo2)
                    .monospacedDigit()
            }
            Button { ricerca.precedente() } label: {
                Image(systemName: "chevron.up").frame(width: 36, height: 34)
            }
            .disabled(ricerca.conteggio == 0)
            .accessibilityLabel("Risultato precedente")
            Button { ricerca.prossimo() } label: {
                Image(systemName: "chevron.down").frame(width: 36, height: 34)
            }
            .disabled(ricerca.conteggio == 0)
            .accessibilityLabel("Risultato successivo")
            Button("Chiudi") { ricerca.attiva = false }
                .foregroundColor(AptTema.accentoTesto)
        }
        .frame(height: 38)
        .aptBarra()
    }
}
