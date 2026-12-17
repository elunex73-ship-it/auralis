import SwiftUI
import UIKit

/// A plain RGB color used by the palette extractor. Keeping components as
/// Doubles makes the value trivially sendable across concurrency domains.
struct RGBColor: Sendable, Hashable {
    let red: Double
    let green: Double
    let blue: Double

    init(_ red: Double, _ green: Double, _ blue: Double) {
        self.red = min(max(red, 0), 1)
        self.green = min(max(green, 0), 1)
        self.blue = min(max(blue, 0), 1)
    }

    init(uiColor: UIColor) {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        if uiColor.getRed(&r, green: &g, blue: &b, alpha: &a) {
            self.init(Double(r), Double(g), Double(b))
        } else {
            self.init(0.4, 0.4, 0.5)
        }
    }

    var luminance: Double {
        0.2126 * red + 0.7152 * green + 0.0722 * blue
    }

    var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }

    func mixed(with other: RGBColor, amount: Double) -> RGBColor {
        let t = min(max(amount, 0), 1)
        return RGBColor(
            red + (other.red - red) * t,
            green + (other.green - green) * t,
            blue + (other.blue - blue) * t
        )
    }

    /// Adjusts saturation and brightness while keeping the hue.
    func adjusted(saturation: Double, brightness: Double) -> RGBColor {
        let color = UIColor(red: red, green: green, blue: blue, alpha: 1)
        var hue: CGFloat = 0
        var sat: CGFloat = 0
        var bri: CGFloat = 0
        var alpha: CGFloat = 0
        color.getHue(&hue, saturation: &sat, brightness: &bri, alpha: &alpha)
        let adjusted = UIColor(
            hue: hue,
            saturation: min(max(CGFloat(saturation), 0), 1),
            brightness: min(max(CGFloat(brightness), 0), 1),
            alpha: 1
        )
        return RGBColor(uiColor: adjusted)
    }
}

/// Four colors pulled from the current cover art.
struct ArtworkPalette: Sendable, Equatable, Hashable {
    let primary: RGBColor
    let secondary: RGBColor
    let accent: RGBColor
    let deep: RGBColor

    /// Original Auralis colors, also used before artwork is available.
    static let aurora = ArtworkPalette(
        primary: RGBColor(0.33, 0.20, 0.72),
        secondary: RGBColor(0.06, 0.44, 0.62),
        accent: RGBColor(0.95, 0.36, 0.49),
        deep: RGBColor(0.07, 0.05, 0.17)
    )

    /// Samples the image at 24x24 and builds a small, readable palette.
    /// The work is deliberately tiny so it can run on the main actor.
    static func extract(from image: UIImage) -> ArtworkPalette {
        guard let cgImage = image.cgImage else { return Theme.ambientPalette }

        let width = 24
        let height = 24
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        let drewImage: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .low
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drewImage else { return Theme.ambientPalette }

        var totalR = 0.0
        var totalG = 0.0
        var totalB = 0.0
        var totalCount = 0.0

        struct Bucket {
            var weight = 0.0
            var r = 0.0
            var g = 0.0
            var b = 0.0
        }
        var buckets = [Bucket](repeating: Bucket(), count: 12)

        for index in stride(from: 0, to: pixels.count, by: 4) {
            let alpha = Double(pixels[index + 3]) / 255
            guard alpha > 0.2 else { continue }
            let r = Double(pixels[index]) / 255
            let g = Double(pixels[index + 1]) / 255
            let b = Double(pixels[index + 2]) / 255

            totalR += r
            totalG += g
            totalB += b
            totalCount += 1

            let (hue, saturation, value) = hsv(r: r, g: g, b: b)
            // Bright highlights and deep shadows are poor accent candidates.
            guard saturation > 0.12, value > 0.12, value < 0.97 else { continue }
            let bucketIndex = min(max(Int(hue * 12), 0), 11)
            let weight = saturation * (0.45 + value)
            buckets[bucketIndex].weight += weight
            buckets[bucketIndex].r += r * weight
            buckets[bucketIndex].g += g * weight
            buckets[bucketIndex].b += b * weight
        }

        guard totalCount > 0 else { return Theme.ambientPalette }

        let average = RGBColor(totalR / totalCount, totalG / totalCount, totalB / totalCount)
        let ranked = buckets.enumerated()
            .filter { $0.element.weight > 0.001 }
            .sorted { $0.element.weight > $1.element.weight }

        func averageColor(of bucket: Bucket) -> RGBColor {
            RGBColor(bucket.r / bucket.weight, bucket.g / bucket.weight, bucket.b / bucket.weight)
        }

        let accentSource = ranked.first.map { averageColor(of: $0.element) } ?? average
        var accent = accentSource.adjusted(
            saturation: min(max(accentSource.saturationBoosted, 0.55), 0.95),
            brightness: min(max(accentSource.brightnessValue, 0.55), 0.82)
        )

        var secondarySource = average
        if let top = ranked.first {
            let topHue = hue(of: averageColor(of: top.element))
            if let other = ranked.dropFirst().first(where: { candidate in
                let distance = abs(hue(of: averageColor(of: candidate.element)) - topHue)
                let wrapped = min(distance, 1 - distance)
                return wrapped > 0.12
            }) {
                secondarySource = averageColor(of: other.element)
            } else {
                secondarySource = averageColor(of: top.element).adjusted(saturation: 0.65, brightness: 0.62)
            }
        }

        let secondary = secondarySource.adjusted(
            saturation: min(max(secondarySource.saturationBoosted, 0.45), 0.9),
            brightness: min(max(secondarySource.brightnessValue, 0.30), 0.68)
        )
        let deep = average.mixed(with: accent, amount: 0.32).adjusted(saturation: 0.85, brightness: 0.16)

        // If the cover is nearly monochrome, nudge the accent so controls stay vivid.
        if accentSource.saturationBoosted < 0.15 {
            accent = accent.mixed(with: Theme.ambientPalette.accent, amount: 0.45)
        }

        return ArtworkPalette(primary: average, secondary: secondary, accent: accent, deep: deep)
    }

    private static func hsv(r: Double, g: Double, b: Double) -> (hue: Double, saturation: Double, value: Double) {
        let maxValue = max(r, g, b)
        let minValue = min(r, g, b)
        let delta = maxValue - minValue
        var hue = 0.0
        if delta > 0.0001 {
            if maxValue == r {
                hue = ((g - b) / delta).truncatingRemainder(dividingBy: 6)
            } else if maxValue == g {
                hue = (b - r) / delta + 2
            } else {
                hue = (r - g) / delta + 4
            }
            hue /= 6
            if hue < 0 { hue += 1 }
        }
        let saturation = maxValue <= 0.0001 ? 0 : delta / maxValue
        return (hue, saturation, maxValue)
    }

    private static func hue(of color: RGBColor) -> Double {
        hsv(r: color.red, g: color.green, b: color.blue).hue
    }
}

private extension RGBColor {
    var saturationBoosted: Double {
        let color = UIColor(red: red, green: green, blue: blue, alpha: 1)
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        return Double(saturation)
    }

    var brightnessValue: Double {
        let color = UIColor(red: red, green: green, blue: blue, alpha: 1)
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        return Double(brightness)
    }
}
