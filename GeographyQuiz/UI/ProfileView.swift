import SwiftUI

struct ProfileView: View {
    private enum Section: String, CaseIterable {
        case overview = "Přehled"
        case statistics = "Statistiky"
        case history = "Historie"
        case ranks = "Hodnosti"
    }

    @ObservedObject var model: AppViewModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var section = Section.overview
    @State private var filter = StatisticsFilter()
    @State private var details: QuizSessionRecord?
    @State private var editing = false
    @State private var confirmsNewProfile = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Button { model.home() } label: { Label("Menu", systemImage: "chevron.left") }
                        .frame(minHeight: 44)
                        .accessibilityLabel("Hlavní menu")
                        .accessibilityIdentifier("profile.home")
                    Spacer()
                    Text("Profil hráče").font(.subheadline.weight(.semibold))
                }
                AtlasRule()
                if let state = model.profileState {
                    header(state)
                    sections
                    switch section {
                    case .overview: overview(state)
                    case .statistics: statistics(state)
                    case .history: history(state)
                    case .ranks: ranks(PlayerLevel(xp: state.lifetimeXP))
                    }
                } else {
                    Text(model.profileError ?? ProfileStoreError.unavailable.localizedDescription).quizCard()
                    PrimaryButton(title: "Zkusit znovu", icon: "arrow.clockwise") { model.loadProfile() }
                    if model.canReplaceDamagedProfile {
                        Button("Začít s novým profilem") { confirmsNewProfile = true }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .accessibilityIdentifier("profile.replaceDamaged")
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 840)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .tint(Palette.highlight)
        .accessibilityIdentifier("profile.screen")
        .alert("Začít s novým profilem?", isPresented: $confirmsNewProfile) {
            Button("Zrušit", role: .cancel) {}
            Button("Začít znovu", role: .destructive) { model.replaceDamagedProfile() }
        } message: {
            Text("Historie a XP začnou od nuly. Poškozený soubor zůstane uložený v zařízení.")
        }
        .sheet(isPresented: $editing) {
            if let player = model.profileState?.player {
                ProfileEditor(player: player, save: model.editProfile)
            }
        }
        .sheet(item: $details) { run in
            RunHistoryDetail(run: run, awards: model.profileState?.ledger.filter { $0.id.sessionID == run.id } ?? [])
        }
    }

    private func header(_ state: ProfileState) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(state.player.displayName).font(AtlasTypography.display(52))
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("profile.name")
                Spacer(minLength: 8)
                Image(systemName: state.player.avatar.icon).font(.title2)
                    .foregroundStyle(Palette.highlight).accessibilityHidden(true)
            }
            LevelProgressView(level: PlayerLevel(xp: state.lifetimeXP))
            Button { editing = true } label: { Label("Upravit profil", systemImage: "pencil") }
                .frame(minHeight: 44)
                .accessibilityIdentifier("profile.edit")
            AtlasRule()
        }
    }

    private var sections: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 220 : 125))], spacing: 8) {
            ForEach(Section.allCases, id: \.self) { item in
                Button { section = item } label: {
                    Text(item.rawValue).font(.subheadline.bold())
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .padding(.horizontal, 4)
                        .foregroundStyle(section == item ? Palette.highlight : Palette.ink)
                        .background(section == item ? Palette.selection : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(section == item ? .isSelected : [])
            }
        }
    }

    @ViewBuilder private func overview(_ state: ProfileState) -> some View {
        let stats = PlayerStatistics(sessions: state.sessions)
        VStack(alignment: .leading, spacing: 12) {
            title("Statistiky")
            AtlasRule()
            metric("Úspěšnost", accuracy(stats.answers.accuracy))
            AtlasRule()
            metric("Dokončené hry", stats.completed.formatted())
            AtlasRule()
        }
        title("Poslední hry")
        if state.sessions.isEmpty {
            Text("Odehrajte první hru a objeví se tu váš postup.").foregroundStyle(.secondary).quizCard()
        }
        ForEach(Array(state.sessions.suffix(4).reversed())) { run in historyRow(run) }
    }

    @ViewBuilder private func statistics(_ state: ProfileState) -> some View {
        let stats = PlayerStatistics(sessions: state.sessions, filter: filter)
        filters
        metrics(stats)
        if !stats.submodes.isEmpty {
            title("Otázky v režimu Kolem světa")
            VStack(alignment: .leading, spacing: 12) {
                ForEach(GameMode.allCases) { mode in
                    if let answers = stats.submodes[mode] {
                        Label(mode.title, systemImage: mode.icon).font(.headline)
                        Text("\(answers.correct) / \(answers.answered) správně · \(accuracy(answers.accuracy))")
                            .foregroundStyle(.secondary)
                    }
                }
            }.quizCard()
        }
        title("Osobní rekordy")
        if stats.bests.isEmpty {
            Text("Pro vybranou kombinaci zatím nejsou žádné rekordy.").foregroundStyle(.secondary).quizCard()
        }
        ForEach(stats.bests) { best in
            let config = best.id.configuration
            VStack(alignment: .leading, spacing: 8) {
                Label(config.mode.title, systemImage: config.mode.icon).font(.headline)
                Text("\(config.regionTitle) · \(config.length.title(mode: config.mode))").foregroundStyle(.secondary)
                if let difficulty = config.riverDifficulty { Text("Obtížnost · \(difficulty.title)").font(.footnote) }
                if let difficulty = config.mountainDifficulty { Text("Obtížnost · \(difficulty.mountainTitle)").font(.footnote) }
                if config.length == .allEligible { Text("Délka sady · \(config.questionLimit)").font(.footnote) }
                if let showsCountryName = config.showsCountryName {
                    Text(showsCountryName ? "S názvy států" : "Bez názvů států").font(.footnote)
                }
                metric("Nejvyšší úspěšnost", accuracy(best.highestAccuracy))
                metric("Nejvíc správných odpovědí", best.highestScore.formatted())
                metric("Nejdelší série", best.longestStreak.formatted())
                if config.length != .unlimited {
                    metric("Nejrychlejší čas při 100 %", ProgressionDisplay.duration(best.fastestPerfectMs))
                    metric("Nejrychlejší čas při alespoň 90 %", ProgressionDisplay.duration(best.fastest90Ms))
                }
            }.quizCard()
        }
    }

    @ViewBuilder private func history(_ state: ProfileState) -> some View {
        filters
        let runs = state.sessions.reversed().filter(filter.includes)
        if runs.isEmpty { Text("Pro vybranou kombinaci zatím nejsou žádné hry.").foregroundStyle(.secondary).quizCard() }
        LazyVStack(spacing: 10) {
            ForEach(runs) { run in historyRow(run) }
        }
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Režim", selection: $filter.mode) {
                Text("Všechny režimy").tag(nil as GameMode?)
                ForEach(GameMode.allCases) { mode in Text(mode.title).tag(Optional(mode)) }
            }
            Picker("Kontinent odpovědi", selection: $filter.region) {
                Text("Všechny kontinenty").tag(nil as Continent?)
                ForEach(Continent.playable) { region in Text(region.title).tag(Optional(region)) }
            }
            Picker("Délka hry", selection: $filter.length) {
                Text("Všechny délky").tag(nil as QuizLength?)
                ForEach(QuizLength.allCases) { length in Text(length.title(mode: filter.mode)).tag(Optional(length)) }
            }
            Text("Moře se počítá podle zobrazené mapy. Volba Amerika v režimu Moře zahrnuje obě Ameriky.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .pickerStyle(.menu)
        .quizCard()
    }

    private func metrics(_ stats: PlayerStatistics) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 300 : 285), spacing: 12)], spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                title("Odpovědi")
                metric("Správně / celkem", "\(stats.answers.correct) / \(stats.answers.answered)")
                metric("Úspěšnost", accuracy(stats.answers.accuracy))
                metric("Průměrný čas odpovědi", ProgressionDisplay.duration(stats.answers.averageMs))
                metric("Měřené odpovědi", stats.answers.timedCount.formatted())
                metric("Aktuální série", stats.currentStreak.formatted())
                metric("Nejdelší série", stats.longestStreak.formatted())
            }.quizCard()
            VStack(alignment: .leading, spacing: 8) {
                title("Hry")
                metric("Zahájené", stats.attempted.formatted())
                metric("Dokončené", stats.completed.formatted())
                metric("Ukončené hráčem", stats.endedByUser.formatted())
                metric("Opuštěné", stats.abandoned.formatted())
                metric("Přerušené", stats.interrupted.formatted())
            }.quizCard()
        }
    }

    private func ranks(_ level: PlayerLevel) -> some View {
        LazyVStack(alignment: .leading, spacing: 12) {
            ForEach(Array(RankDefinition.catalog.enumerated()), id: \.element.id) { index, rank in
                VStack(alignment: .leading, spacing: 5) {
                    Label(rank.title, systemImage: rank.icon)
                        .font(.headline).foregroundStyle(Palette.highlight)
                    Text(rank.english).font(.subheadline)
                    Text("Úrovně \(index * 5 + 1)–\(index * 5 + 5) · I–V")
                        .font(.footnote).foregroundStyle(.secondary)
                    if level.rank.id == rank.id { Text("Aktuální hodnost").font(.caption.bold()) }
                }.quizCard().accessibilityElement(children: .combine)
            }
        }
    }

    private func historyRow(_ run: QuizSessionRecord) -> some View {
        Button { details = run } label: {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Label(run.configuration.mode.title, systemImage: run.configuration.mode.icon).font(.headline)
                    Text("\(run.configuration.regionTitle) · \(run.correct) / \(run.attempts.count)")
                    Text("\(run.status.title) · \(run.createdAt, format: .dateTime.day().month().year())")
                }
                .multilineTextAlignment(.leading)
                Spacer()
                Image(systemName: "chevron.right").accessibilityHidden(true)
            }
                        .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("profile.history.run")
    }

    private func title(_ text: String) -> some View {
        Text(text).font(.headline).accessibilityAddTraits(.isHeader)
    }

    private func accuracy(_ value: Double?) -> String {
        value?.formatted(.percent.precision(.fractionLength(0...1))) ?? "—"
    }
}

private struct ProfileEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var avatar: ProfileAvatar
    @State private var error: String?
    let save: (String, ProfileAvatar) throws -> Void

    init(player: PlayerProfile, save: @escaping (String, ProfileAvatar) throws -> Void) {
        _name = State(initialValue: player.displayName)
        _avatar = State(initialValue: player.avatar)
        self.save = save
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Zobrazované jméno", text: $name).accessibilityIdentifier("profile.edit.name")
                Picker("Znak hráče", selection: $avatar) {
                    ForEach(ProfileAvatar.allCases) { item in
                        Label(item.title, systemImage: item.icon).tag(item)
                    }
                }
                if let error { Text(error).foregroundStyle(Palette.incorrect) }
                PrimaryButton(title: "Uložit", icon: "checkmark") {
                    do { try save(name, avatar); dismiss() }
                    catch { self.error = error.localizedDescription }
                }.accessibilityIdentifier("profile.edit.save")
            }
            .scrollContentBackground(.hidden)
            .background(Palette.background)
            .navigationTitle("Upravit profil")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } } }
            .tint(Palette.highlight)
        }
    }
}

struct LevelProgressView: View {
    let level: PlayerLevel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(level.title, systemImage: level.rank.icon).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.highlight)
            Text("Úroveň \(level.number) · \(level.lifetimeXP.formatted()) XP")
                .font(AtlasTypography.display(32, relativeTo: .title2))
                .accessibilityIdentifier("profile.level")
            ProgressView(value: level.progress)
                .tint(Palette.accent)
                .accessibilityLabel("Postup v úrovni")
            if let next = level.nextThreshold {
                let cost = next - PlayerLevel.threshold(level.number)
                Text("\(level.earnedInLevel.formatted()) / \(cost.formatted()) XP v úrovni")
                Text("Další úroveň při \(next.formatted()) XP celkem").font(.footnote).foregroundStyle(.secondary)
            } else {
                Text("MAXIMÁLNÍ ÚROVEŇ").font(.caption.bold())
                Text("\(level.rank.english) \(level.grade)").font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}

struct XPBreakdownView: View {
    let breakdown: XPBreakdown

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            metric("Získané XP", "+\(breakdown.total.formatted()) XP")
                .font(.title3.bold()).foregroundStyle(Palette.highlight)
                .accessibilityIdentifier("results.xp")
            metric("Odpovědi", breakdown.base.formatted())
            metric("Přesnost", breakdown.accuracy.formatted())
            metric("Dokončení", breakdown.completion.formatted())
            metric("Rychlost", breakdown.speed.formatted())
            if breakdown.partialReduction > 0 {
                metric("Krácení za nedokončené otázky", "−\(breakdown.partialReduction.formatted())")
            }
        }
    }
}

private struct RunHistoryDetail: View {
    @Environment(\.dismiss) private var dismiss
    let run: QuizSessionRecord
    let awards: [XPTransaction]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(run.status.title).font(.title2.bold())
                        Text(run.createdAt, format: .dateTime.day().month().year().hour().minute())
                        Text(run.configuration.regionTitle)
                        Text(run.configuration.length.title(mode: run.configuration.mode))
                        if let showsCountryName = run.configuration.showsCountryName {
                            Text(showsCountryName ? "S názvy států" : "Bez názvů států")
                        }
                        if run.configuration.questionLimit > 0 {
                            metric("Otázek v sadě", run.configuration.questionLimit.formatted())
                        }
                        metric("Správně / zodpovězeno", "\(run.correct) / \(run.attempts.count)")
                        metric("Úspěšnost", AnswerStatistics(run.attempts).accuracy?.formatted(.percent) ?? "—")
                        RunTimeView(run: run)
                    }.quizCard()
                    XPBreakdownView(breakdown: .sum(awards.map(\.breakdown))).quizCard()
                    ForEach(awards) { award in
                        DisclosureGroup("Otázky \(award.firstSequence)–\(award.lastSequence) · \(award.breakdown.total) XP") {
                            XPBreakdownView(breakdown: award.breakdown).padding(.top, 8)
                        }.quizCard()
                    }
                    Text("Odpovědi").font(.headline).accessibilityAddTraits(.isHeader)
                    if run.attempts.isEmpty { Text("Hra nemá žádné odevzdané odpovědi.").foregroundStyle(.secondary) }
                    ForEach(run.attempts) { attempt in
                        VStack(alignment: .leading, spacing: 8) {
                            Label("\(attempt.sequence). \(attempt.subjectName)",
                                  systemImage: attempt.isCorrect ? "checkmark.circle" : "xmark.circle")
                                .font(.headline).foregroundStyle(attempt.isCorrect ? Palette.correct : Palette.incorrect)
                            Text("\(attempt.mode.title) · \(attempt.region.title)").foregroundStyle(.secondary)
                            metric("Vaše odpověď", attempt.selectedText)
                            metric("Výsledek odpovědi", attempt.isCorrect ? "Správně" : "Nesprávně")
                            if !attempt.isCorrect { metric("Správná odpověď", attempt.correctText) }
                            metric("Čas odpovědi", ProgressionDisplay.duration(attempt.activeMs))
                        }.quizCard()
                    }
                }.padding(24).frame(maxWidth: 740).frame(maxWidth: .infinity)
            }
            .background(Palette.background)
            .navigationTitle(run.configuration.mode.title)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Hotovo") { dismiss() } } }
            .tint(Palette.highlight)
        }
    }
}

struct RunTimeView: View {
    let run: QuizSessionRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            metric("Čas odpovídání", ProgressionDisplay.duration(run.activeMs))
            metric("Celková doba", ProgressionDisplay.duration(run.wallMs))
        }
    }
}

private func metric(_ label: String, _ value: String) -> some View {
    ViewThatFits(in: .horizontal) {
        HStack {
            Text(label).fixedSize()
            Spacer(minLength: 12)
            Text(value).monospacedDigit().fixedSize()
        }
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
            Text(value).monospacedDigit()
        }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(label)
    .accessibilityValue(value)
}

private enum ProgressionDisplay {
    static func duration(_ ms: Int64?) -> String {
        guard let ms else { return "—" }
        if ms < 60_000 {
            return (Double(ms) / 1_000).formatted(.number.precision(.fractionLength(1))) + " s"
        }
        return Duration.milliseconds(ms).formatted(.time(pattern: ms >= 3_600_000 ? .hourMinuteSecond : .minuteSecond))
    }
}
