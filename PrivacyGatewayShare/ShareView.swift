import SwiftUI
import AVKit

/// Main UI for the Share Extension.
/// Shows original vs processed preview, controls, and action buttons.
struct ShareView: View {
    @ObservedObject var viewModel: ShareViewModel
    @AppStorage("saveDestination") private var saveDestination: String = "both"
    @AppStorage("faceBlurEnabled") private var faceBlurEnabled = false
    @AppStorage("faceBlurIntensity") private var faceBlurIntensity: Double = 20

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.07, green: 0.07, blue: 0.12)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        // Preview section
                        previewSection

                        // Controls
                        controlsSection

                        // Action buttons
                        actionButtons
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
            }
            .navigationTitle("Privacy Gateway")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color(red: 0.07, green: 0.07, blue: 0.12), for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        viewModel.cancel()
                    }
                    .foregroundStyle(.white.opacity(0.7))
                }
            }
            .alert("Error", isPresented: $viewModel.showError) {
                Button("OK") {}
            } message: {
                Text(viewModel.errorMessage)
            }
            .sheet(isPresented: $viewModel.showMetadata) {
                MetadataView(metadataGroups: viewModel.extractedMetadata, fileName: viewModel.isVideo ? "Video Metadata" : "Image Metadata")
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Preview Section

    @ViewBuilder
    private var previewSection: some View {
        VStack(spacing: 12) {
            Text(viewModel.isVideo ? "Video Preview" : "Photo Preview")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.5))
                .frame(maxWidth: .infinity, alignment: .leading)

            if viewModel.isProcessing {
                processingOverlay
            } else if viewModel.mediaState == .loaded || viewModel.mediaState == .processed {
                if viewModel.isVideo {
                    videoPreview
                } else {
                    imagePreview
                }
            } else if viewModel.mediaState == .loading {
                loadingPlaceholder
            } else {
                emptyPlaceholder
            }
        }
    }

    @ViewBuilder
    private var imagePreview: some View {
        HStack(spacing: 12) {
            // Original
            VStack(spacing: 6) {
                Text("Original")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))

                if let image = viewModel.originalImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(.white.opacity(0.1), lineWidth: 1)
                        )
                }
            }

            // Processed
            VStack(spacing: 6) {
                Text("Cleaned")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.green.opacity(0.8))

                if let image = viewModel.processedImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(.green.opacity(0.2), lineWidth: 1)
                        )
                } else if let image = viewModel.originalImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(.white.opacity(0.1), lineWidth: 1)
                        )
                        .opacity(0.5)
                        .overlay {
                            Text("Tap Process")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                }
            }
        }
    }

    @ViewBuilder
    private var videoPreview: some View {
        VStack(spacing: 8) {
            if let thumbnail = viewModel.videoThumbnail {
                HStack(spacing: 12) {
                    VStack(spacing: 6) {
                        Text("Original")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.5))
                        Image(uiImage: thumbnail)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 200)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay {
                                Image(systemName: "play.circle.fill")
                                    .font(.system(size: 36))
                                    .foregroundStyle(.white.opacity(0.8))
                            }
                    }

                    if viewModel.mediaState == .processed {
                        VStack(spacing: 6) {
                            Text("Cleaned")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.green.opacity(0.8))
                            Image(uiImage: thumbnail)
                                .resizable()
                                .scaledToFit()
                                .frame(maxHeight: 200)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(.green.opacity(0.2), lineWidth: 1)
                                )
                                .overlay {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 36))
                                        .foregroundStyle(.green.opacity(0.8))
                                }
                        }
                    }
                }
            }
        }
    }

    private var processingOverlay: some View {
        VStack(spacing: 24) {
            ZStack {
                GlowingProgressRing(progress: viewModel.processingProgress)
                    .frame(width: 70, height: 70)
                
                Text("\(Int(viewModel.processingProgress * 100))%")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }

            Text(viewModel.isVideo ? "Scrubbing video metadata…" : "Cleaning image…")
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))
        }
        .padding(32)
        .frame(maxWidth: .infinity)
        .frame(height: 200)
        .glassCard(cornerRadius: 16, material: .ultraThinMaterial)
        .transition(.opacity)
    }

    private var loadingPlaceholder: some View {
        VStack(spacing: 16) {
            ProgressView()
                .tint(.white.opacity(0.8))
                .scaleEffect(1.2)
            Text("Loading media…")
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity)
        .frame(height: 200)
        .glassCard(cornerRadius: 16)
    }

    private var emptyPlaceholder: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 40))
                .foregroundStyle(.white.opacity(0.4))
            Text("No media loaded")
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
        .frame(height: 200)
        .glassCard(cornerRadius: 16)
    }

    // MARK: - Controls Section

    // MARK: - Controls Section

    private var controlsSection: some View {
        VStack(spacing: 0) {
            // Strip metadata (always on)
            HStack {
                Image(systemName: "location.slash.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.45))
                    .frame(width: 28)

                Text("Strip Metadata")
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundStyle(.white)

                Spacer()

                Text("Always On")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(.green.opacity(0.2))
                    )
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            
            Divider().background(.white.opacity(0.1)).padding(.leading, 64)
            
            // Face Blur row
            HStack {
                Image(systemName: "face.dashed")
                    .font(.system(size: 18))
                    .foregroundStyle(Color(red: 0.45, green: 0.7, blue: 1.0))
                    .frame(width: 28)

                Text("Blur Faces")
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundStyle(.white)

                Spacer()

                if faceBlurEnabled {
                    Text("On · \(Int(faceBlurIntensity))")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color(red: 0.45, green: 0.7, blue: 1.0))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color(red: 0.45, green: 0.7, blue: 1.0).opacity(0.2)))
                } else {
                    Text("Off")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white.opacity(0.4))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(.white.opacity(0.1)))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
        }
        .glassCard(cornerRadius: 16)
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        VStack(spacing: 12) {
            // Process button (if not yet processed)
            if viewModel.mediaState == .loaded {
                // View Metadata Button
                Button {
                    Haptics.tap()
                    viewModel.showMetadata = true
                } label: {
                    Label("View Metadata", systemImage: "info.circle")
                }
                .buttonStyle(GlassButtonStyle(tintColor: Color(red: 0.3, green: 0.3, blue: 0.4)))
                
                // Process Button
                Button {
                    Haptics.tap()
                    Task {
                        await viewModel.processMedia()
                    }
                } label: {
                    Label("Process Media", systemImage: "wand.and.stars")
                }
                .buttonStyle(GlassButtonStyle())
            }

            if viewModel.mediaState == .processed {
                // Save Destination Picker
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
                
                // View Stripped Metadata Button
                Button {
                    Haptics.tap()
                    viewModel.showMetadata = true
                } label: {
                    Label("View Stripped Metadata", systemImage: "info.circle")
                }
                .buttonStyle(GlassButtonStyle(tintColor: Color(red: 0.3, green: 0.3, blue: 0.4)))
                
                // Save based on destination
                Button {
                    Haptics.tap()
                    Task {
                        await viewModel.saveProcessedMedia(destination: saveDestination)
                    }
                } label: {
                    Label("Save Clean Copy", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(GlassButtonStyle(tintColor: Color(red: 0.2, green: 0.7, blue: 0.4)))

                // Share cleaned
                Button {
                    Haptics.tap()
                    viewModel.shareCleaned()
                } label: {
                    Label("Share Cleaned", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(GlassButtonStyle(tintColor: Color(red: 0.4, green: 0.8, blue: 1.0)))
            }
        }
    }
}
