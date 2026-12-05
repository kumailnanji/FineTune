//
//  VariantsScreen.swift
//  FineTuneExample
//
//  A panel with variants: three settings of the tiles to step between,
//  and whatever is made by moving a dial from one of them. The page
//  shows only the subject: this one is for the panel.
//

import FineTune
import SwiftUI

struct VariantsScreen: View {
    let demo: Demo
    @State private var showsPanel = false

    var body: some View {
        @Bindable var demo = demo
        Page("Variants",
             summary: "Named settings of every dial, to step between and compare. Move a dial and the panel lists what you made as Custom, ready to save, copy or send to someone.") {
            DemoStage(demo: demo)

            OpenPanelButton(isPresented: $showsPanel)
                .padding(.top, 14)

            Heading("In code")
                .padding(.top, 36)
            CodeBlock("""
            .fineTune("Looks") {
              TuneVariant("Plain") { tiles.show(.plain) }
              TuneVariant("Soft") { tiles.show(.soft) }
              TuneVariant("Loud") { tiles.show(.loud) }

              TunePage("Shape") {
                TuneSlider("Corner radius",
                           value: $radius,
                           in: 0...48)
                TuneToggle("Outline", isOn: $outline)
              }
              TunePage("Letters") {
                TuneChoice("Weight",
                           selection: $weight)
                TuneChoice("Letters",
                           selection: $pair,
                           options: pairs) { $0 }
                  .outsideVariants()
              }
            }
            """)
            .padding(.top, 12)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                FineTuneButton(isPresented: $showsPanel)
                    .accessibilityIdentifier("page.tune")
            }
        }
        .fineTune("Looks", isPresented: $showsPanel) {
            for look in Demo.Look.allCases {
                TuneVariant(look.title) { demo.show(look) }
            }
            TunePage("Shape", systemImage: "square.on.circle") {
                TuneSlider("Corner radius", value: $demo.radius, in: 0...48, step: 1,
                           default: Demo.Design.radius, unit: .points)
                TuneStepper("Tiles", value: $demo.tiles, in: 1...4)
                TuneToggle("Outline", isOn: $demo.outline)
                TuneToggle("Shadow", isOn: $demo.shadow)
            }
            TunePage("Letters", systemImage: "textformat") {
                TuneChoice("Weight", selection: $demo.weight)
                TuneChoice("Typeface", selection: $demo.face, style: .cycle)
                TuneChoice("Tint", selection: $demo.tint, swatch: { $0.color(onDark: demo.onDark) })
                // Which letters the tiles show is not part of a look:
                // no variant holds it, and picking one leaves it alone.
                TuneChoice("Letters", selection: $demo.sample, options: Demo.samples, style: .menu) { $0 }
                    .outsideVariants()
            }
            TunePage.panelAppearance()
        }
    }
}
