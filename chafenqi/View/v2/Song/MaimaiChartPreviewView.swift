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

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(WeakScriptMessageHandler(context.coordinator), name: "chartPlayer")
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.isOpaque = false
        webView.backgroundColor = .black
        controller.webView = webView
        webView.loadFileURL(url, allowingReadAccessTo: readAccessURL)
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

struct MaimaiChartPreviewView: View {
    let params: MaimaiChartPreviewParams

    @Environment(\.presentationMode) private var presentationMode
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var controller = ChartPlayerController()
    @State private var loading = true
    @State private var errorText: String?

    private var playerDirectory: URL? {
        Bundle.main.resourceURL?.appendingPathComponent("ChartPlayer", isDirectory: true)
    }

    private var playerURL: URL? {
        guard let dir = playerDirectory,
              FileManager.default.fileExists(atPath: dir.appendingPathComponent("index.html").path) else { return nil }
        return params.makeURL(playerDirectory: dir)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let url = playerURL, let dir = playerDirectory, errorText == nil {
                ChartPlayerWebView(url: url,
                                   readAccessURL: dir,
                                   controller: controller,
                                   onMessage: handle,
                                   onLoadFailure: { errorText = $0 })
                    .ignoresSafeArea(edges: .bottom)
                if loading {
                    ProgressView().progressViewStyle(.circular).tint(.white)
                }
            } else {
                VStack(spacing: 16) {
                    Text(errorText ?? "预览资源缺失")
                        .foregroundColor(.white)
                    Button("返回") { presentationMode.wrappedValue.dismiss() }
                        .buttonStyle(.bordered)
                }
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            controller.activateAudioSession()
            if params.bench { UIApplication.shared.isIdleTimerDisabled = true }
        }
        .onDisappear {
            controller.pause()
            controller.restoreAudioSession()
            if params.bench { UIApplication.shared.isIdleTimerDisabled = false }
        }
        .onChange(of: scenePhase) { phase in
            if phase != .active { controller.pause() }
        }
    }

    private func handle(_ message: ChartPlayerMessage) {
        switch message {
        case .ready:
            loading = false
        case .error(let text):
            errorText = text
        case .close:
            presentationMode.wrappedValue.dismiss()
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

    private let labels = ["Basic", "Advanced", "Expert", "Master", "Re:Master"]

    var body: some View {
        HStack {
            Text("谱面预览（原型）")
                .font(.system(size: 20))
                .bold()
            Spacer()
            Menu {
                ForEach(Array(song.level.enumerated()), id: \.offset) { index, level in
                    if level != "" && level != "0" {
                        Button("\(index < labels.count ? labels[index] : "Lv\(index)") \(level)") {
                            selectedLevel = index
                            active = true
                        }
                    }
                }
            } label: {
                Label("选择难度", systemImage: "play.circle")
            }
            NavigationLink(isActive: $active) {
                MaimaiChartPreviewView(params: MaimaiChartPreviewParams(musicId: song.musicId,
                                                                        type: song.type,
                                                                        levelIndex: selectedLevel,
                                                                        debug: true))
            } label: {
                EmptyView()
            }
            .frame(width: 0, height: 0)
            .opacity(0)
        }
        .padding([.horizontal, .top])
    }
}
#endif
