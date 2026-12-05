//
//  WidgetData.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/6/30.
//

import Foundation
import CoreGraphics
import SwiftUI

struct WidgetData {
    struct Customization: Codable, Equatable {
        enum Module: Codable {
            case playCount, rating, lastUpload
        }
        
        static func rgba(from color: CGColor) -> [CGFloat]? {
            guard let sRGB = CGColorSpace(name: CGColorSpace.sRGB),
                  let values = color.converted(to: sRGB, intent: .defaultIntent, options: nil)?.components,
                  values.count == 4, values.allSatisfy(\.isFinite) else { return nil }
            return values
        }

        static func normalizedRGBA(_ colors: [[CGFloat]]?) -> [[CGFloat]] {
            (colors ?? []).compactMap { values in
                guard values.allSatisfy(\.isFinite) else { return nil }
                switch values.count {
                case 4:
                    return values
                case 2:
                    // Older releases stored grayscale and alpha without expanding the color.
                    return [values[0], values[0], values[0], values[1]]
                default:
                    return nil
                }
            }
        }

        static func backgroundColors(_ stored: [[CGFloat]]?) -> [Color] {
            normalizedRGBA(stored).map { values in
                Color(.sRGB, red: Double(values[0]), green: Double(values[1]),
                      blue: Double(values[2]), opacity: Double(values[3]))
            }
        }

        static func backgroundGradient(_ stored: [[CGFloat]]?) -> [Color]? {
            let colors = backgroundColors(stored)
            guard let first = colors.first, let last = colors.last else { return nil }
            return [first, last]
        }

        var maiCharType: Int?
        var maiCharUrl: String?
        var maiBgUrl: String?
        var maiColor: [[CGFloat]]?
        var maiBgBlur: Double?
        var chuCharUrl: String?
        var chuBgUrl: String?
        var chuColor: [[CGFloat]]?
        var chuBgBlur: Double?
        
        var smallModuleList: [Module]?
        var mediumModuleList: [Module]?
        var bigModuleList: [Module]?
        
        // chu big, chu small, mai big, mai small
        var darkModes: [Bool] = [false, false, false, false]
    }
    
    var username: String
    var isPremium: Bool
    
    var maimaiInfo: UserMaimaiPlayerInfoEntry?
    var chunithmInfo: UserChunithmPlayerInfo?
    
    var maiRecentOne: UserMaimaiRecentScoreEntry?
    var chuRecentOne: UserChunithmRecentScoreEntry?
    
    var chuChar: Data?
    var chuBg: Data?
    var chuCover: Data?
    
    var maiChar: Data?
    var maiBg: Data?
    var maiCover: Data?
    
    var custom: Customization?
}
