import SwiftUI

/// A 2x2 cover for a playlist. Missing cells keep the placeholder gradient,
/// which gives new playlists a consistent look before any songs are added.
struct MosaicArtworkView: View {
    let artworkURLs: [[URL]]
    var cornerRadius: CGFloat = Theme.artworkCornerRadius

    var body: some View {
        GeometryReader { proxy in
            let cellWidth = proxy.size.width / 2
            let cellHeight = proxy.size.height / 2
            let cells = (0..<4).map { index in
                index < artworkURLs.count ? artworkURLs[index] : []
            }

            ZStack(alignment: .topLeading) {
                ForEach(0..<4, id: \.self) { index in
                    ArtworkView(urls: cells[index], cornerRadius: 0, symbol: "music.note")
                        .frame(width: cellWidth, height: cellHeight)
                        .offset(
                            x: CGFloat(index % 2) * cellWidth,
                            y: CGFloat(index / 2) * cellHeight
                        )
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityHidden(true)
    }
}

#Preview("Mosaic Artwork") {
    MosaicArtworkView(artworkURLs: [])
        .frame(width: 180, height: 180)
        .padding()
        .background(Color(.systemBackground))
}
