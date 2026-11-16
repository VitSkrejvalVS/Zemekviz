import SwiftUI

struct MapTapQuizView: View {
    @ObservedObject var model: AppViewModel
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var camera = MapCamera()
    @State private var confirmHome = false

    var body: some View {
        GeometryReader { geometry in
            if let context = model.countryQuestion, let session = model.session, let feedback = session.mapFeedback {
                VStack(spacing: 8) {
                    QuizHeaderView(session: session, availableWidth: geometry.size.width) { confirmHome = true }
                    if sizeClass == .regular && geometry.size.width > geometry.size.height {
                        HStack(spacing: 16) {
                            map(context, feedback: feedback)
                                .frame(width: geometry.size.width * 0.57)
                            ScrollView {
                                VStack(spacing: 16) {
                                    prompt(context)
                                    controls(session)
                                }.frame(maxWidth: .infinity).padding(.vertical, 12)
                            }
                        }
                    } else {
                        ViewThatFits(in: .vertical) {
                            VStack(spacing: 10) {
                                prompt(context)
                                map(context, feedback: feedback).frame(minHeight: 220)
                                controls(session)
                            }
                            ScrollView {
                                VStack(spacing: 10) {
                                    prompt(context)
                                    map(context, feedback: feedback).frame(height: max(220, geometry.size.height * 0.45))
                                    controls(session)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .onChange(of: context.region) { _, _ in camera.reset() }
            } else {
                VStack(spacing: 20) {
                    Text("Mapu se nepodařilo připravit.").font(.headline)
                    PrimaryButton(title: "Hlavní menu", icon: "house") { confirmHome = true }
                }.padding(24)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mapTap.quiz")
        .alert("Opravdu chcete ukončit aktuální hru?", isPresented: $confirmHome) {
            Button("Pokračovat ve hře", role: .cancel) {}
            Button("Ukončit hru", role: .destructive) { model.home() }
        }
    }

    private func prompt(_ context: CountryQuestionContext) -> some View {
        VStack(spacing: 3) {
            Text("\(context.region.title) · Najděte na mapě")
                .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            Text(context.question.subject.nameCs)
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("mapTap.target")
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
    }

    private func map(_ context: CountryQuestionContext, feedback: MapTapFeedback) -> some View {
        CountryMapView(context: context, camera: $camera, focused: .constant(false), tapFeedback: feedback) { id in
            model.submitMapTap(id, questionID: context.question.id)
        }
    }

    private func controls(_ session: QuizSession) -> some View {
        VStack(spacing: 10) {
            if session.isMapCompletion {
                ProgressView(value: Double(session.completedMapIDs.count), total: Double(session.questionLimit)) {
                    Text("Dokončeno \(session.completedMapIDs.count) z \(session.questionLimit) · Chyby: \(session.result.incorrect)")
                        .font(.footnote)
                }
                .accessibilityLabel("Dokončená území")
                .accessibilityValue("\(session.completedMapIDs.count) z \(session.questionLimit)")
                .accessibilityIdentifier("mapTap.completed")
            }
            if let selected = session.selectedID, let question = session.question {
                answerFeedback(question, selected: selected, revealAfterMiss: session.settings.showMapAnswerAfterMiss)
                PrimaryButton(title: session.isLastQuestion ? "Zobrazit výsledky" : "Další otázka") { model.advance() }
                    .accessibilityIdentifier("next")
            }
            if session.questionLimit == 0 {
                Button("Ukončit a zobrazit výsledky") { model.finish() }
                    .font(.subheadline).frame(minHeight: 44).accessibilityIdentifier("finish")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func answerFeedback(_ question: QuizQuestion, selected: String, revealAfterMiss: Bool) -> some View {
        let correct = selected == question.correctID
        let name = question.subject.nameCs
        let message: String
        if correct { message = "Správně! \(name)" }
        else if revealAfterMiss { message = "Správná odpověď: \(name)" }
        else { message = "Nesprávně" }
        return Label(message, systemImage: correct ? "checkmark.circle.fill" : "xmark.circle.fill")
            .font(.headline)
            .foregroundStyle(correct ? Palette.correct : Palette.incorrect)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("mapTap.feedback")
    }
}
