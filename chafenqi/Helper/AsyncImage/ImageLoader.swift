//
//  ImageLoader.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/2/24.
//

import Combine
import UIKit
import SwiftUI

class ImageLoader: ObservableObject {
    @Published var image: UIImage?
    
    private let url: URL
    private var task: Task<Void, Never>?
    
    /// Loading goes through `CoverImageStore`.
    init(url: URL) {
        self.url = url
    }
    
    deinit {
        task?.cancel()
    }
    
    func load() {
        if let cached = CoverImageStore.shared.cachedImage(for: url) {
            image = cached
            return
        }
        guard task == nil, image == nil else { return }
        let url = self.url
        task = Task { [weak self] in
            let result = await CoverImageStore.shared.image(for: url)
            await MainActor.run {
                self?.image = result
                self?.task = nil
            }
        }
    }
    
    func cancel() {
        task?.cancel()
        task = nil
    }
}
