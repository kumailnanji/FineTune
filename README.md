<img src="Design/icon.png" width="96" alt="The FineTune icon: a knob with a pointer and eleven ticks">

# FineTune

A tuning panel for SwiftUI prototypes that does not cover what you are tuning.

Opening it lifts the app into a live preview at the top of the screen and puts the dials underneath. The preview is the real app, still running and still taking touches, so every change is seen as it is made.

> **Inspired by [DialKit](https://github.com/joshpuckett/dialkit) by Josh Puckett.** DialKit is where this idea comes from: dialling in an interface's values live, on the real thing, instead of guessing in code. FineTune brings that to SwiftUI and adds one idea of its own, lifting the app instead of covering it. Huge thanks to Josh for the work and for sharing it. Building for the web? Use DialKit.
>
> FineTune is a separate project, written from scratch in Swift. It is not affiliated with DialKit or endorsed by it.

![The app on its own, lifted above the dark panel, lifted above the light panel, and left full size under the panel](Design/Screens/lift.png)

```swift
import FineTune

struct CardScreen: View {
    @State private var radius = 20.0
    @State private var showsShadow = true

    var body: some View {
        Card(radius: radius, shadow: showsShadow)
            .fineTune("Card") {
                TuneSlider("Corner radius", value: $radius, in: 0...40, step: 1, default: 20, unit: .points)
                TuneToggle("Shadow", isOn: $showsShadow)
            }
    }
}
```

Tap the screen with three fingers and the panel opens. Tap again, tap the empty space around the app, or drag the panel down, and the app is back at full size.

## Install

Swift Package Manager, iOS 18 or later.

- In Xcode: File, Add Package Dependencies, `https://github.com/kumailnanji/FineTune.git`, Up to Next Major Version from `0.2.0`.
- In a `Package.swift`: `.package(url: "https://github.com/kumailnanji/FineTune.git", from: "0.2.0")`.
- With XcodeGen: add it under `packages:` and as a dependency of the app target.

## A panel is a list of presets

A panel is described, not drawn. You list preset controls bound to state the screen reads; FineTune lays them out, sizes them for a thumb, and styles them. That is what lets an agent build a good panel from a list of values, and what keeps every panel in every prototype feeling the same.

| Preset | For | In the hand |
| --- | --- | --- |
| `TuneSlider` | A number you sweep: size, radius, opacity, duration | The whole row is the track. Rest a finger on it and it answers; drag anywhere along it. The designed value is marked; a double-tap returns to it. |
| `TuneStepper` | A small count, or a number where each step is a decision | Large minus and plus. Hold to repeat. |
| `TuneToggle` | On or off | Tap the row. |
| `TuneChoice` | One of a few named options | Tap for the next option, or drag along the row to step through them. Two or three short options show side by side; long lists open a menu. |
| `TuneColor` | One of a few colours | Dots. `TuneChoice` with `swatch:` does the same for an enum. |
| `TuneAction` | Replay, reset, present something | Tap the row. Roles: normal, prominent, destructive. |
| `TuneReadout` | A value to watch | Not tappable, and does not look it. |
| `TuneNote` | A sentence among the controls | |

Every preset takes `.disabled(_:)`. `if`, `if/else` and `for` work inside a panel.

Rows are 52 pt tall by default and each one is a single target: nothing needs aiming, because your eyes are on the app above.

### Numbers

```swift
TuneSlider("Row height", value: $rowHeight, in: 44...64, step: 2, default: 52, unit: .points)
TuneSlider("Duration", value: $duration, in: 0.1...1.2, step: 0.05, default: 0.35, unit: .seconds)
TuneSlider("Opacity", value: $opacity, in: 0...1, default: 0.6, unit: .percent)
TuneStepper("Columns", value: $columns, in: 1...4)
```

Units: `.points`, `.seconds`, `.percent` (a 0 to 1 value shown as 0 to 100), `.degrees`, `.multiplier`, `.custom("fps")`. Decimal places follow from the step.

### Choices

```swift
TuneChoice("Dividers", selection: $dividers) { $0.title }          // an enum, your names
TuneChoice("Layout", selection: $layout)                           // an enum, names from the cases
TuneChoice("Photo", selection: $photoID, options: ids) { title(for: $0) }
TuneChoice("Tint", selection: $tint, swatch: { $0.color }) { $0.title }
```

## Tabs and sections

Long panels are split into pages, shown as tabs across the top, and optionally into collapsible sections within a page.

```swift
.fineTune("Tiles", isPresented: $showsPanel) {
    TunePage("Shape", systemImage: "square.on.circle") {
        TuneSlider("Corner radius", value: $radius, in: 0...48, step: 1, default: 24, unit: .points)
        TuneToggle("Outline", isOn: $outline)
    }
    TunePage("Letters", systemImage: "textformat") {
        TuneSection("Title") {
            TuneChoice("Weight", selection: $titleWeight)
        }
        TuneSection("Caption") {
            TuneChoice("Weight", selection: $captionWeight)
        }
    }
}
```

Give each page a symbol. When the titles do not all fit, the strip keeps every tab in reach by showing the open tab's title and the others as symbols. It scrolls only if that does not fit either, or if a page has no symbol. The open tab is remembered per panel.

## Variants

A screen often has more than one design worth keeping: a compact card and a roomy one, a quiet look and a loud one. A variant is a named setting of every dial in the panel. Declare one beside the pages and the panel gains a Variants tab in front of the others.

![The Variants tab as pictures, a tab with moved dials and its reset, the dials listed as Custom and ready to save, and the Variants tab as a list with what was made saved](Design/Screens/variants.png)

```swift
.fineTune("Card", isPresented: $showsPanel) {
    TuneVariant("Compact") { settings.style = .compact }
    TuneVariant("Roomy") { settings.style = .roomy }

    TunePage("Shape", systemImage: "square") { ... }
    TunePage("Sample", systemImage: "photo") {
        TuneChoice("Photo", selection: $photo) { $0.title }
            .outsideVariants()
    }
}
```

- **Pick one and the dials move to it.** Each variant is a small picture of the screen, lettered A, B, C in the order written. A button at the foot of the tab swaps the pictures for a list of names, and the choice is remembered.
- **Move a dial and the panel keeps what you made.** The dials now match no variant, so the tab lists them as Custom, in a dashed outline, wearing the letter it would get. Save turns it into a variant of its own, kept on the device. Until then the moved row carries a dot, its tab counts its moved dials, and so does the dial in the toolbar.
- **Put things back.** A double tap on a moved row's name returns that dial to the variant you started from. A tab with moved dials ends in a Reset section for that tab; with dials moved on more than one tab it also offers "Reset all tabs", which asks to be tapped twice. In a panel with variants a slider's designed value is the variant's: the mark on its track and its own double tap follow the variant too.
- **Copy and paste.** Copy puts a variant on the clipboard as text: a heading, a line a person can read, and the values. Paste takes that text back, from anywhere inside a longer message, in the same panel on any device. What is pasted is saved as a variant with the next letter.
- **Hold a saved variant** to rename it, replace it with the dials as they are, or delete it. Variants written in code keep their names and stay.

### Writing a variant

The first variant is the design. A variant's closure sets the screen's state and does nothing else: FineTune runs each one to read what it sets, with nothing drawn, and puts the dials back. It does that once for each build of the app, so a closure sets the same values every time it runs. It should set every dial in the panel, or the same variant looks different depending on what was picked before it. The dependable way is one value that holds every tuned property, and one whole value per variant, as above.

A dial that changes what is being looked at and not how it is designed (which sample photo, how long the sample text is) takes `.outsideVariants()`. No variant saves it, changes it or counts it as moved. The pages of [a panel for the whole app](#a-panel-for-the-whole-app), which follow a screen's own pages, are outside that screen's variants in the same way.

A variant knows a dial by its page, its section and its label, so no two dials should share all three. Renaming a dial or moving it to another section drops its value from variants saved or copied before: a saved variant then has that dial as the first variant sets it, as it does a dial added to the panel later, and pasting an older copy still works and says how many values it could not place. What is saved is kept under the panel's title: give each panel with variants a title of its own.

### Pictures

A variant's picture is a snapshot of the app's own window, taken on the device the first time the Variants tab shows it, and kept there. While they are taken the panel holds a still of the app in place and steps through the variants behind it: a dozen take two or three seconds, once. A picture belongs to a variant's exact values, so changing what a variant sets in code takes that one again, and a pasted variant gets its picture from the device that receives it. A dial kept outside variants does not remake pictures. "Take the pictures again" is in the menu a held variant opens.

To have the pictures there on a first launch, copy the `.heic` files from the folders under `Library/Application Support/FineTune/Variants/` in the app's data container into a folder named `FineTuneVariants` in the app's bundle.

Variants are for several dials that go together and deserve a name, and for keeping or sending where a session of tuning got to. One dial with named options is a `TuneChoice`, and a panel of a few independent rows needs no variants.

## A panel for the whole app

`.fineTune` gives a screen its panel. Some dials belong to no one screen: a corner radius or a type scale the whole app reads, a component that turns up on many screens, a switch that changes how the app behaves. Those go in the ambient panel. The app sets it once, and three fingers open it on every screen.

```swift
import FineTune
import SwiftUI

@main
struct ShopApp: App {
    @State private var theme = Theme()   // @Observable, read by every screen

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(theme)
                .onAppear { setUpTuning() }
        }
    }

    private func setUpTuning() {
        let dials = Bindable(theme)
        FineTuner.setAmbientPanel("Shop") {
            TunePage("Theme", id: "theme", systemImage: "paintpalette") {
                TuneSlider("Corner radius", value: dials.radius, in: 0...32, step: 2, default: 16, unit: .points)
                TuneToggle("Prices", isOn: dials.showsPrices)
            }
        }
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            FineTuner.attach(to: scene)
        }
    }
}
```

Two calls connect it:

- `FineTuner.setAmbientPanel(_:content:)` describes the panel, with the same pages, sections and presets a screen's panel takes.
- `FineTuner.attach(to:)` gives it a scene to open in, and makes the opening gesture work on every window of that scene. A screen's panel opens in the window of the screen that declares it; the ambient panel has no screen to say where. Attach each scene once: windows the scene gains later are picked up, and the recognizer is put back if the app clears a window's recognizers. Without it, the ambient pages are seen only at the end of a screen's own panel.

No view declares this panel, so its rows cannot bind to a view's `@State`. Bind them to state that outlives any one screen: an `@Observable` model through `Bindable`, as above, or a `Binding(get:set:)` over a store or user defaults.

### Pages that follow the screen

The content is not built once. FineTune asks for it again each time the panel opens and each time you call `FineTuner.refresh()`, so the panel can show a page for each tunable thing that is on screen at that moment:

```swift
FineTuner.setAmbientPanel("Shop", emptyMessage: "Nothing on this screen has dials.") {
    for component in catalog.onScreen {   // however the app knows what is showing
        TunePage(component.title, id: component.id, systemImage: component.symbol) {
            TuneSlider("Corner radius", value: component.radius, in: 0...32, default: 16, unit: .points)
            TuneToggle("Shadow", isOn: component.shadow)
        }
    }
}

// A screen came or went, or a component scrolled into view:
FineTuner.refresh()
```

- **Give every page an `id`.** A page with an id is the same page wherever it stands, so the open tab and its folded sections stay with it while the pages around it come and go. Without one a page is known by its position, which suits a panel whose pages never change. Two pages given the same id: the second is known by its position.
- **Call `refresh()` as often as you like.** The work happens once per turn of the run loop, and nothing is redrawn unless a panel is open.
- **An empty panel says so.** With no pages to show, the panel reads "Nothing to tune here", stays open over the live app, and fills in at the next `refresh()` that finds something. `emptyTitle:` and `emptyMessage:` set the words.

### With a screen's own panel

A screen that declares a panel keeps it. While that screen is up, three fingers open its panel, with the ambient pages after its own. Everywhere else the ambient panel opens by itself. `FineTuner.present()`, `.dismiss()` and `.toggle()` follow the same rule.

### Following along

`FineTuner.onStateChange` is called when the panel opens, closes or turns to another page, with what is showing: whether a panel is open, and the open page's `id` and title. Use it to mark in the app what the open page is about, with an outline around the component, say.

```swift
FineTuner.onStateChange = { state in
    catalog.highlighted = state.isPresented ? state.pageID : nil
}
```

`FineTuner.removeAmbientPanel()` takes the panel away again. As with `.fineTune`, keep all of this to builds meant for tuning: wrap the calls in `#if DEBUG` for an App Store build.

## Opening and closing

- **Three-finger tap**, anywhere: on the app, on the lifted preview, or on the panel. This is the default and needs no code. Three fingers belong to the panel alone: the button or list row under one of them is not tapped as well.
- **The toolbar button**: `FineTuneButton(isPresented:)`, the kit's dial. See below.
- **From code**: `FineTuner.present()`, `.dismiss()`, `.toggle()`.
- **Drag the panel's header** up or down to move between three heights (about a third, under half, over half of the screen). Drag it down past the lowest to close.
- **Tap the backdrop**: the empty space beside the lifted app, or between it and the panel, closes the panel. A tap on the lifted app itself still goes to the app.

The gesture can be changed to a triple tap with one finger, or turned off: `FineTuneSettings.shared.openGesture = .tripleTap`.

### The toolbar button

A screen that can be tuned says so with the dial in its navigation bar:

```swift
@State private var showsPanel = false

CardList()
    .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
            FineTuneButton(isPresented: $showsPanel)
        }
    }
    .fineTune("Card", isPresented: $showsPanel) { ... }
```

`FineTuneButton` draws the kit's dial and toggles the binding, so the button that opened the panel also closes it. The toolbar sizes it as it sizes its own items; it needs no frame or style. Outside a toolbar it is an ordinary button with a title beside the dial: add `.labelStyle(.iconOnly)` for the dial alone.

## Lifted, or full size

The lift shows the whole app at once, at under half its size. When the thing being tuned is near the top of the screen and its real size matters, press the button at the end of the panel's header: the app grows back to fill the screen, the panel stays where it is and lies over the app's foot, and the button's two chevrons turn to point inward. Press it again and the app lifts back into its preview.

The button does not close the panel; the three-finger tap, a drag down, a tap on the backdrop and your own button do. At full size there is no backdrop to tap.

## What a launch starts with

Every launch starts with the app lifted and the panel at its regular height, a little under half the screen. Drag the panel's top edge to make it taller or shorter, or press the button to leave the app full size, and that is kept for as long as the app runs: close the panel, go back a page, open another screen's panel, and it is how you left it. It is not stored, so nobody launches the app to find the panel where the last session left it.

Both can be set like any other option (`FineTuneSettings.shared.appSize = .full`), and a launch argument sets what a launch starts with, for a screenshot: `-FineTune.appSize full`, `-FineTune.detent tall`.

## Design options

FineTune's own look is a set of options, so you can try them and settle on one. Add `TunePage.panelAppearance()` as the last page of a panel to change them live:

| Option | Values | Launch argument |
| --- | --- | --- |
| Colours | light, dark | `-FineTune.look light` |
| Rows | compact (44 pt), regular (52), roomy (60) | `-FineTune.density roomy` |
| Corners | round, soft, square | `-FineTune.corners soft` |
| Tabs | pills, underline | `-FineTune.tabs underline` |
| Sliders | fill, grip, line, glass, glassFill | `-FineTune.slider glassFill` |
| Around the app | bare, ring, shadow | `-FineTune.previewFrame shadow` |
| The app | lifted, full (each launch starts lifted) | `-FineTune.appSize full` |
| Opens at | compact, regular, tall (each launch starts at regular) | `-FineTune.detent tall` |
| Opens with | threeFingerTap, tripleTap, off | `-FineTune.openGesture tripleTap` |
| Haptics | on, off | `-FineTune.haptics NO` |

They are kept between launches. Set them in code through `FineTuneSettings.shared`, and return to the reference design with `FineTuneSettings.shared.reset()`.

There are two glass sliders, and both are plain until touched. `glass` is the grip at rest: while a finger rests on the row or drags it, the grip swells into a lens of Liquid Glass that bends the fill as it passes and slides under the number when it reaches it. `glassFill` is the fill at rest: while the row is held nothing rises to meet the finger, the fill itself turns to a slab of Liquid Glass, a hair inside the row's edge. Both need iOS 26; before that the glass is frosted.

## For screenshots and agents

Two launch arguments open a panel without a touch, so a build can be checked by looking:

```bash
xcrun simctl launch <udid> <bundle id> -FineTune.open YES -FineTune.tab 2
xcrun simctl io <udid> screenshot groups.png
```

`-FineTune.open YES` opens the first panel a screen declares as it comes on screen. `-FineTune.tab <n>` picks the page, counted from zero; in a panel with variants, zero is the Variants tab. `-FineTune.variantsView list` shows the variants as names and `pictures` as pictures. The ambient panel opens with the gesture or `FineTuner.present()`.

Rows, tabs and the header's button carry accessibility identifiers for UI tests: `FineTune.row.<label>`, `FineTune.tab.<title>`, `FineTune.expand`, and `FineTune.empty` for the words an empty panel shows. A row's accessibility value is its current value, and the button's is `Lifted` or `Full screen`. The button is there exactly while a panel is open. On the Variants tab each variant is `FineTune.variant.<name>`, selected when it is the one in force, and the buttons at the foot are `FineTune.variants.save`, `.copy`, `.paste` and `.view`. A tab's reset is `FineTune.reset.page`, and the one for every tab `FineTune.reset.all`.

## Skills

`skills/` holds four skills that teach a coding agent to use the kit:

| Skill | Use it to |
| --- | --- |
| `finetune-panel` | Build a panel for a screen: find the state, choose a preset per value, shape the pages, word the labels, verify by screenshot |
| `finetune-variants` | Give a panel variants: decide whether it wants them, declare them, keep the right dials outside, name them |
| `finetune-migrate` | Turn an existing config sheet (a `Form` of pickers, toggles and steppers) into a panel |
| `finetune-extend` | Add a preset, a look, or another option to FineTune itself |

They load automatically when working in this repository. To use them in another project from a checkout of this one:

```bash
scripts/install-skills.sh /path/to/project     # links them into that project's .claude/skills
scripts/install-skills.sh --user               # links them for every project
```

### In a project that only depends on FineTune

A project that adds the package by URL has no checkout to link from. Point its agent at the skill instead, with a few lines in the project's `CLAUDE.md` or `AGENTS.md`:

```markdown
## Tuning panels

This project uses FineTune (https://github.com/kumailnanji/FineTune) to tune screens while they run.

- Asked for controls, dials, a config or a settings sheet for a screen: build a FineTune panel, not a sheet.
- Asked for one more control: add a row to that screen's panel.
- A screen with a panel has `FineTuneButton(isPresented:)` in its navigation bar.
- Before writing or changing a panel, read and follow
  https://raw.githubusercontent.com/kumailnanji/FineTune/0.2.0/skills/finetune-panel/SKILL.md
```

Use the tag of the version the project depends on, and change it when the dependency is updated. The skill on `main` can describe an API the project does not have yet.

## The example

![The home screen, the slider's page, the two glass sliders' states, and the slider's page lifted above its panel](Design/Screens/showcase.png)

`Example/` is the kit, shown. It opens on the mark and the name, the version, and what FineTune is, and leads to:

- **A page per preset.** The real control to try on a row of tiles, then every state it can be in, one under the other: resting, held, off the designed value, at an end, disabled, and each style and layout. The rows on these pages are the kit's own, so changing the colours, the row height or the slider style in the panel restyles the whole page.
- **All together.** Every preset tuning the same tiles, grouped into three tabs: the reference for what a finished panel looks like.
- **Variants.** The same tiles with three variants to step between, and one dial kept outside them.

Every page has its own panel. Three fingers, or the button in the bar, opens it.

```bash
open Example/FineTuneExample.xcodeproj

# Start on a page, scrolled to a state, to look at it without a touch
xcrun simctl launch <udid> com.kumailnanji.FineTuneExample -example.screen slider -example.anchor "Glass fill"

# Unit tests (geometry, panel description, formatting, settings, the ambient panel, variants)
xcodebuild -scheme FineTune -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test

# Real touches against the example
cd Example
xcodebuild -project FineTuneExample.xcodeproj -scheme FineTuneExample \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
```

The project is generated with XcodeGen from `Example/project.yml` and checked in. Run `xcodegen generate` in `Example/` after adding or moving files.

## How it works

FineTune moves the app's own windows rather than re-hosting your view. Every window in the scene is scaled and re-centred into the preview and its corners rounded to match the display, so sheets, covers and alerts shrink along with the app and stay interactive. A window behind draws the backdrop and the ring; a window in front holds the panel and lets touches outside it fall through to the app.

Everything on screen is placed from one number, the y of the panel's top edge, and one spring drives it. A drag takes over mid-flight and hands back with its velocity. Closing puts every window back exactly as it was.

Full size is the same arrangement with the windows left untransformed: the panel's window is still in front and still lets touches outside the panel through, so the app goes on working under it.

## Limits

- iPhone, portrait. iPad, landscape and multiple scenes have not been tried.
- Tested in the iOS simulator only so far: haptics and the feel of the gestures on a device are unverified.
- There is no text-entry preset. Use a `TuneChoice` of sample values.
- One panel at a time: the last one declared among the screens on show, with the ambient pages after its own.
- While the three-finger tap opens the panel, three fingers down take the touch from the app whether or not they tap. An app with a three-finger gesture of its own should use the triple tap, or turn the gesture off and open the panel from code.
- The keyboard coming up in the lifted app has not been tested.
- At full size the panel covers the foot of the app. Nothing tells the app's scroll views to leave room for it: lift the app, or drag the panel lower, to reach what is under it.
- With a text field focused, iOS has its own three-finger tap (the edit menu). Use the triple tap or a button on screens that are mostly typing.
- The preview's corners match the display by reading its corner radius through a key that is not public API, behind a check, with a fallback. For an App Store build, wrap the `.fineTune` modifier in `#if DEBUG`.

## Layout

```
Sources/FineTune/
  FineTune.swift            the .fineTune modifier and FineTuner
  FineTuneButton.swift      the toolbar button
  Resources/                the dial the button draws
  Spec/                     presets, pages, sections and variants: the panel as data
  Panel/                    the panel's views: header, tabs, rows, the Variants tab; rows drawn in place for the example
  Presentation/             the lift: geometry, windows, the opening gesture
  Settings/                 design options and the tokens resolved from them
Tests/FineTuneTests/        unit tests
Example/                    the example app and its UI tests
skills/                     agent skills
Design/                     the icon and the screenshots this page shows
```

## Licence

MIT. See [`LICENSE`](LICENSE). Copyright (c) 2026 Kumail Nanji.
