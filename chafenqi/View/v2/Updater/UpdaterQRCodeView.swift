//
//  UpdaterQRCodeView.swift
//  chafenqi
//
//  Created by xinyue on 2023/6/20.
//

import SwiftUI
import AlertToast

struct UpdaterQRCodeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL

    @State private var selectedMode: Int
    @State private var activeImageSaver: ImageSaver?
    @State private var isSaving = false
    @State private var qrFailed = false
    @State private var showSaveToast = false
    @State private var saveToast = AlertToast(displayMode: .hud, type: .regular)

    var maiStr: String = ""
    var chuStr: String = ""

    let initialSelectedMode: Int

    static func initialMode(for game: UpdaterGameKind) -> Int {
        game.qrCodeMode
    }

    init(maiStr: String = "", chuStr: String = "", initialGame: UpdaterGameKind = .maimai) {
        self.maiStr = maiStr
        self.chuStr = chuStr
        let mode = Self.initialMode(for: initialGame)
        self.initialSelectedMode = mode
        _selectedMode = State(initialValue: mode)
    }

    private var currentGame: UpdaterGameKind {
        UpdaterGameKind(mode: selectedMode)
    }

    private var currentString: String {
        currentGame == .maimai ? maiStr : chuStr
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Picker("选择游戏", selection: $selectedMode) {
                        Text("舞萌DX").tag(1)
                        Text("中二节奏").tag(0)
                    }
                    .pickerStyle(.segmented)

                    QRCodeStaticCard(
                        qrString: currentString,
                        game: currentGame
                    )
                    .padding(.top, 4)

                    Text("保存到相册后，在微信「扫一扫」右上角从相册选取；也可用另一台设备扫码")
                        .font(.caption)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)

                    VStack(spacing: 10) {
                        Button {
                            saveQRCodeWithRenderer()
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: "photo.on.rectangle.angled")
                                Text("保存二维码至相册")
                            }
                            .font(.headline)
                            .foregroundStyle(currentGame.theme.primaryButtonForegroundColor(for: colorScheme))
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 50)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(currentGame.theme.primaryColor(for: colorScheme))
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(currentString.isEmpty || qrFailed || isSaving)
                        .opacity(currentString.isEmpty || qrFailed || isSaving ? 0.45 : 1)

                        Button {
                            if let url = URL(string: "weixin://scanqrcode") {
                                openURL(url) { accepted in
                                    if !accepted {
                                        saveToast = AlertToast(displayMode: .hud, type: .error(.red), title: "未能打开微信，请手动打开微信扫一扫")
                                        showSaveToast = true
                                    }
                                }
                            }
                        } label: {
                            Text("打开微信扫一扫")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(currentGame.theme.primaryColor(for: colorScheme))
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 46)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(Color(.tertiarySystemFill))
                                )
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 2)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("传分二维码")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .task(id: currentString) {
                qrFailed = !currentString.isEmpty && currentString.makeQRCode(correctionLevel: "H") == nil
            }
            .toast(isPresenting: $showSaveToast) {
                saveToast
            }
        }
    }

    @MainActor
    private func saveQRCodeWithRenderer() {
        guard !isSaving else { return }
        guard !currentString.isEmpty else {
            saveToast = AlertToast(displayMode: .hud, type: .error(.red), title: "暂无可用传分链接")
            showSaveToast = true
            return
        }

        guard currentString.makeQRCode(correctionLevel: "H") != nil else {
            qrFailed = true
            return
        }

        let exportView = QRCodeExportCanvas(qrString: currentString, game: currentGame)
            .environment(\.colorScheme, .light)

        let renderer = ImageRenderer(content: exportView)
        renderer.scale = 3.0

        isSaving = true
        guard let image = renderer.uiImage else {
            isSaving = false
            saveToast = AlertToast(displayMode: .hud, type: .error(.red), title: "生成二维码图片失败")
            showSaveToast = true
            return
        }

        let saver = ImageSaver()
        activeImageSaver = saver
        saver.successHandler = { [self] in
            activeImageSaver = nil
            isSaving = false
            print("[Updater] Successfully saved QR code.")
            saveToast = AlertToast(displayMode: .hud, type: .complete(.green), title: "已保存至相册")
            showSaveToast = true
        }
        saver.errorHandler = { [self] error in
            activeImageSaver = nil
            isSaving = false
            print("[Updater] Failed to save QR code. \(error.localizedDescription)")
            saveToast = AlertToast(displayMode: .hud, type: .error(.red), title: "保存失败", subTitle: "请检查相册权限或存储空间")
            showSaveToast = true
        }
        saver.writeToPhotoAlbum(image: image)
    }
}

// MARK: - Forced-White Quiet Zone QR Card

private struct QRCodeStaticCard: View {
    let qrString: String
    let game: UpdaterGameKind

    var body: some View {
        VStack(spacing: 14) {
            QRCode(string: qrString, overlayImage: "Icon")

            VStack(spacing: 3) {
                Text(game.qrCardTitle)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(game.theme.primaryColor(for: .light))

                Text("包含账号凭证，请勿分享给他人")
                    .font(.caption2)
                    .foregroundStyle(Color(white: 0.45))
            }
        }
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.08), radius: 16, y: 6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.black.opacity(0.06), lineWidth: 0.5)
        )
    }
}

private struct QRCodeExportCanvas: View {
    let qrString: String
    let game: UpdaterGameKind

    var body: some View {
        QRCodeStaticCard(qrString: qrString, game: game)
            .padding(20)
            .background(Color.white)
    }
}

// MARK: Single QR Code

struct QRCode: View {
    var string: String
    var overlayImage: String

    @State private var image: UIImage?
    @State private var failed = false

    init(string: String, overlayImage: String) {
        self.string = string
        self.overlayImage = overlayImage
        _image = State(initialValue: QRCodeGenerator.cached(string, level: "H"))
    }

    var body: some View {
        ZStack {
            if string.isEmpty {
                placeholder(icon: "qrcode", text: "请先登录后生成")
            } else if failed {
                placeholder(icon: "exclamationmark.triangle", text: "二维码生成失败")
            } else {
                if let image {
                    Image(uiImage: image)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 200, height: 200)

                    Image(overlayImage)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 40, height: 40)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .padding(3)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(Color.white)
                                .shadow(color: Color.black.opacity(0.14), radius: 4, y: 1)
                        )
                } else {
                    Color.clear.frame(width: 200, height: 200)
                }
            }
        }
        .task(id: string) {
            guard !string.isEmpty else { image = nil; failed = false; return }
            let result = string.makeQRCode(correctionLevel: "H")
            image = result
            failed = result == nil
        }
    }

    private func placeholder(icon: String, text: String) -> some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(Color(white: 0.96))
            .frame(width: 200, height: 200)
            .overlay {
                VStack(spacing: 8) {
                    Image(systemName: icon)
                        .font(.largeTitle)
                        .foregroundStyle(Color(white: 0.55))
                    Text(text)
                        .font(.caption)
                        .foregroundStyle(Color(white: 0.45))
                }
            }
    }
}

struct UpdaterQRCode_Previews: PreviewProvider {
    static var previews: some View {
        UpdaterQRCodeView(
            maiStr: "testString1testString1testString1testString1testString1testString1",
            chuStr: "testString2testString2testString2testString2testString2testString2testString2",
            initialGame: .maimai
        )
    }
}

// MARK: ImageSaver

class ImageSaver: NSObject {
    var successHandler: (() -> Void)?
    var errorHandler: ((Error) -> Void)?
    private var inFlightSelf: ImageSaver?

    func writeToPhotoAlbum(image: UIImage) {
        inFlightSelf = self
        UIImageWriteToSavedPhotosAlbum(image, self, #selector(saveCompleted), nil)
    }

    @objc func saveCompleted(_ image: UIImage, didFinishSavingWithError error: Error?, contextInfo: UnsafeRawPointer) {
        inFlightSelf = nil
        if let error = error {
            errorHandler?(error)
        } else {
            successHandler?()
        }
    }
}
