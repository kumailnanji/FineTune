import SwiftUI
import Testing
import UIKit
@testable import FineTune

// A panel that is not declared by a screen: its pages come and go with
// what is on screen, so a page needs an identity that does not depend
// on where it stands.

@Suite("Pages with an identity of their own")
@MainActor
struct PageIdentityTests {
    private func spec(_ ids: [String?]) -> PanelSpec {
        let nodes = ids.enumerated().flatMap { index, id in
            TunePage("Page \(index)", id: id) {
                TuneSection("Size") {
                    TuneToggle("Shadow", isOn: .constant(true))
                }
            }._tuneNodes
        }
        return PanelSpec(title: "Ambient", nodes: nodes)
    }

    @Test("A page given an id is known by it, and so are its sections and controls")
    func keyedPagesKeepTheirIDs() {
        let spec = spec(["card", nil, "row"])
        #expect(spec.pages.map(\.id) == ["p:card", "p1", "p:row"])
        #expect(spec.pages.map(\.key) == ["card", nil, "row"])
        #expect(spec.pages[0].sections[0].id == "p:card.s0")
        #expect(spec.pages[0].sections[0].controls[0].id == "p:card.s0.c0.Shadow")
    }

    @Test("The same page has the same ids wherever it stands")
    func idsDoNotDependOnPosition() {
        let alone = spec(["row"])
        let behind = spec(["card", "row"])
        #expect(alone.pages[0].id == behind.pages[1].id)
        #expect(alone.pages[0].sections[0].controls[0].id == behind.pages[1].sections[0].controls[0].id)
    }

    @Test("Two pages given the same id stay distinct")
    func duplicateIDsFallBackToPosition() {
        let spec = spec(["card", "card"])
        #expect(spec.pages.map(\.id) == ["p:card", "p1"])
        #expect(Set(spec.pages.map(\.id)).count == 2)
    }
}

@Suite("A panel whose pages change while it is open")
@MainActor
struct ChangingPagesTests {
    private func spec(_ ids: [String]) -> PanelSpec {
        let nodes = ids.flatMap { id in
            TunePage(id.capitalized, id: id) {
                TuneToggle("On", isOn: .constant(true))
            }._tuneNodes
        }
        return PanelSpec(title: "Ambient", nodes: nodes)
    }

    @Test("The open tab stays on its page when another page appears in front of it")
    func followsThePage() {
        let model = PanelModel()
        model.show(spec(["row", "flags"]))
        model.selectedPage = 1
        #expect(model.page?.key == "flags")

        model.show(spec(["card", "row", "flags"]))
        #expect(model.selectedPage == 2)
        #expect(model.page?.key == "flags")

        model.show(spec(["flags"]))
        #expect(model.selectedPage == 0)
        #expect(model.page?.key == "flags")
    }

    @Test("When the open page leaves, the tab lands on a page that is there")
    func clampsWhenThePageLeaves() {
        let model = PanelModel()
        model.show(spec(["card", "row", "flags"]))
        model.selectedPage = 1
        model.show(spec(["card"]))
        #expect(model.selectedPage == 0)
        #expect(model.page?.key == "card")
    }

    @Test("A different panel still opens on its own remembered tab")
    func otherPanelsKeepTheirMemory() {
        let model = PanelModel()
        model.show(spec(["card", "row"]))
        model.selectedPage = 1
        model.show(PanelSpec(title: "Declared", nodes: TuneToggle("On", isOn: .constant(true))._tuneNodes))
        #expect(model.selectedPage == 0)
        model.show(spec(["card", "row"]))
        #expect(model.selectedPage == 1)
    }

    @Test("With no pages there is no page, and the panel says what it is waiting for")
    func emptyPanel() {
        let model = PanelModel()
        model.show(PanelSpec(title: "Ambient", nodes: []))
        #expect(model.page == nil)
        #expect(model.selectedPage == 0)
        #expect(!model.emptyTitle.isEmpty)
        #expect(!model.emptyMessage.isEmpty)
    }
}

@Suite("Which windows the gesture and the stage treat as the app's")
@MainActor
struct AppWindowTests {
    @Test("The app's own windows count, whatever their class")
    func appWindowsCount() {
        final class ToastWindow: UIWindow {}
        #expect(TuneCenter.isAppWindow(UIWindow(frame: .zero)))
        #expect(TuneCenter.isAppWindow(ToastWindow(frame: .zero)))
    }

    @Test("The stage's own windows do not")
    func stageWindowsDoNot() {
        #expect(!TuneCenter.isAppWindow(PassthroughWindow(frame: .zero)))
    }
}

@Suite("What a host is told about the open panel")
struct FineTuneStateTests {
    @Test("State compares by what is open")
    func equatable() {
        let open = FineTuneState(isPresented: true, pageID: "card", pageTitle: "Card")
        #expect(open == FineTuneState(isPresented: true, pageID: "card", pageTitle: "Card"))
        #expect(open != FineTuneState(isPresented: true, pageID: "row", pageTitle: "Row"))
        #expect(open != FineTuneState(isPresented: false, pageID: nil, pageTitle: nil))
    }
}
