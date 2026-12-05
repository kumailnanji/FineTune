//
//  Variants.swift
//  FineTune
//
//  A variant is a named setting of every dial in the panel. The ones
//  written in code (`TuneVariant`) stand first; the ones saved while
//  tuning follow. Moving a dial never alters one: the dials then match
//  none of them, and that state is listed as Custom, wearing the letter
//  it will get, until it is saved.
//
//  The store reads and writes dials through the bindings the panel
//  already holds, so a screen declares nothing extra to have its dials
//  saved, copied and pasted. It learns what a variant written in code
//  sets by running it once as the panel opens and reading the dials.
//
//  A variant's picture is the app's own window, drawn into an image
//  while the panel is up, and kept on the device.
//

import SwiftUI
import UIKit

// MARK: - Values

/// What one dial is set to, as a variant keeps it: a number, a switch,
/// or the name of an option. Written as plain JSON, so the text a
/// variant is copied as can be read.
enum VariantValue: Codable, Equatable {
    case number(Double)
    case flag(Bool)
    case text(String)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let flag = try? container.decode(Bool.self) {
            self = .flag(flag)
        } else if let number = try? container.decode(Double.self) {
            self = .number(number)
        } else {
            self = .text(try container.decode(String.self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case let .number(number): try container.encode(number)
        case let .flag(flag): try container.encode(flag)
        case let .text(text): try container.encode(text)
        }
    }

    func matches(_ other: VariantValue) -> Bool {
        if case let .number(a) = self, case let .number(b) = other { return abs(a - b) < 1e-6 }
        return self == other
    }

    fileprivate var canonical: String {
        switch self {
        case let .number(number): String(format: "%.6g", number)
        case let .flag(flag): flag ? "on" : "off"
        case let .text(text): text
        }
    }
}

typealias VariantValues = [String: VariantValue]

extension Dictionary where Key == String, Value == VariantValue {
    /// Whether the dials in `now` are set as this variant sets them. A
    /// dial the variant does not know is not held against it.
    func matches(_ now: VariantValues) -> Bool {
        allSatisfy { key, value in now[key].map(value.matches) ?? true }
    }

    fileprivate var canonical: String {
        keys.sorted().map { "\($0)=\(self[$0]!.canonical)" }.joined(separator: ";")
    }
}

extension ControlSpec {
    /// The dial's value as a variant keeps it. Nil for a row that holds
    /// none (a button, a readout, a note).
    var variantValue: VariantValue? {
        switch kind {
        case let .slider(spec): return .number(spec.value.wrappedValue)
        case let .stepper(spec): return .number(spec.value.wrappedValue)
        case let .toggle(isOn): return .flag(isOn.wrappedValue)
        case let .choice(spec):
            let index = spec.selection.wrappedValue
            return spec.titles.indices.contains(index) ? .text(spec.titles[index]) : nil
        case .action, .readout, .note: return nil
        }
    }

    /// Sets the dial, when the value is one it can take. A number is
    /// written as it is, past the ends of a slider's range too: the
    /// range is what a hand can reach, not what the design may be.
    func write(_ value: VariantValue) {
        switch (kind, value) {
        case let (.slider(spec), .number(number)):
            if spec.value.wrappedValue != number { spec.value.wrappedValue = number }
        case let (.stepper(spec), .number(number)):
            if spec.value.wrappedValue != number { spec.value.wrappedValue = number }
        case let (.toggle(isOn), .flag(flag)):
            if isOn.wrappedValue != flag { isOn.wrappedValue = flag }
        case let (.choice(spec), .text(title)):
            guard let index = spec.titles.firstIndex(of: title) else { return }
            if spec.selection.wrappedValue != index { spec.selection.wrappedValue = index }
        default:
            break
        }
    }

    /// The value as the row would show it: "453 pt", "on", "Full bleed".
    func describe(_ value: VariantValue) -> String {
        switch (kind, value) {
        case let (.slider(spec), .number(number)): spec.format.string(number)
        case let (.stepper(spec), .number(number)): spec.format.string(number)
        default: value.canonical
        }
    }

    /// The dial's name in a sentence: its section, where it has one,
    /// then its label.
    var spokenName: String {
        let parts = key.split(separator: "/").map(String.init)
        guard parts.count >= 3 else { return label }
        return "\(parts[parts.count - 2]) \(label.prefix(1).lowercased() + label.dropFirst())"
    }
}

// MARK: - Entries

/// A variant saved while tuning.
struct SavedVariant: Codable, Equatable {
    var id: String
    var name: String
    var values: VariantValues
}

/// One thing listed on the Variants page.
struct VariantEntry: Identifiable, Equatable {
    enum Kind { case code, saved, custom }

    static let customID = "custom"

    var id: String
    var name: String
    var letter: String
    var kind: Kind
    var values: VariantValues
    /// What its picture is kept under.
    var picture: String

    static func letter(at index: Int) -> String {
        let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        return letters.indices.contains(index) ? String(letters[index]) : "\(index + 1)"
    }
}

/// A variant as it is copied: a line a person can read, then this.
private struct VariantPacket: Codable {
    var finetune = 1
    var panel: String?
    var variant: String?
    var values: VariantValues
}

// MARK: - The store

@MainActor
final class VariantStore: ObservableObject {
    @Published private(set) var entries: [VariantEntry] = []
    /// The entry the dials are set as: `VariantEntry.customID` when
    /// they match no variant.
    @Published private(set) var current = ""
    /// The dials moved since the variant you started on, by control id.
    @Published private(set) var changed: Set<String> = []
    /// Whether the panel these are the variants of is the one a
    /// screen's dial would open now. What has moved in one screen's
    /// panel is not said on another's, or on the same screen come back
    /// afresh.
    @Published private(set) var isInFront = true
    /// A dial has moved and is in no variant yet.
    var hasUnsaved: Bool { isInFront && !changed.isEmpty }
    @Published private(set) var pictures: [String: UIImage] = [:]
    @Published private(set) var notice: String?
    private(set) var isDeveloping = false
    /// The reset button has been tapped once and waits for the second.
    @Published var resetIsArmed = false
    var confirmFrame = CGRect.zero
    @Published var showsPictures: Bool {
        didSet {
            UserDefaults.standard.set(showsPictures ? "pictures" : "list", forKey: Keys.view)
            if showsPictures { developIfNeeded() }
        }
    }

    weak var model: PanelModel?
    /// Draws the app's window into an image. `fresh` waits for what was
    /// just set to be drawn first.
    var takePicture: ((_ fresh: Bool) -> UIImage?)?
    /// Holds a still of the app over it while pictures are taken, so
    /// stepping through the variants does not show.
    var freeze: ((Bool) -> Void)?
    /// Asks for a name in an alert, and answers with it (nothing when
    /// the alert was cancelled).
    var askName: ((_ current: String, _ done: @escaping @MainActor (String?) -> Void) -> Void)?
    /// The screen: a picture has its shape, and is sized from it.
    var screen = CGSize(width: 402, height: 874)
    var aspect: CGFloat { screen.height / max(screen.width, 1) }
    var isVisible = false {
        didSet {
            guard isVisible else { return }
            // Custom's picture is taken here, on the page that shows
            // it, and not while dials are being moved on another tab.
            scheduleCustomPicture(after: 90)
            developIfNeeded()
        }
    }

    private var spec = PanelSpec.empty
    /// The dials, read off the panel once each time it is declared.
    private var controls: [ControlSpec] = []
    private var learned: [String: VariantValues] = [:] { didSet { shelfList = nil } }
    private var needsLearning = true
    /// The dials the variants were last read over. A panel whose dials
    /// have changed since (a row inside an `if` came or went) is read
    /// again.
    private var learnedKeys: [String] = []
    private var variantKeys: [String] { controls.filter(\.inVariants).map(\.key) }
    private var saved: [SavedVariant] = [] { didSet { shelfList = nil } }
    /// The variants from code and the saved ones as the page lists
    /// them. They do not change while a dial moves, so the list is made
    /// again only when one of them does.
    private var shelfList: [VariantEntry]?
    /// Pictures looked for and not found, so the disk is asked once.
    private var absent: Set<String> = []
    /// The draft that Custom's picture is a picture of.
    private var customPictured: String?
    private var saveSoon: Task<Void, Never>?
    private var draft: VariantValues?
    private var draftBase: String?
    private var base = ""
    private var wasCustom = false
    private var keepDraft = false
    private var noticeToken = 0
    private var customShot: Task<Void, Never>?
    /// A variant picked while the pictures were being taken: it is set
    /// once they are.
    private var pickedMeanwhile: String?
    /// Pictures that could not be taken this time the panel is open.
    /// They are not tried again until it opens next.
    private var untaken: Set<String> = []
    private var disarm: Task<Void, Never>?
    private var openedAt = 0.0
    /// Pictures being read from disk and made ready to draw.
    private var loading: Set<String> = []
    private var prewarmed: Set<String> = []

    /// How long a variant is given to be drawn before its picture is
    /// taken, while stepping through them.
    static let settle = 30

    private enum Keys {
        static let view = "FineTune.variantsView"
        static let shelf = "FineTune.variants."
        static let lesson = "FineTune.variantsLearned."
    }

    /// What was learned about the variants written in code, and the
    /// build of the app it was learned from.
    private struct Lesson: Codable {
        var build: String
        var names: [String]
        /// The dials the variants were read over.
        var keys: [String]
        var values: [String: VariantValues]
    }

    /// This build of the app: its number, and when its code was last
    /// made. The code may be in the app's own file, in a library beside
    /// it (a debug build keeps it there) or in a framework inside the
    /// app, so the newest of them is the one that counts.
    private static let build: String = {
        let number = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        var files = [Bundle.main.executableURL].compactMap { $0 }
        func contents(_ folder: URL?) -> [URL] {
            folder.flatMap { try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil) } ?? []
        }
        files += contents(Bundle.main.bundleURL).filter { $0.pathExtension == "dylib" }
        files += contents(Bundle.main.privateFrameworksURL).map { item in
            item.pathExtension == "framework" ? item.appendingPathComponent(item.deletingPathExtension().lastPathComponent) : item
        }
        let made = files
            .compactMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }
            .map(\.timeIntervalSince1970).max() ?? 0
        return "\(number)|\(Int(made))"
    }()

    /// What each variant sets was read on an earlier launch of this
    /// same build: it is the code's answer, and the code has not
    /// changed, so it is not asked again.
    private func recall() -> Bool {
        guard let data = UserDefaults.standard.data(forKey: Keys.lesson + spec.title),
              let lesson = try? JSONDecoder().decode(Lesson.self, from: data),
              lesson.build == Self.build, lesson.names == spec.variants.map(\.name),
              lesson.keys == variantKeys else { return false }
        learned = lesson.values
        learnedKeys = lesson.keys
        needsLearning = false
        return true
    }

    init() {
        showsPictures = UserDefaults.standard.string(forKey: Keys.view) != "list"
    }

    var hasVariants: Bool { !spec.variants.isEmpty }
    var isCustom: Bool { current == VariantEntry.customID }
    var currentEntry: VariantEntry? { entries.first { $0.id == current } }

    func changedCount(in page: PageSpec) -> Int {
        guard !changed.isEmpty else { return 0 }
        return page.sections.reduce(0) { sum, section in
            sum + section.controls.filter { changed.contains($0.id) }.count
        }
    }

    // MARK: Following the panel

    /// The panel is about to open.
    func willOpen() {
        openedAt = CACurrentMediaTime()
        untaken = []
    }

    /// The panel has closed, or is closing.
    func didClose() {
        isVisible = false
        customShot?.cancel()
    }

    func setInFront(_ inFront: Bool) {
        if inFront != isInFront { isInFront = inFront }
    }

    func adopt(_ next: PanelSpec) {
        let isOtherPanel = next.title != spec.title
        if next.variants.map(\.name) != spec.variants.map(\.name) { shelfList = nil }
        spec = next
        controls = next.pages.flatMap { $0.sections.flatMap(\.controls) }
        if isOtherPanel {
            load()
            learned = [:]
            wasCustom = false
            needsLearning = true
        }
        guard hasVariants else {
            if !entries.isEmpty { entries = [] }
            if !changed.isEmpty { changed = [] }
            if !current.isEmpty { current = "" }
            return
        }
        guard !isDeveloping else { return }
        if needsLearning || learnedKeys != variantKeys || spec.variants.contains(where: { learned[$0.name] == nil }) {
            shelfList = nil
            if !recall() { learn() }
        }
        refresh()
    }

    /// Which of the panel's dials: the ones variants hold, the ones
    /// kept out of them, or both.
    private enum Dials {
        case inVariants, outside, all

        func holds(_ control: ControlSpec) -> Bool {
            switch self {
            case .inVariants: control.inVariants
            case .outside: !control.inVariants
            case .all: true
            }
        }
    }

    /// What the dials are set to now.
    private func snapshot(_ dials: Dials = .inVariants) -> VariantValues {
        var values: VariantValues = [:]
        for control in controls where dials.holds(control) {
            if let value = control.variantValue { values[control.key] = value }
        }
        return values
    }

    private func write(_ values: VariantValues, to dials: Dials = .inVariants) {
        for control in controls where dials.holds(control) {
            if let value = values[control.key] { control.write(value) }
        }
    }

    /// Back to where things were. When that is one of the variants, its
    /// own code gets there in one go, and sets again whatever it sets
    /// that has no dial; the dials are then written only where they
    /// still differ. Every write is the app's state changing, and an app
    /// may do real work on each one.
    private func putBack(_ home: VariantValues) {
        if let same = spec.variants.first(where: { learned[$0.name]?.matches(home) == true }) {
            same.apply()
        }
        write(home, to: .all)
    }

    /// Runs each variant written in code once, reads the dials, and
    /// puts everything back: all within one turn, so nothing is drawn.
    private func learn() {
        needsLearning = false
        let home = snapshot(.all)
        quietly {
            for variant in spec.variants {
                variant.apply()
                learned[variant.name] = snapshot()
            }
            putBack(home)
        }
        learnedKeys = variantKeys
        // Kept for the next launch of this build: running every variant
        // and putting every dial back is the dearest thing here.
        let lesson = Lesson(build: Self.build, names: spec.variants.map(\.name), keys: learnedKeys,
                            values: learned)
        if let data = try? JSONEncoder().encode(lesson) {
            UserDefaults.standard.set(data, forKey: Keys.lesson + spec.title)
        }
    }

    private func quietly(_ body: () -> Void) {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction, body)
    }

    /// Works out, from what the dials are set to, which variant is in
    /// force, what has moved since, and what the page lists.
    func refresh() {
        guard hasVariants, !isDeveloping else { return }
        let now = snapshot()
        var list = shelfList ?? makeShelfList()

        let match = list.first { $0.values.matches(now) }
        if let match {
            base = match.id
            if wasCustom, !keepDraft { draft = nil }
        } else {
            if !wasCustom { draftBase = base }
            draft = now
        }
        keepDraft = false
        wasCustom = match == nil
        if !list.contains(where: { $0.id == base }) { base = list.first?.id ?? "" }

        let reference = list.first { $0.id == base }?.values ?? [:]
        var moved: Set<String> = []
        for control in controls where control.inVariants {
            guard let value = now[control.key], let designed = reference[control.key] else { continue }
            if !value.matches(designed) { moved.insert(control.id) }
        }

        if draft != nil {
            // Its values are the draft's, kept beside the list: the list
            // then stays as it is while a dial moves.
            list.append(VariantEntry(id: VariantEntry.customID, name: "Custom",
                                     letter: VariantEntry.letter(at: list.count), kind: .custom, values: [:],
                                     picture: customKey))
        }

        let next = match?.id ?? VariantEntry.customID
        let listChanged = list != entries
        if listChanged { entries = list }
        if next != current { current = next }
        if moved != changed { changed = moved }
        if moved.isEmpty, resetIsArmed { resetIsArmed = false }
        if listChanged {
            persist()
            prune()
            loadPictures(list.map(\.picture), of: spec.title)
        } else {
            persistSoon()
        }
        scheduleCustomPicture()
        developIfNeeded()
    }

    private func makeShelfList() -> [VariantEntry] {
        var list: [VariantEntry] = []
        for variant in spec.variants {
            let values = learned[variant.name] ?? [:]
            list.append(VariantEntry(id: "code:" + variant.name, name: variant.name,
                                     letter: VariantEntry.letter(at: list.count), kind: .code, values: values,
                                     picture: pictureKey(values)))
        }
        // A saved variant holds every dial the panel has now. One added
        // to the panel since it was saved is as the design has it, and
        // so is an option its dial no longer offers: otherwise the
        // variant would match whatever those dials were set to. A
        // number is held to the range its slider has now.
        let design = spec.variants.first.flatMap { learned[$0.name] } ?? [:]
        let dials = Dictionary(controls.filter(\.inVariants).map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        for variant in saved {
            var values = design
            for (key, value) in variant.values {
                if let fitted = dials[key]?.fitted(value) { values[key] = fitted }
            }
            list.append(VariantEntry(id: variant.id, name: variant.name,
                                     letter: VariantEntry.letter(at: list.count), kind: .saved,
                                     values: values, picture: pictureKey(values)))
        }
        shelfList = list
        return list
    }

    // MARK: Choosing, saving

    func select(_ id: String) {
        guard !isDeveloping else {
            pickedMeanwhile = id
            return
        }
        guard id != current else { return }
        Haptics.tick()
        if id == VariantEntry.customID {
            guard let draft else { return }
            write(draft)
            if let draftBase { base = draftBase }
        } else if let entry = entries.first(where: { $0.id == id }) {
            apply(entry)
            base = id
            keepDraft = true
        }
        model?.touch()
    }

    private func apply(_ entry: VariantEntry) {
        if entry.kind == .code, let variant = spec.variants.first(where: { "code:" + $0.name == entry.id }) {
            // Whatever its code touches, a dial kept outside variants
            // is where it was afterwards.
            let outside = snapshot(.outside)
            variant.apply()
            write(outside, to: .outside)
        }
        // And every dial it was read as setting, so the dials match it
        // whatever the code left alone.
        write(entry.values)
    }

    /// What one dial goes back to: its value in the variant you
    /// started on.
    func reference(for control: ControlSpec) -> VariantValue? {
        guard control.inVariants else { return nil }
        return (shelfList ?? entries).first { $0.id == base }?.values[control.key]
    }

    /// One dial back to where the variant you started on has it.
    func reset(_ control: ControlSpec) {
        guard !isDeveloping, changed.contains(control.id), let value = reference(for: control) else { return }
        Haptics.stop()
        control.write(value)
        model?.touch()
    }

    /// Custom becomes the next variant, whether the dials are on it now
    /// or it is waiting while another variant is looked at.
    func save() {
        guard !isDeveloping, let draft, let custom = entries.last, custom.kind == .custom else { return }
        Haptics.tap()
        let from = entries.first { $0.id == (draftBase ?? base) }?.name ?? "Variant"
        let variant = SavedVariant(id: UUID().uuidString, name: uniqueName(from + " 2"), values: draft)
        saved.append(variant)
        // Its picture is Custom's: the screen itself, when the dials
        // are on it.
        if let image = (isCustom ? takePicture?(false) : nil) ?? pictures[customKey] {
            keep(image, for: pictureKey(draft))
        }
        self.draft = nil
        forget(customKey)
        if isCustom {
            base = variant.id
            wasCustom = false
        }
        model?.touch()
        say("Saved as \(custom.letter), \(variant.name)")
    }

    /// Custom is dropped. When the dials are on it, they go back to the
    /// variant it started from.
    func discard() {
        guard draft != nil else { return }
        if isCustom, let target = entries.first(where: { $0.id == (draftBase ?? base) }) ?? entries.first {
            apply(target)
        }
        draft = nil
        forget(customKey)
        model?.touch()
    }

    func delete(_ id: String) {
        guard let index = saved.firstIndex(where: { $0.id == id }) else { return }
        let name = saved[index].name
        saved.remove(at: index)
        model?.touch()
        say("Deleted \(name)")
    }

    /// Asks for a new name for a saved variant. One written in code
    /// keeps the name the code gave it.
    func rename(_ id: String) {
        guard !isDeveloping, let variant = saved.first(where: { $0.id == id }) else { return }
        askName?(variant.name) { [weak self] name in
            guard let name else { return }
            self?.rename(id, to: name)
        }
    }

    func rename(_ id: String, to wanted: String) {
        let name = String(wanted.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        guard let index = saved.firstIndex(where: { $0.id == id }), !name.isEmpty, name != saved[index].name else { return }
        saved[index].name = uniqueName(name)
        model?.touch()
        say("Renamed to \(saved[index].name)")
    }

    /// A saved variant takes the dials as they are now.
    func replace(_ id: String) {
        guard let index = saved.firstIndex(where: { $0.id == id }), isCustom, let draft else { return }
        saved[index].values = draft
        self.draft = nil
        forget(customKey)
        wasCustom = false
        model?.touch()
        say("Replaced \(saved[index].name)")
    }

    private func uniqueName(_ wanted: String) -> String {
        let taken = Set(entries.map(\.name))
        guard taken.contains(wanted) else { return wanted }
        // "Roomy 2" is taken: "Roomy 3", and so on.
        var stem = wanted
        var number = 2
        if let space = wanted.lastIndex(of: " "), let parsed = Int(wanted[wanted.index(after: space)...]) {
            stem = String(wanted[..<space])
            number = parsed
        }
        while taken.contains("\(stem) \(number)") { number += 1 }
        return "\(stem) \(number)"
    }

    // MARK: Putting dials back

    /// One tab's dials go back to the variant you started on.
    func reset(_ page: PageSpec) {
        guard let reference = entries.first(where: { $0.id == base })?.values else { return }
        Haptics.tap()
        for control in page.sections.flatMap(\.controls) where control.inVariants {
            if let value = reference[control.key] { control.write(value) }
        }
        model?.touch()
    }

    /// Every dial goes back to the variant you started on.
    func resetAll() {
        resetIsArmed = false
        disarm?.cancel()
        guard let target = entries.first(where: { $0.id == base }) else { return }
        Haptics.stop()
        apply(target)
        model?.touch()
    }

    func armReset() {
        Haptics.tick()
        resetIsArmed = true
        disarm?.cancel()
        disarm = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled else { return }
            self?.resetIsArmed = false
        }
    }

    // MARK: Copy and paste

    /// The variant as text: a heading, a line a person can read, and
    /// the values a panel can take back.
    func text(for entry: VariantEntry) -> String {
        let design = entries.first?.values ?? [:]
        let values = entry.kind == .custom ? (draft ?? [:]) : entry.values
        var moved: [String] = []
        for control in controls where control.inVariants {
            guard let value = values[control.key], let designed = design[control.key],
                  !value.matches(designed) else { continue }
            moved.append("\(control.spokenName) \(control.describe(value))")
        }
        var line = "The same as \(entries.first?.name ?? "the design")."
        if !moved.isEmpty {
            line = moved.prefix(12).joined(separator: " · ")
            if moved.count > 12 { line += " · and \(moved.count - 12) more" }
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let packet = VariantPacket(panel: spec.title, variant: entry.name, values: values)
        let json = (try? encoder.encode(packet)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        return "\(spec.title) · \(entry.name)\n\(line)\n\(json)"
    }

    func copy(_ id: String? = nil) {
        guard let entry = entries.first(where: { $0.id == (id ?? current) }) else { return }
        Haptics.tap()
        UIPasteboard.general.string = text(for: entry)
        say(entry.kind == .custom ? "Copied the dials as they are" : "Copied \(entry.letter), \(entry.name)")
    }

    func paste() {
        guard !isDeveloping else { return }
        guard let text = UIPasteboard.general.string, !text.isEmpty else {
            say("Nothing to paste")
            return
        }
        paste(text)
    }

    func paste(_ text: String) {
        guard let packet = Self.packet(in: text) else {
            say("No variant in what was copied")
            return
        }
        var values = snapshot()
        var taken = 0
        var missed = 0
        let byKey = Dictionary(controls.filter(\.inVariants).map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        for (key, value) in packet.values {
            guard let control = byKey[key], let fitted = control.fitted(value) else {
                missed += 1
                continue
            }
            values[key] = fitted
            taken += 1
        }
        guard taken > 0 else {
            say("None of its dials are in this panel")
            return
        }
        Haptics.tap()
        if let same = entries.first(where: { $0.kind != .custom && $0.values.matches(values) }) {
            select(same.id)
            say("The same as \(same.letter), \(same.name)")
            return
        }
        let variant = SavedVariant(id: UUID().uuidString, name: uniqueName(packet.variant ?? "Pasted"), values: values)
        saved.append(variant)
        write(values)
        base = variant.id
        keepDraft = true
        model?.touch()
        let letter = entries.first { $0.id == variant.id }?.letter ?? ""
        say("Pasted as \(letter), \(variant.name)" + (missed > 0 ? " · \(missed) not found" : ""))
    }

    /// The first object in the text that reads as a variant.
    private static func packet(in text: String) -> VariantPacket? {
        let characters = Array(text)
        var start = 0
        while let open = characters[start...].firstIndex(of: "{") {
            var depth = 0
            var inString = false
            var escaped = false
            var index = open
            while index < characters.count {
                let character = characters[index]
                if inString {
                    if escaped { escaped = false } else if character == "\\" { escaped = true } else if character == "\"" { inString = false }
                } else if character == "\"" {
                    inString = true
                } else if character == "{" {
                    depth += 1
                } else if character == "}" {
                    depth -= 1
                    if depth == 0 { break }
                }
                index += 1
            }
            if index < characters.count, let data = String(characters[open...index]).data(using: .utf8),
               let packet = try? JSONDecoder().decode(VariantPacket.self, from: data) {
                return packet
            }
            start = open + 1
        }
        return nil
    }

    private func say(_ text: String) {
        noticeToken += 1
        let token = noticeToken
        withAnimation(.snappy(duration: 0.24)) { notice = text }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2.6))
            guard let self, self.noticeToken == token else { return }
            withAnimation(.snappy(duration: 0.24)) { self.notice = nil }
        }
    }

    // MARK: Pictures

    /// Custom's picture is kept too, so a draft left for later still
    /// has its picture on the next launch.
    private var customKey: String { "custom-" + Self.hash(spec.title) }

    private static func hash(_ text: String) -> String {
        // FNV-1a: the same text gives the same name, on any launch.
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return String(hash, radix: 16)
    }

    private func forget(_ key: String) {
        pictures[key] = nil
        try? FileManager.default.removeItem(at: folder.appendingPathComponent(key + ".heic"))
    }

    /// Drops the pictures no entry shows any more: of a variant that
    /// was deleted or replaced, or of one whose values the code changed.
    private func prune() {
        let shown = Set(entries.map(\.picture)).union([customKey])
        if pictures.keys.contains(where: { !shown.contains($0) }) {
            pictures = pictures.filter { shown.contains($0.key) }
        }
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "heic"
            && !shown.contains(file.deletingPathExtension().lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    /// A picture is a snapshot: taken once, of the variant as the screen
    /// showed it then, and kept under the variant's own values. A dial
    /// kept out of variants (which photo, say) does not remake it.
    private func pictureKey(_ values: VariantValues) -> String {
        Self.hash("\(spec.title)|\(values.canonical)")
    }

    /// Where a panel's pictures are kept: a folder of its own, so the
    /// ones it no longer shows can be told from another panel's.
    private static func folder(of title: String) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("FineTune/Variants/" + hash(title), isDirectory: true)
    }

    private var folder: URL { Self.folder(of: spec.title) }

    /// A picture is kept on disk as it was taken and held in memory at
    /// about the size a tile draws it: a third of the bytes.
    private nonisolated static func tileSized(_ image: UIImage) -> UIImage {
        let width: CGFloat = 320
        guard image.size.width * image.scale > width * 1.15 else { return image.preparingForDisplay() ?? image }
        let size = CGSize(width: width, height: (width * image.size.height / max(image.size.width, 1)).rounded())
        return image.preparingThumbnail(of: size) ?? image
    }

    private func keep(_ image: UIImage, for key: String) {
        pictures[key] = Self.tileSized(image)
        absent.remove(key)
        let folder = folder
        Task.detached(priority: .utility) {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? image.heicData()?.write(to: folder.appendingPathComponent(key + ".heic"), options: .atomic)
        }
    }

    /// Where a picture made earlier is: taken on this device on an
    /// earlier launch, or shipped in the app (a folder of them named
    /// `FineTuneVariants` in the bundle).
    private static func file(for key: String, of title: String) -> URL? {
        let taken = folder(of: title).appendingPathComponent(key + ".heic")
        if FileManager.default.fileExists(atPath: taken.path) { return taken }
        return Bundle.main.url(forResource: key, withExtension: "heic", subdirectory: "FineTuneVariants")
            ?? Bundle.main.url(forResource: key, withExtension: "heic")
    }

    /// Reads pictures made earlier, off the main thread, and has them
    /// ready to draw before they are shown.
    private func loadPictures(_ keys: [String], of title: String) {
        for key in keys where pictures[key] == nil && !loading.contains(key) && !absent.contains(key) {
            guard let url = Self.file(for: key, of: title) else {
                absent.insert(key)
                continue
            }
            loading.insert(key)
            Task.detached(priority: .userInitiated) { [weak self] in
                let image = UIImage(contentsOfFile: url.path)
                let ready = image.map(Self.tileSized)
                await MainActor.run {
                    guard let self else { return }
                    self.loading.remove(key)
                    if let ready, self.pictures[key] == nil { self.pictures[key] = ready }
                    if self.loading.isEmpty { self.developIfNeeded() }
                }
            }
        }
    }

    /// A screen has declared this panel: the pictures it last showed
    /// are read now, so they are there when the panel opens.
    func prewarm(title: String) {
        guard !prewarmed.contains(title) else { return }
        prewarmed.insert(title)
        let shelf = UserDefaults.standard.data(forKey: Keys.shelf + title)
            .flatMap { try? JSONDecoder().decode(Shelf.self, from: $0) }
        loadPictures(shelf?.pictures ?? [], of: title)
    }

    /// Custom's picture: the screen, once the dials have rested.
    private var draftMark: String? { draft.map { Self.hash($0.canonical) } }

    /// Custom's picture follows the draft, a moment after the dials
    /// rest. Only on the page that shows it: a picture of the whole
    /// screen costs a few frames, and that must not land while a dial
    /// is being tried on another tab.
    private func scheduleCustomPicture(after delay: Int = 380) {
        customShot?.cancel()
        guard isVisible, isCustom, takePicture != nil, !loading.contains(customKey) else { return }
        guard pictures[customKey] == nil || customPictured != draftMark else { return }
        customShot = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(delay))
            guard !Task.isCancelled, let self, self.isVisible, self.isCustom, !self.isDeveloping else { return }
            guard let image = self.takePicture?(false) else { return }
            self.keep(image, for: self.customKey)
            self.customPictured = self.draftMark
            self.persistSoon()
        }
    }

    /// Throws the pictures away and takes them again: for one that
    /// caught the app at a bad moment.
    func retake() {
        guard !isDeveloping else { return }
        for entry in entries where entry.kind != .custom {
            forget(entry.picture)
        }
        untaken = []
        developIfNeeded()
    }

    /// Takes the pictures that are missing, when the page that shows
    /// them is open.
    func developIfNeeded() {
        guard isVisible, showsPictures, !isDeveloping, takePicture != nil, loading.isEmpty else { return }
        guard !missingPictures.isEmpty else { return }
        isDeveloping = true
        Task { @MainActor in
            // Not while the panel is still on its way up: the app is
            // moving, and a still of it would not sit over it.
            let wait = 0.7 - (CACurrentMediaTime() - openedAt)
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            await develop(missingPictures)
        }
    }

    private var missingPictures: [VariantEntry] {
        entries.filter { entry in
            // Custom's is taken as the dials rest, while they are on
            // it. Here only when it waits unshown and has none.
            if entry.kind == .custom, isCustom || draft == nil { return false }
            return pictures[entry.picture] == nil && !untaken.contains(entry.picture)
        }
    }

    /// Steps through the variants behind a still of the app, taking a
    /// picture of each, then puts the dials back.
    private func develop(_ missing: [VariantEntry]) async {
        defer {
            isDeveloping = false
            model?.touch()
            if let id = pickedMeanwhile {
                pickedMeanwhile = nil
                select(id)
            }
        }
        guard !missing.isEmpty, isVisible else { return }
        // Whatever was last set has been drawn before the still is taken.
        try? await Task.sleep(for: .milliseconds(Self.settle))
        let home = snapshot(.all)
        freeze?(true)
        for entry in missing {
            // Only while the page that shows them is open. On another
            // tab a dial may be under a finger, and with the panel
            // closed nothing covers the app: the rest wait.
            guard isVisible else { break }
            quietly {
                if entry.kind == .custom {
                    write(draft ?? [:])
                } else {
                    apply(entry)
                }
            }
            try? await Task.sleep(for: .milliseconds(Self.settle))
            guard isVisible else { break }
            // It is kept for good, so it waits for whatever the screen
            // draws late (a blur made off the main thread, a picture
            // still loading): taken again until two in a row match.
            var picture = takePicture?(true)
            for _ in 0..<4 {
                try? await Task.sleep(for: .milliseconds(70))
                guard isVisible, let next = takePicture?(true) else { break }
                let steady = picture.map { Self.looksSame($0, next) } ?? false
                picture = next
                if steady { break }
            }
            // One caught as the page was left is not kept.
            guard isVisible else { break }
            if let picture {
                keep(picture, for: entry.picture)
                if entry.kind == .custom { customPictured = draftMark }
            } else {
                untaken.insert(entry.picture)
            }
        }
        quietly { putBack(home) }
        try? await Task.sleep(for: .milliseconds(Self.settle))
        freeze?(false)
    }

    /// Whether two pictures of the screen show the same thing, near
    /// enough: each is drawn very small and the two are compared.
    private static func looksSame(_ a: UIImage, _ b: UIImage) -> Bool {
        let one = fingerprint(a), other = fingerprint(b)
        guard !one.isEmpty, one.count == other.count else { return false }
        var total = 0
        for index in one.indices { total += abs(Int(one[index]) - Int(other[index])) }
        return Double(total) / Double(one.count) < 1.2
    }

    private static func fingerprint(_ image: UIImage) -> [UInt8] {
        let width = 20, height = 44
        guard let source = image.cgImage else { return [] }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: width * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.interpolationQuality = .medium
            context.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? bytes : []
    }

    // MARK: Keeping

    private struct Shelf: Codable {
        var saved: [SavedVariant] = []
        var draft: VariantValues?
        var draftBase: String?
        var base = ""
        /// The pictures the page last showed, to read before it opens.
        var pictures: [String]?
        /// The draft that Custom's picture shows.
        var customPicture: String?
    }

    private func load() {
        let shelf = UserDefaults.standard.data(forKey: Keys.shelf + spec.title)
            .flatMap { try? JSONDecoder().decode(Shelf.self, from: $0) } ?? Shelf()
        saved = shelf.saved
        draft = shelf.draft
        draftBase = shelf.draftBase
        base = shelf.base
        customPictured = shelf.customPicture
    }

    private var lastShelf: Data?

    private func persist() {
        guard !spec.title.isEmpty else { return }
        saveSoon?.cancel()
        let shelf = Shelf(saved: saved, draft: draft, draftBase: draftBase, base: base,
                          pictures: entries.map(\.picture), customPicture: customPictured)
        guard let data = try? JSONEncoder().encode(shelf), data != lastShelf else { return }
        lastShelf = data
        UserDefaults.standard.set(data, forKey: Keys.shelf + spec.title)
    }

    /// What a moving dial changes (the draft) is written once the dials
    /// rest, and not on every frame of a drag.
    private func persistSoon() {
        saveSoon?.cancel()
        saveSoon = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            self?.persist()
        }
    }
}

private extension ControlSpec {
    /// A pasted value as this dial can take it: held to a slider's
    /// range, an option only if the dial has it.
    func fitted(_ value: VariantValue) -> VariantValue? {
        switch (kind, value) {
        case let (.slider(spec), .number(number)):
            return .number(min(max(number, spec.range.lowerBound), spec.range.upperBound))
        case let (.stepper(spec), .number(number)):
            return .number(min(max(number, spec.range.lowerBound), spec.range.upperBound))
        case (.toggle, .flag):
            return value
        case let (.choice(spec), .text(title)):
            return spec.titles.contains(title) ? value : nil
        default:
            return nil
        }
    }
}
