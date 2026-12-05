//
//  PanelModel.swift
//  FineTune
//
//  What the panel's views watch: the description being shown, which tab
//  is open, which sections are folded, and how much of the panel is
//  hidden below the screen.
//

import SwiftUI
import Combine
import UIKit

@MainActor
final class PanelModel: ObservableObject {
    @Published private(set) var panel = PanelSpec.empty
    @Published var selectedPage = 0
    @Published private(set) var collapsed: Set<String> = []
    /// Room to leave under the last row: the part of the panel below the
    /// screen's edge, plus the home indicator.
    @Published var bottomInset: CGFloat = 34
    /// Bumped whenever a value may have changed, so every row draws
    /// again.
    @Published private(set) var revision = 0
    /// What each control is set to, by the control's id.
    ///
    /// Rows draw from this, not from their bindings. A `Binding` read
    /// while SwiftUI is updating views answers with the value it held
    /// when it was made, so a row reading its own binding shows what the
    /// value was when the panel was declared: right only if the screen
    /// that declared the panel happens to redraw after every change.
    /// These are read between updates, where a binding answers with the
    /// truth.
    @Published private(set) var values: [String: Double] = [:]
    /// What to say when the panel has no pages: an ambient panel with
    /// nothing on screen to tune.
    @Published var emptyTitle = "Nothing to tune here"
    @Published var emptyMessage = "Dials appear when something that declares them is on screen."

    /// The panel's variants: the ones written in code, the ones saved
    /// while tuning, and which dials have moved since.
    let variants = VariantStore()
    /// Where the panel's visible foot is, live, for what is pinned to it.
    let floor = PanelFloor()

    init() { variants.model = self }

    /// A model already showing a description, for rows drawn outside a
    /// panel.
    init(showing spec: PanelSpec) {
        panel = spec
        variants.model = self
        readValues()
    }

    /// Tab and folded sections, remembered per panel title for the
    /// session.
    private var memory: [String: (page: Int, collapsed: Set<String>)] = [:]

    var page: PageSpec? {
        guard panel.pages.indices.contains(selectedPage) else { return panel.pages.first }
        return panel.pages[selectedPage]
    }

    /// Shows a description. A different panel restores its own tab.
    func show(_ spec: PanelSpec, initialPage: Int? = nil) {
        var selected = selectedPage
        if spec.title != panel.title {
            remember()
            let remembered = memory[spec.title]
            selected = initialPage ?? remembered?.page ?? 0
            collapsed = remembered?.collapsed ?? []
        } else if let open = page?.id, let index = spec.pages.firstIndex(where: { $0.id == open }) {
            // The same panel with its pages changed (an ambient panel,
            // as things come on screen and leave it): the open tab is
            // the page it was, wherever that page now stands.
            selected = index
        }
        if !spec.pages.indices.contains(selected) {
            selected = max(0, min(selected, spec.pages.count - 1))
        }
        panel = spec
        if selected != selectedPage { selectedPage = selected }
        variants.adopt(spec)
        readValues()
        revision &+= 1
    }

    func remember() {
        guard !panel.title.isEmpty else { return }
        memory[panel.title] = (selectedPage, collapsed)
    }

    /// Something may have changed a value (a row wrote one, an action
    /// ran, a setting moved): read them all again. Call it from an
    /// action or a callback, never from a view's body.
    func touch() {
        readValues()
        variants.refresh()
        revision &+= 1
    }

    private func readValues() {
        var read: [String: Double] = [:]
        for page in panel.pages {
            for section in page.sections {
                for control in section.controls {
                    read[control.id] = control.currentValue
                }
            }
        }
        if read != values { values = read }
    }

    func isCollapsed(_ section: SectionSpec) -> Bool {
        collapsed.contains(section.id)
    }

    func toggle(_ section: SectionSpec) {
        if collapsed.contains(section.id) {
            collapsed.remove(section.id)
        } else {
            collapsed.insert(section.id)
        }
    }
}

/// How much of the panel is below the screen's edge right now, plus the
/// room the home indicator needs. `PanelModel.bottomInset` is held at
/// its smallest while the panel is dragged, so rows stay reachable;
/// this one follows the panel, so a row of buttons pinned to its foot
/// stays on screen at every height.
@MainActor
final class PanelFloor: ObservableObject {
    @Published var inset: CGFloat = 34
}

// MARK: - Haptics

@MainActor
enum Haptics {
    private static let selection = UISelectionFeedbackGenerator()
    private static let soft = UIImpactFeedbackGenerator(style: .soft)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)

    private static var isOn: Bool { FineTuneSettings.shared.haptics }

    /// A step: a slider crossing a stop, a choice moving on.
    static func tick() {
        guard isOn else { return }
        selection.selectionChanged()
    }

    /// A commit: a switch flipping, a button landing.
    static func tap() {
        guard isOn else { return }
        soft.impactOccurred(intensity: 0.7)
    }

    /// An end stop: a slider reaching its bound, the designed value.
    static func stop() {
        guard isOn else { return }
        rigid.impactOccurred(intensity: 0.6)
    }

    static func prepare() {
        guard isOn else { return }
        selection.prepare()
    }
}
