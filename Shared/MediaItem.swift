import Foundation
import SwiftData

@Model
final class MediaItem {
    @Attribute(.unique)
    var id: UUID
    var dateAdded: Date
    var originalFileName: String
    var fileExtension: String
    var isVideo: Bool
    
    // Tiny thumbnail data — stored externally so @Query doesn't load blobs
    @Attribute(.externalStorage)
    var thumbnailData: Data?
    
    init(id: UUID = UUID(), 
         dateAdded: Date = Date(), 
         originalFileName: String, 
         fileExtension: String, 
         isVideo: Bool, 
         thumbnailData: Data? = nil) {
        self.id = id
        self.dateAdded = dateAdded
        self.originalFileName = originalFileName
        self.fileExtension = fileExtension
        self.isVideo = isVideo
        self.thumbnailData = thumbnailData
    }
    
    // Computed property for the local app storage path
    @Transient
    var localURL: URL {
        guard let groupDir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.privacygateway.app") else {
            // Fallback for previews, but should never happen in production with entitlements
            return URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("\(id.uuidString).\(fileExtension)")
        }
        let folderURL = groupDir.appendingPathComponent("ProcessedMedia", isDirectory: true)
        return folderURL.appendingPathComponent("\(id.uuidString).\(fileExtension)")
    }
}
