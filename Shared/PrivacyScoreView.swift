import SwiftUI
import CoreImage

/// Calculates and displays a privacy risk score based on metadata content.

// MARK: - Score Engine

struct PrivacyRiskCategory: Identifiable {
    let id = UUID()
    let name: String
    let icon: String
    let weight: Int       // max points this category contributes
    let score: Int        // actual points (risk)
    let details: [String] // specific fields found
    
    var color: Color {
        if score == 0 { return .green }
        if score < weight / 2 { return .yellow }
        return .red
    }
}

enum PrivacyScoreEngine {
    
    /// Analyze image data and return a risk score (0–100) and category breakdown.
    static func analyze(imageData: Data) -> (score: Int, categories: [PrivacyRiskCategory]) {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        else { return (0, []) }
        
        var categories: [PrivacyRiskCategory] = []
        
        // 1. GPS / Location (30 points — highest risk)
        var gpsDetails: [String] = []
        if let gps = properties[kCGImagePropertyGPSDictionary] as? [CFString: Any] {
            if let lat = gps[kCGImagePropertyGPSLatitude] as? Double,
               let lon = gps[kCGImagePropertyGPSLongitude] as? Double {
                gpsDetails.append("Coordinates: \(String(format: "%.4f", lat)), \(String(format: "%.4f", lon))")
            }
            if gps[kCGImagePropertyGPSAltitude] != nil {
                gpsDetails.append("Altitude recorded")
            }
            if gps[kCGImagePropertyGPSTimeStamp] != nil {
                gpsDetails.append("GPS timestamp")
            }
        }
        let gpsScore = gpsDetails.isEmpty ? 0 : 30
        categories.append(PrivacyRiskCategory(name: "Location", icon: "location.fill", weight: 30, score: gpsScore, details: gpsDetails))
        
        // 2. Device Identity (25 points)
        var deviceDetails: [String] = []
        if let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
            if let make = tiff[kCGImagePropertyTIFFMake] as? String {
                deviceDetails.append("Make: \(make)")
            }
            if let model = tiff[kCGImagePropertyTIFFModel] as? String {
                deviceDetails.append("Model: \(model)")
            }
            if let software = tiff[kCGImagePropertyTIFFSoftware] as? String {
                deviceDetails.append("Software: \(software)")
            }
        }
        if let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] {
            if let lens = exif[kCGImagePropertyExifLensModel] as? String {
                deviceDetails.append("Lens: \(lens)")
            }
            if exif[kCGImagePropertyExifLensMake] != nil {
                deviceDetails.append("Lens manufacturer")
            }
        }
        let deviceScore = min(25, deviceDetails.count * 8)
        categories.append(PrivacyRiskCategory(name: "Device", icon: "iphone", weight: 25, score: deviceScore, details: deviceDetails))
        
        // 3. Timestamps (20 points)
        var timeDetails: [String] = []
        if let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] {
            if let dt = exif[kCGImagePropertyExifDateTimeOriginal] as? String {
                timeDetails.append("Taken: \(dt)")
            }
            if let dtd = exif[kCGImagePropertyExifDateTimeDigitized] as? String, dtd != (exif[kCGImagePropertyExifDateTimeOriginal] as? String) {
                timeDetails.append("Digitized: \(dtd)")
            }
        }
        if let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
            if tiff[kCGImagePropertyTIFFDateTime] != nil {
                timeDetails.append("TIFF timestamp")
            }
        }
        let timeScore = timeDetails.isEmpty ? 0 : 20
        categories.append(PrivacyRiskCategory(name: "Timestamps", icon: "clock.fill", weight: 20, score: timeScore, details: timeDetails))
        
        // 4. Camera Settings (15 points — moderate risk)
        var cameraDetails: [String] = []
        if let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] {
            if exif[kCGImagePropertyExifFocalLength] != nil { cameraDetails.append("Focal length") }
            if exif[kCGImagePropertyExifFNumber] != nil { cameraDetails.append("Aperture") }
            if exif[kCGImagePropertyExifExposureTime] != nil { cameraDetails.append("Exposure") }
            if exif[kCGImagePropertyExifISOSpeedRatings] != nil { cameraDetails.append("ISO") }
        }
        let cameraScore = min(15, cameraDetails.count * 5)
        categories.append(PrivacyRiskCategory(name: "Camera", icon: "camera.aperture", weight: 15, score: cameraScore, details: cameraDetails))
        
        // 5. Apple / Maker Notes (10 points)
        var appleDetails: [String] = []
        if properties["{MakerApple}" as CFString] != nil {
            appleDetails.append("Apple MakerNote present")
        }
        // Check for IPTC
        if let iptc = properties[kCGImagePropertyIPTCDictionary] as? [CFString: Any] {
            if iptc[kCGImagePropertyIPTCKeywords] != nil { appleDetails.append("IPTC keywords") }
            if iptc[kCGImagePropertyIPTCCopyrightNotice] != nil { appleDetails.append("Copyright notice") }
            if !iptc.isEmpty && appleDetails.filter({ $0.hasPrefix("IPTC") }).isEmpty {
                appleDetails.append("IPTC data (\(iptc.count) fields)")
            }
        }
        let appleScore = min(10, appleDetails.count * 5)
        categories.append(PrivacyRiskCategory(name: "Other", icon: "ellipsis.circle.fill", weight: 10, score: appleScore, details: appleDetails))
        
        let totalScore = categories.reduce(0) { $0 + $1.score }
        return (totalScore, categories)
    }
}

// MARK: - Privacy Score View

struct PrivacyScoreView: View {
    let imageData: Data
    
    @State private var score: Int = 0
    @State private var categories: [PrivacyRiskCategory] = []
    @State private var animatedScore: Int = 0
    @State private var appeared = false
    
    private var riskLevel: String {
        switch score {
        case 0: return "Clean"
        case 1...25: return "Low Risk"
        case 26...50: return "Moderate"
        case 51...75: return "High Risk"
        default: return "Critical"
        }
    }
    
    private var riskColor: Color {
        switch score {
        case 0: return .green
        case 1...25: return Color(red: 0.4, green: 0.8, blue: 0.4)
        case 26...50: return .yellow
        case 51...75: return .orange
        default: return .red
        }
    }
    
    var body: some View {
        VStack(spacing: 16) {
            // Gauge
            ZStack {
                // Background ring
                Circle()
                    .stroke(Color.white.opacity(0.08), lineWidth: 10)
                    .frame(width: 120, height: 120)
                
                // Score ring
                Circle()
                    .trim(from: 0, to: appeared ? CGFloat(score) / 100.0 : 0)
                    .stroke(
                        AngularGradient(
                            gradient: Gradient(colors: [.green, .yellow, .orange, .red]),
                            center: .center,
                            startAngle: .degrees(0),
                            endAngle: .degrees(360)
                        ),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .frame(width: 120, height: 120)
                    .rotationEffect(.degrees(-90))
                
                VStack(spacing: 2) {
                    Text("\(animatedScore)")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(riskColor)
                        .contentTransition(.numericText(countsDown: false))
                    
                    Text(riskLevel)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
            
            // Category breakdown
            VStack(spacing: 8) {
                ForEach(categories) { cat in
                    HStack(spacing: 10) {
                        Image(systemName: cat.icon)
                            .font(.system(size: 14))
                            .foregroundStyle(cat.color)
                            .frame(width: 22)
                        
                        Text(cat.name)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white.opacity(0.8))
                        
                        Spacer()
                        
                        // Mini bar
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(Color.white.opacity(0.08))
                                    .frame(height: 6)
                                
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(cat.color)
                                    .frame(
                                        width: appeared ? geo.size.width * CGFloat(cat.score) / CGFloat(max(cat.weight, 1)) : 0,
                                        height: 6
                                    )
                            }
                        }
                        .frame(width: 60, height: 6)
                        
                        Text("\(cat.score)")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(cat.color)
                            .frame(width: 24, alignment: .trailing)
                    }
                    .padding(.horizontal, 4)
                    
                    // Detail tags
                    if !cat.details.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(cat.details, id: \.self) { detail in
                                    Text(detail)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(cat.color.opacity(0.8))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(cat.color.opacity(0.12))
                                        .clipShape(Capsule())
                                }
                            }
                            .padding(.leading, 36)
                        }
                    }
                }
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 16)
        .onAppear {
            let result = PrivacyScoreEngine.analyze(imageData: imageData)
            score = result.score
            categories = result.categories
            
            withAnimation(.easeOut(duration: 0.8).delay(0.2)) {
                appeared = true
            }
            // Animate number counting up
            animateScore(to: score)
        }
    }
    
    private func animateScore(to target: Int) {
        guard target > 0 else { return }
        let steps = min(target, 30)
        let interval = 0.8 / Double(steps)
        for i in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + interval * Double(i) + 0.2) {
                withAnimation(.easeOut(duration: 0.1)) {
                    animatedScore = Int(Double(target) * Double(i) / Double(steps))
                }
            }
        }
    }
}

// MARK: - Compact Score Badge (for grid / inline use)

struct PrivacyScoreBadge: View {
    let score: Int
    
    private var color: Color {
        switch score {
        case 0: return .green
        case 1...25: return Color(red: 0.4, green: 0.8, blue: 0.4)
        case 26...50: return .yellow
        case 51...75: return .orange
        default: return .red
        }
    }
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "shield.fill")
                .font(.system(size: 10))
            Text("\(score)")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.15))
        .clipShape(Capsule())
    }
}

// MARK: - Before / After Comparison

struct PrivacyScoreComparisonView: View {
    let beforeData: Data
    let afterData: Data
    
    @State private var beforeScore: Int = 0
    @State private var afterScore: Int = 0
    @State private var beforeCategories: [PrivacyRiskCategory] = []
    @State private var afterCategories: [PrivacyRiskCategory] = []
    @State private var appeared = false
    @State private var animatedBefore: Int = 0
    @State private var animatedAfter: Int = 0
    
    private var reduction: Int {
        guard beforeScore > 0 else { return 0 }
        return Int(Double(beforeScore - afterScore) / Double(beforeScore) * 100)
    }
    
    private func colorFor(_ score: Int) -> Color {
        switch score {
        case 0: return .green
        case 1...25: return Color(red: 0.4, green: 0.8, blue: 0.4)
        case 26...50: return .yellow
        case 51...75: return .orange
        default: return .red
        }
    }
    
    private func labelFor(_ score: Int) -> String {
        switch score {
        case 0: return "Clean"
        case 1...25: return "Low"
        case 26...50: return "Moderate"
        case 51...75: return "High"
        default: return "Critical"
        }
    }
    
    var body: some View {
        VStack(spacing: 16) {
            // Title
            HStack(spacing: 6) {
                Image(systemName: "shield.lefthalf.filled")
                    .foregroundStyle(.white.opacity(0.7))
                Text("Privacy Score")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.9))
            }
            
            // Side-by-side gauges
            HStack(spacing: 0) {
                // Before
                compactGauge(
                    label: "Before",
                    score: animatedBefore,
                    maxScore: beforeScore,
                    color: colorFor(beforeScore),
                    riskLabel: labelFor(beforeScore)
                )
                
                // Arrow
                VStack(spacing: 4) {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.green)
                    
                    if appeared && reduction > 0 {
                        Text("-\(reduction)%")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(.green)
                    }
                }
                .frame(width: 60)
                
                // After
                compactGauge(
                    label: "After",
                    score: animatedAfter,
                    maxScore: afterScore,
                    color: colorFor(afterScore),
                    riskLabel: labelFor(afterScore)
                )
            }
            
            // Per-category comparison
            VStack(spacing: 6) {
                ForEach(Array(zip(beforeCategories, afterCategories)), id: \.0.name) { before, after in
                    HStack(spacing: 8) {
                        Image(systemName: before.icon)
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.5))
                            .frame(width: 18)
                        
                        Text(before.name)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.7))
                        
                        Spacer()
                        
                        // Before score
                        Text("\(before.score)")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(before.color)
                            .frame(width: 24, alignment: .trailing)
                        
                        Image(systemName: "arrow.right")
                            .font(.system(size: 9))
                            .foregroundStyle(.white.opacity(0.3))
                        
                        // After score
                        Text("\(after.score)")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(after.color)
                            .frame(width: 24, alignment: .trailing)
                        
                        // Change indicator
                        if before.score > after.score {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.green)
                        } else if before.score == 0 && after.score == 0 {
                            Image(systemName: "minus.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.white.opacity(0.2))
                        } else {
                            Image(systemName: "equal.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.yellow.opacity(0.5))
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 16)
        .onAppear {
            let b = PrivacyScoreEngine.analyze(imageData: beforeData)
            let a = PrivacyScoreEngine.analyze(imageData: afterData)
            beforeScore = b.score
            afterScore = a.score
            beforeCategories = b.categories
            afterCategories = a.categories
            
            withAnimation(.easeOut(duration: 0.8).delay(0.2)) {
                appeared = true
            }
            animateCount(from: 0, to: beforeScore) { animatedBefore = $0 }
            animateCount(from: 0, to: afterScore) { animatedAfter = $0 }
        }
    }
    
    private func compactGauge(label: String, score: Int, maxScore: Int, color: Color, riskLabel: String) -> some View {
        VStack(spacing: 6) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
            
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.08), lineWidth: 8)
                    .frame(width: 80, height: 80)
                
                Circle()
                    .trim(from: 0, to: appeared ? CGFloat(maxScore) / 100.0 : 0)
                    .stroke(
                        color,
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .frame(width: 80, height: 80)
                    .rotationEffect(.degrees(-90))
                
                VStack(spacing: 1) {
                    Text("\(score)")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(color)
                        .contentTransition(.numericText(countsDown: false))
                    
                    Text(riskLabel)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
    
    private func animateCount(from start: Int, to end: Int, update: @escaping (Int) -> Void) {
        guard end > start else {
            update(end)
            return
        }
        let steps = min(end - start, 25)
        let interval = 0.8 / Double(steps)
        for i in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + interval * Double(i) + 0.2) {
                withAnimation(.easeOut(duration: 0.1)) {
                    update(start + Int(Double(end - start) * Double(i) / Double(steps)))
                }
            }
        }
    }
}
