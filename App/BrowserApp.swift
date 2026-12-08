import SwiftUI
import WebKit

@main
struct BrowserApp: App {
    var body: some Scene {
        WindowGroup { BrowserWindow() }
    }
}

private struct BrowserWindow: View {
    @State private var browser = Browser()
    @State private var panel: Panel?
    @AppStorage("bookmarks") private var bookmarksData = Data()
    @AppStorage("history") private var historyData = Data()

    private enum Panel: String, Identifiable {
        case bookmarks = "Bookmarks"
        case history = "History"
        case settings = "Settings"
        var id: Self { self }
    }

    var body: some View {
        VStack(spacing: 0) {
            if let active = browser.active {
                HStack(spacing: 12) {
                    Controls(tab: active).id(active.id)
                    Menu {
                        Button("New Tab", systemImage: "plus") { browser.add() }
                        Button("New Private Tab", systemImage: "hand.raised") { browser.add(privateMode: true) }
                        Button("Close Tab", systemImage: "xmark") { browser.close(active) }
                        if !active.privateMode, let visit = active.visit {
                            Button("Bookmark Page", systemImage: "bookmark") { save(visit, to: &bookmarksData) }
                        }
                        Button("Bookmarks", systemImage: "book") { panel = .bookmarks }
                        Button("History", systemImage: "clock") { panel = .history }
                        Button("Settings", systemImage: "gearshape") { panel = .settings }
                    } label: {
                        Label("Browser Menu", systemImage: "ellipsis.circle").labelStyle(.iconOnly)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                ScrollView(.horizontal) {
                    HStack {
                        ForEach(browser.tabs) { tab in
                            Button {
                                browser.selection = tab.id
                            } label: {
                                Label(tab.title, systemImage: tab.privateMode ? "hand.raised" : "globe")
                                    .lineLimit(1)
                                    .frame(maxWidth: 160)
                            }
                            .buttonStyle(.bordered)
                            .tint(active.id == tab.id ? .accentColor : .secondary)
                            .accessibilityAddTraits(active.id == tab.id ? .isSelected : [])
                            .onChange(of: tab.visitEvent) {
                                if let visit = tab.visit { save(visit, to: &historyData, limit: 250) }
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 8)
                }
                Divider()
                if let message = active.message {
                    Text(message)
                        .font(.footnote)
                        .frame(maxWidth: .infinity)
                        .padding(8)
                        .background(.regularMaterial)
                }
                if active.loading { ProgressView().frame(maxWidth: .infinity).padding(6) }
                if active.address.isEmpty {
                    ContentUnavailableView("New Tab", systemImage: "globe",
                                           description: Text("Enter a website or search above. Image blocking preview is active."))
                } else {
                    WebSurface(webView: active.webView).id(active.id)
                }
            } else if browser.startupError {
                ContentUnavailableView("Filter unavailable", systemImage: "exclamationmark.shield",
                                       description: Text("Reopen the app to retry setup."))
            } else {
                ProgressView("Preparing filter")
            }
        }
        .task { await browser.start() }
        .sheet(item: $panel) { item in
            NavigationStack {
                Group {
                    if item == .settings {
                        Form {
                            LabeledContent("Mode", value: "Image blocking preview")
                            Text("Standard images and media are blocked. Some sites require JavaScript and may display limited content.")
                            Text("Private tabs use temporary website storage and skip local history.")
                        }
                    } else {
                        let entries = read(item == .bookmarks ? bookmarksData : historyData)
                        List(entries) { entry in
                            Button {
                                browser.active?.load(entry.url)
                                panel = nil
                            } label: {
                                VStack(alignment: .leading) {
                                    Text(entry.title)
                                    Text(entry.url.absoluteString).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                        }
                        .overlay {
                            if entries.isEmpty {
                                ContentUnavailableView("No \(item.rawValue.lowercased()) yet", systemImage: "tray")
                            }
                        }
                    }
                }
                .navigationTitle(item.rawValue)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { panel = nil } }
                    if item == .history && !historyData.isEmpty {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Clear History", role: .destructive) { historyData = Data() }
                        }
                    }
                }
            }
        }
    }

    private func read(_ data: Data) -> [Visit] {
        (try? JSONDecoder().decode([Visit].self, from: data)) ?? []
    }

    private func save(_ visit: Visit, to data: inout Data, limit: Int = .max) {
        var items = read(data)
        items.removeAll { $0.id == visit.id }
        items.insert(visit, at: 0)
        if let encoded = try? JSONEncoder().encode(Array(items.prefix(limit))) { data = encoded }
    }
}

private struct Controls: View {
    let tab: Tab
    @State private var entry = ""
    @FocusState private var editing: Bool

    var body: some View {
        Group {
            Button("Back", systemImage: "chevron.left") { tab.webView.goBack() }.disabled(!tab.canGoBack)
            Button("Forward", systemImage: "chevron.right") { tab.webView.goForward() }.disabled(!tab.canGoForward)
            HStack {
                Image(systemName: tab.privateMode ? "hand.raised.fill" : "shield").foregroundStyle(.secondary)
                TextField("Search or enter website", text: $entry)
                    .keyboardType(.webSearch)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .focused($editing)
                    .onSubmit {
                        editing = false
                        tab.open(entry)
                    }
                    .onChange(of: tab.address, initial: true) {
                        if !editing { entry = tab.address }
                    }
                if tab.loading {
                    Button("Stop", systemImage: "xmark") {
                        tab.webView.stopLoading()
                        tab.loading = false
                    }
                } else {
                    Button("Reload", systemImage: "arrow.clockwise") {
                        if tab.webView.url != nil { tab.webView.reload() }
                        else { tab.open(tab.address) }
                    }
                    .disabled(tab.address.isEmpty)
                }
            }
            .padding(9)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }
}

private struct WebSurface: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
