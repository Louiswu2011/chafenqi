//
//  TeamSongPickerSheet.swift
//  chafenqi
//
//  T11 song picker: search-as-you-type list; tapping a difficulty chip selects it and closes the sheet.
//

import SwiftUI

struct TeamSongPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Narrowest chip the adaptive grid may use; grows with the text so a chip stays on one line.
    @ScaledMetric(relativeTo: .caption) private var chipMinWidth: CGFloat = 62

    let items: [TeamSongPickerItem]
    let catalogState: TeamSongCatalogState
    let onRetry: () -> Void
    let theme: SongGameTheme
    /// 0-based track slot.
    let slot: Int
    @Binding var track: TeamCourseTrack?

    @State private var query = ""
    @State private var selectionCount = 0

    var body: some View {
        let filtered = TeamSongPickerItem.filter(items, query: query)
        NavigationStack {
            List {
                ForEach(filtered) { item in
                    row(item)
                }
            }
            .listStyle(.plain)
            .overlay {
                switch catalogState {
                case .loading:
                    ProgressView("正在读取曲库…")
                case .failed:
                    ContentUnavailableView {
                        Label("曲库读取失败", systemImage: "wifi.exclamationmark")
                    } description: {
                        Text("请检查网络后重试。")
                    } actions: {
                        Button("重试", action: onRetry)
                    }
                case .empty:
                    ContentUnavailableView {
                        Label("暂无曲库", systemImage: "music.note.list")
                    } description: {
                        Text("尚未下载曲库，请重试。")
                    } actions: {
                        Button("重试", action: onRetry)
                    }
                case .ready:
                    if filtered.isEmpty { ContentUnavailableView.search(text: query) }
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "曲名或曲师")
            .navigationTitle("第 \(slot + 1) 首谱面")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
            .sensoryFeedback(.selection, trigger: selectionCount)
        }
        .presentationDetents([.large])
    }

    private func row(_ item: TeamSongPickerItem) -> some View {
        HStack(alignment: .top, spacing: 12) {
            SongCoverView(coverURL: item.coverURL, size: 52, cornerRadius: 8, withShadow: false)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.callout.weight(.semibold)).lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
                Text(item.artist).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                LazyVGrid(columns: chipColumns, alignment: .leading, spacing: 0) {
                    ForEach(item.options) { option in
                        chip(option, item: item)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(.vertical, 4)
    }

    private var chipColumns: [GridItem] {
        if let count = TeamLayoutLogic.difficultyColumnCount(for: dynamicTypeSize) {
            return Array(repeating: GridItem(.flexible(), spacing: 6), count: count)
        }
        return [GridItem(.adaptive(minimum: chipMinWidth), spacing: 6)]
    }

    private func chip(_ option: SongDifficultyOption, item: TeamSongPickerItem) -> some View {
        let isCurrent = track?.musicId == item.musicId && track?.levelIndex == option.levelIndex
        return Button {
            track = TeamCourseTrack(musicId: item.musicId, levelIndex: option.levelIndex)
            selectionCount += 1
            dismiss()
        } label: {
            // Name and level are one unit: never split across lines.
            HStack(spacing: 4) {
                Text(option.shortName).font(.caption2.weight(.bold))
                Text(option.levelString).font(.caption.weight(.bold).monospacedDigit())
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(theme.difficultySolidForegroundColor(for: option.levelIndex))
            .padding(.horizontal, 8)
            .frame(minHeight: 28)
            .frame(maxWidth: .infinity)
            .background(theme.difficultyColor(for: option.levelIndex).opacity(isCurrent ? 1 : 0.85), in: .capsule)
            .overlay {
                if isCurrent { Capsule().strokeBorder(.primary, lineWidth: 2) }
            }
            // The chip stays 28pt; the tap area is 44pt.
            .padding(.vertical, 8)
            .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("\(option.fullName) \(option.levelString)")
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}
