import SwiftUI
import AppKit

/// Colours the window takes from the current cover: four backdrop corners and
/// one accent for the single prominent control.
struct Look: Equatable {
    /// top-left, top-right, bottom-left, bottom-right
    var corners: [Color]
    var accent: Color

    static let standard = Look(
        corners: [rgb(34, 48, 104), rgb(84, 52, 128), rgb(18, 26, 66), rgb(52, 92, 150)],
        accent: rgb(96, 140, 235)
    )

    /// 3×3 colours for `MeshGradient`.
    var mesh: [Color] {
        let a = corners[0], b = corners[1], c = corners[2], d = corners[3]
        return [
            a, a.mix(with: b, by: 0.5), b,
            a.mix(with: c, by: 0.5), a.mix(with: d, by: 0.5), b.mix(with: d, by: 0.5),
            c, c.mix(with: d, by: 0.5), d,
        ]
    }

    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color {
        Color(.sRGB, red: r / 255, green: g / 255, blue: b / 255, opacity: 1)
    }

    // MARK: Extraction

    /// Average colour of each quadrant → backdrop; whole-image average → accent.
    static func from(_ image: NSImage) -> Look? {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }

        let n = 8
        var px = [UInt8](repeating: 0, count: n * n * 4)
        let drawn: Bool = px.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(
                data: buf.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            ctx.interpolationQuality = .high
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: n, height: n))
            return true
        }
        guard drawn else { return nil }

        var sum = [[Double]](repeating: [0, 0, 0], count: 4)
        for y in 0..<n {
            for x in 0..<n {
                let q = (y >= n / 2 ? 2 : 0) + (x >= n / 2 ? 1 : 0)   // row 0 of the buffer is the top
                let i = (y * n + x) * 4
                for c in 0..<3 { sum[q][c] += Double(px[i + c]) }
            }
        }
        let perQuadrant = Double(n * n / 4)
        let avg = sum.map { $0.map { $0 / perQuadrant } }
        let all = (0..<3).map { c in avg.reduce(0) { $0 + $1[c] } / 4 }

        return Look(corners: avg.map { color(backdropTone($0)) }, accent: color(accentTone(all)))
    }

    private static func color(_ c: [Double]) -> Color { rgb(c[0], c[1], c[2]) }

    private static func luma(_ c: [Double]) -> Double { 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2] }

    /// Richer and darker, so white text stays readable on top.
    private static func backdropTone(_ c: [Double]) -> [Double] {
        let l = luma(c)
        return c.map { min(max((l + ($0 - l) * 1.5) * 0.5, 0), 120) }
    }

    /// Saturated mid-bright colour that still carries a white icon.
    private static func accentTone(_ c: [Double]) -> [Double] {
        let l = luma(c)
        let s = c.map { min(max(l + ($0 - l) * 1.7, 0), 255) }
        guard let m = s.max(), m > 1 else { return [96, 140, 235] }
        var out = s.map { $0 * 190 / m }
        let lo = luma(out)
        if lo > 135 { out = out.map { $0 * 135 / lo } }
        return out
    }
}
