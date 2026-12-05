---
name: finetune-migrate
description: Convert an existing SwiftUI config or settings sheet (a Form or List of Pickers, Toggles, Steppers and Sliders shown in a .sheet over a prototype screen) into a FineTune panel that lifts the app instead of covering it. Use when asked to "move this config to FineTune", "use FineTune here", or when a prototype's settings sheet hides the thing it changes.
---

# Moving a config sheet to FineTune

The usual starting point: a screen with a toolbar button that presents a `Form` in a `.sheet` with detents, full of `Picker`, `Toggle` and `Stepper` rows bound to a settings object. Every change is made blind, because the sheet covers what it changes. The move keeps the settings object and replaces only the sheet.

Use the `finetune-panel` skill for how to shape and word the panel. This file is the translation.

## What stays, what goes

Stays, untouched:

- The settings type (`@Observable` class, `@AppStorage` properties, enums) and every place the screen reads it.
- The `showsConfig` state. The panel is presented from the same state the sheet was.

Goes:

- The `.sheet(isPresented: $showsConfig) { ConfigView(...) }` and its `presentationDetents`, drag indicator and background modifiers.
- The config view itself: its `NavigationStack`, `Form`, title, and "Done" button. FineTune closes with a drag down, a tap beside the lifted app or a three-finger tap, and the toolbar button toggles it.
- The old toolbar button, whatever its symbol (usually `slider.horizontal.3`). `FineTuneButton` takes its place in the same `ToolbarItem`: it draws the kit's dial and toggles instead of only opening. See `finetune-panel` step 6 for the exact block and for what "add the toolbar" and "remove the toolbar" mean.
- Helper views that only existed to style rows in the form.

## Translation table

| In the sheet | In the panel |
| --- | --- |
| `Section { ... } header: { Text("Text") }` | A `TunePage("Text", systemImage: ...)` when the form had three or more sections; otherwise a `TuneSection("Text")` |
| Section footer text | `TuneSection(_, footer: "...")`, or drop it if the labels now say enough |
| `Picker("Weight", selection: $x) { ForEach(Weight.allCases) ... }` | `TuneChoice("Weight", selection: $x) { $0.title }` |
| `Picker` over a list that is not an enum | `TuneChoice("Example", selection: $x, options: ids) { title(for: $0) }` |
| `Picker` with `.segmented` or `.menu` style | `TuneChoice`, style left on `.automatic` |
| `Toggle("Shadow", isOn: $x)` | `TuneToggle("Shadow", isOn: $x)` |
| `Stepper("Columns", value: $x, in: 1...4)` | `TuneStepper("Columns", value: $x, in: 1...4)` |
| `Stepper` over a size, radius or spacing | `TuneSlider(..., step:, default:, unit: .points)`: these are swept, not counted |
| `Slider(value: $x, in: 0...1)` with a `Text` beside it | `TuneSlider("Opacity", value: $x, in: 0...1, default: ..., unit: .percent)` |
| `ColorPicker` | `TuneColor("Tint", selection: $x, palette: [...])` with the few colours worth trying |
| `Button("Reset to the design") { settings.reset() }` | `TuneAction("Reset to the design", systemImage: "arrow.counterclockwise") { settings.reset() }` |
| A `Picker` or a row of buttons that applies a saved look or preset (several values at once) | A `TuneVariant` per look, and no reset action: see the `finetune-variants` skill |
| `Button` that presents something | `TuneAction`. The thing it presents shows in the preview. |
| `LabeledContent("Fields", value: "8")` | `TuneReadout("Fields", value: "8")` |
| `Text` explaining a row | `TuneNote`, or a better label |
| A row shown only `if` something | Keep the `if`, or prefer `.disabled(!condition)` so rows stay put |
| `TextField` | No preset. Offer a `TuneChoice` of sample values, or leave that one field in the screen. |

## Procedure

1. Read the config view and list every control with its binding, range and options. Note the section it sits in.
2. Decide the pages. Sections with one or two rows merge into a neighbour; a section of more than about eight rows splits. Five pages at most.
3. Add `import FineTune` and write the `.fineTune("Title", isPresented: $showsConfig) { ... }` modifier on the screen's root view, translating row by row. Bindings that came from a wrapper (`settings.$weight`) are passed exactly as before.
4. Replace the toolbar button with `FineTuneButton(isPresented: $showsConfig)`. Do not keep the old symbol or build a button by hand. If the screen had no toolbar button, add the item (`finetune-panel` step 6).
5. Delete the sheet, the config view and its helpers. Search for anything else that presented the config view.
6. Anything the sheet did on dismiss (`onDismiss:`) moves to `.onChange(of: showsConfig)`.
7. Build, then check every page as in `finetune-panel` step 8.

## Before and after

Before:

```swift
.toolbar {
    ToolbarItem(placement: .topBarTrailing) {
        Button("Settings", systemImage: "slider.horizontal.3") { showsConfig = true }
    }
}
.sheet(isPresented: $showsConfig) {
    CardConfig(settings: settings)
        .presentationDetents([.height(360), .large])
}

struct CardConfig: View {
    @Bindable var settings: CardSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Card") {
                    Picker("Photo", selection: $settings.photo) { ... }
                    Toggle("Caption", isOn: $settings.showsCaption)
                    Toggle("Shadow", isOn: $settings.shadow)
                }
                Section("Layout") {
                    Stepper("Padding \(Int(settings.padding))", value: $settings.padding, in: 8...32, step: 2)
                    Picker("Dividers", selection: $settings.dividers) { ... }
                }
                Section {
                    Button("Reset to the design") { settings.reset() }
                }
            }
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
```

After:

```swift
.toolbar {
    ToolbarItem(placement: .topBarTrailing) {
        FineTuneButton(isPresented: $showsConfig)
    }
}
.fineTune("Card", isPresented: $showsConfig) {
    TunePage("Card", systemImage: "rectangle") {
        TuneChoice("Photo", selection: $settings.photo, options: Photo.all.map(\.id)) {
            Photo.named($0).title
        }
        TuneToggle("Caption", isOn: $settings.showsCaption)
        TuneToggle("Shadow", isOn: $settings.shadow)
        TuneAction("Reset to the design", systemImage: "arrow.counterclockwise") { settings.reset() }
    }
    TunePage("Layout", systemImage: "rectangle.grid.1x2") {
        TuneSlider("Padding", value: $settings.padding, in: 8...32, step: 2,
                   default: CardSettings.Design.padding, unit: .points)
        TuneChoice("Dividers", selection: $settings.dividers) { $0.title }
    }
}
```

A finished panel, with every preset across three tabs, is the example's All together page in the FineTune repo: `Example/FineTuneExample/Showcase/TogetherScreen.swift`, with its rows in `Component.swift`.

## Check before calling it done

- The config view and the sheet are gone, and nothing else references them.
- The navigation bar shows the kit's dial (`FineTuneButton`), not the old symbol, and pressing it opens and closes the panel.
- Every control from the old sheet is in the panel or was dropped on purpose; say which were dropped and why.
- The values the screen starts with have not changed.
- Each page was looked at in the simulator with `-FineTune.open YES -FineTune.tab <n>`, and each row was seen to change the preview.
