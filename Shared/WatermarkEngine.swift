import UIKit

/// Position for watermark overlay.
enum WatermarkPosition: String, CaseIterable {
    case bottomRight = "bottomRight"
    case bottomLeft = "bottomLeft"
    case topRight = "topRight"
    case topLeft = "topLeft"
    case center = "center"
    
    var displayName: String {
        switch self {
        case .bottomRight: return "Bottom Right"
        case .bottomLeft: return "Bottom Left"
        case .topRight: return "Top Right"
        case .topLeft: return "Top Left"
        case .center: return "Center"
        }
    }
}

/// Engine for applying text watermarks to images using Core Graphics.
enum WatermarkEngine {
    
    /// Apply a text watermark to an image.
    static func apply(
        to image: UIImage,
        text: String,
        position: WatermarkPosition = .bottomRight,
        opacity: Double = 0.3,
        fontSize: CGFloat = 0 // 0 = auto-size based on image
    ) -> UIImage {
        let size = image.size
        let actualFontSize = fontSize > 0 ? fontSize : max(size.width, size.height) * 0.03
        
        let renderer = UIGraphicsImageRenderer(size: size)
        
        return renderer.image { context in
            // Draw original image
            image.draw(at: .zero)
            
            // Configure watermark text
            let font = UIFont.systemFont(ofSize: actualFontSize, weight: .semibold)
            let color = UIColor.white.withAlphaComponent(CGFloat(opacity))
            
            let shadow = NSShadow()
            shadow.shadowColor = UIColor.black.withAlphaComponent(0.5)
            shadow.shadowOffset = CGSize(width: 1, height: 1)
            shadow.shadowBlurRadius = 3
            
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: color,
                .shadow: shadow
            ]
            
            let textSize = (text as NSString).size(withAttributes: attributes)
            let padding = actualFontSize * 0.8
            
            // Calculate position
            let point: CGPoint
            switch position {
            case .bottomRight:
                point = CGPoint(
                    x: size.width - textSize.width - padding,
                    y: size.height - textSize.height - padding
                )
            case .bottomLeft:
                point = CGPoint(
                    x: padding,
                    y: size.height - textSize.height - padding
                )
            case .topRight:
                point = CGPoint(
                    x: size.width - textSize.width - padding,
                    y: padding
                )
            case .topLeft:
                point = CGPoint(x: padding, y: padding)
            case .center:
                point = CGPoint(
                    x: (size.width - textSize.width) / 2,
                    y: (size.height - textSize.height) / 2
                )
            }
            
            // Draw text
            (text as NSString).draw(at: point, withAttributes: attributes)
        }
    }
}
