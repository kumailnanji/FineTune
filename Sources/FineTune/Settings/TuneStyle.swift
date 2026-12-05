//
//  TuneStyle.swift
//  FineTune
//
//  The settings resolved into numbers and colours. Every row reads its
//  metrics from here, so one spatial system holds across every control:
//  the same height, the same inset for a label and for a value, the same
//  radius, and an inner radius that stays concentric with it.
//

import SwiftUI
import UIKit

struct TuneStyle {
    // MARK: Colour

    /// What the panel's native pieces (menus) should follow.
    var scheme: ColorScheme
    var panel: Color
    /// The panel's hairline edge: an opaque colour, drawn as a rim.
    var rim: UIColor
    var row: Color
    var rowPressed: Color
    /// A slider's fill, and the well behind segments and step buttons.
    var fill: Color
    var fillActive: Color
    var primary: Color
    var secondary: Color
    var tertiary: Color
    /// The one accent: the inverse of the panel.
    var accent: Color
    var onAccent: Color
    var destructive: Color
    /// A dial moved and not yet saved in a variant.
    var unsaved: Color
    /// The ground the lifted app sits on.
    var backdrop: UIColor
    /// The ring around the lifted app.
    var ring: UIColor
    /// Whether the ground is dark, for the status bar.
    var backdropIsDark: Bool

    // MARK: Metrics

    var rowHeight: CGFloat
    var rowRadius: CGFloat
    /// Between rows in a section.
    var rowGap: CGFloat = 6
    /// A row's own horizontal padding: where labels and values sit.
    var rowInset: CGFloat = 16
    /// How far an embedded control (segments, step buttons) sits from
    /// the row's edge. Its radius is the row's minus this.
    var controlInset: CGFloat = 6
    /// The panel's horizontal padding.
    var gutter: CGFloat = 16
    var sectionGap: CGFloat = 14
    var labelSize: CGFloat
    var tabs: FineTuneTabStyle
    var slider: FineTuneSliderStyle

    var controlHeight: CGFloat { rowHeight - controlInset * 2 }
    var controlRadius: CGFloat { max(rowRadius - controlInset, 4) }

    var labelFont: Font { .system(size: labelSize, weight: .medium) }
    var valueFont: Font { .system(size: labelSize, weight: .medium, design: .monospaced) }
    var choiceFont: Font { .system(size: labelSize, weight: .semibold) }
    var captionFont: Font { .system(size: 13, weight: .regular) }
    var sectionFont: Font { .system(size: 13, weight: .semibold) }
    var tabFont: Font { .system(size: 15, weight: .semibold) }

    // MARK: Fixed geometry

    /// The panel's top corners.
    static let panelTopRadius: CGFloat = 32
    /// The header: the grabber, then the tabs.
    static let headerHeight: CGFloat = 64

    @MainActor
    init(_ settings: FineTuneSettings) {
        self.init(look: settings.look, density: settings.density, corners: settings.corners,
                  tabs: settings.tabs, slider: settings.slider)
    }

    init(look: FineTuneLook = .dark, density: FineTuneDensity = .regular, corners: FineTuneCorners = .round,
         tabs: FineTuneTabStyle = .pills, slider: FineTuneSliderStyle = .fill) {
        switch look {
        case .dark:
            scheme = .dark
            panel = Color(white: 0.129)
            rim = UIColor(white: 0.215, alpha: 1)
            row = Color.white.opacity(0.055)
            rowPressed = Color.white.opacity(0.10)
            fill = Color.white.opacity(0.11)
            fillActive = Color.white.opacity(0.19)
            primary = Color.white.opacity(0.92)
            secondary = Color.white.opacity(0.62)
            tertiary = Color.white.opacity(0.34)
            accent = Color(white: 0.95)
            onAccent = Color(white: 0.10)
            destructive = Color(red: 1.0, green: 0.42, blue: 0.38)
            unsaved = Color(red: 0.04, green: 0.52, blue: 1.0)
            backdrop = .black
            ring = UIColor(white: 1, alpha: 0.16)
            backdropIsDark = true
        case .light:
            scheme = .light
            panel = Color(red: 0.961, green: 0.957, blue: 0.941)
            rim = UIColor(red: 0.89, green: 0.885, blue: 0.865, alpha: 1)
            row = Color.black.opacity(0.045)
            rowPressed = Color.black.opacity(0.085)
            fill = Color.black.opacity(0.09)
            fillActive = Color.black.opacity(0.16)
            primary = Color(white: 0.12)
            secondary = Color(white: 0.12).opacity(0.62)
            tertiary = Color(white: 0.12).opacity(0.36)
            accent = Color(white: 0.12)
            onAccent = Color.white
            destructive = Color(red: 0.80, green: 0.18, blue: 0.14)
            unsaved = Color(red: 0.0, green: 0.48, blue: 1.0)
            backdrop = UIColor(red: 0.878, green: 0.871, blue: 0.847, alpha: 1)
            ring = UIColor(white: 0, alpha: 0.14)
            backdropIsDark = false
        }

        switch density {
        case .compact:
            rowHeight = 44
            labelSize = 15
        case .regular:
            rowHeight = 52
            labelSize = 16
        case .roomy:
            rowHeight = 60
            labelSize = 17
        }

        switch corners {
        case .round: rowRadius = (rowHeight * 0.31).rounded()
        case .soft: rowRadius = 10
        case .square: rowRadius = 5
        }

        self.tabs = tabs
        self.slider = slider
    }
}

extension EnvironmentValues {
    @Entry var tuneStyle = TuneStyle()
    /// Draws rows as they look under a finger. Only specimens set it.
    @Entry var tuneDrawnHeld = false
    /// Puts the row's dial back, when it has somewhere to go back to: a
    /// double tap on the row's label does it.
    @Entry var tuneLabelReset: LabelReset? = nil
}

/// The way back for one row's dial, handed to the row's label.
struct LabelReset {
    let run: @MainActor () -> Void
}
