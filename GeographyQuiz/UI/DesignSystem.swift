import CoreText
import SwiftUI

enum Palette {
    static let background = adaptive(0xF6F2E7, 0x192823)
    static let card = adaptive(0xECE7D9, 0x24362F)
    static let ink = adaptive(0x162E2A, 0xF3EDDC)
    static let muted = adaptive(0x4E6158, 0xBACABE)
    static let separator = adaptive(0xC9CFC2, 0x495B50)
    static let accent = adaptive(0x075A4B, 0x85D1B3)
    static let highlight = accent
    static let onAccent = adaptive(0xFFFFFF, 0x16342A)
    static let selection = adaptive(0xDCE9DD, 0x274C40)
    static let selectionBorder = adaptive(0x78988A, 0x8BA79C)
    static let mapMountain = adaptive(0xAE8B62, 0xC8A77A)
    static let mapRiver = adaptive(0x1E6592, 0x39B8FF)
    static let mapHighlight = adaptive(0x246C95, 0x8DCFF1)
    static let mapLand = adaptive(0xF4EFDC, 0x3F5045)
    static let mapWater = adaptive(0xC7DEDF, 0x27454E)
    static let mapBorder = adaptive(0x617E77, 0x8BA79C)
    static let correct = adaptive(0x216947, 0x6BC999)
    static let incorrect = adaptive(0xA13634, 0xFF9389)

    private static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let value = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((value >> 16) & 255) / 255,
                           green: CGFloat((value >> 8) & 255) / 255,
                           blue: CGFloat(value & 255) / 255, alpha: 1)
        })
    }
}

enum AtlasTypography {
    private static let displayName: String? = {
        let name = "InstrumentSerif-Regular"
        if let url = Bundle.main.url(forResource: name, withExtension: "ttf") {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        return UIFont(name: name, size: 17) == nil ? nil : name
    }()

    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        if let displayName { return .custom(displayName, size: size, relativeTo: style) }
        return .system(style, design: .serif)
    }
}

struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(16)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 12))
    }
}

extension View {
    func quizCard() -> some View { modifier(CardStyle()) }
}

struct AtlasRule: View {
    var body: some View {
        Rectangle().fill(Palette.separator).frame(height: 1)
            .accessibilityHidden(true)
    }
}

/// An external source or licence link that reads as a link and has a full-size tap area.
struct SourceLink: View {
    let title: String
    let destination: URL

    init(_ title: String, destination: URL) {
        self.title = title
        self.destination = destination
    }

    var body: some View {
        Link(destination: destination) {
            Text(title).underline()
                .multilineTextAlignment(.leading)
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .foregroundStyle(Palette.highlight)
    }
}

struct PrimaryButton: View {
    let title: String
    var icon: String? = nil
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(title).font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                if let icon { Image(systemName: icon).accessibilityHidden(true) }
            }
            .frame(maxWidth: .infinity, minHeight: 49)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .foregroundStyle(isEnabled ? Palette.onAccent : Palette.muted)
            .background(isEnabled ? Palette.accent : Palette.card, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct FlagView: View {
    let country: Country

    var body: some View {
        Image(country.flagAsset).resizable().scaledToFit()
            .padding(.horizontal, 46).padding(.vertical, 20)
            .frame(maxWidth: .infinity, maxHeight: 310)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 10))
            .accessibilityLabel("Vlajka hledaného státu")
            .accessibilityIdentifier("question.flag.\(country.id)")
    }
}
