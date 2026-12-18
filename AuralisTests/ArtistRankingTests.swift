import XCTest
@testable import Auralis

final class ArtistRankingTests: XCTestCase {

    func testWeightsAddUpToOne() {
        let total = ArtistRankingWeights.musicBrainzRelevance
            + ArtistRankingWeights.musicBrainzIdentity
            + ArtistRankingWeights.searchOrder
            + ArtistRankingWeights.libraryAffinity
            + ArtistRankingWeights.catalogDepth
        XCTAssertEqual(total, 1.0, accuracy: 0.0001)
    }

    func testScorerPrefersKnownMusicBrainzArtistOverUnknownCatalogAccount() {
        let known = ArtistRankingScorer.Signals(
            musicBrainzScore: 100,
            hasMBID: true,
            hasDisambiguation: true,
            searchOrder: 1,
            libraryAffinity: 0,
            catalogDepth: 0
        )
        let unknown = ArtistRankingScorer.Signals(
            musicBrainzScore: nil,
            hasMBID: false,
            hasDisambiguation: false,
            searchOrder: 1,
            libraryAffinity: 0,
            catalogDepth: 0.8
        )
        XCTAssertGreaterThan(ArtistRankingScorer.score(known), ArtistRankingScorer.score(unknown))
    }

    func testLibraryAffinityRaisesScore() {
        let base = ArtistRankingScorer.Signals(musicBrainzScore: 80, hasMBID: true)
        let followed = ArtistRankingScorer.Signals(
            musicBrainzScore: 80,
            hasMBID: true,
            libraryAffinity: 1
        )
        XCTAssertGreaterThan(ArtistRankingScorer.score(followed), ArtistRankingScorer.score(base))
    }

    func testCatalogDepthScalesWithFollowersAndTracks() {
        XCTAssertEqual(ArtistRankingScorer.catalogDepth(followers: nil, trackCount: nil), 0)
        let small = ArtistRankingScorer.catalogDepth(followers: 10, trackCount: 1)
        let large = ArtistRankingScorer.catalogDepth(followers: 200_000, trackCount: 40)
        XCTAssertGreaterThan(large, small)
        XCTAssertLessThanOrEqual(large, 1)
    }

    func testAlexGRankingShowsBestMatchWithDisambiguation() {
        let catalogMatch = Artist(
            id: "audius-1",
            name: "Alex G",
            handle: "alexg",
            avatarURLs: [],
            bannerURLs: [],
            bio: nil,
            followerCount: 120,
            trackCount: 3,
            permalink: nil
        )
        let unrelated = Artist(
            id: "audius-2",
            name: "Random Producer",
            handle: nil,
            avatarURLs: [],
            bannerURLs: [],
            bio: nil,
            followerCount: 99_999,
            trackCount: 100,
            permalink: nil
        )
        let musicBrainz = [
            mbArtist(
                id: "mbid-alex-g",
                name: "Alex G",
                score: 100,
                country: "US",
                disambiguation: "American singer",
                begin: "2014",
                tags: ["indie rock"]
            ),
            mbArtist(
                id: "mbid-alex-goot",
                name: "Alex Goot",
                score: 70,
                country: "US",
                disambiguation: "American singer-songwriter",
                begin: "2005"
            )
        ]

        let ranking = ArtistCatalogService.buildRanking(
            query: "alex g",
            audius: [unrelated, catalogMatch],
            musicBrainz: musicBrainz,
            signals: LibraryArtistSignals(),
            limit: 5
        )

        let best = ranking.bestMatch
        XCTAssertEqual(best?.displayName, "Alex G")
        XCTAssertEqual(best?.musicBrainzID, "mbid-alex-g")
        XCTAssertEqual(best?.isExternalProfile, false)
        XCTAssertEqual(best?.id, "audius-1")
        XCTAssertEqual(best?.disambiguationLine, "American singer · United States · 2014–present · indie rock")
        XCTAssertFalse(ranking.others.contains { $0.displayName == "Random Producer" })
        XCTAssertTrue(ranking.others.contains { $0.displayName == "Alex Goot" })
    }

    func testExternalMusicBrainzArtistGetsRankedProfile() {
        let musicBrainz = [
            mbArtist(
                id: "mbid-x",
                name: "Alex G",
                score: 100,
                country: "US",
                disambiguation: "American singer",
                begin: "2014",
                end: "2020"
            )
        ]
        let ranking = ArtistCatalogService.buildRanking(
            query: "alex g",
            audius: [],
            musicBrainz: musicBrainz,
            signals: LibraryArtistSignals(),
            limit: 5
        )
        let best = ranking.bestMatch
        XCTAssertEqual(best?.id, "rank:mbid-x")
        XCTAssertEqual(best?.isExternalProfile, true)
        XCTAssertEqual(best?.lifeSpan, "2014–2020")
        XCTAssertEqual(best?.permalink?.host, "musicbrainz.org")
    }

    func testLowRelevanceMusicBrainzResultsAreDropped() {
        let musicBrainz = [
            mbArtist(id: "mbid-low", name: "Alex G", score: 20)
        ]
        let ranking = ArtistCatalogService.buildRanking(
            query: "alex g",
            audius: [],
            musicBrainz: musicBrainz,
            signals: LibraryArtistSignals(),
            limit: 5
        )
        XCTAssertNil(ranking.bestMatch)
        XCTAssertTrue(ranking.others.isEmpty)
    }

    func testLibrarySignalsScoreFollowedArtistsHighest() {
        var signals = LibraryArtistSignals()
        signals.followedNames.insert(LyricsMatch.key("Alex G"))
        XCTAssertEqual(signals.score(for: "Alex G"), 1.0, accuracy: 0.0001)
        XCTAssertEqual(signals.score(for: "Someone Else"), 0)
    }

    func testOrderedArtistsRemovesDuplicatesAndRespectsLimit() {
        let first = Artist(
            id: "a",
            name: "Alex G",
            handle: nil,
            avatarURLs: [],
            bannerURLs: [],
            bio: nil,
            followerCount: nil,
            trackCount: nil,
            permalink: nil
        )
        let duplicate = Artist(
            id: "b",
            name: "alex g",
            handle: nil,
            avatarURLs: [],
            bannerURLs: [],
            bio: nil,
            followerCount: nil,
            trackCount: nil,
            permalink: nil
        )
        let ranking = ArtistSearchRanking(bestMatch: first, others: [duplicate, PreviewData.artist], isFromCache: false)
        let ordered = SearchViewModel.orderedArtists(from: ranking, limit: 10)
        XCTAssertEqual(ordered.count, 2)
        XCTAssertEqual(ordered.first?.id, "a")
    }

    // MARK: - Helpers

    private func mbArtist(
        id: String?,
        name: String,
        score: Int?,
        country: String? = nil,
        disambiguation: String? = nil,
        begin: String? = nil,
        end: String? = nil,
        tags: [String] = []
    ) -> ArtistCatalogService.MBArtist {
        ArtistCatalogService.MBArtist(
            id: id,
            name: name,
            score: score,
            country: country,
            type: "Person",
            disambiguation: disambiguation,
            lifeSpan: (begin == nil && end == nil) ? nil : .init(begin: begin, end: end),
            tags: tags.isEmpty ? nil : tags.map { .init(name: $0) },
            genres: nil
        )
    }
}
