---
name: finetune-extend
description: Add or change a preset control, a look, or another design option inside the FineTune package itself. Use when working in the FineTune repo and asked for a new kind of row (a range slider, a curve editor, a text field), a new panel look or density, or a change to how the panel lifts, drags or opens.
---

# Extending FineTune

Screens only ever choose from presets, so a new need is met by adding to the kit, here, once. Read `CLAUDE.md` at the repo root first if the checkout has one: it has the map, the commands and the rules. `README.md` has the layout and how the lift works.

## The bar for a new preset

Add one only if all of these hold:

- An existing preset cannot do it. A two-value choice is a `TuneChoice`, not a new row.
- It can be worked without looking at it. The eyes belong on the app above: the whole row is the target, a drag anywhere along it works, a tap does the obvious thing.
- It fits one row at the density's row height. If it needs more room, it is probably a page of rows.
- More than one screen will want it.

## Adding a preset: the five places

1. **Describe it** in `Sources/FineTune/Spec/TuneControls.swift`.
   - Add a case to `ControlSpec.Kind`, with a small spec struct if it carries more than one binding.
   - If it holds a value, add the case to `ControlSpec.currentValue`: the number its row will be handed to draw.
   - If that value is part of a design, give it to variants too, in `Sources/FineTune/Panel/Variants.swift`: a case in `variantValue` (how a variant keeps it), in `write` (how a variant sets it) and in `fitted` (what a pasted or saved value is held to). A preset without them is left out of every variant.
   - Add the public preset struct conforming to `TuneControl`. Its initialiser reads the binding once (`_ = value.wrappedValue`) so the owning view observes it, and stores a `ControlSpec`.
   - Bindings are erased to `Double`, `Int` or `Bool` in the spec; generics stop at the initialiser.
   - Doc-comment the type with when to use it. The skills quote these.
2. **Draw it** in `Sources/FineTune/Panel/Rows.swift`.
   - A private `...Row` view, and a case in `ControlRow`'s switch.
   - Sit it on `RowSurface` (or `RowButtonStyle` if the row is one button). Label with `RowLabel`, numbers with `NumberText`.
   - Draw the value `ControlRow` hands the row (`current`, from `PanelModel.values`). Never read `binding.wrappedValue` in `body`: during a view update a binding answers with the value it held when the panel was declared. Write through the binding, then call `model.touch()` so every row is read again, and the matching `Haptics` call.
   - For a drag along the row use `ScrubGesture`, which leaves vertical scrolling alone. Keep a local live value while the finger is down. `RestGesture` reports a finger that has come to rest before any drag, without taking the touch from anything.
   - A row that looks different under a finger reads `@Environment(\.tuneDrawnHeld)` as well as its own pressed state, so the example can draw that state as a still.
   - Colours, sizes and radii come from `@Environment(\.tuneStyle)`. No literals for colour.
   - Accessibility: one element per row, the label as its label, the current value as its value, adjustable where it makes sense. UI tests find rows as `FineTune.row.<label>` and read `value`.
3. **Test it** in `Tests/FineTuneTests/FineTuneTests.swift` (what it describes, how it formats) and `Example/FineTuneExampleUITests` (a real touch changes what it is bound to).
4. **Show it** in the example, in `Example/FineTuneExample/Showcase/`:
   - A case in `Component` (`Component.swift`): its name, its line for the home screen, its summary, the live controls that tune the tiles, and how it is written.
   - Its states in `ComponentScreen.swift`: one `Sample` per state, each a `TuneSpecimen(isLive: false)` on constant bindings, with `held:` for the rows drawn under a finger.
   - A drawing of the row in `Glyph` (`HomeScreen.swift`), for its entry on the home screen.
   - Its controls on a page of `everyControl` (`Component.swift`), so the All together page has it too.
5. **Document it**: the presets table in `README.md`, the chooser table in `skills/finetune-panel/SKILL.md`, and the translation table in `skills/finetune-migrate/SKILL.md` if a system control maps to it.

## Adding a design option

Looks, densities, tab styles, slider styles, corners, the frame around the app, the gesture and the opening height are all enums in `Sources/FineTune/Settings/FineTuneSettings.swift`.

- A new value of an existing option: add the case and its `title`, then resolve it in `Sources/FineTune/Settings/TuneStyle.swift` (or in `TuneStage.applyAppearance()` for things outside the panel).
- A new option: an enum conforming to `FineTuneOption`, a `@Published` property with a `Key`, a line in `reset()`, a row in `TunePage.panelAppearance()`, and its use in `TuneStyle`. It then works as a launch argument (`-FineTune.<key> <value>`) for free.
- Views never branch on `settings` directly; they read the resolved token from `TuneStyle`.

## Changing the lift

`Sources/FineTune/Presentation/` is the part that moves windows.

- `TuneGeometry` is pure and unit-tested: everything on screen is placed from one number, the y of the panel's top edge. Change layout there, with tests.
- `TuneStage` applies it: it transforms the app's own windows, so sheets and covers shrink with the app and stay interactive, and it puts every window back exactly in `tearDown()`. Anything it changes on a window it must record in `Tracked` and restore, bounds included.
- The stage's windows never become key (`canBecomeKey` is `false`). A change of key window makes UIKit re-fit the lifted window to the screen with the scale still on it; see "The app keeps the key window" in `CLAUDE.md` before adding anything to the panel that wants keyboard focus.
- One spring drives everything (`animate(to:velocity:bounce:)`); a drag picks the animation up mid-flight. Do not add a second animation for a part of the scene.
- `TuneCenter` decides which panel is showing, a screen's or the ambient one, and owns the opening gesture. The gesture is `OpenTapRecognizer`: with three fingers it takes the touch from the app's own recognizers, so opening the panel never presses what is under a finger. A new way to open goes through it.

## Design rules

- Grayscale first. The only colour in a panel is a swatch the user is choosing.
- Sentence case. No emojis, no small-caps eyebrow labels, no coloured accent stripes.
- Minimum target 44 pt in every density; the compact row is 44.
- Motion is `.snappy` and short (0.16 to 0.3 s); a row gives slightly under the finger.
- A value that changes must not shuffle its neighbours: numbers are monospaced, units are set quieter after them.

## Verify

```bash
# Unit tests
xcodebuild -scheme FineTune -destination 'platform=iOS Simulator,name=<device>' test

# Real touches against the example
cd Example && xcodegen generate
xcodebuild -project FineTuneExample.xcodeproj -scheme FineTuneExample \
  -destination 'platform=iOS Simulator,name=<device>' test
```

Then look at it. The preset's page shows every state at once: launch the example with `-example.screen <preset> -example.anchor <sample title>` and screenshot, in both colour schemes (`-FineTune.look dark`, `-FineTune.look light`) and the compact density (`-FineTune.density compact`). A row that is right in dark at regular height is often wrong in light at compact. Then open it in a real panel (`-FineTune.open YES`) and check it there.
