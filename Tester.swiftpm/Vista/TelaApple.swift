// La tela di confronto: PencilKit, con la stessa scala 3× dell'app principale.
import SwiftUI
import PencilKit

private let k: CGFloat = 3

final class TelaDiApple: UIView, PKCanvasViewDelegate {
    let tela = PKCanvasView()
    private let carta = UIImageView()
    private unowned let stato: Stato
    private var larghezzaPrecedente: CGFloat = 0
    private var foglioDisegnato: Foglio?

    init(stato: Stato) {
        self.stato = stato
        super.init(frame: .zero)
        overrideUserInterfaceStyle = .light
        backgroundColor = UIColor(white: 0.9, alpha: 1)
        tela.delegate = self
        tela.backgroundColor = .clear
        tela.isOpaque = false
        tela.contentInsetAdjustmentBehavior = .never
        addSubview(tela)
        tela.insertSubview(carta, at: 0)
        tela.drawing = stato.disegnoApple
    }

    required init?(coder: NSCoder) { fatalError() }

    private var misura: CGSize { CGSize(width: dimensionePagina.width * k, height: dimensionePagina.height * k) }

    override func layoutSubviews() {
        super.layoutSubviews()
        tela.frame = bounds
        guard bounds.width > 0, bounds.width != larghezzaPrecedente else { return }
        larghezzaPrecedente = bounds.width
        adattaPagina()
    }

    func adattaPagina() {
        let z = (bounds.width - 16) / misura.width
        tela.minimumZoomScale = z * 0.3
        tela.maximumZoomScale = z * 10
        tela.zoomScale = z
        tela.contentSize = CGSize(width: misura.width * z, height: misura.height * z)
        tela.contentInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        tela.contentOffset = CGPoint(x: -8, y: -8)
        sistemaCarta()
    }

    private func sistemaCarta() {
        let z = tela.zoomScale
        carta.frame = CGRect(x: 0, y: 0, width: misura.width * z, height: misura.height * z)
        tela.sendSubviewToBack(carta)
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) { sistemaCarta() }

    func canvasViewDidBeginUsingTool(_ canvasView: PKCanvasView) { stato.ultimoLato = .apple }

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        stato.disegnoApple = canvasView.drawing
        stato.salva()
    }

    func aggiorna() {
        tela.tool = stato.strumentoApple(scala: k)
        tela.drawingPolicy = stato.dito ? .anyInput : .pencilOnly
        if foglioDisegnato != stato.foglio {
            foglioDisegnato = stato.foglio
            let f = stato.foglio
            carta.image = UIGraphicsImageRenderer(size: dimensionePagina).image { r in
                UIColor.white.setFill()
                r.fill(CGRect(origin: .zero, size: dimensionePagina))
                Disegno.disegna([], foglio: f, in: r.cgContext)
            }
        }
    }
}

struct VistaApple: UIViewRepresentable {
    @ObservedObject var stato: Stato

    func makeUIView(context: Context) -> TelaDiApple {
        let v = TelaDiApple(stato: stato)
        stato.telaApple = v
        v.aggiorna()
        return v
    }

    func updateUIView(_ v: TelaDiApple, context: Context) { v.aggiorna() }
}
