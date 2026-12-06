import Foundation

/// Manages physical file storage in the app's Documents directory.
final class MediaStorageManager: Sendable {
    static let shared = MediaStorageManager()
    
    private var storageDirectory: URL? {
        // Use App Group container so both Main App and Share Extension can read/write data
        guard let groupContainer = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.privacygateway.app") else {
            return nil
        }
        let folderURL = groupContainer.appendingPathComponent("ProcessedMedia", isDirectory: true)
        
        // Create directory if it doesn't exist
        if !FileManager.default.fileExists(atPath: folderURL.path) {
            do {
                try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true, attributes: nil)
            } catch {
                print("Error creating storage directory: \(error)")
                return nil
            }
        }
        
        return folderURL
    }
    
    /// Saves data to a unique file in the app's document directory.
    func saveData(_ data: Data, id: UUID, fileExtension: String) throws -> URL {
        guard let directory = storageDirectory else {
            throw NSError(domain: "MediaStorageManager", code: 1, userInfo: [NSLocalizedDescriptionKey: "Storage directory unavailable."])
        }
        
        let fileURL = directory.appendingPathComponent("\(id.uuidString).\(fileExtension)")
        try data.write(to: fileURL, options: .atomic)
        return fileURL
    }
    
    /// Copies a file from a temporary location to the app's document directory.
    func saveFile(from sourceURL: URL, id: UUID, fileExtension: String) throws -> URL {
        guard let directory = storageDirectory else {
            throw NSError(domain: "MediaStorageManager", code: 1, userInfo: [NSLocalizedDescriptionKey: "Storage directory unavailable."])
        }
        
        let destinationURL = directory.appendingPathComponent("\(id.uuidString).\(fileExtension)")
        
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }
        
        try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
        return destinationURL
    }
    
    /// Deletes a file from the app's document directory.
    func deleteFile(at url: URL) {
        if FileManager.default.fileExists(atPath: url.path) {
            do {
                try FileManager.default.removeItem(at: url)
            } catch {
                print("Failed to delete file at \(url): \(error)")
            }
        }
    }
}
