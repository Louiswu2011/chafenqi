//
//  RatingShareView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2024/09/30.
//

import SwiftUI

struct RatingShareView: View {
    var type: String
    
    @ObservedObject var user: CFQNUser
    @State private var doneLoading = false
    @State private var image: UIImage? = nil
    
    var body: some View {
        VStack {
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .cornerRadius(10.0)
                Spacer()
                HStack {
                    Button {
                        shareImage(image: image)
                    } label: {
                        Label("分享", systemImage: "square.and.arrow.up")
                    }
                }
            } else {
                ProgressView(label: {
                    Text("生成图片中...")
                })
            }
        }
        .navigationTitle(type == "b30" ? "B30分表" : "B50分表")
        .navigationBarTitleDisplayMode(.inline)
        .padding()
        .task {
            image = nil
            if user.currentMode == 0 {
                await fetchB30Image()
            } else {
                await fetchB50Image()
            }
        }
    }
    
    func fetchB30Image() async {
        let result = await CFQImageServer.getChunithmB30Image(authToken: user.jwtToken)
        guard !Task.isCancelled else { return }
        image = result
    }
    
    func fetchB50Image() async {
        let result = await CFQImageServer.getMaimaiB50Image(authToken: user.jwtToken)
        guard !Task.isCancelled else { return }
        image = result
    }
    
    func shareImage(image: UIImage) {
        if let viewController = UIApplication.shared.windows.first?.rootViewController {
            let activityViewController = UIActivityViewController(activityItems: [image], applicationActivities: nil)
            activityViewController.popoverPresentationController?.sourceView = viewController.view
            activityViewController.popoverPresentationController?.sourceRect = .zero
            UIApplication.shared.windows.first?.rootViewController?.present(activityViewController, animated: true)
        }
    }
}

