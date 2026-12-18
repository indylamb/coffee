import SwiftUI

// The design tokens from the canvas ("Visual system" board). Change them here, nowhere else.

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }

    /// Paper white: nearly white with a hint of cream. No grain.
    static let paper = Color(hex: 0xFEFDFA)
    /// Cards sit on the paper in pure white.
    static let card = Color.white
    /// Near-black brown for text and icons. No blue anywhere.
    static let ink = Color(hex: 0x241911)
    /// Warm grey-brown for labels and quiet text.
    static let inkSoft = Color(hex: 0x6E6358)
    /// Primary pill: warm dark brown.
    static let primaryPill = Color(hex: 0x4A3324)
    /// Secondary pill and the + button.
    static let secondaryPill = Color(hex: 0xEFEBE2)
    /// The coffee itself.
    static let coffee = Color(hex: 0x6B4A2E)
    /// Hairlines between rows and above the tab bar.
    static let rule = Color(hex: 0x241911).opacity(0.10)
}

/// Newsreader for titles, writing and buttons. Josefin Sans SemiBold only for the
/// COFFEE logo and its little sibling: small spaced caps labels (names, dates, headers).
enum CoffeeFont {
    static func newsreader(_ size: CGFloat, medium: Bool = false) -> Font {
        .custom(medium ? "Newsreader-Medium" : "Newsreader-Regular", size: size)
    }

    static func josefin(_ size: CGFloat) -> Font {
        .custom("JosefinSans-SemiBold", size: size)
    }

    // The one type scale.
    static let screenTitle = newsreader(32, medium: true)
    static let postTitle = newsreader(28, medium: true)
    static let cardTitle = newsreader(22, medium: true)
    static let reading = newsreader(19)
    static let body = newsreader(17)
    static let button = newsreader(15)
    static let quiet = newsreader(17)
    static let label = josefin(11.5)
    static let logo = josefin(26)
}

// MARK: - Buttons: four kinds only

/// Primary: one per screen (Share, Accept). 36pt pill, 44pt tap area.
struct PrimaryPillStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(CoffeeFont.button)
            .foregroundStyle(Color.paper)
            .padding(.horizontal, 18)
            .frame(height: 36)
            .background(Capsule().fill(Color.primaryPill))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}

/// Secondary: Save draft, Invite.
struct SecondaryPillStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(CoffeeFont.button)
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 18)
            .frame(height: 36)
            .background(Capsule().fill(Color.secondaryPill))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}

/// Quiet: Cancel, back out, Save in the composer header.
struct QuietTextStyle: ButtonStyle {
    var color: Color = .inkSoft
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(CoffeeFont.quiet)
            .foregroundStyle(color)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Icon: write, settings, back. 44pt square.
struct IconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 20, weight: .light))
            .foregroundStyle(Color.ink)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

extension ButtonStyle where Self == PrimaryPillStyle { static var primaryPill: PrimaryPillStyle { .init() } }
extension ButtonStyle where Self == SecondaryPillStyle { static var secondaryPill: SecondaryPillStyle { .init() } }
extension ButtonStyle where Self == QuietTextStyle { static var quiet: QuietTextStyle { .init() } }
extension ButtonStyle where Self == IconButtonStyle { static var icon: IconButtonStyle { .init() } }

// MARK: - Small helpers

/// A small spaced-caps label in Josefin, like a little version of the logo (names, dates, section headers).
struct SmallCapsLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased())
            .font(CoffeeFont.label)
            .tracking(11.5 * 0.1)
            .foregroundStyle(Color.inkSoft)
            .accessibilityLabel(text)
    }
}

/// The COFFEE wordmark: Josefin SemiBold caps, slightly spaced.
struct Wordmark: View {
    var body: some View {
        Text("COFFEE")
            .font(CoffeeFont.logo)
            .tracking(26 * 0.06)
            .foregroundStyle(Color.ink)
            .accessibilityLabel("Coffee")
    }
}

extension View {
    /// White card on the paper with a soft shadow.
    func cardSurface() -> some View {
        self
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.card))
            .shadow(color: Color(hex: 0x3C2814).opacity(0.08), radius: 1, y: 1)
            .shadow(color: Color(hex: 0x3C2814).opacity(0.06), radius: 6, y: 4)
    }
}
