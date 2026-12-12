//
//  HomeUtilityStrips.swift
//  chafenqi
//
//  Compact utility strip for days-since-last-played reminder (H3).
//

import SwiftUI

struct HomeAttendanceReminderStrip: View {
    let reminder: HomeAttendanceReminder

    var body: some View {
        HStack(spacing: 12) {
            SettingsIconBadge(systemName: "calendar", color: SettingsBadgeColor.orange)

            Text("距上次出勤已过 \(reminder.daysSinceLastPlayed) 天")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Spacer(minLength: 8)

            Text(reminder.lastPlayedDateText)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: .rect(cornerRadius: 16, style: .continuous)
        )
    }
}

#Preview {
    HomeAttendanceReminderStrip(
        reminder: HomeAttendanceReminder(daysSinceLastPlayed: 3, lastPlayedDateText: "12月4日")
    )
    .padding()
    .background(Color(.systemGroupedBackground))
}
