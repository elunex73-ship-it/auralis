import XCTest
@testable import Auralis

final class PlaybackQueueTests: XCTestCase {
    private func makeTrack(_ id: String, duration: TimeInterval = 180) -> Track {
        Track(
            id: id,
            title: "Track \(id)",
            artistID: "artist-\(id)",
            artistName: "Artist \(id)",
            artistHandle: "artist\(id)",
            artistAvatarURLs: [],
            artworkURLs: [],
            duration: duration,
            genre: "Electronic",
            permalink: nil,
            streamURL: URL(string: "https://api.audius.co/v1/tracks/\(id)/stream?app_name=Auralis")!
        )
    }

    private func makeTracks(_ count: Int) -> [Track] {
        let identifiers = ["a", "b", "c", "d", "e", "f", "g", "h"]
        return (0..<count).map { makeTrack(identifiers[$0]) }
    }

    // MARK: - Building

    func testSetQueueStartsAtChosenTrack() {
        let tracks = makeTracks(3)
        let queue = PlaybackQueue(tracks: tracks, startingAt: 1, title: "Shelf")

        XCTAssertEqual(queue.currentTrack?.id, "b")
        XCTAssertEqual(queue.upNext.map(\.id), ["c"])
        XCTAssertEqual(queue.upNextQueueIndices, [2])
        XCTAssertEqual(queue.contextTitle, "Shelf")
        XCTAssertTrue(queue.hasPrevious)
        XCTAssertTrue(queue.canGoNext)
        XCTAssertFalse(queue.isShuffled)
        XCTAssertEqual(queue.repeatMode, .off)
    }

    func testSetQueueClampsOutOfRangeStart() {
        let tracks = makeTracks(3)

        let low = PlaybackQueue(tracks: tracks, startingAt: -5, title: "Low")
        XCTAssertEqual(low.currentTrack?.id, "a")

        let high = PlaybackQueue(tracks: tracks, startingAt: 99, title: "High")
        XCTAssertEqual(high.currentTrack?.id, "c")
        XCTAssertFalse(high.canGoNext)
    }

    func testEmptyQueueBehavesSafely() {
        var queue = PlaybackQueue()
        XCTAssertTrue(queue.isEmpty)
        XCTAssertNil(queue.currentTrack)
        XCTAssertNil(queue.currentQueueIndex)
        XCTAssertTrue(queue.upNext.isEmpty)
        XCTAssertFalse(queue.canGoNext)
        XCTAssertFalse(queue.hasPrevious)
        XCTAssertEqual(queue.advance(fromCompletion: true), .none)
        XCTAssertEqual(queue.advance(fromCompletion: false), .none)
        XCTAssertFalse(queue.stepBack())
        XCTAssertFalse(queue.jump(toQueueIndex: 0))
        XCTAssertEqual(queue.removeAllUpNext(), 0)
    }

    // MARK: - Advancing

    func testAdvanceWalksThroughQueueAndStopsAtEnd() {
        var queue = PlaybackQueue(tracks: makeTracks(3), startingAt: 0, title: "Shelf")

        XCTAssertEqual(queue.advance(fromCompletion: false), .moved)
        XCTAssertEqual(queue.currentTrack?.id, "b")

        XCTAssertEqual(queue.advance(fromCompletion: true), .moved)
        XCTAssertEqual(queue.currentTrack?.id, "c")
        XCTAssertFalse(queue.canGoNext)

        XCTAssertEqual(queue.advance(fromCompletion: true), .reachedEnd)
        XCTAssertEqual(queue.currentTrack?.id, "c")
    }

    func testRepeatAllWrapsToFirstTrack() {
        var queue = PlaybackQueue(tracks: makeTracks(3), startingAt: 2, title: "Shelf")
        queue.cycleRepeat()
        XCTAssertEqual(queue.repeatMode, .all)
        XCTAssertTrue(queue.canGoNext)

        XCTAssertEqual(queue.advance(fromCompletion: false), .wrapped)
        XCTAssertEqual(queue.currentTrack?.id, "a")
    }

    func testRepeatOneRepeatsOnCompletionButNextStillMoves() {
        var queue = PlaybackQueue(tracks: makeTracks(3), startingAt: 0, title: "Shelf")
        queue.cycleRepeat()
        queue.cycleRepeat()
        XCTAssertEqual(queue.repeatMode, .one)

        XCTAssertEqual(queue.advance(fromCompletion: true), .repeatedCurrent)
        XCTAssertEqual(queue.currentTrack?.id, "a")

        // The Next button should still move on when another track exists.
        XCTAssertEqual(queue.advance(fromCompletion: false), .moved)
        XCTAssertEqual(queue.currentTrack?.id, "b")
    }

    func testRepeatModeCycles() {
        var queue = PlaybackQueue(tracks: makeTracks(1), startingAt: 0, title: "Shelf")
        XCTAssertEqual(queue.repeatMode, .off)
        queue.cycleRepeat()
        XCTAssertEqual(queue.repeatMode, .all)
        queue.cycleRepeat()
        XCTAssertEqual(queue.repeatMode, .one)
        queue.cycleRepeat()
        XCTAssertEqual(queue.repeatMode, .off)
    }

    func testStepBackMovesTowardStartAndStops() {
        var queue = PlaybackQueue(tracks: makeTracks(3), startingAt: 2, title: "Shelf")

        XCTAssertTrue(queue.stepBack())
        XCTAssertEqual(queue.currentTrack?.id, "b")
        XCTAssertTrue(queue.stepBack())
        XCTAssertEqual(queue.currentTrack?.id, "a")
        XCTAssertFalse(queue.stepBack())
        XCTAssertEqual(queue.currentTrack?.id, "a")
    }

    // MARK: - Shuffle

    func testShuffleKeepsChosenTrackFirstAndReordersTheRest() {
        let tracks = makeTracks(5)
        let queue = PlaybackQueue(
            tracks: tracks,
            startingAt: 2,
            title: "Mix",
            shuffled: true,
            shuffleIndices: { count, first in [first] + (0..<count).filter { $0 != first } }
        )

        XCTAssertTrue(queue.isShuffled)
        XCTAssertEqual(queue.currentQueueIndex, 2)
        XCTAssertEqual(queue.currentTrack?.id, "c")
        XCTAssertEqual(queue.upNextQueueIndices, [0, 1, 3, 4])
        XCTAssertEqual([queue.currentQueueIndex!] + queue.upNextQueueIndices, [2, 0, 1, 3, 4])
    }

    func testInvalidShufflePermutationFallsBackToAValidOrder() {
        let tracks = makeTracks(6)
        let queue = PlaybackQueue(
            tracks: tracks,
            startingAt: 3,
            title: "Mix",
            shuffled: true,
            shuffleIndices: { _, _ in [0, 0, 0] }
        )

        XCTAssertTrue(queue.isShuffled)
        XCTAssertEqual(queue.currentQueueIndex, 3)
        let order = [queue.currentQueueIndex!] + queue.upNextQueueIndices
        XCTAssertEqual(order.count, 6)
        XCTAssertEqual(Set(order), Set(0..<6))
    }

    func testMakeShuffledOrderAlwaysStartsWithRequestedIndex() {
        for first in 0..<8 {
            let order = PlaybackQueue.makeShuffledOrder(count: 8, first: first)
            XCTAssertEqual(order.count, 8)
            XCTAssertEqual(order.first, first)
            XCTAssertEqual(Set(order), Set(0..<8))
        }
    }

    func testToggleShufflePreservesCurrentAndRestoresOriginalOrder() {
        var queue = PlaybackQueue(tracks: makeTracks(4), startingAt: 1, title: "Shelf")

        queue.toggleShuffle(shuffleIndices: { _, _ in [1, 3, 0, 2] })
        XCTAssertTrue(queue.isShuffled)
        XCTAssertEqual(queue.currentTrack?.id, "b")
        XCTAssertEqual(queue.upNextQueueIndices, [3, 0, 2])

        queue.toggleShuffle(shuffleIndices: { _, _ in [0, 1, 2, 3] })
        XCTAssertFalse(queue.isShuffled)
        XCTAssertEqual(queue.currentTrack?.id, "b")
        XCTAssertEqual(queue.upNextQueueIndices, [2, 3])
        XCTAssertTrue(queue.hasPrevious)
    }

    // MARK: - Editing

    func testInsertNextAndAppend() {
        var queue = PlaybackQueue(tracks: makeTracks(3), startingAt: 0, title: "Shelf")
        let extra = makeTrack("x")
        let last = makeTrack("y")

        queue.insertNext(extra)
        XCTAssertEqual(queue.currentTrack?.id, "a")
        XCTAssertEqual(queue.upNext.map(\.id), ["x", "b", "c"])

        queue.append(last)
        XCTAssertEqual(queue.upNext.map(\.id), ["x", "b", "c", "y"])
        XCTAssertEqual(queue.advance(fromCompletion: false), .moved)
        XCTAssertEqual(queue.currentTrack?.id, "x")
    }

    func testInsertNextStartsQueueWhenEmpty() {
        var queue = PlaybackQueue()
        let track = makeTrack("x")

        queue.insertNext(track)
        XCTAssertEqual(queue.currentTrack?.id, "x")
        XCTAssertTrue(queue.upNext.isEmpty)
        XCTAssertFalse(queue.isShuffled)
    }

    func testRemoveUpNextAdjustsRemainingIndices() {
        var queue = PlaybackQueue(tracks: makeTracks(5), startingAt: 1, title: "Shelf")

        XCTAssertFalse(queue.removeUpNext(queueIndex: 0), "An already played track cannot be removed.")
        XCTAssertFalse(queue.removeUpNext(queueIndex: 1), "The current track cannot be removed.")
        XCTAssertTrue(queue.removeUpNext(queueIndex: 3))

        XCTAssertEqual(queue.currentTrack?.id, "b")
        XCTAssertEqual(queue.upNext.map(\.id), ["c", "e"])
        XCTAssertEqual(queue.upNextQueueIndices, [2, 3])

        var advanced = queue
        XCTAssertEqual(advanced.advance(fromCompletion: false), .moved)
        XCTAssertEqual(advanced.currentTrack?.id, "c")
        XCTAssertEqual(advanced.advance(fromCompletion: false), .moved)
        XCTAssertEqual(advanced.currentTrack?.id, "e")
    }

    func testRemoveAllUpNextKeepsPlayedTracksAndCurrent() {
        var queue = PlaybackQueue(tracks: makeTracks(4), startingAt: 2, title: "Shelf")

        XCTAssertEqual(queue.removeAllUpNext(), 1)
        XCTAssertEqual(queue.currentTrack?.id, "c")
        XCTAssertTrue(queue.upNext.isEmpty)
        XCTAssertTrue(queue.hasPrevious)

        XCTAssertTrue(queue.stepBack())
        XCTAssertEqual(queue.currentTrack?.id, "b")
        XCTAssertEqual(queue.removeAllUpNext(), 1)
        XCTAssertEqual(queue.currentTrack?.id, "b")
        XCTAssertEqual(queue.removeAllUpNext(), 0)
    }

    func testJumpToQueueItem() {
        var queue = PlaybackQueue(tracks: makeTracks(4), startingAt: 0, title: "Shelf")

        XCTAssertTrue(queue.jump(toQueueIndex: 3))
        XCTAssertEqual(queue.currentTrack?.id, "d")
        XCTAssertFalse(queue.canGoNext)

        XCTAssertFalse(queue.jump(toQueueIndex: 99))
        XCTAssertEqual(queue.currentTrack?.id, "d")
    }

    // MARK: - Codable

    func testCodableRoundTripPreservesState() throws {
        var queue = PlaybackQueue(
            tracks: makeTracks(4),
            startingAt: 1,
            title: "Round trip",
            shuffled: true,
            shuffleIndices: { _, _ in [1, 3, 0, 2] }
        )
        queue.cycleRepeat()
        queue.insertNext(makeTrack("x"))

        let data = try JSONEncoder().encode(queue)
        let decoded = try JSONDecoder().decode(PlaybackQueue.self, from: data)

        XCTAssertEqual(decoded, queue)
        XCTAssertEqual(decoded.currentTrack?.id, "b")
        XCTAssertEqual(decoded.upNextQueueIndices, [4, 3, 0, 2])
        XCTAssertEqual(decoded.repeatMode, .all)
        XCTAssertTrue(decoded.isShuffled)
        XCTAssertEqual(decoded.contextTitle, "Round trip")
    }

    func testDecodingRepairsBrokenOrderAndCursor() throws {
        let queue = PlaybackQueue(tracks: makeTracks(3), startingAt: 2, title: "Mix")
        let data = try JSONEncoder().encode(queue)

        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["order"] = [0, 0, 0]
        object["cursor"] = 99
        object["isShuffled"] = true

        let broken = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(PlaybackQueue.self, from: broken)

        XCTAssertEqual(decoded.currentTrack?.id, "a")
        XCTAssertEqual(decoded.cursor, 0)
        XCTAssertEqual(decoded.upNextQueueIndices, [1, 2])
        XCTAssertFalse(decoded.isShuffled)
        XCTAssertEqual(decoded.contextTitle, "Mix")
    }
}
