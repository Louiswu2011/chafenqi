//
//  MaimaiChartPreviewView.swift
//  chafenqi
//
//  maimai 谱面预览原型：用 WKWebView 加载随 App 打包的共用播放器（Resources/ChartPlayer）。
//

import SwiftUI
import WebKit
import AVFoundation

/// 持有 WebView 的弱引用，供 SwiftUI 侧发 pause。
final class ChartPlayerController: ObservableObject {
    fileprivate weak var webView: WKWebView?
    private var savedCategory: AVAudioSession.Category?
    private var savedMode: AVAudioSession.Mode?
    private var savedOptions: AVAudioSession.CategoryOptions = []

    func pause() {
        webView?.evaluateJavaScript("window.chartPlayer && window.chartPlayer.pause()", completionHandler: nil)
    }

    func activateAudioSession() {
        let session = AVAudioSession.sharedInstance()
        if savedCategory == nil {
            savedCategory = session.category
            savedMode = session.mode
            savedOptions = session.categoryOptions
        }
        try? session.setCategory(.playback, mode: .default, options: [])
        try? session.setActive(true)
    }

    func restoreAudioSession() {
        guard let category = savedCategory else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        try? session.setCategory(category, mode: savedMode ?? .default, options: savedOptions)
        savedCategory = nil
    }
}

/// 预览页期间保持屏幕常亮，离开时恢复进入前的值。
final class ChartPreviewIdleTimerGuard {
    private let get: () -> Bool
    private let set: (Bool) -> Void
    private var saved: Bool?

    init(get: @escaping () -> Bool = { UIApplication.shared.isIdleTimerDisabled },
         set: @escaping (Bool) -> Void = { UIApplication.shared.isIdleTimerDisabled = $0 }) {
        self.get = get
        self.set = set
    }

    func enter() {
        if saved == nil { saved = get() }
        set(true)
    }

    func exit() {
        guard let value = saved else { return }
        set(value)
        saved = nil
    }
}

private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}

struct ChartPlayerWebView: UIViewRepresentable {
    let url: URL
    let readAccessURL: URL
    let controller: ChartPlayerController
    let onMessage: (ChartPlayerMessage) -> Void
    let onLoadFailure: (String) -> Void
    var userScripts: [WKUserScript] = []

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(WeakScriptMessageHandler(context.coordinator), name: "chartPlayer")
        userScripts.forEach { config.userContentController.addUserScript($0) }
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.isOpaque = false
        webView.backgroundColor = .black
        controller.webView = webView
        if url.isFileURL {
            webView.loadFileURL(url, allowingReadAccessTo: readAccessURL)
        } else {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.parent = self
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.evaluateJavaScript("window.chartPlayer && window.chartPlayer.destroy()", completionHandler: nil)
        uiView.stopLoading()
        uiView.navigationDelegate = nil
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "chartPlayer")
        coordinator.parent.controller.webView = nil
    }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        var parent: ChartPlayerWebView
        init(parent: ChartPlayerWebView) { self.parent = parent }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let msg = ChartPlayerMessage.parse(message.body) else { return }
            DispatchQueue.main.async { self.parent.onMessage(msg) }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async { self.parent.onLoadFailure("播放器页面加载失败") }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async { self.parent.onLoadFailure("播放器页面加载失败") }
        }
    }
}

private extension View {
    @ViewBuilder func hideHomeIndicator() -> some View {
        if #available(iOS 16.0, *) {
            self.persistentSystemOverlays(.hidden)
        } else {
            self
        }
    }
}

struct MaimaiChartPreviewView: View {
    let params: MaimaiChartPreviewParams

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var controller = ChartPlayerController()
    @State private var loading = true
    @State private var errorText: String?
    @State private var canRetry = false
    @State private var remote: RemoteLaunch?
    @State private var statusText = "下载谱面…"
    @State private var skinDownloading = false
    @State private var audioPercent: Int?
    @State private var audioSkipped = false
    @State private var audioTask: Task<URL, Error>?
    @State private var attempt = 0
    @State private var idleGuard = ChartPreviewIdleTimerGuard()

    /// 远程模式下载完成后的加载信息。
    private struct RemoteLaunch {
        var url: URL
        var readAccessURL: URL
        var scripts: [WKUserScript]
        var silent = false
    }

    private var playerDirectory: URL? {
        Bundle.main.resourceURL?.appendingPathComponent("ChartPlayer", isDirectory: true)
    }

    private var playerURL: URL? {
        guard let dir = playerDirectory,
              FileManager.default.fileExists(atPath: dir.appendingPathComponent("index.html").path) else { return nil }
        return params.makeURL(playerDirectory: dir)
    }

    private var launch: RemoteLaunch? {
        if params.remote { return remote }
        if let dev = currentChartPlayerDevURL(), let url = params.makeURL(playerDirectory: dev) {
            return RemoteLaunch(url: url, readAccessURL: dev, scripts: [])
        }
        guard let url = playerURL, let dir = playerDirectory else { return nil }
        return RemoteLaunch(url: url, readAccessURL: dir, scripts: [])
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let launch, errorText == nil {
                ChartPlayerWebView(url: launch.url,
                                   readAccessURL: launch.readAccessURL,
                                   controller: controller,
                                   onMessage: handle,
                                   onLoadFailure: { errorText = $0 },
                                   userScripts: launch.scripts)
                    .ignoresSafeArea()
                if loading {
                    ProgressView().progressViewStyle(.circular).tint(.white)
                }
                if launch.silent {
                    Text("无音频")
                        .font(.caption)
                        .foregroundColor(.white)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.black.opacity(0.6), in: Capsule())
                        .padding(.trailing, 12)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .allowsHitTesting(false)
                }
            } else if params.remote && errorText == nil {
                VStack(spacing: 16) {
                    ProgressView().progressViewStyle(.circular).tint(.white)
                    Text(statusText).foregroundColor(.white)
                    if skinDownloading { Text("下载皮肤…").foregroundColor(.white) }
                    if audioPercent != nil && !audioSkipped {
                        Button("跳过") { skipAudio() }
                            .buttonStyle(.bordered)
                    }
                    Button("返回") { dismiss() }
                        .buttonStyle(.bordered)
                }
            } else {
                VStack(spacing: 16) {
                    Text(errorText ?? "预览资源缺失")
                        .foregroundColor(.white)
                    HStack(spacing: 16) {
                        if canRetry {
                            Button("重试") {
                                errorText = nil
                                canRetry = false
                                remote = nil
                                loading = true
                                attempt += 1
                            }
                            .buttonStyle(.bordered)
                        }
                        Button("返回") { dismiss() }
                            .buttonStyle(.bordered)
                    }
                }
            }
        }
        .task(id: attempt) { await prepareRemote() }
        .statusBarHidden(true)
        .hideHomeIndicator()
        .onAppear {
            controller.activateAudioSession()
            idleGuard.enter()
        }
        .onDisappear {
            audioTask?.cancel()
            controller.pause()
            controller.restoreAudioSession()
            idleGuard.exit()
        }
        .onChange(of: scenePhase) { phase in
            if phase != .active { controller.pause() }
        }
    }

    private func prepareRemote() async {
        guard params.remote, remote == nil, errorText == nil else { return }
        statusText = "下载谱面…"
        let devURL = currentChartPlayerDevURL()
        guard let bundleDir = playerDirectory else { errorText = "预览资源缺失"; return }
        let store = Self.sharedStore
        let musicId = params.musicId
        audioSkipped = false
        audioPercent = nil
        let audioTask = Task { try await store.audioFile(musicId: musicId) { progress in
            Task { @MainActor in
                statusText = "下载音频 \(Int(progress * 100))%"
                audioPercent = Int(progress * 100)
            }
        } }
        self.audioTask = audioTask
        defer { audioTask.cancel() }
        do {
            async let chart = store.chartText(musicId: musicId)
            // 开发模式：开发服务器自带皮肤，跳过皮肤下载。
            async let skin: URL? = devURL != nil ? nil : store.skinDirectory(onDownloading: {
                Task { @MainActor in skinDownloading = true }
            })
            let text = try await chart
            let skinDir = await skin
            skinDownloading = false
            // 音频：跳过或服务器没有音频时，URL 加 audio=0，由播放器静音播放。
            var audioURL: URL?
            do { audioURL = try await audioTask.value }
            catch MaimaiPreviewError.notFound { audioURL = nil }
            catch is CancellationError {
                if !audioSkipped { return }
            }
            let root = MaimaiPreviewResourceStore.defaultRootDirectory
            let player: URL
            if let devURL { player = devURL }
            else { player = try MaimaiPreviewResourceStore.stagePlayer(from: bundleDir, into: root, skinDirectory: skinDir) }
            var scripts: [WKUserScript] = []
            let source = MaimaiChartPreviewInjection.script(
                title: params.title, musicId: musicId, type: params.type, levelIndex: params.levelIndex,
                audio: audioURL.map { devURL != nil ? chartPlayerDevAudioPath(musicId: musicId) : "../audio/" + $0.lastPathComponent } ?? "", simai: text)
            scripts.append(WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true))
            var launchParams = params
            launchParams.audio = audioURL != nil
            guard let url = launchParams.makeURL(playerDirectory: player) else { errorText = "预览资源缺失"; return }
            remote = RemoteLaunch(url: url, readAccessURL: root, scripts: scripts, silent: audioURL == nil)
        } catch MaimaiPreviewError.notFound {
            canRetry = false
            errorText = "该谱面暂无预览"
        } catch is CancellationError {
            return
        } catch {
            canRetry = true
            errorText = "下载失败，点击重试"
        }
    }

    private static let sharedStore = MaimaiPreviewResourceStore()

    private func skipAudio() {
        audioSkipped = true
        audioTask?.cancel()
    }

    private func handle(_ message: ChartPlayerMessage) {
        switch message {
        case .ready:
            loading = false
            #if DEBUG
            // 验收用：`-chartPreviewEval "<js>"` 在播放器 ready 后执行（模拟点击播放、拖动进度条）。
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-chartPreviewEval"), i + 1 < args.count {
                controller.webView?.evaluateJavaScript(args[i + 1], completionHandler: nil)
            }
            #endif
        case .error(let text):
            errorText = text
        case .close:
            dismiss()
        case .bench(let json):
            ChartBenchOutput.emit(json)
        }
    }
}

/// 自动测速结果的输出：控制台（print + NSLog）和 Documents/chart-bench-<时间戳>.json。
enum ChartBenchOutput {
    static func emit(_ json: String) {
        print("CHART_BENCH " + json)
        NSLog("CHART_BENCH %@", json)
        guard let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let stamp = Int(Date().timeIntervalSince1970)
        try? json.write(to: dir.appendingPathComponent("chart-bench-\(stamp).json"), atomically: true, encoding: .utf8)
    }
}

#if DEBUG
/// SongDetailView 的 maimai 分支里的调试入口：选难度后进入预览。
struct MaimaiChartPreviewEntry: View {
    let song: MaimaiSongData

    @State private var selectedLevel = 3
    @State private var active = false
    /// nil：还没拿到 availability 或请求失败（退回列出全部难度）。
    @State private var availableLevels: [Int]?
    @State private var availabilityLoaded = false

    @AppStorage(chartPlayerDevURLKey) private var devURLText = ""

    private var devStatusText: String {
        if let url = normalizeDevServerURL(devURLText) { return "开发服务器：\(url.absoluteString)" }
        return "内置播放器"
    }

    private let labels = ["Basic", "Advanced", "Expert", "Master", "Re:Master"]

    var body: some View {
        VStack(spacing: 4) {
        HStack {
            Text("谱面预览（原型）")
                .font(.system(size: 20))
                .bold()
            Spacer()
            Menu {
                ForEach(Array(song.level.enumerated()), id: \.offset) { index, level in
                    if level != "" && level != "0" && (availableLevels?.contains(index) ?? true) {
                        Button("\(index < labels.count ? labels[index] : "Lv\(index)") \(level)") {
                            selectedLevel = index
                            active = true
                        }
                    }
                }
            } label: {
                Label(noPreview ? "暂无预览" : "选择难度", systemImage: "play.circle")
            }
            .disabled(noPreview)
        }
        HStack {
            Text("播放器开发服务器")
                .font(.footnote)
            TextField("http://192.168.x.x:5180", text: $devURLText)
                .font(.footnote)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .textFieldStyle(.roundedBorder)
        }
        Text(devStatusText)
            .font(.caption2)
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding([.horizontal, .top])
        .fullScreenCover(isPresented: $active) {
            MaimaiChartPreviewView(params: MaimaiChartPreviewParams(musicId: song.musicId,
                                                                    type: song.type,
                                                                    levelIndex: selectedLevel,
                                                                    debug: true,
                                                                    remote: true,
                                                                    title: song.title))
        }
        .task {
            guard !availabilityLoaded else { return }
            if let a = try? await Self.store.fetchAvailability() {
                availabilityLoaded = true
                availableLevels = a.levels(musicId: song.musicId) ?? []
            }
        }
    }

    private static let store = MaimaiPreviewResourceStore()

    private var noPreview: Bool {
        guard let levels = availableLevels else { return false }
        return levels.isEmpty
    }
}
#endif
