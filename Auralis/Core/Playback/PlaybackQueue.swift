import Foundation

/// Pure queue math. `tracks` keeps the original order; `order` is a
/// permutation of queue indices that defines playback order; `cursor` points
/// into `order`. Keeping this separate from AVFoundation makes it testable.
struct PlaybackQueue: Codable, Equatable, Sendable {
    enum AdvanceOutcome: Equatable, Sendable {
        case moved
        case repeatedCurrent
        case wrapped
        case reachedEnd
        case none
    }

    private(set) var tracks: [Track]
    private(set) var order: [Int]
    private(set) var cursor: Int
    var repeatMode: RepeatMode
    private(set) var isShuffled: Bool
    var contextTitle: String

    init(
        tracks: [Track] = [],
        startingAt: Int = 0,
        title: String = "Queue",
        shuffled: Bool = false,
        shuffleIndices: ((_ count: Int, _ first: Int) -> [Int])? = nil
    ) {
        self.tracks = []
        self.order = []
        self.cursor = 0
        self.repeatMode = .off
        self.isShuffled = false
        self.contextTitle = title
        setQueue(
            tracks: tracks,
            startingAt: startingAt,
            title: title,
            shuffle: shuffled,
            shuffleIndices: shuffleIndices
        )
    }

    // MARK: - Reading

    var isEmpty: Bool { order.isEmpty }

    var currentQueueIndex: Int? {
        guard order.indices.contains(cursor) else { return nil }
        return order[cursor]
    }

    var currentTrack: Track? {
        guard let index = currentQueueIndex, tracks.indices.contains(index) else { return nil }
        return tracks[index]
    }

    /// Queue indices that will play after the current track, in play order.
    var upNextQueueIndices: [Int] {
        guard cursor + 1 < order.count else { return [] }
        return Array(order[(cursor + 1)...])
    }

    var upNext: [Track] {
        upNextQueueIndices.compactMap { tracks.indices.contains($0) ? tracks[$0] : nil }
    }

    var canGoNext: Bool {
        cursor + 1 < order.count || (repeatMode == .all && !order.isEmpty)
    }

    var hasPrevious: Bool { cursor > 0 }

    // MARK: - Building

    /// Replaces the queue. `repeatMode` is kept; shuffle follows the argument
    /// when given, otherwise the current shuffle setting is used.
    mutating func setQueue(
        tracks newTracks: [Track],
        startingAt index: Int = 0,
        title: String,
        shuffle: Bool? = nil,
        shuffleIndices: ((_ count: Int, _ first: Int) -> [Int])? = nil
    ) {
        contextTitle = title
        guard !newTracks.isEmpty else {
            tracks = []
            order = []
            cursor = 0
            if let shuffle { isShuffled = shuffle }
            return
        }

        tracks = newTracks
        let clampedStart = min(max(index, 0), newTracks.count - 1)
        let useShuffle = shuffle ?? isShuffled
        isShuffled = useShuffle

        if useShuffle {
            let proposed = (shuffleIndices ?? Self.makeShuffledOrder)(newTracks.count, clampedStart)
            let validated = Self.validOrder(proposed, count: newTracks.count)
                ?? Self.makeShuffledOrder(count: newTracks.count, first: clampedStart)
            order = validated
            cursor = validated.firstIndex(of: clampedStart) ?? 0
        } else {
            order = Array(0..<newTracks.count)
            cursor = clampedStart
        }
    }

    mutating func toggleShuffle(shuffleIndices: ((_ count: Int, _ first: Int) -> [Int])? = nil) {
        guard let currentIndex = currentQueueIndex, !tracks.isEmpty else {
            isShuffled.toggle()
            return
        }

        if isShuffled {
            isShuffled = false
            order = Array(0..<tracks.count)
            cursor = currentIndex
            return
        }

        isShuffled = true
        let proposed = (shuffleIndices ?? Self.makeShuffledOrder)(tracks.count, currentIndex)
        let validated = Self.validOrder(proposed, count: tracks.count)
            ?? Self.makeShuffledOrder(count: tracks.count, first: currentIndex)
        order = validated
        cursor = validated.firstIndex(of: currentIndex) ?? 0
    }

    mutating func cycleRepeat() {
        repeatMode = repeatMode.next
    }

    // MARK: - Moving

    /// Advances one step. Used for both auto-advance (`fromCompletion`) and
    /// the Next button. Repeat-one only applies to auto-advance.
    mutating func advance(fromCompletion: Bool) -> AdvanceOutcome {
        guard !order.isEmpty else { return .none }

        if fromCompletion && repeatMode == .one {
            return .repeatedCurrent
        }
        if cursor + 1 < order.count {
            cursor += 1
            return .moved
        }
        if repeatMode == .all {
            cursor = 0
            return .wrapped
        }
        return .reachedEnd
    }

    /// Steps back one track if possible. Restarting the current track is the
    /// caller's decision, based on how far playback has progressed.
    @discardableResult
    mutating func stepBack() -> Bool {
        guard cursor > 0 else { return false }
        cursor -= 1
        return true
    }

    /// Jumps to a specific queue index (not an order position).
    @discardableResult
    mutating func jump(toQueueIndex queueIndex: Int) -> Bool {
        guard let position = order.firstIndex(of: queueIndex) else { return false }
        cursor = position
        return true
    }

    // MARK: - Editing

    /// Adds a track after the current one. Starts a queue when empty.
    mutating func insertNext(_ track: Track) {
        guard !order.isEmpty else {
            append(track)
            return
        }
        let newIndex = tracks.count
        tracks.append(track)
        order.insert(newIndex, at: cursor + 1)
    }

    /// Adds a track to the end of playback order.
    mutating func append(_ track: Track) {
        guard !order.isEmpty else {
            tracks = [track]
            order = [0]
            cursor = 0
            isShuffled = false
            return
        }
        let newIndex = tracks.count
        tracks.append(track)
        order.append(newIndex)
    }

    /// Removes a track that is still up next. Removing the current or an
    /// already-played track is refused.
    @discardableResult
    mutating func removeUpNext(queueIndex: Int) -> Bool {
        guard let position = order.firstIndex(of: queueIndex), position > cursor else {
            return false
        }
        guard tracks.indices.contains(queueIndex) else { return false }

        order.remove(at: position)
        tracks.remove(at: queueIndex)
        for index in order.indices where order[index] > queueIndex {
            order[index] -= 1
        }
        return true
    }

    /// Removes everything after the current track. Played tracks stay in the
    /// queue so Previous still works.
    @discardableResult
    mutating func removeAllUpNext() -> Int {
        let removedCount = max(order.count - cursor - 1, 0)
        guard removedCount > 0 else { return 0 }

        let keptOrder = Array(order.prefix(cursor + 1))
        let keptTracks = keptOrder.compactMap { tracks.indices.contains($0) ? tracks[$0] : nil }
        tracks = keptTracks
        order = Array(keptTracks.indices)
        cursor = max(keptTracks.count - 1, 0)
        return removedCount
    }

    // MARK: - Shuffle helpers

    /// Fisher-Yates shuffle with the chosen track moved to the front.
    static func makeShuffledOrder(count: Int, first: Int) -> [Int] {
        guard count > 0 else { return [] }
        var indices = Array(0..<count)
        if count > 1 {
            for index in stride(from: count - 1, through: 1, by: -1) {
                let other = Int.random(in: 0...index)
                if index != other {
                    indices.swapAt(index, other)
                }
            }
        }
        let clampedFirst = min(max(first, 0), count - 1)
        if let position = indices.firstIndex(of: clampedFirst), position != 0 {
            indices.swapAt(0, position)
        }
        return indices
    }

    private static func validOrder(_ candidate: [Int], count: Int) -> [Int]? {
        guard candidate.count == count, Set(candidate) == Set(0..<count) else { return nil }
        return candidate
    }

    private mutating func normalize() {
        let expected = Set(0..<tracks.count)
        if tracks.isEmpty {
            order = []
            cursor = 0
            isShuffled = false
            return
        }
        if order.count != tracks.count || Set(order) != expected {
            order = Array(0..<tracks.count)
            cursor = 0
            isShuffled = false
            return
        }
        cursor = min(max(cursor, 0), order.count - 1)
    }

    // MARK: - Codable

    private enum CodingKeys: String, CodingKey {
        case tracks, order, cursor, repeatMode, isShuffled, contextTitle
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tracks = try container.decodeIfPresent([Track].self, forKey: .tracks) ?? []
        order = try container.decodeIfPresent([Int].self, forKey: .order) ?? Array(tracks.indices)
        cursor = try container.decodeIfPresent(Int.self, forKey: .cursor) ?? 0
        repeatMode = try container.decodeIfPresent(RepeatMode.self, forKey: .repeatMode) ?? .off
        isShuffled = try container.decodeIfPresent(Bool.self, forKey: .isShuffled) ?? false
        contextTitle = try container.decodeIfPresent(String.self, forKey: .contextTitle) ?? "Queue"
        normalize()
    }
}
