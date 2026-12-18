import SwiftUI

@MainActor
struct ArtistDetailView: View {
    @EnvironmentObject private var player: PlayerStore
    @EnvironmentObject private var library: LibraryStore
    @StateObject private var model: ArtistDetailViewModel

    init(artist: Artist, model: ArtistDetailViewModel? = nil) {
        _model = StateObject(wrappedValue: model ?? ArtistDetailViewModel(artist: artist))
    }

    private var artist: Artist { model.artist }
    private var isFollowing: Bool { library.isFollowing(artist.id) }

    var body: some View {
        ZStack {
            AmbientBackground(palette: player.palette)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    header
                        .padding(.horizontal, Theme.pagePadding)

                    if model.isShowingCachedData {
                        ErrorBanner(
                            message: "You're offline. Showing this artist's saved details.",
                            style: .info,
                            actionTitle: "Retry"
                        ) {
                            Task { await model.load(force: true) }
                        }
                        .padding(.horizontal, Theme.pagePadding)
                    }

                    if let error = model.errorMessage, model.tracks.isEmpty && model.albums.isEmpty {
                        EmptyStateView(
                            systemImage: "wifi.slash",
                            title: "Can't load this artist",
                            message: error,
                            actionTitle: "Try again"
                        ) {
                            Task { await model.load(force: true) }
                        }
                        .padding(.horizontal, Theme.pagePadding)
                    } else {
                        if !model.albums.isEmpty {
                            releasesSection
                        }
                        tracksSection
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .refreshable {
                await model.load(force: true)
            }
        }
        .navigationTitle(artist.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.load()
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            bannerArtwork

            HStack(alignment: .center, spacing: 14) {
                ArtworkView(urls: artist.avatarURLs, cornerRadius: 34, symbol: "person.fill")
                    .frame(width: 72, height: 72)
                    .clipShape(Circle())
                    .overlay {
                        Circle().strokeBorder(Theme.accent.opacity(0.35), lineWidth: 2)
                    }
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(artist.displayName)
                        .font(Theme.rounded(.title, weight: .bold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .multilineTextAlignment(.leading)
                        .accessibilityAddTraits(.isHeader)
                    if let handle = artist.handleLabel {
                        Text(handle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)
            }

            if !statsText.isEmpty {
                Text(statsText)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            if let detail = artist.disambiguationLine {
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Artist details: \(detail)")
            }

            if let link = musicBrainzLink {
                Link(destination: link) {
                    Label("View on MusicBrainz", systemImage: "arrow.up.right.square")
                        .font(.footnote.weight(.semibold))
                }
                .tint(Theme.accent)
            }

            if let bio = artist.bio?.trimmingCharacters(in: .whitespacesAndNewlines), !bio.isEmpty {
                Text(bio)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(5)
                    .fixedSize(horizontal: false, vertical: true)
            }

            actionRow
        }
    }

    @ViewBuilder
    private var bannerArtwork: some View {
        if !artist.bannerURLs.isEmpty {
            ArtworkView(urls: artist.bannerURLs, cornerRadius: 28, symbol: "person.crop.circle.fill")
                .frame(height: 150)
                .frame(maxWidth: .infinity)
                .overlay {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                }
                .shadow(color: Color.black.opacity(0.18), radius: 14, x: 0, y: 8)
                .accessibilityHidden(true)
        } else {
            ZStack(alignment: .topTrailing) {
                Theme.heroGradient
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 64, weight: .bold))
                    .foregroundStyle(.white.opacity(0.26))
                    .padding(16)
            }
            .frame(height: 150)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(0.18), radius: 14, x: 0, y: 8)
            .accessibilityHidden(true)
        }
    }

    private var statsText: String {
        var parts: [String] = []
        if let followers = artist.followerCount {
            parts.append("\(TimeFormat.compactCount(followers)) followers")
        }
        if let trackCount = artist.trackCount {
            parts.append("\(trackCount) tracks")
        }
        return parts.joined(separator: "  ·  ")
    }

    private var musicBrainzLink: URL? {
        guard let permalink = artist.permalink,
              let host = permalink.host?.lowercased(),
              host.contains("musicbrainz.org")
        else { return nil }
        return permalink
    }

    private var actionRow: some View {
        HStack(spacing: 12) {
            Button {
                Haptics.tap()
                player.play(tracks: model.tracks, startingAt: 0, title: artist.displayName)
            } label: {
                Label("Play", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .glassButtonStyle(prominent: true)
            .disabled(model.tracks.isEmpty)
            .opacity(model.tracks.isEmpty ? 0.5 : 1)
            .accessibilityHint("Plays this artist's top tracks.")

            GlassCircleButton(
                systemImage: "shuffle",
                label: "Shuffle \(artist.displayName)",
                size: 50,
                tint: Theme.controlTint
            ) {
                guard !model.tracks.isEmpty else { return }
                if !player.isShuffled { player.toggleShuffle() }
                player.play(
                    tracks: model.tracks,
                    startingAt: Int.random(in: 0..<model.tracks.count),
                    title: artist.displayName
                )
            }
            .disabled(model.tracks.isEmpty)
            .opacity(model.tracks.isEmpty ? 0.5 : 1)

            GlassCircleButton(
                systemImage: isFollowing ? "checkmark" : "plus",
                label: isFollowing ? "Following \(artist.displayName)" : "Follow \(artist.displayName)",
                size: 50,
                tint: isFollowing ? Theme.controlTint : nil,
                isActive: isFollowing
            ) {
                let following = library.toggleFollow(artist)
                if following { Haptics.success() } else { Haptics.soft() }
            }
        }
    }

    // MARK: - Releases

    private var releasesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Releases")
                .padding(.horizontal, Theme.pagePadding)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 16) {
                    ForEach(model.albums) { album in
                        NavigationLink(value: AppRoute.catalogPlaylist(album)) {
                            PlaylistCard(playlist: album)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
                .padding(.horizontal, Theme.pagePadding)
                .padding(.vertical, 4)
            }
        }
    }

    // MARK: - Tracks

    @ViewBuilder
    private var tracksSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(
                title: "Tracks",
                subtitle: model.tracks.isEmpty ? nil : "Top tracks from \(artist.displayName)."
            )
            .padding(.horizontal, Theme.pagePadding)

            if model.isLoading && model.tracks.isEmpty {
                GlassCard {
                    HStack(spacing: 14) {
                        ProgressView().tint(Theme.accent)
                        Text("Loading tracks…")
                            .font(Theme.rounded(.headline, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, Theme.pagePadding)
                .accessibilityElement(children: .combine)
            } else if model.tracks.isEmpty {
                EmptyStateView(
                    systemImage: "music.note",
                    title: "No tracks available",
                    message: "This artist has no streamable tracks in the catalog right now.",
                    actionTitle: "Refresh"
                ) {
                    Task { await model.load(force: true) }
                }
                .padding(.horizontal, Theme.pagePadding)
            } else {
                GlassCard(padding: 8) {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(model.tracks.enumerated()), id: \.offset) { index, track in
                            TrackRow(
                                track: track,
                                contextTracks: model.tracks,
                                index: index,
                                contextTitle: artist.displayName
                            )
                            if index < model.tracks.count - 1 {
                                Divider()
                                    .padding(.leading, 64)
                            }
                        }
                    }
                }
                .padding(.horizontal, Theme.pagePadding)
            }
        }
    }
}

@MainActor
private struct ArtistDetailPreviewHost: View {
    @StateObject private var library: LibraryStore
    @StateObject private var player: PlayerStore

    init() {
        let library = PreviewData.library()
        _library = StateObject(wrappedValue: library)
        _player = StateObject(wrappedValue: PreviewData.player(library: library))
    }

    var body: some View {
        NavigationStack {
            ArtistDetailView(artist: PreviewData.artist, model: .preview())
                .appDestinations()
        }
        .environmentObject(library)
        .environmentObject(player)
        .tint(Theme.accent)
    }
}

#Preview("Artist Detail") {
    ArtistDetailPreviewHost()
}
