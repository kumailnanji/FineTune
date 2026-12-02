//
//  TogetherScreen.swift
//  FineTuneExample
//
//  Every preset at once, grouped into tabs the way a real panel would
//  be. The page shows only the subject: this one is for the panel.
//

import FineTune
import SwiftUI

struct TogetherScreen: View {
    let demo: Demo
    @State private var showsPanel = false

    var body: some View {
        Page("All together",
             summary: "Every preset, tuning the same tiles. The panel is split into three tabs so that no page of it scrolls far.") {
            DemoStage(demo: demo)

            OpenPanelButton(isPresented: $showsPanel)
                .padding(.top, 14)

            Heading("In code")
                .padding(.top, 36)
            CodeBlock("""
            .fineTune("Tiles") {
              TunePage("Shape") {
                TuneSlider("Corner radius",
                           value: $radius,
                           in: 0...48)
                TuneStepper("Tiles", value: $tiles,
                            in: 1...4)
                TuneToggle("Outline", isOn: $outline)
              }
              TunePage("Letters") {
                TuneChoice("Weight",
                           selection: $weight)
                TuneChoice("Tint", selection: $tint,
                           swatch: { $0.color })
              }
              TunePage("Motion") {
                TuneAction("Replay") { replays += 1 }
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
        .fineTune("Tiles", isPresented: $showsPanel) {
            everyControl(demo)
            TunePage.panelAppearance()
        }
    }
}
