import SwiftUI

/// Bold rounded section title with an optional subtitle and trailing action.
struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Theme.rounded(.title2, weight: .bold))
                    .foregroundStyle(.primary)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(Theme.rounded(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows all items in this section.")
            }
        }
    }
}

#Preview("Section Header") {
    VStack(spacing: 24) {
        SectionHeader(title: "Trending this week", subtitle: "The most played tracks on Audius right now.")
        SectionHeader(title: "Your playlists", actionTitle: "See All", action: {})
    }
    .padding()
    .background(Color(.systemBackground))
}
