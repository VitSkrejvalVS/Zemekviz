import SwiftUI

struct QuizHeaderView: View {
    let session: QuizSession
    let availableWidth: CGFloat
    let onHome: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var compactHome: Bool { availableWidth < 600 && typeSize >= .xxLarge }

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                homeButton
                Spacer(minLength: 0)
                headerInfo
                    .layoutPriority(1)
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    progressLabel(session)
                    score(session)
                }
            }
            AtlasRule()
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private var headerInfo: some View {
        VStack(spacing: 1) {
            Text(session.question?.mode.title ?? session.settings.mode.title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1).minimumScaleFactor(0.72)
                .accessibilityIdentifier("question.mode")
            if let region = session.question?.subject.continent {
                Text(session.settings.mode == .usStates ? "USA" : region.title).font(.caption).foregroundStyle(Palette.muted)
                    .lineLimit(1).minimumScaleFactor(0.72)
            }
        }
        .multilineTextAlignment(.center)
    }

    private var homeButton: some View {
        Button(action: onHome) {
            HStack(spacing: 5) {
                Image(systemName: "chevron.left").accessibilityHidden(true)
                if !compactHome { Text("Menu") }
            }
            .font(.subheadline.weight(.semibold)).lineLimit(1)
            .foregroundStyle(Palette.highlight)
            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Hlavní menu").accessibilityIdentifier("home")
    }

    private func progressLabel(_ s: QuizSession) -> some View {
        let progress: String
        let label: String
        if s.isMapCompletion {
            progress = "\(s.completedMapIDs.count) / \(s.questionLimit)"
            label = "Dokončeno \(s.completedMapIDs.count) z \(s.questionLimit) území"
        } else if s.questionLimit > 0 {
            progress = "\(s.question?.id ?? 1) / \(s.questionLimit)"
            label = "Otázka \(s.question?.id ?? 1) z \(s.questionLimit)"
        } else {
            progress = "\(s.question?.id ?? 1)"
            label = "Otázka \(s.question?.id ?? 1)"
        }
        return Text(progress)
            .font(.subheadline.bold()).monospacedDigit().foregroundStyle(.secondary)
            .dynamicTypeSize(...DynamicTypeSize.large)
            .lineLimit(1)
            .accessibilityLabel(label)
            .accessibilityIdentifier("progress")
    }

    private func score(_ s: QuizSession) -> some View {
        Text("Skóre: \(s.score)")
            .font(.caption.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.75)
            .dynamicTypeSize(...DynamicTypeSize.large)
            .foregroundStyle(Palette.muted)
            .accessibilityIdentifier("score")
    }
}
