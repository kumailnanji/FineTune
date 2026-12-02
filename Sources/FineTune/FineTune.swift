//
//  FineTune.swift
//  FineTune
//
//  A panel of dials for tuning a design while looking at it. Opening it
//  does not cover the screen: the app lifts and shrinks into a live
//  preview above, and the panel takes the space underneath.
//
//      struct CardScreen: View {
//          @State private var radius = 20.0
//          @State private var showsShadow = true
//
//          var body: some View {
//              Card(radius: radius, shadow: showsShadow)
//                  .fineTune("Card") {
//                      TuneSlider("Corner radius", value: $radius, in: 0...40, step: 1, default: 20, unit: .points)
//                      TuneToggle("Shadow", isOn: $showsShadow)
//                  }
//          }
//      }
//
//  A three-finger tap anywhere opens and closes it. Pass `isPresented`
//  to open it from a button as well. Longer panels are split into
//  `TunePage` tabs and `TuneSection` groups.
//

import SwiftUI

extension View {
    /// Declares a tuning panel for this screen, opened by the gesture in
    /// `FineTuneSettings.openGesture` (a three-finger tap by default).
    ///
    /// - Parameters:
    ///   - title: Names the panel. Shown when the panel has one page;
    ///     also what the open tab is remembered under.
    ///   - content: Pages, sections and preset controls.
    public func fineTune(_ title: String, @TuneBuilder content: () -> [TuneNode]) -> some View {
        modifier(FineTuneModifier(title: title, external: nil, nodes: content()))
    }

    /// Declares a tuning panel for this screen, opened by `isPresented`
    /// as well as by the gesture.
    public func fineTune(_ title: String, isPresented: Binding<Bool>,
                         @TuneBuilder content: () -> [TuneNode]) -> some View {
        modifier(FineTuneModifier(title: title, external: isPresented, nodes: content()))
    }
}

private struct FineTuneModifier: ViewModifier {
    let title: String
    let external: Binding<Bool>?
    let nodes: [TuneNode]
    @State private var isPresented = false

    func body(content: Content) -> some View {
        let binding = external ?? $isPresented
        content.background {
            TuneAnchor(title: title, nodes: nodes, isPresented: binding, wantsPresented: binding.wrappedValue)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
    }
}

/// Opens and closes the panel from code: a debug menu, a shake handler,
/// a keyboard shortcut.
@MainActor
public enum FineTuner {
    /// Whether a panel is open.
    public static var isPresented: Bool { TuneCenter.shared.isPresented }

    /// Opens the panel of the screen in front, if it declared one.
    public static func present() {
        TuneCenter.shared.presentLatest()
    }

    public static func dismiss() {
        TuneCenter.shared.dismissPresented()
    }

    public static func toggle() {
        TuneCenter.shared.toggle()
    }
}
