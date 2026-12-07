//
//  ImageLoader.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/2/24.
//

import Combine
import UIKit
import SwiftUI

@MainActor
class ImageLoader: ObservableObject {
    @Published var image: UIImage?
    /// Set when the download or decode failed, so views can stop showing a spinner.
    @Published var failed = false
    
    private let url: URL
    private let store: CoverImageStore
    private let maxPixelSize: Int?
    private var task: Task<Void, Never>?
    
    /// Loading goes through `CoverImageStore`. With `maxPixelSize` the image is downsampled
    /// to that many pixels (list thumbnails); without it the original is used.
    init(url: URL, store: CoverImageStore = .shared, maxPixelSize: Int? = nil) {
        self.url = url
        self.store = store
        self.maxPixelSize = maxPixelSize
    }
    
    deinit {
        task?.cancel()
    }
    
    func load() {
        if let maxPixelSize {
            if let cached = store.cachedThumbnail(for: url, maxPixelSize: maxPixelSize) {
                image = cached
                return
            }
        } else if let cached = store.cachedImage(for: url) {
            image = cached
            return
        }
        guard task == nil, image == nil else { return }
        failed = false
        let url = self.url
        let store = self.store
        let maxPixelSize = self.maxPixelSize
        task = Task { [weak self] in
            let result: UIImage?
            if let maxPixelSize {
                result = await store.thumbnail(for: url, maxPixelSize: maxPixelSize)
            } else {
                result = await store.image(for: url)
            }
            guard !Task.isCancelled else { return }
            self?.image = result
            self?.failed = (result == nil)
            self?.task = nil
        }
    }
    
    func cancel() {
        task?.cancel()
        task = nil
    }
}
