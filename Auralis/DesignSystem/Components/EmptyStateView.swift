import SwiftUI

/// Centered empty or error state with a glass icon badge and optional action.
struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: systemImage)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 76, height: 76)
                .glassSurface(shape: Circle())
                .accessibilityHidden(true)

            Text(title)
                .font(Theme.rounded(.title3, weight: .bold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .glassButtonStyle(prominent: true)
                    .padding(.top, 4)
            }
        }
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .frame(maxWidth: 440)
        .frame(maxWidth: .infinity)
    }
}

#Preview("Empty State") {
    EmptyStateView(
        systemImage: "heart",
        title: "No favorites yet",
        message: "Tap the heart on any song to keep it close.",
        actionTitle: "Browse music",
        action: {}
    )
    .padding()
    .background(Color(.systemBackground))
}
