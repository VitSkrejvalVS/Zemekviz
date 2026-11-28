import SwiftUI

struct MapTapQuizView: View {
    @ObservedObject var model: AppViewModel
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var camera = MapCamera()
    @State private var confirmHome = false
    @State private var showsPhoto = false

    var body: some View {
        GeometryReader { geometry in
            if let session = model.session, let question = session.question, let feedback = session.mapFeedback,
               model.mountainQuestion != nil || model.countryQuestion != nil || model.riverQuestion != nil || model.wonderQuestion != nil {
                VStack(spacing: 8) {
                    QuizHeaderView(session: session, availableWidth: geometry.size.width) { confirmHome = true }
                    if sizeClass == .regular && geometry.size.width > geometry.size.height {
                        HStack(spacing: 24) {
                            map(question, feedback: feedback)
                                .frame(width: (geometry.size.width - 68) * 0.65)
                            ViewThatFits(in: .vertical) {
                                tabletDetails(question, session: session)
                                ScrollView { tabletDetails(question, session: session) }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        .padding(.top, 8)
                    } else {
                        ViewThatFits(in: .vertical) {
                            VStack(spacing: 10) {
                                prompt(question)
                                map(question, feedback: feedback).frame(minHeight: 220)
                                controls(session)
                            }
                            ScrollView {
                                VStack(spacing: 10) {
                                    prompt(question)
                                    map(question, feedback: feedback).frame(height: max(220, geometry.size.height * 0.45))
                                    controls(session)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 8)
                .onChange(of: question.subject.continent) { _, _ in camera.reset() }
                .onChange(of: question.id) { _, _ in
                    showsPhoto = false
                    if question.mode == .usStates || question.mode == .mountainRanges { camera.reset() }
                }
                .sensoryFeedback(.success, trigger: session.selectedID) { _, selected in
                    (question.mode == .usStates || question.mode == .mountainRanges) && selected == question.correctID
                }
                .sensoryFeedback(.error, trigger: session.selectedID) { _, selected in
                    (question.mode == .usStates || question.mode == .mountainRanges) && selected != nil && selected != question.correctID
                }
            } else {
                VStack(spacing: 20) {
                    Text("Mapu se nepodařilo připravit.").font(.headline)
                    PrimaryButton(title: "Hlavní menu", icon: "house") { confirmHome = true }
                }.padding(24)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mapTap.quiz")
        .onChange(of: confirmHome) { _, paused in model.setMountainFeedbackPaused(paused) }
        .alert("Opravdu chcete ukončit aktuální hru?", isPresented: $confirmHome) {
            Button("Pokračovat ve hře", role: .cancel) {}
            Button("Ukončit hru", role: .destructive) { model.home() }
        }
    }

    private func tabletDetails(_ question: QuizQuestion, session: QuizSession) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            prompt(question)
            AtlasRule()
            controls(session)
        }
        .padding(.vertical, 12)
    }

    private func prompt(_ question: QuizQuestion) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if question.mode == .usStates || question.mode == .mountainRanges {
                Text(question.mode.prompt).font(.subheadline).foregroundStyle(Palette.muted)
            }
            Text(question.subject.nameCs)
                .font(AtlasTypography.display(sizeClass == .regular ? 60 : 54))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("mapTap.target")
            if question.mode != .usStates && question.mode != .mountainRanges {
                Text(question.mode == .naturalWonders ? "Klepněte na přírodní div na mapě." : question.mode == .rivers ? "Klepněte na řeku na mapě." : question.mode == .seas ? "Klepněte na moře na mapě." : "Klepněte na zemi na mapě.")
                    .font(.subheadline).foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func map(_ question: QuizQuestion, feedback: MapTapFeedback) -> some View {
        let image = photo(for: question)
        VStack(spacing: 8) {
            mapContent(question, feedback: feedback)
                .allowsHitTesting(!showsPhoto)
                .accessibilityHidden(showsPhoto)
                .overlay {
                    if showsPhoto, let image {
                        GeometryReader { geometry in
                            ZStack {
                                Color.black.opacity(0.88)
                                Image(uiImage: image).resizable().scaledToFit()
                                    .frame(width: geometry.size.width, height: geometry.size.height)
                                    .accessibilityLabel("Fotografie přírodního divu")
                                    .accessibilityIdentifier("wonder.photo")
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { }
                        }
                    }
                }
            if image != nil {
                Button {
                    showsPhoto.toggle()
                } label: {
                    Label(showsPhoto ? "Skrýt fotografii" : "Zobrazit fotografii", systemImage: showsPhoto ? "eye.slash" : "photo")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .accessibilityValue(showsPhoto ? "Zobrazená" : "Skrytá")
                .accessibilityIdentifier("wonder.photoToggle")
            }
        }
    }

    private func photo(for question: QuizQuestion) -> UIImage? {
        guard case .wonder(let wonder) = question.subject, let photo = wonder.photo else { return nil }
        return UIImage(named: photo.localAsset)
    }

    @ViewBuilder
    private func mapContent(_ question: QuizQuestion, feedback: MapTapFeedback) -> some View {
        if let context = model.mountainQuestion {
            CountryMapView(context: context, camera: $camera, focused: .constant(false), tapFeedback: feedback) { id in
                model.submitMapTap(id, questionID: question.id)
            }
        } else if let context = model.wonderQuestion {
            PinMapView(land: context.map.land, rivers: [], pins: context.map.pins, eligibleIDs: context.eligibleIDs, mode: .naturalWonders, feedback: feedback, camera: $camera) { id in
                model.submitMapTap(id, questionID: question.id)
            }
        } else if let context = model.riverQuestion {
            PinMapView(land: context.map.land, rivers: context.map.rivers, pins: context.map.pins, eligibleIDs: context.eligibleIDs, mode: .rivers, feedback: feedback, camera: $camera) { id in
                model.submitMapTap(id, questionID: question.id)
            }
        } else if let context = model.countryQuestion {
            CountryMapView(context: context, camera: $camera, focused: .constant(false), tapFeedback: feedback, onMapTap: { id in
                model.submitMapTap(id, questionID: question.id)
            })
        }
    }

    private func controls(_ session: QuizSession) -> some View {
        VStack(spacing: 10) {
            if session.isMapCompletion {
                ProgressView(value: Double(session.completedMapIDs.count), total: Double(session.questionLimit)) {
                    Text("Dokončeno \(session.completedMapIDs.count) z \(session.questionLimit) · Chyby: \(session.result.incorrect)")
                        .font(.footnote)
                }
                .accessibilityLabel(session.settings.mode == .naturalWonders ? "Nalezené přírodní divy" : session.settings.mode == .rivers ? "Dokončené řeky" : "Dokončená území")
                .accessibilityValue("\(session.completedMapIDs.count) z \(session.questionLimit)")
                .accessibilityIdentifier("mapTap.completed")
            }
            if let question = session.question {
                Group {
                    if let selectedID = session.selectedID,
                       let selected = question.options.first(where: { $0.id == selectedID }) {
                        answerFeedback(selected, correct: selected.id == question.correctID)
                    } else if !typeSize.isAccessibilitySize {
                        Color.clear.frame(height: 48).accessibilityHidden(true)
                    }
                }
                .frame(minHeight: typeSize.isAccessibilitySize ? 0 : 48)
            }
            if session.settings.mode == .mountainRanges {
                if session.selectedID != nil {
                    Text(session.isLastQuestion ? "Zobrazuji výsledky…" : "Další otázka za okamžik…")
                        .font(.footnote).foregroundStyle(Palette.muted)
                        .accessibilityIdentifier("mountains.transition")
                }
            } else {
                PrimaryButton(title: session.isLastQuestion ? "Zobrazit výsledky" : "Další otázka") { model.advance() }
                    .disabled(session.selectedID == nil)
                    .accessibilityIdentifier("next")
            }
            if session.questionLimit == 0 {
                Button("Ukončit a zobrazit výsledky") { model.finish() }
                    .font(.subheadline).frame(minHeight: 44).accessibilityIdentifier("finish")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func answerFeedback(_ selected: AnswerOption, correct: Bool) -> some View {
        let correctName = model.session?.question?.subject.nameCs ?? ""
        let message = correct ? "Správně! \(selected.text)" : "Nesprávně. Vybráno: \(selected.text)" + ((model.session?.settings.mode == .usStates || model.session?.settings.mode == .mountainRanges) ? ". Správně: \(correctName)" : "")
        return Label(message, systemImage: correct ? "checkmark.circle.fill" : "xmark.circle.fill")
            .font(.headline)
            .foregroundStyle(correct ? Palette.correct : Palette.incorrect)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(message)
            .accessibilityIdentifier("mapTap.feedback")
    }
}
