//
//  TeamMemberSheet.swift
//  chafenqi
//
//  Member profile sheet: blurred avatar backdrop, 88pt avatar, three stats, contribution rank and share.
//

import SwiftUI

struct TeamMemberSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let member: TeamMember
    let members: [TeamMember]
    let leaderUserId: Int
    let myUserId: Int
    let mode: Int

    private var theme: SongGameTheme { SongGameTheme(currentMode: mode) }
    private var contribution: TeamCardLogic.Contribution? { TeamCardLogic.contribution(of: member.userId, in: members) }
    private var sharePercent: String {
        let share = contribution?.share ?? 0
        return (share * 100).formatted(.number.precision(.fractionLength(0...1))) + "%"
    }

    private static let joinFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy/MM/dd"
        return formatter
    }()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    head
                    statsCard.padding(.top, 18)
                    TeamGroupedCard {
                        infoRow("加入时间", value: joinText)
                        TeamRowDivider()
                        infoRow("最近游玩", value: TeamMemberSort.recentPlay.valueText(for: member, mode: mode, now: .now))
                    }
                    .padding(.top, 14)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(alignment: .top) { ambient }
            .background(Color(.systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var ambient: some View {
        ZStack {
            TeamAvatarView(member: member, size: 300)
                .scaleEffect(1.4)
                .blur(radius: 40)
                .opacity(colorScheme == .dark ? 0.45 : 0.55)
        }
        .frame(height: 300)
        .clipped()
        .mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom))
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private var head: some View {
        VStack(spacing: 8) {
            TeamAvatarView(member: member, size: 88)
                .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
            Text(member.nickname.transformingHalfwidthFullwidth())
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)
            HStack(spacing: 6) {
                if member.userId == leaderUserId { TeamRoleTag(kind: .leader, theme: theme) }
                if member.userId == myUserId { TeamRoleTag(kind: .me, theme: theme) }
                if !member.trophy.isEmpty {
                    Text(member.trophy).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    private var statsCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                stat(mode == 1 ? "DX Rating" : "Rating", member.rating)
                Divider().frame(height: 40)
                stat("游玩次数", "\(member.playCount)")
                Divider().frame(height: 40)
                stat("本月贡献", "\(member.activityPoints)")
            }
            Divider()
            VStack(spacing: 8) {
                HStack {
                    Text("队内贡献第 \(contribution?.rank ?? 0) 名")
                    Spacer()
                    Text("占全队 \(sharePercent)").foregroundStyle(.secondary)
                }
                .font(.footnote)
                .monospacedDigit()
                TeamMeter(progress: contribution?.share ?? 0, color: theme.primaryColor(for: colorScheme))
            }
            .padding(16)
            .accessibilityElement(children: .combine)
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(.rect(cornerRadius: 20, style: .continuous))
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value)
                .font(.title2.weight(.bold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func infoRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(.secondary).monospacedDigit()
        }
        .font(.body)
        .padding(.horizontal, 16)
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    private var joinText: String {
        guard member.joinAt > 0 else { return "—" }
        let date = Date(timeIntervalSince1970: TimeInterval(member.joinAt))
        let days = max(0, Int(Date.now.timeIntervalSince(date)) / 86_400)
        return "\(Self.joinFormatter.string(from: date)) · \(days) 天"
    }
}
