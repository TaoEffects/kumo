// La traduction de macOS (15 et plus) : tout se passe sur l'appareil. Une petite vue invisible lui donne sa session, et macOS propose lui-même de télécharger une langue qui manque.
import AppKit
import NaturalLanguage
import SwiftUI
import Translation

@objc(Traducteur) public final class Traducteur: NSObject {
  @objc public static var possible: Bool { if #available(macOS 15.0, *) { return true }; return false }
  /// La langue la plus probable de ce texte, en deux lettres.
  @objc public static func langue(_ t: String) -> String? { let r = NLLanguageRecognizer(); r.processString(String(t.prefix(4000))); return r.dominantLanguage?.rawValue }
  @objc public static func traduire(_ textes: [String], de: String, vers: String, dans: NSView, morceau: @escaping (Int, String) -> Void, fini: @escaping (String?) -> Void) {
    guard #available(macOS 15.0, *) else { return fini("macOS") }
    var hote: NSView?
    let vue = Ouvriere(textes: textes, config: .init(source: .init(identifier: de), target: .init(identifier: vers)), morceau: morceau) { e in DispatchQueue.main.async { hote?.removeFromSuperview(); hote = nil; fini(e) } }
    let h = NSHostingView(rootView: vue); h.frame = NSRect(x: 0, y: 0, width: 1, height: 1); hote = h; dans.addSubview(h)
  }
}
@available(macOS 15.0, *) private struct Ouvriere: View {
  let textes: [String], config: TranslationSession.Configuration, morceau: (Int, String) -> Void, fini: (String?) -> Void
  var body: some View {
    Color.clear.frame(width: 1, height: 1).translationTask(config) { session in
      do {
        try await session.prepareTranslation()
        let l = textes.enumerated().map { TranslationSession.Request(sourceText: $1, clientIdentifier: String($0)) }
        // Par paquets : le haut de la page arrive tout de suite.
        for d in stride(from: 0, to: l.count, by: 60) { for try await r in session.translate(batch: Array(l[d..<min(d + 60, l.count)])) { if let i = r.clientIdentifier.flatMap(Int.init) { let t = r.targetText; await MainActor.run { morceau(i, t) } } } }
        fini(nil)
      } catch { fini(error.localizedDescription) }
    }
  }
}
