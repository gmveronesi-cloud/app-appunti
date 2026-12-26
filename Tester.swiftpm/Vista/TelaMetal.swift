// La tela del NOSTRO motore: Metal, disegno immediato a ogni evento della Pencil.
import SwiftUI
import UIKit
import Metal
import QuartzCore
import simd

private let sorgenteShader = """
#include <metal_stdlib>
using namespace metal;
struct U { float2 scala; float2 sposta; float2 vista; float4 colore; };
struct V { float4 pos [[position]]; };
vertex V vtx(uint i [[vertex_id]], const device float2 *p [[buffer(0)]], constant U &u [[buffer(1)]]) {
    float2 s = p[i] * u.scala + u.sposta;
    V o; o.pos = float4(s.x / u.vista.x * 2 - 1, 1 - s.y / u.vista.y * 2, 0, 1); return o;
}
fragment float4 frg(constant U &u [[buffer(1)]]) { return float4(u.colore.rgb * u.colore.a, u.colore.a); }
struct T { float4 pos [[position]]; float2 uv; };
vertex T vtxBase(uint i [[vertex_id]]) {
    float2 q = float2((i << 1) & 2, i & 2);
    T o; o.pos = float4(q * float2(2, -2) + float2(-1, 1), 0, 1); o.uv = q; return o;
}
fragment float4 frgBase(T in [[stage_in]], texture2d<float> t [[texture(0)]]) {
    constexpr sampler s(filter::nearest);
    return t.sample(s, in.uv);
}
"""

private struct Uniformi {
    var scala: SIMD2<Float>
    var sposta: SIMD2<Float>
    var vista: SIMD2<Float>
    var colore: SIMD4<Float>
}

private struct Rete {
    let buffer: MTLBuffer
    let vertici: Int
}

final class TelaNostra: UIView, UIGestureRecognizerDelegate {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metal: CAMetalLayer { layer as! CAMetalLayer }

    private let device = MTLCreateSystemDefaultDevice()!
    private lazy var coda = device.makeCommandQueue()!
    private var pNormale: MTLRenderPipelineState!
    private var pMoltiplica: MTLRenderPipelineState!
    private var pSoloStencil: MTLRenderPipelineState!
    private var pBase: MTLRenderPipelineState!
    private var sLibero: MTLDepthStencilState!
    private var sUnaVolta: MTLDepthStencilState!
    private var sAzzera: MTLDepthStencilState!
    private var msaa: MTLTexture?
    private var stencil: MTLTexture?
    private var base: MTLTexture?
    private var baseValida = false
    private var reti: [UUID: Rete] = [:]
    private var reteFoglio: (Foglio, Rete?)?

    let stato: Stato
    // Vista: punti schermo = punti pagina * zoom + origine
    private var zoom: CGFloat = 1
    private var origine = CGPoint.zero
    private var misuraPrecedente = CGSize.zero

    // Scrittura in corso
    private var tocco: UITouch?
    private var inCorso: Tratto?
    private var previsti: [Campione] = []
    private var daCorreggere: [NSNumber: Int] = [:]
    private var ultimo: (p: CGPoint, t: TimeInterval, v: Double)?
    private var lazo: [CGPoint] = []
    private var trascina: (inizio: CGPoint, originali: [Tratto], riquadro: CGRect, ridimensiona: Bool)?
    private var gommaPrima: [Tratto]?
    private var gommaPunto: CGPoint?
    private var ditaGesto: [UIGestureRecognizer] = []

    init(stato: Stato) {
        self.stato = stato
        super.init(frame: .zero)
        backgroundColor = UIColor(white: 0.9, alpha: 1)
        isMultipleTouchEnabled = true
        metal.device = device
        metal.pixelFormat = .bgra8Unorm
        metal.framebufferOnly = true
        metal.maximumDrawableCount = 2
        metal.isOpaque = true
        prepara()
        gesti()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func prepara() {
        let lib = try! device.makeLibrary(source: sorgenteShader, options: nil)
        func pipeline(_ v: String, _ f: String, _ configura: (MTLRenderPipelineColorAttachmentDescriptor) -> Void) -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = lib.makeFunction(name: v)
            d.fragmentFunction = lib.makeFunction(name: f)
            d.rasterSampleCount = 4
            d.stencilAttachmentPixelFormat = .stencil8
            d.colorAttachments[0].pixelFormat = .bgra8Unorm
            configura(d.colorAttachments[0])
            return try! device.makeRenderPipelineState(descriptor: d)
        }
        pNormale = pipeline("vtx", "frg") { a in
            a.isBlendingEnabled = true
            a.sourceRGBBlendFactor = .one
            a.destinationRGBBlendFactor = .oneMinusSourceAlpha
        }
        // Come «moltiplica» nel PDF: il nero sotto resta nero
        pMoltiplica = pipeline("vtx", "frg") { a in
            a.isBlendingEnabled = true
            a.sourceRGBBlendFactor = .destinationColor
            a.destinationRGBBlendFactor = .oneMinusSourceAlpha
        }
        pSoloStencil = pipeline("vtx", "frg") { $0.writeMask = [] }
        pBase = pipeline("vtxBase", "frgBase") { _ in }

        func stato(_ confronto: MTLCompareFunction, _ scrivi: MTLStencilOperation) -> MTLDepthStencilState {
            let s = MTLStencilDescriptor()
            s.stencilCompareFunction = confronto
            s.depthStencilPassOperation = scrivi
            let d = MTLDepthStencilDescriptor()
            d.frontFaceStencil = s
            d.backFaceStencil = s
            return device.makeDepthStencilState(descriptor: d)!
        }
        sLibero = stato(.always, .keep)
        sUnaVolta = stato(.notEqual, .replace)   // ogni pixel dell'evidenziatore una sola volta
        sAzzera = stato(.always, .zero)
    }

    // MARK: misure

    override func layoutSubviews() {
        super.layoutSubviews()
        let s = window?.screen.scale ?? 2
        let px = CGSize(width: max(1, bounds.width * s), height: max(1, bounds.height * s))
        guard px != misuraPrecedente else { return }
        misuraPrecedente = px
        contentScaleFactor = s
        metal.contentsScale = s
        metal.drawableSize = px
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: Int(px.width), height: Int(px.height), mipmapped: false)
        d.textureType = .type2DMultisample
        d.sampleCount = 4
        d.usage = .renderTarget
        d.storageMode = .memoryless
        msaa = device.makeTexture(descriptor: d)
        d.pixelFormat = .stencil8
        stencil = device.makeTexture(descriptor: d)
        let b = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: Int(px.width), height: Int(px.height), mipmapped: false)
        b.usage = [.renderTarget, .shaderRead]
        b.storageMode = .private
        base = device.makeTexture(descriptor: b)
        adattaPagina()
    }

    func adattaPagina() {
        guard bounds.width > 0 else { return }
        zoom = (bounds.width - 16) / dimensionePagina.width
        origine = CGPoint(x: 8, y: 8)
        ridisegnaTutto()
    }

    func ridisegnaTutto() {
        baseValida = false
        disegnaOra()
    }

    /// I tratti sono cambiati (annulla, cancella tutto, impostazioni importate).
    func contenutoCambiato() {
        reti.removeAll()
        ridisegnaTutto()
    }

    // MARK: disegno

    private func rete(_ poligoni: [Poligono]) -> Rete? {
        var v: [SIMD2<Float>] = []
        v.reserveCapacity(poligoni.reduce(0) { $0 + max(0, $1.count - 2) * 3 })
        for p in poligoni where p.count > 2 {
            let o = SIMD2<Float>(Float(p[0].x), Float(p[0].y))
            for i in 1..<(p.count - 1) {
                v.append(o)
                v.append(SIMD2<Float>(Float(p[i].x), Float(p[i].y)))
                v.append(SIMD2<Float>(Float(p[i + 1].x), Float(p[i + 1].y)))
            }
        }
        guard !v.isEmpty, let b = device.makeBuffer(bytes: v, length: v.count * MemoryLayout<SIMD2<Float>>.stride, options: .storageModeShared) else { return nil }
        return Rete(buffer: b, vertici: v.count)
    }

    private func uniformi(_ c: Colore, _ a: Double) -> Uniformi {
        let s = contentScaleFactor
        return Uniformi(scala: SIMD2(repeating: Float(zoom * s)), sposta: SIMD2(Float(origine.x * s), Float(origine.y * s)),
                        vista: SIMD2(Float(metal.drawableSize.width), Float(metal.drawableSize.height)),
                        colore: SIMD4(Float(c.r), Float(c.g), Float(c.b), Float(a)))
    }

    private func disegnaRete(_ r: Rete, _ u: Uniformi, _ enc: MTLRenderCommandEncoder) {
        var u = u
        enc.setVertexBuffer(r.buffer, offset: 0, index: 0)
        enc.setVertexBytes(&u, length: MemoryLayout<Uniformi>.stride, index: 1)
        enc.setFragmentBytes(&u, length: MemoryLayout<Uniformi>.stride, index: 1)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: r.vertici)
    }

    private func disegnaTratto(_ t: Tratto, _ r: Rete, _ enc: MTLRenderCommandEncoder) {
        let u = uniformi(t.colore, t.opacita)
        if t.penna.eEvidenziatore {
            enc.setRenderPipelineState(pMoltiplica)
            enc.setDepthStencilState(sUnaVolta)
            enc.setStencilReferenceValue(1)
            disegnaRete(r, u, enc)
            enc.setRenderPipelineState(pSoloStencil)
            enc.setDepthStencilState(sAzzera)
            disegnaRete(r, u, enc)
        } else {
            enc.setRenderPipelineState(pNormale)
            enc.setDepthStencilState(sLibero)
            disegnaRete(r, u, enc)
        }
    }

    private func passata(_ destinazione: MTLTexture) -> MTLRenderPassDescriptor {
        let p = MTLRenderPassDescriptor()
        p.colorAttachments[0].texture = msaa
        p.colorAttachments[0].resolveTexture = destinazione
        p.colorAttachments[0].loadAction = .clear
        p.colorAttachments[0].clearColor = MTLClearColor(red: 0.9, green: 0.9, blue: 0.9, alpha: 1)
        p.colorAttachments[0].storeAction = .multisampleResolve
        p.stencilAttachment.texture = stencil
        p.stencilAttachment.loadAction = .clear
        p.stencilAttachment.storeAction = .dontCare
        return p
    }

    private func ricreaBase(_ cb: MTLCommandBuffer) {
        guard let base, let enc = cb.makeRenderCommandEncoder(descriptor: passata(base)) else { return }
        // Foglio bianco e righe
        let w = dimensionePagina.width, h = dimensionePagina.height
        if let pagina = rete([[CGPoint.zero, CGPoint(x: w, y: 0), CGPoint(x: w, y: h), CGPoint(x: 0, y: h)]]) {
            enc.setRenderPipelineState(pNormale)
            enc.setDepthStencilState(sLibero)
            disegnaRete(pagina, uniformi(Colore(r: 1, g: 1, b: 1), 1), enc)
            if reteFoglio?.0 != stato.foglio { reteFoglio = (stato.foglio, rete(Geometria.foglio(stato.foglio))) }
            if let f = reteFoglio?.1 { disegnaRete(f, uniformi(Colore(r: 0.72, g: 0.78, b: 0.86), 1), enc) }
        }
        for t in stato.tratti {
            if reti[t.id] == nil { reti[t.id] = rete(Geometria.forma(t)) }
            if let r = reti[t.id] { disegnaTratto(t, r, enc) }
        }
        enc.endEncoding()
        baseValida = true
    }

    private func disegnaOra(istante: TimeInterval? = nil) {
        guard msaa != nil, base != nil, window != nil, let drawable = metal.nextDrawable(), let cb = coda.makeCommandBuffer() else { return }
        let inizio = CACurrentMediaTime()
        if !baseValida { ricreaBase(cb) }
        guard let enc = cb.makeRenderCommandEncoder(descriptor: passata(drawable.texture)) else { return }
        enc.setRenderPipelineState(pBase)
        enc.setDepthStencilState(sLibero)
        enc.setFragmentTexture(base, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

        if var t = inCorso {
            if stato.anticipo { t.campioni += previsti }
            if let r = rete(Geometria.forma(t)) { disegnaTratto(t, r, enc) }
        }
        // Lazo, riquadro di selezione, cerchio della gomma
        var guide: [Tratto] = []
        let grigio = Colore(r: 0.2, g: 0.45, b: 0.9)
        func linea(_ punti: [CGPoint]) -> Tratto {
            Tratto(penna: .sfera, colore: grigio, spessore: 1.2 / Double(zoom),
                   campioni: punti.map { Campione(x: Double($0.x), y: Double($0.y), t: 0, v: 0, alt: 1, azi: 0) }, parametri: Parametri())
        }
        if lazo.count > 1 { guide.append(linea(lazo)) }
        if let r = riquadroSelezione() {
            for lato in [(CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY)), (CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY)),
                         (CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)), (CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.minX, y: r.minY))] {
                // Lati dritti: due campioni bastano (la curva non sborda)
                guide.append(linea([lato.0, lato.1]))
            }
            var maniglia = linea([CGPoint(x: r.maxX, y: r.maxY)])
            maniglia.spessore = 14 / Double(zoom)
            guide.append(maniglia)
        }
        if let g = gommaPunto {
            let raggio = CGFloat(stato.dimensioneGomma / 2)
            guide.append(linea((0...32).map { i in
                let a = Double(i) / 32 * 2 * .pi
                return CGPoint(x: g.x + raggio * CGFloat(cos(a)), y: g.y + raggio * CGFloat(sin(a)))
            }))
        }
        for g in guide { if let r = rete(Geometria.forma(g)) { disegnaTratto(g, r, enc) } }
        enc.endEncoding()

        #if !targetEnvironment(simulator)
        if let istante {
            drawable.addPresentedHandler { [weak stato] d in
                let ms = (d.presentedTime - istante) * 1000
                if d.presentedTime > 0 { DispatchQueue.main.async { stato?.tempi.aggiungi(ritardo: ms) } }
            }
        }
        #endif
        cb.present(drawable)
        cb.commit()
        if istante != nil { stato.tempi.aggiungi(calcolo: (CACurrentMediaTime() - inizio) * 1000) }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        DispatchQueue.main.async { [weak self] in self?.ridisegnaTutto() }
    }

    // MARK: tocchi

    private func pagina(_ p: CGPoint) -> CGPoint { CGPoint(x: (p.x - origine.x) / zoom, y: (p.y - origine.y) / zoom) }

    private func riquadroSelezione() -> CGRect? {
        guard !stato.selezione.isEmpty else { return nil }
        let r = Disegno.riquadro(stato.tratti.filter { stato.selezione.contains($0.id) })
        return r.isNull ? nil : r.insetBy(dx: -4, dy: -4)
    }

    private func campione(_ t: UITouch, aggiornaVelocita: Bool) -> Campione {
        let p = t.preciseLocation(in: self)
        var v = max(ultimo?.v ?? 0, 0)
        if let u = ultimo, t.timestamp > u.t {
            let grezza = Double(hypot(p.x - u.p.x, p.y - u.p.y)) / (t.timestamp - u.t)
            // Filtro solo sulla velocità (spessore): la posizione non si tocca
            // Il primo movimento vale per intero: partire da zero lascerebbe un grumo a inizio tratto
            v = u.v < 0 ? grezza : u.v + (grezza - u.v) * 0.18
        }
        if aggiornaVelocita {
            ultimo = (p, t.timestamp, ultimo == nil ? -1 : v)
            // Il primo campione prende la velocità del secondo
            if inCorso?.campioni.count == 1 { inCorso?.campioni[0].v = v }
        }
        let q = pagina(p)
        let matita = t.type == .pencil
        return Campione(x: Double(q.x), y: Double(q.y), t: t.timestamp, v: v,
                        alt: matita ? Double(t.altitudeAngle) : .pi / 4,
                        azi: matita ? Double(t.azimuthAngle(in: self)) : .pi / 4)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard tocco == nil, let t = touches.first(where: { $0.type == .pencil || (stato.dito && $0.type == .direct) }) else { return }
        tocco = t
        stato.ultimoLato = .nostro
        let p = pagina(t.preciseLocation(in: self))
        switch stato.modo {
        case .scrivi:
            stato.selezione = []
            ultimo = nil
            daCorreggere = [:]
            var tratto = stato.nuovoTratto()
            tratto.campioni = [campione(t, aggiornaVelocita: true)]
            if let i = t.estimationUpdateIndex, !t.estimatedPropertiesExpectingUpdates.isEmpty { daCorreggere[i] = 0 }
            inCorso = tratto
        case .gomma:
            gommaPrima = stato.tratti
            gomma(p)
        case .lazo:
            if let r = riquadroSelezione(), r.insetBy(dx: -14 / zoom, dy: -14 / zoom).contains(p) {
                let angolo = hypot(p.x - r.maxX, p.y - r.maxY) < 22 / zoom
                trascina = (p, stato.tratti, r, angolo)
            } else {
                stato.selezione = []
                lazo = [p]
            }
        }
        disegnaOra(istante: t.timestamp)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = tocco, touches.contains(t) else { return }
        let tutti = event?.coalescedTouches(for: t) ?? [t]
        switch stato.modo {
        case .scrivi:
            guard inCorso != nil else { return }
            for c in tutti {
                inCorso!.campioni.append(campione(c, aggiornaVelocita: true))
                if let i = c.estimationUpdateIndex, !c.estimatedPropertiesExpectingUpdates.isEmpty { daCorreggere[i] = inCorso!.campioni.count - 1 }
            }
            previsti = (event?.predictedTouches(for: t) ?? []).map { campione($0, aggiornaVelocita: false) }
        case .gomma:
            for c in tutti { gomma(pagina(c.preciseLocation(in: self))) }
        case .lazo:
            let p = pagina(t.preciseLocation(in: self))
            if let tr = trascina {
                var scala = 1.0
                var d = CGPoint(x: p.x - tr.inizio.x, y: p.y - tr.inizio.y)
                if tr.ridimensiona {
                    let prima = hypot(tr.inizio.x - tr.riquadro.minX, tr.inizio.y - tr.riquadro.minY)
                    let ora = hypot(p.x - tr.riquadro.minX, p.y - tr.riquadro.minY)
                    scala = max(0.1, Double(ora / max(prima, 1)))
                    d = .zero
                }
                stato.tratti = tr.originali.map { s in
                    guard stato.selezione.contains(s.id) else { return s }
                    reti[s.id] = nil
                    return Disegno.trasforma(s, attorno: tr.riquadro.origin, scala: scala, spostamento: d)
                }
                baseValida = false
            } else {
                lazo += tutti.map { pagina($0.preciseLocation(in: self)) }
            }
        }
        disegnaOra(istante: t.timestamp)
    }

    override func touchesEstimatedPropertiesUpdated(_ touches: Set<UITouch>) {
        for t in touches {
            guard let i = t.estimationUpdateIndex, let n = daCorreggere[i] else { continue }
            if inCorso != nil, n < inCorso!.campioni.count {
                inCorso!.campioni[n].alt = Double(t.altitudeAngle)
                inCorso!.campioni[n].azi = Double(t.azimuthAngle(in: self))
            }
            if t.estimatedPropertiesExpectingUpdates.isEmpty { daCorreggere[i] = nil }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = tocco, touches.contains(t) else { return }
        finisci()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = tocco, touches.contains(t) else { return }
        // Un tocco annullato dal sistema (palmo, gesto) non lascia segni
        if let tr = trascina { stato.tratti = tr.originali; reti.removeAll() }
        if let g = gommaPrima { stato.tratti = g; reti.removeAll() }
        inCorso = nil; previsti = []; lazo = []; trascina = nil; gommaPrima = nil; gommaPunto = nil; tocco = nil
        ridisegnaTutto()
    }

    private func finisci() {
        if let t = inCorso {
            stato.registra()
            stato.tratti.append(t)
        }
        if let prima = gommaPrima, prima != stato.tratti { stato.registra(prima) }
        if let tr = trascina, tr.originali != stato.tratti { stato.registra(tr.originali) }
        if lazo.count > 2 { stato.selezione = Set(stato.tratti.filter { Disegno.selezionato($0, lazo) }.map(\.id)) }
        inCorso = nil; previsti = []; lazo = []; trascina = nil; gommaPrima = nil; gommaPunto = nil; tocco = nil
        ridisegnaTutto()
        stato.salva()
    }

    private func gomma(_ p: CGPoint) {
        gommaPunto = p
        var cambiato = false
        var nuovi: [Tratto] = []
        for t in stato.tratti {
            if let pezzi = Disegno.cancella(t, in: p, raggio: stato.dimensioneGomma / 2, intero: stato.gommaIntera) {
                nuovi += pezzi
                reti[t.id] = nil
                cambiato = true
            } else {
                nuovi.append(t)
            }
        }
        if cambiato { stato.tratti = nuovi; baseValida = false }
    }

    // MARK: dita

    private func gesti() {
        let diretti = [NSNumber(value: UITouch.TouchType.direct.rawValue)]
        let sposta = UIPanGestureRecognizer(target: self, action: #selector(scorri))
        let pizzico = UIPinchGestureRecognizer(target: self, action: #selector(ingrandisci))
        let annulla = UITapGestureRecognizer(target: self, action: #selector(dueDita))
        annulla.numberOfTouchesRequired = 2
        let ripeti = UITapGestureRecognizer(target: self, action: #selector(treDita))
        ripeti.numberOfTouchesRequired = 3
        for g in [sposta, pizzico, annulla, ripeti] as [UIGestureRecognizer] {
            g.allowedTouchTypes = diretti
            g.delegate = self
            g.cancelsTouchesInView = false
            g.delaysTouchesEnded = false
            addGestureRecognizer(g)
        }
        ditaGesto = [sposta, pizzico]
        aggiornaDito()
    }

    func aggiornaDito() {
        (ditaGesto.first as? UIPanGestureRecognizer)?.minimumNumberOfTouches = stato.dito ? 2 : 1
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith o: UIGestureRecognizer) -> Bool { true }

    // Mentre scrive la Pencil, il palmo non muove la pagina
    override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { tocco?.type != .pencil }

    private func annullaDito() {
        // Con «scrivi col dito», due dita fermano il segno appena iniziato
        if tocco?.type == .direct { touchesCancelled([tocco!], with: nil) }
    }

    @objc private func scorri(_ g: UIPanGestureRecognizer) {
        annullaDito()
        let d = g.translation(in: self)
        g.setTranslation(.zero, in: self)
        origine.x += d.x
        origine.y += d.y
        ridisegnaTutto()
    }

    @objc private func ingrandisci(_ g: UIPinchGestureRecognizer) {
        annullaDito()
        let c = g.location(in: self)
        let q = pagina(c)
        zoom = min(12, max(0.3, zoom * g.scale))
        g.scale = 1
        origine = CGPoint(x: c.x - q.x * zoom, y: c.y - q.y * zoom)
        ridisegnaTutto()
    }

    @objc private func dueDita() { annullaDito(); stato.ultimoLato = .nostro; stato.annulla() }
    @objc private func treDita() { annullaDito(); stato.ultimoLato = .nostro; stato.ripeti() }
}

struct VistaNostra: UIViewRepresentable {
    @ObservedObject var stato: Stato

    func makeUIView(context: Context) -> TelaNostra {
        let v = TelaNostra(stato: stato)
        stato.telaNostra = v
        return v
    }

    func updateUIView(_ v: TelaNostra, context: Context) {
        v.aggiornaDito()
        v.ridisegnaTutto()
    }
}
