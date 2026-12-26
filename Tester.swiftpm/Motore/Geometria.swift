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

    /// Poligoni convessi la cui unione è il tratto.
    static func forma(_ t: Tratto) -> [Poligono] {
        let n = nodi(t)
        guard let primo = n.first else { return [] }
        if n.count == 1 { return [cerchio(primo.p, max(primo.r, 0.15))] }
        var out: [Poligono] = [cerchio(primo.p, primo.r)]
        var prima: (x: CGFloat, y: CGFloat)?
        for i in 0..<(n.count - 1) {
            let a = n[i], b = n[i + 1]
            let dx = b.p.x - a.p.x, dy = b.p.y - a.p.y
            let l = hypot(dx, dy)
            if l < 0.0001 { continue }
            let ux = dx / l, uy = dy / l
            // Giunto tondo solo dove la direzione cambia (meno triangoli)
            if let pr = prima, pr.x * ux + pr.y * uy < 0.995 { out.append(cerchio(a.p, a.r)) }
            prima = (ux, uy)
            let ax = -uy * CGFloat(a.r), ay = ux * CGFloat(a.r)
            let bx = -uy * CGFloat(b.r), by = ux * CGFloat(b.r)
            out.append([CGPoint(x: a.p.x + ax, y: a.p.y + ay), CGPoint(x: b.p.x + bx, y: b.p.y + by),
                        CGPoint(x: b.p.x - bx, y: b.p.y - by), CGPoint(x: a.p.x - ax, y: a.p.y - ay)])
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
