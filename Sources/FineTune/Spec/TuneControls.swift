//
//  TuneControls.swift
//  FineTune
//
//  The presets. Every dial in a panel is one of these; there is no way
//  to put an arbitrary view in a row, which is what keeps panels
//  consistent whoever (or whatever) writes them.
//
//    TuneSlider    a number on a continuous range
//    TuneStepper   a small whole number, or a number moved in fixed steps
//    TuneToggle    on or off
//    TuneChoice    one of a few named options
//    TuneColor     one of a few colours
//    TuneAction    a button
//    TuneReadout   a value to watch, not change
//    TuneNote      a line of explanation
//

import SwiftUI

// MARK: - Shared

/// Storage every preset shares. Public only so the protocol can require
/// it; there is nothing in it to use.
public struct _TuneControlStorage {
    var spec: ControlSpec
}

/// A preset control. The eight presets conform; new ones are added to
/// the kit itself (see the `finetune-extend` skill), not by apps.
public protocol TuneControl: TuneContent {
    var _storage: _TuneControlStorage { get set }
}

extension TuneControl {
    public var _tuneNodes: [TuneNode] {
        [TuneNode(storage: .control(_storage.spec))]
    }

    /// Dims the control and stops it responding, for a dial that has no
    /// effect in the current setup.
    public func disabled(_ disabled: Bool = true) -> Self {
        var copy = self
        if disabled { copy._storage.spec.isEnabled = false }
        return copy
    }

    /// Keeps the dial out of variants: for what is being looked at, not
    /// what is being designed (which test picture, which sample text).
    /// A variant neither saves it nor changes it.
    public func outsideVariants() -> Self {
        var copy = self
        copy._storage.spec.inVariants = false
        return copy
    }
}

struct ControlSpec: Identifiable {
    var id = ""
    var label: String
    var kind: Kind
    var isEnabled = true
    /// Page, section and label: what a variant knows the dial by.
    var key = ""
    var inVariants = true

    enum Kind {
        case slider(SliderSpec)
        case stepper(StepperSpec)
        case toggle(Binding<Bool>)
        case choice(ChoiceSpec)
        case action(ActionSpec)
        case readout(String)
        case note
    }
}

extension ControlSpec {
    /// What the control is set to right now, as a number: a switch is 0
    /// or 1, a choice is the position of its option. Nil for controls
    /// that hold no value.
    var currentValue: Double? {
        switch kind {
        case let .slider(spec): spec.value.wrappedValue
        case let .stepper(spec): spec.value.wrappedValue
        case let .toggle(isOn): isOn.wrappedValue ? 1 : 0
        case let .choice(spec): Double(spec.selection.wrappedValue)
        case .action, .readout, .note: nil
        }
    }
}

struct SliderSpec {
    var value: Binding<Double>
    var range: ClosedRange<Double>
    var step: Double?
    var defaultValue: Double?
    var format: TuneNumberFormat
}

struct StepperSpec {
    var value: Binding<Double>
    var range: ClosedRange<Double>
    var step: Double
    var format: TuneNumberFormat
}

struct ChoiceSpec {
    var titles: [String]
    var swatches: [Color]?
    var selection: Binding<Int>
    var style: TuneChoiceStyle
}

struct ActionSpec {
    var symbol: String?
    var role: TuneActionRole
    var handler: () -> Void
}

// MARK: - Numbers

/// What follows a number in a slider or stepper row.
public struct TuneUnit: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case plain
        case suffix(String, spaced: Bool)
        /// A 0...1 value shown as 0 to 100 with a percent sign.
        case percent
    }

    let kind: Kind

    /// A bare number.
    public static let none = TuneUnit(kind: .plain)
    /// Points: `24 pt`.
    public static let points = TuneUnit(kind: .suffix("pt", spaced: true))
    /// Seconds: `0.35 s`.
    public static let seconds = TuneUnit(kind: .suffix("s", spaced: true))
    /// A scale factor: `1.25×`.
    public static let multiplier = TuneUnit(kind: .suffix("×", spaced: false))
    /// Degrees: `45°`.
    public static let degrees = TuneUnit(kind: .suffix("°", spaced: false))
    /// A 0...1 value shown as a percentage: `60%`.
    public static let percent = TuneUnit(kind: .percent)

    /// Any other short suffix, set after a thin space.
    public static func custom(_ suffix: String) -> TuneUnit {
        TuneUnit(kind: .suffix(suffix, spaced: true))
    }
}

/// How a number is written in a row.
struct TuneNumberFormat: Equatable {
    var unit: TuneUnit
    var decimals: Int

    init(unit: TuneUnit, decimals: Int?, step: Double?, range: ClosedRange<Double>) {
        self.unit = unit
        if let decimals {
            self.decimals = max(0, min(4, decimals))
        } else if unit.kind == .percent {
            self.decimals = 0
        } else {
            self.decimals = Self.inferredDecimals(step: step, range: range)
        }
    }

    /// Enough places to show one step; without a step, enough for the
    /// range to feel continuous.
    static func inferredDecimals(step: Double?, range: ClosedRange<Double>) -> Int {
        if let step, step > 0 {
            for places in 0...3 {
                let scaled = step * pow(10, Double(places))
                if abs(scaled - scaled.rounded()) < 1e-9 { return places }
            }
            return 3
        }
        let span = range.upperBound - range.lowerBound
        if span >= 50 { return 0 }
        if span >= 5 { return 1 }
        return 2
    }

    func number(_ value: Double) -> String {
        let shown = unit.kind == .percent ? value * 100 : value
        // Avoid "-0".
        let rounded = (shown * pow(10, Double(decimals))).rounded() / pow(10, Double(decimals))
        return String(format: "%.\(decimals)f", rounded == 0 ? 0 : rounded)
    }

    /// The unit as written out in one string: a thin space, then the
    /// unit, where the unit is a word.
    var suffix: String? {
        guard let unitText else { return nil }
        return unitIsSpaced ? "\u{2009}" + unitText : unitText
    }

    /// The unit alone, for rows that set it in its own style.
    var unitText: String? {
        switch unit.kind {
        case .plain: nil
        case let .suffix(text, _): text
        case .percent: "%"
        }
    }

    var unitIsSpaced: Bool {
        if case .suffix(_, true) = unit.kind { return true }
        return false
    }

    func string(_ value: Double) -> String {
        number(value) + (suffix ?? "")
    }
}

extension Double {
    /// The nearest value on a step grid that starts at the range's lower
    /// bound, held inside the range.
    func snapped(to step: Double?, in range: ClosedRange<Double>) -> Double {
        var value = self
        if let step, step > 0 {
            value = range.lowerBound + ((value - range.lowerBound) / step).rounded() * step
        }
        return Swift.min(Swift.max(value, range.lowerBound), range.upperBound)
    }
}

// MARK: - Slider

/// A number on a continuous range. The whole row is the track: drag
/// anywhere along it. Double-tap returns to `default`.
///
/// Use for anything you would want to sweep while watching the screen:
/// sizes, radii, opacities, durations, scales.
public struct TuneSlider: TuneControl {
    public var _storage: _TuneControlStorage

    /// - Parameters:
    ///   - label: Sentence case, two or three words.
    ///   - value: The number being tuned.
    ///   - range: The useful range, not the possible one.
    ///   - step: Snaps to multiples of this. Leave out for a free sweep.
    ///   - default: The designed value. Marked on the track; a
    ///     double-tap returns to it.
    ///   - unit: What follows the number.
    ///   - decimals: Decimal places shown. Worked out from `step` and
    ///     the range when left out.
    public init<Value: BinaryFloatingPoint>(
        _ label: String,
        value: Binding<Value>,
        in range: ClosedRange<Value>,
        step: Value? = nil,
        default defaultValue: Value? = nil,
        unit: TuneUnit = .none,
        decimals: Int? = nil
    ) {
        let bounds = Double(range.lowerBound)...Double(range.upperBound)
        let stride = step.map { Double($0) }
        _ = value.wrappedValue
        _storage = _TuneControlStorage(spec: ControlSpec(
            label: label,
            kind: .slider(SliderSpec(
                value: Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Value($0) }),
                range: bounds,
                step: stride,
                defaultValue: defaultValue.map { Double($0) },
                format: TuneNumberFormat(unit: unit, decimals: decimals, step: stride, range: bounds)
            ))
        ))
    }

    /// A whole number on a range.
    public init<Value: BinaryInteger>(
        _ label: String,
        value: Binding<Value>,
        in range: ClosedRange<Value>,
        step: Value = 1,
        default defaultValue: Value? = nil,
        unit: TuneUnit = .none
    ) {
        let bounds = Double(range.lowerBound)...Double(range.upperBound)
        let stride = Double(step)
        _ = value.wrappedValue
        _storage = _TuneControlStorage(spec: ControlSpec(
            label: label,
            kind: .slider(SliderSpec(
                value: Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Value($0.rounded()) }),
                range: bounds,
                step: stride,
                defaultValue: defaultValue.map { Double($0) },
                format: TuneNumberFormat(unit: unit, decimals: 0, step: stride, range: bounds)
            ))
        ))
    }
}

// MARK: - Stepper

/// A number moved one step at a time with large minus and plus buttons.
/// Holding a button repeats.
///
/// Use for small counts (rows, columns, items) and for values where
/// each step is a decision rather than a sweep.
public struct TuneStepper: TuneControl {
    public var _storage: _TuneControlStorage

    public init<Value: BinaryInteger>(
        _ label: String,
        value: Binding<Value>,
        in range: ClosedRange<Value>,
        step: Value = 1,
        unit: TuneUnit = .none
    ) {
        let bounds = Double(range.lowerBound)...Double(range.upperBound)
        _ = value.wrappedValue
        _storage = _TuneControlStorage(spec: ControlSpec(
            label: label,
            kind: .stepper(StepperSpec(
                value: Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Value($0.rounded()) }),
                range: bounds,
                step: Double(step),
                format: TuneNumberFormat(unit: unit, decimals: 0, step: Double(step), range: bounds)
            ))
        ))
    }

    public init<Value: BinaryFloatingPoint>(
        _ label: String,
        value: Binding<Value>,
        in range: ClosedRange<Value>,
        step: Value,
        unit: TuneUnit = .none,
        decimals: Int? = nil
    ) {
        let bounds = Double(range.lowerBound)...Double(range.upperBound)
        _ = value.wrappedValue
        _storage = _TuneControlStorage(spec: ControlSpec(
            label: label,
            kind: .stepper(StepperSpec(
                value: Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Value($0) }),
                range: bounds,
                step: Double(step),
                format: TuneNumberFormat(unit: unit, decimals: decimals, step: Double(step), range: bounds)
            ))
        ))
    }
}

// MARK: - Toggle

/// On or off. The whole row is the target.
public struct TuneToggle: TuneControl {
    public var _storage: _TuneControlStorage

    public init(_ label: String, isOn: Binding<Bool>) {
        _ = isOn.wrappedValue
        _storage = _TuneControlStorage(spec: ControlSpec(label: label, kind: .toggle(isOn)))
    }
}

// MARK: - Choice

/// How a choice is laid out in its row.
public enum TuneChoiceStyle: String, Sendable {
    /// Picks from the options: segments for two or three short ones,
    /// the cycling row up to six, a menu beyond that.
    case automatic
    /// One option shown at a time. A tap moves to the next; dragging
    /// along the row steps through them. Dots mark the position. The
    /// default for most choices: it can be worked without looking.
    case cycle
    /// Every option visible side by side. Only for two or three options
    /// with one-word names.
    case segmented
    /// The current option; a tap opens the full list. For long lists.
    case menu
    /// Coloured dots. Chosen automatically when options carry a swatch.
    case swatches
}

/// One of a few named options.
///
/// Use for anything with named states: a style, a layout, a behaviour.
/// Prefer this to several toggles that exclude each other.
public struct TuneChoice: TuneControl {
    public var _storage: _TuneControlStorage

    /// A choice among the cases of an enum, each called by its case
    /// name: `edgeToEdge` reads "Edge to edge".
    ///
    /// - Parameter swatch: A colour per option, for choices that are
    ///   colours.
    public init<Value: Hashable & CaseIterable>(
        _ label: String,
        selection: Binding<Value>,
        style: TuneChoiceStyle = .automatic,
        swatch: ((Value) -> Color)? = nil
    ) {
        self.init(label, selection: selection, options: Array(Value.allCases), style: style, swatch: swatch,
                  title: { Self.humanized(String(describing: $0)) })
    }

    /// A choice among the cases of an enum, with your own names.
    ///
    ///     TuneChoice("Dividers", selection: $dividers) { $0.title }
    public init<Value: Hashable & CaseIterable>(
        _ label: String,
        selection: Binding<Value>,
        style: TuneChoiceStyle = .automatic,
        swatch: ((Value) -> Color)? = nil,
        title: (Value) -> String
    ) {
        self.init(label, selection: selection, options: Array(Value.allCases), style: style, swatch: swatch,
                  title: title)
    }

    /// A choice among any list of values.
    public init<Value: Hashable>(
        _ label: String,
        selection: Binding<Value>,
        options: [Value],
        style: TuneChoiceStyle = .automatic,
        swatch: ((Value) -> Color)? = nil,
        title: (Value) -> String
    ) {
        _ = selection.wrappedValue
        _storage = _TuneControlStorage(spec: ControlSpec(
            label: label,
            kind: .choice(ChoiceSpec(
                titles: options.map(title),
                swatches: swatch.map { options.map($0) },
                selection: Binding(
                    get: { options.firstIndex(of: selection.wrappedValue) ?? 0 },
                    set: { index in
                        guard options.indices.contains(index) else { return }
                        selection.wrappedValue = options[index]
                    }
                ),
                style: style
            ))
        ))
    }

    /// `edgeToEdge` becomes "Edge to edge".
    static func humanized(_ name: String) -> String {
        var words: [String] = []
        var current = ""
        for character in name {
            if character == "_" || character == " " {
                if !current.isEmpty { words.append(current); current = "" }
            } else if character.isUppercase, !current.isEmpty, current.last?.isUppercase == false {
                words.append(current)
                current = String(character)
            } else {
                current.append(character)
            }
        }
        if !current.isEmpty { words.append(current) }
        guard let first = words.first else { return name }
        let rest = words.dropFirst().map { $0.lowercased() }
        return ([first.prefix(1).uppercased() + first.dropFirst()] + rest).joined(separator: " ")
    }
}

extension ChoiceSpec {
    /// The layout `automatic` settles on.
    func resolvedStyle(label: String) -> TuneChoiceStyle {
        guard style == .automatic else { return style }
        if swatches != nil { return .swatches }
        let letters = titles.reduce(0) { $0 + $1.count }
        if titles.count <= 3, letters <= 16, letters + label.count <= 26 { return .segmented }
        if titles.count <= 6 { return .cycle }
        return .menu
    }
}

// MARK: - Colour

/// One of a few colours, shown as dots.
public struct TuneColor: TuneControl {
    public var _storage: _TuneControlStorage

    public init(_ label: String, selection: Binding<Color>, palette: [Color]) {
        _ = selection.wrappedValue
        _storage = _TuneControlStorage(spec: ControlSpec(
            label: label,
            kind: .choice(ChoiceSpec(
                titles: palette.indices.map { "Colour \($0 + 1)" },
                swatches: palette,
                selection: Binding(
                    get: { palette.firstIndex(of: selection.wrappedValue) ?? 0 },
                    set: { index in
                        guard palette.indices.contains(index) else { return }
                        selection.wrappedValue = palette[index]
                    }
                ),
                style: .swatches
            ))
        ))
    }
}

// MARK: - Action

/// What an action row is for.
public enum TuneActionRole: Sendable {
    /// An ordinary action.
    case normal
    /// The one action that matters most on the page.
    case prominent
    /// Throws something away.
    case destructive
}

/// A button: replay, reset, show a sheet.
public struct TuneAction: TuneControl {
    public var _storage: _TuneControlStorage

    public init(_ label: String, systemImage: String? = nil, role: TuneActionRole = .normal,
                action: @escaping () -> Void) {
        _storage = _TuneControlStorage(spec: ControlSpec(
            label: label,
            kind: .action(ActionSpec(symbol: systemImage, role: role, handler: action))
        ))
    }
}

// MARK: - Readout and note

/// A value to watch: a measured size, a current zoom, a frame rate. The
/// row has no fill, so it does not look tappable.
public struct TuneReadout: TuneControl {
    public var _storage: _TuneControlStorage

    public init(_ label: String, value: String) {
        _storage = _TuneControlStorage(spec: ControlSpec(label: label, kind: .readout(value)))
    }

    public init<Value: BinaryFloatingPoint>(_ label: String, value: Value, decimals: Int = 2, unit: TuneUnit = .none) {
        let format = TuneNumberFormat(unit: unit, decimals: decimals, step: nil, range: 0...1)
        self.init(label, value: format.string(Double(value)))
    }
}

/// A line of explanation among the controls.
public struct TuneNote: TuneControl {
    public var _storage: _TuneControlStorage

    public init(_ text: String) {
        _storage = _TuneControlStorage(spec: ControlSpec(label: text, kind: .note))
    }
}
