//
//  Component.swift
//  FineTuneExample
//
//  The presets, as the home screen lists them: a name, a line about
//  what each is for, and the live controls its page puts on the tiles.
//

import FineTune
import SwiftUI

enum Component: String, CaseIterable, Identifiable, Hashable {
    case slider, stepper, toggle, choice, colour, action, readout, note

    var id: String { rawValue }

    var title: String {
        switch self {
        case .slider: "Slider"
        case .stepper: "Stepper"
        case .toggle: "Toggle"
        case .choice: "Choice"
        case .colour: "Colour"
        case .action: "Action"
        case .readout: "Readout"
        case .note: "Note"
        }
    }

    /// The type an agent writes.
    var preset: String {
        switch self {
        case .slider: "TuneSlider"
        case .stepper: "TuneStepper"
        case .toggle: "TuneToggle"
        case .choice: "TuneChoice"
        case .colour: "TuneColor"
        case .action: "TuneAction"
        case .readout: "TuneReadout"
        case .note: "TuneNote"
        }
    }

    /// One line, for the list.
    var line: String {
        switch self {
        case .slider: "A number you sweep"
        case .stepper: "A small count"
        case .toggle: "On or off"
        case .choice: "One of a few named options"
        case .colour: "One of a few colours"
        case .action: "Something to do"
        case .readout: "A value to watch"
        case .note: "A sentence among the controls"
        }
    }

    /// A few sentences, for the top of its page.
    var summary: String {
        switch self {
        case .slider:
            "A number you sweep: a size, a radius, an opacity, a duration. The whole row is the track, so it can be worked without looking at it."
        case .stepper:
            "A small count, or a number where each step is a decision. Hold a button to repeat."
        case .toggle:
            "On or off. The whole row is the switch."
        case .choice:
            "One of a few named options. Tap the row for the next one, or drag along it to step through them."
        case .colour:
            "One of a few colours, as dots. The only colour a panel ever shows."
        case .action:
            "Something to do rather than a value to set: replay, reset, present."
        case .readout:
            "A value to watch while tuning. It is not tappable, and does not look it."
        case .note:
            "A sentence among the controls, for what a label cannot say."
        }
    }

    var symbol: String {
        switch self {
        case .slider: "slider.horizontal.below.rectangle"
        case .stepper: "plusminus"
        case .toggle: "switch.2"
        case .choice: "square.split.1x2"
        case .colour: "circle.lefthalf.filled"
        case .action: "play"
        case .readout: "number"
        case .note: "text.alignleft"
        }
    }

    /// The live controls: what this component does to the tiles. The
    /// same list is drawn on its page and declared as its panel.
    @MainActor @TuneBuilder
    func controls(_ demo: Demo) -> [TuneNode] {
        @Bindable var demo = demo
        switch self {
        case .slider:
            TuneSlider("Corner radius", value: $demo.radius, in: 0...48, step: 1,
                       default: Demo.Design.radius, unit: .points)
            TuneSlider("Opacity", value: $demo.opacity, in: 0.1...1, default: Demo.Design.opacity, unit: .percent)
            TuneSlider("Rotation", value: $demo.rotation, in: -30...30, step: 1,
                       default: Demo.Design.rotation, unit: .degrees)
        case .stepper:
            TuneStepper("Tiles", value: $demo.tiles, in: 1...4)
        case .toggle:
            TuneToggle("Outline", isOn: $demo.outline)
            TuneToggle("Shadow", isOn: $demo.shadow)
        case .choice:
            TuneChoice("Weight", selection: $demo.weight)
            TuneChoice("Typeface", selection: $demo.face, style: .cycle)
            TuneChoice("Letters", selection: $demo.sample, options: Demo.samples, style: .menu) { $0 }
        case .colour:
            TuneChoice("Tint", selection: $demo.tint, swatch: { $0.color(onDark: demo.onDark) })
        case .action:
            TuneAction("Replay", systemImage: "play.fill") { demo.replays += 1 }
            TuneAction("Shuffle", systemImage: "shuffle", role: .prominent) { demo.shuffle() }
            TuneAction("Reset the tiles", systemImage: "arrow.counterclockwise", role: .destructive) { demo.reset() }
        case .readout:
            TuneSlider("Corner radius", value: $demo.radius, in: 0...48, step: 1,
                       default: Demo.Design.radius, unit: .points)
            TuneReadout("Roundness", value: demo.roundness, decimals: 0, unit: .percent)
            TuneReadout("Tile", value: demo.side, decimals: 0, unit: .points)
        case .note:
            TuneToggle("Shadow", isOn: $demo.shadow)
            TuneNote("The shadow is drawn under each tile, so it turns with the tile.")
        }
    }

    /// How it is written.
    var code: String {
        switch self {
        case .slider:
            """
            TuneSlider("Corner radius",
                       value: $radius, in: 0...48,
                       step: 1, default: 24,
                       unit: .points)
            """
        case .stepper:
            """
            TuneStepper("Tiles", value: $tiles,
                        in: 1...4)
            """
        case .toggle:
            """
            TuneToggle("Outline", isOn: $outline)
            """
        case .choice:
            """
            TuneChoice("Weight", selection: $weight)

            TuneChoice("Typeface", selection: $face,
                       style: .cycle)

            TuneChoice("Letters", selection: $pair,
                       options: pairs) { $0 }
            """
        case .colour:
            """
            TuneChoice("Tint", selection: $tint,
                       swatch: { $0.color })

            TuneColor("Tint", selection: $color,
                      palette: [.black, .blue])
            """
        case .action:
            """
            TuneAction("Replay",
                       systemImage: "play.fill") {
                replays += 1
            }

            TuneAction("Shuffle", role: .prominent) {
                shuffle()
            }

            TuneAction("Reset", role: .destructive) {
                reset()
            }
            """
        case .readout:
            """
            TuneReadout("Roundness",
                        value: roundness,
                        unit: .percent)

            TuneReadout("State", value: "Settled")
            """
        case .note:
            """
            TuneNote("Drawn under each tile.")
            """
        }
    }
}

/// Every live control on one page list, grouped the way a real panel
/// would group them.
@MainActor @TuneBuilder
func everyControl(_ demo: Demo) -> [TuneNode] {
    @Bindable var demo = demo
    TunePage("Shape", systemImage: "square.on.circle") {
        Component.slider.controls(demo)
        Component.stepper.controls(demo)
        Component.toggle.controls(demo)
    }
    TunePage("Letters", systemImage: "textformat") {
        Component.choice.controls(demo)
        Component.colour.controls(demo)
    }
    TunePage("Motion", systemImage: "play") {
        TuneSlider("Duration", value: $demo.duration, in: 0.1...1.2, step: 0.05,
                   default: Demo.Design.duration, unit: .seconds)
        Component.action.controls(demo)
        TuneReadout("Replays", value: "\(demo.replays)")
        TuneNote("Replay squeezes the tiles and lets them spring back over the duration.")
    }
}
