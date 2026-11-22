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
struct RiverPinGroup: Identifiable {
    let members: [ProjectedRiver]
    let point: CGPoint
    var id: String { members.map(\.id).joined(separator: ",") }
}
final class RiverMapRegion {
    let region: Continent
    let land: CountryMapRegion
    let rivers: [ProjectedRiver]
    init(region: Continent, land: CountryMapRegion, rivers: [ProjectedRiver]) {
        self.region = region; self.land = land; self.rivers = rivers
    }
    func groups(eligibleIDs: Set<String>, viewport: MapViewport) -> [RiverPinGroup] {
        let frame = CGRect(origin: .zero, size: viewport.size)
        let pins = rivers.filter { eligibleIDs.contains($0.id) && frame.insetBy(dx: 8, dy: 8).contains(viewport.screenPoint($0.pin)) }
            .sorted { $0.id < $1.id }
        var groups: [[ProjectedRiver]] = []
        for pin in pins {
            var members = [pin]
            var changed = true
            while changed {
                changed = false
                for index in groups.indices.reversed() {
                    if groups[index].contains(where: { other in members.contains { member in
                        let a = viewport.screenPoint(other.pin), b = viewport.screenPoint(member.pin)
                        return hypot(a.x - b.x, a.y - b.y) < 44
                    } }) {
                        members += groups.remove(at: index)
                        changed = true
                    }
                }
            }
            groups.append(members.sorted { $0.id < $1.id })
        }
        return groups.map { members in
            let points = members.map { viewport.screenPoint($0.pin) }
            return RiverPinGroup(members: members,
                point: CGPoint(x: points.map(\.x).reduce(0, +) / Double(points.count),
                               y: points.map(\.y).reduce(0, +) / Double(points.count)))
        }.sorted { $0.id < $1.id }
    }
    func hit(at point: CGPoint, groups: [RiverPinGroup], size: CGSize) -> RiverPinGroup? {
        guard CGRect(origin: .zero, size: size).contains(point),
              !CGRect(x: size.width - 156, y: 0, width: 156, height: 60).contains(point),
              !CGRect(x: size.width - 80, y: size.height - 48, width: 80, height: 48).contains(point) else { return nil }
        return groups.filter { hypot($0.point.x - point.x, $0.point.y - point.y) <= 22 }
            .min { a, b in
                let da = hypot(a.point.x - point.x, a.point.y - point.y)
                let db = hypot(b.point.x - point.x, b.point.y - point.y)
                return da == db ? a.id < b.id : da < db
            }
    }
}
