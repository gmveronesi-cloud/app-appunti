import SwiftUI
import PencilKit

enum Modo: String { case scrivi, gomma, lazo }
enum Lato { case apple, nostro }

/// Tempi misurati sull'iPad (millisecondi).
struct Tempi: Codable {
    var calcolo: [Double] = []
    var ritardo: [Double] = []
    mutating func aggiungi(calcolo v: Double) { if calcolo.count < 5000 { calcolo.append(v) } }
    mutating func aggiungi(ritardo v: Double) { if ritardo.count < 5000 { ritardo.append(v) } }
}

private struct Salvataggio: Codable {
    var tratti: [Tratto]
    var apple: Data
    var parametri: Parametri
    var foglio: Foglio
}

final class Stato: ObservableObject {
    var tratti: [Tratto] = []
    var disegnoApple = PKDrawing()
    var tempi = Tempi()
    var selezione: Set<UUID> = []
    var ultimoLato = Lato.nostro
    weak var telaNostra: TelaNostra?
    weak var telaApple: TelaDiApple?
    private var passati: [[Tratto]] = []
    private var futuri: [[Tratto]] = []
    private var daSalvare: DispatchWorkItem?

    @Published var modo = Modo.scrivi
    @Published var penna = Penna.stilografica
    @Published var coloreInchiostro = Colore(r: 0.11, g: 0.12, b: 0.15)
    @Published var coloreEvidenziatore = Colore(r: 1, g: 0.76, b: 0.15)
    @Published var spessori: [Penna: Double] = [.sfera: 1.5, .stilografica: 1.5, .evidenziatore: 16, .lineaNetta: 16]
    @Published var gommaIntera = false
    @Published var dimensioneGomma = 24.0
    @Published var dito = false
    @Published var anticipo = true
    @Published var foglio = Foglio.righe
    @Published var parametri = Parametri() { didSet { salva() } }

    var colore: Colore { penna.eEvidenziatore ? coloreEvidenziatore : coloreInchiostro }
    var spessore: Double {
        get { spessori[penna] ?? 1.5 }
        set { spessori[penna] = newValue }
    }

    private static var file: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("tester.json")
    }

    static var demo: Bool { ProcessInfo.processInfo.environment["APT_DEMO"] == "1" }

    init() {
        if Self.demo {
            tratti = Esempi.tratti()
            disegnoApple = Self.inApple(tratti)
        } else if let d = try? Data(contentsOf: Self.file), let s = try? JSONDecoder().decode(Salvataggio.self, from: d) {
            tratti = s.tratti
            disegnoApple = (try? PKDrawing(data: s.apple)) ?? PKDrawing()
            parametri = s.parametri
            foglio = s.foglio
        }
    }

    func nuovoTratto() -> Tratto {
        Tratto(penna: penna, colore: colore, spessore: spessore, campioni: [], parametri: parametri)
    }

    func strumentoApple(scala: CGFloat) -> PKTool {
        switch modo {
        case .gomma: return gommaIntera ? PKEraserTool(.vector) : PKEraserTool(.bitmap, width: CGFloat(dimensioneGomma) * scala)
        case .lazo: return PKLassoTool()
        case .scrivi:
            let c = UIColor(red: colore.r, green: colore.g, blue: colore.b, alpha: 1)
            let w = CGFloat(spessore) * scala
            switch penna {
            case .sfera: return PKInkingTool(.pen, color: c, width: w)
            case .stilografica: return PKInkingTool(.fountainPen, color: c, width: w)
            case .evidenziatore: return PKInkingTool(.marker, color: c, width: w)
            case .lineaNetta: return PKInkingTool(.monoline, color: c.withAlphaComponent(0.45), width: w)
            }
        }
    }

    /// Gli stessi tratti di esempio ridati a PencilKit, per il confronto nel simulatore.
    static func inApple(_ tratti: [Tratto]) -> PKDrawing {
        PKDrawing(strokes: tratti.map { t in
            let tipo: PKInkingTool.InkType
            switch t.penna {
            case .sfera: tipo = .pen
            case .stilografica: tipo = .fountainPen
            case .evidenziatore: tipo = .marker
            case .lineaNetta: tipo = .monoline
            }
            let a = t.penna == .lineaNetta ? 0.45 : 1.0
            let ink = PKInk(tipo, color: UIColor(red: t.colore.r, green: t.colore.g, blue: t.colore.b, alpha: a))
            let punti = t.campioni.map { c in
                PKStrokePoint(location: CGPoint(x: c.x * 3, y: c.y * 3), timeOffset: c.t,
                              size: CGSize(width: t.spessore * 3, height: t.spessore * 3), opacity: 1, force: 0.5,
                              azimuth: c.azi, altitude: c.alt)
            }
            return PKStroke(ink: ink, path: PKStrokePath(controlPoints: punti, creationDate: Date()))
        })
    }

    // MARK: annulla

    func registra(_ prima: [Tratto]? = nil) {
        passati.append(prima ?? tratti)
        if passati.count > 100 { passati.removeFirst() }
        futuri = []
    }

    func annulla() {
        if ultimoLato == .apple { telaApple?.tela.undoManager?.undo(); return }
        guard let p = passati.popLast() else { return }
        futuri.append(tratti)
        tratti = p
        aggiornaNostra()
    }

    func ripeti() {
        if ultimoLato == .apple { telaApple?.tela.undoManager?.redo(); return }
        guard let f = futuri.popLast() else { return }
        passati.append(tratti)
        tratti = f
        aggiornaNostra()
    }

    private func aggiornaNostra() {
        selezione = []
        telaNostra?.contenutoCambiato()
        salva()
    }

    func cancellaTutto() {
        registra()
        tratti = []
        disegnoApple = PKDrawing()
        telaApple?.tela.drawing = disegnoApple
        aggiornaNostra()
    }

    /// Applica le impostazioni attuali anche ai tratti già scritti (per confrontarle).
    func ricalcola() {
        registra()
        tratti = tratti.map { var t = $0; t.parametri = parametri; return t }
        aggiornaNostra()
    }

    func salva() {
        if Self.demo { return }
        daSalvare?.cancel()
        let w = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let s = Salvataggio(tratti: self.tratti, apple: self.disegnoApple.dataRepresentation(), parametri: self.parametri, foglio: self.foglio)
            try? JSONEncoder().encode(s).write(to: Self.file, options: .atomic)
        }
        daSalvare = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: w)
    }

    // MARK: resoconto e impostazioni

    func resoconto() -> [URL] {
        struct R: Codable {
            var dispositivo: String
            var sistema: String
            var parametri: Parametri
            var anticipo: Bool
            var tempi: Tempi
            var tratti: [Tratto]
            var apple: [TrattoApple]
        }
        // Anche i tratti di Apple, per misurare quanto sono larghi e tarare il nostro motore
        struct TrattoApple: Codable {
            var tipo: String
            /// x, y, larghezza, altezza, inclinazione, azimut, opacità (in punti della tela, 3× la pagina)
            var punti: [[Double]]
        }
        let apple = disegnoApple.strokes.map { s in
            TrattoApple(tipo: s.ink.inkType.rawValue, punti: s.path.map { p in
                let q = p.location.applying(s.transform)
                return [q.x, q.y, p.size.width, p.size.height, p.altitude, p.azimuth, p.opacity].map { Double($0) }
            })
        }
        let dir = FileManager.default.temporaryDirectory
        let r = R(dispositivo: UIDevice.current.model, sistema: UIDevice.current.systemVersion, parametri: parametri,
                  anticipo: anticipo, tempi: tempi, tratti: tratti, apple: apple)
        let files: [(String, Data)] = [
            ("tester-resoconto.json", (try? JSONEncoder().encode(r)) ?? Data()),
            ("tester-nostro.pdf", Disegno.pdf(tratti, foglio: foglio)),
            ("tester-apple.drawing", disegnoApple.dataRepresentation())
        ]
        return files.compactMap { nome, dati in
            let u = dir.appendingPathComponent(nome)
            return (try? dati.write(to: u)) == nil ? nil : u
        }
    }

    func importa(_ url: URL) -> Bool {
        let accesso = url.startAccessingSecurityScopedResource()
        defer { if accesso { url.stopAccessingSecurityScopedResource() } }
        guard let d = try? Data(contentsOf: url), let p = try? JSONDecoder().decode(Parametri.self, from: d) else { return false }
        parametri = p
        ricalcola()
        return true
    }

    var riassuntoTempi: String {
        func medio(_ v: [Double]) -> String { v.isEmpty ? "—" : String(format: "%.1f ms", v.sorted()[v.count / 2]) }
        return "Calcolo: \(medio(tempi.calcolo))   Punta → schermo: \(medio(tempi.ritardo))"
    }
}
