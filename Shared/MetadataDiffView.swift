import SwiftUI

/// Shows a before/after diff of metadata, highlighting removed and retained fields.
struct MetadataDiffView: View {
    let before: [MetadataGroup]
    let after: [MetadataGroup]
    
    @Environment(\.dismiss) private var dismiss
    
    private var diffItems: [DiffSection] {
        computeDiff()
    }
    
    private var removedCount: Int {
        diffItems.reduce(0) { $0 + $1.entries.filter { $0.status == .removed }.count }
    }
    
    private var retainedCount: Int {
        diffItems.reduce(0) { $0 + $1.entries.filter { $0.status == .retained }.count }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.1, green: 0.1, blue: 0.15)
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        // Summary banner
                        summaryBanner
                        
                        // Diff sections
                        ForEach(diffItems) { section in
                            DiffSectionView(section: section)
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Metadata Changes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.blue)
                }
            }
        }
    }
    
    private var summaryBanner: some View {
        HStack(spacing: 24) {
            VStack(spacing: 4) {
                Text("\(removedCount)")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 1.0, green: 0.4, blue: 0.4))
                Text("Removed")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
            }
            
            Rectangle()
                .fill(.white.opacity(0.15))
                .frame(width: 1, height: 40)
            
            VStack(spacing: 4) {
                Text("\(retainedCount)")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 0.4, green: 0.8, blue: 0.5))
                Text("Retained")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(red: 0.15, green: 0.15, blue: 0.2))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(.white.opacity(0.05), lineWidth: 1)
                )
        )
    }
    
    // MARK: - Diff Computation
    
    private func computeDiff() -> [DiffSection] {
        // Build lookup of "after" entries by group title + key
        var afterLookup = Set<String>()
        for group in after {
            for entry in group.entries {
                afterLookup.insert("\(group.title)::\(entry.key)")
            }
        }
        
        // Build lookup of "before" entries
        var beforeLookup = Set<String>()
        for group in before {
            for entry in group.entries {
                beforeLookup.insert("\(group.title)::\(entry.key)")
            }
        }
        
        var sections: [DiffSection] = []
        
        // Go through all "before" groups
        for group in before {
            // Skip raw groups for a cleaner diff
            if group.title.hasPrefix("Raw ") { continue }
            
            var entries: [DiffEntry] = []
            
            for entry in group.entries {
                let compositeKey = "\(group.title)::\(entry.key)"
                if afterLookup.contains(compositeKey) {
                    entries.append(DiffEntry(key: entry.key, value: entry.value, status: .retained))
                } else {
                    entries.append(DiffEntry(key: entry.key, value: entry.value, status: .removed))
                }
            }
            
            if !entries.isEmpty {
                sections.append(DiffSection(title: group.title, entries: entries))
            }
        }
        
        return sections
    }
}

// MARK: - Models

struct DiffEntry: Identifiable {
    let id = UUID()
    let key: String
    let value: String
    let status: DiffStatus
}

enum DiffStatus {
    case removed
    case retained
}

struct DiffSection: Identifiable {
    let id = UUID()
    let title: String
    let entries: [DiffEntry]
}

// MARK: - Section View

private struct DiffSectionView: View {
    let section: DiffSection
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(section.title.uppercased())
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.5))
                .padding(.horizontal, 8)
                .padding(.top, 4)
            
            VStack(spacing: 0) {
                ForEach(Array(section.entries.enumerated()), id: \.element.id) { index, entry in
                    HStack(alignment: .top) {
                        Image(systemName: entry.status == .removed ? "minus.circle.fill" : "checkmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(entry.status == .removed ?
                                Color(red: 1.0, green: 0.4, blue: 0.4) :
                                Color(red: 0.4, green: 0.8, blue: 0.5))
                        
                        Text(entry.key)
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundStyle(entry.status == .removed ?
                                Color(red: 1.0, green: 0.4, blue: 0.4).opacity(0.9) :
                                .white.opacity(0.9))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        
                        Text(entry.value)
                            .font(.system(size: 15, design: .rounded))
                            .foregroundStyle(entry.status == .removed ?
                                Color(red: 1.0, green: 0.4, blue: 0.4).opacity(0.6) :
                                .white.opacity(0.6))
                            .multilineTextAlignment(.trailing)
                            .strikethrough(entry.status == .removed, color: Color(red: 1.0, green: 0.4, blue: 0.4).opacity(0.5))
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 16)
                    
                    if index < section.entries.count - 1 {
                        Divider()
                            .background(.white.opacity(0.1))
                            .padding(.leading, 16)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(red: 0.15, green: 0.15, blue: 0.2))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(.white.opacity(0.05), lineWidth: 1)
                    )
            )
        }
    }
}
