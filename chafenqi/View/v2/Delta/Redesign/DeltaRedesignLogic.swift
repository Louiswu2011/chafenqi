//
//  DeltaRedesignLogic.swift
//  chafenqi
//

import Foundation
import SwiftUI

// MARK: - Semantic Palette

/// Light/dark adaptive semantic colors for positive, negative, and neutral delta badges.
enum DeltaSemanticPalette {
    static func foregroundRGB(for trend: HomeDeltaTrend, colorScheme: ColorScheme) -> SongRGBColor? {
        switch (trend, colorScheme) {
        case (.up, .light):
            return SongRGBColor(red255: 30, green255: 158, blue255: 90)
        case (.up, .dark):
            return SongRGBColor(red255: 76, green255: 217, blue255: 138)
        case (.down, .light):
            return SongRGBColor(red255: 217, green255: 45, blue255: 32)
        case (.down, .dark):
            return SongRGBColor(red255: 255, green255: 105, blue255: 97)
        case (.flat, _):
            return nil
        @unknown default:
            return nil
        }
    }

    static func backgroundRGB(for trend: HomeDeltaTrend, colorScheme: ColorScheme) -> (rgb: SongRGBColor, opacity: Double)? {
        guard let rgb = foregroundRGB(for: trend, colorScheme: colorScheme) else { return nil }
        switch (trend, colorScheme) {
        case (.up, .light):
            return (rgb, 0.14)
        case (.up, .dark):
            return (rgb, 0.20)
        case (.down, .light):
            return (rgb, 0.12)
        case (.down, .dark):
            return (rgb, 0.20)
        case (.flat, _):
            return nil
        @unknown default:
            return nil
        }
    }

    static func foregroundColor(for trend: HomeDeltaTrend, colorScheme: ColorScheme) -> Color {
        foregroundRGB(for: trend, colorScheme: colorScheme)?.swiftUIColor ?? .secondary
    }

    static func backgroundColor(for trend: HomeDeltaTrend, colorScheme: ColorScheme) -> Color {
        guard let bg = backgroundRGB(for: trend, colorScheme: colorScheme) else {
            return Color(.tertiarySystemFill)
        }
        return bg.rgb.swiftUIColor.opacity(bg.opacity)
    }
}

// MARK: - YearMonth

struct DeltaYearMonth: Equatable, Hashable, Comparable, Sendable, Identifiable {
    var id: Int { year * 100 + month }
    let year: Int
    let month: Int

    var titleText: String { "\(year)年\(month)月" }
    var shortMonthText: String { "\(month)月" }

    static func < (lhs: DeltaYearMonth, rhs: DeltaYearMonth) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        return lhs.month < rhs.month
    }
}

// MARK: - 1. DeltaSessionItem & Builders

/// Normalized single-day attendance session shared across D1, D2, D3, D4, D5, and calendar views.
extension DeltaSessionItem {
    /// Row title in the month list, e.g. "12月4日 周四".
    var rowTitleText: String { "\(dateText) \(weekdayText)" }
    /// Row subtitle in the month list: duration only (play count lives in the leading badge).
    var rowSubtitleText: String { durationText }
    /// Large number in the leading badge.
    var rowBadgeCountText: String { "\(playCount)" }
}

struct DeltaSessionItem: Identifiable, Equatable {
    let id: Date
    let index: Int
    let isMaimai: Bool
    let date: Date
    let year: Int
    let month: Int
    let day: Int
    let dayKey: String
    let monthKey: String
    let dateText: String
    let fullDateText: String
    let shortDayText: String
    let weekdayText: String
    let timeRangeText: String
    let durationSeconds: Int
    let durationText: String
    let playCount: Int
    let playCountText: String
    let hasSnapshot: Bool
    let hasDelta: Bool
    let ratingValue: Double?
    let ratingText: String
    let ratingDeltaValue: Double
    let ratingDeltaText: String
    let ratingTrend: HomeDeltaTrend
    let totalPlayCount: Int?
    let totalPlayCountText: String
    let playCountDelta: Int?
    let playCountDeltaText: String?
    let playCountDeltaTrend: HomeDeltaTrend
    let overpowerDelta: Double?
    let overpowerDeltaText: String
    let overpowerTrend: HomeDeltaTrend
    let totalGoldDelta: Int?
    let goldDeltaText: String?
    let averageScoreText: String
    let newRecordCount: Int
    let estimatedCostText: String
    let source: HomeDeltaSource

    var yearMonth: DeltaYearMonth { DeltaYearMonth(year: year, month: month) }
    var theme: SongGameTheme { SongGameTheme(isMaimai: isMaimai) }
    var d4NavigationTitle: String { dateText }
    var d5NavigationTitle: String { "\(dateText) 游玩" }

    var maimaiRecord: CFQMaimaiDayRecords.CFQMaimaiDayRecord? {
        if case .maimai(let record) = source { return record }
        return nil
    }

    var chunithmRecord: CFQChunithmDayRecords.CFQChunithmDayRecord? {
        if case .chunithm(let record) = source { return record }
        return nil
    }

    var maimaiEntries: [UserMaimaiRecentScoreEntry] {
        maimaiRecord?.recentEntries ?? []
    }

    var chunithmEntries: [UserChunithmRecentScoreEntry] {
        chunithmRecord?.recentEntries ?? []
    }

    func estimatedCostText(pricePerTrack: String) -> String {
        HomeDeltaCardLogic.formatEstimatedCost(playCount: playCount, pricePerTrack: pricePerTrack)
    }

    static func == (lhs: DeltaSessionItem, rhs: DeltaSessionItem) -> Bool {
        lhs.id == rhs.id
            && lhs.index == rhs.index
            && lhs.isMaimai == rhs.isMaimai
            && lhs.date == rhs.date
            && lhs.year == rhs.year
            && lhs.month == rhs.month
            && lhs.day == rhs.day
            && lhs.dayKey == rhs.dayKey
            && lhs.monthKey == rhs.monthKey
            && lhs.dateText == rhs.dateText
            && lhs.fullDateText == rhs.fullDateText
            && lhs.shortDayText == rhs.shortDayText
            && lhs.weekdayText == rhs.weekdayText
            && lhs.timeRangeText == rhs.timeRangeText
            && lhs.durationSeconds == rhs.durationSeconds
            && lhs.durationText == rhs.durationText
            && lhs.playCount == rhs.playCount
            && lhs.playCountText == rhs.playCountText
            && lhs.hasSnapshot == rhs.hasSnapshot
            && lhs.hasDelta == rhs.hasDelta
            && lhs.ratingValue == rhs.ratingValue
            && lhs.ratingText == rhs.ratingText
            && lhs.ratingDeltaValue == rhs.ratingDeltaValue
            && lhs.ratingDeltaText == rhs.ratingDeltaText
            && lhs.ratingTrend == rhs.ratingTrend
            && lhs.totalPlayCount == rhs.totalPlayCount
            && lhs.totalPlayCountText == rhs.totalPlayCountText
            && lhs.playCountDelta == rhs.playCountDelta
            && lhs.playCountDeltaText == rhs.playCountDeltaText
            && lhs.playCountDeltaTrend == rhs.playCountDeltaTrend
            && lhs.overpowerDelta == rhs.overpowerDelta
            && lhs.overpowerDeltaText == rhs.overpowerDeltaText
            && lhs.overpowerTrend == rhs.overpowerTrend
            && lhs.totalGoldDelta == rhs.totalGoldDelta
            && lhs.goldDeltaText == rhs.goldDeltaText
            && lhs.averageScoreText == rhs.averageScoreText
            && lhs.newRecordCount == rhs.newRecordCount
            && lhs.estimatedCostText == rhs.estimatedCostText
    }
}

enum DeltaRedesignLogic {
    private static let chineseWeekdays = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]

    static func weekdayText(for date: Date, calendar: Calendar = .current) -> String {
        let weekday = calendar.component(.weekday, from: date)
        return chineseWeekdays[min(max(weekday - 1, 0), chineseWeekdays.count - 1)]
    }

    static func formatDateFull(_ date: Date, calendar: Calendar = .current) -> String {
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)
        return "\(year)年\(month)月\(day)日"
    }

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    static func monthKey(year: Int, month: Int) -> String {
        "\(year)年\(month)月"
    }

    static func timeRangeText(from timestamps: [Int], calendar: Calendar = .current) -> String {
        let valid = timestamps.filter { $0 > 0 }
        guard let minTs = valid.min(), let maxTs = valid.max() else { return "—" }
        let start = RecentPlayLogic.timeOnlyText(from: minTs, calendar: calendar)
        let end = RecentPlayLogic.timeOnlyText(from: maxTs, calendar: calendar)
        guard !start.isEmpty, !end.isEmpty else { return "—" }
        return start == end ? start : "\(start) – \(end)"
    }

    private static func durationSeconds(from timestamps: [Int]) -> Int {
        let valid = timestamps.filter { $0 > 0 }
        guard let minTs = valid.min(), let maxTs = valid.max() else { return 0 }
        return max(0, maxTs - minTs)
    }

    static func maimaiSessions(
        from dayRecords: CFQMaimaiDayRecords,
        pricePerTrack: String = "1",
        calendar: Calendar = .current
    ) -> [DeltaSessionItem] {
        let sorted = dayRecords.records.sorted { $0.date < $1.date }
        return sorted.enumerated().map { index, record in
            let playCount = record.recentEntries.count
            let avgScoreText: String = if playCount > 0 {
                SongDetailLogic.formatMaimaiScore(
                    record.recentEntries.reduce(0.0) { $0 + $1.achievements } / Double(playCount)
                )
            } else {
                "—"
            }

            let hasSnapshot = record.latestDelta != nil
            let hasDelta = hasSnapshot && record.hasDelta
            let ratingValue = record.latestDelta.map { Double($0.rating) }
            let ratingText = record.latestDelta.map { HomeRedesignFormatting.groupedInteger($0.rating) } ?? "—"
            let formattedDelta: (text: String, trend: HomeDeltaTrend) = if !hasSnapshot {
                ("无快照", .flat)
            } else {
                HomeDeltaCardLogic.formatMaimaiDelta(hasDelta: hasDelta, ratingDelta: record.ratingDelta)
            }

            return makeSessionItem(
                index: index,
                isMaimai: true,
                date: record.date,
                timestamps: record.recentEntries.map(\.timestamp),
                playCount: playCount,
                hasSnapshot: hasSnapshot,
                hasDelta: hasDelta,
                ratingValue: ratingValue,
                ratingText: ratingText,
                ratingDeltaValue: hasDelta ? Double(record.ratingDelta) : 0,
                ratingDeltaText: formattedDelta.text,
                ratingTrend: formattedDelta.trend,
                totalPlayCount: record.latestDelta?.playCount,
                rawPlayCountDelta: record.pcDelta,
                overpowerDelta: nil,
                totalGoldDelta: nil,
                averageScoreText: avgScoreText,
                newRecordCount: record.recentEntries.filter(\.newRecord).count,
                pricePerTrack: pricePerTrack,
                source: .maimai(record),
                calendar: calendar
            )
        }
    }

    static func chunithmSessions(
        from dayRecords: CFQChunithmDayRecords,
        pricePerTrack: String = "1",
        calendar: Calendar = .current
    ) -> [DeltaSessionItem] {
        let sorted = dayRecords.records.sorted { $0.date < $1.date }
        return sorted.enumerated().map { index, record in
            let playCount = record.recentEntries.count
            let avgScoreText: String = if playCount > 0 {
                SongDetailLogic.formatChunithmScore(
                    Int((record.recentEntries.reduce(0.0) { $0 + Double($1.score) } / Double(playCount)).rounded())
                )
            } else {
                "—"
            }

            let hasSnapshot = record.latestDelta != nil
            let hasDelta = hasSnapshot && record.hasDelta
            let ratingValue = record.latestDelta?.rating
            let ratingText = ratingValue.map { String(format: "%.2f", $0) } ?? "—"
            let formattedDelta: (text: String, trend: HomeDeltaTrend) = if !hasSnapshot {
                ("无快照", .flat)
            } else {
                HomeDeltaCardLogic.formatChunithmDelta(hasDelta: hasDelta, ratingDelta: record.ratingDelta)
            }

            return makeSessionItem(
                index: index,
                isMaimai: false,
                date: record.date,
                timestamps: record.recentEntries.map(\.timestamp),
                playCount: playCount,
                hasSnapshot: hasSnapshot,
                hasDelta: hasDelta,
                ratingValue: ratingValue,
                ratingText: ratingText,
                ratingDeltaValue: hasDelta ? record.ratingDelta : 0,
                ratingDeltaText: formattedDelta.text,
                ratingTrend: formattedDelta.trend,
                totalPlayCount: record.latestDelta?.playCount,
                rawPlayCountDelta: record.pcDelta,
                overpowerDelta: hasDelta ? record.overpowerDelta : nil,
                totalGoldDelta: hasDelta ? record.totalGoldDelta : nil,
                averageScoreText: avgScoreText,
                newRecordCount: record.recentEntries.filter(\.newRecord).count,
                pricePerTrack: pricePerTrack,
                source: .chunithm(record),
                calendar: calendar
            )
        }
    }

    private static func makeSessionItem(
        index: Int,
        isMaimai: Bool,
        date: Date,
        timestamps: [Int],
        playCount: Int,
        hasSnapshot: Bool,
        hasDelta: Bool,
        ratingValue: Double?,
        ratingText: String,
        ratingDeltaValue: Double,
        ratingDeltaText: String,
        ratingTrend: HomeDeltaTrend,
        totalPlayCount: Int?,
        rawPlayCountDelta: Int,
        overpowerDelta: Double?,
        totalGoldDelta: Int?,
        averageScoreText: String,
        newRecordCount: Int,
        pricePerTrack: String,
        source: HomeDeltaSource,
        calendar: Calendar
    ) -> DeltaSessionItem {
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)
        let durationSecs = durationSeconds(from: timestamps)

        let resolvedPCDelta: Int? = hasDelta ? rawPlayCountDelta : nil
        let pcDeltaText: String? = if let delta = resolvedPCDelta {
            delta == 0 ? "±0" : (delta > 0 ? "+\(delta)" : "\(delta)")
        } else {
            nil
        }
        let pcDeltaTrend: HomeDeltaTrend = if let delta = resolvedPCDelta {
            delta > 0 ? .up : (delta < 0 ? .down : .flat)
        } else {
            .flat
        }

        let opFormatted = formatOverpowerDelta(hasDelta: hasDelta, delta: overpowerDelta)
        let goldText: String? = if let gold = totalGoldDelta, gold > 0 {
            "金币 +\(HomeRedesignFormatting.groupedInteger(gold))"
        } else {
            nil
        }

        return DeltaSessionItem(
            id: date,
            index: index,
            isMaimai: isMaimai,
            date: date,
            year: year,
            month: month,
            day: day,
            dayKey: dayKey(for: date, calendar: calendar),
            monthKey: monthKey(year: year, month: month),
            dateText: HomeDeltaCardLogic.formatDateMonthDay(date, calendar: calendar),
            fullDateText: formatDateFull(date, calendar: calendar),
            shortDayText: HomeDeltaCardLogic.formatShortDay(date, calendar: calendar),
            weekdayText: weekdayText(for: date, calendar: calendar),
            timeRangeText: timeRangeText(from: timestamps, calendar: calendar),
            durationSeconds: durationSecs,
            durationText: HomeDeltaCardLogic.formatDuration(seconds: durationSecs),
            playCount: playCount,
            playCountText: "\(playCount) 首",
            hasSnapshot: hasSnapshot,
            hasDelta: hasDelta,
            ratingValue: ratingValue,
            ratingText: ratingText,
            ratingDeltaValue: ratingDeltaValue,
            ratingDeltaText: ratingDeltaText,
            ratingTrend: ratingTrend,
            totalPlayCount: totalPlayCount,
            totalPlayCountText: totalPlayCount.map { HomeRedesignFormatting.groupedInteger($0) } ?? "—",
            playCountDelta: resolvedPCDelta,
            playCountDeltaText: pcDeltaText,
            playCountDeltaTrend: pcDeltaTrend,
            overpowerDelta: opFormatted.value,
            overpowerDeltaText: opFormatted.text,
            overpowerTrend: opFormatted.trend,
            totalGoldDelta: totalGoldDelta,
            goldDeltaText: goldText,
            averageScoreText: averageScoreText,
            newRecordCount: newRecordCount,
            estimatedCostText: HomeDeltaCardLogic.formatEstimatedCost(playCount: playCount, pricePerTrack: pricePerTrack),
            source: source
        )
    }

    private static func formatOverpowerDelta(
        hasDelta: Bool,
        delta: Double?
    ) -> (value: Double?, text: String, trend: HomeDeltaTrend) {
        guard hasDelta, let delta, delta.isFinite else {
            return (nil, "—", .flat)
        }
        let hundredths = Int((abs(delta) * 100.0).rounded())
        guard hundredths > 0 else {
            return (delta, "±0.00", .flat)
        }
        let formatted = HomeRedesignFormatting.groupedDecimal(Double(hundredths) / 100.0, fractionDigits: 2)
        if delta > 0 {
            return (delta, "+\(formatted)", .up)
        }
        return (delta, "-\(formatted)", .down)
    }
}

// MARK: - 2. DeltaOverviewMetrics

/// D1 top 3+2 KPI summary derived from the normalized session list.
struct DeltaOverviewMetrics: Equatable, Hashable, Sendable {
    let attendanceDays: Int
    let totalPlayCount: Int
    let totalEstimatedCostText: String
    let dailyAveragePlays: Double
    let dailyAveragePlaysText: String
    let recentAverageRatingGrowth: Double?
    let recentAverageRatingGrowthText: String
    let recentAverageRatingGrowthTrend: HomeDeltaTrend
    let unitPriceText: String

    static func make(
        sessions: [DeltaSessionItem],
        isMaimai: Bool,
        pricePerTrack: String = "1"
    ) -> DeltaOverviewMetrics {
        let attendanceDays = sessions.count
        let totalPlays = sessions.reduce(0) { $0 + $1.playCount }
        let dailyAvg = attendanceDays > 0 ? Double(totalPlays) / Double(attendanceDays) : 0.0
        let dailyAvgText = attendanceDays > 0 ? String(format: "%.1f 首", dailyAvg) : "—"
        let costText = HomeDeltaCardLogic.formatEstimatedCost(playCount: totalPlays, pricePerTrack: pricePerTrack)

        let unitPrice = HomeDeltaCardLogic.resolvedUnitPrice(from: pricePerTrack)
        let unitPriceText = String(format: "¥%.1f/首", unitPrice)

        let validRecent7 = sessions
            .sorted { $0.date < $1.date }
            .suffix(7)
            .compactMap { $0.hasSnapshot ? $0.ratingValue : nil }

        let growth: Double?
        let growthText: String
        let growthTrend: HomeDeltaTrend

        if validRecent7.count >= 2, let first = validRecent7.first, let last = validRecent7.last {
            // Span divided by interval count (count - 1) avoids sign flip and off-by-one divisor bugs.
            let avgGrowth = (last - first) / Double(validRecent7.count - 1)
            growth = avgGrowth
            if isMaimai {
                let tenths = Int((abs(avgGrowth) * 10.0).rounded())
                if tenths == 0 {
                    growthText = "±0.0/次"
                    growthTrend = .flat
                } else {
                    let formatted = String(format: "%.1f", Double(tenths) / 10.0)
                    growthText = avgGrowth > 0 ? "+\(formatted)/次" : "-\(formatted)/次"
                    growthTrend = avgGrowth > 0 ? .up : .down
                }
            } else {
                let thousandths = Int((abs(avgGrowth) * 1000.0).rounded())
                if thousandths == 0 {
                    growthText = "±0.000/次"
                    growthTrend = .flat
                } else {
                    let formatted = String(format: "%.3f", Double(thousandths) / 1000.0)
                    growthText = avgGrowth > 0 ? "+\(formatted)/次" : "-\(formatted)/次"
                    growthTrend = avgGrowth > 0 ? .up : .down
                }
            }
        } else {
            growth = nil
            growthText = "—"
            growthTrend = .flat
        }

        return DeltaOverviewMetrics(
            attendanceDays: attendanceDays,
            totalPlayCount: totalPlays,
            totalEstimatedCostText: costText,
            dailyAveragePlays: dailyAvg,
            dailyAveragePlaysText: dailyAvgText,
            recentAverageRatingGrowth: growth,
            recentAverageRatingGrowthText: growthText,
            recentAverageRatingGrowthTrend: growthTrend,
            unitPriceText: unitPriceText
        )
    }
}

// MARK: - 3. DeltaChartLogic

enum DeltaChartKind: String, CaseIterable, Equatable, Hashable, Sendable {
    case playCount
    case rating

    var title: String {
        switch self {
        case .playCount: return "游玩曲数"
        case .rating: return "Rating 趋势"
        }
    }
}

enum DeltaChartRangePreset: String, CaseIterable, Equatable, Hashable, Sendable {
    case recent7
    case recent14
    case all
    case custom

    var title: String {
        switch self {
        case .recent7: return "7次"
        case .recent14: return "14次"
        case .all: return "全部"
        case .custom: return "自定义"
        }
    }
}

enum DeltaChartRange: Equatable, Hashable, Sendable {
    case recent7
    case recent14
    case all
    case custom(start: Date, end: Date)

    var preset: DeltaChartRangePreset {
        switch self {
        case .recent7: return .recent7
        case .recent14: return .recent14
        case .all: return .all
        case .custom: return .custom
        }
    }
}

struct DeltaChartReadout: Equatable {
    let primaryText: String
    let deltaText: String?
    let deltaTrend: HomeDeltaTrend?
    let subtitleText: String
    let isPinned: Bool
    let jumpSession: DeltaSessionItem?
    let footerHintText: String?

    var showsUnpinButton: Bool { isPinned }
}

enum DeltaChartLogic {
    static func normalizedCustomRange(
        start: Date,
        end: Date,
        calendar: Calendar = .current
    ) -> ClosedRange<Date> {
        let lower = calendar.startOfDay(for: min(start, end))
        let upper = calendar.startOfDay(for: max(start, end))
        return lower...upper
    }

    static func filteredSessions(
        from sessions: [DeltaSessionItem],
        range: DeltaChartRange,
        calendar: Calendar = .current
    ) -> [DeltaSessionItem] {
        let sorted = sessions.sorted { $0.date < $1.date }
        switch range {
        case .recent7:
            return Array(sorted.suffix(7))
        case .recent14:
            return Array(sorted.suffix(14))
        case .all:
            return sorted
        case .custom(let start, let end):
            let bounds = normalizedCustomRange(start: start, end: end, calendar: calendar)
            return sorted.filter { session in
                bounds.contains(calendar.startOfDay(for: session.date))
            }
        }
    }

    static func activeSeries(
        from filteredSessions: [DeltaSessionItem],
        chartKind: DeltaChartKind
    ) -> [DeltaSessionItem] {
        switch chartKind {
        case .playCount:
            return filteredSessions
        case .rating:
            return filteredSessions.filter(\.hasSnapshot)
        }
    }

    static func averagePlayCount(for series: [DeltaSessionItem]) -> Double {
        guard !series.isEmpty else { return 0 }
        return Double(series.reduce(0) { $0 + $1.playCount }) / Double(series.count)
    }

    static func maxPlayCount(for series: [DeltaSessionItem]) -> Int {
        series.map(\.playCount).max() ?? 0
    }

    static func playCountYDomain(for series: [DeltaSessionItem]) -> ClosedRange<Double> {
        let maxVal = max(maxPlayCount(for: series), 8)
        let yMax = ceil((Double(maxVal) * 1.12) / 5.0) * 5.0
        return 0.0...max(10.0, yMax)
    }

    static func ratingYDomain(for series: [DeltaSessionItem], isMaimai: Bool) -> ClosedRange<Double> {
        let values = series.compactMap(\.ratingValue)
        guard let minVal = values.min(), let maxVal = values.max() else {
            return isMaimai ? 0.0...15_000.0 : 0.0...16.0
        }
        let span = maxVal - minVal
        let pad = isMaimai ? max(20.0, span * 0.22) : max(0.05, span * 0.22)
        let lower = max(0.0, minVal - pad)
        let upper = maxVal + pad * 0.7
        if upper <= lower {
            return lower...(lower + (isMaimai ? 20.0 : 0.05))
        }
        return lower...upper
    }

    static func formatRatingValue(_ value: Double, isMaimai: Bool) -> String {
        if isMaimai {
            return HomeRedesignFormatting.groupedInteger(Int(value.rounded()))
        }
        return String(format: "%.2f", value)
    }

    static func formatRatingAxisValue(_ value: Double, isMaimai: Bool) -> String {
        formatRatingValue(value, isMaimai: isMaimai)
    }

    /// Keeps the current selection only if it is still among the visible sessions.
    static func validSelection(current: Date?, validIDs: some Collection<Date>) -> Date? {
        guard let current, validIDs.contains(current) else { return nil }
        return current
    }

    /// Tap-to-toggle selection keyed by stable `dayKey`; keys outside `validKeys` clear the selection.
    static func toggledSelection(current: String?, tapped: String?, validKeys: Set<String>) -> String? {
        guard let tapped, validKeys.contains(tapped) else { return nil }
        return current == tapped ? nil : tapped
    }

    /// Explicit categorical x domain: keeps first-seen order and drops duplicates, so a selection
    /// rule mark can never reorder the bars.
    static func xDomain(keys: [String]) -> [String] {
        var seen = Set<String>()
        return keys.filter { seen.insert($0).inserted }
    }

    /// Drag-scrub selection: a valid hit wins; beyond the plot edges it clamps to the first/last key;
    /// otherwise nothing changes. Never clears the selection.
    static func dragSelection(
        tapped: String?,
        keys: [String],
        locationX: CGFloat,
        plotMinX: CGFloat,
        plotMaxX: CGFloat
    ) -> String? {
        guard !keys.isEmpty else { return nil }
        if let tapped, keys.contains(tapped) { return tapped }
        if locationX < plotMinX { return keys.first }
        if locationX > plotMaxX { return keys.last }
        return nil
    }

    /// Pill label for the custom range, e.g. `11/2–12/4` or `2025/11/2–2026/1/4` across years.
    static func customRangeLabel(start: Date, end: Date, calendar: Calendar = .current) -> String {
        let range = normalizedCustomRange(start: start, end: end, calendar: calendar)
        let s = calendar.dateComponents([.year, .month, .day], from: range.lowerBound)
        let e = calendar.dateComponents([.year, .month, .day], from: range.upperBound)
        if s.year == e.year {
            return "\(s.month!)/\(s.day!)–\(e.month!)/\(e.day!)"
        }
        return "\(s.year!)/\(s.month!)/\(s.day!)–\(e.year!)/\(e.month!)/\(e.day!)"
    }

    static func defaultCustomDateBounds(
        for sessions: [DeltaSessionItem],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> (start: Date, end: Date) {
        let sorted = sessions.sorted { $0.date < $1.date }
        if let first = sorted.first, let last = sorted.last {
            return (calendar.startOfDay(for: first.date), calendar.startOfDay(for: last.date))
        }
        let today = calendar.startOfDay(for: now)
        return (today, today)
    }

    static func readout(
        chartKind: DeltaChartKind,
        range: DeltaChartRange,
        filteredSessions: [DeltaSessionItem],
        selectedSessionID: Date?,
        isMaimai: Bool
    ) -> DeltaChartReadout {
        let series = activeSeries(from: filteredSessions, chartKind: chartKind)

        if let selectedSessionID,
           let selected = series.first(where: { $0.id == selectedSessionID }) {
            switch chartKind {
            case .playCount:
                return DeltaChartReadout(
                    primaryText: selected.playCountText,
                    deltaText: selected.ratingDeltaText,
                    deltaTrend: selected.ratingTrend,
                    subtitleText: "\(selected.dateText) \(selected.weekdayText) · 时长 \(selected.durationText)",
                    isPinned: true,
                    jumpSession: selected,
                    footerHintText: nil
                )
            case .rating:
                return DeltaChartReadout(
                    primaryText: selected.ratingText,
                    deltaText: selected.ratingDeltaText,
                    deltaTrend: selected.ratingTrend,
                    subtitleText: "\(selected.dateText) \(selected.weekdayText) · \(selected.playCountText) · \(selected.durationText)",
                    isPinned: true,
                    jumpSession: selected,
                    footerHintText: nil
                )
            }
        }

        guard !series.isEmpty else {
            let emptySubtitle = filteredSessions.isEmpty
                ? "所选日期区间内无出勤记录"
                : "暂无 Rating 快照数据"
            return DeltaChartReadout(
                primaryText: "—",
                deltaText: nil,
                deltaTrend: nil,
                subtitleText: emptySubtitle,
                isPinned: false,
                jumpSession: nil,
                footerHintText: filteredSessions.isEmpty ? "空区间" : "暂无快照"
            )
        }

        let footerHint = series.count > 1 ? "点按或拖动锁定单日" : "单次记录态"

        switch chartKind {
        case .playCount:
            let avg = averagePlayCount(for: series)
            let maxCount = maxPlayCount(for: series)
            let scopePrefix: String = switch range {
            case .recent7, .recent14:
                "近 \(series.count) 次出勤"
            case .all:
                "全部 \(series.count) 次出勤"
            case .custom:
                "区间内 \(series.count) 次出勤"
            }
            return DeltaChartReadout(
                primaryText: String(format: "日均 %.1f 首", avg),
                deltaText: nil,
                deltaTrend: nil,
                subtitleText: "\(scopePrefix) · 单日最高 \(maxCount) 首",
                isPinned: false,
                jumpSession: nil,
                footerHintText: footerHint
            )

        case .rating:
            if series.count >= 2, let first = series.first, let last = series.last {
                let spanDelta = (last.ratingValue ?? 0) - (first.ratingValue ?? 0)
                let formattedDelta = isMaimai
                    ? HomeDeltaCardLogic.formatMaimaiDelta(hasDelta: true, ratingDelta: Int(spanDelta.rounded()))
                    : HomeDeltaCardLogic.formatChunithmDelta(hasDelta: true, ratingDelta: spanDelta)
                return DeltaChartReadout(
                    primaryText: last.ratingText,
                    deltaText: formattedDelta.text,
                    deltaTrend: formattedDelta.trend,
                    subtitleText: "\(first.dateText) → \(last.dateText)",
                    isPinned: false,
                    jumpSession: nil,
                    footerHintText: footerHint
                )
            } else {
                let only = series[0]
                return DeltaChartReadout(
                    primaryText: only.ratingText,
                    deltaText: nil,
                    deltaTrend: nil,
                    subtitleText: "仅 1 次记录（\(only.dateText)），继续传分生成趋势曲线",
                    isPinned: false,
                    jumpSession: nil,
                    footerHintText: footerHint
                )
            }
        }
    }
}

// MARK: - 4. DeltaCalendarLogic

struct DeltaCalendarCell: Identifiable, Equatable {
    let id: String
    let day: Int?
    let deltaText: String?
    let trend: HomeDeltaTrend?
    let session: DeltaSessionItem?

    var isEmptySlot: Bool { day == nil }
    var isAttendanceDay: Bool { session != nil }
}

struct DeltaCalendarMonth: Equatable {
    let yearMonth: DeltaYearMonth
    let titleText: String
    let collapsedBadgeText: String
    let expandedBadgeText: String
    let netDeltaTrend: HomeDeltaTrend
    let attendanceCount: Int
    let totalPlayCount: Int
    let footerSummaryText: String
    let canGoPrevious: Bool
    let canGoNext: Bool
    let cells: [DeltaCalendarCell]
}

enum DeltaCalendarLogic {
    static let weekdayHeaders = ["一", "二", "三", "四", "五", "六", "日"]

    static func monthBounds(for sessions: [DeltaSessionItem]) -> ClosedRange<DeltaYearMonth>? {
        let months = sessions.map(\.yearMonth)
        guard let minMonth = months.min(), let maxMonth = months.max() else {
            return nil
        }
        return minMonth...maxMonth
    }

    static func defaultYearMonth(
        for sessions: [DeltaSessionItem],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> DeltaYearMonth {
        if let latest = sessions.max(by: { $0.date < $1.date }) {
            return latest.yearMonth
        }
        return DeltaYearMonth(
            year: calendar.component(.year, from: now),
            month: calendar.component(.month, from: now)
        )
    }

    static func steppedMonth(
        from current: DeltaYearMonth,
        by offset: Int,
        within bounds: ClosedRange<DeltaYearMonth>?
    ) -> DeltaYearMonth {
        let gregorian = Calendar(identifier: .gregorian)
        let baseComps = DateComponents(year: current.year, month: current.month, day: 1)
        let candidate: DeltaYearMonth
        if let baseDate = gregorian.date(from: baseComps),
           let shiftedDate = gregorian.date(byAdding: .month, value: offset, to: baseDate) {
            candidate = DeltaYearMonth(
                year: gregorian.component(.year, from: shiftedDate),
                month: gregorian.component(.month, from: shiftedDate)
            )
        } else {
            candidate = current
        }

        guard let bounds else { return candidate }
        if candidate < bounds.lowerBound { return bounds.lowerBound }
        if candidate > bounds.upperBound { return bounds.upperBound }
        return candidate
    }

    static func shortDeltaBadge(for session: DeltaSessionItem) -> (text: String, trend: HomeDeltaTrend) {
        guard session.hasSnapshot else { return ("•", .flat) }
        guard session.hasDelta else { return ("首日", .flat) }

        if session.isMaimai {
            let delta = Int(session.ratingDeltaValue.rounded())
            if delta == 0 { return ("±0", .flat) }
            return delta > 0 ? ("+\(delta)", .up) : ("\(delta)", .down)
        } else {
            let hundredths = Int((abs(session.ratingDeltaValue) * 100.0).rounded())
            guard hundredths > 0 else { return ("±0", .flat) }
            let magnitude = String(format: "%.2f", Double(hundredths) / 100.0)
            return session.ratingDeltaValue > 0 ? ("+\(magnitude)", .up) : ("-\(magnitude)", .down)
        }
    }

    static func makeMonth(
        for yearMonth: DeltaYearMonth,
        sessions: [DeltaSessionItem],
        isMaimai: Bool,
        calendar: Calendar = .current
    ) -> DeltaCalendarMonth {
        let monthSessions = sessions.filter { $0.yearMonth == yearMonth }
        var sessionByDay: [Int: DeltaSessionItem] = [:]
        for session in monthSessions {
            sessionByDay[session.day] = session
        }

        let validDeltas = monthSessions.filter { $0.hasSnapshot && $0.hasDelta }
        let netGain = validDeltas.reduce(0.0) { $0 + $1.ratingDeltaValue }
        let netFmt: (text: String, trend: HomeDeltaTrend) = if isMaimai {
            HomeDeltaCardLogic.formatMaimaiDelta(
                hasDelta: !validDeltas.isEmpty,
                ratingDelta: Int(netGain.rounded())
            )
        } else {
            HomeDeltaCardLogic.formatChunithmDelta(
                hasDelta: !validDeltas.isEmpty,
                ratingDelta: netGain
            )
        }

        let collapsedBadgeText = monthSessions.isEmpty
            ? "\(yearMonth.shortMonthText) 无记录"
            : "\(yearMonth.shortMonthText) \(netFmt.text)"
        let expandedBadgeText = validDeltas.isEmpty
            ? "共 \(monthSessions.count) 次"
            : "本月 \(netFmt.text)"

        let totalPlays = monthSessions.reduce(0) { $0 + $1.playCount }
        let bounds = monthBounds(for: sessions)
        let canGoPrevious = bounds.map { yearMonth > $0.lowerBound } ?? false
        let canGoNext = bounds.map { yearMonth < $0.upperBound } ?? false

        var cells: [DeltaCalendarCell] = []
        if let firstOfMonth = calendar.date(from: DateComponents(year: yearMonth.year, month: yearMonth.month, day: 1)),
           let dayRange = calendar.range(of: .day, in: .month, for: firstOfMonth) {
            // Monday-first grid offset: Gregorian weekday is 1=Sun ... 7=Sat -> Mon=0 ... Sun=6.
            let weekday = calendar.component(.weekday, from: firstOfMonth)
            let leadingBlanks = (weekday - 2 + 7) % 7
            cells.reserveCapacity(leadingBlanks + dayRange.count)

            for offset in 0..<leadingBlanks {
                cells.append(DeltaCalendarCell(
                    id: "empty-\(yearMonth.id)-\(offset)",
                    day: nil,
                    deltaText: nil,
                    trend: nil,
                    session: nil
                ))
            }

            for day in dayRange {
                if let session = sessionByDay[day] {
                    let badge = shortDeltaBadge(for: session)
                    cells.append(DeltaCalendarCell(
                        id: "day-\(yearMonth.id)-\(day)",
                        day: day,
                        deltaText: badge.text,
                        trend: badge.trend,
                        session: session
                    ))
                } else {
                    cells.append(DeltaCalendarCell(
                        id: "day-\(yearMonth.id)-\(day)",
                        day: day,
                        deltaText: nil,
                        trend: nil,
                        session: nil
                    ))
                }
            }
        }

        return DeltaCalendarMonth(
            yearMonth: yearMonth,
            titleText: yearMonth.titleText,
            collapsedBadgeText: collapsedBadgeText,
            expandedBadgeText: expandedBadgeText,
            netDeltaTrend: netFmt.trend,
            attendanceCount: monthSessions.count,
            totalPlayCount: totalPlays,
            footerSummaryText: "共 \(monthSessions.count) 次 · \(totalPlays) 首",
            canGoPrevious: canGoPrevious,
            canGoNext: canGoNext,
            cells: cells
        )
    }
}

// MARK: - 5. DeltaMonthGroup

/// Attendance sessions grouped descending by year-month for D1 list rendering.
struct DeltaMonthGroup: Identifiable, Equatable {
    var id: DeltaYearMonth { yearMonth }
    let yearMonth: DeltaYearMonth
    let titleText: String
    let countText: String
    let items: [DeltaSessionItem]

    static func build(
        from sessions: [DeltaSessionItem],
        onlyGain: Bool = false
    ) -> [DeltaMonthGroup] {
        let filtered = onlyGain ? sessions.filter { $0.ratingTrend == .up } : sessions
        let grouped = Dictionary(grouping: filtered, by: \.yearMonth)
        return grouped
            .keys
            .sorted(by: >)
            .compactMap { ym -> DeltaMonthGroup? in
                guard let groupItems = grouped[ym], !groupItems.isEmpty else { return nil }
                let sortedItems = groupItems.sorted { $0.date > $1.date }
                return DeltaMonthGroup(
                    yearMonth: ym,
                    titleText: ym.titleText,
                    countText: "共 \(sortedItems.count) 次",
                    items: sortedItems
                )
            }
    }
}

// MARK: - 6. DeltaDayBreakdownLogic

struct DeltaGradeBucket: Identifiable, Equatable, Hashable, Sendable {
    var id: String { grade }
    let grade: String
    let count: Int
    let ratio: Double
    let percentageText: String
    let colorIndex: Int
}

enum DeltaAchievementKind: Equatable, Hashable, Sendable {
    case newRecord
    case apOrAj
    case fc
    case fsOrFdx
}

struct DeltaAchievementBadge: Identifiable, Equatable, Hashable, Sendable {
    var id: String { text }
    let kind: DeltaAchievementKind
    let text: String
    let count: Int
}

struct DeltaDayBreakdown: Equatable, Hashable, Sendable {
    let isMaimai: Bool
    let totalCount: Int
    let allBuckets: [DeltaGradeBucket]
    let nonZeroBuckets: [DeltaGradeBucket]
    let newCount: Int
    let apOrAjCount: Int
    let fcCount: Int
    let fsOrFdxCount: Int
    let achievementBadges: [DeltaAchievementBadge]

    func summaryText(highlightedGrade: String?) -> String {
        if let highlightedGrade,
           let bucket = nonZeroBuckets.first(where: { $0.grade == highlightedGrade }) {
            return "\(bucket.grade) · \(bucket.count) 首 (\(bucket.percentageText))"
        }
        return "共 \(totalCount) 首"
    }
}

enum DeltaDayBreakdownLogic {
    static let gradeOrder = ["SSS+", "SSS", "SS+", "SS", "S+", "S", "其他"]

    private static let lightSegmentHexes: [UInt] = [
        0xD98A00, 0xE67E22, 0x2F7CF6, 0x0FA3B1, 0x1E9E5A, 0x7C3AED, 0x9CA3AF
    ]
    private static let darkSegmentHexes: [UInt] = [
        0xFFD147, 0xFF9F38, 0x4DA3FF, 0x38D9C8, 0x4CD98A, 0xC084FC, 0x636366
    ]

    static func gradeLabel(forMaimaiAchievements achievements: Double) -> String {
        switch achievements {
        case 100.5...: return "SSS+"
        case 100.0..<100.5: return "SSS"
        case 99.5..<100.0: return "SS+"
        case 99.0..<99.5: return "SS"
        case 98.0..<99.0: return "S+"
        case 97.0..<98.0: return "S"
        default: return "其他"
        }
    }

    static func gradeLabel(forChunithmScore score: Int) -> String {
        switch score {
        case 1_009_000...: return "SSS+"
        case 1_007_500..<1_009_000: return "SSS"
        case 1_005_000..<1_007_500: return "SS+"
        case 1_000_000..<1_005_000: return "SS"
        case 990_000..<1_000_000: return "S+"
        case 975_000..<990_000: return "S"
        default: return "其他"
        }
    }

    static func segmentRGB(for colorIndex: Int, colorScheme: ColorScheme) -> SongRGBColor {
        let palette = colorScheme == .dark ? darkSegmentHexes : lightSegmentHexes
        let safeIndex = min(max(colorIndex, 0), palette.count - 1)
        return SongRGBColor(hex: palette[safeIndex])
    }

    static func segmentColor(for colorIndex: Int, colorScheme: ColorScheme) -> Color {
        segmentRGB(for: colorIndex, colorScheme: colorScheme).swiftUIColor
    }

    static func maimaiBreakdown(from entries: [UserMaimaiRecentScoreEntry]) -> DeltaDayBreakdown {
        var newCount = 0
        var apCount = 0
        var fcCount = 0
        var fsCount = 0

        for entry in entries {
            if entry.newRecord { newCount += 1 }
            if let judge = SongDetailLogic.maimaiJudgeBadgeText(from: entry.judgeStatus) {
                if judge == "AP" || judge == "AP+" {
                    apCount += 1
                } else if judge == "FC" || judge == "FC+" {
                    fcCount += 1
                }
            }
            if let sync = SongDetailLogic.maimaiSyncBadgeText(from: entry.syncStatus),
               DeltaPlayListLogic.fsSyncBadges.contains(sync) {
                fsCount += 1
            }
        }

        return makeBreakdown(
            isMaimai: true,
            grades: entries.map { gradeLabel(forMaimaiAchievements: $0.achievements) },
            newCount: newCount,
            apOrAjCount: apCount,
            fcCount: fcCount,
            fsOrFdxCount: fsCount
        )
    }

    static func chunithmBreakdown(from entries: [UserChunithmRecentScoreEntry]) -> DeltaDayBreakdown {
        var newCount = 0
        var ajCount = 0
        var fcCount = 0

        for entry in entries {
            if entry.newRecord { newCount += 1 }
            if let judge = SongDetailLogic.chunithmJudgeBadgeText(from: entry.judgeStatus, compact: true) {
                if judge == "AJ" || judge == "AJC" {
                    ajCount += 1
                } else if judge == "FC" {
                    fcCount += 1
                }
            }
        }

        return makeBreakdown(
            isMaimai: false,
            grades: entries.map { gradeLabel(forChunithmScore: $0.score) },
            newCount: newCount,
            apOrAjCount: ajCount,
            fcCount: fcCount,
            fsOrFdxCount: 0
        )
    }

    private static func makeBreakdown(
        isMaimai: Bool,
        grades: [String],
        newCount: Int,
        apOrAjCount: Int,
        fcCount: Int,
        fsOrFdxCount: Int
    ) -> DeltaDayBreakdown {
        var counts: [String: Int] = [:]
        for grade in grades {
            counts[grade, default: 0] += 1
        }
        let total = grades.count

        let allBuckets = gradeOrder.enumerated().map { index, label in
            let count = counts[label, default: 0]
            let ratio = total > 0 ? Double(count) / Double(total) : 0.0
            let percentageText = String(format: "%.1f%%", ratio * 100.0)
            return DeltaGradeBucket(
                grade: label,
                count: count,
                ratio: ratio,
                percentageText: percentageText,
                colorIndex: index
            )
        }

        var badges: [DeltaAchievementBadge] = []
        if newCount > 0 {
            badges.append(DeltaAchievementBadge(kind: .newRecord, text: "NEW ×\(newCount)", count: newCount))
        }
        if apOrAjCount > 0 {
            badges.append(DeltaAchievementBadge(
                kind: .apOrAj,
                text: "\(isMaimai ? "AP" : "AJ") ×\(apOrAjCount)",
                count: apOrAjCount
            ))
        }
        if fcCount > 0 {
            badges.append(DeltaAchievementBadge(kind: .fc, text: "FC ×\(fcCount)", count: fcCount))
        }
        if isMaimai && fsOrFdxCount > 0 {
            badges.append(DeltaAchievementBadge(kind: .fsOrFdx, text: "FS/FDX ×\(fsOrFdxCount)", count: fsOrFdxCount))
        }

        return DeltaDayBreakdown(
            isMaimai: isMaimai,
            totalCount: total,
            allBuckets: allBuckets,
            nonZeroBuckets: allBuckets.filter { $0.count > 0 },
            newCount: newCount,
            apOrAjCount: apOrAjCount,
            fcCount: fcCount,
            fsOrFdxCount: fsOrFdxCount,
            achievementBadges: badges
        )
    }
}

// MARK: - 7. DeltaPlayListLogic

enum DeltaPlayFilter: Equatable, Hashable, Sendable {
    case all
    case newRecord
    case fcOrBetter
    case fsOrBetter
    case grade(String)
}

enum DeltaPlaySort: String, CaseIterable, Equatable, Hashable, Sendable {
    case timeDesc
    case timeAsc
    case scoreDesc

    var title: String {
        switch self {
        case .timeDesc: return "时间倒序"
        case .timeAsc: return "时间正序"
        case .scoreDesc: return "成绩降序"
        }
    }

    var next: DeltaPlaySort {
        switch self {
        case .timeDesc: return .timeAsc
        case .timeAsc: return .scoreDesc
        case .scoreDesc: return .timeDesc
        }
    }
}

struct DeltaPlayFilterChip: Identifiable, Equatable, Hashable, Sendable {
    var id: String {
        switch filter {
        case .all: return "all"
        case .newRecord: return "newRecord"
        case .fcOrBetter: return "fcOrBetter"
        case .fsOrBetter: return "fsOrBetter"
        case .grade(let grade): return "grade-\(grade)"
        }
    }

    let filter: DeltaPlayFilter
    let title: String
    let count: Int

    var label: String {
        switch filter {
        case .grade(let grade):
            return "评级 \(grade) · \(count)"
        default:
            return "\(title) \(count)"
        }
    }
}

enum DeltaPlayListLogic {
    static let fsSyncBadges: Set<String> = ["FS", "FS+", "FDX", "FDX+"]
    static let searchPrompt = "搜索当日曲名或曲师"

    static func navigationTitle(for date: Date, calendar: Calendar = .current) -> String {
        "\(HomeDeltaCardLogic.formatDateMonthDay(date, calendar: calendar)) 游玩"
    }

    static func matchesFilter(_ filter: DeltaPlayFilter, maimai entry: UserMaimaiRecentScoreEntry) -> Bool {
        switch filter {
        case .all:
            return true
        case .newRecord:
            return entry.newRecord
        case .fcOrBetter:
            return RecentPlayFilter(onlyFullComboOrBetter: true).matches(maimai: entry)
        case .fsOrBetter:
            guard let sync = SongDetailLogic.maimaiSyncBadgeText(from: entry.syncStatus) else {
                return false
            }
            return fsSyncBadges.contains(sync)
        case .grade(let targetGrade):
            return DeltaDayBreakdownLogic.gradeLabel(forMaimaiAchievements: entry.achievements) == targetGrade
        }
    }

    static func matchesFilter(_ filter: DeltaPlayFilter, chunithm entry: UserChunithmRecentScoreEntry) -> Bool {
        switch filter {
        case .all:
            return true
        case .newRecord:
            return entry.newRecord
        case .fcOrBetter:
            return RecentPlayFilter(onlyFullComboOrBetter: true).matches(chunithm: entry)
        case .fsOrBetter:
            return false
        case .grade(let targetGrade):
            return DeltaDayBreakdownLogic.gradeLabel(forChunithmScore: entry.score) == targetGrade
        }
    }

    static func maimaiEntries(
        from entries: [UserMaimaiRecentScoreEntry],
        query: String = "",
        filter: DeltaPlayFilter = .all,
        sort: DeltaPlaySort = .timeDesc
    ) -> [UserMaimaiRecentScoreEntry] {
        let textFilter = RecentPlayFilter(query: query)
        return filterAndSort(
            entries: entries,
            sort: sort,
            matches: { textFilter.matches(maimai: $0) && matchesFilter(filter, maimai: $0) },
            timestamp: \.timestamp,
            score: \.achievements
        )
    }

    static func chunithmEntries(
        from entries: [UserChunithmRecentScoreEntry],
        query: String = "",
        filter: DeltaPlayFilter = .all,
        sort: DeltaPlaySort = .timeDesc
    ) -> [UserChunithmRecentScoreEntry] {
        let textFilter = RecentPlayFilter(query: query)
        return filterAndSort(
            entries: entries,
            sort: sort,
            matches: { textFilter.matches(chunithm: $0) && matchesFilter(filter, chunithm: $0) },
            timestamp: \.timestamp,
            score: { Double($0.score) }
        )
    }

    static func maimaiChips(
        for entries: [UserMaimaiRecentScoreEntry],
        activeFilter: DeltaPlayFilter = .all
    ) -> [DeltaPlayFilterChip] {
        makeChips(
            isMaimai: true,
            entries: entries,
            activeFilter: activeFilter,
            matches: matchesFilter(_:maimai:)
        )
    }

    static func chunithmChips(
        for entries: [UserChunithmRecentScoreEntry],
        activeFilter: DeltaPlayFilter = .all
    ) -> [DeltaPlayFilterChip] {
        makeChips(
            isMaimai: false,
            entries: entries,
            activeFilter: activeFilter,
            matches: matchesFilter(_:chunithm:)
        )
    }

    static func maimaiRowItems(
        from entries: [UserMaimaiRecentScoreEntry],
        duplicateTitles: Set<String>,
        calendar: Calendar = .current
    ) -> [RecentListRowItem<UserMaimaiRecentScoreEntry>] {
        let index = RecentPlayLogic.maimaiIndex(entries: entries, filter: RecentPlayFilter(), calendar: calendar)
        return index.elements.map {
            RecentPlayLogic.maimaiRow(element: $0, duplicateTitles: duplicateTitles, calendar: calendar) { $0 }
        }
    }

    static func chunithmRowItems(
        from entries: [UserChunithmRecentScoreEntry],
        calendar: Calendar = .current
    ) -> [RecentListRowItem<UserChunithmRecentScoreEntry>] {
        let index = RecentPlayLogic.chunithmIndex(entries: entries, filter: RecentPlayFilter(), calendar: calendar)
        return index.elements.map {
            RecentPlayLogic.chunithmRow(element: $0, calendar: calendar) { $0 }
        }
    }

    private static func filterAndSort<Entry>(
        entries: [Entry],
        sort: DeltaPlaySort,
        matches: (Entry) -> Bool,
        timestamp: (Entry) -> Int,
        score: (Entry) -> Double
    ) -> [Entry] {
        let filtered = entries.filter(matches)
        switch sort {
        case .timeDesc:
            return filtered.sorted { timestamp($0) > timestamp($1) }
        case .timeAsc:
            return filtered.sorted { timestamp($0) < timestamp($1) }
        case .scoreDesc:
            return filtered.sorted { lhs, rhs in
                let s1 = score(lhs)
                let s2 = score(rhs)
                if s1 != s2 { return s1 > s2 }
                return timestamp(lhs) > timestamp(rhs)
            }
        }
    }

    private static func makeChips<Entry>(
        isMaimai: Bool,
        entries: [Entry],
        activeFilter: DeltaPlayFilter,
        matches: (DeltaPlayFilter, Entry) -> Bool
    ) -> [DeltaPlayFilterChip] {
        let total = entries.count
        let newCount = entries.filter { matches(.newRecord, $0) }.count
        let fcCount = entries.filter { matches(.fcOrBetter, $0) }.count

        var chips: [DeltaPlayFilterChip] = [
            DeltaPlayFilterChip(filter: .all, title: "全部", count: total),
            DeltaPlayFilterChip(filter: .newRecord, title: "新纪录", count: newCount),
            DeltaPlayFilterChip(filter: .fcOrBetter, title: isMaimai ? "FC / AP" : "FC / AJ", count: fcCount),
        ]

        if isMaimai {
            let fsCount = entries.filter { matches(.fsOrBetter, $0) }.count
            chips.append(DeltaPlayFilterChip(filter: .fsOrBetter, title: "FS / FDX", count: fsCount))
        }

        if case .grade(let targetGrade) = activeFilter {
            let gradeCount = entries.filter { matches(.grade(targetGrade), $0) }.count
            chips.insert(
                DeltaPlayFilterChip(filter: .grade(targetGrade), title: targetGrade, count: gradeCount),
                at: 1
            )
        }

        return chips
    }
}
