import SwiftUI

struct QuizHeaderView: View {
    let session: QuizSession
    let availableWidth: CGFloat
    let onHome: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var compactHome: Bool { availableWidth < 600 && typeSize >= .xxLarge }

    var body: some View {
        header(session, availableWidth: availableWidth)
            // Navigation and status stay compact; question/answer text keeps the
            // user's full Dynamic Type setting in the surrounding quiz screen.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    @ViewBuilder
    private func header(_ s: QuizSession, availableWidth: CGFloat) -> some View {
        // Exactly one active Menu button, with no duplicate layout candidates.
        if availableWidth >= 360 {
            HStack(spacing: 8) {
                homeButton
                Spacer(minLength: 0)
                headerInfo(s)
                Spacer(minLength: 0)
                score(s)
            }
        } else {
            VStack(spacing: 8) {
                HStack { homeButton; Spacer(); score(s) }
                headerInfo(s)
            }
        }
    }

    private func headerInfo(_ s: QuizSession) -> some View {
        VStack(spacing: 3) {
            Text(s.question?.mode.title ?? s.settings.mode.title)
                .font(.caption.weight(.semibold)).foregroundStyle(Palette.highlight)
                .lineLimit(1).minimumScaleFactor(0.8)
                .accessibilityIdentifier("question.mode")
            progressLabel(s)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: true, vertical: false)
    }

    private var homeButton: some View {
        Button(action: onHome) {
            Group {
                if compactHome { Image(systemName: "house") }
                else { Label("Menu", systemImage: "house") }
            }
            .font(.subheadline.bold()).lineLimit(1)
            .padding(.horizontal, compactHome ? 0 : 12)
            .frame(minWidth: 44, minHeight: 44)
            .background(Palette.card, in: Capsule())
            .contentShape(Capsule())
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
        Label("Skóre: \(s.score)", systemImage: "sparkles")
            .font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.8)
            .foregroundStyle(Palette.highlight).padding(12)
            .background(Palette.accent.opacity(0.10), in: Capsule())
            .accessibilityIdentifier("score")
    }
}
