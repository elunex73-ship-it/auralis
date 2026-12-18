# Auralis

**Sound, shaped in glass.**

Auralis is a new, native SwiftUI music app for iPhone and iPad. It keeps the baseline you expect from a music app (playback, queue, library, playlists, search, favorites, artist/album pages, background audio, lock-screen controls, AirPlay) and rebuilds every pixel and every line of code around Apple's Liquid Glass design language.

It is **100% ad-free**: no ad SDKs, no ad placements, no upsell banners, no analytics, no tracking, no third-party packages.

It also shows word-by-word synced lyrics from legitimate community sources, with a full-screen Liquid Glass lyric view, per-song and per-output timing delays, and offline lyric caching. Listeners can import their Spotify playlists, Liked Songs and followed artists, matched to the Audius catalogue. Auralis is independent and is **not affiliated with Spicy Lyrics or Spotify**.

- **Minimum iOS:** 17.0
- **Liquid Glass:** iOS 26+ (with material fallbacks on iOS 17–25)
- **Language:** Swift 6, SwiftUI, MVVM
- **Audio source:** public [Audius API v1](https://api.audius.co/v1) (no API key or account)
- **Bundle ID:** `com.example.auralis` (change it before installing on a device)
- **Xcode project:** `Auralis.xcodeproj`

---

## 1. Reference app analysis

The reference was inspected read-only from `references/unnamed music app.ipa`.

**What it is:** `Payload/Spotify.app` with bundle identifier `com.spotify.client`, version 9.2.10. It is a modified/repackaged copy of the proprietary Spotify iOS client. Its code, artwork, branding, SDKs, and binary are **not** reused in Auralis. The reference was studied only to understand the feature baseline, screen set, and data-collection surface.

**Architecture and dependencies observed**

| Area | Findings in the reference |
| --- | --- |
| App type | Native UIKit/Swift iOS app with embedded proprietary frameworks (`SpotifyShared`, `RiveRuntime`, `MetaSmartGlassesKit`) and app extensions (Widget, Intents/Siri, Notification Content, Notification Service, Local Files Share). |
| Third-party SDK fingerprints | Firebase/Crashlytics analytics, Facebook SDK, Google Sign-In, Google Cast, Branch deep-link/tracking domains, Scorecard Research census, SKAdNetwork identifiers. |
| Tracking / privacy manifest | `NSPrivacyTracking = true`; tracking domains included `api-safetrack.branch.io`, `api-safetrack-eu.branch.io`, `census-app.scorecardresearch.com`, and `links-ios.tospotify.com`; declared many collected data types (advertising data, device ID, email, user ID, product interaction, search history, location, contacts, health/fitness, payment info, and more). |
| Capabilities / Info.plist | `UIBackgroundModes` (audio and more), CarPlay-related scene/URL entries, document types for audio, external accessory protocols, tracking usage description, SKAdNetwork items, Siri/Shortcuts, widgets. |
| Screens / features | Home discovery, Search, Library, playlists, album/artist pages, Now Playing, queue, liked songs, podcasts/audiobooks, social, account sync, downloads/offline, radio-like recommendations, CarPlay, lock screen, widgets, settings. |
| Data sources | Proprietary Spotify backend and CDN audio/metadata, account graph, third-party analytics/attribution endpoints. |

**Keep (rebuilt from scratch, no reference code)**

- Core playback: play/pause, seek, next/previous, shuffle, repeat off/all/one.
- Queue: reorder-free play-next/add-to-queue, jump to queued track, remove, clear up next.
- Library: favorites, user playlists, recently played, followed artists, recent searches.
- Search: songs, artists, playlists/albums.
- Artist pages, album and playlist pages.
- Background audio, lock screen and Control Center metadata/controls, AirPlay route picker.
- CarPlay-ready architecture (list-based CarPlay scene delegate sharing the same player).
- Offline-friendly behavior: cached metadata/artwork, saved library, graceful offline states.
- Light/dark mode.

**Remove**

- Every Spotify/SDK asset, string, logo, icon, font, framework, extension, endpoint, and tracking call.
- All ad code/SDKs, ad placements, upsell banners, and SKAdNetwork configuration.
- Analytics, crash-reporting, attribution, deep-link tracking, and social SDKs.
- Account/login, podcasts, audiobooks, social graph, Spotify-specific downloads, widgets/Siri (not required for the baseline).
- Proprietary content: replaced with the public Audius catalog and original artwork.

**Replacement catalog**

Auralis talks only to the public Audius API (`https://api.audius.co/v1`, with `app_name=Auralis`). No key is required. Endpoints used:

- `GET /tracks/trending?time=week|allTime&limit=&genre=`
- `GET /tracks/search?query=`
- `GET /users/search?query=`
- `GET /users/{id}`, `/users/{id}/tracks`, `/users/{id}/albums`
- `GET /playlists/trending`, `/playlists/search`, `/playlists/{id}`, `/playlists/{id}/tracks`
- Streaming: `GET /tracks/{id}/stream?app_name=Auralis` (Audius answers with a redirect to the audio file; `AVPlayer` follows it).

These endpoints were exercised live on 17 Dec 2026; see “Unverified and assumptions”.

---

## 2. Redesign plan

**Identity.** Auralis is an original name, icon, and visual language. The icon and launch mark are a glass tile holding a five-bar waveform, generated from scratch (no Spotify shapes, fonts, or colors). Typography uses Apple's system SF Pro / SF Rounded styles so Dynamic Type works everywhere.

**Design language**

- **Liquid Glass on iOS 26.** `.glassEffect`, `GlassEffectContainer`, `.buttonStyle(.glass)` / `.glassProminent`, native `Tab` with `.tabBarMinimizeBehavior(.onScrollDown)`, and `.tabViewBottomAccessory` for the mini-player. Glass toolbar buttons group automatically in the native toolbar.
- **Fallback on iOS 17–25.** `.ultraThinMaterial` surfaces with a soft specular rim, a floating custom glass tab bar, and a floating glass mini-player. Reduce Transparency swaps in opaque surfaces everywhere.
- **Now Playing.** A root-level overlay with a matched-geometry transition from the mini-player artwork; Reduce Motion uses a plain fade. Dynamic animated background from the current artwork's extracted palette: 3×3 `MeshGradient` on iOS 18+, layered blurred blobs on iOS 17, with a readable scrim in both light and dark mode.
- **Surfaces and motion.** Translucent glass cards, capsule chips, circular controls, concentric corner radii, subtle specular highlights, spring transitions, and light haptics on play, shuffle, favorite, follow, seek, and tab changes. Reduce Motion removes animations.
- **Information hierarchy.** Large bold rounded titles, generous spacing, full-bleed horizontal shelves, a featured card on Listen Now, and concise empty/offline states with recovery actions.

**Screen map**

- **Listen** — hero card, “Jump back in”, trending shelves (`week`, `allTime`), community playlists, favorite shortcut.
- **Browse** — genre grid, popular playlists, genre detail lists.
- **Search** — live debounced results for songs, artists, and playlists/albums, recent searches and suggestions.
- **Library** — favorites summary, local playlists (create/rename/delete), recently played, followed artists.
- **Now Playing** — matched-geometry artwork, scrubbable progress, shuffle/previous/play/next/repeat, favorite, add-to-playlist, AirPlay picker, lyrics, credits/share, queue sheet.
- **Lyrics** — full-screen view opened from Now Playing: glass top bar, album-art gradient background, word-by-word fill/glow (Full), line highlight (Simple), current line only (Minimal), background vocals, auto-scroll, tap-to-seek, loading/no-lyrics/instrumental/offline states, attribution footer.
- **Sheets and settings** — Queue, Add to Playlist, playlist editor, artist details, credits and source, Settings (lyric style, timing, source order), Lyrics credits, and Tap to the Beat calibration.

---

## 3. Features

- **Launch screen:** static `LaunchScreen.storyboard` matches the first SwiftUI splash frame (dark background, centered near-black card, own `LaunchLogo`). `StartupCoordinator` runs real startup steps behind the splash (library, lyric settings, session, audio engine, cached artwork) with weighted progress, a 30-segment bar, status text, per-step 10 s timeout, 15 s overall cap, failure messages, slow hint, Reduce Motion, and throttled VoiceOver announcements. The main UI cross-fades in after at least 600 ms.
- **Playback:** AVPlayer-based streaming with play/pause, seek, next/previous, shuffle, repeat off/all/one, auto-advance, repeat-one replay, retry, interruption/route-change handling, and a restored queue/position on next launch.
- **Queue:** sequential, shuffled (current track stays first), play next, add to queue, jump to any up-next song, remove one, clear up next. Pure `PlaybackQueue` math is unit tested.
- **Spotify import:** Library → “+” → **Import from Spotify** signs in with Spotify's official Web API (OAuth 2.0 PKCE, no client secret stored) using the listener's own free Spotify developer app and a `auralis://spotify-callback` redirect. It lists the account's playlists, Liked Songs and followed artists; each chosen song is searched in the Audius catalogue by title, artist and length (`SpotifyTrackMatcher`) and saved as a local playlist or favorite, and artists are followed on Audius. Songs not on Audius are skipped and reported. Spotify audio is never played. Only the Spotify Client ID is saved (`spotify-import.json`); tokens stay in memory for the session.
- **Library and playlists:** favorites, local playlists (create, add/remove songs, rename, notes, delete), recently played, followed artists, recent searches. Saved as JSON in Application Support.
- **Discovery and search:** trending shelves, genres, trending playlists, full search with a 350 ms debounce and stale-response protection. Artist results use the public **MusicBrainz** catalog (no API key) plus the listener's library, history and the Audius catalog. The top result appears as a **“Best match” glass card**, and other artists with the same name appear below with disambiguation details from MusicBrainz: country, active years and genres. For example, “alex g” puts Alex G (US, 1993–present, indie rock) first. The ranking score combines MusicBrainz relevance, the MusicBrainz ID and disambiguation, source order, library affinity and catalog depth, with tunable weights in `ArtistRankingWeights`. MusicBrainz requests send an identifying User-Agent and are limited to one per second; rankings are cached for 24 hours in `Caches/Auralis/ArtistRanking`. Artists that are not Audius accounts open a MusicBrainz profile page that lists any matching songs from the Audius catalog and links to MusicBrainz.
- **Artist / album / playlist pages:** profile, MusicBrainz details (disambiguation, country, years, genres, link), bio, followers/tracks when known, follow, top tracks, releases, play/shuffle, track lists with add-to-playlist and queue actions.
- **Profile and settings:** a profile button in the top-left corner of every main tab opens a profile sheet with library totals (favorites, playlists, following), links to Settings, Spotify import, lyrics credits and Favorites. Settings has a **Color theme** option with six themes (Rose, Ocean, Violet, Emerald, Amber, Slate). The choice is saved in `theme.json` in Application Support and changes the accent colors, gradients and background glow across the app.
- **Background audio and system controls:** `AVAudioSession` category `.playback` with `UIBackgroundModes` audio; `MPNowPlayingInfoCenter` metadata/artwork/position; `MPRemoteCommandCenter` play, pause, toggle, next, previous, and change-playback-position.
- **AirPlay:** `AVRoutePickerView` in Now Playing; `AVPlayer.allowsExternalPlayback = true`; audio session allows AirPlay.
- **CarPlay-ready:** `CarPlayCoordinator` + `CarPlaySceneDelegate` build a list of favorites, recents, and local playlists that drives the same `PlayerStore`. CarPlay is opt-in (see section 11).
- **Synced lyrics:** word-by-word and line-by-line lyrics from LRCLIB, AMLL TTML DB, lrcmux, BiniLyrics (lrc.red TTML), NetEase Cloud Music (YRC word timing with LRC fallback), KuGou (KRC word timing) and QQ Music (LRC), queried in a user-configurable order. The last four are the lyric sources used by the reference Spotify mod (PwEevee), ported to Swift; they run after the open databases so open word-synced results still win. Results merge by real parsed timing: word-synced > line-synced > instrumental > unsynced; labels without timestamps are ignored. To find lyrics for as many songs as possible, each source tries tolerant fallback queries: LRCLIB retries searches with the title without qualifiers (for example “(Radio Edit)”), a general title + artist query and a title-only query; lrcmux and BiniLyrics retry without the duration and BiniLyrics accepts the closest length when no exact one exists; NetEase, KuGou and QQ Music fall back to simpler title and artist queries and match titles with qualifiers or punctuation differences. Plain unsynced lyrics are shown even when another source fails, so a song with lyrics is not hidden behind an error. Full-screen Liquid Glass lyrics view with Full, Simple and Minimal styles, per-word/syllable fill and glow, background vocals that fade in, spring auto-scroll, tap-to-seek, and VoiceOver line announcements. Per-song and per-output delays (±5 s) plus optional Tap to the Beat calibration. Lyrics are cached on disk by artist + title + duration for offline repeat plays. See sections 4, 10 and 12 for sources, terms and unverified items.
- **Offline-friendly:**
  - Catalog JSON responses are cached on disk; failed requests fall back to the newest saved copy and the UI labels it as saved data.
  - Artwork is cached in memory and on disk with mirror/size fallbacks.
  - Library, playlists, history, followed artists, and queue restore without a network.
  - Found lyrics are cached in `Caches/Auralis/Lyrics` by artist + title + duration, so repeat plays work offline.
  - Offline banners include Retry; stream failures show an inline error with Retry.
  - Streaming itself requires a connection (no offline track downloads yet).
- **Accessibility:** Dynamic Type via system text styles; VoiceOver labels, values, hints, selected traits, adjustable scrubber, and grouped rows; lyric lines are buttons with labels and current/past/upcoming values, and the current line is announced when it changes; Reduce Motion; Reduce Transparency; VoiceOver-friendly empty/error states; contrast scrims behind Now Playing text.
- **Light and dark mode:** adaptive colors, glass materials, and scrims.

**Not included:** local audio file import, equalizer, offline track downloads, podcasts/audiobooks, Auralis accounts/cloud sync, social features, widgets, Siri/Shortcuts, recommendation tuning beyond Audius trending, Spotify audio playback, and a Spicy Lyrics provider (no documented public API; see section 10).

**Note on the reference IPA:** the reference Spotify IPA is a modified Spotify client; it contains no music catalogue, user library, artist data, listener data or lyric files (Spotify serves those from its own servers at runtime). Auralis therefore does not and cannot copy catalogue, artist or listener data out of the IPA. Its music and artist data come from the public Audius API and the public MusicBrainz catalog, the listener's own Spotify data comes from Spotify's official Web API after sign-in, and the lyrics come from the providers above, including the four sources ported from the reference mod's PwEevee tweak.

---

## 4. Tech stack and architecture

- Swift 6 (`SWIFT_VERSION = 6.0`), SwiftUI, MVVM with `@MainActor` view models and stores, async/await.
- AVFoundation (`AVPlayer`, `AVAudioPlayer` for calibration), MediaPlayer, AVKit (`AVRoutePickerView`), CarPlay, CryptoKit (cache keys), Network (`NWPathMonitor`), UIKit only where SwiftUI needs a bridge.
- iOS 17.0 deployment target. iOS 26 APIs are behind `if #available(iOS 26.0, *)`.
- **No third-party dependencies**, no CocoaPods, no SPM packages, no API keys.

```
Auralis/ (repo root or workspace folder)
├── Auralis/
│   ├── App/            App entry, root shell, tabs, routing, app-wide environment
│   ├── Core/
│   │   ├── Models/     Track, Artist, CatalogPlaylist, UserPlaylist, Genre, RepeatMode, palette, Lyrics, LyricsSettings…
│   │   ├── Playback/   PlaybackQueue (pure logic), PlayerStore (playback view model)
│   │   ├── Startup/    StartupCoordinator (real startup steps, progress, timeouts, announcements)
│   │   ├── Stores/     LibraryStore (favorites, playlists, history, follows, searches), LyricsSettingsStore
│   │   └── Utilities/  Persistence, TimeFormat, Haptics, NetworkMonitor, PreviewSupport
│   ├── DesignSystem/
│   │   ├── Theme.swift
│   │   ├── Glass/      GlassSurface, GlassButtonStyles
│   │   └── Components/ GlassCard, GlassCircleButton, ScrubBar, ArtworkView, MosaicArtworkView,
│   │                   DynamicBackground, TrackRow, TrackCard, PlaylistCard, UserPlaylistCard,
│   │                   ArtistMatchCard, ArtistChipCard, SectionHeader, EmptyStateView, ErrorBanner
│   ├── Features/
│   │   ├── ListenNow/  ListenNowView + ListenNowViewModel
│   │   ├── Browse/     BrowseView, GenreDetailView + view models
│   │   ├── Search/     SearchView + SearchViewModel
│   │   ├── Launch/     LaunchSplashView (splash card, segmented progress bar, status)
│   │   ├── Library/    LibraryView, FavoritesView, LocalPlaylistDetailView, PlaylistEditorSheet
│   │   ├── Artist/     ArtistDetailView + view model, ArtistSheet
│   │   ├── Lyrics/     LyricsView, LyricsLineView, LyricsController, SettingsView,
│   │   │               BeatCalibrationView, LyricsCreditsView
│   │   ├── Playlists/  CatalogPlaylistDetailView + view model
│   │   └── NowPlaying/ NowPlayingView, MiniPlayerBar, PlaybackControls, QueueSheet,
│   │                   AddToPlaylistSheet, CreditsSheet
│   ├── Services/
│   │   ├── Audio/      AudioPlaybackService, NowPlayingCoordinator, AirPlayRoutePicker
│   │   ├── Catalog/    AudiusClient, DTOs, mapper, ResponseCache, CatalogError
│   │   ├── Lyrics/     LyricsProvider, LyricsService, LyricsHTTPClient, LyricsCache, LyricsPlaybackClock,
│   │   │               BeatCalibrationEngine, LRCLIBLyricsProvider, AMLLLyricsProvider, LRCMuxLyricsProvider,
│   │   │               SpicyLyricsProvider (extension point), Parsing/{LRCParser, LyricsfileParser, TTMLParser}
│   │   ├── Storage/    ArtworkCache
│   │   └── CarPlay/    CarPlaySceneDelegate + CarPlayCoordinator
│   └── Resources/      Assets.xcassets (icon, launch mark, colors), LaunchScreen.storyboard, PrivacyInfo.xcprivacy
├── AuralisTests/       PlaybackQueueTests, TimeFormatTests, LyricsTests, ArtistRankingTests
├── AuralisUITests/     LaunchScreenUITests
├── Config/Info.plist
├── Auralis.xcodeproj/  project.pbxproj + shared Auralis scheme
├── build_ipa.sh        Unsigned/signed IPA builder
├── ExportOptions.plist Export template for manual signed exports
├── .github/workflows/ios.yml  Workflow copy for when this folder is the repository root
└── README.md
```

At the workspace root, the active workflow is `.github/workflows/auralis-ios.yml` (see section 8).

**Data flow**

- `AppEnvironment.shared` owns one `LibraryStore`, one `PlayerStore`, one `LyricsSettingsStore`, one `StartupCoordinator`, and the shared `AudiusClient`; creation is lightweight and does no disk or audio work. `AuralisApp` injects the observable stores into SwiftUI.
- `PlayerStore` owns a `PlaybackQueue`, delegates audio to `AudioPlaybackService`, metadata/remote commands to `NowPlayingCoordinator`, persists queue/position to `player-state.json`, and publishes the current track, progress, seek revision, palette, and artwork.
- Feature view models call `AudiusClient` (an actor), publish loading/cached/error state, and fall back to disk-cached JSON.
- `LyricsController` checks `LyricsCache` first, then asks `LyricsService` (an actor) to query enabled `LyricsProvider`s in the saved order. `LyricsService` merges by real parsed timing and caches the winner. `LyricsPlaybackClock` drives per-frame highlighting from a `CADisplayLink` anchored to `PlayerStore`; `LyricsSettingsStore` persists style, source order and delays as `lyrics-settings.json` in Application Support.
- `LibraryStore` persists `library.json` in Application Support; artwork and catalog JSON live in `Library/Caches/Auralis`; lyric cache files live in `Caches/Auralis/Lyrics`.
- No analytics, crash reporting, or tracking code exists anywhere in the app.

**Launch screen and startup**

- `LaunchScreen.storyboard` is the static launch screen: `LaunchBackground` (#07080B), centered 320×360 card (#0F1115, 28 pt corners, 1 pt faint border), and the original `LaunchLogo` at the same position as the first SwiftUI frame.
- `AppRootView` shows `LaunchSplashView` as the root until `StartupCoordinator.isFinished`, then cross-fades to `RootView`.
- Real steps: `Loading your library…`, `Loading lyric settings…`, `Restoring your session…`, `Preparing audio engine…`, `Loading cached artwork…`. Progress is completed weight / total weight. No fake steps.
- Each step has a 10 s timeout; the whole run has a 15 s cap. Failures show a short message under the bar and continue with cached/default data. After 5 s, “Taking longer than usual…” appears. The splash stays for at least 600 ms and each status message is held for at least 250 ms.
- Reduce Motion replaces the sweep with a plain fill and fades status text; VoiceOver announcements are throttled to one every 1.2 s and include the percent.
- iOS 26+ adds a Liquid Glass layer over a dark gradient inside the card; iOS 17–25 uses `.ultraThinMaterial` over the solid dark card. Reduce Transparency keeps the solid card.
- Cold-start timing: `StartupCoordinator` logs `Splash visible … ms` and `Startup finished in … ms` and emits an `OSSignposter` interval named `Startup`; `LaunchScreenUITests.testColdStartLaunchTime` uses `XCTApplicationLaunchMetric`.

---

## 5. Full project file tree

```
Auralis/
├── .github/workflows/ios.yml
├── Auralis/
│   ├── App/
│   │   ├── AppEnvironment.swift
│   │   ├── AppRootView.swift
│   │   ├── AppRoute.swift
│   │   ├── AppTab.swift
│   │   ├── AuralisApp.swift
│   │   ├── ClassicTabShell.swift
│   │   ├── GlassTabBar.swift
│   │   ├── LiquidGlassTabShell.swift
│   │   └── RootView.swift
│   ├── Core/
│   │   ├── Models/
│   │   │   ├── Artist.swift
│   │   │   ├── ArtworkPalette.swift
│   │   │   ├── CatalogPlaylist.swift
│   │   │   ├── DiscoverShelf.swift
│   │   │   ├── Genre.swift
│   │   │   ├── Lyrics.swift
│   │   │   ├── LyricsSettings.swift
│   │   │   ├── RepeatMode.swift
│   │   │   ├── Track.swift
│   │   │   └── UserPlaylist.swift
│   │   ├── Playback/
│   │   │   ├── PlaybackQueue.swift
│   │   │   └── PlayerStore.swift
│   │   ├── Startup/
│   │   │   └── StartupCoordinator.swift
│   │   ├── Stores/
│   │   │   ├── LibraryStore.swift
│   │   │   └── LyricsSettingsStore.swift
│   │   └── Utilities/
│   │       ├── Haptics.swift
│   │       ├── NetworkMonitor.swift
│   │       ├── Persistence.swift
│   │       ├── PreviewSupport.swift
│   │       └── TimeFormat.swift
│   ├── DesignSystem/
│   │   ├── Theme.swift
│   │   ├── Glass/
│   │   │   ├── GlassButtonStyles.swift
│   │   │   └── GlassSurface.swift
│   │   └── Components/
│   │       ├── ArtistChipCard.swift
│   │       ├── ArtistMatchCard.swift
│   │       ├── ArtworkView.swift
│   │       ├── DynamicBackground.swift
│   │       ├── EmptyStateView.swift
│   │       ├── ErrorBanner.swift
│   │       ├── GlassCard.swift
│   │       ├── GlassCircleButton.swift
│   │       ├── MosaicArtworkView.swift
│   │       ├── PlaylistCard.swift
│   │       ├── ScrubBar.swift
│   │       ├── SectionHeader.swift
│   │       ├── TrackCard.swift
│   │       ├── TrackRow.swift
│   │       └── UserPlaylistCard.swift
│   ├── Features/
│   │   ├── Artist/
│   │   │   ├── ArtistDetailView.swift
│   │   │   ├── ArtistDetailViewModel.swift
│   │   │   └── ArtistSheet.swift
│   │   ├── Browse/
│   │   │   ├── BrowseView.swift
│   │   │   ├── BrowseViewModel.swift
│   │   │   ├── GenreDetailView.swift
│   │   │   └── GenreDetailViewModel.swift
│   │   ├── Launch/
│   │   │   └── LaunchSplashView.swift
│   │   ├── Library/
│   │   │   ├── FavoritesView.swift
│   │   │   ├── LibraryView.swift
│   │   │   ├── LocalPlaylistDetailView.swift
│   │   │   └── PlaylistEditorSheet.swift
│   │   ├── ListenNow/
│   │   │   ├── ListenNowView.swift
│   │   │   └── ListenNowViewModel.swift
│   │   ├── Lyrics/
│   │   │   ├── BeatCalibrationView.swift
│   │   │   ├── LyricsController.swift
│   │   │   ├── LyricsCreditsView.swift
│   │   │   ├── LyricsLineView.swift
│   │   │   ├── LyricsView.swift
│   │   │   └── SettingsView.swift
│   │   ├── NowPlaying/
│   │   │   ├── AddToPlaylistSheet.swift
│   │   │   ├── CreditsSheet.swift
│   │   │   ├── MiniPlayerBar.swift
│   │   │   ├── NowPlayingView.swift
│   │   │   ├── PlaybackControls.swift
│   │   │   └── QueueSheet.swift
│   │   ├── Playlists/
│   │   │   ├── CatalogPlaylistDetailView.swift
│   │   │   └── CatalogPlaylistDetailViewModel.swift
│   │   └── Search/
│   │       ├── SearchView.swift
│   │       └── SearchViewModel.swift
│   ├── Resources/
│   │   ├── Assets.xcassets/
│   │   │   ├── AccentColor.colorset/Contents.json
│   │   │   ├── AppIcon.appiconset/{AppIcon-1024.png,Contents.json}
│   │   │   ├── Contents.json
│   │   │   ├── LaunchBackground.colorset/Contents.json
│   │   │   └── LaunchLogo.imageset/{Contents.json,LaunchLogo.png,LaunchLogo@2x.png,LaunchLogo@3x.png}
│   │   ├── LaunchScreen.storyboard
│   │   └── PrivacyInfo.xcprivacy
│   └── Services/
│       ├── Audio/
│       │   ├── AirPlayRoutePicker.swift
│       │   ├── AudioPlaybackService.swift
│       │   └── NowPlayingCoordinator.swift
│       ├── CarPlay/CarPlaySceneDelegate.swift
│       ├── Catalog/
│       │   ├── ArtistCatalogService.swift
│       │   ├── AudiusClient.swift
│       │   ├── AudiusDTOs.swift
│       │   ├── AudiusMapper.swift
│       │   ├── CatalogError.swift
│       │   └── ResponseCache.swift
│       ├── Lyrics/
│       │   ├── AMLLLyricsProvider.swift
│       │   ├── BeatCalibrationEngine.swift
│       │   ├── LRCLIBLyricsProvider.swift
│       │   ├── LRCMuxLyricsProvider.swift
│       │   ├── LyricsCache.swift
│       │   ├── LyricsHTTPClient.swift
│       │   ├── LyricsPlaybackClock.swift
│       │   ├── LyricsProvider.swift
│       │   ├── LyricsService.swift
│       │   ├── SpicyLyricsProvider.swift
│       │   └── Parsing/
│       │       ├── LRCParser.swift
│       │       ├── LyricsfileParser.swift
│       │       └── TTMLParser.swift
│       └── Storage/ArtworkCache.swift
├── AuralisTests/
│   ├── ArtistRankingTests.swift
│   ├── LyricsTests.swift
│   ├── PlaybackQueueTests.swift
│   └── TimeFormatTests.swift
├── AuralisUITests/
│   └── LaunchScreenUITests.swift
├── Auralis.xcodeproj/
│   ├── project.pbxproj
│   └── xcshareddata/xcschemes/Auralis.xcscheme
├── Config/Info.plist
├── ExportOptions.plist
├── build_ipa.sh
└── README.md
```

---

## 6. Requirements

- **macOS with Xcode 26 or later** (iOS 26 SDK). The project uses the iOS 26 Liquid Glass APIs, `.tabViewBottomAccessory`, and `.tabBarMinimizeBehavior`; older Xcode/iOS SDKs cannot compile these symbols. The fallback code is runtime availability, not a compile-time alternative for older SDKs.
- Deployment target **iOS 17.0**; Liquid Glass visuals require an **iOS 26** device/simulator. On iOS 17–25 the app uses material glass, the custom floating tab bar, and the floating mini-player.
- No Apple Developer account is needed for the Simulator. A free or paid Apple ID is needed to install on a physical device.
- No API keys, CocoaPods, or package dependencies.

---

## 7. Build, run, and test

### In Xcode

1. Open `Auralis/Auralis.xcodeproj`.
2. Select the **Auralis** target → **Signing & Capabilities**.
3. Pick your **Team** (paid or free personal team). If Xcode says the bundle ID is unavailable, change `PRODUCT_BUNDLE_IDENTIFIER` from `com.example.auralis` to a unique reverse-DNS ID (and matching `com.example.auralis.tests`). Keep the ID stable across re-signs so on-device data is preserved.
4. Choose an iOS 26 simulator/device (or an older simulator to exercise the fallback UI) and press **Run**.
5. `⌘U` runs the unit tests and UI tests: `PlaybackQueueTests` (queue, shuffle, repeat, editing, Codable repair), `TimeFormatTests`, `LyricsTests` (LRC/Lyricsfile/TTML parsing, real-timing quality, merge priority, plain-lyrics fallback, tolerant title and search helpers, cache round-trip, service order, calibration helpers), `ArtistRankingTests` (ranking weights, scoring, MusicBrainz merge, disambiguation, library signals, deduplication), and `LaunchScreenUITests` (splash visible at launch, splash disappears after startup, cold-start launch metric). There are 57 unit test methods and 2 UI test methods.

### From the command line (macOS)

```bash
cd Auralis

# Build for the Simulator
xcodebuild build \
  -project Auralis.xcodeproj \
  -scheme Auralis \
  -destination 'platform=iOS Simulator,name=iPhone 17'

# Run the unit tests (pick an installed iPhone simulator name from
# Xcode > Window > Devices and Simulators, or use -destination 'platform=iOS Simulator,id=<UDID>')
xcodebuild test \
  -project Auralis.xcodeproj \
  -scheme Auralis \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

### Unsigned `.ipa` on macOS (no Apple account needed)

```bash
cd Auralis
./build_ipa.sh
# -> build/Auralis-unsigned.ipa
```

`build_ipa.sh` runs `xcodebuild archive` for `generic/platform=iOS` with signing disabled, copies `Auralis.app` into `Payload/`, zips it to an `.ipa`, and prints the path. The script refuses to run on non-macOS systems and tells you to use the GitHub Actions workflow instead.

### Signed `.ipa` on macOS (paid/team signing)

With your Apple ID signed into Xcode and a team selected, use automatic signing:

```bash
cd Auralis
DEVELOPMENT_TEAM=YOUR_TEAM_ID \
SIGN_IDENTITY="Apple Development: Your Name (TEAMID)" \
EXPORT_METHOD=development \
./build_ipa.sh
# -> build/Auralis-signed.ipa (also build/export/Auralis.ipa)
```

Options:

| Variable | Purpose |
| --- | --- |
| `DEVELOPMENT_TEAM` | Apple Developer team ID. |
| `SIGN_IDENTITY` | Signing identity name shown in Xcode/Keychain. |
| `EXPORT_METHOD` | `development` (default), `ad-hoc`, `app-store-connect`, `release-testing`, or `debugging`. |
| `EXPORT_OPTIONS_PLIST` | Use your own export plist instead of the generated one (copy `ExportOptions.plist` and fill in `teamID`). |
| `BUILD_DIR` | Output directory (default `Auralis/build`). |
| `PROJECT_DIR`, `SCHEME`, `CONFIGURATION` | Override project location, scheme, or configuration. |

The signed branch runs:

1. `xcodebuild archive ... CODE_SIGN_STYLE=Automatic -allowProvisioningUpdates`
2. `xcodebuild -exportArchive -exportOptionsPlist ... -exportPath ... -allowProvisioningUpdates`

Notes:

- `-allowProvisioningUpdates` needs the Apple ID signed into Xcode on that Mac (Xcode → Settings → Accounts) and a paid team for ad hoc/App Store export.
- **Free personal teams** can build and run directly on a registered device from Xcode, but profiles expire after 7 days and many export/distribution routes are unavailable. For free accounts, the simplest path is the unsigned IPA plus AltStore/SideStore/Sideloadly (section 9), or **Product → Archive → Distribute App → Development** inside Xcode if your account allows it.
- **App Store Connect/TestFlight** requires a paid Apple Developer Program membership, an app record with the same bundle ID, and a distribution certificate/profile. The simplest route is Xcode Organizer: **Product → Archive → Distribute App → App Store Connect → Upload**. For headless CI uploads, add your own App Store Connect API key and notarization/upload step; this repository does not store signing secrets.

---

## 8. GitHub Actions workflow

Two copies of the same workflow are included:

- `.github/workflows/auralis-ios.yml` at the workspace root (the active one when this workspace is pushed as a repo)
- `Auralis/.github/workflows/ios.yml` (becomes active if the `Auralis/` folder itself is the repository root)

The existing root `.github/workflows/ios.yml` belongs to the older Liquidify web/Capacitor app and was left untouched.

**Trigger:** push to `main`/`master` or manual **Run workflow**.

**What it does on `macos-latest`:**

1. Prints macOS, Xcode, and iOS SDK versions.
2. Finds the project whether it sits at the repository root or under `Auralis/`.
3. Picks the first available iPhone simulator UDID from `xcrun simctl` and runs `xcodebuild test` for the `Auralis` scheme.
4. Runs `bash <project>/build_ipa.sh` with `BUILD_DIR=$RUNNER_TEMP/auralis-build` to archive unsigned and package `Auralis.ipa`.
5. Verifies the zip contains `Payload/Auralis.app/Auralis`, `Info.plist`, `Assets.car`, and `PrivacyInfo.xcprivacy`.
6. Uploads **`Auralis-unsigned-ipa`** as a run artifact (kept 14 days) and writes download steps into the run summary.

**Download:** Actions → *Auralis iOS IPA* → run → **Artifacts** → `Auralis-unsigned-ipa`. Unzip it to get `Auralis.ipa`. The artifact is **unsigned**; sign it with a sideloading tool before installing on an iPhone.

As of December 2026, `macos-latest` provides macOS 26 and Xcode 26. If GitHub changes the default image or Xcode version, either pin the runner (for example `runs-on: macos-26`) or select Xcode 26 with `sudo xcode-select -s /Applications/Xcode_26.app`.

---

## 9. Installing on an iPhone (AltStore, SideStore, Sideloadly)

You need an unsigned or signed-for-your-device `Auralis.ipa` and a Windows or macOS computer with one of these tools. Free Apple IDs work with all three, with limits listed below.

### Sideloadly (Windows or macOS)

1. Install Sideloadly and connect the iPhone by USB.
2. Drag `Auralis.ipa` into the window.
3. Enter your Apple ID in the **Apple ID** field (an app-specific password may be requested).
4. Press **Start**, then enter the Apple ID password when asked.
5. On the iPhone, trust the developer profile: **Settings → General → VPN & Device Management → Developer App → Trust** (or the Apple ID profile name).

### AltStore (Windows or macOS)

1. Install AltServer, connect the iPhone, and install AltStore onto the phone.
2. On the phone: **My Apps → +**, then choose `Auralis.ipa`.
3. Sign in with the Apple ID that AltServer uses and let it install.
4. Trust the profile if prompted.

### SideStore (no computer needed after setup)

1. Install SideStore on the phone using its one-time pairing-file setup.
2. **My Apps → +** → choose `Auralis.ipa` → sign in with your Apple ID.

### Free Apple ID limits and tips

- Each install **expires after 7 days**. Re-sign weekly with the same tool; keep the same bundle ID so the local library survives.
- At most **3 sideloaded apps** can be active at once (iOS limitation for free accounts).
- The bundle ID `com.example.auralis` is shared by many builds. For device signing, change it to something unique (e.g. `com.yourname.auralis`) before building/signing, then keep it unchanged across re-signs.
- On iOS 16+, turn on **Settings → Privacy & Security → Developer Mode** and reboot if the phone asks for it.
- If installation fails with a signing error, confirm the device is registered to your Apple ID/team and that the IPA has not been modified after signing.

### Installing the script-signed IPA (paid team)

- **Development/ad hoc:** open the `.ipa` with **Xcode → Window → Devices and Simulators → Install App**, or use Apple Configurator. Devices must be registered in the provisioning profile.
- **TestFlight/App Store:** upload the exported build to App Store Connect (Xcode Organizer or Transporter).

---

## 10. Privacy, attribution, and licensing

- **No ads, tracking, analytics, or third-party SDKs.** The app has no ad code, no upsell banners, no analytics calls, no crash reporter, no tracking domains, no SKAdNetwork identifiers, and no Auralis account system. It does not use UserDefaults or other required-reason APIs; `PrivacyInfo.xcprivacy` declares no tracking, no collected data, and no required-reason API usage. App Store privacy answers should be **“Data Not Collected.”** (The optional Spotify import uses the listener's own Spotify sign-in; see below.)
- **Local data.** Favorites, playlists, history, followed artists, recent searches, and queue state stay on the device as JSON files. Artwork and catalog responses are cached locally. Lyric settings are saved as `lyrics-settings.json` in Application Support; found lyrics are cached in `Caches/Auralis/Lyrics` by artist + title + duration.
- **Network.** Requests go to `api.audius.co` and the Audius stream/creator/mirror hosts returned by the API, plus artwork mirror hosts. Artist searches also go to `musicbrainz.org` (public open database, no account or key). Audius and MusicBrainz receive normal request data (such as IP address and the app User-Agent) under their own privacy policies. Audio streams directly from Audius; Auralis does not host or proxy audio.
- **Spotify import requests.** Import is off unless the listener opens it and signs in. Sign-in uses Spotify's accounts page in `ASWebAuthenticationSession` (`accounts.spotify.com`) with OAuth 2.0 PKCE; Auralis never sees the Spotify password and stores no client secret. With the listener's consent, Auralis reads their playlists, Liked Songs and followed artists from `api.spotify.com` and sends song titles to `api.audius.co` to find matches. Tokens stay in memory and disappear when the app closes; only the Client ID is saved. The Access Token is never sent anywhere except Spotify, and Spotify's audio is never played or downloaded.
- **Lyric requests.** Lyric requests go only to `lrclib.net`, `api.amll.dev`, `api.lrcmux.dev`, `lyrics-api.binimum.org` / `lrc.red`, `music.163.com` (NetEase), `krcs.kugou.com` / `lyrics.kugou.com`, and `c.y.qq.com` / `u.y.qq.com` (QQ Music). They send the song title, artist and duration (the `Track` model has no album field, so album is not sent), plus a `User-Agent` that identifies Auralis. Fallback queries may send only the title and artist, a title without qualifiers, or a general title + artist query. No account, device ID, advertising ID, analytics, or ads are involved. The services see normal request data such as IP address under their own policies. Replace the placeholder contact in `LyricsHTTPClient.userAgent` before shipping.
- **Lyric sources and terms.** The credits screen (Settings → Lyrics credits) names every source, license and community contributor link. Auralis does not host lyrics.
  - **LRCLIB** (`lrclib.net`): open community database. Its API terms allow any app, including commercial apps, when the client identifies itself with a User-Agent, caches results and honors `Retry-After`. Rate limits are about 45 requests/minute per IP for generic clients, about 90 with an identifying User-Agent, and about 180 for registered apps. `/api/get` matches duration within ±2 seconds; `/api/search` returns at most 20 results. Lyricsfile 1.0 data is CC0. Auralis credits “Lyrics from LRCLIB”.
  - **AMLL TTML DB** (`github.com/amll-dev/amll-ttml-db`): community TTML database. Its public API docs allow third-party clients (50 requests/second per IP) and ask clients to cache by immutable id/filename. Original data is CC0 1.0; third-party lyrics follow their original terms. Auralis links to the TTML file and lists its GitHub authors.
  - **lrcmux** (`lrcmux.dev`): open-source aggregator (MIT code) with a public instance. Requests must send a User-Agent naming the app and contact; rate limit is 60 requests/minute (10 burst). Data comes from upstream sources such as Deezer, KuGou and YouTube Music. Auralis shows the upstream source name and credits “Lyrics via lrcmux”.
  - **Unison** (`unison.betterlyrics.org`): reviewed and **not used**. Its terms allow API use only by individuals, non-profits, schools, libraries, public bodies, and open-source projects whose full source is public. Auralis is an app, so it does not call Unison.
  - **Spicy Lyrics** (`spicylyrics.org`): reviewed and **not used**. It has no documented public API for third-party apps. Auralis does not call, scrape, or reverse-engineer it. `Services/Lyrics/SpicyLyricsProvider.swift` is a marked extension point only; a provider will be added only if the maintainers grant API access or their terms allow it.
  - **BiniLyrics / lrc.red**, **NetEase Cloud Music**, **KuGou**, **QQ Music**: the lyric sources used by the reference Spotify mod (PwEevee, GPL-3.0). The four Swift providers are new code ported from the mod's source; no binary, asset or data file from any IPA is included. They call the same public web endpoints the mod calls and send only title, artist and duration. Their lyrics remain the property of those services and contributors. They can each be switched off in Settings → Lyric sources; the open databases (LRCLIB, AMLL, lrcmux) remain first in the default order.
- **MusicBrainz artist catalog.** Artist search asks `musicbrainz.org/ws/2/artist/` for the typed artist name (public, no key, no account data). The reply gives the artist name, MBID, relevance score, disambiguation comment, country, type, active years and tags. Auralis sends the User-Agent `Auralis/1.0 (https://github.com/elunex73-ship-it/auralis)` and limits requests to at most one per second, as MusicBrainz asks. Rankings are cached on the device for 24 hours. MusicBrainz data is licensed CC0 / CC BY-NC-SA 3.0 per MusicBrainz; Auralis shows a link to the artist's MusicBrainz page. MusicBrainz is a third-party public source, not affiliated with Auralis, and may change or stop working.
- **Original design and independence.** Auralis, its name, icon, launch mark, glass waveform, screens, and source code are original. No Spotify or other proprietary code, assets, branding, icons, fonts, or trademarks are used. Apple, Spotify, Audius, Spicy Lyrics, LRCLIB, AMLL, lrcmux, and Unison are trademarks or projects of their respective owners. **Auralis is independent and is not affiliated with, endorsed by, or sponsored by Spicy Lyrics or Spotify.**
- **Music and lyric rights.** Tracks are streamed from the public Audius catalog; artists retain rights to their work. Credits & Source in Now Playing shows the catalog source, genre, duration, catalog ID, and a link/share action for the song's Audius page. Lyric text and timings belong to their authors and services. Before publishing or commercializing, review the [Audius API terms](https://docs.audius.org/), the lyric service terms above, and the license/terms of each track and lyric you surface.
- **Name check.** “Auralis” is a working product name; do a trademark/App Store name search before shipping.

---

## 11. Enabling CarPlay (optional, paid account)

CarPlay support is **architecturally ready but disabled by default**, because Apple requires an approved entitlement and it cannot be tested in this environment.

What already exists:

- `Services/CarPlay/CarPlaySceneDelegate.swift` contains `CarPlaySceneDelegate` (`CPTemplateApplicationSceneDelegate`) and `CarPlayCoordinator`. It builds a `CPListTemplate` of Favorites, Recently played, and local Playlists from the shared `AppEnvironment` stores and starts playback in the same `PlayerStore`; the system Now Playing template supplies play/pause/next/previous.
- `CarPlay` is imported and auto-linked; no third-party dependency.

To enable it:

1. **Entitlement.** In the Apple Developer portal, create/choose an App ID using your final bundle ID, enable **CarPlay audio** (request the `com.apple.developer.carplay-audio` entitlement from Apple if it is not offered), and regenerate your provisioning profile. Paid membership is required.
2. **Entitlements file.** Create `Config/Auralis.entitlements` (outside the buildable folder) containing:
   ```xml
   <?xml version="1.0" encoding="UTF-8"?>
   <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
   <plist version="1.0">
   <dict>
       <key>com.apple.developer.carplay-audio</key>
       <true/>
   </dict>
   </plist>
   ```
   In the Auralis target build settings, set `CODE_SIGN_ENTITLEMENTS = Config/Auralis.entitlements`.
3. **Scene manifest.** In `Config/Info.plist`, extend `UIApplicationSceneManifest` with the CarPlay scene role (keep the existing `UIApplicationSupportsMultipleScenes` key):
   ```xml
   <key>UIApplicationSceneManifest</key>
   <dict>
       <key>UIApplicationSupportsMultipleScenes</key>
       <false/>
       <key>UISceneConfigurations</key>
       <dict>
           <key>CPTemplateApplicationSceneSessionRoleApplication</key>
           <array>
               <dict>
                   <key>UISceneConfigurationName</key>
                   <string>CarPlay</string>
                   <key>UISceneDelegateClassName</key>
                   <string>$(PRODUCT_MODULE_NAME).CarPlaySceneDelegate</string>
               </dict>
           </array>
       </dict>
   </dict>
   ```
4. Rebuild with a provisioning profile that includes the entitlement, then test with the CarPlay Simulator or a CarPlay-capable vehicle/head unit.

Notes: the SwiftUI `WindowGroup` continues to host the phone scene; adding only the CarPlay configuration is the intended integration point, but this combination was not device-tested here. If your provisioning setup rejects the scene manifest, verify the role key spelling and that the delegate class name resolves to `Auralis.CarPlaySceneDelegate`.

---

## 12. What was verified, what was not

**Verified in this environment**

- Reference IPA inspection (read-only): bundle identity, Info.plist keys, privacy manifest, extension/framework list, tracking domains, SDK fingerprints.
- Live Audius API checks on 17 Dec 2026: trending tracks/shelves, genre query, track/artist/playlist search, trending playlists, user profile, user tracks/albums, playlist detail and tracks, artwork mirror construction, and stream redirects/range responses (`GET`). `HEAD` on the stream returned 403, so the app uses `GET` via `AVPlayer`.
- Live lyric API checks on 17 Dec 2026: LRCLIB `/api/get` and `/api/search` (including word-synced `lyricsfile`), AMLL search + get (TTML with word timing, translations and `x-bg` background vocals), and lrcmux `/get` (word-timed JSON). Docs and terms pages for LRCLIB, AMLL, lrcmux, Unison and Spicy Lyrics were read; Spicy Lyrics was not called or scraped.
- Live MusicBrainz request on 18 Dec 2026: `GET https://musicbrainz.org/ws/2/artist/?query=artist:"alex g"&fmt=json&limit=5` with the Auralis User-Agent returned HTTP 200. Alex G (US, Person, "American indie singer-songwriter", begin 1993, tags indie rock / lo-fi / indie folk) scored 100 and came first; other namesakes scored lower. The response uses `life-span` and `tags[].name`, as decoded.
- Swift source parsed with tree-sitter (`tree-sitter-swift`): **122 files (117 app + 4 unit test + 1 UI test), 0 syntax errors**; 60 `#Preview` blocks; 59 test methods (57 unit + 2 UI); plist/asset JSON/storyboard/scheme XML validation; pbxproj structure and ID-reference checks; `bash -n build_ipa.sh`; workflow YAML parsed with PyYAML.
- Independent read-only reviews of all source and build files; their findings (missing `Combine` imports, `async let` isolation risks, CI environment-variable bug, `compatibilityVersion`, minor script docs) were fixed.

**Not verified here (no macOS, Xcode, device, or signing identity on this Windows machine)**

- **No `xcodebuild` compile, archive, unit-test run, UI-test run, Simulator run, or real `.ipa` was produced in this environment.** The project, tests, script, and CI workflow are provided but have not been executed on macOS/Xcode 26 yet. Type-checking and runtime behavior are therefore unconfirmed, including all new lyric and launch-screen code and tests.
- **Launch screen and startup were not run or measured.** The static storyboard handoff, first-frame match, Liquid Glass/material card, 30-segment bar, status transitions, failure/slow-hint states, Reduce Motion/Transparency, Dynamic Type, and VoiceOver announcements were not visually inspected or exercised. Cold-start time, splash-visible time (<400 ms target), and main-thread work (<16 ms target) were not measured; the `OSSignposter`/Logger timestamps and `XCTApplicationLaunchMetric` UI test are provided for measurement on macOS/Xcode 26.
- Liquid Glass rendering, matched-geometry transition, tab-bar minimize/accessory behavior, mesh gradients, fallbacks on iOS 17–25, Dynamic Type layouts, VoiceOver order, and Reduce Motion/Transparency behavior were not visually inspected.
- Background audio, lock screen/Control Center metadata and remote commands, AirPlay routing, audio interruptions, and CarPlay were not exercised on hardware.
- CarPlay entitlement/scene setup in section 11 is documented from API structure and has not been tested with an approved provisioning profile or CarPlay device.
- GitHub Actions workflow has not been executed on GitHub. `macos-latest` is assumed to provide macOS 26 + Xcode 26 based on current runner information; if the image changes, pin `macos-26`.
- Signed export (`xcodebuild -exportArchive`, automatic provisioning, App Store Connect upload) was not run. Free-account export behavior varies by Xcode/account; the unsigned + sideload path is the verified-by-design fallback.
- Audius API and stream hosts are third-party services and may change or rate-limit; live samples will age. The API returned mixed album/playlist metadata and creator-node mirrors that can fail independently; the app includes mirror fallbacks and saved-data states but long-term availability is not guaranteed.
- Track licensing, artist rights, and Audius terms for redistribution/commercial use were not reviewed with counsel. “Auralis” name availability was not checked.
- `.tabViewBottomAccessory(isEnabled:content:)` (iOS 26.1+) was not used; the build relies on the iOS 26.0 `tabViewBottomAccessory(content:)` form with conditional content.
- No localization beyond English; no offline downloads, local-file import, equalizer, widgets, Siri, or account sync.

### Unverified lyric APIs and terms

- **No compile or runtime test of lyric code.** The new Swift 6 code (CADisplayLink clock, XMLParser delegate, AVAudioPlayer calibration, SwiftUI `Layout`, full-screen cover environment propagation, `@MainActor` stores) has only been syntax-parsed with tree-sitter. Type-checking, unit tests, and runtime behavior are unconfirmed.
- **Lyric UI was not viewed.** Word/syllable fill and glow, centered flow layout, auto-scroll, background-vocal fade-in, glass top bar, Dynamic Type, Reduce Motion, Reduce Transparency, and VoiceOver line announcements were not inspected on a device or Simulator.
- **Sync and calibration were not measured on hardware.** Display-link interpolation, pause/resume/seek re-anchoring, delay sign, Bluetooth/AirPlay route detection, and tap-to-the-beat accuracy (which includes human reaction time) are untested. The calibration click loop and `AVAudioPlayer.currentTime` phase measurement are unverified on real audio routes.
- **Lyric coverage fallbacks were not tested against live services.** The new tolerant LRCLIB queries, lrcmux/BiniLyrics duration-free retries, NetEase/KuGou/QQ Music fallback queries, `sameTitle`/`coreTitle` helpers and plain-lyrics-with-failures merge are unit tested with synthetic data only. Real mainstream songs may still have no lyrics or may match a different version (for example a cover or remix); none of the fallback queries were run against the live lyric APIs.
- **LRCLIB terms and API details** were read on 17 Dec 2026 and probed with a few live requests. Rate limits, `/api/get` duration tolerance, `/api/search` result cap, error codes, and the draft Lyricsfile 1.0 format may change. The parser supports only a subset of Lyricsfile (version 1.0, metadata fields, timed lines/words, single/double-quoted scalars); anchors, aliases, multi-line scalars, flow sequences, and other fields are not supported. LRCLIB's exact attribution wording was not confirmed with the maintainers; the app credits LRCLIB and links its homepage.
- **AMLL TTML DB terms and API details** were read from public docs and probed live. The `raw-lyrics/<filename>` GitHub link path is assumed and was not verified live. The TTML parser supports Word/Line timing, timed spans, syllable grouping, `x-bg` background vocals, `x-translation`/`x-roman` skipping, and author metadata; other TTML features (agents/duets, ruby, nested timing modes, other metadata) are not fully supported or tested against many real files. The 50 requests/second limit and cache-by-id guidance were not stress-tested. Attribution rules were interpreted as linking the TTML file/repo and showing author metadata; no written confirmation from AMLL maintainers was obtained.
- **lrcmux terms and API details** were read from public docs and probed with one live request. The public instance's availability, 60 requests/minute and 10-burst limits, `Retry-After` headers, duration matching, optional fields, and upstream data licensing (Deezer, KuGou, YouTube Music) were not independently verified. Attribution is not explicitly required by the docs read, but Auralis credits lrcmux and shows the upstream source name.
- **Unison** was excluded based on its terms as read on 17 Dec 2026 (individuals, non-profits, schools/libraries/public bodies, and open-source projects only). Those terms may change; no Unison provider exists.
- **Spicy Lyrics** has no documented public API for third-party apps. No access was requested and no maintainer terms were obtained. The app does not call, scrape, or reverse-engineer it; the extension point is documentation only.
- **Provider matching and merge behavior** are unit-tested only with synthetic data. Real-world matching for remixes, live versions, duplicate titles, and tracks without duration may pick a different version; `Track` has no album or ISRC, so matching uses title, artist and duration only. Network integration, rate-limit recovery, and offline cache behavior were not run end to end.
- **Cache durability.** Lyric files live in the system Caches directory, which iOS may purge under storage pressure, so offline repeat play is best-effort and not guaranteed. Cache keys use normalized artist + title + rounded duration; no eviction UI or encryption exists.
- **Privacy and legal review.** Requests send only title, artist and duration plus the app User-Agent, but services still see IP address and request metadata under their own policies. The placeholder User-Agent contact (`auralis@example.com`) must be replaced. No lawyer reviewed the lyric service terms, attribution, or data-use rules.
