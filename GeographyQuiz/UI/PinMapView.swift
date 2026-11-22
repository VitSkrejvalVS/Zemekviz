import SwiftUI

struct PinMapView: View {
    let land: CountryMapRegion
    let rivers: [ProjectedRiver]
    let pins: [MapPinTarget]
    let eligibleIDs: Set<String>
    let mode: GameMode
    let feedback: MapTapFeedback
    @Binding var camera: MapCamera
    let onTap: (String) -> Void
    @GestureState private var magnification: MagnifyGesture.Value?
    @GestureState private var translation: CGSize = .zero
    @Environment(\.colorScheme) private var colorScheme

    private var neutralColor: Color { mode == .rivers ? Palette.mapRiver : Palette.mapHighlight }
    private var pinPrefix: String { mode == .rivers ? "river.pin." : "wonder.pin." }
    private func viewport(_ size: CGSize) -> MapViewport {
        var displayed = camera
        if let magnification {
            displayed.zoom(by: magnification.magnification,
                around: CGPoint(x: magnification.startAnchor.x * size.width, y: magnification.startAnchor.y * size.height),
                bounds: land.bounds, size: size, maximum: 96)
        }
        return MapViewport(bounds: land.bounds, size: size, zoom: displayed.zoom,
                           offset: displayed.offset, translation: translation)
    }
    private func color(_ id: String) -> Color {
        switch feedback.temporary {
        case .correct(let correct) where id == correct: return Palette.correct
        case .incorrect(let selected, _) where id == selected: return Palette.incorrect
        case .incorrect(_, let correct) where id == correct: return Palette.correct
        default: return feedback.completed.contains(id) ? Palette.correct : neutralColor
        }
    }
    private func activate(_ group: MapPinGroup, viewport: MapViewport) {
        guard magnification == nil else { return }
        if group.members.count == 1 {
            onTap(group.members[0].id)
        } else {
            camera.zoom(by: 2, around: group.point, bounds: land.bounds, size: viewport.size, maximum: 96)
            camera.pan(by: .init(x: (viewport.size.width / 2 - group.point.x) / viewport.size.width,
                                 y: (viewport.size.height / 2 - group.point.y) / viewport.size.height))
        }
    }
    var body: some View {
        GeometryReader { geometry in
            let view = viewport(geometry.size)
            let groups = MapPinLayout.groups(pins: pins, eligibleIDs: eligibleIDs, viewport: view)
            ZStack {
                Canvas { graphics, size in
                    var world = graphics
                    world.clip(to: Path(CGRect(origin: .zero, size: size)))
                    world.translateBy(x: view.origin.x, y: view.origin.y)
                    world.scaleBy(x: view.scale, y: view.scale)
                    world.clip(to: Path(land.clipPath))
                    for shape in land.shapes {
                        world.fill(Path(shape.path), with: .color(Palette.mapLand), style: FillStyle(eoFill: true))
                    }
                    for shape in land.shapes {
                        world.stroke(Path(shape.path), with: .color(Palette.mapBorder), lineWidth: (colorScheme == .light ? 1.2 : 0.7) / view.scale)
                    }
                    for river in rivers {
                        world.stroke(Path(river.path), with: .color(color(river.id).opacity(eligibleIDs.contains(river.id) ? 1 : 0.45)),
                                     style: StrokeStyle(lineWidth: 2 / view.scale, lineCap: .round, lineJoin: .round))
                    }
                }
                .background(Palette.mapWater)
                .accessibilityHidden(true)
                ForEach(groups) { group in
                    Button {
                        guard let hit = MapPinLayout.hit(at: group.point, groups: groups, size: geometry.size) else { return }
                        activate(hit, viewport: view)
                    } label: {
                        ZStack {
                            Circle().fill(Palette.background)
                            Circle().strokeBorder(group.members.count == 1 ? color(group.members[0].id) : neutralColor, lineWidth: 2)
                            if group.members.count > 1 {
                                Text("\(group.members.count)").font(.system(size: 10, weight: .bold)).foregroundStyle(Palette.ink)
                            } else {
                                Circle().fill(color(group.members[0].id)).frame(width: 6, height: 6)
                            }
                        }.frame(width: 16, height: 16)
                        .frame(width: 44, height: 44).contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .position(group.point)
                    .highPriorityGesture(SpatialTapGesture(count: 2).onEnded { _ in })
                    .accessibilityLabel(group.members.count == 1 ? group.members[0].nameCs : "Přiblížit skupinu \(group.members.count) \(mode == .rivers ? "řek" : "míst")")
                    .accessibilityIdentifier("\(pinPrefix)\(group.id)")
                }
                VStack {
                    HStack {
                        Spacer()
                        HStack(spacing: 4) {
                            mapButton("plus", label: "Přiblížit mapu", id: "country.zoomIn") { camera.zoom(by: 1.6, maximum: 96) }
                            mapButton("minus", label: "Oddálit mapu", id: "country.zoomOut") { camera.zoom(by: 1/1.6, maximum: 96) }
                            mapButton("arrow.counterclockwise", label: "Obnovit výchozí mapu", id: "country.resetMap") { camera.reset() }
                        }
                    }
                    Spacer(minLength: 0)
                    HStack {
                        Spacer()
                        Text("\(Int(camera.zoom * 100)) %").font(.caption2.monospacedDigit())
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge).padding(6)
                            .background(Palette.card, in: Capsule()).accessibilityIdentifier("country.zoomState")
                    }
                }.padding(8)
            }
            .contentShape(Rectangle())
            .highPriorityGesture(DragGesture(minimumDistance: 6)
                .updating($translation) { value, state, _ in state = value.translation }
                .onEnded { camera.pan(by: .init(x: $0.translation.width / max(1, geometry.size.width), y: $0.translation.height / max(1, geometry.size.height))) })
            .simultaneousGesture(MagnifyGesture().updating($magnification) { value, state, _ in state = value }
                .onEnded { value in
                    camera.zoom(by: value.magnification,
                        around: CGPoint(x: value.startAnchor.x * geometry.size.width, y: value.startAnchor.y * geometry.size.height),
                        bounds: land.bounds, size: geometry.size, maximum: 96)
                })
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.mapBorder.opacity(0.5)))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(mode == .rivers ? "river.map" : "wonder.map")
    }
    private func mapButton(_ icon: String, label: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 17, weight: .bold)).frame(width: 44, height: 44)
                .foregroundStyle(Palette.ink).background(Palette.background, in: RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Palette.mapBorder))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(label).accessibilityIdentifier(id)
    }
}
