import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins
import Vision
import ImageIO
import UniformTypeIdentifiers

/// Options controlling which metadata categories to strip.
struct MetadataStrippingOptions {
    var stripGPS: Bool = true
    var stripEXIF: Bool = true
    var stripTIFF: Bool = true
    var stripIPTC: Bool = true
    var stripAppleMaker: Bool = true
    
    /// Default: strip everything
    static let all = MetadataStrippingOptions()
}

/// Handles image metadata stripping and face detection/blurring.
/// All heavy processing runs off the main thread via async/await.
actor MediaProcessor {

    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    // MARK: - Metadata Stripping

    /// Re-encodes image data, stripping selected metadata dictionaries.
    func stripMetadata(from imageData: Data, options: MetadataStrippingOptions = .all) throws -> Data {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil) else {
            throw ProcessingError.failedToLoadImage
        }

        let mutableData = NSMutableData()
        let sourceType = CGImageSourceGetType(source) ?? UTType.jpeg.identifier as CFString

        guard let destination = CGImageDestinationCreateWithData(mutableData, sourceType, 1, nil) else {
            throw ProcessingError.failedToCreateImageDestination
        }

        // Build clean properties based on selected options
        var cleanProperties: [CFString: Any] = [:]
        if options.stripEXIF { cleanProperties[kCGImagePropertyExifDictionary] = kCFNull as Any }
        if options.stripGPS { cleanProperties[kCGImagePropertyGPSDictionary] = kCFNull as Any }
        if options.stripTIFF { cleanProperties[kCGImagePropertyTIFFDictionary] = kCFNull as Any }
        if options.stripIPTC { cleanProperties[kCGImagePropertyIPTCDictionary] = kCFNull as Any }
        if options.stripAppleMaker { cleanProperties[kCGImagePropertyMakerAppleDictionary] = kCFNull as Any }

        CGImageDestinationAddImageFromSource(destination, source, 0, cleanProperties as CFDictionary)

        guard CGImageDestinationFinalize(destination) else {
            throw ProcessingError.failedToCreateImageDestination
        }

        return mutableData as Data
    }

    /// Strip metadata from a UIImage by re-encoding as JPEG.
    func stripMetadata(from image: UIImage, quality: CGFloat = 0.95, options: MetadataStrippingOptions = .all) throws -> Data {
        guard let data = image.jpegData(compressionQuality: quality) else {
            throw ProcessingError.failedToLoadImage
        }
        return try stripMetadata(from: data, options: options)
    }

    // MARK: - Face Detection + Blurring

    /// Detects faces and applies Gaussian blur to each face region.
    /// - Parameters:
    ///   - imageData: Original image data
    ///   - blurRadius: Gaussian blur radius (15–30 recommended)
    /// - Returns: Processed image data with faces blurred and metadata stripped
    func detectAndBlurFaces(in imageData: Data, blurRadius: Float = 20) throws -> Data {
        guard let ciImage = CIImage(data: imageData) else {
            throw ProcessingError.failedToLoadImage
        }

        let blurredImage = try blurFaces(in: ciImage, blurRadius: blurRadius)

        guard let cgImage = ciContext.createCGImage(blurredImage, from: blurredImage.extent) else {
            throw ProcessingError.failedToCreateCGImage
        }

        let mutableData = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            mutableData,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else {
            throw ProcessingError.failedToCreateImageDestination
        }

        // Write without metadata
        CGImageDestinationAddImage(destination, cgImage, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw ProcessingError.failedToCreateImageDestination
        }

        return mutableData as Data
    }

    /// Detects faces and blurs them on a UIImage.
    func detectAndBlurFaces(in image: UIImage, blurRadius: Float = 20) throws -> UIImage {
        guard let data = image.jpegData(compressionQuality: 1.0) else {
            throw ProcessingError.failedToLoadImage
        }

        let processedData = try detectAndBlurFaces(in: data, blurRadius: blurRadius)

        guard let result = UIImage(data: processedData) else {
            throw ProcessingError.failedToCreateCGImage
        }

        return result
    }

    // MARK: - Core Face Blurring

    /// Core blurring logic: detect faces, create blurred regions, composite.
    func blurFaces(in ciImage: CIImage, blurRadius: Float) throws -> CIImage {
        let faceRects = try detectFaceRectangles(in: ciImage)

        if faceRects.isEmpty {
            return ciImage
        }

        // Create a fully blurred version of the image
        let blurFilter = CIFilter.gaussianBlur()
        blurFilter.inputImage = ciImage
        blurFilter.radius = blurRadius

        guard let blurredFull = blurFilter.outputImage else {
            return ciImage
        }

        // Build a mask covering only face regions
        var combinedMask: CIImage?
        let white = CIImage(color: CIColor.white)
        let imageSize = ciImage.extent

        for rect in faceRects {
            // Vision VNFaceObservation uses normalized coordinates (0-1, bottom-left origin)
            let faceRect = CGRect(
                x: rect.minX * imageSize.width,
                y: rect.minY * imageSize.height,
                width: rect.width * imageSize.width,
                height: rect.height * imageSize.height
            ).insetBy(dx: -20, dy: -20) // Expand slightly for better coverage

            let regionMask = white.cropped(to: faceRect)

            if let existing = combinedMask {
                // Composite masks together
                let compositor = CIFilter.sourceOverCompositing()
                compositor.inputImage = regionMask
                compositor.backgroundImage = existing
                combinedMask = compositor.outputImage
            } else {
                combinedMask = regionMask
            }
        }

        guard let mask = combinedMask else {
            return ciImage
        }

        // Soften mask edges for natural blending
        let softMask = mask.applyingGaussianBlur(sigma: 8)

        // Blend: use blurred image where mask is white, original elsewhere
        let blendFilter = CIFilter.blendWithMask()
        blendFilter.inputImage = blurredFull.cropped(to: imageSize)
        blendFilter.backgroundImage = ciImage
        blendFilter.maskImage = softMask

        return blendFilter.outputImage ?? ciImage
    }

    // MARK: - Vision Face Detection

    private func detectFaceRectangles(in ciImage: CIImage) throws -> [CGRect] {
        let handler = VNImageRequestHandler(ciImage: ciImage, options: [:])
        let request = VNDetectFaceRectanglesRequest()
        request.revision = VNDetectFaceRectanglesRequestRevision3

        try handler.perform([request])

        guard let results = request.results else {
            return []
        }

        return results.map { $0.boundingBox }
    }
}
