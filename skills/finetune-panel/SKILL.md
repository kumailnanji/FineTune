---
name: finetune-panel
description: Build a FineTune tuning panel for a SwiftUI screen, with the toolbar button that opens it. Use when asked to add dials, a config, a tuning panel or debug options to a prototype screen, to "make this tweakable", or to expose design values (sizes, radii, spacing, timing, styles, variants) so they can be changed while looking at the screen, in a project that uses or should use the FineTune package. Also use for dials that belong to the whole app and not to one screen (the ambient panel). Also use for "add the toolbar", "remove the toolbar", "add the dial" or "the tune button" on a screen that has a panel: this skill says exactly what that button is.
---

# Building a FineTune panel

FineTune is a tuning panel that does not cover the screen. Opening it lifts the app into a live, still-interactive preview and puts the panel underneath. A panel is a list of preset controls bound to state the screen already reads. You choose presets; you never draw panel UI.

Read `README.md` in the FineTune repo for the full API. This file is the procedure and the judgement.

## 1. Make sure the package is there

Look for `import FineTune` or a `FineTune` package reference in the project. If it is missing, add it:

- Xcode project: add the package `https://github.com/kumailnanji/FineTune.git` (Up to Next Major Version from `0.2.0`) to the app target. With XcodeGen, add it under `packages:` and as a target dependency, then regenerate.
- While developing FineTune itself, point at the local checkout instead (`path: ../FineTune`). Xcode loads a local package in one open project at a time: while FineTune's own example project is open, another project that points at the same folder reports "Missing package product 'FineTune'". Close one of them, or give the other project its own copy of the package.

iOS 18 or later.

## 2. Find the state before writing any panel

A control needs a binding the screen reads. For each thing to tune:

- It is already `@State`, `@AppStorage`, or a property of an `@Observable` settings object: bind to it.
- It is a literal in the view (`.padding(16)`, `cornerRadius: 20`): lift it into state first, keeping the literal as the default. For more than three or four values, make one `@Observable` settings class for the screen with a `reset()` and the designed values as constants.
- Named options (a layout, a style): make it a `String`-backed `CaseIterable` enum with a `title`.
- Several dials that make up a named look, to step between, save and send: those are variants. Build the panel first, then read the `finetune-variants` skill.

Do not tune something the screen does not visibly respond to.

## 3. Choose one preset per value

| The value is | Use | Notes |
| --- | --- | --- |
| A number you sweep while watching (size, radius, opacity, duration, scale) | `TuneSlider` | Give `in:` the useful range, not the possible one. Give `default:` the designed value: it is marked on the track and a double-tap returns to it. Give `step:` when only some values make sense. |
| A small count, or a number where each step is a decision (columns, lines, items) | `TuneStepper` | Whole numbers by default. |
| On or off | `TuneToggle` | Name the thing, not the action: "Shadow", not "Enable shadow". |
| One of a few named options | `TuneChoice` | Leave the style on `.automatic`. Prefer one choice to several toggles that exclude each other. |
| One of a few colours | `TuneChoice` with `swatch:` or `TuneColor` | `TuneChoice` when the options are an enum; `TuneColor` for a plain palette. |
| Something to do (replay, reset, present a sheet) | `TuneAction` | One `.prominent` action a page at most. |
| A value to watch, not change (a measured size, a count) | `TuneReadout` | |
| A sentence of explanation | `TuneNote` | Rarely. If a row needs explaining, rename it first. |

Every preset takes `.disabled(condition)` for a row that does not apply right now. Disable rather than hide, so rows do not jump around.

`if`, `if/else` and `for` work inside the panel builder.

If no preset fits, do not improvise one in the screen. Use the `finetune-extend` skill to add a preset to the kit, or ask.

## 4. Shape the panel

- Up to about five rows: no pages, no sections. Just the controls.
- More: split into `TunePage` tabs by what the eye is on, not by control type ("Text", "Groups", "Motion", not "Sliders", "Toggles"). Five rows is one screenful at the default height; a page may scroll a little, but a page of more than about eight rows wants splitting.
- At most five pages. Give every page a one-word title and a `systemImage`: when the titles do not all fit, the strip keeps every tab in reach by collapsing the others to their symbols. In a panel with variants the Variants tab is one of the five.
- `TuneSection` only inside a page that has two clear subjects. Sections collapse when their title is tapped.
- Put the controls that change the most on the first page, in the order someone would reach for them.
- End the first page with a "Reset to the design" `TuneAction` when there is a reset. A panel with variants needs none: each of its tabs gets its own reset.
- While a panel's own look is still being chosen, add `TunePage.panelAppearance()` as the last page.

## 5. Write the labels

- Sentence case, one to three words: "Corner radius", "Row height", "Title".
- No units in the label: pass `unit: .points`, `.seconds`, `.percent`, `.degrees`, `.multiplier` or `.custom("fps")`.
- Option names short enough to read at a glance: "Inset", "Full width", "None".
- No emojis, no ALL CAPS, no trailing colons.

## 6. Add the toolbar item

Every screen that gets a panel gets the toolbar item too. Add it by default, without being asked: it is how someone sees that a screen can be tuned, and it is the same mark in the same place on every screen.

"The toolbar item", "the toolbar", "the tune button" and "the dial" all mean this, exactly:

```swift
@State private var showsPanel = false

// on the screen's root view
.toolbar {
    ToolbarItem(placement: .topBarTrailing) {
        FineTuneButton(isPresented: $showsPanel)
    }
}
.fineTune("Card", isPresented: $showsPanel) { ... }
```

Three pieces, always together: the `@State`, the `ToolbarItem` holding `FineTuneButton`, and `isPresented:` on `.fineTune` bound to that same state.

- `FineTuneButton` comes with the package and draws the kit's dial. Never use `slider.horizontal.3` or any other SF Symbol for this button, never draw or import an icon for it, and never build the button by hand.
- Give it no frame, padding, background, tint or button style. The toolbar sizes it as it sizes its own items, with a full 44 pt target.
- The placement is `.topBarTrailing`. If the screen has trailing items of its own, declare this one after them.
- It toggles: the button that opened the panel also closes it.
- A screen that already has a button for its config (often `slider.horizontal.3` presenting a sheet) keeps its state and loses that button. `FineTuneButton` takes its place.
- The item needs a navigation bar, so the screen must be inside a `NavigationStack`. If it is not, do not add one for the button: leave the item out, say that you did, and the three-finger tap opens the panel.

### "Add the toolbar"

Add the three pieces above to a screen that has a panel without them. If `.fineTune` is there with no `isPresented:`, add the `@State` and pass it:

```swift
// before
.fineTune("Card") { ... }

// after
@State private var showsPanel = false

.toolbar {
    ToolbarItem(placement: .topBarTrailing) {
        FineTuneButton(isPresented: $showsPanel)
    }
}
.fineTune("Card", isPresented: $showsPanel) { ... }
```

### "Remove the toolbar"

Delete that one `ToolbarItem`, and the `.toolbar { }` around it if nothing else is left inside. The panel stays. If nothing else reads or sets the state, drop `isPresented:` and delete the `@State` as well:

```swift
.fineTune("Card") { ... }
```

Never remove the panel, its controls or the screen's other toolbar items when asked to remove the toolbar.

### The other ways in

These work with or without the toolbar item and need no code:

- A three-finger tap anywhere opens and closes every panel.
- A drag down on the panel's header, or a tap on the empty space around the lifted app, closes it.
- The button at the end of the panel's header is FineTune's own and does not close anything: it gives the app the whole screen, with the panel over its foot, or lifts it again.

`FineTuner.toggle()` opens the front screen's panel from anywhere else (a debug menu, a shake), or the ambient panel where that screen has none.

Attach `.fineTune` to the screen's root view, once per screen. The last panel declared among the screens on show is the one that opens.

## 7. The shape of a finished panel

```swift
import FineTune
import SwiftUI

struct CardScreen: View {
    @State private var settings = CardSettings()   // @Observable
    @State private var showsPanel = false

    var body: some View {
        @Bindable var settings = settings

        CardList(settings: settings)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    FineTuneButton(isPresented: $showsPanel)
                }
            }
            .fineTune("Card", isPresented: $showsPanel) {
                TunePage("Card", systemImage: "rectangle") {
                    TuneSlider("Corner radius", value: $settings.radius, in: 0...40, step: 2,
                               default: CardSettings.Design.radius, unit: .points)
                    TuneSlider("Padding", value: $settings.padding, in: 8...32, step: 2,
                               default: CardSettings.Design.padding, unit: .points)
                    TuneChoice("Dividers", selection: $settings.dividers) { $0.title }
                    TuneToggle("Shadow", isOn: $settings.shadow)
                    TuneAction("Reset to the design", systemImage: "arrow.counterclockwise") {
                        settings.reset()
                    }
                }
                TunePage("Motion", systemImage: "timer") {
                    TuneSlider("Duration", value: $settings.duration, in: 0.1...1.2, step: 0.05,
                               default: CardSettings.Design.duration, unit: .seconds)
                    TuneSlider("Bounce", value: $settings.bounce, in: 0...0.5, step: 0.05,
                               default: CardSettings.Design.bounce)
                    TuneAction("Replay", systemImage: "play.fill", role: .prominent) { replay() }
                }
            }
    }
}
```

The example's All together page in the FineTune repo is the full reference: every preset, across three tabs. It is `Example/FineTuneExample/Showcase/TogetherScreen.swift`, with its rows in `Component.swift`.

## 8. Verify by looking

Compiling proves nothing here. Build, then open the panel without a tap and look at every page:

```bash
xcrun simctl launch <udid> <bundle id> -FineTune.open YES -FineTune.tab 0
xcrun simctl io <udid> screenshot tab0.png
```

`-FineTune.open YES` opens the first panel that comes on screen; `-FineTune.tab <n>` picks the page, counted from zero (in a panel with variants, zero is the Variants tab). If the screen is not the first one, navigate there first; the panel opens when the screen appears.

Look at the screen once with the panel closed: the navigation bar shows the dial, at the same size as the bar's other items, and not a slider symbol.

Check on each page:

- No label or option is truncated. If one is, shorten the words; do not shrink the type.
- Every row moves something visible in the preview above. Change each one once.
- Nothing important in the app is hidden while the panel is open. The preview is the whole screen, scaled.
- The designed values are the defaults: a fresh launch looks like the design.

## 9. Dials that belong to the whole app

A screen's panel is the default. Reach for the ambient panel only when the value has no one screen: a theme the whole app reads, a component that appears on many screens, a switch for how the app behaves. The README's "A panel for the whole app" has the API; these are the rules.

- **Set it once, where the app starts**, not in a screen: `FineTuner.setAmbientPanel("Title") { ... }`, then `FineTuner.attach(to: scene)` for each window scene. Without `attach` the panel has no scene to open in and the gesture no window to listen on.
- **Bind to state the app owns.** No view declares this panel, so a view's `@State` is out of reach. Use an `@Observable` model through `Bindable(model)`, or `Binding(get:set:)` over a store.
- **Give every page an `id`** when the pages depend on what is on screen, and call `FineTuner.refresh()` when that changes. The open tab then stays with its page while the others come and go.
- **Leave screens their own panels.** A screen with `.fineTune` still opens its own panel, with the ambient pages after its pages. Do not move a screen's dials into the ambient panel to save a modifier.
- **No toolbar item.** `FineTuneButton` belongs to a screen's panel. The ambient panel opens with the three-finger tap, or `FineTuner.toggle()` from a debug menu.
- **Shape and word it like any panel**: steps 3 to 5 apply unchanged.
- **Verify by touch.** `-FineTune.open YES` opens only a panel a screen declares. Open the ambient panel with a three-finger tap in a UI test, or call `FineTuner.present()` once at launch while checking, and look at every page.

## Do not

- Do not put the config in a `.sheet`, a popover or an overlay as well. The panel replaces them.
- Do not pass views into a panel or restyle its rows from the screen. Looks are FineTune's own settings.
- Do not add text entry to a panel. Put sample text behind a `TuneChoice` of examples.
- Do not gate a panel on a second flag when `isPresented` will do.
- Do not open a panel from a button of your own with an SF Symbol on it. The button is `FineTuneButton`.
- Do not ship it in an App Store build without thought: wrap the `.fineTune` modifier in `#if DEBUG` there (see Limits in the README).
