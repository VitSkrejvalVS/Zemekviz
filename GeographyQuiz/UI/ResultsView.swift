import SwiftUI

struct ResultsView: View {
    @ObservedObject var model: AppViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var milestoneVisible = false

    var body: some View {
        VStack(spacing: 0) {
            resultsContent
            resultActions
        }
    }

    private var resultsContent: some View {
        ScrollView {
            if let session = model.session {
                let result = session.result
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Button { model.home() } label: { Label("Menu", systemImage: "chevron.left") }
                            .frame(minHeight: 44)
                            .accessibilityLabel("Hlavní menu")
                            .accessibilityIdentifier("results.home")
                        Spacer()
                        Text(session.settings.mode.title).font(.subheadline.weight(.semibold))
                    }
                    AtlasRule()
                    Text("Výsledky").font(AtlasTypography.display(56)).accessibilityAddTraits(.isHeader)
                    Text("\(Text("\(result.correct) / \(result.answered)").font(AtlasTypography.display(60))) správně")
                        .font(.body).accessibilityIdentifier("results.summary")
                    if (1...20).contains(result.answered) { answerStrip(session) }
                    VStack(alignment: .leading, spacing: 12) {
                        AtlasRule()
                        resultRow("Úspěšnost", "\(result.accuracy) %")
                        if session.settings.mode == .usStates || session.settings.mode == .mountainRanges {
                            resultRow("Úspěšnost prvního pokusu", "\(session.firstAttemptAccuracy) %")
                        }
                        if let elapsed = result.elapsedTime {
                            let time = elapsed.formatted(.time(pattern: elapsed >= .seconds(3600) ? .hourMinuteSecond : .minuteSecond))
                            resultRow("Čas hry", time)
                                .accessibilityIdentifier("results.elapsed")
                        }
                        if session.isMapCompletion {
                            resultRow(session.settings.mode == .naturalWonders ? "Nalezené přírodní divy" : session.settings.mode == .rivers ? "Dokončené řeky" : "Dokončená území", "\(session.completedMapIDs.count) / \(session.questionLimit)")
                        }
                        resultRow("Nesprávné odpovědi", result.incorrect.formatted())
                        AtlasRule()
                    }
                    if !session.missedAnswers.isEmpty { missedAnswers(session.missedAnswers) }
                    if let run = model.recordedRun, let total = run.endingLifetimeXP {
                        VStack(alignment: .leading, spacing: 12) {
                            progressionSummary(totalXP: total)
                            XPBreakdownView(breakdown: earnedXP)
                            AtlasRule()
                            Text("\(total.formatted()) XP celkem").foregroundStyle(Palette.muted)
                            RunTimeView(run: run)
                        }.quizCard()
                    } else if let error = model.profileError {
                        Text(error).font(.footnote).foregroundStyle(Palette.muted)
                    }
                }
                .padding(.horizontal, 22).padding(.bottom, 24)
                .frame(maxWidth: 640).frame(maxWidth: .infinity)
            }
        }
        .accessibilityIdentifier("resultsScreen")
    }

    private var resultActions: some View {
        VStack(spacing: 4) {
            AtlasRule()
            PrimaryButton(title: "Hrát znovu") { model.playAgain() }.accessibilityIdentifier("playAgain")
            Button("Hlavní menu") { model.home() }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
                .accessibilityIdentifier("results.menu")
        }
        .padding(.horizontal, 22).padding(.top, 8)
        .frame(maxWidth: 640).frame(maxWidth: .infinity)
        .background(Palette.background)
    }

    private func resultRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer(minLength: 8)
            Text(value).font(.headline.monospacedDigit())
        }
        .accessibilityElement(children: .combine)
    }

    private func answerStrip(_ session: QuizSession) -> some View {
        let missedIDs = Set(session.missedAnswers.map(\.id))
        return HStack(spacing: 4) {
            ForEach(1...session.answered, id: \.self) { id in
                RoundedRectangle(cornerRadius: 2)
                    .fill(missedIDs.contains(id) ? Palette.incorrect : Palette.correct)
                    .frame(height: 6)
            }
        }
        .accessibilityHidden(true)
    }

    private func missedAnswers(_ answers: [MissedQuizAnswer]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Chybné odpovědi").font(.headline).accessibilityAddTraits(.isHeader)
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(answers.prefix(3)) { answer in missedAnswerRow(answer) }
                if answers.count > 3 {
                    DisclosureGroup("Další chyby (\(answers.count - 3))") {
                        ForEach(answers.dropFirst(3)) { answer in missedAnswerRow(answer) }
                    }
                }
            }
            .accessibilityIdentifier("results.missedAnswers")
        }
    }

    private func missedAnswerRow(_ answer: MissedQuizAnswer) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(answer.correct).font(.body.weight(.semibold))
            Text("Vybráno: \(answer.selected)").font(.subheadline).foregroundStyle(Palette.muted)
            AtlasRule()
        }
        .accessibilityElement(children: .combine)
    }

    private var earnedXP: XPBreakdown { .sum(model.recordedAwards.map(\.breakdown)) }

    private func progressionSummary(totalXP: Int64) -> some View {
        let before = PlayerLevel(xp: totalXP - earnedXP.total)
        let after = PlayerLevel(xp: totalXP)
        let newRank = before.rank.id != after.rank.id
        return VStack(alignment: .leading, spacing: 8) {
            Label("+\(earnedXP.total.formatted()) XP", systemImage: "sparkles")
                .font(.title3.bold())
                .foregroundStyle(Palette.highlight)
                .accessibilityIdentifier("results.earnedXP")
            if before.number != after.number {
                VStack(alignment: .leading, spacing: 6) {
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
        }
    }

}
