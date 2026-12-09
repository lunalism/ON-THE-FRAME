#if DEBUG
import AppKit
import AVFoundation
import CoreMedia
import CoreVideo
import CryptoKit
import Darwin
import Foundation
import OnTheFrameEngine

/// Task 253 (owner approval 2026-12-09: export integration readiness). DEBUG-only app self-tests, task-owned sessions only.
/// A7C (`-OTFT253A7C`, with `-OTFProductionPreviewP1`): consecutive supersession at the P1 selection stage. Generation A (ripple delete)
/// and generation B (scale change of the clip now at the playhead) are each held after `SharedFramePreview.select` returned; the final
/// authoritative state C (two undos) is installed while both wait; A and B then reach the real `guard g == self.generation`. The task 252
/// harness defect (undo/redo raising the generation twice, so the held key never rebuilt) is avoided by holding the first generation of
/// a short range that actually reaches the selection stage after each edit. Checks: both branch entries, exactly one terminal per
/// generation, no install or state change after the late arrivals, released compositions, the final frame and its planes hash equal to
/// the pre-edit baseline (no A or B content), and recovery playback.
/// LIFE (`-OTFT253Life`): lifecycle beyond the reader/player cases: idle, after playback and seeks, after a completed Export, after a
/// cancelled Export, superseded-item release after an edit, and the product discard path with playback running, followed by an explicit
/// test detach. Release is observed with weak references before process exit; termination alone is not counted as release.
@MainActor
enum T253SelfTest {
    typealias Check = LaneSelfTest.Check
    typealias F = T252FinalSelfTest
    typealias Fixture = ColorFidelitySelfTest.Fixture

    @MainActor final class Report {
        let folder: URL, name: String
        var checks: [Check] = [], evidence: [String: String] = [:]
        init(folder: URL, name: String) { self.folder = folder; self.name = name }
        func check(_ n: String, _ pass: Bool, _ detail: String = "") { checks.append(Check(name: n, pass: pass, detail: detail)) }
        func note(_ key: String, _ value: String) { evidence[key] = value }
        func save() {
            let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let d = try? enc.encode(checks) { try? d.write(to: folder.appendingPathComponent("t253-\(name)-result.json")) }
            if let d = try? enc.encode(evidence) { try? d.write(to: folder.appendingPathComponent("t253-\(name)-evidence.json")) }
        }
        func finish() {
            save()
            let s = ProjectStore.shared
            s.itemCreatedHookForTest = nil
            s.selectionReturnedHookForTest = nil
            s.staleSelectionDroppedHookForTest = nil
            s.testSelectionDelay = [:]
            s.exportOptions = ExportService.Options()
            EditTrace.enabled = false
            s.discardConfirmedForTest()
            NSApp.terminate(nil)
        }
    }
    final class WeakRef { weak var object: AnyObject?; init(_ o: AnyObject?) { object = o } }
    final class TempBox: @unchecked Sendable {   // guarded by the lock
        private let lock = NSLock(); private var u: [URL] = []
        func add(_ x: URL) { lock.lock(); u.append(x); lock.unlock() }
        func all() -> [URL] { lock.lock(); defer { lock.unlock() }; return u }
    }
    static func footprintMiB() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
        return kr == KERN_SUCCESS ? (Double(info.phys_footprint) / 1_048_576 * 10).rounded() / 10 : -1
    }

    // MARK: A7 consecutive supersession

    static func runA7Consecutive(folder: URL) async {
        let s = ProjectStore.shared, report = Report(folder: folder, name: "a7c"), box = F.Box()
        F.attachHook(s, box)
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil && s.previewHost?.window != nil }
        if let w = s.editorWindow { NSApp.activate(); w.makeKeyAndOrderFront(nil) }
        report.check("setup.p1On", ProjectStore.productionPreviewP1Enabled, "P1 selection stage exists only with -OTFProductionPreviewP1")
        let fx = F.loadFixtures(folder, F.Report(folder: folder, name: "unused"))
        let assets = await F.importAll(s, folder, ["T251-USD.mp4", "SD709.mp4"])
        guard let ua = assets["T251-USD.mp4"], let va = assets["SD709.mp4"], let uf = fx["T251-USD.mp4"], fx["SD709.mp4"] != nil else {
            report.check("setup.import", false, "assets \(assets.keys.sorted()) fixtures \(fx.keys.sorted())"); report.finish(); return
        }
        report.check("setup.import", true, "\(ua.name) \(ua.frameCount) frames, \(va.name) \(va.frameCount) frames")
        EditTrace.enabled = true
        s.addToTimeline(ua.id); s.addToTimeline(va.id)   // USD[0,30) then SD709[30,60)
        let ready0 = await LaneSelfTest.waitUntil(20) { s.appliedGeneration == s.generation && s.player.currentItem?.status == .readyToPlay }
        guard ready0, let usdClip = s.timeline.clips.first(where: { $0.mediaID == ua.id })?.id,
              let sdClip = s.timeline.clips.first(where: { $0.mediaID == va.id })?.id else {
            report.check("setup.timeline", false, "ready \(ready0) clips \(s.timeline.clips.count)"); report.finish(); return
        }
        let k = 15
        _ = await F.observe(s, box, frame: k - 1, fixture: uf, asset: ua, expectFrame: k - 1)
        let base = await F.observe(s, box, frame: k, fixture: uf, asset: ua, expectFrame: k)
        report.check("baseline.frame", base != nil, base.map { "id \($0.id) frame \($0.frame) shown \($0.shown) hash \($0.hash.prefix(16))" } ?? "no exact frame")

        var returned: [Int] = [], dropped: [Int] = [], dropOrder: [String] = [], dropMs: [Int] = [], weakRefs: [Int: [WeakRef]] = [:]
        let t0 = Date()
        s.selectionReturnedHookForTest = { g in returned.append(g) }
        s.staleSelectionDroppedHookForTest = { g, objs in
            dropped.append(g); weakRefs[g] = objs.map { WeakRef($0) }
            let ms = Int(Date().timeIntervalSince(t0) * 1000)
            dropOrder.append("g\(g)@\(ms)ms"); dropMs.append(ms)
        }
        let traceStart = EditTrace.count
        /// One edit whose first generation reaching the selection stage (within the next five) is held; returns that generation.
        func held(_ label: String, delayNs: UInt64, _ op: @MainActor () -> Void) async -> Int? {
            let before = returned.count
            op()
            let g0 = s.generation
            for x in g0...(g0 + 4) { s.testSelectionDelay[x] = delayNs }
            let ok = await LaneSelfTest.waitUntil(10) { returned.dropFirst(before).contains { (g0...(g0 + 4)).contains($0) } }
            let g = returned.dropFirst(before).first { (g0...(g0 + 4)).contains($0) }
            s.testSelectionDelay = [:]
            report.note("held.\(label)", "generation after op \(g0), held \(String(describing: g)) delay \(delayNs / 1_000_000) ms at \(Int(Date().timeIntervalSince(t0) * 1000)) ms, returned \(ok)")
            return g
        }
        s.seek(to: k)
        _ = await LaneSelfTest.waitUntil(5) { s.player.currentTime() == CMTime(value: CMTimeValue(k), timescale: 30) }
        let gA = await held("A.rippleDelete", delayNs: 1_600_000_000) { s.selection = usdClip; s.deleteSelection(ripple: true) }
        let gB = await held("B.scale", delayNs: 1_000_000_000) { s.setTransform(sdClip, ClipTransform(scale: 1.8, x: 0, y: 0)) }
        s.undo(); s.undo()   // C: authoritative final state = original timeline (USD at the playhead, no transform)
        report.note("C.issuedAtMs", "\(Int(Date().timeIntervalSince(t0) * 1000))")
        let staleGens = [gA, gB].compactMap { $0 }
        report.check("held.both", gA != nil && gB != nil && gA != gB, "A \(String(describing: gA)) B \(String(describing: gB))")
        let ready = await LaneSelfTest.waitUntil(20) { s.appliedGeneration == s.generation && s.player.currentItem?.status == .readyToPlay }
        let gFinal = s.generation
        let installedAtMs = Int(Date().timeIntervalSince(t0) * 1000)
        let item = s.player.currentItem, replacements = s.itemReplacements, path = s.installedPreviewRenderPath
        let arrived = await LaneSelfTest.waitUntil(10) { staleGens.allSatisfy { dropped.contains($0) } }
        try? await Task.sleep(nanoseconds: 300_000_000)
        report.note("finalInstalledAtMs", "\(installedAtMs) gen \(gFinal)")
        report.note("lateArrivals", dropOrder.joined(separator: " "))
        report.check("final.installed", ready && path?.generation == gFinal, "final \(gFinal) path \(String(describing: path?.generation)) \(String(describing: path?.path))")
        report.check("final.timelineRestored", s.timeline.clips.count == 2 && s.timeline.clips.allSatisfy { $0.transform == nil }, "clips \(s.timeline.clips.count)")
        report.check("stale.bothDroppedAfterFinal", arrived && staleGens.count == 2, "stale \(staleGens) dropped \(dropped) order \(dropOrder)")
        report.check("stale.arrivedAfterFinalInstall", dropMs.count >= 2 && dropMs.allSatisfy { $0 >= installedAtMs - 50 },
                     "installed \(installedAtMs) ms, arrivals \(dropOrder)")
        report.check("noMutationAfterLateArrivals", s.player.currentItem === item && s.itemReplacements == replacements
                     && s.installedPreviewRenderPath == path && s.generation == gFinal && s.appliedGeneration == gFinal,
                     "item same \(s.player.currentItem === item) replacements \(replacements)->\(s.itemReplacements) applied \(s.appliedGeneration)")
        let released = await LaneSelfTest.waitUntil(5) { staleGens.allSatisfy { g in (weakRefs[g] ?? []).allSatisfy { $0.object == nil } } }
        report.check("stale.compositionsReleased", released && staleGens.allSatisfy { weakRefs[$0] != nil },
                     staleGens.map { g in "g\(g): \((weakRefs[g] ?? []).map { $0.object == nil ? "released" : "alive" })" }.joined(separator: " "))
        _ = await F.observe(s, box, frame: k - 1, fixture: uf, asset: ua, expectFrame: k - 1)
        let o = await F.observe(s, box, frame: k, fixture: uf, asset: ua, expectFrame: k)
        report.check("final.frameIdentity", o != nil, o.map { "id \($0.id) frame \($0.frame) rejected \($0.rejected)" } ?? "no exact USD frame 15")
        report.check("final.planesEqualBaseline", o != nil && base != nil && o?.hash == base?.hash, "baseline \(base?.hash.prefix(16) ?? "-") final \(o?.hash.prefix(16) ?? "-")")
        let ev = Array(EditTrace.events.dropFirst(traceStart))
        var terminals: [Int: [String]] = [:]
        for e in ev where ["rebuild.install", "rebuild.discard", "rebuild.failure"].contains(e.kind) {
            if let g = e.g { terminals[g, default: []].append(e.kind == "rebuild.discard" ? "discard(\(e.detail.split(separator: " ").first ?? ""))" : e.kind) }
        }
        report.check("trace.complete", EditTrace.dropped == 0, "dropped \(EditTrace.dropped)")
        report.check("exactlyOnce.allGenerations", !terminals.isEmpty && terminals.values.allSatisfy { $0.count == 1 },
                     terminals.keys.sorted().map { "g\($0)=\(terminals[$0]!)" }.joined(separator: " "))
        report.check("branch.p1SelectionDiscard.A", gA.map { terminals[$0] == ["discard(stage=p1Selection)"] && dropped.contains($0) } ?? false, "A \(String(describing: gA))")
        report.check("branch.p1SelectionDiscard.B", gB.map { terminals[$0] == ["discard(stage=p1Selection)"] && dropped.contains($0) } ?? false, "B \(String(describing: gB))")
        report.check("branch.noInstallForSuperseded", staleGens.allSatisfy { !(terminals[$0] ?? []).contains("rebuild.install") })
        report.check("final.installedOnce", terminals[gFinal] == ["rebuild.install"], "g\(gFinal)=\(terminals[gFinal] ?? [])")
        report.note("selectionReturned", "\(returned)")
        report.note("terminalOrder", ev.filter { ["rebuild.install", "rebuild.discard"].contains($0.kind) }.map { "\($0.kind.replacingOccurrences(of: "rebuild.", with: ""))#g\($0.g ?? -1)" }.joined(separator: " "))
        // Recovery: real-time playback from frame 0 (USD at 0..29).
        s.seek(to: 0)
        _ = await LaneSelfTest.waitUntil(5) { s.player.currentTime() == .zero && s.appliedGeneration == s.generation }
        s.play()
        var seen: [(Int, Int, Int)] = []
        let end = Date().addingTimeInterval(0.7)
        while Date() < end {
            if let out = box.output, let it = s.player.currentItem {
                var shown = CMTime.invalid
                let t = it.currentTime()
                if out.hasNewPixelBuffer(forItemTime: t), let pb = out.copyPixelBuffer(forItemTime: t, itemTimeForDisplay: &shown), let p = CompositorPilotSelfTest.planes(pb) {
                    let b = ColorFidelitySelfTest.readBits(p, uf, ColorFidelitySelfTest.mapping(ua))
                    seen.append((shown.isNumeric ? Int((shown.seconds * 30).rounded()) : -1, b.id, b.frame))
                }
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        s.pause()
        let good = seen.filter { $0.1 == uf.sourceID && $0.2 == $0.0 }
        report.check("recovery.playback", seen.count >= 10 && good.count == seen.count, "buffers \(seen.count) matching \(good.count)")
        report.finish()
    }

    // MARK: lifecycle

    static func runLifecycle(folder: URL) async {
        let s = ProjectStore.shared, report = Report(folder: folder, name: "life")
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil }
        if let w = s.editorWindow { NSApp.activate(); w.makeKeyAndOrderFront(nil) }
        report.check("L1.idle.noItem", s.player.currentItem == nil, "item \(String(describing: s.player.currentItem))")
        report.note("L1.footprintMiB", "\(footprintMiB())")
        let assets = await F.importAll(s, folder, ["T251-USD.mp4", "SD709.mp4"])
        guard let ua = assets["T251-USD.mp4"], let va = assets["SD709.mp4"] else { report.check("setup.import", false); report.finish(); return }
        for _ in 0..<5 { s.addToTimeline(ua.id); s.addToTimeline(va.id) }   // 300 frames (10 s): long enough to cancel an Export
        let ready = await LaneSelfTest.waitUntil(30) { s.appliedGeneration == s.generation && s.player.currentItem?.status == .readyToPlay }
        report.check("setup.timeline", ready && s.timeline.durationFrames == 300, "frames \(s.timeline.durationFrames)")
        // L2: playback and seeks
        s.play(); try? await Task.sleep(nanoseconds: 1_000_000_000); s.pause()
        for f in [250, 10, 140, 31, 299, 0, 77, 200, 5, 160, 60, 15] { s.seek(to: f); try? await Task.sleep(nanoseconds: 40_000_000) }
        _ = await LaneSelfTest.waitUntil(5) { s.player.currentTime() == CMTime(value: 15, timescale: 30) }
        let item1 = WeakRef(s.player.currentItem), comp1 = WeakRef(s.player.currentItem?.customVideoCompositor as AnyObject?)
        let vc1 = WeakRef(s.player.currentItem?.videoComposition)
        report.check("L2.playSeek.itemAndCompositor", item1.object != nil && comp1.object != nil,
                     "compositor \(comp1.object.map { String(describing: type(of: $0)) } ?? "nil") path \(String(describing: s.installedPreviewRenderPath?.path))")
        report.note("L2.footprintMiB", "\(footprintMiB())")
        let outDir = folder.appendingPathComponent("out"); try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        let temps = TempBox()
        s.exportOptions = ExportService.Options(onTempDirectory: { u in temps.add(u) })
        // L3: completed Export
        let dDone = outDir.appendingPathComponent("L3-complete.mp4")
        s.startExport(.fromSavePanel(dDone))
        let doneOK = await LaneSelfTest.waitUntil(120) { s.exportPhase == .idle && s.alerts.isShowing }
        let tempsAfterDone = temps.all()
        report.check("L3.export.completed", doneOK && FileManager.default.fileExists(atPath: dDone.path) && s.alert?.title == "내보내기 완료",
                     "alert \(s.alert?.title ?? "-")")
        report.check("L3.export.tempRemoved", !tempsAfterDone.isEmpty && tempsAfterDone.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) },
                     tempsAfterDone.map(\.lastPathComponent).joined(separator: ","))
        if s.alerts.isShowing { s.alerts.pressButton(1) }
        _ = await LaneSelfTest.waitUntil(5) { !s.alerts.isShowing }
        report.note("L3.footprintMiB", "\(footprintMiB())")
        // L4: cancelled Export
        let dCancel = outDir.appendingPathComponent("L4-cancel.mp4")
        let nTemps = temps.all().count
        s.startExport(.fromSavePanel(dCancel))
        let running = await LaneSelfTest.waitUntil(30) { if case .running(let p) = s.exportPhase { return p > 0.05 } else { return false } }
        s.cancelExport()
        let idle = await LaneSelfTest.waitUntil(30) { s.exportPhase == .idle }
        try? await Task.sleep(nanoseconds: 300_000_000)
        let newTemps = Array(temps.all().dropFirst(nTemps))
        report.check("L4.export.cancelled", running && idle && !FileManager.default.fileExists(atPath: dCancel.path) && (s.statusMessage ?? "").contains("취소"),
                     "running \(running) idle \(idle) status \(s.statusMessage ?? "-")")
        report.check("L4.export.tempRemoved", !newTemps.isEmpty && newTemps.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) }, newTemps.map(\.lastPathComponent).joined(separator: ","))
        report.check("L4.noAlert", !s.alerts.isShowing, "alert \(s.alert?.title ?? "-")")
        report.note("L4.footprintMiB", "\(footprintMiB())")
        // L5: an edit replaces the item; the superseded item, its compositor and composition are released
        if let c = s.timeline.clips.last?.id { s.selection = c; s.deleteSelection(ripple: true) }
        let rebuilt = await LaneSelfTest.waitUntil(20) { s.appliedGeneration == s.generation && s.player.currentItem != nil && s.player.currentItem !== item1.object }
        let rel1 = await LaneSelfTest.waitUntil(8) { item1.object == nil && comp1.object == nil && vc1.object == nil }
        report.check("L5.superseded.released", rebuilt && rel1, "item \(item1.object == nil ? "released" : "alive") compositor \(comp1.object == nil ? "released" : "alive") composition \(vc1.object == nil ? "released" : "alive")")
        // L6: product discard path while playing, then explicit test detach
        let item2 = WeakRef(s.player.currentItem), comp2 = WeakRef(s.player.currentItem?.customVideoCompositor as AnyObject?)
        s.play(); try? await Task.sleep(nanoseconds: 300_000_000)
        var discarded = false
        s.discardWithoutPromptForTest { discarded = true }
        _ = await LaneSelfTest.waitUntil(10) { discarded }
        report.check("L6.discard.completed", discarded && s.exportPhase == .idle, "export \(s.exportPhase)")
        report.note("L6.afterDiscard", "item attached \(s.player.currentItem != nil) playing \(s.isPlaying) (product discard path does not detach the preview item)")
        s.pause()
        s.player.replaceCurrentItem(with: nil)   // test action: detach before exit to observe release
        let rel2 = await LaneSelfTest.waitUntil(8) { item2.object == nil && comp2.object == nil }
        report.check("L6.detach.released", comp2.object == nil && item2.object == nil, "item \(item2.object == nil ? "released" : "alive") compositor \(comp2.object == nil ? "released" : "alive") waited \(rel2)")
        report.note("L6.footprintMiB", "\(footprintMiB())")
        report.note("timelineFrames", "\(s.timeline.durationFrames)")
        report.finish()
    }
}
#endif
