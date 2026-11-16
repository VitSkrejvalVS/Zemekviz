import SwiftUI

struct QuizView: View {
    @ObservedObject var model: AppViewModel
    @State private var confirmHome = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var sizeClass
    var body: some View {
        GeometryReader { geometry in
            if let session = model.session, let question = session.question {
                VStack(spacing: 0) {
                    QuizHeaderView(session: session, availableWidth: geometry.size.width) { confirmHome = true }
                        .padding(.horizontal, sizeClass == .regular ? 24 : 20)
                        .padding(.vertical, sizeClass == .regular ? 12 : 8)
                        .frame(maxWidth: 1080)
                    quizContent(question, session, availableSize: geometry.size)
                    // A sibling row reserves real space: it never overlays the answers.
                    if session.selectedID != nil {
                        PrimaryButton(title: session.isLastQuestion ? "Zobrazit výsledky" : "Další otázka") { model.advance() }
                            .accessibilityIdentifier("next")
                            .padding(.horizontal, sizeClass == .regular ? 24 : 20)
                            .padding(.vertical, 10)
                            .frame(maxWidth: 1080).frame(maxWidth: .infinity)
                            .background(Palette.background)
                    }
                }
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: session.selectedID)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("quizScreen")
        .alert("Opravdu chcete ukončit aktuální hru?", isPresented: $confirmHome) {
            Button("Pokračovat ve hře", role: .cancel) { }
            Button("Ukončit hru", role: .destructive) { model.home() }
        }
    }

    @ViewBuilder
    private func quizContent(_ question: QuizQuestion, _ session: QuizSession, availableSize: CGSize) -> some View {
        if availableSize.width > 740 && availableSize.width > availableSize.height {
            VStack(spacing: 24) {
                GeometryReader { columns in
                    let columnWidth = max(1, (columns.size.width - 32) / 2)
                    HStack(alignment: .top, spacing: 32) {
                        ScrollView {
                            questionArea(question, session, flagHeight: 300)
                                .padding(2)
                        }
                        .frame(width: columnWidth)
                        ScrollView {
                            answerArea(question, session)
                                .padding(2)
                        }
                        .accessibilityIdentifier("quiz.landscape.answers")
                        .frame(width: columnWidth)
                    }
                    .id(question.id)
                }
            }
            .padding(.horizontal, sizeClass == .regular ? 24 : 20)
            .padding(.vertical, sizeClass == .regular ? 24 : 12)
            .frame(maxWidth: 1080)
            .frame(maxWidth: .infinity)
        } else {
            ScrollView {
                VStack(spacing: sizeClass == .regular ? 24 : 16) {
                    let flagHeight: CGFloat = sizeClass == .regular
                        ? (typeSize.isAccessibilitySize ? 180 : 300)
                        : max(100, min(170, availableSize.height * 0.21))
                    questionArea(question, session, flagHeight: flagHeight)
                    answerArea(question, session)
                }
                .padding(.horizontal, sizeClass == .regular ? 24 : 20)
                .padding(.vertical, sizeClass == .regular ? 24 : 12)
                .frame(maxWidth: 1080)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func questionArea(_ question: QuizQuestion, _ session: QuizSession, flagHeight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(question.mode.prompt)
                .font(AtlasTypography.display(sizeClass == .regular ? 48 : 42, relativeTo: .title))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if question.mode == .capitals && session.settings.showCountryName {
                Text(question.subject.nameCs).font(.title3.weight(.semibold))
                    .accessibilityIdentifier("question.countryName")
            }
            if let country = question.subject.country {
                FlagView(country: country).frame(height: flagHeight)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func answerArea(_ q: QuizQuestion, _ s: QuizSession) -> some View {
        VStack(spacing: sizeClass == .regular ? 18 : 12) {
            VStack(spacing: 0) {
                AtlasRule()
                ForEach(q.options) { option in
                    AnswerButton(option: option, answered: s.selectedID != nil,
                                 selected: s.selectedID == option.id, correct: option.id == q.correctID) { model.submit(option.id) }
                    AtlasRule()
                }
            }
            if s.selectedID != nil {
                VStack(alignment: .leading, spacing: 10) {
                    Label(s.selectedID == q.correctID ? "Správně! Výborná práce." : "Správná odpověď: \(q.options.first { $0.id == q.correctID }?.text ?? "")",
                          systemImage: s.selectedID == q.correctID ? "checkmark.circle.fill" : "info.circle.fill")
                        .font(.headline).foregroundStyle(s.selectedID == q.correctID ? Palette.correct : .primary)
                        .accessibilityIdentifier("feedback")
                    if q.mode == .capitals, let note = q.subject.country?.notes {
                        Text(note).font(.footnote).foregroundStyle(.secondary)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6)
            }
            if s.questionLimit == 0 {
                Button("Ukončit a zobrazit výsledky") { model.finish() }
                    .font(.subheadline).padding(12).accessibilityIdentifier("finish")
            }
        }
    }
}
struct AnswerButton: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    let option: AnswerOption
    let answered: Bool
    let selected: Bool
    let correct: Bool
    let action: () -> Void
    private var revealedCorrect: Bool { answered && correct }
    private var revealedWrong: Bool { answered && selected && !correct }
    private var color: Color { revealedCorrect ? Palette.correct : revealedWrong ? Palette.incorrect : Palette.ink }
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Text(option.text).font(sizeClass == .regular ? .title2.weight(.semibold) : .headline).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if revealedCorrect || revealedWrong {
                    Image(systemName: revealedCorrect ? "checkmark.circle.fill" : "xmark.circle.fill").accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, sizeClass == .regular ? 16 : 8)
            .frame(maxWidth: .infinity, minHeight: sizeClass == .regular ? 104 : 49, alignment: .leading)
            .foregroundStyle(color)
            .background(revealedCorrect ? Palette.correct.opacity(0.12) : revealedWrong ? Palette.incorrect.opacity(0.10) : .clear)
            .contentShape(Rectangle())
        }.buttonStyle(AnswerCardStyle()).disabled(answered)
            .accessibilityLabel(option.text)
            .accessibilityValue(revealedCorrect ? "Správná odpověď" : revealedWrong ? "Vaše odpověď, nesprávně" : "")
            .accessibilityIdentifier("answer.\(option.id)")
    }
}

/// Retain feedback contrast when an answered button becomes disabled.
private struct AnswerCardStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.85 : 1)
    }
}
