import AppKit
import SwiftUI

// MARK: - Pomodoro (runs on top of the Hours tracker; never touches a TimeEntry)

/// Work / break countdown that cycles until stopped. The running phase is stored as its end DATE
/// (UserDefaults), so a restart or a sleep keeps the countdown; a phase that ended while Kajo was
/// away moves to the next phase once, starting now (missed cycles are not replayed).
final class PomodoroModel: ObservableObject {
    enum Phase: String { case work, rest }

    // Clamp only when out of range: reassigning a @Published property inside its own didSet re-enters it.
    @Published var workMinutes: Int { didSet { if workMinutes != Self.clamp(workMinutes) { workMinutes = Self.clamp(workMinutes) }; defaults.set(workMinutes, forKey: K.work); rebase(.work, oldValue, workMinutes) } }
    @Published var breakMinutes: Int { didSet { if breakMinutes != Self.clamp(breakMinutes) { breakMinutes = Self.clamp(breakMinutes) }; defaults.set(breakMinutes, forKey: K.rest); rebase(.rest, oldValue, breakMinutes) } }
    /// Start with a task, stop with it (HoursModel → owner's closure → autoStart/autoStop).
    @Published var auto: Bool { didSet { defaults.set(auto, forKey: K.auto) } }
    @Published private(set) var phase: Phase = .work
    @Published private(set) var endsAt: Date?                 // set while running
    @Published private(set) var pausedRemaining: TimeInterval? // set while paused
    @Published private(set) var tick = Date()                 // drives the countdown readouts

    var running: Bool { endsAt != nil }
    var paused: Bool { pausedRemaining != nil }
    var active: Bool { running || paused }
    var remaining: TimeInterval {
        if let e = endsAt { return max(0, e.timeIntervalSince(now())) }
        return pausedRemaining ?? 0
    }
    var mmss: String {
        let s = Int(remaining.rounded(.up))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    private enum K {
        static let work = "pomodoro.workMinutes", rest = "pomodoro.breakMinutes", auto = "pomodoro.auto"
        static let phase = "pomodoro.phase", endsAt = "pomodoro.endsAt", paused = "pomodoro.pausedRemaining"
    }
    private let defaults: UserDefaults
    private let now: () -> Date                               // injectable for the DEBUG self-check only
    private let alert: (Phase, Int) -> Void                   // phase just entered + its minutes
    private var ticker: Timer?

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init,
         alert: @escaping (Phase, Int) -> Void = PomodoroModel.notify) {
        self.defaults = defaults; self.now = now; self.alert = alert
        workMinutes = Self.clamp(defaults.object(forKey: K.work) as? Int ?? 25)
        breakMinutes = Self.clamp(defaults.object(forKey: K.rest) as? Int ?? 5)
        auto = defaults.bool(forKey: K.auto)
        phase = Phase(rawValue: defaults.string(forKey: K.phase) ?? "") ?? .work
        if let t = defaults.object(forKey: K.endsAt) as? Double {
            endsAt = Date(timeIntervalSinceReferenceDate: t)
        } else if let p = defaults.object(forKey: K.paused) as? Double {
            pausedRemaining = p
        }
        if running { checkEnd(); startTicker() }
    }

    private static func clamp(_ m: Int) -> Int { min(180, max(1, m)) }
    private func length(_ p: Phase) -> TimeInterval { TimeInterval((p == .work ? workMinutes : breakMinutes) * 60) }

    /// A changed length applies to the phase in progress too: its end moves by the difference
    /// (the time already spent stays spent; a now-past end switches phase at once).
    private func rebase(_ p: Phase, _ old: Int, _ new: Int) {
        guard p == phase, old != new, old == Self.clamp(old), new == Self.clamp(new) else { return }
        let d = TimeInterval((new - old) * 60)
        if let e = endsAt { endsAt = e.addingTimeInterval(d); persist(); checkEnd() }
        else if let r = pausedRemaining { pausedRemaining = max(0, r + d); persist() }
    }

    // MARK: controls
    func start() {
        phase = .work; pausedRemaining = nil
        endsAt = now().addingTimeInterval(length(.work))
        persist(); startTicker()
    }
    func pause() {
        guard let e = endsAt else { return }
        pausedRemaining = max(0, e.timeIntervalSince(now())); endsAt = nil
        persist(); stopTicker()
    }
    func resume() {
        guard let p = pausedRemaining else { return }
        endsAt = now().addingTimeInterval(p); pausedRemaining = nil
        persist(); startTicker()
    }
    func stop() {
        endsAt = nil; pausedRemaining = nil; phase = .work
        persist(); stopTicker()
    }
    /// Hours hooks (only act when `auto` is on): a task start starts a stopped pomodoro,
    /// a task stop stops it. Turning `auto` on by itself starts nothing.
    func autoStart() { if auto && !active { start() } }
    func autoStop() { if auto { stop() } }

    // MARK: clock
    /// Called every second while running (and by the self-check): past the end date → next phase, starting now.
    func checkEnd() {
        tick = now()
        guard let e = endsAt, e <= tick else { return }
        phase = phase == .work ? .rest : .work
        endsAt = tick.addingTimeInterval(length(phase))
        persist()
        alert(phase, phase == .work ? workMinutes : breakMinutes)
    }
    private func startTicker() {
        guard ticker == nil else { return }
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.checkEnd() }
        RunLoop.main.add(t, forMode: .common)               // keep ticking while a menu is open
        ticker = t
    }
    private func stopTicker() { ticker?.invalidate(); ticker = nil; tick = now() }

    private func persist() {
        defaults.set(phase.rawValue, forKey: K.phase)
        if let e = endsAt { defaults.set(e.timeIntervalSinceReferenceDate, forKey: K.endsAt) } else { defaults.removeObject(forKey: K.endsAt) }
        if let p = pausedRemaining { defaults.set(p, forKey: K.paused) } else { defaults.removeObject(forKey: K.paused) }
    }

    // MARK: alert
    /// Glass sound + a toast that hangs under the notch for a few seconds.
    static func notify(_ phase: Phase, _ minutes: Int) {
        NSSound(named: "Glass")?.play()
        guard Bundle.main.bundleIdentifier != nil else { return }   // unbundled self-check run: no windows
        NotchToast.show(phase == .work ? "Back to work · \(minutes) min" : "Break · \(minutes) min",
                           quip: quips(phase).randomElement() ?? "",
                           colour: phase == .work ? Gruv.green : Gruv.yellow)
    }
    /// Lines for the toast: `~/.config/kajo/pomodoro.json` (`{"break": [...], "work": [...]}`), read at each
    /// switch so edits apply at once; a missing file, bad JSON or an empty list falls back to the built-in ones.
    static func quips(_ phase: Phase) -> [String] {
        let key = phase == .work ? "work" : "break"
        if let d = try? Data(contentsOf: URL(fileURLWithPath: kajoConfigDir + "/pomodoro.json")),
           let j = try? JSONDecoder().decode([String: [String]].self, from: d),
           let l = j[key], !l.isEmpty { return l }
        return phase == .work ? workQuips : breakQuips
    }
    static let breakQuips = [
        "Stand up. Your chair needs a break from you.",
        "Go look at something that isn't a rectangle.",
        "Hydrate or diedrate.",
        "The bugs will still be there. They're loyal like that.",
        "Stretch before you fossilise.",
        "Coffee won't fetch itself. Yet.",
        "Touch grass. Or at least a different floor tile.",
        "Unclench your jaw. Yes, you.",
        "Blink. It's free.",
        "Step away from the keyboard and nobody gets hurt.",
        "Your spine called. It wants to be vertical.",
        "Achievement unlocked: did nothing on purpose.",
    ]
    static let workQuips = [
        "Break's over. Pretend you missed this.",
        "Back to the code mines.",
        "The cursor is blinking impatiently.",
        "Those tickets won't close themselves. Sadly.",
        "Time to look busy. Or even be busy.",
        "Resume typing with confidence you don't have.",
        "Somewhere, a semicolon needs you.",
        "Focus mode: on. Snacks: later.",
        "The break was a lie. Work is real.",
        "Go on, make past you look lazy.",
        "One more round. You've got this.",
        "Respawned. Back into the fight.",
    ]
}

/// Shared by the pomodoro and the new-song notice: a newer toast replaces the one showing.
/// A black pill hanging from the notch (top centre of the primary screen), click-through, gone after 6 s.
enum NotchToast {
    private static var window: NSPanel?
    private static var hide: DispatchWorkItem?

    static func show(_ text: String, quip: String, colour: Color, art: NowPlayingModel? = nil) {
        guard let screen = NSScreen.screens.first else { return }
        let g = NotchGeometry(screen: screen)
        let width = max(g.notchRect.width, 200)   // as wide as the notch (a notchless screen has only a 12 pt gap)
        let host = NSHostingView(rootView:
            HStack(spacing: 8) {
                if let art { ToastArt(model: art) }   // observes the model: the cover often arrives after the title
                VStack(alignment: art == nil ? .center : .leading, spacing: 2) {
                    Text(text).font(.system(size: 13, weight: .semibold)).foregroundColor(colour).lineLimit(1)
                    if !quip.isEmpty {
                        Text(quip).font(.system(size: 11)).foregroundColor(Gruv.fg2)
                            .lineLimit(2).multilineTextAlignment(art == nil ? .center : .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if art != nil { Spacer(minLength: 0) }
            }
            .padding(.horizontal, 10).padding(.top, 4).padding(.bottom, 9)
            .frame(width: width)
            .background(Color.black)
            .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 12, bottomTrailingRadius: 12)))
        let size = host.fittingSize
        let w = window ?? {
            let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false
            p.ignoresMouseEvents = true
            p.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 7)   // under the island, above SketchyBar
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            return p
        }()
        window = w
        w.contentView = host
        // Slides out of the notch and back into it: the hidden position is behind the notch itself.
        let x = g.notchRect.midX - width / 2
        let shown = NSRect(x: x, y: g.notchRect.minY - size.height, width: width, height: size.height)
        let hidden = NSRect(x: x, y: g.notchRect.minY, width: width, height: size.height)
        hide?.cancel()
        if !w.isVisible { w.setFrame(hidden, display: true) }
        w.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.25; w.animator().setFrame(shown, display: true) }
        let item = DispatchWorkItem {
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.25; w.animator().setFrame(hidden, display: true) }) {
                if hide?.isCancelled == false { w.orderOut(nil) }
            }
        }
        hide = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: item)
    }
}

/// The cover in a song toast; an empty square until it has loaded, so the layout never jumps.
private struct ToastArt: View {
    @ObservedObject var model: NowPlayingModel
    var body: some View {
        Group {
            if let img = model.artwork { Image(nsImage: img).resizable().aspectRatio(contentMode: .fill) }
            else { Gruv.bg2 }
        }
        .frame(width: 32, height: 32).clipShape(RoundedRectangle(cornerRadius: 5))
    }
}

// MARK: - Views

private extension PomodoroModel {
    var colour: Color { phase == .work ? Gruv.green : Gruv.yellow }
}

/// Hours tab row: Work [25]  Break [5]  auto  ▶/⏸ ■  24:13
struct PomodoroRow: View {
    @ObservedObject var model: PomodoroModel

    var body: some View {
        // With auto on, a stopped pomodoro starts only with a task; pause/resume/stop always work.
        let startLocked = model.auto && !model.active
        HStack(spacing: 6) {
            Text("Work").foregroundColor(Gruv.fg4)
            MinutesField(value: $model.workMinutes).frame(width: 30)
            Text("Break").foregroundColor(Gruv.fg4).padding(.leading, 4)
            MinutesField(value: $model.breakMinutes).frame(width: 30)
            Toggle("auto", isOn: $model.auto)
                .toggleStyle(.checkbox).controlSize(.small).foregroundColor(Gruv.fg4).fixedSize().padding(.leading, 6)
                .help("Start the pomodoro when a task starts, stop it when the task stops")
            Spacer()
            Button {
                if model.running { model.pause() } else if model.paused { model.resume() } else { model.start() }
            } label: {
                Image(systemName: model.running ? "pause.fill" : "play.fill")
            }
            .buttonStyle(.plain).foregroundColor(startLocked ? Gruv.fg4.opacity(0.5) : Gruv.fg2)
            .disabled(startLocked)
            .help(startLocked ? "Auto is on: the pomodoro starts with a task (the task's play button)"
                              : (model.running ? "Pause the pomodoro" : model.paused ? "Resume the pomodoro" : "Start the pomodoro"))
            Button { model.stop() } label: { Image(systemName: "stop.fill") }
                .buttonStyle(.plain).foregroundColor(model.active ? Gruv.fg2 : Gruv.fg4.opacity(0.5))
                .disabled(!model.active).help("Stop the pomodoro")
            if model.active {
                PomodoroCountdown(model: model).font(.system(size: 13, weight: .semibold).monospacedDigit())
            }
        }
        .font(.system(size: 11))
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(Gruv.bg1).cornerRadius(10)
    }
}

/// mm:ss, green in work, yellow in break, dimmed when paused (caller checks `active`).
struct PomodoroCountdown: View {
    @ObservedObject var model: PomodoroModel
    var body: some View {
        Text(model.mmss).monospacedDigit()
            .foregroundColor(model.colour.opacity(model.paused ? 0.45 : 1))
    }
}

/// Small minutes field. AppKit, like the Currency tab (SwiftUI TextField misbehaves in the
/// non-activating panel). Commits on Return / focus loss; junk reverts to the current value.
private struct MinutesField: NSViewRepresentable {
    @Binding var value: Int

    func makeNSView(context: Context) -> ClickOnlyTextField {
        let tf = ClickOnlyTextField()
        tf.isBordered = false
        tf.drawsBackground = true
        tf.backgroundColor = NSColor(Gruv.bg2)
        tf.focusRingType = .none
        tf.alignment = .center
        tf.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        tf.textColor = NSColor(Gruv.fg1)
        tf.delegate = context.coordinator
        tf.stringValue = String(value)
        return tf
    }
    func updateNSView(_ tf: ClickOnlyTextField, context: Context) {
        context.coordinator.parent = self
        if tf.currentEditor() == nil { tf.stringValue = String(value) }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: MinutesField
        init(_ p: MinutesField) { parent = p }
        func controlTextDidEndEditing(_ note: Notification) {
            guard let tf = note.object as? ClickOnlyTextField else { return }
            if let m = Int(tf.stringValue.trimmingCharacters(in: .whitespaces)) { parent.value = m }   // model clamps 1...180
            tf.stringValue = String(parent.value)
            tf.clicked = false
            tf.endOutsideWatch()
        }
        func control(_ c: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
            if sel == #selector(NSResponder.insertNewline(_:)) { c.window?.makeFirstResponder(nil); return true }
            return false
        }
    }
}

/// Takes focus only from a click, never from the window's initial key view or Tab, so the
/// Hours task field keeps the initial focus.
final class ClickOnlyTextField: NSTextField {
    var clicked = false
    override var acceptsFirstResponder: Bool { clicked && super.acceptsFirstResponder }
    override func mouseDown(with event: NSEvent) { clicked = true; super.mouseDown(with: event) }
    // A click anywhere outside the field ends editing (SwiftUI views around it never take focus).
    private var outside: Any?
    override func becomeFirstResponder() -> Bool {
        let ok = super.becomeFirstResponder()
        if ok, outside == nil {
            outside = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] e in
                if let s = self, e.window === s.window, !s.bounds.contains(s.convert(e.locationInWindow, from: nil)) {
                    s.window?.makeFirstResponder(nil)
                }
                return e
            }
        }
        return ok
    }
    func endOutsideWatch() { if let o = outside { NSEvent.removeMonitor(o); outside = nil } }
}

#if DEBUG
func _pomodoroSelfCheck() {
    let suite = "kajo.pomodoro.selfcheck"
    let d = UserDefaults(suiteName: suite)!
    d.removePersistentDomain(forName: suite)
    defer { d.removePersistentDomain(forName: suite) }
    var clock = Date(timeIntervalSinceReferenceDate: 1_000_000)
    var alerts: [PomodoroModel.Phase] = []
    let m = PomodoroModel(defaults: d, now: { clock }, alert: { p, _ in alerts.append(p) })
    m.workMinutes = 500; m.breakMinutes = 0
    assert(m.workMinutes == 180 && m.breakMinutes == 1, "pomodoro: minutes clamp to 1...180")
    m.workMinutes = 25; m.breakMinutes = 5
    m.start()
    assert(m.phase == .work && m.remaining == 25 * 60, "pomodoro: start = full work length")
    clock += 25 * 60; m.checkEnd()
    assert(m.phase == .rest && m.remaining == 5 * 60 && alerts == [.rest], "pomodoro: end of work → break, full break length")
    clock += 60; m.pause()
    clock += 600
    assert(m.paused && m.remaining == 4 * 60, "pomodoro: paused remaining stays put")
    m.resume()
    assert(m.running && m.remaining == 4 * 60, "pomodoro: resume keeps remaining")
    m.breakMinutes = 7
    assert(m.remaining == 6 * 60, "pomodoro: a changed length moves the running phase's end")
    m.breakMinutes = 5
    // Kajo away for three phases' worth: one switch to the next phase, starting now, one alert.
    clock += 40 * 60
    let again = PomodoroModel(defaults: d, now: { clock }, alert: { p, _ in alerts.append(p) })
    assert(again.phase == .work && again.remaining == 25 * 60 && alerts == [.rest, .work], "pomodoro: restart after the end moves on once")
    again.stop(); m.stop()
    assert(!again.active, "pomodoro: stop clears")
}
#endif
