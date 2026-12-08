//
//  CFQTeamServer.swift
//  chafenqi
//
//  Created by 刘易斯 on 2024/12/24.
//

import Foundation

enum TeamSearchResult {
    case found(TeamBasicInfo)
    case notFound
    case failure(String)
}

enum TeamServerError: Error {
    case badStatus(Int)
}

/// Executes one team request. Injectable so tests can answer with a chosen status and body.
typealias TeamDataLoader = @Sendable (URLRequest) async throws -> (Data, URLResponse)

/// Outcome of a team action (accept, reject, delete…), judged by HTTP status only.
enum TeamActionResult: Equatable {
    case success
    case failure(String)

    static let networkFailureText = "网络连接失败，请稍后重试"

    /// 2xx is success. Anything else fails with the body text, or a status fallback when the body is empty.
    static func classify(status: Int, body: String) -> TeamActionResult {
        if (200..<300).contains(status) { return .success }
        return .failure(failureText(status: status, body: body))
    }

    static func failureText(status: Int, body: String) -> String {
        let text = body.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? "请求失败（HTTP \(status)）" : text
    }
}

struct CFQTeamServer {
    static let session = URLSession(configuration: .default)
    static let encoder = JSONEncoder()
    static let decoder = JSONDecoder()
    static let defaultLoader: TeamDataLoader = { try await session.data(for: $0) }

    static func decodeTextResponse(_ data: Data) -> String {
        String(decoding: data, as: UTF8.self)
    }

    
    static private func fetchFromServer(
        method: String,
        path: String,
        payload: Data? = nil,
        queries: [URLQueryItem] = [],
        token: String? = nil,
        loader: TeamDataLoader = CFQTeamServer.defaultLoader
    ) async throws -> (Data, URLResponse) {
        var url = URLComponents(string: CFQServer.serverAddress + "api/team/" + path)!
        if !queries.isEmpty {
            url.queryItems = queries
        }
        var request = URLRequest(url: url.url!)
        request.httpMethod = method
        request
            .setValue(
                "application/json; charset=utf-8",
                forHTTPHeaderField: "Content-Type"
            )
        if let payload = payload {
            request
                .setValue(
                    "\(payload.count)",
                    forHTTPHeaderField: "Content-Length"
                )
            request.httpBody = payload
        }
        if let token = token {
            request
                .setValue(
                    "bearer \(token)",
                    forHTTPHeaderField: "Authorization"
                )
        }
        let (data, response) = try await loader(request)
        print("Response from \(path)")
        print("Status Code: \(response.statusCode())")
        print("Response Body Length: \(data.count)")
        return (data, response)
    }
    
    static private func fetchFromTeam(
        token: String,
        game: Int,
        teamId: Int,
        method: String,
        path: String,
        payload: Data? = nil,
        queries: [URLQueryItem] = [],
        loader: TeamDataLoader = CFQTeamServer.defaultLoader
    ) async throws -> (Data, URLResponse) {
        return try await fetchFromServer(
            method: method,
            path: "\(game.gameString())/\(teamId)/\(path)",
            payload: payload,
            queries: queries,
            token: token,
            loader: loader
        )
    }
    
    /// Maximum characters of an application message.
    static let applyMessageLimit = 60

    /// Request body of `POST …/apply`: the backend stores it verbatim as the message.
    static func applyMessageBody(_ message: String) -> Data {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        return Data(String(trimmed.prefix(applyMessageLimit)).utf8)
    }

    /// `/current` answers with the team id, or an empty / non-positive body when not in a team.
    static func parseCurrentTeamId(_ text: String) -> Int? {
        guard let id = Int(text.trimmingCharacters(in: .whitespacesAndNewlines)), id > 0 else { return nil }
        return id
    }

    private static func requireOK(_ response: URLResponse) throws {
        let code = response.statusCode()
        guard code == 200 else { throw TeamServerError.badStatus(code) }
    }

    /// Throwing variant of `fetchCurrentTeam`: network errors and non-200 answers throw.
    static func loadCurrentTeam(authToken: String, game: Int) async throws -> Int? {
        let (data, response) = try await fetchFromServer(
            method: "GET", path: "\(game.gameString())/current", token: authToken)
        try requireOK(response)
        return parseCurrentTeamId(String(decoding: data, as: UTF8.self))
    }

    static func loadTeamInfo(authToken: String, game: Int, teamId: Int) async throws -> TeamInfo {
        let (data, response) = try await fetchFromServer(
            method: "GET", path: "\(game.gameString())/\(teamId)", token: authToken)
        try requireOK(response)
        return try decoder.decode(TeamInfo.self, from: data)
    }

    static func loadAllTeamInfos(authToken: String, game: Int) async throws -> [TeamBasicInfo] {
        let (data, response) = try await fetchFromServer(
            method: "GET", path: "\(game.gameString())", token: authToken)
        try requireOK(response)
        return try decoder.decode([TeamBasicInfo].self, from: data)
    }

    static func fetchCurrentTeam(
        authToken: String,
        game: Int
    ) async -> Int? {
        do {
            let (data, _) = try await fetchFromServer(
                method: "GET",
                path: "\(game.gameString())/current",
                token: authToken
            )
            
            return Int(String(data: data, encoding: .utf8) ?? "")
        } catch {
            print("Failed to fetch current team: \(error)")
            return nil
        }
    }
    
    static func fetchTeamInfo(
        authToken: String,
        game: Int,
        teamId: Int
    ) async -> TeamInfo? {
        do {
            let (data, _) = try await fetchFromServer(
                method: "GET",
                path: "\(game.gameString())/\(teamId)",
                token: authToken
            )
            return try decoder.decode(TeamInfo.self, from: data)
        } catch {
            print("Failed to fetch team info: \(error)")
            return nil
        }
    }
    
    /// Path (relative to `api/team/`) for the team-code lookup; nil when the code is empty after trimming.
    static func searchPath(game: Int, teamCode: String) -> String? {
        let code = teamCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty,
              let encoded = code.addingPercentEncoding(withAllowedCharacters: .alphanumerics) else {
            return nil
        }
        return "\(game.gameString())/code/\(encoded)"
    }
    
    static func parseSearchResponse(data: Data, response: URLResponse) -> TeamSearchResult {
        let code = response.statusCode()
        switch code {
        case 200:
            if let info = try? decoder.decode(TeamBasicInfo.self, from: data) {
                return .found(info)
            }
            return .failure("服务器返回了无法解析的数据")
        case 404:
            return .notFound
        default:
            return .failure("服务器错误（HTTP \(code)）")
        }
    }
    
    static func searchTeam(
        authToken: String,
        game: Int,
        teamCode: String
    ) async -> TeamSearchResult {
        guard let path = searchPath(game: game, teamCode: teamCode) else {
            return .notFound
        }
        do {
            let (data, response) = try await fetchFromServer(method: "GET", path: path, token: authToken)
            return parseSearchResponse(data: data, response: response)
        } catch {
            print("Failed to search team: \(error)")
            return .failure(error.localizedDescription)
        }
    }
    
    static func fetchAllTeamInfos(
        authToken: String,
        game: Int
    ) async -> [TeamBasicInfo] {
        do {
            let (data, _) = try await fetchFromServer(method: "GET", path: "\(game.gameString())", token: authToken)
            return try decoder.decode(Array<TeamBasicInfo>.self, from: data)
        } catch {
            print("Failed to fetch all game \(game) teams: \(error)")
            return []
        }
    }
    
    static func createTeam(
        authToken: String,
        payload: TeamCreatePayload
    ) async -> String {
        do {
            let (data, _) = try await fetchFromServer(
                method: "POST",
                path: "\(payload.game.gameString())/create",
                payload: try encoder.encode(payload),
                token: authToken
            )
            return decodeTextResponse(data)
        } catch {
            print("Failed to create team: \(error)")
            return "未知错误，请联系开发者。"
        }
    }
    
    static func applyForTeam(
        authToken: String,
        game: Int,
        teamId: Int,
        message: String,
        loader: TeamDataLoader = CFQTeamServer.defaultLoader
    ) async -> TeamApplyOutcome {
        do {
            let (data, response) = try await fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "POST",
                path: "apply",
                payload: applyMessageBody(message),
                loader: loader
            )
            return TeamApplyOutcome.classify(
                status: response.statusCode(), body: decodeTextResponse(data))
        } catch {
            print("Failed to apply for team: \(error)")
            return .failure(TeamActionResult.networkFailureText)
        }
    }
    
    static func leaveTeam(
        authToken: String,
        game: Int,
        teamId: Int
    ) async -> String {
        do {
            let (data, _) = try await fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "DELETE",
                path: "leave"
            )
            return decodeTextResponse(data)
        } catch {
            print("Failed to leave team: \(error)")
            return "未知错误，请联系开发者。"
        }
    }
    
    static func getTeamBulletinBoard(
        authToken: String,
        game: Int,
        teamId: Int
    ) async -> [TeamBulletinBoardEntry]? {
        do {
            let (data, _) = try await fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "GET",
                path: "bulletin"
            )
            return try decoder.decode([TeamBulletinBoardEntry].self, from: data)
        } catch {
            print("Failed to get team bulletin board: \(error)")
            return nil
        }
    }
    
    static func addTeamBulletinBoardEntry(
        authToken: String,
        game: Int,
        teamId: Int,
        message: String
    ) async -> String {
        do {
            let payload = try JSONSerialization.data(
                withJSONObject: ["message": message]
            )
            let (data, _) = try await fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "POST",
                path: "bulletin",
                payload: payload
            )
            return decodeTextResponse(data)
        } catch {
            print("Failed to add team bulletin board entry: \(error)")
            return "未知错误，请联系开发者：\(error)"
        }
    }
    
    static func deleteTeamBulletinBoardEntry(
        authToken: String,
        game: Int,
        teamId: Int,
        entryId: Int,
        loader: TeamDataLoader = CFQTeamServer.defaultLoader
    ) async -> TeamActionResult {
        do {
            let (data, response) = try await fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "DELETE",
                path: "bulletin",
                queries: [URLQueryItem(name: "id", value: String(entryId))],
                loader: loader
            )
            return TeamActionResult.classify(
                status: response.statusCode(), body: decodeTextResponse(data))
        } catch {
            print("Failed to delete team bulletin board entry: \(error)")
            return .failure(TeamActionResult.networkFailureText)
        }
    }
    
    static func adminAcceptMember(
        authToken: String,
        game: Int,
        teamId: Int,
        pendingMemberId: Int,
        loader: TeamDataLoader = CFQTeamServer.defaultLoader
    ) async -> TeamActionResult {
        do {
            let payload = try JSONSerialization.data(
                withJSONObject: ["userId": pendingMemberId]
            )
            let (data, response) = try await fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "POST",
                path: "admin/member/accept",
                payload: payload,
                loader: loader
            )
            return TeamActionResult.classify(
                status: response.statusCode(), body: decodeTextResponse(data))
        } catch {
            print("Failed to accept member: \(error)")
            return .failure(TeamActionResult.networkFailureText)
        }
    }
    
    static func adminRejectMember(
        authToken: String,
        game: Int,
        teamId: Int,
        pendingMemberId: Int,
        loader: TeamDataLoader = CFQTeamServer.defaultLoader
    ) async -> TeamActionResult {
        do {
            let payload = try JSONSerialization.data(
                withJSONObject: ["userId": pendingMemberId]
            )
            let (data, response) = try await fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "POST",
                path: "admin/member/reject",
                payload: payload,
                loader: loader
            )
            return TeamActionResult.classify(
                status: response.statusCode(), body: decodeTextResponse(data))
        } catch {
            print("Failed to reject member: \(error)")
            return .failure(TeamActionResult.networkFailureText)
        }
    }
    
    static func adminKickMember(
        authToken: String,
        game: Int,
        teamId: Int,
        memberId: Int
    ) async -> String {
        do {
            let (data, _) = try await fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "DELETE",
                path: "admin/member/kick",
                queries: [URLQueryItem(name: "userId", value: String(memberId))]
            )
            return decodeTextResponse(data)
        } catch {
            print("Failed to kick member: \(error)")
            return "未知错误，请联系开发者：\(error)"
        }
    }
    
    static func adminTransferOwnership(
        authToken: String,
        game: Int,
        teamId: Int,
        newLeaderUserId: Int
    ) async -> String {
        do {
            let payload = try JSONSerialization.data(
                withJSONObject: ["newLeaderUserId": newLeaderUserId]
            )
            let (data, _) = try await fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "PUT",
                path: "admin/member/transfer",
                payload: payload
            )
            return decodeTextResponse(data)
        } catch {
            print("Failed to transfer ownership: \(error)")
            return "未知错误，请联系开发者：\(error)"
        }
    }
    
    static func adminRotateTeamCode(authToken: String, game: Int, teamId: Int) async -> Bool {
        do {
            let (_, response) = try await CFQTeamServer.fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "POST",
                path: "admin/update/code"
            )
            return response.statusCode() == 200
        } catch {
            print("CFQTeamServer: Failed to rotate team code: \(error)")
            return false
        }
    }

    static func adminUpdateTeamName(authToken: String, game: Int, teamId: Int, newName: String) async -> String {
        do {
            let payload = try JSONSerialization.data(
                withJSONObject: ["displayName": newName],
                options: []
            )
            let (data, _) = try await CFQTeamServer.fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "POST",
                path: "admin/update/name",
                payload: payload
            )
            return String(data: data, encoding: .utf8) ?? ""
        } catch {
            print("CFQTeamServer: Failed to update team name: \(error)")
            return "未知错误，请联系开发者。"
        }
    }

    static func adminUpdateTeamStyle(authToken: String, game: Int, teamId: Int, newStyle: String) async -> String {
        do {
            let payload = try JSONSerialization.data(
                withJSONObject: ["style": newStyle],
                options: []
            )
            let (data, _) = try await CFQTeamServer.fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "POST",
                path: "admin/update/style",
                payload: payload
            )
            return String(data: data, encoding: .utf8) ?? ""
        } catch {
            print("CFQTeamServer: Failed to update team style: \(error)")
            return "未知错误，请联系开发者。"
        }
    }

    static func adminUpdateTeamRemarks(authToken: String, game: Int, teamId: Int, newRemarks: String) async -> String {
        do {
            let payload = try JSONSerialization.data(
                withJSONObject: ["remarks": newRemarks],
                options: []
            )
            let (data, _) = try await CFQTeamServer.fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "POST",
                path: "admin/update/remarks",
                payload: payload
            )
            return String(data: data, encoding: .utf8) ?? ""
        } catch {
            print("CFQTeamServer: Failed to update team remarks: \(error)")
            return "未知错误，请联系开发者。"
        }
    }

    static func adminUpdateTeamPromotable(authToken: String, game: Int, teamId: Int, promotable: Bool) async -> Bool {
        do {
            let payload = try JSONSerialization.data(
                withJSONObject: ["promotable": promotable],
                options: []
            )
            let (_, response) = try await CFQTeamServer.fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "POST",
                path: "admin/update/promotable",
                payload: payload
            )
            return response.statusCode() == 200
        } catch {
            print("CFQTeamServer: Failed to update team promotable: \(error)")
            return false
        }
    }

    static func adminUpdateTeamCourse(authToken: String, game: Int, teamId: Int, newCourse: TeamUpdateCoursePayload) async -> String {
        do {
            let payload = try encoder.encode(newCourse)
            let (data, _) = try await CFQTeamServer.fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "POST",
                path: "admin/update/course",
                payload: payload
            )
            return String(data: data, encoding: .utf8) ?? ""
        } catch {
            print("CFQTeamServer: Failed to update team course: \(error)")
            return "未知错误，请联系开发者。"
        }
    }

    static func adminSetPinnedMessage(
        authToken: String,
        game: Int,
        teamId: Int,
        pinnedMessageId: Int,
        loader: TeamDataLoader = CFQTeamServer.defaultLoader
    ) async -> TeamActionResult {
        do {
            let payload = try JSONSerialization.data(
                withJSONObject: ["id": pinnedMessageId],
                options: []
            )
            let (data, response) = try await CFQTeamServer.fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "POST",
                path: "admin/update/pinned",
                payload: payload,
                loader: loader
            )
            return TeamActionResult.classify(
                status: response.statusCode(), body: decodeTextResponse(data))
        } catch {
            print("CFQTeamServer: Failed to set pinned message: \(error)")
            return .failure(TeamActionResult.networkFailureText)
        }
    }

    static func adminResetPinnedMessage(
        authToken: String,
        game: Int,
        teamId: Int,
        loader: TeamDataLoader = CFQTeamServer.defaultLoader
    ) async -> TeamActionResult {
        do {
            let (data, response) = try await CFQTeamServer.fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "DELETE",
                path: "admin/update/pinned",
                loader: loader
            )
            return TeamActionResult.classify(
                status: response.statusCode(), body: decodeTextResponse(data))
        } catch {
            print("CFQTeamServer: Failed to reset pinned message: \(error)")
            return .failure(TeamActionResult.networkFailureText)
        }
    }

    static func adminDisbandTeam(authToken: String, game: Int, teamId: Int) async -> Bool {
        do {
            let (_, response) = try await CFQTeamServer.fetchFromTeam(
                token: authToken,
                game: game,
                teamId: teamId,
                method: "DELETE",
                path: "admin/disband"
            )
            return response.statusCode() == 200
        } catch {
            print("CFQTeamServer: Failed to disband team: \(error)")
            return false
        }
    }
    
}

extension Int {
    func gameString() -> String {
        return if self == 0 { "chunithm" } else { "maimai" }
    }
}
