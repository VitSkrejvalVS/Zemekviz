import SwiftUI

struct ResultsView: View {
    @ObservedObject var model: AppViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var milestoneVisible = false

    var body: some View {
        ScrollView {
            if let result = model.session?.result {
                VStack(spacing: 28) {
                    HStack {
                        Button { model.home() } label: { Label("Hlavní menu", systemImage: "house") }.accessibilityIdentifier("results.home")
                        Spacer()
                    }
                    Image(systemName: "globe.europe.africa.fill").font(.system(size: 58)).foregroundStyle(Palette.highlight).accessibilityHidden(true)
                    VStack(spacing: 10) {
                        Text(model.recordedRun?.status == .endedByUser ? "Výprava ukončena" : "Výprava dokončena").font(.caption.bold()).tracking(2).foregroundStyle(Palette.highlight)
                        Text("Výsledky").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                        Text(result.answered == 0 ? "Každá cesta začíná první otázkou." : "Každá otázka vás posouvá o kousek dál.").foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    ZStack {
                        Circle().stroke(Palette.accent.opacity(0.10), lineWidth: 18)
                        Circle().trim(from: 0, to: Double(result.accuracy) / 100)
                            .stroke(Palette.accent, style: StrokeStyle(lineWidth: 18, lineCap: .round)).rotationEffect(.degrees(-90))
                        VStack(spacing: 6) {
                            Text("\(result.accuracy) %").font(.system(.largeTitle, design: .rounded, weight: .bold))
                            Text("Úspěšnost").font(.subheadline).foregroundStyle(.secondary)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 28)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    }.frame(width: 205, height: 205).padding(12)
                        .accessibilityElement(children: .ignore).accessibilityLabel("Úspěšnost: \(result.accuracy) procent")
                    VStack(spacing: 8) {
                        Text("\(result.correct) / \(result.answered) správně")
                            .font(.title2.bold()).accessibilityIdentifier("results.summary")
                        if let elapsed = result.elapsedTime {
                            let time = elapsed.formatted(.time(pattern: elapsed >= .seconds(3600) ? .hourMinuteSecond : .minuteSecond))
                            Label("Čas hry \(time)", systemImage: "stopwatch")
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(Palette.highlight)
                                .accessibilityIdentifier("results.elapsed")
                        }
                        if let run = model.recordedRun, let total = run.endingLifetimeXP {
                            progressionSummary(totalXP: total)
                        }
                    }
                    VStack(spacing: 16) {
                        if let session = model.session, session.isMapCompletion {
                            stat("Území v mapě", value: session.questionLimit, icon: "map")
                            Divider()
                            stat("Dokončená území", value: session.completedMapIDs.count, icon: "checkmark.seal", color: Palette.correct)
                            Divider()
                        }
                        stat(model.session?.isMapCompletion == true ? "Celkem pokusů" : "Celkem otázek",
                             value: result.answered, icon: "square.stack")
                        Divider()
                        stat("Správné odpovědi", value: result.correct, icon: "checkmark.circle", color: Palette.correct)
                        Divider()
                        stat("Nesprávné odpovědi", value: result.incorrect, icon: "xmark.circle", color: Palette.incorrect)
                    }.quizCard()
                    VStack(spacing: 12) {
                        PrimaryButton(title: "Hrát znovu", icon: "arrow.clockwise") { model.playAgain() }.accessibilityIdentifier("playAgain")
                        Button("Hlavní menu") { model.home() }.font(.headline).padding(16).frame(maxWidth: .infinity)
                            .background(Palette.card, in: RoundedRectangle(cornerRadius: 18)).accessibilityIdentifier("results.menu")
                    }
                    if let run = model.recordedRun, let total = run.endingLifetimeXP {
                        VStack(alignment: .leading, spacing: 16) {
                            XPBreakdownView(breakdown: earnedXP)
                            Divider()
                            Text("\(total.formatted()) XP celkem").foregroundStyle(.secondary)
                            RunTimeView(run: run)
                        }.quizCard()
                    } else if let error = model.profileError {
                        Text(error).font(.footnote).foregroundStyle(.secondary)
                    }
                }.padding(24).frame(maxWidth: 580).frame(maxWidth: .infinity)
            }
        }.accessibilityIdentifier("resultsScreen")
    }
    private var earnedXP: XPBreakdown { .sum(model.recordedAwards.map(\.breakdown)) }

    private func progressionSummary(totalXP: Int64) -> some View {
        let before = PlayerLevel(xp: totalXP - earnedXP.total)
        let after = PlayerLevel(xp: totalXP)
        let newRank = before.rank.id != after.rank.id
        return VStack(spacing: 8) {
            Label("+\(earnedXP.total.formatted()) XP", systemImage: "sparkles")
                .font(.title3.bold())
                .foregroundStyle(Palette.highlight)
                .accessibilityIdentifier("results.earnedXP")
            if before.number != after.number {
                VStack(spacing: 6) {
                    Label(newRank ? "Nová hodnost" : "Vyšší úroveň",
                          systemImage: newRank ? after.rank.icon : "arrow.up.circle")
                        .font(newRank ? .title2.bold() : .headline)
                        .foregroundStyle(Palette.highlight)
                    Text("Úroveň \(before.number) → \(after.number)")
                    Text(newRank ? "\(before.title) → \(after.title)" : after.title)
                }
                .opacity(milestoneVisible || reduceMotion ? 1 : 0)
                .task {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: newRank ? 0.45 : 0.22)) {
                        milestoneVisible = true
                    }
                }
            } else {
                Text("Úroveň \(after.number) · \(after.title)").font(.headline)
            }
        }.multilineTextAlignment(.center)
    }

    private func stat(_ title: String, value: Int, icon: String, color: Color = .primary) -> some View {
        HStack {
            Label(title, systemImage: icon).foregroundStyle(color)
            Spacer()
            Text("\(value)").font(.headline)
        }.accessibilityElement(children: .combine)
    }
}
