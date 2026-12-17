import SwiftUI

/// Sheet for importing playlists, Liked Songs and followed artists from
/// Spotify. Songs are matched to the Audius catalog and saved as local
/// playlists and favorites. Opened from the Library "+" menu.
@MainActor
struct SpotifyImportView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerStore
    @Environment(\.dismiss) private var dismiss

    @StateObject private var store = SpotifyImportStore()
    @FocusState private var clientIDFocused: Bool

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackground(palette: player.palette)

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        header

                        if store.isSignedIn {
                            accountCard
                            selectionSection
                            importButton
                        } else {
                            setupSection
                        }

                        if let status = store.statusMessage {
                            statusCard(status)
                        }
                        if let error = store.errorMessage {
                            messageCard(error, systemImage: "exclamationmark.triangle.fill", tint: Color(hex: 0xFF9F0A))
                        }
                        if let summary = store.summaryMessage {
                            messageCard(summary, systemImage: "checkmark.circle.fill", tint: Theme.accent)
                        }
                    }
                    .padding(Theme.pagePadding)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("Import from Spotify")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDragIndicator(.visible)
        .onChange(of: store.summaryMessage) { _, newValue in
            if newValue != nil { Haptics.success() }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x1DB954), Color(hex: 0x0E7A3A)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "square.and.arrow.down")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 54, height: 54)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("Bring your Spotify library")
                    .font(Theme.rounded(.headline, weight: .bold))
                Text("Auralis reads the songs you choose and finds them in the Audius catalogue. Spotify audio is never played.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Setup (not signed in)

    private var setupSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            GlassCard {
                VStack(alignment: .leading, spacing: 10) {
                    Label("One-time setup", systemImage: "key.horizontal")
                        .font(Theme.rounded(.headline, weight: .bold))

                    Text("1. Open the Spotify developer dashboard and create a free app.")
                    Text("2. Add this redirect URI: \(SpotifyImportConfig.redirectURI)")
                    Text("3. Copy the Client ID and paste it below.")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            Link(destination: URL(string: "https://developer.spotify.com/dashboard")!) {
                Label("Open the Spotify developer dashboard", systemImage: "arrow.up.right.square")
                    .font(.footnote.weight(.semibold))
            }
            .tint(Theme.accent)

            VStack(alignment: .leading, spacing: 8) {
                Text("Spotify Client ID")
                    .font(Theme.rounded(.subheadline, weight: .bold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)

                TextField("Paste your Client ID", text: $store.clientID)
                    .font(.system(.body, design: .monospaced))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($clientIDFocused)
                    .onSubmit {
                        if canSignIn { signIn() }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .glassSurface(cornerRadius: 20)
                    .disabled(store.isBusy)
                    .accessibilityLabel("Spotify Client ID")
                    .accessibilityHint("The Client ID from your Spotify developer app.")
            }

            Button {
                signIn()
            } label: {
                Label("Sign in with Spotify", systemImage: "person.crop.circle.badge.checkmark")
                    .frame(maxWidth: .infinity)
            }
            .glassButtonStyle(prominent: true)
            .disabled(!canSignIn)
            .opacity(canSignIn ? 1 : 0.5)

            Text("A Spotify development app needs a Premium account owner, allows up to 5 users, and can read playlists you own or collaborate on. Auralis sends only your Client ID to Spotify and keeps no Spotify password. The Client ID stays on this device.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var canSignIn: Bool {
        !store.isBusy && !store.trimmedClientID.isEmpty
    }

    private func signIn() {
        clientIDFocused = false
        Haptics.tap()
        Task {
            await store.signIn()
        }
    }

    // MARK: - Account

    private var accountCard: some View {
        GlassCard {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Signed in")
                        .font(Theme.rounded(.subheadline, weight: .semibold))
                    Text(store.accountName ?? "Spotify account")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Button("Sign out") {
                    Haptics.soft()
                    store.signOut()
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .buttonStyle(.plain)
                .disabled(store.isBusy)
            }
        }
    }

    // MARK: - Selection

    private var selectionSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    SectionHeader(
                        title: "Playlists",
                        subtitle: store.playlists.isEmpty
                            ? "No playlists were found for this account."
                            : "Choose the playlists to bring into Auralis."
                    )
                    Spacer(minLength: 8)
                    if !store.playlists.isEmpty {
                        Button(store.selectedPlaylistIDs.count == store.playlists.count ? "Clear" : "Select all") {
                            Haptics.selection()
                            if store.selectedPlaylistIDs.count == store.playlists.count {
                                store.clearPlaylists()
                            } else {
                                store.selectAllPlaylists()
                            }
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .buttonStyle(.plain)
                        .disabled(store.isBusy)
                    }
                }

                if !store.playlists.isEmpty {
                    GlassCard(padding: 0) {
                        VStack(spacing: 0) {
                            ForEach(Array(store.playlists.enumerated()), id: \.element.id) { index, playlist in
                                playlistRow(playlist)
                                if index < store.playlists.count - 1 {
                                    Divider()
                                        .padding(.leading, 14)
                                }
                            }
                        }
                    }
                }
            }

            GlassCard(padding: 0) {
                VStack(spacing: 0) {
                    Toggle(isOn: $store.includeLikedSongs) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Liked Songs")
                                .font(Theme.rounded(.headline, weight: .semibold))
                            Text("Adds matched songs to Favorites.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(Theme.accent)
                    .disabled(store.isBusy)
                    .padding(14)

                    Divider()
                        .padding(.leading, 14)

                    Toggle(isOn: $store.includeFollowedArtists) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Followed artists")
                                .font(Theme.rounded(.headline, weight: .semibold))
                            Text("Follows matching artists on Audius.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(Theme.accent)
                    .disabled(store.isBusy)
                    .padding(14)
                }
            }

            Text("Each Spotify song is searched in the public Audius catalogue by title, artist and length. Songs that are not on Audius are skipped, and the summary tells you how many.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func playlistRow(_ playlist: SpotifyPlaylistSummary) -> some View {
        let isSelected = store.selectedPlaylistIDs.contains(playlist.id)
        let countLabel = playlist.trackCount == 1 ? "1 song" : "\(playlist.trackCount) songs"

        return Button {
            Haptics.selection()
            store.togglePlaylist(playlist.id)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(isSelected ? Theme.accent : Color.secondary.opacity(0.55))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(playlist.name)
                        .font(Theme.rounded(.subheadline, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text("\(playlist.ownerName) · \(countLabel)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)
            }
            .padding(14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(store.isBusy)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(playlist.name), \(playlist.ownerName), \(countLabel)")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityHint("Double tap to toggle this playlist for import.")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var importButton: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                Haptics.tap()
                Task {
                    await store.importSelected(into: library)
                }
            } label: {
                Label(importButtonTitle, systemImage: "arrow.down.circle")
                    .frame(maxWidth: .infinity)
            }
            .glassButtonStyle(prominent: true)
            .disabled(!canImport)
            .opacity(canImport ? 1 : 0.5)

            if store.selectedCount == 0 {
                Text("Choose at least one playlist, Liked Songs or followed artists.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var canImport: Bool {
        !store.isBusy && store.selectedCount > 0
    }

    private var importButtonTitle: String {
        if store.isBusy { return "Importing…" }
        switch store.selectedCount {
        case 0: return "Import selected"
        case 1: return "Import 1 selection"
        default: return "Import \(store.selectedCount) selections"
        }
    }

    // MARK: - Messages

    private func statusCard(_ message: String) -> some View {
        GlassCard {
            HStack(spacing: 12) {
                ProgressView()
                    .tint(Theme.accent)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(message)
        }
    }

    private func messageCard(_ message: String, systemImage: String, tint: Color) -> some View {
        GlassCard {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

#Preview("Spotify Import") {
    PreviewShell { _, _ in
        SpotifyImportView()
    }
}
