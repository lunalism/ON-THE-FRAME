import Foundation
import os

/// D-087 (owner policy approval 2026-12-10, implemented in Task 260): one `ProcessInfo` activity per export execution, so the system does
/// not put the app in App Nap (timer coalescing, I/O and CPU throttling) while an export the user started is running, also when the app
/// is in the background.
///
/// Options: `.userInitiatedAllowingIdleSystemSleep`. The Foundation header (Xcode 27.2 SDK, NSProcessInfo.h) defines it as
/// `NSActivityUserInitiated & ~NSActivityIdleSystemSleepDisabled` and names "exporting or downloading a user-specified file" as the
/// example of a user-initiated activity. Idle system sleep is therefore NOT prevented (no system sleep setting or assertion is changed),
/// and the display may sleep. The set also includes the sudden/automatic-termination-disabled flags for the duration of the export only.
/// The header notes that user preferences may override the request; the archived Energy Efficiency Guide states that user-initiated
/// activities keep the app out of App Nap. Nothing is persisted: no defaults, no preferences, no global App Nap switch.
///
/// Lifetime: `begin` at the start of an export's execution (ExportService.exportPrepared, after its pre-flight checks, before the temporary
/// directory exists); `end` exactly once on every terminal path (completion, cancellation, failure; `defer` in exportPrepared). `end` is
/// idempotent and `deinit` ends a forgotten activity. Every export owns its own token, so ending one export never ends another's protection.
final class ExportActivity: @unchecked Sendable {
    static let options: ProcessInfo.ActivityOptions = .userInitiatedAllowingIdleSystemSleep
    static let log = Logger(subsystem: "dev.ontheframe.app", category: "export-activity")

    let id: UInt64
    private let lock = NSLock()
    private var token: NSObjectProtocol?
    private var ended = false

    private init(id: UInt64, token: NSObjectProtocol?) { self.id = id; self.token = token }

    static func begin(reason: String = "ON THE FRAME export") -> ExportActivity {
        #if DEBUG
        let disabled = debugDisabled
        #else
        let disabled = false
        #endif
        let token: NSObjectProtocol? = disabled ? nil : ProcessInfo.processInfo.beginActivity(options: options, reason: reason)
        let acquired = token != nil
        let id = registry.withLock { r -> UInt64 in
            r.next += 1; r.began += 1
            if acquired { r.live.insert(r.next); r.maxLive = max(r.maxLive, r.live.count) } else { r.disabledBegins += 1 }
            return r.next
        }
        log.info("export activity begin id=\(id, privacy: .public) acquired=\(acquired, privacy: .public)")
        return ExportActivity(id: id, token: token)
    }

    /// Ends this export's activity once. Later explicit calls (duplicate terminal paths) do nothing and are counted.
    func end() { finish(explicit: true) }
    /// A forgotten activity ends when its owner releases it; after an explicit end this is a silent no-op (not a duplicate).
    deinit { finish(explicit: false) }
    private func finish(explicit: Bool) {
        let t: NSObjectProtocol?? = lock.withLock {
            if ended { return .none }
            ended = true; defer { token = nil }; return .some(token)
        }
        guard let held = t else { if explicit { Self.registry.withLock { $0.duplicateEnds += 1 } }; return }
        let wasAcquired = held != nil, myID = id
        if let held { ProcessInfo.processInfo.endActivity(held) }
        Self.registry.withLock { r in r.ended += 1; if wasAcquired { r.live.remove(myID) } }
        Self.log.info("export activity end id=\(self.id, privacy: .public) explicit=\(explicit, privacy: .public)")
    }

    /// Process-wide accounting (tests and DEBUG self-tests read it; it never changes behaviour).
    struct Registry: Sendable {
        var next: UInt64 = 0, began = 0, ended = 0, duplicateEnds = 0, disabledBegins = 0, maxLive = 0
        var live: Set<UInt64> = []
        var summary: [String: Int] { ["began": began, "ended": ended, "live": live.count, "maxLive": maxLive, "duplicateEnds": duplicateEnds, "disabledBegins": disabledBegins] }
    }
    static let registry = OSAllocatedUnfairLock(initialState: Registry())
    static var snapshot: Registry { registry.withLock { $0 } }

    #if DEBUG
    /// DEBUG-only control for the Task 260 background comparison (`-OTFDisableExportActivity`): begin() acquires no token. Default off.
    nonisolated(unsafe) static var debugDisabled = false
    #endif
}
