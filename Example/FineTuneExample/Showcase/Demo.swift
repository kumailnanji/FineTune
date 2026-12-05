//
//  Demo.swift
//  FineTuneExample
//
//  What the component pages tune: a row of lettered tiles. One subject,
//  shared by every page, so a control met on its own page is the same
//  control when they are all together.
//

import SwiftUI

@Observable
final class Demo {
    enum Weight: String, CaseIterable {
        case light, regular, bold

        var font: Font.Weight {
            switch self {
            case .light: .light
            case .regular: .regular
            case .bold: .bold
            }
        }
    }

    enum Face: String, CaseIterable {
        case standard, rounded, serif, mono

        var design: Font.Design {
            switch self {
            case .standard: .default
            case .rounded: .rounded
            case .serif: .serif
            case .mono: .monospaced
            }
        }
    }

    enum Tint: String, CaseIterable {
        case ink, blue, green, orange, pink

        /// Ink is black on a light page and white on a dark one. The
        /// colour is fixed for a ground rather than left to adapt,
        /// because a panel is dark whatever the app is: an adaptive ink
        /// would be a white dot standing for a black tile.
        func color(onDark: Bool) -> Color {
            switch self {
            case .ink: Color(white: onDark ? 0.96 : 0.12)
            case .blue: Color(red: 0.16, green: 0.45, blue: 0.96)
            case .green: Color(red: 0.13, green: 0.66, blue: 0.42)
            case .orange: Color(red: 0.96, green: 0.52, blue: 0.13)
            case .pink: Color(red: 0.93, green: 0.29, blue: 0.56)
            }
        }
    }

    enum Design {
        static let radius = 24.0
        static let opacity = 1.0
        static let rotation = 0.0
        static let duration = 0.45
    }

    static let samples = ["Aa", "Bg", "Ff", "Qy", "Rk", "Wm", "Zz", "42"]

    var radius = Design.radius
    var opacity = Design.opacity
    var rotation = Design.rotation
    var duration = Design.duration
    var tiles = 1
    var outline = false
    var shadow = false
    var weight = Weight.regular
    var face = Face.standard
    var sample = "Aa"
    var tint = Tint.ink
    var replays = 0
    /// Whether the page the tiles are on is dark. The stage keeps it.
    var onDark = false

    /// A tile's side for the number of tiles, so four still fit.
    var side: Double { [96.0, 88, 76, 64][min(max(tiles, 1), 4) - 1] }

    /// How round the tile is: 0 a square, 1 a circle.
    var roundness: Double { min(radius / (side / 2), 1) }

    func reset() {
        radius = Design.radius
        opacity = Design.opacity
        rotation = Design.rotation
        duration = Design.duration
        tiles = 1
        outline = false
        shadow = false
        weight = .regular
        face = .standard
        sample = "Aa"
        tint = .ink
    }

    /// Three settings of every dial, to step between: what a panel's
    /// variants are made of.
    enum Look: String, CaseIterable {
        case plain, soft, loud

        var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
    }

    /// Sets every dial for a look. The letters stay as they are: they
    /// are what is being looked at, not what is being designed.
    func show(_ look: Look) {
        let letters = sample
        reset()
        sample = letters
        switch look {
        case .plain:
            break
        case .soft:
            radius = 44
            tiles = 2
            shadow = true
            weight = .light
            face = .rounded
            tint = .blue
        case .loud:
            radius = 6
            tiles = 3
            outline = true
            weight = .bold
            face = .mono
            tint = .orange
        }
    }

    func shuffle() {
        radius = Double(Int.random(in: 0...48))
        rotation = Double(Int.random(in: -30...30))
        tiles = Int.random(in: 1...4)
        weight = Weight.allCases.randomElement() ?? .regular
        face = Face.allCases.randomElement() ?? .standard
        sample = Self.samples.randomElement() ?? "Aa"
        tint = Tint.allCases.randomElement() ?? .ink
        replays += 1
    }
}

/// The tiles, on a quiet stage.
struct DemoStage: View {
    let demo: Demo
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let side = demo.side
        HStack(spacing: 14) {
            ForEach(0..<demo.tiles, id: \.self) { _ in
                tile(side: side)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 176)
        .background(Palette.well, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .animation(.snappy(duration: 0.3), value: demo.tiles)
        .animation(.snappy(duration: 0.3), value: demo.outline)
        .animation(.snappy(duration: 0.3), value: demo.shadow)
        .animation(.snappy(duration: 0.3), value: demo.tint)
        .animation(.snappy(duration: 0.3), value: demo.weight)
        .animation(.snappy(duration: 0.3), value: demo.face)
        .onChange(of: scheme, initial: true) { demo.onDark = scheme == .dark }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("demo.stage")
        .accessibilityLabel("Tiles")
        .accessibilityValue(summary)
    }

    /// What the stage is showing, in words: what the touch tests read.
    private var summary: String {
        "\(demo.tiles) tiles, radius \(Int(demo.radius)), \(demo.outline ? "outlined" : "plain"), "
            + "\(demo.weight.rawValue), \(demo.face.rawValue), \(demo.tint.rawValue), replayed \(demo.replays)"
    }

    private func tile(side: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: min(demo.radius, side / 2), style: .continuous)
        return shape
            .fill(demo.tint.color(onDark: scheme == .dark))
            .overlay {
                Text(demo.sample)
                    .font(.system(size: side * 0.36, weight: demo.weight.font, design: demo.face.design))
                    .foregroundStyle(Palette.pageWhite)
                    .contentTransition(.numericText())
            }
            .overlay {
                shape
                    .strokeBorder(Palette.ink.opacity(demo.outline ? 0.34 : 0), lineWidth: 3)
                    .padding(-7)
            }
            .frame(width: side, height: side)
            .shadow(color: .black.opacity(demo.shadow ? 0.22 : 0), radius: 14, y: 8)
            .opacity(demo.opacity)
            .rotationEffect(.degrees(demo.rotation))
            .phaseAnimator([1.0, 0.78], trigger: demo.replays) { view, scale in
                view.scaleEffect(scale)
            } animation: { _ in
                .spring(duration: demo.duration, bounce: 0.45)
            }
    }
}
