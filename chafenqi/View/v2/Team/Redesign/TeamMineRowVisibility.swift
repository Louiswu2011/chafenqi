//
//  TeamMineRowVisibility.swift
//  chafenqi
//

import SwiftUI

/// Remembers the last measured frame of the own row without invalidating any view.
@MainActor
private final class TeamRowFrameBox {
    var frame: CGRect = .zero
}

/// Reports through `fullyVisible` whether the user's own row is completely inside `bounds`.
/// Only that Boolean is written while scrolling. The last row frame is kept so the answer is also
/// recomputed when the bounds change while the row does not move (first layout, rotation, iPad resize,
/// a pinned header or the floating bar being measured later). An unmeasured row counts as not visible.
private struct TeamMineRowVisibility: ViewModifier {
    let space: String
    let bounds: TeamViewport?
    @Binding var fullyVisible: Bool

    @State private var box = TeamRowFrameBox()

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(space)) } action: { frame in
                box.frame = frame
                update()
            }
            .onChange(of: bounds) { update() }
            .onDisappear {
                box.frame = .zero
                fullyVisible = false
            }
    }

    private func update() {
        let visible = TeamFloatingBar.isRowFullyVisible(box.frame, in: bounds)
        if visible != fullyVisible { fullyVisible = visible }
    }
}

extension View {
    /// Marks the user's own row; see `TeamMineRowVisibility`.
    func teamMineRowVisibility(space: String, bounds: TeamViewport?, fullyVisible: Binding<Bool>) -> some View {
        modifier(TeamMineRowVisibility(space: space, bounds: bounds, fullyVisible: fullyVisible))
    }
}
