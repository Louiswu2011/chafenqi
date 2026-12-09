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
    var isDisabled: Bool = false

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
                    .disabled(option.isDisabled)
                    .opacity(option.isDisabled ? 0.45 : 1)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
        }
    }
}

extension View {
    /// Pins the chip bar under the search field, outside the list. A chip row inside the `List` (first row, zero insets,
    /// horizontal ScrollView) disappears on pull-down and may not come back, so it is hosted as a top safe-area inset.
    @ViewBuilder
    func profileChipBar<Bar: View>(isVisible: Bool = true, @ViewBuilder _ bar: () -> Bar) -> some View {
        if isVisible {
            safeAreaInset(edge: .top, spacing: 0) {
                bar()
                    .padding(.top, ProfileChipBarMetrics.topAdjust)
                    .padding(.bottom, ProfileChipBarMetrics.bottomAdjust)
                    .frame(maxWidth: .infinity)
                    .background(Color(.systemGroupedBackground))
            }
        } else {
            self
        }
    }
}

enum ProfileChipBarMetrics {
    /// The 44pt hit area leaves ~7pt around the 30pt capsules; these trim the gaps so the space between
    /// search field and capsules equals the space between capsules and the first content (~12pt).
    static let topAdjust: CGFloat = -10
    static let bottomAdjust: CGFloat = -8
}

// MARK: - Empty result

/// Shown on top of an empty list: system search state for plain text searches,
/// otherwise a state with actions to clear chip filters (keeping search) and/or reset all.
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
                Text(
                    filter.hasBothQueryAndChipFilter
                        ? "当前搜索词与筛选条件组合没有匹配结果。"
                        : "尝试更改搜索关键词或清除当前筛选条件。"
                )
            } actions: {
                if filter.hasBothQueryAndChipFilter {
                    Button {
                        filter.clearChipFilters()
                    } label: {
                        Text("清除筛选条件")
                            .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.primaryColor(for: colorScheme))

                    Button("重置全部") {
                        filter.reset()
                    }
                    .buttonStyle(.bordered)
                } else {
                    Button {
                        filter.reset()
                    } label: {
                        Text("重置筛选")
                            .foregroundStyle(theme.primaryButtonForegroundColor(for: colorScheme))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.primaryColor(for: colorScheme))
                }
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

enum ProfileToast {
    @MainActor
    static func show(_ event: ProfileToastEvent) {
        AlertToastModel.shared.present(event.makeAlertToast())
    }

    @MainActor
    static func showCopied(_ message: String) {
        show(ProfileToastEvent(isSuccess: true, title: message))
    }
}

// MARK: - Thumbnails

/// Square rounded thumbnail used by the rich list rows.
struct ProfileThumbnail: View {
    let url: URL?
    var size: CGFloat = 48
    var cornerRadius: CGFloat = 10
    var maxPixelSize: Int? = 160

    var body: some View {
        ProfileRemoteImage(url: url, contentMode: .fill, maxPixelSize: maxPixelSize)
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

// MARK: - Search debounce

struct ProfileSearchDebounceModifier: ViewModifier {
    let rawQuery: String
    @Binding var debouncedQuery: String
    var delayNanoseconds: UInt64 = ProfileDebouncedQuery.defaultDelayNanoseconds

    func body(content: Content) -> some View {
        content
            .task(id: rawQuery) {
                await ProfileDebouncedQuery.apply(
                    rawQuery: rawQuery,
                    delayNanoseconds: delayNanoseconds
                ) { settled in
                    if debouncedQuery != settled {
                        debouncedQuery = settled
                    }
                }
            }
    }
}

extension View {
    /// Keeps the search field in the navigation bar drawer from the first frame, so it does not pop in or out.
    func profileSearchable(text: Binding<String>, prompt: String) -> some View {
        searchable(text: text, placement: .navigationBarDrawer(displayMode: .always), prompt: prompt)
    }

    func profileDebouncedQuery(
        _ rawQuery: String,
        debouncedQuery: Binding<String>,
        delayNanoseconds: UInt64 = ProfileDebouncedQuery.defaultDelayNanoseconds
    ) -> some View {
        modifier(
            ProfileSearchDebounceModifier(
                rawQuery: rawQuery,
                debouncedQuery: debouncedQuery,
                delayNanoseconds: delayNanoseconds
            )
        )
    }

    /// Debounces `searchText` into `filter.query` and clears `searchText` when `filter.reset()` empties `filter.query`.
    func profileDebouncedFilterQuery(
        _ searchText: Binding<String>,
        filter: Binding<ProfileListFilter>,
        delayNanoseconds: UInt64 = ProfileDebouncedQuery.defaultDelayNanoseconds
    ) -> some View {
        profileDebouncedQuery(
            searchText.wrappedValue,
            debouncedQuery: filter.query,
            delayNanoseconds: delayNanoseconds
        )
        .onChange(of: filter.wrappedValue.query) { _, newValue in
            if newValue.isEmpty && !searchText.wrappedValue.isEmpty {
                searchText.wrappedValue = ""
            }
        }
    }
}

/// Soft green `×N` count pill.
struct ProfileCountPill: View {
    let text: String
    @Environment(\.colorScheme) private var colorScheme

    static func foregroundRGB(for colorScheme: ColorScheme) -> SongRGBColor {
        colorScheme == .dark ? SongRGBColor(red255: 48, green255: 209, blue255: 88) : SongRGBColor(hex: 0x166534)
    }

    var body: some View {
        Text(text)
            .font(.subheadline.weight(.bold))
            .monospacedDigit()
            .foregroundStyle(Self.foregroundRGB(for: colorScheme).swiftUIColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(Color(.systemGreen).opacity(0.14), in: Capsule())
    }
}
