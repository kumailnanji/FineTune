//
//  PanelView.swift
//  FineTune
//
//  The panel: a grabber across the top, then tabs and the button that
//  gives the app the whole screen or lifts it again, then the open tab's
//  sections. The card's bottom corners and its hairline rim are drawn by
//  the stage around it (see TuneStage); this view fills its whole host
//  and is cut to shape there.
//

import SwiftUI

struct PanelView: View {
    @ObservedObject var model: PanelModel
    @ObservedObject private var settings = FineTuneSettings.shared

    var body: some View {
        let style = TuneStyle(settings)
        VStack(spacing: 0) {
            PanelHeader(model: model)
            PanelPage(model: model, variants: model.variants)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(style.panel)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: TuneStyle.panelTopRadius,
                                          topTrailingRadius: TuneStyle.panelTopRadius,
                                          style: .continuous))
        .environment(\.tuneStyle, style)
        .environment(\.colorScheme, style.scheme)
        .environmentObject(model)
        .ignoresSafeArea()
        .animation(.snappy(duration: 0.28), value: settings.look)
        .animation(.snappy(duration: 0.28), value: settings.density)
        .animation(.snappy(duration: 0.28), value: settings.corners)
    }
}

// MARK: - Header

private struct PanelHeader: View {
    @ObservedObject var model: PanelModel
    @ObservedObject private var settings = FineTuneSettings.shared
    @Environment(\.tuneStyle) private var style

    var body: some View {
        let isFull = settings.appSize == .full
        VStack(spacing: 0) {
            Capsule()
                .fill(style.tertiary)
                .frame(width: 36, height: 5)
                .padding(.top, 7)
                .padding(.bottom, 6)

            HStack(spacing: 8) {
                if model.panel.pages.count > 1 {
                    TabStrip(model: model, variants: model.variants)
                } else {
                    Text(model.panel.title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(style.primary)
                        .lineLimit(1)
                        .padding(.leading, style.gutter + 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                // Gives the app the whole screen, with the panel over its
                // foot, or lifts it back into its preview. The stage hears
                // of it through the settings, which also remember it.
                Button {
                    Haptics.tap()
                    settings.appSize = isFull ? .lifted : .full
                } label: {
                    ExpandGlyph(progress: isFull ? 1 : 0)
                        .stroke(style.secondary, style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
                        .frame(width: 13, height: 13)
                        .animation(.spring(duration: 0.5, bounce: 0.36), value: isFull)
                        .frame(width: 36, height: 36)
                        .background(style.row, in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleStyle())
                .padding(.trailing, style.gutter - 4)
                .accessibilityLabel(isFull ? "Lift the app" : "Show the app full size")
                .accessibilityValue(settings.appSize.title)
                .accessibilityIdentifier("FineTune.expand")
            }
            .frame(height: 44)
        }
        .frame(height: TuneStyle.headerHeight, alignment: .top)
    }
}

private struct TabStrip: View {
    @ObservedObject var model: PanelModel
    @ObservedObject var variants: VariantStore
    @Environment(\.tuneStyle) private var style
    @Namespace private var marker

    private var pages: [PageSpec] { model.panel.pages }

    /// Every tab stays in reach without scrolling for as long as it can:
    /// first with every title, then (when each page has a symbol) with
    /// only the open tab's title spelled out, and only then as a strip
    /// that scrolls.
    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(collapsesOthers: false)
                .padding(.leading, style.gutter)
            if pages.allSatisfy({ $0.symbol != nil }) {
                row(collapsesOthers: true)
                    .padding(.leading, style.gutter)
                if pages.contains(where: \.isVariants) {
                    // One tab more than the row was drawn for (the
                    // Variants tab): the same row, set closer, before
                    // it scrolls.
                    row(collapsesOthers: true, isTight: true)
                        .padding(.leading, style.gutter)
                }
            }
            scrolling
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(collapsesOthers: Bool, isTight: Bool = false) -> some View {
        HStack(spacing: style.tabs == .pills ? 2 : 6) {
            ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
                tab(page, index: index, showsTitle: !collapsesOthers || index == model.selectedPage,
                    isTight: isTight)
                    .id(page.id)
                if page.isVariants {
                    // What is kept, then what is tuned.
                    Rectangle()
                        .fill(style.fill)
                        .frame(width: 1, height: 16)
                        .padding(.horizontal, style.tabs == .pills ? (isTight ? 1 : 3) : 0)
                }
            }
        }
    }

    private var scrolling: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                row(collapsesOthers: false)
                    .padding(.leading, style.gutter)
                    .padding(.trailing, 20)
            }
            .scrollIndicators(.hidden)
            .mask {
                // The row fades out before the button at its end.
                LinearGradient(stops: [.init(color: .black, location: 0),
                                       .init(color: .black, location: 0.9),
                                       .init(color: .clear, location: 1)],
                               startPoint: .leading, endPoint: .trailing)
            }
            .onAppear { reveal(model.selectedPage, with: proxy, animated: false) }
            .onChange(of: model.selectedPage) { _, index in
                reveal(index, with: proxy, animated: true)
            }
        }
    }

    private func reveal(_ index: Int, with proxy: ScrollViewProxy, animated: Bool) {
        guard pages.indices.contains(index) else { return }
        withAnimation(animated ? .snappy(duration: 0.3) : nil) {
            proxy.scrollTo(pages[index].id, anchor: .center)
        }
    }

    private func tab(_ page: PageSpec, index: Int, showsTitle: Bool, isTight: Bool = false) -> some View {
        let isSelected = index == model.selectedPage
        return Button {
            guard !isSelected else { return }
            Haptics.tick()
            withAnimation(.snappy(duration: 0.28, extraBounce: 0.04)) {
                model.selectedPage = index
            }
        } label: {
            HStack(spacing: 6) {
                if page.isVariants {
                    // The letter of the variant in force: dashed while
                    // the dials match none and wait to be saved.
                    LetterMark(letter: variants.currentEntry?.letter ?? "A", isDashed: variants.isCustom)
                        .frame(height: 18)
                } else if let symbol = page.symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 14, weight: .semibold))
                        .frame(height: 18)
                        .overlay(alignment: .topTrailing) { movedCount(in: page).offset(x: 8, y: -7) }
                        .animation(.spring(duration: 0.3, bounce: 0.4), value: variants.changedCount(in: page))
                }
                if showsTitle {
                    Text(page.title)
                        .font(style.tabFont)
                        .lineLimit(1)
                        .fixedSize()
                        .overlay(alignment: .topTrailing) {
                            // A tab with no symbol wears its count on
                            // its title.
                            if page.symbol == nil { movedCount(in: page).offset(x: 11, y: -7) }
                        }
                        .animation(.spring(duration: 0.3, bounce: 0.4), value: variants.changedCount(in: page))
                        .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .leading)))
                }
            }
            .foregroundStyle(isSelected ? style.primary : style.secondary)
            .padding(.horizontal, style.tabs == .pills ? (isTight ? 10 : 14) : 8)
            .frame(minWidth: 44)
            .frame(height: 36)
            .background {
                if isSelected, style.tabs == .pills {
                    Capsule()
                        .fill(style.fill)
                        .matchedGeometryEffect(id: "tab", in: marker)
                }
            }
            .overlay(alignment: .bottom) {
                if isSelected, style.tabs == .underline {
                    Capsule()
                        .fill(style.accent)
                        .frame(height: 2.5)
                        .padding(.horizontal, 8)
                        .matchedGeometryEffect(id: "tab", in: marker)
                }
            }
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel(page.title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("FineTune.tab.\(page.title)")
    }
}

private extension TabStrip {
    /// How many of the tab's dials have moved and are not yet in a
    /// variant.
    @ViewBuilder func movedCount(in page: PageSpec) -> some View {
        let count = variants.changedCount(in: page)
        if count > 0 {
            Text("\(count)")
                .font(.system(size: 9.5, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 3.5)
                .frame(minWidth: 14)
                .frame(height: 14)
                .background(style.unsaved, in: Capsule())
                .fixedSize()
                .transition(.scale(scale: 0.3).combined(with: .opacity))
        }
    }
}

// MARK: - The open tab

private struct PanelPage: View {
    /// Room under a page's last row, past what the home indicator takes.
    private static let footRoom: CGFloat = 16

    @ObservedObject var model: PanelModel
    @ObservedObject var variants: VariantStore
    @Environment(\.tuneStyle) private var style

    var body: some View {
        ZStack {
            if let page = model.page, page.isVariants {
                VariantsPage(model: model, store: variants, floor: model.floor)
                    .id(page.id)
                    .transition(.opacity.combined(with: .scale(scale: 0.985, anchor: .top)))
            } else if let page = model.page {
                ScrollView {
                    VStack(spacing: style.sectionGap) {
                        ForEach(page.sections) { section in
                            SectionView(section: section, isCollapsed: model.isCollapsed(section)) {
                                Haptics.tick()
                                withAnimation(.snappy(duration: 0.26)) { model.toggle(section) }
                            }
                        }
                        // Below everything, on a tab where a dial has
                        // moved: the way back.
                        if variants.changedCount(in: page) > 0 {
                            ResetSection(page: page, store: variants)
                                .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
                        }
                    }
                    .padding(.horizontal, style.gutter)
                    .padding(.top, 4)
                    .animation(.snappy(duration: 0.26), value: variants.changedCount(in: page) > 0)
                }
                // The last row stops clear of the home indicator, not
                // just above the edge: 30 points left a button at the
                // end of a page looking as if it sat on the bottom.
                .contentMargins(.bottom, model.bottomInset + Self.footRoom, for: .scrollContent)
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .overlay {
                    // The reset is waiting for its second tap: a tap
                    // anywhere else backs out of it.
                    if variants.resetIsArmed {
                        Color.clear
                            .contentShape(Rectangle())
                            .gesture(SpatialTapGesture(coordinateSpace: .global).onEnded { tap in
                                if variants.confirmFrame.contains(tap.location) {
                                    variants.resetAll()
                                } else {
                                    withAnimation(.spring(duration: 0.36, bounce: 0.24)) { variants.resetIsArmed = false }
                                }
                            })
                    }
                }
                .id(page.id)
                .transition(.opacity.combined(with: .scale(scale: 0.985, anchor: .top)))
            } else {
                EmptyPanel(title: model.emptyTitle, message: model.emptyMessage)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// A panel with no pages: an ambient panel, opened where nothing on
/// screen declares a dial. It says so, and stays open: the app above is
/// still live, and the panel fills in as soon as something tunable
/// comes on screen.
private struct EmptyPanel: View {
    let title: String
    let message: String
    @Environment(\.tuneStyle) private var style

    var body: some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(style.primary)
            Text(message)
                .font(style.labelFont)
                .foregroundStyle(style.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 32)
        .padding(.top, 44)
        .frame(maxWidth: .infinity, alignment: .top)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("FineTune.empty")
    }
}

private struct SectionView: View {
    let section: SectionSpec
    let isCollapsed: Bool
    let toggle: () -> Void
    @Environment(\.tuneStyle) private var style

    var body: some View {
        VStack(spacing: 0) {
            if let title = section.title {
                Button(action: toggle) {
                    HStack(spacing: 6) {
                        Text(title)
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
                .accessibilityIdentifier("FineTune.section.\(title)")
            }

            if !isCollapsed {
                VStack(spacing: style.rowGap) {
                    ForEach(section.controls) { control in
                        ControlRow(control: control)
                    }
                    if let footer = section.footer {
                        NoteRow(text: footer)
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
            }
        }
    }
}

// MARK: - Shared pieces

/// Two chevrons on a diagonal. Pointing out to the corners they say
/// "bigger"; pointing in to the middle, "smaller". One turns into the
/// other: each chevron opens flat as it travels and folds the other way
/// as it arrives, so the change of meaning is a single movement.
struct ExpandGlyph: Shape {
    /// 0: pointing out. 1: pointing in.
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let leg = side * 0.38
        // How far each chevron's corner is from the middle, on each axis:
        // at the box's own corner, then just off the middle.
        let reach = side / 2 + (side * 0.1 - side / 2) * progress
        // Each leg turns a quarter turn about the corner.
        let turn = progress * .pi / 2
        let first = CGFloat.pi + turn
        let second = CGFloat.pi / 2 - turn
        var path = Path()
        // Top right, then its mirror at the bottom left.
        for sign in [CGFloat(1), -1] {
            let corner = CGPoint(x: rect.midX + sign * reach, y: rect.midY - sign * reach)
            path.move(to: CGPoint(x: corner.x + sign * leg * cos(first), y: corner.y + sign * leg * sin(first)))
            path.addLine(to: corner)
            path.addLine(to: CGPoint(x: corner.x + sign * leg * cos(second), y: corner.y + sign * leg * sin(second)))
        }
        return path
    }
}

/// A button that gives a little under the finger.
struct PressScaleStyle: ButtonStyle {
    var scale: CGFloat = 0.95
    var dim: Double = 0.75

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? dim : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}
