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
                    var parts: [String] = []
                    for line in text.components(separatedBy: "\n") {
                        var rest = line
                        while rest.count > 300 {
                            let cut = rest.index(rest.startIndex, offsetBy: 300)
                            let head = String(rest[..<cut])
                            if let dot = head.lastIndex(of: ".") {
                                parts.append(String(head[...dot]))
                                rest = String(rest[rest.index(after: dot)...]).trimmingCharacters(in: .whitespaces)
                            } else {
                                parts.append(head)
                                rest = String(rest[cut...])
                            }
                        }
                        parts.append(rest)
                    }
                    var out = parts
                    let idx = parts.indices.filter { parts[$0].count > 3 && !parts[$0].hasPrefix("http") }
                    let requests = idx.map {
                        TranslationSession.Request(sourceText: parts[$0], clientIdentifier: String($0))
                    }
                    for try await response in session.translate(batch: requests) {
                        if let id = response.clientIdentifier, let i = Int(id) {
                            out[i] = response.targetText
                        }
                    }
                    completion(out.joined(separator: ""))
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
    private static var queue: [(String, (String?) -> Void)] = []
    private static var busy = false

    @objc public static func translate(_ text: String, completion: @escaping (String?) -> Void) {
        DispatchQueue.main.async {
            queue.append((text, completion))
            pump()
        }
    }

    private static func pump() {
        if busy || queue.isEmpty { return }
        busy = true
        let (text, completion) = queue.removeFirst()
        run(text) { result in
            busy = false
            completion(result)
            pump()
        }
    }

    private static func run(_ text: String, completion: @escaping (String?) -> Void) {
        if #available(iOS 18.0, *) {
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
            DispatchQueue.main.asyncAfter(deadline: .now() + 60) { finish(nil) }
        } else {
            completion(nil)
        }
    }
}
