//
//  SponsorLogic.swift
//  chafenqi
//

import Foundation

enum SponsorLogic {
    /// 名单超过这个人数时默认折叠。
    static let collapsedLimit = 10

    /// 服务器按时间正序返回，这里倒序后去重（保留首次出现的位置）。拿到数据时只算一次。
    static func prepare(_ raw: [String]) -> [String] {
        var seen = Set<String>()
        return raw.reversed().filter { seen.insert($0).inserted }
    }

    static func canCollapse(_ list: [String]) -> Bool {
        list.count > collapsedLimit
    }

    static func visible(_ list: [String], expanded: Bool) -> [String] {
        expanded ? list : Array(list.prefix(collapsedLimit))
    }
}
