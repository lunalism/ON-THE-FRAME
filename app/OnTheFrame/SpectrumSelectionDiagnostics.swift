#if DEBUG
import AppKit
import Foundation
import ObjectiveC.runtime
import Darwin
import OnTheFrameEngine

/// Opt-in, process-local observation only. No input is consumed, no view is
/// inserted, and no selection/rendering method is called to manufacture a result.
@MainActor enum SpectrumSelectionDiagnostics {
    static let maximumRows = 4096
    static let maximumBytes = 2 * 1024 * 1024
    private(set) static var reportURL: URL?
    private(set) static var runDirectoryURL: URL?
    private(set) static var status = "disabled"
    private static var attempted = false
    private static var session: Session?
    // Startup can precede attachEditorWindow/Session.start. Keep scalar records,
    // never views/windows, so the causal transition is not lost or kept alive.
    private static var pendingLifecycle = [[String: Any]]()
    private static var pendingLifecycleDropped = 0
    private static var lifecycleObjects = [ObjectIdentifier: LifecycleObject]()
    private static var nextLifecycleID = 0
    private final class LifecycleObject {
        weak var object: AnyObject?
        let id: Int
        init(_ object: AnyObject, id: Int) { self.object = object; self.id = id }
    }
    static func lifecycleIdentity(_ object: AnyObject?) -> String {
        guard let object else { return "nil" }
        let key = ObjectIdentifier(object)
        if let entry = lifecycleObjects[key], entry.object === object { return String(entry.id) }
        if lifecycleObjects.count >= 128 { lifecycleObjects = lifecycleObjects.filter { $0.value.object != nil } }
        guard lifecycleObjects.count < 128 else { return "capped" }
        nextLifecycleID += 1
        lifecycleObjects[key] = LifecycleObject(object, id: nextLifecycleID)
        return String(nextLifecycleID)
    }
    static func lifecycle(_ view: SpectrumPreviewOverlayView, transition: String, relatedWindow: NSWindow? = nil) {
        guard ProcessInfo.processInfo.arguments.contains("-OTFSpectrumSelectionDiagnostics") else { return }
        var fields = view.diagnosticLifecycleFields
        fields["transition"] = transition
        fields["relatedWindow"] = lifecycleIdentity(relatedWindow)
        fields["lifecycleUptime"] = ProcessInfo.processInfo.systemUptime
        fields["project"] = view.store.projectID.uuidString
        fields["session"] = view.store.projectSession
        if let session {
            guard session.store === view.store else { return }
            session.lifecycle(fields)
        } else if !attempted {
            if pendingLifecycle.count < 128 { pendingLifecycle.append(fields) }
            else { pendingLifecycleDropped += 1 }
        }
    }

    struct Evidence {
        var ownerAttemptKnown = false
        var appPreviewInput = false
        var previewEntry = false
        var previewDispatchObserved = false
        var overlayHitTestObserved = false
        var hitAccepted = false
        var overlayMouseDownObserved = false
        var selectionRequestObserved = false
        var selectionBecameTarget = false
        var selectionLaterChanged = false
        var guidesEligible: Bool?
        var guideDrawObserved = false
        var expectedRejection = false
        var contextChanged = false
    }
    struct Assessment: Equatable {
        let category: String
        let certainty: String
        let reason: String
    }
    /// Conditions, not root-cause claims. A needs an external owner attempt;
    /// missing draw callbacks never prove that screen presentation was absent.
    static func classify(_ e: Evidence) -> Assessment {
        if e.contextChanged { return Assessment(category: "CONTEXT", certainty: "expected", reason: "context_changed") }
        if !e.previewEntry && !e.previewDispatchObserved && !e.overlayHitTestObserved && !e.overlayMouseDownObserved {
            return Assessment(category: "A", certainty: e.ownerAttemptKnown ? "external_attempt_required" : "unresolved",
                              reason: e.appPreviewInput ? "app_preview_input_without_native_entry" : "preview_entry_not_observed")
        }
        if e.selectionBecameTarget {
            if e.selectionLaterChanged { return Assessment(category: "E", certainty: "observed", reason: "selection_changed_after_success") }
            if e.guidesEligible == false {
                return Assessment(category: "F", certainty: e.expectedRejection ? "expected" : "observed_condition", reason: "guides_ineligible")
            }
            if e.guideDrawObserved { return Assessment(category: "SUCCESS", certainty: "observed", reason: "selection_and_eligible_draw_callback") }
            return Assessment(category: "F", certainty: "unresolved", reason: "guide_draw_not_observed_not_screen_proof")
        }
        if e.hitAccepted && e.selectionRequestObserved {
            return Assessment(category: "D", certainty: "observed_condition", reason: "request_without_target_selection")
        }
        if e.overlayHitTestObserved && !e.hitAccepted {
            return Assessment(category: "C", certainty: e.expectedRejection ? "expected" : "observed_condition", reason: "hit_rejected")
        }
        return Assessment(category: "B", certainty: "unresolved", reason: e.hitAccepted ? "accepted_hit_without_overlay_mouse_down" : "overlay_delivery_not_observed")
    }

    static func installIfRequested(store: ProjectStore, window: NSWindow) {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-OTFSpectrumSelectionDiagnostics") else { return }
        if let session {
            if session.store === store { session.window = window }
            return
        }
        guard !attempted else { return }
        attempted = true
        do {
            let output = try Output.create(arguments: arguments)
            let created = Session(store: store, window: window, output: output)
            session = created; reportURL = output.directory.appendingPathComponent("selection.jsonl")
            runDirectoryURL = output.directory; status = "enabled"
            let complete = Hooks.install(window: window)
            created.start(hooksComplete: complete)
            for fields in pendingLifecycle { created.lifecycle(fields, preInstall: true) }
            pendingLifecycle.removeAll(keepingCapacity: false)
            if pendingLifecycleDropped > 0 { created.lifecycle(["transition": "preinstall_limit", "dropped": pendingLifecycleDropped]) }
            if !Hooks.rootInstalled {
                DispatchQueue.main.async { [weak window] in
                    guard let window, session === created else { return }
                    created.rootCapability(Hooks.installRoot(window))
                }
            }
        } catch {
            status = "output_unavailable"
            // Errors can contain personal paths. Deliberately report no error description.
            print("Spectrum selection diagnostics unavailable: output_unavailable")
        }
    }
    static func selectionRequested(store: ProjectStore, id: UUID?) { session?.requested(store: store, id: id) }
    static func selectionChanged(store: ProjectStore, old: UUID?, new: UUID?) { session?.changed(store: store, old: old, new: new) }
    static func flush() { session?.flush() }
    static func stop() { stop(reason: "requested") }
    private static func stop(reason: String) {
        guard let stopping = session else { return }
        session = nil; status = "stopping"
        stopping.stop(reason: reason) { restored in
            status = restored ? "stopped" : "stopped_runtime_chain_changed"
        }
    }

    private enum OutputError: Error { case rejected, unavailable }
    private struct Output {
        let directory: URL
        let directoryFD: Int32
        let logFD: Int32
        static func create(arguments: [String]) throws -> Output {
            let directory: URL
            let createParents: Bool
            let anchor: URL?
            let components: [String]
            if let index = arguments.firstIndex(of: "-OTFSpectrumSelectionDiagnosticsOutput") {
                guard index + 1 < arguments.count else { throw OutputError.rejected }
                let raw = arguments[index + 1]
                guard raw.hasPrefix("/"), !raw.contains("\0"),
                      !raw.split(separator: "/").contains(where: { $0 == "." || $0 == ".." }) else { throw OutputError.rejected }
                directory = URL(fileURLWithPath: raw, isDirectory: true); createParents = false
                anchor = nil
                components = directory.pathComponents.filter { $0 != "/" }
            } else {
                // The sandbox can allow its Support directory but deny an ancestor read-open.
                // Evidence: app/selftest-work/spectrum-ux02b-diag01-20261117-01/sandbox-output-probe.log
                let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                    appropriateFor: nil, create: true)
                let run = "run-" + UUID().uuidString
                directory = support.appendingPathComponent("OnTheFrame/SpectrumSelectionDiagnostics", isDirectory: true)
                    .appendingPathComponent(run, isDirectory: true)
                anchor = support
                components = ["OnTheFrame", "SpectrumSelectionDiagnostics", run]
                createParents = true
            }
            guard let leaf = components.last, !leaf.isEmpty else { throw OutputError.rejected }
            var parent: Int32
            if let anchor {
                parent = Darwin.open(anchor.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            } else {
                parent = Darwin.open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC)
            }
            guard parent >= 0 else { throw OutputError.unavailable }
            defer { Darwin.close(parent) }
            for component in components.dropLast() {
                var next = openat(parent, component, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
                if next < 0, errno == ENOENT, createParents {
                    guard mkdirat(parent, component, mode_t(0o700)) == 0 || errno == EEXIST else { throw OutputError.unavailable }
                    next = openat(parent, component, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
                }
                guard next >= 0 else { throw OutputError.rejected }
                Darwin.close(parent); parent = next
            }
            guard mkdirat(parent, leaf, mode_t(0o700)) == 0 else { throw OutputError.rejected }
            let folder = openat(parent, leaf, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            guard folder >= 0 else { throw OutputError.unavailable }
            guard fchmod(folder, mode_t(0o700)) == 0 else { Darwin.close(folder); throw OutputError.unavailable }
            let file = openat(folder, "selection.jsonl", O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, mode_t(0o600))
            guard file >= 0 else { Darwin.close(folder); throw OutputError.unavailable }
            guard fchmod(file, mode_t(0o600)) == 0 else { Darwin.close(file); Darwin.close(folder); throw OutputError.unavailable }
            return Output(directory: directory, directoryFD: folder, logFD: file)
        }
    }
    private static func write(_ data: Data, to descriptor: Int32) -> Bool {
        var offset = 0
        while offset < data.count {
            let count = data.withUnsafeBytes { bytes in
                Darwin.write(descriptor, bytes.baseAddress!.advanced(by: offset), data.count - offset)
            }
            if count < 0, errno == EINTR { continue }
            guard count > 0 else { return false }
            offset += count
        }
        return true
    }

    @MainActor private final class Session {
        weak var store: ProjectStore?
        weak var window: NSWindow?
        let output: Output
        let started = ProcessInfo.processInfo.systemUptime
        private var logFD: Int32
        private var monitor: Any?
        private var timer: Timer?
        private var rows = 0, bytes = 0, sequence = 0
        private var limited = false, closed = false
        private var interaction: Interaction?
        private var lastSpectrum: UUID?
        private var viewIDs = [ObjectIdentifier: ViewIdentity]()
        private var nextViewID = 0
        private var lastDraw = [String: String]()
        @MainActor private final class ViewIdentity {
            weak var view: NSView?
            let id: Int
            init(_ view: NSView, id: Int) { self.view = view; self.id = id }
        }
        private struct Interaction {
            let id: Int, project: UUID, session: Int, timestamp: TimeInterval, eventNumber: Int
            var latestTimestamp: TimeInterval
            var latestEventNumber: Int
            var released = false
            var evidence = Evidence()
            var target: UUID?
        }
        init(store: ProjectStore, window: NSWindow, output: Output) {
            self.store = store; self.window = window; self.output = output; logFD = output.logFD
        }
        func lifecycle(_ fields: [String: Any], preInstall: Bool = false) {
            var fields = fields
            fields["preInstall"] = preInstall
            record("overlayLifecycle", observation: "native", fields: fields)
        }
        func start(hooksComplete: Bool) {
            var fields: [String: Any] = [:]
            fields["schema"] = 1; fields["hooksComplete"] = hooksComplete
            fields["maximumRows"] = SpectrumSelectionDiagnostics.maximumRows
            fields["maximumBytes"] = SpectrumSelectionDiagnostics.maximumBytes
            fields["absenceDoesNotProveAttempt"] = true
            fields["appPreviewInputMeaning"] = "local_monitor_preview_region_not_dispatch_proof"
            fields["previewEntryMeaning"] = "concrete_content_view_hit_test_entry"
            fields["playerForwardingSlotRemainsAfterStop"] = Hooks.playerForwardingSlot
            if let id = Bundle.main.bundleIdentifier, id.hasPrefix("dev.ontheframe.") { fields["bundleIdentifier"] = String(id.prefix(160)) }
            if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
               version.allSatisfy({ $0.isNumber || $0 == "." || $0 == "-" }) { fields["bundleVersion"] = String(version.prefix(64)) }
            record("start", observation: "derived", fields: fields)
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { event in
                MainActor.assumeIsolated { SpectrumSelectionDiagnostics.session?.observe(event) }
                return event // The exact same object; never consume or replace input.
            }
            let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.pollStop() }
            }
            self.timer = timer; RunLoop.main.add(timer, forMode: .common)
        }
        private func previewPoint(_ event: NSEvent) -> CGPoint? {
            guard let window, event.windowNumber == window.windowNumber,
                  let player = store?.previewHost, player.window === window else { return nil }
            let point = player.convert(event.locationInWindow, from: nil)
            return player.bounds.contains(point) ? point : nil
        }
        func observe(_ event: NSEvent) {
            guard !closed else { return }
            guard let point = previewPoint(event) else {
                // A different click retires correlation, but none of its data is logged.
                if event.type == .leftMouseDown { interaction = nil }
                else if interaction != nil {
                    // Retain the original Preview sequence until dispatch settles;
                    // no outside coordinates or receiver information are recorded.
                    interaction?.released = true
                    if let id = interaction?.id { settle(id, remaining: 2) }
                }
                return
            }
            guard let store else { return }
            if event.type == .leftMouseDown {
                sequence += 1
                interaction = Interaction(id: sequence, project: store.projectID, session: store.projectSession,
                    timestamp: event.timestamp, eventNumber: event.eventNumber,
                    latestTimestamp: event.timestamp, latestEventNumber: event.eventNumber)
                interaction?.evidence.appPreviewInput = true
                var fields = common(store); fields["previewPoint"] = coordinates(point)
                fields["windowPoint"] = coordinates(event.locationInWindow)
                record("previewRegionEvent", observation: "localMonitor", fields: fields)
            } else {
                guard interaction != nil else { return }
                interaction?.latestTimestamp = event.timestamp; interaction?.latestEventNumber = event.eventNumber
                interaction?.released = true
                record("previewRegionMouseUp", observation: "localMonitor", fields: common(store))
                if let id = interaction?.id { settle(id, remaining: 2) }
            }
        }
        private func settle(_ id: Int, remaining: Int) {
            DispatchQueue.main.async { [weak self] in
                guard let self, self.interaction?.id == id, !self.closed else { return }
                guard self.interaction?.released == true else { return }
                if remaining > 0 { self.settle(id, remaining: remaining - 1); return }
                self.captureGuide(phase: "guideEligibilityAfterEvent")
                if let e = self.interaction?.evidence {
                    let assessment = SpectrumSelectionDiagnostics.classify(e)
                    self.record("sequenceAssessment", observation: "derived", fields: ["category": assessment.category,
                        "certainty": assessment.certainty, "reason": assessment.reason, "screenVisibilityMeasured": false])
                }
                self.interaction = nil
            }
        }
        private func correlated() -> Bool {
            guard let interaction, let store else { return false }
            if interaction.project != store.projectID || interaction.session != store.projectSession {
                self.interaction?.evidence.contextChanged = true; return false
            }
            return true
        }
        private func matchesNativeEvent(_ event: NSEvent) -> Bool {
            guard correlated(), let interaction, let window,
                  event.windowNumber == window.windowNumber else { return false }
            if event.type == .leftMouseDown {
                return event.timestamp == interaction.timestamp && event.eventNumber == interaction.eventNumber
            }
            return event.type == .leftMouseUp && event.timestamp == interaction.latestTimestamp &&
                event.eventNumber == interaction.latestEventNumber
        }
        func rootCapability(_ installed: Bool) {
            record("previewContainerCapability", observation: "derived", fields: ["installed": installed])
        }
        func container(_ view: NSView, point: CGPoint, result: NSView?, after: Bool) {
            guard let event = NSApp.currentEvent, matchesNativeEvent(event), let window,
                  view === window.contentView, let parent = view.superview else { return }
            let windowPoint = parent.convert(point, to: nil)
            guard inPreview(windowPoint), let store else { return }
            interaction?.evidence.previewEntry = true
            var fields = common(store)
            fields["view"] = identity(view); fields["class"] = NSStringFromClass(type(of: view))
            fields["windowPoint"] = coordinates(windowPoint)
            if after {
                fields["resultClass"] = result.map { NSStringFromClass(type(of: $0)) } ?? "nil"
                if let result { fields["resultView"] = identity(result) }
                fields["resultIsNotMouseDownReceiverProof"] = true
            }
            record(after ? "previewContainerHitTestResult" : "previewContainerHitTestEntry", observation: "native", fields: fields)
        }
        private func belongs(_ view: NSView) -> Bool {
            guard let store, let window, view.window === window else { return false }
            if let view = view as? SpectrumPreviewOverlayView { return view.store === store }
            if let view = view as? SubtitlePreviewView { return view.store === store }
            if let view = view as? PreviewOverlayView { return view.store === store }
            return store.previewHost === view
        }
        private func inPreview(_ point: CGPoint) -> Bool {
            guard let player = store?.previewHost, player.window === window else { return false }
            return player.bounds.contains(player.convert(point, from: nil))
        }
        func hit(_ view: NSView, point: CGPoint, result: NSView?) {
            guard let event = NSApp.currentEvent, matchesNativeEvent(event), belongs(view), let parent = view.superview else { return }
            let local = view.convert(point, from: parent)
            guard inPreview(view.convert(local, to: nil)), let store else { return }
            var fields = common(store); fields["receiver"] = "spectrum"; fields["view"] = identity(view)
            fields["class"] = NSStringFromClass(type(of: view)); fields["flipped"] = view.isFlipped
            fields["localPoint"] = coordinates(local); fields["accepted"] = result === view
            candidate(view as? SpectrumPreviewOverlayView, at: local, into: &fields)
            if correlated() {
                let accepted = interaction?.evidence.hitAccepted == true || result === view
                interaction?.evidence.overlayHitTestObserved = true
                interaction?.evidence.previewDispatchObserved = true
                interaction?.evidence.hitAccepted = accepted
            }
            record("spectrumHitTest", observation: "native", fields: fields)
        }
        func mouse(_ view: NSView, event: NSEvent, kind: String, after: Bool) {
            guard event.type == .leftMouseDown, matchesNativeEvent(event), belongs(view), inPreview(event.locationInWindow), let store else { return }
            var fields = common(store); fields["receiver"] = kind; fields["view"] = identity(view)
            fields["class"] = NSStringFromClass(type(of: view)); fields["flipped"] = view.isFlipped
            fields["eventWindowMatches"] = event.windowNumber == window?.windowNumber
            fields["localPoint"] = coordinates(view.convert(event.locationInWindow, from: nil))
            if kind == "spectrum" {
                if correlated() { interaction?.evidence.overlayMouseDownObserved = true }
                candidate(view as? SpectrumPreviewOverlayView, at: view.convert(event.locationInWindow, from: nil), into: &fields)
            }
            interaction?.evidence.previewDispatchObserved = true
            if after, correlated(), let target = interaction?.target, store.selection == target {
                interaction?.evidence.selectionBecameTarget = true
            }
            record(after ? "receiverMouseDownExit" : "receiverMouseDown", observation: "native", fields: fields)
            if after { captureGuide(phase: "guideEligibilityAfterReceiver") }
        }
        func draw(_ view: NSView) {
            guard belongs(view), let spectrum = view as? SpectrumPreviewOverlayView, let store else { return }
            let guide = spectrum.selectedGuide
            guard guide != nil || interaction != nil else { return }
            let id = identity(view)
            let signature = [guide?.id.uuidString ?? "none", String(store.projectSession), String(store.playhead),
                             String(store.generation), String(store.spectrumSelectionRevision), String(interaction?.id ?? 0)].joined(separator: ":")
            guard lastDraw[id] != signature else { return }
            if lastDraw.count >= 64 { lastDraw.removeAll(keepingCapacity: true) }
            lastDraw[id] = signature
            var fields = common(store); fields["view"] = identity(view)
            fields["class"] = NSStringFromClass(type(of: view))
            fields["eligible"] = guide != nil; fields["drawCallbackOnly"] = true
            let endpoints = guide.flatMap { spectrum.geometry.endpoints(for: $0.style) }
            fields["geometryValid"] = spectrum.geometry.isValid
            fields["endpointsComputed"] = endpoints != nil
            fields["videoClipNonempty"] = !spectrum.geometry.videoRect.intersection(spectrum.bounds).isEmpty
            if let guide { fields["item"] = guide.id.uuidString }
            if correlated(), guide?.id == interaction?.target, guide != nil, endpoints != nil,
               !spectrum.geometry.videoRect.intersection(spectrum.bounds).isEmpty { interaction?.evidence.guideDrawObserved = true }
            record("guideDrawEntered", observation: "native", fields: fields)
        }
        func requested(store candidate: ProjectStore, id: UUID?) {
            guard store === candidate else { return }
            let isSpectrum = id.flatMap { candidate.timeline.spectrum($0) } != nil
            guard isSpectrum || correlated() else { return }
            var fields = common(candidate); fields["requestedKind"] = selectionKind(id, store: candidate)
            if isSpectrum, let id { fields["requestedItem"] = id.uuidString; lastSpectrum = id }
            if let event = NSApp.currentEvent, matchesNativeEvent(event), isSpectrum {
                interaction?.target = id; interaction?.evidence.selectionRequestObserved = true
            }
            record("selectionRequested", observation: "store", fields: fields)
        }
        func changed(store candidate: ProjectStore, old: UUID?, new: UUID?) {
            guard store === candidate else { return }
            let oldSpectrum = (old != nil && old == lastSpectrum) || old.flatMap { candidate.timeline.spectrum($0) } != nil
            let newSpectrum = new.flatMap { candidate.timeline.spectrum($0) } != nil
            guard oldSpectrum || newSpectrum || correlated() else { return }
            var fields = common(candidate); fields["oldKind"] = selectionKind(old, store: candidate)
            fields["newKind"] = selectionKind(new, store: candidate)
            if oldSpectrum, let old { fields["oldItem"] = old.uuidString }
            if newSpectrum, let new { fields["newItem"] = new.uuidString; lastSpectrum = new }
            if correlated(), let target = interaction?.target {
                if new == target { interaction?.evidence.selectionBecameTarget = true }
                else if interaction?.evidence.selectionBecameTarget == true { interaction?.evidence.selectionLaterChanged = true }
            }
            record("selectionChanged", observation: "store", fields: fields)
            captureGuide(phase: "guideEligibilityAfterSelection")
        }
        private func candidate(_ view: SpectrumPreviewOverlayView?, at point: CGPoint, into fields: inout [String: Any]) {
            guard let view, let store else { return }
            fields.merge(view.diagnosticLifecycleFields) { _, lifecycle in lifecycle }
            let state = SpectrumPreviewOverlay.state(store), geometry = view.geometry
            fields["currentViewContext"] = view.currentState != nil
            fields["snapshotProjectMatches"] = view.state.project == store.projectID
            fields["snapshotSessionMatches"] = view.state.session == store.projectSession
            fields["windowMatches"] = view.window === window; fields["hasSuperview"] = view.superview != nil
            fields["hiddenAncestor"] = view.isHiddenOrHasHiddenAncestor
            fields["videoRect"] = rectangle(geometry.videoRect)
            fields["referencePoint"] = geometry.referencePoint(atView: point).map(coordinates) ?? []
            var reasons = [String]()
            var expected = false
            if state.tool != .selection { reasons.append("tool_not_V"); expected = true }
            if !state.interactionAllowed { reasons.append("interaction_blocked"); expected = true }
            if !state.acquisitionAllowed { reasons.append("transient_edit_session"); expected = true }
            if state.inlineEditing { reasons.append("inline_editor"); expected = true }
            if view.currentState == nil { reasons.append("view_context_unavailable") }
            if geometry.referencePoint(atView: point) == nil { reasons.append("outside_video_or_invalid_mapping"); expected = true }
            var candidates = [[String: Any]]()
            var active = 0, valid = 0, body = false
            var selectedHandle = false
            if let selected = SpectrumPreviewOverlay.selectedGuide(in: state) {
                selectedHandle = geometry.nearestHandle(at: point, style: selected.style) != nil
            }
            for item in state.items.prefix(16) {
                var row: [String: Any] = ["item": item.id.uuidString, "start": item.start, "end": item.end,
                                          "active": item.visible(atFrame: state.playhead)]
                if let ends = geometry.endpoints(for: item.style) {
                    row["startPoint"] = coordinates(ends.start); row["endPoint"] = coordinates(ends.end)
                    let distance = segmentDistance(point, start: ends.start, end: ends.end)
                    if distance.isFinite { row["segmentDistance"] = Double(distance) }
                }
                row["withinBody"] = geometry.containsBody(at: point, style: item.style)
                row["styleValid"] = item.style.isValid
                if item.visible(atFrame: state.playhead) {
                    active += 1
                    if item.style.isValid { valid += 1; body = body || geometry.containsBody(at: point, style: item.style) }
                }
                candidates.append(row)
            }
            if state.items.count <= 16 {
                if active == 0 { reasons.append("no_active_spectrum"); expected = true }
                else if valid == 0 { reasons.append("invalid_style") }
                else if !body && !selectedHandle { reasons.append("outside_8pt_baseline_and_6pt_handle"); expected = true }
            } else { reasons.append("candidate_set_capped") }
            if let output = geometry.mapping.output(point), !selectedHandle,
               store.timeline.subtitleHit(atFrame: state.playhead, output: output) != nil {
                reasons.append("subtitle_priority"); expected = true
            }
            fields["candidates"] = candidates; fields["candidatesTruncated"] = state.items.count > 16
            fields["reasons"] = reasons
            if correlated(), expected { interaction?.evidence.expectedRejection = true }
        }
        private func captureGuide(phase: String) {
            guard let store, let window, let root = window.contentView else { return }
            var stack = [root], visited = 0, found = 0, anyEligible = false, treeCapped = false
            while let view = stack.popLast(), visited < 512 {
                visited += 1
                if let overlay = view as? SpectrumPreviewOverlayView, overlay.store === store {
                    found += 1
                    let guide = overlay.selectedGuide
                    anyEligible = anyEligible || guide != nil
                    var fields = common(store); fields["view"] = identity(view); fields["eligible"] = guide != nil
                    fields.merge(overlay.diagnosticLifecycleFields) { _, lifecycle in lifecycle }
                    fields["currentViewContext"] = overlay.currentState != nil
                    if let guide { fields["item"] = guide.id.uuidString }
                    record(phase, observation: "derived", fields: fields)
                }
                if view.subviews.count > 128 { treeCapped = true }
                stack.append(contentsOf: view.subviews.prefix(128))
            }
            let truncated = treeCapped || !stack.isEmpty
            if correlated() { interaction?.evidence.guidesEligible = anyEligible ? true : (found > 0 && !truncated ? false : nil) }
            if found == 0 || truncated {
                record(phase, observation: "derived", fields: ["overlayObserved": found > 0, "treeTruncated": truncated])
            }
        }
        private func common(_ store: ProjectStore) -> [String: Any] {
            var fields: [String: Any] = [:]
            fields["tool"] = store.tool == .selection ? "V" : store.tool == .cut ? "C" : "T"
            fields["frame"] = store.playhead; fields["project"] = store.projectID.uuidString
            fields["session"] = store.projectSession; fields["selectionRevision"] = store.spectrumSelectionRevision
            fields["selectionKind"] = selectionKind(store.selection, store: store)
            if let selected = store.selection, let item = store.timeline.spectrum(selected) {
                fields["selectedItem"] = selected.uuidString; fields["selectedStart"] = item.start; fields["selectedEnd"] = item.end
            }
            fields["inlineEditor"] = store.inlineEdit != nil; fields["timelineGesture"] = store.gestureBase != nil
            fields["spectrumLiveSession"] = store.spectrumLiveSession != nil; fields["numericScrub"] = store.spectrumNumericScrubToken != nil
            fields["subtitleColorSession"] = store.colorSession != nil; fields["fileCommandsAvailable"] = store.fileCommandsAvailable
            if let kind = store.spectrumLiveSession?.kind {
                let known = ["numeric-scrub", "color", "thickness-slider", "reaction-slider", "discrete", "numeric"]
                fields["spectrumLiveKind"] = known.contains(kind) ? kind : "other"
            }
            if let responder = window?.firstResponder { fields["firstResponderClass"] = NSStringFromClass(type(of: responder)) }
            if let text = window?.firstResponder as? NSTextView {
                fields["fieldEditor"] = text.isFieldEditor
                fields["spectrumNumericFieldFocus"] = (text.delegate as? NSTextField)?.superview is SpectrumNumericControl
            } else { fields["fieldEditor"] = false; fields["spectrumNumericFieldFocus"] = false }
            fields["modalWindow"] = NSApp.modalWindow != nil; fields["attachedSheet"] = window?.attachedSheet != nil
            fields["alertPresent"] = store.alert != nil || store.alerts.isShowing; fields["panelsRunning"] = store.panelsRunning
            fields["openPending"] = store.openRequested || store.openProgress != nil
            fields["importPending"] = store.importProgress != nil || store.imageImportBusy
            fields["relinkPending"] = store.relinkInProgress; fields["exportPending"] = store.exportPhase != .idle
            fields["editorClosedByUser"] = store.editorClosedByUser; fields["discardConfirmed"] = store.discardConfirmed
            return fields
        }
        private func selectionKind(_ id: UUID?, store: ProjectStore) -> String {
            guard let id else { return "none" }
            return store.timeline.spectrum(id) != nil || id == lastSpectrum ? "spectrum" : "other"
        }
        private func coordinates(_ point: CGPoint) -> [Double] {
            guard point.x.isFinite, point.y.isFinite else { return [] }
            return [Double(point.x), Double(point.y)]
        }
        private func rectangle(_ rect: CGRect) -> [Double] {
            guard rect.minX.isFinite, rect.minY.isFinite, rect.width.isFinite, rect.height.isFinite else { return [] }
            return [Double(rect.minX), Double(rect.minY), Double(rect.width), Double(rect.height)]
        }
        private func identity(_ view: NSView) -> String {
            let key = ObjectIdentifier(view)
            if let identity = viewIDs[key], identity.view === view { return String(identity.id) }
            if viewIDs.count >= 64 { viewIDs = viewIDs.filter { $0.value.view != nil } }
            guard viewIDs.count < 64 else { return "capped" }
            nextViewID += 1; viewIDs[key] = ViewIdentity(view, id: nextViewID)
            return String(nextViewID)
        }
        private func segmentDistance(_ p: CGPoint, start: CGPoint, end: CGPoint) -> CGFloat {
            let dx = end.x - start.x, dy = end.y - start.y, length = dx * dx + dy * dy
            let t = length > 0 ? max(0, min(1, ((p.x - start.x) * dx + (p.y - start.y) * dy) / length)) : 0
            return hypot(p.x - start.x - t * dx, p.y - start.y - t * dy)
        }
        private func record(_ phase: String, observation: String, fields: [String: Any]) {
            guard !closed, !limited, logFD >= 0 else { return }
            var row = fields; row["row"] = rows + 1; row["event"] = interaction?.id ?? 0
            row["t"] = ProcessInfo.processInfo.systemUptime - started; row["phase"] = phase; row["observation"] = observation
            guard var data = try? JSONSerialization.data(withJSONObject: row, options: [.sortedKeys]) else { return }
            data.append(10)
            if rows >= SpectrumSelectionDiagnostics.maximumRows - 1 || data.count > SpectrumSelectionDiagnostics.maximumBytes - bytes - 512 {
                limited = true
                let marker: [String: Any] = ["row": rows + 1, "event": 0, "phase": "limitReached", "observation": "derived",
                                           "t": ProcessInfo.processInfo.systemUptime - started]
                if var final = try? JSONSerialization.data(withJSONObject: marker, options: [.sortedKeys]) {
                    final.append(10)
                    if rows < SpectrumSelectionDiagnostics.maximumRows, final.count <= SpectrumSelectionDiagnostics.maximumBytes - bytes, SpectrumSelectionDiagnostics.write(final, to: logFD) {
                        rows += 1; bytes += final.count
                    }
                }
                return
            }
            guard SpectrumSelectionDiagnostics.write(data, to: logFD) else { limited = true; SpectrumSelectionDiagnostics.status = "write_failed"; return }
            rows += 1; bytes += data.count
        }
        func flush() { if logFD >= 0 { _ = fsync(logFD) } }
        private func pollStop() {
            guard !closed else { return }
            var info = stat()
            if fstatat(output.directoryFD, "STOP", &info, AT_SYMLINK_NOFOLLOW) == 0,
               (info.st_mode & mode_t(S_IFMT)) == mode_t(S_IFREG) { SpectrumSelectionDiagnostics.stop(reason: "owner_stop_marker") }
        }
        func stop(reason: String, completion: @escaping @MainActor (Bool) -> Void) {
            record("stop", observation: "derived", fields: ["reason": reason])
            closed = true; interaction = nil
            if let monitor { NSEvent.removeMonitor(monitor) }; monitor = nil
            timer?.invalidate(); timer = nil
            flush(); if logFD >= 0 { Darwin.close(logFD); logFD = -1 }
            Hooks.restoreWhenIdle { [self] restored in
                let acknowledgement: [String: Any] = ["schema": 1, "state": "stopped", "rows": rows, "bytes": bytes,
                    "limitReached": limited, "hooksRestored": restored, "playerForwardingSlotRemains": Hooks.playerForwardingSlot,
                    "rootForwardingSlotRemains": Hooks.rootForwardingSlot]
                if let data = try? JSONSerialization.data(withJSONObject: acknowledgement, options: [.sortedKeys]), data.count <= 1024 {
                    let file = openat(output.directoryFD, "stopped.json", O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, mode_t(0o600))
                    if file >= 0 { _ = fchmod(file, mode_t(0o600)); _ = SpectrumSelectionDiagnostics.write(data, to: file); _ = fsync(file); Darwin.close(file) }
                }
                Darwin.close(output.directoryFD); completion(restored)
            }
        }
    }

    @MainActor private enum Hooks {
        typealias Hit = @convention(c) (NSView, Selector, NSPoint) -> NSView?
        typealias Mouse = @convention(c) (NSView, Selector, NSEvent) -> Void
        typealias Draw = @convention(c) (NSView, Selector, NSRect) -> Void
        private struct Entry { let method: Method, original: IMP, wrapper: IMP }
        private static var entries = [Entry]()
        private static var depth = 0
        private static var restoration: (@MainActor (Bool) -> Void)?
        private(set) static var playerForwardingSlot = false
        private(set) static var rootForwardingSlot = false
        private(set) static var rootInstalled = false
        static func install(window: NSWindow) -> Bool {
            let hit = installHit()
            let spectrum = installMouse(SpectrumPreviewOverlayView.self, kind: "spectrum", inherited: false)
            let subtitle = installMouse(SubtitlePreviewView.self, kind: "subtitle", inherited: false)
            let video = installMouse(PreviewOverlayView.self, kind: "videoHandles", inherited: false)
            let player = installMouse(PlayerNSView.self, kind: "player", inherited: true)
            let draw = installDraw()
            let root = installRoot(window)
            return hit && spectrum && subtitle && video && player && draw && root
        }
        private static func own(_ cls: AnyClass, _ selector: Selector) -> Method? {
            var count: UInt32 = 0
            guard let methods = class_copyMethodList(cls, &count) else { return nil }
            defer { free(methods) }
            for index in 0..<Int(count) where method_getName(methods[index]) == selector { return methods[index] }
            return nil
        }
        private static func installHit() -> Bool {
            let selector = #selector(NSView.hitTest(_:))
            guard let method = own(SpectrumPreviewOverlayView.self, selector) else { return false }
            let original = method_getImplementation(method), call = unsafeBitCast(method_getImplementation(method), to: Hit.self)
            let block: @convention(block) (NSView, NSPoint) -> NSView? = { view, point in
                let logging = Thread.isMainThread
                if logging { MainActor.assumeIsolated { depth += 1 } }
                let result = call(view, selector, point)
                if logging { MainActor.assumeIsolated { session?.hit(view, point: point, result: result); leave() } }
                return result
            }
            let wrapper = imp_implementationWithBlock(block)
            method_setImplementation(method, wrapper); entries.append(Entry(method: method, original: original, wrapper: wrapper))
            return true
        }
        static func installRoot(_ window: NSWindow) -> Bool {
            guard !rootInstalled, let view = window.contentView else { return rootInstalled }
            let cls: AnyClass = type(of: view)
            guard ObjectIdentifier(cls) != ObjectIdentifier(NSView.self) else { return false }
            let selector = #selector(NSView.hitTest(_:))
            guard let inherited = class_getInstanceMethod(cls, selector), let encoding = method_getTypeEncoding(inherited) else { return false }
            let original = method_getImplementation(inherited)
            let call = unsafeBitCast(original, to: Hit.self)
            let block: @convention(block) (NSView, NSPoint) -> NSView? = { view, point in
                let logging = Thread.isMainThread
                if logging { MainActor.assumeIsolated { depth += 1; session?.container(view, point: point, result: nil, after: false) } }
                let result = call(view, selector, point)
                if logging { MainActor.assumeIsolated { session?.container(view, point: point, result: result, after: true); leave() } }
                return result
            }
            let wrapper = imp_implementationWithBlock(block)
            let method: Method
            if let owned = own(cls, selector) { method = owned; method_setImplementation(method, wrapper) }
            else {
                guard class_addMethod(cls, selector, wrapper, encoding), let added = own(cls, selector) else {
                    imp_removeBlock(wrapper); return false
                }
                method = added; rootForwardingSlot = true
            }
            entries.append(Entry(method: method, original: original, wrapper: wrapper))
            rootInstalled = true
            return true
        }
        private static func installMouse(_ cls: AnyClass, kind: String, inherited: Bool) -> Bool {
            let selector = #selector(NSView.mouseDown(with:))
            guard let inheritedMethod = class_getInstanceMethod(cls, selector), let encoding = method_getTypeEncoding(inheritedMethod) else { return false }
            let original = method_getImplementation(inheritedMethod), call = unsafeBitCast(method_getImplementation(inheritedMethod), to: Mouse.self)
            let block: @convention(block) (NSView, NSEvent) -> Void = { view, event in
                let logging = Thread.isMainThread
                if logging { MainActor.assumeIsolated { depth += 1; session?.mouse(view, event: event, kind: kind, after: false) } }
                call(view, selector, event)
                if logging { MainActor.assumeIsolated { session?.mouse(view, event: event, kind: kind, after: true); leave() } }
            }
            let wrapper = imp_implementationWithBlock(block)
            let method: Method
            if let owned = own(cls, selector) { method = owned; method_setImplementation(method, wrapper) }
            else {
                guard inherited, ObjectIdentifier(cls) == ObjectIdentifier(PlayerNSView.self), class_addMethod(cls, selector, wrapper, encoding), let added = own(cls, selector) else {
                    imp_removeBlock(wrapper); return false
                }
                method = added; playerForwardingSlot = true
            }
            entries.append(Entry(method: method, original: original, wrapper: wrapper))
            return true
        }
        private static func installDraw() -> Bool {
            let selector = #selector(NSView.draw(_:))
            guard let method = own(SpectrumPreviewOverlayView.self, selector) else { return false }
            let original = method_getImplementation(method), call = unsafeBitCast(method_getImplementation(method), to: Draw.self)
            let block: @convention(block) (NSView, NSRect) -> Void = { view, rect in
                let logging = Thread.isMainThread
                if logging { MainActor.assumeIsolated { depth += 1; session?.draw(view) } }
                call(view, selector, rect)
                if logging { MainActor.assumeIsolated { leave() } }
            }
            let wrapper = imp_implementationWithBlock(block)
            method_setImplementation(method, wrapper); entries.append(Entry(method: method, original: original, wrapper: wrapper))
            return true
        }
        private static func leave() {
            depth -= 1
            if depth == 0, restoration != nil { DispatchQueue.main.async { restoreIfIdle() } }
        }
        static func restoreWhenIdle(_ completion: @escaping @MainActor (Bool) -> Void) {
            restoration = completion
            DispatchQueue.main.async { restoreIfIdle() }
        }
        private static func restoreIfIdle() {
            guard depth == 0, let completion = restoration else { return }
            restoration = nil
            var restored = true
            for entry in entries.reversed() {
                let current = unsafeBitCast(method_getImplementation(entry.method), to: UnsafeRawPointer.self)
                let ours = unsafeBitCast(entry.wrapper, to: UnsafeRawPointer.self)
                if current == ours { method_setImplementation(entry.method, entry.original); imp_removeBlock(entry.wrapper) }
                else { restored = false } // Do not overwrite/free an unknown runtime chain.
            }
            entries.removeAll(); rootInstalled = false; completion(restored)
        }
    }
}
#endif
