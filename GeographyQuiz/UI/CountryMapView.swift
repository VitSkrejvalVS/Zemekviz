import SwiftUI

struct CountryMapView: View {
    let context: CountryQuestionContext
    @Binding var camera: MapCamera
    @Binding var focused: Bool
    var tapFeedback: MapTapFeedback? = nil
    var onMapTap: ((String) -> Void)? = nil
    var studySelection: String? = nil
    @GestureState private var magnification: MagnifyGesture.Value?
    @GestureState private var translation: CGSize = .zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var zoomLimit: Double { tapFeedback == nil ? 16 : 96 }

    private var isSea: Bool {
        if case .sea = context.question.subject { return true }
        return false
    }

    var body: some View {
        GeometryReader { geometry in
            let map=context.map
            let detail = tapFeedback == nil && map.needsDetail(for: context.countryID)
            let bounds = tapFeedback == nil && focused ? map.detailBounds(for: context.countryID) : map.bounds
            ZStack(alignment: .bottomLeading) {
                let drag = DragGesture(minimumDistance: 6)
                    .updating($translation) { value, state, _ in state = value.translation }
                    .onEnded {
                        camera.pan(by: MapPoint(x: $0.translation.width / max(1, geometry.size.width),
                                                y: $0.translation.height / max(1, geometry.size.height)))
                    }
                let tap = SpatialTapGesture().onEnded { value in
                    guard let onMapTap, magnification == nil, let id = map.hitID(at: value.location,
                        viewport: viewport(bounds: bounds, size: geometry.size, interactive: true), isSea: isSea) else { return }
                    onMapTap(id)
                }
                mapCanvas(map, bounds: bounds, size: geometry.size, interactive: true)
                    .contentShape(RoundedRectangle(cornerRadius: 12))
                    .gesture(drag.exclusively(before: tap))
                    .simultaneousGesture(MagnifyGesture().updating($magnification) { value, state, _ in state = value }
                        .onEnded { value in
                            camera.zoom(by: value.magnification,
                                        around: CGPoint(x: value.startAnchor.x * geometry.size.width,
                                                        y: value.startAnchor.y * geometry.size.height),
                                        bounds: bounds, size: geometry.size, maximum: zoomLimit)
                        })
                    .accessibilityElement(children: .ignore)
                    .accessibilityDirectTouch(tapFeedback != nil)
                    .accessibilityLabel(tapFeedback == nil
                        ? "Slepá mapa: \((context.question.mode == .usStates ? "USA" : context.region.title)). Zvýrazněné území určuje otázku."
                        : "Slepá mapa: \((context.question.mode == .usStates ? "USA" : context.region.title)). Klepněte na hledané území.")
                    .accessibilityIdentifier(tapFeedback == nil ? "country.map.\(context.region.rawValue)" : "mapTap.map")
                if detail && !focused {
                    VStack(alignment:.leading,spacing:3) {
                        Text("Detail").font(.caption2.bold()).foregroundStyle(.secondary)
                        mapCanvas(map,bounds:map.detailBounds(for:context.countryID),
                                  size:CGSize(width: min(160,geometry.size.width*0.42),height:min(112,geometry.size.height*0.43)),interactive:false)
                            .frame(width:min(160,geometry.size.width*0.42),height:min(112,geometry.size.height*0.43))
                    }.padding(6).background(Palette.card,in:RoundedRectangle(cornerRadius:12))
                        .overlay(RoundedRectangle(cornerRadius:12).stroke(Palette.mapBorder))
                        .padding(10).allowsHitTesting(false).accessibilityHidden(true)
                }
                VStack {
                    HStack {
                        Spacer()
                        HStack(spacing: 4) {
                            mapButton("plus", label: "Přiblížit mapu", id: "country.zoomIn") {
                                camera.zoom(by: 1.6, maximum: zoomLimit)
                            }
                            mapButton("minus", label: "Oddálit mapu", id: "country.zoomOut") {
                                camera.zoom(by: 1/1.6, maximum: zoomLimit)
                            }
                            if tapFeedback == nil {
                                mapButton("scope", label: focused ? "Zobrazit celý kontinent" : "Přiblížit zvýrazněné území",
                                          id: "country.focus") { focused.toggle(); camera.reset() }
                            }
                            mapButton("arrow.counterclockwise", label: "Obnovit výchozí mapu", id: "country.resetMap") {
                                focused = false
                                camera.reset()
                            }
                        }
                    }
                    Spacer(minLength:0)
                    HStack {
                        Spacer()
                        Text("\(Int(camera.zoom*100)) %").font(.caption2.monospacedDigit())
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge).padding(6)
                            .background(Palette.card,in:Capsule()).accessibilityIdentifier("country.zoomState")
                    }
                }.padding(8)
            }
            .background(Palette.background)
            .clipShape(RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(Palette.mapBorder.opacity(0.5)))
        }
    }
    private func mapButton(_ icon: String,label: String,id: String,action: @escaping () -> Void) -> some View {
        Button(action:action) {
            Image(systemName:icon).font(.system(size: 17, weight: .bold)).frame(width:44,height:44)
                .foregroundStyle(Palette.ink).background(Palette.background, in: RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Palette.mapBorder))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(label).accessibilityIdentifier(id)
    }
    private func drawHighlight(_ target: ProjectedMapShape, in graphics: GraphicsContext, scale: Double) {
        let path = Path(target.path)
        graphics.fill(path, with: .color(Palette.mapHighlight), style: FillStyle(eoFill: true))
        graphics.stroke(path, with: .color(Palette.mapHighlight), lineWidth: 1.3 / scale)
    }

    private func viewport(bounds: MapBounds, size: CGSize, interactive: Bool) -> MapViewport {
        var displayedCamera = interactive ? camera : MapCamera()
        if interactive, let magnification {
            displayedCamera.zoom(by: magnification.magnification,
                                 around: CGPoint(x: magnification.startAnchor.x * size.width,
                                                 y: magnification.startAnchor.y * size.height),
                                 bounds: bounds, size: size, maximum: zoomLimit)
        }
        return MapViewport(bounds: bounds, size: size, zoom: displayedCamera.zoom,
                           offset: displayedCamera.offset, translation: interactive ? translation : .zero)
    }

    static func seaStripes(in viewport: MapViewport) -> Path {
        var stripes = Path()
        for x in stride(from: -viewport.size.height, through: viewport.size.width, by: 10) {
            stripes.move(to: CGPoint(x: x, y: 0))
            stripes.addLine(to: CGPoint(x: x + viewport.size.height, y: viewport.size.height))
        }
        // Keep stripe spacing in screen points, even while zooming and panning.
        return stripes.applying(CGAffineTransform(a: 1 / viewport.scale, b: 0, c: 0, d: 1 / viewport.scale,
                                                 tx: -viewport.origin.x / viewport.scale,
                                                 ty: -viewport.origin.y / viewport.scale))
    }

    private func drawTapMap(_ map: CountryMapRegion, feedback: MapTapFeedback, in graphics: GraphicsContext, viewport: MapViewport) {
        if context.question.mode == .mountainRanges {
            drawMountainMap(map, feedback: feedback, in: graphics, viewport: viewport)
            return
        }
        let scale = viewport.scale
        let border = colorScheme == .light ? 1.2 : 0.7
        let stripes = isSea ? Self.seaStripes(in: viewport) : Path()
        if !isSea { drawLand(map, in: graphics, scale: scale, border: border) }
        // Paint the same smaller-area priority used for taps. A pending sea
        // remains neutral even where it overlaps a filled, larger sea.
        for shape in map.selectableShapes.reversed() {
            let fill: Color?
            switch feedback.temporary {
            case _ where context.question.mode == .usStates && feedback.completed.contains(shape.id): fill = Palette.correct.opacity(0.75)
            case .correct(let id) where id == shape.id: fill = Palette.correct
            case .incorrect(let selected, _) where selected == shape.id: fill = Palette.incorrect
            default:
                if feedback.completed.contains(shape.id) {
                    fill = isSea ? Palette.correct : Palette.correct.opacity(0.75)
                } else {
                    fill = isSea ? Palette.mapWater : nil
                }
            }
            if let fill {
                graphics.fill(Path(shape.path), with: .color(fill), style: FillStyle(eoFill: true))
            }
            if isSea {
                var striped = graphics
                striped.clip(to: Path(shape.path), style: FillStyle(eoFill: true))
                striped.stroke(stripes, with: .color(Palette.mapBorder.opacity(0.5)), lineWidth: 1 / scale)
                graphics.stroke(Path(shape.path), with: .color(Palette.mapBorder), lineWidth: 2 / scale)
            }
        }
        if !isSea {
            for shape in map.shapes {
                graphics.stroke(Path(shape.path), with: .color(Palette.mapBorder.opacity(0.7)), lineWidth: border / scale)
            }
        }
        switch feedback.temporary {
        case .correct(let id):
            if let shape = map.shape(for: id) {
                graphics.stroke(Path(shape.path), with: .color(Palette.correct), lineWidth: 2 / scale)
            }
        case .incorrect(_, let correct):
            if let correct, let shape = map.shape(for: correct) {
                if context.question.mode == .usStates {
                    graphics.fill(Path(shape.path), with: .color(Palette.correct), style: FillStyle(eoFill: true))
                }
                graphics.stroke(Path(shape.path), with: .color(Palette.correct), lineWidth: 2.5 / scale)
            }
        case nil: break
        }
        if isSea { drawLand(map, in: graphics, scale: scale, border: border) }
    }

    private func drawMountainMap(_ map: CountryMapRegion, feedback: MapTapFeedback,
                                 in graphics: GraphicsContext, viewport: MapViewport) {
        drawLand(map, in: graphics, scale: viewport.scale, border: colorScheme == .light ? 1.2 : 0.7)
        let waves = MountainWavePattern.path(in: viewport)
        for shape in map.selectableShapes.reversed() {
            let color: Color
            switch feedback.temporary {
            case .correct(let id) where id == shape.id: color = Palette.correct
            case .incorrect(let selected, _) where selected == shape.id: color = Palette.incorrect
            case .incorrect(_, let correct) where correct == shape.id: color = Palette.correct
            default:
                color = feedback.completed.contains(shape.id) ? Palette.correct
                    : studySelection == shape.id ? Palette.mapHighlight : Palette.mapMountain
            }
            let polygon = Path(shape.path)
            var clipped = graphics
            clipped.clip(to: polygon, style: FillStyle(eoFill: true))
            clipped.fill(polygon, with: .color(color.opacity(0.08)), style: FillStyle(eoFill: true))
            clipped.stroke(waves, with: .color(color), lineWidth: MountainWavePattern.strokeWidth / viewport.scale)
            graphics.stroke(polygon, with: .color(color), lineWidth: 1.2 / viewport.scale)
        }
    }

    private func drawLand(_ map: CountryMapRegion, in graphics: GraphicsContext, scale: Double, border: Double) {
        for shape in map.shapes {
            graphics.fill(Path(shape.path), with: .color(Palette.mapLand), style: FillStyle(eoFill: true))
        }
        for shape in map.shapes {
            graphics.stroke(Path(shape.path), with: .color(Palette.mapBorder), lineWidth: border / scale)
        }
    }

    private func mapCanvas(_ map: CountryMapRegion, bounds: MapBounds, size: CGSize, interactive: Bool) -> some View {
        Canvas { graphics, actualSize in
            let viewport = viewport(bounds: bounds, size: actualSize, interactive: interactive)
            let scale = viewport.scale
            graphics.clip(to: Path(CGRect(origin: .zero, size: actualSize)))
            graphics.translateBy(x: viewport.origin.x, y: viewport.origin.y)
            graphics.scaleBy(x: scale, y: scale)
            graphics.clip(to: Path(map.clipPath))
            if let tapFeedback {
                drawTapMap(map, feedback: tapFeedback, in: graphics, viewport: viewport)
                return
            }
            let target = map.shape(for: context.countryID)
            // Paint the water first so land polygons mask small differences in the coastlines.
            if isSea, let target { drawHighlight(target, in: graphics, scale: scale) }
            let neighbors = map.shapes.filter { $0.id != context.countryID }
            for shape in neighbors {
                graphics.fill(Path(shape.path), with: .color(Palette.mapLand), style: FillStyle(eoFill: true))
            }
            // Draw borders after the fills so adjacent countries cannot cover the stroke.
            let borderWidth = colorScheme == .light ? 1.2 : 0.7
            for shape in neighbors {
                graphics.stroke(Path(shape.path), with: .color(Palette.mapBorder), lineWidth: borderWidth / scale)
            }
            if let target {
                if !isSea { drawHighlight(target, in: graphics, scale: scale) }
                if interactive && map.needsDetail(for:context.countryID) && !focused && camera.zoom<1.1 {
                    let center=target.largestBounds.center
                    let marker=CGRect(x:center.x-7/scale,y:center.y-7/scale,width:14/scale,height:14/scale)
                    graphics.stroke(Path(ellipseIn:marker),with:.color(Palette.mapHighlight),lineWidth:1.4/scale)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .background(Palette.mapWater)
    }
}
