import Foundation

/// An artist profile. Summaries are built from tracks and the API. Search
/// ranking adds public MusicBrainz catalog details when available.
struct Artist: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let name: String
    let handle: String?
    let avatarURLs: [URL]
    let bannerURLs: [URL]
    let bio: String?
    let followerCount: Int?
    let trackCount: Int?
    let permalink: URL?
    /// MusicBrainz artist ID.
    var musicBrainzID: String? = nil
    /// MusicBrainz disambiguation comment, for example "American singer".
    var disambiguation: String? = nil
    /// ISO country code from MusicBrainz, for example "US".
    var country: String? = nil
    /// Active years from MusicBrainz, for example "2010–present".
    var lifeSpan: String? = nil
    /// Genres or tags from MusicBrainz.
    var genres: [String]? = nil
    /// True for a ranked artist profile that is not an Audius account.
    var isExternal: Bool? = nil

    /// True for a ranked artist result that is not an Audius account. Its page
    /// searches the Audius catalog for songs by this artist instead.
    var isExternalProfile: Bool { isExternal == true }

    var handleLabel: String? {
        guard let handle, !handle.isEmpty else { return nil }
        return "@\(handle)"
    }

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Unknown artist" : trimmed
    }

    /// Country name for display, when MusicBrainz gave a code.
    var countryName: String? {
        guard let country = country?.trimmingCharacters(in: .whitespacesAndNewlines), !country.isEmpty else {
            return nil
        }
        if country.count == 2 {
            return Locale(identifier: "en_US").localizedString(forRegionCode: country) ?? country
        }
        return country
    }

    /// One short line that tells same-name artists apart: disambiguation,
    /// country, active years and genres.
    var disambiguationLine: String? {
        var parts: [String] = []
        if let note = disambiguation?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            parts.append(note)
        }
        if let countryName {
            parts.append(countryName)
        }
        if let lifeSpan = lifeSpan?.trimmingCharacters(in: .whitespacesAndNewlines), !lifeSpan.isEmpty {
            parts.append(lifeSpan)
        }
        if let genres, !genres.isEmpty {
            parts.append(genres.prefix(2).joined(separator: ", "))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
