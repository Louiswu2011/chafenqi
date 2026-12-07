//
//  ProfileCollectionComponents.swift
//  chafenqi
//
//  Building blocks shared by the collection sub pages (chips, empty state, toast).
//

import SwiftUI
import AlertToast

// MARK: - Chip row

struct ProfileChipOption<Value: Hashable>: Identifiable {
    let title: String
    var count: Int?
    /// `nil` stands for the "全部" chip.
    let value: Value?

    var id: String { "\(title)|\(value.map { "\($0)" } ?? "all")" }
}

/// Horizontally scrolling filter capsules; each keeps a 44pt tall hit area.
struct ProfileChipRow<Value: Hashable>: View {
    let options: [ProfileChipOption<Value>]
    @Binding var selection: Value?
    let theme: SongGameTheme

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options) { option in
                    let selected = selection == option.value
                    Button {
                        selection = option.value
                    } label: {
                        HStack(spacing: 4) {
                            Text(option.title)
                            if let count = option.count {
                                Text("\(count)")
                                    .monospacedDigit()
                                    .opacity(0.7)
                            }
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(selected ? theme.primaryButtonForegroundColor(for: colorScheme) : .primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            selected ? theme.primaryColor(for: colorScheme) : Color(.tertiarySystemFill),
                            in: Capsule()
                        )
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
        }
    }
}

extension View {
    /// Chip bar as the first, background-less row of a grouped list.
    func profileChipRowStyle() -> some View {
        self
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
    }
}

// MARK: - Empty result

/// Shown on top of an empty list: system search state for plain text searches,
/// otherwise a state with a "重置筛选" button.
struct ProfileFilterEmptyView: View {
    @Binding var filter: ProfileListFilter
    let theme: SongGameTheme
    var emptyTitle: String = "暂无内容"

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        switch filter.emptyResult {
        case .search(let text):
            ContentUnavailableView.search(text: text)
        case .resetFilter:
            ContentUnavailableView {
                Label("未找到匹配项", systemImage: "magnifyingglass")
            } description: {
                Text("尝试更改搜索关键词或清除当前筛选条件。")
            } actions: {
                Button {
                    filter.reset()
                } label: {
                    Text("重置筛选")
                        .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.primaryColor(for: colorScheme))
            }
        case .none:
            ContentUnavailableView(emptyTitle, systemImage: "tray")
        }
    }
}

/// Empty state for pages that only have a search field (no chips to reset).
struct ProfileQueryEmptyView: View {
    let query: String
    var emptyTitle: String = "暂无内容"

    var body: some View {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            ContentUnavailableView(emptyTitle, systemImage: "tray")
        } else {
            ContentUnavailableView.search(text: trimmed)
        }
    }
}

// MARK: - Toast

private struct ProfileToastModifier: ViewModifier {
    @ObservedObject private var toastModel = AlertToastModel.shared

    func body(content: Content) -> some View {
        content.toast(isPresenting: $toastModel.show, duration: 1.5, tapToDismiss: true) {
            toastModel.toast
        }
    }
}

extension View {
    /// HUD host for the page (copy / save-to-photos feedback).
    func profileToast() -> some View {
        modifier(ProfileToastModifier())
    }
}

enum ProfileToast {
    @MainActor
    static func showCopied(_ message: String) {
        AlertToastModel.shared.toast = AlertToast(displayMode: .hud, type: .complete(.green), title: message)
    }
}

// MARK: - Thumbnails

/// Square rounded thumbnail used by the rich list rows.
struct ProfileThumbnail: View {
    let url: URL?
    var size: CGFloat = 48
    var cornerRadius: CGFloat = 10

    var body: some View {
        ProfileRemoteImage(url: url, contentMode: .fill)
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

/// Soft green `×N` count pill.
struct ProfileCountPill: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.subheadline.weight(.bold))
            .monospacedDigit()
            .foregroundStyle(Color(.systemGreen))
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(Color(.systemGreen).opacity(0.14), in: Capsule())
    }
}
