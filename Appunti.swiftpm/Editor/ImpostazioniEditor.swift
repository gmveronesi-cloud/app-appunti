// Impostazioni dell'Editor (ingranaggio): aspetto della barra e comportamento di dito e Pencil.
import SwiftUI

struct ImpostazioniEditor: View {
    @ObservedObject var model: NotesModel

    @AppStorage("posizioneBarra") private var modo = "fissa"
    @AppStorage("barraPos") private var pos = "alto"
    @AppStorage("barraOri") private var ori = "h"
    @AppStorage("barraGrande") private var grande = false
    @AppStorage("barraNomi") private var nomi = false
    @AppStorage("barraUndo") private var undoFissi = true
    @AppStorage("nitidezzaFile") private var nitidezza = "alta"
    @AppStorage("segnaliniTutti") private var segnaliniTutti = false
    @State private var chiediScarto = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Aspetto").font(AptTema.titoloMedio).foregroundColor(AptTema.testo)
                etichettato("Tema") { SelettoreAspetto() }

                AptLinea()
                Text("Barra strumenti").font(AptTema.titoloMedio).foregroundColor(AptTema.testo)

                Picker("Modalità", selection: $modo) {
                    Text("Fissa").tag("fissa")
                    Text("Flottante").tag("flottante")
                }
                .pickerStyle(.segmented)

                if modo == "fissa" {
                    etichettato("Posizione") {
                        Picker("Posizione", selection: $pos) {
                            Text("Alto").tag("alto")
                            Text("Basso").tag("basso")
                            Text("Sinistra").tag("sinistra")
                        }
                        .pickerStyle(.segmented)
                    }
                } else {
                    etichettato("Orientamento") {
                        Picker("Orientamento", selection: $ori) {
                            Text("Orizzontale").tag("h")
                            Text("Verticale").tag("v")
                        }
                        .pickerStyle(.segmented)
                    }
                }

                etichettato("Dimensione") {
                    Picker("Dimensione", selection: $grande) {
                        Text("Normale").tag(false)
                        Text("Grande").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
                Toggle("Mostra i nomi sotto le icone", isOn: $nomi)
                Toggle("Annulla e Ripeti nella barra", isOn: $undoFissi)

                comportamento
            }
            .padding(20)
        }
        .frame(width: 360, height: 560)
        .confirmationDialog("Scartare i tratti non salvati?", isPresented: $chiediScarto, titleVisibility: .visible) {
            Button("Scarta", role: .destructive) { model.discardUnsaved() }
            Button("Annulla", role: .cancel) {}
        }
    }

    /// Parte bassa, separata perché il compilatore non regge una vista unica così lunga
    @ViewBuilder private var comportamento: some View {
                AptLinea()
                Text("Comportamento").font(AptTema.titoloMedio).foregroundColor(AptTema.testo)

                etichettato("Dito sul foglio") {
                    Picker("Dito sul foglio", selection: $model.ditoDisegna) {
                        Text("Scorre").tag(false)
                        Text("Disegna").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
                etichettato("Salvataggio") {
                    Picker("Salvataggio", selection: $model.salvataggioAutomatico) {
                        Text("Automatico").tag(true)
                        Text("Manuale").tag(false)
                    }
                    .pickerStyle(.segmented)
                }
                etichettato("Nitidezza dei tratti nel file (altri lettori)") {
                    Picker("Nitidezza", selection: $nitidezza) {
                        Text("Alta (file più pesante)").tag("alta")
                        Text("Normale").tag("normale")
                    }
                    .pickerStyle(.segmented)
                }
                Toggle("Formato a segnalini per tutti i documenti", isOn: $segnaliniTutti)
                Text("Vale dalla prossima apertura di un file.")
                    .font(AptTema.dettaglio).foregroundStyle(AptTema.testo2)
                HStack { Text("Diagnosi (se l'app si chiude da sola)"); Spacer(); PulsanteDiagnosi() }
                Button("Scarta i tratti non salvati") { chiediScarto = true }
                    .buttonStyle(AptStileContorno(pericolo: true))
                Toggle("Tocco con due dita = annulla", isOn: $model.dueDitaAnnulla)
                Toggle("Tocco con un dito = cambia strumento", isOn: $model.toccoCambiaStrumento)
                if model.toccoCambiaStrumento { sceltaStrumentoTocco }
                Toggle("Rette e forme con la Pencil ferma", isOn: $model.formeFerma)
                HStack {
                    Text("Penna screenshot: dove va")
                    Spacer()
                    Picker("Penna screenshot", selection: $model.destinazioneCattura) {
                        ForEach(DestinazioneCattura.allCases) { Text($0.nome).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                }
                HStack {
                    Text("Doppio tocco sulla Pencil")
                    Spacer()
                    Picker("Doppio tocco sulla Pencil", selection: $model.doppioTocco) {
                        ForEach(DoppioTocco.allCases) { Text($0.nome).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                }
    }

    private func inchiostro(_ t: Strumento) -> Color? {
        switch t.tipo {
        case .penna, .evidenziatore, .matita: return Color(t.colore.ui)
        default: return nil
        }
    }

    private func bottoneTocco(_ t: Strumento) -> some View {
        let scelto: Bool = model.strumentoDelTocco == t.id
        let fondo: Color = scelto ? AptTema.accentoTenue : Color.clear
        let bordo: Color = scelto ? AptTema.accento : AptTema.linea
        let forma = RoundedRectangle(cornerRadius: 10)
        let icona = IconaSimbolo(nome: t.tipo.icona, corpo: 22, inchiostro: inchiostro(t))
        return Button { model.strumentoDelTocco = t.id } label: {
            icona
                .foregroundStyle(AptTema.testo)
                .frame(width: 44, height: 44)
                .background(forma.fill(fondo))
                .overlay(forma.stroke(bordo, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(t.tipo.nome)
    }

    /// Gli strumenti della barra in fila: si tocca quello da usare col tocco singolo (il Testo no: lì il tocco scrive)
    private var sceltaStrumentoTocco: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(model.strumenti.filter { $0.tipo != .testo }) { t in
                    bottoneTocco(t)
                }
            }
            .padding(1)
        }
    }

    private func etichettato<C: View>(_ titolo: String, @ViewBuilder _ contenuto: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(titolo).font(AptTema.dettaglio).foregroundStyle(AptTema.testo2)
            contenuto()
        }
    }
}
