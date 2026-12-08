#if DEBUG
import AppKit

/// Task 229 (DEBUG only): shared verification support for BlankRepro v2 (`-OTFBlankReproV2Test`) and G4 (`-OTFCoverContinuityTest`).
/// Two parts, both inert unless a verification self-test turns them on:
/// - `EditTrace`: bounded, main-actor, single-clock (uptime ns) trace of edit / generation / cover / rebuild / readiness / key-routing events.
///   Recorded only at the actual transition sites (ProjectStore, PlayerNSView, KeyRouting). Nothing is reconstructed afterwards.
/// - `KeyboardReadiness`: the keyboard-readiness gate (10 s maximum preparation window), a real V-key probe, real key posting without any
///   direct-store-action fallback, and focus-loss monitoring. No permission is requested; HIDIdleTime is recorded by the external runner only.
/// Neither part changes product state, keyboard routing, ordering or await boundaries.

// MARK: - Trace

@MainActor
enum EditTrace {
    /// One event. `gen`/`applied` are the store values at record time; `g` is the generation the event belongs to (rebuild, release);
    /// `request` is the still-cover request id where known; `epoch` is the stage epoch of the preview host at record time.
    struct Event: Codable, Equatable {
        let seq: Int
        let t: UInt64
        let op: Int
        let kind: String
        let gen: Int
        let applied: Int
        let epoch: Int
        let g: Int?
        let request: Int?
        let item: String?
        let detail: String
    }
    /// Explicit gate: false unless a verification self-test sets it.
    static var enabled = false
    static let cap = 16_384
    private(set) static var events: [Event] = []
    /// Events not stored because the buffer was full (trace loss = incomplete evidence).
    private(set) static var dropped = 0
    /// Operation id set by the self-test before each measured command (0 = between operations).
    static var operation = 0
    private static var seq = 0

    static func record(_ kind: String, g: Int? = nil, request: Int? = nil, item: AnyObject? = nil, detail: @autoclosure () -> String = "") {
        guard enabled else { return }
        seq += 1
        guard events.count < cap else { dropped += 1; return }
        let s = ProjectStore.shared
        events.append(Event(seq: seq, t: DispatchTime.now().uptimeNanoseconds, op: operation, kind: kind, gen: s.generation, applied: s.appliedGeneration,
                            epoch: s.previewHost?.stageEpoch ?? -1, g: g, request: request, item: item.map { id($0) }, detail: detail()))
    }
    static func id(_ o: AnyObject) -> String { String(UInt(bitPattern: ObjectIdentifier(o).hashValue), radix: 16) }
    /// Generation transition observed in `ProjectStore.generation.didSet`; `reason` is the label set right before the increment.
    static func generationChanged(from old: Int, to new: Int, reason: String?) {
        record("gen", g: new, detail: "from=\(old) to=\(new) reason=\(reason ?? "unattributed")")
    }
    /// KeyRouting.route result for a keyDown (consumed / passed / already).
    static func key(_ e: NSEvent, layer: String, result: String) {
        guard enabled else { return }
        let mods = e.modifierFlags.intersection([.command, .shift, .option, .control]).rawValue
        record("key.route", detail: "code=\(e.keyCode) mods=\(mods) ts=\(e.timestamp.bitPattern) layer=\(layer) result=\(result)")
    }
    static var count: Int { events.count }
    static func since(_ index: Int) -> [Event] { index < events.count ? Array(events[index...]) : [] }
    /// Starts a fresh, enabled trace (called once by a verification self-test before any measured operation).
    static func start() { events = []; dropped = 0; seq = 0; operation = 0; enabled = true; KeyboardReadiness.usedAcknowledgments = [] }
    static func stop() { enabled = false; operation = 0 }
}

// MARK: - Keyboard readiness

@MainActor
enum KeyboardReadiness {
    /// Owner-approved maximum preparation window (task 229).
    static let maxPreparationSeconds = 10.0
    /// Activation request cadence inside the window (bounded; recorded).
    static let activationRequestIntervalSeconds = 2.0

    struct Snapshot: Codable {
        var t: UInt64 = 0
        var pid: Int32 = 0
        var instances = 0
        var active = false
        var frontmostPid: Int32 = -1
        var keyIsEditor = false
        var mainIsEditor = false
        var firstResponder = "nil"
        var textInput = false
        var sheet = false
        var modal = false
        var alert = false
        var acceptsShortcuts = false
        var ready = false
        /// The conditions that are false (empty when ready).
        var failing: [String] = []
    }
    struct Probe: Codable {
        var timestampBits: UInt64 = 0
        var routed = false
        var consumed = false
        var timelineUnchanged = false
        var undoDepthUnchanged = false
        var canRedoUnchanged = false
        var toolBefore = "", toolAfter = ""
        /// task 232: matcher verdict and reason for the probe key (KeyMatch)
        var matchDetail = ""
        var ok: Bool { routed && consumed && timelineUnchanged && undoDepthUnchanged && canRedoUnchanged }
    }
    struct Gate: Codable {
        var ok = false
        /// READY, ACTIVATION_FAILED (window conditions not met within the limit), PROBE_FAILED (V key not acknowledged or state changed),
        /// MATCHER_REGRESSION_FAILED (task 232: a KeyMatchRegression case failed; the readiness window is not opened)
        var outcome = "NOT_ATTEMPTED"
        var detail = ""
        var startNs: UInt64 = 0, endNs: UInt64 = 0
        var activationRequests = 0
        var firstSnapshot: Snapshot?
        var finalSnapshot: Snapshot?
        var probe: Probe?
        /// task 232: KeyMatchRegression results (PASS/FAIL per case), executed before the readiness window
        var matcherRegressionOK = false
        var matcherRegression: [String] = []
        /// task 234: regression inventory version (`KeyMatchRegression.version`; task 232/233 records carry the unversioned 35-row inventory)
        var matcherRegressionVersion = ""
    }

    static func snapshot(_ s: ProjectStore, _ w: NSWindow) -> Snapshot {
        var x = Snapshot()
        x.t = DispatchTime.now().uptimeNanoseconds
        x.pid = ProcessInfo.processInfo.processIdentifier
        x.instances = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "").count
        x.active = NSApp.isActive
        x.frontmostPid = NSWorkspace.shared.frontmostApplication?.processIdentifier ?? -1
        x.keyIsEditor = NSApp.keyWindow === w
        x.mainIsEditor = NSApp.mainWindow === w
        x.firstResponder = w.firstResponder.map { String(describing: type(of: $0)) } ?? "nil"
        x.textInput = KeyRouting.isTextInput(w.firstResponder)
        x.sheet = w.attachedSheet != nil
        x.modal = NSApp.modalWindow != nil
        x.alert = s.alerts.isShowing
        x.acceptsShortcuts = KeyRouting.editorAcceptsShortcuts(s)
        var f: [String] = []
        if x.instances != 1 { f.append("instances=\(x.instances)") }
        if !x.active { f.append("notActive") }
        if x.frontmostPid != x.pid { f.append("frontmostPid=\(x.frontmostPid)") }
        if !x.keyIsEditor { f.append("keyWindowNotEditor") }
        if !x.mainIsEditor { f.append("mainWindowNotEditor") }
        if x.textInput { f.append("textInputFirstResponder") }
        if x.sheet { f.append("sheet") }
        if x.modal { f.append("modal") }
        if x.alert { f.append("alert") }
        if !x.acceptsShortcuts { f.append("editorAcceptsShortcuts=false") }
        x.failing = f
        x.ready = f.isEmpty
        return x
    }

    /// Initial gate: activation request, window/responder/modal conditions within `maxPreparationSeconds`, then a real V-key probe.
    /// Requires `EditTrace.enabled` (the probe acknowledgement is read from the KeyRouting trace). Never falls back to store actions.
    static func establish(_ s: ProjectStore, _ w: NSWindow) async -> Gate {
        var g = Gate()
        // task 232: the shared key acknowledgement matcher must pass its regression cases before any key is judged by it.
        let reg = KeyMatchRegression.run()
        g.matcherRegressionOK = reg.ok; g.matcherRegression = reg.lines; g.matcherRegressionVersion = KeyMatchRegression.version
        EditTrace.record("readiness.matcherRegression", detail: "version=\(KeyMatchRegression.version) ok=\(reg.ok) cases=\(reg.lines.count) failed=\(reg.lines.filter { $0.hasPrefix("FAIL") }.count)")
        guard reg.ok else {
            g.outcome = "MATCHER_REGRESSION_FAILED"; g.detail = reg.lines.filter { $0.hasPrefix("FAIL") }.joined(separator: "; ")
            g.startNs = DispatchTime.now().uptimeNanoseconds; g.endNs = g.startNs
            return g
        }
        g.startNs = DispatchTime.now().uptimeNanoseconds
        let deadline = g.startNs &+ UInt64(maxPreparationSeconds * 1e9)
        var nextRequest: UInt64 = 0
        var x = snapshot(s, w)
        g.firstSnapshot = x
        while !x.ready && DispatchTime.now().uptimeNanoseconds < deadline {
            if DispatchTime.now().uptimeNanoseconds >= nextRequest {
                NSApp.activate(); w.makeKeyAndOrderFront(nil)
                g.activationRequests += 1
                nextRequest = DispatchTime.now().uptimeNanoseconds &+ UInt64(activationRequestIntervalSeconds * 1e9)
            }
            try? await Task.sleep(nanoseconds: 50_000_000)
            x = snapshot(s, w)
        }
        g.finalSnapshot = x
        EditTrace.record("readiness.window", detail: x.ready ? "ready" : "failing=\(x.failing.joined(separator: ","))")
        guard x.ready else {
            g.outcome = "ACTIVATION_FAILED"; g.detail = "not ready within \(maxPreparationSeconds) s: \(x.failing.joined(separator: ","))"
            g.endNs = DispatchTime.now().uptimeNanoseconds
            return g
        }
        guard EditTrace.enabled else {
            g.outcome = "PROBE_FAILED"; g.detail = "trace disabled: probe acknowledgement cannot be observed"; g.endNs = DispatchTime.now().uptimeNanoseconds
            return g
        }
        // Probe: V (selection tool, key code 9). Tool only; timeline and history must be unchanged.
        var p = Probe()
        let tl = s.timeline, depth = s.history.undoDepth, redo = s.history.canRedo
        p.toolBefore = String(describing: s.tool)
        let mark = EditTrace.count, op = EditTrace.operation
        let ts = await postKey(9, "v", [], w)
        p.timestampBits = ts.bitPattern
        let r = routeResult(code: 9, mods: [], op: op, timestamp: ts, since: mark)
        p.routed = r.seen; p.consumed = r.consumed; p.matchDetail = r.verdict
        p.timelineUnchanged = s.timeline == tl
        p.undoDepthUnchanged = s.history.undoDepth == depth
        p.canRedoUnchanged = s.history.canRedo == redo
        p.toolAfter = String(describing: s.tool)
        g.probe = p
        EditTrace.record("readiness.probe", detail: "routed=\(p.routed) consumed=\(p.consumed) timeline=\(p.timelineUnchanged) undo=\(p.undoDepthUnchanged) redo=\(p.canRedoUnchanged)")
        let after = snapshot(s, w)
        g.finalSnapshot = after
        if p.ok && after.ready { g.ok = true; g.outcome = "READY" }
        else { g.outcome = "PROBE_FAILED"; g.detail = p.ok ? "readiness lost after probe: \(after.failing.joined(separator: ","))" : "V probe not acknowledged or state changed" }
        g.endNs = DispatchTime.now().uptimeNanoseconds
        return g
    }

    /// Posts a real keyDown/keyUp pair through the application event queue (KeyRouting path) and waits until the queue has drained.
    /// Returns the keyDown timestamp used to find the KeyRouting acknowledgement (task 232: as read back from the created event). There is no direct-store-action branch.
    @discardableResult
    static func postKey(_ code: UInt16, _ chars: String, _ mods: NSEvent.ModifierFlags, _ w: NSWindow) async -> TimeInterval {
        let ts = post(code, chars, mods, w)
        await LaneSelfTest.settle()
        return ts
    }
    /// Queues the keyDown/keyUp pair only (no wait). Used where the next step must follow an observed trace boundary (G4 S2b/S3b).
    /// Returns the timestamp read back from the created keyDown event before posting (`NSEvent.timestamp`), or NaN when the keyDown event could not
    /// be created (matcher: invalidTimestamp). Task 234: this pre-post read-back equals the requested value (task 231/233 retained pairs); it is NOT the
    /// delivered representation. The delivered event carries integer nanoseconds (task 231/233: truncation of `t * 1e9`), which `KeyMatch.nanoseconds`
    /// applies to this value. (The task 232 comment that the read-back already carried integer nanoseconds was wrong.)
    static func post(_ code: UInt16, _ chars: String, _ mods: NSEvent.ModifierFlags, _ w: NSWindow) -> TimeInterval {
        let requested = ProcessInfo.processInfo.systemUptime
        var carried = Double.nan
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            guard let e = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: mods, timestamp: requested, windowNumber: w.windowNumber, context: nil,
                                           characters: chars, charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code) else { continue }
            if type == .keyDown { carried = e.timestamp }
            NSApp.postEvent(e, atStart: false)
        }
        return carried
    }
    /// "key=value" token of a trace detail (values never contain spaces except the trailing error text of rebuild.failure).
    static func field(_ e: EditTrace.Event, _ key: String) -> String? {
        e.detail.split(separator: " ").first(where: { $0.hasPrefix(key + "=") }).map { String($0.dropFirst(key.count + 1)) }
    }

    /// task 232: consumed acknowledgement records already attributed to a key in this trace (reset by `EditTrace.start`); never reused.
    static var usedAcknowledgments: Set<Int> = []
    /// KeyRouting acknowledgement of one posted keyDown (task 232: `KeyMatch.attribute` on the trace after `index`, the mark taken right before posting).
    /// seen = consumed or passed; `verdict` = "<KeyMatch.Verdict>: <reason>". Shared by the readiness V probe, BlankRepro v2 and G4.
    static func routeResult(code: UInt16, mods: NSEvent.ModifierFlags, op: Int, timestamp: TimeInterval, since index: Int)
        -> (seen: Bool, consumed: Bool, layer: String, t: UInt64?, verdict: String) {
        let x = KeyMatch.Expected(code: code, mods: KeyMatch.modsValue(mods), ns: KeyMatch.nanoseconds(timestamp), op: op)
        let r = KeyMatch.attribute(EditTrace.since(index), expected: x, used: usedAcknowledgments)
        if r.verdict == .consumed, let q = r.seq { usedAcknowledgments.insert(q) }
        let seen = r.verdict == .consumed || r.verdict == .passed
        return (seen, r.verdict == .consumed, r.layer, r.t, "\(r.verdict.rawValue): \(r.detail)")
    }

    /// Focus-loss monitor (resign active / editor window resigns key). Observation only.
    @MainActor final class FocusMonitor {
        private(set) var events: [String] = []
        private(set) var lost = false
        private var tokens: [NSObjectProtocol] = []
        init(window: NSWindow) {
            let nc = NotificationCenter.default
            tokens.append(nc.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.note("resignActive") }
            })
            tokens.append(nc.addObserver(forName: NSWindow.didResignKeyNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.note("editorResignKey") }
            })
        }
        private func note(_ s: String) {
            lost = true
            events.append("\(s)@\(DispatchTime.now().uptimeNanoseconds)")
            EditTrace.record("readiness.focusLost", detail: s)
        }
        func stop() { for t in tokens { NotificationCenter.default.removeObserver(t) }; tokens = [] }
    }
}

// MARK: - Key acknowledgement matching (task 232)

/// Task 232 (DEBUG only): attribution of KeyRouting `key.route` trace records to one posted key event.
/// Task 231 showed the event carries its timestamp at integer-nanosecond resolution (posted 37883.497382375004 s, routed 37883.497382375 s,
/// 1 ULP apart), so the former exact Double bit comparison rejected a consumed key. Task 232 normalised both sides by rounding to nearest; task 233
/// showed that rule wrong (17/40 consumed keys with sub-ns fraction ≥ 0.5 rejected). Task 234 contract (retained task 231/233 events, 42 posted/record
/// pairs + 20 record-only Space keys; bounded observation, not a macOS guarantee):
/// - posted side (`nanoseconds`): the delivered integer nanosecond = truncation toward zero of the binary64 product `t * 1e9` (42/42; exact rational
///   floor differs on 4 pairs, rounding on 17);
/// - record side (`recordedNanoseconds`): the KeyRouting record is already that integer N as `Double(N) / 1e9` (62/62 records); N is recovered and
///   the record accepted only if it is exactly that representation (truncating the record would lose 1 ns in some uptime ranges).
/// Same clock: seconds since boot (`ProcessInfo.systemUptime`, `NSEvent.timestamp`). No tolerance window: the two integers must be equal.
@MainActor
enum KeyMatch {
    enum Verdict: String, Codable { case consumed, passed, missing, ambiguous, invalidTimestamp }
    struct Expected { var code: UInt16; var mods: UInt; var ns: Int64?; var op: Int }
    struct Route: Equatable { let seq: Int; let op: Int; let code: UInt16; let mods: UInt; let ns: Int64; let layer: String; let result: String; let t: UInt64 }
    struct Match { var verdict: Verdict; var layer = ""; var t: UInt64?; var seq: Int?; var detail = "" }
    /// Same mask as `EditTrace.key`.
    static let modifierMask: NSEvent.ModifierFlags = [.command, .shift, .option, .control]
    static func modsValue(_ m: NSEvent.ModifierFlags) -> UInt { m.intersection(modifierMask).rawValue }

    /// Posted side (task 234): integer nanoseconds by truncation toward zero of `t * 1e9` (the observed delivered conversion).
    /// nil for NaN, infinity, negative values and values of 2^63 ns or more.
    nonisolated static func nanoseconds(_ t: TimeInterval) -> Int64? {
        guard t.isFinite, t >= 0 else { return nil }
        let x = (t * 1e9).rounded(.towardZero)
        guard x < 0x1p63 else { return nil }
        return Int64(x)
    }
    /// Record side (task 234): the integer N whose representation `Double(N) / 1e9` the record is, bit for bit; nil when the record is not such a
    /// representation (also NaN, infinity, negative, 2^63 ns or more). Nearest only locates the candidate N; the exactness check admits no window.
    nonisolated static func recordedNanoseconds(_ r: TimeInterval) -> Int64? {
        guard r.isFinite, r >= 0 else { return nil }
        let x = (r * 1e9).rounded(.toNearestOrAwayFromZero)
        guard x < 0x1p63 else { return nil }
        let n = Int64(x)
        guard Double(n) / 1e9 == r else { return nil }
        return n
    }

    /// One `key.route` record (`code= mods= ts= layer= result=`, as written by `EditTrace.key`). nil = malformed (task 234: including a timestamp that
    /// is not an exact integer-nanosecond representation).
    static func parse(_ e: EditTrace.Event) -> Route? {
        guard e.kind == "key.route" else { return nil }
        var f: [String: String] = [:]
        for tok in e.detail.split(separator: " ") { if let i = tok.firstIndex(of: "=") { f[String(tok[..<i])] = String(tok[tok.index(after: i)...]) } }
        guard let c = f["code"].flatMap({ UInt16($0) }), let m = f["mods"].flatMap({ UInt($0) }), let b = f["ts"].flatMap({ UInt64($0) }),
              let ns = recordedNanoseconds(Double(bitPattern: b)), let layer = f["layer"], !layer.isEmpty,
              let result = f["result"], ["begin", "consumed", "passed", "already"].contains(result) else { return nil }
        return Route(seq: e.seq, op: e.op, code: c, mods: m, ns: ns, layer: layer, result: result, t: e.t)
    }

    /// Attribution rules (all required for `consumed`):
    /// 1. the posted timestamp normalises (else invalidTimestamp);
    /// 2. only `events` count (the trace after the mark taken right before posting); any malformed `key.route` record there → ambiguous;
    /// 3. a record with the same key code and normalised timestamp but other modifiers or another operation id → ambiguous (conflicting event);
    /// 4. matching records (code, modifiers, timestamp, operation) in sequence order: exactly one `consumed`, preceded by a `begin` at the same layer;
    ///    `already` only after that `consumed` (another layer saw the handled event); a second `consumed`, an earlier `already`, or a `consumed`
    ///    record already attributed to an earlier key (`used`) → ambiguous;
    /// 5. no `consumed`: `passed` (KeyRouting saw the key but did not handle it) if any, otherwise missing.
    static func attribute(_ events: [EditTrace.Event], expected x: Expected, used: Set<Int> = []) -> Match {
        guard let ns = x.ns else { return Match(verdict: .invalidTimestamp, detail: "posted timestamp not representable as integer nanoseconds") }
        let raw = events.filter { $0.kind == "key.route" }
        let parsed = raw.compactMap(parse)
        if parsed.count != raw.count { return Match(verdict: .ambiguous, detail: "\(raw.count - parsed.count) malformed key.route record(s) after the mark") }
        let same = parsed.filter { $0.code == x.code && $0.ns == ns }
        if let c = same.first(where: { $0.mods != x.mods || $0.op != x.op }) {
            return Match(verdict: .ambiguous, detail: "conflicting record seq \(c.seq): mods \(c.mods) op \(c.op), expected mods \(x.mods) op \(x.op)")
        }
        let m = same.sorted { $0.seq < $1.seq }
        let consumed = m.filter { $0.result == "consumed" }
        if consumed.count > 1 { return Match(verdict: .ambiguous, detail: "duplicate acknowledgements seq \(consumed.map(\.seq))") }
        if let c = consumed.first {
            if used.contains(c.seq) { return Match(verdict: .ambiguous, detail: "acknowledgement seq \(c.seq) already attributed to an earlier key") }
            guard m.contains(where: { $0.result == "begin" && $0.layer == c.layer && $0.seq < c.seq }) else {
                return Match(verdict: .ambiguous, detail: "consumed seq \(c.seq) without a preceding begin at \(c.layer)")
            }
            if let a = m.first(where: { $0.result == "already" && $0.seq < c.seq }) {
                return Match(verdict: .ambiguous, detail: "already seq \(a.seq) before the acknowledgement")
            }
            return Match(verdict: .consumed, layer: c.layer, t: c.t, seq: c.seq, detail: "consumed@\(c.layer) seq \(c.seq)")
        }
        if let a = m.first(where: { $0.result == "already" }) { return Match(verdict: .ambiguous, detail: "already seq \(a.seq) without an acknowledgement for this key") }
        if let p = m.last(where: { $0.result == "passed" }) { return Match(verdict: .passed, layer: p.layer, t: p.t, seq: p.seq, detail: "passed@\(p.layer) seq \(p.seq)") }
        return Match(verdict: .missing, detail: m.isEmpty ? "no matching key.route record" : "begin without result (seq \(m.map(\.seq)))")
    }
}
#endif
