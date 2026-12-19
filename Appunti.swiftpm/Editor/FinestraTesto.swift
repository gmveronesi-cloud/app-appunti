// Finestra di scrittura del testo: nostra tastiera + selettore della dimensione del carattere
import SwiftUI

struct FinestraTesto: View {
    let salva: (String, CGFloat) -> Void
    let annulla: () -> Void
    @StateObject private var campo: AptCampoControllo
    @State private var corpo: Double

    init(testo: String, corpo: CGFloat, salva: @escaping (String, CGFloat) -> Void, annulla: @escaping () -> Void) {
        _campo = StateObject(wrappedValue: AptCampoControllo(testo: testo))
        _corpo = State(initialValue: Double(min(max(corpo, 8), 96)))
        self.salva = salva
        self.annulla = annulla
    }

    var body: some View {
        // A tutto schermo: in alto annulla / titolo / salva, campo e dimensione; in basso la tastiera
        VStack(spacing: 0) {
            ZStack {
                Text("Testo").font(.headline)
                HStack {
                    Button("Annulla") { annulla() }
                    Spacer()
                    Button("Salva") { salva(campo.testo, CGFloat(corpo)) }.fontWeight(.semibold)
                }
                .modifier(EvitaControlliFinestra())
            }
            .font(.system(size: 19))
            .padding(.horizontal, 20)
            .frame(height: 60)
            AptLinea()
            AptCampoVivo(controllo: campo, corpo: CGFloat(min(max(corpo, 12), 30)), multiriga: true)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(height: 190)
                .background(RoundedRectangle(cornerRadius: AptTema.raggioS, style: .continuous).fill(AptTema.scrivania))
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 12)
            HStack(spacing: 12) {
                Image(systemName: "textformat.size").foregroundColor(.secondary)
                Button { corpo = max(8, corpo.rounded() - 1) } label: {
                    Image(systemName: "minus.circle.fill").font(.title2)
                }
                Slider(value: $corpo, in: 8...96, step: 1)
                Button { corpo = min(96, corpo.rounded() + 1) } label: {
                    Image(systemName: "plus.circle.fill").font(.title2)
                }
                Text("\(Int(corpo.rounded()))")
                    .font(.system(size: 17, weight: .semibold).monospacedDigit())
                    .frame(width: 36, alignment: .trailing)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)
            Spacer(minLength: 0)
            AptTastiera(testo: $campo.testo, tutto: .constant(true), titoloInvio: "A capo", autoMaiuscola: true,
                        multiriga: true, controllo: campo, onInvio: { salva(campo.testo, CGFloat(corpo)) })
        }
        .background(AptTema.carta.ignoresSafeArea())
        .ignoresSafeArea(.keyboard)
    }
}
