import SwiftUI

struct ResultsView: View {
    @ObservedObject var model: AppViewModel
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
                        Text("Výprava dokončena").font(.caption.bold()).tracking(2).foregroundStyle(Palette.highlight)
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
                    }
                    VStack(spacing: 16) {
                        stat("Celkem otázek", value: result.answered, icon: "square.stack")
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
                }.padding(24).frame(maxWidth: 580).frame(maxWidth: .infinity)
            }
        }.accessibilityIdentifier("resultsScreen")
    }
    private func stat(_ title: String, value: Int, icon: String, color: Color = .primary) -> some View {
        HStack {
            Label(title, systemImage: icon).foregroundStyle(color)
            Spacer()
            Text("\(value)").font(.headline)
        }.accessibilityElement(children: .combine)
    }
}
