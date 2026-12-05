import SwiftUI
import Testing
import UIKit
@testable import FineTune

// MARK: - Variants

@MainActor
@Suite("Variants")
struct VariantTests {
    /// What a screen would keep: every dial of a small panel.
    final class Tiles {
        var radius = 24.0
        var count = 1
        var outline = false
        var shadow = false
        var weight = "Regular"
        var letters = "Aa"

        func show(_ look: String) {
            radius = 24
            count = 1
            outline = false
            shadow = look == "Soft"
            weight = "Regular"
            switch look {
            case "Soft":
                radius = 44
                count = 2
                weight = "Light"
            case "Loud":
                radius = 6
                count = 3
                outline = true
                weight = "Bold"
            case "Shout":
                // Reaches for a dial that is kept outside variants.
                radius = 6
                letters = "Zz"
            default:
                break
            }
        }
    }

    /// A panel over the tiles: three variants, two pages, and one dial
    /// kept out of variants. Each test has a title of its own, because
    /// what is saved is kept under the panel's title.
    @MainActor
    struct Fixture {
        let tiles = Tiles()
        let title = "Variants test \(UUID().uuidString)"
        let model = PanelModel()

        init(variants: [String] = ["Plain", "Soft", "Loud"]) {
            model.show(PanelSpec(title: title, nodes: nodes(variants: variants)))
        }

        /// `shadow` adds a dial, and `maxRadius` shortens a slider: a
        /// later build of the same panel.
        func nodes(variants: [String], shadow: Bool = false, maxRadius: Double = 48) -> [TuneNode] {
            let tiles = tiles
            var nodes: [TuneNode] = []
            for name in variants {
                nodes += TuneVariant(name) { tiles.show(name) }._tuneNodes
            }
            nodes += TunePage("Shape") {
                TuneSlider("Corner radius", value: Binding(get: { tiles.radius }, set: { tiles.radius = $0 }),
                           in: 0...maxRadius, step: 1, default: 24)
                TuneStepper("Tiles", value: Binding(get: { tiles.count }, set: { tiles.count = $0 }), in: 1...4)
                TuneToggle("Outline", isOn: Binding(get: { tiles.outline }, set: { tiles.outline = $0 }))
                if shadow {
                    TuneToggle("Shadow", isOn: Binding(get: { tiles.shadow }, set: { tiles.shadow = $0 }))
                }
            }._tuneNodes
            nodes += TunePage("Letters") {
                TuneSection("Type") {
                    TuneChoice("Weight", selection: Binding(get: { tiles.weight }, set: { tiles.weight = $0 }),
                               options: ["Light", "Regular", "Bold"]) { $0 }
                }
                TuneChoice("Letters", selection: Binding(get: { tiles.letters }, set: { tiles.letters = $0 }),
                           options: ["Aa", "Bg", "Zz"]) { $0 }
                    .outsideVariants()
            }._tuneNodes
            return nodes
        }

        var store: VariantStore { model.variants }

        func control(_ label: String) -> ControlSpec {
            model.panel.pages.flatMap { $0.sections.flatMap(\.controls) }.first { $0.label == label }!
        }

        func entry(_ name: String) -> VariantEntry? { store.entries.first { $0.name == name } }

        func forget() {
            UserDefaults.standard.removeObject(forKey: "FineTune.variants." + title)
            UserDefaults.standard.removeObject(forKey: "FineTune.variantsLearned." + title)
        }
    }

    @Test("A panel that declares a variant gets a Variants page in front; one that does not is as it was")
    func theVariantsPageComesFirst() {
        let fixture = Fixture()
        defer { fixture.forget() }
        let panel = fixture.model.panel
        #expect(panel.pages.map(\.title) == ["Variants", "Shape", "Letters"])
        #expect(panel.pages[0].isVariants)
        #expect(panel.pages[0].sections.isEmpty)
        #expect(panel.variants.map(\.name) == ["Plain", "Soft", "Loud"])

        let plain = Fixture(variants: [])
        defer { plain.forget() }
        #expect(plain.model.panel.pages.map(\.title) == ["Shape", "Letters"])
        #expect(plain.store.entries.isEmpty)
        #expect(!plain.store.hasVariants)
    }

    @Test("A variant written twice is listed once, and variants with no dials make no page")
    func duplicatesAndEmptyPanels() {
        let twice = PanelSpec(title: "Twice", nodes:
            TuneVariant("Plain") {}._tuneNodes + TuneVariant("Plain") {}._tuneNodes
                + TuneToggle("Outline", isOn: .constant(false))._tuneNodes)
        #expect(twice.variants.map(\.name) == ["Plain"])
        #expect(twice.pages.count == 2)

        let alone = PanelSpec(title: "Alone", nodes: TuneVariant("Plain") {}._tuneNodes)
        #expect(alone.pages.isEmpty)
        #expect(alone.variants.isEmpty)
    }

    @Test("A dial is known by its page, its section and its label")
    func keys() {
        let fixture = Fixture()
        defer { fixture.forget() }
        #expect(fixture.control("Corner radius").key == "Shape/Corner radius")
        #expect(fixture.control("Weight").key == "Letters/Type/Weight")
        #expect(fixture.control("Letters").inVariants == false)
        #expect(fixture.control("Weight").inVariants)
    }

    @Test("Each variant is read as the panel opens, and the dials are left where they were")
    func variantsAreReadAndTheDialsPutBack() {
        let fixture = Fixture()
        defer { fixture.forget() }
        let store = fixture.store
        #expect(store.entries.map(\.name) == ["Plain", "Soft", "Loud"])
        #expect(store.entries.map(\.letter) == ["A", "B", "C"])
        #expect(store.entries.allSatisfy { $0.kind == .code })
        #expect(fixture.entry("Soft")?.values["Shape/Corner radius"] == .number(44))
        #expect(fixture.entry("Loud")?.values["Letters/Type/Weight"] == .text("Bold"))
        #expect(fixture.entry("Loud")?.values["Letters/Letters"] == nil)

        // Nothing moved: the screen is as it was, on the first variant.
        #expect(fixture.tiles.radius == 24)
        #expect(fixture.tiles.count == 1)
        #expect(fixture.tiles.weight == "Regular")
        #expect(store.currentEntry?.name == "Plain")
        #expect(store.changed.isEmpty)
        #expect(!store.isCustom)
    }

    @Test("Picking a variant sets every dial it holds and leaves the others alone")
    func picking() {
        let fixture = Fixture()
        defer { fixture.forget() }
        fixture.tiles.letters = "Zz"
        fixture.store.select(fixture.entry("Loud")!.id)
        #expect(fixture.tiles.radius == 6)
        #expect(fixture.tiles.count == 3)
        #expect(fixture.tiles.outline)
        #expect(fixture.tiles.weight == "Bold")
        #expect(fixture.tiles.letters == "Zz")
        #expect(fixture.store.currentEntry?.name == "Loud")
        #expect(fixture.store.changed.isEmpty)
    }

    @Test("A moved dial makes Custom, wearing the next letter, and Save turns it into a variant")
    func customAndSave() {
        let fixture = Fixture()
        defer { fixture.forget() }
        let store = fixture.store
        store.select(fixture.entry("Soft")!.id)

        fixture.tiles.outline = true
        fixture.model.touch()
        #expect(store.isCustom)
        #expect(store.entries.last?.kind == .custom)
        #expect(store.entries.last?.letter == "D")
        #expect(store.changed == [fixture.control("Outline").id])
        #expect(store.hasUnsaved)

        // A dial kept outside is no part of it.
        fixture.tiles.letters = "Bg"
        fixture.model.touch()
        #expect(store.changed == [fixture.control("Outline").id])

        store.save()
        #expect(store.entries.map(\.name) == ["Plain", "Soft", "Loud", "Soft 2"])
        #expect(store.currentEntry?.name == "Soft 2")
        #expect(store.currentEntry?.kind == .saved)
        #expect(store.changed.isEmpty)
        #expect(!store.hasUnsaved)

        // It is a variant like the others: away and back again.
        store.select(fixture.entry("Plain")!.id)
        #expect(fixture.tiles.outline == false)
        #expect(fixture.tiles.radius == 24)
        store.select(fixture.entry("Soft 2")!.id)
        #expect(fixture.tiles.outline)
        #expect(fixture.tiles.radius == 44)
    }

    @Test("Save and Discard act on Custom while another variant is looked at")
    func customWaiting() {
        let fixture = Fixture()
        defer { fixture.forget() }
        let store = fixture.store
        fixture.tiles.radius = 30
        fixture.model.touch()
        #expect(store.isCustom)

        // Looking at another variant keeps Custom in the list.
        store.select(fixture.entry("Soft")!.id)
        #expect(store.currentEntry?.name == "Soft")
        #expect(store.entries.last?.kind == .custom)

        store.discard()
        #expect(store.entries.map(\.name) == ["Plain", "Soft", "Loud"])
        #expect(store.currentEntry?.name == "Soft")
        #expect(fixture.tiles.radius == 44)

        store.select(fixture.entry("Plain")!.id)
        fixture.tiles.radius = 30
        fixture.model.touch()
        store.select(fixture.entry("Loud")!.id)
        store.save()
        #expect(store.entries.map(\.name) == ["Plain", "Soft", "Loud", "Plain 2"])
        #expect(store.currentEntry?.name == "Loud")
        #expect(fixture.entry("Plain 2")?.values["Shape/Corner radius"] == .number(30))
        #expect(fixture.tiles.radius == 6)
    }

    @Test("Moving back onto a variant by hand drops Custom")
    func backOntoAVariant() {
        let fixture = Fixture()
        defer { fixture.forget() }
        fixture.tiles.radius = 30
        fixture.model.touch()
        #expect(fixture.store.isCustom)
        fixture.tiles.radius = 24
        fixture.model.touch()
        #expect(!fixture.store.isCustom)
        #expect(fixture.store.entries.count == 3)
    }

    @Test("One dial, one tab, or everything goes back to the variant you started on")
    func resets() {
        let fixture = Fixture()
        defer { fixture.forget() }
        let store = fixture.store
        store.select(fixture.entry("Soft")!.id)

        fixture.tiles.radius = 10
        fixture.tiles.count = 4
        fixture.tiles.weight = "Bold"
        fixture.model.touch()
        #expect(store.changed.count == 3)
        #expect(store.reference(for: fixture.control("Corner radius")) == .number(44))

        store.reset(fixture.control("Corner radius"))
        #expect(fixture.tiles.radius == 44)
        #expect(fixture.tiles.count == 4)
        #expect(store.changed.count == 2)

        store.reset(fixture.model.panel.pages[1])
        #expect(fixture.tiles.count == 2)
        #expect(fixture.tiles.weight == "Bold")
        #expect(store.changedCount(in: fixture.model.panel.pages[1]) == 0)
        #expect(store.changedCount(in: fixture.model.panel.pages[2]) == 1)

        store.resetAll()
        #expect(fixture.tiles.weight == "Light")
        #expect(store.currentEntry?.name == "Soft")
        #expect(store.changed.isEmpty)
    }

    @Test("A copied variant is text a person can read, and pastes back from inside a message")
    func copyAndPaste() {
        let fixture = Fixture()
        defer { fixture.forget() }
        let store = fixture.store
        let text = store.text(for: fixture.entry("Loud")!)
        let lines = text.split(separator: "\n").map(String.init)
        #expect(lines.count == 3)
        #expect(lines[0] == "\(fixture.title) · Loud")
        #expect(lines[1].contains("Corner radius 6") && lines[1].contains("Type weight Bold"))
        #expect(lines[2].hasPrefix("{") && lines[2].contains("\"Shape/Corner radius\":6"))
        #expect(!text.contains("Letters/Letters"))

        // Somebody changes a value and sends it back in a sentence.
        let sent = "Try this one:\n" + text.replacingOccurrences(of: "\"Shape/Corner radius\":6",
                                                              with: "\"Shape/Corner radius\":12") + "\nWhat do you think?"
        store.paste(sent)
        #expect(store.entries.map(\.name) == ["Plain", "Soft", "Loud", "Loud 2"])
        #expect(store.currentEntry?.name == "Loud 2")
        #expect(fixture.tiles.radius == 12)
        #expect(fixture.tiles.count == 3)
        #expect(fixture.tiles.weight == "Bold")

        // What a variant already is: the panel turns to it and adds nothing.
        store.paste(store.text(for: fixture.entry("Soft")!))
        #expect(store.entries.count == 4)
        #expect(store.currentEntry?.name == "Soft")
        #expect(fixture.tiles.radius == 44)
    }

    @Test("A pasted value is held to what its dial can take, and text with no variant in it changes nothing")
    func pastingWhatDoesNotFit() {
        let fixture = Fixture()
        defer { fixture.forget() }
        let store = fixture.store
        store.paste("""
        {"finetune":1,"panel":"Elsewhere","variant":"Wide","values":{"Shape/Corner radius":90,\
        "Letters/Type/Weight":"Black","Shape/Outline":true,"Gone/Dial":3}}
        """)
        #expect(store.currentEntry?.name == "Wide")
        #expect(fixture.tiles.radius == 48)
        #expect(fixture.tiles.outline)
        // An option the dial does not have is left as it was.
        #expect(fixture.tiles.weight == "Regular")

        let before = store.entries
        store.paste("nothing to see {\"here\": true}")
        store.paste("{\"finetune\":1,\"values\":{\"Gone/Dial\":3}}")
        #expect(store.entries == before)
    }

    @Test("A saved variant can be renamed, replaced and deleted; names stay apart")
    func renameReplaceDelete() {
        let fixture = Fixture()
        defer { fixture.forget() }
        let store = fixture.store
        fixture.tiles.outline = true
        fixture.model.touch()
        store.save()
        let id = fixture.entry("Plain 2")!.id

        store.rename(id, to: "  Outlined  ")
        #expect(fixture.entry("Outlined")?.id == id)
        store.rename(id, to: "Soft")
        #expect(fixture.entry("Soft 2")?.id == id)
        store.rename(id, to: "   ")
        #expect(fixture.entry("Soft 2")?.id == id)

        // One written in code keeps its name.
        store.rename(fixture.entry("Loud")!.id, to: "Quiet")
        #expect(fixture.entry("Loud") != nil)

        fixture.tiles.radius = 2
        fixture.model.touch()
        #expect(store.isCustom)
        store.replace(id)
        #expect(!store.isCustom)
        #expect(fixture.entry("Soft 2")?.values["Shape/Corner radius"] == .number(2))

        store.delete(id)
        #expect(store.entries.map(\.name).contains("Soft 2") == false)
        #expect(store.entries.count == 4)
        #expect(store.isCustom)
    }

    @Test("What was saved is there when the panel is next declared")
    func savedVariantsAreKept() {
        let fixture = Fixture()
        defer { fixture.forget() }
        fixture.tiles.count = 4
        fixture.model.touch()
        fixture.store.save()

        // Another launch: a model of its own, the same panel.
        let later = PanelModel()
        fixture.tiles.show("Plain")
        later.show(PanelSpec(title: fixture.title, nodes: fixture.nodes(variants: ["Plain", "Soft", "Loud"])))
        #expect(later.variants.entries.map(\.name) == ["Plain", "Soft", "Loud", "Plain 2"])
        #expect(later.variants.entries.last?.values["Shape/Tiles"] == .number(4))
        #expect(later.variants.currentEntry?.name == "Plain")
    }

    @Test("A dial added since a variant was saved is as the design has it, and a number fits its slider")
    func aDialAddedLater() {
        let fixture = Fixture()
        defer { fixture.forget() }
        fixture.tiles.radius = 46
        fixture.model.touch()
        fixture.store.save()
        #expect(fixture.entry("Plain 2")?.values["Shape/Shadow"] == nil)

        // The next build: one more dial, and a slider that stops sooner.
        let later = PanelModel()
        fixture.tiles.show("Plain")
        later.show(PanelSpec(title: fixture.title,
                             nodes: fixture.nodes(variants: ["Plain", "Soft", "Loud"], shadow: true, maxRadius: 40)))
        let store = later.variants
        let saved = store.entries.first { $0.name == "Plain 2" }
        #expect(saved?.values["Shape/Shadow"] == .flag(false))
        #expect(saved?.values["Shape/Corner radius"] == .number(40))
        // The ones written in code are read again, over the dials there are now.
        #expect(store.entries.first { $0.name == "Soft" }?.values["Shape/Shadow"] == .flag(true))

        // The new dial counts: moving it leaves the saved variant.
        store.select(saved!.id)
        #expect(store.currentEntry?.name == "Plain 2")
        fixture.tiles.shadow = true
        later.touch()
        #expect(store.isCustom)
    }

    @Test("A variant's code cannot move a dial kept outside variants")
    func outsideStaysPut() {
        let fixture = Fixture(variants: ["Plain", "Shout"])
        defer { fixture.forget() }
        #expect(fixture.tiles.letters == "Aa")
        fixture.store.select(fixture.entry("Shout")!.id)
        #expect(fixture.tiles.radius == 6)
        #expect(fixture.tiles.letters == "Aa")
    }

    @Test("Pages borrowed from another panel bring no variants and stay outside this panel's")
    func borrowedPagesAreOutside() {
        let fixture = Fixture()
        defer { fixture.forget() }
        let app = Tiles()
        var shared = TuneVariant("Elsewhere") { app.radius = 0 }._tuneNodes
        shared += TunePage("App") {
            TuneSlider("Scale", value: Binding(get: { app.radius }, set: { app.radius = $0 }),
                       in: 0...48, step: 1, default: 24)
        }._tuneNodes

        let model = PanelModel()
        model.show(PanelSpec(title: fixture.title,
                             nodes: fixture.nodes(variants: ["Plain", "Soft"]) + shared.compactMap(\.outsideVariants)))
        let store = model.variants
        #expect(store.entries.map(\.name) == ["Plain", "Soft"])
        #expect(model.panel.pages.map(\.title) == ["Variants", "Shape", "Letters", "App"])
        #expect(store.entries.allSatisfy { $0.values["App/Scale"] == nil })

        // Moving it is no change to a variant, and picking one leaves it.
        app.radius = 40
        model.touch()
        #expect(!store.isCustom)
        store.select(store.entries[1].id)
        #expect(fixture.tiles.radius == 44)
        #expect(app.radius == 40)
    }

    @Test("The dial's dot is for the panel that would open, not the last one shown")
    func theDotBelongsToItsPanel() {
        let fixture = Fixture()
        defer { fixture.forget() }
        fixture.tiles.radius = 30
        fixture.model.touch()
        #expect(fixture.store.hasUnsaved)
        fixture.store.setInFront(false)
        #expect(!fixture.store.hasUnsaved)
        fixture.store.setInFront(true)
        #expect(fixture.store.hasUnsaved)
    }

    @Test("A value is written as plain JSON and read back as what it was")
    func valuesAsJSON() throws {
        let values: VariantValues = ["a": .number(12.5), "b": .flag(true), "c": .text("Bold"), "d": .number(1)]
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try encoder.encode(values)
        #expect(String(data: data, encoding: .utf8) == #"{"a":12.5,"b":true,"c":"Bold","d":1}"#)
        #expect(try JSONDecoder().decode(VariantValues.self, from: data) == values)
        #expect(VariantValue.number(0.30000000001).matches(.number(0.3)))
        #expect(!VariantValue.number(1).matches(.flag(true)))
    }

    @Test("In a panel with variants a slider's designed value is the variant's")
    func sliderFollowsTheVariant() {
        let fixture = Fixture()
        defer { fixture.forget() }
        fixture.store.select(fixture.entry("Soft")!.id)
        #expect(fixture.store.reference(for: fixture.control("Corner radius")) == .number(44))
        // Kept outside: it has its own default and no other.
        #expect(fixture.store.reference(for: fixture.control("Letters")) == nil)
    }
}
