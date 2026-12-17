import AVKit
import SwiftUI

/// The system AirPlay route picker. AVPlayer routes audio automatically once
/// the listener picks an output here.
struct AirPlayRoutePicker: UIViewRepresentable {
    var tint: UIColor = .label

    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.prioritizesVideoDevices = false
        picker.backgroundColor = .clear
        picker.tintColor = tint
        picker.activeTintColor = tint
        picker.accessibilityLabel = "AirPlay audio output"
        picker.setContentHuggingPriority(.required, for: .horizontal)
        picker.setContentHuggingPriority(.required, for: .vertical)
        return picker
    }

    func updateUIView(_ picker: AVRoutePickerView, context: Context) {
        picker.tintColor = tint
        picker.activeTintColor = tint
        picker.accessibilityLabel = "AirPlay audio output"
    }
}

#Preview("AirPlay Route Picker") {
    AirPlayRoutePicker()
        .frame(width: 48, height: 48)
        .padding()
        .background(Color(.systemBackground))
}
