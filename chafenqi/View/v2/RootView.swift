//
//  RootView.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/5/7.
//

import SwiftUI
import AlertToast

struct RootView: View {
    @ObservedObject var user: CFQNUser
    @ObservedObject var alertToast = AlertToastModel.shared
    
    @Binding var currentTab: RootTab
    var refreshToken: Int = 0
    
    @State var loadingCache = false
    @State private var loginHandoffActive = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    var body: some View {
        VStack {
            if (loadingCache) {
                RootLoadingCacheView(loadPrompt: user.loadPrompt)
            } else {
                ZStack {
                    if !user.didLogin || loginHandoffActive {
                        LoginView(user: user, isHandingOff: $loginHandoffActive)
                    }
                    if user.didLogin {
                        TabView(selection: $currentTab) {
                            NavigationStack {
                                HomeView(user: user, refreshToken: refreshToken) { targetTab in
                                    currentTab = targetTab
                                }
                            }
                            .tabItem {
                                Image(systemName: "house.fill")
                                Text("主页")
                            }
                            .tag(RootTab.home)

                            NavigationStack {
                                UpdaterRootView(user: user)
                            }
                            .tabItem {
                                Image(systemName: "paperplane")
                                Text("传分")
                            }
                            .tag(RootTab.updater)

                            NavigationStack {
                                SongListView(user: user)
                            }
                            .tabItem {
                                Image(systemName: "music.note.list")
                                Text("歌曲")
                            }
                            .tag(RootTab.songs)
                        }
                        .environment(\.switchRootTab, { tab in currentTab = tab })
                        .toast(isPresenting: $alertToast.show, duration: 5, tapToDismiss: true) {
                            alertToast.toast
                        }
                        .zIndex(1)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 14)))
                    }
                }
            }
        }
        .onChange(of: user.didLogin) { _, didLogin in
            // Reset the hand-off flag on logout. A logout inside the hand-off window keeps the existing
            // LoginView alive (it is not recreated) until the hand-off ends.
            if !didLogin { loginHandoffActive = false }
        }
        .onAppear {
            if (!user.jwtToken.isEmpty) {
                // Already logged in
                loadingCache = true
                Task {
                    do {
                        try await user.loadFromCache()
                        withAnimation() {
                            user.didLogin = true
                            loadingCache = false
                        }
                    } catch CFQNUserError.StaleRequest {
                        // Logged out or re-logged in meanwhile; whoever did that owns the UI state.
                        loadingCache = false
                    } catch CFQServerError.InvalidTokenError {
                        // The token is really invalid (not just offline): clear it so login starts clean.
                        print("[LoginView] Token invalid for", user.username)
                        loadingCache = false
                        user.logout()
                    } catch {
                        print("[LoginView] Cannot load cache for", user.username, error)
                        loadingCache = false
                        user.didLogin = false
                    }
                }
            }
        }
    }
}

private struct RootLoadingCacheView: View {
    let loadPrompt: String

    private var subtitle: String {
        let trimmed = loadPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "正在读取本地缓存…" : trimmed
    }

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Image("Icon")
                    .resizable()
                    .aspectRatio(1, contentMode: .fit)
                    .frame(width: 88, height: 88)
                    .clipShape(.rect(cornerRadius: 22, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(Color(.separator).opacity(0.45), lineWidth: 0.5)
                    }
                    .shadow(color: Color.black.opacity(0.10), radius: 14, x: 0, y: 6)

                VStack(spacing: 6) {
                    Text("查分器")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.primary)

                    Text(subtitle)
                        .font(.system(size: 13.5))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding(.horizontal, 24)
                }

                ProgressView()
                    .padding(.top, 4)
            }
        }
    }
}

#Preview {
    RootView(user: CFQNUser(), currentTab: .constant(.home))
}
