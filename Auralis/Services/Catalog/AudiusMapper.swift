import Foundation

/// Converts Audius JSON objects into the app's small, immutable models.
enum AudiusMapper {
    static let appName = "Auralis"
    static let apiBase = "https://api.audius.co/v1"

    // MARK: - Tracks

    static func mapTrack(_ dto: AudiusTrackDTO) -> Track? {
        guard dto.isStreamable ?? true,
              dto.isDelete != true,
              dto.isAvailable != false,
              let duration = dto.duration,
              duration > 0,
              let user = dto.user,
              let artistID = nonEmpty(user.id)
        else { return nil }

        let handle = nonEmpty(user.handle)
        let artistName = nonEmpty(user.name) ?? handle.map { "@\($0)" } ?? "Unknown artist"
        let title = nonEmpty(dto.title) ?? "Untitled"
        let stream = streamURL(for: dto.id)

        return Track(
            id: dto.id,
            title: title,
            artistID: artistID,
            artistName: artistName,
            artistHandle: handle,
            artistAvatarURLs: avatarURLs(for: user),
            artworkURLs: artworkURLs(for: dto.artwork),
            duration: duration,
            genre: nonEmpty(dto.genre),
            permalink: permalinkURL(dto.permalink),
            streamURL: stream
        )
    }

    // MARK: - Artists

    static func mapArtist(_ dto: AudiusUserDTO) -> Artist? {
        guard let id = nonEmpty(dto.id) else { return nil }
        let handle = nonEmpty(dto.handle)
        let name = nonEmpty(dto.name) ?? handle.map { "@\($0)" } ?? "Unknown artist"
        let avatar = artworkURLs(for: dto.profilePicture)
        let banner = bannerURLs(for: dto.coverPhoto)

        var link = dto.permalink.flatMap { makeURL($0, relativeTo: "https://audius.co") }
        if link == nil, let handle {
            let encoded = handle.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? handle
            link = URL(string: "https://audius.co/\(encoded)")
        }

        return Artist(
            id: id,
            name: name,
            handle: handle,
            avatarURLs: avatar,
            bannerURLs: banner,
            bio: nonEmpty(dto.bio),
            followerCount: dto.followerCount,
            trackCount: dto.trackCount,
            permalink: link
        )
    }

    // MARK: - Playlists and albums

    static func mapPlaylist(_ dto: AudiusPlaylistDTO) -> CatalogPlaylist? {
        guard dto.isPrivate != true, dto.isDelete != true, let id = nonEmpty(dto.id) else {
            return nil
        }

        let owner = dto.user
        let ownerHandle = nonEmpty(owner?.handle)
        let ownerName = nonEmpty(owner?.name) ?? ownerHandle.map { "@\($0)" } ?? "Audius"
        let artwork = artworkURLs(large: dto.artwork?.large, medium: dto.artwork?.medium, mirrors: dto.artwork?.mirrors)
        let ownerArtwork = artworkURLs(
            large: owner?.profilePicture?.large,
            medium: owner?.profilePicture?.medium,
            mirrors: owner?.profilePicture?.mirrors
        )

        return CatalogPlaylist(
            id: id,
            name: nonEmpty(dto.name) ?? "Untitled",
            ownerID: nonEmpty(owner?.id) ?? "",
            ownerName: ownerName,
            ownerHandle: ownerHandle,
            ownerAvatarURLs: ownerArtwork,
            artworkURLs: artwork,
            trackCount: max(dto.trackCount ?? 0, 0),
            isAlbum: dto.isAlbum ?? false,
            description: dto.description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            permalink: permalinkURL(dto.permalink)
        )
    }

    // MARK: - Helpers

    static func streamURL(for trackID: String) -> URL {
        let encoded = trackID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? trackID
        if let url = URL(string: "\(apiBase)/tracks/\(encoded)/stream?app_name=\(appName)") {
            return url
        }
        // The constant above is valid; this keeps the function total.
        return URL(string: "https://api.audius.co")!
    }

    static func artworkURLs(for artwork: AudiusArtworkDTO?) -> [URL] {
        artworkURLs(large: artwork?.large, medium: artwork?.medium, mirrors: artwork?.mirrors)
    }

    static func avatarURLs(for user: AudiusUserDTO) -> [URL] {
        artworkURLs(
            large: user.profilePicture?.large,
            medium: user.profilePicture?.medium,
            mirrors: user.profilePicture?.mirrors
        )
    }

    static func bannerURLs(for cover: AudiusCoverPhotoDTO?) -> [URL] {
        artworkURLs(large: cover?.large, medium: cover?.medium, mirrors: cover?.mirrors)
    }

    /// Builds primary, mirror, then medium-size fallbacks for fragile creator nodes.
    static func artworkURLs(large: String?, medium: String?, mirrors: [String]?) -> [URL] {
        guard let primaryString = nonEmpty(large) ?? nonEmpty(medium),
              let primaryURL = URL(string: primaryString)
        else { return [] }

        var result: [URL] = [primaryURL]

        if let components = URLComponents(url: primaryURL, resolvingAgainstBaseURL: false) {
            for mirror in mirrors ?? [] {
                guard let mirrorURL = URL(string: mirror), let mirrorHost = mirrorURL.host, !mirrorHost.isEmpty else {
                    continue
                }
                var copy = components
                copy.host = mirrorHost
                if let scheme = mirrorURL.scheme, !scheme.isEmpty {
                    copy.scheme = scheme
                }
                if let url = copy.url, !result.contains(url) {
                    result.append(url)
                }
            }
        }

        if let medium, let mediumURL = URL(string: medium), !result.contains(mediumURL) {
            result.append(mediumURL)
        }
        return result
    }

    static func permalinkURL(_ raw: String?) -> URL? {
        guard let raw = nonEmpty(raw) else { return nil }
        return makeURL(raw, relativeTo: "https://audius.co")
    }

    private static func makeURL(_ raw: String, relativeTo base: String) -> URL? {
        if raw.hasPrefix("http://") || raw.hasPrefix("https://") {
            if let url = URL(string: raw) { return url }
            return raw.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed).flatMap(URL.init(string:))
        }
        let path = raw.hasPrefix("/") ? raw : "/\(raw)"
        let combined = base + path
        if let url = URL(string: combined) { return url }
        return combined.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed).flatMap(URL.init(string:))
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
