import SwiftUI

/// A padded, rounded glass container used for cards across the app.
struct GlassCard<Content: View>: View {
    var padding: CGFloat
    var cornerRadius: CGFloat
    var tint: Color?
    private let content: () -> Content

    init(
        padding: CGFloat = 18,
        cornerRadius: CGFloat = Theme.cardCornerRadius,
        tint: Color? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.tint = tint
        self.content = content
    }

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(cornerRadius: cornerRadius, tint: tint)
    }
}

#Preview("Glass Card") {
    ZStack {
        LinearGradient(
            colors: [Color(hex: 0x10223D), Color(hex: 0x5A1F47)],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()

        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Label("Glass card", systemImage: "sparkles")
                    .font(Theme.rounded(.headline, weight: .bold))
                Text("A translucent surface over the color of the current album.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
    }
}
