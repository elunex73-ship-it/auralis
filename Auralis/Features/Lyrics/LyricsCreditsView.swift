import Foundation
import SwiftUI

/// Credits for every lyric source, the community contributors, and the
/// independence statement. Shown from Settings → Lyrics credits.
struct LyricsCreditsView: View {
    var currentLyrics: Lyrics? = nil

    var body: some View {
        ZStack {
            AmbientBackground(palette: Theme.ambientPalette)

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    independenceCard
                    sourcesSection
                    if let currentLyrics {
                        currentContributorsSection(currentLyrics)
                    }
                    communitySection
                    licenseSection
                }
                .padding(.horizontal, Theme.pagePadding)
                .padding(.top, 8)
                .padding(.bottom, 36)
            }
        }
        .navigationTitle("Lyrics Credits")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Independence

    private var independenceCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Label("Independent app", systemImage: "checkmark.seal")
                    .font(Theme.rounded(.headline, weight: .bold))
                Text("Auralis is an independent app. It is not affiliated with, endorsed by, or sponsored by Spicy Lyrics or Spotify. Spicy Lyrics is a separate Spicetify extension for desktop Spotify; Auralis does not use, scrape, or reverse-engineer it.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Sources

    private var sourcesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Lyric sources",
                subtitle: "Every service Auralis can ask for lyrics."
            )

            SourceCreditCard(
                name: "LRCLIB",
                badge: "Word + line",
                text: "Community lyric database with line- and word-synced lyrics. LRCLIB's API terms allow any app to use the service. Auralis identifies itself with a User-Agent, caches results on device and honors Retry-After. Rate limit: about 45 requests per minute per IP for generic clients, about 90 with an identifying User-Agent, and about 180 for registered apps. Lyrics are contributed by the LRCLIB community; Lyricsfile data is CC0.",
                homepage: LyricsProviderID.lrclib.homepage
            )

            SourceCreditCard(
                name: "AMLL TTML DB",
                badge: "Word",
                text: "Community TTML lyric database with word timing and background vocals. The public API allows third-party clients (rate limit 50 requests per second per IP). Original data is CC0 1.0; third-party lyrics follow their original terms. Auralis links to the TTML file and lists its authors.",
                homepage: LyricsProviderID.amll.homepage
            )

            SourceCreditCard(
                name: "lrcmux",
                badge: "Word + line",
                text: "Open-source lyric aggregator (MIT code) with a public instance. Requests identify Auralis with a User-Agent; rate limit 60 requests per minute (10 burst). Data comes from upstream sources such as Deezer, KuGou and YouTube Music. Auralis shows the upstream source name with each lyric.",
                homepage: LyricsProviderID.lrcmux.homepage
            )

            SourceCreditCard(
                name: "BiniLyrics",
                badge: "Word + line",
                text: "TTML lyrics from the lrc.red catalogue with word or line timing. Auralis searches by title, artist and duration, keeps a result within 4 seconds of the song length, and links the TTML file. Ported from the reference Spotify mod's BiniLyrics source.",
                homepage: LyricsProviderID.bini.homepage
            )

            SourceCreditCard(
                name: "NetEase Cloud Music",
                badge: "Word + line",
                text: "Word-timed (YRC) and line-timed lyrics from NetEase Cloud Music, used for songs other sources only time by line. A recording is only used when its artist and length agree with the track (within 3 seconds). Ported from the reference Spotify mod's NetEase source.",
                homepage: LyricsProviderID.netease.homepage
            )

            SourceCreditCard(
                name: "KuGou",
                badge: "Word",
                text: "Word-timed KRC lyrics from KuGou for Mandarin, Cantonese and other Asian songs. User uploads are skipped and a recording is only used when title, singer and length agree with the track. Ported from the reference Spotify mod's KuGou source.",
                homepage: LyricsProviderID.kugou.homepage
            )

            SourceCreditCard(
                name: "QQ Music",
                badge: "Line",
                text: "Line-timed LRC lyrics from QQ Music for Mandarin, Cantonese and other Asian songs. A recording is only used when title, singer and length agree with the track. Ported from the reference Spotify mod's QQ Music source.",
                homepage: LyricsProviderID.qqmusic.homepage
            )

            SourceCreditCard(
                name: "Unison",
                badge: "Not used",
                text: UnisonPolicy.note,
                homepage: UnisonPolicy.homepage
            )

            SourceCreditCard(
                name: "Spicy Lyrics",
                badge: "Not used",
                text: SpicyLyricsProvider.note,
                homepage: SpicyLyricsProvider.homepage
            )
        }
    }

    // MARK: - Current lyric contributors

    private func currentContributorsSection(_ lyrics: Lyrics) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Contributors for this song",
                subtitle: "\(lyrics.trackTitle) · \(lyrics.artistName)"
            )

            GlassCard {
                if lyrics.contributors.isEmpty {
                    Text("This lyric did not include named contributors. The source service and its community are credited above.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(lyrics.contributors) { contributor in
                            if let url = contributor.url {
                                Link(destination: url) {
                                    contributorRow(contributor, showsLink: true)
                                }
                                .tint(Theme.accent)
                            } else {
                                contributorRow(contributor, showsLink: false)
                            }
                        }
                    }
                }
            }
        }
    }

    private func contributorRow(_ contributor: LyricsContributor, showsLink: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "person.crop.circle")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(contributor.name)
                    .font(Theme.rounded(.subheadline, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(contributor.role)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            if showsLink {
                Image(systemName: "arrow.up.right.square")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(contributor.name), \(contributor.role)")
        .accessibilityHint(showsLink ? "Opens the contributor's profile." : "")
    }

    // MARK: - Community

    private var communitySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Community contributors",
                subtitle: "Lyrics are timed and submitted by volunteers."
            )

            GlassCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("AMLL TTML DB lists its lyric authors on each TTML file. Auralis shows those GitHub usernames with the lyric and links to their profiles. LRCLIB and lrcmux contributors are credited through their services and upstream sources.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Link(destination: URL(string: "https://github.com/amll-dev/amll-ttml-db/graphs/contributors")!) {
                        Label("AMLL TTML DB contributors", systemImage: "person.2")
                            .font(.footnote.weight(.semibold))
                    }
                    .tint(Theme.accent)

                    Link(destination: URL(string: "https://lrclib.net")!) {
                        Label("LRCLIB community", systemImage: "person.2")
                            .font(.footnote.weight(.semibold))
                    }
                    .tint(Theme.accent)

                    Link(destination: URL(string: "https://lrcmux.dev")!) {
                        Label("lrcmux and upstream sources", systemImage: "person.2")
                            .font(.footnote.weight(.semibold))
                    }
                    .tint(Theme.accent)
                }
            }
        }
    }

    // MARK: - License notes

    private var licenseSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Label("License notes", systemImage: "doc.text")
                    .font(Theme.rounded(.headline, weight: .bold))
                Text("Auralis does not host lyrics. It fetches them from the services above and caches them on this device for offline play. Lyric text and timings belong to their authors and services. LRCLIB Lyricsfile data is CC0; AMLL TTML DB original data is CC0 1.0 and third-party lyrics follow their original terms; lrcmux code is MIT and its data comes from upstream services. BiniLyrics, NetEase, KuGou and QQ Music are asked through their public web endpoints and their lyrics remain the property of their services and contributors.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct SourceCreditCard: View {
    let name: String
    let badge: String
    let text: String
    let homepage: URL

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(name)
                        .font(Theme.rounded(.headline, weight: .bold))
                    Spacer(minLength: 8)
                    Text(badge)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Theme.accent.opacity(0.12), in: Capsule())
                }

                Text(text)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Link(destination: homepage) {
                    Label("Visit \(name)", systemImage: "arrow.up.right.square")
                        .font(.footnote.weight(.semibold))
                }
                .tint(Theme.accent)
            }
        }
    }
}

#Preview("Lyrics Credits") {
    NavigationStack {
        LyricsCreditsView(currentLyrics: PreviewData.lyrics)
    }
}
