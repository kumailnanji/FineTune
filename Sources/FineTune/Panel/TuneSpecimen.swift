//
//  TuneSpecimen.swift
//  FineTune
//
//  The panel's rows drawn in place, outside a panel: for a page that
//  shows what each control is and how it looks in each state. The
//  example app's component pages are built from these.
//
//  It is not part of the kit's public face. A screen being tuned has no
//  use for it, and a panel drawn into the app is exactly what FineTune
//  exists to avoid. Import it with `@_spi(Showcase) import FineTune`.
//

import SwiftUI
import UIKit

/// Preset controls drawn as rows on a card, live or as a still.
@_spi(Showcase)
public struct TuneSpecimen: View {
    private let spec: PanelSpec
    private let look: FineTuneLook?
    private let density: FineTuneDensity?
    private let slider: FineTuneSliderStyle?
    private let corners: FineTuneCorners?
    private let held: Set<Int>
    private let isLive: Bool

    /// Held, not observed: the rows watch the model. If this view did
    /// too, every reading of the values would draw it again, hand the
    /// description back, and read the values again without end.
    @State private var model: PanelModel
    @ObservedObject private var settings = FineTuneSettings.shared

    /// - Parameters:
    ///   - look, density, slider, corners: Fix an option for this
    ///     specimen. Left out, it follows FineTune's settings.
    ///   - held: The rows, counted from zero, to draw as they look under
    ///     a finger.
    ///   - isLive: Whether the rows take touches. A still is for showing
    ///     a state; it leaves the page free to scroll.
    public init(look: FineTuneLook? = nil, density: FineTuneDensity? = nil, slider: FineTuneSliderStyle? = nil,
                corners: FineTuneCorners? = nil, held: Set<Int> = [], isLive: Bool = true,
                @TuneBuilder content: () -> [TuneNode]) {
        let spec = PanelSpec(title: "Specimen", nodes: content())
        self.spec = spec
        self.look = look
        self.density = density
        self.slider = slider
        self.corners = corners
        self.held = held
        self.isLive = isLive
        _model = State(initialValue: PanelModel(showing: spec))
    }

    public var body: some View {
        let style = TuneStyle(look: look ?? settings.look, density: density ?? settings.density,
                              corners: corners ?? settings.corners, tabs: settings.tabs,
                              slider: slider ?? settings.slider)
        SpecimenRows(model: model, held: held)
            .padding(10)
            .background(style.panel, in: RoundedRectangle(cornerRadius: style.rowRadius + 10, style: .continuous))
            .background { SpecimenRelay(spec: spec, model: model).frame(width: 0, height: 0) }
            .environment(\.tuneStyle, style)
            .environment(\.colorScheme, style.scheme)
            .environmentObject(model)
            .allowsHitTesting(isLive)
            // One container, so an identifier given to a specimen names
            // the card and leaves each row its own.
            .accessibilityElement(children: .contain)
    }
}

private struct SpecimenRows: View {
    @ObservedObject var model: PanelModel
    let held: Set<Int>
    @Environment(\.tuneStyle) private var style

    var body: some View {
        let controls = model.panel.pages.flatMap(\.sections).flatMap(\.controls)
        VStack(spacing: style.rowGap) {
            ForEach(Array(controls.enumerated()), id: \.element.id) { index, control in
                ControlRow(control: control)
                    .environment(\.tuneDrawnHeld, held.contains(index))
            }
        }
    }
}

/// Hands each new description to the model once the view update that
/// produced it is over, the way a panel's anchor does.
private struct SpecimenRelay: UIViewRepresentable {
    let spec: PanelSpec
    let model: PanelModel

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        DispatchQueue.main.async { model.show(spec) }
    }
}
