//
//  HomeScreen.swift
//  FineTuneExample
//
//  The way in: the mark and the name, what the kit is, then a page per
//  preset and the page that puts them all to work.
//

import FineTune
import SwiftUI

/// Where the home screen leads.
enum Route: Hashable {
    case component(Component)
    case together
    case variants

    /// `-example.screen slider` opens a page directly, for tests and
    /// screenshots.
    init?(argument: String) {
        switch argument {
        case "together": self = .together
        case "variants": self = .variants
        default:
            guard let component = Component(rawValue: argument) else { return nil }
            self = .component(component)
        }
    }
}

/// The mark and the name, as drawn: the mark at 24, the name set
/// semibold at 16 beside it.
struct Lockup: View {
    var body: some View {
        HStack(spacing: 2) {
            Image("Mark")
            Text("FineTune")
                .font(.system(size: 16, weight: .semibold))
        }
        .foregroundStyle(Palette.ink)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("FineTune")
        .accessibilityAddTraits(.isHeader)
    }
}

struct HomeScreen: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        AnchoredScroll {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center) {
                    Lockup()
                    Spacer()
                    Text(version)
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundStyle(Palette.secondary)
                        .accessibilityLabel("Version \(version)")
                        .accessibilityIdentifier("home.version")
                }
                .padding(.top, 14)

                Text("A tuning panel that lifts your app instead of covering it.")
                    .font(.system(size: 30, weight: .semibold))
                    .tracking(-0.7)
                    .lineSpacing(1)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 44)

                Text("List a screen's dials as presets. Opening the panel shrinks the app into a live preview above it, so every change is seen as it is made. Tap with three fingers on any page to try it.")
                    .font(.system(size: 16))
                    .lineSpacing(3)
                    .foregroundStyle(Palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)

                Heading("Components")
                    .padding(.top, 40)
                VStack(spacing: 0) {
                    ForEach(Component.allCases) { component in
                        Entry(route: .component(component), glyph: .component(component),
                              title: component.title, line: component.line,
                              isLast: component == Component.allCases.last)
                    }
                }

                Heading("Example")
                    .padding(.top, 32)
                VStack(spacing: 0) {
                    Entry(route: .together, glyph: .together, title: "All together",
                          line: "Every preset tuning one subject", isLast: false)
                    Entry(route: .variants, glyph: .variants, title: "Variants",
                          line: "Named settings to step between", isLast: true)
                }
            }
            .padding(.horizontal, Page<EmptyView>.inset)
            .padding(.bottom, 32)
        }
        .background(Palette.pageWhite.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .fineTune("FineTune") {
            TunePage.panelAppearance()
        }
    }
}

/// A quiet label over a group: sentence case, never an eyebrow.
struct Heading: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Palette.secondary)
            .accessibilityAddTraits(.isHeader)
            .id(text)
    }
}

/// One way in: a drawing of the thing, its name, a line about it.
private struct Entry: View {
    let route: Route
    let glyph: Glyph.Kind
    let title: String
    let line: String
    let isLast: Bool

    var body: some View {
        NavigationLink(value: route) {
            HStack(spacing: 14) {
                Glyph(kind: glyph)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Palette.ink)
                    Text(line)
                        .font(.system(size: 14))
                        .foregroundStyle(Palette.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.placeholder)
            }
            .frame(height: 68)
            .overlay(alignment: .bottom) {
                if !isLast {
                    Rectangle()
                        .fill(Palette.hairline)
                        .frame(height: 1)
                        .padding(.leading, Glyph.size.width + 14)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(EntryStyle())
        .accessibilityIdentifier("home.\(title)")
    }
}

private struct EntryStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.5 : 1)
            .animation(.snappy(duration: 0.16), value: configuration.isPressed)
    }
}

// MARK: - Glyphs

/// A small drawing of a row, in place of an icon: each entry shows the
/// control it leads to.
struct Glyph: View {
    enum Kind: Hashable {
        case component(Component)
        case together
        case variants
    }

    static let size = CGSize(width: 56, height: 40)

    let kind: Kind

    var body: some View {
        ZStack {
            switch kind {
            case .component(.slider):
                let fill = Self.size.width * 0.58
                ZStack(alignment: .leading) {
                    Palette.ink.opacity(0.13)
                        .frame(width: fill)
                    Capsule()
                        .fill(Palette.ink.opacity(0.5))
                        .frame(width: 2.5, height: 16)
                        .offset(x: fill - 6.5)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            case .component(.stepper):
                HStack(spacing: 4) {
                    step("minus")
                    step("plus")
                }
            case .component(.toggle):
                Capsule()
                    .fill(Palette.ink)
                    .frame(width: 32, height: 19)
                    .overlay(alignment: .trailing) {
                        Circle()
                            .fill(Palette.pageWhite)
                            .frame(width: 15, height: 15)
                            .padding(2)
                    }
            case .component(.choice):
                HStack(spacing: 2) {
                    segment(isOn: false)
                    segment(isOn: true)
                    segment(isOn: false)
                }
            case .component(.colour):
                HStack(spacing: 7) {
                    Circle().fill(Palette.ink).frame(width: 10, height: 10)
                        .overlay { Circle().strokeBorder(Palette.ink, lineWidth: 1.5).padding(-3.5) }
                    Circle().fill(Palette.ink.opacity(0.42)).frame(width: 10, height: 10)
                    Circle().fill(Palette.ink.opacity(0.18)).frame(width: 10, height: 10)
                }
                .offset(x: 1.5)
            case .component(.action):
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Palette.ink)
                    .frame(width: 36, height: 20)
                    .overlay {
                        Image(systemName: "play.fill")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(Palette.pageWhite)
                    }
            case .component(.readout):
                Text("42")
                    .font(.system(size: 14, weight: .medium, design: .monospaced))
                    .foregroundStyle(Palette.ink.opacity(0.62))
            case .component(.note):
                VStack(alignment: .leading, spacing: 4) {
                    bar(width: 30)
                    bar(width: 22)
                }
            case .together:
                VStack(spacing: 3) {
                    bar(width: 34, height: 6, opacity: 0.16)
                    bar(width: 34, height: 6, opacity: 0.42)
                    bar(width: 34, height: 6, opacity: 0.16)
                }
            case .variants:
                HStack(spacing: 5) {
                    picture(isOn: false)
                    picture(isOn: true)
                    picture(isOn: false)
                }
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Palette.well)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityHidden(true)
    }

    private func step(_ symbol: String) -> some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(Palette.ink.opacity(0.13))
            .frame(width: 20, height: 20)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: 9, weight: .heavy))
                    .foregroundStyle(Palette.ink.opacity(0.7))
            }
    }

    private func segment(isOn: Bool) -> some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(Palette.ink.opacity(isOn ? 1 : 0.13))
            .frame(width: 12, height: 18)
    }

    private func picture(isOn: Bool) -> some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(Palette.ink.opacity(isOn ? 0.42 : 0.16))
            .frame(width: 9, height: 17)
            .overlay {
                if isOn {
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .strokeBorder(Palette.ink, lineWidth: 1.5)
                        .padding(-3)
                }
            }
    }

    private func bar(width: CGFloat, height: CGFloat = 3, opacity: Double = 0.34) -> some View {
        Capsule()
            .fill(Palette.ink.opacity(opacity))
            .frame(width: width, height: height)
    }
}

#Preview {
    NavigationStack {
        HomeScreen()
    }
}
