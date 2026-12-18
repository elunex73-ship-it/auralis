import XCTest
@testable import Auralis

final class LyricsTests: XCTestCase {

    // MARK: - LRC

    func testLRCParsesTimedLinesAndDerivesEnds() {
        let lrc = """
        [ar:Test Artist]
        [00:01.00]First line
        [00:03.50]Second line
        [00:05.00]
        [00:07.25]Third line
        """

        let lines = LRCParser.parse(lrc, duration: 10)
        XCTAssertEqual(lines.map(\.text), ["First line", "Second line", "Third line"])
        XCTAssertEqual(lines[0].startTime, 1.0, accuracy: 0.001)
        XCTAssertEqual(lines[0].endTime, 3.5, accuracy: 0.001)
        XCTAssertEqual(lines[1].endTime, 5.0, accuracy: 0.001)
        XCTAssertEqual(lines[2].startTime, 7.25, accuracy: 0.001)
        XCTAssertEqual(lines[2].endTime, 10.0, accuracy: 0.001)
        XCTAssertFalse(lines.contains { $0.hasWordTiming })
    }

    func testLRCRejectsTextWithoutRealTimestamps() {
        let lrc = """
        [ar:Test Artist]
        [ti:Test Song]
        This line has no timestamp
        [00:xx]Broken timestamp
        """
        XCTAssertTrue(LRCParser.parse(lrc).isEmpty)
        XCTAssertNil(LRCParser.parseTimestampTag("not a time"))
    }

    func testLRCTimestampFormats() {
        XCTAssertEqual(LRCParser.parseTimestampTag("01:02.50") ?? 0, 62.5, accuracy: 0.0001)
        XCTAssertEqual(LRCParser.parseTimestampTag("1:02:03.5") ?? 0, 3723.5, accuracy: 0.0001)
        XCTAssertEqual(LRCParser.parseTimestampTag("00:12:34") ?? 0, 12.34, accuracy: 0.0001)
        XCTAssertEqual(LRCParser.parseTimestampTag("00:00.123") ?? 0, 0.123, accuracy: 0.0001)
    }

    // MARK: - Lyricsfile

    func testLyricsfileParsesWordsEscapesAndDerivesEnds() {
        let yaml = """
        version: '1.0'
        metadata:
          title: 'Test Song'
          artist: 'Test Artist'
          instrumental: false
          language: en
        lines:
        - text: 'I''ve been waiting'
          start_ms: 1000
          end_ms: 3000
          words:
          - text: 'I''ve '
            start_ms: 1000
          - text: 'been '
            start_ms: 1400
          - text: 'waiting'
            start_ms: 1800
            end_ms: 2800
        - text: "Second line"
          start_ms: 3200
          end_ms: 5000
        plain: |
          I've been waiting
          Second line
        """

        let result = LyricsfileParser.parse(yaml, duration: 10)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.lines.count, 2)
        XCTAssertEqual(result?.language, "en")

        let first = result?.lines[0]
        XCTAssertEqual(first?.text, "I've been waiting")
        XCTAssertEqual(first?.startTime ?? 0, 1.0, accuracy: 0.001)
        XCTAssertEqual(first?.endTime ?? 0, 3.0, accuracy: 0.001)
        XCTAssertEqual(first?.words.map(\.text), ["I've", "been", "waiting"])
        XCTAssertEqual(first?.words[0].startTime ?? 0, 1.0, accuracy: 0.001)
        XCTAssertEqual(first?.words[0].endTime ?? 0, 1.4, accuracy: 0.001)
        XCTAssertEqual(first?.words[2].endTime ?? 0, 2.8, accuracy: 0.001)

        let second = result?.lines[1]
        XCTAssertEqual(second?.text, "Second line")
        XCTAssertEqual(second?.startTime ?? 0, 3.2, accuracy: 0.001)
        XCTAssertTrue(second?.words.isEmpty ?? false)
    }

    func testLyricsfileInstrumentalAndVersionCheck() {
        let instrumental = """
        version: '1.0'
        metadata:
          instrumental: true
        lines: []
        """
        let parsed = LyricsfileParser.parse(instrumental)
        XCTAssertEqual(parsed?.isInstrumental, true)
        XCTAssertTrue(parsed?.lines.isEmpty ?? false)

        let wrongVersion = """
        version: '2.0'
        lines:
        - text: 'Hello'
          start_ms: 0
          end_ms: 1000
        """
        XCTAssertNil(LyricsfileParser.parse(wrongVersion))
    }

    // MARK: - TTML

    private let wordTTML = """
    <tt xmlns="http://www.w3.org/ns/ttml" xmlns:ttm="http://www.w3.org/ns/ttml#metadata" xmlns:itunes="http://music.apple.com/lyric-ttml-internal" itunes:timing="Word" xml:lang="en">
    <head><metadata><amll:meta xmlns:amll="http://www.example.com/ns/amll" key="ttmlAuthorGithubLogin" value="Alice"/></metadata></head>
    <body><div>
    <p begin="1.0" end="3.0"><span begin="1.0" end="1.3">I</span> <span begin="1.4" end="1.8">pro</span><span begin="1.8" end="2.2">mise</span> <span begin="2.3" end="2.9">you</span><span ttm:role="x-translation" xml:lang="fr">Je promets</span><span ttm:role="x-bg" begin="2.0" end="3.0"><span begin="2.0" end="2.4">(Ooh,</span> <span begin="2.5" end="2.9">yeah)</span></span></p>
    <p begin="3.5" end="5.0"><span begin="3.5" end="3.8">Next</span> <span begin="3.9" end="4.5">line</span></p>
    </div></body></tt>
    """

    func testTTMLParsesWordsSyllablesBackgroundAndAuthors() {
        let parsed = TTMLParser.parse(wordTTML)
        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?.lines.count, 2)
        XCTAssertEqual(parsed?.language, "en")
        XCTAssertEqual(parsed?.authorLogins, ["Alice"])

        let first = parsed?.lines[0]
        XCTAssertEqual(first?.text, "I promise you")
        XCTAssertEqual(first?.startTime ?? 0, 1.0, accuracy: 0.001)
        XCTAssertEqual(first?.endTime ?? 0, 3.0, accuracy: 0.001)
        XCTAssertEqual(first?.words.map(\.text), ["I", "promise", "you"])
        XCTAssertEqual(first?.words[1].syllables?.map(\.text), ["pro", "mise"])
        XCTAssertEqual(first?.words[1].startTime ?? 0, 1.4, accuracy: 0.001)
        XCTAssertEqual(first?.words[1].endTime ?? 0, 2.2, accuracy: 0.001)

        XCTAssertEqual(first?.backgroundLines.count, 1)
        XCTAssertEqual(first?.backgroundLines[0].text, "(Ooh, yeah)")
        XCTAssertEqual(first?.backgroundLines[0].startTime ?? 0, 2.0, accuracy: 0.001)
        XCTAssertEqual(first?.backgroundLines[0].endTime ?? 0, 3.0, accuracy: 0.001)
        XCTAssertEqual(first?.backgroundLines[0].words.map(\.text), ["(Ooh,", "yeah)"])

        let second = parsed?.lines[1]
        XCTAssertEqual(second?.text, "Next line")
        XCTAssertEqual(second?.words.map(\.text), ["Next", "line"])
    }

    func testTTMLLineModeHasNoWordTiming() {
        let lineXML = wordTTML.replacingOccurrences(
            of: "itunes:timing=\"Word\"",
            with: "itunes:timing=\"Line\""
        )
        let parsed = TTMLParser.parse(lineXML)
        XCTAssertNotNil(parsed)
        let first = parsed?.lines[0]
        XCTAssertEqual(first?.text, "I promise you")
        XCTAssertTrue(first?.words.isEmpty ?? false)
        XCTAssertEqual(first?.backgroundLines.count, 1)
        XCTAssertTrue(first?.backgroundLines[0].words.isEmpty ?? false)
    }

    func testTTMLTimeFormats() {
        XCTAssertEqual(TTMLTime.parse("0.115") ?? 0, 0.115, accuracy: 0.0001)
        XCTAssertEqual(TTMLTime.parse("3:04.275") ?? 0, 184.275, accuracy: 0.0001)
        XCTAssertEqual(TTMLTime.parse("00:02:35.500") ?? 0, 155.5, accuracy: 0.0001)
        XCTAssertEqual(TTMLTime.parse("12.3s") ?? 0, 12.3, accuracy: 0.0001)
        XCTAssertNil(TTMLTime.parse("not a time"))
        XCTAssertNil(TTMLTime.parse(nil))
    }

    // MARK: - Quality and model

    func testSyncQualityComesFromRealTimestamps() {
        let wordLine = LyricsLine(
            text: "Hello",
            startTime: 0,
            endTime: 1,
            words: [LyricsWord(text: "Hello", startTime: 0, endTime: 0.8)]
        )
        let lineOnly = LyricsLine(text: "Hello", startTime: 0, endTime: 1)
        let untimed = LyricsLine(text: "Hello", startTime: 0, endTime: 0)

        XCTAssertEqual(makeLyrics(lines: [wordLine]).syncQuality, .word)
        XCTAssertEqual(makeLyrics(lines: [lineOnly]).syncQuality, .line)
        XCTAssertEqual(makeLyrics(lines: [untimed]).syncQuality, .unsynced)
        XCTAssertFalse(makeLyrics(lines: [untimed]).hasRealTiming)

        let instrumental = makeLyrics(lines: [], isInstrumental: true)
        XCTAssertTrue(instrumental.isInstrumental)
        XCTAssertFalse(instrumental.hasRealTiming)
        XCTAssertEqual(instrumental.syncQuality, .unsynced)
    }

    func testActiveLineIndexUsesMostRecentStartedLine() {
        let lyrics = makeLyrics(lines: [
            LyricsLine(text: "One", startTime: 1, endTime: 2),
            LyricsLine(text: "Two", startTime: 3, endTime: 4),
            LyricsLine(text: "Three", startTime: 5, endTime: 6)
        ])
        XCTAssertNil(lyrics.activeLineIndex(at: 0.5))
        XCTAssertEqual(lyrics.activeLineIndex(at: 1.0), 0)
        XCTAssertEqual(lyrics.activeLineIndex(at: 2.5), 0)
        XCTAssertEqual(lyrics.activeLineIndex(at: 3.1), 1)
        XCTAssertEqual(lyrics.activeLineIndex(at: 9.0), 2)

        let unsynced = makeLyrics(lines: [LyricsLine(text: "Plain", startTime: 0, endTime: 0)])
        XCTAssertNil(unsynced.activeLineIndex(at: 1.0))
    }

    // MARK: - Merger

    func testMergerPrefersWordThenLineThenInstrumentalThenUnsynced() {
        let word = makeLyrics(
            lines: [
                LyricsLine(
                    text: "Word",
                    startTime: 0,
                    endTime: 1,
                    words: [LyricsWord(text: "Word", startTime: 0, endTime: 0.8)]
                )
            ],
            providerID: .amll
        )
        let line = makeLyrics(
            lines: [LyricsLine(text: "Line", startTime: 0, endTime: 1)],
            providerID: .lrclib
        )
        let instrumental = makeLyrics(lines: [], isInstrumental: true, providerID: .lrclib)
        let unsynced = makeLyrics(
            lines: [LyricsLine(text: "Plain", startTime: 0, endTime: 0)],
            providerID: .lrcmux
        )

        assertMerged(
            LyricsMerger.merge(
                [
                    LyricsMergeCandidate(providerID: .lrclib, lyrics: line),
                    LyricsMergeCandidate(providerID: .amll, lyrics: word)
                ],
                failures: []
            ),
            provider: .amll
        )

        assertMerged(
            LyricsMerger.merge(
                [
                    LyricsMergeCandidate(providerID: .lrcmux, lyrics: unsynced),
                    LyricsMergeCandidate(providerID: .lrclib, lyrics: instrumental),
                    LyricsMergeCandidate(providerID: .amll, lyrics: line)
                ],
                failures: []
            ),
            provider: .amll
        )

        assertMerged(
            LyricsMerger.merge(
                [
                    LyricsMergeCandidate(providerID: .lrcmux, lyrics: unsynced),
                    LyricsMergeCandidate(providerID: .lrclib, lyrics: instrumental)
                ],
                failures: []
            ),
            provider: .lrclib
        )

        assertMerged(
            LyricsMerger.merge(
                [LyricsMergeCandidate(providerID: .lrcmux, lyrics: unsynced)],
                failures: []
            ),
            provider: .lrcmux
        )
    }

    func testMergerTieUsesProviderOrder() {
        let first = makeLyrics(
            lines: [LyricsLine(text: "First", startTime: 0, endTime: 1)],
            providerID: .lrclib
        )
        let second = makeLyrics(
            lines: [LyricsLine(text: "Second", startTime: 0, endTime: 1)],
            providerID: .amll
        )
        assertMerged(
            LyricsMerger.merge(
                [
                    LyricsMergeCandidate(providerID: .lrclib, lyrics: first),
                    LyricsMergeCandidate(providerID: .amll, lyrics: second)
                ],
                failures: []
            ),
            provider: .lrclib
        )
        assertMerged(
            LyricsMerger.merge(
                [
                    LyricsMergeCandidate(providerID: .amll, lyrics: second),
                    LyricsMergeCandidate(providerID: .lrclib, lyrics: first)
                ],
                failures: []
            ),
            provider: .amll
        )
    }

    func testMergerReturnsUnsyncedTextWhenOtherProvidersFail() {
        let unsynced = makeLyrics(
            lines: [LyricsLine(text: "Plain", startTime: 0, endTime: 0)],
            providerID: .lrcmux
        )
        let outcome = LyricsMerger.merge(
            [LyricsMergeCandidate(providerID: .lrcmux, lyrics: unsynced)],
            failures: [.network]
        )
        guard case .lyrics(let lyrics) = outcome else {
            XCTFail("Expected plain lyrics instead of a failure.")
            return
        }
        XCTAssertEqual(lyrics.lines.first?.text, "Plain")
        XCTAssertEqual(lyrics.syncQuality, .unsynced)

        let failed = LyricsMerger.merge([], failures: [.offline])
        guard case .failure(let error) = failed else {
            XCTFail("Expected a failure when no provider returned lyrics.")
            return
        }
        XCTAssertEqual(error, .offline)
    }

    // MARK: - Coverage helpers

    func testCoreTitleStripsQualifiers() {
        XCTAssertEqual(LyricsMatch.coreTitle("Blinding Lights (Radio Edit)"), "Blinding Lights")
        XCTAssertEqual(LyricsMatch.coreTitle("Song - Remastered 2011"), "Song")
        XCTAssertEqual(LyricsMatch.coreTitle("(Intro)"), "(Intro)")
        XCTAssertEqual(LyricsMatch.coreTitle("Plain Title"), "Plain Title")
    }

    func testSameTitleMatchesTitlesWithQualifiers() {
        XCTAssertTrue(LyricsMatch.sameTitle("Blinding Lights (Radio Edit)", "Blinding Lights"))
        XCTAssertTrue(LyricsMatch.sameTitle("Song - Remastered", "Song"))
        XCTAssertFalse(LyricsMatch.sameTitle("Completely Different", "Blinding Lights"))
    }

    func testLRCLIBSearchAttemptsIncludeTolerances() {
        let track = makeTrack(
            title: "Blinding Lights (Radio Edit)",
            artist: "The Weeknd feat. X",
            duration: 200
        )
        let attempts = LRCLIBLyricsProvider.searchAttempts(for: track)
        XCTAssertTrue(attempts.contains { $0.trackName == "Blinding Lights" && $0.artistName == "The Weeknd feat. X" })
        XCTAssertTrue(attempts.contains { $0.q == "Blinding Lights (Radio Edit) The Weeknd" })
        XCTAssertTrue(attempts.contains { $0.q == "Blinding Lights The Weeknd" })
        XCTAssertGreaterThanOrEqual(attempts.count, 4)
    }

    func testLRCLIBBestCandidatePrefersTimedLyrics() {
        let word = makeLyrics(
            lines: [
                LyricsLine(
                    text: "W",
                    startTime: 0,
                    endTime: 1,
                    words: [LyricsWord(text: "W", startTime: 0, endTime: 0.8)]
                )
            ],
            providerID: .lrclib
        )
        let plain = makeLyrics(
            lines: [LyricsLine(text: "P", startTime: 0, endTime: 0)],
            providerID: .lrclib
        )
        let best = LRCLIBLyricsProvider.bestCandidate([plain, word], targetDuration: 200)
        XCTAssertEqual(best?.syncQuality, .word)
        XCTAssertEqual(LRCLIBLyricsProvider.bestCandidate([plain], targetDuration: 200)?.syncQuality, .unsynced)
        XCTAssertNil(LRCLIBLyricsProvider.bestCandidate([], targetDuration: 200))
    }

    func testDominantFailurePrefersOfflineThenLongestRateLimit() {
        XCTAssertEqual(
            LyricsMerger.dominantFailure([.network, .offline, .rateLimited(retryAfter: 10)]),
            .offline
        )
        XCTAssertEqual(
            LyricsMerger.dominantFailure([.rateLimited(retryAfter: 5), .rateLimited(retryAfter: 30)]),
            .rateLimited(retryAfter: 30)
        )
        XCTAssertEqual(
            LyricsMerger.dominantFailure([.notFound, .network]),
            .network
        )
        XCTAssertNil(LyricsMerger.dominantFailure([.notFound]))
    }

    // MARK: - Cache

    func testCacheKeyNormalizesArtistTitleAndDuration() {
        let first = LyricsCacheKey(
            artist: "  Rick   Astley ",
            title: "Never  Gonna Give You Up",
            durationSeconds: 213
        )
        let second = LyricsCacheKey(
            artist: "rick astley",
            title: "never gonna give you up",
            durationSeconds: 213
        )
        let otherDuration = LyricsCacheKey(
            artist: "Rick Astley",
            title: "Never Gonna Give You Up",
            durationSeconds: 214
        )

        XCTAssertEqual(first, second)
        XCTAssertEqual(first.fileName, second.fileName)
        XCTAssertNotEqual(first.fileName, otherDuration.fileName)
        XCTAssertTrue(first.fileName.hasSuffix(".json"))
    }

    func testCacheRoundTrip() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("auralis-lyrics-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let cache = LyricsCache(directory: directory)
        let track = makeTrack()
        let lyrics = makeLyrics(
            lines: [LyricsLine(text: "Hello", startTime: 1, endTime: 2)],
            providerID: .lrclib
        )

        await cache.save(lyrics, for: track)
        let loaded = await cache.load(for: track)
        XCTAssertEqual(loaded?.lines.first?.text, "Hello")
        XCTAssertEqual(loaded?.source.providerID, .lrclib)
        XCTAssertEqual(loaded?.syncQuality, .line)

        await cache.remove(for: track)
        let removed = await cache.load(for: track)
        XCTAssertNil(removed)
    }

    // MARK: - Service

    func testServiceStopsAtWordSyncAndCachesWinner() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("auralis-service-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let line = makeLyrics(
            lines: [LyricsLine(text: "Line", startTime: 0, endTime: 1)],
            providerID: .lrclib
        )
        let word = makeLyrics(
            lines: [
                LyricsLine(
                    text: "Word",
                    startTime: 0,
                    endTime: 1,
                    words: [LyricsWord(text: "Word", startTime: 0, endTime: 0.8)]
                )
            ],
            providerID: .amll
        )
        let providers: [any LyricsProvider] = [
            StubLyricsProvider(id: .lrclib, result: .success(line)),
            StubLyricsProvider(id: .amll, result: .success(word)),
            StubLyricsProvider(id: .lrcmux, result: .failure(.network))
        ]
        let service = LyricsService(providers: providers, cache: LyricsCache(directory: directory))
        let track = makeTrack()

        let result = try await service.fetchLyrics(for: track, providerIDs: [.lrclib, .amll, .lrcmux])
        XCTAssertEqual(result.source.providerID, .amll)
        XCTAssertEqual(result.syncQuality, .word)

        let cached = await service.cachedLyrics(for: track)
        XCTAssertEqual(cached?.source.providerID, .amll)

        // A second call returns the cached result without asking providers.
        let second = try await service.fetchLyrics(for: track, providerIDs: [.lrclib, .amll, .lrcmux])
        XCTAssertEqual(second.source.providerID, .amll)
    }

    func testServiceReturnsLineWhenLaterProviderFails() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("auralis-service-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let line = makeLyrics(
            lines: [LyricsLine(text: "Line", startTime: 0, endTime: 1)],
            providerID: .lrclib
        )
        let providers: [any LyricsProvider] = [
            StubLyricsProvider(id: .lrclib, result: .success(line)),
            StubLyricsProvider(id: .amll, result: .failure(.offline))
        ]
        let service = LyricsService(providers: providers, cache: LyricsCache(directory: directory))
        let result = try await service.fetchLyrics(for: makeTrack(), providerIDs: [.lrclib, .amll])
        XCTAssertEqual(result.source.providerID, .lrclib)
        XCTAssertEqual(result.syncQuality, .line)
    }

    // MARK: - Beat calibration

    func testBeatCalibrationNormalizesPhase() {
        XCTAssertEqual(BeatCalibrationEngine.normalizedDelta(forPhase: 0.25), 0.25, accuracy: 0.0001)
        XCTAssertEqual(BeatCalibrationEngine.normalizedDelta(forPhase: 0.9), -0.1, accuracy: 0.0001)
        XCTAssertEqual(BeatCalibrationEngine.normalizedDelta(forPhase: 1.1), 0.1, accuracy: 0.0001)
        XCTAssertEqual(BeatCalibrationEngine.normalizedDelta(forPhase: 0.0), 0.0, accuracy: 0.0001)
    }

    func testBeatCalibrationTrimmedMean() {
        let mean = BeatCalibrationEngine.trimmedMean([0.1, 0.1, 0.1, 0.1, 0.9])
        XCTAssertEqual(mean ?? 0, 0.1, accuracy: 0.0001)
        let median = BeatCalibrationEngine.trimmedMean([0.0, 0.2, 0.9])
        XCTAssertEqual(median ?? 0, 0.2, accuracy: 0.0001)
        XCTAssertNil(BeatCalibrationEngine.trimmedMean([]))
    }

    func testBeatCalibrationWAVHeaderAndSize() {
        let wav = BeatCalibrationEngine.makeClickLoopWAV(sampleRate: 8000, duration: 0.5)
        XCTAssertEqual(String(data: wav.prefix(4), encoding: .ascii), "RIFF")
        XCTAssertEqual(String(data: wav.subdata(in: 8..<12), encoding: .ascii), "WAVE")
        XCTAssertEqual(wav.count, 44 + 4000 * 2)
    }

    // MARK: - Helpers

    private func makeTrack(
        title: String = "Never Gonna Give You Up",
        artist: String = "Rick Astley",
        duration: TimeInterval = 213
    ) -> Track {
        Track(
            id: "test-track",
            title: title,
            artistID: "test-artist",
            artistName: artist,
            artistHandle: nil,
            artistAvatarURLs: [],
            artworkURLs: [],
            duration: duration,
            genre: nil,
            permalink: nil,
            streamURL: URL(string: "https://example.com/stream")!
        )
    }

    private func makeLyrics(
        lines: [LyricsLine],
        isInstrumental: Bool = false,
        providerID: LyricsProviderID = .lrclib
    ) -> Lyrics {
        Lyrics(
            trackTitle: "Test Song",
            artistName: "Test Artist",
            albumName: nil,
            duration: 200,
            lines: lines,
            isInstrumental: isInstrumental,
            language: nil,
            source: LyricsSourceInfo(
                providerID: providerID,
                providerName: providerID.displayName,
                providerHomepage: providerID.homepage
            ),
            contributors: []
        )
    }

    private func assertMerged(
        _ outcome: LyricsMergeOutcome,
        provider: LyricsProviderID,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        switch outcome {
        case .lyrics(let lyrics):
            XCTAssertEqual(lyrics.source.providerID, provider, file: file, line: line)
        case .failure(let error):
            XCTFail("Expected lyrics from \(provider), got failure \(error).", file: file, line: line)
        }
    }
}

private struct StubLyricsProvider: LyricsProvider {
    let id: LyricsProviderID
    let result: Result<Lyrics, LyricsProviderError>

    func lyrics(for track: Track) async throws -> Lyrics {
        switch result {
        case .success(let lyrics):
            return lyrics
        case .failure(let error):
            throw error
        }
    }
}
