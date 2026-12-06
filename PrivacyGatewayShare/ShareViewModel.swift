import SwiftUI
import UIKit
import AVFoundation
import Photos
import UniformTypeIdentifiers
import SwiftData

/// Tracks the current state of media in the share extension.
enum MediaState {
    case empty
    case loading
    case loaded
    case processing
    case processed
    case error
}

/// View model managing state, processing, and lifecycle for the Share Extension.
@MainActor
class ShareViewModel: ObservableObject {
    // MARK: - Published State

    @Published var mediaState: MediaState = .empty
    @Published var originalImage: UIImage?
    @Published var processedImage: UIImage?
    @Published var videoThumbnail: UIImage?
    @Published var isVideo = false
    @Published var isProcessing = false
    @Published var processingProgress: Float = 0
    @Published var showError = false
    @Published var errorMessage = ""
    
    // Metadata Viewer State
    @Published var showMetadata = false
    @Published var extractedMetadata: [MetadataGroup] = []

    // MARK: - Settings (from @AppStorage)
    @AppStorage("stripGPS") private var stripGPS = true
    @AppStorage("stripEXIF") private var stripEXIF = true
    @AppStorage("stripTIFF") private var stripTIFF = true
    @AppStorage("stripIPTC") private var stripIPTC = true
    @AppStorage("stripAppleMaker") private var stripAppleMaker = true
    @AppStorage("faceBlurEnabled") private var faceBlurEnabled = false
    @AppStorage("faceBlurIntensity") private var faceBlurIntensity: Double = 20
    @AppStorage("imageQuality") private var imageQuality: Double = 0.95

    @AppStorage("fileNamePrefix") private var fileNamePrefix = "Cleaned"

    private var strippingOptions: MetadataStrippingOptions {
        MetadataStrippingOptions(
            stripGPS: stripGPS,
            stripEXIF: stripEXIF,
            stripTIFF: stripTIFF,
            stripIPTC: stripIPTC,
            stripAppleMaker: stripAppleMaker
        )
    }

    // MARK: - Private State

    private weak var extensionContext: NSExtensionContext?
    private let mediaProcessor = MediaProcessor()
    private let videoProcessor = VideoProcessor()

    private var originalImageData: Data?
    private var processedImageData: Data?
    nonisolated(unsafe) private var originalVideoURL: URL?
    nonisolated(unsafe) private var processedVideoURL: URL?

    // MARK: - Init

    init(extensionContext: NSExtensionContext) {
        self.extensionContext = extensionContext
    }

    // MARK: - Load Shared Media

    func loadSharedMedia() async {
        mediaState = .loading

        guard let extensionItems = extensionContext?.inputItems as? [NSExtensionItem] else {
            showErrorMessage("No media found in share request.")
            return
        }

        for item in extensionItems {
            guard let attachments = item.attachments else { continue }

            for provider in attachments {
                // Try image first
                if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                    await loadImage(from: provider)
                    return
                }

                // Then video
                if provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) {
                    await loadVideo(from: provider)
                    return
                }
            }
        }

        showErrorMessage("No supported media found. Share a photo or video.")
    }

    private func loadImage(from provider: NSItemProvider) async {
        do {
            let data = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Data, Error>) in
                provider.loadItem(forTypeIdentifier: UTType.image.identifier, options: nil) { item, error in
                    if let error = error {
                        continuation.resume(throwing: error)
                        return
                    }

                    if let url = item as? URL,
                       let data = try? Data(contentsOf: url) {
                        continuation.resume(returning: data)
                    } else if let data = item as? Data {
                        continuation.resume(returning: data)
                    } else if let image = item as? UIImage,
                               let data = image.jpegData(compressionQuality: 1.0) {
                        continuation.resume(returning: data)
                    } else {
                        continuation.resume(throwing: ProcessingError.failedToLoadImage)
                    }
                }
            }

            self.originalImageData = data
            self.originalImage = UIImage(data: data)
            self.isVideo = false
            self.mediaState = .loaded
            
            // Extract metadata immediately after loading
            let metadata = MetadataExtractor.extractMetadata(from: data)
            self.extractedMetadata = metadata

        } catch {
            showErrorMessage("Failed to load image: \(error.localizedDescription)")
        }
    }

    private func loadVideo(from provider: NSItemProvider) async {
        do {
            let url = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<URL, Error>) in
                provider.loadItem(forTypeIdentifier: UTType.movie.identifier, options: nil) { item, error in
                    if let error = error {
                        continuation.resume(throwing: error)
                        return
                    }

                    if let url = item as? URL {
                        continuation.resume(returning: url)
                    } else {
                        continuation.resume(throwing: ProcessingError.failedToLoadVideo)
                    }
                }
            }

            self.originalVideoURL = url
            self.isVideo = true

            // Generate thumbnail
            let asset = AVURLAsset(url: url)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 400, height: 400)

            if let cgImage = try? generator.copyCGImage(at: .zero, actualTime: nil) {
                self.videoThumbnail = UIImage(cgImage: cgImage)
            }
            
            let metadata = await MetadataExtractor.extractMetadata(from: url)
            self.extractedMetadata = metadata

            self.mediaState = .loaded
        } catch {
            showErrorMessage("Failed to load video: \(error.localizedDescription)")
        }
    }

    // MARK: - Process Media

    func processMedia() async {
        guard mediaState == .loaded else { return }

        isProcessing = true
        mediaState = .processing
        processingProgress = 0

        do {
            if isVideo {
                try await processVideoMedia()
            } else {
                try await processImageMedia()
            }
            mediaState = .processed
            Haptics.success()
        } catch {
            showErrorMessage(error.localizedDescription)
            Haptics.error()
        }

        isProcessing = false
    }

    private func processImageMedia() async throws {
        guard let data = originalImageData else {
            throw ProcessingError.failedToLoadImage
        }

        processingProgress = 0.2

        // Strip metadata with options
        var resultData = try await mediaProcessor.stripMetadata(from: data, options: strippingOptions)
        processingProgress = 0.5
        
        // Face blur if enabled
        if faceBlurEnabled {
            resultData = try await mediaProcessor.detectAndBlurFaces(in: resultData, blurRadius: Float(faceBlurIntensity))
        }
        processingProgress = 0.8

        self.processedImageData = resultData
        self.processedImage = UIImage(data: resultData)
        
        let metadata = MetadataExtractor.extractMetadata(from: resultData)
        await MainActor.run {
            self.extractedMetadata = metadata
        }
        
        processingProgress = 1.0
    }

    private func processVideoMedia() async throws {
        guard let url = originalVideoURL else {
            throw ProcessingError.failedToLoadVideo
        }

        let outputURL = try await videoProcessor.processVideo(
            at: url
        ) { [weak self] progress in
            Task { @MainActor in
                self?.processingProgress = progress
            }
        }

        self.processedVideoURL = outputURL
        
        let metadata = await MetadataExtractor.extractMetadata(from: outputURL)
        await MainActor.run {
            self.extractedMetadata = metadata
        }
    }

    // MARK: - Save to Photos and App

    func saveProcessedMedia(destination: String) async {
        let saveToPhone = destination == "both" || destination == "phoneOnly"
        let saveToApp = destination == "both" || destination == "appOnly"
        
        let videoMode = self.isVideo
        let videoURL = self.processedVideoURL
        let imageData = self.processedImageData
        let thumbnail = self.videoThumbnail
        
        do {
            if saveToPhone {
                let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
                guard status == .authorized || status == .limited else {
                    showErrorMessage("Photo library access is required to save media.")
                    return
                }

                if videoMode, let url = videoURL {
                    try await saveVideoToPhotoLibrary(url)
                } else if let data = imageData {
                    try await saveImageToPhotoLibrary(data)
                }
            }
            
            if saveToApp {
                let id = UUID()
                var thumbnailData: Data? = nil
                let fileName = isVideo ? "\(fileNamePrefix)Video_\(id.uuidString.prefix(6))" : "\(fileNamePrefix)Image_\(id.uuidString.prefix(6))"
                let ext = isVideo ? "mp4" : "jpeg"
                
                if videoMode, let url = videoURL {
                    _ = try MediaStorageManager.shared.saveFile(from: url, id: id, fileExtension: ext)
                    if let thumb = thumbnail {
                        thumbnailData = thumb.resizedForThumbnail()
                    }
                } else if let data = imageData {
                    _ = try MediaStorageManager.shared.saveData(data, id: id, fileExtension: ext)
                    if let image = UIImage(data: data) {
                        thumbnailData = image.resizedForThumbnail()
                    }
                }
                
                let mediaItem = MediaItem(id: id, originalFileName: fileName, fileExtension: ext, isVideo: isVideo, thumbnailData: thumbnailData)
                
                // Save to shared SwiftData container
                if let groupDir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.privacygateway.app") {
                    let storeURL = groupDir.appendingPathComponent("PrivacyGateway.store")
                    do {
                        let config = ModelConfiguration(url: storeURL)
                        let container = try ModelContainer(for: MediaItem.self, configurations: config)
                        let context = ModelContext(container)
                        context.insert(mediaItem)
                        try context.save()
                    } catch {
                        print("Failed to save to shared SwiftData: \(error)")
                    }
                }
            }

            // Complete the extension after saving
            Haptics.success()
            extensionContext?.completeRequest(returningItems: nil)
        } catch {
            showErrorMessage("Failed to save: \(error.localizedDescription)")
            Haptics.error()
        }
    }

    // MARK: - Share Cleaned

    func shareCleaned() {
        var items: [NSExtensionItem] = []
        let resultItem = NSExtensionItem()

        if isVideo, let url = processedVideoURL {
            let itemProvider = NSItemProvider(contentsOf: url)
            resultItem.attachments = [itemProvider].compactMap { $0 }
        } else if let data = processedImageData {
            let itemProvider = NSItemProvider(item: data as NSData, typeIdentifier: UTType.jpeg.identifier)
            resultItem.attachments = [itemProvider]
        }

        items.append(resultItem)
        extensionContext?.completeRequest(returningItems: items)
    }

    // MARK: - Cancel

    func cancel() {
        cleanupTempFiles()
        extensionContext?.cancelRequest(withError: NSError(
            domain: "com.privacygateway",
            code: 0,
            userInfo: [NSLocalizedDescriptionKey: "User cancelled"]
        ))
    }

    // MARK: - Helpers

    private func showErrorMessage(_ message: String) {
        errorMessage = message
        showError = true
        mediaState = .error
    }

    nonisolated private func cleanupTempFiles() {
        let fileManager = FileManager.default
        if let url = originalVideoURL {
            try? fileManager.removeItem(at: url)
        }
        if let url = processedVideoURL {
            try? fileManager.removeItem(at: url)
        }
    }

    deinit {
        cleanupTempFiles()
    }
}

/// Nonisolated helpers to avoid Swift 6 @Sendable closure issues
/// when calling PHPhotoLibrary.performChanges from @MainActor context.

private func saveImageToPhotoLibrary(_ data: Data) async throws {
    let tempURL = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)
        .appendingPathExtension("jpg")
    try data.write(to: tempURL)
    defer { try? FileManager.default.removeItem(at: tempURL) }

    try await PHPhotoLibrary.shared().performChanges {
        PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: tempURL)
    }
}

private func saveVideoToPhotoLibrary(_ url: URL) async throws {
    try await PHPhotoLibrary.shared().performChanges {
        PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
    }
}
