import SwiftUI
import SwiftData
import os

private let perfLog = Logger(subsystem: "com.privacygateway", category: "Performance")

enum LibraryFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case photos = "Photos"
    case videos = "Videos"
    var id: String { rawValue }
}

struct LibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MediaItem.dateAdded, order: .reverse) private var items: [MediaItem]
    
    // UI State
    @State private var selection = Set<MediaItem>()
    @State private var editMode: EditMode = .inactive
    @State private var gridColumns: Int = 3
    @State private var filter: LibraryFilter = .all
    @State private var showDeleteConfirmation = false
    @State private var searchText = ""
    @State private var appearTime: CFAbsoluteTime = 0
    
    private var displayItems: [MediaItem] {
        var result = items
        switch filter {
        case .all: break
        case .photos: result = result.filter { !$0.isVideo }
        case .videos: result = result.filter { $0.isVideo }
        }
        if !searchText.isEmpty {
            result = result.filter { $0.originalFileName.localizedCaseInsensitiveContains(searchText) }
        }
        return result
    }
    
    var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 2), count: gridColumns)
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.07, green: 0.07, blue: 0.12)
                    .ignoresSafeArea()
                
                if items.isEmpty {
                    emptyState
                } else {
                    gridContent
                }
            }
            .navigationTitle(editMode.isEditing ? "\(selection.count) Selected" : "Library")
            .navigationBarTitleDisplayMode(.large)
            .toolbar { toolbarContent }
            .navigationDestination(for: Int.self) { index in
                let sorted = displayItems
                if index < sorted.count {
                    MediaDetailView(items: sorted, currentIndex: index)
                }
            }
            .environment(\.editMode, $editMode)
            .confirmationDialog("Delete \(selection.count) items?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { deleteSelectedItems() }
                Button("Cancel", role: .cancel) {}
            }
            .onAppear {
                appearTime = CFAbsoluteTimeGetCurrent()
                perfLog.notice("📊 LibraryView onAppear — items: \(self.items.count)")
                
                // Batch pre-load thumbnails as soon as the view appears
                let container = modelContext.container
                let batch = items.prefix(50).map { ($0.persistentModelID, $0.id) }
                Task {
                    let loader = ThumbnailLoader(modelContainer: container)
                    await loader.batchFetchThumbnails(for: batch)
                }

                DispatchQueue.main.async {
                    let elapsed = CFAbsoluteTimeGetCurrent() - self.appearTime
                    perfLog.notice("📊 LibraryView first-frame: \(String(format: "%.1f", elapsed * 1000))ms")
                }
            }
            .onDisappear {
                perfLog.notice("📊 LibraryView onDisappear")
            }
        }
    }
    
    // MARK: - Grid
    
    private var gridContent: some View {
        let sorted = displayItems
        return ScrollView {
            // Inline search bar
            if !items.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.white.opacity(0.4))
                        .font(.system(size: 14))
                    TextField("Search by name", text: $searchText)
                        .font(.system(size: 15))
                        .foregroundStyle(.white)
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.white.opacity(0.4))
                                .font(.system(size: 14))
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.horizontal, 8)
                .padding(.top, 4)
                .padding(.bottom, 2)
            }
            
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Array(sorted.enumerated()), id: \.element.id) { index, item in
                    if editMode.isEditing {
                        ThumbnailCell(item: item, isSelected: selection.contains(item))
                            .onTapGesture { toggleSelection(for: item) }
                    } else {
                        NavigationLink(value: index) {
                            ThumbnailCell(item: item, isSelected: false)
                        }
                        .contextMenu {
                            Button(role: .destructive) {
                                deleteItem(item)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Empty State
    
    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 48))
                .foregroundStyle(.white.opacity(0.3))
            Text("No Media Yet")
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.8))
            Text("Cleaned media saved to the app will appear here.")
                .font(.system(size: 15))
                .foregroundStyle(.white.opacity(0.5))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
    }
    
    // MARK: - Toolbar
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if !items.isEmpty {
            ToolbarItem(placement: .topBarLeading) {
                if editMode.isEditing {
                    Button("Cancel") {
                        withAnimation {
                            editMode = .inactive
                            selection.removeAll()
                        }
                    }
                } else {
                    Menu {
                        Picker("Filter", selection: $filter) {
                            ForEach(LibraryFilter.allCases) { f in
                                Text(f.rawValue).tag(f)
                            }
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .foregroundStyle(.white)
                    }
                }
            }
            
            ToolbarItem(placement: .topBarTrailing) {
                if editMode.isEditing {
                    Menu {
                        if !selection.isEmpty {
                            Button(role: .destructive) {
                                showDeleteConfirmation = true
                            } label: {
                                Label("Delete \(selection.count) Items", systemImage: "trash")
                            }
                            
                            ShareLink(items: selection.map(\.localURL)) {
                                Label("Share \(selection.count) Items", systemImage: "square.and.arrow.up")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .foregroundStyle(.white)
                    }
                } else {
                    Button("Select") {
                        withAnimation { editMode = .active }
                    }
                }
            }
        }
    }
    
    // MARK: - Actions
    
    private func toggleSelection(for item: MediaItem) {
        if selection.contains(item) {
            selection.remove(item)
        } else {
            selection.insert(item)
        }
    }
    
    private func deleteItem(_ item: MediaItem) {
        MediaStorageManager.shared.deleteFile(at: item.localURL)
        modelContext.delete(item)
    }
    
    private func deleteSelectedItems() {
        for item in selection {
            MediaStorageManager.shared.deleteFile(at: item.localURL)
            modelContext.delete(item)
        }
        selection.removeAll()
        withAnimation { editMode = .inactive }
    }
}

// MARK: - Thumbnail Cell

private struct ThumbnailCell: View {
    let item: MediaItem
    var isSelected: Bool
    
    @State private var image: UIImage?
    
    var body: some View {
        // Color is the layout anchor — defines the 1:1 square.
        // Image goes in .overlay so scaledToFill doesn't inflate the cell.
        Color(white: 0.15)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: item.isVideo ? "video" : "photo")
                        .foregroundStyle(.white.opacity(0.3))
                }
            }
            .overlay(alignment: .bottomLeading) {
                if item.isVideo {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(.white)
                        .shadow(radius: 2)
                        .padding(6)
                }
            }
            .overlay {
                if isSelected {
                    Color.black.opacity(0.4)
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(.blue)
                }
            }
            .clipShape(Rectangle())
            .task(id: item.persistentModelID) {
                let modelID = item.persistentModelID
                let itemId = item.id
                let container = item.modelContext?.container
                
                // Check cache first
                if let cached = ThumbnailCache.shared.get(itemId) {
                    image = cached
                    return
                }
                
                guard image == nil, let container = container else { return }
                
                // Fetch using the centralized high-performance loader
                let loader = ThumbnailLoader(modelContainer: container)
                if let decoded = await loader.fetchThumbnail(for: modelID, itemId: itemId) {
                    image = decoded
                }
            }
    }
}

#Preview {
    LibraryView()
}
