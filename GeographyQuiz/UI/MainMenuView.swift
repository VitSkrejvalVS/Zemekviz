import SwiftUI

struct MainMenuView: View {
    @ObservedObject var model: AppViewModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var mapHintsExpanded = true
    @State private var showsPrivacyPolicy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Zeměkvíz").font(.headline)
                    Spacer()
                    Button("Profil") { model.openProfile() }
                        .frame(minHeight: 44)
                        .accessibilityLabel("Profil hráče")
                        .accessibilityIdentifier("profile.open")
                }
                AtlasRule()
                Text("Hrát").font(AtlasTypography.display(56)).accessibilityAddTraits(.isHeader)
                topicPicker
                AtlasRule()
                if model.settings.mode != .usStates { regionPicker }
                if model.settings.mode == .rivers { riverDifficultyPicker }
                if model.settings.mode == .mountainRanges { mountainDifficultyPicker }
                AtlasRule()
                lengthPicker
                if model.showsMapTapSettings { mapHints }
                if model.settings.mode == .capitals || model.settings.mode == .aroundWorld {
                    Toggle("Zobrazovat název státu", isOn: $model.settings.showCountryName)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("settings.showCountryName")
                }
                PrimaryButton(title: "Hrát kvíz") { model.start() }
                    .accessibilityIdentifier("start")
                    .disabled(!model.canUseCount(model.settings.questionCount))
                if model.settings.mode == .mountainRanges {
                    Button { model.openMountainStudy() } label: {
                        Label("Studovat pohoří", systemImage: "book")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }.accessibilityIdentifier("mountains.study")
                }
                Text(model.countLabel(for: model.settings.continent))
                    .font(.footnote).foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity)
                if model.profileError != nil {
                    Text("Profil je nedostupný. Hry se teď neuloží do historie.")
                        .font(.footnote).foregroundStyle(Palette.muted)
                }
                DisclosureGroup("O datech a zdrojích") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("197 států: členové a pozorovatelé OSN, Kosovo a Tchaj-wan. Rusko řadíme k Evropě; Turecko, Kavkaz, Kazachstán a Kypr k Asii. Egypt patří do Afriky.")
                        Text("Pohoří: GMBA Mountain Inventory v2.0 standard, Snethlage, Geschke, Ranipeta a kol. (2022), CC BY 4.0. Výběr a zjednodušení hranic pro Zeměkvíz; hranice jsou orientační.")
                        SourceLink("GMBA: data, autoři a licence", destination: URL(string: "https://doi.org/10.48601/earthenv-t9k2-1407")!)
                        Text("Studijní údaje: Wikidata (CC0).")
                        Text("Státy USA: US Census Bureau, Cartographic Boundary Files 2024, 1:5 000 000, veřejná doména. Aljaška a Havaj jsou zobrazeny ve výřezech s odlišným měřítkem.")
                        Text("Mapy: Natural Earth, veřejná doména. Názvy a metadata: mledoze/countries, ODbL 1.0. Vlajky: hampusborgos/country-flags, veřejná doména. Zvláštní případy hlavních měst vysvětlujeme po odpovědi.")
                        SourceLink("Databáze a licence ODbL", destination: URL(string: "https://github.com/mledoze/countries")!)
                        SourceLink("Keltské moře a moře Scotia: BODC, SeaVoX v19, CC BY 4.0", destination: URL(string: "https://doi.org/10.14284/590")!)
                        SourceLink("Licence CC BY 4.0", destination: URL(string: "https://creativecommons.org/licenses/by/4.0/")!)
                        Text("Řeky: Natural Earth 1:10m, veřejná doména. České názvy: Wikidata, CC0. Kvíz obsahuje \(model.rivers.count) řek s ověřeným souvislým tokem na mapě.")
                        SourceLink("Zdroj řek a licence", destination: URL(string: "https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-rivers-lake-centerlines/")!)
                        Text("Přírodní divy: 150 míst, 25 v každé oblasti. Poloha bodů je orientační; u rozsáhlých útvarů označuje reprezentativní místo. Fotografie jsou volitelné a uložené v aplikaci.")
                        DisclosureGroup("Fotografické zdroje") {
                            WonderPhotoCreditsView(wonders: model.wonders).padding(.top, 8)
                        }.accessibilityIdentifier("wonder.creditsDisclosure")
                        SourceLink("Zdroj vlajek", destination: URL(string: "https://github.com/hampusborgos/country-flags")!)
                    }.font(.footnote).foregroundStyle(Palette.muted).padding(.top, 12)
                }.font(.subheadline).quizCard()
                Button("Zásady ochrany soukromí") { showsPrivacyPolicy = true }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("privacy.open")
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 24)
            .frame(maxWidth: 630)
            .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier("mainMenu")
        .sheet(isPresented: $showsPrivacyPolicy) { PrivacyPolicyView() }
    }

    private var topicPicker: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Téma").font(.headline).accessibilityAddTraits(.isHeader)
            let columnCount = typeSize.isAccessibilitySize ? 1 : 2
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columnCount), spacing: 4) {
                ForEach(GameMode.allCases.filter { $0 != .aroundWorld }) { mode in
                    modeButton(mode)
                }
            }
            modeButton(.aroundWorld)
        }
    }

    private func modeButton(_ mode: GameMode) -> some View {
        let selected = model.settings.mode == mode
        return Button { model.selectMode(mode) } label: {
            Text(mode.title)
                .font(.body.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .foregroundStyle(selected ? Palette.highlight : Palette.ink)
                .background(selected ? Palette.selection : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(selected ? Palette.selectionBorder : .clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("mode.\(mode.rawValue)")
    }

    private var regionPicker: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                Text("Oblast").font(.headline).fixedSize()
                Spacer(minLength: 16)
                regionMenu
            }
            VStack(alignment: .leading) {
                Text("Oblast").font(.headline)
                regionMenu
            }
        }
    }

    private var regionMenu: some View {
        Menu {
            regionOption(nil)
            ForEach(model.settings.mode.continentChoices) { regionOption($0) }
        } label: {
            HStack(spacing: 8) {
                Text(regionTitle(model.settings.continent)).font(.body.weight(.semibold))
                Image(systemName: "chevron.up.chevron.down").font(.caption)
            }
            .frame(minHeight: 44)
            .foregroundStyle(Palette.highlight)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Oblast")
        .accessibilityValue("\(regionTitle(model.settings.continent)) · \(model.countLabel(for: model.settings.continent))")
        .accessibilityIdentifier("region.picker")
    }

    private func regionOption(_ continent: Continent?) -> some View {
        Button {
            model.selectContinent(continent)
        } label: {
            let title = "\(regionTitle(continent)) · \(model.countLabel(for: continent))"
            if model.settings.continent == continent { Label(title, systemImage: "checkmark") }
            else { Text(title) }
        }
        .accessibilityIdentifier("continent.\(isCombinedAmericas(continent) ? "america" : continent?.rawValue ?? "all")")
    }

    private func regionTitle(_ continent: Continent?) -> String {
        if model.settings.mode == .mountainRanges && continent == nil { return "Celý svět" }
        return isCombinedAmericas(continent) ? "Amerika" : continent?.title ?? "Všechny kontinenty"
    }

    private func isCombinedAmericas(_ continent: Continent?) -> Bool {
        model.settings.mode == .seas && continent == .northAmerica
    }

    private var mountainDifficultyPicker: some View {
        HStack {
            Text("Obtížnost").font(.headline)
            Spacer()
            Menu {
                ForEach(RiverDifficulty.allCases) { difficulty in
                    Button(difficulty.mountainTitle) { model.selectMountainDifficulty(difficulty) }
                        .accessibilityIdentifier("mountains.difficulty.\(difficulty.rawValue)")
                }
            } label: {
                Label(model.settings.mountainDifficulty.mountainTitle, systemImage: "chevron.up.chevron.down")
                    .frame(minHeight: 44)
            }.accessibilityIdentifier("mountains.difficulty")
        }
    }

    private var riverDifficultyPicker: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                Text("Obtížnost").font(.headline).fixedSize()
                Spacer(minLength: 16)
                riverDifficultyMenu
            }
            VStack(alignment: .leading) {
                Text("Obtížnost").font(.headline)
                riverDifficultyMenu
            }
        }
    }

    private var riverDifficultyMenu: some View {
        Menu {
            ForEach(RiverDifficulty.allCases) { difficulty in
                Button(difficulty.title) { model.selectRiverDifficulty(difficulty) }
                    .accessibilityIdentifier("river.difficulty.\(difficulty.rawValue)")
            }
        } label: {
            HStack(spacing: 8) {
                Text(model.settings.riverDifficulty.title).font(.body.weight(.semibold))
                Image(systemName: "chevron.up.chevron.down").font(.caption)
            }.frame(minHeight: 44).foregroundStyle(Palette.highlight)
        }
        .accessibilityLabel("Obtížnost řek")
        .accessibilityValue(model.settings.riverDifficulty.title)
        .accessibilityIdentifier("river.difficulty")
    }

    private var lengthPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Délka").font(.headline).accessibilityAddTraits(.isHeader)
            let columns = typeSize.isAccessibilitySize ? 1 : typeSize > .large ? 2 : 4
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: columns), spacing: 4) {
                ForEach(GameSettings.questionCountChoices, id: \.self) { count in
                    lengthButton(count)
                }
            }
            .padding(4)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 10))
            if !model.canUseCount(model.settings.questionCount) {
                Text("V této oblasti není dostatek otázek.")
                    .font(.footnote).foregroundStyle(Palette.muted)
            }
        }
    }

    private func lengthButton(_ count: Int) -> some View {
        let selected = model.settings.questionCount == count
        let all = count == GameSettings.allCountriesQuestionCount
        let title = GameSettings.questionCountTitle(count, mode: model.settings.mode)
        return Button { model.settings.questionCount = count } label: {
            Text(all ? "Všechny" : count == 0 ? "Bez limitu" : title)
                .font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
                .padding(4)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(selected ? Palette.highlight : Palette.ink)
                .background(selected ? Palette.selection : .clear, in: RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(selected ? Palette.selectionBorder : .clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!model.canUseCount(count))
        .opacity(model.canUseCount(count) ? 1 : 0.45)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(all ? "count.all" : "count.\(count)")
    }

    private var mapHints: some View {
        DisclosureGroup("Nápověda na mapě", isExpanded: $mapHintsExpanded) {
            VStack(spacing: 0) {
                AtlasRule()
                Toggle("Po chybě ukázat správné území", isOn: $model.settings.showMapAnswerAfterMiss)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("settings.showMapAnswerAfterMiss")
                if model.settings.isAllCountries {
                    AtlasRule()
                    Toggle("Ponechat zelená území i v dalších otázkách", isOn: $model.settings.keepCompletedMapAreasHighlighted)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("settings.keepCompletedMapAreasHighlighted")
                }
            }
            .font(.subheadline)
            .padding(.top, 8)
        }
    }
}

private struct PrivacyPolicyView: View {
    @Environment(\.dismiss) private var dismiss

    private var policy: String? {
        guard let url = Bundle.main.url(forResource: "PrivacyPolicy", withExtension: "txt") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(policy ?? "Zásady ochrany soukromí se nepodařilo načíst. Zkuste aplikaci znovu otevřít.")
                        .textSelection(.enabled)
                        .accessibilityIdentifier("privacy.content")
                    Link("Zásady ochrany soukromí na webu", destination: URL(string: "https://vitskrejvalvs.github.io/Zemekviz/")!)
                        .frame(minHeight: 44)
                }
                    .frame(maxWidth: 630, alignment: .leading)
                    .padding(24)
                    .frame(maxWidth: .infinity)
            }
            .background(Palette.background)
            .navigationTitle("Soukromí")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Hotovo") { dismiss() }.accessibilityIdentifier("privacy.close")
                }
            }
        }
    }
}
