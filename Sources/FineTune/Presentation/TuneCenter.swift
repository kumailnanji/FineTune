//
//  TuneCenter.swift
//  FineTune
//
//  Keeps track of every panel a screen has declared, decides which one
//  is showing, and owns the stage while one is. Views never talk to the
//  stage; they declare a panel with `.fineTune` and the anchor that
//  modifier plants reports here on every update.
//
//  There is one more panel a screen does not declare: the ambient one
//  (`FineTuner.setAmbientPanel`). It belongs to the app, not to a
//  screen. Its content is a closure, asked again whenever it may have
//  changed, so what it shows can follow what is on screen. It opens
//  where no screen has a panel of its own, and joins the end of a
//  screen's panel where one does.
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

    /// The panel that belongs to no screen.
    private struct Ambient {
        var title: String
        var emptyTitle: String?
        var emptyMessage: String?
        var content: @MainActor () -> [TuneNode]
    }

    /// What is on the stage.
    private enum Presented: Equatable {
        case declared(UUID)
        case ambient
    }

    private var declarations: [UUID: Declaration] = [:]
    /// Oldest first: the last panel declared is the one a gesture opens.
    private var order: [UUID] = []
    private var ambient: Ambient?
    private var ambientWantsPresented = false
    /// Scenes whose windows listen for the gesture whether or not a
    /// screen in them has declared a panel.
    private var attachedScenes: [WeakScene] = []
    private var presented: Presented?
    /// The panel last on show: the one the variants still describe.
    private var lastShown: Presented?
    private var stage: TuneStage?
    /// A stage on its way down. A new panel takes it down at once, so
    /// two stages never move the same windows.
    private var closing: TuneStage?
    private var syncScheduled = false
    private var didAutoOpen = false
    private var recognizers: [ObjectIdentifier: (window: WeakWindow, recognizer: OpenTapRecognizer)] = [:]
    private var subscriptions: Set<AnyCancellable> = []
    private var windowObservers: [NSObjectProtocol] = []
    private var lastState = FineTuneState(isPresented: false, pageID: nil, pageTitle: nil)

    /// Told whenever the panel opens, closes, or turns to another page.
    var onStateChange: (@MainActor (FineTuneState) -> Void)?

    private struct WeakWindow {
        weak var window: UIWindow?
    }

    private struct WeakScene {
        weak var scene: UIWindowScene?
    }

    var isPresented: Bool { presented != nil }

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

        // The open tab, for whoever follows along (`onStateChange`).
        model.$selectedPage
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.publishState() }
            .store(in: &subscriptions)
    }

    // MARK: Declarations

    /// Called by an anchor on every update of the view that declared it.
    func declare(_ id: UUID, anchor: AnchorView, title: String, nodes: [TuneNode], isPresented: Binding<Bool>) {
        if declarations[id] == nil { order.append(id) }
        declarations[id] = Declaration(anchor: anchor, title: title, nodes: nodes, isPresented: isPresented,
                                       wantsPresented: isPresented.wrappedValue)
        model.variants.prewarm(title: title)
        scheduleSync()
    }

    func retire(_ id: UUID) {
        declarations[id] = nil
        order.removeAll { $0 == id }
        scheduleSync()
    }

    // MARK: The ambient panel

    func setAmbient(title: String, emptyTitle: String?, emptyMessage: String?,
                    content: @escaping @MainActor () -> [TuneNode]) {
        ambient = Ambient(title: title, emptyTitle: emptyTitle, emptyMessage: emptyMessage, content: content)
        scheduleSync()
    }

    func removeAmbient() {
        ambient = nil
        ambientWantsPresented = false
        scheduleSync()
    }

    /// The gesture is to work in this scene even where no screen has
    /// declared a panel: the ambient panel needs somewhere to listen.
    func attach(to scene: UIWindowScene) {
        attachedScenes.removeAll { $0.scene == nil }
        guard !attachedScenes.contains(where: { $0.scene === scene }) else { return }
        attachedScenes.append(WeakScene(scene: scene))
        observeWindows()
        scheduleSync()
    }

    /// Windows come and go, and an app may clear the recognisers off a
    /// window it owns: look again whenever either may have happened.
    private func observeWindows() {
        guard windowObservers.isEmpty else { return }
        let names = [UIWindow.didBecomeVisibleNotification, UIWindow.didBecomeKeyNotification,
                     UIApplication.didBecomeActiveNotification]
        for name in names {
            windowObservers.append(NotificationCenter.default.addObserver(
                forName: name, object: nil, queue: .main
            ) { [weak self] _ in
                // After every other observer of the same notification
                // has had its turn.
                DispatchQueue.main.async { self?.scheduleSync() }
            })
        }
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

        let declared = order.last { id in
            guard let declaration = declarations[id] else { return false }
            return declaration.wantsPresented && declaration.anchor?.window != nil
        }
        let wanted: Presented? = declared.map(Presented.declared)
            ?? (ambientWantsPresented && ambient != nil && ambientScene != nil ? .ambient : nil)

        if wanted != presented {
            if let wanted {
                present(wanted)
            } else {
                closeStage()
            }
        } else if let presented, let spec = spec(for: presented) {
            model.show(spec)
            publishState()
        }
        model.variants.setInFront(variantsDescribeFront)
    }

    /// Whether the panel last shown is the one that would open now: its
    /// screen is still there, and no other has come in front of it.
    private var variantsDescribeFront: Bool {
        guard presented == nil else { return true }
        let front = order.last { declarations[$0]?.anchor?.window != nil }
        switch lastShown {
        case let .declared(id): return front == id
        case .ambient: return front == nil && ambient != nil
        case nil: return false
        }
    }

    /// The description on show: a screen's own pages, then the ambient
    /// ones.
    private func spec(for presented: Presented) -> PanelSpec? {
        switch presented {
        case let .declared(id):
            guard let declaration = declarations[id] else { return nil }
            // The app's pages come after the screen's own. They belong
            // to no one screen, so no screen's variant holds their dials.
            let shared = (ambient?.content() ?? []).compactMap(\.outsideVariants)
            return PanelSpec(title: declaration.title, nodes: declaration.nodes + shared)
        case .ambient:
            guard let ambient else { return nil }
            return PanelSpec(title: ambient.title, nodes: ambient.content())
        }
    }

    /// The scene the ambient panel opens in: the one in front.
    private var ambientScene: UIWindowScene? {
        let scenes = attachedScenes.compactMap(\.scene)
        return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    }

    // MARK: Presenting

    private func present(_ target: Presented) {
        let scene: UIWindowScene
        let window: UIWindow
        switch target {
        case let .declared(id):
            guard let anchorWindow = declarations[id]?.anchor?.window, let anchorScene = anchorWindow.windowScene
            else { return }
            scene = anchorScene
            window = anchorWindow
        case .ambient:
            guard let ambientScene, let front = Self.appWindows(in: ambientScene).first else { return }
            scene = ambientScene
            window = ambientScene.keyWindow.flatMap { Self.isAppWindow($0) ? $0 : nil } ?? front
        }
        guard let spec = spec(for: target) else { return }

        // Another panel was showing: it gives way without a second lift.
        if let previous = presented, previous != target { withdraw(previous) }

        presented = target
        lastShown = target
        if let ambient {
            if let emptyTitle = ambient.emptyTitle { model.emptyTitle = emptyTitle }
            if let emptyMessage = ambient.emptyMessage { model.emptyMessage = emptyMessage }
        }
        model.variants.willOpen()
        model.show(spec, initialPage: settings.launchTab)

        if stage == nil {
            closing?.tearDown()
            closing = nil
            let stage = TuneStage(scene: scene, anchor: window, model: model)
            stage.onDismissRequest = { [weak self] in self?.dismissPresented() }
            self.stage = stage
            // Variants take their pictures from the app's own window.
            let bounds = scene.coordinateSpace.bounds
            if bounds.width > 0 { model.variants.screen = bounds.size }
            model.variants.takePicture = { [weak stage] fresh in stage?.pictureOfApp(fresh: fresh) }
            model.variants.freeze = { [weak stage] frozen in stage?.setFrozen(frozen) }
            model.variants.askName = { [weak stage] current, done in
                guard let stage else { return done(nil) }
                stage.askName(current: current, done: done)
            }
            stage.open()
            installRecognizers()
        }
        publishState()
    }

    /// Takes back the wish to be on show, without touching the stage.
    private func withdraw(_ target: Presented) {
        switch target {
        case let .declared(id):
            declarations[id]?.wantsPresented = false
            declarations[id]?.isPresented.wrappedValue = false
        case .ambient:
            ambientWantsPresented = false
        }
    }

    /// The panel asked to close: a drag down, or the gesture.
    func dismissPresented() {
        guard let presented else { return }
        withdraw(presented)
        closeStage()
    }

    private func closeStage() {
        presented = nil
        model.variants.didClose()
        model.remember()
        publishState()
        guard let stage else { return }
        self.stage = nil
        closing = stage
        stage.close { [weak self] in
            if self?.closing === stage { self?.closing = nil }
        }
    }

    /// Opens the panel declared last among those on screen, or the
    /// ambient panel where no screen has one.
    func presentLatest() {
        guard presented == nil else { return }
        if let id = order.last(where: { declarations[$0]?.anchor?.window != nil }) {
            declarations[id]?.wantsPresented = true
            declarations[id]?.isPresented.wrappedValue = true
        } else if ambient != nil, ambientScene != nil {
            ambientWantsPresented = true
        } else {
            return
        }
        scheduleSync()
    }

    func toggle() {
        if presented == nil {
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

    // MARK: Following along

    private func publishState() {
        let page = presented == nil ? nil : model.page
        let state = FineTuneState(isPresented: presented != nil, pageID: page?.key, pageTitle: page?.title)
        guard state != lastState else { return }
        lastState = state
        onStateChange?(state)
    }

    // MARK: The opening gesture

    /// The gesture listens on every window a panel was declared in, on
    /// every window of an attached scene and, while a panel is open, on
    /// the stage's own windows.
    private func installRecognizers() {
        recognizers = recognizers.filter { $0.value.window.window != nil }
        guard settings.openGesture != .off else { return }

        var windows = order.compactMap { declarations[$0]?.anchor?.window as UIWindow? }
        if ambient != nil {
            for scene in attachedScenes.compactMap(\.scene) {
                windows.append(contentsOf: Self.appWindows(in: scene))
            }
        }
        if let stage {
            windows.append(stage.ground)
            // Three quick taps on the panel are three taps on a row; only
            // the three-finger tap is unmistakable there.
            if settings.openGesture == .threeFingerTap { windows.append(stage.overlay) }
        }

        for window in windows {
            let key = ObjectIdentifier(window)
            // Still on its window: an app that sweeps a window's
            // recognisers away takes this one with them.
            if let existing = recognizers[key], existing.recognizer.view === window { continue }
            let recognizer = OpenTapRecognizer(target: self, action: #selector(handleOpenGesture(_:)))
            recognizer.delaysTouchesBegan = false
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

    private func configure(_ recognizer: OpenTapRecognizer) {
        switch settings.openGesture {
        case .threeFingerTap:
            recognizer.numberOfTouchesRequired = 3
            recognizer.numberOfTapsRequired = 1
            // Three fingers are never meant for the app: they do not also tap what is under them.
            recognizer.claimsTouches = true
        case .tripleTap:
            recognizer.numberOfTouchesRequired = 1
            recognizer.numberOfTapsRequired = 3
            // Each of the three is an ordinary tap until the last: the app keeps them.
            recognizer.claimsTouches = false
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

    // MARK: Windows

    /// The app's own windows in a scene: not the stage's, and not the
    /// system's (the keyboard, text effects).
    static func appWindows(in scene: UIWindowScene) -> [UIWindow] {
        scene.windows.filter { !$0.isHidden && isAppWindow($0) }
    }

    static func isAppWindow(_ window: UIWindow) -> Bool {
        if window is StageWindow { return false }
        let name = NSStringFromClass(type(of: window))
        return !(name.contains("Keyboard") || name.contains("TextEffects") || name.hasPrefix("_UI"))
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
