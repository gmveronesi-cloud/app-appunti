// Tratti finti per le prove (simulatore e Mac).
import Foundation
import CoreGraphics

enum Esempi {
    static func tratto(_ penna: Penna, _ colore: Colore, _ spessore: Double, alt: Double = 0.9, n: Int = 90,
                       _ f: (Double) -> (Double, Double)) -> Tratto {
        var campioni: [Campione] = []
        var prima = f(0)
        for i in 0..<n {
            let u = Double(i) / Double(n - 1)
            let p = f(u)
            let v = hypot(p.0 - prima.0, p.1 - prima.1) * 2 * 120
            prima = p
            campioni.append(Campione(x: p.0, y: p.1, t: Double(i) / 120, v: v, alt: alt, azi: 0.8))
        }
        if campioni.count > 1 { campioni[0].v = campioni[1].v }
        return Tratto(penna: penna, colore: colore, spessore: spessore, campioni: campioni, parametri: Parametri())
    }

    static func tratti() -> [Tratto] {
        let nero = Colore(r: 0.11, g: 0.12, b: 0.15)
        let blu = Colore(r: 0.29, g: 0.56, b: 0.94)
        let giallo = Colore(r: 1, g: 0.76, b: 0.15)
        let verde = Colore(r: 0.45, g: 0.82, b: 0.32)
        // Occhielli tipo corsivo
        func corsivo(_ y: Double, _ x0: Double, _ passo: Double, _ h: Double) -> (Double) -> (Double, Double) {
            { u in
                let a = u * 2 * .pi * 7
                return (x0 + passo * a - h * 0.55 * sin(a), y - h * 0.5 * (1 - cos(a)))
            }
        }
        var out: [Tratto] = []
        out.append(tratto(.sfera, nero, 1.5, n: 260, corsivo(94, 40, 5, 14)))
        out.append(tratto(.stilografica, nero, 1.5, n: 260, corsivo(138, 40, 5, 14)))
        out.append(tratto(.stilografica, blu, 4, n: 200, corsivo(182, 40, 7, 26)))
        out.append(tratto(.evidenziatore, giallo, 16) { u in (40 + 250 * u, 90) })
        out.append(tratto(.lineaNetta, verde, 16) { u in (40 + 250 * u, 134) })
        // S grande e freccia
        out.append(tratto(.stilografica, nero, 8) { u in (380 + 160 * u, 130 + 60 * sin(u * 2 * .pi)) })
        out.append(tratto(.stilografica, nero, 2) { u in (60 + 180 * u, 240 + 20 * sin(u * .pi)) })
        out.append(tratto(.sfera, nero, 2, n: 12) { u in (228 + 12 * u, 232 + 8 * u) })
        out.append(tratto(.sfera, nero, 2, n: 12) { u in (240 - 14 * u, 240 + 9 * u) })
        // Incrocio di due evidenziatori
        out.append(tratto(.evidenziatore, giallo, 20) { u in (340 + 190 * u, 220 + 60 * u) })
        out.append(tratto(.evidenziatore, giallo, 20) { u in (340 + 190 * u, 280 - 60 * u) })
        return out
    }
}
