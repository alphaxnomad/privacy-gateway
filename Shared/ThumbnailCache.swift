import UIKit

/// In-memory thumbnail cache with eviction on memory pressure to prevent OOM.
/// This is shared across the app to ensure thumbnails loaded in the background
/// are immediately available to the UI.
public final class ThumbnailCache: @unchecked Sendable {
    public static let shared = ThumbnailCache()
    private let cache = NSCache<NSString, UIImage>()
    
    private init() {
        cache.countLimit = 250 // Slightly larger limit for smoother scrolling
    }
    
    public func get(_ id: UUID) -> UIImage? {
        return cache.object(forKey: id.uuidString as NSString)
    }
    
    public func set(_ id: UUID, image: UIImage) {
        cache.setObject(image, forKey: id.uuidString as NSString)
    }
}
