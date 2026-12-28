// Selettore dei file da aprire: usato da «+» (nuova scheda) e dalla vista doppia (documento di un riquadro).
// In alto la ricerca; sotto una fascia scorrevole con i 7 file più recenti e un elenco a tendina:
// raccolte → cartelle → file (le tendine aperte sono ricordate fra un'apertura e l'altra).
// La tastiera è la nostra (AptTastiera), come nel resto dell'app.
import SwiftUI

/// Ricorda quali tendine (raccolte e cartelle) erano aperte nel selettore
enum AptSelettoreMemoria {
    private static let chiave = "selettoreTendineAperte"
    /// nil = mai salvato (primo uso)
    static func carica() -> Set<String>? {
        guard let a = UserDefaults.standard.array(forKey: chiave) as? [String] else { return nil }
        return Set(a)
    }
    static func salva(_ s: Set<String>) {
        UserDefaults.standard.set(Array(s), forKey: chiave)
    }
    /// Com'erano le tendine prima di «chiudi tutte» (nil = niente da riaprire)
    private static let chiavePrima = "selettoreTendinePrimaDiChiudere"
    static func caricaPrima() -> Set<String>? {
        guard let a = UserDefaults.standard.array(forKey: chiavePrima) as? [String] else { return nil }
        return Set(a)
    }
    static func salvaPrima(_ s: Set<String>?) {
        if let s { UserDefaults.standard.set(Array(s), forKey: chiavePrima) }
        else { UserDefaults.standard.removeObject(forKey: chiavePrima) }
    }
}

struct SelettoreDocumento: View {
    @EnvironmentObject var store: AptStore

    let titolo: String
    /// File già aperti in una scheda (solo per segnarli nell'elenco)
    let aperti: Set<String>
    let scegli: (AptDoc) -> Void
    let annulla: () -> Void
    /// Se c'è, si possono scegliere più file (nell'ordine in cui si toccano) e confermare con «Aggiungi»
    var scegliPiu: (([AptDoc]) -> Void)? = nil

    @State private var scelti: [AptDoc] = []
    @State private var testo = ""
    @State private var tastiera = false
    @State private var aperte: Set<String>? = AptSelettoreMemoria.carica()
    @State private var prima: Set<String>? = AptSelettoreMemoria.caricaPrima()
    /// Tutti i file, dal più recente: si carica a pezzi scorrendo (LazyVStack)
    @State private var recenti: [AptDoc] = []

    private var cerca: String { testo.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Una riga dell'elenco a tendina
    private struct Riga: Identifiable {
        enum Tipo { case raccolta, cartella, file(AptDoc) }
        let id: String
        let tipo: Tipo
        let nome: String
        let conteggio: Int
        let livello: Int
        let muta: Bool
        let haFigli: Bool
        let aperta: Bool
    }

    var body: some View {
        VStack(spacing: 0) {
            rigaAlta
            AptLinea()
            if cerca.isEmpty { corpo } else { risultati }
            if tastiera {
                AptTastiera(testo: $testo, tutto: .constant(false), titoloInvio: "Cerca",
                            onInvio: { tastiera = false },
                            onNascondi: { tastiera = false })
                    .padding(8)
            }
        }
        .background(AptTema.carta)
    }

    // MARK: Parte alta

    /// Titolo, ricerca e Annulla in una sola riga
    private var rigaAlta: some View {
        HStack(spacing: 10) {
            Text(titolo).font(AptTema.titoloMedio).foregroundColor(AptTema.testo).lineLimit(1)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(AptTema.testo2)
                AptCampo(testo: testo, segnaposto: "Cerca un file per nome", attivo: tastiera)
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture { tastiera = true }
                if !testo.isEmpty {
                    Button { testo = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(AptTema.testo2)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Cancella il testo")
                }
            }
            .padding(.horizontal, 12)
            .background(AptTema.sfondo, in: RoundedRectangle(cornerRadius: AptTema.raggioS, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AptTema.raggioS, style: .continuous)
                .stroke(tastiera ? AptTema.accento : AptTema.linea, lineWidth: 1))
            Button("Annulla", action: annulla).buttonStyle(AptStileSecondario())
            if let scegliPiu {
                Button("Aggiungi \(scelti.count)") { scegliPiu(scelti) }
                    .buttonStyle(AptStilePrimario())
                    .disabled(scelti.isEmpty)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    // MARK: Corpo: recenti + tendine

    private var corpo: some View {
        GeometryReader { geo in
            if geo.size.width >= 480 {
                HStack(spacing: 0) {
                    colonnaRecenti.frame(width: min(300, geo.size.width * 0.36))
                    AptLinea(verticale: true)
                    colonnaCartelle.frame(maxWidth: .infinity)
                }
            } else {
                VStack(spacing: 0) {
                    colonnaRecenti.frame(height: geo.size.height * 0.34)
                    AptLinea()
                    colonnaCartelle.frame(maxHeight: .infinity)
                }
            }
        }
    }

    /// Tutti i file dal più recente, senza limite di numero (caricati a mano a mano che si scorre)
    private var colonnaRecenti: some View {
        VStack(alignment: .leading, spacing: 0) {
            etichetta("Recenti", "clock")
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(recenti) { d in
                        RigaRecente(doc: d, aperto: aperti.contains(d.id), ordine: ordine(d)) { tocca(d) }
                    }
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 8)
            }
        }
        .task { recenti = store.recentiOrdinati() }
    }

    private var colonnaCartelle: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                etichetta("Cartelle", "folder")
                Button { comprimiORiapri() } label: {
                    Image(systemName: prima == nil ? "rectangle.compress.vertical" : "rectangle.expand.vertical")
                        .font(.system(size: 15))
                        .foregroundStyle(AptTema.accentoScuro)
                        .frame(width: 44, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(prima == nil ? "Chiudi tutte le cartelle" : "Riapri le cartelle com'erano")
            }
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(righe) { r in rigaAlbero(r) }
                }
                .padding(.bottom, 8)
            }
        }
    }

    private func etichetta(_ titolo: String, _ icona: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icona)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(AptTema.accentoTesto)
            Text(titolo)
                .font(.system(size: 12, weight: .semibold))
                .kerning(0.6)
                .textCase(.uppercase)
                .foregroundColor(AptTema.testo2)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .frame(height: 36)
    }

    // MARK: Elenco a tendina

    private func chiave(raccolta id: String) -> String { "r:" + id }
    private func chiave(cartella id: String, in contesto: String) -> String { "f:" + contesto + "|" + id }

    /// Tendine aperte; al primo uso sono aperte le raccolte di primo livello
    private var aperteOra: Set<String> {
        if let a = aperte { return a }
        return Set(store.meta.collections.map { chiave(raccolta: $0.id) })
    }

    private func imposta(_ s: Set<String>) {
        aperte = s
        AptSelettoreMemoria.salva(s)
    }

    private func alterna(_ k: String) {
        var s = aperteOra
        if s.contains(k) { s.remove(k) } else { s.insert(k) }
        imposta(s)
    }

    /// Chiude tutte le tendine ricordando com'erano; un secondo tocco le rimette come prima
    private func comprimiORiapri() {
        if let p = prima {
            imposta(p)
            prima = nil
            AptSelettoreMemoria.salvaPrima(nil)
        } else {
            let ora = aperteOra
            prima = ora
            AptSelettoreMemoria.salvaPrima(ora)
            imposta([])
        }
    }

    private var righe: [Riga] {
        let aperteSet = aperteOra
        var out: [Riga] = []

        func cartella(_ f: AptFolder, contesto: String, livello: Int) {
            let k = chiave(cartella: f.id, in: contesto)
            let figli = store.sortedFolders(f.children, parent: f.id)
            let docs = store.sortedDocs(f.docs, key: "docs:" + f.id)
            let open = aperteSet.contains(k)
            out.append(Riga(id: k, tipo: .cartella, nome: f.name, conteggio: f.docCount, livello: livello,
                            muta: false, haFigli: !figli.isEmpty || !docs.isEmpty, aperta: open))
            guard open else { return }
            for c in figli { cartella(c, contesto: contesto, livello: livello + 1) }
            for d in docs {
                out.append(Riga(id: k + "|" + d.id, tipo: .file(d), nome: d.name, conteggio: 0, livello: livello + 1,
                                muta: false, haFigli: false, aperta: false))
            }
        }

        func raccolta(_ c: AptCollection, livello: Int) {
            let k = chiave(raccolta: c.id)
            let cartelle = c.folderPaths.compactMap { store.folder($0) }
            let open = aperteSet.contains(k)
            out.append(Riga(id: k, tipo: .raccolta, nome: c.name, conteggio: store.docIDs(in: c).count, livello: livello,
                            muta: false, haFigli: !c.children.isEmpty || !cartelle.isEmpty, aperta: open))
            guard open else { return }
            for sc in c.children { raccolta(sc, livello: livello + 1) }
            for f in cartelle { cartella(f, contesto: c.id, livello: livello + 1) }
        }

        // cartelle di primo livello che non stanno in nessuna raccolta
        var inRaccolta = Set<String>()
        func raccogli(_ list: [AptCollection]) {
            for c in list { inRaccolta.formUnion(c.folderPaths); raccogli(c.children) }
        }
        raccogli(store.meta.collections)

        for c in store.meta.collections { raccolta(c, livello: 0) }

        let sciolte = store.sortedFolders(store.root.children, parent: "").filter { !inRaccolta.contains($0.id) }
        let docsRadice = store.sortedDocs(store.root.docs, key: "docs:")
        if !sciolte.isEmpty || !docsRadice.isEmpty {
            if store.meta.collections.isEmpty {
                for f in sciolte { cartella(f, contesto: "", livello: 0) }
                for d in docsRadice {
                    out.append(Riga(id: "root|" + d.id, tipo: .file(d), nome: d.name, conteggio: 0, livello: 0,
                                    muta: false, haFigli: false, aperta: false))
                }
            } else {
                let k = chiave(raccolta: "__senza")
                let open = aperteSet.contains(k)
                let tot = sciolte.reduce(0) { $0 + $1.docCount } + docsRadice.count
                out.append(Riga(id: k, tipo: .raccolta, nome: "Senza raccolta", conteggio: tot, livello: 0,
                                muta: true, haFigli: true, aperta: open))
                if open {
                    for f in sciolte { cartella(f, contesto: "", livello: 1) }
                    for d in docsRadice {
                        out.append(Riga(id: "root|" + d.id, tipo: .file(d), nome: d.name, conteggio: 0, livello: 1,
                                        muta: true, haFigli: false, aperta: false))
                    }
                }
            }
        }
        return out
    }

    @ViewBuilder private func rigaAlbero(_ r: Riga) -> some View {
        switch r.tipo {
        case .file(let d):
            RigaSelettore(doc: d, aperto: aperti.contains(d.id), mostraCartella: false,
                          rientro: 14 + CGFloat(min(r.livello, 6)) * 22 + 26, compatta: true, ordine: ordine(d)) { tocca(d) }
        case .raccolta, .cartella:
            let raccolta: Bool = { if case .raccolta = r.tipo { return true } else { return false } }()
            VStack(spacing: 0) {
                if raccolta { AptLinea() }
                Button { alterna(r.id) } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(AptTema.testo2)
                            .rotationEffect(.degrees(r.aperta ? 90 : 0))
                            .opacity(r.haFigli ? 1 : 0)
                            .frame(width: 16)
                        Image(systemName: raccolta ? "square.stack" : "folder")
                            .font(.system(size: 16))
                            .foregroundStyle(raccolta ? AptTema.accentoScuro : AptTema.accentoTesto)
                            .frame(width: 22)
                        Text(r.nome)
                            .font(raccolta ? AptTema.corpoForte : AptTema.corpo)
                            .foregroundColor(r.muta ? AptTema.testo2 : AptTema.testo)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text("\(r.conteggio)").font(AptTema.dettaglio).foregroundStyle(AptTema.testo2).monospacedDigit()
                    }
                    .padding(.leading, 14 + CGFloat(min(r.livello, 6)) * 22)
                    .padding(.trailing, 16)
                    .frame(height: raccolta ? 46 : 44)
                    .frame(maxWidth: .infinity)
                    .background(raccolta ? AptTema.sfondo : Color.clear)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(r.nome)
                .accessibilityValue(r.aperta ? "aperta" : "chiusa")
            }
        }
    }

    // MARK: Ricerca

    private var trovati: [AptDoc] {
        func norma(_ s: String) -> String { s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current) }
        let parole = norma(cerca).split(separator: " ").map(String.init)
        guard !parole.isEmpty else { return [] }
        return store.allDocs
            .filter { d in
                let tutto = norma(d.name + " " + d.folderPath)
                return parole.allSatisfy { tutto.contains($0) }
            }
            .sorted { store.ultimoUso($0) > store.ultimoUso($1) }
    }

    private var risultati: some View {
        let lista = trovati
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                etichetta(lista.isEmpty ? "Nessun risultato" : (lista.count == 1 ? "1 risultato" : "\(lista.count) risultati"), "magnifyingglass")
                ForEach(lista.prefix(80)) { d in riga(d, mostraCartella: true) }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 8)
        }
    }

    // MARK: Riga di un file

    private func riga(_ d: AptDoc, mostraCartella: Bool = false) -> some View {
        RigaSelettore(doc: d, aperto: aperti.contains(d.id), mostraCartella: mostraCartella, ordine: ordine(d)) { tocca(d) }
    }

    /// Posizione del file fra quelli scelti (nil = non scelto)
    private func ordine(_ d: AptDoc) -> Int? { scelti.firstIndex { $0.id == d.id }.map { $0 + 1 } }

    private func tocca(_ d: AptDoc) {
        tastiera = false
        guard scegliPiu != nil else { scegli(d); return }
        if let i = scelti.firstIndex(where: { $0.id == d.id }) { scelti.remove(at: i) } else { scelti.append(d) }
    }
}

/// Un file nell'elenco: miniatura della prima pagina, nome, pagine e data
private struct RigaSelettore: View {
    let doc: AptDoc
    let aperto: Bool
    let mostraCartella: Bool
    var rientro: CGFloat = 10
    var compatta: Bool = false
    var ordine: Int? = nil
    let tocco: () -> Void
    @State private var info: AptDocInfo?

    var body: some View {
        Button(action: tocco) {
            HStack(spacing: 10) {
                ZStack {
                    AptTema.sfondo
                    if let img = info?.image { Image(uiImage: img).resizable().scaledToFit() }
                }
                .frame(width: compatta ? 26 : 34, height: compatta ? 34 : 44)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(AptTema.linea, lineWidth: 1))
                VStack(alignment: .leading, spacing: 2) {
                    Text(doc.name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AptTema.testo)
                        .lineLimit(1)
                    Text(dettaglio)
                        .font(AptTema.dettaglio)
                        .foregroundStyle(AptTema.testo2)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if let ordine { SegnoScelta(numero: ordine) }
            }
            .padding(.leading, rientro)
            .padding(.trailing, 10)
            .frame(height: compatta ? 50 : 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .task(id: doc.id + "|\(doc.modDate.timeIntervalSince1970)") {
            info = await AptDocInfoLoader.load(doc)
        }
    }

    private var dettaglio: String {
        var parti: [String] = []
        if mostraCartella, !doc.folderPath.isEmpty { parti.append(doc.folderPath) }
        if let p = info?.pages { parti.append("\(p) pag") }
        parti.append(AptFormat.relative(doc.modDate))
        if aperto { parti.append("aperto") }
        return parti.joined(separator: " · ")
    }
}

/// Una riga sottile della colonna «Recenti»: miniatura, nome e quando
private struct RigaRecente: View {
    let doc: AptDoc
    let aperto: Bool
    var ordine: Int? = nil
    let tocco: () -> Void
    @State private var info: AptDocInfo?

    var body: some View {
        Button(action: tocco) {
            HStack(spacing: 10) {
                ZStack {
                    AptTema.sfondo
                    if let img = info?.image { Image(uiImage: img).resizable().scaledToFit() }
                }
                .frame(width: 22, height: 30)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(AptTema.linea, lineWidth: 1))
                VStack(alignment: .leading, spacing: 1) {
                    Text(doc.name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AptTema.testo)
                        .lineLimit(1)
                    Text(AptFormat.relative(doc.modDate) + (aperto ? " · aperto" : ""))
                        .font(.system(size: 12))
                        .foregroundStyle(aperto ? AptTema.accentoScuro : AptTema.testo2)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if let ordine { SegnoScelta(numero: ordine) }
            }
            .padding(.horizontal, 8)
            .frame(height: 42)
            .background(aperto ? AptTema.accentoTenue : Color.clear,
                        in: RoundedRectangle(cornerRadius: AptTema.raggioS, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .task(id: doc.id + "|\(doc.modDate.timeIntervalSince1970)") {
            info = await AptDocInfoLoader.load(doc)
        }
    }
}

/// Numero d'ordine accanto a un file scelto
private struct SegnoScelta: View {
    let numero: Int
    var body: some View {
        Text("\(numero)")
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(AptTema.suAccento)
            .frame(width: 22, height: 22)
            .background(AptTema.accento, in: Circle())
    }
}

extension View {
    /// Foglio alto e largo (come una pagina) per il selettore dei file
    @ViewBuilder func dimensioneSelettore() -> some View {
        if #available(iOS 18.0, *) {
            self.presentationSizing(.page).presentationDetents([.large])
        } else {
            self.presentationDetents([.large])
        }
    }
}
