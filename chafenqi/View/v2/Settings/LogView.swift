//
//  LogView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/9/4.
//

import SwiftUI
import AlertToast

struct LogView: View {
    @ObservedObject private var toastModel = AlertToastModel.shared

    @State private var allRows: [LogRow] = []
    @State private var visibleRows: [LogRow] = []
    @State private var filter = LogFilter.all

    var body: some View {
        List {
            Section {
                LogFilterBar(filter: $filter, totalCount: allRows.count)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
            }

            if visibleRows.isEmpty {
                ContentUnavailableView(
                    "暂无匹配日志", systemImage: "doc.text.magnifyingglass",
                    description: Text("当前级别下没有可显示的调试记录"))
                    .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(visibleRows) { row in
                        Button { copy(row.copyText, message: "已复制该条调试日志") } label: {
                            LogRowView(row: row)
                        }
                        .buttonStyle(.plain)
                    }
                } footer: {
                    Text("点按单条日志可复制，便于向开发者反馈排查。")
                }
            }
        }
        .settingsListStyle()
        .navigationTitle("调试输出")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("复制") {
                    copy(visibleRows.map(\.copyText).joined(separator: "\n"),
                         message: "已复制 \(visibleRows.count) 条日志")
                }
                .disabled(visibleRows.isEmpty)
            }
        }
        .task {
            let logs = await Task.detached { Logger.shared.getAllLogs() }.value
            allRows = LogRow.rows(from: logs)
            refilter()
        }
        .onChange(of: filter) { refilter() }
        .toast(isPresenting: $toastModel.show, duration: 1, tapToDismiss: true) {
            toastModel.toast
        }
    }

    private func refilter() {
        visibleRows = filter == .all ? allRows : allRows.filter { filter.matches($0.level) }
    }

    private func copy(_ text: String, message: String) {
        UIPasteboard.general.string = text
        toastModel.toast = AlertToast(displayMode: .hud, type: .complete(.green), title: message)
    }
}

private struct LogFilterBar: View {
    @Binding var filter: LogFilter
    let totalCount: Int

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LogFilter.allCases) { item in
                    Button {
                        filter = item
                    } label: {
                        Text(item == .all ? "\(item.title) (\(totalCount))" : item.title)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .foregroundStyle(filter == item ? Color.white : Color.primary)
                            .background(filter == item ? Color.accentColor : Color(.tertiarySystemFill), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(filter == item ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
        }
    }
}

private struct LogRowView: View {
    let row: LogRow

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(row.level.rawValue)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(row.level.color)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(row.level.color.opacity(0.14), in: Capsule())
                Text(row.time)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
            Text(row.message)
                .font(.footnote.monospaced())
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
        .padding(.vertical, 2)
    }
}

private extension Logger.LogLevel {
    var color: Color {
        switch self {
        case .debug: .gray
        case .info: .blue
        case .warning: .orange
        case .error, .critical: .red
        }
    }
}

#Preview {
    NavigationStack { LogView() }
}
