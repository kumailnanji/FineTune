//
//  FineTuneSettings.swift
//  FineTune
//
//  The panel's own design options: its look, how tall the rows are, how
//  the tabs and sliders are drawn, and what opens the panel. They are
//  stored in UserDefaults under `FineTune.*`, so they hold between
//  launches and can be set from launch arguments (`-FineTune.look light`).
//
//  Two things are held here and not stored: whether the app is lifted,
//  and how tall the panel is. A change to either lasts for as long as
//  the app runs, from one panel and one screen to the next. Each launch
//  starts with the app lifted and the panel at its regular height.
//
//  `TunePage.panelAppearance()` puts every one of these in a tab, so the
//  panel can be used to tune itself.
//

import SwiftUI
import Combine

/// A design option with a handful of named positions.
public protocol FineTuneOption: RawRepresentable, CaseIterable, Hashable, Sendable where RawValue == String {
    var title: String { get }
}

/// The panel's colours.
public enum FineTuneLook: String, FineTuneOption {
    /// Warm paper with ink controls, on a light ground.
    case light
    /// A graphite card on black. The reference design, and the default.
    case dark

    public var title: String {
        switch self {
        case .light: "Light"
        case .dark: "Dark"
        }
    }
}

/// How tall a row is.
public enum FineTuneDensity: String, FineTuneOption {
    /// 44 pt rows: the most dials in view.
    case compact
    /// 52 pt rows.
    case regular
    /// 60 pt rows: the easiest to hit without looking.
    case roomy

    public var title: String {
        switch self {
        case .compact: "Compact"
        case .regular: "Regular"
        case .roomy: "Roomy"
        }
    }
}

/// How the tabs across the top are drawn.
public enum FineTuneTabStyle: String, FineTuneOption {
    /// The current tab sits in a filled pill.
    case pills
    /// The current tab is underlined.
    case underline

    public var title: String {
        switch self {
        case .pills: "Pills"
        case .underline: "Underline"
        }
    }
}

/// How a slider row shows its value.
public enum FineTuneSliderStyle: String, FineTuneOption {
    /// The row fills from the left.
    case fill
    /// The fill, with a grip at its edge.
    case grip
    /// A thin line under the label, leaving the row quiet.
    case line
    /// The fill, and a lens of glass that rises under the finger while
    /// the row is held. Liquid Glass on iOS 26 and later; a frosted
    /// grip before that.
    case glass
    /// The fill, which itself turns to glass while the row is held.
    /// Liquid Glass on iOS 26 and later; frosted before that.
    case glassFill

    public var title: String {
        switch self {
        case .fill: "Fill"
        case .grip: "Fill and grip"
        case .line: "Line"
        case .glass: "Glass lens"
        case .glassFill: "Glass fill"
        }
    }
}

/// How round the rows are.
public enum FineTuneCorners: String, FineTuneOption {
    case round
    case soft
    case square

    public var title: String {
        switch self {
        case .round: "Round"
        case .soft: "Soft"
        case .square: "Square"
        }
    }
}

/// What surrounds the lifted app.
public enum FineTunePreviewFrame: String, FineTuneOption {
    /// Nothing: the app floats on the ground.
    case bare
    /// A hairline ring.
    case ring
    /// A ring and a soft shadow.
    case shadow

    public var title: String {
        switch self {
        case .bare: "Bare"
        case .ring: "Ring"
        case .shadow: "Shadow"
        }
    }
}

/// How much room the app keeps while the panel is open. The button at
/// the end of the panel's header moves between the two, and the choice
/// is kept for as long as the app runs. Each launch starts lifted.
public enum FineTuneAppSize: String, FineTuneOption {
    /// The app shrinks into a preview above the panel, all of it in
    /// view. The reference design.
    case lifted
    /// The app stays full size and the panel lies over its foot: for
    /// looking at something near the top at its real size.
    case full

    public var title: String {
        switch self {
        case .lifted: "Lifted"
        case .full: "Full screen"
        }
    }
}

/// The gesture that opens and closes the panel from anywhere in the app.
public enum FineTuneGesture: String, FineTuneOption {
    /// One tap with three fingers.
    case threeFingerTap
    /// Three quick taps with one finger. Can fire while tapping a
    /// stepper fast; prefer the three-finger tap in dense screens.
    case tripleTap
    /// No gesture: the panel opens only from `isPresented`.
    case off

    public var title: String {
        switch self {
        case .threeFingerTap: "Three-finger tap"
        case .tripleTap: "Triple tap"
        case .off: "Off"
        }
    }
}

/// How much of the screen the panel takes. Dragging the panel's top
/// edge moves between these, and the height is kept for as long as the
/// app runs. Each launch starts at `regular`.
public enum FineTuneDetent: String, FineTuneOption {
    /// About a third: the largest preview.
    case compact
    /// A little under half: the reference design.
    case regular
    /// A little over half: the most dials.
    case tall

    public var title: String {
        switch self {
        case .compact: "Compact"
        case .regular: "Regular"
        case .tall: "Tall"
        }
    }

    /// The panel's height as a share of the screen's.
    var fraction: CGFloat {
        switch self {
        case .compact: 0.33
        case .regular: 0.44
        case .tall: 0.56
        }
    }
}

/// FineTune's own settings. One instance, shared by every panel.
@MainActor
public final class FineTuneSettings: ObservableObject {
    public static let shared = FineTuneSettings()

    @Published public var look: FineTuneLook { didSet { store(look, Key.look) } }
    @Published public var density: FineTuneDensity { didSet { store(density, Key.density) } }
    @Published public var tabs: FineTuneTabStyle { didSet { store(tabs, Key.tabs) } }
    @Published public var slider: FineTuneSliderStyle { didSet { store(slider, Key.slider) } }
    @Published public var corners: FineTuneCorners { didSet { store(corners, Key.corners) } }
    @Published public var previewFrame: FineTunePreviewFrame { didSet { store(previewFrame, Key.previewFrame) } }
    @Published public var openGesture: FineTuneGesture { didSet { store(openGesture, Key.openGesture) } }
    /// Whether the app is lifted into a preview or left full size. Kept
    /// while the app runs, not stored: each launch starts lifted.
    @Published public var appSize: FineTuneAppSize
    /// The height the panel opens at. Kept while the app runs, not
    /// stored: each launch starts at `regular`.
    @Published public var detent: FineTuneDetent
    /// Ticks as a slider crosses a step, a choice changes, a switch flips.
    @Published public var haptics: Bool { didSet { defaults.set(haptics, forKey: Key.haptics) } }

    private let defaults: UserDefaults

    enum Key {
        static let look = "FineTune.look"
        static let density = "FineTune.density"
        static let tabs = "FineTune.tabs"
        static let slider = "FineTune.slider"
        static let corners = "FineTune.corners"
        static let previewFrame = "FineTune.previewFrame"
        static let openGesture = "FineTune.openGesture"
        /// Launch argument only: the app's size this launch starts with.
        static let appSize = "FineTune.appSize"
        /// Launch argument only: the height this launch starts with.
        static let detent = "FineTune.detent"
        static let haptics = "FineTune.haptics"
        /// Launch argument: open the panel as soon as one is on screen.
        static let open = "FineTune.open"
        /// Launch argument: the tab to open on, counted from zero.
        static let tab = "FineTune.tab"
    }

    /// - Parameter launchArguments: the options given on launch, read
    ///   from the process when `nil`.
    init(defaults: UserDefaults = .standard, launchArguments: [String: Any]? = nil) {
        self.defaults = defaults
        // The app's size and the panel's height start each launch from
        // the design. They are read from the launch arguments alone,
        // never from what is stored, so a launch does not begin where
        // the last one was left (or where an earlier version stored it).
        let arguments = launchArguments ?? UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
        look = Self.load(Key.look, from: defaults) ?? .dark
        density = Self.load(Key.density, from: defaults) ?? .regular
        tabs = Self.load(Key.tabs, from: defaults) ?? .pills
        slider = Self.load(Key.slider, from: defaults) ?? .fill
        corners = Self.load(Key.corners, from: defaults) ?? .round
        previewFrame = Self.load(Key.previewFrame, from: defaults) ?? .ring
        openGesture = Self.load(Key.openGesture, from: defaults) ?? .threeFingerTap
        appSize = (arguments[Key.appSize] as? String).flatMap(FineTuneAppSize.init(rawValue:)) ?? .lifted
        detent = (arguments[Key.detent] as? String).flatMap(FineTuneDetent.init(rawValue:)) ?? .regular
        haptics = defaults.object(forKey: Key.haptics) as? Bool ?? true
    }

    /// Back to the reference design.
    public func reset() {
        look = .dark
        density = .regular
        tabs = .pills
        slider = .fill
        corners = .round
        previewFrame = .ring
        openGesture = .threeFingerTap
        appSize = .lifted
        detent = .regular
        haptics = true
    }

    private static func load<Option: FineTuneOption>(_ key: String, from defaults: UserDefaults) -> Option? {
        defaults.string(forKey: key).flatMap(Option.init(rawValue:))
    }

    private func store<Option: FineTuneOption>(_ option: Option, _ key: String) {
        defaults.set(option.rawValue, forKey: key)
    }
}

// MARK: - The appearance page

extension TunePage {
    /// A ready-made tab holding FineTune's own design options. Add it as
    /// the last page of a panel while a look is still being chosen.
    @MainActor
    public static func panelAppearance(_ title: String = "Panel") -> TunePage {
        let settings = FineTuneSettings.shared

        func binding<Value>(_ keyPath: ReferenceWritableKeyPath<FineTuneSettings, Value>) -> Binding<Value> {
            Binding(get: { settings[keyPath: keyPath] }, set: { settings[keyPath: keyPath] = $0 })
        }

        // The panel's own look is not the screen's: no variant holds it.
        return TunePage(title, systemImage: "slider.horizontal.3") {
            TuneSection("Look") {
                TuneChoice("Colours", selection: binding(\.look), style: .cycle) { $0.title }.outsideVariants()
                TuneChoice("Rows", selection: binding(\.density), style: .cycle) { $0.title }.outsideVariants()
                TuneChoice("Corners", selection: binding(\.corners), style: .cycle) { $0.title }.outsideVariants()
                TuneChoice("Tabs", selection: binding(\.tabs), style: .cycle) { $0.title }.outsideVariants()
                TuneChoice("Sliders", selection: binding(\.slider), style: .cycle) { $0.title }.outsideVariants()
                TuneChoice("Around the app", selection: binding(\.previewFrame), style: .cycle) { $0.title }.outsideVariants()
            }
            TuneSection("Behaviour") {
                TuneChoice("The app", selection: binding(\.appSize), style: .cycle) { $0.title }.outsideVariants()
                TuneChoice("Opens at", selection: binding(\.detent), style: .cycle) { $0.title }.outsideVariants()
                TuneChoice("Opens with", selection: binding(\.openGesture), style: .cycle) { $0.title }.outsideVariants()
                TuneToggle("Haptics", isOn: binding(\.haptics)).outsideVariants()
                TuneAction("Reset the panel", systemImage: "arrow.counterclockwise") { settings.reset() }
            }
        }
    }
}
