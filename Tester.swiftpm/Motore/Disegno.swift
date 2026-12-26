// Operazioni sui tratti (gomma, lazo) e disegno in PDF. Niente UIKit: si prova anche su Mac.
import Foundation
import CoreGraphics

enum Disegno {
    static func colorePagina(_ c: Colore, _ a: Double) -> CGColor {
        CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, components: [CGFloat(c.r), CGFloat(c.g), CGFloat(c.b), CGFloat(a)])!
    }

    /// Disegna in un contesto con l'origine in alto a sinistra.
    static func disegna(_ tratti: [Tratto], foglio: Foglio, in ctx: CGContext) {
        func riempi(_ poligoni: [Poligono]) {
            ctx.beginPath()
            for p in poligoni { ctx.addLines(between: p); ctx.closePath() }
            ctx.fillPath(using: .winding)
        }
        ctx.setFillColor(colorePagina(Colore(r: 0.72, g: 0.78, b: 0.86), 1))
        riempi(Geometria.foglio(foglio))
        for t in tratti {
            ctx.saveGState()
            ctx.setBlendMode(t.penna.eEvidenziatore ? .multiply : .normal)
            ctx.setFillColor(colorePagina(t.colore, t.opacita))
            riempi(Geometria.forma(t))
            ctx.restoreGState()
        }
    }

    static func pdf(_ tratti: [Tratto], foglio: Foglio) -> Data {
        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: dimensionePagina)
        guard let consumer = CGDataConsumer(data: data), let ctx = CGContext(consumer: consumer, mediaBox: &box, nil) else { return Data() }
        ctx.beginPDFPage(nil)
        ctx.translateBy(x: 0, y: box.height)
        ctx.scaleBy(x: 1, y: -1)
        disegna(tratti, foglio: foglio, in: ctx)
        ctx.endPDFPage()
        ctx.closePDF()
        return data as Data
    }

    // MARK: gomma

    /// Aggiunge campioni intermedi perché la gomma possa tagliare anche i tratti veloci.
    private static func infittiti(_ c: [Campione]) -> [Campione] {
        guard var prima = c.first else { return [] }
        var out = [prima]
        for d in c.dropFirst() {
            let n = max(1, Int(ceil(hypot(d.x - prima.x, d.y - prima.y) / 1.0)))
            for k in 1...n {
                let u = Double(k) / Double(n)
                var m = d
                m.x = prima.x + (d.x - prima.x) * u
                m.y = prima.y + (d.y - prima.y) * u
                m.t = prima.t + (d.t - prima.t) * u
                m.v = prima.v + (d.v - prima.v) * u
                m.alt = prima.alt + (d.alt - prima.alt) * u
                out.append(m)
            }
            prima = d
        }
        return out
    }

    /// nil = il tratto non è toccato. Altrimenti i pezzi che restano (vuoto = cancellato).
    static func cancella(_ t: Tratto, in p: CGPoint, raggio: Double, intero: Bool) -> [Tratto]? {
        let soglia = raggio + t.spessore / 2
        let punti = infittiti(t.campioni)
        func dentro(_ c: Campione) -> Bool { hypot(c.x - Double(p.x), c.y - Double(p.y)) <= soglia }
        guard punti.contains(where: dentro) else { return nil }
        if intero { return [] }
        var pezzi: [Tratto] = []
        var corrente: [Campione] = []
        var tagliatoPrima = false
        func chiudi(tagliatoDopo: Bool) {
            if corrente.count > 1 {
                var n = t
                n.id = UUID()
                n.campioni = corrente
                n.puntaInizio = tagliatoPrima ? false : t.puntaInizio
                n.puntaFine = tagliatoDopo ? false : t.puntaFine
                pezzi.append(n)
            }
            corrente = []
        }
        for c in punti {
            if dentro(c) {
                chiudi(tagliatoDopo: true)
                tagliatoPrima = true
            } else {
                corrente.append(c)
            }
        }
        chiudi(tagliatoDopo: false)
        return pezzi
    }

    // MARK: lazo

    static func contiene(_ poligono: [CGPoint], _ p: CGPoint) -> Bool {
        guard poligono.count > 2 else { return false }
        var dentro = false
        var j = poligono.count - 1
        for i in 0..<poligono.count {
            let a = poligono[i], b = poligono[j]
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { dentro.toggle() }
            j = i
        }
        return dentro
    }

    static func selezionato(_ t: Tratto, _ lazo: [CGPoint]) -> Bool {
        guard !t.campioni.isEmpty else { return false }
        let n = t.campioni.filter { contiene(lazo, $0.p) }.count
        return n * 2 > t.campioni.count
    }

    static func riquadro(_ tratti: [Tratto]) -> CGRect {
        var r = CGRect.null
        for t in tratti {
            for c in t.campioni {
                r = r.union(CGRect(x: c.x - t.spessore / 2, y: c.y - t.spessore / 2, width: t.spessore, height: t.spessore))
            }
        }
        return r
    }

    /// Sposta e ingrandisce rispetto a un punto fisso; lo spessore non cambia.
    static func trasforma(_ t: Tratto, attorno o: CGPoint, scala: Double, spostamento d: CGPoint) -> Tratto {
        var n = t
        n.campioni = t.campioni.map { c in
            var m = c
            m.x = Double(o.x) + (c.x - Double(o.x)) * scala + Double(d.x)
            m.y = Double(o.y) + (c.y - Double(o.y)) * scala + Double(d.y)
            return m
        }
        return n
    }
}
