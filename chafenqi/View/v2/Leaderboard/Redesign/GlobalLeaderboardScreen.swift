//
//  GlobalLeaderboardScreen.swift
//  chafenqi
//
//  The redesigned national leaderboard page (G5 / L1).
//

import SwiftUI

struct GlobalLeaderboardScreen: View {
    private static let scrollSpace = "leaderboard-scroll"

    private enum ScrollAnchor {
        case top
    }

    @ObservedObject var user: CFQNUser
    let isMaimai: Bool
    var onGoToUpdater: (() -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var model: GlobalLeaderboardModel
    @State private var kind: GlobalLeaderboardKind
    @State private var query = ""
    @State private var isPinned = false
    @State private var isSelfRowVisible = false
    @State private var isPulsingSelfRow = false
    @State private var pulseTask: Task<Void, Never>?

    init(user: CFQNUser, initialTab: Int, onGoToUpdater: (() -> Void)? = nil) {
        self.user = user
        self.onGoToUpdater = onGoToUpdater
        let isMaimai = user.currentMode == 1
        self.isMaimai = isMaimai
        _kind = State(initialValue: GlobalLeaderboardKind(initialTab: initialTab))
        _model = State(initialValue: GlobalLeaderboardModel(
            fetchPage: GlobalLeaderboardModel.liveFetcher(user: user, isMaimai: isMaimai)
        ))
    }

    private var theme: SongGameTheme { SongGameTheme(isMaimai: isMaimai) }
    private var boardState: GlobalLeaderboardBoardState { model.state(for: kind) }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                    Color.clear
                        .frame(height: 0)
                        .id(ScrollAnchor.top)

                    Section {
                        boardContent(proxy: proxy)
                    } header: {
                        segmentPicker
                    }
                }
            }
            .coordinateSpace(name: Self.scrollSpace)
            .background(Color(.systemGroupedBackground))
            .scrollDismissesKeyboard(.interactively)
            .searchable(
                text: $query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "搜索玩家昵称"
            )
            .refreshable { await refresh() }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                selfBarInset(proxy: proxy)
            }
            .onChange(of: kind) {
                if isPinned {
                    proxy.scrollTo(ScrollAnchor.top, anchor: .top)
                }
            }
        }
        .navigationTitle("排行榜")
        .navigationBarTitleDisplayMode(.large)
        .sensoryFeedback(.selection, trigger: kind)
        .task {
            await GlobalLeaderboardRankRefresher.refresh(user: user)
            model.ranksLoaded = true
        }
        .task(id: kind) {
            await model.loadFirstPage(kind)
            await model.prefetch(except: kind)
        }
        .onDisappear { pulseTask?.cancel() }
    }

    // MARK: - Header

    private var segmentPicker: some View {
        Picker("排行榜分段", selection: $kind) {
            ForEach(GlobalLeaderboardKind.allCases) { item in
                Text(item.title(isMaimai: isMaimai)).tag(item)
            }
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background {
            Rectangle()
                .fill(.bar)
                .opacity(isPinned ? 1 : 0)
                .ignoresSafeArea(edges: .horizontal)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: isPinned)
        }
        .onGeometryChange(for: Bool.self) { proxy in
            proxy.frame(in: .named(Self.scrollSpace)).minY <= proxy.safeAreaInsets.top + 0.5
        } action: { isPinned = $0 }
    }

    // MARK: - Content

    private func boardContent(proxy: ScrollViewProxy) -> some View {
        VStack(spacing: 0) {
            Text(kind.updateCaption)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 8)

            card
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20, style: .continuous))
                .clipShape(.rect(cornerRadius: 20, style: .continuous))
                .padding(.horizontal, 16)

            searchFooter
        }
    }

    @ViewBuilder
    private var card: some View {
        switch boardState {
        case .idle, .loading:
            GlobalLeaderboardSkeletonView()
        case .failed(let message):
            GlobalLeaderboardFailureView(message: message) {
                Task { await model.loadFirstPage(kind, force: true) }
            }
        case .ready(let rows, let canLoadMore, let isLoadingMore):
            let matches = GlobalLeaderboardSearch.filter(rows: rows, query: query)
            switch GlobalLeaderboardCardContent.resolve(rows: rows, query: query) {
            case .emptyBoard:
                ContentUnavailableView {
                    Label("暂无排行数据", systemImage: "trophy")
                } description: {
                    Text(kind.emptyBoardDescription)
                }
                .padding(.vertical, 24)
            case .noSearchResult:
                ContentUnavailableView {
                    Label("没有找到“\(query)”", systemImage: "magnifyingglass")
                } description: {
                    Text("只在已加载的前 \(rows.count) 名中搜索。清除搜索后可加载更多名次。")
                }
                .padding(.vertical, 24)
            case .list:
                LazyVStack(spacing: 0) {
                    ForEach(matches, id: \.row.uid) { match in
                        let isSelf = isSelfRow(match.row)
                        GlobalLeaderboardRowView(
                            row: match.row,
                            unit: kind.unit(isMaimai: isMaimai),
                            theme: theme,
                            isSelf: isSelf,
                            isPulsing: isSelf && isPulsingSelfRow,
                            highlight: match.range,
                            showsSeparator: match.row.uid != matches.first?.row.uid
                        )
                        .onAppear { if isSelf { isSelfRowVisible = true } }
                        .onDisappear { if isSelf { isSelfRowVisible = false } }
                    }
                    if canLoadMore && query.isEmpty {
                        loadMoreButton(isLoading: isLoadingMore)
                    }
                }
            }
        }
    }

    private func loadMoreButton(isLoading: Bool) -> some View {
        Button {
            Task { await model.loadMore(kind) }
        } label: {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                    Text("加载中")
                } else {
                    Text("加载更多")
                }
            }
            .font(.body)
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(isLoading ? Color.secondary : theme.primaryColor(for: colorScheme))
        .disabled(isLoading)
        .overlay(alignment: .top) {
            Color(.separator).frame(height: 0.5)
        }
    }

    @ViewBuilder
    private var searchFooter: some View {
        if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           case .ready(let rows, _, _) = boardState {
            let matchCount = GlobalLeaderboardSearch.filter(rows: rows, query: query).count
            if matchCount > 0 {
                Text("已加载的前 \(rows.count) 名中有 \(matchCount) 位匹配")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)
            }
        }
    }

    // MARK: - Self bar

    private var selfBarState: GlobalLeaderboardSelfBarState? {
        guard query.isEmpty, case .ready(let rows, _, _) = boardState else { return nil }
        let state = GlobalLeaderboardSelfBarState.resolve(
            rows: rows,
            userId: user.userId,
            server: .current(for: kind, user: user, isMaimai: isMaimai),
            kind: kind
        )
        if case .onBoard = state {
            return isSelfRowVisible ? nil : state
        }
        return model.ranksLoaded ? state : nil
    }

    private var selfDisplayName: String {
        let nickname = isMaimai ? user.maimai.nickname : user.chunithm.nickname
        if !nickname.isEmpty { return nickname }
        return user.username.isEmpty ? "我" : user.username
    }

    private func selfBarInset(proxy: ScrollViewProxy) -> some View {
        let state = selfBarState
        return Group {
            if let state {
                GlobalLeaderboardSelfBar(
                    state: state,
                    displayName: selfDisplayName,
                    kind: kind,
                    isMaimai: isMaimai,
                    theme: theme,
                    onTap: { jumpToSelf(proxy: proxy, state: state) },
                    onGoToUpdater: onGoToUpdater
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: state != nil)
    }

    private func isSelfRow(_ row: GlobalLeaderboardRow) -> Bool {
        user.userId != 0 && row.uid == user.userId
    }

    private func jumpToSelf(proxy: ScrollViewProxy, state: GlobalLeaderboardSelfBarState) {
        guard case .onBoard(_, _, let rowID) = state else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
            proxy.scrollTo(rowID, anchor: .center)
        }
        pulseTask?.cancel()
        isPulsingSelfRow = true
        pulseTask = Task {
            try? await Task.sleep(for: .seconds(0.6))
            guard !Task.isCancelled else { return }
            isPulsingSelfRow = false
        }
    }

    // MARK: - Actions

    private func refresh() async {
        async let ranks: Void = GlobalLeaderboardRankRefresher.refresh(user: user)
        await model.loadFirstPage(kind, force: true)
        await ranks
    }
}
