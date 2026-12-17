import Foundation

/// How much of the lyric is shown around the current line.
enum LyricsStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case full
    case simple
    case minimal

    var id: String { rawValue }

    var title: String {
        switch self {
        case .full: return "Full"
        case .simple: return "Simple"
        case .minimal: return "Minimal"
        }
    }

    var subtitle: String {
        switch self {
        case .full:
            return "Every line, word-by-word fill and background vocals."
        case .simple:
            return "Every line with a clean line highlight and background vocals."
        case .minimal:
            return "Only the current line and its background vocals."
        }
    }

    var symbolName: String {
        switch self {
        case .full: return "textformat.size"
        case .simple: return "text.alignleft"
        case .minimal: return "textformat"
        }
    }
}

/// Audio route groups that get their own latency delay. Bluetooth speakers
/// and headphones add the most latency, so they are grouped together.
enum LyricsOutputProfile: String, CaseIterable, Codable, Identifiable, Sendable {
    case speaker
    case wired
    case bluetooth
    case airPlay
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .speaker: return "Phone speaker"
        case .wired: return "Wired / headphones"
        case .bluetooth: return "Bluetooth"
        case .airPlay: return "AirPlay"
        case .other: return "Other output"
        }
    }

    var symbolName: String {
        switch self {
        case .speaker: return "iphone"
        case .wired: return "headphones"
        case .bluetooth: return "antenna.radiowaves.left.and.right"
        case .airPlay: return "airplayaudio"
        case .other: return "speaker.wave.2"
        }
    }
}
