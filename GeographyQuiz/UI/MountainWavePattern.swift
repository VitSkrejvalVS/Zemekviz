import SwiftUI

/// Pattern geometry lives in screen points, then uses the inverse map transform.
/// Zoom changes neither wavelength, spacing nor visible stroke width.
enum MountainWavePattern {
    static let wavelength = 22.0
    static let amplitude = 2.4
    static let spacing = 10.0
    static let strokeWidth = 1.1
    /// CGSize itself is Hashable only from iOS 18; the app supports iOS 17.
    private struct SizeKey: Hashable {
        let width: CGFloat
        let height: CGFloat
    }
    private static var cached: [SizeKey: Path] = [:]

    static func screenPath(size: CGSize) -> Path {
        let key = SizeKey(width: size.width, height: size.height)
        if let path = cached[key] { return path }
        let angle = -25.0 * Double.pi / 180
        let c = cos(angle), s = sin(angle)
        let radius = hypot(size.width, size.height)
        let k = 2 * Double.pi / wavelength
        func point(_ u: Double, _ v: Double) -> CGPoint {
            CGPoint(x: size.width / 2 + u * c - v * s, y: size.height / 2 + u * s + v * c)
        }
        var path = Path()
        for row in stride(from: -radius, through: radius, by: spacing) {
            var u = -radius
            path.move(to: point(u, row + amplitude * sin(k * u)))
            let step = wavelength / 4
            while u < radius {
                let end = min(radius, u + step), h = end - u
                let a = row + amplitude * sin(k * u), b = row + amplitude * sin(k * end)
                path.addCurve(to: point(end, b),
                              control1: point(u + h / 3, a + amplitude * k * cos(k * u) * h / 3),
                              control2: point(end - h / 3, b - amplitude * k * cos(k * end) * h / 3))
                u = end
            }
        }
        if cached.count >= 4 { cached.removeAll(keepingCapacity: true) }
        cached[key] = path
        return path
    }
    static func path(in viewport: MapViewport) -> Path {
        screenPath(size: viewport.size).applying(CGAffineTransform(a: 1 / viewport.scale, b: 0, c: 0, d: 1 / viewport.scale,
                                                                tx: -viewport.origin.x / viewport.scale,
                                                                ty: -viewport.origin.y / viewport.scale))
    }
}
