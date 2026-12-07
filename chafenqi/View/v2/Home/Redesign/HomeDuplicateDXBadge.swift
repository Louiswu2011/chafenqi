//
//  HomeDuplicateDXBadge.swift
//  chafenqi
//
//  Compact DX badge shown when a maimai title exists in both Standard and DX charts.
//

import SwiftUI

struct HomeDuplicateDXBadge: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Text("DX")
            .font(.caption2.weight(.heavy))
            .foregroundStyle(SongGameTheme.maimai.primaryColor(for: colorScheme))
            .padding(.horizontal, 5)
            .padding(.vertical, 1.5)
            .background(
                SongGameTheme.maimai.softTintColor(for: colorScheme),
                in: Capsule()
            )
            .fixedSize()
    }
}

#Preview {
    HomeDuplicateDXBadge()
        .padding()
}
