//
//  HomeProLockCard.swift
//  chafenqi
//
//  Shared restrained non-PRO lock card reused by H6 and H7.
//

import SwiftUI

struct HomeProLockCard<Destination: View>: View {
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let subtitle: String
    let isMaimai: Bool
    var actionTitle: String = "了解 PRO"
    @ViewBuilder let destination: () -> Destination

    private var theme: SongGameTheme {
        SongGameTheme(isMaimai: isMaimai)
    }

    private var proForeground: Color {
        colorScheme == .dark
            ? Color(red: 1.0, green: 209.0 / 255.0, blue: 71.0 / 255.0)
            : Color(red: 154.0 / 255.0, green: 91.0 / 255.0, blue: 0.0)
    }

    private var proBackground: Color {
        colorScheme == .dark
            ? Color(red: 1.0, green: 209.0 / 255.0, blue: 71.0 / 255.0).opacity(0.22)
            : Color(red: 235.0 / 255.0, green: 168.0 / 255.0, blue: 0.0).opacity(0.18)
    }

    var body: some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(proForeground)
                    .frame(width: 38, height: 38)
                    .background(
                        proBackground,
                        in: .rect(cornerRadius: 11, style: .continuous)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)

                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                HStack(spacing: 3) {
                    Text(actionTitle)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(theme.primaryColor(for: colorScheme))
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(theme.softTintColor(for: colorScheme), in: Capsule())
                .fixedSize()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color(.secondarySystemGroupedBackground),
                in: .rect(cornerRadius: 20, style: .continuous)
            )
            .contentShape(.rect(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack {
        HomeProLockCard(
            title: "出勤与趋势追踪",
            subtitle: "会员可查看单日出勤、消费与 Rating 趋势",
            isMaimai: true
        ) {
            Text("PRO")
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }
}
