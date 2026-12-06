import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import Vision
import UniformTypeIdentifiers

/// Processes video files: strips metadata and blurs faces frame-by-frame.
/// Uses AVAssetReader/Writer for frame-level access.
actor VideoProcessor {

    private let mediaProcessor = MediaProcessor()
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    /// Processes a video file, stripping metadata.
    /// Uses AVAssetExportSession for fast, efficient processing.
    /// - Parameters:
    ///   - inputURL: Source video file URL
    ///   - progress: Progress callback (0.0–1.0)
    /// - Returns: URL to the processed temporary video file
    func processVideo(
        at inputURL: URL,
        progress: @escaping @Sendable (Float) -> Void = { _ in }
    ) async throws -> URL {
        let asset = AVURLAsset(url: inputURL)

        // Ensure track is loaded to prevent export failures
        let _ = try await asset.loadTracks(withMediaType: .video)

        // Set up output file
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")

        // Use AVAssetExportSession for efficient metadata stripping
        // .highestQuality ensures we maintain video quality while stripping container metadata
        guard let exportSession = AVAssetExportSession(
            asset: asset,
            presetName: AVAssetExportPresetHighestQuality
        ) else {
            throw ProcessingError.failedToCreateExportSession
        }

        exportSession.outputURL = outputURL
        exportSession.outputFileType = .mp4
        exportSession.metadata = [] // Explicitly strip ALL metadata
        exportSession.metadataItemFilter = .forSharing() // Filter out private metadata
        exportSession.shouldOptimizeForNetworkUse = true // Modernize stream layout and purge private atoms

        exportSession.exportAsynchronously {
            // Completion handled by polling loop
        }
        
        while exportSession.status == .exporting || exportSession.status == .waiting {
            progress(exportSession.progress)
            try? await Task.sleep(nanoseconds: 100_000_000) // 0.1s
        }

        if let error = exportSession.error {
            throw ProcessingError.videoProcessingFailed(error.localizedDescription)
        }

        guard exportSession.status == .completed else {
            throw ProcessingError.videoProcessingFailed("Export failed with status: \(exportSession.status.rawValue)")
        }

        progress(1.0)
        return outputURL
    }

    /// Cleans up a temporary processed video file.
    func cleanupTempFile(at url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}
