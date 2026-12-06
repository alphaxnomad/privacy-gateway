import SwiftUI
import SwiftData
import os

private let perfLog = Logger(subsystem: "com.privacygateway", category: "TabPerformance")

struct MainTabView: View {
    @State private var selectedTab = 0
    @State private var tabSwitchStart: CFAbsoluteTime = 0
    
    private let tabNames = ["Clean", "Camera", "Library", "Settings"]
    
    var body: some View {
        TabView(selection: $selectedTab) {
            ProcessingView()
                .tabItem {
                    Label("Clean", systemImage: "sparkles")
                }
                .tag(0)
            
            CameraCaptureView()
                .tabItem {
                    Label("Camera", systemImage: "camera")
                }
                .tag(1)
            
            LibraryView()
                .tabItem {
                    Label("Library", systemImage: "photo.stack")
                }
                .tag(2)
            
            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }
                .tag(3)
        }
        .tint(Color(red: 0.45, green: 0.55, blue: 1.0))
        .preferredColorScheme(.dark)
        .onChange(of: selectedTab) { oldTab, newTab in
            tabSwitchStart = CFAbsoluteTimeGetCurrent()
            perfLog.notice("🔀 Tab switch: \(tabNames[oldTab]) → \(tabNames[newTab])")
            // Measure after next CADisplayLink frame
            DispatchQueue.main.async {
                let elapsed = CFAbsoluteTimeGetCurrent() - self.tabSwitchStart
                perfLog.notice("🔀 Tab \(self.tabNames[newTab]) main-queue: \(String(format: "%.1f", elapsed * 1000))ms")
            }
        }
    }
}
