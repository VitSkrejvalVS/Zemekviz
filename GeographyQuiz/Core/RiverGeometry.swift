import Foundation
import CoreGraphics

struct RiverLineGeometry: Decodable {
    let paths: [[MapCoordinate]]
    enum CodingKeys: String, CodingKey { case type, coordinates }
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(String.self, forKey: .type) {
        case "LineString": paths = [try container.decode([MapCoordinate].self, forKey: .coordinates)]
        case "MultiLineString": paths = try container.decode([[MapCoordinate]].self, forKey: .coordinates)
        default: throw RiverDataError.invalid("typ geometrie")
        }
        guard !paths.isEmpty, paths.allSatisfy({ $0.count >= 2 && $0.first != $0.last }) else {
            throw RiverDataError.invalid("prázdná nebo uzavřená řeka")
        }
        for (previous, next) in zip(paths, paths.dropFirst()) where previous.last != next.first {
            throw RiverDataError.invalid("nespojené úseky")
        }
        for path in paths {
            for (a, b) in zip(path, path.dropFirst()) {
                let delta = min(abs(a.longitude - b.longitude), 360 - abs(a.longitude - b.longitude))
                guard a != b, delta <= 5, abs(a.latitude - b.latitude) <= 5 else {
                    throw RiverDataError.invalid("nesouvislý tok")
                }
            }
        }
    }

    func projected(in window: MapWindow) throws -> CGPath {
        let result = CGMutablePath()
        let projection = MapProjection(window: window)
        for path in paths {
            for (a, b) in zip(path, path.dropFirst()) {
                let ax = window.longitudeNearCenter(a.longitude)
                var bx = window.longitudeNearCenter(b.longitude)
                if bx - ax > 180 { bx -= 360 }
                if bx - ax < -180 { bx += 360 }
                // Clip open segments, including dateline crossings, without closing polygons.
                for shift in [-360.0, 0, 360] {
                    let x = ax + shift, endX = bx + shift
                    let dx = endX - x, dy = b.latitude - a.latitude
                    var low = 0.0, high = 1.0
                    var visible = true
                    for (p, q) in [(-dx, x - window.west), (dx, window.east - x),
                                   (-dy, a.latitude - window.south), (dy, window.north - a.latitude)] {
                        if p == 0 { if q < 0 { visible = false }; continue }
                        let t = q / p
                        if p < 0 { low = max(low, t) } else { high = min(high, t) }
                    }
                    guard visible, low < high else { continue }
                    let start = try projection.project(.init(longitude: x + low * dx, latitude: a.latitude + low * dy))
                    let end = try projection.project(.init(longitude: x + high * dx, latitude: a.latitude + high * dy))
                    result.move(to: start.cgPoint)
                    result.addLine(to: end.cgPoint)
                }
            }
        }
        return result
    }
}

struct ProjectedRiver {
    let river: River
    let path: CGPath
    let pin: MapPoint
    var id: String { river.id }
}
final class RiverMapRegion {
    let region: Continent
    let land: CountryMapRegion
    let rivers: [ProjectedRiver]
    init(region: Continent, land: CountryMapRegion, rivers: [ProjectedRiver]) {
        self.region = region; self.land = land; self.rivers = rivers
    }
    var pins: [MapPinTarget] {
        rivers.map { MapPinTarget(id: $0.id, nameCs: $0.river.nameCs, pin: $0.pin) }
    }
    func groups(eligibleIDs: Set<String>, viewport: MapViewport) -> [MapPinGroup] {
        MapPinLayout.groups(pins: pins, eligibleIDs: eligibleIDs, viewport: viewport)
    }
    func hit(at point: CGPoint, groups: [MapPinGroup], size: CGSize) -> MapPinGroup? {
        MapPinLayout.hit(at: point, groups: groups, size: size)
    }
}
