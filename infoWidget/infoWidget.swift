//
//  infoWidget.swift
//  infoWidget
//
//  Created by xinyue on 2023/6/27.
//

import WidgetKit
import SwiftUI
import Intents

struct Provider: IntentTimelineProvider {
    func placeholder(in context: Context) -> SimpleEntry {
        SimpleEntry(date: Date(), configuration: ConfigurationIntent(), error: "")
    }

    func getSnapshot(for configuration: ConfigurationIntent, in context: Context, completion: @escaping (SimpleEntry) -> ()) {
        completion(SimpleEntry(date: Date(), configuration: configuration, snapshot: UserInfoFetcher.loadSnapshot()))
    }

    func getTimeline(for configuration: ConfigurationIntent, in context: Context, completion: @escaping (Timeline<SimpleEntry>) -> ()) {
        let entry = SimpleEntry(date: Date(), configuration: configuration, snapshot: UserInfoFetcher.loadSnapshot())
        completion(Timeline(entries: [entry], policy: .atEnd))
    }
}

struct SimpleEntry: TimelineEntry {
    var date: Date
    var configuration: ConfigurationIntent
    var isPremium: Bool = false
    var maimai: UserMaimaiPlayerInfoEntry? = nil
    var chunithm: UserChunithmPlayerInfo? = nil
    var maiRecentOne: UserMaimaiRecentScoreEntry? = nil
    var chuRecentOne: UserChunithmRecentScoreEntry? = nil
    var maiCover: Data = Data()
    var chuCover: Data = Data()
    var maiBg: Data = Data()
    var chuBg: Data = Data()
    var maiChar: Data = Data()
    var chuChar: Data = Data()
    var custom: WidgetData.Customization? = nil
    var error: String
}

extension SimpleEntry {
    init(date: Date, configuration: ConfigurationIntent, snapshot: WidgetSnapshot) {
        self.init(
            date: date, configuration: configuration, isPremium: snapshot.isPremium,
            maimai: snapshot.maimai, chunithm: snapshot.chunithm,
            maiRecentOne: snapshot.maiRecentOne, chuRecentOne: snapshot.chuRecentOne,
            maiCover: snapshot.maiCover, chuCover: snapshot.chuCover,
            maiBg: snapshot.maiBg, chuBg: snapshot.chuBg,
            maiChar: snapshot.maiChar, chuChar: snapshot.chuChar,
            custom: snapshot.custom, error: "")
    }
}




struct infoWidget: Widget {
    let kind: String = "userInfoWidget"

    var body: some WidgetConfiguration {
        IntentConfiguration(kind: kind, intent: ConfigurationIntent.self, provider: Provider()) { entry in
            infoWidgetEntryView(entry: entry)
        }
        .contentMarginsDisabledIfAvailable()
        .configurationDisplayName("玩家信息")
        .description("此小组件将显示您的玩家信息和概况")
        .supportedFamilies([.systemMedium, .systemSmall])
    }
}

struct infoWidget_Previews: PreviewProvider {
    static var previews: some View {
        infoWidgetEntryView(entry: SimpleEntry(date: Date(), configuration: ConfigurationIntent(), error: ""))
            .previewContext(WidgetPreviewContext(family: .systemMedium))
    }
}

extension Color {
    init(red: Int, green: Int, blue: Int){
        self.init(red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255)
    }
}

extension WidgetConfiguration {
    func contentMarginsDisabledIfAvailable() -> some WidgetConfiguration {
        if #available(iOSApplicationExtension 17.0, *) {
            return self.contentMarginsDisabled()
        } else {
            return self
        }
    }
}
