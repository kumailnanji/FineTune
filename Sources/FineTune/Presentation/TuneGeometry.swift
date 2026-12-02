//
//  TuneGeometry.swift
//  FineTune
//
//  Where everything goes, as arithmetic. Everything hangs off one
//  number: the y of the panel's top edge. From it come the panel's frame
//  and the size and place of the lifted app, so the two can never drift
//  apart: move the panel's edge and the app follows.
//
//  Closed, the edge is at the bottom of the screen and the app is full
//  size. As the edge rises to the lowest detent the app shrinks and
//  lifts toward its place under the status bar; above that, the app is
//  whatever size fits between the status bar and the panel.
//
//  That is the lifted app. Asked to stay full size (`appSize`), the app
//  does not move at all and the panel's edge rises over it.
//

import CoreGraphics

struct TuneGeometry: Equatable {
    /// The screen, in points.
    var screen: CGSize
    /// The top safe-area inset: the status bar, or the island.
    var safeTop: CGFloat
    /// How far the panel sits from the screen's sides and bottom.
    var edge: CGFloat = 6
    /// Between the lifted app and the panel.
    var gap: CGFloat = 12
    /// Whether the app lifts above the panel or stays full size under it.
    var appSize: FineTuneAppSize = .lifted

    /// Where the lifted app's top edge rests: just under the island.
    var previewTop: CGFloat { max(safeTop - 4, 24) }

    /// The edge's y with the panel fully away.
    var closedTop: CGFloat { screen.height }

    func panelHeight(_ detent: FineTuneDetent) -> CGFloat {
        (screen.height * detent.fraction).rounded()
    }

    /// The y of the panel's top edge at a detent.
    func top(_ detent: FineTuneDetent) -> CGFloat {
        screen.height - edge - panelHeight(detent)
    }

    /// The detent the panel rests lowest at: the edge of the closing zone.
    var lowestTop: CGFloat { top(.compact) }
    var highestTop: CGFloat { top(.tall) }

    /// The scale at which the app fits between the status bar and a
    /// panel whose top edge is at `top`.
    private func fitScale(_ top: CGFloat) -> CGFloat {
        max((top - gap - previewTop) / screen.height, 0.18)
    }

    /// The app while the panel's edge is at `top`: its scale, and its
    /// frame on screen.
    func preview(top: CGFloat) -> Preview {
        guard appSize == .lifted else {
            return Preview(scale: 1, frame: CGRect(origin: .zero, size: screen))
        }
        let scale: CGFloat
        let y: CGFloat
        if top >= lowestTop {
            // The closing zone: from full size to the lowest detent's fit.
            let travel = max(closedTop - lowestTop, 1)
            let progress = min(max((closedTop - top) / travel, 0), 1)
            scale = 1 + (fitScale(lowestTop) - 1) * progress
            y = previewTop * progress
        } else {
            scale = fitScale(top)
            y = previewTop
        }
        let size = CGSize(width: screen.width * scale, height: screen.height * scale)
        return Preview(scale: scale, frame: CGRect(x: (screen.width - size.width) / 2, y: y,
                                                    width: size.width, height: size.height))
    }

    struct Preview: Equatable {
        var scale: CGFloat
        var frame: CGRect

        /// Where a point of the full-size screen lands.
        func map(_ point: CGPoint) -> CGPoint {
            CGPoint(x: frame.minX + point.x * scale, y: frame.minY + point.y * scale)
        }
    }

    /// Past the highest detent the edge follows the finger less and less.
    func rubberBanded(_ top: CGFloat) -> CGFloat {
        guard top < highestTop else { return top }
        let over = highestTop - top
        return highestTop - 48 * (1 - 1 / (over / 48 * 0.55 + 1))
    }

    enum Target: Equatable {
        case detent(FineTuneDetent)
        case dismiss
    }

    /// Where the panel settles when let go at `top`, moving at
    /// `velocity` points a second (positive is down).
    func target(top: CGFloat, velocity: CGFloat) -> Target {
        let projected = top + velocity * 0.16
        let closingZone = closedTop - lowestTop
        if projected > lowestTop + closingZone * 0.42 { return .dismiss }
        if velocity > 1400, top > lowestTop - 24 { return .dismiss }
        let nearest = FineTuneDetent.allCases.min { abs(self.top($0) - projected) < abs(self.top($1) - projected) }
        return .detent(nearest ?? .regular)
    }

    /// The detent nearest to where the edge is now.
    func nearestDetent(to top: CGFloat) -> FineTuneDetent {
        FineTuneDetent.allCases.min { abs(self.top($0) - top) < abs(self.top($1) - top) } ?? .regular
    }
}
