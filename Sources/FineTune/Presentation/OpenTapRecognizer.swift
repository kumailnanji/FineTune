import UIKit
import UIKit.UIGestureRecognizerSubclass

/// The tap that opens and closes the panel.
///
/// A three-finger tap belongs to the panel alone. Once the third finger is down, whatever else was
/// following those fingers lets go: the button under one of them, a list row, a scroll. Opening the panel
/// over a screen full of tappable things then never taps one of them as well.
final class OpenTapRecognizer: UITapGestureRecognizer {
    /// Whether enough fingers take the touch away from everything else. Off for the triple tap, whose
    /// first two taps are ordinary taps until the third arrives.
    var claimsTouches = false {
        didSet {
            // The views under the fingers hear "cancelled", not "ended", once the tap is recognised.
            cancelsTouchesInView = claimsTouches
            delaysTouchesEnded = claimsTouches
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        guard claimsTouches else { return }
        let down = (event.allTouches ?? []).filter {
            $0.window === view && $0.phase != .ended && $0.phase != .cancelled
        }
        guard down.count >= numberOfTouchesRequired else { return }
        let others = Self.recognizers(following: down, besides: self)
        guard !others.isEmpty else { return }
        // After this event has been handed round: a recognizer is not reset while it is being fed.
        Task { @MainActor in
            for other in others where other.isEnabled {
                // Off and on again cancels what it was tracking and leaves it ready for the next touch.
                other.isEnabled = false
                other.isEnabled = true
            }
        }
    }

    /// The recognizers following any of these touches that a claim takes them from: those on views, so
    /// the app's own. The ones on a window are left alone: this package's, and the system's.
    static func recognizers(following touches: some Sequence<UITouch>,
                            besides claimant: UIGestureRecognizer) -> [UIGestureRecognizer] {
        var seen: Set<ObjectIdentifier> = []
        var found: [UIGestureRecognizer] = []
        for touch in touches {
            for recognizer in touch.gestureRecognizers ?? [] {
                guard recognizer !== claimant, !(recognizer.view is UIWindow),
                      seen.insert(ObjectIdentifier(recognizer)).inserted else { continue }
                found.append(recognizer)
            }
        }
        return found
    }
}
