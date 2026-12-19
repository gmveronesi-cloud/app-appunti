// Tastiera nostra, tutta in SwiftUI (tasti grandi come quella di iPad).
// Due modi di scrittura:
// - campo VIVO (AptCampoVivo + AptCampoControllo): un vero campo di testo di UIKit, senza la tastiera di sistema, con cursore,
//   selezione, scorrimento e menu copia/incolla. La tastiera scrive nel punto del cursore. Tenendo premuto un tasto della tastiera
//   il cursore si sposta trascinando il dito (come il trackpad della tastiera di iPad). Usato da Rinomina e Testo.
// - campo FINTO (AptCampo): mostra il testo e si scrive sempre in fondo. Usato dalle ricerche.
import SwiftUI
import UIKit

private enum PaginaTastiera { case lettere, simboli }

/// Misure dei tasti (grandi, come la tastiera di iPad)
private enum MisureTastiera {
    static let altezza: CGFloat = 66
    static let spazio: CGFloat = 8
    static let carattere: CGFloat = 26
    static let lato: CGFloat = 112          // cancella, maiuscolo, «#+=»
    static let invio: CGFloat = 170
    static let nascondi: CGFloat = 90
}

private struct ChiaveTrackpad: EnvironmentKey { static let defaultValue = false }
private extension EnvironmentValues {
    /// Vero mentre si sposta il cursore tenendo premuto: i tasti si svuotano
    var aptTrackpad: Bool {
        get { self[ChiaveTrackpad.self] }
        set { self[ChiaveTrackpad.self] = newValue }
    }
}

// MARK: Aspetto dei tasti

private struct AspettoTasto: ViewModifier {
    var scuro = false
    var acceso = false
    var accento = false
    var premuto = false
    @Environment(\.aptTrackpad) private var trackpad

    func body(content: Content) -> some View {
        content
            .font(.system(size: MisureTastiera.carattere))
            .lineLimit(1)
            .frame(maxWidth: .infinity, minHeight: MisureTastiera.altezza)
            .foregroundStyle(trackpad ? Color.clear : primo)
            .background(RoundedRectangle(cornerRadius: AptTema.raggioS, style: .continuous).fill(sfondo))
            .shadow(color: AptTema.linea, radius: 0, x: 0, y: 1)
            .contentShape(Rectangle())
    }

    private var primo: Color {
        if accento { return AptTema.suAccento }
        if acceso { return AptTema.carta }
        return AptTema.testo
    }

    private var sfondo: Color {
        if accento { return premuto ? AptTema.accento.opacity(0.7) : AptTema.accento }
        if acceso { return AptTema.testo }
        if premuto { return AptTema.accentoTenue }
        return scuro ? AptTema.linea : AptTema.carta
    }
}

private struct StileTasto: ButtonStyle {
    var scuro = false
    var accento = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(AspettoTasto(scuro: scuro, accento: accento, premuto: configuration.isPressed))
    }
}

// Tasto che scrive al rilascio; tenendolo premuto (circa mezzo secondo) passa al «trackpad»: il dito trascina il cursore.
@MainActor private final class StatoTocco {
    var inizio: CGPoint?
    var ultimo: CGPoint = .zero
    var riferimento: CGPoint = .zero
    var attesa: Task<Void, Never>?
    var cursore = false
    var annullato = false
}

private struct TastoGesto<Contenuto: View>: View {
    var scuro = false
    var cursoreAbilitato = true
    let tocco: () -> Void
    /// Passi del cursore: (orizzontali, verticali)
    let sposta: (Int, Int) -> Void
    let modo: (Bool) -> Void
    @ViewBuilder let contenuto: () -> Contenuto
    @State private var premuto = false
    @State private var st = StatoTocco()

    private let passoX: CGFloat = 14
    private let passoY: CGFloat = 30

    var body: some View {
        contenuto()
            .modifier(AspettoTasto(scuro: scuro, premuto: premuto))
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .onChanged { v in
                        if st.inizio == nil {
                            st.inizio = v.startLocation
                            st.ultimo = v.startLocation
                            st.annullato = false
                            st.cursore = false
                            premuto = true
                            if cursoreAbilitato {
                                st.attesa = Task { @MainActor in
                                    try? await Task.sleep(nanoseconds: 450_000_000)
                                    if Task.isCancelled || st.annullato || st.inizio == nil { return }
                                    st.cursore = true
                                    st.riferimento = st.ultimo
                                    premuto = false
                                    modo(true)
                                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                }
                            }
                        }
                        st.ultimo = v.location
                        if st.cursore {
                            let dx = v.location.x - st.riferimento.x
                            let dy = v.location.y - st.riferimento.y
                            let px = Int((dx / passoX).rounded(.towardZero))
                            let py = Int((dy / passoY).rounded(.towardZero))
                            if px != 0 || py != 0 {
                                sposta(px, py)
                                st.riferimento.x += CGFloat(px) * passoX
                                st.riferimento.y += CGFloat(py) * passoY
                            }
                        } else if let i = st.inizio, hypot(v.location.x - i.x, v.location.y - i.y) > 16 {
                            st.annullato = true
                            st.attesa?.cancel()
                            premuto = false
                        }
                    }
                    .onEnded { _ in
                        st.attesa?.cancel()
                        if st.cursore {
                            modo(false)
                        } else if !st.annullato {
                            tocco()
                        }
                        st.inizio = nil
                        st.cursore = false
                        premuto = false
                    }
            )
            .onDisappear { st.attesa?.cancel() }
    }
}

// Cancella: tenendo premuto ripete
private struct TastoCancella: View {
    let azione: () -> Void
    @State private var ripeti: Task<Void, Never>?
    @State private var premuto = false

    var body: some View {
        Image(systemName: "delete.left")
            .modifier(AspettoTasto(scuro: true, premuto: premuto))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard ripeti == nil else { return }
                        premuto = true
                        azione()
                        ripeti = Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 450_000_000)
                            while !Task.isCancelled {
                                azione()
                                try? await Task.sleep(nanoseconds: 70_000_000)
                            }
                        }
                    }
                    .onEnded { _ in
                        ripeti?.cancel()
                        ripeti = nil
                        premuto = false
                    }
            )
            .onDisappear {
                ripeti?.cancel()
                ripeti = nil
            }
            .accessibilityLabel("Cancella")
    }
}

// MARK: Tastiera

struct AptTastiera: View {
    @Binding var testo: String
    /// true = il testo è «selezionato»: il primo tasto lo sostituisce tutto.
    @Binding var tutto: Bool
    var titoloInvio = "Fine"
    var autoMaiuscola = false
    /// true = il tasto grande scrive «a capo» invece di confermare (la conferma sta altrove)
    var multiriga = false
    /// Campo vivo: se c'è, si scrive nel punto del cursore e il cursore si sposta tenendo premuti i tasti
    var controllo: AptCampoControllo? = nil
    let onInvio: () -> Void
    var onNascondi: (() -> Void)? = nil

    @State private var cursoreAttivo = false
    @State private var pagina: PaginaTastiera = .lettere
    @State private var maiuscolo = false
    @State private var bloccato = false

    private let cifre = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
    private let riga1 = ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"]
    private let riga2 = ["a", "s", "d", "f", "g", "h", "j", "k", "l", "'"]
    private let riga3 = ["z", "x", "c", "v", "b", "n", "m", ",", ".", "-"]
    private let accenti = ["à", "è", "é", "ì", "ò", "ù"]
    private let sim1 = ["!", "?", ".", ",", ";", ":", "'", "\"", "(", ")"]
    private let sim2 = ["-", "_", "/", "\\", "@", "#", "&", "%", "+", "="]
    private let sim3 = ["*", "~", "€", "$", "<", ">", "[", "]", "{", "}"]

    var body: some View {
        VStack(spacing: MisureTastiera.spazio) {
            HStack(spacing: MisureTastiera.spazio) {
                riga(cifre)
                TastoCancella(azione: cancella).frame(width: MisureTastiera.lato)
            }
            if pagina == .lettere {
                riga(riga1).padding(.trailing, rientro)
                riga(riga2).padding(.trailing, rientro)
                HStack(spacing: MisureTastiera.spazio) {
                    tastoMaiuscolo.frame(width: MisureTastiera.lato)
                    riga(riga3)
                }
                fondoLettere
            } else {
                riga(sim1).padding(.trailing, rientro)
                riga(sim2).padding(.trailing, rientro)
                riga(sim3).padding(.trailing, rientro)
                fondoSimboli
            }
        }
        .environment(\.aptTrackpad, cursoreAttivo)
        .padding(8)
        .background(AptTema.scrivania.ignoresSafeArea(edges: .bottom))
        .onAppear {
            if autoMaiuscola && (testo.isEmpty || tutto) { maiuscolo = true }
        }
    }

    // MARK: Righe

    /// Spazio a destra delle righe sotto i numeri, allineate al tasto cancella
    private var rientro: CGFloat { MisureTastiera.lato + MisureTastiera.spazio }

    private func riga(_ t: [String]) -> some View {
        HStack(spacing: MisureTastiera.spazio) {
            ForEach(t, id: \.self) { k in tasto(k) }
        }
    }

    private func tasto(_ k: String) -> some View {
        TastoGesto(cursoreAbilitato: controllo != nil,
                   tocco: { scrivi(aspetto(k)) },
                   sposta: { controllo?.muovi(orizzontale: $0, verticale: $1) },
                   modo: { cursoreAttivo = $0 }) {
            Text(aspetto(k))
        }
    }

    private var tastoMaiuscolo: some View {
        Image(systemName: bloccato ? "capslock.fill" : (maiuscolo ? "shift.fill" : "shift"))
            .modifier(AspettoTasto(scuro: true, acceso: maiuscolo || bloccato))
            .onTapGesture(count: 2) {
                bloccato = true
                maiuscolo = true
            }
            .onTapGesture {
                if bloccato {
                    bloccato = false
                    maiuscolo = false
                } else {
                    maiuscolo.toggle()
                }
            }
            .accessibilityLabel("Maiuscolo")
    }

    private var fondoLettere: some View {
        HStack(spacing: MisureTastiera.spazio) {
            Button("#+=") { pagina = .simboli }
                .buttonStyle(StileTasto(scuro: true))
                .frame(width: MisureTastiera.lato)
            HStack(spacing: MisureTastiera.spazio) {
                ForEach(accenti, id: \.self) { k in tasto(k) }
            }
            spazio
            invio
            nascondi
        }
    }

    private var fondoSimboli: some View {
        HStack(spacing: MisureTastiera.spazio) {
            Button("abc") { pagina = .lettere }
                .buttonStyle(StileTasto(scuro: true))
                .frame(width: MisureTastiera.lato)
            spazio
            invio
            nascondi
        }
    }

    private var spazio: some View {
        TastoGesto(cursoreAbilitato: controllo != nil,
                   tocco: { scrivi(" ") },
                   sposta: { controllo?.muovi(orizzontale: $0, verticale: $1) },
                   modo: { cursoreAttivo = $0 }) {
            Text("spazio").font(.system(size: 18))
        }
    }

    private var invio: some View {
        Button(titoloInvio) {
            if multiriga { scrivi("\n") } else { onInvio() }
        }
            .buttonStyle(StileTasto(accento: true))
            .frame(width: MisureTastiera.invio)
    }

    @ViewBuilder private var nascondi: some View {
        if let chiudi = onNascondi {
            Button { chiudi() } label: { Image(systemName: "keyboard.chevron.compact.down") }
                .buttonStyle(StileTasto(scuro: true))
                .frame(width: MisureTastiera.nascondi)
                .accessibilityLabel("Nascondi la tastiera")
        }
    }

    // MARK: Logica

    private func aspetto(_ k: String) -> String {
        pagina == .lettere && (maiuscolo || bloccato) ? k.uppercased() : k
    }

    private func scrivi(_ s: String) {
        if let c = controllo {
            c.inserisci(s)
        } else {
            if tutto {
                testo = ""
                tutto = false
            }
            testo += s
        }
        if maiuscolo && !bloccato { maiuscolo = false }
        if s == "\n" && autoMaiuscola { maiuscolo = true }
    }

    private func cancella() {
        if let c = controllo {
            c.cancella()
        } else if tutto {
            testo = ""
            tutto = false
        } else if !testo.isEmpty {
            testo.removeLast()
        }
        if autoMaiuscola && testo.isEmpty { maiuscolo = true }
    }
}

// MARK: Campo di testo finto (si scrive con AptTastiera)

struct AptCampo: View {
    let testo: String
    var segnaposto = "Nome"
    var tutto = false
    var attivo = true
    var multiriga = false

    var body: some View {
        HStack(alignment: multiriga ? .bottom : .center, spacing: 0) {
            if testo.isEmpty {
                if attivo { AptCursore() }
                Text(segnaposto).foregroundStyle(AptTema.testo2).lineLimit(1)
            } else {
                // un «a capo» finale si vede come riga vuota: il cursore passa sulla riga nuova
                Text(multiriga && testo.hasSuffix("\n") ? testo + " " : testo)
                    .lineLimit(multiriga ? 4 : 1)
                    .truncationMode(.head)
                    .padding(.horizontal, tutto ? 3 : 0)
                    .background(tutto ? AptTema.accento.opacity(0.3) : Color.clear)
                if attivo && !tutto { AptCursore() }
            }
            Spacer(minLength: 0)
        }
    }
}

private struct AptCursore: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { ctx in
            Rectangle()
                .fill(AptTema.accento)
                .frame(width: 2, height: 22)
                .opacity(Int(ctx.date.timeIntervalSinceReferenceDate * 2) % 2 == 0 ? 1 : 0)
        }
        .frame(width: 2, height: 22)
    }
}

// MARK: Campo vivo (vero campo di testo UIKit, senza tastiera di sistema)

/// Tiene il campo e il suo testo: la tastiera nostra scrive qui, nel punto del cursore.
final class AptCampoControllo: ObservableObject {
    @Published var testo: String
    /// All'apertura il testo è tutto selezionato (il primo tasto lo sostituisce; un tocco toglie la selezione)
    let selezionaTutto: Bool
    weak var vista: UITextView?

    init(testo: String, selezionaTutto: Bool = true) {
        self.testo = testo
        self.selezionaTutto = selezionaTutto
    }

    private func sincronizza() {
        if let v = vista, v.text != testo { testo = v.text }
    }

    func inserisci(_ s: String) {
        guard let v = vista else { testo += s; return }
        if !v.isFirstResponder { v.becomeFirstResponder() }
        v.insertText(s)
        sincronizza()
        v.scrollRangeToVisible(v.selectedRange)
    }

    func cancella() {
        guard let v = vista else { if !testo.isEmpty { testo.removeLast() }; return }
        if !v.isFirstResponder { v.becomeFirstResponder() }
        v.deleteBackward()
        sincronizza()
        v.scrollRangeToVisible(v.selectedRange)
    }

    /// Sposta il cursore di qualche caratteri a destra/sinistra e di qualche righe in giù/su (toglie la selezione)
    func muovi(orizzontale: Int, verticale: Int) {
        guard let v = vista, let r = v.selectedTextRange, orizzontale != 0 || verticale != 0 else { return }
        var pos: UITextPosition = (orizzontale < 0 || (orizzontale == 0 && verticale < 0)) ? r.start : r.end
        if verticale != 0 {
            let dir: UITextLayoutDirection = verticale > 0 ? .down : .up
            if let n = v.position(from: pos, in: dir, offset: abs(verticale)) {
                pos = n
            } else {
                pos = verticale > 0 ? v.endOfDocument : v.beginningOfDocument
            }
        }
        if orizzontale != 0 {
            let a = v.offset(from: v.beginningOfDocument, to: pos)
            let tot = v.offset(from: v.beginningOfDocument, to: v.endOfDocument)
            let n = max(0, min(tot, a + orizzontale))
            if let p = v.position(from: v.beginningOfDocument, offset: n) { pos = p }
        }
        v.selectedTextRange = v.textRange(from: pos, to: pos)
        v.scrollRangeToVisible(v.selectedRange)
    }
}

struct AptCampoVivo: UIViewRepresentable {
    @ObservedObject var controllo: AptCampoControllo
    var corpo: CGFloat = 20
    var multiriga = false
    /// Invio da tastiera fisica in un campo a riga singola
    var onInvio: () -> Void = {}

    func makeCoordinator() -> Coordinatore { Coordinatore(self) }

    func makeUIView(context: Context) -> UITextView {
        let v = UITextView()
        v.delegate = context.coordinator
        v.backgroundColor = .clear
        v.textContainerInset = .zero
        v.textContainer.lineFragmentPadding = 0
        v.font = .systemFont(ofSize: corpo)
        v.textColor = UIColor(AptTema.testo)
        v.tintColor = UIColor(AptTema.accento)
        v.autocorrectionType = .no
        v.spellCheckingType = .no
        v.autocapitalizationType = .none
        v.smartQuotesType = .no
        v.smartDashesType = .no
        v.alwaysBounceVertical = false
        // Nessuna tastiera di sistema: scrive la nostra
        v.inputView = UIView(frame: .zero)
        v.inputAssistantItem.leadingBarButtonGroups = []
        v.inputAssistantItem.trailingBarButtonGroups = []
        v.text = controllo.testo
        controllo.vista = v
        let tutto = controllo.selezionaTutto
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak v] in
            guard let v else { return }
            v.becomeFirstResponder()
            if tutto {
                v.selectedTextRange = v.textRange(from: v.beginningOfDocument, to: v.endOfDocument)
            } else {
                v.selectedTextRange = v.textRange(from: v.endOfDocument, to: v.endOfDocument)
            }
        }
        return v
    }

    func updateUIView(_ v: UITextView, context: Context) {
        context.coordinator.genitore = self
        if v.font?.pointSize != corpo { v.font = .systemFont(ofSize: corpo) }
    }

    final class Coordinatore: NSObject, UITextViewDelegate {
        var genitore: AptCampoVivo
        init(_ g: AptCampoVivo) { genitore = g }

        func textViewDidChange(_ t: UITextView) {
            if genitore.controllo.testo != t.text { genitore.controllo.testo = t.text }
        }

        func textView(_ t: UITextView, shouldChangeTextIn range: NSRange, replacementText s: String) -> Bool {
            guard !genitore.multiriga, s.contains("\n") else { return true }
            if s == "\n" {
                genitore.onInvio()
            } else {
                // testo incollato su più righe in un campo a riga singola: le righe diventano spazi
                t.insertText(s.replacingOccurrences(of: "\n", with: " "))
            }
            return false
        }
    }
}

extension View {
    /// Foglio con la tastiera grande: largo come una pagina (iPadOS 18+) e alto `altezza`
    @ViewBuilder func dimensioneTastiera(_ altezza: CGFloat) -> some View {
        if #available(iOS 18.0, *) {
            self.presentationSizing(.page).presentationDetents([.height(altezza)])
        } else {
            self.presentationDetents([.height(altezza)])
        }
    }
}

// MARK: Finestra «Rinomina» con la nostra tastiera

struct AptRinomina: View {
    let titolo: String
    let salva: (String) -> Void
    let annulla: () -> Void
    let multiriga: Bool
    @StateObject private var campo: AptCampoControllo

    init(titolo: String, nome: String, multiriga: Bool = false, salva: @escaping (String) -> Void, annulla: @escaping () -> Void) {
        self.titolo = titolo
        self.multiriga = multiriga
        self.salva = salva
        self.annulla = annulla
        _campo = StateObject(wrappedValue: AptCampoControllo(testo: nome))
    }

    var body: some View {
        // A tutto schermo: in alto annulla / titolo / salva e il campo, in basso la tastiera
        VStack(spacing: 0) {
            ZStack {
                Text(titolo).font(.headline)
                HStack {
                    Button("Annulla") { annulla() }
                    Spacer()
                    Button("Salva") { salva(campo.testo) }.fontWeight(.semibold)
                }
                .modifier(EvitaControlliFinestra())
            }
            .font(.system(size: 19))
            .padding(.horizontal, 20)
            .frame(height: 60)
            AptLinea()
            AptCampoVivo(controllo: campo, corpo: 24, multiriga: multiriga, onInvio: { salva(campo.testo) })
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(height: multiriga ? 160 : 110)
                .background(RoundedRectangle(cornerRadius: AptTema.raggioS, style: .continuous).fill(AptTema.scrivania))
                .padding(.horizontal, 20)
                .padding(.top, 16)
            Spacer(minLength: 0)
            AptTastiera(testo: $campo.testo, tutto: .constant(true), titoloInvio: multiriga ? "A capo" : "Salva", autoMaiuscola: true,
                        multiriga: multiriga, controllo: campo, onInvio: { salva(campo.testo) })
        }
        .background(AptTema.carta.ignoresSafeArea())
        .ignoresSafeArea(.keyboard)
    }
}
