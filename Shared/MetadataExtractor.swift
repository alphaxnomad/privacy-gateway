import Foundation
import CoreImage
import UniformTypeIdentifiers
import AVFoundation

/// Represents a single metadata entry.
struct MetadataEntry: Identifiable {
    let id = UUID()
    let key: String
    let value: String
}

/// Represents a group of metadata entries (e.g., EXIF, Location, TIFF).
struct MetadataGroup: Identifiable {
    let id = UUID()
    let title: String
    let entries: [MetadataEntry]
}

enum MetadataExtractor {
    
    // MARK: - Images
    
    /// Extracts metadata from image data.
    static func extractMetadata(from imageData: Data) -> [MetadataGroup] {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
            return []
        }
        
        var groups: [MetadataGroup] = []
        
        // 1. General Image Properties
        var generalEntries: [MetadataEntry] = []
        if let width = properties[kCGImagePropertyPixelWidth] as? Int {
            generalEntries.append(MetadataEntry(key: "Width", value: "\(width) px"))
        }
        if let height = properties[kCGImagePropertyPixelHeight] as? Int {
            generalEntries.append(MetadataEntry(key: "Height", value: "\(height) px"))
        }
        if let colorModel = properties[kCGImagePropertyColorModel] as? String {
            generalEntries.append(MetadataEntry(key: "Color Model", value: colorModel))
        }
        
        // 2. EXIF
        var exifEntries: [MetadataEntry] = []
        if let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] {
            if let lens = exif[kCGImagePropertyExifLensModel] as? String {
                exifEntries.append(MetadataEntry(key: "Lens Model", value: lens))
            }
            if let fNum = exif[kCGImagePropertyExifFNumber] as? Double {
                exifEntries.append(MetadataEntry(key: "Aperture", value: "f/\(fNum)"))
            }
            if let exp = exif[kCGImagePropertyExifExposureTime] as? Double {
                exifEntries.append(MetadataEntry(key: "Exposure Time", value: "1/\(Int(1 / exp))s"))
            }
            if let iso = exif[kCGImagePropertyExifISOSpeedRatings] as? [Int], let firstISO = iso.first {
                exifEntries.append(MetadataEntry(key: "ISO", value: "\(firstISO)"))
            }
            if let focal = exif[kCGImagePropertyExifFocalLength] as? Double {
                exifEntries.append(MetadataEntry(key: "Focal Length", value: "\(focal) mm"))
            }
            if let dateTime = exif[kCGImagePropertyExifDateTimeOriginal] as? String {
                exifEntries.append(MetadataEntry(key: "Date/Time Original", value: dateTime))
            }
        }
        
        // 3. Camera (TIFF)
        var cameraEntries: [MetadataEntry] = []
        if let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
            if let make = tiff[kCGImagePropertyTIFFMake] as? String {
                cameraEntries.append(MetadataEntry(key: "Make", value: make))
            }
            if let model = tiff[kCGImagePropertyTIFFModel] as? String {
                cameraEntries.append(MetadataEntry(key: "Model", value: model))
            }
            if let sw = tiff[kCGImagePropertyTIFFSoftware] as? String {
                cameraEntries.append(MetadataEntry(key: "Software", value: sw))
            }
        }
        
        // 4. Location (GPS)
        var locationEntries: [MetadataEntry] = []
        if let gps = properties[kCGImagePropertyGPSDictionary] as? [CFString: Any] {
            if let lat = gps[kCGImagePropertyGPSLatitude] as? Double, let latRef = gps[kCGImagePropertyGPSLatitudeRef] as? String {
                locationEntries.append(MetadataEntry(key: "Latitude", value: "\(lat) \(latRef)"))
            }
            if let lon = gps[kCGImagePropertyGPSLongitude] as? Double, let lonRef = gps[kCGImagePropertyGPSLongitudeRef] as? String {
                locationEntries.append(MetadataEntry(key: "Longitude", value: "\(lon) \(lonRef)"))
            }
            if let alt = gps[kCGImagePropertyGPSAltitude] as? Double {
                locationEntries.append(MetadataEntry(key: "Altitude", value: "\(alt) m"))
            }
        }
        
        // --- Assemble Primary Groups ---
        if !generalEntries.isEmpty { groups.append(MetadataGroup(title: "General", entries: generalEntries)) }
        if !cameraEntries.isEmpty { groups.append(MetadataGroup(title: "Camera", entries: cameraEntries)) }
        if !exifEntries.isEmpty { groups.append(MetadataGroup(title: "EXIF", entries: exifEntries)) }
        if !locationEntries.isEmpty { groups.append(MetadataGroup(title: "Location", entries: locationEntries)) }
        
        // --- Append "All Raw Data" fallback ---
        var rawGroups: [MetadataGroup] = []
        for (key, value) in properties {
            let dictName = String(describing: key).replacingOccurrences(of: "{", with: "").replacingOccurrences(of: "}", with: "")
            if let dict = value as? [CFString: Any] {
                var entries: [MetadataEntry] = []
                for (subKey, subValue) in dict {
                    entries.append(MetadataEntry(key: String(describing: subKey), value: String(describing: subValue)))
                }
                if !entries.isEmpty {
                    entries.sort(by: { $0.key < $1.key })
                    rawGroups.append(MetadataGroup(title: "Raw \(dictName)", entries: entries))
                }
            } else {
                // If it's a top-level raw key not covered by general, we could add it, but it clutters.
                // Let's add it to a "Raw File Properties"
            }
        }
        
        if !rawGroups.isEmpty {
            rawGroups.sort(by: { $0.title < $1.title })
            groups.append(contentsOf: rawGroups)
        }
        
        return groups
    }
    
    // MARK: - Videos
    
    /// Extracts metadata from a video URL.
    static func extractMetadata(from videoURL: URL) async -> [MetadataGroup] {
        let asset = AVAsset(url: videoURL)
        var groups: [MetadataGroup] = []
        
        do {
            let metadataFormats = try await asset.load(.availableMetadataFormats)
            
            var videoEntries: [MetadataEntry] = []
            
            // Basic AVAsset properties
            if let duration = try? await asset.load(.duration) {
                videoEntries.append(MetadataEntry(key: "Duration", value: String(format: "%.2f seconds", duration.seconds)))
            }
            if let tracks = try? await asset.loadTracks(withMediaType: .video), let firstTrack = tracks.first {
                if let size = try? await firstTrack.load(.naturalSize) {
                    videoEntries.append(MetadataEntry(key: "Resolution", value: "\(Int(size.width)) x \(Int(size.height))"))
                }
                if let frameRate = try? await firstTrack.load(.nominalFrameRate) {
                    videoEntries.append(MetadataEntry(key: "Frame Rate", value: String(format: "%.2f fps", frameRate)))
                }
                if let desc = try? await firstTrack.load(.formatDescriptions).first {
                    videoEntries.append(MetadataEntry(key: "Format", value: String(describing: desc)))
                }
            }
            
            if !videoEntries.isEmpty {
                groups.append(MetadataGroup(title: "Video Info", entries: videoEntries))
            }
            
            // Loop through all embedded metadata formats (raw dump)
            for format in metadataFormats {
                let metadataItems = try await asset.loadMetadata(for: format)
                var formatEntries: [MetadataEntry] = []
                var locationEntries: [MetadataEntry] = []
                
                for item in metadataItems {
                    guard let value = try? await item.load(.value) else { continue }
                    
                    let keyString = item.commonKey?.rawValue ?? item.key?.description ?? item.identifier?.rawValue ?? "Unknown"
                    if keyString.lowercased().contains("location") {
                        locationEntries.append(MetadataEntry(key: keyString, value: String(describing: value)))
                    } else {
                        formatEntries.append(MetadataEntry(key: keyString, value: String(describing: value)))
                    }
                }
                
                if !locationEntries.isEmpty {
                    groups.append(MetadataGroup(title: "Location", entries: locationEntries))
                }
                if !formatEntries.isEmpty {
                    formatEntries.sort(by: { $0.key < $1.key })
                    groups.append(MetadataGroup(title: "Raw \(format.rawValue.uppercased())", entries: formatEntries))
                }
            }
            
        } catch {
            print("Failed to load video metadata: \(error)")
        }
        
        return groups
    }
}
