#if DEBUG
import AppKit
import AVFoundation
@testable import OnTheFrameEngine

/// Task 251 (Export colour fidelity and geometry, DEBUG only): `-OTFColorFidelityTest` with a folder argument.
///
/// Folder: sources/ (protected task 117 SD601.mp4 / SD709.mp4 clones and the task 251 gen251.py fixtures), reference251.json
/// (gen251.py: fixture geometry, source codes and the independently computed BT.709 expectations, several primaries variants).
///
/// Part M (metadata, PASS/FAIL): the track's format-description colour keys, the colour CoreMedia derives from the coded parameter
/// sets alone, the policy interpretation (value and origin per property) and the composition-track format-description replacement.
/// Untagged fixtures must genuinely carry no colour in either place; the interpretation must match the approved policy.
/// Part S (stages, RECORD values + PASS/FAIL timing): decoded source (native, decoder's own range) → Preview item video output
/// (the plan's rendering composition, before display) → pre-encode export frame (subtitle-path reader configuration) → decoded export,
/// no-subtitle session path and subtitle writer path. Patch interiors (30 % inset) per frame 0/15/29 against each expectation
/// variant; buffer colour attachments; output container tags. No colour tolerance is approved: values are RECORD.
/// Part X (mixed composition): SD601 full frame under an HD709 layer (two video tracks) — both regions, all stages.
/// Part E (enlargement edges, RECORD + reproduction): uniform plates (AVAssetWriter, task-local) at total scales 1…6 through the
/// plan read like the export reader; edge rows/columns, inside and outside counts (the historical CompositionEdgeCoverageTests rules:
/// tolerance 4, black ≤ 24) for the product rendering composition (PASS/FAIL) and the structural built-in composition (RECORD).
/// Task 251 B2 (owner approval 2026-12-09): the product route is ProductFrameCompositor; "3x" and "builtin" rows are the pre-251
/// built-in rendering measured in the same build. Part P: performance RECORD (full reads, export seconds, compositor counters).
/// `cropped` is kept from the C1 diagnostic run (crop-rectangle variants, no effect) and is no longer called.
@MainActor
enum ColorFidelitySelfTest {
    typealias Check = LaneSelfTest.Check
    typealias Planes = CompositorPilotSelfTest.Planes
    typealias Box = ExportContractSelfTest.Box

    @MainActor final class Report {
        let folder: URL
        var checks: [Check] = [], evidence: [String: String] = [:]
        init(folder: URL) { self.folder = folder }
        func check(_ name: String, _ pass: Bool, _ detail: String = "") { checks.append(Check(name: name, pass: pass, detail: detail)) }
        func note(_ key: String, _ value: String) { evidence[key] = value }
        /// Writes the results so far (called after each part, so a later crash keeps the earlier records).
        func save() {
            let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let d = try? enc.encode(checks) { try? d.write(to: folder.appendingPathComponent("color-fidelity-result.json")) }
            if let d = try? enc.encode(evidence) { try? d.write(to: folder.appendingPathComponent("color-fidelity-evidence.json")) }
        }
        func finish() {
            save()
            ProjectStore.shared.itemCreatedHookForTest = nil
            ProjectStore.shared.discardConfirmedForTest()
            NSApp.terminate(nil)
        }
    }

    struct Fixture {
        let name: String, file: String, width: Int, height: Int, sourceID: Int, tagged: Bool, fullRange: Bool
        let policyPrimaries: String, policyMatrix: String, policyOrigin: String
        let patches: [Int: CGRect], codes: [Int: [Double]], expected: [Int: [String: [Double]]]
        let background: [Double], backgroundExpected: [String: [Double]]
    }
    static func loadReference(_ url: URL) throws -> [Fixture] {
        let root = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any] ?? [:]
        let fx = root["fixtures"] as? [String: [String: Any]] ?? [:]
        func nums(_ v: Any?) -> [Double] { (v as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue } }
        return fx.keys.sorted().compactMap { (name: String) -> Fixture? in
            guard let e = fx[name], let file = e["file"] as? String else { return nil }
            var patches: [Int: CGRect] = [:], codes: [Int: [Double]] = [:], expected: [Int: [String: [Double]]] = [:]
            for (k, v) in e["patches"] as? [String: Any] ?? [:] { let r = nums(v); if let i = Int(k), r.count == 4 { patches[i] = CGRect(x: r[0], y: r[1], width: r[2], height: r[3]) } }
            for (k, v) in e["codes"] as? [String: Any] ?? [:] { if let i = Int(k) { codes[i] = nums(v) } }
            for (k, v) in e["expected"] as? [String: Any] ?? [:] { if let i = Int(k), let m = v as? [String: Any] { expected[i] = m.mapValues { nums($0) } } }
            let bgx = (e["backgroundExpected"] as? [String: Any] ?? [:]).mapValues { nums($0) }
            return Fixture(name: name, file: file, width: (e["width"] as? Int) ?? 0, height: (e["height"] as? Int) ?? 0, sourceID: (e["sourceID"] as? Int) ?? 0,
                           tagged: !(e["colr_P_T_M"] is NSNull), fullRange: ((e["fullRange"] as? Int) ?? 0) == 1,
                           policyPrimaries: e["policyPrimaries"] as? String ?? "", policyMatrix: e["policyMatrix"] as? String ?? "",
                           policyOrigin: e["policyOrigin"] as? String ?? "", patches: patches, codes: codes, expected: expected,
                           background: nums(e["background"]), backgroundExpected: bgx)
        }
    }

    static func run(folder: URL) async {
        let s = ProjectStore.shared, report = Report(folder: folder), box = Box()
        s.itemCreatedHookForTest = { item, _ in
            let o = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            item.add(o); box.output = o
        }
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil && s.previewHost?.window != nil }
        guard let window = s.editorWindow else { report.check("setup.window", false); report.finish(); return }
        NSApp.activate(); window.makeKeyAndOrderFront(nil)
        report.check("setup.p1Off", !ProjectStore.productionPreviewP1Enabled, "production preview path (P1 flag off)")
        let fixtures: [Fixture]
        do { fixtures = try loadReference(folder.appendingPathComponent("reference251.json")) } catch { report.check("setup.reference", false, "\(error)"); report.finish(); return }
        report.check("setup.reference", fixtures.count == 8, fixtures.map(\.name).joined(separator: ", "))
        let src = folder.appendingPathComponent("sources")
        s.importFiles(fixtures.map { src.appendingPathComponent($0.file) })
        let imported = await LaneSelfTest.waitUntil(120) { s.importing == 0 && s.assets.count == fixtures.count }
        var assets: [String: MediaAsset] = [:]
        for f in fixtures { assets[f.name] = s.assets.first { $0.url.lastPathComponent == f.file } }
        report.check("setup.import", imported && assets.count == fixtures.count,
                     s.assets.map { "\($0.name) \(Int($0.naturalSize.width))x\(Int($0.naturalSize.height)) frames \($0.frameCount)" }.joined(separator: "; "))
        for f in fixtures {
            guard let a = assets[f.name] else { report.check("M.\(f.name).import", false, "not imported"); continue }
            do { try await metadata(report, f, a) } catch { report.check("M.\(f.name).execution", false, "\(error)") }
            do { try await stages(report, s: s, box: box, f, a) } catch { report.check("S.\(f.name).execution", false, "\(error)") }
            report.save()
        }
        if let sd = assets["SD601"], let hd = assets["T251-HD709"], let fsd = fixtures.first(where: { $0.name == "SD601" }), let fhd = fixtures.first(where: { $0.name == "T251-HD709" }) {
            do { try await mixed(report, s: s, box: box, fsd, sd, fhd, hd) } catch { report.check("X.execution", false, "\(error)") }
        }
        report.save()
        do { try await edges(report, s: s, box: box) } catch { report.check("E.execution", false, "\(error)") }
        report.finish()
    }

    // MARK: M. metadata and policy

    // separate tables: the primaries and matrix constants share the string "ITU_R_709_2" (T251 color-a1: one table trapped on a duplicate key)
    static let primariesNames: [String: String] = [kCMFormatDescriptionColorPrimaries_ITU_R_709_2 as String: "709",
        kCMFormatDescriptionColorPrimaries_SMPTE_C as String: "smptec", kCMFormatDescriptionColorPrimaries_EBU_3213 as String: "ebu"]
    static let matrixNames: [String: String] = [kCMFormatDescriptionYCbCrMatrix_ITU_R_601_4 as String: "601", kCMFormatDescriptionYCbCrMatrix_ITU_R_709_2 as String: "709"]
    static func colourKeys(_ d: [String: Any]) -> String {
        [SourceColorPolicy.primariesKey, SourceColorPolicy.transferKey, SourceColorPolicy.matrixKey, SourceColorPolicy.fullRangeKey]
            .map { k in "\(k.replacingOccurrences(of: "CVImageBuffer", with: "").replacingOccurrences(of: "FormatDescriptionExtension_", with: ""))=\(d[k].map { "\($0)" } ?? "-")" }
            .joined(separator: " ")
    }
    static func attachments(_ pb: CVPixelBuffer) -> String {
        let a = (CVBufferCopyAttachments(pb, .shouldPropagate) as? [String: Any]) ?? [:]
        return [kCVImageBufferColorPrimariesKey, kCVImageBufferTransferFunctionKey, kCVImageBufferYCbCrMatrixKey].map { k in
            "\(k as String)=\(a[k as String].map { "\($0)" } ?? "-")" }.joined(separator: " ") + " fmt \(fourCC(CVPixelBufferGetPixelFormatType(pb)))"
    }
    static func fourCC(_ v: OSType) -> String { String(bytes: [24, 16, 8, 0].map { UInt8((v >> $0) & 0xFF) }, encoding: .ascii) ?? "\(v)" }

    static func metadata(_ report: Report, _ f: Fixture, _ a: MediaAsset) async throws {
        let av = AVURLAsset(url: a.url)
        guard let track = try await av.loadTracks(withMediaType: .video).first, let fd = try await track.load(.formatDescriptions).first else {
            report.check("M.\(f.name).track", false); return }
        let ext = (CMFormatDescriptionGetExtensions(fd) as? [String: Any]) ?? [:]
        let bits = SourceColorPolicy.bitstreamExtensions(fd)
        let i = SourceColorPolicy.interpret(fd)
        report.note("M.\(f.name).formatDescription", colourKeys(ext))
        report.note("M.\(f.name).bitstream", colourKeys(bits))
        report.note("M.\(f.name).interpretation", "\(i)")
        let colourIn: ([String: Any]) -> Bool = { d in [SourceColorPolicy.primariesKey, SourceColorPolicy.transferKey, SourceColorPolicy.matrixKey].contains { d[$0] != nil } }
        if !f.tagged {
            report.check("M.\(f.name).untaggedGenuine", !colourIn(ext) && !colourIn(bits),
                         "format description: \(colourKeys(ext)); bitstream: \(colourKeys(bits)) (independent: gen251/colrprobe show no colr box and no VUI video_signal_type)")
        }
        let wantOrigin: SourceColorPolicy.Origin = f.policyOrigin == "inferred" ? .inferred : .formatDescription
        let ok = primariesNames[i.primaries.value] == f.policyPrimaries && matrixNames[i.matrix.value] == f.policyMatrix
            && i.transfer.value == (kCMFormatDescriptionTransferFunction_ITU_R_709_2 as String)
            && [i.primaries.origin, i.transfer.origin, i.matrix.origin].allSatisfy { $0 == wantOrigin }
        report.check("M.\(f.name).policy", ok, "expected primaries \(f.policyPrimaries) matrix \(f.policyMatrix) transfer 709 origin \(f.policyOrigin); got \(i)")
        // composition track: replacement exactly for inferred interpretations
        let t = try Timeline().registering(a).placing(media: a.id, at: 0, videoLane: Lane.videoID, audioLane: nil)
        let plan = try await CompositionPlanner.plan(t, media: [a.id: a])
        let ct = try await plan.composition.loadTracks(withMediaType: .video)
        let repl = ct.flatMap { $0.formatDescriptionReplacements }
        let replText = repl.map { r in colourKeys((CMFormatDescriptionGetExtensions(r.replacementFormatDescription) as? [String: Any]) ?? [:]) }.joined(separator: " | ")
        report.check("M.\(f.name).replacement", (repl.count > 0) == i.needsReplacement, "replacements \(repl.count): \(replText)")
        // task 251 (owner approval: connect the existing custom compositor): every fixture is inside the SDR normalizer → product route
        let rvc = plan.renderingVideoComposition
        let layers = rvc.instructions.compactMap { ($0 as? SharedFramePreviewInstruction)?.layers }.joined()
        let declared = layers.map { "\($0.declaration.primaries.rawValue)/\($0.declaration.transfer.rawValue)/\($0.declaration.matrix.rawValue)" }
        let wantDecl = "\(i.primaries.value)/\(i.transfer.value)/\(i.matrix.value)"
        report.check("M.\(f.name).renderingRoute", plan.colorRoute == "productNormalizer" && rvc.customVideoCompositorClass.map { ObjectIdentifier($0) } == ObjectIdentifier(ProductFrameCompositor.self)
                     && plan.videoComposition.customVideoCompositorClass == nil && !declared.isEmpty && declared.allSatisfy { $0 == wantDecl },
                     "route \(plan.colorRoute); layer declarations \(Set(declared)) want \(wantDecl)")
    }

    // MARK: S. stages

    struct Mapping { let scale: Double, ox: Double, oy: Double
        func point(_ p: CGPoint) -> (Int, Int) { (Int((ox + p.x * scale).rounded(.down)), Int((oy + p.y * scale).rounded(.down))) }
        func rect(_ r: CGRect) -> CGRect { CGRect(x: ox + r.minX * scale, y: oy + r.minY * scale, width: r.width * scale, height: r.height * scale) } }
    static func mapping(_ a: MediaAsset, _ t: ClipTransform = .identity) -> Mapping {
        let r = CompositionPlanner.displayRect(a, t, render: CGSize(width: 1920, height: 1080))
        return Mapping(scale: Double(r.width) / Double(a.naturalSize.width), ox: Double(r.minX), oy: Double(r.minY))
    }
    static func cellCentre(_ f: Fixture, bit b: Int, row: Double) -> CGPoint {
        let w = Double(f.width), h = Double(f.height)
        return CGPoint(x: ((40.0 + Double(b) * 56) / 1920 * w).rounded() + (48.0 / 1920 * w).rounded() / 2, y: (row / 1080 * h).rounded() + (48.0 / 1080 * h).rounded() / 2)
    }
    static func readBits(_ p: Planes, _ f: Fixture, _ m: Mapping) -> (id: Int, frame: Int) {
        func bit(_ b: Int, _ row: Double) -> Int { let (x, y) = m.point(cellCentre(f, bit: b, row: row)); return x >= 0 && y >= 0 && x < p.w && y < p.h && p.luma(x, y) > 125 ? 1 : 0 }
        var id = 0, fr = 0
        for b in 0..<8 { id = id << 1 | bit(b, 100) }
        for b in 0..<16 { fr = fr << 1 | bit(b, 170) }
        return (id, fr)
    }
    static func mean(_ p: Planes, _ r: CGRect) -> [Double] {
        var sy = 0.0, scb = 0.0, scr = 0.0, n = 0.0
        let x0 = Int(r.minX + r.width * 0.3), x1 = Int(r.maxX - r.width * 0.3), y0 = Int(r.minY + r.height * 0.3), y1 = Int(r.maxY - r.height * 0.3)
        for y in stride(from: max(0, y0), to: min(p.h, y1), by: 2) { for x in stride(from: max(0, x0), to: min(p.w, x1), by: 2) {
            sy += Double(p.luma(x, y)); let c = p.chroma(x, y); scb += Double(c.cb); scr += Double(c.cr); n += 1 } }
        return n == 0 ? [-1, -1, -1] : [sy / n, scb / n, scr / n]
    }
    static func dmax(_ a: [Double], _ b: [Double]) -> Double { a.count == 3 && b.count == 3 ? zip(a, b).map { abs($0 - $1) }.max()! : 999 }
    static let variants = ["matrix", "prim-oetf", "prim-g1961", "prim-g22", "prim-g24"]

    /// Records one stage. `own` = the fixture's source codes (pass-through), variants = independent BT.709 expectations.
    /// `skip`: patches not to measure (covered by another layer). Returns the per-variant maxima.
    @discardableResult
    static func record(_ report: Report, _ tag: String, _ frames: [Int: Planes], _ f: Fixture, _ m: Mapping, native: Bool, expected frameList: [Int],
                       skip: Set<Int> = [], attach: String = "") -> [String: Double] {
        var lines: [String] = [], timingBad: [String] = [], maxOwn = 0.0
        var maxVar: [String: Double] = Dictionary(uniqueKeysWithValues: variants.map { ($0, 0.0) })
        for k in frameList {
            guard let p = frames[k] else { timingBad.append("f\(k) missing"); continue }
            let bits = readBits(p, f, m)
            if bits.id != f.sourceID || bits.frame != k { timingBad.append("f\(k) read id \(bits.id) frame \(bits.frame)") }
            for i in f.patches.keys.sorted() where !skip.contains(i) {
                let v = mean(p, m.rect(f.patches[i]!)), own = f.codes[i] ?? []
                let dOwn = dmax(v, own); maxOwn = max(maxOwn, dOwn)
                var cells = [String(format: "f%d p%d (%.2f,%.2f,%.2f) own d %.2f", k, i, v[0], v[1], v[2], dOwn)]
                if !native { for name in variants { if let e = f.expected[i]?[name] { let d = dmax(v, e); maxVar[name] = max(maxVar[name]!, d); cells.append(String(format: "%@ %.2f", name, d)) } } }
                lines.append(cells.joined(separator: " | "))
            }
            if !native {   // background next to patch 0 (source background code), interior of a 40×40 source square
                let bg = mean(p, m.rect(CGRect(x: Double(f.width) * 20 / 640, y: Double(f.height) * 400 / 480, width: Double(f.width) * 40 / 640, height: Double(f.height) * 40 / 480)))
                lines.append(String(format: "f%d background (%.2f,%.2f,%.2f) source (%@) matrix-expected (%@)", k, bg[0], bg[1], bg[2],
                                    f.background.map { String(format: "%.0f", $0) }.joined(separator: ","), (f.backgroundExpected["matrix"] ?? []).map { String(format: "%.1f", $0) }.joined(separator: ",")))
            }
        }
        report.check("\(tag).captured", frames.count >= frameList.count, "frames \(frames.keys.sorted())")
        report.check("\(tag).timing", timingBad.isEmpty, timingBad.isEmpty ? "id \(f.sourceID), frames \(frameList) read back exactly" : timingBad.joined(separator: "; "))
        report.note("\(tag).patches", lines.joined(separator: "\n"))
        if !attach.isEmpty { report.note("\(tag).attachments", attach) }
        let best = maxVar.min { $0.value < $1.value }
        var summary = String(format: "RECORD decoded source vs own codes max %.2f", maxOwn)
        if !native {
            let perVariant: [String] = variants.map { String(format: "%@ %.2f", $0, maxVar[$0] ?? -1) }
            summary = String(format: "RECORD max|d| own %.2f | ", maxOwn) + perVariant.joined(separator: " ")
            summary += " | closest \(best?.key ?? "-") (no approved tolerance)"
        }
        report.note("\(tag).summary", summary)
        return maxVar
    }

    /// Native decode of the source file (the decoder's own range: 420f for full-range sources).
    static func nativeFrames(_ a: MediaAsset, full: Bool, frames: [Int]) async throws -> ([Int: Planes], String) {
        let av = AVURLAsset(url: a.url)
        guard let track = try await av.loadTracks(withMediaType: .video).first else { return ([:], "") }
        let reader = try AVAssetReader(asset: av)
        let fmt = full ? kCVPixelFormatType_420YpCbCr8BiPlanarFullRange : kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: fmt])
        reader.add(output)
        guard reader.startReading() else { throw reader.error ?? NSError(domain: "T251 source", code: 1) }
        defer { reader.cancelReading() }
        var out: [Int: Planes] = [:], att = ""
        while let sample = output.copyNextSampleBuffer() {
            let k = Int((CMSampleBufferGetPresentationTimeStamp(sample).seconds * 30).rounded())
            guard frames.contains(k), let pb = CMSampleBufferGetImageBuffer(sample) else { continue }
            out[k] = planesAny(pb); if att.isEmpty { att = attachments(pb) }
            if out.count == frames.count { break }
        }
        return (out, att)
    }
    static func planesAny(_ pb: CVPixelBuffer) -> Planes? {
        let f = CVPixelBufferGetPixelFormatType(pb)
        guard f == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange || f == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange else { return nil }
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        let w = CVPixelBufferGetWidth(pb), h = CVPixelBufferGetHeight(pb)
        guard let yb = CVPixelBufferGetBaseAddressOfPlane(pb, 0), let cb = CVPixelBufferGetBaseAddressOfPlane(pb, 1) else { return nil }
        let ybpr = CVPixelBufferGetBytesPerRowOfPlane(pb, 0), cbpr = CVPixelBufferGetBytesPerRowOfPlane(pb, 1), cw = (w / 2) * 2
        var y = [UInt8](repeating: 0, count: w * h), c = [UInt8](repeating: 0, count: w * (h / 2))
        y.withUnsafeMutableBytes { d in for row in 0..<h { memcpy(d.baseAddress! + row * w, yb + row * ybpr, w) } }
        c.withUnsafeMutableBytes { d in for row in 0..<(h / 2) { memcpy(d.baseAddress! + row * w, cb + row * cbpr, cw) } }
        return Planes(w: w, h: h, y: y, c: c)
    }
    static func previewFrames(_ s: ProjectStore, _ box: Box, _ frames: [Int]) async -> ([Int: Planes], String) {
        var out: [Int: Planes] = [:], att = ""
        guard let output = box.output else { return (out, att) }
        for k in frames {
            s.seek(to: k)
            let want = CMTime(value: CMTimeValue(k), timescale: 30)
            _ = await LaneSelfTest.waitUntil(5) { s.player.currentTime() == want && !s.isPlaying }
            let deadline = Date().addingTimeInterval(3)
            while out[k] == nil && Date() < deadline {
                var shown = CMTime.invalid
                if let pb = output.copyPixelBuffer(forItemTime: want, itemTimeForDisplay: &shown), shown.isNumeric, Int((shown.seconds * 30).rounded()) == k {
                    out[k] = CompositorPilotSelfTest.planes(pb); if att.isEmpty { att = attachments(pb) }
                } else { try? await Task.sleep(nanoseconds: 30_000_000) }
            }
        }
        return (out, att)
    }
    static func preEncodeFrames(_ plan: PlannedComposition, _ frames: [Int], videoComposition: AVVideoComposition? = nil) async throws -> ([Int: Planes], String) {
        let reader = try AVAssetReader(asset: plan.composition)
        var vs: [String: Any] = [kCVPixelBufferPixelFormatTypeKey as String: SubtitleExporter.pixelFormat]
        vs[AVVideoColorPropertiesKey] = SubtitleExporter.color709
        let vOut = AVAssetReaderVideoCompositionOutput(videoTracks: try await plan.composition.loadTracks(withMediaType: .video), videoSettings: vs)
        vOut.videoComposition = videoComposition ?? plan.renderingVideoComposition; vOut.alwaysCopiesSampleData = false
        reader.add(vOut)
        guard reader.startReading() else { throw reader.error ?? NSError(domain: "T251 pre-encode", code: 1) }
        defer { reader.cancelReading() }
        var out: [Int: Planes] = [:], att = ""
        while let sample = vOut.copyNextSampleBuffer() {
            let k = Int((CMSampleBufferGetPresentationTimeStamp(sample).seconds * 30).rounded())
            if frames.contains(k), out[k] == nil, let pb = CMSampleBufferGetImageBuffer(sample) { out[k] = CompositorPilotSelfTest.planes(pb); if att.isEmpty { att = attachments(pb) } }
            if out.count == frames.count { break }
        }
        return (out, att)
    }
    /// Reads every frame of the plan's composition with `vc`: "frames N in S s" (performance RECORD, no threshold).
    static func readAll(_ plan: PlannedComposition, _ vc: AVVideoComposition) async throws -> String {
        let reader = try AVAssetReader(asset: plan.composition)
        var vs: [String: Any] = [kCVPixelBufferPixelFormatTypeKey as String: SubtitleExporter.pixelFormat]
        vs[AVVideoColorPropertiesKey] = SubtitleExporter.color709
        let vOut = AVAssetReaderVideoCompositionOutput(videoTracks: try await plan.composition.loadTracks(withMediaType: .video), videoSettings: vs)
        vOut.videoComposition = vc; vOut.alwaysCopiesSampleData = false
        reader.add(vOut)
        let t0 = Date()
        guard reader.startReading() else { return "reader error \(String(describing: reader.error))" }
        var n = 0
        while vOut.copyNextSampleBuffer() != nil { n += 1 }
        return String(format: "frames %d in %.3f s status %d", n, Date().timeIntervalSince(t0), reader.status.rawValue)
    }
    static func outputTags(_ url: URL) async -> String {
        let av = AVURLAsset(url: url)
        guard let t = try? await av.loadTracks(withMediaType: .video).first, let fd = try? await t.load(.formatDescriptions).first else { return "no video" }
        return "container " + colourKeys((CMFormatDescriptionGetExtensions(fd) as? [String: Any]) ?? [:]) + " | bitstream " + colourKeys(SourceColorPolicy.bitstreamExtensions(fd))
    }
    /// Exports `t` through both production paths (session: no subtitles; writer: one subtitle at the bottom) and decodes the frames.
    static func exports(_ report: Report, s: ProjectStore, _ t: Timeline, _ tag: String, _ frames: [Int]) async throws -> [(String, [Int: Planes])] {
        let out = report.folder.appendingPathComponent("out", isDirectory: true)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        var result: [(String, [Int: Planes])] = []
        let plan = try await CompositionPlanner.plan(t, media: s.mediaByID, settings: s.settings)
        let sessionFile = out.appendingPathComponent("\(tag)-session.mp4")
        let t1 = Date()
        let o1 = await ExportService.export(plan, to: ExportDestination(url: sessionFile, confirmedReplace: false, identityAtConfirmation: nil), sources: s.assets, progress: { _ in })
        report.check("\(tag).4a-sessionExport", o1 == .completed(sessionFile), "\(o1)")
        report.note("P.\(tag).4a-sessionExportSeconds", String(format: "%.3f (route %@)", Date().timeIntervalSince(t1), plan.colorRoute))
        if o1 == .completed(sessionFile) {
            let tags4a = await outputTags(sessionFile)
            report.note("\(tag).4a-sessionDecoded.outputTags", tags4a)
            // approved policy: SDR Export output is BT.709 (primaries, transfer, matrix) in the container and in the bitstream
            report.check("\(tag).4a-sessionDecoded.outputTags709", tags4a.components(separatedBy: "=ITU_R_709_2").count - 1 == 6 && !tags4a.contains("601"), tags4a)
            result.append(("4a-sessionDecoded", try await CompositorPilotSelfTest.decode(sessionFile, frames: Set(frames))))
        }
        let sub = UUID()
        let ts = try t.addingLane(.subtitle, name: "S", id: sub, outward: true).addingSubtitle(lane: sub, at: 0, length: 30, text: "T251", id: UUID())
        let subPlan = try await CompositionPlanner.plan(ts, media: s.mediaByID, settings: s.settings)
        let writerFile = out.appendingPathComponent("\(tag)-writer.mp4")
        let t2 = Date()
        let o2 = await ExportService.export(subPlan, to: ExportDestination(url: writerFile, confirmedReplace: false, identityAtConfirmation: nil), sources: s.assets, progress: { _ in })
        report.check("\(tag).4b-writerExport", o2 == .completed(writerFile), "\(o2)")
        report.note("P.\(tag).4b-writerExportSeconds", String(format: "%.3f (route %@)", Date().timeIntervalSince(t2), subPlan.colorRoute))
        if o2 == .completed(writerFile) {
            let tags4b = await outputTags(writerFile)
            report.note("\(tag).4b-writerDecoded.outputTags", tags4b)
            // approved policy: SDR Export output is BT.709 (primaries, transfer, matrix) in the container and in the bitstream
            report.check("\(tag).4b-writerDecoded.outputTags709", tags4b.components(separatedBy: "=ITU_R_709_2").count - 1 == 6 && !tags4b.contains("601"), tags4b)
            result.append(("4b-writerDecoded", try await CompositorPilotSelfTest.decode(writerFile, frames: Set(frames))))
        }
        return result
    }

    static func stages(_ report: Report, s: ProjectStore, box: Box, _ f: Fixture, _ a: MediaAsset) async throws {
        let frames = [0, 15, 29], tag = "S.\(f.name)", m = mapping(a)
        let (src, srcAtt) = try await nativeFrames(a, full: f.fullRange, frames: frames)
        let nativeMap = Mapping(scale: 1, ox: 0, oy: 0)
        record(report, "\(tag).1-source", src, f, nativeMap, native: true, expected: frames, attach: srcAtt)
        // decoded source must equal the written I_PCM codes (fixture/decoder integrity, not a colour tolerance)
        var worst = 0.0
        for k in frames { if let p = src[k] { for (i, r) in f.patches { worst = max(worst, dmax(mean(p, r), f.codes[i] ?? [])) } } }
        report.check("\(tag).1-source.exactCodes", worst <= 0.5, String(format: "max |d| %.2f vs written codes", worst))
        let t = try Timeline().registering(a).placing(media: a.id, at: 0, videoLane: Lane.videoID, audioLane: nil)
        s.loadTimelineForTest(t)
        let ready = await ExportContractSelfTest.waitPreview(s, box)
        report.check("\(tag).previewReady", ready)
        var pv: [Int: Planes] = [:], pvAtt = ""
        if ready { (pv, pvAtt) = await previewFrames(s, box, frames) }
        record(report, "\(tag).2-preview", pv, f, m, native: false, expected: frames, attach: pvAtt)
        let plan = try await CompositionPlanner.plan(s.timeline, media: s.mediaByID, settings: s.settings)
        let (pre, preAtt) = try await preEncodeFrames(plan, frames)
        record(report, "\(tag).3-preEncode", pre, f, m, native: false, expected: frames, attach: preAtt)
        // before-correction reference (same build): the structural built-in-compositor composition (pre-task-251 rendering)
        let (preOld, preOldAtt) = try await preEncodeFrames(plan, frames, videoComposition: plan.videoComposition)
        record(report, "\(tag).3x-preEncodeBuiltin", preOld, f, m, native: false, expected: frames, attach: preOldAtt)
        // performance RECORD: full reads of the composition with the product compositor and with the built-in compositor (same build)
        report.note("P.\(f.name).fullRead", "product \(try await readAll(plan, plan.renderingVideoComposition)) | builtin \(try await readAll(plan, plan.videoComposition))")
        for (stage, dec) in try await exports(report, s: s, t, tag, frames) { record(report, "\(tag).\(stage)", dec, f, m, native: false, expected: frames) }
        for k in frames { if let p = pv[k], let q = pre[k] {
            report.note("\(tag).parity.preview-vs-preEncode.f\(k)", "RECORD \(CompositorPilotSelfTest.compare(p, q, x0: 0, y0: 0, x1: p.w, y1: p.h).text)") } }
    }

    // MARK: X. mixed composition (two video tracks): SD601 full frame, HD709 scaled to the top-right corner on a new top lane

    static func mixed(_ report: Report, s: ProjectStore, box: Box, _ fsd: Fixture, _ sd: MediaAsset, _ fhd: Fixture, _ hd: MediaAsset) async throws {
        let frames = [0, 15, 29], v2 = UUID(), hdClip = UUID()
        let tr = ClipTransform(scale: 0.35, x: 624, y: -351)
        var t = try Timeline().registering(sd).registering(hd).addingLane(.video, name: "V2", id: v2, outward: true)
        t = try t.placing(media: sd.id, at: 0, videoLane: Lane.videoID, audioLane: nil)
        t = try t.placing(media: hd.id, at: 0, videoLane: v2, audioLane: nil, clipID: hdClip)
        t = try t.settingTransform(clip: hdClip, tr)
        s.loadTimelineForTest(t)
        let ready = await ExportContractSelfTest.waitPreview(s, box)
        report.check("X.previewReady", ready)
        let msd = mapping(sd), mhd = mapping(hd, tr)
        let hdRect = CompositionPlanner.displayRect(hd, tr, render: CGSize(width: 1920, height: 1080))
        report.note("X.layout", "SD601 fit \(msd) ; HD709 rect \(hdRect)")
        let covered = Set(fsd.patches.filter { msd.rect($0.value).insetBy(dx: $0.value.width * msd.scale * 0.3, dy: $0.value.height * msd.scale * 0.3).intersects(hdRect) }.map(\.key))
        report.note("X.sdPatchesUnderHD", "\(covered.sorted())")
        let plan = try await CompositionPlanner.plan(s.timeline, media: s.mediaByID, settings: s.settings)
        let vtracks = try await plan.composition.loadTracks(withMediaType: .video)
        report.check("X.twoVideoTracks", vtracks.count == 2, "video tracks \(vtracks.count)")
        var pv: [Int: Planes] = [:]
        if ready { pv = await previewFrames(s, box, frames).0 }
        let (pre, _) = try await preEncodeFrames(plan, frames)
        var stagesList: [(String, [Int: Planes])] = [("2-preview", pv), ("3-preEncode", pre)]
        stagesList += try await exports(report, s: s, t, "X", frames)
        for (stage, p) in stagesList {
            record(report, "X.SD601.\(stage)", p, fsd, msd, native: false, expected: frames, skip: covered)
            // HD bit cells are too small at 0.35 scale to read reliably: timing is read from the SD layer; HD values only
            var lines: [String] = [], mx: [String: Double] = [:]
            for k in frames { guard let q = p[k] else { continue }
                for i in fhd.patches.keys.sorted() {
                    let v = mean(q, mhd.rect(fhd.patches[i]!))
                    for name in variants { if let e = fhd.expected[i]?[name] { mx[name] = max(mx[name] ?? 0, dmax(v, e)) } }
                    lines.append(String(format: "f%d p%d (%.2f,%.2f,%.2f)", k, i, v[0], v[1], v[2]))
                } }
            report.note("X.HD709.\(stage).patches", lines.joined(separator: "\n"))
            report.note("X.HD709.\(stage).summary", "RECORD " + variants.map { String(format: "%@ %.2f", $0, mx[$0] ?? -1) }.joined(separator: " "))
        }
    }

    // MARK: E. enlargement edges (diagnostic; the product composition is not changed here)

    static func plate(_ dir: URL, _ w: Int, _ h: Int) async throws -> URL {
        let url = dir.appendingPathComponent("plate-\(w)x\(h).mov")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: w, AVVideoHeightKey: h])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? NSError(domain: "T251 plate", code: 1) }
        writer.startSession(atSourceTime: .zero)
        for fr in 0..<30 {
            while !input.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 2_000_000) }
            var made: CVPixelBuffer?
            guard let pool = adaptor.pixelBufferPool, CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made) == kCVReturnSuccess, let pb = made else { throw NSError(domain: "T251 plate", code: 2) }
            CVPixelBufferLockBaseAddress(pb, []); memset(CVPixelBufferGetBaseAddress(pb), 64, CVPixelBufferGetDataSize(pb)); CVPixelBufferUnlockBaseAddress(pb, [])
            guard adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(fr), timescale: 30)) else { throw NSError(domain: "T251 plate", code: 3) }
        }
        input.markAsFinished(); await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? NSError(domain: "T251 plate", code: 4) }
        return url
    }
    /// Layer instructions with a crop rectangle grown by `delta` source pixels on the far (right/bottom) edges.
    static func cropped(_ vc: AVVideoComposition, source: CGSize, delta: CGFloat) -> AVVideoComposition {
        let mv = vc.mutableCopy() as! AVMutableVideoComposition
        mv.instructions = vc.instructions.map { (item: any AVVideoCompositionInstructionProtocol) -> any AVVideoCompositionInstructionProtocol in
            guard let ins = item as? AVVideoCompositionInstruction else { return item }
            let mi = ins.mutableCopy() as! AVMutableVideoCompositionInstruction
            mi.layerInstructions = ins.layerInstructions.map { (li: AVVideoCompositionLayerInstruction) -> AVVideoCompositionLayerInstruction in
                let ml = li.mutableCopy() as! AVMutableVideoCompositionLayerInstruction
                ml.setCropRectangle(CGRect(x: 0, y: 0, width: source.width + delta, height: source.height + delta), at: ins.timeRange.start)
                return ml
            }
            return mi
        }
        return mv.copy() as! AVVideoComposition
    }
    static func edges(_ report: Report, s: ProjectStore, box: Box) async throws {
        let dir = report.folder.appendingPathComponent("plates", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        // (source w, h, total scale): the three historical failures (6×, 2.25×, 3×) and neighbours incl. non-integer scales
        // historical identities: 6× = testSmallSourceScaledToFullFrameCoversEveryEdge (320×180 fit), 2.25× = testLetterboxedSource… (640×480 fit),
        // 3× = testTranslatedScaledLayerCoversEveryEdge (320×180, clip scale 0.5, offset 100, 50)
        let cases: [(Int, Int, Double, Double?, Double?)] = [(320, 180, 6, nil, nil), (640, 480, 2.25, nil, nil), (320, 180, 3, 100, 50), (320, 180, 1, nil, nil),
            (320, 180, 1.5, nil, nil), (320, 180, 1.9, nil, nil), (320, 180, 2, nil, nil), (320, 180, 2.1, nil, nil), (320, 180, 2.25, nil, nil), (320, 180, 2.5, nil, nil),
            (320, 180, 3.7, nil, nil), (320, 180, 4, nil, nil), (1280, 720, 1.5, nil, nil), (1920, 1080, 1, nil, nil)]
        var lines: [String] = []
        for (w, h, total, fx, fy) in cases {
            let url = try await plate(dir, w, h)
            let a = try await MediaProbe.inspect(url)
            let fit = min(1920.0 / Double(w), 1080.0 / Double(h)), clipScale = total / fit
            let pw = Double(w) * total, ph = Double(h) * total
            // offsets making the expected rectangle integral (centre placement + offset)
            let ox = fx ?? (pw / 2).truncatingRemainder(dividingBy: 1), oy = fy ?? (ph / 2).truncatingRemainder(dividingBy: 1)
            let tr = ClipTransform(scale: clipScale, x: ox, y: oy)
            var t = try Timeline().registering(a).inserting(media: a.id, clipID: UUID())
            if tr != .identity, let c = t.clips.first?.id { t = try t.settingTransform(clip: c, tr) }
            let rect = CompositionPlanner.displayRect(a, tr, render: CGSize(width: 1920, height: 1080))
            let x0 = Int(rect.minX.rounded()), y0 = Int(rect.minY.rounded()), x1 = Int(rect.maxX.rounded()), y1 = Int(rect.maxY.rounded())
            // ClipTransform stores the scale in micro units: rectangles within 0.01 px of integers are measured on the rounded rectangle
            guard abs(rect.minX - CGFloat(x0)) < 0.01, abs(rect.minY - CGFloat(y0)) < 0.01, abs(rect.maxX - CGFloat(x1)) < 0.01, abs(rect.maxY - CGFloat(y1)) < 0.01 else {
                lines.append("\(w)x\(h) ×\(total): rect \(rect) not integral — skipped"); continue }
            let plan = try await CompositionPlanner.plan(t, media: [a.id: a])
            // product = the rendering composition (ProductFrameCompositor); builtin = the structural built-in composition (pre-task-251 rendering)
            let variantsE: [(String, AVVideoComposition)] = [("product", plan.renderingVideoComposition), ("builtin", plan.videoComposition)]
            for (vname, vc) in variantsE {
                let read: [Int: Planes]
                do { read = try await preEncodeFrames(plan, [5], videoComposition: vc).0 } catch { lines.append("\(w)x\(h) ×\(total) \(vname): reader error \(error)"); continue }
                guard let p = read[5] else { lines.append("\(w)x\(h) ×\(total) \(vname): no frame"); continue }
                let source = p.luma(x0 + (x1 - x0) / 2, y0 + (y1 - y0) / 2)
                func cov(_ x: Int, _ y: Int) -> Bool { abs(p.luma(x, y) - source) <= 4 }
                let left = (y0..<y1).filter { !cov(x0, $0) }.count, right = (y0..<y1).filter { !cov(x1 - 1, $0) }.count
                let top = (x0..<x1).filter { !cov($0, y0) }.count, bottom = (x0..<x1).filter { !cov($0, y1 - 1) }.count
                var inside = 0, outside = 0
                for yy in y0..<y1 { for xx in x0..<x1 where !cov(xx, yy) { inside += 1 } }
                for yy in 0..<1080 { for xx in 0..<1920 where (xx < x0 || xx >= x1 || yy < y0 || yy >= y1) && p.luma(xx, yy) > 24 { outside += 1 } }
                let my = y0 + (y1 - y0) / 2, mx = x0 + (x1 - x0) / 2
                func lv(_ x: Int, _ y: Int) -> String { x >= 0 && y >= 0 && x < 1920 && y < 1080 ? "\(p.luma(x, y))" : "-" }
                let row = "\(w)x\(h) ×\(total) rect x \(x0)..<\(x1) y \(y0)..<\(y1) \(vname): centre \(source) edges L\(left) R\(right) T\(top) B\(bottom) inside \(inside) outside \(outside)"
                    + " | x[\(x1 - 2),\(x1 - 1),\(x1)] = \(lv(x1 - 2, my)),\(lv(x1 - 1, my)),\(lv(x1, my)) y[\(y1 - 2),\(y1 - 1),\(y1)] = \(lv(mx, y1 - 2)),\(lv(mx, y1 - 1)),\(lv(mx, y1))"
                    + " x[\(x0 - 1),\(x0)] = \(lv(x0 - 1, my)),\(lv(x0, my)) y[\(y0 - 1),\(y0)] = \(lv(mx, y0 - 1)),\(lv(mx, y0))"
                lines.append(row)
                report.note("E.\(w)x\(h)x\(total).\(vname)", row)
                // historical CompositionEdgeCoverageTests rule (tolerance 4, black ≤ 24): every pixel of the rectangle is source, none outside
                if vname == "product" { report.check("E.\(w)x\(h)x\(total).product.fullCoverage", inside == 0 && outside == 0, row) }
                if [(320, 180, 6.0), (640, 480, 2.25), (320, 180, 3.0)].contains(where: { $0.0 == w && $0.1 == h && $0.2 == total }) {
                    report.note("E.historical.\(w)x\(h)x\(total).\(vname)", "\(inside > 0 ? "DEFECT_PRESENT" : "DEFECT_ABSENT"): inside \(inside) L\(left) R\(right) T\(top) B\(bottom) outside \(outside) (historical inside 2999/2519/1499)")
                }
            }
            report.note("E.rows", lines.joined(separator: "\n")); report.save()
        }
        // Preview item output for the 6× case (same compositor; checks that Preview shows the same edge)
        if let url = try? await plate(dir, 320, 180), let a = try? await MediaProbe.inspect(url) {
            let t = try Timeline().registering(a).placing(media: a.id, at: 0, videoLane: Lane.videoID, audioLane: nil)
            s.loadTimelineForTest(t)
            if await ExportContractSelfTest.waitPreview(s, box), let p = await previewFrames(s, box, [5]).0[5] {
                let src = p.luma(960, 540)
                let right = (0..<1080).filter { abs(p.luma(1919, $0) - src) > 4 }.count, bottom = (0..<1920).filter { abs(p.luma($0, 1079) - src) > 4 }.count
                lines.append("PREVIEW item output 320x180 ×6 frame 5: right column not source \(right)/1080, bottom row \(bottom)/1920")
            }
        }
        report.note("E.rows", lines.joined(separator: "\n"))
        let c = ProductFrameCompositor.snapshot()
        report.note("P.productCompositorCounters", "rendered \(c.rendered) retagged \(c.retagged) failed \(c.failed) mean render \(c.rendered > 0 ? String(format: "%.2f ms", Double(c.renderNanos) / Double(c.rendered) / 1e6) : "-") firstRetag \(c.firstRetag ?? "-") firstFailure \(c.firstFailure ?? "-")")
        report.check("P.productCompositorNoFailures", c.failed == 0 && c.rendered > 0, "rendered \(c.rendered) failed \(c.failed) \(c.firstFailure ?? "")")
    }
}
#endif
