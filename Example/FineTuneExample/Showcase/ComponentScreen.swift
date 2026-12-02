//
//  ComponentScreen.swift
//  FineTuneExample
//
//  One preset on its own page: what it is for, the real thing to try on
//  the tiles, then every state it can be in, laid out one under the
//  other so the spacing can be checked against itself.
//
//  The rows on these pages are the kit's own rows, drawn in place with
//  `TuneSpecimen`. They follow FineTune's options, so changing the
//  colours, the row height or the slider style in the panel restyles
//  the whole page.
//

@_spi(Showcase) import FineTune
import SwiftUI

struct ComponentScreen: View {
    let component: Component
    let demo: Demo
    @State private var showsPanel = false

    var body: some View {
        Page(component.title, summary: component.summary) {
            VStack(spacing: 10) {
                DemoStage(demo: demo)
                TuneSpecimen { component.controls(demo) }
                    .accessibilityIdentifier("specimen.live")
            }

            Text("These rows are live. To feel them where they belong, open the panel: the button above, or three fingers anywhere.")
                .font(.system(size: 14))
                .lineSpacing(2)
                .foregroundStyle(Palette.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)

            states
                .padding(.top, 36)

            Heading("In code")
                .padding(.top, 36)
            CodeBlock(component.code)
                .padding(.top, 12)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                FineTuneButton(isPresented: $showsPanel)
                    .accessibilityIdentifier("page.tune")
            }
        }
        .fineTune(component.title, isPresented: $showsPanel) {
            TunePage(component.title, systemImage: component.symbol) {
                component.controls(demo)
            }
            TunePage.panelAppearance()
        }
    }

    @ViewBuilder
    private var states: some View {
        switch component {
        case .slider: SliderStates(demo: demo)
        case .stepper: StepperStates()
        case .toggle: ToggleStates()
        case .choice: ChoiceStates()
        case .colour: ColourStates()
        case .action: ActionStates()
        case .readout: ReadoutStates()
        case .note: NoteStates()
        }
    }
}

// MARK: - Page furniture

/// The scrolling column every showcase page sits in.
///
/// `-example.anchor <title>` starts the page scrolled to the sample or
/// heading of that name, so any state can be put on screen and looked
/// at without a touch.
struct Page<Content: View>: View {
    /// The one inset every showcase page shares, home included.
    static var inset: CGFloat { 22 }

    let title: String
    let summary: String
    @ViewBuilder var content: Content

    init(_ title: String, summary: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.summary = summary
        self.content = content()
    }

    var body: some View {
        AnchoredScroll {
                VStack(alignment: .leading, spacing: 0) {
                    // Set in the page, in the home screen's voice and on
                    // its inset, not in the bar.
                    Text(title)
                        .font(.system(size: 30, weight: .semibold))
                        .tracking(-0.7)
                        .foregroundStyle(Palette.ink)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("page.title")
                    Text(summary)
                        .font(.system(size: 16))
                        .lineSpacing(3)
                        .foregroundStyle(Palette.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10)
                        .padding(.bottom, 24)
                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Self.inset)
                .padding(.top, 8)
                .padding(.bottom, 40)
        }
        .background(Palette.pageWhite.ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A scroll view that can start part-way down.
struct AnchoredScroll<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                content
            }
            .task {
                guard let anchor = UserDefaults.standard.string(forKey: "example.anchor") else { return }
                try? await Task.sleep(for: .milliseconds(300))
                proxy.scrollTo(anchor, anchor: .top)
            }
        }
    }
}

/// The one thing a page is for, when that thing is the panel.
struct OpenPanelButton: View {
    @Binding var isPresented: Bool

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            HStack(spacing: 8) {
                Image.fineTuneDial
                    .resizable()
                    .frame(width: 20, height: 20)
                Text(isPresented ? "Close the panel" : "Open the panel")
                    .font(.system(size: 16, weight: .semibold))
                    .contentTransition(.interpolate)
            }
            .foregroundStyle(Palette.pageWhite)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(Palette.ink, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("page.open")
    }
}

/// A named state: what it is, a sentence on what changes, the row.
struct Sample<Content: View>: View {
    let title: String
    let detail: String
    @ViewBuilder var content: Content

    init(_ title: String, _ detail: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.detail = detail
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                if !detail.isEmpty {
                    Text(detail)
                        .font(.system(size: 14))
                        .lineSpacing(2)
                        .foregroundStyle(Palette.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            content
        }
        .id(title)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sample.\(title)")
    }
}

/// A group of samples under a heading.
struct Samples<Content: View>: View {
    let heading: String
    @ViewBuilder var content: Content

    init(_ heading: String, @ViewBuilder content: () -> Content) {
        self.heading = heading
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Heading(heading)
            VStack(alignment: .leading, spacing: 26) {
                content
            }
            .padding(.top, 16)
        }
    }
}

struct CodeBlock: View {
    let code: String

    init(_ code: String) {
        self.code = code
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Text(code)
                .font(.system(size: 13, design: .monospaced))
                .lineSpacing(4)
                .foregroundStyle(Palette.ink)
                .fixedSize()
                .padding(16)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.well, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityLabel(code)
    }
}

// MARK: - Slider

private struct SliderStates: View {
    let demo: Demo

    var body: some View {
        @Bindable var demo = demo

        VStack(alignment: .leading, spacing: 36) {
            Samples("States") {
                Sample("Resting", "The fill is the value. Digits are monospaced, so a changing number does not shuffle its neighbours.") {
                    TuneSpecimen(isLive: false) {
                        TuneSlider("Corner radius", value: .constant(24.0), in: 0...48, step: 1, default: 24, unit: .points)
                    }
                }
                Sample("Held", "Under a finger the row answers at once. Drag anywhere along it: there is no thumb to find.") {
                    TuneSpecimen(held: [0], isLive: false) {
                        TuneSlider("Corner radius", value: .constant(24.0), in: 0...48, step: 1, default: 24, unit: .points)
                    }
                }
                Sample("Off the design", "Away from the designed value, a tick on the top edge marks where it was. A double tap returns to it.") {
                    TuneSpecimen(isLive: false) {
                        TuneSlider("Corner radius", value: .constant(38.0), in: 0...48, step: 1, default: 24, unit: .points)
                    }
                }
                Sample("At an end", "The row stops, with a firmer tap than a step.") {
                    TuneSpecimen(isLive: false) {
                        TuneSlider("Corner radius", value: .constant(48.0), in: 0...48, step: 1, default: 24, unit: .points)
                        TuneSlider("Corner radius", value: .constant(0.0), in: 0...48, step: 1, default: 24, unit: .points)
                    }
                }
                Sample("Disabled", "For when another setting makes it meaningless.") {
                    TuneSpecimen(isLive: false) {
                        TuneSlider("Corner radius", value: .constant(24.0), in: 0...48, step: 1, default: 24, unit: .points)
                            .disabled()
                    }
                }
            }

            Samples("Styles") {
                Sample("Fill", "The reference. A grip shows only while the row is held.") {
                    pair(.fill)
                }
                Sample("Fill and grip", "The grip stays, for a row that should read as draggable at rest.") {
                    pair(.grip)
                }
                Sample("Line", "A thin line under the label, leaving the row quiet.") {
                    pair(.line)
                }
                Sample("Glass lens", "The grip at rest. Held, it swells into a lens of glass that bends the fill as it passes, and slides under the number when it gets there. The second card is live: rest a finger on it, then drag.") {
                    TuneSpecimen(slider: .glass, held: [1, 2], isLive: false) {
                        TuneSlider("Resting", value: .constant(24.0), in: 0...48, step: 1, default: 24, unit: .points)
                        TuneSlider("Held", value: .constant(30.0), in: 0...48, step: 1, default: 24, unit: .points)
                        TuneSlider("Held, at the end", value: .constant(48.0), in: 0...48, step: 1, default: 24, unit: .points)
                    }
                    TuneSpecimen(slider: .glass) {
                        TuneSlider("Corner radius", value: $demo.radius, in: 0...48, step: 1,
                                   default: Demo.Design.radius, unit: .points)
                        TuneSlider("Opacity", value: $demo.opacity, in: 0.1...1, default: Demo.Design.opacity, unit: .percent)
                    }
                    .accessibilityIdentifier("specimen.glass")
                }
                Sample("Glass fill", "The fill at rest. Held, the fill itself turns to glass: nothing rises to meet the finger, the track becomes the glass. The second card is live.") {
                    TuneSpecimen(slider: .glassFill, held: [1, 2, 3], isLive: false) {
                        TuneSlider("Resting", value: .constant(24.0), in: 0...48, step: 1, default: 24, unit: .points)
                        TuneSlider("Held", value: .constant(30.0), in: 0...48, step: 1, default: 24, unit: .points)
                        TuneSlider("Held, at the end", value: .constant(48.0), in: 0...48, step: 1, default: 24, unit: .points)
                        TuneSlider("Held, at the start", value: .constant(0.0), in: 0...48, step: 1, default: 24, unit: .points)
                    }
                    TuneSpecimen(slider: .glassFill) {
                        TuneSlider("Corner radius", value: $demo.radius, in: 0...48, step: 1,
                                   default: Demo.Design.radius, unit: .points)
                        TuneSlider("Opacity", value: $demo.opacity, in: 0.1...1, default: Demo.Design.opacity, unit: .percent)
                    }
                    .accessibilityIdentifier("specimen.glassFill")
                }
            }

            Samples("Units") {
                Sample("A number reads the way it is written", "Decimal places follow from the step; the unit is set quieter, after the number.") {
                    TuneSpecimen(isLive: false) {
                        TuneSlider("Points", value: .constant(24.0), in: 0...48, step: 1, unit: .points)
                        TuneSlider("Seconds", value: .constant(0.35), in: 0.1...1.2, step: 0.05, unit: .seconds)
                        TuneSlider("Percent", value: .constant(0.6), in: 0...1, unit: .percent)
                        TuneSlider("Degrees", value: .constant(12.0), in: -30...30, step: 1, unit: .degrees)
                        TuneSlider("Multiplier", value: .constant(1.5), in: 0.5...3, step: 0.1, unit: .multiplier)
                        TuneSlider("Custom", value: .constant(60.0), in: 24...120, step: 1, unit: .custom("fps"))
                    }
                }
            }
        }
    }

    /// One style, resting and held.
    private func pair(_ style: FineTuneSliderStyle) -> some View {
        TuneSpecimen(slider: style, held: [1], isLive: false) {
            TuneSlider("Resting", value: .constant(24.0), in: 0...48, step: 1, default: 24, unit: .points)
            TuneSlider("Held", value: .constant(30.0), in: 0...48, step: 1, default: 24, unit: .points)
        }
    }
}

// MARK: - Stepper

private struct StepperStates: View {
    var body: some View {
        Samples("States") {
            Sample("In range", "Minus and plus are each a full target, with the number between them.") {
                TuneSpecimen(isLive: false) {
                    TuneStepper("Tiles", value: .constant(2), in: 1...4)
                }
            }
            Sample("At an end", "The button that cannot go further steps back.") {
                TuneSpecimen(isLive: false) {
                    TuneStepper("Tiles", value: .constant(1), in: 1...4)
                    TuneStepper("Tiles", value: .constant(4), in: 1...4)
                }
            }
            Sample("With a unit", "A stepper takes the same units as a slider, and steps in fractions.") {
                TuneSpecimen(isLive: false) {
                    TuneStepper("Columns", value: .constant(3), in: 1...6)
                    TuneStepper("Delay", value: .constant(0.5), in: 0...2, step: 0.25, unit: .seconds)
                    TuneStepper("Line width", value: .constant(2), in: 1...8, unit: .points)
                }
            }
            Sample("Disabled", "") {
                TuneSpecimen(isLive: false) {
                    TuneStepper("Tiles", value: .constant(2), in: 1...4).disabled()
                }
            }
        }
    }
}

// MARK: - Toggle

private struct ToggleStates: View {
    var body: some View {
        Samples("States") {
            Sample("Off and on", "The switch fills with the panel's one accent, the inverse of its ground.") {
                TuneSpecimen(isLive: false) {
                    TuneToggle("Outline", isOn: .constant(false))
                    TuneToggle("Outline", isOn: .constant(true))
                }
            }
            Sample("Held", "The row gives slightly under the finger, wherever it lands.") {
                TuneSpecimen(held: [0, 1], isLive: false) {
                    TuneToggle("Outline", isOn: .constant(false))
                    TuneToggle("Outline", isOn: .constant(true))
                }
            }
            Sample("Disabled", "") {
                TuneSpecimen(isLive: false) {
                    TuneToggle("Outline", isOn: .constant(false)).disabled()
                    TuneToggle("Outline", isOn: .constant(true)).disabled()
                }
            }
        }
    }
}

// MARK: - Choice

private struct ChoiceStates: View {
    private let faces = ["Standard", "Rounded", "Serif", "Mono"]

    var body: some View {
        VStack(alignment: .leading, spacing: 36) {
            Samples("Layouts") {
                Sample("Segments", "Two or three short options sit side by side, all in view.") {
                    TuneSpecimen(isLive: false) {
                        TuneChoice("Weight", selection: .constant(Demo.Weight.regular), style: .segmented)
                        TuneChoice("Page", selection: .constant("Grey"), options: ["White", "Grey"], style: .segmented) { $0 }
                    }
                }
                Sample("One at a time", "Up to six options: the current one, and a dot for each. Tap for the next, drag to step through.") {
                    TuneSpecimen(isLive: false) {
                        TuneChoice("Typeface", selection: .constant("Standard"), options: faces, style: .cycle) { $0 }
                        TuneChoice("Typeface", selection: .constant("Serif"), options: faces, style: .cycle) { $0 }
                    }
                }
                Sample("Menu", "A longer list opens from the row.") {
                    TuneSpecimen(isLive: false) {
                        TuneChoice("Letters", selection: .constant("Aa"), options: Demo.samples, style: .menu) { $0 }
                    }
                }
                Sample("Automatic", "Left to itself a choice picks its layout from how many options there are and how long their names run.") {
                    TuneSpecimen(isLive: false) {
                        TuneChoice("Fit", selection: .constant("Fill"), options: ["Fit", "Fill"]) { $0 }
                        TuneChoice("Alignment", selection: .constant("Centre"),
                                   options: ["Leading", "Centre", "Trailing", "Justified"]) { $0 }
                        TuneChoice("Month", selection: .constant("March"),
                                   options: ["January", "February", "March", "April", "May", "June", "July"]) { $0 }
                    }
                }
            }

            Samples("States") {
                Sample("Held", "") {
                    TuneSpecimen(held: [0], isLive: false) {
                        TuneChoice("Typeface", selection: .constant("Rounded"), options: faces, style: .cycle) { $0 }
                    }
                }
                Sample("Disabled", "") {
                    TuneSpecimen(isLive: false) {
                        TuneChoice("Weight", selection: .constant(Demo.Weight.regular), style: .segmented).disabled()
                        TuneChoice("Typeface", selection: .constant("Rounded"), options: faces, style: .cycle) { $0 }
                            .disabled()
                    }
                }
            }
        }
    }
}

// MARK: - Colour

private struct ColourStates: View {
    @Environment(\.colorScheme) private var scheme
    private let greys: [Color] = [.black, Color(white: 0.3), Color(white: 0.55), Color(white: 0.8), .white]

    var body: some View {
        let onDark = scheme == .dark
        Samples("States") {
            Sample("Chosen", "A ring in the panel's accent sits around the chosen dot. A tap on the row itself moves to the next.") {
                TuneSpecimen(isLive: false) {
                    TuneChoice("Tint", selection: .constant(Demo.Tint.ink), swatch: { $0.color(onDark: onDark) })
                    TuneChoice("Tint", selection: .constant(Demo.Tint.green), swatch: { $0.color(onDark: onDark) })
                }
            }
            Sample("Pale and dark dots", "Every dot carries a hairline, so white on the light panel and black on the dark one still read.") {
                TuneSpecimen(isLive: false) {
                    TuneColor("Ground", selection: .constant(Color(white: 0.8)), palette: greys)
                }
            }
            Sample("Disabled", "") {
                TuneSpecimen(isLive: false) {
                    TuneChoice("Tint", selection: .constant(Demo.Tint.blue), swatch: { $0.color(onDark: onDark) })
                        .disabled()
                }
            }
        }
    }
}

// MARK: - Action

private struct ActionStates: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 36) {
            Samples("Roles") {
                Sample("Normal", "For most things. A symbol is optional.") {
                    TuneSpecimen(isLive: false) {
                        TuneAction("Replay", systemImage: "play.fill") {}
                        TuneAction("Replay") {}
                    }
                }
                Sample("Prominent", "The one thing a page is for. At most one to a page.") {
                    TuneSpecimen(isLive: false) {
                        TuneAction("Present the sheet", systemImage: "rectangle.portrait.bottomhalf.inset.filled", role: .prominent) {}
                    }
                }
                Sample("Destructive", "The only colour a row carries, and only in its words.") {
                    TuneSpecimen(isLive: false) {
                        TuneAction("Reset to the design", systemImage: "arrow.counterclockwise", role: .destructive) {}
                    }
                }
            }

            Samples("States") {
                Sample("Held", "") {
                    TuneSpecimen(held: [0, 1, 2], isLive: false) {
                        TuneAction("Replay", systemImage: "play.fill") {}
                        TuneAction("Present the sheet", role: .prominent) {}
                        TuneAction("Reset to the design", role: .destructive) {}
                    }
                }
                Sample("Disabled", "") {
                    TuneSpecimen(isLive: false) {
                        TuneAction("Replay", systemImage: "play.fill") {}.disabled()
                        TuneAction("Present the sheet", role: .prominent) {}.disabled()
                    }
                }
            }
        }
    }
}

// MARK: - Readout and note

private struct ReadoutStates: View {
    var body: some View {
        Samples("States") {
            Sample("Beside a control", "An outline instead of a surface, and quieter type: it reads as something to watch, not to press.") {
                TuneSpecimen(isLive: false) {
                    TuneSlider("Corner radius", value: .constant(24.0), in: 0...48, step: 1, default: 24, unit: .points)
                    TuneReadout("Roundness", value: 0.5, decimals: 0, unit: .percent)
                }
            }
            Sample("Numbers and words", "A number takes a unit and decimal places; anything else is given as text.") {
                TuneSpecimen(isLive: false) {
                    TuneReadout("Duration", value: 0.35, unit: .seconds)
                    TuneReadout("Tile", value: 96.0, decimals: 0, unit: .points)
                    TuneReadout("State", value: "Settled")
                }
            }
        }
    }
}

private struct NoteStates: View {
    var body: some View {
        Samples("States") {
            Sample("A line", "Set small and quiet, flush with the rows it follows.") {
                TuneSpecimen(isLive: false) {
                    TuneToggle("Shadow", isOn: .constant(true))
                    TuneNote("The shadow is drawn under each tile.")
                }
            }
            Sample("A paragraph", "It wraps for as long as it needs. If it needs long, the label above it is probably wrong.") {
                TuneSpecimen(isLive: false) {
                    TuneSlider("Duration", value: .constant(0.45), in: 0.1...1.2, step: 0.05, unit: .seconds)
                    TuneNote("How long the tiles take to spring back after a replay. Longer than a second starts to feel like waiting; shorter than a fifth of a second and the bounce is lost.")
                }
            }
        }
    }
}
