// Annulla e ripeti dei TRATTI, indipendente dallo strumento.
//
// Prima l'annulla dei tratti era quello di PencilKit: ricorda «come era la tela». Cambiando strumento i tratti vengono spostati
// fra la tela e gli strati sopra/sotto (vedi `ripartisci`), la tela non è più quella di prima e la cronologia andava azzerata.
//
// Ora ogni passo dice «questi tratti sono stati tolti, questi sono stati aggiunti», e ogni tratto è riconosciuto dalla sua
// «etichetta» (`ChiaveTratto`: data, forma, colore, posizione). Annullare = togliere i tratti aggiunti e rimettere quelli tolti,
// ovunque si trovino in quel momento. Il passo sta nella cronologia della pagina, insieme a quelli di immagini e testi,
// quindi l'ordine resta giusto. Il limite è solo numerico: `livelliPagina` passi per pagina, per qualsiasi strumento.
import UIKit
import PDFKit
import PencilKit

/// Etichetta di un tratto: due tratti uguali in tutto hanno la stessa etichetta
struct ChiaveTratto: Hashable {
    let data: Double
    let punti: Int
    let x0: Float, y0: Float, x1: Float, y1: Float
    let inchiostro: String
    let r: Float, g: Float, b: Float, a: Float
    let t: [Float]

    init(_ s: PKStroke) {
        data = s.path.creationDate.timeIntervalSinceReferenceDate
        punti = s.path.count
        if s.path.count > 0 {
            let p = s.path[0].location, q = s.path[s.path.count - 1].location
            x0 = Float(p.x); y0 = Float(p.y); x1 = Float(q.x); y1 = Float(q.y)
        } else { x0 = 0; y0 = 0; x1 = 0; y1 = 0 }
        inchiostro = s.ink.inkType.rawValue
        var rr: CGFloat = 0, gg: CGFloat = 0, bb: CGFloat = 0, aa: CGFloat = 0
        s.ink.color.getRed(&rr, green: &gg, blue: &bb, alpha: &aa)
        r = Float(rr); g = Float(gg); b = Float(bb); a = Float(aa)
        let m = s.transform
        t = [Float(m.a), Float(m.b), Float(m.c), Float(m.d), Float(m.tx), Float(m.ty)]
    }
}

/// Un passo di annulla dei tratti
final class VoceTratti {
    var rimossi: [PKStroke]
    var aggiunti: [PKStroke]
    init(rimossi: [PKStroke], aggiunti: [PKStroke]) { self.rimossi = rimossi; self.aggiunti = aggiunti }
}

extension NotesModel {
    /// Cosa è stato tolto e cosa aggiunto passando da `prima` a `dopo`
    func differenza(_ prima: [PKStroke], _ dopo: [PKStroke]) -> (rimossi: [PKStroke], aggiunti: [PKStroke]) {
        var conta: [ChiaveTratto: Int] = [:]
        for s in prima { conta[ChiaveTratto(s), default: 0] += 1 }
        for s in dopo { conta[ChiaveTratto(s), default: 0] -= 1 }
        var rimossi: [PKStroke] = [], aggiunti: [PKStroke] = []
        for s in prima {
            let k = ChiaveTratto(s)
            if let n = conta[k], n > 0 { rimossi.append(s); conta[k] = n - 1 }
        }
        for s in dopo {
            let k = ChiaveTratto(s)
            if let n = conta[k], n < 0 { aggiunti.append(s); conta[k] = n + 1 }
        }
        return (rimossi, aggiunti)
    }

    private func registraVoce(_ v: VoceTratti, pagina: PDFPage) {
        gestoreUndo(per: pagina).registerUndo(withTarget: self) { s in s.applicaVoce(v, pagina: pagina, indietro: true) }
    }

    /// Inizia l'uso di uno strumento sulla tela (un tratto, un passaggio di gomma): si fotografano i tratti com'erano
    func inizioUsoStrumento(_ tela: PKCanvasView) {
        guard let p = pagina(di: tela) else { return }
        ultimiTratti[p] = tuttiITratti(p)
        voceInCorso[p] = nil
    }

    /// La tela è cambiata per mano dell'utente (tratto nuovo, gomma): si registra la differenza
    func registraCambioTratti(_ pagina: PDFPage) {
        guard !applicandoTratti else { return }
        let ora = tuttiITratti(pagina)
        guard let prima = ultimiTratti[pagina] else { ultimiTratti[pagina] = ora; return }
        ultimiTratti[pagina] = ora
        let (rim, agg) = differenza(prima, ora)
        if rim.isEmpty && agg.isEmpty { return }
        if let v = voceInCorso[pagina] {
            // Stesso passaggio di gomma che continua: un solo passo di annulla
            for s in rim {
                if let i = v.aggiunti.firstIndex(where: { ChiaveTratto($0) == ChiaveTratto(s) }) { v.aggiunti.remove(at: i) } else { v.rimossi.append(s) }
            }
            for s in agg {
                if let i = v.rimossi.firstIndex(where: { ChiaveTratto($0) == ChiaveTratto(s) }) { v.rimossi.remove(at: i) } else { v.aggiunti.append(s) }
            }
        } else {
            let v = VoceTratti(rimossi: rim, aggiunti: agg)
            // Si resta «aperti» solo mentre lo strumento è in uso: PencilKit può avvisare del tratto DOPO la fine, e quel passo,
            // rimasto aperto, inghiottiva lo spostamento successivo (annullandolo spariva anche l'ultimo tratto scritto).
            if inizioUso != nil { voceInCorso[pagina] = v }
            registraVoce(v, pagina: pagina)
        }
    }

    /// Cambia il disegno della tela dal codice senza che risulti un tratto scritto a mano (l'annulla lo registra chi chiama)
    func imposta(_ disegno: PKDrawing, su tela: PKCanvasView) {
        let prima = caricando
        caricando = true
        tela.drawing = disegno
        caricando = prima
    }

    /// Modifica fatta dal lazo o dalle forme (la tela è già cambiata da `prima` a `dopo`, con `imposta`)
    func registraTratti(_ tela: PKCanvasView, da prima: PKDrawing, a dopo: PKDrawing) {
        guard let p = pagina(di: tela) else { return }
        let (rim, agg) = differenza(prima.strokes, dopo.strokes)
        voceInCorso[p] = nil
        if !(rim.isEmpty && agg.isEmpty) {
            registraVoce(VoceTratti(rimossi: rim, aggiunti: agg), pagina: p)
            segnaModificato(p)
        }
        ultimiTratti[p] = tuttiITratti(p)
    }

    /// Dopo aver messo sulla tela i tratti letti dal file, PencilKit a volte non li disegna finché non cambia qualcosa (bisognava
    /// scrivere e annullare). Si svuota e si rimette lo stesso disegno: subito dopo la comparsa e ancora un momento più tardi.
    func forzaDisegno(_ tela: PKCanvasView) {
        for ritardo in [0.15, 0.7] {
            DispatchQueue.main.asyncAfter(deadline: .now() + ritardo) { [weak self, weak tela] in
                guard let self, let tela, self.inizioUso == nil, !self.applicandoTratti, self.lazo?.stratoTratti == nil else { return }
                let disegno = tela.drawing
                guard !disegno.strokes.isEmpty else { return }
                self.imposta(PKDrawing(), su: tela)
                self.imposta(disegno, su: tela)
            }
        }
    }

    /// PencilKit a volte non ridisegna la tela dopo `drawing = …`: il tratto annullato resta visibile (o sparisce) finché non si fa
    /// un'altra azione, che lo ridisegna. Dopo un attimo si riassegna lo stesso disegno, come farebbe quell'azione, se nel frattempo
    /// non si è ricominciato a scrivere. (Ipotesi dai rapporti del 12/11: i dati dell'annulla sono giusti, è la vista che resta indietro.)
    func rinfrescaTela(_ tela: PKCanvasView) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self, weak tela] in
            guard let self, let tela, self.inizioUso == nil, !self.applicandoTratti else { return }
            self.applicandoTratti = true
            self.caricando = true
            tela.drawing = PKDrawing(strokes: tela.drawing.strokes)
            self.caricando = false
            self.applicandoTratti = false
        }
    }

    /// Annulla (`indietro`) o ripeti un passo: i tratti aggiunti si tolgono, quelli tolti si rimettono, in qualunque strato siano
    func applicaVoce(_ v: VoceTratti, pagina: PDFPage, indietro: Bool) {
        guard let tela = canvases[pagina] else { return }
        let inizio = CFAbsoluteTimeGetCurrent()
        let togli = indietro ? v.aggiunti : v.rimossi
        let metti = indietro ? v.rimossi : v.aggiunti
        applicandoTratti = true
        defer { applicandoTratti = false }

        var conta: [ChiaveTratto: Int] = [:]
        for s in togli { conta[ChiaveTratto(s), default: 0] += 1 }
        func filtra(_ a: [PKStroke]) -> [PKStroke] {
            if conta.isEmpty { return a }
            return a.filter { s in
                let k = ChiaveTratto(s)
                if let n = conta[k], n > 0 { conta[k] = n - 1; return false }
                return true
            }
        }
        let tratti = tela.drawing.strokes
        let sottoPrima = sotto[pagina] ?? [], sopraPrima = sopra[pagina] ?? []
        var inTela = filtra(tratti)
        let bassi = filtra(sottoPrima)
        let alti = filtra(sopraPrima)
        // I tratti rimessi tornano al loro posto nell'ordine (per data di creazione)
        for s in metti {
            let d = s.path.creationDate
            let i = inTela.firstIndex { $0.path.creationDate > d } ?? inTela.count
            inTela.insert(s, at: i)
        }
        // Rifare la tela di PencilKit è la parte lenta: si fa solo se i suoi tratti sono davvero cambiati
        let telaCambiata = !metti.isEmpty || inTela.count != tratti.count
        if telaCambiata {
            caricando = true
            tela.drawing = PKDrawing(strokes: inTela)
            caricando = false
            rinfrescaTela(tela)
        }
        // Gli strati sotto/sopra le immagini si ridisegnano (decodificando le foto) solo se un tratto è uscito da lì
        let stratiCambiati = bassi.count != sottoPrima.count || alti.count != sopraPrima.count
        sotto[pagina] = bassi
        sopra[pagina] = alti
        ripartisci(pagina, pulisciUndo: false, ridisegna: stratiCambiati)
        lazo?.deseleziona()
        ultimiTratti[pagina] = tuttiITratti(pagina)
        voceInCorso[pagina] = nil
        segnaModificato(pagina)
        gestoreUndo(per: pagina).registerUndo(withTarget: self) { s in s.applicaVoce(v, pagina: pagina, indietro: !indietro) }
        let durata = CFAbsoluteTimeGetCurrent() - inizio
        // Solo numeri: quanti tratti andavano tolti e quanti sono stati trovati (se non coincidono, l'etichetta del tratto non corrisponde)
        let nonTrovati = conta.values.reduce(0, +)
        Diagnostica.nota("annulla", "\(indietro ? "annulla" : "ripeti"): da togliere \(togli.count) (non trovati \(nonTrovati)), da rimettere \(metti.count), in tela \(tratti.count)→\(inTela.count), sotto \(bassi.count), sopra \(alti.count), tela rifatta \(telaCambiata ? "sì" : "no"), \(Int(durata * 1000)) ms")
        // PencilKit disegna in sottofondo: a volte la tela non si ridisegna finché non cambia di nuovo. Si chiede un ridisegno esplicito.
        DispatchQueue.main.async { [weak tela] in
            guard let tela else { return }
            tela.setNeedsDisplay()
            tela.layer.setNeedsDisplay()
            tela.subviews.forEach { $0.setNeedsDisplay(); $0.layer.setNeedsDisplay() }
        }
        if durata > 0.12 {
            Diagnostica.nota("annulla-lento", "\(Int(durata * 1000)) ms, \(inTela.count) tratti in tela, \(bassi.count) sotto, \(alti.count) sopra, tela rifatta \(telaCambiata ? "sì" : "no"), strati ridisegnati \(stratiCambiati ? "sì" : "no"), \((immagini[pagina] ?? []).count) immagini")
        }
    }

    // MARK: Delegato della tela

    func canvasViewDidBeginUsingTool(_ canvasView: PKCanvasView) {
        inizioUso = Date()
        inizioUsoStrumento(canvasView)
    }

    /// Divide i tratti delle pagine visibili secondo lo strumento attuale. Se si sta ancora disegnando, o il tratto è appena finito,
    /// si aspetta un attimo: rifare la tela mentre PencilKit completa l'ultimo tratto lo tagliava.
    func ripartisciVisibili() {
        lavoroRipartizione?.cancel()
        let attesa = 0.4 - Date().timeIntervalSince(fineUso)
        let inUso = inizioUso.map { Date().timeIntervalSince($0) < 5 } ?? false
        if inUso || attesa > 0 {
            let w = DispatchWorkItem { [weak self] in self?.ripartisciVisibili() }
            lavoroRipartizione = w
            DispatchQueue.main.asyncAfter(deadline: .now() + (inUso ? 0.4 : attesa + 0.05), execute: w)
            return
        }
        let visibili = Set(pdfView?.visiblePages ?? [])
        for p in canvases.keys where visibili.contains(p) { ripartisci(p, ridisegna: false) }
    }

    /// Finito il tratto o il passaggio di gomma: il passo di annulla è chiuso
    func canvasViewDidEndUsingTool(_ canvasView: PKCanvasView) {
        inizioUso = nil
        fineUso = Date()
        if let p = pagina(di: canvasView) { voceInCorso[p] = nil }
        // Stilografica con «Punta» o «Piattezza»: a tratto finito si rifanno le grandezze dei punti (TrattoStilografico)
        if let s = corrente, s.tipo == .penna, s.stile == .stilografica, s.piattezza > 0 || s.punta > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self, weak canvasView] in
                guard let self, let canvasView else { return }
                self.elaboraUltimoTratto(canvasView, s)
            }
        }
    }

    func elaboraUltimoTratto(_ t: PKCanvasView, _ s: Strumento) {
        let prima = t.drawing
        guard let ultimo = prima.strokes.last, ultimo.ink.inkType == .fountainPen,
              !stilografiaFatti.contains(ultimo.path.creationDate),
              let nuovo = TrattoStilografico.elabora(ultimo, piattezza: s.piattezza, punta: s.punta, k: t.fattoreRisoluzione)
        else { return }
        stilografiaFatti.insert(ultimo.path.creationDate)
        var d = prima
        d.strokes[d.strokes.count - 1] = nuovo
        imposta(d, su: t)
        registraTratti(t, da: prima, a: d)
        segnaModificato()
    }
}
