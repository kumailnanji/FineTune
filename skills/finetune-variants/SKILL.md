---
name: finetune-variants
description: Give a FineTune panel variants, which are named sets of its dial values that can be picked, compared as pictures, saved on the device, copied and pasted. Use when a screen has more than one designed look to compare ("variants", "looks", "presets", "option A and B", "save this version", "send these values to someone"), when a panel has a row that cycles through looks, or when someone pastes a copied variant and asks for it to become part of the code.
---

# Variants for a FineTune panel

A variant is one setting of every dial in a panel, with a name. A panel that declares variants gets a Variants tab in front of its other tabs. Picking a variant sets the dials. Moving a dial afterwards makes a "Custom" entry, which Save turns into a variant of its own. Any variant can be copied as text and pasted into the same panel on another device.

Read `finetune-panel` first. This file only covers what variants add.

## 1. Decide whether the panel wants them

Variants are opt-in. A panel has a Variants tab only when its code declares a variant, and most panels should not.

A variant is several dials that go together and deserve a name. "Roomy" is a row height, a padding, a corner radius and a type size at once; no single dial is Roomy. One dial with named options is a `TuneChoice`, not a set of variants.

Three questions:

- Does one dial already switch it? Then it is a choice. A page that can be a list, a grid or icons has one "Layout" row, not three variants: that is a different view, not a different design.
- Would its name be one that no single dial has? Then it may be a variant.
- After five minutes of tuning, would someone want to keep where they got to, or send it to someone else? Then the panel wants variants, even if it starts with only the design.

No: a panel of a few rows, a panel of independent switches, the panel for the whole app. A reset is enough there.

## 2. Declare them

Variants go first in the panel builder, in the order they should be lettered.

```swift
.fineTune("Card", isPresented: $showsPanel) {
    TuneVariant("Compact") { settings.style = .compact }
    TuneVariant("Roomy") { settings.style = .roomy }

    TunePage("Shape", systemImage: "square") { ... }
}
```

- The first variant is the design. Reset goes back to the variant that was picked, and a copied variant describes itself by how it differs from the first.
- In a panel with variants a slider's designed value is the picked variant's: the mark on its track and its double tap follow the variant. Its `default:` is what it shows where no variant holds it.
- A variant's closure sets the screen's state and does nothing else: no animation, no loading, no side effects. The panel runs each closure to read what it sets, then puts everything back, all before anything is drawn. It does that once for each build of the app and keeps what it read, so a closure sets the same values every time: nothing taken from the clock, the network or what was saved.
- A variant must set every dial in the panel. The reliable way is one settings value per screen (a struct with every tuned value) and one whole value per variant, as above. A dial a variant leaves alone keeps whatever it had, so the same variant would look different from one day to the next.

## 3. Keep some dials outside

```swift
TuneChoice("Photo", selection: $photo, options: Photo.allCases) { $0.title }
    .outsideVariants()
```

A dial is outside when it changes what the screen is showing and not how it is designed: which sample photo, how long the sample text is, a debug overlay. The test: when someone switches from one variant to another to compare them, should this change too? If not, it is outside.

An outside dial is not saved in a variant, not marked as changed, not reset with the tab, and not copied. A variant's closure that sets one changes nothing: the dial is put back where it was.

The pages of the ambient panel, which follow a screen's own pages, are always outside. They belong to no one screen.

## 4. Give every dial its own place and name

A variant knows a dial by its page, its section and its label. So:

- No two dials with the same three. Two "Radius" rows in one section cannot be told apart; name them "Card radius" and "Image radius".
- Renaming a dial, or moving it to another section, drops its value from variants saved or copied before. A saved variant then has that dial as the first variant sets it, and so it does a dial added to the panel after it was saved. Pasting an older copy still works and says how many values it could not place.
- What is saved is kept under the panel's title. Two panels with the same title would share their saved variants: give each its own.
- A row inside an `if` is not part of a variant while it is hidden, and every variant is read again each time it comes or goes. Use `.disabled(condition)` instead, as for any row that does not apply right now.

## 5. Name them

- One or two plain words in sentence case, saying what it looks like: "Compact", "Side by side", "Full width".
- No numbers and no letters. The panel letters the variants A, B, C itself, and names a saved one after the variant it came from ("Roomy 2"). A saved variant can be renamed on the device: hold it and choose Rename. A variant written in code keeps the name the code gave it.
- About a dozen at most. More than that is a sign that some of them are one variant with a dial.

## 6. Pictures or names

The Variants tab shows each variant as a small picture of the screen, or as a list of names. A button at the foot switches between the two and the choice is remembered.

The picture test: can two variants be told apart from a still of the screen? Then pictures. If they differ in timing or motion, a still says nothing: mention that the list is the better view for this panel.

## 7. Pictures are snapshots

- A variant's picture is taken once, the first time the Variants tab shows it, and kept on the device. The panel holds a still of the screen in place while it steps through the variants behind it. A dozen take two or three seconds on a phone, once. A variant picked meanwhile is set when they are done.
- A picture is not taken again because an outside dial changed. A variant photographed with one sample photo keeps that picture when the photo changes. "Take the pictures again" is in the menu that a long press on a picture opens.
- A picture belongs to a variant's exact values. Change what a variant sets in code and that one is photographed again.
- Custom's picture follows the dials, a moment after they rest.
- A pasted variant arrives as values, without a picture. The device that receives it takes the picture. The same goes for any variant whose picture is missing: its tile shows the letter until the picture is taken, and only the missing ones are taken.

To ship pictures with the app, so that the first open has nothing to take: run the app once, open the Variants tab, and copy the `.heic` files from the folders under `Library/Application Support/FineTune/Variants/` in the app's data container into a folder named `FineTuneVariants` in the app's bundle. Do it again for any variant whose values change.

## 8. Replacing a row that cycles through looks

A panel that already has a "Look" or "Preset" row and a "Reset to the design" action wants variants instead:

1. Turn each look into a `TuneVariant`.
2. Remove the row and the reset action. The Variants tab does both jobs.
3. Move whatever else was on that page to the page it belongs with.
4. Count the tabs. Variants is one of the five, so a panel with variants has at most four pages of dials.

## 9. Making a pasted variant permanent

Copied text looks like this: a heading, a line a person can read (what differs from the first variant), and every value.

```
Card · Roomy 2
Corner radius 28 pt · Padding 20 pt
{"finetune":1,"panel":"Card","values":{"Shape/Corner radius":28,"Shape/Padding":20},"variant":"Roomy 2"}
```

Pasting it in the panel adds it as a saved variant on that device. When asked to make it part of the app, add a `TuneVariant` that sets those values: find the dial for each key (page, section, label), follow its binding to the state it sets, and write a variant that sets that state. Give it a name by the rules above.

## 10. Check

Build and run. Do not report from a successful compile.

- The panel opens on Variants. Each variant, picked, changes the screen, and picked again after another, looks exactly as it did.
- Moving a dial on another tab adds Custom with the next letter in a dashed outline, marks the row and the tab, and puts a dot on the dial in the toolbar. Save turns it into a variant and clears all three.
- A double tap on a moved row's name puts that one dial back to the variant's value, without switching it on the way. A single tap anywhere else on the row still acts at once. A slider's mark sits at the variant's value.
- The tab with a moved dial ends in a Reset section. With moved dials on two tabs it offers "Reset all tabs", which asks to be tapped twice.
- No tab is wider than the panel. A long row of options is the usual cause.
- Copy a variant, change a value in the copied text, and paste it: it is added with the next letter and its picture appears within a second.
- Without a finger: `-FineTune.open YES -FineTune.tab 0` opens on the Variants tab, and `-FineTune.variantsView pictures` or `list` chooses how it is shown. Take the screenshot a few seconds after launch, once the pictures have been taken. For the rest, a UI test finds each variant as `FineTune.variant.<name>` and the buttons as `FineTune.variants.save`, `.copy`, `.paste` and `.view`.
