import SwiftUI

// Match Text.init<S: StringProtocol>'s consuming generic ABI. A borrowed default
// parameter has different ownership and must not be used for this replacement.
@_silgen_name("STSwiftUITextStringProtocol")
public func stTextStringProtocol<S: StringProtocol>(_ content: __owned S) -> Text {
    let source = String(content)
    if let translated = STSwiftUITranslation(source) {
        return Text(verbatim: translated)
    }
    // Dynamic SwiftUI descriptions and guide paragraphs do not have a fixed
    // dictionary entry. Queue the runtime value through the online translator;
    // the cached result returns on a later view update.
    STSwiftUIQueueOnline(source) { _ in }
    // The rebinder excludes this plugin's imports. Keep Swift's own initializer
    // call so the compiler retains its native method ABI and ownership.
    return Text(content)
}

// Translate keys at creation, before SwiftUI chooses an internal localization
// resolver. Keep LocalizedStringKey's formatting/Markdown handling intact.
@_silgen_name("STSwiftUIKeyLiteral")
public func stKeyLiteral(_ content: __owned String) -> LocalizedStringKey {
    LocalizedStringKey(stringLiteral: STSwiftUITranslation(content) ?? content)
}

// Interpolated keys ("Install: \(name)") never call stringLiteral; their
// literal parts arrive through appendLiteral. Translate known prefixes
// ("Install: " -> "安装：") and full sheet strings here.
@_silgen_name("STSwiftUIAppendLiteral")
public func stAppendLiteral(_ interpolation: inout LocalizedStringKey.StringInterpolation,
                            _ literal: __owned String) {
    interpolation.appendLiteral(STSwiftUITranslation(literal) ?? literal)
}

@_silgen_name("STSwiftUIKeyValue")
public func stKeyValue(_ content: __owned String) -> LocalizedStringKey {
    LocalizedStringKey(STSwiftUITranslation(content) ?? content)
}
