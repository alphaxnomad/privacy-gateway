import Network
import SwiftUI

/// Monitors network connectivity to warn users when sharing media over active connections.
@Observable
final class NetworkPrivacyMonitor: @unchecked Sendable {
    static let shared = NetworkPrivacyMonitor()
    
    var isConnected: Bool = false
    var connectionType: String = "None"
    
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "NetworkPrivacyMonitor")
    
    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                self?.isConnected = path.status == .satisfied
                if path.usesInterfaceType(.wifi) {
                    self?.connectionType = "Wi-Fi"
                } else if path.usesInterfaceType(.cellular) {
                    self?.connectionType = "Cellular"
                } else if path.usesInterfaceType(.wiredEthernet) {
                    self?.connectionType = "Ethernet"
                } else {
                    self?.connectionType = "None"
                }
            }
        }
        monitor.start(queue: queue)
    }
    
    deinit {
        monitor.cancel()
    }
}
