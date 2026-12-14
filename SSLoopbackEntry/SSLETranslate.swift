import Foundation
#if canImport(Translation)
import Translation
#endif

@objc public class SSLETranslate: NSObject {
    @objc public static func translate(_ text: String, completion: @escaping (String?) -> Void) {
        if #available(iOS 18.0, *) {
            Task {
                do {
                    let config = TranslationSession.Configuration(
                        source: Locale.Language(identifier: "en"),
                        target: Locale.Language(identifier: "zh-Hans"))
                    let session = TranslationSession(configuration: config)
                    let lines = text.components(separatedBy: "\n")
                    var out = lines
                    let idx = lines.indices.filter { lines[$0].count > 25 }
                    let requests = idx.map { TranslationSession.Request(sourceText: lines[$0], clientIdentifier: String($0)) }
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
        } else {
            completion(nil)
        }
    }
}
