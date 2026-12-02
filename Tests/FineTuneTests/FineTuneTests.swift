import SwiftUI
import Testing
import UIKit
@testable import FineTune

// MARK: - Geometry

@Suite("Geometry")
struct GeometryTests {
    /// An iPhone 17 Pro.
    let geometry = TuneGeometry(screen: CGSize(width: 402, height: 874), safeTop: 62)

    @Test("Closed, the app is full size and untouched")
    func closedIsIdentity() {
        let preview = geometry.preview(top: geometry.closedTop)
        #expect(preview.scale == 1)
        #expect(preview.frame == CGRect(x: 0, y: 0, width: 402, height: 874))
    }

    @Test("Asked to stay full size, the app does not move wherever the panel is")
    func fullSizeStaysPut() {
        var full = geometry
        full.appSize = .full
        let screen = CGRect(x: 0, y: 0, width: 402, height: 874)
        for top in [full.closedTop, full.lowestTop + 40, full.top(.compact), full.top(.regular), full.top(.tall)] {
            let preview = full.preview(top: top)
            #expect(preview.scale == 1)
            #expect(preview.frame == screen)
        }
        // The panel itself rests where it always did.
        for detent in FineTuneDetent.allCases {
            #expect(full.top(detent) == geometry.top(detent))
        }
    }

    @Test("At every detent the app sits between the island and the panel")
    func fitsAboveThePanel() {
        for detent in FineTuneDetent.allCases {
            let top = geometry.top(detent)
            let preview = geometry.preview(top: top)
            #expect(abs(preview.frame.minY - geometry.previewTop) < 0.001)
            #expect(abs(preview.frame.maxY - (top - geometry.gap)) < 0.001)
            #expect(abs(preview.frame.midX - 201) < 0.001)
            #expect(preview.scale > 0.25 && preview.scale < 1)
        }
    }

    @Test("The regular detent matches the reference frame: a preview a little under half size")
    func regularMatchesTheReference() {
        let preview = geometry.preview(top: geometry.top(.regular))
        #expect(preview.scale > 0.44 && preview.scale < 0.50)
    }

    @Test("The app never jumps where the closing zone meets the lowest detent")
    func continuousAtTheSeam() {
        let below = geometry.preview(top: geometry.lowestTop + 0.01)
        let above = geometry.preview(top: geometry.lowestTop - 0.01)
        #expect(abs(below.scale - above.scale) < 0.001)
        #expect(abs(below.frame.minY - above.frame.minY) < 0.1)
    }

    @Test("A taller panel means a smaller app")
    func tallerPanelSmallerPreview() {
        let scales = [FineTuneDetent.compact, .regular, .tall].map { geometry.preview(top: geometry.top($0)).scale }
        #expect(scales[0] > scales[1] && scales[1] > scales[2])
    }

    @Test("A point of the full screen lands inside the preview")
    func mapsPoints() {
        let preview = geometry.preview(top: geometry.top(.regular))
        #expect(preview.map(.zero) == preview.frame.origin)
        let corner = preview.map(CGPoint(x: 402, y: 874))
        #expect(abs(corner.x - preview.frame.maxX) < 0.001)
        #expect(abs(corner.y - preview.frame.maxY) < 0.001)
    }

    @Test("Let go near a detent, the panel settles on it")
    func settlesOnNearestDetent() {
        #expect(geometry.target(top: geometry.top(.regular) + 12, velocity: 0) == .detent(.regular))
        #expect(geometry.target(top: geometry.top(.tall) - 30, velocity: 0) == .detent(.tall))
    }

    @Test("A flick carries the panel to the next detent")
    func flickCarries() {
        #expect(geometry.target(top: geometry.top(.regular), velocity: -900) == .detent(.tall))
        #expect(geometry.target(top: geometry.top(.regular), velocity: 700) == .detent(.compact))
    }

    @Test("Dragged well into the closing zone, or thrown down, it closes")
    func closes() {
        #expect(geometry.target(top: geometry.lowestTop + 200, velocity: 0) == .dismiss)
        #expect(geometry.target(top: geometry.lowestTop, velocity: 1800) == .dismiss)
        #expect(geometry.target(top: geometry.lowestTop + 20, velocity: 0) == .detent(.compact))
    }

    @Test("Pulled past the tallest detent, the panel resists")
    func rubberBands() {
        let pulled = geometry.rubberBanded(geometry.highestTop - 200)
        #expect(pulled < geometry.highestTop)
        #expect(pulled > geometry.highestTop - 48)
        #expect(geometry.rubberBanded(geometry.highestTop + 10) == geometry.highestTop + 10)
    }

    @Test("On a phone without an island the app still clears the status bar")
    func smallStatusBar() {
        let small = TuneGeometry(screen: CGSize(width: 375, height: 667), safeTop: 20)
        #expect(small.previewTop == 24)
    }
}

// MARK: - Panel description

@Suite("Panel description")
struct PanelSpecTests {
    @State private var number = 4.0

    private func spec(@TuneBuilder _ content: () -> [TuneNode]) -> PanelSpec {
        PanelSpec(title: "Card", nodes: content())
    }

    @Test("Pages, sections and controls keep their order")
    func keepsOrder() {
        let spec = spec {
            TunePage("Layout") {
                TuneSection("Size") {
                    TuneToggle("Shadow", isOn: .constant(true))
                    TuneNote("Applies to cards only.")
                }
                TuneSection("Spacing") {
                    TuneToggle("Dividers", isOn: .constant(false))
                }
            }
            TunePage("Motion", systemImage: "wand.and.stars") {
                TuneAction("Replay") {}
            }
        }
        #expect(spec.pages.map(\.title) == ["Layout", "Motion"])
        #expect(spec.pages[0].sections.map(\.title) == ["Size", "Spacing"])
        #expect(spec.pages[0].sections[0].controls.map(\.label) == ["Shadow", "Applies to cards only."])
        #expect(spec.pages[1].symbol == "wand.and.stars")
        #expect(spec.pages[1].sections.count == 1)
        #expect(spec.pages[1].sections[0].title == nil)
    }

    @Test("Loose controls become one page named after the panel")
    func gathersLooseControls() {
        let spec = spec {
            TuneToggle("Shadow", isOn: .constant(true))
            TuneToggle("Dividers", isOn: .constant(true))
        }
        #expect(spec.pages.count == 1)
        #expect(spec.pages[0].title == "Card")
        #expect(spec.pages[0].sections[0].controls.count == 2)
    }

    @Test("Loose controls between sections keep their place")
    func looseControlsBetweenSections() {
        let spec = spec {
            TunePage("Layout") {
                TuneToggle("One", isOn: .constant(true))
                TuneSection("Named") { TuneToggle("Two", isOn: .constant(true)) }
                TuneToggle("Three", isOn: .constant(true))
            }
        }
        let sections = spec.pages[0].sections
        #expect(sections.map(\.title) == [nil, "Named", nil])
        #expect(sections.flatMap(\.controls).map(\.label) == ["One", "Two", "Three"])
    }

    @Test("Conditions and loops are allowed")
    func conditionsAndLoops() {
        let showsExtra = false
        let spec = spec {
            if showsExtra {
                TuneToggle("Extra", isOn: .constant(true))
            }
            for index in 1...3 {
                TuneToggle("Row \(index)", isOn: .constant(true))
            }
        }
        #expect(spec.pages[0].sections[0].controls.map(\.label) == ["Row 1", "Row 2", "Row 3"])
    }

    @Test("Every control gets its own identity, even with a repeated label")
    func uniqueIDs() {
        let spec = spec {
            TuneSection("A") { TuneToggle("Shadow", isOn: .constant(true)) }
            TuneSection("B") { TuneToggle("Shadow", isOn: .constant(true)) }
        }
        let ids = spec.pages[0].sections.flatMap(\.controls).map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test("A disabled control is marked")
    func disabled() {
        let spec = spec {
            TuneToggle("Shadow", isOn: .constant(true)).disabled()
            TuneToggle("Dividers", isOn: .constant(true)).disabled(false)
        }
        #expect(spec.pages[0].sections[0].controls.map(\.isEnabled) == [false, true])
    }
}

// MARK: - Controls

private enum Weight: String, CaseIterable {
    case regular, medium, semibold, bold
}

private enum Opening: CaseIterable {
    case fullScreen, zoomsFromTheRow, sheet
}

@Suite("Controls")
struct ControlTests {
    @Test("Numbers are written to the step's precision")
    func decimals() {
        #expect(TuneNumberFormat.inferredDecimals(step: 1, range: 0...40) == 0)
        #expect(TuneNumberFormat.inferredDecimals(step: 2, range: 44...64) == 0)
        #expect(TuneNumberFormat.inferredDecimals(step: 0.5, range: 0...4) == 1)
        #expect(TuneNumberFormat.inferredDecimals(step: 0.05, range: 0...1) == 2)
        #expect(TuneNumberFormat.inferredDecimals(step: nil, range: 0...300) == 0)
        #expect(TuneNumberFormat.inferredDecimals(step: nil, range: 0...20) == 1)
        #expect(TuneNumberFormat.inferredDecimals(step: nil, range: 0...1) == 2)
    }

    @Test("Units read the way a designer writes them")
    func units() {
        func format(_ unit: TuneUnit, _ step: Double?) -> TuneNumberFormat {
            TuneNumberFormat(unit: unit, decimals: nil, step: step, range: 0...100)
        }
        #expect(format(.none, 1).string(24) == "24")
        #expect(format(.points, 1).string(24) == "24\u{2009}pt")
        #expect(format(.seconds, 0.05).string(0.35) == "0.35\u{2009}s")
        #expect(format(.multiplier, 0.05).string(1.25) == "1.25×")
        #expect(format(.degrees, 1).string(45) == "45°")
        #expect(format(.percent, 0.01).string(0.6) == "60%")
        #expect(format(.none, 0.1).string(-0.04) == "0.0")
    }

    @Test("Values snap to the step and stay in range")
    func snapping() {
        #expect(47.3.snapped(to: 2, in: 44...64) == 48)
        #expect(99.0.snapped(to: 2, in: 44...64) == 64)
        #expect(0.0.snapped(to: 2, in: 44...64) == 44)
        #expect(0.333.snapped(to: nil, in: 0...1) == 0.333)
        #expect(abs(0.33.snapped(to: 0.05, in: 0...1) - 0.35) < 1e-9)
    }

    @Test("A slider writes through to its binding in the binding's own type")
    func sliderBinding() {
        var stored: CGFloat = 20
        let binding = Binding<CGFloat>(get: { stored }, set: { stored = $0 })
        let slider = TuneSlider("Corner radius", value: binding, in: 8...28, step: 2, default: 20, unit: .points)
        guard case let .slider(spec) = slider._storage.spec.kind else {
            Issue.record("not a slider")
            return
        }
        spec.value.wrappedValue = 24
        #expect(stored == 24)
        #expect(spec.range == 8...28)
        #expect(spec.defaultValue == 20)
        #expect(spec.format.string(24) == "24\u{2009}pt")
    }

    @Test("A stepper on a whole number stays whole")
    func stepperBinding() {
        var rows = 2
        let stepper = TuneStepper("Rows", value: Binding(get: { rows }, set: { rows = $0 }), in: 1...3)
        guard case let .stepper(spec) = stepper._storage.spec.kind else {
            Issue.record("not a stepper")
            return
        }
        spec.value.wrappedValue = 3
        #expect(rows == 3)
        #expect(spec.format.string(3) == "3")
    }

    @Test("A choice maps options to positions both ways")
    func choiceBinding() {
        var weight = Weight.medium
        let choice = TuneChoice("Value weight", selection: Binding(get: { weight }, set: { weight = $0 }))
        guard case let .choice(spec) = choice._storage.spec.kind else {
            Issue.record("not a choice")
            return
        }
        #expect(spec.titles == ["Regular", "Medium", "Semibold", "Bold"])
        #expect(spec.selection.wrappedValue == 1)
        spec.selection.wrappedValue = 3
        #expect(weight == .bold)
        spec.selection.wrappedValue = 9
        #expect(weight == .bold)
    }

    @Test("Case names become sentence case")
    func humanizedTitles() {
        #expect(TuneChoice.humanized("edgeToEdge") == "Edge to edge")
        #expect(TuneChoice.humanized("nativeForm") == "Native form")
        #expect(TuneChoice.humanized("off") == "Off")
        let choice = TuneChoice("Opens", selection: .constant(Opening.sheet))
        guard case let .choice(spec) = choice._storage.spec.kind else { return }
        #expect(spec.titles == ["Full screen", "Zooms from the row", "Sheet"])
    }

    @Test("The automatic layout: segments only when they fit, a menu when the list is long")
    func automaticChoiceStyle() {
        func style(_ label: String, _ titles: [String], swatches: [Color]? = nil) -> TuneChoiceStyle {
            ChoiceSpec(titles: titles, swatches: swatches, selection: .constant(0), style: .automatic)
                .resolvedStyle(label: label)
        }
        #expect(style("Page", ["Grey", "White"]) == .segmented)
        #expect(style("Dividers", ["Inset", "Edge to edge", "None"]) == .cycle)
        #expect(style("Value weight", ["Regular", "Medium", "Semibold", "Bold"]) == .cycle)
        #expect(style("Example", ["One", "Two", "Three", "Four", "Five", "Six", "Seven"]) == .menu)
        #expect(style("Tint", ["Ink", "Green"], swatches: [.black, .green]) == .swatches)
        let explicit = ChoiceSpec(titles: ["A", "B"], swatches: nil, selection: .constant(0), style: .menu)
        #expect(explicit.resolvedStyle(label: "Mode") == .menu)
    }
}

// MARK: - Panel model

@MainActor
@Suite("Panel model")
struct PanelModelTests {
    /// Storage SwiftUI knows nothing about, like FineTune's own settings.
    final class Store {
        var size = 12.0
        var isOn = false
        var mode = "b"
    }

    @Test("Rows are given the value as it is now, not as it was when the panel was declared")
    func valuesAreReadAfterEveryChange() {
        let store = Store()
        let nodes: [TuneNode] = TuneBuilder.buildBlock(
            TuneSlider("Size", value: Binding(get: { store.size }, set: { store.size = $0 }), in: 0...40)._tuneNodes,
            TuneToggle("On", isOn: Binding(get: { store.isOn }, set: { store.isOn = $0 }))._tuneNodes,
            TuneChoice("Mode", selection: Binding(get: { store.mode }, set: { store.mode = $0 }),
                       options: ["a", "b", "c"]) { $0.uppercased() }._tuneNodes
        )
        let model = PanelModel()
        model.show(PanelSpec(title: "Test", nodes: nodes))

        let controls = model.panel.pages[0].sections[0].controls
        #expect(model.values[controls[0].id] == 12)
        #expect(model.values[controls[1].id] == 0)
        #expect(model.values[controls[2].id] == 1)

        // Changed behind the panel's back, then the panel is told.
        store.size = 30
        store.isOn = true
        store.mode = "c"
        model.touch()
        #expect(model.values[controls[0].id] == 30)
        #expect(model.values[controls[1].id] == 1)
        #expect(model.values[controls[2].id] == 2)
    }

    @Test("A model made for rows drawn in place has its values from the start")
    func aSpecimensModelStartsRead() {
        let store = Store()
        let nodes = TuneSlider("Size", value: Binding(get: { store.size }, set: { store.size = $0 }), in: 0...40)._tuneNodes
        let model = PanelModel(showing: PanelSpec(title: "Specimen", nodes: nodes))
        let control = model.panel.pages[0].sections[0].controls[0]
        #expect(model.values[control.id] == 12)
    }

    @Test("Controls that hold no value have none")
    func actionsHaveNoValue() {
        let nodes: [TuneNode] = TuneBuilder.buildBlock(
            TuneAction("Reset") {}._tuneNodes,
            TuneNote("A note")._tuneNodes
        )
        let model = PanelModel()
        model.show(PanelSpec(title: "Test", nodes: nodes))
        #expect(model.values.isEmpty)
    }
}

// MARK: - Settings

@Suite("Settings")
@MainActor
struct SettingsTests {
    @Test("Options hold between launches and reset to the reference design")
    func persists() throws {
        let name = "FineTuneTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        let settings = FineTuneSettings(defaults: defaults)
        #expect(settings.look == .dark)
        #expect(settings.openGesture == .threeFingerTap)
        settings.look = .light
        settings.density = .roomy
        settings.haptics = false

        let reloaded = FineTuneSettings(defaults: defaults)
        #expect(reloaded.look == .light)
        #expect(reloaded.density == .roomy)
        #expect(reloaded.haptics == false)

        reloaded.reset()
        #expect(FineTuneSettings(defaults: defaults).look == .dark)
    }

    @Test("A stored colour scheme this build does not have falls back to the default")
    func unknownLookFallsBack() throws {
        let name = "FineTuneTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        #expect(FineTuneLook.allCases == [.light, .dark])
        defaults.set("midnight", forKey: "FineTune.look")
        #expect(FineTuneSettings(defaults: defaults).look == .dark)
        defaults.set("light", forKey: "FineTune.look")
        #expect(FineTuneSettings(defaults: defaults).look == .light)
    }

    @Test("The app's size and the panel's height last while the app runs, and each launch starts from the design")
    func sizeAndHeightLastForTheLaunch() throws {
        let name = "FineTuneTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        let settings = FineTuneSettings(defaults: defaults, launchArguments: [:])
        #expect(settings.appSize == .lifted)
        #expect(settings.detent == .regular)

        // Changed, they stay changed: nothing puts them back while the app runs.
        settings.appSize = .full
        settings.detent = .tall
        settings.look = .light
        #expect(settings.appSize == .full)
        #expect(settings.detent == .tall)

        // The next launch starts from the design: neither was stored.
        let relaunched = FineTuneSettings(defaults: defaults, launchArguments: [:])
        #expect(relaunched.appSize == .lifted)
        #expect(relaunched.detent == .regular)
        #expect(relaunched.look == .light, "the design options are still stored")
        #expect(defaults.object(forKey: "FineTune.appSize") == nil)
        #expect(defaults.object(forKey: "FineTune.detent") == nil)

        // A value an earlier version stored is left unread.
        defaults.set("full", forKey: "FineTune.appSize")
        defaults.set("tall", forKey: "FineTune.detent")
        let upgraded = FineTuneSettings(defaults: defaults, launchArguments: [:])
        #expect(upgraded.appSize == .lifted)
        #expect(upgraded.detent == .regular)

        // Resetting the panel puts them back at once.
        settings.reset()
        #expect(settings.appSize == .lifted)
        #expect(settings.detent == .regular)
    }

    @Test("A launch argument sets the size and the height a launch starts with, for a screenshot")
    func launchArgumentsSetTheStart() throws {
        let name = "FineTuneTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        let settings = FineTuneSettings(defaults: defaults,
                                        launchArguments: ["FineTune.appSize": "full", "FineTune.detent": "tall"])
        #expect(settings.appSize == .full)
        #expect(settings.detent == .tall)

        // A value that names nothing falls back to the design.
        let unknown = FineTuneSettings(defaults: defaults,
                                       launchArguments: ["FineTune.appSize": "huge", "FineTune.detent": "medium"])
        #expect(unknown.appSize == .lifted)
        #expect(unknown.detent == .regular)

        #expect(FineTuneAppSize.allCases.map(\.rawValue) == ["lifted", "full"])
        #expect(FineTuneAppSize.full.title == "Full screen")
    }

    @Test("The dial ships inside the package, as a template drawn from vectors")
    func dialShipsWithThePackage() throws {
        let dial = try #require(UIImage(named: "Dial", in: TuneAssets.bundle, with: nil))
        // 24 pt square, like a system symbol's box, and tinted by where it sits.
        #expect(dial.size == CGSize(width: 24, height: 24))
        #expect(dial.renderingMode == .alwaysTemplate)
    }

    @Test("The expand glyph points out to its corners, and in to its middle, in the same box")
    func expandGlyph() {
        let box = CGRect(x: 0, y: 0, width: 13, height: 13)
        let out = ExpandGlyph(progress: 0).path(in: box).boundingRect
        #expect(abs(out.minX) < 0.001 && abs(out.maxX - 13) < 0.001)
        #expect(abs(out.minY) < 0.001 && abs(out.maxY - 13) < 0.001)

        let inward = ExpandGlyph(progress: 1).path(in: box).boundingRect
        #expect(box.insetBy(dx: -0.001, dy: -0.001).contains(inward))
        #expect(inward.width > 12 && inward.height > 12)

        // Half way each chevron lies flat across the diagonal. Its ends
        // swing a little outside the box as they turn, and stay well
        // inside the 36 pt disc the glyph is drawn on.
        let between = ExpandGlyph(progress: 0.5).path(in: box).boundingRect
        #expect(abs(between.midX - 6.5) < 0.001 && abs(between.midY - 6.5) < 0.001)
        #expect(abs(between.width - between.height) < 0.001)
        #expect(box.insetBy(dx: -1.5, dy: -1.5).contains(between))
    }

    @Test("Every slider style can be named on the command line and in the panel")
    func sliderStylesAreNamed() {
        #expect(FineTuneSliderStyle.allCases.map(\.rawValue) == ["fill", "grip", "line", "glass", "glassFill"])
        #expect(Set(FineTuneSliderStyle.allCases.map(\.title)).count == FineTuneSliderStyle.allCases.count)
        #expect(TuneStyle(slider: .glass).slider == .glass)
        #expect(TuneStyle(slider: .glassFill).slider == .glassFill)
    }

    @Test("Every look and density resolves to a full set of tokens")
    func tokens() {
        for look in FineTuneLook.allCases {
            for density in FineTuneDensity.allCases {
                let style = TuneStyle(look: look, density: density)
                #expect(style.rowHeight >= 44)
                #expect(style.controlHeight == style.rowHeight - 12)
                #expect(style.controlRadius <= style.rowRadius)
            }
        }
    }
}
