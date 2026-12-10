import SwiftUI
import UIKit
import PencilKit

/// 导出图片 Sheet：选范围、预览，分享或存储到相册。
struct ChuniChartExportSheet: View {
    let image: UIImage
    let request: ChuniChartExportRequest
    @Binding var columns: [ClosedRange<CGFloat>]?

    @State private var range: ChuniChartExportRange
    @State private var previewImage: UIImage?
    @State private var fullImage: UIImage?
    @State private var previewBoxSize: CGSize = .zero
    @State private var saver: ImageSaver?
    @State private var toastMessage: String?
    @State private var saveFeedback = 0

    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(image: UIImage, request: ChuniChartExportRequest, columns: Binding<[ClosedRange<CGFloat>]?>) {
        self.image = image
        self.request = request
        _columns = columns
        _range = State(initialValue: ChuniChartViewerLogic.defaultExportRange(hasDrawing: !request.drawing.strokes.isEmpty))
    }

    private var hasDrawing: Bool { !request.drawing.strokes.isEmpty }
    private var isLandscape: Bool { verticalSizeClass == .compact }
    private var imagePixelSize: CGSize { CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale) }
    private var title: String { "谱面导出" }

    private struct RenderKey: Equatable {
        var range: ChuniChartExportRange
        var box: CGSize
    }

    var body: some View {
        NavigationStack {
            Group {
                if isLandscape {
                    HStack(alignment: .top, spacing: 16) {
                        previewBox
                        VStack(spacing: 14) {
                            picker
                            shareButton
                            saveButton
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    VStack(spacing: 14) {
                        previewBox
                        picker
                        HStack(spacing: 10) {
                            shareButton
                            saveButton
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .navigationTitle("导出图片")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            .overlay(alignment: .bottom) { toast }
        }
        .environment(\.colorScheme, .dark)
        .task(id: RenderKey(range: range, box: previewBoxSize)) { await render() }
        .sensoryFeedback(.success, trigger: saveFeedback)
        .presentationDragIndicator(.visible)
    }

    // MARK: - 子视图

    private var picker: some View {
        Picker("导出范围", selection: $range) {
            ForEach(ChuniChartViewerLogic.availableExportRanges(hasDrawing: hasDrawing)) { option in
                Text(option.title).tag(option)
            }
        }
        .pickerStyle(.segmented)
    }

    private var previewBox: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.black)
            if let previewImage {
                Image(uiImage: previewImage)
                    .resizable()
                    .scaledToFit()
                    .clipShape(.rect(cornerRadius: 12, style: .continuous))
                    .accessibilityLabel("导出预览")
            } else {
                ProgressView()
            }
        }
        .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 0.5) }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { previewBoxSize = $0 }
    }

    @ViewBuilder
    private var shareButton: some View {
        if let fullImage {
            ShareLink(item: Image(uiImage: fullImage), preview: SharePreview(title, image: Image(uiImage: fullImage))) {
                Label("分享…", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        } else {
            Button {} label: {
                Label("分享…", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(true)
        }
    }

    private var saveButton: some View {
        Button {
            if let fullImage { save(fullImage) }
        } label: {
            Label("存储到相册", systemImage: "square.and.arrow.down")
                .frame(maxWidth: .infinity, minHeight: 50)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(fullImage == nil)
    }

    @ViewBuilder
    private var toast: some View {
        if let toastMessage {
            Text(toastMessage)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: .capsule)
                .padding(.bottom, 80)
                .transition(.opacity)
                .task(id: toastMessage) {
                    try? await Task.sleep(for: .seconds(1.8))
                    guard !Task.isCancelled else { return }
                    withAnimation(reduceMotion ? nil : .smooth) { self.toastMessage = nil }
                }
        }
    }

    // MARK: - 渲染与保存

    private func render() async {
        fullImage = nil
        if range == .doodle, columns == nil {
            columns = await Self.detectColumns(in: image)
        }
        guard let rect = ChuniChartViewerLogic.exportRect(
            range: range, imagePixelSize: imagePixelSize, visibleRect: request.visibleRect,
            drawingBounds: hasDrawing ? request.drawing.bounds : nil, columns: columns ?? []),
              rect.width > 0, rect.height > 0 else {
            previewImage = nil
            return
        }
        // 预览：≤ 2× 预览框尺寸；原尺寸图随后生成，供分享和保存。
        var scale: CGFloat = 1
        if previewBoxSize.width > 0, previewBoxSize.height > 0 {
            scale = min(1, 2 * previewBoxSize.width / rect.width, 2 * previewBoxSize.height / rect.height)
        }
        let source = image
        let drawing = request.drawing
        let small = await Task.detached(priority: .userInitiated) {
            ChuniChartExportRenderer.render(image: source, drawing: drawing, rect: rect, scale: scale)
        }.value
        guard !Task.isCancelled else { return }
        previewImage = small
        if scale >= 1 {
            fullImage = small
            return
        }
        let full = await Task.detached(priority: .userInitiated) {
            ChuniChartExportRenderer.render(image: source, drawing: drawing, rect: rect, scale: 1)
        }.value
        guard !Task.isCancelled else { return }
        fullImage = full
    }

    private static func detectColumns(in image: UIImage) async -> [ClosedRange<CGFloat>] {
        guard let cgImage = image.cgImage else { return [] }
        return await Task.detached(priority: .userInitiated) {
            ChuniChartColumnDetector.columns(in: cgImage)
        }.value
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
