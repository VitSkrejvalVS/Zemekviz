import SwiftUI

struct CountryMapView: View {
    let context: CountryQuestionContext
    @Binding var camera: MapCamera
    @Binding var focused: Bool
    @GestureState private var magnification: CGFloat = 1
    @GestureState private var translation: CGSize = .zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var isSea: Bool {
        if case .sea = context.question.subject { return true }
        return false
    }

    var body: some View {
        GeometryReader { geometry in
            let map=context.map
            let detail=map.needsDetail(for:context.countryID)
            let bounds=focused ? map.detailBounds(for:context.countryID):map.bounds
            ZStack(alignment:.bottomLeading) {
                mapCanvas(map,bounds:bounds,size:geometry.size,interactive:true)
                    .contentShape(Rectangle())
                    .gesture(MagnificationGesture().updating($magnification) { value,state,_ in state=value }
                        .onEnded { camera.zoom(by:Double($0)) })
                    .simultaneousGesture(DragGesture(minimumDistance:5).updating($translation) { value,state,_ in state=value.translation }
                        .onEnded { camera.pan(by:MapPoint(x:Double($0.translation.width/max(1,geometry.size.width)),y:Double($0.translation.height/max(1,geometry.size.height)))) })
                    .accessibilityElement(children:.ignore)
                    .accessibilityLabel("Slepá mapa: \(context.region.title). Zvýrazněné území určuje otázku.")
                    .accessibilityIdentifier("country.map.\(context.region.rawValue)")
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
                        VStack(spacing:4) {
                            HStack(spacing:4) {
                                mapButton("plus",label:"Přiblížit mapu",id:"country.zoomIn") { camera.zoom(by:1.6) }
                                mapButton("minus",label:"Oddálit mapu",id:"country.zoomOut") { camera.zoom(by:1/1.6) }
                            }
                            HStack(spacing:4) {
                                mapButton("scope",label:focused ? "Zobrazit celý kontinent":"Přiblížit zvýrazněné území",id:"country.focus") { focused.toggle(); camera.reset() }
                                mapButton("arrow.counterclockwise",label:"Obnovit výchozí mapu",id:"country.resetMap") { focused=false; camera.reset() }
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
            .clipShape(RoundedRectangle(cornerRadius:24))
            .overlay(RoundedRectangle(cornerRadius:24).strokeBorder(Palette.mapBorder.opacity(0.5)))
        }
    }
    private func mapButton(_ icon: String,label: String,id: String,action: @escaping () -> Void) -> some View {
        Button(action:action) {
            Image(systemName:icon).font(.system(size: 17, weight: .bold)).frame(width:44,height:44)
                .foregroundStyle(Palette.highlight).background(Palette.card,in:RoundedRectangle(cornerRadius:10))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(label).accessibilityIdentifier(id)
    }
    private func drawHighlight(_ target: ProjectedMapShape, in graphics: GraphicsContext, scale: Double) {
        let path = Path(target.path)
        graphics.fill(path, with: .color(Palette.mapHighlight), style: FillStyle(eoFill: true))
        graphics.stroke(path, with: .color(Palette.mapHighlight), lineWidth: 1.3 / scale)
    }

    private func mapCanvas(_ map: CountryMapRegion,bounds: MapBounds,size: CGSize,interactive: Bool) -> some View {
        Canvas { graphics, actualSize in
            let z=interactive ? min(16,max(1,camera.zoom*Double(magnification))):1
            let base=min(max(1,actualSize.width-20)/bounds.width,max(1,actualSize.height-20)/bounds.height)
            let scale=base*z
            let rawX=interactive ? camera.offset.x*actualSize.width+Double(translation.width):0
            let rawY=interactive ? camera.offset.y*actualSize.height+Double(translation.height):0
            // Clamp using the actual fitted map extents, including letterboxing.
            let limitX=max(0,(bounds.width*scale-actualSize.width)/2)
            let limitY=max(0,(bounds.height*scale-actualSize.height)/2)
            let offsetX=min(limitX,max(-limitX,rawX)), offsetY=min(limitY,max(-limitY,rawY))
            graphics.clip(to:Path(CGRect(origin:.zero,size:actualSize)))
            graphics.translateBy(x:actualSize.width/2+offsetX,y:actualSize.height/2+offsetY)
            graphics.scaleBy(x:scale,y:scale)
            graphics.translateBy(x:-bounds.center.x,y:-bounds.center.y)
            graphics.clip(to:Path(map.clipPath))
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
        .background(colorScheme == .light ? Palette.mapWater : .clear)
    }
}
