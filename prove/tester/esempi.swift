// Prova senza iPad: disegna tratti di esempio con il motore e salva PDF + PNG.
import Foundation
import CoreGraphics
import ImageIO

let cartella = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: cartella, withIntermediateDirectories: true)
let tratti = Esempi.tratti()
let inizio = Date()
let pdf = Disegno.pdf(tratti, foglio: .righe)
let ms = Date().timeIntervalSince(inizio) * 1000
try pdf.write(to: cartella.appendingPathComponent("esempio.pdf"))

let k: CGFloat = 3
let zona = CGSize(width: 595, height: 320)
let ctx = CGContext(data: nil, width: Int(zona.width * k), height: Int(zona.height * k), bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.setFillColor(CGColor(gray: 1, alpha: 1))
ctx.fill(CGRect(x: 0, y: 0, width: zona.width * k, height: zona.height * k))
ctx.translateBy(x: 0, y: zona.height * k)
ctx.scaleBy(x: k, y: -k)
Disegno.disegna(tratti, foglio: .righe, in: ctx)
let dest = CGImageDestinationCreateWithURL(cartella.appendingPathComponent("esempio.png") as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)

// Controlli di gomma e lazo
var errori: [String] = []
let riga = tratti[0]
let c = riga.campioni[riga.campioni.count / 2]
if let pezzi = Disegno.cancella(riga, in: c.p, raggio: 4, intero: false) {
    if pezzi.count < 2 { errori.append("gomma parziale: pezzi \(pezzi.count)") }
} else { errori.append("gomma parziale: non tocca") }
if Disegno.cancella(riga, in: c.p, raggio: 4, intero: true)?.isEmpty != true { errori.append("gomma intera") }
let tutto = [CGPoint(x: -10, y: -10), CGPoint(x: 700, y: -10), CGPoint(x: 700, y: 900), CGPoint(x: -10, y: 900)]
if !Disegno.selezionato(riga, tutto) { errori.append("lazo") }

print("tratti: \(tratti.count)  pdf: \(pdf.count) byte  \(String(format: "%.1f", ms)) ms")
print(errori.isEmpty ? "CONTROLLI OK" : "ERRORI: \(errori.joined(separator: ", "))")
