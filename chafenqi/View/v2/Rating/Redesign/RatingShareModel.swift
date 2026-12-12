//
//  RatingShareModel.swift
//  chafenqi
//
//  Four-state loader for the B30/B50 share image, with a per-launch image cache.
//

import SwiftUI

/// In-memory cache for the current app run. Keyed by user, game and latest upload time, so
/// uploading again or switching game never reuses a stale image.
@MainActor
final class RatingShareImageCache {
    static let shared = RatingShareImageCache()

    private var images: [String: UIImage] = [:]

    init() {}

    nonisolated static func key(username: String, isMaimai: Bool, latestUploadTimestamp: Int) -> String {
        "\(username)|\(isMaimai ? "maimai" : "chunithm")|\(latestUploadTimestamp)"
    }

    func image(for key: String) -> UIImage? {
        images[key]
    }

    func store(_ image: UIImage, for key: String) {
        images[key] = image
    }
}

@MainActor
@Observable
final class RatingShareModel {
    enum Phase: Equatable {
        case loading, slow, failed
        case ready(UIImage)
    }

    private(set) var phase: Phase = .loading
    var isFromCache = false

    private let cacheKey: String
    private let cache: RatingShareImageCache
    private let slowAfter: Duration
    private let fetch: @Sendable () async -> UIImage?

    init(
        cacheKey: String,
        cache: RatingShareImageCache = .shared,
        slowAfter: Duration = .seconds(3),
        fetch: @escaping @Sendable () async -> UIImage?
    ) {
        self.cacheKey = cacheKey
        self.cache = cache
        self.slowAfter = slowAfter
        self.fetch = fetch
    }

    /// Shows the cached image if there is one; otherwise fetches. Failures are never cached.
    func start(force: Bool = false) async {
        if !force, let cached = cache.image(for: cacheKey) {
            isFromCache = true
            phase = .ready(cached)
            return
        }

        isFromCache = false
        phase = .loading

        let slowAfter = slowAfter
        let slowTimer = Task { [weak self] in
            try? await Task.sleep(for: slowAfter)
            guard !Task.isCancelled, let self, self.phase == .loading else { return }
            self.phase = .slow
        }
        let image = await fetch()
        slowTimer.cancel()
        // The sheet was dismissed while the request was in flight.
        guard !Task.isCancelled else { return }

        if let image {
            cache.store(image, for: cacheKey)
            phase = .ready(image)
        } else {
            phase = .failed
        }
    }
}
