import SwiftUI

struct MapTapQuizView: View {
    @ObservedObject var model: AppViewModel
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var camera = MapCamera()
    @State private var confirmHome = false

    var body: some View {
        GeometryReader { geometry in
            if let context = model.countryQuestion, let session = model.session, let feedback = session.mapFeedback {
                VStack(spacing: 8) {
                    QuizHeaderView(session: session, availableWidth: geometry.size.width) { confirmHome = true }
                    if sizeClass == .regular && geometry.size.width > geometry.size.height {
                        HStack(spacing: 24) {
                            map(context, feedback: feedback)
                                .frame(width: (geometry.size.width - 68) * 0.65)
                            ViewThatFits(in: .vertical) {
                                tabletDetails(context, session: session)
                                ScrollView { tabletDetails(context, session: session) }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        .padding(.top, 8)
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
                .padding(.horizontal, 22)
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

    private func tabletDetails(_ context: CountryQuestionContext, session: QuizSession) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            prompt(context)
            AtlasRule()
            controls(session)
        }
        .padding(.vertical, 12)
    }

    private func prompt(_ context: CountryQuestionContext) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(context.question.subject.nameCs)
                .font(AtlasTypography.display(sizeClass == .regular ? 60 : 54))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("mapTap.target")
            Text(context.question.mode == .seas ? "Klepněte na moře na mapě." : "Klepněte na zemi na mapě.")
                .font(.subheadline).foregroundStyle(Palette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
            if let question = session.question {
                Group {
                    if let selected = session.selectedID {
                        answerFeedback(question, selected: selected, revealAfterMiss: session.settings.showMapAnswerAfterMiss)
                    } else if !typeSize.isAccessibilitySize {
                        Color.clear.frame(height: 48).accessibilityHidden(true)
                    }
                }
                .frame(minHeight: typeSize.isAccessibilitySize ? 0 : 48)
            }
            PrimaryButton(title: session.isLastQuestion ? "Zobrazit výsledky" : "Další otázka") { model.advance() }
                .disabled(session.selectedID == nil)
                .accessibilityIdentifier("next")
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
