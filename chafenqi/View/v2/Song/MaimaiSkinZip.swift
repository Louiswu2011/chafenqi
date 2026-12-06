//
//  MaimaiSkinZip.swift
//  chafenqi
//
//  皮肤包用的最小 zip 读取器：只支持 stored(0) 和 deflate(8)，不支持 zip64、加密。
//

import Foundation
import Compression

enum MaimaiSkinZipError: Error, Equatable {
    case corrupt
    case unsupported
}

enum MaimaiSkinZip {
    struct Entry: Equatable {
        var name: String
        var data: Data
    }

    /// 只接受 `^[A-Za-z0-9_.-]+$` 且不含 `..` 的文件名；目录条目和其他名字跳过。
    static func isSafeName(_ name: String) -> Bool {
        guard !name.isEmpty, !name.contains("..") else { return false }
        return name.utf8.allSatisfy { b in
            (b >= 0x30 && b <= 0x39) || (b >= 0x41 && b <= 0x5a) || (b >= 0x61 && b <= 0x7a) || b == 0x5f || b == 0x2e || b == 0x2d
        }
    }

    static func entries(in input: Data) throws -> [Entry] {
        let data = Data(input)   // rebase indices to 0
        func u16(_ o: Int) throws -> Int {
            guard o >= 0, o + 2 <= data.count else { throw MaimaiSkinZipError.corrupt }
            return Int(data[o]) | Int(data[o + 1]) << 8
        }
        func u32(_ o: Int) throws -> Int {
            guard o >= 0, o + 4 <= data.count else { throw MaimaiSkinZipError.corrupt }
            return Int(data[o]) | Int(data[o + 1]) << 8 | Int(data[o + 2]) << 16 | Int(data[o + 3]) << 24
        }

        // End of Central Directory：从尾部向前找签名（注释最长 65535）。
        guard data.count >= 22 else { throw MaimaiSkinZipError.corrupt }
        var eocd = -1
        var i = data.count - 22
        let lowest = max(0, data.count - 22 - 65535)
        while i >= lowest {
            if try u32(i) == 0x06054b50 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { throw MaimaiSkinZipError.corrupt }
        let total = try u16(eocd + 10)
        let cdOffset = try u32(eocd + 16)
        if total == 0xffff || cdOffset == 0xffffffff { throw MaimaiSkinZipError.unsupported }

        var result: [Entry] = []
        var p = cdOffset
        for _ in 0..<total {
            guard try u32(p) == 0x02014b50 else { throw MaimaiSkinZipError.corrupt }
            let flags = try u16(p + 8)
            let method = try u16(p + 10)
            let csize = try u32(p + 20)
            let usize = try u32(p + 24)
            let nameLen = try u16(p + 28)
            let extraLen = try u16(p + 30)
            let commentLen = try u16(p + 32)
            let localOffset = try u32(p + 42)
            guard p + 46 + nameLen <= data.count else { throw MaimaiSkinZipError.corrupt }
            let nameData = data.subdata(in: (p + 46)..<(p + 46 + nameLen))
            p += 46 + nameLen + extraLen + commentLen

            let name = String(decoding: nameData, as: UTF8.self)
            if name.hasSuffix("/") || !isSafeName(name) { continue }
            if flags & 1 != 0 { throw MaimaiSkinZipError.unsupported }
            if csize == 0xffffffff || usize == 0xffffffff || localOffset == 0xffffffff { throw MaimaiSkinZipError.unsupported }
            guard method == 0 || method == 8 else { throw MaimaiSkinZipError.unsupported }

            guard try u32(localOffset) == 0x04034b50 else { throw MaimaiSkinZipError.corrupt }
            let lNameLen = try u16(localOffset + 26)
            let lExtraLen = try u16(localOffset + 28)
            let start = localOffset + 30 + lNameLen + lExtraLen
            guard start >= 0, csize >= 0, start + csize <= data.count else { throw MaimaiSkinZipError.corrupt }
            let payload = data.subdata(in: start..<(start + csize))

            if method == 0 {
                guard csize == usize else { throw MaimaiSkinZipError.corrupt }
                result.append(Entry(name: name, data: payload))
            } else {
                result.append(Entry(name: name, data: try inflate(payload, expectedSize: usize)))
            }
        }
        return result
    }

    private static func inflate(_ payload: Data, expectedSize: Int) throws -> Data {
        if expectedSize == 0 { return Data() }
        guard expectedSize <= 64 << 20 else { throw MaimaiSkinZipError.unsupported }
        var out = Data(count: expectedSize)
        let written: Int = out.withUnsafeMutableBytes { dst in
            payload.withUnsafeBytes { src in
                guard let d = dst.bindMemory(to: UInt8.self).baseAddress, let s = src.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(d, expectedSize, s, payload.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written == expectedSize else { throw MaimaiSkinZipError.corrupt }
        return out
    }
}
