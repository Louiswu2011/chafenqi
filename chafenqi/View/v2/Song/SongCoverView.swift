//
//  SongCoverView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/2/3.
//

import SwiftUI

struct SongCoverView: View {
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.displayScale) private var displayScale
    
    var coverURL: URL?
    var size: CGFloat
    var cornerRadius: CGFloat
    var withShadow = true
    var switchShadowColor = false
    var diffColor: Color?
    var rainbowStroke = false
    
    /// Thumbnails (<= 80pt) are decoded at their display size; larger covers use the original.
    private var thumbnailPixelSize: Int? {
        size <= 80 ? Int((size * max(displayScale, 1)).rounded(.up)) : nil
    }

    @ViewBuilder
    private var coverContent: some View {
        if let coverURL {
            AsyncImage(url: coverURL, maxPixelSize: thumbnailPixelSize, placeholder: {
                ProgressView()
            }, image: {
                Image(uiImage: $0)
                    .resizable()
            })
            .id(coverURL)
            .frame(width: size, height: size)
            .cornerRadius(cornerRadius)
        } else {
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(Color(.tertiarySystemFill))
                .overlay { Image(systemName: "music.note").foregroundStyle(.secondary) }
                .frame(width: size, height: size)
        }
    }

    var body: some View {
        ZStack {
            if (withShadow) {
                coverContent
                    .shadow(color: switchShadowColor ? (colorScheme == .dark ? Color.white.opacity(0.33) : Color.black.opacity(0.33)) : Color.black.opacity(0.33), radius: 5)
            } else {
                coverContent
            }

            if let color = diffColor {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(color, lineWidth: 2)
                    .frame(width: size, height: size)
            } else if rainbowStroke {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(AngularGradient(gradient: Gradient(colors: [.red, .yellow, .green, .blue, .purple, .red]), center: .center), lineWidth: 2)
                    .frame(width: size, height: size)
            }
        }
    }
}
