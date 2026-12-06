import SwiftUI
import PhotosUI
import Photos
import AVKit
import UniformTypeIdentifiers
import StoreKit

/// In-app view for selecting and processing photos/videos directly.
/// Supports batch selection, selective metadata stripping, face blurring, and auto-process.
struct ProcessingView: View {
    @State private var selectedItems: [PhotosPickerItem] = []
    
    // Media State (single-item mode)
    @State private var isVideo = false
    
    // SwiftData Context
    @Environment(\.modelContext) private var modelContext
    @Environment(\.requestReview) private var requestReview
    
    // Metadata State
    @State private var showMetadata = false
    @State private var showMetadataDiff = false
    @State private var extractedMetadata: [MetadataGroup] = []
    @State private var originalMetadata: [MetadataGroup] = []
    @State private var originalImage: UIImage?
    @State private var originalImageData: Data?
    @State private var processedImage: UIImage?
    @State private var originalVideoURL: URL?
    @State private var processedVideoURL: URL?
    @State private var videoThumbnail: UIImage?
    
    // Settings
    @AppStorage("saveDestination") private var saveDestination: String = "both"
    @AppStorage("imageQuality") private var imageQuality: Double = 0.95
    @AppStorage("autoProcess") private var autoProcess = false
    @AppStorage("fileNamePrefix") private var fileNamePrefix = "Cleaned"
    @AppStorage("stripGPS") private var stripGPS = true
    @AppStorage("stripEXIF") private var stripEXIF = true
    @AppStorage("stripTIFF") private var stripTIFF = true
    @AppStorage("stripIPTC") private var stripIPTC = true
    @AppStorage("stripAppleMaker") private var stripAppleMaker = true
    @AppStorage("faceBlurEnabled") private var faceBlurEnabled = false
    @AppStorage("faceBlurIntensity") private var faceBlurIntensity: Double = 20
    @AppStorage("watermarkEnabled") private var watermarkEnabled = false
    @AppStorage("watermarkText") private var watermarkText = "Privacy Gateway"
    @AppStorage("watermarkPosition") private var watermarkPosition = "bottomRight"
    @AppStorage("watermarkOpacity") private var watermarkOpacity: Double = 0.3
    @AppStorage("successfulProcessesCount") private var successfulProcessesCount = 0
    
    private let networkMonitor = NetworkPrivacyMonitor.shared
    
    // UI State
    @State private var isProcessing = false
    @State private var processingProgress: Float = 0
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var showSavedAlert = false
    @State private var hasMedia = false
    
    // Batch State
    @State private var batchMode = false
    @State private var batchItems: [(image: UIImage?, data: Data?, videoURL: URL?, isVideo: Bool)] = []
    @State private var batchProcessedCount = 0
    @State private var batchTotalCount = 0
    @State private var batchProcessingLabel = ""

    private let mediaProcessor = MediaProcessor()
    private let videoProcessor = VideoProcessor()

    private var strippingOptions: MetadataStrippingOptions {
        MetadataStrippingOptions(
            stripGPS: stripGPS,
            stripEXIF: stripEXIF,
            stripTIFF: stripTIFF,
            stripIPTC: stripIPTC,
            stripAppleMaker: stripAppleMaker
        )
    }

    var body: some View {
        ZStack {
            Color(red: 0.07, green: 0.07, blue: 0.12)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    pickerSection

                    if hasMedia {
                        previewSection
                        controlsSection
                        actionButtons
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
        }
        .navigationTitle("Process Media")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Error", isPresented: $showError) {
            Button("OK") {}
        } message: {
            Text(errorMessage)
        }
        .alert("Saved", isPresented: $showSavedAlert) {
            Button("OK") {}
        } message: {
            Text(batchMode ? "All \(batchTotalCount) items saved." : "Cleaned media saved.")
        }
        .sheet(isPresented: $showMetadata) {
            MetadataView(metadataGroups: extractedMetadata, fileName: isVideo ? "Video Metadata" : "Image Metadata")
        }
        .sheet(isPresented: $showMetadataDiff) {
            MetadataDiffView(before: originalMetadata, after: extractedMetadata)
        }
        .onDisappear {
            cleanupTemporaryFiles()
        }
        .onChange(of: selectedItems) { _, newItems in
            cleanupTemporaryFiles() // Clear previous before loading new
            Task {
                await loadMedia(from: newItems)
            }
        }
    }

    /// Deletes all temporary files created during processing to protect privacy.
    private func cleanupTemporaryFiles() {
        let fileManager = FileManager.default
        
        // 1. Cleanup single item URLs
        if let url = originalVideoURL {
            try? fileManager.removeItem(at: url)
        }
        if let url = processedVideoURL {
            try? fileManager.removeItem(at: url)
        }
        
        // 2. Cleanup batch item URLs
        for item in batchItems {
            if let url = item.videoURL {
                try? fileManager.removeItem(at: url)
            }
        }
    }

    // MARK: - Picker Section

    private var pickerSection: some View {
        PhotosPicker(
            selection: $selectedItems,
            maxSelectionCount: 20,
            matching: .any(of: [.images, .videos]),
            photoLibrary: .shared()
        ) {
            if hasMedia {
                HStack {
                    Image(systemName: "arrow.triangle.2.circlepath.camera")
                        .font(.system(size: 15))
                    Text(batchMode ? "Choose Different Media (\(batchTotalCount) selected)" : "Choose Different Media")
                        .font(.system(size: 15, weight: .medium))
                }
                .foregroundStyle(.white.opacity(0.8))
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .modifier(GlassBackground(cornerRadius: 20, material: .ultraThinMaterial))
            } else {
                VStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.35, green: 0.45, blue: 1.0).opacity(0.2),
                                        Color(red: 0.55, green: 0.35, blue: 0.95).opacity(0.2)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 80, height: 80)
                            .shadow(color: .purple.opacity(0.3), radius: 15, y: 5)

                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 34, weight: .semibold))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.45, green: 0.55, blue: 1.0),
                                        Color(red: 0.75, green: 0.45, blue: 1.0)
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    }

                    Text("Select Media")
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("Choose photos or videos to clean")
                        .font(.system(size: 15))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 260)
                .modifier(GlassBackground(cornerRadius: 24, material: .ultraThinMaterial))
            }
        }
    }

    // MARK: - Preview

    @ViewBuilder
    private var previewSection: some View {
        if isProcessing {
            VStack(spacing: 24) {
                ZStack {
                    GlowingProgressRing(progress: processingProgress)
                        .frame(width: 80, height: 80)
                    
                    Text("\(Int(processingProgress * 100))%")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }

                Text(batchProcessingLabel.isEmpty ?
                    (isVideo ? "Scrubbing video metadata…" : "Cleaning image…") :
                    batchProcessingLabel)
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(32)
            .frame(maxWidth: .infinity)
            .frame(height: 220)
            .glassCard(cornerRadius: 20)
            .transition(.opacity)
        } else if batchMode {
            // Batch preview: show count
            VStack(spacing: 12) {
                Image(systemName: "photo.stack.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(red: 0.45, green: 0.55, blue: 1.0), Color(red: 0.75, green: 0.45, blue: 1.0)],
                            startPoint: .leading, endPoint: .trailing
                        )
                    )
                
                Text("\(batchTotalCount) items selected")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                
                if batchProcessedCount > 0 {
                    Text("\(batchProcessedCount) of \(batchTotalCount) processed")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.green.opacity(0.8))
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .glassCard(cornerRadius: 20)
        } else {
            HStack(spacing: 12) {
                VStack(spacing: 6) {
                    Text("Original")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.5))
                    
                    if isVideo {
                        videoPreview(url: originalVideoURL, thumbnail: videoThumbnail)
                    } else {
                        imagePreview(image: originalImage)
                    }
                }

                VStack(spacing: 6) {
                    Text("Cleaned")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(isProcessed ? .green.opacity(0.8) : .white.opacity(0.5))

                    if isVideo {
                        if let url = processedVideoURL {
                            videoPreview(url: url, thumbnail: videoThumbnail, isCleaned: true)
                                .transition(.opacity)
                        } else {
                            videoPlaceholder(thumbnail: videoThumbnail)
                        }
                    } else {
                        if let image = processedImage {
                            imagePreview(image: image, isCleaned: true)
                                .transition(.opacity)
                        } else {
                            imagePlaceholder(image: originalImage)
                        }
                    }
                }
            }
            .frame(minHeight: 200)
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: isProcessed)
            
            // Privacy score
            if !isVideo, let originalData = originalImageData {
                if let cleaned = processedImage,
                   let cleanedData = cleaned.jpegData(compressionQuality: CGFloat(imageQuality)) {
                    PrivacyScoreComparisonView(beforeData: originalData, afterData: cleanedData)
                } else {
                    PrivacyScoreView(imageData: originalData)
                }
            }
        }
    }
    
    private var isProcessed: Bool {
        if batchMode {
            return batchProcessedCount == batchTotalCount && batchProcessedCount > 0
        }
        return (isVideo && processedVideoURL != nil) || (!isVideo && processedImage != nil)
    }
    
    @ViewBuilder
    private func imagePreview(image: UIImage?, isCleaned: Bool = false) -> some View {
        if let image = image {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 240)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(isCleaned ? .green.opacity(0.2) : .white.opacity(0.1), lineWidth: 1)
                )
        } else {
             RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.03))
                .frame(height: 240)
        }
    }
    
    @ViewBuilder
    private func imagePlaceholder(image: UIImage?) -> some View {
        if let image = image {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 240)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(.white.opacity(0.1), lineWidth: 1)
                )
                .opacity(0.4)
                .overlay {
                    Text("Tap Process")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                }
        } else {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.03))
                .frame(height: 240)
        }
    }
    
    @ViewBuilder
    private func videoPreview(url: URL?, thumbnail: UIImage?, isCleaned: Bool = false) -> some View {
        if let url = url {
            VideoPlayer(player: AVPlayer(url: url))
                .frame(height: 240)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(isCleaned ? .green.opacity(0.2) : .white.opacity(0.1), lineWidth: 1)
                )
        } else if let thumbnail = thumbnail {
            Image(uiImage: thumbnail)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 240)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(isCleaned ? .green.opacity(0.2) : .white.opacity(0.1), lineWidth: 1)
                )
        } else {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.03))
                .frame(height: 240)
        }
    }
    
    @ViewBuilder
    private func videoPlaceholder(thumbnail: UIImage?) -> some View {
        if let thumbnail = thumbnail {
            Image(uiImage: thumbnail)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 240)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(.white.opacity(0.1), lineWidth: 1)
                )
                .opacity(0.4)
                .overlay {
                    Text("Tap Process")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                }
        } else {
             RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.03))
                .frame(height: 240)
        }
    }

    // MARK: - Controls

    private var controlsSection: some View {
        VStack(spacing: 0) {
            // Strip Metadata row
            HStack {
                Image(systemName: "location.slash.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.45))
                    .frame(width: 28)

                Text("Strip Metadata")
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundStyle(.white)

                Spacer()

                Text("Always On")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(.green.opacity(0.2)))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            
            Divider().background(.white.opacity(0.1)).padding(.leading, 64)
            
            // Face Blur row
            HStack {
                Image(systemName: "face.dashed")
                    .font(.system(size: 18))
                    .foregroundStyle(Color(red: 0.45, green: 0.7, blue: 1.0))
                    .frame(width: 28)

                Text("Blur Faces")
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundStyle(.white)

                Spacer()

                if faceBlurEnabled {
                    Text("On · \(Int(faceBlurIntensity))")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color(red: 0.45, green: 0.7, blue: 1.0))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color(red: 0.45, green: 0.7, blue: 1.0).opacity(0.2)))
                } else {
                    Text("Off")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white.opacity(0.4))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(.white.opacity(0.1)))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
        }
        .glassCard(cornerRadius: 16)
    }

    // MARK: - Actions

    private var actionButtons: some View {
        VStack(spacing: 12) {
            if !isProcessed {
                if !batchMode {
                    Button {
                        Haptics.tap()
                        showMetadata = true
                    } label: {
                        Label("View Metadata", systemImage: "info.circle")
                    }
                    .buttonStyle(GlassButtonStyle(tintColor: Color(red: 0.3, green: 0.3, blue: 0.4)))
                    .disabled(isProcessing)
                }
                
                Button {
                    Haptics.tap()
                    Task { await processMedia() }
                } label: {
                    Label(batchMode ? "Process All (\(batchTotalCount))" : "Process Media", systemImage: "wand.and.stars")
                }
                .buttonStyle(GlassButtonStyle())
                .disabled(isProcessing)
            }

            if isProcessed {
                HStack {
                    Text("Save to")
                        .foregroundStyle(.white.opacity(0.8))
                        .font(.system(size: 15, weight: .medium))
                    Spacer()
                    Picker("Destination", selection: $saveDestination) {
                        Text("App Library").tag("appOnly")
                        Text("Photo Library").tag("phoneOnly")
                        Text("Both").tag("both")
                    }
                    .tint(.white)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .glassCard(cornerRadius: 14)
                
                if !batchMode {
                    Button {
                        Haptics.tap()
                        showMetadataDiff = true
                    } label: {
                        Label("View Metadata Changes", systemImage: "arrow.left.arrow.right")
                    }
                    .buttonStyle(GlassButtonStyle(tintColor: Color(red: 0.3, green: 0.3, blue: 0.4)))
                }
                
                // Network alert
                if networkMonitor.isConnected {
                    HStack(spacing: 10) {
                        Image(systemName: "wifi.exclamationmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.orange)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Connected via \(networkMonitor.connectionType)")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.orange)
                            Text("Sharing will transmit over the network")
                                .font(.system(size: 12))
                                .foregroundStyle(.white.opacity(0.5))
                        }
                        
                        Spacer()
                    }
                    .padding(12)
                    .glassCard(cornerRadius: 12)
                }
                
                Button {
                    Haptics.tap()
                    Task { await saveProcessedMedia() }
                } label: {
                    Label(batchMode ? "Save All Clean Copies" : "Save Clean Copy", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(GlassButtonStyle(tintColor: Color(red: 0.2, green: 0.7, blue: 0.4)))

                Button {
                    Haptics.tap()
                    withAnimation {
                        cleanupTemporaryFiles()
                        processedImage = nil
                        processedVideoURL = nil
                        batchProcessedCount = 0
                    }
                } label: {
                    Label("Reset", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                }
                .buttonStyle(PlainButtonStyle())
                .glassCard(cornerRadius: 14)
            }
        }
    }

    // MARK: - Logic

    private func loadMedia(from items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }

        // Reset state
        processedImage = nil
        processedVideoURL = nil
        originalImage = nil
        originalImageData = nil
        originalVideoURL = nil
        videoThumbnail = nil
        hasMedia = false
        batchMode = false
        batchItems = []
        batchProcessedCount = 0
        batchTotalCount = 0
        batchProcessingLabel = ""

        if items.count == 1 {
            // Single item mode
            await loadSingleMedia(from: items[0])
        } else {
            // Batch mode
            batchMode = true
            batchTotalCount = items.count
            hasMedia = true
            
            // Load all items into batchItems
            for item in items {
                if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
                    do {
                        if let movie = try await item.loadTransferable(type: MovieTransferable.self) {
                            let tempURL = FileManager.default.temporaryDirectory
                                .appendingPathComponent(UUID().uuidString)
                                .appendingPathExtension("mp4")
                            try FileManager.default.copyItem(at: movie.url, to: tempURL)
                            batchItems.append((image: nil, data: nil, videoURL: tempURL, isVideo: true))
                        }
                    } catch {
                        // Skip failed items silently
                    }
                } else {
                    do {
                        if let data = try await item.loadTransferable(type: Data.self),
                           let uiImage = UIImage(data: data) {
                            batchItems.append((image: uiImage, data: data, videoURL: nil, isVideo: false))
                        }
                    } catch {
                        // Skip failed items
                    }
                }
            }
            
            batchTotalCount = batchItems.count
            
            if autoProcess {
                await processMedia()
            }
        }
    }
    
    private func loadSingleMedia(from item: PhotosPickerItem) async {
        if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
            do {
                if let movie = try await item.loadTransferable(type: MovieTransferable.self) {
                     let tempURL = FileManager.default.temporaryDirectory
                         .appendingPathComponent(UUID().uuidString)
                         .appendingPathExtension("mp4")
                     try FileManager.default.copyItem(at: movie.url, to: tempURL)
                     
                     originalVideoURL = tempURL
                     isVideo = true
                     hasMedia = true
                     
                     let asset = AVURLAsset(url: tempURL)
                     let generator = AVAssetImageGenerator(asset: asset)
                     generator.appliesPreferredTrackTransform = true
                     if let cgImage = try? generator.copyCGImage(at: .zero, actualTime: nil) {
                         videoThumbnail = UIImage(cgImage: cgImage)
                     }
                     
                     let metadata = await MetadataExtractor.extractMetadata(from: tempURL)
                     await MainActor.run {
                         self.extractedMetadata = metadata
                         self.originalMetadata = metadata
                     }
                     
                     if autoProcess { await processMedia() }
                } else {
                    errorMessage = "Could not load video."
                    showError = true
                }
            } catch {
                errorMessage = "Failed to load video: \(error.localizedDescription)"
                showError = true
            }
        } else {
             do {
                 if let data = try await item.loadTransferable(type: Data.self),
                    let uiImage = UIImage(data: data) {
                     originalImage = uiImage
                     originalImageData = data
                     isVideo = false
                     hasMedia = true
                     
                     let metadata = MetadataExtractor.extractMetadata(from: data)
                     await MainActor.run {
                         self.extractedMetadata = metadata
                         self.originalMetadata = metadata
                     }
                     
                     if autoProcess { await processMedia() }
                 } else {
                     errorMessage = "Could not load image."
                     showError = true
                 }
             } catch {
                 errorMessage = "Failed to load image: \(error.localizedDescription)"
             }
        }
    }
    
    // MARK: - Process Media

    private func processMedia() async {
        isProcessing = true
        processingProgress = 0.1

        do {
            if batchMode {
                try await processBatch()
            } else {
                try await processSingle()
            }
            processingProgress = 1.0
            Haptics.success()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
            Haptics.error()
        }

        isProcessing = false
    }
    
    private func processSingle() async throws {
        let options = strippingOptions
        
        if isVideo, let url = originalVideoURL {
            let outputURL = try await videoProcessor.processVideo(
                at: url
            ) { progress in
                Task { @MainActor in
                    processingProgress = progress
                }
            }
            processedVideoURL = outputURL
            
            let metadata = await MetadataExtractor.extractMetadata(from: outputURL)
            await MainActor.run {
                self.extractedMetadata = metadata
            }
        } else if let original = originalImage,
                  let data = original.jpegData(compressionQuality: CGFloat(imageQuality)) {
            processingProgress = 0.3
            
            // Strip metadata
            var resultData = try await mediaProcessor.stripMetadata(from: data, options: options)
            processingProgress = 0.6
            
            // Face blur if enabled (images only)
            if faceBlurEnabled {
                resultData = try await mediaProcessor.detectAndBlurFaces(in: resultData, blurRadius: Float(faceBlurIntensity))
            }
            processingProgress = 0.8
            
            // Watermark if enabled (images only)
            if watermarkEnabled, var image = UIImage(data: resultData) {
                image = WatermarkEngine.apply(
                    to: image,
                    text: watermarkText,
                    position: WatermarkPosition(rawValue: watermarkPosition) ?? .bottomRight,
                    opacity: watermarkOpacity
                )
                resultData = image.jpegData(compressionQuality: CGFloat(imageQuality)) ?? resultData
            }
            processingProgress = 0.9
            
            if let result = UIImage(data: resultData) {
                processedImage = result
            }
            
            let metadata = MetadataExtractor.extractMetadata(from: resultData)
            await MainActor.run {
                self.extractedMetadata = metadata
            }
        }
    }
    
    private func processBatch() async throws {
        let options = strippingOptions
        let total = batchItems.count
        
        for (index, item) in batchItems.enumerated() {
            await MainActor.run {
                batchProcessingLabel = "Processing \(index + 1) of \(total)…"
                processingProgress = Float(index) / Float(total)
            }
            
            if item.isVideo, let url = item.videoURL {
                let _ = try await videoProcessor.processVideo(at: url) { _ in }
            } else if let data = item.data {
                var resultData = try await mediaProcessor.stripMetadata(from: data, options: options)
                if faceBlurEnabled {
                    resultData = try await mediaProcessor.detectAndBlurFaces(in: resultData, blurRadius: Float(faceBlurIntensity))
                }
                // Watermark if enabled
                if watermarkEnabled, var image = UIImage(data: resultData) {
                    image = WatermarkEngine.apply(
                        to: image,
                        text: watermarkText,
                        position: WatermarkPosition(rawValue: watermarkPosition) ?? .bottomRight,
                        opacity: watermarkOpacity
                    )
                    resultData = image.jpegData(compressionQuality: CGFloat(imageQuality)) ?? resultData
                }
                // Store back for saving
                batchItems[index] = (image: UIImage(data: resultData), data: resultData, videoURL: nil, isVideo: false)
            }
            
            await MainActor.run {
                batchProcessedCount = index + 1
            }
        }
    }

    private func saveProcessedMedia() async {
        let saveToPhone = saveDestination == "both" || saveDestination == "phoneOnly"
        let saveToApp = saveDestination == "both" || saveDestination == "appOnly"
        
        do {
            if batchMode {
                try await saveBatch(saveToPhone: saveToPhone, saveToApp: saveToApp)
            } else {
                try await saveSingle(saveToPhone: saveToPhone, saveToApp: saveToApp)
            }
            
            showSavedAlert = true
            Haptics.success()
            
            successfulProcessesCount += 1
            if successfulProcessesCount == 3 || successfulProcessesCount == 10 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    requestReview()
                }
            }
        } catch {
            errorMessage = "Failed to save: \(error.localizedDescription)"
            showError = true
            Haptics.error()
        }
    }
    
    private func saveSingle(saveToPhone: Bool, saveToApp: Bool) async throws {
        if saveToPhone {
            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard status == .authorized || status == .limited else {
                errorMessage = "Photo library access is required to save to phone."
                showError = true
                return
            }
            
            if isVideo, let url = processedVideoURL {
                try await saveVideoToPhotoLibrary(url)
            } else if let processed = processedImage,
                      let imageData = processed.jpegData(compressionQuality: CGFloat(imageQuality)) {
                try await saveImageDataToPhotoLibrary(imageData)
            }
        }
        
        if saveToApp {
            let id = UUID()
            var thumbnailData: Data? = nil
            let fileName = isVideo ? "\(fileNamePrefix)Video_\(id.uuidString.prefix(6))" : "\(fileNamePrefix)Image_\(id.uuidString.prefix(6))"
            let ext = isVideo ? "mp4" : "jpeg"
            
            if isVideo, let url = processedVideoURL {
                _ = try MediaStorageManager.shared.saveFile(from: url, id: id, fileExtension: ext)
                if let thumb = videoThumbnail {
                    thumbnailData = thumb.resizedForThumbnail()
                }
            } else if let processed = processedImage, let data = processed.jpegData(compressionQuality: CGFloat(imageQuality)) {
                _ = try MediaStorageManager.shared.saveData(data, id: id, fileExtension: ext)
                thumbnailData = processed.resizedForThumbnail()
            }
            
            let mediaItem = MediaItem(id: id, originalFileName: fileName, fileExtension: ext, isVideo: isVideo, thumbnailData: thumbnailData)
            
            await MainActor.run {
                modelContext.insert(mediaItem)
            }
        }
    }
    
    private func saveBatch(saveToPhone: Bool, saveToApp: Bool) async throws {
        if saveToPhone {
            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard status == .authorized || status == .limited else {
                errorMessage = "Photo library access is required."
                showError = true
                return
            }
        }
        
        for item in batchItems {
            let id = UUID()
            let ext = item.isVideo ? "mp4" : "jpeg"
            let fileName = item.isVideo ? "\(fileNamePrefix)Video_\(id.uuidString.prefix(6))" : "\(fileNamePrefix)Image_\(id.uuidString.prefix(6))"
            
            if item.isVideo, let url = item.videoURL {
                if saveToPhone { try await saveVideoToPhotoLibrary(url) }
                if saveToApp {
                    _ = try MediaStorageManager.shared.saveFile(from: url, id: id, fileExtension: ext)
                    let mediaItem = MediaItem(id: id, originalFileName: fileName, fileExtension: ext, isVideo: true, thumbnailData: nil)
                    await MainActor.run { modelContext.insert(mediaItem) }
                }
            } else if let data = item.data {
                if saveToPhone { try await saveImageDataToPhotoLibrary(data) }
                if saveToApp {
                    _ = try MediaStorageManager.shared.saveData(data, id: id, fileExtension: ext)
                    let thumbnailData = item.image?.resizedForThumbnail()
                    let mediaItem = MediaItem(id: id, originalFileName: fileName, fileExtension: ext, isVideo: false, thumbnailData: thumbnailData)
                    await MainActor.run { modelContext.insert(mediaItem) }
                }
            }
        }
    }
}

// MARK: - Helpers

/// Helper struct for loading video from PhotosPicker
struct MovieTransferable: Transferable {
    let url: URL
    
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent(received.file.lastPathComponent)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return Self(url: copy)
        }
    }
}

/// Saves image data to the Photo Library without crossing actor isolation boundaries.
private func saveImageDataToPhotoLibrary(_ data: Data) async throws {
    let tempURL = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)
        .appendingPathExtension("jpg")
    try data.write(to: tempURL)
    defer { try? FileManager.default.removeItem(at: tempURL) }

    try await PHPhotoLibrary.shared().performChanges {
        PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: tempURL)
    }
}

/// Saves video file to the Photo Library without crossing actor isolation boundaries.
private func saveVideoToPhotoLibrary(_ url: URL) async throws {
    try await PHPhotoLibrary.shared().performChanges {
        PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
    }
}

#Preview {
    NavigationStack {
        ProcessingView()
    }
    .preferredColorScheme(.dark)
}
