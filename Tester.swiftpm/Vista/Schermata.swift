import SwiftUI
import UniformTypeIdentifiers

private enum Vista: String, CaseIterable { case diviso = "Diviso", nostro = "Nostro", apple = "Apple" }

private let pallini: [Colore] = [
    Colore(r: 0.11, g: 0.12, b: 0.15), Colore(r: 0.82, g: 0.23, b: 0.23), Colore(r: 0.29, g: 0.56, b: 0.94),
    Colore(r: 0.18, g: 0.64, b: 0.42), Colore(r: 1, g: 0.90, b: 0)
]
private let palliniEvidenziatore: [Colore] = [
    Colore(r: 1, g: 0.76, b: 0.15), Colore(r: 0.45, g: 0.82, b: 0.32), Colore(r: 0.35, g: 0.66, b: 1),
    Colore(r: 1, g: 0.48, b: 0.72), Colore(r: 1, g: 0.58, b: 0.18)
]

struct SchermataTester: View {
    @StateObject private var stato = Stato()
    @State private var vista = Vista.diviso
    @State private var regolazioni = false
    @State private var importa = false
    @State private var messaggio: String?
    @State private var daCondividere: Condivisione?

    var body: some View {
        VStack(spacing: 0) {
            barraAlta
            barraStrumenti
            Divider()
            HStack(spacing: 2) {
                if vista != .nostro { riquadro("Apple") { VistaApple(stato: stato) } }
                if vista != .apple { riquadro("Nostro") { VistaNostra(stato: stato) } }
            }
            .background(Color.gray)
        }
        .sheet(item: $daCondividere) { Foglietto(files: $0.files) }
        .fileImporter(isPresented: $importa, allowedContentTypes: [.json]) { r in
            if case .success(let u) = r { messaggio = stato.importa(u) ? "Impostazioni applicate." : "File di impostazioni non valido." }
        }
        .alert(messaggio ?? "", isPresented: Binding(get: { messaggio != nil }, set: { if !$0 { messaggio = nil } })) { Button("OK") {} }
    }

    private func riquadro(_ nome: String, @ViewBuilder _ contenuto: () -> some View) -> some View {
        contenuto()
            .overlay(alignment: .topTrailing) {
                Text(nome).font(.caption.bold()).padding(.horizontal, 8).padding(.vertical, 4)
                    .background(.thinMaterial, in: Capsule()).padding(8).allowsHitTesting(false)
            }
            .clipped()
    }

    private var barraAlta: some View {
        HStack(spacing: 14) {
            Picker("", selection: $vista) { ForEach(Vista.allCases, id: \.self) { Text($0.rawValue) } }
                .pickerStyle(.segmented).frame(width: 220)
            Menu(stato.foglio.rawValue) {
                ForEach(Foglio.allCases) { f in Button(f.rawValue) { stato.foglio = f; stato.salva() } }
            }
            Spacer()
            Button { stato.annulla() } label: { Image(systemName: "arrow.uturn.backward") }
            Button { stato.ripeti() } label: { Image(systemName: "arrow.uturn.forward") }
            Button { stato.telaNostra?.adattaPagina(); stato.telaApple?.adattaPagina() } label: { Image(systemName: "arrow.up.left.and.arrow.down.right") }
            Button(role: .destructive) { stato.cancellaTutto() } label: { Image(systemName: "trash") }
            Button { regolazioni = true } label: { Image(systemName: "slider.horizontal.3") }
                .popover(isPresented: $regolazioni) { Regolazioni(stato: stato) }
            Menu {
                Button("Esporta resoconto") { daCondividere = Condivisione(files: stato.resoconto()) }
                Button("Importa impostazioni") { importa = true }
                Button("Mostra i tempi") { messaggio = stato.riassuntoTempi }
            } label: { Image(systemName: "square.and.arrow.up") }
        }
        .font(.title3)
        .padding(.horizontal, 14).padding(.vertical, 8)
    }

    private var barraStrumenti: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                tasto("Sfera", stato.modo == .scrivi && stato.penna == .sfera) { scegli(.sfera) }
                tasto("Stilografica", stato.modo == .scrivi && stato.penna == .stilografica) { scegli(.stilografica) }
                tasto("Pastello", stato.modo == .scrivi && stato.penna == .evidenziatore) { scegli(.evidenziatore) }
                tasto("Linea netta", stato.modo == .scrivi && stato.penna == .lineaNetta) { scegli(.lineaNetta) }
                tasto("Gomma", stato.modo == .gomma) { stato.modo = .gomma }
                tasto("Lazo", stato.modo == .lazo) { stato.modo = .lazo }
                Divider().frame(height: 24)
                switch stato.modo {
                case .scrivi:
                    ForEach(Array((stato.penna.eEvidenziatore ? palliniEvidenziatore : pallini).enumerated()), id: \.offset) { _, c in
                        Button { colora(c) } label: {
                            Circle().fill(Color(.sRGB, red: c.r, green: c.g, blue: c.b)).frame(width: 26, height: 26)
                                .overlay(Circle().stroke(Color.primary, lineWidth: stato.colore == c ? 3 : 0))
                        }
                    }
                    ColorPicker("", selection: coloreLibero, supportsOpacity: false).labelsHidden()
                    Slider(value: Binding(get: { stato.spessore }, set: { stato.spessore = $0 }),
                           in: stato.penna.eEvidenziatore ? 4...34 : 0.5...40).frame(width: 160)
                    Text(String(format: "%.1f", stato.spessore)).monospacedDigit()
                case .gomma:
                    Toggle("Tratto intero", isOn: $stato.gommaIntera).toggleStyle(.button)
                    Slider(value: $stato.dimensioneGomma, in: 8...60).frame(width: 160)
                case .lazo:
                    Text("Cerchia, poi trascina (angolo in basso a destra: ridimensiona)").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14).padding(.bottom, 8)
        }
    }

    private func tasto(_ nome: String, _ attivo: Bool, _ azione: @escaping () -> Void) -> some View {
        Button(action: azione) {
            Text(nome).font(.subheadline.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 6)
                .background(attivo ? Color.accentColor : Color.gray.opacity(0.15), in: Capsule())
                .foregroundStyle(attivo ? Color.white : Color.primary)
        }
    }

    private func scegli(_ p: Penna) { stato.penna = p; stato.modo = .scrivi }

    private func colora(_ c: Colore) {
        if stato.penna.eEvidenziatore { stato.coloreEvidenziatore = c } else { stato.coloreInchiostro = c }
    }

    private var coloreLibero: Binding<Color> {
        Binding(get: { Color(.sRGB, red: stato.colore.r, green: stato.colore.g, blue: stato.colore.b) }, set: { nuovo in
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            UIColor(nuovo).getRed(&r, green: &g, blue: &b, alpha: &a)
            colora(Colore(r: r, g: g, b: b))
        })
    }
}

private struct Regolazioni: View {
    @ObservedObject var stato: Stato

    var body: some View {
        Form {
            Section("Stilografica") {
                cursore("Effetto velocità", $stato.parametri.velocita, 0...0.8)
                cursore("Effetto inclinazione", $stato.parametri.inclinazione, 0...1)
                cursore("Punte sottili", $stato.parametri.punte, 0...0.9)
                cursore("Lunghezza punte", $stato.parametri.lunghezzaPunte, 1...12)
            }
            Section("Evidenziatori") {
                cursore("Intensità pastello", $stato.parametri.opacitaPastello, 0.2...1)
                cursore("Intensità linea netta", $stato.parametri.opacitaLinea, 0.2...1)
            }
            Section("Penna") {
                Toggle("Anticipo della punta", isOn: $stato.anticipo)
                Toggle("Scrivi anche col dito", isOn: $stato.dito)
            }
            Button("Applica ai tratti già scritti") { stato.ricalcola() }
            Button("Valori di partenza") { stato.parametri = Parametri() }
        }
        .frame(width: 360, height: 620)
    }

    private func cursore(_ nome: String, _ v: Binding<Double>, _ r: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading) {
            Text("\(nome): \(String(format: "%.2f", v.wrappedValue))").font(.footnote)
            Slider(value: v, in: r)
        }
    }
}

struct Condivisione: Identifiable {
    let id = UUID()
    let files: [URL]
}

private struct Foglietto: UIViewControllerRepresentable {
    let files: [URL]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: files, applicationActivities: nil) }
    func updateUIViewController(_ c: UIActivityViewController, context: Context) {}
}
