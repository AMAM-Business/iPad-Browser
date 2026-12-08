import ImageFilterKit
import SwiftUI
import WebKit

struct Visit: Identifiable, Codable {
    var id: URL { url }
    let url: URL
    let title: String
}

@MainActor
@Observable
final class Browser {
    private(set) var tabs: [Tab] = []
    var selection: UUID?
    var startupError = false
    private let privateStore = WKWebsiteDataStore.nonPersistent()

    var active: Tab? { tabs.first { $0.id == selection } }

    func start() async {
        do {
            try await ImageFilterEngine.shared.prepare()
            if tabs.isEmpty { add() }
        } catch {
            startupError = true
        }
    }

    func add(privateMode: Bool = false) {
        do {
            let tab = try Tab(privateMode: privateMode, privateStore: privateStore)
            tabs.append(tab)
            selection = tab.id
        } catch {
            startupError = true
        }
    }

    func close(_ tab: Tab) {
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tab.webView.stopLoading()
        tabs.remove(at: index)
        if selection == tab.id {
            selection = tabs.isEmpty ? nil : tabs[min(index, tabs.count - 1)].id
        }
        if tabs.isEmpty { add() }
    }
}

@MainActor
@Observable
final class Tab: NSObject, WKNavigationDelegate, WKUIDelegate, Identifiable {
    let id = UUID()
    let webView: WKWebView
    let privateMode: Bool
    var address = ""
    var title = "New Tab"
    var canGoBack = false
    var canGoForward = false
    var loading = false
    var message: String?
    var visit: Visit?
    var visitEvent = UUID()

    init(privateMode: Bool, privateStore: WKWebsiteDataStore) throws {
        self.privateMode = privateMode
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = privateMode ? privateStore : .default()
        try ImageFilterEngine.shared.attach(to: configuration)
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = false
        #if DEBUG
        webView.isInspectable = true
        #endif
    }

    func open(_ text: String) {
        let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return }
        let hasScheme = input.range(of: "^[a-zA-Z][a-zA-Z0-9+.-]*://", options: .regularExpression) != nil
        let candidate = hasScheme ? input : "https://" + input
        if let url = URL(string: candidate), Self.isWebURL(url),
           hasScheme || (url.host?.contains(".") == true && !input.contains(where: \.isWhitespace)) {
            load(url)
        } else if hasScheme {
            message = "Enter an HTTP or HTTPS address."
        } else {
            var search = URLComponents(string: "https://www.google.com/search")
            search?.queryItems = [URLQueryItem(name: "q", value: input)]
            if let url = search?.url { load(url) }
        }
    }

    func load(_ url: URL) {
        message = nil
        address = url.absoluteString
        webView.load(URLRequest(url: url))
    }

    private static func isWebURL(_ url: URL) -> Bool {
        ["http", "https"].contains(url.scheme?.lowercased() ?? "") && url.host != nil
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = action.request.url, Self.isWebURL(url), !action.shouldPerformDownload else {
            if action.targetFrame?.isMainFrame != false {
                message = "This address or download is unavailable in this build."
            }
            return .cancel
        }
        return .allow
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse) async -> WKNavigationResponsePolicy {
        guard response.isForMainFrame else { return .cancel }
        let mime = response.response.mimeType?.lowercased()
        let disposition = (response.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition")
        guard ["text/html", "text/plain"].contains(mime ?? ""),
              disposition?.lowercased().contains("attachment") != true else {
            finish()
            message = "This page type is unavailable in this build."
            return .cancel
        }
        return .allow
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if action.targetFrame == nil, action.navigationType == .linkActivated,
           let url = action.request.url, Self.isWebURL(url) {
            webView.load(action.request)
        }
        return nil
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        loading = true
        message = nil
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        if let url = webView.url { address = url.absoluteString }
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        finish()
        if let url = webView.url {
            address = url.absoluteString
            title = webView.title.flatMap { $0.isEmpty ? nil : $0 } ?? url.host ?? "Web Page"
            if !privateMode, Self.isWebURL(url) {
                visit = Visit(url: url, title: title)
                visitEvent = UUID()
            }
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        report(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        report(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        finish()
        message = "The page stopped. Reload to try again."
    }

    private func finish() {
        loading = false
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
    }

    private func report(_ error: Error) {
        let failure = error as NSError
        guard failure.domain != NSURLErrorDomain || failure.code != NSURLErrorCancelled else { return }
        finish()
        message = failure.localizedDescription
    }
}
