import SwiftUI

struct CountryQuizView: View {
    @ObservedObject var model: AppViewModel
    @State private var confirmHome=false
    @State private var camera=MapCamera()
    @State private var focused=false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var landscapeWhileSearching: Bool?
    @State private var answersExpanded = false

    var body: some View {
        GeometryReader { full in
            if let context=model.countryQuestion, let session=model.session {
                VStack(spacing:0) {
                    QuizHeaderView(session:session,availableWidth:full.size.width) { confirmHome=true }
                        .padding(.horizontal,20).padding(.vertical,8)
                    GeometryReader { content in
                        // Keep the layout stable while the keyboard changes the available height.
                        let landscape = landscapeWhileSearching ?? (sizeClass != .compact && full.size.width > full.size.height)
                        if landscape {
                            HStack(alignment:.top,spacing:16) {
                                mapPane(context).frame(width:max(1,(content.size.width-48)*0.55))
                                controls(context,session:session,landscape:true,regular:full.size.width>1000)
                                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                            }.padding(16).accessibilityIdentifier("country.layout.landscape")
                        } else {
                            let mapFirst = sizeClass == .compact
                            VStack(spacing:14) {
                                if mapFirst && landscapeWhileSearching == nil && session.selectedID == nil {
                                    prompt(context.question, regular: false)
                                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                                }
                                mapPane(context)
                                    .frame(height: portraitMapHeight(content.size.height, session: session, mapFirst: mapFirst))
                                controls(context, session: session, landscape: false, regular: full.size.width > 650,
                                         mapFirst: mapFirst)
                                    .frame(maxHeight: .infinity)
                            }.padding(16).accessibilityIdentifier("country.layout.portrait")
                        }
                    }
                }
                .onChange(of:context.question.id) { _,_ in
                    camera.reset()
                    focused = false
                    landscapeWhileSearching = nil
                    answersExpanded = false
                }
            } else {
                VStack(spacing:20) {
                    Text("Mapu se nepodařilo připravit.").font(.headline)
                    PrimaryButton(title:"Hlavní menu",icon:"house") { confirmHome=true }
                }.padding(24)
            }
        }
        .accessibilityElement(children:.contain)
        .accessibilityIdentifier("country.quiz")
        .alert("Opravdu chcete ukončit aktuální hru?",isPresented:$confirmHome) {
            Button("Pokračovat ve hře",role:.cancel) { }
            Button("Ukončit hru",role:.destructive) { model.home() }
        }
    }
    private func mapPane(_ context: CountryQuestionContext) -> some View {
        VStack(alignment:.leading,spacing:8) {
            Text(context.region.title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                .accessibilityIdentifier("country.region")
            CountryMapView(context:context,camera:$camera,focused:$focused)
                .id(context.region).transition(.opacity)
                .animation(reduceMotion ? nil:.easeInOut(duration:0.18),value:context.region)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
            .accessibilityElement(children:.contain).accessibilityIdentifier("country.mapPane")
    }
    private func portraitMapHeight(_ height: CGFloat, session: QuizSession, mapFirst: Bool) -> CGFloat {
        let available = max(0, height - 46)
        if landscapeWhileSearching != nil { return available * 0.26 }
        if !mapFirst { return available * (typeSize.isAccessibilitySize ? 0.30 : 0.42) }
        if answersExpanded && session.selectedID == nil { return available * 0.27 }
        if session.selectedID != nil { return available * 0.53 }
        // Reserve room for the prompt, search, a tappable answer and the action buttons.
        let reserved: CGFloat = (session.questionLimit == 0 ? 330 : 285) + (typeSize.isAccessibilitySize ? 95 : 0)
        return min(available * 0.56, max(available * 0.23, available - reserved))
    }

    private func controls(_ context: CountryQuestionContext, session: QuizSession, landscape: Bool, regular: Bool,
                          mapFirst: Bool = false) -> some View {
        let question = context.question
        let selection = question.options.first { $0.id == model.countrySelection }
        let editing = landscapeWhileSearching != nil && session.selectedID == nil
        let controlTextLimit: DynamicTypeSize = landscape ? .accessibility5 : .accessibility1
        return VStack(spacing: 10) {
            if let submitted = session.selectedID {
                ScrollView {
                    VStack(spacing: 10) {
                        if let selection { selectionLabel(selection.text) }
                        feedback(context, correct: submitted == context.countryID)
                    }
                }
            } else {
                if !editing && !mapFirst {
                    prompt(question, regular: regular).dynamicTypeSize(...controlTextLimit)
                }
                MapAnswerList(options: question.options, selectedID: model.countrySelection,
                              select: { model.selectCountry($0) },
                              onFocusChange: { landscapeWhileSearching = $0 ? landscape : nil })
                    .id(question.id)
                if let selection, !editing {
                    selectionLabel(selection.text).dynamicTypeSize(...controlTextLimit)
                }
                if mapFirst && !editing {
                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                            answersExpanded.toggle()
                        }
                    } label: {
                        Label(answersExpanded ? "Zvětšit mapu" : "Rozbalit odpovědi",
                              systemImage: answersExpanded ? "chevron.up" : "chevron.down")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(Palette.highlight)
                            .background(Palette.card, in: RoundedRectangle(cornerRadius: 14))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .dynamicTypeSize(...controlTextLimit)
                    .accessibilityIdentifier("country.expandAnswers")
                }
            }
            if session.selectedID == nil && !editing {
                PrimaryButton(title:"Potvrdit",icon:"checkmark") { model.submitSelectedCountry() }
                    .disabled(!model.canSubmitCountry).opacity(model.canSubmitCountry ? 1:0.45)
                    .dynamicTypeSize(...controlTextLimit)
                    .accessibilityIdentifier("country.submit")
            } else if session.selectedID != nil {
                PrimaryButton(title:session.isLastQuestion ? "Zobrazit výsledky":"Další otázka") {
                    camera.reset(); focused=false; model.advance()
                }.dynamicTypeSize(...controlTextLimit).accessibilityIdentifier("next")
            }
            if session.questionLimit == 0 && !editing {
                Button("Ukončit a zobrazit výsledky") { model.finish() }
                    .font(.subheadline).dynamicTypeSize(...controlTextLimit)
                    .frame(minHeight:32).accessibilityIdentifier("finish")
            }
        }
        .frame(maxWidth:.infinity)
        .accessibilityElement(children:.contain).accessibilityIdentifier("country.controls")
    }

    private func prompt(_ question: QuizQuestion, regular: Bool) -> some View {
        Text(question.mode.prompt)
            .font(regular ? .title3.weight(.semibold) : .headline)
            .multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)
    }

    private func selectionLabel(_ text: String) -> some View {
        Text("Vybráno: \(text)")
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("country.selection")
    }

    private func feedback(_ context: CountryQuestionContext, correct: Bool) -> some View {
        let name = context.question.subject.nameCs
        let color = correct ? Palette.correct : Palette.incorrect
        return Label(correct ? "Správně! \(name)" : "Správná odpověď: \(name)",
                     systemImage: correct ? "checkmark.circle.fill" : "xmark.circle.fill")
            .font(.subheadline.weight(.semibold)).foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
            .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(color))
            .accessibilityIdentifier("country.feedback")
    }
}

private struct MapAnswerList: View {
    let options: [AnswerOption]
    let selectedID: String?
    let select: (String) -> Void
    let onFocusChange: (Bool) -> Void

    @State private var query = ""
    @FocusState private var searching: Bool

    var body: some View {
        let matches = AnswerOption.matching(query, in: options)
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                TextField("Hledat odpověď", text: $query)
                    .focused($searching)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit { searching = false }
                    .accessibilityIdentifier("country.search")
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Vymazat hledání")
                    .accessibilityIdentifier("country.clearSearch")
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, query.isEmpty ? 12 : 0)
            .frame(minHeight: 44)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 14))

            ScrollView {
                if matches.isEmpty {
                    Text("Žádné odpovědi nenalezeny.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(14)
                        .accessibilityIdentifier("country.noMatches")
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(matches) { option in
                            let selected = option.id == selectedID
                            Button {
                                searching = false
                                select(option.id)
                            } label: {
                                HStack {
                                    Text(option.text).multilineTextAlignment(.leading)
                                    Spacer(minLength: 8)
                                    if selected {
                                        Image(systemName: "checkmark").foregroundStyle(Palette.highlight)
                                            .accessibilityHidden(true)
                                    }
                                }
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .background(selected ? Palette.accent.opacity(0.1) : Color.clear)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .accessibilityIdentifier("country.option.\(option.id)")
                            Divider().padding(.leading, 12)
                        }
                    }
                }
            }
            .id(query)
            .scrollDismissesKeyboard(.interactively)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 14))
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("country.answerList")
        .onChange(of: searching) { _, focused in onFocusChange(focused) }
    }
}
