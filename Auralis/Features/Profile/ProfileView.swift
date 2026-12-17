import SwiftUI

/// Profile sheet opened from the top-left button on every main tab. Shows the
/// local listener profile, library totals, and links to Settings, Spotify
/// import and lyrics credits.
@MainActor
struct ProfileView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var theme: ThemeStore
    @Environment(\.dismiss) private var dismiss

    @State private var showSpotifyImport = false

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackground(palette: Theme.ambientPalette)

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        profileCard
                        statsCard
                        appSection
                        librarySection
                        aboutCard
                    }
                    .padding(Theme.pagePadding)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showSpotifyImport) {
                SpotifyImportView()
            }
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: - Profile

    private var profileCard: some View {
        GlassCard {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Theme.accentGradient)
                    Image(systemName: "person.fill")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 66, height: 66)
                .overlay(Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 1))
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Auralis Listener")
                        .font(Theme.rounded(.title3, weight: .bold))
                    Text("Local profile · saved on this device")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("Theme: \(theme.theme.displayName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var statsCard: some View {
        GlassCard(padding: 14) {
            HStack(spacing: 8) {
                statColumn(value: library.favoriteTracks.count, label: "Favorites")
                Divider().frame(height: 34)
                statColumn(value: library.playlists.count, label: "Playlists")
                Divider().frame(height: 34)
                statColumn(value: library.followedArtists.count, label: "Following")
            }
        }
    }

    private func statColumn(value: Int, label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(Theme.rounded(.title3, weight: .bold))
                .foregroundStyle(.primary)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(value) \(label)")
    }

    // MARK: - App links

    private var appSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "App")

            GlassCard(padding: 0) {
                VStack(spacing: 0) {
                    NavigationLink {
                        SettingsView(embedded: true)
                    } label: {
                        ProfileRow(
                            icon: "gearshape",
                            title: "Settings",
                            subtitle: "Color theme, lyric style, timing and sources.",
                            showsChevron: true
                        )
                        .padding(14)
                    }
                    .buttonStyle(.plain)

                    Divider().padding(.leading, 56)

                    Button {
                        Haptics.tap()
                        showSpotifyImport = true
                    } label: {
                        ProfileRow(
                            icon: "square.and.arrow.down",
                            title: "Import from Spotify",
                            subtitle: "Bring playlists, Liked Songs and followed artists.",
                            showsChevron: true
                        )
                        .padding(14)
                    }
                    .buttonStyle(.plain)

                    Divider().padding(.leading, 56)

                    NavigationLink {
                        LyricsCreditsView()
                    } label: {
                        ProfileRow(
                            icon: "text.book.closed",
                            title: "Lyrics credits",
                            subtitle: "Sources, licenses and community contributors.",
                            showsChevron: true
                        )
                        .padding(14)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var librarySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Library")

            GlassCard(padding: 0) {
                NavigationLink {
                    FavoritesView()
                } label: {
                    ProfileRow(
                        icon: "heart",
                        title: "Favorites",
                        subtitle: library.favoriteTracks.isEmpty
                            ? "Songs you love will live here."
                            : "\(library.favoriteTracks.count) songs saved on this device.",
                        showsChevron: true
                    )
                    .padding(14)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var aboutCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Label("Auralis 1.0", systemImage: "sparkles")
                    .font(Theme.rounded(.headline, weight: .bold))
                Text("Sound, shaped in glass. An independent, ad-free music app. Not affiliated with or endorsed by Spotify.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct ProfileRow: View {
    let icon: String
    let title: String
    let subtitle: String
    var showsChevron: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 30)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.rounded(.headline, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.tertiary)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// Adds the profile button to the top-left corner of a tab's navigation bar.
private struct ProfileToolbarModifier: ViewModifier {
    @EnvironmentObject private var ui: AppUIState

    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    Haptics.tap()
                    ui.openProfile()
                } label: {
                    Image(systemName: "person.crop.circle")
                }
                .accessibilityLabel("Profile and settings")
                .accessibilityHint("Opens your profile, settings and Spotify import.")
            }
        }
    }
}

extension View {
    /// Shows the profile button in the top-left corner of a main tab.
    func profileToolbarButton() -> some View {
        modifier(ProfileToolbarModifier())
    }
}

#Preview("Profile") {
    PreviewShell { _, _ in
        ProfileView()
    }
}
