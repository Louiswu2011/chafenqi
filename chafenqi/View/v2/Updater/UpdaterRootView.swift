//
//  UpdaterRootView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/5/8.
//

import SwiftUI

struct UpdaterRootView: View {
    @ObservedObject var user: CFQNUser
    @ObservedObject var service = TunnelManagerService.shared

    var body: some View {
        Group {
            switch UpdaterProxyPhase.resolve(
                loadState: service.loadState,
                hasManager: service.manager != nil,
                status: nil,
                isSubmitting: false,
                lastError: nil
            ) {
            case .loading:
                ProgressView("正在读取代理配置…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemGroupedBackground))
            case .loadFailed(let message):
                ContentUnavailableView {
                    Label("无法读取代理配置", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                } actions: {
                    Button("重试") {
                        loadProfileFromDevice()
                    }
                    .buttonStyle(.borderedProminent)
                }
                .background(Color(.systemGroupedBackground))
            case .notInstalled:
                UpdaterWelcomeView(user: user)
            case .idle, .submitting, .failed:
                UpdaterView(user: user)
            }
        }
        .onAppear {
            loadProfileFromDevice()
        }
        .navigationTitle("传分")
        .navigationBarTitleDisplayMode(.large)
    }

    func loadProfileFromDevice() {
        service.loadProfile { result in
            switch result {
            case .success():
                print("[Updater] Profile Loaded.")
            case .failure(let error):
                print(error)
            }
        }
    }
}

struct UpdaterRootView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack {
            UpdaterRootView(user: CFQNUser())
        }
    }
}
