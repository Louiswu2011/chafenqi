//
//  HomeSectionHeader.swift
//  chafenqi
//
//  Section header with optional PRO micro-badge and trailing navigation action.
//

import SwiftUI

struct HomeSectionHeader<Destination: View>: View {
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let isMaimai: Bool
    var showsProBadge: Bool = false
    var actionTitle: String = "显示全部"
    private let destination: (() -> Destination)?

    init(
        title: String,
        isMaimai: Bool,
        showsProBadge: Bool = false,
        actionTitle: String = "显示全部",
        @ViewBuilder destination: @escaping () -> Destination
    ) {
        self.title = title
        self.isMaimai = isMaimai
        self.showsProBadge = showsProBadge
        self.actionTitle = actionTitle
        self.destination = destination
    }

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
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.title3.bold())
                    .foregroundStyle(.primary)

                if showsProBadge {
                    Text("PRO")
                        .font(.caption2.weight(.heavy))
                        .foregroundStyle(proForeground)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(proBackground, in: Capsule())
                }
            }

            Spacer(minLength: 8)

            if let destination {
                NavigationLink {
                    destination()
                } label: {
                    HStack(spacing: 3) {
                        Text(actionTitle)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(theme.primaryColor(for: colorScheme))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 8)
    }
}

extension HomeSectionHeader where Destination == EmptyView {
    init(
        title: String,
        isMaimai: Bool,
        showsProBadge: Bool = false
    ) {
        self.title = title
        self.isMaimai = isMaimai
        self.showsProBadge = showsProBadge
        self.actionTitle = ""
        self.destination = nil
    }
}

#Preview {
    NavigationStack {
        VStack(spacing: 16) {
            HomeSectionHeader(title: "最近动态", isMaimai: true) {
                Text("All")
            }
            HomeSectionHeader(title: "出勤记录", isMaimai: false, showsProBadge: true)
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }
}
