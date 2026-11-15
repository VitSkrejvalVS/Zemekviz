import SwiftUI

enum Palette {
    static let accent = Color(red: 0.03, green: 0.43, blue: 0.39)
    static let highlight = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.45, green: 0.84, blue: 0.75, alpha: 1) : UIColor(red: 0.03, green: 0.43, blue: 0.39, alpha: 1) })
    // No blue existed in the original palette; use Apple's adaptive semantic blue.
    static let mapHighlight = Color(uiColor: .systemBlue)
    static let mapLand = Color(uiColor: .secondarySystemGroupedBackground)
    static let mapWater = Color(red: 0.79, green: 0.88, blue: 0.92)
    static let mapBorder = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.28)
            : UIColor(red: 0.28, green: 0.35, blue: 0.40, alpha: 1)
    })
    static let background = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let correct = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.45, green: 0.86, blue: 0.55, alpha: 1) : UIColor(red: 0.08, green: 0.43, blue: 0.22, alpha: 1) })
    static let incorrect = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 1, green: 0.48, blue: 0.50, alpha: 1) : UIColor(red: 0.72, green: 0.12, blue: 0.16, alpha: 1) })
}
struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(20).background(Palette.card, in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.primary.opacity(0.04)))
    }
}
extension View { func quizCard() -> some View { modifier(CardStyle()) } }
struct PrimaryButton: View {
    let title: String
    var icon: String = "arrow.right"
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(title).font(.headline)
                Image(systemName: icon).accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18).padding(.horizontal)
            .foregroundStyle(.white)
            .background(Palette.accent, in: RoundedRectangle(cornerRadius: 18))
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
    }
}
struct SectionTitle: View {
    let number: String
    let title: String
    var body: some View {
        HStack(spacing: 10) {
            Text(number).font(.caption.bold()).foregroundStyle(Palette.highlight)
                .padding(8).background(Palette.accent.opacity(0.10), in: Circle())
            Text(title).font(.title3.bold())
        }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
}
struct FlagView: View {
    let country: Country
    var body: some View {
        Image(country.flagAsset).resizable().scaledToFit()
            .padding(20).frame(maxWidth: .infinity, maxHeight: 310)
            .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.black.opacity(0.06)))
            .shadow(color: .black.opacity(0.07), radius: 16, y: 8)
            // Naming the country here would disclose the answer to VoiceOver users.
            .accessibilityLabel("Vlajka hledaného státu")
            .accessibilityIdentifier("question.flag.\(country.id)")
    }
}
