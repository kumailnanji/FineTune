//
//  VariantsView.swift
//  FineTune
//
//  The Variants page: every variant as a small picture of the
//  app, in a strip that scrolls sideways, or as a list of names; and
//  under it, pinned, what can be done with them. Also the letter each
//  variant wears, and the section at the foot of a tab that puts its
//  dials back.
//

import SwiftUI
import UIKit

// MARK: - The letter

/// A variant's letter in a small square: filled once it is saved,
/// dashed while it is still Custom.
struct LetterMark: View {
    let letter: String
    var isDashed = false
    var side: CGFloat = 16

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: side * 0.29, style: .continuous)
        ZStack {
            if isDashed {
                shape.strokeBorder(style: StrokeStyle(lineWidth: max(1.2, side * 0.085), dash: [side * 0.17, side * 0.13]))
                Text(letter)
            } else {
                shape
                Text(letter).blendMode(.destinationOut)
            }
        }
        .font(.system(size: side * (letter.count > 1 ? 0.5 : 0.62), weight: .bold, design: .rounded))
        .frame(width: side, height: side)
        .compositingGroup()
    }
}

// MARK: - The page

struct VariantsPage: View {
    @ObservedObject var model: PanelModel
    @ObservedObject var store: VariantStore
    let floor: PanelFloor
    @Environment(\.tuneStyle) private var style
    /// The picture the strip is turned to.
    @State private var focus: String?

    init(model: PanelModel, store: VariantStore, floor: PanelFloor) {
        self.model = model
        self.store = store
        self.floor = floor
    }

    /// The room the buttons take from what scrolls under them, with
    /// the panel at rest.
    private var barHeight: CGFloat { style.rowHeight + 12 + max(model.bottomInset - 4, 10) }

    /// How far above the buttons the fade starts.
    private static let fade: CGFloat = 34

    /// A picture is as tall as the panel leaves at its regular height,
    /// whatever height it is at now: about three and a half to a row.
    private var pictureSize: CGSize {
        let page = (store.screen.height * FineTuneDetent.regular.fraction).rounded() - TuneStyle.headerHeight
        let bar = style.rowHeight + 12 + 26
        let height = max(120, page - bar - 40).rounded()
        return CGSize(width: (height / store.aspect).rounded(), height: height)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                if store.showsPictures {
                    film
                } else {
                    list
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            PanelFoot(floor: floor) {
                bar
                    .padding(.horizontal, style.gutter)
                    .padding(.top, 12)
            }
            .frame(maxWidth: .infinity)
            .background(alignment: .top) {
                // The panel's own colour behind the buttons, however far
                // down the foot goes, and a fade above them of one
                // height at every height of the panel: what scrolls
                // under is gone before it reaches a button.
                VStack(spacing: 0) {
                    LinearGradient(colors: [style.panel.opacity(0), style.panel],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: Self.fade)
                    style.panel
                }
                .padding(.top, 6 - Self.fade)
                .allowsHitTesting(false)
            }
            .overlay(alignment: .top) {
                // What just happened, said above the buttons. It floats:
                // the buttons and their backing stay where they are. A
                // line of no height along the foot's top carries it, so
                // it stands on that line whatever its own height.
                Color.clear
                    .frame(height: 0)
                    .overlay(alignment: .bottom) {
                        if let notice = store.notice {
                            Text(notice)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(style.onAccent)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(style.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .padding(.horizontal, style.gutter)
                                .padding(.bottom, 2)
                                .fixedSize(horizontal: false, vertical: true)
                                .transition(.opacity.combined(with: .offset(y: 10)))
                                .accessibilityIdentifier("FineTune.variants.notice")
                        }
                    }
                    .allowsHitTesting(false)
            }
        }
        .onAppear { store.isVisible = true }
        .onDisappear { store.isVisible = false }
    }

    // MARK: Pictures

    private var film: some View {
        ScrollView(.vertical) {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 4) {
                    ForEach(store.entries) { entry in
                        VariantTile(entry: entry, isOn: entry.id == store.current,
                                    image: store.pictures[entry.picture], size: pictureSize) {
                            store.select(entry.id)
                        }
                        .contextMenu { menu(for: entry) }
                        .id(entry.id)
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 13)
                .padding(.top, 3)
                .padding(.bottom, 4)
            }
            .scrollPosition(id: $focus, anchor: .center)
            .scrollIndicators(.hidden)
            // Turned to the variant in force before the first frame.
            .onAppear { focus = store.current }
            .onChange(of: store.current) { _, id in
                withAnimation(.snappy(duration: 0.3)) { focus = id }
            }
            .onChange(of: store.entries.count) { _, _ in
                withAnimation(.snappy(duration: 0.3)) { focus = store.current }
            }
        }
        .contentMargins(.bottom, barHeight, for: .scrollContent)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
    }

    // MARK: Names

    private var list: some View {
        ScrollView {
            VStack(spacing: style.rowGap) {
                ForEach(store.entries) { entry in
                    VariantRow(entry: entry, isOn: entry.id == store.current) {
                        store.select(entry.id)
                    }
                    .contextMenu { menu(for: entry) }
                }
            }
            .padding(.horizontal, style.gutter)
            .padding(.top, 4)
        }
        .contentMargins(.bottom, barHeight, for: .scrollContent)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
    }

    @ViewBuilder private func menu(for entry: VariantEntry) -> some View {
        switch entry.kind {
        case .custom:
            Button("Save", systemImage: "square.and.arrow.down") { store.save() }
            Button("Copy", systemImage: "doc.on.doc") { store.copy(entry.id) }
            Button("Discard", systemImage: "arrow.uturn.backward", role: .destructive) { store.discard() }
        case .saved:
            Button("Rename", systemImage: "pencil") { store.rename(entry.id) }
            Button("Copy", systemImage: "doc.on.doc") { store.copy(entry.id) }
            if store.isCustom {
                Button("Replace with the dials now", systemImage: "arrow.triangle.2.circlepath") {
                    store.replace(entry.id)
                }
            }
            Button("Delete", systemImage: "trash", role: .destructive) { store.delete(entry.id) }
        case .code:
            Button("Copy", systemImage: "doc.on.doc") { store.copy(entry.id) }
        }
        if store.showsPictures {
            Divider()
            Button("Take the pictures again", systemImage: "camera") { store.retake() }
        }
    }

    // MARK: The buttons

    private var bar: some View {
        HStack(spacing: 6) {
            if store.isCustom {
                barButton("Save", symbol: "square.and.arrow.down", isProminent: true) { store.save() }
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    .accessibilityIdentifier("FineTune.variants.save")
            }
            barButton("Copy", symbol: "doc.on.doc") { store.copy() }
                .accessibilityIdentifier("FineTune.variants.copy")
            barButton("Paste", symbol: "doc.on.clipboard") { store.paste() }
                .accessibilityIdentifier("FineTune.variants.paste")
            // Pictures or names: said by what it would change to.
            Button {
                Haptics.tick()
                withAnimation(.snappy(duration: 0.26)) { store.showsPictures.toggle() }
            } label: {
                Image(systemName: store.showsPictures ? "list.bullet" : "rectangle.split.3x1")
                    .font(.system(size: style.labelSize - 1, weight: .semibold))
                    .foregroundStyle(style.primary)
                    .frame(width: style.rowHeight, height: style.rowHeight)
                    .background(style.fill)
                    .clipShape(RoundedRectangle(cornerRadius: style.rowRadius, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleStyle(scale: 0.96, dim: 0.8))
            .accessibilityLabel(store.showsPictures ? "Show as a list" : "Show as pictures")
            .accessibilityIdentifier("FineTune.variants.view")
        }
        .animation(.snappy(duration: 0.26), value: store.isCustom)
    }

    private func barButton(_ title: String, symbol: String, isProminent: Bool = false,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.system(size: style.labelSize - 3, weight: .semibold))
                Text(title)
                    .font(.system(size: style.labelSize, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isProminent ? style.onAccent : style.primary)
            .frame(maxWidth: .infinity)
            .frame(height: style.rowHeight)
            .background(isProminent ? style.accent : style.fill)
            .clipShape(RoundedRectangle(cornerRadius: style.rowRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle(scale: 0.985, dim: 0.8))
    }
}

/// What is pinned to the panel's foot. It alone follows the floor, so
/// the page above it is not laid out again on every frame of a drag.
private struct PanelFoot<Content: View>: View {
    @ObservedObject var floor: PanelFloor
    @ViewBuilder var content: Content

    var body: some View {
        // The home indicator's room, and whatever of the panel is
        // below the screen's edge right now.
        content.padding(.bottom, max(floor.inset - 4, 10))
    }
}

// MARK: - A variant as a picture

private struct VariantTile: View {
    let entry: VariantEntry
    let isOn: Bool
    let image: UIImage?
    let size: CGSize
    let action: () -> Void
    @Environment(\.tuneStyle) private var style

    var body: some View {
        let isCustom = entry.kind == .custom
        Button(action: action) {
            VStack(spacing: 4) {
                thumb
                    .padding(5)
                    .overlay {
                        let ring = RoundedRectangle(cornerRadius: (size.width * 0.17).rounded() + 5, style: .continuous)
                        if isCustom {
                            ring.strokeBorder(isOn ? style.accent : style.tertiary,
                                              style: StrokeStyle(lineWidth: isOn ? 2 : 1.5, dash: [5, 4]))
                        } else if isOn {
                            ring.strokeBorder(style.accent, lineWidth: 2)
                        }
                    }
                Text(entry.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isOn ? style.primary : style.secondary)
                    .lineLimit(1)
                    .frame(width: size.width + 10)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle(scale: 0.96, dim: 1))
        .accessibilityLabel("\(entry.letter), \(entry.name)")
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
        .accessibilityIdentifier("FineTune.variant.\(entry.name)")
    }

    private var thumb: some View {
        let isCustom = entry.kind == .custom
        return ZStack(alignment: .topLeading) {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .transition(.opacity)
                // The letter rides in the picture's corner, faded until
                // the variant is the one in force.
                Text(entry.letter)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(isCustom ? Color.black.opacity(0.7) : .white)
                    .frame(width: 20, height: 20)
                    .background {
                        let chip = RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                        if isCustom {
                            chip.fill(Color(red: 0.96, green: 0.957, blue: 0.94).opacity(0.7))
                            chip.strokeBorder(Color.black.opacity(0.55),
                                              style: StrokeStyle(lineWidth: 1.2, dash: [2.6, 2]))
                        } else {
                            chip.fill(Color.black.opacity(isOn ? 0.82 : 0.32))
                        }
                    }
                    .padding(7)
            } else {
                // Not taken yet: the letter holds its place.
                style.fill
                Text(entry.letter)
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                    .foregroundStyle(style.tertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: (size.width * 0.17).rounded(), style: .continuous))
        .animation(.easeOut(duration: 0.22), value: image == nil)
    }
}

// MARK: - A variant as a name

private struct VariantRow: View {
    let entry: VariantEntry
    let isOn: Bool
    let action: () -> Void
    @Environment(\.tuneStyle) private var style

    var body: some View {
        let isCustom = entry.kind == .custom
        Button(action: action) {
            HStack(spacing: 12) {
                Text(entry.name)
                    .font(style.labelFont)
                    .foregroundStyle(isCustom && !isOn ? style.secondary : style.primary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                chip(isCustom: isCustom)
            }
            .padding(.leading, style.rowInset)
            .padding(.trailing, 14)
            .frame(maxWidth: .infinity)
            .frame(height: style.rowHeight)
            .background(style.row)
            .clipShape(RoundedRectangle(cornerRadius: style.rowRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle(scale: 0.985, dim: 0.8))
        .accessibilityLabel("\(entry.letter), \(entry.name)")
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
        .accessibilityIdentifier("FineTune.variant.\(entry.name)")
    }

    @ViewBuilder private func chip(isCustom: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        Text(entry.letter)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(isCustom ? (isOn ? style.primary : style.secondary)
                             : (isOn ? style.onAccent : style.secondary))
            .frame(width: 24, height: 24)
            .background {
                if isCustom {
                    shape.strokeBorder(isOn ? style.primary : style.tertiary,
                                       style: StrokeStyle(lineWidth: 1.5, dash: [3.4, 2.6]))
                } else if isOn {
                    shape.fill(style.accent)
                }
            }
    }
}

// MARK: - Putting a tab back

/// At the foot of a tab where a dial has moved: one button for that tab
/// and, when another tab has moved as well, one beside it for them all.
/// The second asks before it acts: a tap grows it across the row, and
/// the next tap is the reset.
struct ResetSection: View {
    let page: PageSpec
    @ObservedObject var store: VariantStore
    @Environment(\.tuneStyle) private var style
    @State private var isCollapsed = false

    var body: some View {
        let showsAll = store.changed.count > store.changedCount(in: page)
        let isArmed = store.resetIsArmed && showsAll
        VStack(spacing: 0) {
            Button {
                Haptics.tick()
                withAnimation(.snappy(duration: 0.26)) { isCollapsed.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Text("Reset")
                        .font(style.sectionFont)
                        .foregroundStyle(style.secondary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(style.tertiary)
                        .rotationEffect(.degrees(isCollapsed ? -90 : 0))
                }
                .padding(.horizontal, 4)
                .frame(height: 36)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleStyle(scale: 1, dim: 0.6))

            if !isCollapsed {
                HStack(spacing: 0) {
                    button("Reset \u{201C}\(page.title)\u{201D}", symbol: "arrow.counterclockwise",
                           ink: style.primary, fill: style.fill) {
                        store.reset(page)
                    }
                    .frame(maxWidth: isArmed ? 0 : .infinity)
                    .opacity(isArmed ? 0 : 1)
                    .clipped()
                    .allowsHitTesting(!isArmed)
                    .accessibilityIdentifier("FineTune.reset.page")

                    if showsAll {
                        button(isArmed ? "Confirm reset" : "Reset all tabs", symbol: nil, ink: style.destructive,
                               fill: isArmed ? style.destructive.opacity(0.12) : style.fill) {
                            if isArmed {
                                store.resetAll()
                            } else {
                                withAnimation(.spring(duration: 0.36, bounce: 0.24)) { store.armReset() }
                            }
                        }
                        .padding(.leading, isArmed ? 0 : 6)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                            store.confirmFrame = $0
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .trailing)))
                        .accessibilityIdentifier("FineTune.reset.all")
                    }
                }
                .animation(.spring(duration: 0.36, bounce: 0.24), value: isArmed)
                .animation(.snappy(duration: 0.26), value: showsAll)
                .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
            }
        }
    }

    private func button(_ title: String, symbol: String?, ink: Color, fill: Color,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: style.labelSize - 2, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: style.labelSize, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .contentTransition(.opacity)
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: style.rowHeight)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: style.rowRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle(scale: 0.985, dim: 0.8))
    }
}
