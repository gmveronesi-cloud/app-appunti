// L'UNICA formula del tratto: schermo e PDF usano gli stessi poligoni.
import Foundation
import CoreGraphics

typealias Poligono = [CGPoint]

enum Geometria {
    private struct Nodo {
        var p: CGPoint
        var r: Double
        var s: Double   // lunghezza percorsa
    }

    private static func morbido(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let u = min(1, max(0, (x - a) / max(b - a, 0.0001)))
        return u * u * (3 - 2 * u)
    }

    /// Spessore in un campione, senza le punte.
    static func larghezza(_ c: Campione, _ t: Tratto) -> Double {
        guard t.penna == .stilografica else { return t.spessore }
        let q = t.parametri
        let veloce = 1 - q.velocita * morbido(q.velocitaLenta, q.velocitaRapida, c.v)
        // Verticale = un po' più sottile, molto inclinata = più spessa
        let coricata = 1 - min(1, max(0, c.alt / (.pi / 2)))
        let incl = 1 + q.inclinazione * (coricata * 1.6 - 0.4)
        return t.spessore * veloce * incl * 1.15
    }

    /// Punto della curva di Catmull-Rom (centripeta semplificata): passa per tutti i campioni.
    private static func curva(_ p0: CGPoint, _ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint, _ u: CGFloat) -> CGPoint {
        func asse(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> CGFloat {
            let u2 = u * u, u3 = u2 * u
            let primo = 2 * b + (c - a) * u
            let secondo = (2 * a - 5 * b + 4 * c - d) * u2
            let terzo = (3 * b - a - 3 * c + d) * u3
            return 0.5 * (primo + secondo + terzo)
        }
        return CGPoint(x: asse(p0.x, p1.x, p2.x, p3.x), y: asse(p0.y, p1.y, p2.y, p3.y))
    }

    private static func nodi(_ t: Tratto) -> [Nodo] {
        let c = t.campioni
        guard let primo = c.first else { return [] }
        var out = [Nodo(p: primo.p, r: larghezza(primo, t) / 2, s: 0)]
        var s = 0.0
        for i in 0..<max(0, c.count - 1) {
            let a = c[max(0, i - 1)].p, b = c[i].p, d = c[i + 1].p, e = c[min(c.count - 1, i + 2)].p
            let lun = Double(hypot(d.x - b.x, d.y - b.y))
            if lun < 0.05 { continue }
            let passi = max(1, min(64, Int(ceil(lun / 0.7))))
            let r1 = larghezza(c[i], t) / 2, r2 = larghezza(c[i + 1], t) / 2
            for k in 1...passi {
                let u = Double(k) / Double(passi)
                let p = curva(a, b, d, e, CGFloat(u))
                let q = out[out.count - 1].p
                s += Double(hypot(p.x - q.x, p.y - q.y))
                out.append(Nodo(p: p, r: r1 + (r2 - r1) * u, s: s))
            }
        }
        if t.penna == .stilografica, t.parametri.punte > 0, out.count > 1 {
            // Punte: mai più lunghe di metà tratto, così i puntini e i trattini restano leggibili
            let lp = min(t.parametri.lunghezzaPunte * t.spessore, s / 2)
            if lp > 0.01 {
                for i in out.indices {
                    var f = 1.0
                    if t.puntaInizio { f *= 1 - t.parametri.punte * (1 - morbido(0, lp, out[i].s)) }
                    if t.puntaFine { f *= 1 - t.parametri.punte * (1 - morbido(0, lp, s - out[i].s)) }
                    out[i].r *= f
                }
            }
        }
        return out
    }

    /// Cerchio con lo stesso verso dei quadrilateri (così il riempimento "nonzero" li unisce).
    private static func cerchio(_ p: CGPoint, _ r: Double) -> Poligono {
        let n = max(10, min(32, Int(r * 5)))
        return (0..<n).map { i in
            let a = -2 * Double.pi * Double(i) / Double(n)
            return CGPoint(x: p.x + CGFloat(r * cos(a)), y: p.y + CGFloat(r * sin(a)))
        }
    }

    /// Inviluppo convesso, con lo stesso verso degli altri poligoni.
    private static func inviluppo(_ punti: [CGPoint]) -> Poligono {
        let p = punti.sorted { $0.x != $1.x ? $0.x < $1.x : $0.y < $1.y }
        func gira(_ o: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat { (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x) }
        func meta(_ v: [CGPoint]) -> [CGPoint] {
            var h: [CGPoint] = []
            for q in v {
                while h.count > 1, gira(h[h.count - 2], h[h.count - 1], q) >= 0 { h.removeLast() }
                h.append(q)
            }
            h.removeLast()
            return h
        }
        return meta(p) + meta(p.reversed())
    }

    /// Pennarello a punta piatta, orientata come la Pencil (come quello di Apple).
    private static func scalpello(_ t: Tratto) -> [Poligono] {
        let n = nodi(t)
        guard !n.isEmpty, let primo = t.campioni.first else { return [] }
        // L'angolo della punta è quello di inizio tratto: così il bordo resta pulito
        let a = primo.azi
        let lungo = CGPoint(x: cos(a) * t.spessore * 0.64, y: sin(a) * t.spessore * 0.64)
        let corto = CGPoint(x: -sin(a) * t.spessore * 0.2, y: cos(a) * t.spessore * 0.2)
        func punta(_ p: CGPoint) -> [CGPoint] {
            [(1.0, 1.0), (1.0, -1.0), (-1.0, -1.0), (-1.0, 1.0)].map { (i, j) in
                CGPoint(x: p.x + lungo.x * CGFloat(i) + corto.x * CGFloat(j), y: p.y + lungo.y * CGFloat(i) + corto.y * CGFloat(j))
            }
        }
        if n.count == 1 { return [inviluppo(punta(n[0].p))] }
        return (0..<(n.count - 1)).map { inviluppo(punta(n[$0].p) + punta(n[$0 + 1].p)) }
    }

    /// Poligoni convessi la cui unione è il tratto.
    static func forma(_ t: Tratto) -> [Poligono] {
        if t.penna == .evidenziatore { return scalpello(t) }
        let n = nodi(t)
        guard let primo = n.first else { return [] }
        if n.count == 1 { return [cerchio(primo.p, max(primo.r, 0.15))] }
        var out: [Poligono] = [cerchio(primo.p, primo.r)]
        // Direzione di ogni pezzetto (i pezzetti di lunghezza nulla si saltano)
        var pezzi: [(a: Nodo, b: Nodo, u: CGPoint, l: CGFloat)] = []
        for i in 0..<(n.count - 1) {
            let a = n[i], b = n[i + 1]
            let dx = b.p.x - a.p.x, dy = b.p.y - a.p.y
            let l = hypot(dx, dy)
            if l < 0.0001 { continue }
            pezzi.append((a, b, CGPoint(x: dx / l, y: dy / l), l))
        }
        // Dove la curva è dolce i due pezzetti condividono il bordo (niente fessure); dove è stretta, giunto tondo
        func dolce(_ i: Int) -> CGPoint? {
            guard i > 0, i < pezzi.count else { return nil }
            let p = pezzi[i - 1], q = pezzi[i]
            let cosv = p.u.x * q.u.x + p.u.y * q.u.y
            let meta = sqrt(max(0, (1 - cosv) / 2))
            guard cosv > 0.9, meta * CGFloat(q.a.r) < min(p.l, q.l) / 2 else { return nil }
            let x = p.u.x + q.u.x, y = p.u.y + q.u.y
            let m = hypot(x, y)
            return CGPoint(x: x / m, y: y / m)
        }
        for (i, pz) in pezzi.enumerated() {
            let inizio = dolce(i), fine = dolce(i + 1)
            if i > 0, inizio == nil { out.append(cerchio(pz.a.p, pz.a.r)) }
            let da = inizio ?? pz.u, db = fine ?? pz.u
            let ax = -da.y * CGFloat(pz.a.r), ay = da.x * CGFloat(pz.a.r)
            let bx = -db.y * CGFloat(pz.b.r), by = db.x * CGFloat(pz.b.r)
            out.append([CGPoint(x: pz.a.p.x + ax, y: pz.a.p.y + ay), CGPoint(x: pz.b.p.x + bx, y: pz.b.p.y + by),
                        CGPoint(x: pz.b.p.x - bx, y: pz.b.p.y - by), CGPoint(x: pz.a.p.x - ax, y: pz.a.p.y - ay)])
        }
        let ultimo = n[n.count - 1]
        out.append(cerchio(ultimo.p, ultimo.r))
        return out
    }

    /// Righe, quadretti, puntini: stessi poligoni per schermo e PDF.
    static func foglio(_ f: Foglio) -> [Poligono] {
        let w = dimensionePagina.width, h = dimensionePagina.height
        func rett(_ x: CGFloat, _ y: CGFloat, _ lw: CGFloat, _ lh: CGFloat) -> Poligono {
            [CGPoint(x: x, y: y), CGPoint(x: x + lw, y: y), CGPoint(x: x + lw, y: y + lh), CGPoint(x: x, y: y + lh)]
        }
        var out: [Poligono] = []
        switch f {
        case .bianco: break
        case .righe:
            for y in stride(from: CGFloat(72), to: h - 30, by: 22) { out.append(rett(0, y, w, 0.6)) }
        case .quadretti:
            for y in stride(from: CGFloat(14), to: h, by: 14.17) { out.append(rett(0, y, w, 0.5)) }
            for x in stride(from: CGFloat(14), to: w, by: 14.17) { out.append(rett(x, 0, 0.5, h)) }
        case .puntini:
            for y in stride(from: CGFloat(14), to: h, by: 14.17) {
                for x in stride(from: CGFloat(14), to: w, by: 14.17) { out.append(rett(x - 0.7, y - 0.7, 1.4, 1.4)) }
            }
        }
        return out
    }
}
