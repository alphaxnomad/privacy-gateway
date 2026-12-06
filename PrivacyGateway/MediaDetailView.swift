import SwiftUI
import SwiftData
import AVKit

struct MediaDetailView: View {
    let items: [MediaItem]
    @State var currentIndex: Int
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    
    @State private var metadataPayload: MetadataPayload?
    
    private var currentItem: MediaItem {
        items[currentIndex]
    }
    
    var body: some View {
        ZStack {
            Color(red: 0.05, green: 0.05, blue: 0.08)
                .ignoresSafeArea()
            
            TabView(selection: $currentIndex) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    mediaContent(for: item)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: items.count > 1 ? .automatic : .never))
        }
        .navigationTitle(currentItem.originalFileName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .bottomBar) {
                Button {
                    extractAndShowMetadata()
                } label: {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.white)
                }
                
                Spacer()
                
                ShareLink(item: currentItem.localURL) {
                    Image(systemName: "square.and.arrow.up")
                        .foregroundStyle(.blue)
                }
                
                Spacer()
                
                Button(role: .destructive) {
                    let item = currentItem
                    MediaStorageManager.shared.deleteFile(at: item.localURL)
                    modelContext.delete(item)
                    if items.count <= 1 {
                        dismiss()
                    } else if currentIndex >= items.count - 1 {
                        currentIndex = max(0, currentIndex - 1)
                    }
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(.red)
                }
            }
        }
        .toolbarBackground(.ultraThinMaterial, for: .bottomBar)
        .toolbarBackground(.visible, for: .bottomBar)
        .toolbar(.hidden, for: .tabBar)
        .preferredColorScheme(.dark)
        .sheet(item: $metadataPayload) { payload in
            MetadataView(metadataGroups: payload.groups, fileName: payload.fileName)
        }
    }
    
    @ViewBuilder
    private func mediaContent(for item: MediaItem) -> some View {
        if item.isVideo {
            VideoPlayer(player: AVPlayer(url: item.localURL))
        } else {
            AsyncLocalImageView(url: item.localURL)
        }
    }
    
    private func extractAndShowMetadata() {
        Task {
            let metadata: [MetadataGroup]
            let name = currentItem.originalFileName
            if currentItem.isVideo {
                metadata = await MetadataExtractor.extractMetadata(from: currentItem.localURL)
            } else if let data = try? Data(contentsOf: currentItem.localURL) {
                metadata = MetadataExtractor.extractMetadata(from: data)
            } else {
                metadata = []
            }
            await MainActor.run {
                metadataPayload = MetadataPayload(groups: metadata, fileName: name)
            }
        }
    }
}

/// Helper view to asynchronously load massive UIImages so we don't block TabView renders.
private struct AsyncLocalImageView: View {
    let url: URL
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let uiImage = image {
                ZoomableScrollView {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFit()
                }
            } else {
                ProgressView()
                    .controlSize(.large)
                    .tint(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: url) {
            // Background load the heavy original image bits
            let decoded = await Task.detached(priority: .userInitiated) { () -> UIImage? in
                guard let data = try? Data(contentsOf: url),
                      let raw = UIImage(data: data) else { return nil }
                return raw.preparingForDisplay() ?? raw
            }.value
            
            if let decoded {
                image = decoded
            }
        }
    }
}

/// Identifiable wrapper so `.sheet(item:)` always builds with fresh data.
struct MetadataPayload: Identifiable {
    let id = UUID()
    let groups: [MetadataGroup]
    let fileName: String
}
