//
//  TunnelManagerService.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/2/8.
//

import Foundation
import NetworkExtension
import UIKit

enum TunnelProfileLoadState: Equatable {
    case loading
    case loaded
    case failed(message: String)
}

enum TunnelErrorText {
    /// Readable text for errors from NetworkExtension preference calls.
    static func message(for error: Error) -> String {
        let nsError = error as NSError
        if nsError.domain == NEVPNErrorDomain,
           nsError.code == NEVPNError.configurationReadWriteFailed.rawValue {
            return "需要在系统弹窗中允许添加 VPN 配置"
        }
        return error.localizedDescription
    }
}

final class TunnelManagerService: ObservableObject {
    @Published private(set) var manager: NETunnelProviderManager?
    @Published private(set) var isStarted = false
    @Published private(set) var loadState: TunnelProfileLoadState = .loading
    
    static let shared = TunnelManagerService()
    
    private var observer: AnyObject?
    
    private init() {
        observer = NotificationCenter.default.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
            self?.loadProfile { _ in }
        }
    }
    
    func loadProfile(_ completion: @escaping (Result<Void, Error>) -> Void) {
        // Keep showing the current content when silently reloading after it was loaded once.
        if loadState != .loaded {
            loadState = .loading
        }
        NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, error in
            DispatchQueue.main.async {
                guard let self = self else {
                    NSLog("I'm not me.")
                    return
                }
                
                if let error = error {
                    NSLog("Error loading profile: %@", String(describing: error))
                    if self.loadState != .loaded {
                        self.loadState = .failed(message: TunnelErrorText.message(for: error))
                    }
                    completion(.failure(error))
                } else {
                    self.manager = managers?.first
                    self.isStarted = self.manager != nil
                    self.loadState = .loaded
                    print("Loaded preference from settings.")
                    completion(.success(()))
                }
            }
        }
    }
    
    func installProfile(_ completion: @escaping (Result<Void, Error>) -> Void) {
        let m = self.makeManager()
        m.saveToPreferences() { error in
            if let error = error {
                DispatchQueue.main.async { completion(.failure(error)) }
                return
            }
            
            m.loadFromPreferences { [weak self] error in
                DispatchQueue.main.async {
                    if let error = error {
                        completion(.failure(error))
                        return
                    }
                    self?.manager = m
                    self?.loadState = .loaded
                    completion(.success(()))
                }
            }
        }
    }
    
    func removeProfile(_ completion: @escaping (Result<Void, Error>) -> Void) {
        guard let manager else {
            completion(.success(()))
            return
        }
        manager.removeFromPreferences() { [weak self] error in
            DispatchQueue.main.async {
                if let error = error {
                    completion(.failure(error))
                    return
                }
                
                self?.manager = nil
                completion(.success(()))
            }
        }
    }
    
    private func makeManager() -> NETunnelProviderManager {
        let manager = NETunnelProviderManager()
        manager.localizedDescription = "国服更新代理"
        
        let proto = NETunnelProviderProtocol()
        proto.providerBundleIdentifier = "com.nltv.chafenqi.updater"
        proto.serverAddress = SharedValues.serverAddress
        
        manager.protocolConfiguration = proto
        
        manager.isEnabled = true
        
        return manager
    }
}

extension NEVPNStatus: CustomStringConvertible {
    public var description: String {
        switch self {
        case .disconnected: return "未连接"
        case .disconnecting: return "断开中"
        case .invalid: return "无效"
        case .connected: return "已连接"
        case .connecting: return "连接中"
        case .reasserting: return "重连中"
        @unknown default: return "未知"
        }
    }
}
