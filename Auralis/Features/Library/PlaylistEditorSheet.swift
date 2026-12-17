import SwiftUI

/// Creates a new local playlist, or edits the name and notes of an existing
/// one when `playlist` is provided.
struct PlaylistEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var library: LibraryStore

    private let existingPlaylist: UserPlaylist?
    private let onCreated: ((UserPlaylist) -> Void)?

    @State private var name: String
    @State private var notes: String
    @FocusState private var nameFocused: Bool

    init(playlist: UserPlaylist? = nil, onCreated: ((UserPlaylist) -> Void)? = nil) {
        self.existingPlaylist = playlist
        self.onCreated = onCreated
        _name = State(initialValue: playlist?.name ?? "")
        _notes = State(initialValue: playlist?.notes ?? "")
    }

    private var isEditing: Bool { existingPlaylist != nil }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool { !trimmedName.isEmpty }

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackground(palette: Theme.ambientPalette)

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        badge

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Name")
                                .font(Theme.rounded(.subheadline, weight: .bold))
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)

                            TextField("Playlist name", text: $name)
                                .font(Theme.rounded(.title3, weight: .semibold))
                                .textInputAutocapitalization(.words)
                                .submitLabel(.done)
                                .focused($nameFocused)
                                .onSubmit {
                                    if canSave { save() }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .glassSurface(cornerRadius: 20)
                                .accessibilityLabel("Playlist name")
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Notes (optional)")
                                .font(Theme.rounded(.subheadline, weight: .bold))
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)

                            TextField("What is this playlist for?", text: $notes, axis: .vertical)
                                .font(.body)
                                .lineLimit(2...5)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .glassSurface(cornerRadius: 20)
                                .accessibilityLabel("Playlist notes, optional")
                        }

                        Button {
                            save()
                        } label: {
                            Label(isEditing ? "Save changes" : "Create playlist", systemImage: isEditing ? "checkmark" : "plus")
                                .frame(maxWidth: .infinity)
                        }
                        .glassButtonStyle(prominent: true)
                        .disabled(!canSave)
                        .opacity(canSave ? 1 : 0.5)
                        .padding(.top, 4)
                    }
                    .padding(Theme.pagePadding)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(isEditing ? "Edit playlist" : "New playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        nameFocused = false
                    }
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private var badge: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x5B4BFF), Color(hex: 0xC7244D)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: isEditing ? "pencil" : "music.note.list")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 54, height: 54)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(isEditing ? "Tune your playlist" : "Start a new playlist")
                    .font(Theme.rounded(.headline, weight: .bold))
                Text("Playlists are saved on this device.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func save() {
        guard canSave else { return }
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let noteValue: String? = trimmedNotes.isEmpty ? nil : trimmedNotes

        if let existingPlaylist {
            let renamed = library.renamePlaylist(id: existingPlaylist.id, name: trimmedName, notes: noteValue ?? "")
            if renamed { Haptics.success() }
        } else if let created = library.createPlaylist(name: trimmedName, notes: noteValue) {
            Haptics.success()
            onCreated?(created)
        }
        dismiss()
    }
}

#Preview("New Playlist Sheet") {
    PreviewShell { _, _ in
        PlaylistEditorSheet()
    }
}

#Preview("Edit Playlist Sheet") {
    PreviewShell { library, _ in
        PlaylistEditorSheet(playlist: library.playlists.first)
    }
}
