import SwiftUI
import UIKit

/// Loads cached artwork through `ArtworkCache`, trying mirror URLs in order.
/// Callers size this view; it fills whatever square or rectangle it is given.
struct ArtworkView: View {
    let urls: [URL]
    var cornerRadius: CGFloat = Theme.artworkCornerRadius
    var symbol: String = "waveform"
    var placeholderColors: [Color] = [Color(hex: 0x2A2140), Color(hex: 0x5B3FD6), Color(hex: 0xB81F45)]

    @State private var image: UIImage?

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .interpolation(.medium)
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                } else {
                    placeholder(size: proxy.size)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
        .task(id: urls.first) {
            image = nil
            guard urls.first != nil else { return }
            let loaded = await ArtworkCache.shared.image(for: urls)
            if !Task.isCancelled {
                image = loaded
            }
        }
    }

    private func placeholder(size: CGSize) -> some View {
        let shortest = min(size.width, size.height)
        return ZStack {
            LinearGradient(colors: placeholderColors, startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: symbol)
                .font(.system(size: max(shortest * 0.26, 12), weight: .semibold))
                .foregroundStyle(.white.opacity(0.86))
        }
    }
}

#Preview("Artwork Placeholder") {
    ArtworkView(urls: [])
        .frame(width: 180, height: 180)
        .padding()
        .background(Color(.systemBackground))
}
