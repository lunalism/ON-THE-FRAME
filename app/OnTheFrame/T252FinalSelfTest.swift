#if DEBUG
import AppKit
import AVFoundation
import CryptoKit
import QuartzCore
@testable import OnTheFrameEngine

/// Task 252 final verification (owner approval 2026-12-09, DEBUG only). A folder argument with sources/ and reference251.json.
///
/// `-OTFT252FinalA7Sel` (launch together with `-OTFProductionPreviewP1`): A7 Preview-selection stale-result disposal. The P1 rebuild
/// selection of generation g1 is held (ProjectStore.testSelectionDelay) after `SharedFramePreview.select` returned, a newer edit (g2) is made
/// while it waits, and g1 then reaches the real `guard g == self.generation` of the p1Selection stage. Checks: the branch entry
/// (EditTrace "rebuild.discard stage=p1Selection" + drop hook), exactly one terminal event per generation that reached the selection stage,
/// no install for a superseded generation, no item or render-path change after the late arrival, the dropped compositions released,
/// the frame at the playhead from the newest timeline (source id + frame bits), and later playback.
///
/// `-OTFT252FinalM2PF`: M2 display round trip of the app's own editor window (external display -> built-in display -> external display,
/// display ids from CGDisplayIsBuiltin, never from localized names). At each placement the same frame is observed again through the
/// item video output: seek to k-1 (exact) and then to k (exact), so every observation is a new buffer for an intended frame; a buffer is
/// accepted only when itemTimeForDisplay == k and the decoded source id and frame bits match. Records planes hash, patch values,
/// attachments, CGColorSpace name and ICC hash. This is buffer agreement only: on-screen presentation is not observed.
/// Then PF: a CADisplayLink of the preview view asks the item video output at every vsync target time for a new buffer during real-time
/// playback of a task-local copy of an existing 14 s FHD composition with frame identity cells. This observes vsync-aligned
/// output availability, not the frames the display actually scanned out.
@MainActor
enum T252FinalSelfTest {
    typealias Check = LaneSelfTest.Check
    typealias Planes = CompositorPilotSelfTest.Planes
    typealias Fixture = ColorFidelitySelfTest.Fixture

    @MainActor final class Report {
        let folder: URL, name: String
        var checks: [Check] = [], evidence: [String: String] = [:]
        init(folder: URL, name: String) { self.folder = folder; self.name = name }
        func check(_ n: String, _ pass: Bool, _ detail: String = "") { checks.append(Check(name: n, pass: pass, detail: detail)) }
        func note(_ key: String, _ value: String) { evidence[key] = value }
        func save() {
            let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let d = try? enc.encode(checks) { try? d.write(to: folder.appendingPathComponent("t252f-\(name)-result.json")) }
            if let d = try? enc.encode(evidence) { try? d.write(to: folder.appendingPathComponent("t252f-\(name)-evidence.json")) }
        }
        func finish() {
            save()
            let s = ProjectStore.shared
            s.itemCreatedHookForTest = nil
            s.selectionReturnedHookForTest = nil
            s.staleSelectionDroppedHookForTest = nil
            s.testSelectionDelay = [:]
            EditTrace.enabled = false
            s.discardConfirmedForTest()
            NSApp.terminate(nil)
        }
    }
    @MainActor final class Box { var output: AVPlayerItemVideoOutput?; var items = 0 }
    final class WeakRef { weak var object: AnyObject?; init(_ o: AnyObject) { object = o } }

    struct Obs {
        let planes: Planes, shown: Int, id: Int, frame: Int, attachments: String, colorSpace: String, hash: String, rejected: [Int]
    }

    // MARK: shared helpers

    static func attachHook(_ s: ProjectStore, _ box: Box) {
        s.itemCreatedHookForTest = { item, _ in
            let o = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            item.add(o); box.output = o; box.items += 1
        }
    }
    static func fmt(_ v: [Double]) -> String { v.map { String(format: "%.2f", $0) }.joined(separator: "/") }
    static func planesHash(_ p: Planes) -> String {
        var h = SHA256(); p.y.withUnsafeBytes { h.update(bufferPointer: $0) }; p.c.withUnsafeBytes { h.update(bufferPointer: $0) }
        return h.finalize().map { String(format: "%02x", $0) }.joined()
    }
    static func colorSpaceInfo(_ pb: CVPixelBuffer) -> String {
        guard let v = CVBufferCopyAttachment(pb, kCVImageBufferCGColorSpaceKey, nil) else { return "CGColorSpace=-" }
        guard CFGetTypeID(v) == CGColorSpace.typeID else { return "CGColorSpace=<not a CGColorSpace>" }
        let cs = unsafeBitCast(v, to: CGColorSpace.self)
        let name = cs.name.map { $0 as String } ?? "unnamed"
        let icc = cs.copyICCData().map { SHA256.hash(data: $0 as Data).map { String(format: "%02x", $0) }.joined().prefix(16) } ?? "none"
        return "CGColorSpace=\(name) icc=\(icc) model=\(cs.model.rawValue)"
    }
    static func allAttachments(_ pb: CVPixelBuffer) -> String {
        let a = (CVBufferCopyAttachments(pb, .shouldPropagate) as? [String: Any]) ?? [:]
        return a.keys.sorted().map { k in k == (kCVImageBufferCGColorSpaceKey as String) ? "\(k)=<CGColorSpace>" : "\(k)=\(a[k].map { "\($0)" } ?? "-")" }
            .joined(separator: "; ")
    }
    /// Exact observation of timeline frame k: requires itemTimeForDisplay == k, then checks source id and frame bits (`expect`).
    static func observe(_ s: ProjectStore, _ box: Box, frame k: Int, fixture: Fixture?, asset: MediaAsset?, expectFrame: Int?, timeout: Double = 4) async -> Obs? {
        s.seek(to: k)
        let want = CMTime(value: CMTimeValue(k), timescale: 30)
        _ = await LaneSelfTest.waitUntil(5) { s.player.currentTime() == want && !s.isPlaying && s.appliedGeneration == s.generation }
        var rejected: [Int] = []
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            var shown = CMTime.invalid
            if let o = box.output, let pb = o.copyPixelBuffer(forItemTime: want, itemTimeForDisplay: &shown) {
                let sf = shown.isNumeric ? Int((shown.seconds * 30).rounded()) : -1
                if sf == k, let p = CompositorPilotSelfTest.planes(pb) {
                    var id = -1, fr = -1
                    if let f = fixture, let a = asset { (id, fr) = ColorFidelitySelfTest.readBits(p, f, ColorFidelitySelfTest.mapping(a)) }
                    let identityOK = fixture == nil || (id == fixture!.sourceID && fr == expectFrame)
                    if identityOK {
                        return Obs(planes: p, shown: sf, id: id, frame: fr, attachments: allAttachments(pb), colorSpace: colorSpaceInfo(pb),
                                   hash: planesHash(p), rejected: rejected)
                    }
                    rejected.append(1_000_000 + id * 1000 + fr)   // right time, wrong content (recorded, never accepted)
                } else { rejected.append(sf) }
            }
            try? await Task.sleep(nanoseconds: 15_000_000)
        }
        return nil
    }
    static func loadFixtures(_ folder: URL, _ report: Report) -> [String: Fixture] {
        do {
            let all = try ColorFidelitySelfTest.loadReference(folder.appendingPathComponent("reference251.json"))
            return Dictionary(uniqueKeysWithValues: all.map { ($0.file, $0) })
        } catch { report.check("setup.reference", false, "\(error)"); return [:] }
    }
    static func importAll(_ s: ProjectStore, _ folder: URL, _ files: [String]) async -> [String: MediaAsset] {
        let src = folder.appendingPathComponent("sources")
        s.importFiles(files.map { src.appendingPathComponent($0) })
        _ = await LaneSelfTest.waitUntil(120) { s.importing == 0 && s.assets.count >= files.count }
        var out: [String: MediaAsset] = [:]
        for f in files { if let a = s.assets.first(where: { $0.url.lastPathComponent == f }) { out[f] = a } }
        return out
    }

    // MARK: A7 selection-layer stale disposal

    static func runA7Selection(folder: URL) async {
        let s = ProjectStore.shared, report = Report(folder: folder, name: "a7sel"), box = Box()
        attachHook(s, box)
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil && s.previewHost?.window != nil }
        if let w = s.editorWindow { NSApp.activate(); w.makeKeyAndOrderFront(nil) }
        report.check("setup.p1On", ProjectStore.productionPreviewP1Enabled, "P1 selection stage exists only with -OTFProductionPreviewP1")
        let fx = loadFixtures(folder, report)
        let assets = await importAll(s, folder, ["T251-USD.mp4", "SD709.mp4"])
        guard let ua = assets["T251-USD.mp4"], let va = assets["SD709.mp4"], let uf = fx["T251-USD.mp4"], let vf = fx["SD709.mp4"] else {
            report.check("setup.import", false, "assets \(assets.keys.sorted()) fixtures \(fx.keys.sorted())"); report.finish(); return
        }
        report.check("setup.import", true, "\(ua.name) \(ua.frameCount) frames, \(va.name) \(va.frameCount) frames")
        EditTrace.enabled = true
        s.addToTimeline(ua.id); s.addToTimeline(va.id)   // USD[0,30) then SD709[30,60)
        let ready0 = await LaneSelfTest.waitUntil(20) { s.appliedGeneration == s.generation && s.player.currentItem?.status == .readyToPlay }
        guard ready0, let usdClip = s.timeline.clips.first(where: { $0.mediaID == ua.id })?.id else {
            report.check("setup.timeline", false, "ready \(ready0) clips \(s.timeline.clips.count)"); report.finish(); return
        }
        let k = 15
        _ = await observe(s, box, frame: k - 1, fixture: uf, asset: ua, expectFrame: k - 1)
        let base = await observe(s, box, frame: k, fixture: uf, asset: ua, expectFrame: k)
        report.check("baseline.frame", base != nil, base.map { "id \($0.id) frame \($0.frame) shown \($0.shown) rejected \($0.rejected)" } ?? "no exact frame")
        report.note("baseline.path", String(describing: s.installedPreviewRenderPath?.path))

        var returned: [Int] = [], dropped: [Int] = [], weakRefs: [Int: [WeakRef]] = [:]
        s.selectionReturnedHookForTest = { g in returned.append(g) }
        s.staleSelectionDroppedHookForTest = { g, objs in dropped.append(g); weakRefs[g] = objs.map { WeakRef($0) } }
        let stale0 = s.staleRebuildsDropped, traceStart = EditTrace.count

        /// One edit whose rebuild is held after selection; returns its generation once its selection returned (nil: never returned).
        func heldEdit(_ label: String, delayNs: UInt64, _ op: @MainActor () -> Void) async -> Int? {
            op()
            let g = s.generation
            s.testSelectionDelay[g] = delayNs   // set in the same main-actor turn: the rebuild task cannot have reached its selection yet
            let ok = await LaneSelfTest.waitUntil(10) { returned.contains(g) }
            report.note("held.\(label)", "generation \(g) delay \(delayNs / 1_000_000) ms selectionReturned \(ok)")
            return ok ? g : nil
        }
        func settle(_ label: String, expectAsset a: MediaAsset, fixture f: Fixture, staleGens: [Int]) async {
            let ready = await LaneSelfTest.waitUntil(20) { s.appliedGeneration == s.generation && s.player.currentItem?.status == .readyToPlay }
            let gFinal = s.generation
            let item = s.player.currentItem, replacements = s.itemReplacements, path = s.installedPreviewRenderPath
            let arrived = await LaneSelfTest.waitUntil(10) { staleGens.allSatisfy { dropped.contains($0) } }
            try? await Task.sleep(nanoseconds: 300_000_000)   // let any (wrong) late install happen before the post-arrival checks
            report.check("\(label).finalInstalled", ready && path?.generation == gFinal, "final generation \(gFinal) path record \(String(describing: path?.generation)) \(String(describing: path?.path))")
            report.check("\(label).staleDropped", arrived, "stale \(staleGens) dropped \(dropped)")
            report.check("\(label).noMutationAfterLateArrival", s.player.currentItem === item && s.itemReplacements == replacements
                         && s.installedPreviewRenderPath == path && s.generation == gFinal && s.appliedGeneration == gFinal,
                         "item same \(s.player.currentItem === item) replacements \(replacements)->\(s.itemReplacements) applied \(s.appliedGeneration)")
            let released = await LaneSelfTest.waitUntil(5) { staleGens.allSatisfy { g in (weakRefs[g] ?? []).allSatisfy { $0.object == nil } } }
            report.check("\(label).staleCompositionsReleased", released && staleGens.allSatisfy { weakRefs[$0] != nil },
                         staleGens.map { g in "g\(g): \((weakRefs[g] ?? []).map { $0.object == nil ? "released" : "alive" })" }.joined(separator: " "))
            _ = await observe(s, box, frame: k - 1, fixture: f, asset: a, expectFrame: k - 1)
            let o = await observe(s, box, frame: k, fixture: f, asset: a, expectFrame: k)
            report.check("\(label).frameFromNewestTimeline", o != nil, o.map { "id \($0.id) frame \($0.frame) (want \(f.sourceID) \(k)) rejected \($0.rejected)" } ?? "no exact frame with id \(f.sourceID)")
        }

        // Burst 1: ripple delete (held, superseded) then undo (newest: USD at the playhead).
        s.seek(to: k)
        let g1 = await heldEdit("b1.delete", delayNs: 900_000_000) { s.selection = usdClip; s.deleteSelection(ripple: true) }
        s.undo()
        await settle("b1", expectAsset: ua, fixture: uf, staleGens: g1.map { [$0] } ?? [])
        if g1 == nil { report.check("b1.held", false, "selection of the held generation never returned") }

        // Burst 2: two held generations (redo, undo), newest redo (SD709 at the playhead).
        let g3 = await heldEdit("b2.redo", delayNs: 1_400_000_000) { s.redo() }
        let g4 = await heldEdit("b2.undo", delayNs: 500_000_000) { s.undo() }
        s.redo()
        await settle("b2", expectAsset: va, fixture: vf, staleGens: [g3, g4].compactMap { $0 })
        if g3 == nil || g4 == nil { report.check("b2.held", false, "held generations \(String(describing: g3)) \(String(describing: g4))") }
        s.testSelectionDelay = [:]

        // Per-generation terminal accounting from the trace (install / discard / failure).
        let ev = Array(EditTrace.events.dropFirst(traceStart))
        var terminals: [Int: [String]] = [:]
        for e in ev where ["rebuild.install", "rebuild.discard", "rebuild.failure"].contains(e.kind) {
            if let g = e.g { terminals[g, default: []].append(e.kind == "rebuild.discard" ? "discard(\(e.detail.split(separator: " ").first ?? ""))" : e.kind) }
        }
        let forced = [g1, g3, g4].compactMap { $0 }
        let reached = Set(returned)
        report.check("trace.complete", EditTrace.dropped == 0, "dropped events \(EditTrace.dropped)")
        report.check("exactlyOnce.selectionStage", reached.allSatisfy { terminals[$0]?.count == 1 },
                     reached.sorted().map { "g\($0)=\(terminals[$0] ?? [])" }.joined(separator: " "))
        report.check("exactlyOnce.allGenerations", terminals.values.allSatisfy { $0.count == 1 }, terminals.keys.sorted().map { "g\($0)=\(terminals[$0]!)" }.joined(separator: " "))
        report.check("branch.p1SelectionDiscard", !forced.isEmpty && forced.allSatisfy { terminals[$0] == ["discard(stage=p1Selection)"] && dropped.contains($0) },
                     "forced \(forced) hook drops \(dropped)")
        report.check("branch.noInstallForSuperseded", forced.allSatisfy { !(terminals[$0] ?? []).contains("rebuild.install") })
        report.note("staleRebuildsDroppedDelta", "\(s.staleRebuildsDropped - stale0)")
        report.note("selectionReturned", "\(returned)")
        let order = ev.filter { ["rebuild.install", "rebuild.discard"].contains($0.kind) }.map { "\($0.kind.replacingOccurrences(of: "rebuild.", with: ""))#g\($0.g ?? -1)" }
        report.note("terminalOrder", order.joined(separator: " "))

        // Recovery: real-time playback from frame 0 of the newest timeline (SD709 at 0).
        s.seek(to: 0)
        _ = await LaneSelfTest.waitUntil(5) { s.player.currentTime() == .zero && s.appliedGeneration == s.generation }
        s.play()
        var seen: [(Int, Int, Int)] = []
        let end = Date().addingTimeInterval(0.7)   // timeline is 30 frames (1.0 s): stay inside it
        while Date() < end {
            if let o = box.output, let it = s.player.currentItem {
                var shown = CMTime.invalid
                let t = it.currentTime()
                if o.hasNewPixelBuffer(forItemTime: t), let pb = o.copyPixelBuffer(forItemTime: t, itemTimeForDisplay: &shown), let p = CompositorPilotSelfTest.planes(pb) {
                    let b = ColorFidelitySelfTest.readBits(p, vf, ColorFidelitySelfTest.mapping(va))
                    seen.append((shown.isNumeric ? Int((shown.seconds * 30).rounded()) : -1, b.id, b.frame))
                }
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        s.pause()
        let good = seen.filter { $0.1 == vf.sourceID && $0.2 == $0.0 }
        report.check("recovery.playback", Set(good.map { $0.0 }).count >= 8 && good.count == seen.count,
                     "buffers \(seen.count) identity-matched \(good.count) distinct frames \(Set(good.map { $0.0 }).count) first \(seen.prefix(3).map { "\($0)" })")
        report.finish()
    }

    // MARK: M2 display round trip + PF

    static func displayID(_ sc: NSScreen) -> CGDirectDisplayID {
        (sc.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }
    static func screenInfo(_ sc: NSScreen?) -> String {
        guard let sc else { return "screen nil" }
        let id = displayID(sc)
        let builtin: Bool = CGDisplayIsBuiltin(id) != 0
        let cs: String = sc.colorSpace?.localizedName ?? "nil"
        var parts: [String] = ["id \(id)", "builtin \(builtin)", "name \(sc.localizedName)", "scale \(sc.backingScaleFactor)", "maxFPS \(sc.maximumFramesPerSecond)"]
        parts.append("edrCurrent \(sc.maximumExtendedDynamicRangeColorComponentValue)")
        parts.append("edrPotential \(sc.maximumPotentialExtendedDynamicRangeColorComponentValue)")
        parts.append("colorSpace \(cs)"); parts.append("frame \(NSStringFromRect(sc.frame))")
        return parts.joined(separator: " ")
    }
    static func move(_ w: NSWindow, to sc: NSScreen) async -> Bool {
        let vf = sc.visibleFrame
        let size = NSSize(width: min(w.frame.width, vf.width - 40), height: min(w.frame.height, vf.height - 40))
        w.setFrame(NSRect(x: vf.midX - size.width / 2, y: vf.midY - size.height / 2, width: size.width, height: size.height), display: true)
        let target = displayID(sc)
        return await LaneSelfTest.waitUntil(5) { w.screen.map { displayID($0) } == target }
    }
    static func layerInfo(_ s: ProjectStore) -> String {
        guard let h = s.previewHost else { return "previewHost nil" }
        let l = h.playerLayer
        let pba: String = l.pixelBufferAttributes.map { "\($0)" } ?? "nil"
        let wcs: String = h.window?.colorSpace?.localizedName ?? "nil"
        let wscale: CGFloat = h.window?.backingScaleFactor ?? 0
        var parts: [String] = ["gravity \(l.videoGravity.rawValue)", "ready \(l.isReadyForDisplay)", "contentsScale \(l.contentsScale)"]
        parts.append("bounds \(NSStringFromRect(l.bounds))"); parts.append("pixelBufferAttributes \(pba)")
        parts.append("windowColorSpace \(wcs)"); parts.append("windowScale \(wscale)")
        return parts.joined(separator: " ")
    }

    static func runM2PF(folder: URL) async {
        let s = ProjectStore.shared, report = Report(folder: folder, name: "m2pf"), box = Box()
        attachHook(s, box)
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil && s.previewHost?.window != nil }
        guard let window = s.editorWindow else { report.check("setup.window", false); report.finish(); return }
        NSApp.activate(); window.makeKeyAndOrderFront(nil)
        report.check("setup.p1Off", !ProjectStore.productionPreviewP1Enabled, "production Preview path (product compositor, P1 flag off)")
        let fx = loadFixtures(folder, report)
        let files = ["SD601.mp4", "SD709.mp4", "T252-M3.mp4"]
        let assets = await importAll(s, folder, files)
        guard files.allSatisfy({ assets[$0] != nil }), let f601 = fx["SD601.mp4"], let f709 = fx["SD709.mp4"] else {
            report.check("setup.import", false, "assets \(assets.keys.sorted())"); report.finish(); return
        }
        report.check("setup.import", true, files.map { "\($0) \(assets[$0]!.frameCount) frames" }.joined(separator: "; "))
        for f in files { s.addToTimeline(assets[f]!.id) }   // SD601[0,30) SD709[30,60) M3[60,480)
        let ready = await LaneSelfTest.waitUntil(30) { s.appliedGeneration == s.generation && s.player.currentItem?.status == .readyToPlay }
        let starts = files.map { f in s.timeline.clips.first { $0.mediaID == assets[f]!.id }?.start ?? -1 }
        report.check("setup.timeline", ready && starts == [0, 30, 60], "video clip starts \(starts) (all clips \(s.timeline.clips.map { $0.start }))")

        // Displays: by CGDisplayIsBuiltin only.
        let screens = NSScreen.screens
        report.note("screens", screens.map { screenInfo($0) }.joined(separator: " | "))
        let external = screens.first { CGDisplayIsBuiltin(displayID($0)) == 0 }, builtin = screens.first { CGDisplayIsBuiltin(displayID($0)) != 0 }
        if let external, let builtin {
            let plan: [(String, NSScreen)] = [("external1", external), ("builtin", builtin), ("external2", external)]
            var obs: [String: [String: Obs]] = [:]
            var placements: [Int] = []
            for (pname, sc) in plan {
                let moved = await move(window, to: sc)
                let onID = window.screen.map { displayID($0) } ?? 0
                placements.append(Int(onID))
                report.check("M2.\(pname).placement", moved && onID == displayID(sc), "window on \(screenInfo(window.screen)) frame \(NSStringFromRect(window.frame))")
                report.note("M2.\(pname).layer", layerInfo(s))
                for (fname, f, start) in [("SD601", f601, 0), ("SD709", f709, 30)] {
                    let a = assets[f.file]!, k = start + 15
                    let pre = await observe(s, box, frame: k - 1, fixture: f, asset: a, expectFrame: 14)
                    let o = await observe(s, box, frame: k, fixture: f, asset: a, expectFrame: 15)
                    report.check("M2.\(pname).\(fname).exactFrame", pre != nil && o != nil,
                                 o.map { "requested timeline \(k) shown \($0.shown) id \($0.id) frame \($0.frame) rejected-before-accept \($0.rejected)" } ?? "no exact frame (pre \(pre != nil))")
                    if let o {
                        obs[fname, default: [:]][pname] = o
                        let m = ColorFidelitySelfTest.mapping(a)
                        var vals: [String] = []
                        for i in [0, 5, 10] { if let r = f.patches[i] { vals.append(fmt(ColorFidelitySelfTest.mean(o.planes, m.rect(r)))) } else { vals.append("-") } }
                        let bg = fmt(ColorFidelitySelfTest.mean(o.planes, m.rect(CGRect(x: 2, y: 2, width: 8, height: 8))))
                        report.note("M2.\(pname).\(fname)", "hash \(o.hash.prefix(16)) p0 \(vals[0]) p5 \(vals[1]) p10 \(vals[2]) bg \(bg) | \(o.colorSpace) | \(o.attachments)")
                    }
                }
            }
            report.note("M2.placements", "\(placements)")
            for fname in ["SD601", "SD709"] {
                let o = obs[fname] ?? [:]
                let hashes = ["external1", "builtin", "external2"].map { o[$0]?.hash ?? "missing" }
                let atts = Set(["external1", "builtin", "external2"].compactMap { o[$0].map { $0.attachments + " " + $0.colorSpace } })
                report.check("M2.\(fname).bufferStableAcrossDisplays", !hashes.contains("missing") && Set(hashes).count == 1, hashes.map { String($0.prefix(16)) }.joined(separator: " "))
                report.check("M2.\(fname).attachmentsStableAcrossDisplays", o.count == 3 && atts.count == 1, atts.sorted().joined(separator: " || "))
                report.check("M2.\(fname).renderedColorSpaceAttached", (o["external1"]?.colorSpace ?? "").contains("CGColorSpace=") && !(o["external1"]?.colorSpace ?? "").contains("CGColorSpace=-"),
                             o["external1"]?.colorSpace ?? "missing")
            }
            report.note("M2.presentationPixels", "NOT_OBSERVED: on-screen AVPlayerLayer pixels are not observed by this test (no capture); OWNER_VERIFICATION_PENDING")
            _ = await move(window, to: external)
        } else {
            report.check("M2.displays", false, "BLOCKED: need one external and one built-in display; screens \(screens.count)")
        }
        report.save()
        await presentationProbe(s, box, report, start: 60, seconds: 12)
        report.finish()
    }

    // MARK: PF vsync-aligned output availability

    @MainActor final class VsyncProbe: NSObject {
        struct Row { let tick: Int; let ts: CFTimeInterval; let target: CFTimeInterval; let item: Double; let got: Bool; let shown: Int; let id: Int; let fr: Int }
        var output: AVPlayerItemVideoOutput?
        var rows: [Row] = []
        var n = 0
        var link: CADisplayLink?
        @objc func tick(_ l: CADisplayLink) {
            n += 1
            guard let o = output else { return }
            let it = o.itemTime(forHostTime: l.targetTimestamp)
            var shown = CMTime.invalid, got = false, sf = -1, id = -1, fr = -1
            if o.hasNewPixelBuffer(forItemTime: it), let pb = o.copyPixelBuffer(forItemTime: it, itemTimeForDisplay: &shown) {
                got = true; sf = shown.isNumeric ? Int((shown.seconds * 30).rounded()) : -1
                (id, fr) = T252FinalSelfTest.fhdBits(pb)
            }
            rows.append(Row(tick: n, ts: l.timestamp, target: l.targetTimestamp, item: it.isNumeric ? it.seconds : -1, got: got, shown: sf, id: id, fr: fr))
        }
    }
    /// Identity cells of the FHD fixtures (left 40, pitch 56, size 48; id row 100, frame row 170) read straight from the luma plane.
    nonisolated static func fhdBits(_ pb: CVPixelBuffer) -> (Int, Int) {
        guard CVPixelBufferGetWidth(pb) == 1920, CVPixelBufferGetHeight(pb) == 1080, CVPixelBufferGetPlaneCount(pb) == 2 else { return (-1, -1) }
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddressOfPlane(pb, 0) else { return (-1, -1) }
        let bpr = CVPixelBufferGetBytesPerRowOfPlane(pb, 0), y = base.assumingMemoryBound(to: UInt8.self)
        func bit(_ b: Int, _ row: Int) -> Int { y[(row + 24) * bpr + 40 + b * 56 + 24] > 125 ? 1 : 0 }
        var id = 0, fr = 0
        for b in 0..<8 { id = id << 1 | bit(b, 100) }
        for b in 0..<16 { fr = fr << 1 | bit(b, 170) }
        return (id, fr)
    }
    static func presentationProbe(_ s: ProjectStore, _ box: Box, _ report: Report, start: Int, seconds: Double) async {
        guard let view = s.previewHost, let output = box.output, let item = s.player.currentItem else { report.check("PF.setup", false, "preview host or output missing"); return }
        _ = await observe(s, box, frame: start, fixture: nil, asset: nil, expectFrame: nil)
        let probe = VsyncProbe(); probe.output = output
        let link = view.displayLink(target: probe, selector: #selector(VsyncProbe.tick(_:)))
        link.add(to: .main, forMode: .common); probe.link = link
        let dropped0 = item.accessLog()?.events.reduce(0) { $0 + $1.numberOfDroppedVideoFrames } ?? -1
        let t0 = CACurrentMediaTime()
        s.play()
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
        s.pause()
        let t1 = CACurrentMediaTime()
        link.invalidate()
        let dropped1 = item.accessLog()?.events.reduce(0) { $0 + $1.numberOfDroppedVideoFrames } ?? -1
        let rows = probe.rows
        let got = rows.filter { $0.got }
        var skips = 0, skippedFrames = 0, repeats = 0, late = 0, maxLate = 0, contentMismatch = 0, due = 0
        var last = -1, lastFr = -1, lastID = -1
        for r in rows {
            let expect = r.item >= 0 ? Int((r.item * 30 + 1e-6).rounded(.down)) : -1
            if r.got {
                if last >= 0 { let d = r.shown - last; if d > 1 { skips += 1; skippedFrames += d - 1 } else if d <= 0 { repeats += 1 } }
                if expect - r.shown > 0 { late += 1; maxLate = max(maxLate, expect - r.shown) }
                if last >= 0, r.shown - last == 1, r.id == lastID, lastFr >= 0, r.fr != lastFr + 1 { contentMismatch += 1 }
                last = r.shown; lastFr = r.fr; lastID = r.id
            } else if last >= 0, expect > last, r.item >= 0 { due += 1 }
        }
        let intervals = zip(rows.dropFirst(), rows).map { $0.ts - $1.ts }.sorted()
        let medInterval = intervals.isEmpty ? 0 : intervals[intervals.count / 2]
        let shownSet = Set(got.map { $0.shown })
        let firstShown = got.first?.shown ?? -1, lastShown = got.last?.shown ?? -1
        let span = lastShown >= firstShown && firstShown >= 0 ? lastShown - firstShown + 1 : 0
        let pf1 = "wall \(String(format: "%.3f", t1 - t0)) s ticks \(rows.count) medianTickInterval \(String(format: "%.5f", medInterval)) s newBuffers \(got.count)"
        let pf2 = "distinctFrames \(shownSet.count) span \(firstShown)...\(lastShown) (\(span) frames) skips \(skips) skippedFrames \(skippedFrames) repeats \(repeats)"
        let pf3 = "lateBuffers \(late) maxLateFrames \(maxLate) dueButNoNewBufferTicks \(due) contentBitMismatch \(contentMismatch) accessLogDropped \(dropped0)->\(dropped1)"
        report.note("PF.summary", [pf1, pf2, pf3].joined(separator: " "))
        report.note("PF.rows.head", rows.prefix(12).map { "\($0.tick):\(String(format: "%.4f", $0.item)):\($0.got ? "\($0.shown)/\($0.id)/\($0.fr)" : "-")" }.joined(separator: " "))
        report.check("PF.observed", got.count > 0 && span > 0, "vsync-aligned item video output availability only; display scan-out NOT_VERIFIED")
        let csv = rows.map { "\($0.tick),\($0.ts),\($0.target),\($0.item),\($0.got ? 1 : 0),\($0.shown),\($0.id),\($0.fr)" }.joined(separator: "\n")
        try? ("tick,timestamp,targetTimestamp,itemTime,newBuffer,shownFrame,id,contentFrame\n" + csv + "\n").write(to: report.folder.appendingPathComponent("t252f-pf-vsync.csv"), atomically: true, encoding: .utf8)
    }
}
#endif
