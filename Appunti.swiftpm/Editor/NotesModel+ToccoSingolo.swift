// Tocco singolo col dito su un punto libero del foglio: passa allo strumento scelto in Impostazioni, rifatto torna a quello di prima.
import SwiftUI
import PDFKit
import PencilKit

/// Un dito solo, tocco breve e fermo (il tocco tenuto, lo scorrimento, lo zoom e il palmo lo fanno fallire)
final class UnDitoTap: UIGestureRecognizer {
    private var primo: UITouch?
    private var punto: CGPoint = .zero
    private(set) var istante: TimeInterval = 0
    private(set) var inizio = Date.distantPast

    override init(target: Any?, action: Selector?) {
        super.init(target: target, action: action)
        allowedTouchTypes = [NSNumber(value: UITouch.TouchType.direct.rawValue)]
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard primo == nil, touches.count == 1, let t = touches.first, t.majorRadius <= 36 else {
            if state == .possible { state = .failed }
            return
        }
        primo = t
        punto = t.location(in: view)
        istante = event.timestamp
        inizio = Date()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let t = primo, touches.contains(t) else { return }
        let p = t.location(in: view)
        if hypot(p.x - punto.x, p.y - punto.y) > 8 || t.majorRadius > 36, state == .possible { state = .failed }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let t = primo, touches.contains(t), state == .possible else { return }
        state = event.timestamp - istante < 0.3 ? .ended : .failed
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        if state == .possible { state = .failed }
    }

    override func reset() {
        primo = nil
    }
}

extension NotesModel {
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard g is UnDitoTap else { return true }
        // si decide PRIMA del tocco: gli altri gesti, con lo stesso tocco, chiudono selezioni e menu
        guard toccoCambiaStrumento, let v = pdfView else { return false }
        return puntoLibero(touch.location(in: v), in: v)
    }

    /// Vero se lì il tocco non ha altro da fare: niente foto, testo, collegamento, selezione, menu o pagina che scorre
    private func puntoLibero(_ pv: CGPoint, in v: PDFView) -> Bool {
        // con lo strumento Testo il tocco scrive; col dito che disegna il tocco lascia un punto
        guard !ditoDisegna, corrente?.tipo != .testo else { return false }
        guard lazo?.haSelezione != true, controlloImmagini?.scelta == nil, controlloTesto?.scelto == nil else { return false }
        guard menuAperti == 0, Date().timeIntervalSince(menuChiuso) > 0.6 else { return false }
        if let s = scorrimentoPDF(v), s.isDecelerating || s.isDragging { return false }
        if let p = v.page(for: pv, nearest: false) {
            let pp = v.convert(pv, to: p)
            if controlloImmagini?.sotto(pp, in: p) != nil || controlloTesto?.elemento(in: p, at: pp) != nil { return false }
            if p.annotation(at: pp)?.type == "Link" { return false }
        }
        return true
    }

    @objc func unDitoTap(_ g: UIGestureRecognizer) {
        guard g.state == .ended, let tocco = g as? UnDitoTap else { return }
        let inizio = tocco.inizio
        // Un attimo di attesa: se intanto parte la Pencil, quello era il palmo
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            guard let self, self.inizioUso == nil,
                  inizio.timeIntervalSince(self.fineUso) > 1, inizio.timeIntervalSince(self.ultimaPencil) > 1 else { return }
            self.alternaStrumentoDelTocco()
        }
    }

    private func alternaStrumentoDelTocco() {
        guard let scelto = strumentoDelTocco, strumenti.contains(where: { $0.id == scelto }) else {
            avviso("Scegli in Impostazioni lo strumento del tocco.")
            return
        }
        if corrente?.id != scelto {
            ritornoDalTocco = corrente?.id
            seleziona(scelto)
        } else if let r = ritornoDalTocco ?? precedente, strumenti.contains(where: { $0.id == r }) {
            seleziona(r)
        }
    }

    func segnaMenu(aperto: Bool) {
        menuAperti = max(0, menuAperti + (aperto ? 1 : -1))
        if !aperto { menuChiuso = Date() }
    }
}

extension LazoSelezione {
    func editMenuInteraction(_ interaction: UIEditMenuInteraction, willPresentMenuFor configuration: UIEditMenuConfiguration, animator: any UIEditMenuInteractionAnimating) { model?.segnaMenu(aperto: true) }
    func editMenuInteraction(_ interaction: UIEditMenuInteraction, willDismissMenuFor configuration: UIEditMenuConfiguration, animator: any UIEditMenuInteractionAnimating) { model?.segnaMenu(aperto: false) }
}
extension ImmagineControllo {
    func editMenuInteraction(_ interaction: UIEditMenuInteraction, willPresentMenuFor configuration: UIEditMenuConfiguration, animator: any UIEditMenuInteractionAnimating) { model?.segnaMenu(aperto: true) }
    func editMenuInteraction(_ interaction: UIEditMenuInteraction, willDismissMenuFor configuration: UIEditMenuConfiguration, animator: any UIEditMenuInteractionAnimating) { model?.segnaMenu(aperto: false) }
}
extension TestoControllo {
    func editMenuInteraction(_ interaction: UIEditMenuInteraction, willPresentMenuFor configuration: UIEditMenuConfiguration, animator: any UIEditMenuInteractionAnimating) { model?.segnaMenu(aperto: true) }
    func editMenuInteraction(_ interaction: UIEditMenuInteraction, willDismissMenuFor configuration: UIEditMenuConfiguration, animator: any UIEditMenuInteractionAnimating) { model?.segnaMenu(aperto: false) }
}
extension MenuTenuto {
    func editMenuInteraction(_ interaction: UIEditMenuInteraction, willPresentMenuFor configuration: UIEditMenuConfiguration, animator: any UIEditMenuInteractionAnimating) { model?.segnaMenu(aperto: true) }
    func editMenuInteraction(_ interaction: UIEditMenuInteraction, willDismissMenuFor configuration: UIEditMenuConfiguration, animator: any UIEditMenuInteractionAnimating) { model?.segnaMenu(aperto: false) }
}
