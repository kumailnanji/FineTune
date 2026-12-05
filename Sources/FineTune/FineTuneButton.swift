//
//  FineTuneButton.swift
//  FineTune
//
//  The way into a panel from a screen's toolbar: a button that carries
//  the kit's dial, so every screen that can be tuned says so with the
//  same mark in the same place.
//

import SwiftUI

/// The toolbar button that opens and closes a screen's panel.
///
///     .toolbar {
///         ToolbarItem(placement: .topBarTrailing) {
///             FineTuneButton(isPresented: $showsPanel)
///         }
///     }
///     .fineTune("Card", isPresented: $showsPanel) { ... }
///
/// It draws the kit's dial and toggles the binding, so the button that
/// opened the panel also closes it. The toolbar sizes it as it sizes its
/// own items; give it no frame, background or button style. Outside a
/// toolbar it is an ordinary button with a title beside the dial: add
/// `.labelStyle(.iconOnly)` for the dial alone.
public struct FineTuneButton: View {
    @Binding private var isPresented: Bool
    @ObservedObject private var variants = TuneCenter.shared.model.variants

    public init(isPresented: Binding<Bool>) {
        _isPresented = isPresented
    }

    public var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            Label {
                Text("Tune")
            } icon: {
                // A dial has moved and is in no variant yet: the dial
                // carries a dot where its top right tick was. One image
                // or the other, because a toolbar keeps only the image.
                variants.hasUnsaved ? TuneAssets.dialDot : TuneAssets.dial
            }
        }
    }
}

/// What the package draws from its own bundle.
enum TuneAssets {
    static var bundle: Bundle { .module }

    /// The dial: a knob with its pointer at the angle of the mark's and
    /// seven ticks round it, drawn the way the system draws its own
    /// symbols. A template image, so it takes the colour of where it is.
    static var dial: Image { Image("Dial", bundle: bundle) }

    /// The dial with a dot at its top right: something is unsaved.
    static var dialDot: Image { Image("DialDot", bundle: bundle) }
}

@_spi(Showcase)
public extension Image {
    /// The kit's dial, for the example's own buttons.
    static var fineTuneDial: Image { TuneAssets.dial }
}
