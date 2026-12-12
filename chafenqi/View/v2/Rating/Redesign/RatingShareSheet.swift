//
//  RatingShareSheet.swift
//  chafenqi
//
//  Sheet that shows the generated B30/B50 image, with save / share actions and a full screen viewer.
//

import SwiftUI

struct RatingShareSheet: View {
    let isMaimai: Bool

    @State private var model: RatingShareModel
    @State private var isViewerPresented = false
    @State private var saver: ImageSaver?
    @State private var toastMessage: String?
    @State private var saveFeedback = 0

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(user: CFQNUser) {
        let isMaimai = user.currentMode == 1
        let timestamp = isMaimai ? (user.maimai.info.last?.timestamp ?? 0) : (user.chunithm.info.last?.timestamp ?? 0)
        let key = RatingShareImageCache.key(username: user.username, isMaimai: isMaimai, latestUploadTimestamp: timestamp)
        let token = user.jwtToken
        self.isMaimai = isMaimai
        _model = State(initialValue: RatingShareModel(cacheKey: key) {
            if isMaimai {
                await CFQImageServer.getMaimaiB50Image(authToken: token)
            } else {
                await CFQImageServer.getChunithmB30Image(authToken: token)
            }
        })
    }

    private var title: String { isMaimai ? "B50 分表" : "B30 分表" }

    var body: some View {
        NavigationStack {
            ScrollView {
                phaseContent
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) { actionBar }
            .overlay(alignment: .bottom) { toast }
        }
        .task { await model.start() }
        .fullScreenCover(isPresented: $isViewerPresented) {
            if case .ready(let image) = model.phase {
                RatingShareViewer(image: image, title: title)
            }
        }
        .sensoryFeedback(.success, trigger: saveFeedback)
        .presentationDragIndicator(.visible)
    }

    // MARK: - Phases

    @ViewBuilder
    private var phaseContent: some View {
        switch model.phase {
        case .loading, .slow:
            VStack(spacing: 16) {
                skeleton
                HStack(spacing: 8) {
                    ProgressView()
                    Text(model.phase == .slow ? "生成时间比平时长，请稍候…" : "正在生成分表…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        case .failed:
            ContentUnavailableView {
                Label("分表生成失败", systemImage: "exclamationmark.triangle")
            } description: {
                Text("渲染服务暂时没有响应，请稍后重试。你的成绩数据不受影响。")
            } actions: {
                Button("重试") {
                    Task { await model.start(force: true) }
                }
                .buttonStyle(.borderedProminent)
            }
        case .ready(let image):
            VStack(spacing: 12) {
                Button {
                    isViewerPresented = true
                } label: {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(.rect(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("查看分表大图")
                VStack(spacing: 2) {
                    Text(model.isFromCache ? "本次会话已生成过，直接复用" : "刚刚生成")
                    Text("轻点图片可全屏查看并放大。")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            }
        }
    }

    private var skeleton: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 6)
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous).frame(width: 90, height: 14)
                    RoundedRectangle(cornerRadius: 6, style: .continuous).frame(width: 120, height: 10)
                }
                Spacer()
                RoundedRectangle(cornerRadius: 6, style: .continuous).frame(width: 74, height: 26)
            }
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(0..<36, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 6, style: .continuous).aspectRatio(1, contentMode: .fit)
                }
            }
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(0..<18, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 6, style: .continuous).aspectRatio(1, contentMode: .fit)
                }
            }
        }
        .foregroundStyle(Color(.tertiarySystemFill))
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 14, style: .continuous))
        .accessibilityHidden(true)
    }

    // MARK: - Actions

    private var readyImage: UIImage? {
        if case .ready(let image) = model.phase { image } else { nil }
    }

    private var actionBar: some View {
        HStack(spacing: 12) {
            Button {
                if let readyImage { save(readyImage) }
            } label: {
                Label("存储到相册", systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(readyImage == nil)

            if let readyImage {
                ShareLink(
                    item: Image(uiImage: readyImage),
                    preview: SharePreview(title, image: Image(uiImage: readyImage))
                ) {
                    Label("分享…", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button {} label: {
                    Label("分享…", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(true)
            }
        }
        .controlSize(.large)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    @ViewBuilder
    private var toast: some View {
        if let toastMessage {
            Text(toastMessage)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: .capsule)
                .padding(.bottom, 90)
                .transition(.opacity)
                .task(id: toastMessage) {
                    try? await Task.sleep(for: .seconds(1.8))
                    guard !Task.isCancelled else { return }
                    withAnimation(reduceMotion ? nil : .smooth) { self.toastMessage = nil }
                }
        }
    }

    private func save(_ image: UIImage) {
        let saver = ImageSaver()
        self.saver = saver
        saver.successHandler = {
            self.saver = nil
            saveFeedback += 1
            withAnimation(reduceMotion ? nil : .smooth) { toastMessage = "已存储到相册" }
        }
        saver.errorHandler = { _ in
            self.saver = nil
            withAnimation(reduceMotion ? nil : .smooth) { toastMessage = "保存失败，请检查相册权限" }
        }
        saver.writeToPhotoAlbum(image: image)
    }
}

/// Full screen viewer: tap toggles between fit-to-width and 2x.
struct RatingShareViewer: View {
    let image: UIImage
    let title: String

    @State private var isZoomed = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .containerRelativeFrame(.horizontal) { width, _ in isZoomed ? width * 2 : width }
                .onTapGesture {
                    withAnimation(reduceMotion ? nil : .smooth) { isZoomed.toggle() }
                }
                .accessibilityLabel(title)
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(isZoomed ? "还原" : "放大")
        }
        .background(Color.black)
        .overlay(alignment: .top) {
            HStack {
                Button("关闭", systemImage: "xmark") { dismiss() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.circle)
                Spacer()
                Text(isZoomed ? "轻点图片还原" : "轻点图片放大")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                ShareLink(item: Image(uiImage: image), preview: SharePreview(title, image: Image(uiImage: image))) {
                    Image(systemName: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .tint(.white)
        }
        .preferredColorScheme(.dark)
    }
}
