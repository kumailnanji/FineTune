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
import UIKit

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

    /// Opens the panel of the screen in front, or the ambient panel
    /// where that screen declared none.
    public static func present() {
        TuneCenter.shared.presentLatest()
    }

    public static func dismiss() {
        TuneCenter.shared.dismissPresented()
    }

    public static func toggle() {
        TuneCenter.shared.toggle()
    }

    // MARK: The ambient panel

    /// Declares the panel that belongs to the app instead of to a
    /// screen. It opens wherever the gesture is made and no screen has a
    /// panel of its own; where one does, its pages follow that panel's.
    ///
    /// `content` is asked again each time the panel opens and each time
    /// `refresh()` is called, so it can describe whatever is on screen
    /// at that moment: give each `TunePage` an `id`, and the open tab
    /// stays with its page as the pages around it come and go. It may
    /// come back empty; the panel then says so (`emptyTitle`,
    /// `emptyMessage`) and fills in when there is something to show.
    ///
    /// Call `attach(to:)` as well, so the gesture has windows to listen
    /// on: no `.fineTune` modifier is on screen to say where.
    public static func setAmbientPanel(_ title: String, emptyTitle: String? = nil, emptyMessage: String? = nil,
                                       @TuneBuilder content: @escaping @MainActor () -> [TuneNode]) {
        TuneCenter.shared.setAmbient(title: title, emptyTitle: emptyTitle, emptyMessage: emptyMessage,
                                     content: content)
    }

    public static func removeAmbientPanel() {
        TuneCenter.shared.removeAmbient()
    }

    /// Makes the opening gesture work on every window of a scene,
    /// whether or not a screen in it has declared a panel.
    public static func attach(to scene: UIWindowScene) {
        TuneCenter.shared.attach(to: scene)
    }

    /// The ambient panel's content may have changed: ask for it again.
    /// Cheap to call often; the work happens once per turn of the run
    /// loop, and only while a panel is open does anything redraw.
    public static func refresh() {
        TuneCenter.shared.scheduleSync()
    }

    /// Called when the panel opens, closes, or turns to another page:
    /// for marking in the app what the open page is about.
    public static var onStateChange: (@MainActor (FineTuneState) -> Void)? {
        get { TuneCenter.shared.onStateChange }
        set { TuneCenter.shared.onStateChange = newValue }
    }
}

/// What the panel is showing.
public struct FineTuneState: Equatable, Sendable {
    public var isPresented: Bool
    /// The open page's `id`, if it was given one.
    public var pageID: String?
    public var pageTitle: String?
}
