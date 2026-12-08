#if DEBUG
import AppKit
import AVFoundation
import CoreVideo
import CryptoKit
import IOSurface
import OnTheFrameEngine

/// SP-EXPORT-E4D task 174/178/187 (DEBUG only, explicit argument only; design PREVIEW-INTEGRATION-DESIGN.md §0.14, §0.19, §0.26, approved
/// with the task 174, 178 and 187 refinements). Compares frames of the ACTUAL installed P1 Preview item (a dedicated 420v
/// AVPlayerItemVideoOutput attached through the existing `itemCreatedHookForTest` before `replaceCurrentItem`) with an independent
/// AVAssetReaderVideoCompositionOutput read of the same installed composition, each target acquired after a settled paused seek AND during
/// actual forward PLAY (a paused buffer is never PLAY evidence).
/// Profiles (`-OTFP1ReaderParityProfile <sd709|mono09>`, default sd709; any other value is NOT_RUN):
///  * sd709 — task-117 SD709.mp4, frames 5 and 15; the Reader is the reference only when both frames equal the full task 162/169 Engine
///    anchors (evidence level anchoredComposition, verdict MATCH). Contract unchanged since task 178.
///  * mono09 — the owner's real 29.97 fps video (isolated copy). Task 187 separates two components (task 186 contract):
///    direct pixel parity on frames 300, 1000, 1001, 1003 (eight paused/PLAY byte comparisons against per-frame valid Reader references), and
///    repeated-sample output evidence for frame 1002 (container mapping, exact paused acquisition, paused 1001/1002 consistency, Reader sample
///    PTS/duration coverage of [1002/30, 1003/30), Preview video-output sequence). No independent anchor exists (references are never VALID);
///    success is UNANCHORED_OUTPUT_MATCH, limited to output evidence. AVPlayerLayer presentation is UNOBSERVABLE.
/// Launch: `open -n -W -a OnTheFrame.app <run folder> --args -OTFLayoutReset -OTFLayoutSuite <suite> -OTFProductionPreviewP1 -OTFP1ReaderParity
/// [<run folder>] [-OTFP1ReaderParityProfile <name>]` with `<run folder>/sources/<fixture>` an isolated copy. The dispatch is in
/// application(_:open:), so the run folder must be opened as a document URL. Writes `<run folder>/p1-reader-parity.json` and, only for proven
/// mismatches, at most four frame pairs under `<run folder>/out/`. The app then terminates without saving.
/// Limitation kept explicit in the result: an additional video output is attached to the item during this verification; the result does not
/// claim identity with playback that has no such output, nor anything about the AVPlayerLayer, physical display, overlays or Export.
@MainActor
enum P1PreviewReaderParity {
    nonisolated static let version = "p1-reader-parity-191"
    nonisolated static let width = 1920, height = 1080
    static let seekAcquireSeconds = 5.0, playStartSeconds = 2.0, playSeconds = 3.0, applySeconds = 15.0
    static let playPollNanoseconds: UInt64 = 4_000_000
    nonisolated static let dumpPairLimit = 4
    nonisolated static let planeBytes = 1920 * 1080 + 1920 * 540
    nonisolated static let maxDumpBytes = dumpPairLimit * 2 * planeBytes
    nonisolated static let readerSampleLogLimit = 64, playLogLimit = 300
    /// Task 191: at most this many CMSampleTimingInfo entries are recorded per timing array (a composition output buffer holds one sample).
    nonisolated static let timingArrayLimit = 4
    /// Minimum PLAY polls whose requested item time lies inside the repeated frame interval for a sequence judgement.
    nonisolated static let minimumRepeatIntervalPolls = 3
    static let declarationBT709 = "BT.709/BT.709/BT.709 video range"

    // MARK: profiles

    /// One forward-PLAY window: settle (paused, exact) at `settle`, play, acquire `frames` as fresh buffers.
    struct PlayWindow { let settle: Int; let frames: [Int] }
    /// One Reader window. The first lead-in is the reference read; further lead-ins are stability variants (hashes only).
    /// A nil lead-in reads the item from its start without a time range (the task 176 SD709 read).
    struct ReaderWindow { let frames: [Int]; let leadIns: [Int?] }
    struct Profile {
        let name: String, evidenceLevel: String, matchVerdict: String
        let fixtureName: String, fixtureSHA256: String, fixtureProvenance: String
        let sourceFrames: Int, naturalSize: CGSize, expectedFit: CGAffineTransform
        /// All acquired targets (paused seek and PLAY windows); `pixelTargets` are the direct-comparison frames, `repeatTargets` the
        /// repeated-sample frames verified by the temporal component.
        let targets: [Int], pixelTargets: [Int], repeatTargets: [Int]
        let playWindows: [PlayWindow], readerWindows: [ReaderWindow]
        /// Full visible-plane SHA-256 [Y, CbCr] per target; nil: no independent anchor (the reference is UNANCHORED, never VALID).
        let anchors: [Int: [String]]?
        let anchorProvenance: String
        let crossFrame: (preview: Int, reader: Int)
        let mutationFrame: Int
        let repeatPairs: [(Int, Int)]
        /// Hypothesis H (container sample table): output frame → expected source sample index; nil: no mapping prerequisite.
        let hypothesis: [Int: Int]?
        let hypothesisRepeats: Set<Int>
        /// Samples whose PTS must equal exactly i·1001/30000 under H.
        let hypothesisSamplePTS: [Int]
        let staleTrimLength: Int
        let limitations: [String]
    }

    static let sd709 = Profile(
        name: "sd709", evidenceLevel: "anchoredComposition", matchVerdict: "MATCH",
        fixtureName: "SD709.mp4", fixtureSHA256: "5f82fe0246a628dc71f83b765233a33317b736b8c0d7efed2d6191832d7346c8",
        fixtureProvenance: "task-117 independent fixture SpExportE4d-IndColor-20261127-01/full/SD709.mp4 (the file behind the anchors)",
        sourceFrames: 30, naturalSize: CGSize(width: 640, height: 480), expectedFit: CGAffineTransform(a: 2.25, b: 0, c: 0, d: 2.25, tx: 240, ty: 0),
        targets: [5, 15], pixelTargets: [5, 15], repeatTargets: [],
        playWindows: [PlayWindow(settle: 0, frames: [5, 15])], readerWindows: [ReaderWindow(frames: [5, 15], leadIns: [nil])],
        // Full SHA-256 of the visible 420v planes [Y 1920×1080, CbCr 1920×540 bytes, row padding excluded] of the P1 composed output (`p1Out`)
        // for SD709 frames 5 and 15, equal in task 162 and task 169 (each also equals `directFalseOut`, the normalizer render of the decode that
        // matched ref-SD709.yuv). Frames 5 and 15 share the same CbCr plane.
        anchors: [
            5: ["ddcee73443e3fab3bb9a7cc0380df63bb057a9e6087793ec6754a38341a5deee", "0a215a67232084074a88883163a374229a53611dce5285518750e99a12994004"],
            15: ["eae2658fc05755f64655f1631b4b3cf7a003628ca1faf8a54605638d25d601a7", "0a215a67232084074a88883163a374229a53611dce5285518750e99a12994004"],
        ],
        anchorProvenance: "Results/SpExportE4d-P1Engine-T162-01/test.log (manifest 615dcf96…) and Results/SpExportE4d-P2Engine-T169-01/test.log " +
            "(manifest b2fd94c5…): OTF-T161-DIAG outputPlaneSHA256.p1Out for frames 5 and 15 (testP1FramesEqualTheCanonicalNormalizerAndTheDEBUGBaseline)",
        crossFrame: (preview: 5, reader: 15), mutationFrame: 5, repeatPairs: [],
        hypothesis: nil, hypothesisRepeats: [], hypothesisSamplePTS: [], staleTrimLength: 29,
        limitations: ["Frames 5 and 15 share one CbCr plane; the cross-frame control discriminates through Y."])

    static let mono09 = Profile(
        name: "mono09", evidenceLevel: "sameCompositionUnanchored", matchVerdict: "UNANCHORED_OUTPUT_MATCH",
        fixtureName: "09-monochrome.mp4", fixtureSHA256: "794f2c1da2406a8b3e054065c84a262d91917439bf49d8a82e9fd237b1fe7184",
        fixtureProvenance: "isolated copy of the owner's real 29.97 fps video used in tasks 166, 171 and 172 (SHA-256 794f2c1d…)",
        sourceFrames: 9737, naturalSize: CGSize(width: 1920, height: 1080), expectedFit: .identity,
        targets: [300, 1000, 1001, 1002, 1003], pixelTargets: [300, 1000, 1001, 1003], repeatTargets: [1002],
        playWindows: [PlayWindow(settle: 290, frames: [300]), PlayWindow(settle: 990, frames: [1000, 1001, 1002, 1003])],
        readerWindows: [ReaderWindow(frames: [300], leadIns: [10]), ReaderWindow(frames: [1000, 1001, 1002, 1003], leadIns: [10, 2, 30])],
        anchors: nil, anchorProvenance: "none: no independent source-colour reference exists for this media",
        crossFrame: (preview: 300, reader: 1003), mutationFrame: 300, repeatPairs: [(1001, 1002)],
        hypothesis: [300: 299, 1000: 999, 1001: 1000, 1002: 1000, 1003: 1001], hypothesisRepeats: [1002],
        hypothesisSamplePTS: [298, 299, 300, 998, 999, 1000, 1001, 1002], staleTrimLength: 9736,
        limitations: [
            "Same-composition parity only: no independent source-colour anchor; Reader references are UNANCHORED, never VALID; no source-colour correctness claim.",
            "The container sample-table mapping is an expectation; it does not independently prove AVFoundation's actual sample selection.",
            "Reader temporal coverage and the Preview OUTPUT sequence are output-timeline evidence; AVPlayerLayer presentation is UNOBSERVABLE.",
            "containsTweening = false on the P1 instruction is an unverified causal hypothesis for a repeated-frame omission; aggregate request counts are not per-request timestamps.",
            "Per-frame Reader stability is tested only for the selected boundary frames; frame 300 has a single-window reference, not multi-window stability.",
            "The 33.4/66.8 s repeated frames accepted on 2026-11-21 belong to 05 Reading Light.mp4, not this fixture.",
        ])

    static let profiles: [String: Profile] = ["sd709": sd709, "mono09": mono09]

    // MARK: records

    final class Box: @unchecked Sendable { var outputs: [(item: AVPlayerItem, output: AVPlayerItemVideoOutput, generation: Int)] = [] }
    final class ReaderInput: @unchecked Sendable {
        let asset: AVAsset, videoComposition: AVVideoComposition
        init(asset: AVAsset, videoComposition: AVVideoComposition) { self.asset = asset; self.videoComposition = videoComposition }
    }
    struct Planes: Sendable { let y: [UInt8]; let c: [UInt8] }
    struct BufferInfo: Codable, Sendable {
        var pixelFormat = "", width = 0, height = 0, planeCount = 0
        var planeWidths: [Int] = [], planeHeights: [Int] = [], bytesPerRow: [Int] = []
        var primaries: String?, transfer: String?, matrix: String?
        var planeSHA256: [String] = []
        var formatProblems: [String] = [], metadataProblems: [String] = []
    }
    struct Acquisition: Codable {
        var mode = "", frame = 0, itemID = "", generation = 0
        var requestedItemTime = "", returnedDisplayTime: String?, exactTime = false
        var settle: SeekSettlement?, playWindowSettle: Int?, playing: Bool?, acquiredAfterSeconds: Double?, attempts = 0, newBufferSignals = 0
        var rejectedCandidates: [String] = [], buffer: BufferInfo?, missing: [String] = [], stale: String?
    }
    /// Exact rational time (value/timescale) kept as integers so classifications never use floating point.
    struct RTime: Codable, Sendable, Equatable { var value: Int64 = 0, timescale: Int32 = 0, valid = false }
    /// One PLAY poll record (bounded): every copied buffer, and every poll whose request lies in the repeated-frame neighbourhood.
    struct PlayRecord: Codable, Sendable {
        var poll = 0, tMs = 0.0, requested = RTime(), requestedFrame: Int?, hasNew = false, copied = false
        var display = RTime(), displayFrame: Int?, bufferAddress: String?, ioSurfaceID: UInt32?
    }
    struct PlaySummary: Codable {
        var settleFrame = 0, frames: [Int] = []
        var startItemTime = "", started = false, polls = 0, newBufferSignals = 0, buffersCopied = 0, distinctDisplayTimes = 0
        var firstDisplayTime: String?, lastDisplayTime: String?, maxWakeGapMs = 0.0, meanWakeGapMs = 0.0, elapsedSeconds = 0.0, stopReason = ""
        var log: [PlayRecord] = [], logDropped = 0
    }
    /// Task 191: a CMTime exactly as returned (value, timescale, flags, epoch); `numeric` is CMTime.isNumeric.
    struct RawTime: Codable, Sendable, Equatable { var value: Int64 = 0, timescale: Int32 = 0, flags: UInt32 = 0, epoch: Int64 = 0, numeric = false }
    struct TimingEntry: Codable, Sendable, Equatable { var duration = RawTime(), pts = RawTime(), dts = RawTime() }
    /// One Reader sample. `pts` = CMSampleBufferGetPresentationTimeStamp, `duration` = CMSampleBufferGetDuration (both unchanged since task 187).
    /// Task 191 adds every Core Media timing source (status codes and raw values) and the duration evidence derived from them by
    /// `durationEvidence`; Reader coverage uses `evidenceDuration` only when `durationEvidence` is VALID.
    struct ReaderSample: Codable, Sendable {
        var pts = RTime(), duration = RTime()
        var numSamples = 0, getDurationRaw = RawTime(), outputDuration = RawTime(), outputPTS = RawTime()
        var timingInfoStatus: Int32 = 0, timingInfo: TimingEntry?
        var timingArrayStatus: Int32 = 0, timingArrayNeeded = 0, timingArray: [TimingEntry] = []
        var outputTimingArrayStatus: Int32 = 0, outputTimingArrayNeeded = 0, outputTimingArray: [TimingEntry] = []
        var durationEvidence = "", durationDetail = "", evidenceDuration = RTime()
    }
    struct ReaderRun: Codable, Sendable {
        var alwaysCopiesSampleData = true, role = "", windowFrames: [Int] = [], leadIn: Int?, rangeStart: String?, rangeEndExclusive: String?
        var compositorClass = "", status = "", error: String?
        var samples = 0, offGridSamples = 0, firstSampleTime: String?, lastSampleTime: String?, frames: [String: BufferInfo] = [:]
        var sampleLog: [ReaderSample] = [], sampleLogDropped = 0
    }
    struct MappingEntry: Codable {
        var frame = 0, compositionTime = "", expectedSample: Int?, containerSample: Int?, containerSamplePTS: String?
        var containerRepeatsPrevious = false, expectedRepeatsPrevious = false
    }
    struct SampleMapping: Codable {
        var status = "NOT_EVALUATED", hypothesis = "", provenance = "", trackTimeRange: String?, segments: [String] = []
        var trackStart: String?, firstPTS: String?, sampleCount: Int?, samplePTS: [String: String] = [:], entries: [MappingEntry] = []
        /// Container-repeated output frames inside every Reader window range (the only expected Reader omissions); must equal the hypothesis.
        var windowRepeatFrames: [Int] = []
        var problems: [String] = []
        var note = "Container-derived expectation only; actual output evidence is recorded separately and this does not prove AVFoundation's sample selection."
    }
    /// STABLE (all variants present, equal), UNSTABLE (all present, differ), PARTIAL (some variants), ABSENT (none), INVALID (format/metadata
    /// problem), SINGLE_WINDOW_VALID (one variant only: a valid reference, multi-window stability not tested).
    struct FrameStability: Codable, Sendable { var frame = 0, status = "", variants = 0, present = 0, detail = "" }
    struct Consistency: Codable { var pair: [Int] = [], path = "", result = "", detail = "" }
    struct Temporal: Codable {
        var frame = 0, readerPresence = "", readerCoverage = "", readerDetail: [String] = [], readerUnexpectedOmissions: [Int] = []
        var previewPresence = "", previewOutputSequence = "", previewDetail: [String] = []
        var previewPresentationCoverage = "UNOBSERVABLE"
    }
    struct Comparison: Codable {
        var mode = "", frame = 0, verdict = "", preconditionFailures: [String] = []
        var yEqual: Bool?, cbcrEqual: Bool?, differingBytes: [String: Int]?, firstDifference: [String: Int]?, dumps: [String] = []
    }
    /// `evidence`: "runtime" (captured runtime data, or copies of it, judged by the actual functions) or "synthetic" (constructed input that
    /// exercises the actual classifier only; never evidence about the observed Reader or Preview).
    struct Control: Codable { var name = "", passed: Bool?, detail = "", evidence = "runtime" }
    struct Result: Codable {
        var version = P1PreviewReaderParity.version, startedUTC = "", finishedUTC = "", appBinarySHA256 = ""
        var profile = "", evidenceLevel = "", fixture: [String: String] = [:]
        var identity: [String: String] = [:], plan: [String: String] = [:], planChecks: [String: Bool] = [:], path = ""
        var anchors: [String: [String]] = [:], anchorProvenance = "", sampleMapping = SampleMapping()
        var acquisitions: [Acquisition] = [], playWindows: [PlaySummary] = [], readerReads: [ReaderRun] = []
        var referenceStatus: [String: String] = [:], frameStability: [FrameStability] = [], repeatConsistency: [Consistency] = []
        var temporal: [Temporal] = [], pixelParity = "", evidenceCompleteness = ""
        var installedObjectsUnchangedByReader: Bool?, comparisons: [Comparison] = [], controls: [Control] = []
        var setup: [String] = [], verdict = "NOT_RUN", verdictReasons: [String] = []
        /// Task 191: harness lifecycle observations (replacement item identity and uptimes); recorded only, never part of the verdict.
        var lifecycleNotes: [String] = []
        var evidenceDumpBytes = 0, maxEvidenceDumpBytes = P1PreviewReaderParity.maxDumpBytes, resourceLimits: [String: String] = [:]
        var limitations = [
            "An additional AVPlayerItemVideoOutput (420v) is attached to the Preview item during this verification; no claim is made for playback without it.",
            "Video-output buffers are compared, not AVPlayerLayer scan-out or the physical display; overlays and Export are out of scope.",
            "Rare cancellation scenarios remain NOT_EXERCISED; shutdown lifecycle gaps remain INCOMPLETE_EVIDENCE; CIContext deallocation is deferred.",
        ]
    }
    struct RunState { var prerequisitesMet = false, notApplicable: String?, referenceOK: [Int: Bool] = [:] }
    enum Failure: Error, CustomStringConvertible {
        case notRun(String), notApplicable(String), inconclusive(String)
        var description: String {
            switch self { case .notRun(let s): "NOT_RUN: \(s)"; case .notApplicable(let s): "NOT_APPLICABLE: \(s)"; case .inconclusive(let s): "INCONCLUSIVE: \(s)" }
        }
    }

    // MARK: entry

    /// The run folder: an opened directory URL (existing self-test convention) or the path following the flag.
    static func runDirectory(args: [String], urls: [URL]) -> URL? {
        if let u = urls.first(where: { $0.hasDirectoryPath }) { return u }
        guard let p = FullPreviewParitySelfTest.value(after: "-OTFP1ReaderParity", in: args), !p.hasPrefix("-") else { return nil }
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: p, isDirectory: &isDir), isDir.boolValue else { return nil }
        return URL(fileURLWithPath: p, isDirectory: true)
    }

    /// Default sd709 when the flag is absent; a present flag needs a supported value (a missing value or another flag is rejected).
    static func profileName(args: [String]) -> String {
        guard args.contains("-OTFP1ReaderParityProfile") else { return "sd709" }
        return FullPreviewParitySelfTest.value(after: "-OTFP1ReaderParityProfile", in: args) ?? ""
    }

    static func run(folder: URL, args: [String]) async {
        var r = Result()
        let iso = ISO8601DateFormatter()
        r.startedUTC = iso.string(from: Date())
        let name = profileName(args: args)
        r.profile = name
        let box = Box()
        var state = RunState()
        if let p = profiles[name] {
            r.evidenceLevel = p.evidenceLevel
            r.anchors = Dictionary(uniqueKeysWithValues: (p.anchors ?? [:]).map { ("\($0.key)", $0.value) })
            r.anchorProvenance = p.anchorProvenance
            r.limitations += p.limitations
            r.resourceLimits = ["seekAcquireSeconds": "\(seekAcquireSeconds)", "playSecondsPerWindow": "\(playSeconds)", "applySeconds": "\(applySeconds)",
                                "playPollMs": "\(playPollNanoseconds / 1_000_000)", "dumpPairLimit": "\(dumpPairLimit)", "maxDumpBytes": "\(maxDumpBytes)",
                                "readerSampleLogLimit": "\(readerSampleLogLimit) per read", "playLogLimit": "\(playLogLimit) per window",
                                "retainedPlaneSetsMax": "\(p.targets.count * 3) (Preview paused, Preview PLAY, Reader reference) × \(planeBytes) bytes"]
            do { try await execute(folder: folder, profile: p, box: box, result: &r, state: &state) }
            catch {
                r.setup.append("execution stopped: \(error)")
                if let f = error as? Failure, case .notApplicable(let s) = f { state.notApplicable = s }
            }
            cleanup(box)
            decide(&r, profile: p, state: state)
        } else {
            r.setup.append("unsupported profile '\(name)' (supported: \(profiles.keys.sorted()))")
            r.verdict = "NOT_RUN"; r.verdictReasons = r.setup
        }
        r.finishedUTC = iso.string(from: Date())
        let current = ProjectStore.shared.player.currentItem
        r.lifecycleNotes.append("result written at uptime t=\(SharedFramePreviewDiagnostics.now()) ns; current item \(current.map { hex($0) } ?? "none"); " +
            "the app terminates immediately afterwards (FullPreviewParitySelfTest.finish); no wait is added, so a compositor summary logged at " +
            "appWillTerminate reflects the requests in flight at that moment")
        FullPreviewParitySelfTest.write(r, folder.appendingPathComponent("p1-reader-parity.json"))
        FullPreviewParitySelfTest.finish()   // clears the hook, discards without saving, terminates
    }

    /// Every path: pause, remove this harness's outputs from their items (other outputs are never touched), clear the hook.
    static func cleanup(_ box: Box) {
        let s = ProjectStore.shared
        if s.isPlaying { s.pause() }
        for e in box.outputs where e.item.outputs.contains(where: { $0 === e.output }) { e.item.remove(e.output) }
        box.outputs.removeAll()
        s.itemCreatedHookForTest = nil
    }

    // MARK: run

    static func execute(folder: URL, profile p: Profile, box: Box, result r: inout Result, state: inout RunState) async throws {
        let s = ProjectStore.shared
        guard ProjectStore.productionPreviewP1Enabled else { throw Failure.notRun("-OTFProductionPreviewP1 is required (P1 flag off)") }
        let src = folder.appendingPathComponent("sources").appendingPathComponent(p.fixtureName)
        guard FileManager.default.fileExists(atPath: src.path) else { throw Failure.notRun("missing \(src.path)") }
        r.fixture = ["path": src.path, "expectedSHA256": p.fixtureSHA256, "provenance": p.fixtureProvenance, "sha256Before": FullPreviewParityIO.sha256(src)]
        defer { r.fixture["sha256After"] = FullPreviewParityIO.sha256(src) }
        guard r.fixture["sha256Before"] == p.fixtureSHA256 else { throw Failure.notRun("fixture is not the profile's \(p.fixtureName)") }

        // Container sample mapping first (mono09): a rejected or unavailable hypothesis stops the profile before anything is acquired.
        if let h = p.hypothesis {
            r.sampleMapping = await sampleMapping(url: src, profile: p, hypothesis: h)
            guard r.sampleMapping.status == "CONFIRMED" else { throw Failure.notApplicable("sample mapping \(r.sampleMapping.status): \(r.sampleMapping.problems)") }
        } else { r.sampleMapping.status = "NOT_REQUIRED (anchored profile)" }

        // A dedicated output per new Preview item, attached before replaceCurrentItem. Existing outputs are neither read nor removed.
        s.itemCreatedHookForTest = { item, g in
            let o = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            item.add(o)
            box.outputs.append((item: item, output: o, generation: g))
        }
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil && s.previewHost?.window != nil }
        guard let view = s.previewHost, let window = s.editorWindow else { throw Failure.notRun("editor window or Preview view missing") }
        NSApp.activate(); window.makeKeyAndOrderFront(nil)
        r.appBinarySHA256 = FullPreviewParitySelfTest.appBinaryHash()

        let media = try await MediaProbe.inspect(src)
        s.assetCache[media.url.standardizedFileURL.path] = media
        // Task 182: media with sound must also be placed on the audio lane (Timeline.placing requires it; task 181 NOT_RUN). Silent media
        // (SD709) keeps nil exactly as before. The linked audio clip does not enter the video composition; validation is not bypassed.
        r.fixture["hasAudio"] = "\(media.hasAudio)"
        let timeline = try Timeline().registering(media)
            .placing(media: media.id, at: 0, videoLane: Lane.videoID, audioLane: media.hasAudio ? Lane.audioID : nil, clipID: FullPreviewParityScenes.id(174))
        let scene = ParityScene(name: "P1-\(p.name)", timeline: timeline, reference: nil, frames: p.targets,
                                target: { _ in FullPreviewParityScenes.pillar(-1) }, sourceFrame: { $0 }, sourceFile: { _ in p.fixtureName },
                                layout: { _ in [] }, colourTagged: nil, roi: nil, upperLayer: nil, edgeFrames: [], anchorFrame: nil, files: [p.fixtureName])
        s.loadTimelineForTest(timeline)
        let applied = await LaneSelfTest.waitUntil(applySeconds) {
            s.appliedGeneration == s.generation && s.player.currentItem?.status == .readyToPlay && s.installedPreviewRenderPath != nil
        }
        guard applied, s.timeline == timeline else { throw Failure.notRun("timeline not applied or no installed path record within \(applySeconds) s") }
        guard let item = s.player.currentItem, let entry = box.outputs.last(where: { $0.item === item }) else {
            throw Failure.notRun("no harness output on the current Preview item (hook not applied)")
        }
        let installed = s.installedPreviewRenderPath
        r.path = installed.map { String(describing: $0.path) } ?? "none"
        r.identity = ["item": hex(item), "hookGeneration": "\(entry.generation)", "storeGeneration": "\(s.generation)",
                      "installedGeneration": installed.map { "\($0.generation)" } ?? "none", "itemOutputs": "\(item.outputs.count)",
                      "harnessOutputAttached": "\(item.outputs.contains { $0 === entry.output })",
                      "spectrumTimingOutputPresent": "\(s.spectrumPreview.playback.timing.output != nil)"]
        guard let rec = installed, rec.itemID == ObjectIdentifier(item), rec.generation == entry.generation, entry.generation == s.generation else {
            throw Failure.notRun("installed path record does not describe the current item and generation")
        }
        guard case .sharedFrameP1(let summary) = rec.path else { throw Failure.notRun("installed path is not sharedFrameP1: \(r.path)") }
        guard summary.instructionCount == 1, summary.layerCount == 1, summary.declaration == declarationBT709 else {
            throw Failure.notRun("unexpected P1 summary \(summary)")
        }
        state.prerequisitesMet = true
        s.selection = nil
        let planApplicable = checkPlan(item: item, media: media, profile: p, result: &r)

        // Preview: settled paused seeks, then actual forward PLAY windows (fresh buffers only).
        var preview: [String: Planes] = [:]
        for k in p.targets {
            let (a, pl) = await acquirePaused(k, scene: scene, view: view, item: item, output: entry.output, generation: entry.generation)
            r.acquisitions.append(a); if let pl { preview["pausedSeek-\(k)"] = pl }
        }
        for w in p.playWindows {
            let focus = p.repeatTargets.filter { w.frames.contains($0) }
            let (acqs, sum, planes) = await acquirePlay(window: w, focusRepeats: focus, scene: scene, view: view, item: item, output: entry.output,
                                                        generation: entry.generation)
            r.acquisitions += acqs; r.playWindows.append(sum)
            for (k, pl) in planes { preview["play-\(k)"] = pl }
        }

        // Reader after Preview acquisition. Copies of the installed objects; nothing belonging to the item is mutated.
        guard let installedVC = item.videoComposition else { throw Failure.inconclusive("installed item has no video composition") }
        let before = (ObjectIdentifier(item.asset), signature(installedVC))
        let input = ReaderInput(asset: (item.asset.copy() as? AVAsset) ?? item.asset,
                                videoComposition: (installedVC.copy() as? AVVideoComposition) ?? installedVC)
        var reference: [Int: (info: BufferInfo, planes: Planes?, onGrid: Bool)] = [:]
        var variantInfos: [Int: [BufferInfo?]] = [:]          // per frame, one entry per lead-in variant of its window
        var referenceSamples: [ReaderSample] = []              // boundary-window reference read (used by the repeated-sample controls)
        var variantSampleLogs: [[ReaderSample]] = []           // every boundary-window variant (coverage must hold in each)
        for w in p.readerWindows {
            for (vi, lead) in w.leadIns.enumerated() {
                let readResult = await read(input, copies: true, frames: w.frames, range: lead.map { readerRange(frames: w.frames, leadIn: $0) })
                var run = readResult.0
                run.role = vi == 0 ? "reference (alwaysCopiesSampleData = true)" : "window-stability variant (hashes only)"
                run.leadIn = lead
                if vi == 0 {
                    for k in w.frames { if let info = run.frames["\(k)"] { reference[k] = (info, readResult.1[k], run.offGridSamples == 0) } }
                }
                for k in w.frames { variantInfos[k, default: []].append(run.frames["\(k)"]) }
                if w.frames.contains(where: { p.repeatTargets.contains($0) }) {
                    if vi == 0 { referenceSamples = run.sampleLog }
                    variantSampleLogs.append(run.sampleLog)
                }
                r.readerReads.append(run)
            }
            var diag = await read(input, copies: false, frames: w.frames, range: w.leadIns[0].map { readerRange(frames: w.frames, leadIn: $0) }).0
            diag.role = "diagnostic only (alwaysCopiesSampleData = false); never used as the reference"; diag.leadIn = w.leadIns[0]
            r.readerReads.append(diag)
        }
        // Content, not object identity: the item's videoComposition getter is not documented to return the same instance.
        r.installedObjectsUnchangedByReader = s.player.currentItem === item && before.0 == ObjectIdentifier(item.asset)
            && item.videoComposition.map(signature) == before.1

        // Per-frame Reader stability (task 187): each frame on its own; one omission never invalidates another frame.
        for k in p.targets.sorted() { r.frameStability.append(frameStability(frame: k, variants: variantInfos[k] ?? [])) }
        let stabilityOf = Dictionary(uniqueKeysWithValues: r.frameStability.map { ($0.frame, $0.status) })

        // Reference status: anchored (VALID/INVALID/MISSING) or unanchored (UNANCHORED, never VALID).
        for k in p.targets {
            let status: String
            if let ref = reference[k], ref.info.formatProblems.isEmpty {
                if let anchors = p.anchors { status = ref.info.planeSHA256 == anchors[k] ? "VALID" : "INVALID" } else { status = "UNANCHORED" }
            } else { status = reference[k] == nil ? "MISSING" : "INVALID" }
            r.referenceStatus["\(k)"] = status
            let usable: Bool
            if p.anchors != nil { usable = status == "VALID" }
            else {
                let st = stabilityOf[k] ?? "ABSENT"
                usable = status == "UNANCHORED" && reference[k]?.onGrid == true && (st == "STABLE" || st == "SINGLE_WINDOW_VALID")
            }
            state.referenceOK[k] = usable
        }

        // Direct pixel parity (paused seek and PLAY × pixel targets).
        for mode in ["pausedSeek", "play"] {
            for k in p.pixelTargets {
                let acq = r.acquisitions.first { $0.mode == mode && $0.frame == k }
                r.comparisons.append(compare(mode: mode, k: k, acquisition: acq, preview: preview["\(mode)-\(k)"], readerInfo: reference[k]?.info,
                                             reader: reference[k]?.planes, referenceOK: state.referenceOK[k] ?? false,
                                             referenceStatus: r.referenceStatus["\(k)"] ?? "MISSING", planApplicable: planApplicable))
            }
        }
        r.pixelParity = r.comparisons.contains { $0.verdict == "MISMATCH" } ? "MISMATCH"
            : (r.comparisons.count == p.pixelTargets.count * 2 && r.comparisons.allSatisfy { $0.verdict == "MATCH" } ? "MATCH" : "INCOMPLETE")

        // Repeated-sample pairs: paused consistency is required; PLAY/Reader consistency is checked only when the repeated frame was delivered.
        for (a, b) in p.repeatPairs {
            for path in ["pausedSeek", "play", "reader"] {
                let pa = path == "reader" ? reference[a]?.planes : preview["\(path)-\(a)"]
                let pb = path == "reader" ? reference[b]?.planes : preview["\(path)-\(b)"]
                var c = Consistency(); c.pair = [a, b]; c.path = path
                if let x = pa, let y = pb {
                    let e = planeEquality(x, y)
                    c.result = e.y && e.c ? "CONSISTENT" : "INCONSISTENT"; c.detail = "Y equal \(e.y), CbCr equal \(e.c)"
                } else if path == "pausedSeek" {
                    c.result = "UNAVAILABLE"; c.detail = "frame \(a) or \(b) not acquired by paused seek"
                } else {
                    c.result = "NOT_DELIVERED"; c.detail = "frame \(b) (or \(a)) not delivered on this path; judged by the temporal component"
                }
                r.repeatConsistency.append(c)
            }
        }
        // Temporal component per repeated frame: Reader sample coverage (every boundary variant) and Preview output sequence.
        let expectedOmissions = Set(r.sampleMapping.windowRepeatFrames)
        for k in p.repeatTargets {
            var t = Temporal(); t.frame = k
            let cov = variantSampleLogs.map { readerCoverage(samples: $0, repeatFrame: k, expectedOmissions: expectedOmissions) }
            t.readerPresence = cov.first?.presence ?? "UNOBSERVED"
            if cov.isEmpty { t.readerCoverage = "UNRESOLVED"; t.readerDetail = ["no boundary-window Reader sample log"] }
            else if cov.contains(where: { $0.coverage == "NOT_COVERED" }) { t.readerCoverage = "NOT_COVERED" }
            else if cov.allSatisfy({ $0.coverage == "COVERED" }) { t.readerCoverage = "COVERED" }
            else { t.readerCoverage = "UNRESOLVED" }
            for (i, c) in cov.enumerated() { t.readerDetail.append("variant \(i): \(c.presence) \(c.coverage) — \(c.detail)") }
            t.readerUnexpectedOmissions = Array(Set(cov.flatMap { $0.unexpected })).sorted()
            if let w = r.playWindows.first(where: { $0.frames.contains(k) }) {
                let seq = outputSequence(log: w.log, repeatFrame: k, logComplete: w.logDropped == 0)
                t.previewPresence = seq.presence; t.previewOutputSequence = seq.result; t.previewDetail = seq.detail
            } else { t.previewPresence = "UNOBSERVED"; t.previewOutputSequence = "UNRESOLVED"; t.previewDetail = ["no PLAY window contains frame \(k)"] }
            r.temporal.append(t)
        }

        // Controls 1, 2 and 4 (in memory; captured bytes are never modified).
        let mf = p.mutationFrame
        r.controls.append(crossFrameControl(preview: preview["pausedSeek-\(p.crossFrame.preview)"], previewFrame: p.crossFrame.preview,
                                            readerOther: reference[p.crossFrame.reader]?.planes, readerSame: reference[p.crossFrame.preview]?.planes,
                                            otherFrame: p.crossFrame.reader))
        r.controls.append(mutationControl(plane: "Y", frame: mf, preview: preview["pausedSeek-\(mf)"], reader: reference[mf]?.planes))
        r.controls.append(mutationControl(plane: "CbCr", frame: mf, preview: preview["pausedSeek-\(mf)"], reader: reference[mf]?.planes))
        // Repeated-sample controls (task 187), only for profiles with repeated frames: actual classification functions on copied inputs.
        for k in p.repeatTargets {
            r.controls += repeatControls(repeatFrame: k, samples: referenceSamples, expectedOmissions: expectedOmissions,
                                         previewPrevious: preview["pausedSeek-\(k - 1)"], readerPrevious: reference[k - 1]?.planes,
                                         readerNext: reference[k + 1]?.planes, readerNextOK: state.referenceOK[k + 1] ?? false,
                                         variants: variantInfos, stabilityFrames: p.pixelTargets.filter { (k - 2)...(k + 1) ~= $0 })
        }
        // Bounded dumps for proven mismatches only.
        writeDumps(folder: folder, result: &r, preview: preview, reader: reference.compactMapValues { $0.planes })
        // Control 3 last: replace the item/generation, then an acquisition bound to the old item must be rejected as STALE.
        r.controls.append(await staleControl(timeline: timeline, trimLength: p.staleTrimLength, oldItem: item, oldOutput: entry.output,
                                             oldGeneration: entry.generation))
    }

    // MARK: identity and plan

    static func hex(_ o: AnyObject) -> String { String(UInt(bitPattern: ObjectIdentifier(o).hashValue), radix: 16) }
    /// Installed video composition semantics used by the Reader (compositor class, render size, frame duration, instruction ranges and
    /// required source tracks); compared before and after the Reader to show that nothing the item uses changed.
    static func signature(_ vc: AVVideoComposition) -> String {
        let ins = vc.instructions.map { i in
            "\(i.timeRange.start.value)/\(i.timeRange.start.timescale)+\(i.timeRange.duration.value)/\(i.timeRange.duration.timescale)" +
            " tracks \((i.requiredSourceTrackIDs ?? []).map { "\($0)" })"
        }
        return "\(vc.customVideoCompositorClass.map { String(reflecting: $0) } ?? "builtin") \(vc.renderSize) " +
            "\(vc.frameDuration.value)/\(vc.frameDuration.timescale) \(ins)"
    }

    /// nil when the item still is the installed sharedFrameP1 item of that generation; otherwise why the binding is stale.
    static func staleReason(item: AVPlayerItem, generation: Int) -> String? {
        let s = ProjectStore.shared
        if s.player.currentItem !== item { return "current Preview item changed" }
        if s.generation != generation { return "store generation \(s.generation) != acquisition generation \(generation)" }
        if s.appliedGeneration != s.generation { return "plan application pending" }
        guard let rec = s.installedPreviewRenderPath, rec.itemID == ObjectIdentifier(item), rec.generation == generation, rec.path.isSharedFrame else {
            return "installed path record no longer describes this item and generation as sharedFrameP1"
        }
        return nil
    }

    /// Plan applicability: the installed plan must have the profile's expected shape (for sd709, the Engine anchor scene). A difference is
    /// NOT_APPLICABLE, never a mismatch.
    static func checkPlan(item: AVPlayerItem, media: MediaAsset, profile p: Profile, result r: inout Result) -> Bool {
        var c: [String: Bool] = [:]
        let render = CGSize(width: width, height: height)
        let whole = CMTimeRange(start: .zero, duration: CMTime(value: CMTimeValue(p.sourceFrames), timescale: 30))
        c["sourceFramesExpected"] = media.frameCount == p.sourceFrames
        c["sourceNaturalSizeExpected"] = media.naturalSize == p.naturalSize
        let fit = CompositionPlanner.fitTransform(natural: media.naturalSize, preferred: media.preferredTransform, render: render)
        r.plan["plannerFit"] = "\(fit)"; r.plan["expectedFit"] = "\(p.expectedFit)"; c["plannerFitEqualsExpectedFit"] = fit == p.expectedFit
        if let vc = item.videoComposition {
            let cls = vc.customVideoCompositorClass.map { String(reflecting: $0) } ?? "nil (builtin)"
            r.plan["compositorClass"] = cls; r.plan["renderSize"] = "\(vc.renderSize)"
            r.plan["frameDuration"] = "\(vc.frameDuration.value)/\(vc.frameDuration.timescale)"; r.plan["instructions"] = "\(vc.instructions.count)"
            c["sharedFrameCompositor"] = cls.hasSuffix("SharedFramePreviewCompositor")
            c["renderSize1920x1080"] = vc.renderSize == render
            c["frameDuration1/30"] = CMTimeCompare(vc.frameDuration, CMTime(value: 1, timescale: 30)) == 0
            c["oneInstruction"] = vc.instructions.count == 1
            if let ins = vc.instructions.first {
                r.plan["instructionTimeRange"] = "\(ins.timeRange.start.value)/\(ins.timeRange.start.timescale) +\(ins.timeRange.duration.value)/\(ins.timeRange.duration.timescale)"
                c["instructionCoversWholeClip"] = CMTimeRangeEqual(ins.timeRange, whole)
                c["oneRequiredSourceTrack"] = (ins.requiredSourceTrackIDs?.count ?? 0) == 1
            }
        } else { c["videoComposition"] = false }
        // Native planner plan (P1 copies its static transform): the expected transform, no ramp inside the instruction.
        if let plan = ProjectStore.shared.currentPlan, let ins = plan.videoComposition.instructions.first as? AVVideoCompositionInstruction,
           ins.layerInstructions.count == 1 {
            var st = CGAffineTransform.identity, en = CGAffineTransform.identity, tr = CMTimeRange.invalid
            let has = ins.layerInstructions[0].getTransformRamp(for: .zero, start: &st, end: &en, timeRange: &tr)
            r.plan["nativeTransformRamp"] = "returned \(has) start \(st) end \(en) start \(tr.start.value)/\(tr.start.timescale)"
            c["nativeTransformEqualsExpectedFit"] = has && st == p.expectedFit && en == p.expectedFit && CMTimeCompare(tr.start, .zero) == 0
            c["nativeCompositionOneVideoTrack"] = plan.composition.tracks.filter { $0.mediaType == .video }.count == 1
        } else { c["nativePlanSingleLayer"] = false }
        r.planChecks = c
        return c.values.allSatisfy { $0 }
    }

    /// Hypothesis H from the container sample table (existing VideoSampleIndex: sample cursor PTS + one identity/1× edit segment), checked
    /// before anything is loaded into the app. Targets are never shifted: any difference is HYPOTHESIS_REJECTED, an unreadable table UNAVAILABLE.
    /// Task 187: the container-repeated frames inside every Reader window range are recorded (the only expected Reader omissions) and must
    /// equal the hypothesis repeats.
    static func sampleMapping(url: URL, profile p: Profile, hypothesis h: [Int: Int]) async -> SampleMapping {
        var m = SampleMapping()
        m.hypothesis = "H: track start 0, first sample PTS = track start, identity or 1× single edit, sample i at i·1001/30000, " +
            "composition time t shows the last sample with PTS ≤ t; expected \(h.sorted { $0.key < $1.key }.map { "\($0.key)→\($0.value)" })"
        m.provenance = "VideoSampleIndex.load (AVSampleCursor PTS in decode order, AVAssetTrack.timeRange/.segments) on the isolated fixture copy"
        let asset = AVURLAsset(url: url)
        if let track = try? await asset.loadTracks(withMediaType: .video).first, let loaded = try? await track.load(.timeRange, .segments) {
            let (range, segments) = loaded
            m.trackTimeRange = "\(ts(range.start)) +\(ts(range.duration))"
            m.segments = segments.map { seg in
                "\(seg.isEmpty ? "empty " : "")source \(ts(seg.timeMapping.source.start))+\(ts(seg.timeMapping.source.duration)) " +
                "target \(ts(seg.timeMapping.target.start))+\(ts(seg.timeMapping.target.duration))"
            }
        } else { m.problems.append("track timeRange/segments unavailable") }
        guard let index = await VideoSampleIndex.load(url: url) else {
            m.status = "UNAVAILABLE"; m.problems.append("VideoSampleIndex unavailable (no sample cursors or an unsupported edit list)"); return m
        }
        m.trackStart = ts(index.trackStart); m.sampleCount = index.pts.count; m.firstPTS = index.pts.first.map(ts)
        var problems: [String] = []
        if CMTimeCompare(index.trackStart, .zero) != 0 { problems.append("track start \(ts(index.trackStart)) is not 0") }
        if let first = index.pts.first, CMTimeCompare(first, index.trackStart) != 0 { problems.append("first sample PTS \(ts(first)) is not the track start") }
        for i in p.hypothesisSamplePTS {
            guard i < index.pts.count else { problems.append("sample \(i) does not exist"); continue }
            m.samplePTS["\(i)"] = ts(index.pts[i])
            if CMTimeCompare(index.pts[i], CMTime(value: CMTimeValue(i) * 1001, timescale: 30000)) != 0 {
                problems.append("sample \(i) PTS \(ts(index.pts[i])) is not \(i * 1001)/30000")
            }
        }
        for k in p.targets {
            var e = MappingEntry(); e.frame = k; e.compositionTime = "\(k)/30"; e.expectedSample = h[k]
            e.containerSample = index.lastIndex(atOrBefore: index.trackStart + CMTime(value: CMTimeValue(k), timescale: 30))
            e.containerSamplePTS = e.containerSample.map { ts(index.pts[$0]) }
            e.containerRepeatsPrevious = index.repeats(sourceFrame: k); e.expectedRepeatsPrevious = p.hypothesisRepeats.contains(k)
            if e.containerSample != e.expectedSample { problems.append("frame \(k): container sample \(e.containerSample.map { "\($0)" } ?? "none") ≠ expected \(h[k].map { "\($0)" } ?? "none")") }
            if e.containerRepeatsPrevious != e.expectedRepeatsPrevious { problems.append("frame \(k): repeatsPrevious \(e.containerRepeatsPrevious) ≠ expected \(e.expectedRepeatsPrevious)") }
            m.entries.append(e)
        }
        var windowRepeats = Set<Int>()
        for w in p.readerWindows {
            let maxLead = w.leadIns.compactMap { $0 }.max() ?? 0
            let first = max(0, (w.frames.min() ?? 0) - maxLead), last = w.frames.max() ?? 0
            for f in first...last where index.repeats(sourceFrame: f) { windowRepeats.insert(f) }
        }
        m.windowRepeatFrames = windowRepeats.sorted()
        if windowRepeats != p.hypothesisRepeats { problems.append("container repeats inside the Reader windows \(m.windowRepeatFrames) ≠ hypothesis \(p.hypothesisRepeats.sorted())") }
        m.problems += problems
        m.status = problems.isEmpty ? "CONFIRMED" : "HYPOTHESIS_REJECTED"
        return m
    }

    // MARK: buffers

    nonisolated static func fourCC(_ t: OSType) -> String {
        String([24, 16, 8, 0].map { Character(UnicodeScalar(UInt8((t >> $0) & 0xFF))) })
    }
    nonisolated static func sha(_ b: [UInt8]) -> String { SHA256.hash(data: Data(b)).map { String(format: "%02x", $0) }.joined() }

    /// Format, metadata and the canonical visible bytes (Y 1080 rows × 1920, CbCr 540 rows × 1920; row padding excluded).
    /// The pixel buffer is only read here; callers drop it right after this returns.
    nonisolated static func inspect(_ pb: CVPixelBuffer) -> (BufferInfo, Planes?) {
        var i = BufferInfo()
        let fmt = CVPixelBufferGetPixelFormatType(pb)
        i.pixelFormat = fourCC(fmt); i.width = CVPixelBufferGetWidth(pb); i.height = CVPixelBufferGetHeight(pb); i.planeCount = CVPixelBufferGetPlaneCount(pb)
        for p in 0..<i.planeCount {
            i.planeWidths.append(CVPixelBufferGetWidthOfPlane(pb, p)); i.planeHeights.append(CVPixelBufferGetHeightOfPlane(pb, p))
            i.bytesPerRow.append(CVPixelBufferGetBytesPerRowOfPlane(pb, p))
        }
        func att(_ k: CFString) -> String? { CVBufferCopyAttachment(pb, k, nil) as? String }
        i.primaries = att(kCVImageBufferColorPrimariesKey); i.transfer = att(kCVImageBufferTransferFunctionKey); i.matrix = att(kCVImageBufferYCbCrMatrixKey)
        if fmt != kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange { i.formatProblems.append("pixel format \(i.pixelFormat) is not 420v") }
        if i.width != width || i.height != height { i.formatProblems.append("dimensions \(i.width)×\(i.height) are not 1920×1080") }
        if i.planeWidths != [1920, 960] || i.planeHeights != [1080, 540] { i.formatProblems.append("plane geometry \(i.planeWidths)×\(i.planeHeights)") }
        if i.bytesPerRow.count != 2 || i.bytesPerRow.contains(where: { $0 < 1920 }) { i.formatProblems.append("bytes per row \(i.bytesPerRow)") }
        for (n, v) in [("primaries", i.primaries), ("transfer", i.transfer), ("matrix", i.matrix)] where v == nil {
            i.metadataProblems.append("required colour attachment \(n) missing")
        }
        guard i.formatProblems.isEmpty else { return (i, nil) }
        guard CVPixelBufferLockBaseAddress(pb, .readOnly) == kCVReturnSuccess else { i.formatProblems.append("lock failed"); return (i, nil) }
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        var planes: [[UInt8]] = []
        for (p, rows) in [(0, 1080), (1, 540)] {
            guard let base = CVPixelBufferGetBaseAddressOfPlane(pb, p) else { i.formatProblems.append("plane \(p) has no base address"); return (i, nil) }
            let ptr = base.assumingMemoryBound(to: UInt8.self), bpr = CVPixelBufferGetBytesPerRowOfPlane(pb, p)
            var bytes: [UInt8] = []; bytes.reserveCapacity(1920 * rows)
            for y in 0..<rows { bytes.append(contentsOf: UnsafeBufferPointer(start: ptr + y * bpr, count: 1920)) }
            planes.append(bytes)
        }
        i.planeSHA256 = planes.map(sha)
        return (i, Planes(y: planes[0], c: planes[1]))
    }

    /// Exact rational equality t == k/30 (no floating point).
    nonisolated static func isExact(_ t: CMTime, _ k: Int) -> Bool {
        guard t.isNumeric, t.timescale > 0 else { return false }
        let (lhs, o1) = t.value.multipliedReportingOverflow(by: 30), (rhs, o2) = Int64(k).multipliedReportingOverflow(by: Int64(t.timescale))
        return !o1 && !o2 && lhs == rhs
    }
    /// Exact floor frame index of a non-negative time on the 1/30 grid (half-open frame intervals).
    nonisolated static func frameIndex(_ t: CMTime) -> Int? {
        guard t.isNumeric, t.timescale > 0, t.value >= 0 else { return nil }
        let (v, o) = t.value.multipliedReportingOverflow(by: 30)
        return o ? nil : Int(v / Int64(t.timescale))
    }
    nonisolated static func ts(_ t: CMTime) -> String { t.isNumeric ? "\(t.value)/\(t.timescale)" : "non-numeric" }
    nonisolated static func rtime(_ t: CMTime) -> RTime { RTime(value: t.value, timescale: t.timescale, valid: t.isNumeric && t.timescale > 0) }
    nonisolated static func cm(_ r: RTime) -> CMTime { r.valid ? CMTime(value: r.value, timescale: r.timescale) : .invalid }
    nonisolated static func frameTime(_ k: Int) -> CMTime { CMTime(value: CMTimeValue(k), timescale: 30) }

    // MARK: Preview acquisition

    static func acquirePaused(_ k: Int, scene: ParityScene, view: PlayerNSView, item: AVPlayerItem, output: AVPlayerItemVideoOutput,
                              generation: Int) async -> (Acquisition, Planes?) {
        var a = Acquisition(); a.mode = "pausedSeek"; a.frame = k; a.itemID = hex(item); a.generation = generation
        let want = CMTime(value: CMTimeValue(k), timescale: 30)
        a.requestedItemTime = ts(want)
        if let st = staleReason(item: item, generation: generation) { a.stale = st; return (a, nil) }
        let (settled, d) = await FullPreviewParitySelfTest.settle(k, scene: scene, view: view)
        a.settle = d
        guard settled else { a.missing.append("paused seek not settled: \(d.outcome)"); return (a, nil) }
        let start = CACurrentMediaTime(), deadline = start + seekAcquireSeconds
        while CACurrentMediaTime() < deadline {
            if let st = staleReason(item: item, generation: generation) { a.stale = st; return (a, nil) }
            a.attempts += 1
            let hasNew = output.hasNewPixelBuffer(forItemTime: want)
            if hasNew { a.newBufferSignals += 1 }
            if hasNew || a.attempts % 10 == 1 {
                var shown = CMTime.invalid
                if let pb = output.copyPixelBuffer(forItemTime: want, itemTimeForDisplay: &shown) {
                    if isExact(shown, k) {
                        let (info, planes) = inspect(pb)
                        a.returnedDisplayTime = ts(shown); a.exactTime = true; a.buffer = info; a.playing = ProjectStore.shared.isPlaying
                        a.acquiredAfterSeconds = CACurrentMediaTime() - start
                        if let st = staleReason(item: item, generation: generation) { a.stale = st; return (a, nil) }
                        return (a, planes)
                    }
                    if a.rejectedCandidates.count < 8 { a.rejectedCandidates.append("display time \(ts(shown)) is not \(k)/30") }
                }
            }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        a.missing.append("no buffer with display time exactly \(k)/30 within \(seekAcquireSeconds) s after the settled seek")
        return (a, nil)
    }

    /// Forward PLAY from a settled window start. Only buffers newly signalled (hasNewPixelBuffer) while the store and player are playing,
    /// after the play start, whose display time is exactly k/30 and whose requested item time lies in [k/30, (k+1)/30), are accepted.
    /// A target without such a buffer (including a repeated-sample frame) stays MISSING; nothing is substituted.
    /// Task 187: a bounded log records every copied buffer and every poll whose request lies in [r−1, r+2) for each repeated frame r.
    static func acquirePlay(window w: PlayWindow, focusRepeats: [Int], scene: ParityScene, view: PlayerNSView, item: AVPlayerItem,
                            output: AVPlayerItemVideoOutput, generation: Int) async -> ([Acquisition], PlaySummary, [Int: Planes]) {
        let s = ProjectStore.shared
        var sum = PlaySummary(); sum.settleFrame = w.settle; sum.frames = w.frames
        var acq: [Int: Acquisition] = [:], planes: [Int: Planes] = [:]
        for k in w.frames {
            var a = Acquisition(); a.mode = "play"; a.frame = k; a.itemID = hex(item); a.generation = generation
            a.requestedItemTime = "itemTime(forHostTime:)"; a.playWindowSettle = w.settle
            acq[k] = a
        }
        func finish(_ reason: String) -> ([Acquisition], PlaySummary, [Int: Planes]) {
            sum.stopReason = reason
            for k in w.frames where planes[k] == nil && acq[k]?.stale == nil {
                acq[k]?.missing.append("no newly acquired PLAY buffer with display time exactly \(k)/30 during active playback (\(reason))")
            }
            return (w.frames.compactMap { acq[$0] }, sum, planes)
        }
        func inFocus(_ f: Int?) -> Bool { guard let f else { return false }; return focusRepeats.contains { f >= $0 - 1 && f <= $0 + 1 } }
        if let st = staleReason(item: item, generation: generation) { for k in w.frames { acq[k]?.stale = st }; return finish("stale before play") }
        let (settled, d) = await FullPreviewParitySelfTest.settle(w.settle, scene: scene, view: view)
        guard settled else { return finish("window start \(w.settle) not settled: \(d.outcome)") }
        let startItemTime = s.player.currentTime()
        sum.startItemTime = ts(startItemTime)
        s.play()
        sum.started = await LaneSelfTest.waitUntil(playStartSeconds) { s.isPlaying && s.player.rate != 0 }
        guard sum.started else { if s.isPlaying { s.pause() }; return finish("playback did not start within \(playStartSeconds) s") }
        let start = CACurrentMediaTime()
        var last = start, gaps = 0.0, gapCount = 0
        var seen = Set<String>()
        var reason = "deadline \(playSeconds) s"
        while CACurrentMediaTime() < start + playSeconds {
            let now = CACurrentMediaTime()
            if sum.polls > 0 { let g = (now - last) * 1000; gaps += g; gapCount += 1; sum.maxWakeGapMs = max(sum.maxWakeGapMs, g) }
            last = now
            if let st = staleReason(item: item, generation: generation) {
                for k in w.frames where planes[k] == nil { acq[k]?.stale = st }
                reason = "stale during play"; break
            }
            let playingNow = s.isPlaying && s.player.rate != 0
            if !playingNow && sum.buffersCopied > 0 { reason = "playback ended"; break }
            sum.polls += 1
            let req = output.itemTime(forHostTime: now)
            var record = PlayRecord(); record.poll = sum.polls; record.tMs = (now - start) * 1000
            record.requested = rtime(req); record.requestedFrame = frameIndex(req)
            record.hasNew = output.hasNewPixelBuffer(forItemTime: req)
            if record.hasNew {
                sum.newBufferSignals += 1
                var shown = CMTime.invalid
                if let pb = output.copyPixelBuffer(forItemTime: req, itemTimeForDisplay: &shown) {
                    sum.buffersCopied += 1
                    record.copied = true; record.display = rtime(shown)
                    record.displayFrame = frameIndex(shown).flatMap { isExact(shown, $0) ? $0 : nil }
                    record.bufferAddress = "\(Unmanaged.passUnretained(pb).toOpaque())"
                    record.ioSurfaceID = CVPixelBufferGetIOSurface(pb).map { IOSurfaceGetID($0.takeUnretainedValue()) }
                    let key = ts(shown); seen.insert(key)
                    if sum.firstDisplayTime == nil { sum.firstDisplayTime = key }
                    sum.lastDisplayTime = key
                    for k in w.frames where planes[k] == nil && isExact(shown, k) {
                        acq[k]?.attempts += 1; acq[k]?.newBufferSignals += 1
                        if !playingNow { acq[k]?.rejectedCandidates.append("buffer at \(key) while not playing"); continue }
                        if CMTimeCompare(shown, startItemTime) <= 0 { acq[k]?.rejectedCandidates.append("display time not after the play start \(sum.startItemTime)"); continue }
                        if frameIndex(req) != k { acq[k]?.rejectedCandidates.append("requested item time \(ts(req)) outside [\(k)/30, \(k + 1)/30)"); continue }
                        let (info, p) = inspect(pb)
                        acq[k]?.returnedDisplayTime = key; acq[k]?.exactTime = true; acq[k]?.buffer = info; acq[k]?.playing = true
                        acq[k]?.requestedItemTime = ts(req); acq[k]?.acquiredAfterSeconds = now - start
                        if let p { planes[k] = p } else { acq[k]?.missing.append("buffer failed the format checks") }
                    }
                }
            }
            if record.copied || inFocus(record.requestedFrame) {
                if sum.log.count < playLogLimit { sum.log.append(record) } else { sum.logDropped += 1 }
            }
            if w.frames.allSatisfy({ planes[$0] != nil || acq[$0]?.buffer != nil }) { reason = "all PLAY frames of the window acquired"; break }
            try? await Task.sleep(nanoseconds: playPollNanoseconds)
        }
        sum.elapsedSeconds = CACurrentMediaTime() - start
        sum.distinctDisplayTimes = seen.count
        sum.meanWakeGapMs = gapCount > 0 ? gaps / Double(gapCount) : 0
        if s.isPlaying { s.pause() }
        return finish(reason)
    }

    // MARK: Reader

    /// End-exclusive window [first − leadIn, last + 1) on the 1/30 grid; it contains every target frame.
    nonisolated static func readerRange(frames: [Int], leadIn: Int) -> CMTimeRange {
        let first = max(0, (frames.min() ?? 0) - leadIn), endExclusive = (frames.max() ?? 0) + 1
        return CMTimeRange(start: CMTime(value: CMTimeValue(first), timescale: 30), end: CMTime(value: CMTimeValue(endExclusive), timescale: 30))
    }

    /// Independent AVAssetReader over copies of the installed composition and video composition (same instructions, render size, frame
    /// duration and compositor class; the Reader instantiates its own compositor). Visible bytes are copied per sample immediately.
    /// Task 187: every sample's PTS and duration (CMSampleBufferGetDuration) are recorded (bounded); windowed reads run to their range end.
    /// Task 191: every Core Media timing source of each recorded sample is captured as returned (`captureTiming`).
    nonisolated static func read(_ input: ReaderInput, copies: Bool, frames: [Int], range: CMTimeRange?) async -> (ReaderRun, [Int: Planes]) {
        var run = ReaderRun(); run.alwaysCopiesSampleData = copies; run.windowFrames = frames
        if let range { run.rangeStart = ts(range.start); run.rangeEndExclusive = ts(range.end) }
        var got: [Int: Planes] = [:]
        do {
            let reader = try AVAssetReader(asset: input.asset)
            if let range { reader.timeRange = range }
            let tracks = try await input.asset.loadTracks(withMediaType: .video)
            let out = AVAssetReaderVideoCompositionOutput(videoTracks: tracks,
                                                          videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            out.videoComposition = input.videoComposition
            out.alwaysCopiesSampleData = copies
            guard reader.canAdd(out) else { run.status = "cannot add output"; return (run, got) }
            reader.add(out)
            guard reader.startReading() else { run.status = "startReading failed"; run.error = reader.error.map { "\($0)" }; return (run, got) }
            run.compositorClass = out.customVideoCompositor.map { String(describing: type(of: $0)) } ?? "nil (builtin)"
            while let sb = out.copyNextSampleBuffer() {
                run.samples += 1
                let t = CMSampleBufferGetPresentationTimeStamp(sb)
                if run.sampleLog.count < readerSampleLogLimit {
                    run.sampleLog.append(captureTiming(sb))
                } else { run.sampleLogDropped += 1 }
                if run.firstSampleTime == nil { run.firstSampleTime = ts(t) }
                run.lastSampleTime = ts(t)
                if !(t.isNumeric && t.timescale > 0 && (t.value * 30) % Int64(t.timescale) == 0) { run.offGridSamples += 1 }
                for k in frames where got[k] == nil && isExact(t, k) {
                    guard let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
                    let (info, p) = inspect(pb)
                    run.frames["\(k)"] = info
                    if let p { got[k] = p }
                }
                // The untimed sd709 read stops early as before; windowed reads continue so the sample log covers the whole range.
                if range == nil, frames.allSatisfy({ run.frames["\($0)"] != nil }) { reader.cancelReading(); break }
            }
            run.status = frames.allSatisfy({ run.frames["\($0)"] != nil }) ? "frames read" : "status \(reader.status.rawValue)"
            if let e = reader.error { run.error = "\(e)" }
        } catch { run.status = "error"; run.error = "\(error)" }
        return (run, got)
    }

    // MARK: Reader sample timing (task 191)

    nonisolated static func rawTime(_ t: CMTime) -> RawTime {
        RawTime(value: t.value, timescale: t.timescale, flags: t.flags.rawValue, epoch: t.epoch, numeric: t.isNumeric)
    }
    nonisolated static func timingEntry(_ i: CMSampleTimingInfo) -> TimingEntry {
        TimingEntry(duration: rawTime(i.duration), pts: rawTime(i.presentationTimeStamp), dts: rawTime(i.decodeTimeStamp))
    }
    nonisolated static func desc(_ t: RawTime) -> String { "\(t.value)/\(t.timescale) flags \(t.flags) numeric \(t.numeric)" }

    /// CMSampleBufferGetSampleTimingInfoArray / CMSampleBufferGetOutputSampleTimingInfoArray: first the entry count (NULL array), then the
    /// entries; status codes and counts are recorded as returned.
    nonisolated static func timingArray(_ sb: CMSampleBuffer, output: Bool) -> (status: Int32, needed: Int, entries: [TimingEntry]) {
        var needed: CMItemCount = 0
        var status: OSStatus
        if output { status = CMSampleBufferGetOutputSampleTimingInfoArray(sb, entryCount: 0, arrayToFill: nil, entriesNeededOut: &needed) }
        else { status = CMSampleBufferGetSampleTimingInfoArray(sb, entryCount: 0, arrayToFill: nil, entriesNeededOut: &needed) }
        guard status == 0, needed > 0, needed <= timingArrayLimit else { return (status, needed, []) }
        var infos = [CMSampleTimingInfo](repeating: CMSampleTimingInfo(), count: needed)
        var filled: CMItemCount = 0
        status = infos.withUnsafeMutableBufferPointer { buf -> OSStatus in
            if output { return CMSampleBufferGetOutputSampleTimingInfoArray(sb, entryCount: needed, arrayToFill: buf.baseAddress, entriesNeededOut: &filled) }
            return CMSampleBufferGetSampleTimingInfoArray(sb, entryCount: needed, arrayToFill: buf.baseAddress, entriesNeededOut: &filled)
        }
        guard status == 0 else { return (status, filled, []) }
        return (status, filled, infos.prefix(max(0, min(filled, needed))).map { timingEntry($0) })
    }

    /// Records every timing source of one Reader sample exactly as returned, then derives the duration evidence.
    nonisolated static func captureTiming(_ sb: CMSampleBuffer) -> ReaderSample {
        var s = ReaderSample()
        s.pts = rtime(CMSampleBufferGetPresentationTimeStamp(sb))
        let d = CMSampleBufferGetDuration(sb)
        s.duration = rtime(d); s.getDurationRaw = rawTime(d)
        s.outputDuration = rawTime(CMSampleBufferGetOutputDuration(sb))
        s.outputPTS = rawTime(CMSampleBufferGetOutputPresentationTimeStamp(sb))
        s.numSamples = CMSampleBufferGetNumSamples(sb)
        var info = CMSampleTimingInfo()
        s.timingInfoStatus = CMSampleBufferGetSampleTimingInfo(sb, at: 0, timingInfoOut: &info)
        if s.timingInfoStatus == 0 { s.timingInfo = timingEntry(info) }
        let a = timingArray(sb, output: false)
        s.timingArrayStatus = a.status; s.timingArrayNeeded = a.needed; s.timingArray = a.entries
        let o = timingArray(sb, output: true)
        s.outputTimingArrayStatus = o.status; s.outputTimingArrayNeeded = o.needed; s.outputTimingArray = o.entries
        let e = durationEvidence(s)
        s.durationEvidence = e.status; s.durationDetail = e.detail; s.evidenceDuration = e.duration
        return s
    }

    /// Duration evidence of one recorded sample (pure). Semantics (CMSampleBuffer.h and Apple's documentation): CMSampleTimingInfo.duration is
    /// "the duration of the sample"; CMSampleBufferGetDuration is the sum of the individual sample durations; the output variants are the same
    /// timing minus trims divided by the speed multiplier. All are read from the timing stored in the same buffer, so agreement is a consistency
    /// check, not independent corroboration. VALID only for a single-sample buffer whose per-sample timing (CMSampleBufferGetSampleTimingInfo at
    /// index 0) is retrieved with a numeric positive duration and a PTS equal to the buffer PTS, when CMSampleBufferGetDuration and the timing
    /// array give the same values and any numeric output value agrees. Otherwise UNRESOLVED, NO_TIMING_INFO, INVALID or CONFLICT. A duration is
    /// never derived from the next sample's PTS and never replaced by the nominal frame duration.
    nonisolated static func durationEvidence(_ s: ReaderSample) -> (status: String, detail: String, duration: RTime) {
        func num(_ t: RawTime) -> CMTime? { t.numeric && t.timescale > 0 ? CMTime(value: t.value, timescale: t.timescale) : nil }
        guard s.numSamples == 1 else { return ("UNRESOLVED", "numSamples \(s.numSamples); only single-sample buffers are evaluated", RTime()) }
        guard s.timingInfoStatus == 0, let info = s.timingInfo else {
            return ("NO_TIMING_INFO", "CMSampleBufferGetSampleTimingInfo status \(s.timingInfoStatus)", RTime())
        }
        guard let d = num(info.duration), CMTimeCompare(d, .zero) > 0 else {
            return ("INVALID", "per-sample timing duration \(desc(info.duration)); CMSampleBufferGetDuration \(desc(s.getDurationRaw))", RTime())
        }
        guard let p = num(info.pts), s.pts.valid, CMTimeCompare(p, cm(s.pts)) == 0 else {
            return ("CONFLICT", "per-sample timing PTS \(desc(info.pts)) differs from the buffer PTS \(s.pts.value)/\(s.pts.timescale)", RTime())
        }
        var conflicts: [String] = []
        func agree(_ name: String, _ t: RawTime, _ ref: CMTime, required: Bool) {
            if let v = num(t) { if CMTimeCompare(v, ref) != 0 { conflicts.append("\(name) \(desc(t)) ≠ \(ts(ref))") } }
            else if required { conflicts.append("\(name) not numeric (\(desc(t)))") }
        }
        agree("CMSampleBufferGetDuration", s.getDurationRaw, d, required: true)
        if s.timingArrayStatus == 0, s.timingArray.count == 1 {
            agree("timing array duration", s.timingArray[0].duration, d, required: true)
            agree("timing array PTS", s.timingArray[0].pts, p, required: true)
        } else { conflicts.append("timing array status \(s.timingArrayStatus), entries \(s.timingArray.count) (needed \(s.timingArrayNeeded))") }
        agree("CMSampleBufferGetOutputDuration", s.outputDuration, d, required: false)
        agree("CMSampleBufferGetOutputPresentationTimeStamp", s.outputPTS, p, required: false)
        if s.outputTimingArrayStatus == 0, s.outputTimingArray.count == 1 {
            agree("output timing array duration", s.outputTimingArray[0].duration, d, required: false)
            agree("output timing array PTS", s.outputTimingArray[0].pts, p, required: false)
        }
        guard conflicts.isEmpty else { return ("CONFLICT", conflicts.joined(separator: "; "), RTime()) }
        return ("VALID", "per-sample duration \(ts(d)) consistent across the recorded sources", rtime(d))
    }

    /// Synthetic Reader log for the repeat-6 classifier control: exact grid samples (r−3)…(r+2) without r, each 1/30 long except the
    /// (r−1)/30 sample, which is 2/30 long and covers the omitted frame. Constructed input, never observed evidence.
    nonisolated static func syntheticCoverageLog(repeatFrame r: Int) -> [ReaderSample] {
        ((r - 3)...(r + 2)).filter { $0 != r }.map { k in
            var s = ReaderSample()
            s.pts = RTime(value: Int64(k), timescale: 30, valid: true)
            s.evidenceDuration = RTime(value: k == r - 1 ? 2 : 1, timescale: 30, valid: true)
            s.durationEvidence = "VALID"; s.durationDetail = "synthetic"
            return s
        }
    }

    // MARK: per-frame stability and temporal classification (pure; also used by the controls)

    /// Per-frame Reader stability across the lead-in variants of the frame's window (one entry per variant, nil = not delivered).
    nonisolated static func frameStability(frame k: Int, variants: [BufferInfo?]) -> FrameStability {
        var s = FrameStability(); s.frame = k; s.variants = variants.count
        let present = variants.compactMap { $0 }
        s.present = present.count
        if present.contains(where: { !$0.formatProblems.isEmpty || !$0.metadataProblems.isEmpty }) { s.status = "INVALID"; s.detail = "format or metadata problem"; return s }
        if present.isEmpty { s.status = "ABSENT"; s.detail = "not delivered in any variant"; return s }
        if present.count < variants.count { s.status = "PARTIAL"; s.detail = "delivered in \(present.count) of \(variants.count) variants"; return s }
        if variants.count == 1 { s.status = "SINGLE_WINDOW_VALID"; s.detail = "one variant only: valid reference, multi-window stability not tested"; return s }
        let distinct = Set(present.map { $0.planeSHA256.joined(separator: ",") })
        s.status = distinct.count == 1 ? "STABLE" : "UNSTABLE"
        s.detail = "\(variants.count) variants, \(distinct.count) distinct hash pair(s)"
        return s
    }

    /// Reader temporal coverage of [r/30, (r+1)/30) from the recorded sample PTS and VALID duration evidence (task 191; durations are never
    /// inferred from PTS).
    /// Presence: PRESENT (a sample at exactly r/30), OMITTED (samples before and after but none at r/30), UNOBSERVED.
    /// Coverage: COVERED when the samples covering the interval are contiguous with exact recorded durations, the covering sample of an omitted
    /// frame starts exactly at (r−1)/30, the coverage ends exactly at (r+1)/30 and a sample starts there; NOT_COVERED on a gap, overlap or short
    /// duration; UNRESOLVED when a required duration is invalid or the following boundary sample is not observed.
    /// Unexpected omissions: grid frames inside the sampled span without a sample that are not container-expected repeats (TEMPORAL_FAULT).
    nonisolated static func readerCoverage(samples raw: [ReaderSample], repeatFrame r: Int, expectedOmissions: Set<Int>)
        -> (presence: String, coverage: String, detail: String, unexpected: [Int]) {
        let samples = raw.filter { $0.pts.valid }.sorted { CMTimeCompare(cm($0.pts), cm($1.pts)) < 0 }
        let t0 = frameTime(r), t1 = frameTime(r + 1), tPrev = frameTime(r - 1)
        var unexpected: [Int] = []
        let present = Set(samples.compactMap { s -> Int? in let t = cm(s.pts); return frameIndex(t).flatMap { isExact(t, $0) ? $0 : nil } })
        if let first = present.min(), let last = present.max(), first <= last {
            for f in first...last where !present.contains(f) && !expectedOmissions.contains(f) { unexpected.append(f) }
        }
        let presentAt = samples.contains { CMTimeCompare(cm($0.pts), t0) == 0 }
        let before = samples.contains { CMTimeCompare(cm($0.pts), t0) < 0 }, after = samples.contains { CMTimeCompare(cm($0.pts), t0) > 0 }
        let presence = presentAt ? "PRESENT" : (before && after ? "OMITTED" : "UNOBSERVED")
        guard presence != "UNOBSERVED" else { return (presence, "UNRESOLVED", "no samples on both sides of \(r)/30", unexpected) }
        guard let startIdx = samples.lastIndex(where: { CMTimeCompare(cm($0.pts), t0) <= 0 }) else {
            return (presence, "NOT_COVERED", "no sample at or before \(r)/30", unexpected)
        }
        if presence == "OMITTED", CMTimeCompare(cm(samples[startIdx].pts), tPrev) != 0 {
            return (presence, "NOT_COVERED", "omitted frame not covered by the sample at \(r - 1)/30 (covering sample at \(ts(cm(samples[startIdx].pts))))", unexpected)
        }
        var i = startIdx
        var end = CMTime.invalid
        while true {
            let s = samples[i]
            guard s.durationEvidence == "VALID", s.evidenceDuration.valid, CMTimeCompare(cm(s.evidenceDuration), .zero) > 0 else {
                return (presence, "UNRESOLVED", "sample at \(ts(cm(s.pts))) has no valid duration evidence (\(s.durationEvidence): \(s.durationDetail))", unexpected)
            }
            if end.isValid, CMTimeCompare(cm(s.pts), end) != 0 {
                return (presence, "NOT_COVERED", "gap or overlap: sample at \(ts(cm(s.pts))) does not start at \(ts(end))", unexpected)
            }
            end = CMTimeAdd(cm(s.pts), cm(s.evidenceDuration))
            if CMTimeCompare(end, t1) >= 0 { break }
            i += 1
            guard i < samples.count else { return (presence, "NOT_COVERED", "coverage ends at \(ts(end)) before \(r + 1)/30", unexpected) }
        }
        guard CMTimeCompare(end, t1) == 0 else { return (presence, "NOT_COVERED", "coverage ends at \(ts(end)), past \(r + 1)/30 (overlap with the next frame)", unexpected) }
        guard samples.contains(where: { CMTimeCompare(cm($0.pts), t1) == 0 }) else {
            return (presence, "UNRESOLVED", "no sample starts exactly at \(r + 1)/30", unexpected)
        }
        return (presence, "COVERED", "samples from \(ts(cm(samples[startIdx].pts))) cover [\(r)/30, \(r + 1)/30) exactly; next sample at \(r + 1)/30", unexpected)
    }

    /// Preview video-output sequence around a repeated frame r from the bounded PLAY log (output timeline only, never presentation).
    /// Presence: PRESENT (a copied buffer displayed at exactly r/30), OMITTED (copied buffers at (r−1)/30 and (r+1)/30 but none at r/30),
    /// UNOBSERVED. OUTPUT_SEQUENCE_CONSISTENT: (r−1)/30 delivered, then only (r−1)/30 re-deliveries or r/30 until (r+1)/30, the first later new
    /// display time is (r+1)/30, and at least `minimumRepeatIntervalPolls` polls requested a time inside [r/30, (r+1)/30) without any copy
    /// showing another time. OUTPUT_SEQUENCE_INCONSISTENT on a wrong neighbouring time; UNRESOLVED on insufficient observations or a truncated log.
    nonisolated static func outputSequence(log: [PlayRecord], repeatFrame r: Int, logComplete: Bool) -> (presence: String, result: String, detail: [String]) {
        var detail: [String] = []
        let copies = log.filter { $0.copied && $0.display.valid }
        func shows(_ rec: PlayRecord, _ k: Int) -> Bool { CMTimeCompare(cm(rec.display), frameTime(k)) == 0 }
        let prevIdx = copies.firstIndex { shows($0, r - 1) }, repIdx = copies.firstIndex { shows($0, r) }, nextIdx = copies.firstIndex { shows($0, r + 1) }
        let presence = repIdx != nil ? "PRESENT" : (prevIdx != nil && nextIdx != nil ? "OMITTED" : "UNOBSERVED")
        detail.append("copies in log \(copies.count); (r−1) at \(prevIdx.map { "\($0)" } ?? "none"), r at \(repIdx.map { "\($0)" } ?? "none"), (r+1) at \(nextIdx.map { "\($0)" } ?? "none")")
        guard logComplete else { detail.append("PLAY log truncated"); return (presence, "UNRESOLVED", detail) }
        guard let p = prevIdx, let n = nextIdx, p < n else { detail.append("neighbouring outputs not both observed in order"); return (presence, "UNRESOLVED", detail) }
        for c in copies[(p + 1)..<n] where !(shows(c, r - 1) || shows(c, r)) {
            detail.append("unexpected display time \(c.display.value)/\(c.display.timescale) between \(r - 1)/30 and \(r + 1)/30")
            return (presence, "OUTPUT_SEQUENCE_INCONSISTENT", detail)
        }
        if let q = repIdx, !(p < q && q < n) { detail.append("r/30 output out of order"); return (presence, "OUTPUT_SEQUENCE_INCONSISTENT", detail) }
        if let firstNew = copies[(p + 1)...].first(where: { !(shows($0, r - 1) || shows($0, r)) }), !shows(firstNew, r + 1) {
            detail.append("first new display time after \(r - 1)/30 is not \(r + 1)/30"); return (presence, "OUTPUT_SEQUENCE_INCONSISTENT", detail)
        }
        let intervalPolls = log.filter { $0.requestedFrame == r }
        let intervalCopies = intervalPolls.filter { $0.copied }
        detail.append("polls with request in [\(r)/30, \(r + 1)/30): \(intervalPolls.count), copies among them \(intervalCopies.count) " +
                      "(display \(intervalCopies.map { "\($0.display.value)/\($0.display.timescale)" }))")
        guard intervalPolls.count >= minimumRepeatIntervalPolls else { detail.append("insufficient observations in the repeated interval"); return (presence, "UNRESOLVED", detail) }
        for c in intervalCopies where !(shows(c, r - 1) || shows(c, r)) {
            detail.append("a copy during the repeated interval showed \(c.display.value)/\(c.display.timescale)"); return (presence, "OUTPUT_SEQUENCE_INCONSISTENT", detail)
        }
        return (presence, "OUTPUT_SEQUENCE_CONSISTENT", detail)
    }

    // MARK: comparison, controls, verdict

    /// The single byte comparator used by every comparison and control: direct equality of the visible Y and CbCr bytes.
    nonisolated static func planeEquality(_ a: Planes, _ b: Planes) -> (y: Bool, c: Bool) { (a.y == b.y, a.c == b.c) }

    nonisolated static func firstDifference(_ a: [UInt8], _ b: [UInt8]) -> (Int, Int) {
        var first = -1, count = 0
        for i in 0..<min(a.count, b.count) where a[i] != b[i] { if first < 0 { first = i }; count += 1 }
        return (first, count + abs(a.count - b.count))
    }

    static func compare(mode: String, k: Int, acquisition: Acquisition?, preview: Planes?, readerInfo: BufferInfo?, reader: Planes?,
                        referenceOK: Bool, referenceStatus: String, planApplicable: Bool) -> Comparison {
        var c = Comparison(); c.mode = mode; c.frame = k
        guard let a = acquisition else { c.verdict = "MISSING"; c.preconditionFailures.append("no acquisition record"); return c }
        if let st = a.stale { c.verdict = "STALE"; c.preconditionFailures.append(st); return c }
        guard a.exactTime, let pinfo = a.buffer else { c.verdict = "MISSING"; c.preconditionFailures += a.missing; return c }
        var pre: [String] = []
        if !planApplicable { pre.append("installed plan differs from the profile's expected shape") }
        if !referenceOK { pre.append("Reader reference not usable (\(referenceStatus)): it cannot establish a mismatch") }
        guard let rinfo = readerInfo else { pre.append("no Reader frame at exactly \(k)/30"); c.verdict = "NOT_APPLICABLE"; c.preconditionFailures = pre; return c }
        pre += pinfo.formatProblems.map { "Preview: \($0)" } + rinfo.formatProblems.map { "Reader: \($0)" }
        pre += pinfo.metadataProblems.map { "Preview: \($0)" } + rinfo.metadataProblems.map { "Reader: \($0)" }
        if pinfo.metadataProblems.isEmpty && rinfo.metadataProblems.isEmpty,
           [pinfo.primaries, pinfo.transfer, pinfo.matrix] != [rinfo.primaries, rinfo.transfer, rinfo.matrix] {
            pre.append("colour attachments differ: Preview \([pinfo.primaries, pinfo.transfer, pinfo.matrix]) Reader \([rinfo.primaries, rinfo.transfer, rinfo.matrix])")
        }
        guard pre.isEmpty, let p = preview, let r = reader else {
            if preview == nil { pre.append("Preview visible bytes unavailable") }
            if reader == nil { pre.append("Reader visible bytes unavailable") }
            c.verdict = "NOT_APPLICABLE"; c.preconditionFailures = pre; return c
        }
        let e = planeEquality(p, r)
        c.yEqual = e.y; c.cbcrEqual = e.c
        if e.y && e.c { c.verdict = "MATCH"; return c }
        let dy = firstDifference(p.y, r.y), dc = firstDifference(p.c, r.c)
        c.differingBytes = ["y": dy.1, "cbcr": dc.1]; c.firstDifference = ["y": dy.0, "cbcr": dc.0]
        c.verdict = "MISMATCH"
        return c
    }

    /// Requires demonstrably different reference frames: identical Reader frames make the control "not evaluated" (never a pass).
    static func crossFrameControl(preview: Planes?, previewFrame: Int, readerOther: Planes?, readerSame: Planes?, otherFrame: Int) -> Control {
        var c = Control(); c.name = "crossFrame: Preview paused-seek frame \(previewFrame) vs Reader frame \(otherFrame) must differ"
        guard let p = preview, let other = readerOther, let same = readerSame else { c.detail = "not evaluated: Preview or Reader frame missing"; return c }
        let refs = planeEquality(same, other)
        guard !(refs.y && refs.c) else { c.detail = "not evaluated: Reader frames \(previewFrame) and \(otherFrame) are byte-identical"; return c }
        let e = planeEquality(p, other)
        c.passed = !(e.y && e.c)
        c.detail = "Reader references differ (Y \(!refs.y), CbCr \(!refs.c)); Preview vs other frame: Y equal \(e.y), CbCr equal \(e.c)"
        return c
    }

    /// One byte of a COPY of one plane is changed and judged through the same comparator; the other plane and the captured Preview and Reader
    /// bytes are verified unchanged. A baseline Preview/Reader mismatch makes the control fail (the comparison itself is then MISMATCH).
    static func mutationControl(plane: String, frame k: Int, preview: Planes?, reader: Planes?) -> Control {
        var c = Control(); c.name = "mutation: one changed byte in a copied \(plane) plane of frame \(k) must be detected"
        guard let base = preview, let ref = reader else { c.detail = "not evaluated: Preview paused-seek or Reader frame \(k) missing"; return c }
        let before = [sha(base.y), sha(base.c), sha(ref.y), sha(ref.c)]
        let baseline = planeEquality(base, ref)
        let mutated: Planes
        let i: Int
        if plane == "Y" { var y = base.y; i = y.count / 2; y[i] ^= 0x01; mutated = Planes(y: y, c: base.c) }
        else { var cb = base.c; i = cb.count / 2; cb[i] ^= 0x01; mutated = Planes(y: base.y, c: cb) }
        let vsReader = planeEquality(mutated, ref), vsOriginal = planeEquality(mutated, base)
        let after = [sha(base.y), sha(base.c), sha(ref.y), sha(ref.c)]
        let otherPlaneUnchanged = plane == "Y" ? vsOriginal.c : vsOriginal.y
        let detected = plane == "Y" ? (!vsReader.y && !vsOriginal.y) : (!vsReader.c && !vsOriginal.c)
        c.passed = baseline.y && baseline.c && detected && otherPlaneUnchanged && before == after
        c.detail = "byte \(i) flipped in a copy; baseline Preview==Reader (Y \(baseline.y), CbCr \(baseline.c)); detected \(detected); " +
            "other plane unchanged \(otherPlaneUnchanged); captured Preview and Reader bytes unchanged \(before == after)"
        return c
    }

    /// Task 187 repeated-sample controls (copied inputs; the actual classification/comparison functions; original evidence never mutated):
    /// (5) the distinct-source sample at (r−2)/30 removed from a copied Reader log → unexpected omission detected; (6) the sample covering r/30
    /// shortened in a copy → NOT_COVERED where the original is COVERED; (7) Preview (r−1) bytes substituted for frame r+1 → mismatch against
    /// the valid Reader (r+1) reference; (8) one frame changed in one copied Reader variant → frame-local UNSTABLE only.
    static func repeatControls(repeatFrame r: Int, samples: [ReaderSample], expectedOmissions: Set<Int>, previewPrevious: Planes?,
                               readerPrevious: Planes?, readerNext: Planes?, readerNextOK: Bool, variants: [Int: [BufferInfo?]],
                               stabilityFrames: [Int]) -> [Control] {
        var out: [Control] = []
        func at(_ k: Int) -> (ReaderSample) -> Bool { { CMTimeCompare(cm($0.pts), frameTime(k)) == 0 } }
        // (5)
        var c5 = Control(); c5.name = "repeat-5: removing the distinct-source Reader sample at \(r - 2)/30 from a copied log must be detected as an omission"
        if samples.contains(where: at(r - 2)), samples.contains(where: { CMTimeCompare(cm($0.pts), frameTime(r - 2)) < 0 }) {
            let copy = samples.filter { !at(r - 2)($0) }
            let res = readerCoverage(samples: copy, repeatFrame: r, expectedOmissions: expectedOmissions)
            let baseline = readerCoverage(samples: samples, repeatFrame: r, expectedOmissions: expectedOmissions)
            c5.passed = res.unexpected.contains(r - 2) && !baseline.unexpected.contains(r - 2)
            c5.detail = "copy: unexpected omissions \(res.unexpected); original: unexpected \(baseline.unexpected)"
        } else { c5.detail = "not evaluated: no Reader sample at \(r - 2)/30 with an earlier sample" }
        out.append(c5)
        // (6) Runtime copy when the observed coverage is COVERED; otherwise a separate synthetic positive baseline and shortened negative case
        // through the same classifier (task 191), marked synthetic and never counted as observed Reader coverage.
        var c6 = Control(); c6.name = "repeat-6: shortening the duration of the sample covering \(r)/30 must give NOT_COVERED"
        let baseline6 = readerCoverage(samples: samples, repeatFrame: r, expectedOmissions: expectedOmissions)
        func halved(_ log: [ReaderSample]) -> (log: [ReaderSample], original: RTime)? {
            guard let i = log.lastIndex(where: { CMTimeCompare(cm($0.pts), frameTime(r)) <= 0 }) else { return nil }
            var copy = log
            // Half of the original duration (exact rational) always ends before (r+1)/30 for an omitted or present repeated frame.
            let d = log[i].evidenceDuration
            copy[i].evidenceDuration = RTime(value: d.value, timescale: d.timescale * 2, valid: true)
            return (copy, d)
        }
        if baseline6.coverage == "COVERED" {
            if let h = halved(samples) {
                let res = readerCoverage(samples: h.log, repeatFrame: r, expectedOmissions: expectedOmissions)
                c6.passed = res.coverage == "NOT_COVERED"
                c6.detail = "runtime copy: covering sample duration \(h.original.value)/\(h.original.timescale) halved: \(res.coverage) (\(res.detail)); original COVERED"
            } else { c6.detail = "not evaluated: no Reader sample at or before \(r)/30" }
        } else {
            c6.evidence = "synthetic"
            let syn = syntheticCoverageLog(repeatFrame: r)
            let pos = readerCoverage(samples: syn, repeatFrame: r, expectedOmissions: [r])
            if let h = halved(syn) {
                let neg = readerCoverage(samples: h.log, repeatFrame: r, expectedOmissions: [r])
                c6.passed = pos.coverage == "COVERED" && neg.coverage == "NOT_COVERED"
                c6.detail = "SYNTHETIC classifier evidence only (observed Reader coverage \(baseline6.coverage): \(baseline6.detail)); " +
                    "synthetic positive baseline \(pos.coverage) (\(pos.detail)); shortened \(neg.coverage) (\(neg.detail))"
            } else { c6.detail = "not evaluated: synthetic log has no sample at or before \(r)/30" }
        }
        out.append(c6)
        // (7)
        var c7 = Control(); c7.name = "repeat-7: Preview frame \(r - 1) bytes substituted for frame \(r + 1) must mismatch the valid Reader \(r + 1) reference"
        if let pp = previewPrevious, let rp = readerPrevious, let rn = readerNext, readerNextOK {
            let refs = planeEquality(rp, rn)
            if refs.y && refs.c { c7.detail = "not evaluated: Reader frames \(r - 1) and \(r + 1) are byte-identical" }
            else { let e = planeEquality(pp, rn); c7.passed = !(e.y && e.c); c7.detail = "substituted vs Reader \(r + 1): Y equal \(e.y), CbCr equal \(e.c)" }
        } else { c7.detail = "not evaluated: Preview \(r - 1), Reader \(r - 1)/\(r + 1) missing or Reader \(r + 1) not a valid reference" }
        out.append(c7)
        // (8)
        var c8 = Control(); c8.name = "repeat-8: one frame changed in one copied Reader variant must give frame-local UNSTABLE only"
        let candidates = stabilityFrames.contains(r - 1) ? [r - 1] + stabilityFrames.filter { $0 != r - 1 } : stabilityFrames
        if let target = candidates.first(where: { (variants[$0]?.count ?? 0) > 1 && variants[$0]?[1] != nil }), var vs = variants[target], var changed = vs[1] {
            changed.planeSHA256 = changed.planeSHA256.map { String($0.reversed()) }
            vs[1] = changed
            let mutatedStatus = frameStability(frame: target, variants: vs).status
            let originalStatus = frameStability(frame: target, variants: variants[target] ?? []).status
            let others = stabilityFrames.filter { $0 != target }.map { ($0, frameStability(frame: $0, variants: variants[$0] ?? []).status) }
            c8.passed = mutatedStatus == "UNSTABLE" && originalStatus == "STABLE" && others.allSatisfy { $0.1 == "STABLE" || $0.1 == "SINGLE_WINDOW_VALID" }
            c8.detail = "frame \(target): copy \(mutatedStatus), original \(originalStatus); other frames \(others.map { "\($0.0) \($0.1)" })"
        } else { c8.detail = "not evaluated: no multi-variant frame with a delivered second variant" }
        out.append(c8)
        return out
    }

    /// An identical timeline keeps the item (overlay-only refresh path); the clip is trimmed so the video input changes and both the item and
    /// the generation are replaced. Runs last; nothing is acquired from the replacement item.
    static func staleControl(timeline: Timeline, trimLength: Int, oldItem: AVPlayerItem, oldOutput: AVPlayerItemVideoOutput, oldGeneration: Int) async -> Control {
        var c = Control(); c.name = "stale: after item/generation replacement an acquisition bound to the old item must be STALE"
        let s = ProjectStore.shared
        if s.isPlaying { s.pause() }
        guard let trimmed = try? timeline.trimmingForParity(clip: FullPreviewParityScenes.id(174), length: trimLength) else {
            c.detail = "not evaluated: replacement timeline could not be built"; return c
        }
        s.loadTimelineForTest(trimmed)
        let replaced = await LaneSelfTest.waitUntil(applySeconds) {
            s.appliedGeneration == s.generation && s.generation != oldGeneration && s.player.currentItem !== oldItem && s.player.currentItem != nil
        }
        guard replaced else { c.detail = "not evaluated: no replacement item within \(applySeconds) s (generation \(s.generation))"; return c }
        let newPath = s.installedPreviewRenderPath.map { String(describing: $0.path) } ?? "none"
        let replacedAt = SharedFramePreviewDiagnostics.now()
        let newItem = s.player.currentItem.map { hex($0) } ?? "none"
        var shown = CMTime.invalid
        let reason = staleReason(item: oldItem, generation: oldGeneration)
        // The same guard the real acquisitions use; the old output is not read once the binding is stale.
        let bufferRead = reason == nil && oldOutput.copyPixelBuffer(forItemTime: CMTime(value: 1, timescale: 30), itemTimeForDisplay: &shown) != nil
        c.passed = reason != nil && !bufferRead
        c.detail = "old item \(hex(oldItem)) generation \(oldGeneration) → current generation \(s.generation), replacement item \(newItem) " +
            "observed at uptime t=\(replacedAt) ns, new item path \(newPath); " +
            "classification \(reason.map { "STALE (\($0))" } ?? "not stale")"
        return c
    }

    /// Writes visible planes (Y then CbCr) only for MISMATCH comparisons, at most four pairs, never overwriting.
    static func writeDumps(folder: URL, result r: inout Result, preview: [String: Planes], reader: [Int: Planes]) {
        let out = folder.appendingPathComponent("out")
        var pairs = 0
        for i in r.comparisons.indices where r.comparisons[i].verdict == "MISMATCH" && pairs < dumpPairLimit {
            let cmp = r.comparisons[i]
            guard let p = preview["\(cmp.mode)-\(cmp.frame)"], let q = reader[cmp.frame] else { continue }
            do {
                try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
                for (tag, planes) in [("preview", p), ("reader", q)] {
                    let name = "p1-\(cmp.mode)-f\(cmp.frame)-\(tag).nv12"
                    try Data(planes.y + planes.c).write(to: out.appendingPathComponent(name), options: .withoutOverwriting)
                    r.comparisons[i].dumps.append("out/\(name)"); r.evidenceDumpBytes += planes.y.count + planes.c.count
                }
                pairs += 1
            } catch { r.setup.append("dump failed for \(cmp.mode) \(cmp.frame): \(error)") }
        }
    }

    /// NOT_APPLICABLE (sample-mapping hypothesis rejected or unavailable) → NOT_RUN (activation or path prerequisites) → MISMATCH (a direct
    /// comparison with a usable reference and met preconditions proves a byte difference; never hidden by missing evidence elsewhere) →
    /// TEMPORAL_FAULT (repeated-sample profiles: a distinct-source Reader omission, Reader NOT_COVERED, an inconsistent repeated pair, or an
    /// inconsistent Preview output sequence) → the profile's success verdict when every requirement holds (sd709 MATCH; mono09
    /// UNANCHORED_OUTPUT_MATCH, output evidence only) → otherwise INCONCLUSIVE.
    static func decide(_ r: inout Result, profile p: Profile, state: RunState) {
        if let na = state.notApplicable { r.verdict = "NOT_APPLICABLE"; r.verdictReasons = [na]; r.evidenceCompleteness = "INCOMPLETE"; return }
        guard state.prerequisitesMet else { r.verdict = "NOT_RUN"; r.verdictReasons = r.setup; r.evidenceCompleteness = "INCOMPLETE"; return }
        var reasons: [String] = [], faults: [String] = []
        let mismatches = r.comparisons.filter { $0.verdict == "MISMATCH" }
        for k in p.pixelTargets where state.referenceOK[k] != true { reasons.append("Reader reference for frame \(k) not usable: \(r.referenceStatus["\(k)"] ?? "MISSING")") }
        if p.hypothesis != nil {
            if r.sampleMapping.status != "CONFIRMED" { reasons.append("sample mapping \(r.sampleMapping.status)") }
            for f in r.frameStability where p.pixelTargets.contains(f.frame) && !(f.status == "STABLE" || f.status == "SINGLE_WINDOW_VALID") {
                reasons.append("frame \(f.frame) Reader stability \(f.status)")
            }
            for c in r.repeatConsistency {
                if c.result == "INCONSISTENT" { faults.append("repeat pair \(c.pair) \(c.path) INCONSISTENT \(c.detail)") }
                else if c.path == "pausedSeek" && c.result != "CONSISTENT" { reasons.append("repeat pair \(c.pair) pausedSeek \(c.result)") }
            }
            for k in p.repeatTargets {
                let a = r.acquisitions.first { $0.mode == "pausedSeek" && $0.frame == k }
                if a?.exactTime != true || a?.stale != nil { reasons.append("repeated frame \(k): no exact paused acquisition") }
            }
            if r.temporal.count != p.repeatTargets.count { reasons.append("expected \(p.repeatTargets.count) temporal records") }
            for t in r.temporal {
                if !t.readerUnexpectedOmissions.isEmpty { faults.append("Reader omitted distinct-source frame(s) \(t.readerUnexpectedOmissions)") }
                if t.readerCoverage == "NOT_COVERED" { faults.append("frame \(t.frame) Reader NOT_COVERED \(t.readerDetail)") }
                else if t.readerCoverage != "COVERED" { reasons.append("frame \(t.frame) Reader coverage \(t.readerCoverage) \(t.readerDetail)") }
                if t.previewOutputSequence == "OUTPUT_SEQUENCE_INCONSISTENT" { faults.append("frame \(t.frame) Preview \(t.previewOutputSequence) \(t.previewDetail)") }
                else if t.previewOutputSequence != "OUTPUT_SEQUENCE_CONSISTENT" { reasons.append("frame \(t.frame) Preview output sequence \(t.previewOutputSequence) \(t.previewDetail)") }
            }
        }
        if r.installedObjectsUnchangedByReader != true { reasons.append("installed objects not confirmed unchanged by the Reader") }
        for c in r.comparisons where c.verdict != "MATCH" { reasons.append("\(c.mode) frame \(c.frame): \(c.verdict) \(c.preconditionFailures)") }
        if r.comparisons.count != p.pixelTargets.count * 2 { reasons.append("expected \(p.pixelTargets.count * 2) comparisons, have \(r.comparisons.count)") }
        for c in r.controls where c.passed != true { reasons.append("control failed or not evaluated: \(c.name) — \(c.detail)") }
        // Task 191: a control passed on synthetic input exercises the classifier only; it never stands in for runtime evidence.
        for c in r.controls where c.passed == true && c.evidence != "runtime" { reasons.append("control passed on \(c.evidence) input only: \(c.name)") }
        let expectedControls = 4 + 4 * p.repeatTargets.count
        if r.controls.count != expectedControls { reasons.append("expected \(expectedControls) controls, have \(r.controls.count)") }
        reasons += r.setup
        r.evidenceCompleteness = reasons.isEmpty ? (p.hypothesis != nil ? "COMPLETE_FOR_OUTPUT" : "COMPLETE") : "INCOMPLETE"
        if !mismatches.isEmpty {
            r.verdict = "MISMATCH"
        } else if !faults.isEmpty {
            r.verdict = "TEMPORAL_FAULT"
        } else if reasons.isEmpty {
            r.verdict = p.matchVerdict
        } else {
            r.verdict = "INCONCLUSIVE"
        }
        r.verdictReasons = faults + reasons
    }
}
#endif
