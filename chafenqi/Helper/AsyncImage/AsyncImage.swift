//
//  AsyncImage.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/2/24.
//

import Foundation
import SwiftUI

struct AsyncImage<Placeholder: View>: View {
    @StateObject private var loader: ImageLoader
        private let placeholder: Placeholder
        private let image: (UIImage) -> Image
        
        /// `maxPixelSize` downsamples list thumbnails; leave nil for full-size images.
        init(
            url: URL,
            maxPixelSize: Int? = nil,
            @ViewBuilder placeholder: () -> Placeholder,
            @ViewBuilder image: @escaping (UIImage) -> Image = Image.init(uiImage:)
        ) {
            self.placeholder = placeholder()
            self.image = image
            _loader = StateObject(wrappedValue: ImageLoader(url: url, maxPixelSize: maxPixelSize))
        }
        
        var body: some View {
            content
                .onAppear(perform: loader.load)
        }
        
        private var content: some View {
            Group {
                if let loaded = loader.image {
                    image(loaded)
                } else if loader.failed {
                    ImageFailurePlaceholder()
                } else {
                    placeholder
                        .padding()
                }
            }
        }
}

/// Static placeholder shown when an image could not be loaded.
struct ImageFailurePlaceholder: View {
    var body: some View {
        Rectangle()
            .fill(Color(.tertiarySystemFill))
            .overlay {
                Image(systemName: "photo")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .accessibilityHidden(true)
    }
}
