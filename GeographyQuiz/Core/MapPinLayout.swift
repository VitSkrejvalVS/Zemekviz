import Foundation
import CoreGraphics

struct MapPinTarget: Identifiable {
    let id: String
    let nameCs: String
    let pin: MapPoint
}
struct MapPinGroup: Identifiable {
    let members: [MapPinTarget]
    let point: CGPoint
    var id: String { members.map(\.id).joined(separator: ",") }
}
enum MapPinLayout {
    static func groups(pins: [MapPinTarget], eligibleIDs: Set<String>, viewport: MapViewport) -> [MapPinGroup] {
        let frame = CGRect(origin: .zero, size: viewport.size)
        let pins = pins.filter { eligibleIDs.contains($0.id) && frame.insetBy(dx: 8, dy: 8).contains(viewport.screenPoint($0.pin)) }
            .sorted { $0.id < $1.id }
        var groups: [[MapPinTarget]] = []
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
            return MapPinGroup(members: members,
                point: CGPoint(x: points.map(\.x).reduce(0, +) / Double(points.count),
                               y: points.map(\.y).reduce(0, +) / Double(points.count)))
        }.sorted { $0.id < $1.id }
    }
    static func hit(at point: CGPoint, groups: [MapPinGroup], size: CGSize) -> MapPinGroup? {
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
