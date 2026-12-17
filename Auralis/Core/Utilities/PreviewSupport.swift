import Foundation
import SwiftUI

/// Sample catalog drawn from the public Audius API for Xcode previews.
/// Production views never read these values.
enum PreviewData {
    static let tracks: [Track] = [
        Track(id: "Zp6ZvE7", title: "Str8 MissiLLz Mix", artistID: "O5lQz", artistName: "@iLLPeTiLL", artistHandle: "iLLPeTiLL", artistAvatarURLs: [URL(string: "https://v.audius.rickyrombo.com/content/baeaaaiqseb7bvkecmpxxz3xbgt6vefpyx7ikvui5t65vpngwq2jnfgghiosi6/1000x1000.jpg")!, URL(string: "https://audius-content-9.figment.io/content/baeaaaiqseb7bvkecmpxxz3xbgt6vefpyx7ikvui5t65vpngwq2jnfgghiosi6/1000x1000.jpg")!], artworkURLs: [URL(string: "https://v.monophonic.digital/content/baeaaaiqseaivdcg5leyzkmsmxz5lw3tdjxjdcnkmjw4xqvukzf7yz2idhas6q/1000x1000.jpg")!, URL(string: "https://audius-discovery-3.altego.net/content/baeaaaiqseaivdcg5leyzkmsmxz5lw3tdjxjdcnkmjw4xqvukzf7yz2idhas6q/1000x1000.jpg")!, URL(string: "https://cn3.mainnet.audiusindex.org/content/baeaaaiqseaivdcg5leyzkmsmxz5lw3tdjxjdcnkmjw4xqvukzf7yz2idhas6q/1000x1000.jpg")!], duration: 856, genre: "Dubstep", permalink: URL(string: "https://audius.co/iLLPeTiLL/str8-missillz-mix-1")!, streamURL: URL(string: "https://api.audius.co/v1/tracks/Zp6ZvE7/stream?app_name=Auralis")!),
        Track(id: "bpP18AM", title: "Baila - Rixx", artistID: "EOpmr", artistName: "RIXX", artistHandle: "mishelrisk", artistAvatarURLs: [URL(string: "https://v.monophonic.digital/content/baeaaaiqsecyctybzio3omziulf56ps46m3y563aoqbh6lvwb7h3hiryohq3my/1000x1000.jpg")!, URL(string: "https://cn4.mainnet.audiusindex.org/content/baeaaaiqsecyctybzio3omziulf56ps46m3y563aoqbh6lvwb7h3hiryohq3my/1000x1000.jpg")!], artworkURLs: [URL(string: "https://audius-creator-4.theblueprint.xyz/content/baeaaaiqsec6q7s3oo7kv6a7jv2ga3ex7bdmryez6ghkxtj4ynkpcvqyxffnl2/1000x1000.jpg")!, URL(string: "https://val015.open-audio-validator.com/content/baeaaaiqsec6q7s3oo7kv6a7jv2ga3ex7bdmryez6ghkxtj4ynkpcvqyxffnl2/1000x1000.jpg")!, URL(string: "https://v.monophonic.digital/content/baeaaaiqsec6q7s3oo7kv6a7jv2ga3ex7bdmryez6ghkxtj4ynkpcvqyxffnl2/1000x1000.jpg")!], duration: 252, genre: "Electronic", permalink: URL(string: "https://audius.co/mishelrisk/baila-rixx-1")!, streamURL: URL(string: "https://api.audius.co/v1/tracks/bpP18AM/stream?app_name=Auralis")!),
        Track(id: "zbG67m7", title: "a voicemail I got from a Burger King in Houston", artistID: "2zWwGoZ", artistName: "Ronnie Stelly", artistHandle: "ronniestelly", artistAvatarURLs: [URL(string: "https://audius-nodes.com/content/baeaaaiqseawdlnwt6xdtpfmdshc2t2dsbux3zfum2wkl2nrpmaadt6ffe425a/1000x1000.jpg")!, URL(string: "https://audius-figment-1-validator-18.figment.io/content/baeaaaiqseawdlnwt6xdtpfmdshc2t2dsbux3zfum2wkl2nrpmaadt6ffe425a/1000x1000.jpg")!], artworkURLs: [URL(string: "https://val006.open-audio-validator.com/content/baeaaaiqsecavm5vptduiwyt6c7io2paxzb7ekue5kwz55aife5t5mvownhdrs/1000x1000.jpg")!, URL(string: "https://audius-content-8.figment.io/content/baeaaaiqsecavm5vptduiwyt6c7io2paxzb7ekue5kwz55aife5t5mvownhdrs/1000x1000.jpg")!, URL(string: "https://v.audius.rickyrombo.com/content/baeaaaiqsecavm5vptduiwyt6c7io2paxzb7ekue5kwz55aife5t5mvownhdrs/1000x1000.jpg")!], duration: 232, genre: "Electronic", permalink: URL(string: "https://audius.co/ronniestelly/a-voicemail-i-got-from-a-burger-king-in-houston")!, streamURL: URL(string: "https://api.audius.co/v1/tracks/zbG67m7/stream?app_name=Auralis")!),
        Track(id: "vjjmm6K", title: "Fer Bronckers - Doomsday", artistID: "WgjyZZk", artistName: "Fer Bronckers", artistHandle: "FerBronckers", artistAvatarURLs: [URL(string: "https://audius-nodes.com/content/baeaaaiqsedmy557rz3narq5jhjv2tz2dq7qdl355mdurdc3ytolet6bqe3oji/1000x1000.jpg")!, URL(string: "https://audius-creator-2.theblueprint.xyz/content/baeaaaiqsedmy557rz3narq5jhjv2tz2dq7qdl355mdurdc3ytolet6bqe3oji/1000x1000.jpg")!], artworkURLs: [URL(string: "https://v.monophonic.digital/content/baeaaaiqsech7aq4l5d3ttdj3lpuvwpwdk7kzckupycbyudh35b7pqmrylv6oo/1000x1000.jpg")!, URL(string: "https://val014.open-audio-validator.com/content/baeaaaiqsech7aq4l5d3ttdj3lpuvwpwdk7kzckupycbyudh35b7pqmrylv6oo/1000x1000.jpg")!, URL(string: "https://val020.open-audio-validator.com/content/baeaaaiqsech7aq4l5d3ttdj3lpuvwpwdk7kzckupycbyudh35b7pqmrylv6oo/1000x1000.jpg")!], duration: 224, genre: "Trance", permalink: URL(string: "https://audius.co/FerBronckers/fer-bronckers-doomsday")!, streamURL: URL(string: "https://api.audius.co/v1/tracks/vjjmm6K/stream?app_name=Auralis")!),
        Track(id: "qz2yr7Y", title: "Beetlejuke - BEYOND BORDERS (FREE AUDIUS EXCLUSIVE)", artistID: "DBJrx", artistName: "Beetlejuke", artistHandle: "Jukeellington", artistAvatarURLs: [URL(string: "https://audius-creator-7.theblueprint.xyz/content/baeaaaiqseaqfumntds7ham2kna3bdl4jajghsmryobuwwsoxsv643lyjc5h66/1000x1000.jpg")!, URL(string: "https://v.monophonic.digital/content/baeaaaiqseaqfumntds7ham2kna3bdl4jajghsmryobuwwsoxsv643lyjc5h66/1000x1000.jpg")!], artworkURLs: [URL(string: "https://audius-content-3.figment.io/content/baeaaaiqsebda3tiubfaji6cdyfqlce3fnwtuzuf5ds2b2qb7hgez2xdylvtd4/1000x1000.jpg")!, URL(string: "https://v.monophonic.digital/content/baeaaaiqsebda3tiubfaji6cdyfqlce3fnwtuzuf5ds2b2qb7hgez2xdylvtd4/1000x1000.jpg")!, URL(string: "https://audius-creator-2.theblueprint.xyz/content/baeaaaiqsebda3tiubfaji6cdyfqlce3fnwtuzuf5ds2b2qb7hgez2xdylvtd4/1000x1000.jpg")!], duration: 179, genre: "Drum & Bass", permalink: URL(string: "https://audius.co/Jukeellington/beetlejuke-beyond-borders-free-audius-exclusive")!, streamURL: URL(string: "https://api.audius.co/v1/tracks/qz2yr7Y/stream?app_name=Auralis")!),
        Track(id: "8ZWdO6W", title: "HEXED X ROCKIE FRESH - 911", artistID: "nlkqK", artistName: "HEXED", artistHandle: "HEXEDOFFICIAL", artistAvatarURLs: [URL(string: "https://audius-content-9.figment.io/content/01JH4MW8WE29DRKY50EF2TSY7Q/1000x1000.jpg")!, URL(string: "https://v.monophonic.digital/content/01JH4MW8WE29DRKY50EF2TSY7Q/1000x1000.jpg")!], artworkURLs: [URL(string: "https://val006.open-audio-validator.com/content/baeaaaiqsedfbog4wqmevpuhqt4ubovicj3og6tlvc77lzi2jytwxs5bmga3de/1000x1000.jpg")!, URL(string: "https://audius-content-4.figment.io/content/baeaaaiqsedfbog4wqmevpuhqt4ubovicj3og6tlvc77lzi2jytwxs5bmga3de/1000x1000.jpg")!, URL(string: "https://v.monophonic.digital/content/baeaaaiqsedfbog4wqmevpuhqt4ubovicj3og6tlvc77lzi2jytwxs5bmga3de/1000x1000.jpg")!], duration: 175, genre: "Dubstep", permalink: URL(string: "https://audius.co/HEXEDOFFICIAL/hexed-x-rockie-fresh-911")!, streamURL: URL(string: "https://api.audius.co/v1/tracks/8ZWdO6W/stream?app_name=Auralis")!),
    ]

    static let allTimeTracks: [Track] = [
        Track(id: "G0wyE", title: "Kliptown Empyrean", artistID: "eAZl3", artistName: "Skrillex", artistHandle: "Skrillex", artistAvatarURLs: [URL(string: "https://audius-content-3.figment.io/content/QmSAsYQXuvjjN8JRdA64NLxgJvtDBRrh6phywrW8BtjyUe/1000x1000.jpg")!, URL(string: "https://v.monophonic.digital/content/QmSAsYQXuvjjN8JRdA64NLxgJvtDBRrh6phywrW8BtjyUe/1000x1000.jpg")!], artworkURLs: [URL(string: "https://val019.open-audio-validator.com/content/QmSYdDTzSkFiVm9yWL7o9MfP4Qon4iSReDayK4KGQTPZDm/1000x1000.jpg")!, URL(string: "https://val008.open-audio-validator.com/content/QmSYdDTzSkFiVm9yWL7o9MfP4Qon4iSReDayK4KGQTPZDm/1000x1000.jpg")!, URL(string: "https://v.monophonic.digital/content/QmSYdDTzSkFiVm9yWL7o9MfP4Qon4iSReDayK4KGQTPZDm/1000x1000.jpg")!], duration: 226, genre: "Electronic", permalink: URL(string: "https://audius.co/Skrillex/kliptown-empyrean-98562")!, streamURL: URL(string: "https://api.audius.co/v1/tracks/G0wyE/stream?app_name=Auralis")!),
        Track(id: "LKWVl", title: "Hard Feelings", artistID: "L52zJ", artistName: "Miquela", artistHandle: "miquela", artistAvatarURLs: [URL(string: "https://audius-creator-13.theblueprint.xyz/content/QmXfBfjspZbSUPyHjFVLysdpY5LgnGKjGWmmtJ3ybtEdnn/1000x1000.jpg")!, URL(string: "https://val011.open-audio-validator.com/content/QmXfBfjspZbSUPyHjFVLysdpY5LgnGKjGWmmtJ3ybtEdnn/1000x1000.jpg")!], artworkURLs: [URL(string: "https://validator.soundmaxx.xyz/content/QmTuPEc5AArdPBLduC4tiTNsLbbyusXy74UFJKiSsLVbJD/1000x1000.jpg")!, URL(string: "https://val006.open-audio-validator.com/content/QmTuPEc5AArdPBLduC4tiTNsLbbyusXy74UFJKiSsLVbJD/1000x1000.jpg")!, URL(string: "https://v.monophonic.digital/content/QmTuPEc5AArdPBLduC4tiTNsLbbyusXy74UFJKiSsLVbJD/1000x1000.jpg")!], duration: 180, genre: "Pop", permalink: URL(string: "https://audius.co/miquela/hard-feelings-79604")!, streamURL: URL(string: "https://api.audius.co/v1/tracks/LKWVl/stream?app_name=Auralis")!),
        Track(id: "y8NWZ", title: "More Than Enough", artistID: "DXQ6R", artistName: "Alina Baraz", artistHandle: "alinabaraz", artistAvatarURLs: [URL(string: "https://audius.zeogrid.com/content/QmbYc9rTyaFjvkoozMmwgkvCyjgCNd2bUnRiNsq1wbhn6v/1000x1000.jpg")!, URL(string: "https://val010.open-audio-validator.com/content/QmbYc9rTyaFjvkoozMmwgkvCyjgCNd2bUnRiNsq1wbhn6v/1000x1000.jpg")!], artworkURLs: [URL(string: "https://audius-01.staked.cloud/content/QmNNVSgeCdbkF1cqaYVz4wDYFwRXgMUJx5TDBu8613xvPz/1000x1000.jpg")!, URL(string: "https://v.monophonic.digital/content/QmNNVSgeCdbkF1cqaYVz4wDYFwRXgMUJx5TDBu8613xvPz/1000x1000.jpg")!, URL(string: "https://val003.open-audio-validator.com/content/QmNNVSgeCdbkF1cqaYVz4wDYFwRXgMUJx5TDBu8613xvPz/1000x1000.jpg")!], duration: 152, genre: "R&B/Soul", permalink: URL(string: "https://audius.co/alinabaraz/more-than-enough-97935")!, streamURL: URL(string: "https://api.audius.co/v1/tracks/y8NWZ/stream?app_name=Auralis")!),
    ]

    static let playlists: [CatalogPlaylist] = [
        CatalogPlaylist(id: "2lPg60p", name: "Protokoll 180", ownerID: "Jb3aNWo", ownerName: "SYNTHETIKAOS", ownerHandle: "SynthetiKaos", ownerAvatarURLs: [URL(string: "https://val004.open-audio-validator.com/content/baeaaaiqsecfmznanpgtsk4jkahvb7xastaoeifiz6pr7gkyctdkmwjfsm4u3e/1000x1000.jpg")!, URL(string: "https://v.monophonic.digital/content/baeaaaiqsecfmznanpgtsk4jkahvb7xastaoeifiz6pr7gkyctdkmwjfsm4u3e/1000x1000.jpg")!], artworkURLs: [URL(string: "https://val010.open-audio-validator.com/content/baeaaaiqseagiewibjqyppeiv22vnjqwyqhoyqqmfles4wrxjucsyws4epkclg/1000x1000.jpg")!, URL(string: "https://v.monophonic.digital/content/baeaaaiqseagiewibjqyppeiv22vnjqwyqhoyqqmfles4wrxjucsyws4epkclg/1000x1000.jpg")!], trackCount: 9, isAlbum: false, description: "", permalink: URL(string: "https://audius.co/SynthetiKaos/playlist/protokoll-180")!),
        CatalogPlaylist(id: "DOPRl", name: "Hot & New on Audius🔥", ownerID: "eJ57D", ownerName: "Audius", ownerHandle: "Audius", ownerAvatarURLs: [URL(string: "https://audius-content-7.figment.io/content/01KH6RG3Y0Y748QFHF3R9FP31V/1000x1000.jpg")!, URL(string: "https://val018.open-audio-validator.com/content/01KH6RG3Y0Y748QFHF3R9FP31V/1000x1000.jpg")!], artworkURLs: [URL(string: "https://validator.soundmaxx.xyz/content/01KH6XGYQ8T86WPVSMN21NECWB/1000x1000.jpg")!, URL(string: "https://v.monophonic.digital/content/01KH6XGYQ8T86WPVSMN21NECWB/1000x1000.jpg")!], trackCount: 20, isAlbum: false, description: "All the latest hot & new tracks on Audius! Buckle in for a trip through various genres featuring artists you love and new artists you are about to discover. 🔥", permalink: URL(string: "https://audius.co/Audius/playlist/hot-new-on-audius%F0%9F%94%A5")!),
        CatalogPlaylist(id: "Pk9GxxJ", name: "Spider Den", ownerID: "q59R17b", ownerName: "Eggwise", ownerHandle: "MrEgg", ownerAvatarURLs: [URL(string: "https://audius-creator-17.theblueprint.xyz/content/01JWEEYKFWFT11NVBVB6RANF13/1000x1000.jpg")!, URL(string: "https://v.audius.rickyrombo.com/content/01JWEEYKFWFT11NVBVB6RANF13/1000x1000.jpg")!], artworkURLs: [URL(string: "https://val012.open-audio-validator.com/content/baeaaaiqsedptzhyq6snk5q3kcairfgxlhjyr2x6fz572stzwyd3aawqmg65rw/1000x1000.jpg")!, URL(string: "https://audius-creator-13.theblueprint.xyz/content/baeaaaiqsedptzhyq6snk5q3kcairfgxlhjyr2x6fz572stzwyd3aawqmg65rw/1000x1000.jpg")!], trackCount: 7, isAlbum: false, description: "For all the UK wubs, grit and grime lurking in the dark!", permalink: URL(string: "https://audius.co/MrEgg/playlist/spider-den")!),
        CatalogPlaylist(id: "gbA9aWv", name: "Is This One Of My Episodes", ownerID: "2zWwGoZ", ownerName: "Ronnie Stelly", ownerHandle: "ronniestelly", ownerAvatarURLs: [URL(string: "https://audius-nodes.com/content/baeaaaiqseawdlnwt6xdtpfmdshc2t2dsbux3zfum2wkl2nrpmaadt6ffe425a/1000x1000.jpg")!, URL(string: "https://v.monophonic.digital/content/baeaaaiqseawdlnwt6xdtpfmdshc2t2dsbux3zfum2wkl2nrpmaadt6ffe425a/1000x1000.jpg")!], artworkURLs: [URL(string: "https://audius-content-9.figment.io/content/baeaaaiqsec47uqujfqbqn6zq6cuyury24uwqn2j3cncbycwibdcdl2sece3ey/1000x1000.jpg")!, URL(string: "https://audius-creator-1.theblueprint.xyz/content/baeaaaiqsec47uqujfqbqn6zq6cuyury24uwqn2j3cncbycwibdcdl2sece3ey/1000x1000.jpg")!], trackCount: 2, isAlbum: true, description: "This EP captures two sides of the same struggle of losing control and trying to take it back.\nThe first song reflects modern frustration of wasting money, re...", permalink: URL(string: "https://audius.co/ronniestelly/album/is-this-one-of-my-episodes")!),
    ]

    static let artist = Artist(
        id: "O5lQz",
        name: "@iLLPeTiLL",
        handle: "iLLPeTiLL",
        avatarURLs: [URL(string: "https://audius-content-9.figment.io/content/baeaaaiqseb7bvkecmpxxz3xbgt6vefpyx7ikvui5t65vpngwq2jnfgghiosi6/1000x1000.jpg")!, URL(string: "https://v.monophonic.digital/content/baeaaaiqseb7bvkecmpxxz3xbgt6vefpyx7ikvui5t65vpngwq2jnfgghiosi6/1000x1000.jpg")!],
        bannerURLs: [],
        bio: "Professional Music Producer/DJ  Dubstep/Swagstep/Trap/HipHop/EDM Producer.",
        followerCount: 1227,
        trackCount: 49,
        permalink: URL(string: "https://audius.co/iLLPeTiLL")!
    )

    static let lyrics: Lyrics = {
        let firstWords = [
            LyricsWord(text: "We're", startTime: 0.2, endTime: 0.55),
            LyricsWord(text: "no", startTime: 0.6, endTime: 0.85),
            LyricsWord(text: "strangers", startTime: 0.9, endTime: 1.45),
            LyricsWord(text: "to", startTime: 1.5, endTime: 1.7),
            LyricsWord(text: "love", startTime: 1.75, endTime: 2.4)
        ]
        let secondWords = [
            LyricsWord(text: "You", startTime: 2.8, endTime: 3.05),
            LyricsWord(text: "know", startTime: 3.1, endTime: 3.4),
            LyricsWord(text: "the", startTime: 3.45, endTime: 3.65),
            LyricsWord(text: "rules", startTime: 3.7, endTime: 4.15),
            LyricsWord(text: "and", startTime: 4.2, endTime: 4.45),
            LyricsWord(text: "so", startTime: 4.5, endTime: 4.7),
            LyricsWord(text: "do", startTime: 4.75, endTime: 4.95),
            LyricsWord(text: "I", startTime: 5.0, endTime: 5.25)
        ]
        let thirdWords = [
            LyricsWord(text: "A", startTime: 5.8, endTime: 5.95),
            LyricsWord(text: "full", startTime: 6.0, endTime: 6.3),
            LyricsWord(text: "commitment's", startTime: 6.35, endTime: 7.0),
            LyricsWord(text: "what", startTime: 7.05, endTime: 7.3),
            LyricsWord(text: "I'm", startTime: 7.35, endTime: 7.6),
            LyricsWord(text: "thinking", startTime: 7.65, endTime: 8.1),
            LyricsWord(text: "of", startTime: 8.15, endTime: 8.4)
        ]
        let first = LyricsLine(
            text: "We're no strangers to love",
            startTime: 0.2,
            endTime: 2.6,
            words: firstWords,
            backgroundLines: [
                LyricsLine(text: "(Ooh, give you up)", startTime: 1.3, endTime: 2.4)
            ]
        )
        let second = LyricsLine(
            text: "You know the rules and so do I",
            startTime: 2.8,
            endTime: 5.5,
            words: secondWords
        )
        let third = LyricsLine(
            text: "A full commitment's what I'm thinking of",
            startTime: 5.8,
            endTime: 8.6,
            words: thirdWords
        )
        return Lyrics(
            trackTitle: "Never Gonna Give You Up",
            artistName: "Rick Astley",
            albumName: "Whenever You Need Somebody",
            duration: 213,
            lines: [first, second, third],
            isInstrumental: false,
            language: "en",
            source: LyricsSourceInfo(
                providerID: .amll,
                providerName: "AMLL TTML DB",
                providerHomepage: LyricsProviderID.amll.homepage,
                resultURL: URL(string: "https://github.com/amll-dev/amll-ttml-db"),
                creditText: "Lyrics from AMLL TTML DB"
            ),
            contributors: [
                LyricsContributor(
                    name: "PreviewAuthor",
                    role: "AMLL lyric author",
                    url: URL(string: "https://github.com/PreviewAuthor")
                )
            ]
        )
    }()

    static let instrumentalLyrics: Lyrics = Lyrics(
        trackTitle: "Instrumental Preview",
        artistName: "Auralis",
        albumName: nil,
        duration: 180,
        lines: [],
        isInstrumental: true,
        language: nil,
        source: LyricsSourceInfo(
            providerID: .lrclib,
            providerName: "LRCLIB",
            providerHomepage: LyricsProviderID.lrclib.homepage
        ),
        contributors: []
    )

    static let shelves: [DiscoverShelf] = [
        DiscoverShelf(
            id: "trending",
            title: "Trending this week",
            subtitle: "The most played tracks on Audius right now.",
            tracks: Array(tracks.prefix(5))
        ),
        DiscoverShelf(
            id: "all-time",
            title: "All-time favorites",
            subtitle: "The tracks that stayed on top.",
            tracks: allTimeTracks
        )
    ]

    static let searchResults = SearchResults(
        query: "electronic",
        tracks: Array(tracks.prefix(4)),
        artists: [artist],
        playlists: Array(playlists.prefix(2))
    )

    @MainActor
    static func library() -> LibraryStore {
        let library = LibraryStore(fileURL: nil)
        for track in tracks.prefix(4).reversed() {
            library.toggleFavorite(track)
        }
        if let playlist = library.createPlaylist(name: "Late Night Drive", notes: "Windows down, volume up.") {
            for track in tracks.prefix(3) {
                library.add(track, to: playlist.id)
            }
        }
        if let playlist = library.createPlaylist(name: "Sunday Slowdown") {
            library.add(tracks[2], to: playlist.id)
            library.add(tracks[4], to: playlist.id)
        }
        for track in tracks.prefix(3).reversed() {
            library.recordRecent(track)
        }
        for track in tracks.prefix(2).reversed() {
            library.recordRecent(track)
        }
        library.recordSearch("lo-fi")
        library.recordSearch("electronic")
        library.toggleFollow(artist)
        return library
    }

    @MainActor
    static func emptyLibrary() -> LibraryStore {
        LibraryStore(fileURL: nil)
    }

    @MainActor
    static func player(library: LibraryStore) -> PlayerStore {
        let player = PlayerStore(library: library, stateURL: nil, loadImmediately: false)
        player.configureForPreview(tracks: tracks, startingAt: 0, title: "Trending this week")
        return player
    }
}

/// Injects preview stores into a view. Views that need the shared player and
/// library can be previewed without touching the real on-disk files.
@MainActor
struct PreviewShell<Content: View>: View {
    @StateObject private var library: LibraryStore
    @StateObject private var player: PlayerStore
    @StateObject private var lyricsSettings: LyricsSettingsStore
    @StateObject private var theme: ThemeStore
    @StateObject private var ui: AppUIState
    private let content: @MainActor (LibraryStore, PlayerStore) -> Content

    init(@ViewBuilder content: @escaping @MainActor (LibraryStore, PlayerStore) -> Content) {
        let library = PreviewData.library()
        let player = PreviewData.player(library: library)
        _library = StateObject(wrappedValue: library)
        _player = StateObject(wrappedValue: player)
        _lyricsSettings = StateObject(wrappedValue: LyricsSettingsStore(fileURL: nil, observeRoute: false))
        _theme = StateObject(wrappedValue: ThemeStore(fileURL: nil))
        _ui = StateObject(wrappedValue: AppUIState())
        self.content = content
    }

    var body: some View {
        content(library, player)
            .environmentObject(library)
            .environmentObject(player)
            .environmentObject(lyricsSettings)
            .environmentObject(theme)
            .environmentObject(ui)
            .tint(Theme.accent)
    }
}
