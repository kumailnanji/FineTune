//
//  TuneStage.swift
//  FineTune
//
//  The lift. While a panel is open the app is not covered: its windows
//  are scaled down and moved up, so the whole app (sheets, covers and
//  extra windows included) plays on in miniature above the panel, and
//  still takes touches.
//
//  Three layers, back to front:
//
//    ground    a window under the app: the backdrop colour, and the ring
//              around the lifted app
//    the app   its own windows, transformed; nothing is re-hosted
//    overlay   a window over the app holding the panel. Touches outside
//              the panel fall through to the app
//
//  Everything is placed from one number, the y of the panel's top edge
//  (see TuneGeometry), and moved by UIKit in a single animation, so the
//  app and the panel travel as one piece and a drag can pick the motion
//  up at any point.
//
//  A tap on the backdrop, beside the lifted app or between it and the
//  panel, closes the panel: it is the one place a touch means nothing
//  else.
//
//  The button at the end of the panel's header asks for the other
//  arrangement: the app left full size, and the panel lying over its
//  foot. Nothing is re-hosted for that either; the same windows are
//  simply not transformed, and the panel gains a shadow to lift it off
//  whatever is under it.
//

import SwiftUI
import UIKit

@MainActor
final class TuneStage: NSObject, UIGestureRecognizerDelegate {
    private let scene: UIWindowScene
    private let model: PanelModel
    private let settings = FineTuneSettings.shared
    private(set) var geometry: TuneGeometry

    /// The stage's own windows. The opening gesture listens on these
    /// too, so the tap that opened the panel closes it from anywhere.
    let ground: UIWindow
    let overlay: PassthroughWindow
    /// The ring around the lifted app. Screen-sized, and moved exactly
    /// as the app's windows are.
    private let ring = UIView()
    /// The panel's shadow, for when it lies over the app. Hidden behind
    /// the panel itself; only its shadow shows.
    private let shade = UIView()
    /// The panel's slot: cut to the screen's bottom corners.
    private let slot = UIView()
    /// The hairline around the panel, as a rim behind it.
    private let rim = UIView()
    private let inner = UIView()
    private let host: UIHostingController<PanelView>

    private var tracked: [Tracked] = []
    private var observers: [NSObjectProtocol] = []
    /// One per lifted window: see `holdPlacement()`.
    private var watches: [NSKeyValueObservation] = []
    private var isHolding = false
    /// The y the panel's top edge is set to (its target, mid-animation).
    private(set) var top: CGFloat
    private(set) var detent: FineTuneDetent
    private var dragStart: CGFloat = 0
    private var generation = 0
    private var isClosing = false
    private var isDown = false
    private let cornerRadius: CGFloat
    private let pixel: CGFloat

    /// Asked for by a drag that ends in the closing zone.
    var onDismissRequest: () -> Void = {}

    private struct Tracked {
        weak var window: UIWindow?
        var bounds: CGRect
        var center: CGPoint
        var transform: CGAffineTransform
        var cornerRadius: CGFloat
        var cornerCurve: CALayerCornerCurve
        var masksToBounds: Bool
    }

    init(scene: UIWindowScene, anchor: UIWindow, model: PanelModel) {
        self.scene = scene
        self.model = model
        let bounds = scene.coordinateSpace.bounds
        geometry = TuneGeometry(screen: bounds.size, safeTop: anchor.safeAreaInsets.top,
                                appSize: settings.appSize)
        top = geometry.closedTop
        detent = settings.detent
        cornerRadius = DeviceMetrics.displayCornerRadius(of: scene.screen)
        pixel = 1 / max(scene.screen.scale, 1)

        ground = GroundWindow(windowScene: scene)
        overlay = PassthroughWindow(windowScene: scene)
        host = UIHostingController(rootView: PanelView(model: model))
        super.init()

        ground.frame = bounds
        ground.windowLevel = .normal - 1
        ground.rootViewController = StageController()
        ground.rootViewController?.view.addSubview(ring)
        ring.isUserInteractionEnabled = false
        ring.layer.cornerCurve = .continuous
        // The backdrop is nothing, and a tap on nothing puts the panel
        // away. Only what misses the lifted app and the panel gets here:
        // the app's windows are above this one, and take their own.
        ground.rootViewController?.view.addGestureRecognizer(
            UITapGestureRecognizer(target: self, action: #selector(handleBackdropTap(_:))))

        overlay.frame = bounds
        overlay.windowLevel = .alert + 1
        overlay.backgroundColor = .clear
        let controller = StageController()
        overlay.rootViewController = controller
        controller.view.backgroundColor = .clear

        slot.clipsToBounds = true
        slot.layer.cornerCurve = .continuous
        slot.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        inner.clipsToBounds = true
        inner.layer.cornerCurve = .continuous
        inner.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        rim.isUserInteractionEnabled = false
        rim.layer.cornerCurve = .continuous
        rim.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]

        shade.isUserInteractionEnabled = false
        shade.layer.cornerCurve = .continuous
        shade.layer.shadowColor = UIColor.black.cgColor
        shade.layer.shadowOpacity = 0.3
        shade.layer.shadowRadius = 32
        shade.layer.shadowOffset = CGSize(width: 0, height: 10)

        controller.view.addSubview(shade)
        controller.view.addSubview(slot)
        slot.addSubview(rim)
        slot.addSubview(inner)

        host.view.backgroundColor = .clear
        host.safeAreaRegions = []
        host.sizingOptions = []
        controller.addChild(host)
        inner.addSubview(host.view)
        host.didMove(toParent: controller)
        overlay.passthrough = [controller.view, shade, slot, inner]

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.delegate = self
        pan.maximumNumberOfTouches = 1
        host.view.addGestureRecognizer(pan)

        // Three fingers on the panel are the closing gesture, not three
        // rows pressed at once: whatever the rows had begun is dropped.
        overlay.onCrowd = { [weak self] in
            guard let self, self.settings.openGesture == .threeFingerTap else { return }
            self.cancelPanelTouches()
        }
    }

    @objc private func handleBackdropTap(_ tap: UITapGestureRecognizer) {
        guard tap.state == .ended, !isClosing, !isDown else { return }
        Haptics.tap()
        onDismissRequest()
    }

    /// Cancels every gesture in flight on the panel. Switching a
    /// recogniser off and on again is how UIKit cancels one.
    private func cancelPanelTouches() {
        func visit(_ view: UIView) {
            for recognizer in view.gestureRecognizers ?? [] where recognizer.isEnabled {
                recognizer.isEnabled = false
                recognizer.isEnabled = true
            }
            view.subviews.forEach(visit)
        }
        visit(host.view)
    }

    // MARK: Opening and closing

    func open() {
        trackWindows()
        applyAppearance()
        ground.isHidden = false
        overlay.isHidden = false

        observers.append(NotificationCenter.default.addObserver(
            forName: UIWindow.didBecomeVisibleNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let window = note.object as? UIWindow else { return }
            MainActor.assumeIsolated { self?.track(window, placing: true) }
        })

        UIView.performWithoutAnimation {
            place(top: geometry.closedTop)
            overlay.layoutIfNeeded()
        }
        settle(at: detent, velocity: 0)
    }

    /// Lowers the panel and returns the app to full size, then takes
    /// the stage down. The stage keeps itself alive until it has.
    func close(velocity: CGFloat = 0, completion: @escaping () -> Void) {
        guard !isClosing else { return }
        isClosing = true
        animate(to: geometry.closedTop, velocity: velocity, bounce: 0) {
            self.tearDown()
            completion()
        }
    }

    /// Puts everything back at once, with no animation. Safe to call
    /// twice.
    func tearDown() {
        guard !isDown else { return }
        isDown = true
        generation += 1
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        watches.forEach { $0.invalidate() }
        watches = []
        // If the scene itself changed size while the panel was up, the
        // sizes recorded on the way in are out of date: a window that
        // filled the old scene is fitted to the new one instead.
        let sceneBounds = scene.coordinateSpace.bounds
        let sceneChanged = sceneBounds.size != geometry.screen
        for entry in tracked {
            guard let window = entry.window else { continue }
            window.layer.removeAllAnimations()
            window.transform = entry.transform
            if sceneChanged, entry.bounds.size == geometry.screen {
                window.frame = sceneBounds
            } else {
                window.bounds = entry.bounds
                window.center = entry.center
            }
            window.layer.cornerRadius = entry.cornerRadius
            window.layer.cornerCurve = entry.cornerCurve
            window.layer.masksToBounds = entry.masksToBounds
            refreshSafeArea(of: window)
        }
        tracked = []
        if let prompt {
            // Closed from code with the alert still up: the alert goes
            // too, and the app has key status back.
            prompt.rootViewController?.dismiss(animated: false)
            prompt.isHidden = true
            prompt.rootViewController = nil
            self.prompt = nil
            promptReturnsKeyTo?.makeKey()
        }
        overlay.isHidden = true
        ground.isHidden = true
        host.willMove(toParent: nil)
        host.view.removeFromSuperview()
        host.removeFromParent()
        overlay.rootViewController = nil
        ground.rootViewController = nil
    }

    /// UIKit zeroes the root view's bottom inset while a window is lifted
    /// and only passes the real one down again when the bounds change.
    private func refreshSafeArea(of window: UIWindow) {
        let bounds = window.bounds
        guard bounds.height > 1 else { return }
        UIView.performWithoutAnimation {
            window.bounds = CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: bounds.height - 1)
            window.bounds = bounds
            window.layoutIfNeeded()
        }
    }

    /// The settings changed: colours, and the ring.
    func applyAppearance() {
        let style = TuneStyle(settings)
        ground.backgroundColor = style.backdrop
        ground.rootViewController?.view.backgroundColor = style.backdrop
        // Lifted, the status bar is on the backdrop. Full size, it is on
        // the app again, and goes by the app's own light or dark.
        let onDark: Bool
        switch geometry.appSize {
        case .lifted: onDark = style.backdropIsDark
        case .full: onDark = tracked.first?.window?.traitCollection.userInterfaceStyle == .dark
        }
        (ground.rootViewController as? StageController)?.statusBarStyle = onDark ? .lightContent : .darkContent
        (overlay.rootViewController as? StageController)?.statusBarStyle = onDark ? .lightContent : .darkContent
        rim.backgroundColor = style.rim
        shade.backgroundColor = style.rim

        switch settings.previewFrame {
        case .bare:
            ring.backgroundColor = .clear
            ring.layer.shadowOpacity = 0
        case .ring:
            ring.backgroundColor = style.ring
            ring.layer.shadowOpacity = 0
        case .shadow:
            ring.backgroundColor = style.ring
            ring.layer.shadowColor = UIColor.black.cgColor
            ring.layer.shadowOpacity = style.backdropIsDark ? 0.6 : 0.22
            ring.layer.shadowRadius = 56
            ring.layer.shadowOffset = CGSize(width: 0, height: 28)
        }
    }

    /// The panel's resting height changed in the settings.
    func move(to detent: FineTuneDetent) {
        guard !isClosing, detent != self.detent else { return }
        settle(at: detent, velocity: 0)
    }

    /// The app is to lift, or to stay full size. The panel's edge stays
    /// where it is; the app grows under it or shrinks back above it, in
    /// one spring.
    func resize(to appSize: FineTuneAppSize) {
        guard !isClosing, appSize != geometry.appSize else { return }
        geometry.appSize = appSize
        applyAppearance()
        animate(to: top, velocity: 0, bounce: 0.2, duration: 0.52)
    }

    // MARK: Pictures

    /// The app's window that fills the screen.
    private var appWindow: UIWindow? {
        let windows = tracked.compactMap(\.window)
        return windows.first { $0.bounds.size == geometry.screen } ?? windows.first
    }

    /// The app as it is drawn now, whole, whatever size it is shown at.
    /// One pixel to a point is plenty for a picture a sixth the width
    /// of the screen. `fresh` waits for what was just set to be drawn.
    func pictureOfApp(scale: CGFloat = 1, fresh: Bool) -> UIImage? {
        guard let window = appWindow, window.bounds.width > 0 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        return UIGraphicsImageRenderer(size: window.bounds.size, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: fresh)
        }
    }

    private var cover: UIImageView?

    /// Holds a still of the app exactly over it, so the app can be set
    /// to one thing after another underneath without that showing.
    func setFrozen(_ frozen: Bool) {
        cover?.removeFromSuperview()
        cover = nil
        guard frozen, let window = appWindow, let view = overlay.rootViewController?.view,
              let still = pictureOfApp(scale: scene.screen.scale, fresh: false) else { return }
        let cover = UIImageView(image: still)
        cover.frame = window.frame
        cover.layer.cornerRadius = window.layer.cornerRadius * window.transform.a
        cover.layer.cornerCurve = .continuous
        cover.layer.masksToBounds = true
        cover.isUserInteractionEnabled = false
        view.insertSubview(cover, at: 0)
        self.cover = cover
    }

    // MARK: Asking for a name

    /// The window of the alert that asks for a name, while it is up,
    /// and the window that was key before it.
    private var prompt: UIWindow?
    private weak var promptReturnsKeyTo: UIWindow?

    /// Asks for a name in a system alert.
    ///
    /// The panel's window never takes key status, and a text field gets
    /// the keyboard only in the key window. So the alert has a window of
    /// its own, which is key for as long as the alert is up and hands
    /// key status back to the app when it goes.
    func askName(current: String, done: @escaping @MainActor (String?) -> Void) {
        guard prompt == nil, !isDown, !isClosing else { return done(nil) }
        let window = PromptWindow(windowScene: scene)
        window.frame = scene.coordinateSpace.bounds
        window.windowLevel = overlay.windowLevel + 1
        window.backgroundColor = .clear
        window.overrideUserInterfaceStyle = overlay.overrideUserInterfaceStyle
        let controller = StageController()
        controller.view.backgroundColor = .clear
        window.rootViewController = controller
        prompt = window
        let appKey = scene.keyWindow
        promptReturnsKeyTo = appKey
        window.makeKeyAndVisible()

        let alert = UIAlertController(title: "Rename variant", message: nil, preferredStyle: .alert)
        alert.addTextField { field in
            field.text = current
            field.placeholder = "Name"
            field.autocapitalizationType = .sentences
            field.clearButtonMode = .whileEditing
            field.returnKeyType = .done
            field.accessibilityIdentifier = "FineTune.variantName"
        }
        let finish: (String?) -> Void = { [weak self] name in
            window.isHidden = true
            window.rootViewController = nil
            self?.prompt = nil
            appKey?.makeKey()
            done(name)
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in finish(nil) })
        let rename = UIAlertAction(title: "Rename", style: .default) { [weak alert] _ in
            finish(alert?.textFields?.first?.text)
        }
        alert.addAction(rename)
        alert.preferredAction = rename
        controller.present(alert, animated: true)
    }

    // MARK: Windows

    private func trackWindows() {
        for window in scene.windows where !window.isHidden {
            track(window, placing: false)
        }
    }

    private func isAppWindow(_ window: UIWindow) -> Bool {
        guard !(window is StageWindow), window.windowScene === scene else { return false }
        // The keyboard and the text effects window stay where they are.
        let name = NSStringFromClass(type(of: window))
        return !(name.contains("Keyboard") || name.contains("TextEffects") || name.hasPrefix("_UI"))
    }

    private func track(_ window: UIWindow, placing: Bool) {
        guard isAppWindow(window), !tracked.contains(where: { $0.window === window }) else { return }
        tracked.append(Tracked(window: window, bounds: window.bounds,
                               center: window.center, transform: window.transform,
                               cornerRadius: window.layer.cornerRadius, cornerCurve: window.layer.cornerCurve,
                               masksToBounds: window.layer.masksToBounds))
        watches.append(window.layer.observe(\.bounds) { [weak self] _, _ in
            // Not from inside the change: UIKit is part-way through
            // re-fitting the window, and a window resized under it there
            // is left with nothing drawn in it. Once it has finished.
            DispatchQueue.main.async { self?.holdPlacement() }
        })
        // Only a window that fills the screen takes the screen's corners.
        if window.bounds.size == geometry.screen {
            window.layer.cornerRadius = cornerRadius
            window.layer.cornerCurve = .continuous
            window.layer.masksToBounds = true
        }
        if placing {
            UIView.performWithoutAnimation { place(top: top) }
        }
    }

    // MARK: Placing

    /// Keeps the lifted windows where the stage put them.
    ///
    /// UIKit fits a window's frame back to the scene whenever the scene
    /// works out its windows again; a change of key window is enough.
    /// With the lift's scale on the window, a frame the size of the
    /// screen means bounds over twice the screen: the app lays itself
    /// out huge and is drawn small, filling the display. The stage's own
    /// windows refuse to become key, which removes the usual cause; this
    /// puts things right whatever else sets it off (an app that shows a
    /// window of its own, say).
    private func holdPlacement() {
        guard !isDown, !isHolding else { return }
        // The scene really did change size (a rotation, a resized
        // window): there is nothing to hold on to. Close instead.
        guard scene.coordinateSpace.bounds.size == geometry.screen else {
            if !isClosing { onDismissRequest() }
            return
        }
        let preview = geometry.preview(top: top)
        let moved = tracked.contains { entry in
            guard let window = entry.window else { return false }
            let home = preview.map(entry.center)
            return window.bounds.size != entry.bounds.size
                || abs(window.center.x - home.x) > 0.5 || abs(window.center.y - home.y) > 0.5
        }
        guard moved else { return }
        isHolding = true
        UIView.performWithoutAnimation {
            for entry in tracked {
                entry.window?.bounds = entry.bounds
            }
            place(top: top)
        }
        isHolding = false
    }

    /// Sets every frame for the panel's top edge at `top`.
    private func place(top newTop: CGFloat) {
        top = newTop
        let g = geometry
        let screen = g.screen
        // In the closing zone the whole card slides off as one piece.
        let slide = max(0, newTop - g.lowestTop)
        let hostTop = min(newTop, g.lowestTop)

        let slotSize = CGSize(width: screen.width - g.edge * 2, height: screen.height - g.edge)
        slot.bounds = CGRect(origin: .zero, size: slotSize)
        slot.center = CGPoint(x: screen.width / 2, y: slide + slotSize.height / 2)
        slot.layer.cornerRadius = max(cornerRadius - g.edge, 18)

        rim.frame = CGRect(x: 0, y: hostTop, width: slotSize.width, height: slotSize.height - hostTop + 80)
        rim.layer.cornerRadius = TuneStyle.panelTopRadius + pixel

        // Exactly behind the panel's card, with the rounder of its two
        // radii so that no corner of it shows.
        shade.frame = CGRect(x: g.edge, y: slide + hostTop, width: slotSize.width,
                             height: max(slotSize.height - hostTop, 0))
        shade.layer.cornerRadius = max(slot.layer.cornerRadius, TuneStyle.panelTopRadius)
        shade.alpha = g.appSize == .full ? 1 : 0

        inner.frame = CGRect(x: pixel, y: 0, width: slotSize.width - pixel * 2, height: slotSize.height - pixel)
        inner.layer.cornerRadius = max(cornerRadius - g.edge - pixel, 18)

        host.view.frame = CGRect(x: 0, y: hostTop + pixel, width: inner.bounds.width, height: hostHeight)

        // What is pinned to the panel's foot follows it: at once under a
        // finger, and with the panel's own spring when it settles.
        let floor = bottomInset(top: newTop)
        if abs(model.floor.inset - floor) > 0.5 {
            if UIView.inheritedAnimationDuration > 0 {
                withAnimation(.spring(duration: 0.46, bounce: 0.14)) { model.floor.inset = floor }
            } else {
                model.floor.inset = floor
            }
        }

        let preview = g.preview(top: newTop)
        for entry in tracked {
            guard let window = entry.window else { continue }
            window.center = preview.map(entry.center)
            window.transform = entry.transform.scaledBy(x: preview.scale, y: preview.scale)
        }

        // The ring: the screen, grown a little, under the app.
        let grow: CGFloat = 2.5
        ring.bounds = CGRect(x: 0, y: 0, width: screen.width + grow * 2, height: screen.height + grow * 2)
        ring.layer.cornerRadius = cornerRadius + grow
        ring.center = preview.map(CGPoint(x: screen.width / 2, y: screen.height / 2))
        ring.transform = CGAffineTransform(scaleX: preview.scale, y: preview.scale)
    }

    /// The host is as tall as the tallest panel, plus the rubber band's
    /// reach; lower detents leave its foot below the screen.
    private var hostHeight: CGFloat {
        geometry.screen.height - geometry.edge - geometry.highestTop + 64
    }

    /// Room under the last row: the hidden foot, and the home indicator.
    private func bottomInset(top: CGFloat) -> CGFloat {
        let visible = geometry.screen.height - geometry.edge - min(top, geometry.lowestTop)
        return max(hostHeight - visible, 0) + 30
    }

    // MARK: Moving

    private func settle(at detent: FineTuneDetent, velocity: CGFloat) {
        self.detent = detent
        model.bottomInset = bottomInset(top: geometry.top(detent))
        animate(to: geometry.top(detent), velocity: velocity, bounce: 0.14)
    }

    private func animate(to target: CGFloat, velocity: CGFloat, bounce: CGFloat, duration: TimeInterval = 0.46,
                         completion: (() -> Void)? = nil) {
        generation += 1
        let token = generation
        let distance = target - top
        let relative = abs(distance) > 1 ? velocity / distance : 0
        let reduced = UIAccessibility.isReduceMotionEnabled
        UIView.animate(
            springDuration: reduced ? 0.3 : duration,
            bounce: reduced ? 0 : bounce,
            initialSpringVelocity: reduced ? 0 : max(min(relative, 30), -30),
            delay: 0,
            options: [.allowUserInteraction, .beginFromCurrentState]
        ) {
            self.place(top: target)
        } completion: { _ in
            // Held strongly: a closing stage has no other owner.
            guard self.generation == token else { return }
            completion?()
        }
    }

    /// Where the panel's top edge is on screen right now, mid-flight.
    private var visibleTop: CGFloat {
        guard let slotLayer = slot.layer.presentation(), let rimLayer = rim.layer.presentation() else { return top }
        return slotLayer.frame.minY + rimLayer.frame.minY
    }

    private func halt() {
        let current = visibleTop
        generation += 1
        ([shade, slot, rim, inner, host.view, ring] + tracked.compactMap(\.window)).forEach { $0.layer.removeAllAnimations() }
        place(top: current)
    }

    // MARK: Dragging the panel

    @objc private func handlePan(_ pan: UIPanGestureRecognizer) {
        guard !isClosing else { return }
        switch pan.state {
        case .began:
            halt()
            dragStart = top
            // Every row stays reachable while the height is in play.
            model.bottomInset = bottomInset(top: geometry.highestTop)
        case .changed:
            let raw = dragStart + pan.translation(in: overlay).y
            UIView.performWithoutAnimation {
                place(top: min(geometry.rubberBanded(raw), geometry.closedTop))
            }
        case .ended, .cancelled:
            let velocity = pan.velocity(in: overlay).y
            switch geometry.target(top: top, velocity: velocity) {
            case .dismiss:
                onDismissRequest()
            case let .detent(next):
                if next != detent { Haptics.tick() }
                settle(at: next, velocity: velocity)
                settings.detent = next
            }
        default:
            break
        }
    }

    /// The panel is dragged by its header; the rest scrolls.
    func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
        let start = pan.location(in: host.view)
        let velocity = pan.velocity(in: host.view)
        return start.y <= TuneStyle.headerHeight && abs(velocity.y) > abs(velocity.x)
    }
}

// MARK: - Windows

/// The stage's own windows, as opposed to the app's.
protocol StageWindow: UIWindow {}

/// A window that only takes the touches meant for the panel.
final class PassthroughWindow: UIWindow, StageWindow {
    /// The app keeps the key window. A touch on a window that can take
    /// it would move it here, and UIKit re-fits every window in the
    /// scene when the key window changes (see `holdPlacement()`).
    override var canBecomeKey: Bool { false }

    /// Views that are see-through to touches.
    var passthrough: [UIView] = []
    /// Called once each time a third finger comes down on the window.
    var onCrowd: (() -> Void)?
    private var isCrowded = false

    override func sendEvent(_ event: UIEvent) {
        if event.type == .touches, let touches = event.allTouches {
            let down = touches.filter { $0.window === self && $0.phase != .ended && $0.phase != .cancelled }
            if down.count >= 3, !isCrowded {
                isCrowded = true
                onCrowd?()
            } else if down.isEmpty {
                isCrowded = false
            }
        }
        super.sendEvent(event)
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let view = super.hitTest(point, with: event) else { return nil }
        return passthrough.contains { $0 === view } ? nil : view
    }
}

/// The window of an alert that needs the keyboard: the one stage window
/// that does take key status, and only while its alert is up.
private final class PromptWindow: UIWindow, StageWindow {}

/// The backdrop's window. Like the panel's, it never takes key status.
private final class GroundWindow: UIWindow, StageWindow {
    override var canBecomeKey: Bool { false }
}

private final class StageController: UIViewController {
    var statusBarStyle: UIStatusBarStyle = .lightContent {
        didSet { setNeedsStatusBarAppearanceUpdate() }
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { statusBarStyle }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }
}

enum DeviceMetrics {
    /// The radius of the display's corners. UIKit knows it but does not
    /// say so publicly; when it cannot be read, a typical value stands
    /// in (and the lifted app's corners are simply a little off).
    @MainActor
    static func displayCornerRadius(of screen: UIScreen) -> CGFloat {
        let key = ["_display", "Corner", "Radius"].joined()
        guard screen.responds(to: NSSelectorFromString(key)),
              let radius = screen.value(forKey: key) as? CGFloat, radius > 0
        else {
            return screen.bounds.height > 700 ? 47 : 0
        }
        return radius
    }
}
