import Foundation

// Only the fields Auralis reads are declared here. Unknown JSON keys are
// ignored by JSONDecoder, which keeps the client stable as Audius adds fields.

struct AudiusListResponse<Item: Decodable & Sendable>: Decodable, Sendable {
    let data: [Item]
}

struct AudiusItemResponse<Item: Decodable & Sendable>: Decodable, Sendable {
    let data: Item
}

struct AudiusArtworkDTO: Decodable, Sendable {
    let small: String?
    let medium: String?
    let large: String?
    let mirrors: [String]?

    enum CodingKeys: String, CodingKey {
        case small = "150x150"
        case medium = "480x480"
        case large = "1000x1000"
        case mirrors
    }
}

struct AudiusCoverPhotoDTO: Decodable, Sendable {
    let large: String?
    let medium: String?
    let mirrors: [String]?

    enum CodingKeys: String, CodingKey {
        case large = "2000x"
        case medium = "640x"
        case mirrors
    }
}

struct AudiusUserDTO: Decodable, Sendable {
    let id: String?
    let name: String?
    let handle: String?
    let bio: String?
    let profilePicture: AudiusArtworkDTO?
    let coverPhoto: AudiusCoverPhotoDTO?
    let followerCount: Int?
    let trackCount: Int?
    let permalink: String?

    enum CodingKeys: String, CodingKey {
        case id, name, handle, bio, permalink
        case profilePicture = "profile_picture"
        case coverPhoto = "cover_photo"
        case followerCount = "follower_count"
        case trackCount = "track_count"
    }
}

struct AudiusTrackDTO: Decodable, Sendable {
    let id: String
    let title: String?
    let duration: Double?
    let genre: String?
    let mood: String?
    let permalink: String?
    let artwork: AudiusArtworkDTO?
    let user: AudiusUserDTO?
    let isStreamable: Bool?
    let isDelete: Bool?
    let isAvailable: Bool?

    enum CodingKeys: String, CodingKey {
        case id, title, duration, genre, mood, permalink, artwork, user
        case isStreamable = "is_streamable"
        case isDelete = "is_delete"
        case isAvailable = "is_available"
    }
}

struct AudiusPlaylistDTO: Decodable, Sendable {
    let id: String
    let name: String?
    let description: String?
    let isAlbum: Bool?
    let trackCount: Int?
    let artwork: AudiusArtworkDTO?
    let user: AudiusUserDTO?
    let permalink: String?
    let isPrivate: Bool?
    let isDelete: Bool?

    enum CodingKeys: String, CodingKey {
        case id, description, artwork, user, permalink
        case name = "playlist_name"
        case isAlbum = "is_album"
        case trackCount = "track_count"
        case isPrivate = "is_private"
        case isDelete = "is_delete"
    }
}
