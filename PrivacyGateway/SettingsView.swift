import SwiftUI
import SwiftData

struct SettingsView: View {
    // Processing
    @AppStorage("saveDestination") private var saveDestination: String = "both"
    @AppStorage("imageQuality") private var imageQuality: Double = 0.95
    @AppStorage("autoProcess") private var autoProcess = false
    @AppStorage("fileNamePrefix") private var fileNamePrefix = "Cleaned"
    
    // Metadata Stripping
    @AppStorage("stripGPS") private var stripGPS = true
    @AppStorage("stripEXIF") private var stripEXIF = true
    @AppStorage("stripTIFF") private var stripTIFF = true
    @AppStorage("stripIPTC") private var stripIPTC = true
    @AppStorage("stripAppleMaker") private var stripAppleMaker = true
    
    // Face Blurring
    @AppStorage("faceBlurEnabled") private var faceBlurEnabled = false
    @AppStorage("faceBlurIntensity") private var faceBlurIntensity: Double = 20
    
    // Watermark
    @AppStorage("watermarkEnabled") private var watermarkEnabled = false
    @AppStorage("watermarkText") private var watermarkText = "Privacy Gateway"
    @AppStorage("watermarkPosition") private var watermarkPosition = "bottomRight"
    @AppStorage("watermarkOpacity") private var watermarkOpacity: Double = 0.3
    
    // Onboarding
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    
    // SwiftData
    @Environment(\.modelContext) private var modelContext
    @Query private var items: [MediaItem]
    
    // UI State
    @State private var showDeleteAllConfirmation = false
    @State private var storageSize: String = "Calculating…"
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.07, green: 0.07, blue: 0.12)
                    .ignoresSafeArea()
                
                List {
                    // MARK: - Processing
                    Section {
                        HStack {
                            Label("Save Destination", systemImage: "square.and.arrow.down")
                            Spacer()
                            Picker("", selection: $saveDestination) {
                                Text("App Only").tag("appOnly")
                                Text("Photos").tag("phoneOnly")
                                Text("Both").tag("both")
                            }
                            .labelsHidden()
                            .tint(.white.opacity(0.7))
                        }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label("Image Quality", systemImage: "photo")
                                Spacer()
                                Text("\(Int(imageQuality * 100))%")
                                    .font(.system(size: 14, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.6))
                            }
                            Slider(value: $imageQuality, in: 0.5...1.0, step: 0.05)
                                .tint(Color(red: 0.45, green: 0.55, blue: 1.0))
                        }
                        
                        HStack {
                            Label("File Name Prefix", systemImage: "textformat.abc")
                            Spacer()
                            TextField("Prefix", text: $fileNamePrefix)
                                .multilineTextAlignment(.trailing)
                                .foregroundStyle(.white.opacity(0.8))
                                .frame(maxWidth: 140)
                        }
                        
                        Toggle(isOn: $autoProcess) {
                            Label("Auto-Process on Import", systemImage: "bolt.circle")
                        }
                        .tint(Color(red: 0.45, green: 0.55, blue: 1.0))
                    } header: {
                        Text("Processing")
                    }
                    .listRowBackground(Color(red: 0.12, green: 0.12, blue: 0.18))
                    
                    // MARK: - Metadata Stripping
                    Section {
                        Toggle(isOn: $stripGPS) {
                            Label("GPS / Location", systemImage: "location.slash")
                        }
                        Toggle(isOn: $stripEXIF) {
                            Label("EXIF Data", systemImage: "camera.aperture")
                        }
                        Toggle(isOn: $stripTIFF) {
                            Label("Camera / TIFF", systemImage: "camera")
                        }
                        Toggle(isOn: $stripIPTC) {
                            Label("IPTC", systemImage: "doc.text")
                        }
                        Toggle(isOn: $stripAppleMaker) {
                            Label("Apple MakerNote", systemImage: "apple.logo")
                        }
                    } header: {
                        Text("Metadata Stripping")
                    } footer: {
                        Text("Choose which metadata categories to remove. At least one should be enabled.")
                    }
                    .listRowBackground(Color(red: 0.12, green: 0.12, blue: 0.18))
                    .tint(Color(red: 0.45, green: 0.55, blue: 1.0))
                    
                    // MARK: - Face Blurring
                    Section {
                        Toggle(isOn: $faceBlurEnabled) {
                            Label("Enable Face Blurring", systemImage: "face.dashed")
                        }
                        .tint(Color(red: 0.45, green: 0.55, blue: 1.0))
                        
                        if faceBlurEnabled {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("Blur Intensity")
                                    Spacer()
                                    Text("\(Int(faceBlurIntensity))")
                                        .font(.system(size: 14, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.6))
                                }
                                Slider(value: $faceBlurIntensity, in: 10...40, step: 1)
                                    .tint(Color(red: 0.45, green: 0.55, blue: 1.0))
                            }
                        }
                    } header: {
                        Text("Face Blurring")
                    } footer: {
                        Text("Uses on-device Vision to detect and blur faces in images.")
                    }
                    .listRowBackground(Color(red: 0.12, green: 0.12, blue: 0.18))
                    
                    // MARK: - Watermark
                    Section {
                        Toggle(isOn: $watermarkEnabled) {
                            Label("Enable Watermark", systemImage: "textformat")
                        }
                        .tint(Color(red: 0.45, green: 0.55, blue: 1.0))
                        
                        if watermarkEnabled {
                            HStack {
                                Label("Text", systemImage: "pencil")
                                Spacer()
                                TextField("Watermark text", text: $watermarkText)
                                    .multilineTextAlignment(.trailing)
                                    .foregroundStyle(.white.opacity(0.8))
                            }
                            
                            HStack {
                                Label("Position", systemImage: "arrow.up.left.and.arrow.down.right")
                                Spacer()
                                Picker("", selection: $watermarkPosition) {
                                    ForEach(WatermarkPosition.allCases, id: \.rawValue) { pos in
                                        Text(pos.displayName).tag(pos.rawValue)
                                    }
                                }
                                .labelsHidden()
                                .tint(.white.opacity(0.7))
                            }
                            
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("Opacity")
                                    Spacer()
                                    Text("\(Int(watermarkOpacity * 100))%")
                                        .font(.system(size: 14, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.6))
                                }
                                Slider(value: $watermarkOpacity, in: 0.1...0.6, step: 0.05)
                                    .tint(Color(red: 0.45, green: 0.55, blue: 1.0))
                            }
                        }
                    } header: {
                        Text("Watermark")
                    } footer: {
                        Text("Adds a semi-transparent text overlay to cleaned images.")
                    }
                    .listRowBackground(Color(red: 0.12, green: 0.12, blue: 0.18))
                    
                    // MARK: - Storage
                    Section {
                        HStack {
                            Label("Items", systemImage: "photo.stack")
                            Spacer()
                            Text("\(items.count)")
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        
                        HStack {
                            Label("Storage Used", systemImage: "internaldrive")
                            Spacer()
                            Text(storageSize)
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        
                        if !items.isEmpty {
                            Button(role: .destructive) {
                                showDeleteAllConfirmation = true
                            } label: {
                                Label("Delete All Processed Media", systemImage: "trash")
                                    .foregroundStyle(.red)
                            }
                        }
                    } header: {
                        Text("Storage")
                    }
                    .listRowBackground(Color(red: 0.12, green: 0.12, blue: 0.18))
                    
                    // MARK: - About
                    Section {
                        HStack {
                            Label("Version", systemImage: "info.circle")
                            Spacer()
                            Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        
                        Button {
                            hasCompletedOnboarding = false
                        } label: {
                            Label("Show Onboarding Again", systemImage: "arrow.counterclockwise")
                        }
                        
                        Link(destination: URL(string: "https://privacy.axnomad.com/")!) {
                            Label("Privacy Policy", systemImage: "hand.raised.fill")
                        }
                        
                        Link(destination: URL(string: "https://github.com/alphaxnomad/privacy-gateway/issues")!) {
                            Label("Contact Support", systemImage: "envelope.fill")
                        }
                    } header: {
                        Text("About")
                    } footer: {
                        Text("All processing is performed entirely on-device. Your media never leaves your phone.")
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 12)
                    }
                    .listRowBackground(Color(red: 0.12, green: 0.12, blue: 0.18))
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .preferredColorScheme(.dark)
            .confirmationDialog("Delete all processed media?", isPresented: $showDeleteAllConfirmation, titleVisibility: .visible) {
                Button("Delete All", role: .destructive) {
                    deleteAllMedia()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will permanently delete all \(items.count) items from the app library. This cannot be undone.")
            }
            .onAppear {
                calculateStorageSize()
            }
        }
    }
    
    private func calculateStorageSize() {
        guard let groupDir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.privacygateway.app") else {
            storageSize = "0 MB"
            return
        }
        let folderURL = groupDir.appendingPathComponent("ProcessedMedia", isDirectory: true)
        
        guard FileManager.default.fileExists(atPath: folderURL.path) else {
            storageSize = "0 MB"
            return
        }
        
        var totalSize: Int64 = 0
        if let enumerator = FileManager.default.enumerator(at: folderURL, includingPropertiesForKeys: [.fileSizeKey]) {
            for case let fileURL as URL in enumerator {
                if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                    totalSize += Int64(size)
                }
            }
        }
        
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        storageSize = formatter.string(fromByteCount: totalSize)
    }
    
    private func deleteAllMedia() {
        for item in items {
            MediaStorageManager.shared.deleteFile(at: item.localURL)
            modelContext.delete(item)
        }
        calculateStorageSize()
        Haptics.success()
    }
}

#Preview {
    SettingsView()
}
