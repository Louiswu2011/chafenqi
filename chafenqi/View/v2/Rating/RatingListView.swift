//
//  RatingListView.swift
//  chafenqi
//
//  Rating analysis page: summary card, sticky tab picker, B table list / grid, candidates, push mode.
//

import SwiftUI

struct RatingListView: View {
    @ObservedObject var user: CFQNUser

    @State private var tab: RatingTab = .old
    @State private var wantsBoost = false
    @State private var isBoost = false
    @State private var showsBoostTips = false
    @State private var boostTask: Task<Void, Never>?
    @State private var display: RatingDisplayMode = .list
    @State private var isShareSheetPresented = false
    @State private var pageData: RatingPageData?
    @State private var isHeaderStuck = false

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let segmentID = "rating-segment"
    private static let scrollSpace = "rating-scroll"

    private var isMaimai: Bool { user.currentMode == 1 }
    private var theme: SongGameTheme { SongGameTheme(isMaimai: isMaimai) }

    /// Re-derives the page when the game or the latest upload changes.
    private struct DataKey: Hashable {
        let isMaimai: Bool
        let timestamp: Int
    }

    private var dataKey: DataKey {
        DataKey(
            isMaimai: isMaimai,
            timestamp: isMaimai ? (user.maimai.info.last?.timestamp ?? 0) : (user.chunithm.info.last?.timestamp ?? 0)
        )
    }

    var body: some View {
        content
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Rating 分析")
            .navigationBarTitleDisplayMode(.large)
            .toolbar { toolbarContent }
            .task(id: dataKey) {
                pageData = RatingPageData.make(user: user)
            }
            .onDisappear { boostTask?.cancel() }
            .sheet(isPresented: $isShareSheetPresented) {
                RatingShareSheet(user: user)
            }
    }

    @ViewBuilder
    private var content: some View {
        if let data = pageData {
            if data.isEmpty {
                ContentUnavailableView(
                    "暂无 Rating 数据",
                    systemImage: "chart.bar.xaxis",
                    description: Text("完成一次传分后，这里会列出计入 Rating 的全部曲目。")
                )
            } else {
                scrollContent(data)
            }
        } else {
            Color.clear
        }
    }

    // MARK: - Scroll content

    private func scrollContent(_ data: RatingPageData) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                    RatingSummaryCard(data: data, isBoost: isBoost) { target in
                        tab = target
                        withAnimation(reduceMotion ? nil : .smooth) {
                            proxy.scrollTo(Self.segmentID, anchor: .top)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)

                    shareButton
                        .padding(.horizontal, 16)
                        .padding(.top, 12)

                    Section {
                        listArea(data)
                            .padding(.horizontal, 16)
                            .padding(.top, 12)
                            .padding(.bottom, 24)
                    } header: {
                        segmentHeader(data)
                    }
                }
            }
            .coordinateSpace(name: Self.scrollSpace)
        }
    }

    private func segmentHeader(_ data: RatingPageData) -> some View {
        Picker("分段", selection: $tab) {
            Text("旧曲 \(data.old.short)").tag(RatingTab.old)
            Text("新曲 \(data.new.short)").tag(RatingTab.new)
            Text("候补").tag(RatingTab.candidates)
        }
        .pickerStyle(.segmented)
        .sensoryFeedback(.selection, trigger: tab)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .padding(.top, 8)
        .background {
            if isHeaderStuck {
                Rectangle().fill(.bar).overlay(alignment: .bottom) { Divider() }
                    .ignoresSafeArea(edges: .top)
            }
        }
        .onGeometryChange(for: Bool.self) { proxy in
            proxy.frame(in: .named(Self.scrollSpace)).minY <= proxy.safeAreaInsets.top + 0.5
        } action: { isHeaderStuck = $0 }
        .id(Self.segmentID)
    }

    // MARK: - List area

    @ViewBuilder
    private func listArea(_ data: RatingPageData) -> some View {
        switch tab {
        case .old:
            tableArea(data.old, emptyHint: "游玩旧曲并传分后会出现在这里。", isMaimai: data.isMaimai)
        case .new:
            tableArea(data.new, emptyHint: "游玩当前版本新曲并传分后会出现在这里。", isMaimai: data.isMaimai)
        case .candidates:
            candidateArea(data)
        }
    }

    @ViewBuilder
    private func tableArea(_ group: RatingGroup, emptyHint: LocalizedStringKey, isMaimai: Bool) -> some View {
        if group.rows.isEmpty {
            ContentUnavailableView {
                Text("\(group.name) 暂无成绩")
            } description: {
                Text(emptyHint)
            }
        } else {
            let rows = orderedRows(group)
            card {
                if display == .list {
                    rowStack(rows, isMaimai: isMaimai, showsTip: showsBoostTips, reservesTip: isBoost) { $0.rank == group.cap && group.isFull }
                } else {
                    RatingGridView(
                        user: user, rows: rows, isMaimai: isMaimai,
                        showsScore: display == .gridScore, dimsCapped: isBoost
                    )
                }
            }
        }
    }

    private func candidateArea(_ data: RatingPageData) -> some View {
        let groups = [data.old, data.new].filter { !$0.candidates.isEmpty }
        return Group {
            if groups.isEmpty {
                ContentUnavailableView("暂无候补", systemImage: "tray")
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(groups, id: \.name) { group in
                        Text("\(group.name)+")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)
                            .padding(.top, group.name == groups.first?.name ? 4 : 16)
                            .padding(.bottom, 8)
                            .accessibilityAddTraits(.isHeader)
                        card {
                            rowStack(group.candidates, isMaimai: data.isMaimai, showsTip: true) { _ in false }
                        }
                    }
                }
            }
        }
    }

    private func orderedRows(_ group: RatingGroup) -> [RatingRowModel] {
        guard isBoost else { return group.rows }
        let order = RatingAnalysisLogic.boostOrder(gains: group.rows.map { $0.tip?.gain })
        return order.map { group.rows[$0] }
    }

    private func rowStack(
        _ rows: [RatingRowModel], isMaimai: Bool, showsTip: Bool, reservesTip: Bool = false, isFloor: @escaping (RatingRowModel) -> Bool
    ) -> some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                if row.id != rows.first?.id {
                    Divider().padding(.leading, 102)
                }
                RatingSongLink(user: user, row: row) {
                    RatingRowView(row: row, isMaimai: isMaimai, showsTip: showsTip, reservesTip: reservesTip, isFloor: isFloor(row))
                }
            }
        }
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20, style: .continuous))
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            let noData = pageData?.isEmpty ?? true

            Button {
                toggleBoost()
            } label: {
                Image(systemName: wantsBoost ? "chart.line.uptrend.xyaxis.circle.fill" : "chart.line.uptrend.xyaxis.circle")
                    .contentTransition(.symbolEffect(.replace))
            }
            .accessibilityLabel("推分模式")
            .accessibilityAddTraits(wantsBoost ? .isSelected : [])
            .sensoryFeedback(.selection, trigger: wantsBoost)
            .disabled(noData || tab == .candidates)

            Menu {
                Picker("显示方式", selection: $display) {
                    Text("列表").tag(RatingDisplayMode.list)
                    Text("网格 · 单曲 Rating").tag(RatingDisplayMode.gridRating)
                    Text(isMaimai ? "网格 · 达成率" : "网格 · 分数").tag(RatingDisplayMode.gridScore)
                }
            } label: {
                Image(systemName: display == .list ? "list.bullet" : "square.grid.2x2")
            }
            .accessibilityLabel("显示方式")
            .disabled(noData || tab == .candidates)
        }
    }

    private var shareButton: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let bg = theme.primaryColor(for: colorScheme)
        let fg = theme.primaryButtonForegroundColor(for: colorScheme)
        let noData = pageData?.isEmpty ?? true
        return Button {
            isShareSheetPresented = true
        } label: {
            Label("生成分表图", systemImage: "square.and.arrow.up")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(fg)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(shape.fill(bg))
                .shadow(color: bg.opacity(0.28), radius: 10, y: 5)
        }
        .buttonStyle(.plain)
        .disabled(noData)
        .opacity(noData ? 0.5 : 1)
    }

    /// Runs the push-mode steps; a new tap cancels the unfinished sequence so the last tap wins.
    private func toggleBoost() {
        boostTask?.cancel()
        wantsBoost.toggle()
        let steps = RatingBoostTransition.steps(enabling: wantsBoost, reduceMotion: reduceMotion)
        boostTask = Task { @MainActor in
            for step in steps {
                if step.delay > 0 {
                    try? await Task.sleep(for: .seconds(step.delay))
                }
                guard !Task.isCancelled else { return }
                apply(step)
            }
        }
    }

    private func apply(_ step: RatingBoostTransition.Step) {
        let change = {
            switch step.target {
            case .isBoost: isBoost = step.value
            case .showsBoostTips: showsBoostTips = step.value
            }
        }
        if step.duration > 0 {
            let animation: Animation = step.target == .isBoost ? .smooth(duration: step.duration) : .easeOut(duration: step.duration)
            withAnimation(animation, change)
        } else {
            change()
        }
    }
}

#Preview {
    NavigationStack {
        RatingListView(user: CFQNUser())
    }
}
