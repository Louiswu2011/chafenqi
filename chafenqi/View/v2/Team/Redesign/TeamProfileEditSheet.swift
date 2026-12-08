//
//  TeamProfileEditSheet.swift
//  chafenqi
//
//  T10 edit sheet for one profile field (name, style, remarks) with a character counter.
//

import SwiftUI

enum TeamProfileField: String, Identifiable {
    case name, style, remarks

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: "团队名称"
        case .style: "团队方针"
        case .remarks: "团队介绍"
        }
    }

    var limit: Int {
        switch self {
        case .name: TeamFormValidation.nameLimit
        case .style: TeamFormValidation.styleLimit
        case .remarks: TeamFormValidation.remarksLimit
        }
    }
}

struct TeamProfileEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let field: TeamProfileField
    @ObservedObject var team: CFQTeam
    @ObservedObject var user: CFQNUser

    @State private var text: String
    @State private var showNameConfirm = false
    @State private var isSaving = false
    @FocusState private var focused: Bool

    private static let suggestions = ["自由加入", "活跃者优先", "冲分向", "休闲娱乐"]

    init(field: TeamProfileField, team: CFQTeam, user: CFQNUser) {
        self.field = field
        self.team = team
        self.user = user
        let info = team.current.info
        let initial = switch field {
        case .name: info.displayName
        case .style: info.style
        case .remarks: info.remarks
        }
        _text = State(initialValue: initial)
    }

    private var original: String {
        switch field {
        case .name: team.current.info.displayName
        case .style: team.current.info.style
        case .remarks: team.current.info.remarks
        }
    }

    private var theme: SongGameTheme { SongGameTheme(currentMode: user.currentMode) }

    private var canSave: Bool {
        let trimmed = text.teamTrimmed
        return !trimmed.isEmpty && text.count <= field.limit && trimmed != original && !isSaving
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .trailing, spacing: 6) {
                        if field == .remarks {
                            TextField(field.title, text: $text, axis: .vertical)
                                .lineLimit(6...12)
                                .focused($focused)
                        } else {
                            TextField(field.title, text: $text)
                                .focused($focused)
                        }
                        TeamCharCounter(count: text.count, limit: field.limit)
                    }
                } footer: {
                    if field == .name { Text("保存后 30 天内不能再次修改名称。") }
                }

                if field == .style {
                    Section {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(Self.suggestions, id: \.self) { item in
                                    Button(item) { text = item }
                                        .font(.subheadline.weight(text == item ? .semibold : .regular))
                                        .foregroundStyle(text == item ? theme.primaryColor(for: colorScheme) : Color.primary)
                                        .padding(.horizontal, 12)
                                        .frame(minHeight: 32)
                                        .background(
                                            text == item ? theme.softTintColor(for: colorScheme) : Color(.tertiarySystemFill),
                                            in: .capsule)
                                        .buttonStyle(.plain)
                                }
                            }
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    }
                }
            }
            .settingsListStyle()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(field.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存", action: save)
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
            .alert("修改团队名称？", isPresented: $showNameConfirm) {
                Button("取消", role: .cancel) {}
                Button("修改", action: commit)
            } message: {
                Text("改为「\(text.teamTrimmed)」后，30 天内不能再次修改。")
            }
            .onAppear { focused = true }
        }
        .presentationDetents([.large])
    }

    private func save() {
        if field == .name { showNameConfirm = true } else { commit() }
    }

    private func commit() {
        let token = user.jwtToken, game = user.currentMode, teamId = team.current.info.id
        let value = text.teamTrimmed
        isSaving = true
        Task {
            let result: String
            switch field {
            case .name:
                result = await CFQTeamServer.adminUpdateTeamName(authToken: token, game: game, teamId: teamId, newName: value)
            case .style:
                result = await CFQTeamServer.adminUpdateTeamStyle(authToken: token, game: game, teamId: teamId, newStyle: value)
            case .remarks:
                result = await CFQTeamServer.adminUpdateTeamRemarks(authToken: token, game: game, teamId: teamId, newRemarks: value)
            }
            isSaving = false
            if result.isEmpty {
                TeamToast.success("已保存")
                team.refresh(user: user)
                dismiss()
            } else {
                TeamToast.failure("保存失败", result)
            }
        }
    }
}
