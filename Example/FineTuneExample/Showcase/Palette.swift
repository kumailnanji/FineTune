//
//  Palette.swift
//  FineTuneExample
//
//  The example's own colours, in both appearances. Greys only: the one
//  colour on a page is whatever the tiles are tinted.
//

import SwiftUI
import UIKit

enum Palette {
    static let ink = Color(light: UIColor(white: 0.12, alpha: 1), dark: UIColor(white: 0.96, alpha: 1))
    static let secondary = Color(light: UIColor(white: 0.12, alpha: 0.6), dark: UIColor(white: 0.96, alpha: 0.6))
    static let placeholder = Color(light: UIColor(white: 0.12, alpha: 0.36), dark: UIColor(white: 0.96, alpha: 0.36))
    static let pageWhite = Color(light: .white, dark: UIColor(white: 0.07, alpha: 1))
    static let well = Color(light: UIColor(white: 0.961, alpha: 1), dark: UIColor(white: 0.18, alpha: 1))
    static let hairline = Color(light: UIColor(white: 0, alpha: 0.08), dark: UIColor(white: 1, alpha: 0.12))
}

extension Color {
    init(light: UIColor, dark: UIColor) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}
