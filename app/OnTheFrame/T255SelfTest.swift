#if DEBUG
import AppKit
import AVFoundation
import CoreMedia
import CryptoKit
import Foundation
import OnTheFrameEngine

/// Task 255 (owner approval 2026-12-09): project-switch Preview resource release (`-OTFT255Switch`).
/// Task 254 keep-2 saw the previous item, compositor and composition alive after a product new-project switch. That harness kept the item in a
/// strong local (`item1`) for the rest of the run. This suite holds NO strong reference to any player item, compositor or composition:
/// identity is compared through weak references only, so a retained object here is retained by the application or the frameworks.
/// Steps (all through product entry points; prompts answered with the DEBUG alert buttons 0 저장 / 1 취소 / 2 저장 안 함):
///  S1 confirmed switch from a dirty project (new project → 저장 안 함) · S2 cancelled switch (→ 취소) keeps item and project ·
///  S3 switch while playing with a pending seek (open B over clean A) · S4 obsolete P1 selection still held when the project switches
///  (only with -OTFProductionPreviewP1) · S5 repeated A/B switching with exact source frames · S6 reopen A and play ·
///  S7 a switch request during an Export is refused by the existing policy and the Export completes.
@MainActor
enum T255SelfTest {
    typealias F = T252FinalSelfTest
    typealias W = T253SelfTest.WeakRef
    typealias Report = T254SelfTest.Report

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

    static func ready(_ s: ProjectStore, _ seconds: Double = 30) async -> Bool {
        await LaneSelfTest.waitUntil(seconds) { s.appliedGeneration == s.generation && s.player.currentItem?.status == .readyToPlay }
    }
    static func answer(_ s: ProjectStore, _ button: Int) async -> Bool {
        let shown = await LaneSelfTest.waitUntil(5) { s.alerts.isShowing }
        if shown { s.alerts.pressButton(button); _ = await LaneSelfTest.waitUntil(5) { !s.alerts.isShowing } }
        return shown
    }
    /// Exact source frames 14 and 15 of the project's first clip (fixture reference251), then playback advances.
    static func exactAndPlay(_ s: ProjectStore, _ box: F.Box, _ fx: [String: F.Fixture], file: String) async -> (ok: Bool, text: String) {
        guard let f = fx[file], let a = s.assets.first(where: { $0.url.lastPathComponent == file }) else { return (false, "fixture or asset missing \(file)") }
        var obs: [String] = []
        for k in [14, 15] { if let o = await F.observe(s, box, frame: k, fixture: f, asset: a, expectFrame: k) { obs.append("\(o.id)#\(o.frame)") } }
        s.seek(to: 0); _ = await LaneSelfTest.waitUntil(5) { s.player.currentTime() == .zero }
        s.play(); try? await Task.sleep(nanoseconds: 600_000_000)
        let ph = s.playhead; s.pause()
        let ok = obs == ["\(f.sourceID)#14", "\(f.sourceID)#15"] && ph >= 8
        return (ok, "\(obs.joined(separator: " ")) playhead \(ph)")
    }
    /// Opens a saved project through the product request path (the current project is clean: no prompt) and waits until it is installed.
    static func open(_ s: ProjectStore, _ url: URL, expectFrames: Int) async -> Bool {
        _ = s.requestOpenProject(url)
        // A choice prompt here would mean the current project was unexpectedly dirty: cancel it (never save over a fixture project).
        var cancelled = false
        while await LaneSelfTest.waitUntil(1, { s.alerts.isShowing }) {
            if (s.alert?.buttons?.count ?? 1) > 1 { cancelled = true; s.alerts.pressButton(s.alert?.cancelIndex ?? 1) } else { s.alerts.pressButton(0) }
            _ = await LaneSelfTest.waitUntil(3) { !s.alerts.isShowing }
        }
        if cancelled { return false }
        let installed = await LaneSelfTest.waitUntil(30) { s.projectURL == url && s.timeline.durationFrames == expectFrames }
        let isReady = await ready(s)
        return installed && isReady
    }

    static func runSwitch(folder: URL) async {
        let s = ProjectStore.shared, report = Report(folder: folder, name: "t255-switch"), box = F.Box()
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil && s.previewHost?.window != nil }
        if let w = s.editorWindow { NSApp.activate(); w.makeKeyAndOrderFront(nil) }
        let fx = F.loadFixtures(folder, F.Report(folder: folder, name: "unused-t255"))
        report.check("setup.reference", fx["T251-USD.mp4"] != nil && fx["SD709.mp4"] != nil, "\(fx.keys.sorted())")
        F.attachHook(s, box)
        let out = folder.appendingPathComponent("out"); try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let projA = out.appendingPathComponent("t255-A.ontheframe"), projB = out.appendingPathComponent("t255-B.ontheframe")
        // Project A: USD ×5 (150 frames). Project B: SD709 ×5 (150 frames), made after a clean new project.
        var assets = await F.importAll(s, folder, ["T251-USD.mp4"])
        guard let ua = assets["T251-USD.mp4"] else { report.check("setup.importA", false); report.finish(); return }
        for _ in 0..<5 { s.addToTimeline(ua.id) }
        let readyA = await ready(s)
        report.check("setup.A", readyA && s.timeline.durationFrames == 150 && s.writeProject(to: projA) && !s.isDirty, "frames \(s.timeline.durationFrames)")
        s.requestNewProject()   // clean: no prompt
        _ = await LaneSelfTest.waitUntil(10) { s.timeline.clips.isEmpty }
        assets = await F.importAll(s, folder, ["SD709.mp4"])
        guard let va = assets["SD709.mp4"] else { report.check("setup.importB", false); report.finish(); return }
        for _ in 0..<5 { s.addToTimeline(va.id) }
        let readyB = await ready(s)
        report.check("setup.B", readyB && s.timeline.durationFrames == 150 && s.writeProject(to: projB) && !s.isDirty, "frames \(s.timeline.durationFrames)")
        let hashA = T254SelfTest.sha(projA), hashB = T254SelfTest.sha(projB)

        // S1: confirmed switch from a dirty project (B, one clip deleted) to a new project.
        if let c = s.timeline.clips.last?.id { s.selection = c; s.deleteSelection(ripple: true) }
        _ = await ready(s, 20)
        let r1 = Refs(s)
        report.check("S1.captured", r1.captured && s.isDirty, r1.text)
        s.requestNewProject()
        let p1 = await answer(s, 2)
        let switched1 = await LaneSelfTest.waitUntil(10) { s.timeline.clips.isEmpty }
        let t1 = Date()
        let rel1 = await LaneSelfTest.waitUntil(8) { r1.allReleased }
        report.check("S1.confirmedSwitchReleases", p1 && switched1 && rel1 && s.player.currentItem == nil, r1.text + " prompt \(p1) \(Int(Date().timeIntervalSince(t1) * 1000)) ms")
        report.check("S1.noDisposalCall", s.previewDisposalsForTest == 0 && !s.editorClosedByUser && s.editorWindow?.isVisible == true, "disposals \(s.previewDisposalsForTest)")

        // S2: cancelled switch keeps the item and the project.
        let okA = await open(s, projA, expectFrames: 150)
        if let c = s.timeline.clips.last?.id { s.selection = c; s.deleteSelection(ripple: true) }
        _ = await ready(s, 20)
        let r2 = Refs(s), g2 = s.generation
        s.requestNewProject()
        let p2 = await answer(s, 1)
        try? await Task.sleep(nanoseconds: 300_000_000)
        report.check("S2.cancelledSwitchKeeps", okA && p2 && s.player.currentItem === r2.item.object && r2.captured && s.projectURL == projA && s.isDirty
                     && s.timeline.durationFrames == 120 && s.generation == g2, "open \(okA) prompt \(p2) same item \(s.player.currentItem === r2.item.object) gen \(g2)->\(s.generation)")
        s.undo(); _ = await ready(s, 20)   // back to the saved content (clean, no prompt on the next switch)
        report.check("S2.undoClean", !s.isDirty && s.timeline.durationFrames == 150, "dirty \(s.isDirty)")

        // S3: switch while playing with a pending seek (A clean → open B).
        let r3 = Refs(s)
        s.play(); try? await Task.sleep(nanoseconds: 300_000_000)
        s.seek(to: 140)
        let okB = await open(s, projB, expectFrames: 150)
        let rel3 = await LaneSelfTest.waitUntil(8) { r3.allReleased }
        report.check("S3.switchWhilePlayingReleases", okB && rel3 && !s.isPlaying, r3.text + " open \(okB) playing \(s.isPlaying)")
        let e3 = await exactAndPlay(s, box, fx, file: "SD709.mp4")
        report.check("S3.newProjectFrames", e3.ok, e3.text)

        // S4: an obsolete P1 selection is still held when the project switches (B → A).
        if ProjectStore.productionPreviewP1Enabled {
            var returned: [Int] = [], dropped: [Int] = [], heldRefs: [W] = []
            s.selectionReturnedHookForTest = { g in returned.append(g) }
            s.staleSelectionDroppedHookForTest = { g, objs in dropped.append(g); heldRefs = objs.map { W($0) } }
            if let c = s.timeline.clips.first?.id { s.setTransform(c, ClipTransform(scale: 1.6, x: 0, y: 0)) }
            let g0 = s.generation
            for x in g0...(g0 + 4) { s.testSelectionDelay[x] = 1_500_000_000 }
            _ = await LaneSelfTest.waitUntil(10) { returned.contains { (g0...(g0 + 4)).contains($0) } }
            let held = returned.first { (g0...(g0 + 4)).contains($0) }
            let r4 = Refs(s), replacements = s.itemReplacements
            s.undo(); _ = await LaneSelfTest.waitUntil(10) { !s.isDirty }
            let okA4 = await open(s, projA, expectFrames: 150)
            let arrived = await LaneSelfTest.waitUntil(8) { held.map { dropped.contains($0) } ?? false }
            let rel4 = await LaneSelfTest.waitUntil(8) { r4.allReleased && heldRefs.allSatisfy { $0.object == nil } }
            report.check("S4.heldSelectionDropped", held != nil && arrived, "held \(String(describing: held)) dropped \(dropped)")
            report.check("S4.releasedAndNotReinstalled", okA4 && rel4 && !heldRefs.isEmpty && s.projectURL == projA && s.itemReplacements > replacements,
                         r4.text + " held \(heldRefs.map { $0.object == nil ? "released" : "alive" }) open \(okA4)")
            s.testSelectionDelay = [:]; s.selectionReturnedHookForTest = nil; s.staleSelectionDroppedHookForTest = nil
            let e4 = await exactAndPlay(s, box, fx, file: "T251-USD.mp4")
            report.check("S4.projectAFrames", e4.ok, e4.text)
        } else {
            report.note("S4", "skipped: needs -OTFProductionPreviewP1")
            _ = await open(s, projA, expectFrames: 150)
        }

        // S5: repeated A/B switching: every previous generation of resources is released, frames are exact.
        var s5: [String] = [], s5ok = true
        for (i, (url, file)) in [(projB, "SD709.mp4"), (projA, "T251-USD.mp4"), (projB, "SD709.mp4"), (projA, "T251-USD.mp4")].enumerated() {
            let r = Refs(s)
            let ok = await open(s, url, expectFrames: 150)
            let rel = await LaneSelfTest.waitUntil(8) { r.allReleased }
            let e = await exactAndPlay(s, box, fx, file: file)
            s5ok = s5ok && ok && rel && e.ok
            s5.append("\(i):\(url.lastPathComponent) open \(ok) prev \(rel ? "released" : r.text) \(e.text)")
        }
        report.check("S5.repeatedSwitching", s5ok, s5.joined(separator: " | "))

        // S6: reopen the previously used project A (already current; reopen through the product path) and play.
        let r6 = Refs(s)
        let ok6b = await open(s, projB, expectFrames: 150)
        let ok6a = await open(s, projA, expectFrames: 150)
        let ok6 = ok6b && ok6a
        let rel6 = await LaneSelfTest.waitUntil(8) { r6.allReleased }
        let e6 = await exactAndPlay(s, box, fx, file: "T251-USD.mp4")
        report.check("S6.reopenPlays", ok6 && rel6 && e6.ok, r6.text + " " + e6.text)

        // S7: Export ownership: a switch request during an Export is refused (existing policy) and the Export completes.
        let dest = out.appendingPathComponent("t255-export.mp4")
        s.startExport(.fromSavePanel(dest))
        let running = await LaneSelfTest.waitUntil(30) { if case .running = s.exportPhase { return true } else { return false } }
        let r7 = Refs(s)
        s.requestNewProject()
        let refused = await LaneSelfTest.waitUntil(5) { s.alerts.isShowing && s.alert?.title == "프로젝트를 바꿀 수 없습니다" }
        let stillRunning: Bool = { if case .running = s.exportPhase { return true } else { return false } }()
        if refused { s.alerts.pressButton(0); _ = await LaneSelfTest.waitUntil(5) { !s.alerts.isShowing } }
        let done = await LaneSelfTest.waitUntil(60) { s.exportPhase == .idle }
        report.check("S7.switchRefusedDuringExport", running && refused && stillRunning && s.projectURL == projA && s.player.currentItem === r7.item.object,
                     "running \(running) refused \(refused) stillRunning \(stillRunning)")
        report.check("S7.exportCompleted", done && FileManager.default.fileExists(atPath: dest.path), "exists \(FileManager.default.fileExists(atPath: dest.path))")
        report.check("project.filesUnchanged", T254SelfTest.sha(projA) == hashA && T254SelfTest.sha(projB) == hashB, "A \(hashA.prefix(12)) B \(hashB.prefix(12))")
        report.note("endState", "item \(s.player.currentItem == nil ? "nil" : "set") disposals \(s.previewDisposalsForTest) generation \(s.generation)")
        box.output = nil; s.itemCreatedHookForTest = nil
        report.finish()
    }
}
#endif
