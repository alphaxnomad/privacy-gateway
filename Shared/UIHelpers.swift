import SwiftUI

/// Reusable Glassmorphic background
struct GlassBackground: ViewModifier {
    var cornerRadius: CGFloat = 16
    var material: Material = .ultraThinMaterial
    
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(material)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(.white.opacity(0.15), lineWidth: 1)
                    .blendMode(.overlay)
            )
            .shadow(color: .black.opacity(0.15), radius: 20, x: 0, y: 10)
    }
}

@MainActor
extension View {
    func glassCard(cornerRadius: CGFloat = 16, material: Material = .ultraThinMaterial) -> some View {
        self.modifier(GlassBackground(cornerRadius: cornerRadius, material: material))
    }
}

/// Reusable Glassmorphic Button Style
struct GlassButtonStyle: ButtonStyle {
    var tintColor: Color = Color(red: 0.35, green: 0.45, blue: 1.0)
    var isDestructive: Bool = false
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(
                Group {
                    if isDestructive {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.red.opacity(configuration.isPressed ? 0.6 : 0.8))
                    } else {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        tintColor.opacity(configuration.isPressed ? 0.6 : 0.9),
                                        tintColor.opacity(configuration.isPressed ? 0.4 : 0.7)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(.white.opacity(0.2), lineWidth: 1)
                                    .blendMode(.overlay)
                            )
                    }
                }
            )
            .shadow(color: isDestructive ? .red.opacity(0.3) : tintColor.opacity(0.4), radius: 12, y: 6)
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.easeOut(duration: 0.2), value: configuration.isPressed)
    }
}

/// A glowing animated ring for progress
struct GlowingProgressRing: View {
    var progress: Float
    var tintColor: Color = Color(red: 0.35, green: 0.45, blue: 1.0)
    
    @State private var isAnimating = false
    
    var body: some View {
        ZStack {
            // Background track
            Circle()
                .stroke(tintColor.opacity(0.15), lineWidth: 8)
            
            // Progress shape
            Circle()
                .trim(from: 0, to: CGFloat(min(progress, 1.0)))
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [tintColor.opacity(0.5), tintColor, tintColor.opacity(0.5)]),
                        center: .center,
                        startAngle: .degrees(-90),
                        endAngle: .degrees(270)
                    ),
                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: progress)
                .shadow(color: tintColor.opacity(0.6), radius: 10, x: 0, y: 0)
            
            // Pulse effect when processing
            if progress > 0 && progress < 1.0 {
                Circle()
                    .stroke(tintColor.opacity(0.4), lineWidth: 2)
                    .scaleEffect(isAnimating ? 1.2 : 0.8)
                    .opacity(isAnimating ? 0 : 1)
                    .onAppear {
                        withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: false)) {
                            isAnimating = true
                        }
                    }
            }
        }
    }
}

/// Haptics utility
struct Haptics {
    static func success() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }
    
    static func error() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.error)
    }
    
    static func tap() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
    }
}

extension UIImage {
    /// Resizes the physical dimensions of the image to act as a tiny database thumbnail.
    /// This prevents 12 Megapixel files from blowing up SwiftData external storage RAM overhead.
    func resizedForThumbnail() -> Data? {
        let maxDimension: CGFloat = 300
        let scale = min(maxDimension/size.width, maxDimension/size.height)
        
        // If image is already smaller than 300px, just compress it
        if scale >= 1 {
            return self.jpegData(compressionQuality: 0.5)
        }
        
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0 // Prevent @2x/@3x Retina scaling up the physical pixels
        format.opaque = true
        
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        let resizedImage = renderer.image { _ in
            self.draw(in: CGRect(origin: .zero, size: newSize))
        }
        
        return resizedImage.jpegData(compressionQuality: 0.6)
    }
}
