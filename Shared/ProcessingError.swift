import Foundation

/// Errors that can occur during media processing.
enum ProcessingError: LocalizedError {
    case unsupportedMediaType
    case failedToLoadImage
    case failedToCreateImageDestination
    case failedToCreateCGImage
    case failedToLoadVideo
    case failedToCreateAssetReader
    case failedToCreateAssetWriter
    case failedToFindVideoTrack
    case failedToCreateExportSession
    case videoProcessingFailed(String)
    case saveFailed(String)
    case permissionDenied

    var errorDescription: String? {
        switch self {
        case .unsupportedMediaType:
            return "This media type is not supported."
        case .failedToLoadImage:
            return "Failed to load the image."
        case .failedToCreateImageDestination:
            return "Failed to create image output."
        case .failedToCreateCGImage:
            return "Failed to process the image."
        case .failedToLoadVideo:
            return "Failed to load the video."
        case .failedToCreateAssetReader:
            return "Failed to read the video file."
        case .failedToCreateAssetWriter:
            return "Failed to write the processed video."
        case .failedToFindVideoTrack:
            return "No video track found in the file."
        case .failedToCreateExportSession:
            return "Failed to create video export session."
        case .videoProcessingFailed(let detail):
            return "Video processing failed: \(detail)"
        case .saveFailed(let detail):
            return "Failed to save: \(detail)"
        case .permissionDenied:
            return "Photo library access is required to save media."
        }
    }
}
