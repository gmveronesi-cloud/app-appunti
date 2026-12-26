// Dati del motore. Solo Foundation/CoreGraphics: si compila anche su Mac per le prove.
import Foundation
import CoreGraphics

/// Un punto letto dalla Pencil (coordinate in punti pagina).
struct Campione: Codable, Equatable {
    var x: Double
    var y: Double
    var t: Double
    /// Velocità sullo schermo (punti/secondo), già filtrata: non dipende dallo zoom
    var v: Double
    /// Inclinazione: π/2 = Pencil verticale
    var alt: Double
    var azi: Double

    var p: CGPoint { CGPoint(x: x, y: y) }
}

enum Penna: String, Codable, CaseIterable {
    case sfera, stilografica, evidenziatore, lineaNetta

    var eEvidenziatore: Bool { self == .evidenziatore || self == .lineaNetta }
}

struct Colore: Codable, Equatable {
    var r: Double
    var g: Double
    var b: Double
}

/// Parametri regolabili (cursori nell'app o file di impostazioni importato).
struct Parametri: Codable, Equatable {
    /// 0...0.8: quanto il tratto si assottiglia andando veloce
    var velocita: Double = 0.45
    /// Velocità (punti schermo/s) sotto la quale il tratto è pieno e sopra la quale è al minimo
    var velocitaLenta: Double = 40
    var velocitaRapida: Double = 900
    /// 0...1: quanto conta l'inclinazione
    var inclinazione: Double = 0.35
    /// 0...0.9: assottigliamento di inizio e fine
    var punte: Double = 0.5
    /// Lunghezza della punta, in spessori
    var lunghezzaPunte: Double = 5
    /// Trasparenza dei due evidenziatori
    var opacitaPastello: Double = 0.82
    var opacitaLinea: Double = 0.45
}

struct Tratto: Codable, Equatable, Identifiable {
    var id = UUID()
    var penna: Penna
    var colore: Colore
    var spessore: Double
    var campioni: [Campione]
    var parametri: Parametri
    /// false sui capi creati dalla gomma: lì non si assottiglia
    var puntaInizio = true
    var puntaFine = true

    var opacita: Double {
        switch penna {
        case .evidenziatore: return parametri.opacitaPastello
        case .lineaNetta: return parametri.opacitaLinea
        default: return 1
        }
    }
}

enum Foglio: String, Codable, CaseIterable, Identifiable {
    case bianco = "Bianco", righe = "Righe", quadretti = "Quadretti", puntini = "Puntini"
    var id: String { rawValue }
}

let dimensionePagina = CGSize(width: 595, height: 842)
