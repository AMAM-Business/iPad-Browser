import WebKit

@MainActor
public final class ImageFilterEngine {
    public static let shared = ImageFilterEngine()
    private var rules: WKContentRuleList?
    private var preparation: Task<WKContentRuleList, Error>?

    private init() {}

    public func prepare() async throws {
        guard rules == nil else { return }
        if let preparation {
            rules = try await preparation.value
            return
        }

        let preparation = Task<WKContentRuleList, Error> {
            guard let store = WKContentRuleListStore.default() else {
                throw CocoaError(.featureUnsupported)
            }
            let identifier = "reading-mode-v1"
            let cached = await withCheckedContinuation { (continuation: CheckedContinuation<WKContentRuleList?, Never>) in
                store.lookUpContentRuleList(forIdentifier: identifier) { list, _ in
                    continuation.resume(returning: list)
                }
            }
            if let cached {
                return cached
            }
            guard let compiled = try await store.compileContentRuleList(
                forIdentifier: identifier,
                encodedContentRuleList: Self.ruleSource
            ) else { throw CocoaError(.featureUnsupported) }
            return compiled
        }
        self.preparation = preparation
        defer { self.preparation = nil }
        rules = try await preparation.value
    }

    public func attach(to configuration: WKWebViewConfiguration) throws {
        guard let rules else { throw CocoaError(.featureUnsupported) }
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.userContentController.add(rules)
    }

    private static let ruleSource = """
        [
          {
            "trigger": {"url-filter": ".*", "resource-type": ["image", "media", "font", "svg-document"]},
            "action": {"type": "block"}
          },
          {
            "trigger": {"url-filter": ".*"},
            "action": {"type": "css-display-none", "selector": "img, picture, svg, canvas, video, audio, iframe, frame, object, embed, input[type=image]"}
          }
        ]
        """
}
