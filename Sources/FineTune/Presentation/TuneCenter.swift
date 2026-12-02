//
//  TuneCenter.swift
//  FineTune
//
//  Keeps track of every panel a screen has declared, decides which one
//  is showing, and owns the stage while one is. Views never talk to the
//  stage; they declare a panel with `.fineTune` and the anchor that
//  modifier plants reports here on every update.
//

import SwiftUI
import UIKit
import Combine

@MainActor
final class TuneCenter: NSObject, UIGestureRecognizerDelegate {
    static let shared = TuneCenter()

    let model = PanelModel()
    private let settings = FineTuneSettings.shared

    private struct Declaration {
        weak var anchor: AnchorView?
        var title: String
        var nodes: [TuneNode]
        var isPresented: Binding<Bool>
        var wantsPresented: Bool
    }

    private var declarations: [UUID: Declaration] = [:]
    /// Oldest first: the last panel declared is the one a gesture opens.
    private var order: [UUID] = []
    private var presentedID: UUID?
    private var stage: TuneStage?
    /// A stage on its way down. A new panel takes it down at once, so
    /// two stages never move the same windows.
    private var closing: TuneStage?
    private var syncScheduled = false
    private var didAutoOpen = false
    private var recognizers: [ObjectIdentifier: (window: WeakWindow, recognizer: UITapGestureRecognizer)] = [:]
    private var subscriptions: Set<AnyCancellable> = []

    private struct WeakWindow {
        weak var window: UIWindow?
    }

    var isPresented: Bool { presentedID != nil }

    override private init() {
        super.init()
        settings.$openGesture
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.configureRecognizers() }
            .store(in: &subscriptions)

        settings.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self, let stage = self.stage else { return }
                stage.applyAppearance()
                stage.move(to: self.settings.detent)
                stage.resize(to: self.settings.appSize)
                // A panel may be showing these very settings.
                self.model.touch()
            }
            .store(in: &subscriptions)
    }

    // MARK: Declarations

    /// Called by an anchor on every update of the view that declared it.
    func declare(_ id: UUID, anchor: AnchorView, title: String, nodes: [TuneNode], isPresented: Binding<Bool>) {
        if declarations[id] == nil { order.append(id) }
        declarations[id] = Declaration(anchor: anchor, title: title, nodes: nodes, isPresented: isPresented,
                                       wantsPresented: isPresented.wrappedValue)
        scheduleSync()
    }

    func retire(_ id: UUID) {
        declarations[id] = nil
        order.removeAll { $0 == id }
        scheduleSync()
    }

    /// Updates arrive in the middle of SwiftUI's own update, so the
    /// work waits for the turn of the run loop.
    func scheduleSync() {
        guard !syncScheduled else { return }
        syncScheduled = true
        DispatchQueue.main.async { [weak self] in
            self?.syncScheduled = false
            self?.sync()
        }
    }

    private func sync() {
        installRecognizers()
        autoOpenIfAsked()

        let wanted = order.last { id in
            guard let declaration = declarations[id] else { return false }
            return declaration.wantsPresented && declaration.anchor?.window != nil
        }

        if wanted != presentedID {
            if let wanted {
                present(wanted)
            } else {
                closeStage()
            }
        } else if let presentedID, let declaration = declarations[presentedID] {
            model.show(PanelSpec(title: declaration.title, nodes: declaration.nodes))
        }
    }

    // MARK: Presenting

    private func present(_ id: UUID) {
        guard let declaration = declarations[id], let window = declaration.anchor?.window,
              let scene = window.windowScene
        else { return }

        // Another panel was showing: it gives way without a second lift.
        if let previous = presentedID, previous != id {
            declarations[previous]?.wantsPresented = false
            declarations[previous]?.isPresented.wrappedValue = false
        }

        presentedID = id
        let initialPage = settings.launchTab
        model.show(PanelSpec(title: declaration.title, nodes: declaration.nodes), initialPage: initialPage)

        if stage == nil {
            closing?.tearDown()
            closing = nil
            let stage = TuneStage(scene: scene, anchor: window, model: model)
            stage.onDismissRequest = { [weak self] in self?.dismissPresented() }
            self.stage = stage
            stage.open()
            installRecognizers()
        }
    }

    /// The panel asked to close: a drag down, or the gesture.
    func dismissPresented() {
        guard let id = presentedID else { return }
        declarations[id]?.wantsPresented = false
        declarations[id]?.isPresented.wrappedValue = false
        closeStage()
    }

    private func closeStage() {
        presentedID = nil
        model.remember()
        guard let stage else { return }
        self.stage = nil
        closing = stage
        stage.close { [weak self] in
            if self?.closing === stage { self?.closing = nil }
        }
    }

    /// Opens the panel declared last among those on screen.
    func presentLatest() {
        guard presentedID == nil,
              let id = order.last(where: { declarations[$0]?.anchor?.window != nil })
        else { return }
        declarations[id]?.wantsPresented = true
        declarations[id]?.isPresented.wrappedValue = true
        scheduleSync()
    }

    func toggle() {
        if presentedID == nil {
            presentLatest()
        } else {
            dismissPresented()
        }
    }

    /// `-FineTune.open YES` on launch opens the first panel that shows
    /// up, so a screenshot can be taken without a tap.
    private func autoOpenIfAsked() {
        guard !didAutoOpen, UserDefaults.standard.bool(forKey: FineTuneSettings.Key.open),
              order.contains(where: { declarations[$0]?.anchor?.window != nil })
        else { return }
        didAutoOpen = true
        presentLatest()
    }

    // MARK: The opening gesture

    /// The gesture listens on every window a panel was declared in and,
    /// while a panel is open, on the stage's own windows.
    private func installRecognizers() {
        recognizers = recognizers.filter { $0.value.window.window != nil }
        guard settings.openGesture != .off else { return }

        var windows = order.compactMap { declarations[$0]?.anchor?.window as UIWindow? }
        if let stage {
            windows.append(stage.ground)
            // Three quick taps on the panel are three taps on a row; only
            // the three-finger tap is unmistakable there.
            if settings.openGesture == .threeFingerTap { windows.append(stage.overlay) }
        }

        for window in windows {
            let key = ObjectIdentifier(window)
            guard recognizers[key] == nil else { continue }
            let recognizer = UITapGestureRecognizer(target: self, action: #selector(handleOpenGesture(_:)))
            recognizer.cancelsTouchesInView = false
            recognizer.delaysTouchesBegan = false
            recognizer.delaysTouchesEnded = false
            recognizer.delegate = self
            configure(recognizer)
            window.addGestureRecognizer(recognizer)
            recognizers[key] = (WeakWindow(window: window), recognizer)
        }
    }

    /// The gesture changed: start again, since which windows listen
    /// depends on it.
    private func configureRecognizers() {
        for entry in recognizers.values {
            entry.window.window?.removeGestureRecognizer(entry.recognizer)
        }
        recognizers = [:]
        installRecognizers()
    }

    private func configure(_ recognizer: UITapGestureRecognizer) {
        switch settings.openGesture {
        case .threeFingerTap:
            recognizer.numberOfTouchesRequired = 3
            recognizer.numberOfTapsRequired = 1
        case .tripleTap:
            recognizer.numberOfTouchesRequired = 1
            recognizer.numberOfTapsRequired = 3
        case .off:
            break
        }
    }

    @objc private func handleOpenGesture(_ recognizer: UITapGestureRecognizer) {
        guard recognizer.state == .ended else { return }
        Haptics.tap()
        toggle()
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}

private extension FineTuneSettings {
    /// `-FineTune.tab 2` on launch: the tab to open on.
    var launchTab: Int? {
        UserDefaults.standard.object(forKey: Key.tab) as? Int
            ?? (UserDefaults.standard.string(forKey: Key.tab)).flatMap(Int.init)
    }
}

// MARK: - The anchor

/// An invisible view planted by `.fineTune`. It tells the centre which
/// window the panel belongs to, and reports every update of the view
/// that declared it.
final class AnchorView: UIView {
    let id = UUID()

    override func didMoveToWindow() {
        super.didMoveToWindow()
        TuneCenter.shared.scheduleSync()
    }
}

struct TuneAnchor: UIViewRepresentable {
    let title: String
    let nodes: [TuneNode]
    let isPresented: Binding<Bool>
    /// Read in the declaring view's body, so a change redraws it.
    let wantsPresented: Bool

    func makeUIView(context: Context) -> AnchorView {
        let view = AnchorView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        return view
    }

    func updateUIView(_ view: AnchorView, context: Context) {
        TuneCenter.shared.declare(view.id, anchor: view, title: title, nodes: nodes, isPresented: isPresented)
    }

    static func dismantleUIView(_ view: AnchorView, coordinator: ()) {
        TuneCenter.shared.retire(view.id)
    }
}
