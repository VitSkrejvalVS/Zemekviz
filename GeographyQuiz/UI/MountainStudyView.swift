import SwiftUI

struct MountainStudyView: View {
    @ObservedObject var model: AppViewModel
    @State private var region: Continent = .europe
    @State private var layer = 0
    @State private var selection: String?
    @State private var camera = MapCamera()
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var layers: [Int] { Set(model.mountainRanges.filter { $0.regions.contains(region) }.map(\.layer)).sorted() }
    private var selected: MountainRange? { model.mountainRanges.first { $0.id == selection } }

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 12) {
                HStack {
                    Button { model.home() } label: { Label("Menu", systemImage: "chevron.left") }
                        .frame(minHeight: 44).accessibilityIdentifier("mountains.study.home")
                    Spacer()
                    Text("Studovat pohoří").font(.headline)
                }
                AtlasRule()
                HStack {
                    Picker("Oblast", selection: $region) {
                        ForEach(Continent.playable) { Text($0.title).tag($0) }
                    }.accessibilityIdentifier("mountains.study.region")
                    Spacer()
                    Picker("Vrstva", selection: $layer) {
                        ForEach(layers, id: \.self) { Text(MountainRange.layerTitle($0)).tag($0) }
                    }.accessibilityIdentifier("mountains.study.layer")
                }.pickerStyle(.menu)
                if sizeClass == .regular && geometry.size.width > geometry.size.height {
                    HStack(spacing: 20) {
                        map.frame(width: geometry.size.width * 0.62)
                        ScrollView { information }.frame(maxWidth: .infinity)
                    }
                } else {
                    map.frame(height: max(240, geometry.size.height * 0.48))
                    ScrollView { information }.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }.padding(.horizontal, 22).padding(.vertical, 8)
        }
        .onAppear { region = model.settings.continent ?? .europe }
        .onChange(of: region) { _, _ in layer = 0; selection = nil; camera.reset() }
        .onChange(of: layer) { _, _ in selection = nil; camera.reset() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mountains.study.screen")
    }
    @ViewBuilder private var map: some View {
        if let context = model.mountainStudyContext(region: region, layer: layer) {
            CountryMapView(context: context, camera: $camera, focused: .constant(false),
                           tapFeedback: .init(completed: [], temporary: nil), onMapTap: { selection = $0 },
                           studySelection: selection)
        } else {
            ContentUnavailableView("Mapa není dostupná", systemImage: "map")
        }
    }
    private var information: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let range = selected {
                Text(range.nameCs).font(AtlasTypography.display(38))
                    .accessibilityIdentifier("mountains.study.name")
                Text(range.nameEn).font(.subheadline).foregroundStyle(Palette.muted)
                AtlasRule()
                Text("Kontinent: \(range.regions.map(\.title).joined(separator: ", "))")
                if !range.countries.isEmpty { Text("Státy: \(range.countries.joined(separator: ", "))") }
                if let peak = range.highestPeak { Text("Nejvyšší vrchol: \(peak)") }
                if let elevation = range.highestElevationMeters { Text("Nadmořská výška: \(elevation.formatted()) m") }
                if let parentID = range.parentID, let parent = model.mountainRanges.first(where: { $0.id == parentID }) {
                    Text("Horský systém: \(parent.nameCs)")
                }
                Text(range.descriptionCs).fixedSize(horizontal: false, vertical: true)
                DisclosureGroup("Zdroje a vymezení") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Hranice pohoří jsou orientační. GMBA Mountain Inventory v2.0, Snethlage a kol. (2022), CC BY 4.0. Výběr a zjednodušení pro Zeměkvíz.")
                        SourceLink("GMBA – data a autoři", destination: URL(string: "https://doi.org/10.48601/earthenv-t9k2-1407")!)
                        if let q = range.wikidataID {
                            SourceLink("Studijní údaje – Wikidata (CC0)", destination: URL(string: "https://www.wikidata.org/wiki/\(q)")!)
                        }
                        Text("Typ ve zdroji: \(range.featureType == "highland" ? "vysočina" : range.featureType == "mountainSystem" ? "horský systém" : "pohoří")")
                    }.font(.footnote)
                }
            } else {
                Text("Prozkoumejte horské systémy").font(AtlasTypography.display(32))
                Text("Klepněte na vlnkované území a zobrazte informace. Menší pohoří najdete v nabídce vrstev; mapu můžete přiblížit.")
                    .foregroundStyle(Palette.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
    }
}
