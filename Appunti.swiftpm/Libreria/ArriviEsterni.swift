// File condivisi da altre app: se se ne scelgono PIÙ d'uno, `onOpenURL` di SwiftUI non li consegna tutti.
// Si prendono in due modi: l'elenco completo che iPadOS passa alla scena, e (riserva) ciò che resta nelle cartelle «Inbox».
import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum FileArrivati {
    static let avviso = Notification.Name("AptFileArrivati")
    private static var coda: [URL] = []

    static func aggiungi(_ contesti: Set<UIOpenURLContext>) {
        guard !contesti.isEmpty else { return }
        coda += contesti.map { $0.url }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        Diagnostica.nota("arrivo", "da iPadOS: \(contesti.count) file")
        DispatchQueue.main.async { NotificationCenter.default.post(name: avviso, object: nil) }
    }

    static func prendi() -> [URL] {
        defer { coda = [] }
        return coda
    }

    /// PDF e foto copiati da iPadOS per l'app e non ancora presi
    static func inInbox() -> [URL] {
        let fm = FileManager.default
        var cartelle = fm.urls(for: .documentDirectory, in: .userDomainMask).map { $0.appendingPathComponent("Inbox") }
        let temporanee = (try? fm.contentsOfDirectory(at: fm.temporaryDirectory, includingPropertiesForKeys: nil)) ?? []
        cartelle += temporanee.filter { $0.lastPathComponent.hasSuffix("-Inbox") }
        let file = cartelle.flatMap { (try? fm.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? [] }
        return file.filter { u in
            guard let t = UTType(filenameExtension: u.pathExtension.lowercased()) else { return false }
            return t.conforms(to: .pdf) || t.conforms(to: .image)
        }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    static func eInInbox(_ u: URL) -> Bool { u.path.contains("/Inbox/") || u.path.contains("-Inbox/") }
}

final class AptDelegato: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting sessione: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: nil, sessionRole: sessione.role)
        c.delegateClass = AptScena.self
        return c
    }
}

/// Solo per i file in arrivo: finestre e schermate restano a SwiftUI
final class AptScena: NSObject, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        FileArrivati.aggiungi(options.urlContexts)
    }

    func scene(_ scene: UIScene, openURLContexts contesti: Set<UIOpenURLContext>) {
        FileArrivati.aggiungi(contesti)
    }
}

extension AptStore {
    /// Prende tutto ciò che è arrivato. La cartella Inbox si guarda un momento dopo (e di nuovo, per i file lenti da copiare).
    func raccogliArrivi() {
        let diretti = FileArrivati.prendi()
        if !diretti.isEmpty { riceviEsterno(diretti) }
        for ritardo in [0.6, 2.5] {
            DispatchQueue.main.asyncAfter(deadline: .now() + ritardo) { [weak self] in
                let rimasti = FileArrivati.inInbox()
                guard !rimasti.isEmpty else { return }
                Diagnostica.nota("arrivo", "presi dalla cartella: \(rimasti.count) file")
                self?.riceviEsterno(rimasti)
            }
        }
    }
}
