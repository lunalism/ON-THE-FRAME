#if DEBUG
import AppKit
import AVFoundation
import CoreMedia
import CryptoKit
import Foundation
import OnTheFrameEngine

/// Task 254 (owner approval 2026-12-09, D-071): the Preview item is released only when editor/project disposal is confirmed.
/// CLOSE (`-OTFT254Close <scenario>`, one real disposal per app session): idle, playing, seeked, selection (an obsolete P1 selection is
/// still held when the window closes; needs `-OTFProductionPreviewP1`), export (close while an Export runs: the product prompt appears and
/// the test presses "저장 안 함"), quit (application quit with a saved project). The project is saved first so the window close takes the
/// product clean-close path (no test discard flag). Release is observed with weak references before process exit: the confirmed
/// termination request is held once by `terminationRequestedHookForTest`, the checks run, and the test then terminates.
/// KEEP (`-OTFT254Keep`): cancelled close (prompt → 취소), minimize/restore, app hide/unhide, project switching through the product
/// prompt, reopen with exact-frame playback, then the confirmed discard path and a repeated release (idempotence).
@MainActor
enum T254SelfTest {
    typealias Check = LaneSelfTest.Check
    typealias F = T252FinalSelfTest
    typealias W = T253SelfTest.WeakRef

    @MainActor final class Report {
        let folder: URL, name: String
        var checks: [Check] = [], evidence: [String: String] = [:]
        init(folder: URL, name: String) { self.folder = folder; self.name = name }
        func check(_ n: String, _ pass: Bool, _ detail: String = "") { checks.append(Check(name: n, pass: pass, detail: detail)) }
        func note(_ key: String, _ value: String) { evidence[key] = value }
        func save() {
            let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let d = try? enc.encode(checks) { try? d.write(to: folder.appendingPathComponent("t254-\(name)-result.json")) }
            if let d = try? enc.encode(evidence) { try? d.write(to: folder.appendingPathComponent("t254-\(name)-evidence.json")) }
        }
        func finish() {
            save()
            let s = ProjectStore.shared
            s.itemCreatedHookForTest = nil
            s.selectionReturnedHookForTest = nil
            s.staleSelectionDroppedHookForTest = nil
            s.testSelectionDelay = [:]
            s.terminationRequestedHookForTest = nil
            s.exportOptions = ExportService.Options()
            s.discardConfirmedForTest()
            NSApp.terminate(nil)
        }
    }

    @MainActor struct Refs {
        let item: W, compositor: W, videoComposition: W, composition: W
        init(_ s: ProjectStore) {
            item = W(s.player.currentItem); compositor = W(s.player.currentItem?.customVideoCompositor as AnyObject?)
            videoComposition = W(s.player.currentItem?.videoComposition); composition = W(s.currentPlan?.composition)
        }
        var allReleased: Bool { item.object == nil && compositor.object == nil && videoComposition.object == nil && composition.object == nil }
        var captured: Bool { item.object != nil && compositor.object != nil && videoComposition.object != nil && composition.object != nil }
        var text: String {
            [("item", item), ("compositor", compositor), ("videoComposition", videoComposition), ("composition", composition)]
                .map { "\($0.0) \($0.1.object == nil ? "released" : "alive")" }.joined(separator: ", ")
        }
    }

    static func sha(_ u: URL) -> String {
        guard let d = try? Data(contentsOf: u) else { return "missing" }
        return SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined()
    }

    /// Shared setup: import two protected fixtures, 300-frame timeline (long enough to cancel an Export), wait for the installed item.
    static func setup(_ s: ProjectStore, _ folder: URL, _ report: Report) async -> (MediaAsset, MediaAsset)? {
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil && s.previewHost?.window != nil }
        if let w = s.editorWindow { NSApp.activate(); w.makeKeyAndOrderFront(nil) }
        let assets = await F.importAll(s, folder, ["T251-USD.mp4", "SD709.mp4"])
        guard let ua = assets["T251-USD.mp4"], let va = assets["SD709.mp4"] else { report.check("setup.import", false, "\(assets.keys.sorted())"); return nil }
        for _ in 0..<5 { s.addToTimeline(ua.id); s.addToTimeline(va.id) }
        let ready = await LaneSelfTest.waitUntil(30) { s.appliedGeneration == s.generation && s.player.currentItem?.status == .readyToPlay }
        report.check("setup.timeline", ready && s.timeline.durationFrames == 300, "frames \(s.timeline.durationFrames) ready \(ready)")
        report.check("setup.closeGuard", s.closeGuardInstalled, "window delegate guard installed")
        return ready ? (ua, va) : nil
    }

    // MARK: confirmed disposal (one per session)

    static func runClose(folder: URL, scenario: String) async {
        let s = ProjectStore.shared, report = Report(folder: folder, name: "close-\(scenario)")
        report.note("scenario", scenario)
        guard let pair = await setup(s, folder, report) else { report.finish(); return }
        let va = pair.1
        let out = folder.appendingPathComponent("out"); try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let proj = out.appendingPathComponent("t254-\(scenario).ontheframe")
        var terminationRequested = 0
        s.terminationRequestedHookForTest = { terminationRequested += 1 }
        var returned: [Int] = [], dropped: [Int] = [], held: Int?
        var heldRefs: [W] = []
        let temps = T253SelfTest.TempBox()
        let dest = out.appendingPathComponent("t254-close-export.mp4")
        switch scenario {
        case "idle": break
        case "playing":
            s.play(); try? await Task.sleep(nanoseconds: 500_000_000)
            report.check("pre.playing", s.isPlaying && s.player.rate > 0, "rate \(s.player.rate)")
        case "seeked":
            for f in [250, 10, 140, 31, 299, 0, 77, 200, 5, 160, 60, 15] { s.seek(to: f); try? await Task.sleep(nanoseconds: 40_000_000) }
            report.check("pre.seeked", true, "12 seeks, last request 15")
        case "selection":
            report.check("pre.p1On", ProjectStore.productionPreviewP1Enabled, "needs -OTFProductionPreviewP1")
            s.selectionReturnedHookForTest = { g in returned.append(g) }
            s.staleSelectionDroppedHookForTest = { g, objs in dropped.append(g); heldRefs = objs.map { W($0) } }
            if let c = s.timeline.clips.first(where: { $0.mediaID == va.id })?.id { s.setTransform(c, ClipTransform(scale: 1.6, x: 0, y: 0)) }
            let g0 = s.generation
            for x in g0...(g0 + 4) { s.testSelectionDelay[x] = 1_500_000_000 }
            _ = await LaneSelfTest.waitUntil(10) { returned.contains { (g0...(g0 + 4)).contains($0) } }
            held = returned.first { (g0...(g0 + 4)).contains($0) }
            report.check("pre.selectionHeld", held != nil, "held \(String(describing: held)) (generation after edit \(g0))")
        case "export":
            s.exportOptions = ExportService.Options(onTempDirectory: { u in temps.add(u) })
            s.startExport(.fromSavePanel(dest))
            let running = await LaneSelfTest.waitUntil(30) { if case .running(let p) = s.exportPhase { return p > 0.05 } else { return false } }
            report.check("pre.exportRunning", running, "phase \(s.exportPhase)")
        case "quit":
            s.play(); try? await Task.sleep(nanoseconds: 300_000_000)
        default:
            report.check("scenario.known", false, scenario); report.finish(); return
        }
        // Saved after the scenario's edits so the window close takes the product clean-close path (export stays dirty: product prompt).
        let saved = scenario == "export" ? true : s.writeProject(to: proj)
        report.check("setup.saved", saved && (scenario == "export" || !s.isDirty), "dirty \(s.isDirty)")
        let projHash = scenario == "export" ? "-" : sha(proj)
        let refs = Refs(s)
        let gBefore = s.generation, replacementsBefore = s.itemReplacements
        report.check("pre.refsCaptured", refs.captured, refs.text)
        report.check("pre.notReleased", s.previewDisposalsForTest == 0 && s.player.currentItem != nil, "disposals \(s.previewDisposalsForTest)")
        let t0 = Date()
        if scenario == "quit" {
            NSApp.terminate(nil)   // product quit path: clean project → applicationShouldTerminate releases, the hook holds this request once
        } else {
            s.editorWindow?.performClose(nil)
        }
        if scenario == "export" {
            let prompt = await LaneSelfTest.waitUntil(5) { s.alerts.isShowing && s.alert?.title == "변경 사항을 저장할까요?" }
            report.check("export.promptShown", prompt, "alert \(s.alert?.title ?? "-")")
            report.check("export.notReleasedWhilePrompting", s.previewDisposalsForTest == 0 && s.player.currentItem != nil && refs.item.object != nil,
                         "disposals \(s.previewDisposalsForTest) item attached \(s.player.currentItem != nil)")
            s.alerts.pressButton(2)   // 저장 안 함 (destructive): the user confirms disposal
        }
        let released = await LaneSelfTest.waitUntil(15) { terminationRequested > 0 && refs.allReleased }
        let ms = Int(Date().timeIntervalSince(t0) * 1000)
        report.note("releaseObservedMs", "\(ms)")
        report.check("close.terminationRequested", terminationRequested == 1, "count \(terminationRequested) (the product path asked the app to terminate)")
        report.check("close.windowClosed", scenario == "quit" ? true : (s.editorWindow == nil || s.editorWindow?.isVisible == false), "window \(String(describing: s.editorWindow?.isVisible))")
        report.check("close.disposalCalled", s.previewDisposalsForTest >= 1, "disposals \(s.previewDisposalsForTest)")
        report.check("close.playbackStopped", !s.isPlaying && s.player.rate == 0, "playing \(s.isPlaying) rate \(s.player.rate)")
        report.check("close.itemDetached", s.player.currentItem == nil && s.currentPlan == nil, "item \(String(describing: s.player.currentItem)) plan \(s.currentPlan == nil ? "nil" : "kept")")
        report.check("close.resourcesReleased", released && refs.allReleased, refs.text + " waited \(released) \(ms) ms")
        report.check("close.generationAdvanced", s.generation > gBefore, "\(gBefore) -> \(s.generation)")
        if scenario == "selection" {
            let arrived = await LaneSelfTest.waitUntil(5) { held.map { dropped.contains($0) } ?? false }
            try? await Task.sleep(nanoseconds: 300_000_000)
            report.check("selection.staleDroppedAfterDisposal", arrived, "held \(String(describing: held)) dropped \(dropped)")
            report.check("selection.noReinstall", s.player.currentItem == nil && s.itemReplacements == replacementsBefore,
                         "item \(String(describing: s.player.currentItem)) replacements \(replacementsBefore) -> \(s.itemReplacements) (installs only; detach is not counted)")
            let relHeld = await LaneSelfTest.waitUntil(5) { heldRefs.allSatisfy { $0.object == nil } }
            report.check("selection.heldResultsReleased", !heldRefs.isEmpty && relHeld, "\(heldRefs.map { $0.object == nil ? "released" : "alive" })")
        } else {
            try? await Task.sleep(nanoseconds: 300_000_000)
            report.check("close.noReinstall", s.player.currentItem == nil && s.itemReplacements == replacementsBefore,
                         "replacements \(replacementsBefore) -> \(s.itemReplacements)")
        }
        if scenario == "export" {
            let idle = await LaneSelfTest.waitUntil(15) { s.exportPhase == .idle }
            let tmp = temps.all()
            report.check("export.cancelledByExistingPolicy", idle && !FileManager.default.fileExists(atPath: dest.path), "idle \(idle) destination exists \(FileManager.default.fileExists(atPath: dest.path))")
            report.check("export.tempRemoved", !tmp.isEmpty && tmp.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) }, tmp.map(\.lastPathComponent).joined(separator: ","))
        } else {
            report.check("project.unchangedByClose", sha(proj) == projHash, "sha \(projHash.prefix(16))")
        }
        report.note("closeGuardAfter", "\(s.closeGuardInstalled)")
        report.finish()
    }

    // MARK: non-disposal paths keep the Preview

    static func runKeep(folder: URL) async {
        let s = ProjectStore.shared, report = Report(folder: folder, name: "keep"), box = F.Box()
        guard let pair = await setup(s, folder, report) else { report.finish(); return }
        let ua = pair.0
        let out = folder.appendingPathComponent("out"); try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let proj = out.appendingPathComponent("t254-keep.ontheframe")
        report.check("K0.saved", s.writeProject(to: proj) && !s.isDirty)
        let projHash = sha(proj)
        var terminationRequested = 0
        s.terminationRequestedHookForTest = { terminationRequested += 1 }
        // K1: cancelled close (dirty project → prompt → 취소)
        if let c = s.timeline.clips.last?.id { s.selection = c; s.deleteSelection(ripple: true) }
        _ = await LaneSelfTest.waitUntil(20) { s.appliedGeneration == s.generation && s.player.currentItem?.status == .readyToPlay }
        let r1 = Refs(s), item1 = s.player.currentItem
        s.play(); try? await Task.sleep(nanoseconds: 300_000_000)
        s.editorWindow?.performClose(nil)
        let prompt = await LaneSelfTest.waitUntil(5) { s.alerts.isShowing }
        report.check("K1.promptShown", prompt && s.isDirty, "alert \(s.alert?.title ?? "-")")
        report.check("K1.notReleasedWhilePrompting", s.player.currentItem === item1 && s.previewDisposalsForTest == 0, "disposals \(s.previewDisposalsForTest)")
        s.alerts.pressButton(1)   // 취소
        _ = await LaneSelfTest.waitUntil(5) { !s.alerts.isShowing }
        try? await Task.sleep(nanoseconds: 300_000_000)
        report.check("K1.cancelledCloseKeepsEditor", s.editorWindow?.isVisible == true && s.player.currentItem === item1 && r1.item.object != nil
                     && s.previewDisposalsForTest == 0 && !s.editorClosedByUser && terminationRequested == 0 && s.isDirty,
                     "visible \(String(describing: s.editorWindow?.isVisible)) same item \(s.player.currentItem === item1) disposals \(s.previewDisposalsForTest) termination \(terminationRequested)")
        // K2: minimize / restore, then playback continues on the same item
        s.editorWindow?.miniaturize(nil)
        let mini = await LaneSelfTest.waitUntil(5) { s.editorWindow?.isMiniaturized == true }
        report.check("K2.minimizedKeepsItem", mini && s.player.currentItem === item1 && s.previewDisposalsForTest == 0, "miniaturized \(mini)")
        s.editorWindow?.deminiaturize(nil)
        let restored = await LaneSelfTest.waitUntil(5) { s.editorWindow?.isMiniaturized == false && s.editorWindow?.isVisible == true }
        NSApp.activate(); s.editorWindow?.makeKeyAndOrderFront(nil)
        let ph0 = s.playhead
        s.play(); try? await Task.sleep(nanoseconds: 600_000_000); s.pause()
        report.check("K2.restoredPlayback", restored && s.player.currentItem === item1 && s.playhead > ph0, "playhead \(ph0) -> \(s.playhead)")
        // K3: application hide / unhide (ordinary activation change)
        NSApp.hide(nil)
        let hidden = await LaneSelfTest.waitUntil(5) { NSApp.isHidden }
        NSApp.unhide(nil); NSApp.activate(); s.editorWindow?.makeKeyAndOrderFront(nil)
        let shown = await LaneSelfTest.waitUntil(5) { !NSApp.isHidden && s.editorWindow?.isVisible == true }
        report.check("K3.hideUnhideKeepsItem", hidden && shown && s.player.currentItem === item1 && s.previewDisposalsForTest == 0, "hidden \(hidden) shown \(shown)")
        // K4: project switching through the product prompt (new project → 저장 안 함). Attempt 2 (corrective build T254-C1): the state
        // after the switch is recorded so a retained previous item can be classified (attempt 1 only saw "alive").
        EditTrace.enabled = true
        let traceK4 = EditTrace.events.count
        s.requestNewProject()
        let p2 = await LaneSelfTest.waitUntil(5) { s.alerts.isShowing }
        s.alerts.pressButton(2)
        let switched = await LaneSelfTest.waitUntil(10) { s.timeline.clips.isEmpty && !s.alerts.isShowing }
        let rel1 = await LaneSelfTest.waitUntil(8) { r1.item.object == nil && r1.compositor.object == nil }
        report.check("K4.projectSwitched", p2 && switched && s.editorWindow?.isVisible == true && s.previewDisposalsForTest == 0 && !s.editorClosedByUser,
                     "prompt \(p2) empty \(switched) disposals \(s.previewDisposalsForTest)")
        report.check("K4.previousItemReleased", rel1, r1.text)
        var k4ev: [String] = []
        for e in EditTrace.events.dropFirst(traceK4) {
            let item: String = e.item ?? "-"
            let detail = String(e.detail.prefix(80))
            k4ev.append("\(e.kind)#g\(e.g ?? -1) item \(item) \(detail)")
        }
        report.note("K4.stateAfterSwitch", "currentItem \(s.player.currentItem.map { EditTrace.id($0) } ?? "nil") sameAsOld \(s.player.currentItem === r1.item.object) "
                    + "plan \(s.currentPlan == nil ? "nil" : "set") generation \(s.generation) applied \(s.appliedGeneration) clips \(s.timeline.clips.count) "
                    + "oldItem \(r1.item.object.map { EditTrace.id($0) } ?? "released") rate \(s.player.rate) traceDropped \(EditTrace.dropped)")
        report.note("K4.trace", k4ev.prefix(40).joined(separator: " | "))
        // K5: reopen the saved project and play: exact USD frames
        F.attachHook(s, box)
        let reopened = await s.openProject(at: proj)
        while s.alerts.isShowing { s.alerts.pressButton(0); _ = await LaneSelfTest.waitUntil(3) { !s.alerts.isShowing } }
        let ready = await LaneSelfTest.waitUntil(30) { s.appliedGeneration == s.generation && s.player.currentItem?.status == .readyToPlay }
        report.check("K5.reopened", reopened && ready && s.timeline.durationFrames == 300 && sha(proj) == projHash, "frames \(s.timeline.durationFrames) ready \(ready)")
        let fx = F.loadFixtures(folder, F.Report(folder: folder, name: "unused"))
        var obs: [String] = []
        if let uf = fx["T251-USD.mp4"], let a = s.assets.first(where: { $0.name == ua.name }) {
            for k in [14, 15] { if let o = await F.observe(s, box, frame: k, fixture: uf, asset: a, expectFrame: k) { obs.append("\(o.id)#\(o.frame)") } }
            report.check("K5.exactFrames", obs.count == 2 && obs.allSatisfy { $0.hasPrefix("\(uf.sourceID)#") }, obs.joined(separator: " "))
        } else { report.check("K5.exactFrames", false, "fixture or asset missing") }
        s.seek(to: 0); _ = await LaneSelfTest.waitUntil(5) { s.player.currentTime() == .zero }
        s.play(); try? await Task.sleep(nanoseconds: 700_000_000)
        report.check("K5.playback", s.isPlaying && s.playhead >= 10, "playhead \(s.playhead)")
        // K6: confirmed discard while playing (product discard path), then a repeated release (idempotence)
        box.output = nil; s.itemCreatedHookForTest = nil
        let r2 = Refs(s)
        var discarded = false
        s.discardWithoutPromptForTest { discarded = true }
        _ = await LaneSelfTest.waitUntil(10) { discarded }
        let rel2 = await LaneSelfTest.waitUntil(8) { r2.allReleased }
        report.check("K6.discardReleases", discarded && !s.isPlaying && s.player.currentItem == nil && rel2 && s.previewDisposalsForTest == 1, r2.text + " disposals \(s.previewDisposalsForTest)")
        let g = s.generation
        s.releasePreviewForDisposal()
        report.check("K6.idempotent", s.player.currentItem == nil && !s.isPlaying && s.previewDisposalsForTest == 2 && s.generation == g + 1, "generation \(g) -> \(s.generation)")
        report.check("K6.noTerminationRequested", terminationRequested == 0, "count \(terminationRequested)")
        report.note("K4.oldRefsAtEnd", r1.text)   // attempt 2: whether the K4 item is released later (after reopen and discard)
        EditTrace.enabled = false
        report.finish()
    }
}
#endif
