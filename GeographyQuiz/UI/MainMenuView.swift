import SwiftUI

struct MainMenuView: View {
    @ObservedObject var model: AppViewModel
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    private var columns: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 10), count: typeSize.isAccessibilitySize ? 1 : sizeClass == .regular ? 3 : 2) }
    private var modeColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 10), count: typeSize.isAccessibilitySize ? 1 : sizeClass == .regular ? 3 : 2)
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                hero
                if model.profileError != nil {
                    Text("Profil je nedostupný. Hry se teď neuloží do historie.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 16) {
                    SectionTitle(number: "01", title: "Co chcete poznávat?")
                    LazyVGrid(columns: modeColumns, spacing: 12) { modeCards }
                    if model.settings.mode == .capitals || model.settings.mode == .aroundWorld {
                        Toggle(isOn: $model.settings.showCountryName) {
                            Label("Zobrazovat název státu", systemImage: "textformat.abc")
                        }.padding(18).background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
                            .accessibilityIdentifier("settings.showCountryName")
                    }
                }
                VStack(alignment: .leading, spacing: 16) {
                    SectionTitle(number: "02", title: "Kam se vydáme?")
                    LazyVGrid(columns: columns, spacing: 10) {
                        continentCard(nil)
                        ForEach(model.settings.mode.continentChoices) { continentCard($0) }
                    }
                }
                VStack(alignment: .leading, spacing: 16) {
                    SectionTitle(number: "03", title: "Jak dlouhá bude výprava?")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: typeSize.isAccessibilitySize ? 1 : sizeClass == .regular ? 4 : 2), spacing: 10) {
                        ForEach(GameSettings.questionCountChoices, id: \.self) { count in
                            Button { model.settings.questionCount = count } label: {
                                Text(GameSettings.questionCountTitle(count, mode: model.settings.mode)).font(.subheadline.bold())
                                    .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                                    .padding(8).frame(maxWidth: .infinity, minHeight: 54)
                                    .foregroundStyle(model.settings.questionCount == count ? Color.white : Color.primary)
                                    .background(model.settings.questionCount == count ? Palette.accent : Palette.card, in: RoundedRectangle(cornerRadius: 16))
                            }.buttonStyle(.plain).disabled(!model.canUseCount(count))
                                .opacity(model.canUseCount(count) ? 1 : 0.4)
                                .accessibilityAddTraits(model.settings.questionCount == count ? .isSelected : [])
                                .accessibilityIdentifier(count == GameSettings.allCountriesQuestionCount ? "count.all" : "count.\(count)")
                        }
                    }
                    if model.poolCount < 20 {
                        let available = [10, GameSettings.allCountriesQuestionCount, 0]
                            .filter(model.canUseCount)
                            .map { GameSettings.questionCountTitle($0, mode: model.settings.mode) }
                            .joined(separator: " · ")
                        Text(available.isEmpty ? "V této oblasti není dostatek otázek." : "Dostupné délky hry: \(available)")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                if model.showsMapTapSettings {
                    VStack(spacing: 14) {
                        Toggle(isOn: $model.settings.showMapAnswerAfterMiss) {
                            Label("Po chybě zvýraznit správné území", systemImage: "map")
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityIdentifier("settings.showMapAnswerAfterMiss")

                        if model.settings.isAllCountries {
                            Divider()
                            Toggle(isOn: $model.settings.keepCompletedMapAreasHighlighted) {
                                Label("Ponechat správně určená území zelená", systemImage: "checkmark.seal")
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityHint("Po přechodu na další otázku")
                            .accessibilityIdentifier("settings.keepCompletedMapAreasHighlighted")
                        }
                    }
                    .padding(18)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
                }
                VStack(spacing: 14) {
                    PrimaryButton(title: "START", icon: "arrow.up.right") { model.start() }
                        .accessibilityIdentifier("start")
                        .disabled(!model.canUseCount(model.settings.questionCount))
                    Label("\(model.countLabel(for: model.settings.continent)) · Bez internetu · Vlastním tempem", systemImage: "globe.europe.africa")
                        .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                DisclosureGroup("O datech a zdrojích") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("197 států: členové a pozorovatelé OSN, Kosovo a Tchaj-wan. Rusko řadíme k Evropě; Turecko, Kavkaz, Kazachstán a Kypr k Asii. Egypt patří do Afriky.")
                        Text("Mapy: Natural Earth, veřejná doména. Názvy a metadata: mledoze/countries, ODbL 1.0. Vlajky: hampusborgos/country-flags, veřejná doména. Zvláštní případy hlavních měst vysvětlujeme po odpovědi.")
                        Link("Databáze a licence ODbL", destination: URL(string: "https://github.com/mledoze/countries")!)
                        Link("Keltské moře a moře Scotia: BODC, SeaVoX v19, CC BY 4.0", destination: URL(string: "https://doi.org/10.14284/590")!)
                        Link("Licence CC BY 4.0", destination: URL(string: "https://creativecommons.org/licenses/by/4.0/")!)
                        Link("Zdroj vlajek", destination: URL(string: "https://github.com/hampusborgos/country-flags")!)
                    }.font(.footnote).foregroundStyle(.secondary).padding(.top, 12)
                }.font(.subheadline).quizCard()
                Text("Zeměkvíz • Objevujte svět, otázku po otázce.")
                    .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.bottom, 12)
            }.padding(24).frame(maxWidth: 960).frame(maxWidth: .infinity)
        }.accessibilityIdentifier("mainMenu")
    }
    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("MALÁ VÝPRAVA. VELKÝ SVĚT.", systemImage: "safari")
                    .font(.caption.bold()).tracking(1).foregroundStyle(Palette.highlight)
                Spacer(minLength: 0)
                Button { model.openProfile() } label: {
                    Image(systemName: "person.crop.circle")
                        .font(.system(size: 32))
                        .foregroundStyle(Palette.highlight)
                        .frame(width: 45, height: 45)
                        .background(Palette.card, in: Circle())
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Profil hráče")
                .accessibilityIdentifier("profile.open")
            }
            Text("Kolik světa\nznáte?").font(.system(.largeTitle, design: .rounded, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            Text("Vlajky, hlavní města, slepé mapy a radost z objevování. Vyberte si cestu a vyrazte.")
                .font(.body).foregroundStyle(.secondary)
        }.padding(.vertical, 12)
    }
    private func continentCard(_ continent: Continent?) -> some View {
        let selected = model.settings.continent == continent
        let isAmericas = model.settings.mode == .seas && continent == .northAmerica
        let title = isAmericas ? "Amerika" : continent?.title ?? "Všechny kontinenty"
        let identifier = isAmericas ? "america" : continent?.rawValue ?? "all"
        return Button { model.selectContinent(continent) } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Image(systemName: continent == nil ? "globe" : "location.circle")
                    Spacer()
                    if selected { Image(systemName: "checkmark.circle.fill") }
                }.font(.title3).accessibilityHidden(true)
                Text(title).font(.subheadline.bold()).fixedSize(horizontal: false, vertical: true)
                Text("\(model.countLabel(for: continent))").font(.caption).opacity(0.75)
            }.frame(maxWidth: .infinity, minHeight: 93, alignment: .leading).padding(16)
                .foregroundStyle(selected ? Color.white : Color.primary)
                .background(selected ? Palette.accent : Palette.card, in: RoundedRectangle(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(selected ? Palette.accent : Color.primary.opacity(0.07)))
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier("continent.\(identifier)")
    }
    @ViewBuilder private var modeCards: some View {
        ForEach(GameMode.allCases) { mode in
            let selected = model.settings.mode == mode
            Button { model.selectMode(mode) } label: {
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Image(systemName: mode.icon).font(.title).foregroundStyle(Palette.highlight)
                        Spacer()
                        if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.highlight) }
                    }.accessibilityHidden(true)
                    Text(mode.title).font(.headline)
                    Text(mode.detail).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(18)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(selected ? Palette.accent : Color.primary.opacity(0.07), lineWidth: selected ? 2 : 1))
            }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("mode.\(mode.rawValue)")
        }
    }
}
