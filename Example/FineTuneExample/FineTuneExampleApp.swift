//
//  FineTuneExampleApp.swift
//  FineTuneExample
//
//  The kit, shown: a page per preset with every state it has, then a
//  page that puts them all to work. Three fingers on any page open its
//  panel.
//
//  `-example.screen <name>` starts on a page (`slider`, `choice`,
//  `together`, ...), for tests and screenshots.
//

import SwiftUI

@main
struct FineTuneExampleApp: App {
    @State private var path: [Route]
    @State private var demo = Demo()

    init() {
        let start = UserDefaults.standard.string(forKey: "example.screen").flatMap(Route.init(argument:))
        _path = State(initialValue: start.map { [$0] } ?? [])
    }

    var body: some Scene {
        WindowGroup {
            NavigationStack(path: $path) {
                HomeScreen()
                    .navigationDestination(for: Route.self) { route in
                        switch route {
                        case let .component(component):
                            ComponentScreen(component: component, demo: demo)
                        case .together:
                            TogetherScreen(demo: demo)
                        }
                    }
            }
            .tint(Palette.ink)
        }
    }
}
