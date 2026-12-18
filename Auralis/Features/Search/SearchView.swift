import SwiftUI

@MainActor
struct SearchView: View {
    @EnvironmentObject private var player: PlayerStore
    @EnvironmentObject private var library: LibraryStore
    @StateObject private var model: SearchViewModel

    init(model: SearchViewModel? = nil) {
        _model = StateObject(wrappedValue: model ?? SearchViewModel())
    }

    private let suggestions = ["Lo-Fi", "House", "Ambient", "Hip-Hop/Rap", "Electronic"]

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackground(palette: player.palette)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 24) {
                        if model.trimmedQuery.isEmpty {
                            discoveryState
                        } else {
                            resultsState
                        }
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("Search")
            .profileToolbarButton()
            .searchable(
                text: $model.query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Songs, artists, playlists"
            )
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .onSubmit(of: .search) {
                library.recordSearch(model.query)
            }
            .task(id: model.query) {
                await model.searchDebounced(signals: LibraryArtistSignals.current(in: library))
            }
            .onChange(of: model.completedQuery) { _, term in
                if let term, !term.isEmpty {
                    library.recordSearch(term)
                }
            }
            .appDestinations()
        }
    }

    // MARK: - Empty query

    private var discoveryState: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
                Text("What are you in the mood for?")
                    .font(Theme.rounded(.title2, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text("Search songs, artists, and playlists from the Audius catalog.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, Theme.pagePadding)

            if !library.recentSearches.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Recent searches")
                            .font(Theme.rounded(.headline, weight: .bold))
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        Button("Clear") {
                            Haptics.soft()
                            library.clearRecentSearches()
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .buttonStyle(.plain)
                        .accessibilityHint("Removes all recent searches.")
                    }
                    .padding(.horizontal, Theme.pagePadding)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(library.recentSearches, id: \.self) { term in
                                Button {
                                    Haptics.selection()
                                    model.query = term
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "clock.arrow.circlepath")
                                            .font(.caption.weight(.semibold))
                                            .accessibilityHidden(true)
                                        Text(term)
                                            .lineLimit(1)
                                    }
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .glassCapsule(interactive: true)
                                }
                                .buttonStyle(PressableButtonStyle())
                                .accessibilityLabel("Search for \(term)")
                            }
                        }
                        .padding(.horizontal, Theme.pagePadding)
                        .padding(.vertical, 4)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Try a search")
                    .font(Theme.rounded(.headline, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, Theme.pagePadding)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(suggestions, id: \.self) { term in
                            Button {
                                Haptics.selection()
                                model.query = term
                            } label: {
                                Text(term)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .glassCapsule(interactive: true)
                            }
                            .buttonStyle(PressableButtonStyle())
                            .accessibilityLabel("Search for \(term)")
                        }
                    }
                    .padding(.horizontal, Theme.pagePadding)
                    .padding(.vertical, 4)
                }
            }
        }
    }

    // MARK: - Results

    @ViewBuilder
    private var resultsState: some View {
        if model.trimmedQuery.count < 2 {
            EmptyStateView(
                systemImage: "magnifyingglass",
                title: "Keep typing",
                message: "Enter at least two characters to search the catalog."
            )
            .padding(.horizontal, Theme.pagePadding)
        } else if model.isSearching && model.results == nil {
            GlassCard {
                HStack(spacing: 14) {
                    ProgressView().tint(Theme.accent)
                    Text("Searching the catalog…")
                        .font(Theme.rounded(.headline, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, Theme.pagePadding)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Searching")
        } else if let error = model.errorMessage, model.results == nil {
            VStack(spacing: 12) {
                EmptyStateView(
                    systemImage: "wifi.slash",
                    title: "Search is out of reach",
                    message: error,
                    actionTitle: "Try again"
                ) {
                    Task { await model.retry(signals: LibraryArtistSignals.current(in: library)) }
                }
            }
            .padding(.horizontal, Theme.pagePadding)
        } else if let results = model.results {
            if model.isShowingCachedData {
                ErrorBanner(
                    message: "You're offline. Showing search results saved on this device.",
                    style: .info,
                    actionTitle: "Retry"
                ) {
                    Task { await model.retry(signals: LibraryArtistSignals.current(in: library)) }
                }
                .padding(.horizontal, Theme.pagePadding)
            }

            if results.isEmpty {
                EmptyStateView(
                    systemImage: "magnifyingglass",
                    title: "No matches for “\(results.query)”",
                    message: "Check the spelling or try a broader word, an artist name, or a genre.",
                    actionTitle: "Clear search"
                ) {
                    model.query = ""
                }
                .padding(.horizontal, Theme.pagePadding)
            } else {
                if !results.artists.isEmpty {
                    artistSection(results.artists)
                }
                if !results.playlists.isEmpty {
                    playlistSection(results.playlists)
                }
                if !results.tracks.isEmpty {
                    songSection(results)
                }
            }
        }
    }

    private func artistSection(_ artists: [Artist]) -> some View {
        let best = artists.first
        let others = Array(artists.dropFirst())

        return VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Artists")
                .padding(.horizontal, Theme.pagePadding)

            if let best {
                NavigationLink(value: AppRoute.artist(best)) {
                    BestMatchArtistCard(artist: best)
                }
                .buttonStyle(PressableButtonStyle())
                .simultaneousGesture(TapGesture().onEnded {
                    library.recordSearch(model.trimmedQuery)
                })
                .padding(.horizontal, Theme.pagePadding)
            }

            if !others.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Other artists with this name")
                        .font(Theme.rounded(.subheadline, weight: .bold))
                        .foregroundStyle(.secondary)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.horizontal, Theme.pagePadding)

                    GlassCard(padding: 0) {
                        VStack(spacing: 0) {
                            ForEach(Array(others.enumerated()), id: \.offset) { index, artist in
                                NavigationLink(value: AppRoute.artist(artist)) {
                                    ArtistDisambiguationRow(artist: artist)
                                }
                                .buttonStyle(PressableButtonStyle())
                                .simultaneousGesture(TapGesture().onEnded {
                                    library.recordSearch(model.trimmedQuery)
                                })

                                if index < others.count - 1 {
                                    Divider()
                                        .padding(.leading, 74)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, Theme.pagePadding)
                }
            }
        }
    }

    private func playlistSection(_ playlists: [CatalogPlaylist]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Playlists & albums")
                .padding(.horizontal, Theme.pagePadding)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 16) {
                    ForEach(playlists) { playlist in
                        NavigationLink(value: AppRoute.catalogPlaylist(playlist)) {
                            PlaylistCard(playlist: playlist)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .simultaneousGesture(TapGesture().onEnded {
                            library.recordSearch(model.trimmedQuery)
                        })
                    }
                }
                .padding(.horizontal, Theme.pagePadding)
                .padding(.vertical, 4)
            }
        }
    }

    private func songSection(_ results: SearchResults) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Songs")
                .padding(.horizontal, Theme.pagePadding)

            GlassCard(padding: 8) {
                LazyVStack(spacing: 0) {
                    ForEach(Array(results.tracks.enumerated()), id: \.offset) { index, track in
                        TrackRow(
                            track: track,
                            contextTracks: results.tracks,
                            index: index,
                            contextTitle: "Search: \(results.query)"
                        )
                        if index < results.tracks.count - 1 {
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

@MainActor
private struct SearchPreviewHost: View {
    @StateObject private var library: LibraryStore
    @StateObject private var player: PlayerStore
    @StateObject private var ui: AppUIState

    init() {
        let library = PreviewData.library()
        _library = StateObject(wrappedValue: library)
        _player = StateObject(wrappedValue: PreviewData.player(library: library))
        _ui = StateObject(wrappedValue: AppUIState())
    }

    var body: some View {
        SearchView(model: .preview)
            .environmentObject(library)
            .environmentObject(player)
            .environmentObject(ui)
            .tint(Theme.accent)
    }
}

#Preview("Search Results") {
    SearchPreviewHost()
}
