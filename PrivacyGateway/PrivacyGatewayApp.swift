import SwiftUI
import SwiftData

@main
struct PrivacyGatewayApp: App {
    let container: ModelContainer
    
    init() {
        do {
            guard let groupDir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.privacygateway.app") else {
                fatalError("App Group container not found")
            }
            let storeURL = groupDir.appendingPathComponent("PrivacyGateway.store")
            let config = ModelConfiguration(url: storeURL)
            container = try ModelContainer(for: MediaItem.self, configurations: config)
        } catch {
            fatalError("Failed to initialize ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            OnboardingView()
        }
        .modelContainer(container)
    }
}
