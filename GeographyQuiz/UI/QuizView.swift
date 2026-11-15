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
                progressBar(session)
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
                    progressBar(session)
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

    @ViewBuilder
    private func progressBar(_ session: QuizSession) -> some View {
        if session.questionLimit > 0 {
            ProgressView(value: Double(session.answered), total: Double(session.questionLimit))
                .accessibilityLabel("Dokončeno \(session.answered) z \(session.questionLimit) otázek")
        }
    }

    private func questionArea(_ q: QuizQuestion, _ s: QuizSession, flagHeight: CGFloat) -> some View {
        VStack(spacing: sizeClass == .regular ? 18 : 10) {
            if let country = q.subject.country {
                FlagView(country: country).frame(height: flagHeight)
            }
            if q.mode == .capitals && s.settings.showCountryName {
                Text(q.subject.nameCs).font(sizeClass == .regular ? .title.bold() : .title2.bold()).multilineTextAlignment(.center)
                    .accessibilityIdentifier("question.countryName")
            }
            Text(q.mode.prompt).font(sizeClass == .regular ? .title3.weight(.semibold) : .headline).multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
        }.frame(maxWidth: .infinity)
    }
    private func answerArea(_ q: QuizQuestion, _ s: QuizSession) -> some View {
        VStack(spacing: sizeClass == .regular ? 18 : 12) {
            VStack(spacing: sizeClass == .regular ? 16 : 8) {
                ForEach(Array(q.options.enumerated()), id: \.element.id) { index, option in
                    AnswerButton(option: option, index: index, answered: s.selectedID != nil,
                                 selected: s.selectedID == option.id, correct: option.id == q.correctID) { model.submit(option.id) }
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
                }.frame(maxWidth: .infinity, alignment: .leading).padding(18)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
            } else {
                Text("Vyberte jednu ze čtyř odpovědí.").font(.footnote).foregroundStyle(.secondary)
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
    let index: Int
    let answered: Bool
    let selected: Bool
    let correct: Bool
    let action: () -> Void
    private var revealedCorrect: Bool { answered && correct }
    private var revealedWrong: Bool { answered && selected && !correct }
    private var color: Color { revealedCorrect ? Palette.correct : revealedWrong ? Palette.incorrect : .primary }
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Text(String(UnicodeScalar(65 + index)!)).font(sizeClass == .regular ? .title3.bold() : .subheadline.bold())
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(width: sizeClass == .regular ? 44 : 30, height: sizeClass == .regular ? 44 : 30).background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: 10)).accessibilityHidden(true)
                Text(option.text).font(sizeClass == .regular ? .title2.weight(.semibold) : .headline).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if revealedCorrect || revealedWrong {
                    Image(systemName: revealedCorrect ? "checkmark.circle.fill" : "xmark.circle.fill").accessibilityHidden(true)
                }
            }.padding(sizeClass == .regular ? 22 : 12).frame(maxWidth: .infinity, minHeight: sizeClass == .regular ? 104 : 56, alignment: .leading)
                .foregroundStyle(color)
                .background(revealedCorrect ? Palette.correct.opacity(0.09) : revealedWrong ? Palette.incorrect.opacity(0.08) : Palette.card, in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(revealedCorrect || revealedWrong ? color : Color.primary.opacity(0.10), lineWidth: revealedCorrect || revealedWrong ? 2 : 1))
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
