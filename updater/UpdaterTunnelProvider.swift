//
//  PacketTunnelProvider.swift
//  updater
//
//  Created by 刘易斯 on 2023/2/7.
//

import NetworkExtension

class UpdaterTunnelProvider: NEPacketTunnelProvider {
    private static let proxiedDomains = ["tgk-wcaime.wahlap.com"]
    
    override init() {
        NSLog("PTP init.")
        super.init()
    }

    override func startTunnel(options: [String : NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        NSLog("Starting Tunnel...")
        
        let settings = self.initUpdaterSettings(host: SharedValues.serverAddress, port: SharedValues.proxyServerPort)
        self.setTunnelNetworkSettings(settings) { error in
            if let e = error {
                NSLog("Failed to save settings.")
                NSLog(e.localizedDescription)
                completionHandler(e)
            } else {
                NSLog("Tunnel network settings applied; proxying \(UpdaterTunnelProvider.proxiedDomains) only.")
                completionHandler(nil)
            }
        }
    }
    
    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        // Add code here to start the process of stopping the tunnel.
        NSLog("Stopping Tunnel...")
        completionHandler()
    }
    
    override func handleAppMessage(_ messageData: Data, completionHandler: ((Data?) -> Void)?) {
        // Add code here to handle the message.
        if let handler = completionHandler {
            handler(messageData)
        }
    }
    
    override func sleep(completionHandler: @escaping () -> Void) {
        // Add code here to get ready to sleep.
        completionHandler()
    }
    
    override func wake() {
        // Add code here to wake up.
    }
    
    private func initUpdaterSettings(host: String, port: Int) -> NEPacketTunnelNetworkSettings {
        let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: host)
        
        let proxySettings = NEProxySettings()
        proxySettings.httpServer = NEProxyServer(address: host, port: port)
        proxySettings.httpsServer = NEProxyServer(address: host, port: port)
        proxySettings.autoProxyConfigurationEnabled = false
        proxySettings.httpEnabled = true
        proxySettings.httpsEnabled = true
        proxySettings.excludeSimpleHostnames = true
        proxySettings.matchDomains = UpdaterTunnelProvider.proxiedDomains
        settings.proxySettings = proxySettings
        
        // Do not take over the default route: all other traffic connects directly,
        // and the proxy only applies to matchDomains.
        let ipv4Settings = NEIPv4Settings(addresses: ["198.18.0.1"], subnetMasks: ["255.255.255.255"])
        ipv4Settings.includedRoutes = []
        settings.ipv4Settings = ipv4Settings
        
        settings.mtu = 1500
        
        return settings
    }
}


