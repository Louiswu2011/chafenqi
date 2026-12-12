//
//  TeamCourseDraft.swift
//  chafenqi
//
//  Editable copy of the team course shown by the course setting page (T11).
//

import Foundation

extension TeamCourseTrack: Equatable {
    static func == (lhs: TeamCourseTrack, rhs: TeamCourseTrack) -> Bool {
        lhs.musicId == rhs.musicId && lhs.levelIndex == rhs.levelIndex
    }
}

struct TeamCourseDraft: Equatable {
    static let nameLimit = 40

    var name: String
    /// `-1` is unlimited.
    var health: Int
    var tracks: [TeamCourseTrack?]
    /// True while the team has never published a course.
    let isFirstSetup: Bool

    init(info: TeamBasicInfo) {
        let tracks = info.courseTracks()
        isFirstSetup = info.courseName.isEmpty || tracks == nil
        name = info.courseName
        health = isFirstSetup ? 100 : (info.courseHealth <= 0 ? -1 : info.courseHealth)
        self.tracks = isFirstSetup ? [nil, nil, nil] : (tracks ?? []).map { Optional($0) }
    }

    var submitTitle: String { isFirstSetup ? "发布" : "应用更改" }

    var isComplete: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && trimmed.count <= Self.nameLimit
            && tracks.count == 3 && tracks.allSatisfy { $0 != nil }
    }

    func canSubmit(original: TeamCourseDraft, locked: Bool) -> Bool {
        !locked && isComplete && (isFirstSetup || self != original)
    }

    func payload() -> TeamUpdateCoursePayload? {
        guard isComplete, let t1 = tracks[0], let t2 = tracks[1], let t3 = tracks[2] else { return nil }
        func entry(_ track: TeamCourseTrack) -> TeamUpdateCoursePayload.CourseEntry {
            .init(musicId: track.musicId, levelIndex: track.levelIndex)
        }
        return TeamUpdateCoursePayload(
            courseName: name.trimmingCharacters(in: .whitespacesAndNewlines),
            courseTrack1: entry(t1), courseTrack2: entry(t2), courseTrack3: entry(t3),
            courseHealth: health)
    }
}
