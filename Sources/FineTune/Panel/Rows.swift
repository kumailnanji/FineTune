//
//  Rows.swift
//  FineTune
//
//  One row per preset. Every row is the same height with the same
//  insets, and every row is one large target: nothing here needs aiming,
//  because the eyes belong on the app above.
//
//    slider    drag anywhere along the row; double-tap for the default
//    stepper   minus and plus, held to repeat
//    toggle    tap the row
//    choice    tap for the next option, drag to step through them
//    action    tap the row
//

import SwiftUI
import UIKit

// MARK: - Dispatch

struct ControlRow: View {
    let control: ControlSpec
    @EnvironmentObject private var model: PanelModel
    @Environment(\.tuneStyle) private var style

    private var labelReset: LabelReset? {
        let variants = model.variants
        let control = control
        guard variants.changed.contains(control.id) else { return nil }
        return LabelReset { variants.reset(control) }
    }

    /// In a panel with variants a slider's designed value is the one
    /// the variant you started on gives it: the mark on the track and
    /// the double tap follow the variant, as the reset does.
    private func designed(_ spec: SliderSpec) -> SliderSpec {
        guard case let .number(value)? = model.variants.reference(for: control) else { return spec }
        var spec = spec
        spec.defaultValue = value
        return spec
    }

    var body: some View {
        // Rows draw the value the model read, and write through their
        // bindings: see `PanelModel.values`.
        let current = model.values[control.id]
        Group {
            switch control.kind {
            case let .slider(spec):
                SliderRow(label: control.label, spec: designed(spec), current: current ?? spec.range.lowerBound)
            case let .stepper(spec):
                StepperRow(label: control.label, spec: spec, current: current ?? spec.range.lowerBound)
            case let .toggle(isOn):
                ToggleRow(label: control.label, isOn: isOn, current: current == 1)
            case let .choice(spec):
                ChoiceRow(label: control.label, spec: spec, current: Int(current ?? 0))
            case let .action(spec):
                ActionRow(label: control.label, spec: spec)
            case let .readout(value):
                ReadoutRow(label: control.label, value: value)
            case .note:
                NoteRow(text: control.label)
            }
        }
        // A dial that has moved can be put back by a double tap on its
        // label. Only then: a label that waits for a second tap makes a
        // single tap on it a moment late, and an untouched row has no
        // reason to pay that.
        .environment(\.tuneLabelReset, labelReset)
        .overlay(alignment: .leading) {
            // Moved since the variant you started on, and not saved.
            if model.variants.changed.contains(control.id) {
                Circle()
                    .fill(style.unsaved)
                    .frame(width: 6, height: 6)
                    .padding(.leading, 5)
                    .transition(.scale(scale: 0.3).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .animation(.snappy(duration: 0.2), value: model.variants.changed.contains(control.id))
        .opacity(control.isEnabled ? 1 : 0.36)
        .allowsHitTesting(control.isEnabled)
        .accessibilityIdentifier("FineTune.row.\(control.label)")
    }
}

// MARK: - Shared

/// The surface every interactive row sits on.
private struct RowSurface: ViewModifier {
    @Environment(\.tuneStyle) private var style
    var isPressed = false

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity)
            .frame(height: style.rowHeight)
            .background(isPressed ? style.rowPressed : style.row)
            .clipShape(RoundedRectangle(cornerRadius: style.rowRadius, style: .continuous))
            .contentShape(Rectangle())
    }
}

/// A row that is one button.
private struct RowButtonStyle: ButtonStyle {
    @Environment(\.tuneDrawnHeld) private var drawnHeld

    func makeBody(configuration: Configuration) -> some View {
        let isPressed = configuration.isPressed || drawnHeld
        configuration.label
            .modifier(RowSurface(isPressed: isPressed))
            .scaleEffect(isPressed ? 0.985 : 1)
            .animation(.snappy(duration: 0.16), value: configuration.isPressed)
    }
}

private struct RowLabel: View {
    let text: String
    /// False inside a control the system draws (a menu's label), where
    /// nothing can listen for taps and anything that tries gets in the
    /// way of the control's own.
    var listens = true
    @Environment(\.tuneStyle) private var style
    @Environment(\.tuneLabelReset) private var reset

    var body: some View {
        if listens, let reset {
            // A double tap on the name puts the dial back. The name
            // only, with a little room around it: the rest of the row
            // answers a single tap at once, as before.
            name
                .contentShape(Rectangle().inset(by: -10))
                .gesture(TapGesture(count: 2).onEnded { reset.run() })
        } else {
            name
        }
    }

    private var name: some View {
        Text(text)
            .font(style.labelFont)
            .foregroundStyle(style.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .layoutPriority(1)
    }
}

/// A number with its unit set quieter. The digits are monospaced so a
/// changing value does not shuffle; the unit is in the text face, so it
/// sits a hair after the number instead of a whole cell away.
private struct NumberText: View {
    let value: Double
    let format: TuneNumberFormat
    @Environment(\.tuneStyle) private var style

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: format.unitIsSpaced ? 3 : 1) {
            Text(format.number(value))
                .font(style.valueFont)
                .foregroundStyle(style.primary)
            if let unit = format.unitText {
                Text(unit)
                    .font(.system(size: style.labelSize - 2, weight: .medium))
                    .foregroundStyle(style.tertiary)
            }
        }
        .lineLimit(1)
        .fixedSize()
    }
}

/// A horizontal drag that leaves vertical scrolling alone: it only
/// begins when the finger sets off sideways.
struct ScrubGesture: UIGestureRecognizerRepresentable {
    enum Phase {
        case began
        case moved(CGFloat)
        case ended
    }

    var onChange: (Phase) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        switch pan.state {
        case .began:
            onChange(.began)
            onChange(.moved(pan.translation(in: pan.view).x))
        case .changed:
            onChange(.moved(pan.translation(in: pan.view).x))
        case .ended, .cancelled, .failed:
            onChange(.ended)
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }
    }
}

/// Tells a row that a finger has come to rest on it, before any drag
/// has begun, so the row can answer the touch itself.
///
/// It watches and never recognises: it cannot take a touch from the
/// scroll view or from the row's own gestures, and nothing can make it
/// fail. A quick tap or a flick to scroll is over before it speaks.
struct RestGesture: UIGestureRecognizerRepresentable {
    var onChange: (Bool) -> Void

    func makeUIGestureRecognizer(context: Context) -> Recognizer {
        Recognizer()
    }

    func updateUIGestureRecognizer(_ recognizer: Recognizer, context: Context) {
        recognizer.onChange = onChange
    }

    func handleUIGestureRecognizerAction(_ recognizer: Recognizer, context: Context) {}

    final class Recognizer: UIGestureRecognizer {
        var onChange: (Bool) -> Void = { _ in }
        /// How long a finger stays put before it counts as resting: the
        /// delay a scroll view gives a touch before passing it on.
        private let delay = 0.12
        private var start: CGPoint?
        private var pending: DispatchWorkItem?
        private var isResting = false

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            guard start == nil, let touch = touches.first else { return }
            start = touch.location(in: nil)
            let work = DispatchWorkItem { [weak self] in
                guard let self, self.start != nil else { return }
                self.isResting = true
                self.onChange(true)
            }
            pending = work
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            guard let start, let touch = touches.first else { return }
            let point = touch.location(in: nil)
            let down = abs(point.y - start.y)
            // Setting off up or down is a scroll, not a rest.
            if down > 10, down > abs(point.x - start.x) { state = .failed }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            state = .failed
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
            state = .failed
        }

        override func reset() {
            pending?.cancel()
            pending = nil
            start = nil
            if isResting {
                isResting = false
                onChange(false)
            }
        }

        override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
        override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
    }
}

// MARK: - Slider

private struct SliderRow: View {
    let label: String
    let spec: SliderSpec
    let current: Double

    @Environment(\.tuneStyle) private var style
    @Environment(\.tuneDrawnHeld) private var drawnHeld
    @EnvironmentObject private var model: PanelModel
    /// The value under the finger, shown at once while the app catches up.
    @State private var live: Double?
    @State private var startValue = 0.0
    @State private var isTouched = false
    @State private var isRested = false
    @State private var width: CGFloat = 1

    /// Under a finger, resting or dragging, or drawn that way for a
    /// specimen.
    private var isScrubbing: Bool { isTouched || isRested || drawnHeld }
    private var value: Double { live ?? current }
    private var span: Double { max(spec.range.upperBound - spec.range.lowerBound, .leastNonzeroMagnitude) }

    private func fraction(_ value: Double) -> CGFloat {
        CGFloat(min(max((value - spec.range.lowerBound) / span, 0), 1))
    }

    var body: some View {
        let fraction = fraction(value)
        ZStack(alignment: .leading) {
            if style.slider != .line {
                Rectangle()
                    .fill(isScrubbing ? style.fillActive : style.fill)
                    .frame(width: width * fraction)
                    // Held, the glass fill takes this one's place.
                    .opacity(style.slider == .glassFill && isScrubbing ? 0 : 1)
            }

            if style.slider == .glassFill {
                // Under the tick, the label and the number, which glass
                // would smear: they stay sharp on top of it.
                GlassFill(isHeld: isScrubbing, edge: width * fraction, rowWidth: width)
            }

            if style.slider == .grip || (isScrubbing && style.slider == .fill) {
                Capsule()
                    .fill(isScrubbing ? style.primary : style.tertiary)
                    .frame(width: 3, height: style.rowHeight - 26)
                    .offset(x: min(max(width * fraction - 8, 6), width - 9))
            }

            if style.slider == .line {
                ZStack(alignment: .leading) {
                    Capsule().fill(style.fill)
                    Capsule()
                        .fill(isScrubbing ? style.primary : style.secondary)
                        .frame(width: max((width - style.rowInset * 2) * fraction, 0))
                }
                .frame(height: 3)
                .padding(.horizontal, style.rowInset)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 7)
            }

            if let designed = spec.defaultValue, designed != value {
                // Where the designed value is.
                Capsule()
                    .fill(style.tertiary)
                    .frame(width: 2, height: 6)
                    .offset(x: min(max(width * self.fraction(designed) - 1, 8), width - 10))
                    .frame(maxHeight: .infinity, alignment: .top)
                    .padding(.top, 5)
            }

            if style.slider == .glass {
                // Under the label and the number: the lens bends the
                // fill as it passes, and the value stays sharp when the
                // lens reaches it. At rest it sits where the grip
                // style's grip sits; held, it is centred on the value
                // and kept inside the row.
                let lens = GlassGrip.width(isHeld: isScrubbing)
                GlassGrip(isHeld: isScrubbing)
                    .offset(x: isScrubbing
                        ? min(max(width * fraction - lens / 2, 6), width - lens - 6)
                        : min(max(width * fraction - 8, 6), width - 9))
            }

            HStack(spacing: 12) {
                RowLabel(text: label)
                Spacer(minLength: 8)
                NumberText(value: value, format: spec.format)
            }
            .padding(.horizontal, style.rowInset)
            .padding(.bottom, style.slider == .line ? 4 : 0)
        }
        .modifier(RowSurface(isPressed: isScrubbing && style.slider == .line))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .animation(isScrubbing ? nil : .snappy(duration: 0.24), value: value)
        .animation(.snappy(duration: 0.18), value: isScrubbing)
        .gesture(ScrubGesture(onChange: scrub))
        .gesture(RestGesture { isRested = $0 })
        .onTapGesture(count: 2, perform: reset)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(spec.format.string(value))
        .accessibilityAddTraits(isScrubbing ? .isSelected : [])
        .accessibilityAdjustableAction { direction in
            let stride = spec.step ?? span / 20
            write((value + (direction == .increment ? stride : -stride)).snapped(to: spec.step, in: spec.range))
        }
    }

    private func scrub(_ phase: ScrubGesture.Phase) {
        switch phase {
        case .began:
            startValue = current
            isTouched = true
            Haptics.prepare()
        case let .moved(distance):
            guard isTouched else { return }
            let raw = startValue + Double(distance / max(width, 1)) * span
            let next = raw.snapped(to: spec.step, in: spec.range)
            let previous = value
            guard next != previous else { return }
            write(next)
            feedback(from: previous, to: next)
        case .ended:
            isTouched = false
            live = nil
        }
    }

    /// A tick per step when the steps are coarse enough to feel; a
    /// firmer stop at either end and on the designed value.
    private func feedback(from previous: Double, to next: Double) {
        if next == spec.range.lowerBound || next == spec.range.upperBound {
            Haptics.stop()
        } else if let designed = spec.defaultValue, (previous < designed) != (next < designed) || next == designed {
            Haptics.stop()
        } else if let step = spec.step, span / step <= 80 {
            Haptics.tick()
        }
    }

    private func reset() {
        guard let designed = spec.defaultValue, designed != value else { return }
        Haptics.stop()
        write(designed)
        live = nil
    }

    private func write(_ next: Double) {
        live = next
        spec.value.wrappedValue = next
        model.touch()
    }
}

/// The glass slider's handle. At rest it is the grip of the grip style,
/// the same size in the same place; held, it swells into a lens lying
/// along the row, the shape of the system slider's thumb.
private struct GlassGrip: View {
    let isHeld: Bool
    @Environment(\.tuneStyle) private var style

    static func width(isHeld: Bool) -> CGFloat { isHeld ? 58 : 3 }

    var body: some View {
        let size = CGSize(width: Self.width(isHeld: isHeld),
                          height: isHeld ? style.rowHeight - 12 : style.rowHeight - 26)
        Group {
            if #available(iOS 26.0, *) {
                Capsule()
                    .fill(isHeld ? Color.clear : style.tertiary)
                    .glassEffect(isHeld ? .clear : .identity, in: .capsule)
            } else {
                Capsule()
                    .fill(isHeld ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(style.tertiary))
                    .overlay {
                        Capsule().strokeBorder(style.primary.opacity(isHeld ? 0.3 : 0), lineWidth: 1)
                    }
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }
}

/// The glass fill slider's fill, while its row is held: the fill lifted
/// off the row as a slab of glass, a hair inside the row's edge so the
/// glass has a rim of its own all the way round. At rest it is not
/// drawn; the plain fill is.
private struct GlassFill: View {
    let isHeld: Bool
    /// Where the value is along the row.
    let edge: CGFloat
    let rowWidth: CGFloat
    @Environment(\.tuneStyle) private var style

    /// The gap between the glass and the row's edge.
    static let inset: CGFloat = 3
    /// The narrowest the glass gets.
    static let least: CGFloat = 10

    var body: some View {
        let inset = isHeld ? Self.inset : 0
        let radius = max(style.rowRadius - inset, 0)
        // A value at the start is still a sliver of glass under the
        // finger, ending short of the label; one at the end stops a
        // hair inside the row, like the other three sides.
        let trailing = min(max(edge, inset + Self.least), rowWidth - inset)
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        Group {
            if #available(iOS 26.0, *) {
                shape
                    .fill(Color.clear)
                    .glassEffect(isHeld ? .regular : .identity, in: shape)
            } else {
                shape
                    .fill(isHeld ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(Color.clear))
                    .overlay {
                        shape.strokeBorder(style.primary.opacity(isHeld ? 0.3 : 0), lineWidth: 1)
                    }
            }
        }
        .frame(width: max(trailing - inset, 0), height: max(style.rowHeight - inset * 2, 0))
        .offset(x: inset)
        .opacity(isHeld ? 1 : 0)
        .allowsHitTesting(false)
    }
}

// MARK: - Stepper

private struct StepperRow: View {
    let label: String
    let spec: StepperSpec
    let current: Double

    @Environment(\.tuneStyle) private var style
    @EnvironmentObject private var model: PanelModel

    private var value: Double { current }

    var body: some View {
        HStack(spacing: 0) {
            RowLabel(text: label)
                .padding(.leading, style.rowInset)
            Spacer(minLength: 8)
            HStack(spacing: 0) {
                button("minus", by: -spec.step, limit: spec.range.lowerBound)
                    .accessibilityLabel("Decrease \(label)")
                // Wide enough for "0.50 s" and "100 %", so the buttons
                // stand in the same place from one stepper to the next.
                NumberText(value: value, format: spec.format)
                    .frame(minWidth: 58)
                    .padding(.horizontal, 3)
                button("plus", by: spec.step, limit: spec.range.upperBound)
                    .accessibilityLabel("Increase \(label)")
            }
            .padding(.trailing, style.controlInset)
        }
        .modifier(RowSurface())
        .accessibilityElement(children: .contain)
    }

    private func button(_ symbol: String, by amount: Double, limit: Double) -> some View {
        let atLimit = value == limit
        return Button {
            let next = (value + amount).snapped(to: spec.step, in: spec.range)
            guard next != value else { return }
            spec.value.wrappedValue = next
            model.touch()
            if next == limit { Haptics.stop() } else { Haptics.tick() }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(style.primary)
                .frame(width: max(style.controlHeight + 6, 46), height: style.controlHeight)
                .background(style.fill, in: RoundedRectangle(cornerRadius: style.controlRadius, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle(scale: 0.93, dim: 0.7))
        .buttonRepeatBehavior(.enabled)
        .opacity(atLimit ? 0.32 : 1)
        .disabled(atLimit)
    }
}

// MARK: - Toggle

private struct ToggleRow: View {
    let label: String
    let isOn: Binding<Bool>
    let current: Bool

    @Environment(\.tuneStyle) private var style
    @EnvironmentObject private var model: PanelModel

    var body: some View {
        let on = current
        Button {
            isOn.wrappedValue = !on
            model.touch()
            Haptics.tap()
        } label: {
            HStack(spacing: 12) {
                RowLabel(text: label)
                Spacer(minLength: 8)
                Capsule()
                    .fill(on ? style.accent : style.fill)
                    .frame(width: 48, height: 28)
                    .overlay(alignment: on ? .trailing : .leading) {
                        Circle()
                            .fill(on ? style.onAccent : style.secondary)
                            .frame(width: 22, height: 22)
                            .padding(3)
                    }
                    .animation(.snappy(duration: 0.22, extraBounce: 0.1), value: on)
            }
            .padding(.horizontal, style.rowInset)
        }
        .buttonStyle(RowButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(on ? "On" : "Off")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Choice

/// Where each segment of a segmented choice is, for its marker.
private struct SegmentBounds: PreferenceKey {
    static var defaultValue: [Int: Anchor<CGRect>] { [:] }

    static func reduce(value: inout [Int: Anchor<CGRect>], nextValue: () -> [Int: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

private struct ChoiceRow: View {
    let label: String
    let spec: ChoiceSpec
    let current: Int

    @Environment(\.tuneStyle) private var style
    @Environment(\.tuneLabelReset) private var reset
    @EnvironmentObject private var model: PanelModel
    @State private var scrubStart = 0

    private var index: Int { min(max(current, 0), max(spec.titles.count - 1, 0)) }
    private var title: String { spec.titles.indices.contains(index) ? spec.titles[index] : "" }

    var body: some View {
        Group {
            switch spec.resolvedStyle(label: label) {
            case .segmented: segmented
            case .menu: menu
            case .swatches: swatches
            case .cycle, .automatic: cycle
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(title)
        .accessibilityAddTraits(.isButton)
        .accessibilityAdjustableAction { direction in
            select(index + (direction == .increment ? 1 : -1))
        }
    }

    private func select(_ next: Int) {
        guard spec.titles.indices.contains(next), next != index else { return }
        spec.selection.wrappedValue = next
        model.touch()
        Haptics.tick()
    }

    /// A tap anywhere on a choice row that is not on an option moves to
    /// the next one, whatever the layout: every choice can be worked
    /// without looking.
    private func advance() {
        guard spec.titles.count > 1 else { return }
        select((index + 1) % spec.titles.count)
    }

    // One option at a time: tap for the next, drag to step through.
    private var cycle: some View {
        Button(action: advance) {
            HStack(spacing: 12) {
                RowLabel(text: label)
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 5) {
                    Text(title)
                        .font(style.choiceFont)
                        .foregroundStyle(style.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .id(index)
                        .transition(.blurReplace)
                    if spec.titles.count > 1, spec.titles.count <= 8 {
                        HStack(spacing: 4) {
                            ForEach(spec.titles.indices, id: \.self) { dot in
                                Capsule()
                                    .fill(dot == index ? style.primary : style.tertiary)
                                    .frame(width: dot == index ? 12 : 4, height: 4)
                            }
                        }
                    }
                }
                .animation(.snappy(duration: 0.22), value: index)
            }
            .padding(.horizontal, style.rowInset)
        }
        .buttonStyle(RowButtonStyle())
        .gesture(ScrubGesture { phase in
            switch phase {
            case .began:
                scrubStart = index
            case let .moved(distance):
                let next = scrubStart + Int((distance / 40).rounded())
                select(min(max(next, 0), spec.titles.count - 1))
            case .ended:
                break
            }
        })
    }

    // Every option in view. One marker slides between them, and it is
    // the marker that decides what colour a title is: the titles are
    // drawn twice, once as they read on the well and once as they read
    // on the marker, and the second set shows only through the marker's
    // own shape. So a title turns as the marker's edge crosses it,
    // letter by letter, instead of fading ahead of or behind it.
    private var segmented: some View {
        let marker = RoundedRectangle(cornerRadius: max(style.controlRadius - 3, 3), style: .continuous)
        return HStack(spacing: 8) {
            RowLabel(text: label)
                .padding(.leading, style.rowInset)
            Spacer(minLength: 8)
            HStack(spacing: 2) {
                ForEach(spec.titles.indices, id: \.self) { option in
                    Button {
                        select(option)
                    } label: {
                        segmentTitle(option)
                            .foregroundStyle(style.secondary)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressScaleStyle(scale: 0.96, dim: 0.8))
                    .anchorPreference(key: SegmentBounds.self, value: .bounds) { [option: $0] }
                }
            }
            .backgroundPreferenceValue(SegmentBounds.self) { bounds in
                GeometryReader { proxy in
                    if let anchor = bounds[index] {
                        let chosen = proxy[anchor]
                        marker
                            .fill(style.accent)
                            .frame(width: chosen.width, height: chosen.height)
                            .offset(x: chosen.minX, y: chosen.minY)
                    }
                }
            }
            .overlayPreferenceValue(SegmentBounds.self) { bounds in
                GeometryReader { proxy in
                    if let anchor = bounds[index] {
                        let chosen = proxy[anchor]
                        HStack(spacing: 2) {
                            ForEach(spec.titles.indices, id: \.self) { option in
                                segmentTitle(option)
                            }
                        }
                        .foregroundStyle(style.onAccent)
                        .mask(alignment: .topLeading) {
                            marker
                                .frame(width: chosen.width, height: chosen.height)
                                .offset(x: chosen.minX, y: chosen.minY)
                        }
                        .allowsHitTesting(false)
                    }
                }
            }
            .padding(3)
            .background(style.fill, in: RoundedRectangle(cornerRadius: style.controlRadius, style: .continuous))
            .fixedSize()
            .layoutPriority(2)
            .padding(.trailing, style.controlInset)
            .animation(.spring(duration: 0.22, bounce: 0.22), value: index)
        }
        .modifier(RowSurface())
        .onTapGesture(perform: advance)
    }

    private func segmentTitle(_ option: Int) -> some View {
        Text(spec.titles[option])
            .font(.system(size: style.labelSize - 1, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, 12)
            .frame(minWidth: 48)
            .frame(height: style.controlHeight - 6)
    }

    // The current option; the list opens from the row.
    private var menu: some View {
        Menu {
            Picker(label, selection: Binding(get: { index }, set: { select($0) })) {
                ForEach(spec.titles.indices, id: \.self) { option in
                    Text(spec.titles[option]).tag(option)
                }
            }
        } label: {
            HStack(spacing: 8) {
                RowLabel(text: label, listens: false)
                Spacer(minLength: 8)
                Text(title)
                    .font(style.choiceFont)
                    .foregroundStyle(style.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(style.tertiary)
            }
            .padding(.horizontal, style.rowInset)
            .modifier(RowSurface())
        }
        .buttonStyle(PressScaleStyle(scale: 0.985, dim: 0.8))
        .overlay(alignment: .leading) {
            // A menu's label belongs to the system: a tap on it opens
            // the menu and nothing inside it can listen. So while the
            // dial can be put back, its name is covered by something of
            // the name's own size that listens for the double tap.
            if let reset {
                Text(label)
                    .font(style.labelFont)
                    .lineLimit(1)
                    .foregroundStyle(.clear)
                    .padding(.leading, style.rowInset)
                    .padding(.trailing, 10)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { reset.run() }
                    .accessibilityHidden(true)
            }
        }
    }

    // Coloured dots. More of them than the row has room for scroll
    // sideways inside the row: a row never asks for more width than the
    // panel has, or the whole panel would be laid out wider than the
    // screen.
    private var swatches: some View {
        ViewThatFits(in: .horizontal) {
            swatchRow(scrolls: false)
            swatchRow(scrolls: true)
        }
        .modifier(RowSurface())
        .onTapGesture(perform: advance)
    }

    private func swatchRow(scrolls: Bool) -> some View {
        HStack(spacing: 8) {
            RowLabel(text: label)
                .padding(.leading, style.rowInset)
                .fixedSize(horizontal: scrolls, vertical: false)
            if scrolls {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        dots.padding(.trailing, style.controlInset)
                    }
                    .scrollIndicators(.hidden)
                    .mask {
                        // The dots fade out before they reach the label.
                        LinearGradient(stops: [.init(color: .clear, location: 0),
                                               .init(color: .black, location: 0.08)],
                                       startPoint: .leading, endPoint: .trailing)
                    }
                    .onAppear { proxy.scrollTo(index, anchor: .center) }
                    .onChange(of: index) { _, next in
                        withAnimation(.snappy(duration: 0.2)) { proxy.scrollTo(next, anchor: .center) }
                    }
                }
            } else {
                Spacer(minLength: 8)
                dots
                    .fixedSize()
                    .layoutPriority(2)
                    .padding(.trailing, style.controlInset)
            }
        }
    }

    private var dots: some View {
        HStack(spacing: 0) {
            ForEach(spec.titles.indices, id: \.self) { option in
                let isSelected = option == index
                Button {
                    select(option)
                } label: {
                    Circle()
                        .fill(spec.swatches?[option] ?? .clear)
                        .frame(width: 24, height: 24)
                        .overlay {
                            Circle().strokeBorder(style.primary.opacity(0.14), lineWidth: 1)
                        }
                        .padding(4)
                        .overlay {
                            Circle()
                                .strokeBorder(style.accent, lineWidth: 2)
                                .opacity(isSelected ? 1 : 0)
                                .scaleEffect(isSelected ? 1 : 0.8)
                        }
                        .frame(width: 42, height: style.controlHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleStyle(scale: 0.9, dim: 0.85))
                .id(option)
            }
        }
        .animation(.snappy(duration: 0.2), value: index)
    }
}

// MARK: - Action

private struct ActionRow: View {
    let label: String
    let spec: ActionSpec

    @Environment(\.tuneStyle) private var style
    @EnvironmentObject private var model: PanelModel

    var body: some View {
        Button {
            Haptics.tap()
            spec.handler()
            model.touch()
        } label: {
            HStack(spacing: 8) {
                if let symbol = spec.symbol {
                    Image(systemName: symbol)
                        .font(.system(size: style.labelSize - 2, weight: .semibold))
                }
                Text(label)
                    .font(.system(size: style.labelSize, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, style.rowInset)
        }
        .buttonStyle(ActionButtonStyle(role: spec.role))
    }

    private var foreground: Color {
        switch spec.role {
        case .normal: style.primary
        case .prominent: style.onAccent
        case .destructive: style.destructive
        }
    }
}

private struct ActionButtonStyle: ButtonStyle {
    let role: TuneActionRole

    func makeBody(configuration: Configuration) -> some View {
        ActionSurface(role: role, isPressed: configuration.isPressed) { configuration.label }
    }

    private struct ActionSurface<Label: View>: View {
        let role: TuneActionRole
        let isPressed: Bool
        @ViewBuilder var label: Label
        @Environment(\.tuneStyle) private var style
        @Environment(\.tuneDrawnHeld) private var drawnHeld

        var body: some View {
            let isPressed = isPressed || drawnHeld
            label
                .frame(maxWidth: .infinity)
                .frame(height: style.rowHeight)
                .background(role == .prominent ? style.accent : (isPressed ? style.fillActive : style.fill))
                .clipShape(RoundedRectangle(cornerRadius: style.rowRadius, style: .continuous))
                .opacity(isPressed && role == .prominent ? 0.82 : 1)
                .scaleEffect(isPressed ? 0.985 : 1)
                .contentShape(Rectangle())
                .animation(.snappy(duration: 0.16), value: isPressed)
        }
    }
}

// MARK: - Readout and note

private struct ReadoutRow: View {
    let label: String
    let value: String
    @Environment(\.tuneStyle) private var style

    var body: some View {
        HStack(spacing: 12) {
            Text(label)
                .font(style.labelFont)
                .foregroundStyle(style.secondary)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(value)
                .font(style.valueFont)
                .foregroundStyle(style.secondary)
                .lineLimit(1)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, style.rowInset)
        .frame(maxWidth: .infinity)
        .frame(height: style.rowHeight)
        .overlay {
            RoundedRectangle(cornerRadius: style.rowRadius, style: .continuous)
                .strokeBorder(style.fill, lineWidth: 1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }
}

struct NoteRow: View {
    let text: String
    @Environment(\.tuneStyle) private var style

    var body: some View {
        Text(text)
            .font(style.captionFont)
            .foregroundStyle(style.tertiary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.top, 2)
    }
}
