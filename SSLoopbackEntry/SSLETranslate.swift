import Foundation
import SwiftUI
import UIKit
#if canImport(Translation)
import Translation
#endif

@available(iOS 18.0, *)
private struct SSLETranslateView: View {
    let text: String
    let completion: (String?) -> Void
    @State private var config: TranslationSession.Configuration?

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .translationTask(config) { session in
                guard config != nil else { return }
                do {
                    let lines = text.components(separatedBy: "\n")
                    var out = lines
                    let idx = lines.indices.filter { lines[$0].count > 3 && !lines[$0].hasPrefix("http") }
                    let requests = idx.map {
                        TranslationSession.Request(sourceText: lines[$0], clientIdentifier: String($0))
                    }
                    for try await response in session.translate(batch: requests) {
                        if let id = response.clientIdentifier, let i = Int(id) {
                            out[i] = response.targetText
                        }
                    }
                    completion(out.joined(separator: "\n"))
                } catch {
                    completion(nil)
                }
            }
            .onAppear {
                config = TranslationSession.Configuration(
                    source: Locale.Language(identifier: "en"),
                    target: Locale.Language(identifier: "zh-Hans"))
            }
    }
}

@objc(SSLETranslate) public class SSLETranslate: NSObject {
    private static var host: UIViewController?

    @objc public static func translate(_ text: String, completion: @escaping (String?) -> Void) {
        if #available(iOS 18.0, *) {
            DispatchQueue.main.async {
                let window = UIApplication.shared.connectedScenes
                    .compactMap { $0 as? UIWindowScene }
                    .flatMap { $0.windows }
                    .first { $0.isKeyWindow }
                guard let window = window, let root = window.rootViewController else {
                    completion(nil); return
                }
                var done = false
                let finish: (String?) -> Void = { result in
                    if done { return }
                    done = true
                    host?.view.removeFromSuperview()
                    host?.removeFromParent()
                    host = nil
                    completion(result)
                }
                let vc = UIHostingController(rootView: SSLETranslateView(text: text, completion: finish))
                vc.view.frame = CGRect(x: 0, y: 0, width: 1, height: 1)
                vc.view.alpha = 0.01
                host = vc
                root.addChild(vc)
                root.view.addSubview(vc.view)
                vc.didMove(toParent: root)
                DispatchQueue.main.asyncAfter(deadline: .now() + 30) { finish(nil) }
            }
        } else {
            completion(nil)
        }
    }
}
