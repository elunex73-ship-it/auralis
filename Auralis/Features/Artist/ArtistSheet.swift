import SwiftUI

/// Sheet wrapper for opening an artist from a song row without leaving the
/// current screen.
struct ArtistSheet: View {
    let artist: Artist
    var model: ArtistDetailViewModel? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ArtistDetailView(artist: artist, model: model)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Done") {
                            dismiss()
                        }
                        .fontWeight(.semibold)
                    }
                }
        }
        .presentationDragIndicator(.visible)
    }
}

#Preview("Artist Sheet") {
    PreviewShell { _, _ in
        ArtistSheet(artist: PreviewData.artist, model: .preview())
    }
}
