import SwiftUI

enum BannerStyle: Equatable {
    case info
    case error

    var systemImage: String {
        switch self {
        case .info: return "wifi.slash"
        case .error: return "exclamationmark.triangle.fill"
        }
    }

    var iconColor: Color {
        switch self {
        case .info: return Theme.accent
        case .error: return Color(hex: 0xB45309)
        }
    }
}

/// Compact glass banner for offline notices and playback errors.
struct ErrorBanner: View {
    let message: String
    var style: BannerStyle = .error
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: style.systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(style.iconColor)
                .padding(.top, 1)
                .accessibilityHidden(true)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(Theme.rounded(.footnote, weight: .bold))
                    .foregroundStyle(Theme.accent)
                    .buttonStyle(.plain)
                    .padding(.top, 1)
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
        .glassSurface(cornerRadius: 20)
        .accessibilityElement(children: .contain)
    }
}

#Preview("Error Banner") {
    VStack(spacing: 16) {
        ErrorBanner(
            message: "You're offline. Showing the catalog saved on this device.",
            style: .info,
            actionTitle: "Retry",
            action: {}
        )
        ErrorBanner(
            message: "The stream timed out. Check your connection and try again.",
            style: .error,
            actionTitle: "Retry",
            action: {}
        )
    }
    .padding()
    .background(Color(.systemBackground))
}
