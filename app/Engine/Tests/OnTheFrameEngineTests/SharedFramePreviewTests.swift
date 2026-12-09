import AVFoundation
import CoreMedia
import CoreVideo
import CryptoKit
import Foundation
@testable import OnTheFrameEngine
import OTFDevSupport
import XCTest

/// SP-EXPORT-E4D-P1-PRODUCTION-PREVIEW-MINIMAL-INTEGRATION-158 (D-051): P1 base-video Preview adapter, selection and request lifecycle.
/// WRITTEN IN TASK 158 — NOT EXECUTED (compilation and test execution need separate owner approval).
///
/// - A. Eligibility: format-description classification (synthetic descriptions) and structural plan checks (synthetic plans, no I/O).
/// - B. Plan preservation and E. rendering equivalence: need the task-117 independent fixture SD709.mp4 (`OTF_IND_FIXTURES`, the same fixture
///   family as task 155); skipped without it. Rendering equivalence compares the P1 compositor with the canonical `SourceColorNormalizer.render`
///   and with the unchanged DEBUG S1 compositor — no new tolerance; byte equality is the expectation because both call the same render.
/// - C. Path selection and D. lifecycle: deterministic, framework-free (they do not prove real AVFoundation lifecycle behaviour; that is P2).
final class SharedFramePreviewTests: XCTestCase {

    // MARK: helpers

    static let size = CGSize(width: 1920, height: 1080)
    static let fd = CMTime(value: 1, timescale: 30)
    /// Task 117 fixture placement used by SourceColorNormalizerTests (640×480 → 1440×1080, pillarboxed at x = 240).
    static let fit = CGAffineTransform(scaleX: 2.25, y: 2.25).concatenating(CGAffineTransform(translationX: 240, y: 0))

    func desc(codec: CMVideoCodecType = kCMVideoCodecType_H264, _ ext: [String: Any]) throws -> CMFormatDescription {
        var d: CMFormatDescription?
        let st = CMVideoFormatDescriptionCreate(allocator: kCFAllocatorDefault, codecType: codec, width: 1920, height: 1080,
                                                extensions: ext as CFDictionary, formatDescriptionOut: &d)
        XCTAssertEqual(st, noErr)
        return try XCTUnwrap(d)
    }
    var tagged709: [String: Any] {
        [kCMFormatDescriptionExtension_ColorPrimaries as String: kCMFormatDescriptionColorPrimaries_ITU_R_709_2 as String,
         kCMFormatDescriptionExtension_TransferFunction as String: kCMFormatDescriptionTransferFunction_ITU_R_709_2 as String,
         kCMFormatDescriptionExtension_YCbCrMatrix as String: kCMFormatDescriptionYCbCrMatrix_ITU_R_709_2 as String,
         kCMFormatDescriptionExtension_FullRangeVideo as String: false]
    }
    func reason(_ r: Result<SourceColorDeclaration, SharedFramePreviewRejection>) -> SharedFramePreviewIneligibility? {
        if case .failure(let x) = r { return x.reason }; return nil
    }

    func instruction(_ range: CMTimeRange, layers: [AVMutableVideoCompositionLayerInstruction]) -> AVMutableVideoCompositionInstruction {
        let ins = AVMutableVideoCompositionInstruction()
        ins.timeRange = range
        ins.backgroundColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
        ins.layerInstructions = layers
        return ins
    }
    func layer(_ trackID: CMPersistentTrackID, _ t: CGAffineTransform = SharedFramePreviewTests.fit, at time: CMTime = .zero) -> AVMutableVideoCompositionLayerInstruction {
        let li = AVMutableVideoCompositionLayerInstruction()
        li.trackID = trackID
        li.setTransform(t, at: time)
        return li
    }
    /// Synthetic plan around an empty composition (structural checks only).
    func plan(_ instructions: [any AVVideoCompositionInstructionProtocol], renderSize: CGSize = size, frameDuration: CMTime = fd,
              custom: Bool = false, hasVideo: Bool = true, imageOnly: Bool = false, composition: AVComposition = AVMutableComposition(),
              assets: [AVURLAsset] = []) -> PlannedComposition {
        let vc = AVMutableVideoComposition()
        vc.renderSize = renderSize
        vc.frameDuration = frameDuration
        vc.instructions = instructions
        if custom { vc.customVideoCompositorClass = SharedFramePreviewCompositor.self }
        return PlannedComposition(imagePreviewOnly: imageOnly, composition: composition, videoComposition: vc.copy() as! AVVideoComposition,
                                  durationFrames: 30, settings: .m1, hasAudio: false, audioMix: nil, hasVideo: hasVideo, assets: assets)
    }
    var oneSecond: CMTimeRange { CMTimeRange(start: .zero, duration: CMTime(value: 30, timescale: 30)) }

    // MARK: A. eligibility — format descriptions (WRITTEN — NOT EXECUTED)

    func testExplicitBT709VideoRangeH264IsTheOnlyEligibleDeclaration() throws {
        XCTAssertEqual(try SharedFramePreview.classify(desc(tagged709)).get(), .bt709)
    }

    func testMissingColorTagsAreRejectedWithoutGuessing() throws {
        for key in [kCMFormatDescriptionExtension_ColorPrimaries, kCMFormatDescriptionExtension_TransferFunction,
                    kCMFormatDescriptionExtension_YCbCrMatrix, kCMFormatDescriptionExtension_FullRangeVideo] {
            var e = tagged709; e.removeValue(forKey: key as String)
            XCTAssertEqual(reason(SharedFramePreview.classify(try desc(e))), .missingColorDeclaration, "missing \(key)")
        }
        XCTAssertEqual(reason(SharedFramePreview.classify(try desc([:]))), .missingColorDeclaration)
    }

    func testUnsupportedRangeColourCodecAndBitDepthAreRejected() throws {
        var e = tagged709; e[kCMFormatDescriptionExtension_FullRangeVideo as String] = true
        XCTAssertEqual(reason(SharedFramePreview.classify(try desc(e))), .unsupportedRange)
        e = tagged709; e[kCMFormatDescriptionExtension_TransferFunction as String] = kCMFormatDescriptionTransferFunction_SMPTE_ST_2084_PQ as String
        XCTAssertEqual(reason(SharedFramePreview.classify(try desc(e))), .unsupportedTransfer)
        e = tagged709; e[kCMFormatDescriptionExtension_ColorPrimaries as String] = kCMFormatDescriptionColorPrimaries_P3_D65 as String
        XCTAssertEqual(reason(SharedFramePreview.classify(try desc(e))), .unsupportedPrimaries)
        // S1 accepts SMPTE-C / BT.601, but P1 keeps them out (unit-level evidence only; D6 stays OPEN).
        e = tagged709; e[kCMFormatDescriptionExtension_ColorPrimaries as String] = kCMFormatDescriptionColorPrimaries_SMPTE_C as String
        XCTAssertEqual(reason(SharedFramePreview.classify(try desc(e))), .unsupportedPrimaries)
        e = tagged709; e[kCMFormatDescriptionExtension_YCbCrMatrix as String] = kCMFormatDescriptionYCbCrMatrix_ITU_R_601_4 as String
        XCTAssertEqual(reason(SharedFramePreview.classify(try desc(e))), .unsupportedMatrix)
        XCTAssertEqual(reason(SharedFramePreview.classify(try desc(codec: kCMVideoCodecType_HEVC, tagged709))), .unsupportedCodec)
        e = tagged709; e[kCMFormatDescriptionExtension_BitsPerComponent as String] = 10
        XCTAssertEqual(reason(SharedFramePreview.classify(try desc(e))), .unsupportedBitDepth)
        e = tagged709; e[kCMFormatDescriptionExtension_BitsPerComponent as String] = 8
        XCTAssertEqual(try SharedFramePreview.classify(desc(e)).get(), .bt709)
    }

    func testDisagreeingFormatDescriptionsInOneTrackAreAmbiguous() throws {
        var other = tagged709; other[kCMFormatDescriptionExtension_FullRangeVideo as String] = true
        XCTAssertEqual(reason(SharedFramePreview.trackDeclaration([try desc(tagged709), try desc(other)])), .unsupportedRange)
        XCTAssertEqual(try SharedFramePreview.trackDeclaration([try desc(tagged709), try desc(tagged709)]).get(), .bt709)
        XCTAssertEqual(reason(SharedFramePreview.trackDeclaration([])), .missingColorDeclaration)
    }

    // MARK: A. eligibility — plan structure (WRITTEN — NOT EXECUTED)

    func structural(_ p: PlannedComposition) -> SharedFramePreviewIneligibility? { SharedFramePreview.structuralRejection(p)?.reason }

    func testStructuralEnvelope() {
        let one = [instruction(oneSecond, layers: [layer(1)])]
        XCTAssertNil(structural(plan(one)), "single static fit layer at 1920×1080, 1/30 is inside the envelope")
        XCTAssertNil(structural(plan([instruction(oneSecond, layers: [])])), "gap (black, no layers) is inside the envelope")
        XCTAssertEqual(structural(plan(one, imageOnly: true)), .imagePreviewPlan)
        XCTAssertEqual(structural(plan(one, hasVideo: false)), .noVideo)
        XCTAssertEqual(structural(plan(one, custom: true)), .customCompositor)
        XCTAssertEqual(structural(plan(one, renderSize: CGSize(width: 1280, height: 720))), .renderConfiguration)
        XCTAssertEqual(structural(plan(one, frameDuration: CMTime(value: 1, timescale: 25))), .renderConfiguration)
        XCTAssertEqual(structural(plan([instruction(oneSecond, layers: [layer(1), layer(2)])])), .multipleLayers)
        XCTAssertEqual(structural(plan([SharedFramePreviewInstruction(timeRange: oneSecond, layers: [])])), .unsupportedInstruction)
        let red = instruction(oneSecond, layers: [layer(1)]); red.backgroundColor = CGColor(red: 1, green: 0, blue: 0, alpha: 1)
        XCTAssertEqual(structural(plan([red])), .unsupportedInstruction)
    }

    func testRampsCropsAndGeometryOutsideTheEnvelopeAreRejected() {
        let ramp = AVMutableVideoCompositionLayerInstruction(); ramp.trackID = 1
        ramp.setTransformRamp(fromStart: Self.fit, toEnd: Self.fit.translatedBy(x: 10, y: 0), timeRange: oneSecond)
        XCTAssertEqual(structural(plan([instruction(oneSecond, layers: [ramp])])), .transformRamp)
        let late = layer(1); late.setTransform(Self.fit.translatedBy(x: 2, y: 0), at: CMTime(value: 15, timescale: 30))
        XCTAssertEqual(structural(plan([instruction(oneSecond, layers: [late])])), .transformRamp, "a change inside the instruction")
        let fade = layer(1); fade.setOpacity(0.5, at: .zero)
        XCTAssertEqual(structural(plan([instruction(oneSecond, layers: [fade])])), .opacityRamp)
        let crop = layer(1); crop.setCropRectangle(CGRect(x: 0, y: 0, width: 320, height: 240), at: .zero)
        XCTAssertEqual(structural(plan([instruction(oneSecond, layers: [crop])])), .cropRamp)
        let rot = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 1080, ty: 0)
        XCTAssertEqual(structural(plan([instruction(oneSecond, layers: [layer(1, rot)])])), .unsupportedGeometry)
        XCTAssertEqual(structural(plan([instruction(oneSecond, layers: [layer(1, Self.fit.translatedBy(x: 0.25, y: 0))])])), .unsupportedGeometry)
        XCTAssertEqual(structural(plan([instruction(oneSecond, layers: [layer(1, CGAffineTransform(scaleX: -1, y: 1))])])), .unsupportedGeometry)
    }

    func testStructurallyValidPlanWithoutSourceSegmentIsIneligibleNotAdapted() async {
        guard case .ineligible(let r) = await SharedFramePreview.adapt(plan([instruction(oneSecond, layers: [layer(1)])])) else {
            return XCTFail("a layer without a composition track must not be adapted")
        }
        XCTAssertEqual(r.reason, .missingSourceSegment)
    }

    /// Generated parity fixtures: an untagged source anywhere makes the COMPLETE plan ineligible (no partial adaptation).
    func testMixedEligibleAndUntaggedSourcesKeepTheWholePlanOnTheExistingPath() async throws {
        let dir = ExportEndToEndTests.root.appendingPathComponent("parity-fixtures")
        try await ParityFixtures.ensureAll(in: dir)
        let tagged = AVURLAsset(url: dir.appendingPathComponent(ParityFixtures.hd709.file))
        let untagged = AVURLAsset(url: dir.appendingPathComponent(ParityFixtures.hdUntagged.file))
        let comp = AVMutableComposition()
        let track = try XCTUnwrap(comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid))
        let second = CMTimeRange(start: .zero, duration: CMTime(value: 30, timescale: 30))
        let taggedTracks = try await tagged.loadTracks(withMediaType: .video)
        let untaggedTracks = try await untagged.loadTracks(withMediaType: .video)
        try track.insertTimeRange(second, of: try XCTUnwrap(taggedTracks.first), at: .zero)
        try track.insertTimeRange(second, of: try XCTUnwrap(untaggedTracks.first), at: second.end)
        let ins = [instruction(second, layers: [layer(track.trackID, .identity)]),
                   instruction(CMTimeRange(start: second.end, duration: second.duration), layers: [layer(track.trackID, .identity, at: second.end)])]
        let p = plan(ins, composition: comp, assets: [tagged, untagged])
        switch await SharedFramePreview.adapt(p) {
        case .adapted: XCTFail("an untagged segment must keep the whole plan on the existing path")
        case .ineligible(let r): XCTAssertEqual(r.reason, .missingColorDeclaration, r.detail)
        case .failed(let d): XCTFail("ineligibility must not be reported as an adaptation failure: \(d)")
        }
        XCTAssertNil(p.videoComposition.customVideoCompositorClass, "the native plan is never modified")
    }

    // MARK: B. plan preservation and E. rendering equivalence (task-117 fixture; WRITTEN — NOT EXECUTED)

    func sd709() throws -> AVURLAsset {
        guard let p = ProcessInfo.processInfo.environment["OTF_IND_FIXTURES"] else { throw XCTSkip("OTF_IND_FIXTURES not set (task-117 fixtures)") }
        return AVURLAsset(url: URL(fileURLWithPath: p, isDirectory: true).appendingPathComponent("SD709.mp4"))
    }
    func fixturePlan() async throws -> PlannedComposition {
        let asset = try sd709()
        let comp = AVMutableComposition()
        let track = try XCTUnwrap(comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid))
        let sourceTracks = try await asset.loadTracks(withMediaType: .video)
        try track.insertTimeRange(oneSecond, of: try XCTUnwrap(sourceTracks.first), at: .zero)
        return plan([instruction(oneSecond, layers: [layer(track.trackID)])], composition: comp, assets: [asset])
    }

    func testEligibleFixtureIsAdaptedWithoutChangingTheNativePlan() async throws {
        let p = try await fixturePlan()
        let before = (p.videoComposition.instructions.count, p.videoComposition.renderSize, p.videoComposition.frameDuration, p.composition.tracks.count)
        guard case .adapted(let vc, let summary) = await SharedFramePreview.adapt(p) else { return XCTFail("SD709 fixture plan must be eligible") }
        XCTAssertEqual(vc.customVideoCompositorClass.map { ObjectIdentifier($0) }, ObjectIdentifier(SharedFramePreviewCompositor.self))
        XCTAssertEqual(vc.renderSize, p.videoComposition.renderSize)
        XCTAssertEqual(vc.frameDuration, p.videoComposition.frameDuration)
        XCTAssertEqual(summary, SharedFramePreviewSummary(instructionCount: 1, layerCount: 1, declaration: "BT.709/BT.709/BT.709 video range"))
        let native = try XCTUnwrap(p.videoComposition.instructions.first as? AVVideoCompositionInstruction)
        let adapted = try XCTUnwrap(vc.instructions.first as? SharedFramePreviewInstruction)
        XCTAssertEqual(adapted.timeRange, native.timeRange)
        XCTAssertEqual(adapted.layers, [.init(trackID: native.layerInstructions[0].trackID, transform: Self.fit, declaration: .bt709)])
        XCTAssertEqual(adapted.requiredSourceTrackIDs?.count, 1)
        // native plan untouched
        XCTAssertNil(p.videoComposition.customVideoCompositorClass)
        XCTAssertEqual(before.0, p.videoComposition.instructions.count); XCTAssertEqual(before.1, p.videoComposition.renderSize)
        XCTAssertEqual(before.2, p.videoComposition.frameDuration); XCTAssertEqual(before.3, p.composition.tracks.count)
        XCTAssertTrue(p.videoComposition.instructions.first is AVVideoCompositionInstruction)
    }

    /// Frames through AVAssetReaderVideoCompositionOutput (the same composition adapter path a Preview item uses), keyed by frame index.
    func readFrames(_ comp: AVComposition, _ vc: AVVideoComposition, frames: Set<Int>) async throws -> [Int: CVPixelBuffer] {
        let reader = try AVAssetReader(asset: comp)
        let out = AVAssetReaderVideoCompositionOutput(videoTracks: try await comp.loadTracks(withMediaType: .video),
                                                      videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
        out.videoComposition = vc; out.alwaysCopiesSampleData = true
        reader.add(out); XCTAssertTrue(reader.startReading())
        var got: [Int: CVPixelBuffer] = [:]
        while let sb = out.copyNextSampleBuffer() {
            let t = CMSampleBufferGetPresentationTimeStamp(sb)
            let k = Int(t.value * 30 / Int64(t.timescale))
            XCTAssertEqual(t.value * 30, Int64(k) * Int64(t.timescale), "frame time on the 1/30 grid")
            if frames.contains(k), let pb = CMSampleBufferGetImageBuffer(sb) { got[k] = pb }
        }
        XCTAssertEqual(reader.status, .completed, "\(String(describing: reader.error))")
        return got
    }
    /// Visible 420v bytes only (Y 1080 × 1920, then CbCr 540 × 1920; row padding excluded) — the task 152–155 canonical representation.
    func visible(_ pb: CVPixelBuffer) -> [UInt8] {
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        var bytes: [UInt8] = []
        for (plane, rows) in [(0, 1080), (1, 540)] {
            let base = CVPixelBufferGetBaseAddressOfPlane(pb, plane)!.assumingMemoryBound(to: UInt8.self), bpr = CVPixelBufferGetBytesPerRowOfPlane(pb, plane)
            for y in 0..<rows { bytes.append(contentsOf: UnsafeBufferPointer(start: base + y * bpr, count: 1920)) }
        }
        return bytes
    }

    func testP1FramesEqualTheCanonicalNormalizerAndTheDEBUGBaseline() async throws {
        let p = try await fixturePlan()
        guard case .adapted(let vc, _) = await SharedFramePreview.adapt(p) else { return XCTFail("fixture must be eligible") }
        let ks: Set<Int> = [5, 15]
        let p1 = try await readFrames(p.composition, vc, frames: ks)
        // Canonical render: the same decoded source frames through SourceColorNormalizer directly (no compositor shell).
        let asset = try sd709()
        let reader = try AVAssetReader(asset: asset)
        let sourceTracks = try await asset.loadTracks(withMediaType: .video)
        let src = AVAssetReaderTrackOutput(track: try XCTUnwrap(sourceTracks.first),
                                           outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
        reader.add(src); XCTAssertTrue(reader.startReading())
        var source: [Int: CVPixelBuffer] = [:]
        var allSource: [Int: CVPixelBuffer] = [:]   // Task 161 diagnostics: every decoded frame (source identity by content)
        while let sb = src.copyNextSampleBuffer() {
            let t = CMSampleBufferGetPresentationTimeStamp(sb), k = Int((t.seconds * 30).rounded())
            if ks.contains(k), let pb = CMSampleBufferGetImageBuffer(sb) { source[k] = pb }
            if let pb = CMSampleBufferGetImageBuffer(sb) { allSource[k] = pb }
        }
        let n = try SourceColorNormalizer()
        // Task 161 (owner approval A): test-only diagnostics, recorded BEFORE the unchanged assertions below. Its only assertions are the existing
        // readFrames grid/status checks on the diagnostic read; diagnostic errors are printed, never thrown past this point.
        do { try await diagnoseEquivalence(p: p, vc: vc, ks: ks, p1: p1, readerSources: allSource, normalizer: n) }
        catch { print("OTF-T161-DIAG error \(error)") }
        // Task 162 (owner approval A): the direct-render reference source is decoded with alwaysCopiesSampleData = false (the task 117
        // decode_ind.swift procedure) and must equal the independent ref-SD709.yuv bytes exactly before it is used. The default (true)
        // decode is recorded for comparison only. Everything else about the two decodes is identical.
        let reference = try independentReference709(ks)
        let decodedTrue = try await decodeReferenceSource(asset, alwaysCopiesSampleData: true, frames: ks, normalizer: n)
        let decodedFalse = try await decodeReferenceSource(asset, alwaysCopiesSampleData: false, frames: ks, normalizer: n)
        var t162: [String: Any] = [:]
        for k in ks.sorted() {
            let ref = try XCTUnwrap(reference[k], "independent reference frame \(k)")
            let f = try XCTUnwrap(decodedFalse[k], "alwaysCopiesSampleData=false decode of frame \(k)")
            let t = decodedTrue[k]
            XCTAssertEqual(f.pts, CMTime(value: CMTimeValue(k * 20), timescale: 600), "frame \(k) source PTS")
            XCTAssertTrue(f.planes == ref, "frame \(k): alwaysCopiesSampleData=false source must equal ref-SD709.yuv exactly " +
                          "(Y \(T161Diag.stats(f.planes.first ?? [], ref[0])), CbCr \(T161Diag.stats(f.planes.dropFirst().first ?? [], ref[1])))")
            XCTAssertTrue(f.planes == f.planesAfterDecode, "frame \(k): false-decode source bytes unchanged after the read loop")
            let entry: [String: Any] = [
                "reference": ref.map { T161Diag.sha($0) },
                "falseReader": f.record, "trueReader": T161Diag.orNA(t?.record),
                "falseReader_vs_reference": T161Diag.planeStats(f.planes, ref),
                "trueReader_vs_reference": T161Diag.orNA(t.map { T161Diag.planeStats($0.planes, ref) }),
                "trueReader_vs_falseReader": T161Diag.orNA(t.map { T161Diag.planeStats($0.planes, f.planes) }),
                "p1Out": T161Diag.orNA(p1[k].map { T161Diag.planeBytes($0).map { T161Diag.sha($0) } }),
                "directFalseOut": T161Diag.planeBytes(f.direct).map { T161Diag.sha($0) },
                "directTrueOut": T161Diag.orNA(t.map { T161Diag.planeBytes($0.direct).map { T161Diag.sha($0) } }),
            ]
            t162["frame\(k)"] = entry
        }
        for k in ks.sorted() {
            let frame = try XCTUnwrap(p1[k], "P1 frame \(k)")
            let direct = try XCTUnwrap(decodedFalse[k]?.direct, "direct render from the validated reference decode, frame \(k)")
            XCTAssertEqual(CVPixelBufferGetPixelFormatType(frame), kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange)
            XCTAssertEqual(CVPixelBufferGetWidth(frame), 1920); XCTAssertEqual(CVPixelBufferGetHeight(frame), 1080)
            XCTAssertTrue(visible(frame) == visible(direct), "P1 frame \(k) must equal the canonical normalizer render byte for byte")
        }
        // Task 258 (owner approval E, D-081): the task 158 "P1 = DEBUG S1" equality encoded the default Core Image edge (D-064 defect) and is
        // replaced by the equality above (P1 = canonical render with the product edge rule) and the S1 check below. P1 = ProductFrameCompositor
        // is verified on planner-built plans in Task258Tests (P1/P2): this hand-built fixture has no rendering composition, so its
        // renderingVideoComposition is the built-in compositor (the first Task 258 amendment compared against it: HARNESS_FAILURE, G1).
        #if DEBUG
        // Historical DEBUG S1 compositor (task 129–155 baseline, unchanged) on the same plan: still equal to its own default-edge canonical render.
        let debugPlan = try await p.replacingVideoCompositionWithSourceNormalizer()
        let s1 = try await readFrames(debugPlan.composition, debugPlan.videoComposition, frames: ks)
        for k in ks.sorted() {
            XCTAssertTrue(T161Diag.planeBytes(try XCTUnwrap(s1[k])) == (try XCTUnwrap(Self.defaultEdgeDirect[k])), "DEBUG S1 frame \(k) must equal the default-edge canonical normalizer render")
            t162["s1Out_frame\(k)"] = T161Diag.orNA(s1[k].map { T161Diag.planeBytes($0).map { T161Diag.sha($0) } })
        }
        #endif
        T161Diag.emit(t162, tag: "OTF-T162-REF")
        if let d = try? JSONSerialization.data(withJSONObject: t162, options: [.prettyPrinted, .sortedKeys]) {
            try? d.write(to: ExportEndToEndTests.root.appendingPathComponent("t162-reference-decode.json"))
        }
    }

    /// Task 162: the independent task-117 reference (ref-SD709.yuv, I420 8-bit video range 640×480, 30 frames) as visible 420v planes
    /// (Y, then Cb/Cr interleaved as in the bi-planar buffer). Read only; never used as a render input.
    func independentReference709(_ ks: Set<Int>) throws -> [Int: [[UInt8]]] {
        guard let p = ProcessInfo.processInfo.environment["OTF_IND_FIXTURES"] else { throw XCTSkip("OTF_IND_FIXTURES not set (task-117 fixtures)") }
        let data = [UInt8](try Data(contentsOf: URL(fileURLWithPath: p, isDirectory: true).appendingPathComponent("ref-SD709.yuv")))
        let w = 640, h = 480, frameSize = w * h * 3 / 2
        XCTAssertEqual(data.count, frameSize * 30, "ref-SD709.yuv size")
        var out: [Int: [[UInt8]]] = [:]
        for k in ks where data.count >= (k + 1) * frameSize {
            let base = k * frameSize, ySize = w * h, cSize = w * h / 4
            let y = Array(data[base..<(base + ySize)])
            var c = [UInt8](repeating: 0, count: 2 * cSize)
            for i in 0..<cSize { c[2 * i] = data[base + ySize + i]; c[2 * i + 1] = data[base + ySize + cSize + i] }
            out[k] = [y, c]
        }
        return out
    }

    /// Task 258: the default-edge direct render per frame (the DEBUG S1 compositor's own canonical reference).
    nonisolated(unsafe) static var defaultEdgeDirect: [Int: [[UInt8]]] = [:]
    struct DecodedSource {
        let pts: CMTime
        let planes: [[UInt8]]             // snapshot taken immediately, before the next copyNextSampleBuffer
        let planesAfterDecode: [[UInt8]]  // same buffer re-read after the loop (reuse check)
        let direct: CVPixelBuffer         // direct normalizer render made immediately from this buffer
        let record: [String: Any]
    }

    /// Task 162: one AVAssetReaderTrackOutput decode of SD709 with the given alwaysCopiesSampleData; all other settings as the existing
    /// direct path (420v output settings). Each wanted frame is snapshotted and rendered before the reader advances.
    func decodeReferenceSource(_ asset: AVURLAsset, alwaysCopiesSampleData copies: Bool, frames ks: Set<Int>,
                               normalizer n: SourceColorNormalizer) async throws -> [Int: DecodedSource] {
        let reader = try AVAssetReader(asset: asset)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let output = AVAssetReaderTrackOutput(track: try XCTUnwrap(tracks.first),
                                              outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
        output.alwaysCopiesSampleData = copies
        reader.add(output); XCTAssertTrue(reader.startReading())
        var got: [Int: (CMTime, [[UInt8]], CVPixelBuffer, CVPixelBuffer, [String: Any])] = [:]
        var count = 0
        while let sb = output.copyNextSampleBuffer() {
            count += 1
            let t = CMSampleBufferGetPresentationTimeStamp(sb), k = Int((t.seconds * 30).rounded())
            guard ks.contains(k), let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
            let planes = T161Diag.planeBytes(pb)
            // Task 258 (owner approval E, D-081): the canonical direct render uses the product edge rule that P1 now shares with Export.
            let (direct, _) = try n.render(layers: [NormalizerLayer(pixelBuffer: pb, declaration: .bt709, transform: Self.fit, opacity: 1, fullRectangleEdges: true)])
            let (directDefaultEdges, _) = try n.render(layers: [NormalizerLayer(pixelBuffer: pb, declaration: .bt709, transform: Self.fit, opacity: 1)])
            Self.defaultEdgeDirect[k] = T161Diag.planeBytes(directDefaultEdges)
            var rec = T161Diag.describe(pb)
            rec["alwaysCopiesSampleData"] = copies
            rec["pts"] = "\(t.value)/\(t.timescale)"
            rec["planeSHA256"] = planes.map { T161Diag.sha($0) }
            got[k] = (t, planes, pb, direct, rec)
        }
        XCTAssertEqual(reader.status, .completed, "\(String(describing: reader.error))")
        var out: [Int: DecodedSource] = [:]
        for (k, g) in got {
            var rec = g.4
            rec["decodedSampleCount"] = count
            let after = T161Diag.planeBytes(g.2)
            rec["unchangedAfterDecode"] = after == g.1
            out[k] = DecodedSource(pts: g.0, planes: g.1, planesAfterDecode: after, direct: g.3, record: rec)
        }
        return out
    }

    /// Task 161: isolates the P1-vs-direct difference one variable at a time. Four renders with ONE normalizer instance (`n`):
    /// ctxComp (render-context buffer + compositor-delivered source, = P1 shape), ctxReader (render-context buffer + reader-decoded source),
    /// ownComp (normalizer-allocated buffer + compositor source), ownReader (normalizer-allocated buffer + reader source, = the direct path).
    /// The compositor-side renders run inside the test-only `T161CaptureCompositor` on the same composition and P1 instructions.
    func diagnoseEquivalence(p: PlannedComposition, vc: AVVideoComposition, ks: Set<Int>, p1: [Int: CVPixelBuffer],
                             readerSources: [Int: CVPixelBuffer], normalizer n: SourceColorNormalizer) async throws {
        T161CaptureCompositor.reset(readerSources: readerSources, normalizer: n)
        let diagVC = AVMutableVideoComposition()
        diagVC.customVideoCompositorClass = T161CaptureCompositor.self
        diagVC.renderSize = vc.renderSize
        diagVC.frameDuration = vc.frameDuration
        diagVC.instructions = vc.instructions
        let diagOut = try await readFrames(p.composition, diagVC.copy() as! AVVideoComposition, frames: ks)
        let readerHashes = readerSources.mapValues { (pb: CVPixelBuffer) -> String in T161Diag.sha(Array(T161Diag.planeBytes(pb).joined())) }
        for k in ks.sorted() {
            var rec: [String: Any] = ["frame": k, "requestedCompositionTime": "\(k)/30"]
            let cap = T161CaptureCompositor.capture(k)
            guard let cap else { rec["error"] = "no compositor capture"; T161Diag.emit(rec); continue }
            rec["compositorRequestTime"] = cap.compositionTime
            rec["compositorLayer"] = cap.layer
            rec["directLayer"] = "transform \(Self.fit) declaration \(SourceColorDeclaration.bt709)"
            rec["renderContext"] = cap.context
            rec["captureErrors"] = cap.errors
            let compSrcHash = T161Diag.sha(Array(cap.sourcePlanes.joined()))
            rec["compositorSource"] = cap.sourceInfo.merging(["planeSHA256": cap.sourcePlanes.map { T161Diag.sha($0) }]) { a, _ in a }
            rec["compositorSourceMatchesReaderFrames"] = readerHashes.filter { $0.value == compSrcHash }.keys.sorted()
            var ownReader: [[UInt8]] = []
            if let rs = readerSources[k] {
                let rsPlanes = T161Diag.planeBytes(rs)
                rec["readerSource"] = T161Diag.describe(rs).merging(["planeSHA256": rsPlanes.map { T161Diag.sha($0) }]) { a, _ in a }
                rec["compSource_vs_readerSource"] = T161Diag.planeStats(cap.sourcePlanes, rsPlanes)
                let (o, _) = try n.render(layers: [NormalizerLayer(pixelBuffer: rs, declaration: .bt709, transform: Self.fit, opacity: 1)])
                ownReader = T161Diag.planeBytes(o)
                rec["dest_ownReader_post"] = T161Diag.describe(o)
            } else { rec["readerSource"] = "NOT_AVAILABLE" }
            rec["dest_ctxComp_preRender"] = cap.ccPreInfo
            rec["dest_ctxComp_post"] = cap.ccInfo
            rec["dest_ownComp_post"] = cap.ocInfo
            let p1Planes = p1[k].map { T161Diag.planeBytes($0) } ?? []
            let diagPlanes = diagOut[k].map { T161Diag.planeBytes($0) } ?? []
            if let f = p1[k] { rec["p1_out"] = T161Diag.describe(f) }
            if let f = diagOut[k] { rec["diagReader_out"] = T161Diag.describe(f) }
            let outputs: [(String, [[UInt8]])] = [("p1Out", p1Planes), ("diagReaderOut", diagPlanes), ("ctxComp", cap.cc), ("ctxReader", cap.cr),
                                                   ("ownComp", cap.oc), ("ownReader", ownReader)]
            rec["outputPlaneSHA256"] = Dictionary(uniqueKeysWithValues: outputs.map { pair -> (String, [String]) in (pair.0, pair.1.map { T161Diag.sha($0) }) })
            rec["comparisons"] = [
                "p1Out_vs_ownReader (the failing assertion)": T161Diag.planeStats(p1Planes, ownReader),
                "p1Out_vs_diagReaderOut (replication)": T161Diag.planeStats(p1Planes, diagPlanes),
                "diagReaderOut_vs_ctxComp (reader-output post-processing)": T161Diag.planeStats(diagPlanes, cap.cc),
                "ctxComp_vs_ctxReader (source only, render-context destination)": T161Diag.planeStats(cap.cc, cap.cr),
                "ownComp_vs_ownReader (source only, normalizer-allocated destination)": T161Diag.planeStats(cap.oc, ownReader),
                "ctxComp_vs_ownComp (destination only, compositor source)": T161Diag.planeStats(cap.cc, cap.oc),
                "ctxReader_vs_ownReader (destination only, reader source)": T161Diag.planeStats(cap.cr, ownReader),
            ]
            T161Diag.emit(rec)
        }
    }

    // MARK: A2. complete-interval eligibility and non-finite geometry (Task 160, owner approvals B/C; WRITTEN — NOT EXECUTED)
    //
    // Each unsupported fixture is checked with an INDEPENDENT interior query (the SDK getter at a time strictly inside the instruction)
    // before the eligibility assertion, so a case cannot pass because the operation was not actually present. Explicit transform ramps
    // are separated by one-frame gaps (the SDK throws on overlapping transform ramps; adjacency is not exercised).

    func f(_ n: Int64) -> CMTime { CMTime(value: n, timescale: 30) }
    func span(_ a: Int64, _ b: Int64) -> CMTimeRange { CMTimeRange(start: f(a), end: f(b)) }
    /// Integral, axis-aligned alternative placement (tx 248) — inside the static envelope on its own.
    static let moved = fit.concatenating(CGAffineTransform(translationX: 8, y: 0))
    func structural(_ range: CMTimeRange, _ li: AVMutableVideoCompositionLayerInstruction) -> SharedFramePreviewIneligibility? {
        structural(plan([instruction(range, layers: [li])]))
    }
    func transformAt(_ li: AVVideoCompositionLayerInstruction, _ t: CMTime) -> (CGAffineTransform, CGAffineTransform, CMTimeRange)? {
        var s = CGAffineTransform.identity, e = CGAffineTransform.identity, r = CMTimeRange.invalid
        return li.getTransformRamp(for: t, start: &s, end: &e, timeRange: &r) ? (s, e, r) : nil
    }
    func opacityAt(_ li: AVVideoCompositionLayerInstruction, _ t: CMTime) -> (Float, Float)? {
        var s: Float = -1, e: Float = -1, r = CMTimeRange.invalid
        return li.getOpacityRamp(for: t, startOpacity: &s, endOpacity: &e, timeRange: &r) ? (s, e) : nil
    }
    func cropAt(_ li: AVVideoCompositionLayerInstruction, _ t: CMTime) -> (CGRect, CGRect)? {
        var s = CGRect.zero, e = CGRect.zero, r = CMTimeRange.invalid
        return li.getCropRectangleRamp(for: t, startCropRectangle: &s, endCropRectangle: &e, timeRange: &r) ? (s, e) : nil
    }

    func testStaticPlannerShapedTransformsRemainEligible() {
        XCTAssertNil(structural(oneSecond, layer(1)), "planner shape: one setTransform at the instruction start")
        let none = AVMutableVideoCompositionLayerInstruction(); none.trackID = 1
        XCTAssertNil(transformAt(none, f(15)), "precondition: no transform on the layer")
        XCTAssertNil(structural(oneSecond, none), "no transform set = documented identity, unchanged convention")
        // boundary: a different value that ends exactly at the instruction start does not apply inside it
        let before = layer(1, Self.moved, at: .zero); before.setTransform(Self.fit, at: f(30))
        XCTAssertEqual(transformAt(before, f(10))?.0, Self.moved, "precondition: moved before the instruction")
        XCTAssertNil(structural(span(30, 60), before))
        // boundary: a change exactly at the instruction end is outside it (half-open interval)
        let after = layer(1); after.setTransform(Self.moved, at: f(30))
        XCTAssertEqual(transformAt(after, f(45))?.0, Self.moved, "precondition: moved after the instruction")
        XCTAssertNil(structural(oneSecond, after))
    }

    func testIntermediateTransformChangesAnywhereInTheInstructionAreRejected() {
        // 1. explicit ramps: flat fit at both outer ends, a hidden excursion in the middle (endpoint probes would see fit…fit)
        let hidden = AVMutableVideoCompositionLayerInstruction(); hidden.trackID = 1
        hidden.setTransformRamp(fromStart: Self.fit, toEnd: Self.fit, timeRange: span(0, 10))
        hidden.setTransformRamp(fromStart: Self.fit, toEnd: Self.moved, timeRange: span(11, 15))
        hidden.setTransformRamp(fromStart: Self.moved, toEnd: Self.fit, timeRange: span(16, 20))
        hidden.setTransformRamp(fromStart: Self.fit, toEnd: Self.fit, timeRange: span(21, 30))
        XCTAssertEqual(transformAt(hidden, f(12)).map { [$0.0, $0.1] }, [Self.fit, Self.moved], "precondition: interior ramp present")
        XCTAssertEqual(transformAt(hidden, .zero).map { [$0.0, $0.1] }, [Self.fit, Self.fit])
        XCTAssertEqual(transformAt(hidden, f(29)).map { [$0.0, $0.1] }, [Self.fit, Self.fit])
        XCTAssertEqual(structural(oneSecond, hidden), .transformRamp)
        // 2. static set… excursion returning to the original value
        let excursion = layer(1); excursion.setTransform(Self.moved, at: f(10)); excursion.setTransform(Self.fit, at: f(20))
        XCTAssertEqual(transformAt(excursion, f(15))?.0, Self.moved, "precondition: interior value differs")
        XCTAssertEqual(transformAt(excursion, f(29))?.0, Self.fit)
        XCTAssertEqual(structural(oneSecond, excursion), .transformRamp)
        // 3. several static changes with equal outer values
        let several = layer(1)
        several.setTransform(Self.moved, at: f(5)); several.setTransform(Self.moved.translatedBy(x: 0, y: 4), at: f(12)); several.setTransform(Self.fit, at: f(25))
        XCTAssertEqual(transformAt(several, f(13))?.0, Self.moved.translatedBy(x: 0, y: 4), "precondition: second interior value")
        XCTAssertEqual(structural(oneSecond, several), .transformRamp)
        // 4. a ramp that begins after the instruction start (identity before it, per the SDK)
        let late = AVMutableVideoCompositionLayerInstruction(); late.trackID = 1
        late.setTransformRamp(fromStart: Self.fit, toEnd: Self.moved, timeRange: span(10, 30))
        XCTAssertEqual(transformAt(late, .zero)?.2.start, f(10), "precondition: the first ramp starts inside the instruction")
        XCTAssertEqual(structural(oneSecond, late), .transformRamp)
        // 5. boundary: a change at the last frame of the instruction
        let lastFrame = layer(1); lastFrame.setTransform(Self.moved, at: f(29))
        XCTAssertEqual(transformAt(lastFrame, f(29))?.0, Self.moved, "precondition: change at the last frame")
        XCTAssertEqual(structural(oneSecond, lastFrame), .transformRamp)
    }

    func testAnyOpacityOrCropOnTheLayerIsRejected() {
        // opacity excursion returning to full opacity (1.0 at both outer ends)
        let dip = layer(1); dip.setOpacity(1, at: .zero); dip.setOpacity(0.5, at: f(10)); dip.setOpacity(1, at: f(20))
        XCTAssertEqual(opacityAt(dip, f(15))?.0, 0.5, "precondition: interior opacity 0.5")
        XCTAssertEqual(opacityAt(dip, f(29))?.0, 1)
        XCTAssertEqual(structural(oneSecond, dip), .opacityRamp)
        // temporary opacity ramp with flat full-opacity outer ramps
        let fade = layer(1)
        fade.setOpacityRamp(fromStartOpacity: 1, toEndOpacity: 1, timeRange: span(0, 10))
        fade.setOpacityRamp(fromStartOpacity: 1, toEndOpacity: 0.5, timeRange: span(11, 15))
        fade.setOpacityRamp(fromStartOpacity: 0.5, toEndOpacity: 1, timeRange: span(16, 20))
        fade.setOpacityRamp(fromStartOpacity: 1, toEndOpacity: 1, timeRange: span(21, 30))
        XCTAssertEqual(opacityAt(fade, f(12)).map { [$0.0, $0.1] }, [1, 0.5], "precondition: interior fade present")
        XCTAssertEqual(structural(oneSecond, fade), .opacityRamp)
        // constant non-unit opacity
        let half = layer(1); half.setOpacity(0.5, at: .zero)
        XCTAssertEqual(structural(oneSecond, half), .opacityRamp)
        // explicit full opacity is also refused (P1 implements no opacity; the default — nothing set — stays eligible)
        let explicitFull = layer(1); explicitFull.setOpacity(1, at: .zero)
        XCTAssertNotNil(opacityAt(explicitFull, .zero), "precondition: an opacity value is set")
        XCTAssertEqual(structural(oneSecond, explicitFull), .opacityRamp)
        // crop only in the middle of the instruction
        let rect = CGRect(x: 0, y: 0, width: 320, height: 240)
        let midCrop = layer(1); midCrop.setCropRectangleRamp(fromStartCropRectangle: rect, toEndCropRectangle: rect, timeRange: span(11, 15))
        XCTAssertEqual(cropAt(midCrop, f(12))?.0, rect, "precondition: interior crop present")
        XCTAssertEqual(structural(oneSecond, midCrop), .cropRamp)
        // crop set only after the instruction: still a crop on the layer — refused (fail-closed)
        let laterCrop = layer(1); laterCrop.setCropRectangle(rect, at: f(40))
        XCTAssertEqual(structural(oneSecond, laterCrop), .cropRamp)
        XCTAssertNil(opacityAt(layer(1), .zero), "control: the planner shape sets no opacity")
        XCTAssertNil(cropAt(layer(1), .zero), "control: the planner shape sets no crop")
    }

    func testOneIntermediateChangeRejectsTheWholePlan() {
        let first = instruction(oneSecond, layers: [layer(1)])
        let second = span(30, 60)
        XCTAssertNil(structural(plan([first, instruction(second, layers: [layer(1, Self.fit, at: f(30))])])), "control: two static instructions")
        let hidden = layer(1, Self.fit, at: f(30)); hidden.setTransform(Self.moved, at: f(40)); hidden.setTransform(Self.fit, at: f(50))
        XCTAssertEqual(transformAt(hidden, f(45))?.0, Self.moved, "precondition: interior change in the second instruction")
        XCTAssertEqual(structural(plan([first, instruction(second, layers: [hidden])])), .transformRamp)
    }

    func testNonFiniteGeometryAndTimeRangesAreRejected() {
        let bad: [(String, CGAffineTransform)] = [
            ("+inf scale", CGAffineTransform(a: .infinity, b: 0, c: 0, d: 2.25, tx: 240, ty: 0)),
            ("-inf scale", CGAffineTransform(a: 2.25, b: 0, c: 0, d: -.infinity, tx: 240, ty: 0)),
            ("NaN scale", CGAffineTransform(a: .nan, b: 0, c: 0, d: 2.25, tx: 240, ty: 0)),
            ("+inf translation", CGAffineTransform(a: 2.25, b: 0, c: 0, d: 2.25, tx: .infinity, ty: 0)),
            ("-inf translation", CGAffineTransform(a: 2.25, b: 0, c: 0, d: 2.25, tx: 240, ty: -.infinity)),
            ("NaN translation", CGAffineTransform(a: 2.25, b: 0, c: 0, d: 2.25, tx: .nan, ty: 0)),
            ("non-finite b", CGAffineTransform(a: 2.25, b: .nan, c: 0, d: 2.25, tx: 240, ty: 0)),
            ("non-finite c", CGAffineTransform(a: 2.25, b: 0, c: .infinity, d: 2.25, tx: 240, ty: 0)),
        ]
        for (name, t) in bad {
            XCTAssertFalse([t.a, t.b, t.c, t.d, t.tx, t.ty].allSatisfy { $0.isFinite }, "precondition: \(name) is non-finite")
            XCTAssertEqual(SharedFramePreview.geometryRejection(t, at: .zero)?.reason, .unsupportedGeometry, name)
        }
        XCTAssertNil(SharedFramePreview.geometryRejection(Self.fit, at: .zero), "finite static fit stays eligible")
        XCTAssertNil(SharedFramePreview.geometryRejection(.identity, at: .zero))
        // instruction time ranges: positive-infinite or empty durations are not a static P1 instruction
        XCTAssertEqual(structural(plan([instruction(CMTimeRange(start: .zero, duration: .positiveInfinity), layers: [])])), .unsupportedInstruction)
        XCTAssertEqual(structural(plan([instruction(CMTimeRange(start: .zero, duration: .zero), layers: [])])), .unsupportedInstruction)
    }

    // MARK: C. path selection (WRITTEN — NOT EXECUTED)

    final class Counter { var calls = 0 }

    func testDisabledFlagSelectsLegacyWithoutAdaptationWork() async {
        let p = plan([instruction(oneSecond, layers: [layer(1)])]), c = Counter()
        let s = await SharedFramePreview.select(plan: p, enabled: false) { _ in c.calls += 1; return .failed(detail: "must not run") }
        XCTAssertEqual(c.calls, 0)
        XCTAssertEqual(s.path, .legacyFlagDisabled)
        XCTAssertTrue(s.videoComposition === p.videoComposition)
    }

    func testEnabledSelectionKeepsIneligibilityAndFailureDistinct() async {
        let p = plan([instruction(oneSecond, layers: [layer(1)])])
        let rejection = SharedFramePreviewRejection(reason: .missingColorDeclaration, detail: "missing range")
        let a = await SharedFramePreview.select(plan: p, enabled: true) { _ in .ineligible(rejection) }
        XCTAssertEqual(a.path, .legacyIneligible(rejection)); XCTAssertTrue(a.videoComposition === p.videoComposition)
        let b = await SharedFramePreview.select(plan: p, enabled: true) { _ in .failed(detail: "io") }
        XCTAssertEqual(b.path, .legacyAdaptationFailed(detail: "io")); XCTAssertTrue(b.videoComposition === p.videoComposition)
        XCTAssertNotEqual(a.path, b.path)
        let adapted = AVMutableVideoComposition().copy() as! AVVideoComposition
        let summary = SharedFramePreviewSummary(instructionCount: 1, layerCount: 1, declaration: "x")
        let c = await SharedFramePreview.select(plan: p, enabled: true) { _ in .adapted(videoComposition: adapted, summary: summary) }
        XCTAssertEqual(c.path, .sharedFrameP1(summary)); XCTAssertTrue(c.path.isSharedFrame); XCTAssertTrue(c.videoComposition === adapted)
    }

    func testPathRecordDescribesOnlyTheInstalledItem() {
        let itemA = NSObject(), itemB = NSObject()
        let r = PreviewRenderPathRecord(generation: 7, itemID: ObjectIdentifier(itemA), path: .legacyFlagDisabled)
        XCTAssertTrue(r.describes(itemID: ObjectIdentifier(itemA)))
        XCTAssertFalse(r.describes(itemID: ObjectIdentifier(itemB)), "a record never describes a different (newer) item")
        XCTAssertFalse(r.describes(itemID: nil))
        withExtendedLifetime((itemA, itemB)) {}
    }

    // MARK: D. request lifecycle (framework-free; WRITTEN — NOT EXECUTED)

    func testLifecycleResolvesEveryRequestExactlyOnce() {
        enum Step { case current, staleBefore, staleAfter }
        for step in [Step.current, .staleBefore, .staleAfter] {
            for fails in [false, true] {
                var gen = 3, renders = 0, reads = 0
                let o = SharedFrameRequestLifecycle.resolve(captured: 3, generation: { () -> Int in
                    reads += 1
                    if step == .staleBefore && reads == 1 { gen = 4 }
                    if step == .staleAfter && reads == 2 { gen = 4 }
                    return gen
                }) { () -> Result<Int, SharedFramePreviewError> in renders += 1; return fails ? .failure(.render("boom")) : .success(42) }
                switch (step, fails, o) {
                case (.current, false, .composed(let f)): XCTAssertEqual(f, 42)
                case (.current, true, .failed(let d)): XCTAssertTrue(d.contains("boom"))
                case (.staleBefore, _, .cancelled): XCTAssertEqual(renders, 0, "a stale request is cancelled before the expensive render")
                case (.staleAfter, _, .cancelled): XCTAssertEqual(renders, 1, "a request invalidated during rendering is cancelled, not delivered")
                default: XCTFail("unexpected outcome for \(step) fails=\(fails)")
                }
                XCTAssertLessThanOrEqual(renders, 1)
            }
        }
    }

    final class Recorder: SharedFrameCompletion {
        var calls: [String] = []
        func finish(withComposedVideoFrame composedVideoFrame: CVPixelBuffer) { calls.append("composed") }
        func finish(with error: any Error) { calls.append("failed:\(error)") }
        func finishCancelledRequest() { calls.append("cancelled") }
    }

    func testDeliverCallsExactlyOneCompletion() throws {
        var pb: CVPixelBuffer?
        XCTAssertEqual(CVPixelBufferCreate(nil, 16, 16, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, nil, &pb), kCVReturnSuccess)
        let cases: [(SharedFrameRequestLifecycle.Outcome<CVPixelBuffer>, String)] = [(.composed(try XCTUnwrap(pb)), "composed"), (.cancelled, "cancelled"),
                                                                                     (.failed("x"), "failed:shared-frame preview: x")]
        for (o, expected) in cases {
            let r = Recorder()
            SharedFrameRequestLifecycle.deliver(o, to: r)
            XCTAssertEqual(r.calls, [expected])
        }
    }

    func testCompositorGenerationInvalidationIsMonotonic() {
        let g = SharedFrameCompositorGeneration()
        let captured = g.capture()
        XCTAssertEqual(g.invalidate(), captured + 1)
        XCTAssertNotEqual(g.capture(), captured, "requests captured before cancellation are stale afterwards")
        XCTAssertEqual(g.invalidate(), captured + 2)
    }

    // MARK: D2. Task 164 request-admission ledger (deterministic: fake requests on real threads, semaphores, bounded waits).
    // These establish the LEDGER invariants only. They are not evidence about AVFoundation's call threads, reentrancy or latency (P2).

    typealias Ledger = SharedFrameRequestLedger<T164FakeRequest>
    func waitFor(_ s: DispatchSemaphore, _ what: String) { XCTAssertEqual(s.wait(timeout: .now() + 5), .success, what) }
    func notWithin(_ s: DispatchSemaphore, _ what: String) { XCTAssertEqual(s.wait(timeout: .now() + 0.3), .timedOut, what) }
    func position(_ log: [String], _ e: String) -> Int { log.firstIndex(of: e) ?? -1 }

    /// NEGATIVE CONTROL: the task 158–162 design (generation capture, then a later queue submission; cancellation = invalidate + queue.sync,
    /// early return on the compositor queue). Both premature returns are demonstrated with the original types.
    func testNegativeControlOriginalDesignReturnsBeforeAdmittedRequestsComplete() {
        let log = T164EventLog(), g = SharedFrameCompositorGeneration(), q = DispatchQueue(label: "t164.legacy")
        func legacyResolve(_ name: String, _ captured: Int) {
            let o = SharedFrameRequestLifecycle.resolve(captured: captured, generation: { g.capture() }) { () -> Result<Int, SharedFramePreviewError> in .success(1) }
            if case .cancelled = o { log.add("cancelled \(name)") } else { log.add("composed \(name)") }
        }
        // (1) admission race: A captured the generation, cancellation drained the (still empty) queue and returned, then A was submitted.
        let capturedA = g.capture()
        g.invalidate(); q.sync {}; log.add("cancel returned")
        q.async { legacyResolve("A", capturedA) }
        q.sync {}
        // (2) same-queue early return: cancellation called on the queue while B is still queued behind it.
        let capturedB = g.capture()
        q.async { g.invalidate(); log.add("same-queue cancel returned") }
        q.async { legacyResolve("B", capturedB) }
        q.sync {}
        XCTAssertEqual(log.all, ["cancel returned", "cancelled A", "same-queue cancel returned", "cancelled B"],
                       "original design: admitted requests complete AFTER cancellation returned")
    }

    func testAdmittedRequestIsCancelledBeforeCancellationReturnsEvenWhenSubmittedLater() {
        let log = T164EventLog(), l = Ledger(), a = l.admit(T164FakeRequest("A"))
        l.cancelAll { log.add("cancelled \($0.name)") }
        log.add("cancel returned")
        T164.process(l, a, log)   // the queue closure runs later: it finds no ownership and does nothing
        XCTAssertEqual(log.all, ["cancelled A", "cancel returned"])
        XCTAssertEqual(l.outstandingCount, 0)
    }

    func testMultiplePendingAndRepeatedCancellationCompleteEachRequestOnce() {
        let log = T164EventLog(), l = Ledger(), g0 = l.generation
        let admitted = (1...5).map { l.admit(T164FakeRequest("P\($0)")) }
        l.cancelAll { log.add("cancelled \($0.name)") }; log.add("first returned")
        l.cancelAll { log.add("cancelled again \($0.name)") }; log.add("second returned")
        for a in admitted { T164.process(l, a, log) }
        XCTAssertEqual(log.all, ["cancelled P1", "cancelled P2", "cancelled P3", "cancelled P4", "cancelled P5", "first returned", "second returned"])
        XCTAssertEqual(l.generation, g0 + 2)
        XCTAssertEqual(l.outstandingCount, 0)
    }

    func testCancellationDuringRenderingWaitsForTheRenderOwnedRequest() {
        let log = T164EventLog(), l = Ledger(), a = l.admit(T164FakeRequest("A"))
        let started = DispatchSemaphore(value: 0), release = DispatchSemaphore(value: 0), rendered = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            T164.process(l, a, log, render: { _ in started.signal(); _ = release.wait(timeout: .now() + 5); return .success(1) })
            rendered.signal()
        }
        waitFor(started, "rendering started")
        let returned = T164.cancelOnThread(l, log, "cancel") { log.add("cancel path \($0.name)") }
        notWithin(returned, "cancellation must not return while A is render-owned and unresolved")
        release.signal()
        waitFor(rendered, "rendering path finished"); waitFor(returned, "cancellation returned")
        XCTAssertEqual(log.all, ["cancelled A entered", "cancelled A returned", "cancel returned"], "render-owned request finishes as cancelled, then cancel returns")
        XCTAssertEqual(l.outstandingCount, 0)
    }

    func testCancellationWaitsForATerminalCallInProgressOnAnotherThread() {
        let log = T164EventLog(), l = Ledger(), a = l.admit(T164FakeRequest("A"))
        let inside = DispatchSemaphore(value: 0), release = DispatchSemaphore(value: 0), done = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            T164.process(l, a, log, finish: { _, _ in inside.signal(); _ = release.wait(timeout: .now() + 5) })
            done.signal()
        }
        waitFor(inside, "A is inside its terminal call")
        let returned = T164.cancelOnThread(l, log, "cancel") { log.add("cancel path \($0.name)") }
        notWithin(returned, "cancellation must wait until A's terminal call returns")
        release.signal()
        waitFor(done, "terminal call returned"); waitFor(returned, "cancellation returned")
        XCTAssertEqual(log.all, ["composed A entered", "composed A returned", "cancel returned"])
        XCTAssertEqual(l.outstandingCount, 0)
    }

    func testConcurrentCancellationTakesOverUnenteredRequestsAndWaitsForEnteredOnes() {
        let log = T164EventLog(), l = Ledger(), a = l.admit(T164FakeRequest("A")), b = l.admit(T164FakeRequest("B"))
        let insideA = DispatchSemaphore(value: 0), releaseA = DispatchSemaphore(value: 0), secondTookB = DispatchSemaphore(value: 0)
        let first = T164.cancelOnThread(l, log, "c1") { r in
            log.add("c1 cancels \(r.name) entered")
            if r.name == "A" { insideA.signal(); _ = releaseA.wait(timeout: .now() + 5) }
            log.add("c1 cancels \(r.name) returned")
        }
        waitFor(insideA, "c1 is inside finishCancelledRequest(A); B is cancellation-owned but not entered")
        let second = T164.cancelOnThread(l, log, "c2") { r in log.add("c2 cancels \(r.name)"); secondTookB.signal() }
        waitFor(secondTookB, "c2 takes over B instead of waiting for c1")
        notWithin(second, "c2 must not return while A (entered on another thread) has not returned")
        releaseA.signal()
        waitFor(first, "c1 returned"); waitFor(second, "c2 returned")
        T164.process(l, a, log); T164.process(l, b, log)
        let all = log.all
        XCTAssertEqual(all.filter { $0.hasSuffix(" B") || $0.contains("cancels B") }.count, 1, "B completed exactly once: \(all)")
        XCTAssertEqual(all.filter { $0.contains("cancels A entered") }.count, 1, "A completed exactly once: \(all)")
        XCTAssertLessThan(position(all, "c1 cancels A returned"), position(all, "c2 returned"))
        XCTAssertLessThan(position(all, "c2 cancels B"), position(all, "c1 returned"))
        XCTAssertEqual(l.outstandingCount, 0)
    }

    func testCancellationOnTheRenderingQueueInsideRenderingDoesNotDeadlock() {
        let log = T164EventLog(), l = Ledger(), q = DispatchQueue(label: "t164.render")
        let a = l.admit(T164FakeRequest("A")), b = l.admit(T164FakeRequest("B")), finished = DispatchSemaphore(value: 0)
        q.async {
            T164.process(l, a, log, render: { _ in
                l.cancelAll { log.add("nested cancels \($0.name)") }
                log.add("nested returned")
                return .success(1)
            })
            finished.signal()
        }
        waitFor(finished, "same-queue cancellation inside rendering must not self-deadlock")
        T164.process(l, b, log)
        XCTAssertEqual(log.all, ["nested cancels A", "nested cancels B", "nested returned"],
                       "A is taken over from its own rendering (render result discarded), B was pending; no second completion")
        XCTAssertEqual(l.outstandingCount, 0)
    }

    func testReentrantCancellationDuringCompletionsDoesNotWaitOnItself() {
        // inside a successful terminal call
        let log = T164EventLog(), l = Ledger(), q = DispatchQueue(label: "t164.finish")
        let a = l.admit(T164FakeRequest("A")), b = l.admit(T164FakeRequest("B")), done = DispatchSemaphore(value: 0)
        q.async {
            T164.process(l, a, log, finish: { _, _ in l.cancelAll { log.add("nested cancels \($0.name)") }; log.add("nested returned") })
            done.signal()
        }
        waitFor(done, "re-entered cancellation inside finishWithComposedVideoFrame must not deadlock")
        T164.process(l, b, log)
        XCTAssertEqual(log.all, ["composed A entered", "nested cancels B", "nested returned", "composed A returned"])
        XCTAssertEqual(l.outstandingCount, 0)
        // inside finishCancelledRequest
        let log2 = T164EventLog(), l2 = Ledger()
        _ = l2.admit(T164FakeRequest("C")); _ = l2.admit(T164FakeRequest("D"))
        let done2 = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            l2.cancelAll { r in
                log2.add("outer cancels \(r.name)")
                if r.name == "C" { l2.cancelAll { log2.add("inner cancels \($0.name)") }; log2.add("inner returned") }
            }
            log2.add("outer returned"); done2.signal()
        }
        waitFor(done2, "re-entered cancellation inside finishCancelledRequest must not deadlock")
        XCTAssertEqual(log2.all, ["outer cancels C", "inner cancels D", "inner returned", "outer returned"])
        XCTAssertEqual(l2.outstandingCount, 0)
    }

    func testCrossThreadReentrantCancellationsDoNotDeadlock() {
        let log = T164EventLog(), l = Ledger(), x = l.admit(T164FakeRequest("X")), y = l.admit(T164FakeRequest("Y"))
        let inX = DispatchSemaphore(value: 0), inY = DispatchSemaphore(value: 0), doneX = DispatchSemaphore(value: 0), doneY = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            T164.process(l, x, log, finish: { _, _ in inX.signal(); _ = inY.wait(timeout: .now() + 5); l.cancelAll { log.add("x-nested cancels \($0.name)") } })
            doneX.signal()
        }
        Thread.detachNewThread {
            T164.process(l, y, log, finish: { _, _ in inY.signal(); _ = inX.wait(timeout: .now() + 5); l.cancelAll { log.add("y-nested cancels \($0.name)") } })
            doneY.signal()
        }
        waitFor(doneX, "X thread finished (no wait cycle)"); waitFor(doneY, "Y thread finished (no wait cycle)")
        let all = log.all
        XCTAssertEqual(all.filter { $0.hasPrefix("composed") }.count, 4, "\(all)")
        XCTAssertFalse(all.contains { $0.contains("nested cancels") }, "nothing left to cancel: \(all)")
        XCTAssertEqual(l.outstandingCount, 0)
    }

    func testAdmissionDuringCancellationBelongsToTheNewGeneration() {
        let log = T164EventLog(), l = Ledger()
        _ = l.admit(T164FakeRequest("A"))
        let insideA = DispatchSemaphore(value: 0), releaseA = DispatchSemaphore(value: 0)
        let returned = T164.cancelOnThread(l, log, "cancel") { r in log.add("cancelled \(r.name)"); insideA.signal(); _ = releaseA.wait(timeout: .now() + 5) }
        waitFor(insideA, "cancellation is inside finishCancelledRequest(A)")
        let late = l.admit(T164FakeRequest("C"))
        XCTAssertEqual(late.generation, l.generation, "admitted after the linearization point: new generation")
        releaseA.signal()
        waitFor(returned, "cancellation returned without touching C")
        T164.process(l, late, log)
        XCTAssertEqual(log.all, ["cancelled A", "cancel returned", "composed C entered", "composed C returned"])
        XCTAssertEqual(l.outstandingCount, 0)
    }

    // MARK: D3. Task 168 diagnostics (task 167 instrumentation), DIAGNOSTICS-OFF configuration only.
    // `SharedFramePreviewDiagnostics.isEnabled` is a process-argument constant; a test process cannot turn it on without changing global
    // arguments or production code (both out of scope). Diagnostics-ON accounting therefore needs a separately approved test seam.

    #if DEBUG
    func testDiagnosticsOffRecordsNothingAcrossTheWholeLedgerLifecycle() {
        XCTAssertFalse(SharedFramePreviewDiagnostics.isEnabled, "precondition: the test process runs without -OTFPreviewDiagnostics")
        let log = T164EventLog(), l = Ledger(), untouched = Ledger(), q = DispatchQueue(label: "t168.off")
        let a = l.admit(T164FakeRequest("A")), b = l.admit(T164FakeRequest("B")), done = DispatchSemaphore(value: 0)
        q.async {
            // admission, claim, render, reentrant cancellation inside rendering (takeover), discarded render, pending cancellation
            T164.process(l, a, log, render: { _ in l.cancelAll { log.add("nested cancels \($0.name)") }; return .success(1) })
            done.signal()
        }
        waitFor(done, "scenario finished")
        l.markDetached()
        let c = l.admit(T164FakeRequest("C"))
        T164.process(l, c, log)
        T164.process(l, b, log)
        l.cancelAll { log.add("late cancels \($0.name)") }
        XCTAssertEqual(log.all, ["nested cancels A", "nested cancels B", "composed C entered", "composed C returned"], "precondition: the scenario ran")
        let used = l.diagnosticsReport(), fresh = untouched.diagnosticsReport()
        XCTAssertEqual(used.summary, fresh.summary, "diagnostics off: no counter changes at all")
        XCTAssertTrue(used.summary.hasPrefix("admitted=0 "), used.summary)
        XCTAssertTrue(used.events.isEmpty, "diagnostics off: no events")
        XCTAssertTrue(used.summary.hasSuffix("events=0 eventsDropped=0"), used.summary)
        XCTAssertEqual(l.outstandingCount, 0)
    }

    func testLedgerDiagnosticsEventCapacityCountsEveryDroppedEvent() {
        var d = SharedFrameLedgerDiagnostics()
        XCTAssertEqual(SharedFrameLedgerDiagnostics.eventLimit, 256)
        for i in 0..<300 { d.event("e\(i)") }
        XCTAssertEqual(d.events.count, 256)
        XCTAssertEqual(d.eventsDropped, 44)
        XCTAssertEqual(d.events.first, "e0"); XCTAssertEqual(d.events.last, "e255", "the first 256 events are kept in order")
        // anomaly evidence is held in counters, not in the bounded event list: still recordable after the capacity is exhausted
        d.unknownTerminalReturns += 1; d.discardedRenders += 1; d.accessorCallsAfterTerminal += 2
        d.event("after-capacity")
        XCTAssertEqual(d.eventsDropped, 45)
        XCTAssertEqual([d.unknownTerminalReturns, d.discardedRenders, d.accessorCallsAfterTerminal], [1, 1, 2])
    }

    /// Task 169 correction: the task 168 version compared the whole summary string, which also carries the live `outstanding` count.
    /// Now the diagnostic state (structured) and the live operational state are checked separately; `outstanding == 0` only at the end.
    func testDiagnosticsReportStaysConsistentDuringConcurrentLedgerOperations() {
        let l = Ledger(), log = T164EventLog(), fresh = SharedFrameLedgerDiagnostics()
        let workersDone = DispatchSemaphore(value: 0), reporterDone = DispatchSemaphore(value: 0)
        let stop = T164EventLog()
        Thread.detachNewThread {
            var bad = 0, snapshots = 0
            while stop.all.isEmpty {
                let snap = l.diagnosticsSnapshot()
                if snap.diag != fresh || snap.outstanding < 0 { bad += 1 }
                if !l.diagnosticsReport().events.isEmpty { bad += 1 }
                snapshots += 1
            }
            log.add("reporter bad=\(bad)"); if snapshots == 0 { log.add("reporter took no snapshot") }
            reporterDone.signal()
        }
        for w in 0..<4 {
            Thread.detachNewThread {
                for i in 0..<200 {
                    let a = l.admit(T164FakeRequest("w\(w)-\(i)"))
                    if i % 3 == 0 { l.cancelAll { _ in } } else { T164.process(l, a, T164EventLog()) }
                    T164.process(l, a, T164EventLog())   // late duplicate submission: claim refused, no second completion
                }
                workersDone.signal()
            }
        }
        for _ in 0..<4 { waitFor(workersDone, "worker finished") }
        stop.add("stop")
        waitFor(reporterDone, "reporter finished")
        XCTAssertEqual(log.all, ["reporter bad=0"], "every concurrent snapshot was internally consistent (diagnostics off: unchanged)")
        XCTAssertEqual(l.outstandingCount, 0)
        XCTAssertEqual(l.diagnosticsSnapshot().outstanding, 0)
    }

    // MARK: D4. Task 169 diagnostics-ON (instance-local seam `Ledger(diagnosticsEnabled: true)`, same instrumentation code as the app).

    func testDiagnosticsOnCountsAdmissionOwnershipAndTerminalEntryVersusReturn() {
        let log = T164EventLog(), l = Ledger(diagnosticsEnabled: true)
        let a = l.admit(T164FakeRequest("A")), b = l.admit(T164FakeRequest("B"))
        let inside = DispatchSemaphore(value: 0), release = DispatchSemaphore(value: 0), done = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            T164.process(l, a, log, finish: { _, _ in inside.signal(); _ = release.wait(timeout: .now() + 5) })
            done.signal()
        }
        waitFor(inside, "A is inside its terminal call")
        let mid = l.diagnosticsSnapshot()
        XCTAssertEqual([mid.diag.admitted, mid.diag.claimed, mid.diag.terminalEnteredByRender, mid.diag.terminalReturned, mid.outstanding], [2, 1, 1, 0, 2],
                       "entered but not returned is visible as such")
        release.signal(); waitFor(done, "A returned")
        l.cancelAll { log.add("cancelled \($0.name)") }
        T164.process(l, b, log)   // late submission of the cancelled B
        let end = l.diagnosticsSnapshot()
        XCTAssertEqual(end.diag.renderOutcomes, [1, 0, 0])
        XCTAssertEqual([end.diag.terminalEnteredByRender, end.diag.terminalEnteredByCancellation, end.diag.terminalReturned], [1, 1, 2])
        XCTAssertEqual([end.diag.claimed, end.diag.claimRefused, end.diag.unknownTerminalReturns], [1, 1, 0])
        XCTAssertEqual([end.diag.cancelCalls, end.diag.cancelTargets, end.diag.targetsReturnedAtCancelReturn,
                        end.diag.targetsStillInsideTerminalAtCancelReturn, end.diag.unexpectedUnresolvedAtCancelReturn], [1, 1, 1, 0, 0],
                       "B was the only target and had returned when cancellation returned")
        XCTAssertEqual(end.outstanding, 0)
        XCTAssertEqual(end.diag.events.filter { $0.hasPrefix("cancel ") }.count, 1)
        XCTAssertEqual(log.all, ["composed A entered", "composed A returned", "cancelled B"])
    }

    func testDiagnosticsOnReentrantCancellationRecordsProvablyEnteredButNotAsReturned() {
        let log = T164EventLog(), l = Ledger(diagnosticsEnabled: true), q = DispatchQueue(label: "t169.reentrant")
        let a = l.admit(T164FakeRequest("A")), b = l.admit(T164FakeRequest("B")), done = DispatchSemaphore(value: 0)
        q.async {
            T164.process(l, a, log, finish: { _, _ in l.cancelAll { log.add("nested cancels \($0.name)") }; log.add("nested returned") })
            done.signal()
        }
        waitFor(done, "no deadlock")
        let d = l.diagnosticsSnapshot()
        XCTAssertEqual(log.all, ["composed A entered", "nested cancels B", "nested returned", "composed A returned"])
        XCTAssertEqual([d.diag.reentrantInsideTerminal, d.diag.provablyEnteredMarks, d.diag.returnsRelyingOnSameThreadProvable,
                        d.diag.returnsRelyingOnOtherThreadProvable], [1, 1, 1, 0])
        XCTAssertEqual([d.diag.cancelTargets, d.diag.targetsReturnedAtCancelReturn, d.diag.targetsStillInsideTerminalAtCancelReturn,
                        d.diag.unexpectedUnresolvedAtCancelReturn], [2, 1, 1, 0], "A was still inside its terminal call (not returned), B had returned")
        XCTAssertEqual([d.diag.terminalEnteredByRender, d.diag.terminalEnteredByCancellation, d.diag.terminalReturned, d.outstanding], [1, 1, 2, 0])
        XCTAssertTrue(d.diag.events.contains { $0.hasPrefix("provablyEntered id=\(a.id) ") }, "\(d.diag.events)")
        // cross-thread: two terminal calls on different threads each re-enter cancellation
        let l2 = Ledger(diagnosticsEnabled: true), log2 = T164EventLog()
        let x = l2.admit(T164FakeRequest("X")), y = l2.admit(T164FakeRequest("Y"))
        let inX = DispatchSemaphore(value: 0), inY = DispatchSemaphore(value: 0), doneX = DispatchSemaphore(value: 0), doneY = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            T164.process(l2, x, log2, finish: { _, _ in inX.signal(); _ = inY.wait(timeout: .now() + 5); l2.cancelAll { _ in } }); doneX.signal()
        }
        Thread.detachNewThread {
            T164.process(l2, y, log2, finish: { _, _ in inY.signal(); _ = inX.wait(timeout: .now() + 5); l2.cancelAll { _ in } }); doneY.signal()
        }
        waitFor(doneX, "X finished"); waitFor(doneY, "Y finished")
        let c = l2.diagnosticsSnapshot()
        XCTAssertEqual([c.diag.reentrantInsideTerminal, c.diag.provablyEnteredMarks, c.diag.cancelCalls, c.diag.unexpectedUnresolvedAtCancelReturn], [2, 2, 2, 0])
        XCTAssertGreaterThanOrEqual(c.diag.targetsStillInsideTerminalAtCancelReturn, 2, "each cancellation at least relied on its own terminal call")
        XCTAssertEqual(c.diag.returnsRelyingOnSameThreadProvable, 2)
        XCTAssertEqual(c.diag.targetsReturnedAtCancelReturn + c.diag.targetsStillInsideTerminalAtCancelReturn, c.diag.cancelTargets)
        XCTAssertEqual([c.diag.terminalReturned, c.outstanding], [2, 0])
    }

    func testDiagnosticsOnDistinguishesDiscardedRenderFromAccessorCallsAfterCompletion() {
        let log = T164EventLog(), l = Ledger(diagnosticsEnabled: true), q = DispatchQueue(label: "t169.steal")
        let a = l.admit(T164FakeRequest("A")), b = l.admit(T164FakeRequest("B")), done = DispatchSemaphore(value: 0)
        let stamps = T164EventLog()   // render-side accessor start times (as the compositor records them), encoded as strings
        q.async {
            l.process(a.id, captured: a.generation, render: { _ -> Result<Int, SharedFramePreviewError> in
                stamps.add("\(SharedFramePreviewDiagnostics.now())")             // accessor call before the re-entered cancellation
                l.cancelAll { log.add("nested cancels \($0.name)") }
                stamps.add("\(SharedFramePreviewDiagnostics.now())")             // accessor call after the request was completed
                return .success(1)
            }, renderAccessorUptimes: { stamps.all.compactMap { UInt64($0) } }) { _, r in log.add("delivered \(r.name)") }
            done.signal()
        }
        waitFor(done, "no deadlock")
        let d = l.diagnosticsSnapshot()
        XCTAssertEqual(log.all, ["nested cancels A", "nested cancels B"], "render result discarded: no delivery")
        XCTAssertEqual(stamps.all.count, 2, "precondition: one accessor stamp before and one after the takeover")
        XCTAssertEqual([d.diag.stolenFromOwnRender, d.diag.reentrantInsideRender, d.diag.discardedRenders, d.diag.accessorCallsAfterTerminal], [1, 1, 1, 1],
                       "one discarded render; only the accessor call started after completion is counted")
        XCTAssertEqual([d.diag.terminalEnteredByRender, d.diag.terminalEnteredByCancellation, d.diag.terminalReturned, d.outstanding], [0, 2, 2, 0])
        XCTAssertEqual(d.diag.renderOutcomes, [0, 0, 0], "the discarded render never entered a terminal call")
        XCTAssertTrue(d.diag.stolenAt.isEmpty, "takeover bookkeeping cleaned up")
        T164.process(l, b, log)
        XCTAssertEqual(l.diagnosticsSnapshot().diag.claimRefused, 1)
    }

    func testDiagnosticsOnConcurrentRepeatedCancellationAndAdmissionDuringCancellation() {
        let log = T164EventLog(), l = Ledger(diagnosticsEnabled: true)
        _ = l.admit(T164FakeRequest("A")); _ = l.admit(T164FakeRequest("B"))
        let insideA = DispatchSemaphore(value: 0), releaseA = DispatchSemaphore(value: 0), secondTookB = DispatchSemaphore(value: 0)
        let first = T164.cancelOnThread(l, log, "c1") { r in if r.name == "A" { insideA.signal(); _ = releaseA.wait(timeout: .now() + 5) } }
        waitFor(insideA, "c1 inside finishCancelledRequest(A)")
        let late = l.admit(T164FakeRequest("C"))
        let second = T164.cancelOnThread(l, log, "c2") { _ in secondTookB.signal() }
        waitFor(secondTookB, "c2 took over B")
        notWithin(second, "c2 waits for A")
        let mid = l.diagnosticsSnapshot()
        XCTAssertEqual([mid.diag.cancelsInProgress, mid.diag.maxConcurrentCancels, mid.diag.admittedDuringCancellation], [2, 2, 1])
        releaseA.signal(); waitFor(first, "c1 returned"); waitFor(second, "c2 returned")
        l.cancelAll { _ in }   // repeated cancellation
        let d = l.diagnosticsSnapshot()
        XCTAssertEqual([d.diag.cancelCalls, d.diag.cancelsInProgress, d.diag.maxConcurrentCancels], [3, 0, 2])
        XCTAssertGreaterThanOrEqual(d.diag.waits, 1, "c2 waited for A")
        XCTAssertEqual([d.diag.terminalEnteredByCancellation, d.diag.terminalReturned, d.diag.unexpectedUnresolvedAtCancelReturn], [3, 3, 0],
                       "A by c1; B and C by c2 (C was admitted after c1's linearization point but before c2's); nothing left for the repeated one")
        XCTAssertEqual(d.diag.events.filter { $0.hasPrefix("cancel ") }.count, 3)
        XCTAssertEqual(d.diag.events.filter { $0.contains("duringCancellation") }.count, 1)
        XCTAssertEqual(late.generation, 1, "C was admitted after c1's linearization point")
        XCTAssertEqual(d.outstanding, 0)
    }

    func testDiagnosticsOnDetachAccounting() {
        let log = T164EventLog(), l = Ledger(diagnosticsEnabled: true)
        let a = l.admit(T164FakeRequest("A"))
        XCTAssertNil(l.diagnosticsSnapshot().diag.detachedAt)
        l.markDetached()
        let t = l.diagnosticsSnapshot().diag.detachedAt
        XCTAssertNotNil(t)
        l.markDetached()
        XCTAssertEqual(l.diagnosticsSnapshot().diag.detachedAt, t, "first detach time is kept")
        T164.process(l, a, log)                       // late completion of a request admitted before detach
        let c = l.admit(T164FakeRequest("C"))         // admission after detach
        l.cancelAll { _ in }
        T164.process(l, c, log)
        let d = l.diagnosticsSnapshot()
        XCTAssertEqual([d.diag.admitted, d.diag.admittedAfterDetach, d.diag.terminalReturned, d.diag.terminalReturnedAfterDetach, d.outstanding], [2, 1, 2, 2, 0])
    }

    func testDiagnosticsOnCriticalAnomaliesSurviveEventOverflow() {
        let l = Ledger(diagnosticsEnabled: true), log = T164EventLog(), q = DispatchQueue(label: "t169.overflow")
        for _ in 0..<300 { l.cancelAll { _ in } }      // 300 cancel events: capacity 256
        var d = l.diagnosticsSnapshot()
        XCTAssertEqual([d.diag.events.count, d.diag.eventsDropped, d.diag.cancelCalls], [256, 44, 300])
        l.endTerminal(999_999)                          // anomaly: terminal return for an unknown request (duplicate/unknown)
        let a = l.admit(T164FakeRequest("A")), done = DispatchSemaphore(value: 0)
        q.async {                                       // anomaly: render discarded after a re-entered takeover
            T164.process(l, a, log, render: { _ in l.cancelAll { _ in }; return .success(1) }); done.signal()
        }
        waitFor(done, "no deadlock")
        d = l.diagnosticsSnapshot()
        XCTAssertEqual([d.diag.unknownTerminalReturns, d.diag.discardedRenders, d.diag.stolenFromOwnRender], [1, 1, 1],
                       "anomaly counters are independent of the exhausted event list")
        XCTAssertEqual(d.diag.events.count, 256)
        XCTAssertEqual(d.diag.eventsDropped, 44 + 3, "the steal, the discard and the nested cancel event are counted as dropped, not lost silently")
        XCTAssertTrue(l.diagnosticsReport().summary.contains("unknownTerminalReturns=1"))
        XCTAssertEqual(d.outstanding, 0)
    }

    func testDiagnosticsOnSnapshotsStayConsistentDuringConcurrentOperations() {
        let l = Ledger(diagnosticsEnabled: true), log = T164EventLog(), stop = T164EventLog()
        let workersDone = DispatchSemaphore(value: 0), reporterDone = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            var bad = 0
            while stop.all.isEmpty {
                let s = l.diagnosticsSnapshot(), d = s.diag
                let entered = d.terminalEnteredByRender + d.terminalEnteredByCancellation
                if s.outstanding != d.admitted - d.terminalReturned { bad += 1 }          // live state and counters agree in one snapshot
                if d.terminalReturned > entered || entered > d.admitted { bad += 1 }
                if d.unknownTerminalReturns != 0 || d.unexpectedUnresolvedAtCancelReturn != 0 { bad += 1 }
            }
            log.add("reporter bad=\(bad)"); reporterDone.signal()
        }
        for w in 0..<4 {
            Thread.detachNewThread {
                for i in 0..<200 {
                    let a = l.admit(T164FakeRequest("w\(w)-\(i)"))
                    if i % 3 == 0 { l.cancelAll { _ in } } else { T164.process(l, a, T164EventLog()) }
                    T164.process(l, a, T164EventLog())
                }
                workersDone.signal()
            }
        }
        for _ in 0..<4 { waitFor(workersDone, "worker finished") }
        stop.add("stop"); waitFor(reporterDone, "reporter finished")
        XCTAssertEqual(log.all, ["reporter bad=0"])
        let d = l.diagnosticsSnapshot()
        XCTAssertEqual([d.diag.admitted, d.diag.terminalReturned, d.diag.terminalEnteredByRender + d.diag.terminalEnteredByCancellation, d.outstanding], [800, 800, 800, 0],
                       "every admitted request: exactly one terminal entry and one return")
        XCTAssertEqual([d.diag.unknownTerminalReturns, d.diag.unexpectedUnresolvedAtCancelReturn, d.diag.cancelsInProgress], [0, 0, 0])
    }
    #endif
}

// MARK: - Task 164 test support (fake requests; no AVFoundation)

final class T164FakeRequest: @unchecked Sendable {
    let name: String
    init(_ name: String) { self.name = name }
}

final class T164EventLog: @unchecked Sendable {
    private let lock = NSLock()
    private var events: [String] = []
    func add(_ e: String) { lock.lock(); events.append(e); lock.unlock() }
    var all: [String] { lock.lock(); defer { lock.unlock() }; return events }
}

enum T164 {
    typealias Ledger = SharedFrameRequestLedger<T164FakeRequest>
    /// The compositor's queue closure, with fake rendering and a logged terminal call.
    static func process(_ l: Ledger, _ a: (id: Ledger.ID, generation: Int), _ log: T164EventLog,
                        render: @escaping (T164FakeRequest) -> Result<Int, SharedFramePreviewError> = { _ in .success(1) },
                        finish: ((T164FakeRequest, String) -> Void)? = nil) {
        l.process(a.id, captured: a.generation, render: render) { outcome, r in
            let kind: String
            switch outcome {
            case .composed: kind = "composed"
            case .cancelled: kind = "cancelled"
            case .failed: kind = "failed"
            }
            log.add("\(kind) \(r.name) entered")
            finish?(r, kind)
            log.add("\(kind) \(r.name) returned")
        }
    }
    static func cancelOnThread(_ l: Ledger, _ log: T164EventLog, _ tag: String,
                               finish: @escaping (T164FakeRequest) -> Void) -> DispatchSemaphore {
        let returned = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            l.cancelAll(finishCancelled: finish)
            log.add("\(tag) returned")
            returned.signal()
        }
        return returned
    }
}

// MARK: - Task 161 test-only diagnostics (owner approval A). Not production code; nothing here is used by the P1 path.

/// Pure measurement helpers (visible 420v bytes per plane, row padding excluded).
enum T161Diag {
    static func planeBytes(_ pb: CVPixelBuffer) -> [[UInt8]] {
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        var out: [[UInt8]] = []
        for i in 0..<CVPixelBufferGetPlaneCount(pb) {
            guard let base = CVPixelBufferGetBaseAddressOfPlane(pb, i) else { out.append([]); continue }
            let rowBytes = CVPixelBufferGetWidthOfPlane(pb, i) * (i == 0 ? 1 : 2)   // 420v: Y 1 byte per sample, CbCr 2 bytes per pair
            let bpr = CVPixelBufferGetBytesPerRowOfPlane(pb, i), rows = CVPixelBufferGetHeightOfPlane(pb, i)
            let ptr = base.assumingMemoryBound(to: UInt8.self)
            var bytes: [UInt8] = []
            bytes.reserveCapacity(rowBytes * rows)
            for y in 0..<rows { bytes.append(contentsOf: UnsafeBufferPointer(start: ptr + y * bpr, count: rowBytes)) }
            out.append(bytes)
        }
        return out
    }
    static func sha(_ bytes: [UInt8]) -> String { SHA256.hash(data: Data(bytes)).map { String(format: "%02x", $0) }.joined() }
    static func attachments(_ pb: CVPixelBuffer) -> [String: String] {
        var out: [String: String] = [:]
        for (mode, tag) in [(CVAttachmentMode.shouldPropagate, "propagate"), (CVAttachmentMode.shouldNotPropagate, "notPropagate")] {
            if let cf = CVBufferCopyAttachments(pb, mode) {
                for (k, v) in (cf as NSDictionary) { out["\(tag):\(k)"] = "\(v)" }
            }
        }
        return out
    }
    static func describe(_ pb: CVPixelBuffer) -> [String: Any] {
        var planes: [[String: Int]] = []
        for i in 0..<CVPixelBufferGetPlaneCount(pb) {
            planes.append(["width": CVPixelBufferGetWidthOfPlane(pb, i), "height": CVPixelBufferGetHeightOfPlane(pb, i),
                           "bytesPerRow": CVPixelBufferGetBytesPerRowOfPlane(pb, i)])
        }
        return ["format": SharedFramePreview.fourCC(CVPixelBufferGetPixelFormatType(pb)), "width": CVPixelBufferGetWidth(pb),
                "height": CVPixelBufferGetHeight(pb), "ioSurface": CVPixelBufferGetIOSurface(pb) != nil, "planes": planes,
                "attachments": attachments(pb)]
    }
    static func stats(_ a: [UInt8], _ b: [UInt8]) -> [String: Any] {
        guard !a.isEmpty, a.count == b.count else { return ["comparable": false, "countA": a.count, "countB": b.count] }
        var differing = 0, maxAbs = 0, sum = 0
        for i in 0..<a.count {
            let d = abs(Int(a[i]) - Int(b[i]))
            if d != 0 { differing += 1; sum += d; if d > maxAbs { maxAbs = d } }
        }
        return ["comparable": true, "total": a.count, "differing": differing, "maxAbs": maxAbs, "meanAbs": Double(sum) / Double(a.count)]
    }
    static func planeStats(_ a: [[UInt8]], _ b: [[UInt8]]) -> [String: Any] {
        guard a.count >= 2, b.count >= 2 else { return ["comparable": false, "planesA": a.count, "planesB": b.count] }
        return ["Y": stats(a[0], b[0]), "CbCr": stats(a[1], b[1])]
    }
    static func emit(_ rec: [String: Any], tag: String = "OTF-T161-DIAG") {
        if JSONSerialization.isValidJSONObject(rec),
           let d = try? JSONSerialization.data(withJSONObject: rec, options: [.sortedKeys]), let s = String(data: d, encoding: .utf8) {
            print("\(tag) \(s)")
        } else {
            print("\(tag) non-JSON \(rec)")
        }
        fflush(stdout)   // Task 162: keep a record on one line (task 161's frame-15 line was split by XCTest output)
    }
    static func orNA(_ value: Any?) -> Any { value ?? "NOT_AVAILABLE" }
}

/// Test-only compositor: the SAME P1 instructions, source/render-context attributes and normalizer call as `SharedFramePreviewCompositor`,
/// but processed synchronously in startRequest so the compositor-delivered source buffer and the render-context destination can be observed.
/// For frames 5 and 15 it additionally renders the reader-decoded source into a render-context buffer and the compositor source into a
/// normalizer-allocated buffer (one variable at a time). No cancellation logic: nothing is ever pending when startRequest returns.
final class T161CaptureCompositor: NSObject, AVVideoCompositing, @unchecked Sendable {
    struct Capture {
        var compositionTime = ""
        var layer = ""
        var context: [String: Any] = [:]
        var sourceInfo: [String: Any] = [:]
        var sourcePlanes: [[UInt8]] = []
        var ccPreInfo: [String: Any] = [:]
        var cc: [[UInt8]] = []
        var ccInfo: [String: Any] = [:]
        var cr: [[UInt8]] = []
        var oc: [[UInt8]] = []
        var ocInfo: [String: Any] = [:]
        var errors: [String] = []
    }
    static let wanted: Set<Int> = [5, 15]
    static let lock = NSLock()
    nonisolated(unsafe) static var readerSources: [Int: CVPixelBuffer] = [:]
    nonisolated(unsafe) static var normalizer: SourceColorNormalizer?
    nonisolated(unsafe) static var captures: [Int: Capture] = [:]
    static func reset(readerSources r: [Int: CVPixelBuffer], normalizer n: SourceColorNormalizer) {
        lock.lock(); readerSources = r; normalizer = n; captures = [:]; lock.unlock()
    }
    static func capture(_ k: Int) -> Capture? { lock.lock(); defer { lock.unlock() }; return captures[k] }

    var canConformColorOfSourceFrames: Bool { true }
    let sourcePixelBufferAttributes: [String: any Sendable]? = [kCVPixelBufferPixelFormatTypeKey as String: [kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange]]
    let requiredPixelBufferAttributesForRenderContext: [String: any Sendable] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
        kCVPixelBufferIOSurfacePropertiesKey as String: [String: Int](),
    ]
    private let ctxLock = NSLock()
    private var renderContext: AVVideoCompositionRenderContext?
    func renderContextChanged(_ newRenderContext: AVVideoCompositionRenderContext) { ctxLock.lock(); renderContext = newRenderContext; ctxLock.unlock() }
    func cancelAllPendingVideoCompositionRequests() {}

    func startRequest(_ request: AVAsynchronousVideoCompositionRequest) {
        let t = request.compositionTime, k = Int((t.seconds * 30).rounded())
        Self.lock.lock(); let reader = Self.readerSources[k]; let normalizer = Self.normalizer; Self.lock.unlock()
        ctxLock.lock(); let context = renderContext; ctxLock.unlock()
        guard let ins = request.videoCompositionInstruction as? SharedFramePreviewInstruction, let normalizer, let context else {
            request.finish(with: NSError(domain: "T161CaptureCompositor", code: 1)); return
        }
        var layers: [NormalizerLayer] = []
        var compSource: CVPixelBuffer?
        for l in ins.layers.reversed() {
            guard let s = request.sourceFrame(byTrackID: l.trackID) else { request.finish(with: NSError(domain: "T161CaptureCompositor", code: 2)); return }
            compSource = s
            layers.append(NormalizerLayer(pixelBuffer: s, declaration: l.declaration, transform: l.transform, opacity: 1))
        }
        guard let out = context.newPixelBuffer() else { request.finish(with: NSError(domain: "T161CaptureCompositor", code: 3)); return }
        let wanted = Self.wanted.contains(k)
        var cap = Capture()
        if wanted {
            cap.compositionTime = "\(t.value)/\(t.timescale)"
            cap.layer = ins.layers.map { "track \($0.trackID) transform \($0.transform) declaration \($0.declaration)" }.joined(separator: "; ")
            cap.context = ["size": "\(context.size)", "renderScale": Double(context.renderScale), "renderTransform": "\(context.renderTransform)",
                           "pixelAspectRatio": "\(context.pixelAspectRatio)", "edgeWidths": "\(context.edgeWidths)",
                           "highQualityRendering": context.highQualityRendering]
            cap.ccPreInfo = T161Diag.describe(out)
            if let s = compSource { cap.sourceInfo = T161Diag.describe(s); cap.sourcePlanes = T161Diag.planeBytes(s) }
        }
        do { _ = try normalizer.render(layers: layers, into: out) } catch { request.finish(with: error); return }
        if wanted {
            cap.cc = T161Diag.planeBytes(out); cap.ccInfo = T161Diag.describe(out)
            if let l = ins.layers.first, let reader {
                if let out2 = context.newPixelBuffer() {
                    do {
                        _ = try normalizer.render(layers: [NormalizerLayer(pixelBuffer: reader, declaration: l.declaration, transform: l.transform, opacity: 1)], into: out2)
                        cap.cr = T161Diag.planeBytes(out2)
                    } catch { cap.errors.append("ctxReader render: \(error)") }
                } else { cap.errors.append("ctxReader: no render-context buffer") }
            } else { cap.errors.append("ctxReader: reader source or layer unavailable") }
            do { let (o, _) = try normalizer.render(layers: layers); cap.oc = T161Diag.planeBytes(o); cap.ocInfo = T161Diag.describe(o) }
            catch { cap.errors.append("ownComp render: \(error)") }
            Self.lock.lock(); Self.captures[k] = cap; Self.lock.unlock()
        }
        request.finish(withComposedVideoFrame: out)
    }
}
