import SwiftUI

/// A circular glass control with a required accessibility label.
struct GlassCircleButton: View {
    let systemImage: String
    let label: String
    var size: CGFloat = 46
    var tint: Color? = nil
    var isActive: Bool = false
    var foreground: Color? = nil
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(foreground ?? (tint == nil ? Color.primary : Color.white))
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.92))
        .glassSurface(shape: Circle(), tint: tint, interactive: true)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
    }
}

#Preview("Glass Circle Buttons") {
    ZStack {
        LinearGradient(
            colors: [Color(hex: 0x281A46), Color(hex: 0x7C234F)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()

        HStack(spacing: 16) {
            GlassCircleButton(systemImage: "shuffle", label: "Shuffle", action: {})
            GlassCircleButton(
                systemImage: "repeat.1",
                label: "Repeat one",
                tint: Theme.controlTint,
                isActive: true,
                action: {}
            )
            GlassCircleButton(systemImage: "play.fill", label: "Play", size: 72, tint: Theme.controlTint, action: {})
        }
    }
}
