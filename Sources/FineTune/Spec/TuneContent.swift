//
//  TuneContent.swift
//  FineTune
//
//  What a panel is made of. A panel is described as data: pages hold
//  sections, sections hold controls, and every control is one of the
//  kit's presets. Nothing here draws; the panel decides how each preset
//  looks, so the same description renders in every look and density.
//

import SwiftUI

/// Anything that can be written inside a FineTune panel: a page, a
/// section, or one of the preset controls.
public protocol TuneContent {
    var _tuneNodes: [TuneNode] { get }
}

/// One entry in a panel's description. Built by the preset types; there
/// is nothing to construct by hand.
public struct TuneNode: TuneContent {
    enum Storage {
        case page(id: String?, title: String, symbol: String?, children: [TuneNode])
        case section(title: String?, footer: String?, children: [TuneNode])
        case control(ControlSpec)
        case variant(VariantSpec)
    }

    let storage: Storage

    public var _tuneNodes: [TuneNode] { [self] }
}

extension Array: TuneContent where Element == TuneNode {
    public var _tuneNodes: [TuneNode] { self }
}

/// Collects pages, sections and controls. `if`, `switch` and `for` work.
@resultBuilder
public enum TuneBuilder {
    public static func buildExpression<Content: TuneContent>(_ content: Content) -> [TuneNode] {
        content._tuneNodes
    }

    public static func buildBlock(_ parts: [TuneNode]...) -> [TuneNode] {
        parts.flatMap { $0 }
    }

    public static func buildOptional(_ part: [TuneNode]?) -> [TuneNode] {
        part ?? []
    }

    public static func buildEither(first part: [TuneNode]) -> [TuneNode] {
        part
    }

    public static func buildEither(second part: [TuneNode]) -> [TuneNode] {
        part
    }

    public static func buildArray(_ parts: [[TuneNode]]) -> [TuneNode] {
        parts.flatMap { $0 }
    }

    public static func buildLimitedAvailability(_ part: [TuneNode]) -> [TuneNode] {
        part
    }
}

// MARK: - Pages and sections

/// One tab of a panel. Pages are how a long list of dials stays short:
/// each tab should fit without much scrolling.
public struct TunePage: TuneContent {
    let id: String?
    let title: String
    let symbol: String?
    let children: [TuneNode]

    /// - Parameters:
    ///   - title: The tab's name. One word where possible.
    ///   - id: A name for the page that stays the same while the pages
    ///     around it come and go. Give one to every page of a panel
    ///     whose pages change while it is open (an ambient panel): the
    ///     open tab then follows the page, not its position. Left out,
    ///     a page is known by its position.
    ///   - systemImage: An optional SF Symbol shown before the title.
    public init(_ title: String, id: String? = nil, systemImage: String? = nil,
                @TuneBuilder content: () -> [TuneNode]) {
        self.id = id
        self.title = title
        self.symbol = systemImage
        self.children = content()
    }

    public var _tuneNodes: [TuneNode] {
        [TuneNode(storage: .page(id: id, title: title, symbol: symbol, children: children))]
    }
}

/// A titled group of controls inside a page. The title collapses the
/// group when tapped.
public struct TuneSection: TuneContent {
    let title: String?
    let footer: String?
    let children: [TuneNode]

    /// - Parameters:
    ///   - title: The group's name, sentence case. Leave it out for a
    ///     page with a single group.
    ///   - footer: An optional line of explanation under the group.
    public init(_ title: String? = nil, footer: String? = nil, @TuneBuilder content: () -> [TuneNode]) {
        self.title = title
        self.footer = footer
        self.children = content()
    }

    public var _tuneNodes: [TuneNode] {
        [TuneNode(storage: .section(title: title, footer: footer, children: children))]
    }
}

extension TuneNode {
    /// The node as it stands in a panel that is not its own (the pages
    /// of the app's panel after a screen's): its dials out of that
    /// panel's variants, and no variants of its own.
    var outsideVariants: TuneNode? {
        switch storage {
        case .variant:
            return nil
        case var .control(control):
            control.inVariants = false
            return TuneNode(storage: .control(control))
        case let .section(title, footer, children):
            return TuneNode(storage: .section(title: title, footer: footer,
                                              children: children.compactMap(\.outsideVariants)))
        case let .page(id, title, symbol, children):
            return TuneNode(storage: .page(id: id, title: title, symbol: symbol,
                                           children: children.compactMap(\.outsideVariants)))
        }
    }
}

// MARK: - Variants

/// A named setting of every dial in the panel, written in code: a
/// direction worth keeping, to step between and compare.
///
///     TuneVariant("Compact") { style = .compact }
///     TuneVariant("Roomy") { style = .roomy }
///
/// Written beside the pages. The first one is the design. A panel with
/// at least one gets a Variants tab, where these stand first and the
/// ones saved while tuning follow.
public struct TuneVariant: TuneContent {
    let spec: VariantSpec

    /// - Parameters:
    ///   - name: One or two plain words. Never a value or a verdict.
    ///   - apply: Sets every dial the variant is about.
    public init(_ name: String, apply: @escaping @MainActor () -> Void) {
        spec = VariantSpec(name: name, apply: apply)
    }

    public var _tuneNodes: [TuneNode] { [TuneNode(storage: .variant(spec))] }
}

struct VariantSpec {
    var name: String
    var apply: @MainActor () -> Void
}

// MARK: - The resolved panel

/// A panel as the views read it: pages of sections of controls, with
/// loose content gathered into implied pages and sections.
struct PanelSpec {
    var title: String
    var pages: [PageSpec]
    /// The variants written in code, in the order written.
    var variants: [VariantSpec] = []

    static let empty = PanelSpec(title: "", pages: [])
}

struct PageSpec: Identifiable {
    var id: String
    /// The id the page was given, if it was given one.
    var key: String?
    var title: String
    var symbol: String?
    var sections: [SectionSpec]
    /// The page that lists the variants: it has no sections.
    var isVariants = false
}

extension PageSpec {
    static let variantsID = "variants"
}

struct SectionSpec: Identifiable {
    var id: String
    var title: String?
    var footer: String?
    var controls: [ControlSpec]
}

extension PanelSpec {
    /// Sorts a flat description into pages, sections and controls.
    ///
    /// Controls and sections written outside a page are gathered into a
    /// page named after the panel; controls written outside a section
    /// into an untitled one. Nesting deeper than page, section, control
    /// is flattened.
    init(title: String, nodes: [TuneNode]) {
        var pages: [PageSpec] = []
        var loose: [TuneNode] = []
        var variants: [VariantSpec] = []

        func flushLoose() {
            guard !loose.isEmpty else { return }
            pages.append(Self.page(key: nil, title: title, symbol: nil, children: loose, index: pages.count))
            loose = []
        }

        for node in nodes {
            switch node.storage {
            case let .page(key, pageTitle, symbol, children):
                flushLoose()
                // Two pages given the same id: the second is known by
                // its position, so ids stay unique.
                let free = key.flatMap { key in pages.contains { $0.key == key } ? nil : key }
                pages.append(Self.page(key: free, title: pageTitle, symbol: symbol, children: children,
                                       index: pages.count))
            case .section, .control:
                loose.append(node)
            case let .variant(variant):
                if !variants.contains(where: { $0.name == variant.name }) { variants.append(variant) }
            }
        }
        flushLoose()

        // Variants come first: the tab you land on.
        if !variants.isEmpty, !pages.isEmpty {
            pages.insert(PageSpec(id: PageSpec.variantsID, key: "variants", title: "Variants",
                                  symbol: "square.stack", sections: [], isVariants: true), at: 0)
        }

        self.title = title
        self.pages = pages
        self.variants = pages.isEmpty ? [] : variants
    }

    private static func page(key: String?, title: String, symbol: String?, children: [TuneNode],
                             index: Int) -> PageSpec {
        // A page with an id of its own keeps it wherever it stands, and
        // so do its sections and controls: their values, and which
        // sections are folded, follow the page.
        let pageID = key.map { "p:\($0)" } ?? "p\(index)"
        var sections: [SectionSpec] = []
        var loose: [ControlSpec] = []

        func flushLoose() {
            guard !loose.isEmpty else { return }
            sections.append(section(title: nil, footer: nil, controls: loose, pageID: pageID, pageTitle: title,
                                    index: sections.count))
            loose = []
        }

        func walk(_ nodes: [TuneNode]) {
            for node in nodes {
                switch node.storage {
                case let .page(_, _, _, children):
                    walk(children)
                case let .section(sectionTitle, footer, children):
                    flushLoose()
                    sections.append(section(title: sectionTitle, footer: footer, controls: controls(in: children),
                                            pageID: pageID, pageTitle: title, index: sections.count))
                case let .control(control):
                    loose.append(control)
                case .variant:
                    break
                }
            }
        }

        walk(children)
        flushLoose()
        return PageSpec(id: pageID, key: key, title: title, symbol: symbol, sections: sections)
    }

    private static func controls(in nodes: [TuneNode]) -> [ControlSpec] {
        nodes.flatMap { node -> [ControlSpec] in
            switch node.storage {
            case let .control(control): [control]
            case let .section(_, _, children), let .page(_, _, _, children): controls(in: children)
            case .variant: []
            }
        }
    }

    private static func section(title: String?, footer: String?, controls: [ControlSpec],
                                pageID: String, pageTitle: String, index: Int) -> SectionSpec {
        let sectionID = "\(pageID).s\(index)"
        let identified = controls.enumerated().map { offset, control -> ControlSpec in
            var control = control
            control.id = "\(sectionID).c\(offset).\(control.label)"
            // What a variant knows the dial by: readable, and the same
            // wherever the dial stands in its section.
            control.key = [pageTitle, title, control.label].compactMap { $0 }.joined(separator: "/")
            return control
        }
        return SectionSpec(id: sectionID, title: title, footer: footer, controls: identified)
    }
}
