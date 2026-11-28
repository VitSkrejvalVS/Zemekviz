import Foundation
import CoreGraphics

enum CountryMapError: LocalizedError {
    case missingResource, invalidGeometry(String), duplicateID(String), missingCountries([String]), unrenderable(String), contextMismatch
    var errorDescription: String? {
        switch self {
        case .missingResource: return "Soubor slepé mapy se nepodařilo načíst."
        case .invalidGeometry(let reason): return "Mapová data nejsou platná: \(reason)."
        case .duplicateID(let id): return "Mapová data obsahují duplicitní označení \(id)."
        case .missingCountries(let ids): return "V mapových datech chybí státy: \(ids.joined(separator: ", "))."
        case .unrenderable(let id): return "Území \(id) nelze v příslušné mapě zobrazit."
        case .contextMismatch: return "Mapa a nabídka odpovědí neodpovídají aktuální otázce."
        }
    }
}
struct MapCoordinate: Equatable, Decodable {
    let longitude: Double
    let latitude: Double
    init(longitude: Double, latitude: Double) { self.longitude = longitude; self.latitude = latitude }
    init(from decoder: Decoder) throws {
        let values = try decoder.singleValueContainer().decode([Double].self)
        guard values.count >= 2, values[0].isFinite, values[1].isFinite,
              (-180...180).contains(values[0]), (-90...90).contains(values[1]) else { throw CountryMapError.invalidGeometry("souřadnice") }
        self.init(longitude: values[0], latitude: values[1])
    }
}
/// Polygon rings are kept in order: exterior first, then any holes.
struct MapGeometry: Decodable {
    let polygons: [[[MapCoordinate]]]
    enum CodingKeys: String, CodingKey { case type, coordinates }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(String.self, forKey: .type) {
        case "Polygon": polygons = [try c.decode([[MapCoordinate]].self, forKey: .coordinates)]
        case "MultiPolygon": polygons = try c.decode([[[MapCoordinate]]].self, forKey: .coordinates)
        default: throw CountryMapError.invalidGeometry("nepodporovaný typ geometrie")
        }
        guard !polygons.isEmpty, polygons.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0.count >= 4 && $0.first == $0.last } }) else {
            throw CountryMapError.invalidGeometry("neuzavřený nebo prázdný polygon")
        }
    }
}
struct MapPoint: Equatable {
    var x: Double
    var y: Double
    static let zero = MapPoint(x: 0, y: 0)
    var cgPoint: CGPoint { CGPoint(x: x, y: y) }
}
struct MapBounds: Equatable {
    let minX: Double
    let minY: Double
    let maxX: Double
    let maxY: Double
    var width: Double { maxX-minX }
    var height: Double { maxY-minY }
    var center: MapPoint { MapPoint(x: (minX+maxX)/2, y: (minY+maxY)/2) }
    var isValid: Bool { [minX,minY,maxX,maxY].allSatisfy(\.isFinite) && width > 0 && height > 0 }
    func expanded(by fraction: Double) -> MapBounds {
        MapBounds(minX: minX-width*fraction, minY: minY-height*fraction, maxX: maxX+width*fraction, maxY: maxY+height*fraction)
    }
    static func enclosing(_ points: [MapPoint]) -> MapBounds? {
        guard let first = points.first else { return nil }
        var a=first.x, b=first.y, c=first.x, d=first.y
        for p in points { a=min(a,p.x); b=min(b,p.y); c=max(c,p.x); d=max(d,p.y) }
        let result = MapBounds(minX:a,minY:b,maxX:c,maxY:d)
        return result.isValid ? result : nil
    }
}
struct MapWindow {
    let west: Double
    let east: Double
    let south: Double
    let north: Double
    let centerLongitude: Double
    let centerLatitude: Double
    func longitudeNearCenter(_ value: Double) -> Double {
        var delta = (value-centerLongitude).truncatingRemainder(dividingBy: 360)
        if delta > 180 { delta -= 360 }; if delta < -180 { delta += 360 }
        return centerLongitude+delta
    }
}
extension Continent {
    /// Fixed primary-region frames exclude distant overseas territories from fitting.
    var mapWindow: MapWindow {
        switch self {
        case .europe: return MapWindow(west:-27,east:65,south:33,north:82,centerLongitude:20,centerLatitude:55)
        case .asia: return MapWindow(west:25,east:180,south:-12,north:83,centerLongitude:100,centerLatitude:36)
        case .africa: return MapWindow(west:-26,east:64,south:-36,north:38,centerLongitude:20,centerLatitude:0)
        case .northAmerica: return MapWindow(west:-190,east:-45,south:4,north:84,centerLongitude:-110,centerLatitude:43)
        case .southAmerica: return MapWindow(west:-92,east:-32,south:-58,north:14,centerLongitude:-62,centerLatitude:-20)
        case .oceania: return MapWindow(west:110,east:218,south:-50,north:31,centerLongitude:162,centerLatitude:-14)
        }
    }
}
/// Lambert azimuthal equal-area projection. One isotropic screen scale is applied later.
struct MapProjection {
    let window: MapWindow
    init(region: Continent) { window = region.mapWindow }
    init(window: MapWindow) { self.window = window }
    func project(_ coordinate: MapCoordinate) throws -> MapPoint {
        guard coordinate.longitude.isFinite, coordinate.latitude.isFinite, (-90...90).contains(coordinate.latitude) else {
            throw CountryMapError.invalidGeometry("projekce souřadnice")
        }
        let radians = Double.pi/180
        let phi=coordinate.latitude*radians, phi0=window.centerLatitude*radians
        let delta=(window.longitudeNearCenter(coordinate.longitude)-window.centerLongitude)*radians
        let denominator=1+sin(phi0)*sin(phi)+cos(phi0)*cos(phi)*cos(delta)
        guard denominator > 0.0000001 else { throw CountryMapError.invalidGeometry("bod mimo projekci") }
        let k=sqrt(2/denominator)
        return MapPoint(x:k*cos(phi)*sin(delta), y: -k*(cos(phi0)*sin(phi)-sin(phi0)*cos(phi)*cos(delta)))
    }
    var windowPath: CGPath {
        var coordinates: [MapCoordinate]=[]
        for i in 0...40 { let f=Double(i)/40; coordinates.append(MapCoordinate(longitude:window.west+(window.east-window.west)*f,latitude:window.south)) }
        for i in 0...40 { let f=Double(i)/40; coordinates.append(MapCoordinate(longitude:window.east,latitude:window.south+(window.north-window.south)*f)) }
        for i in 0...40 { let f=Double(i)/40; coordinates.append(MapCoordinate(longitude:window.east-(window.east-window.west)*f,latitude:window.north)) }
        for i in 0...40 { let f=Double(i)/40; coordinates.append(MapCoordinate(longitude:window.west,latitude:window.north-(window.north-window.south)*f)) }
        let path=CGMutablePath()
        path.addLines(between:coordinates.compactMap { try? project($0).cgPoint }); path.closeSubpath()
        return path
    }
    var defaultBounds: MapBounds {
        var points: [MapPoint] = []
        for i in 0...40 {
            let f=Double(i)/40
            for c in [MapCoordinate(longitude:window.west+(window.east-window.west)*f,latitude:window.south),
                      MapCoordinate(longitude:window.west+(window.east-window.west)*f,latitude:window.north),
                      MapCoordinate(longitude:window.west,latitude:window.south+(window.north-window.south)*f),
                      MapCoordinate(longitude:window.east,latitude:window.south+(window.north-window.south)*f)] {
                if let p=try? project(c) { points.append(p) }
            }
        }
        return MapBounds.enclosing(points) ?? MapBounds(minX:-1,minY:-1,maxX:1,maxY:1)
    }
}
/// Display clipping only. Source polygons remain unchanged in the bundled GeoJSON.
enum MapClipper {
    static func clip(_ ring: [MapCoordinate], to w: MapWindow) -> [MapCoordinate] {
        var points=ring.dropLast().map { MapPoint(x:w.longitudeNearCenter($0.longitude),y:$0.latitude) }
        for edge in 0..<4 {
            guard !points.isEmpty else { return [] }
            let input=points; points=[]
            func inside(_ p: MapPoint) -> Bool {
                switch edge { case 0: return p.x >= w.west; case 1: return p.x <= w.east; case 2: return p.y >= w.south; default: return p.y <= w.north }
            }
            func intersection(_ a: MapPoint,_ b: MapPoint) -> MapPoint {
                if edge < 2 {
                    let x=edge==0 ? w.west:w.east; let delta=b.x-a.x
                    let t=abs(delta)<1e-15 ? 0:(x-a.x)/delta
                    return MapPoint(x:x,y:a.y+t*(b.y-a.y))
                }
                let y=edge==2 ? w.south:w.north; let delta=b.y-a.y
                let t=abs(delta)<1e-15 ? 0:(y-a.y)/delta
                return MapPoint(x:a.x+t*(b.x-a.x),y:y)
            }
            var a=input[input.count-1]
            for b in input {
                if inside(b) { if !inside(a) { points.append(intersection(a,b)) }; points.append(b) }
                else if inside(a) { points.append(intersection(a,b)) }
                a=b
            }
        }
        guard points.count >= 3 else { return [] }
        points.append(points[0])
        return points.map { MapCoordinate(longitude:$0.x,latitude:$0.y) }
    }
}
struct ProjectedMapShape {
    let id: String
    let path: CGPath
    let bounds: MapBounds
    let largestBounds: MapBounds
    let tapPolygons: [(path: CGPath, bounds: MapBounds)]
    let area: Double
    func contains(_ point: MapPoint) -> Bool {
        guard (bounds.minX...bounds.maxX).contains(point.x), (bounds.minY...bounds.maxY).contains(point.y) else { return false }
        return path.contains(point.cgPoint, using: .evenOdd)
    }

    func squaredCoastDistance(to point: MapPoint, maximumPolygonSize: Double = .infinity) -> Double {
        var nearest = Double.infinity
        for polygon in tapPolygons where polygon.bounds.width < maximumPolygonSize && polygon.bounds.height < maximumPolygonSize {
            var first = MapPoint.zero
            var previous = MapPoint.zero
            func measure(_ end: MapPoint) {
                let dx = end.x - previous.x, dy = end.y - previous.y
                let length = dx * dx + dy * dy
                let t = length > 0 ? min(1, max(0, ((point.x - previous.x) * dx + (point.y - previous.y) * dy) / length)) : 0
                let x = point.x - previous.x - t * dx, y = point.y - previous.y - t * dy
                nearest = min(nearest, x * x + y * y)
                previous = end
            }
            polygon.path.applyWithBlock { element in
                switch element.pointee.type {
                case .moveToPoint:
                    first = MapPoint(x: element.pointee.points[0].x, y: element.pointee.points[0].y)
                    previous = first
                case .addLineToPoint:
                    measure(MapPoint(x: element.pointee.points[0].x, y: element.pointee.points[0].y))
                case .closeSubpath: measure(first)
                default: break // Projected polygon paths contain only straight segments.
                }
            }
        }
        return nearest
    }

    init(featureID: String, projectedPolygons: [[[[Double]]]]) throws {
        let path = CGMutablePath()
        var points: [MapPoint] = []
        var parts: [(path: CGPath, bounds: MapBounds)] = []
        var largest: (area: Double, bounds: MapBounds)?
        var totalArea = 0.0
        for polygon in projectedPolygons {
            guard !polygon.isEmpty else { throw CountryMapError.invalidGeometry(featureID) }
            let part = CGMutablePath()
            var outerBounds: MapBounds?
            var netArea = 0.0
            for (index, ring) in polygon.enumerated() {
                guard ring.count >= 4, ring.first == ring.last,
                      ring.allSatisfy({ $0.count == 2 && $0.allSatisfy(\.isFinite) }) else {
                    throw CountryMapError.invalidGeometry(featureID)
                }
                let vertices = ring.map { MapPoint(x: $0[0], y: $0[1]) }
                guard let box = MapBounds.enclosing(vertices) else { throw CountryMapError.invalidGeometry(featureID) }
                let area = abs(zip(vertices, vertices.dropFirst()).reduce(0) { $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y }) / 2
                netArea += index == 0 ? area : -area
                if index == 0 { outerBounds = box }
                part.addLines(between: vertices.map(\.cgPoint)); part.closeSubpath()
                points.append(contentsOf: vertices)
            }
            guard let box = outerBounds, netArea > 0 else { throw CountryMapError.invalidGeometry(featureID) }
            parts.append((part, box)); path.addPath(part)
            totalArea += netArea
            if netArea > (largest?.area ?? 0) { largest = (netArea, box) }
        }
        guard let box = MapBounds.enclosing(points), let largest else { throw CountryMapError.unrenderable(featureID) }
        id = featureID; self.path = path; bounds = box; largestBounds = largest.bounds
        tapPolygons = parts; area = totalArea
    }

    init?(featureID: String, geometry: MapGeometry, window: MapWindow) throws {
        let projection=MapProjection(window:window)
        var tapPolygons: [(path: CGPath, bounds: MapBounds)] = []
        let path=CGMutablePath(); var all: [MapPoint]=[]; var largest: (Double,MapBounds)?; var totalArea=0.0
        func ringArea(_ ring: [MapPoint]) -> Double {
            guard ring.count >= 4 else { return 0 }
            return abs(zip(ring,ring.dropFirst()).reduce(0) { $0+$1.0.x*$1.1.y-$1.1.x*$1.0.y })/2
        }
        for polygon in geometry.polygons {
            var rings: [[MapPoint]]=[]
            for ring in polygon {
                let clipped=MapClipper.clip(ring,to:window)
                let points=try clipped.map(projection.project)
                rings.append(points)
            }
            guard let exterior=rings.first, let box=MapBounds.enclosing(exterior), ringArea(exterior)>1e-15 else { continue }
            let net=max(0,ringArea(exterior)-rings.dropFirst().reduce(0) { $0+ringArea($1) })
            totalArea += net
            let tapPath = CGMutablePath()
            for ring in rings where ring.count >= 4 {
                tapPath.addLines(between: ring.map(\.cgPoint)); tapPath.closeSubpath()
            }
            tapPolygons.append((tapPath, box))
            if largest == nil || net > (largest?.0 ?? 0) { largest=(net,box) }
            for ring in rings where ring.count >= 4 {
                path.addLines(between:ring.map(\.cgPoint)); path.closeSubpath(); all.append(contentsOf:ring)
            }
        }
        guard let box=MapBounds.enclosing(all), let detail=largest?.1, totalArea>0 else { return nil }
        // Draw original borders, not the artificial edges created by viewport clipping.
        let original=CGMutablePath()
        for polygon in geometry.polygons {
            for ring in polygon {
                let points=try ring.map(projection.project)
                original.addLines(between:points.map(\.cgPoint)); original.closeSubpath()
            }
        }
        self.tapPolygons = tapPolygons
        id=featureID; self.path=original; bounds=box; largestBounds=detail; area=totalArea
    }
}
struct MapCamera: Equatable {
    private(set) var zoom: Double = 1
    private(set) var offset: MapPoint = .zero
    mutating func reset() { zoom=1; offset = .zero }
    mutating func zoom(by factor: Double, maximum: Double = 16) {
        guard factor.isFinite, factor>0 else { return }
        zoom=min(maximum,max(1,zoom*factor)); clamp()
    }
    mutating func zoom(by factor: Double, around anchor: CGPoint, bounds: MapBounds, size: CGSize,
                       maximum: Double) {
        guard factor.isFinite, factor > 0, size.width > 0, size.height > 0 else { return }
        let before = MapViewport(bounds: bounds, size: size, zoom: zoom, offset: offset)
        guard let point = before.projectedPoint(anchor) else { return }
        zoom(by: factor, maximum: maximum)
        let after = MapViewport(bounds: bounds, size: size, zoom: zoom)
        offset = MapPoint(x: (anchor.x - after.screenPoint(point).x) / size.width,
                          y: (anchor.y - after.screenPoint(point).y) / size.height)
        // Store the fitted, clamped pan so the next gesture starts from the visible map.
        let fitted = MapViewport(bounds: bounds, size: size, zoom: zoom, offset: offset)
        offset = MapPoint(x: (fitted.screenPoint(bounds.center).x - size.width / 2) / size.width,
                          y: (fitted.screenPoint(bounds.center).y - size.height / 2) / size.height)
    }

    mutating func pan(by delta: MapPoint) {
        guard delta.x.isFinite, delta.y.isFinite else { return }
        offset.x += delta.x; offset.y += delta.y; clamp()
    }
    private mutating func clamp() {
        let limit=(zoom-1)/2
        offset.x=min(limit,max(-limit,offset.x)); offset.y=min(limit,max(-limit,offset.y))
    }
}


// Canvas drawing and hit-testing share the same fitted viewport, including the
// clamped pan at the letterbox edges.
struct MapViewport {
    let size: CGSize
    let scale: Double
    let origin: MapPoint

    init(bounds: MapBounds, size: CGSize, zoom: Double = 1, offset: MapPoint = .zero, translation: CGSize = .zero) {
        self.size = size
        let fitted = min(max(1, size.width - 20) / bounds.width, max(1, size.height - 20) / bounds.height)
        scale = fitted * zoom
        let limitX = max(0, (bounds.width * scale - size.width) / 2)
        let limitY = max(0, (bounds.height * scale - size.height) / 2)
        let x = min(limitX, max(-limitX, offset.x * size.width + translation.width))
        let y = min(limitY, max(-limitY, offset.y * size.height + translation.height))
        origin = MapPoint(x: size.width / 2 + x - bounds.center.x * scale,
                          y: size.height / 2 + y - bounds.center.y * scale)
    }

    func projectedPoint(_ point: CGPoint) -> MapPoint? {
        guard CGRect(origin: .zero, size: size).contains(point) else { return nil }
        return MapPoint(x: (point.x - origin.x) / scale, y: (point.y - origin.y) / scale)
    }

    func screenPoint(_ point: MapPoint) -> CGPoint {
        CGPoint(x: origin.x + point.x * scale, y: origin.y + point.y * scale)
    }
}
