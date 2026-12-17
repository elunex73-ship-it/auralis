import Foundation

enum TimeFormat {
    /// "3:07" for short tracks, "1:02:07" for long mixes.
    static func string(from seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let total = Int(seconds.rounded(.down))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let remaining = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, remaining)
        }
        return String(format: "%d:%02d", minutes, remaining)
    }

    /// Screen-reader friendly time, for example "3 minutes 7 seconds".
    static func spoken(from seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0 seconds" }
        let total = Int(seconds.rounded(.down))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let remaining = total % 60
        var parts: [String] = []
        if hours > 0 { parts.append("\(hours) \(hours == 1 ? "hour" : "hours")") }
        if minutes > 0 { parts.append("\(minutes) \(minutes == 1 ? "minute" : "minutes")") }
        if remaining > 0 || parts.isEmpty {
            parts.append("\(remaining) \(remaining == 1 ? "second" : "seconds")")
        }
        return parts.joined(separator: " ")
    }

    /// "42 min" or "1 hr 14 min" for collection headers.
    static func totalDuration(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0 min" }
        let totalMinutes = Int((seconds / 60).rounded())
        if totalMinutes >= 60 {
            let hours = totalMinutes / 60
            let minutes = totalMinutes % 60
            return minutes == 0 ? "\(hours) hr" : "\(hours) hr \(minutes) min"
        }
        return "\(max(totalMinutes, 1)) min"
    }

    /// "1.2K" for follower counts.
    static func compactCount(_ count: Int) -> String {
        guard count > 0 else { return "0" }
        if count >= 1_000_000 {
            return String(format: "%.1fM", Double(count) / 1_000_000).replacingOccurrences(of: ".0M", with: "M")
        }
        if count >= 1_000 {
            return String(format: "%.1fK", Double(count) / 1_000).replacingOccurrences(of: ".0K", with: "K")
        }
        return String(count)
    }
}
