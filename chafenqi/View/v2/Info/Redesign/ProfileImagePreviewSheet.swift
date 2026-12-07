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

/// Large artwork + name/subtitle + "保存到相册".
struct ProfileImagePreviewSheet: View {
    let item: ProfilePreviewItem
    let theme: SongGameTheme

    @State private var image: UIImage?
    @StateObject private var saver = ProfileImageSaver()
    @ObservedObject private var toastModel = AlertToastModel.shared
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 16) {
            ProfileRemoteImage(url: item.url, contentMode: .fit, loadedImage: $image)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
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

            Button {
                saver.save(image)
            } label: {
                Label("保存到相册", systemImage: "square.and.arrow.down")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
                    .frame(maxWidth: .infinity, minHeight: 28)
            }
            .buttonStyle(.borderedProminent)
            .tint(theme.primaryColor(for: colorScheme))
            .disabled(image == nil)
        }
        .padding(20)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .toast(isPresenting: $toastModel.show, duration: 3, tapToDismiss: true) {
            toastModel.toast
        }
    }
}
