import SwiftUI
import SwiftData
import Photos

/// Camera tab: capture a photo and auto-clean it in one step.
struct CameraCaptureView: View {
    @Environment(\.modelContext) private var modelContext
    
    // Settings
    @AppStorage("saveDestination") private var saveDestination: String = "both"
    @AppStorage("imageQuality") private var imageQuality: Double = 0.95
    @AppStorage("stripGPS") private var stripGPS = true
    @AppStorage("stripEXIF") private var stripEXIF = true
    @AppStorage("stripTIFF") private var stripTIFF = true
    @AppStorage("stripIPTC") private var stripIPTC = true
    @AppStorage("stripAppleMaker") private var stripAppleMaker = true
    @AppStorage("faceBlurEnabled") private var faceBlurEnabled = false
    @AppStorage("faceBlurIntensity") private var faceBlurIntensity: Double = 20
    @AppStorage("watermarkEnabled") private var watermarkEnabled = false
    @AppStorage("watermarkText") private var watermarkText = "Privacy Gateway"
    @AppStorage("watermarkPosition") private var watermarkPosition = "bottomRight"
    @AppStorage("watermarkOpacity") private var watermarkOpacity: Double = 0.3
    @AppStorage("fileNamePrefix") private var fileNamePrefix = "Cleaned"
    
    // State
    @State private var showCamera = false
    @State private var capturedImage: UIImage?
    @State private var cleanedImage: UIImage?
    @State private var isProcessing = false
    @State private var processingProgress: Float = 0
    @State private var showSavedAlert = false
    @State private var showError = false
    @State private var errorMessage = ""
    
    private let mediaProcessor = MediaProcessor()
    
    private var strippingOptions: MetadataStrippingOptions {
        MetadataStrippingOptions(
            stripGPS: stripGPS, stripEXIF: stripEXIF, stripTIFF: stripTIFF,
            stripIPTC: stripIPTC, stripAppleMaker: stripAppleMaker
        )
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.07, green: 0.07, blue: 0.12)
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        if isProcessing {
                            processingView
                        } else if let cleaned = cleanedImage {
                            resultView(cleaned)
                        } else if let captured = capturedImage {
                            previewView(captured)
                        } else {
                            cameraPrompt
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
            }
            .navigationTitle("Camera")
            .navigationBarTitleDisplayMode(.large)
            .preferredColorScheme(.dark)
            .fullScreenCover(isPresented: $showCamera) {
                CameraPickerView { image in
                    capturedImage = image
                    cleanedImage = nil
                    // Auto-process
                    Task { await processCapture() }
                }
                .ignoresSafeArea()
            }
            .alert("Error", isPresented: $showError) {
                Button("OK") {}
            } message: {
                Text(errorMessage)
            }
            .alert("Saved!", isPresented: $showSavedAlert) {
                Button("Take Another") {
                    capturedImage = nil
                    cleanedImage = nil
                    showCamera = true
                }
                Button("Done", role: .cancel) {
                    capturedImage = nil
                    cleanedImage = nil
                }
            } message: {
                Text("Your cleaned photo has been saved.")
            }
        }
    }
    
    // MARK: - Camera Prompt
    
    private var cameraPrompt: some View {
        VStack(spacing: 24) {
            Spacer().frame(height: 40)
            
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.35, green: 0.75, blue: 0.45).opacity(0.2),
                                Color(red: 0.25, green: 0.55, blue: 0.85).opacity(0.2)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 100, height: 100)
                    .shadow(color: .green.opacity(0.3), radius: 20, y: 5)
                
                Image(systemName: "camera.fill")
                    .font(.system(size: 42, weight: .semibold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 0.35, green: 0.75, blue: 0.45),
                                Color(red: 0.25, green: 0.55, blue: 0.85)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            }
            
            VStack(spacing: 8) {
                Text("Capture & Clean")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                
                Text("Take a photo and automatically strip\nall metadata in one step")
                    .font(.system(size: 16))
                    .foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
            }
            
            Button {
                Haptics.tap()
                showCamera = true
            } label: {
                Label("Open Camera", systemImage: "camera.fill")
            }
            .buttonStyle(GlassButtonStyle(tintColor: Color(red: 0.2, green: 0.65, blue: 0.4)))
            .padding(.top, 8)
            
            Spacer().frame(height: 40)
        }
    }
    
    // MARK: - Processing
    
    private var processingView: some View {
        VStack(spacing: 24) {
            ZStack {
                GlowingProgressRing(progress: processingProgress)
                    .frame(width: 80, height: 80)
                
                Text("\(Int(processingProgress * 100))%")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            
            Text("Cleaning captured photo…")
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))
        }
        .padding(32)
        .frame(maxWidth: .infinity)
        .frame(height: 220)
        .glassCard(cornerRadius: 20)
    }
    
    // MARK: - Preview (before processing)
    
    private func previewView(_ image: UIImage) -> some View {
        VStack(spacing: 16) {
            Text("Captured")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
            
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 400)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(.white.opacity(0.1), lineWidth: 1)
                )
        }
    }
    
    // MARK: - Result (after processing)
    
    private func resultView(_ image: UIImage) -> some View {
        VStack(spacing: 16) {
            HStack {
                Image(systemName: "checkmark.shield.fill")
                    .foregroundStyle(.green)
                Text("Cleaned & Ready")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.green)
            }
            
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 400)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(.green.opacity(0.2), lineWidth: 1)
                )
            
            // Save destination
            HStack {
                Text("Save to")
                    .foregroundStyle(.white.opacity(0.8))
                    .font(.system(size: 15, weight: .medium))
                Spacer()
                Picker("Destination", selection: $saveDestination) {
                    Text("App Library").tag("appOnly")
                    Text("Photo Library").tag("phoneOnly")
                    Text("Both").tag("both")
                }
                .tint(.white)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .glassCard(cornerRadius: 14)
            
            Button {
                Haptics.tap()
                Task { await saveCleanedPhoto() }
            } label: {
                Label("Save Clean Photo", systemImage: "square.and.arrow.down")
            }
            .buttonStyle(GlassButtonStyle(tintColor: Color(red: 0.2, green: 0.7, blue: 0.4)))
            
            HStack(spacing: 12) {
                Button {
                    Haptics.tap()
                    capturedImage = nil
                    cleanedImage = nil
                    showCamera = true
                } label: {
                    Label("Retake", systemImage: "camera.fill")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                }
                .buttonStyle(PlainButtonStyle())
                .glassCard(cornerRadius: 14)
                
                Button {
                    Haptics.tap()
                    capturedImage = nil
                    cleanedImage = nil
                } label: {
                    Label("Done", systemImage: "checkmark")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                }
                .buttonStyle(PlainButtonStyle())
                .glassCard(cornerRadius: 14)
            }
        }
    }
    
    // MARK: - Logic
    
    private func processCapture() async {
        guard let captured = capturedImage,
              let data = captured.jpegData(compressionQuality: CGFloat(imageQuality)) else { return }
        
        isProcessing = true
        processingProgress = 0.1
        
        do {
            processingProgress = 0.3
            var resultData = try await mediaProcessor.stripMetadata(from: data, options: strippingOptions)
            processingProgress = 0.5
            
            if faceBlurEnabled {
                resultData = try await mediaProcessor.detectAndBlurFaces(in: resultData, blurRadius: Float(faceBlurIntensity))
            }
            processingProgress = 0.7
            
            if watermarkEnabled, var image = UIImage(data: resultData) {
                image = WatermarkEngine.apply(
                    to: image,
                    text: watermarkText,
                    position: WatermarkPosition(rawValue: watermarkPosition) ?? .bottomRight,
                    opacity: watermarkOpacity
                )
                resultData = image.jpegData(compressionQuality: CGFloat(imageQuality)) ?? resultData
            }
            processingProgress = 0.9
            
            if let result = UIImage(data: resultData) {
                cleanedImage = result
            }
            processingProgress = 1.0
            Haptics.success()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
            Haptics.error()
        }
        
        isProcessing = false
    }
    
    private func saveCleanedPhoto() async {
        guard let cleaned = cleanedImage,
              let data = cleaned.jpegData(compressionQuality: CGFloat(imageQuality)) else { return }
        
        let saveToPhone = saveDestination == "both" || saveDestination == "phoneOnly"
        let saveToApp = saveDestination == "both" || saveDestination == "appOnly"
        
        do {
            if saveToPhone {
                let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
                guard status == .authorized || status == .limited else {
                    errorMessage = "Photo library access required."
                    showError = true
                    return
                }
                let tempURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent(UUID().uuidString).appendingPathExtension("jpg")
                try data.write(to: tempURL)
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: tempURL)
                }
                try? FileManager.default.removeItem(at: tempURL)
            }
            
            if saveToApp {
                let id = UUID()
                let fileName = "\(fileNamePrefix)Camera_\(id.uuidString.prefix(6))"
                _ = try MediaStorageManager.shared.saveData(data, id: id, fileExtension: "jpeg")
                let thumbnailData = cleaned.jpegData(compressionQuality: 0.2)
                let mediaItem = MediaItem(id: id, originalFileName: fileName, fileExtension: "jpeg", isVideo: false, thumbnailData: thumbnailData)
                await MainActor.run { modelContext.insert(mediaItem) }
            }
            
            showSavedAlert = true
            Haptics.success()
        } catch {
            errorMessage = "Failed to save: \(error.localizedDescription)"
            showError = true
            Haptics.error()
        }
    }
}

// MARK: - Camera Picker (UIImagePickerController wrapper)

struct CameraPickerView: UIViewControllerRepresentable {
    let onCapture: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(onCapture: onCapture, dismiss: dismiss)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onCapture: (UIImage) -> Void
        let dismiss: DismissAction
        
        init(onCapture: @escaping (UIImage) -> Void, dismiss: DismissAction) {
            self.onCapture = onCapture
            self.dismiss = dismiss
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                onCapture(image)
            }
            dismiss()
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            dismiss()
        }
    }
}
