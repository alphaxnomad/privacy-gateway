import Foundation
import SwiftData
import UIKit

@ModelActor
public actor ThumbnailLoader {
    /// Fetches and decodes a single thumbnail in the background.
    /// This avoids the overhead of creating a new ModelContext per cell.
    public func fetchThumbnail(for modelID: PersistentIdentifier, itemId: UUID) -> UIImage? {
        // If it's already in the shared cache, we're done
        if let cached = ThumbnailCache.shared.get(itemId) {
            return cached
        }
        
        // Fetch the item in the actor's background context
        guard let item = modelContext.model(for: modelID) as? MediaItem,
              let data = item.thumbnailData,
              let rawImage = UIImage(data: data) else {
            return nil
        }
        
        // Return a display-ready version of the image
        let finalImage = rawImage.preparingForDisplay() ?? rawImage
        ThumbnailCache.shared.set(itemId, image: finalImage)
        return finalImage
    }
    
    /// Batches fetching and decoding for efficiency.
    public func batchFetchThumbnails(for items: [(PersistentIdentifier, UUID)]) async {
        for (modelID, itemId) in items {
            _ = fetchThumbnail(for: modelID, itemId: itemId)
        }
    }
}
