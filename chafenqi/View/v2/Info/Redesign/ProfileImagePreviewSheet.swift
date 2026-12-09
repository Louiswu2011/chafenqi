//
//  ProfileImagePreviewSheet.swift
//  chafenqi
//

import SwiftUI
import AlertToast

struct ProfilePreviewItem: Identifiable {
    let title: String
    var subtitle: String?
    let url: URL?

    var id: String { "\(title)|\(url?.absoluteString ?? "")" }
}

enum ProfilePreviewSaveState: Equatable {
    case empty
    case loading
    case failed
    case ready
    case saving

    var isSaveEnabled: Bool { self == .ready }

    var buttonTitle: String {
        switch self {
        case .empty: return "暂无可保存图片"
        case .loading: return "图片加载中..."
        case .failed: return "加载失败，无法保存"
        case .ready: return "保存到相册"
        case .saving: return "正在保存..."
        }
    }

    static func resolve(
        url: URL?,
        loadedImage: ProfileLoadedImage?,
        phase: ProfileRemoteImagePhase,
        isSaving: Bool
    ) -> ProfilePreviewSaveState {
        if isSaving { return .saving }
        guard let url else { return .empty }
        if loadedImage?.image(matching: url) != nil { return .ready }
        switch phase {
        case .empty: return .empty
        case .loading: return .loading
        case .failed: return .failed
        case .loaded: return .loading
        }
    }
}

/// Large artwork + name/subtitle + "保存到相册" with isolated local HUD toast.
struct ProfileImagePreviewSheet: View {
    let item: ProfilePreviewItem
    let theme: SongGameTheme

    @State private var loadedImage: ProfileLoadedImage?
    @State private var phase: ProfileRemoteImagePhase
    @State private var retryID = 0
    @State private var localToast: ProfileToastEvent?
    @StateObject private var saver = ProfileImageSaver(onFeedback: { _ in })
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    init(item: ProfilePreviewItem, theme: SongGameTheme) {
        self.item = item
        self.theme = theme
        _phase = State(initialValue: item.url == nil ? .empty : .loading)
    }

    private var saveState: ProfilePreviewSaveState {
        ProfilePreviewSaveState.resolve(
            url: item.url,
            loadedImage: loadedImage,
            phase: phase,
            isSaving: saver.isSaving
        )
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                artworkArea
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                VStack(spacing: 4) {
                    Text(item.title)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                    if let subtitle = item.subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }

                saveButton
            }
            .padding(20)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onChange(of: item.url) { _, newURL in
            loadedImage = ProfileLoadedImage.reconciled(loadedImage, for: newURL)
            phase = newURL == nil ? .empty : .loading
        }
        .onChange(of: saver.lastFeedback) { _, event in
            guard let event else { return }
            localToast = event
        }
        .toast(
            isPresenting: Binding(
                get: { localToast != nil },
                set: { if !$0 { localToast = nil } }
            ),
            duration: 3,
            tapToDismiss: true
        ) {
            localToast?.makeAlertToast() ?? AlertToast(displayMode: .hud, type: .regular)
        }
    }

    private var artworkArea: some View {
        ProfileRemoteImage(
            url: item.url,
            contentMode: .fit,
            loadedImage: $loadedImage,
            retryID: retryID,
            phase: $phase
        )
        .accessibilityHidden(item.url == nil || phase == .failed)
        .overlay {
            if item.url == nil {
                VStack(spacing: 8) {
                    Image(systemName: "photo")
                        .font(.largeTitle)
                        .foregroundStyle(.tertiary)
                    Text("暂无图片")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.tertiarySystemFill))
            } else if phase == .failed {
                VStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text("图片加载失败")
                        .font(.subheadline.weight(.semibold))
                    Text("请检查网络连接后重试。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("重试") {
                        loadedImage = nil
                        phase = .loading
                        retryID += 1
                    }
                    .buttonStyle(.bordered)
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.tertiarySystemFill))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var saveButton: some View {
        Button {
            saver.save(loadedImage, expectedURL: item.url)
        } label: {
            Group {
                if saveState == .saving {
                    HStack(spacing: 8) {
                        ProgressView()
                            .tint(theme.primaryButtonForegroundColor(for: colorScheme))
                        Text(saveState.buttonTitle)
                    }
                } else {
                    Label(saveState.buttonTitle, systemImage: "square.and.arrow.down")
                }
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
            .frame(maxWidth: .infinity, minHeight: 28)
        }
        .buttonStyle(.borderedProminent)
        .tint(theme.primaryColor(for: colorScheme))
        .disabled(!saveState.isSaveEnabled)
    }
}
