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
    
    var body: some View {
        VStack {
            if (loadingCache) {
                VStack {
                    Image("Icon")
                        .resizable()
                        .aspectRatio(1, contentMode: .fit)
                        .frame(width: 100)
                        .mask(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(AngularGradient(gradient: Gradient(colors: [.red, .yellow, .green, .blue, .purple, .red]), center: .center), lineWidth: 3))
                        .padding(.bottom)
                    ProgressView(user.loadPrompt)
                }
            } else if (user.didLogin) {
                TabView(selection: $currentTab) {
                    NavigationView {
                        HomeView(user: user, refreshToken: refreshToken)
                    }
                    .tabItem {
                        Image(systemName: "house.fill")
                        Text("主页")
                    }
                    .tag(RootTab.home)
                    .navigationViewStyle(.stack)
                    
                    NavigationView {
                        UpdaterRootView(user: user)
                    }
                    .tabItem {
                        Image(systemName: "paperplane")
                        Text("传分")
                    }
                    .tag(RootTab.updater)
                    .navigationViewStyle(.stack)
                    
                    NavigationStack {
                        SongListView(user: user)
                    }
                    .tabItem {
                        Image(systemName: "music.note.list")
                        Text("歌曲")
                    }
                    .tag(RootTab.songs)
                }
                .toast(isPresenting: $alertToast.show, duration: 5, tapToDismiss: true) {
                    alertToast.toast
                }
            } else {
                LoginView(user: user)
            }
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

struct RootView_Previews: PreviewProvider {
    static var previews: some View {
        RootView(user: CFQNUser(), currentTab: .constant(.home))
    }
}
