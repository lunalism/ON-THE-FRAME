#if DEBUG
import AppKit
import AVFoundation
import SwiftUI
import OnTheFrameEngine

/// Task-owned hidden native views and generated media. These are synthetic
/// interaction/mapping checks, not physical mouse or screen-presentation proof.
@MainActor enum SpectrumPreviewControlsSelfTest {
    typealias Check = LaneSelfTest.Check
    private typealias Record = (String, Bool, String) -> Void
    private struct Failure: Error { let message: String }
    private struct Summary: Codable {
        let task: String, mode: String
        let pass: Int, fail: Int, skip: Int
        let limitations: [String]
    }
    private final class Surface: NSView { override var isFlipped: Bool { true } }
    private struct Fixture {
        let timeline: Timeline
        let spectrum: UUID, second: UUID?, subtitle: UUID?
    }

    nonisolated private static func style(_ start: CGPoint = CGPoint(x: 192, y: 540),
                              _ end: CGPoint = CGPoint(x: 1728, y: 540)) -> SpectrumItemStyle {
        var result = SpectrumItemStyle.provisionalDefault
        result.startXMilli = Int((start.x * 1000).rounded())
        result.startYMilli = Int((start.y * 1000).rounded())
        result.endXMilli = Int((end.x * 1000).rounded())
        result.endYMilli = Int((end.y * 1000).rounded())
        result.bands = 8
        return result
    }
    private static func near(_ a: CGPoint?, _ b: CGPoint, tolerance: CGFloat = 0.0001) -> Bool {
        guard let a else { return false }
        return abs(a.x - b.x) < tolerance && abs(a.y - b.y) < tolerance
    }
    private static func generatedAudio(_ folder: URL) async throws -> MediaAsset {
        let rate = 48_000, samples = rate * 2, bytes = samples * 4
        var data = Data()
        func u16(_ value: UInt16) { data.append(UInt8(value & 255)); data.append(UInt8(value >> 8)) }
        func u32(_ value: UInt32) { u16(UInt16(value & 65535)); u16(UInt16(value >> 16)) }
        data.append(Data("RIFF".utf8)); u32(UInt32(36 + bytes)); data.append(Data("WAVEfmt ".utf8))
        u32(16); u16(1); u16(2); u32(UInt32(rate)); u32(UInt32(rate * 4)); u16(4); u16(16)
        data.append(Data("data".utf8)); u32(UInt32(bytes))
        for sample in 0..<samples {
            let value: Int16 = sample < rate / 4 ? 0 : Int16((6000 * sin(2 * Double.pi * 440 * Double(sample) / Double(rate))).rounded())
            u16(UInt16(bitPattern: value)); u16(UInt16(bitPattern: value))
        }
        let url = folder.appendingPathComponent("generated-silence-tone.wav")
        try data.write(to: url, options: .withoutOverwriting)
        return try await MediaProbe.inspect(url)
    }
    private static func fixture(_ audio: MediaAsset, styles: [SpectrumItemStyle] = [style()],
                                start: Int = 10, length: Int = 40, subtitle: SubtitleItem? = nil) throws -> Fixture {
        let audioClip = Clip(mediaID: audio.id, start: 0, sourceIn: 0, length: audio.frameCount, lane: Lane.audioID)
        let lanes = styles.indices.map { Lane(id: UUID(), kind: .spectrum, name: "SP \($0)") }
        let items = styles.enumerated().map {
            SpectrumItem(lane: lanes[$0.offset].id, start: start, length: length,
                         sourceKey: audioClip.lineageKey, style: $0.element)
        }
        var allLanes = lanes + Lane.defaults
        if let subtitle { allLanes.insert(Lane(id: subtitle.lane, kind: .subtitle, name: "Subtitle"), at: 0) }
        let timeline = Timeline(audioClips: [audioClip], subtitles: subtitle.map { [$0] } ?? [], spectra: items,
            lanes: allLanes, media: [MediaRef(audio)], mediaFrames: [audio.id: audio.frameCount],
            mediaHasAudio: [audio.id: true], mediaHasVideo: [audio.id: false])
        guard timeline.isValid, let first = items.first else { throw Failure(message: "invalid generated fixture") }
        return Fixture(timeline: timeline, spectrum: first.id, second: items.dropFirst().first?.id, subtitle: subtitle?.id)
    }

    @MainActor private final class Context {
        let store: ProjectStore
        let host: Surface
        let video: NSView
        let subtitle: SubtitlePreviewView
        let overlay: SpectrumPreviewOverlayView
        let window: NSWindow
        let fixture: Fixture
        init(_ fixture: Fixture, audio: MediaAsset, size: CGSize = CGSize(width: 960, height: 540), frame: Int = 10) {
            let store = ProjectStore()
            self.store = store; self.fixture = fixture
            host = Surface(frame: CGRect(origin: .zero, size: size))
            video = NSView(frame: CGRect(origin: .zero, size: size))
            subtitle = SubtitlePreviewView(store: store)
            overlay = SpectrumPreviewOverlayView(store: store)
            window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = host
            host.addSubview(video); host.addSubview(subtitle); host.addSubview(overlay)
            subtitle.frame = host.bounds; overlay.frame = host.bounds
            store.assetCache[audio.url.standardizedFileURL.path] = audio
            store.loadTimelineForTest(fixture.timeline)
            store.savedTimeline = fixture.timeline
            store.seek(to: frame)
            sync()
        }
        func sync() {
            subtitle.state = SubtitlePreview.state(store)
            subtitle.syncEditor()
            overlay.state = SpectrumPreviewOverlay.state(store)
        }
        var item: SpectrumItem { store.timeline.spectrum(fixture.spectrum)! }
        var midpoint: CGPoint {
            let points = overlay.geometry.endpoints(for: item.style)!
            return CGPoint(x: (points.start.x + points.end.x) / 2, y: (points.start.y + points.end.y) / 2)
        }
        func event(_ type: NSEvent.EventType, at point: CGPoint) -> NSEvent? {
            NSEvent.mouseEvent(with: type, location: overlay.convert(point, to: nil), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1)
        }
        func hit(at point: CGPoint) -> NSView? {
            guard let parent = host.superview else { return nil }
            return host.hitTest(overlay.convert(point, to: parent))
        }
        func click(_ point: CGPoint) {
            guard let receiver = hit(at: point), let down = event(.leftMouseDown, at: point),
                  let up = event(.leftMouseUp, at: point) else { return }
            receiver.mouseDown(with: down); receiver.mouseUp(with: up)
        }
        func dragReadOnly(_ point: CGPoint, to destination: CGPoint) {
            guard let down = event(.leftMouseDown, at: point), let drag = event(.leftMouseDragged, at: destination),
                  let up = event(.leftMouseUp, at: destination) else { return }
            overlay.mouseDown(with: down); overlay.mouseDragged(with: drag); overlay.mouseUp(with: up)
        }
        func resize(_ size: CGSize) {
            host.setFrameSize(size); video.setFrameSize(size)
            subtitle.setFrameSize(size); overlay.setFrameSize(size)
        }
        func close() {
            overlay.detach(); subtitle.finishEditor(commit: false)
            store.savedTimeline = store.timeline
            store.resetProject()
            window.orderOut(nil); window.close()
        }
    }

    private static func mappings(_ check: Record) {
        let cases: [(CGSize, CGSize, CGRect, CGPoint)] = [
            (CGSize(width: 960, height: 540), CGSize(width: 1920, height: 1080), CGRect(x: 0, y: 0, width: 960, height: 540), CGPoint(x: 96, y: 270)),
            (CGSize(width: 1000, height: 800), CGSize(width: 1920, height: 1080), CGRect(x: 0, y: 118.75, width: 1000, height: 562.5), CGPoint(x: 100, y: 400)),
            (CGSize(width: 500, height: 1000), CGSize(width: 3840, height: 2160), CGRect(x: 0, y: 359.375, width: 500, height: 281.25), CGPoint(x: 50, y: 500)),
            (CGSize(width: 800, height: 800), CGSize(width: 1000, height: 1000), CGRect(x: 0, y: 0, width: 800, height: 800), CGPoint(x: 80, y: 400))
        ]
        for (index, entry) in cases.enumerated() {
            let g = SpectrumPreviewGeometry(viewSize: entry.0, renderSize: entry.1)
            let actual = g.videoRect
            let errors = [actual.minX - entry.2.minX, actual.minY - entry.2.minY,
                          actual.width - entry.2.width, actual.height - entry.2.height]
            check("mapping.\(index).aspectFit", errors.allSatisfy { abs($0) < 1e-9 },
                  "actual \(actual), expected \(entry.2), tolerance 1e-9 pt; mathematical canvas only")
            check("mapping.\(index).referenceToView", near(g.viewPoint(xMilli: 192_000, yMilli: 540_000), entry.3), "reference→composition→view points")
            check("mapping.\(index).inverse", near(g.referencePoint(atView: entry.3), CGPoint(x: 192, y: 540)), "")
            let center = CGPoint(x: entry.2.midX, y: entry.2.midY)
            check("mapping.\(index).center", near(g.referencePoint(atView: center), CGPoint(x: 960, y: 540)), "")
        }
        let letterbox = SpectrumPreviewGeometry(viewSize: CGSize(width: 1000, height: 800), renderSize: CGSize(width: 1920, height: 1080))
        check("mapping.letterboxRejected", letterbox.referencePoint(atView: CGPoint(x: 500, y: 50)) == nil &&
            !letterbox.containsBody(at: CGPoint(x: 500, y: 50), style: style()), "")
        let invalid = SpectrumPreviewGeometry(viewSize: .zero, renderSize: CGSize(width: 1920, height: 1080))
        check("mapping.emptyViewRejected", invalid.viewPoint(xMilli: 0, yMilli: 0) == nil && !invalid.containsBody(at: .zero, style: style()), "")
        let nonfinite = SpectrumPreviewGeometry(viewSize: CGSize(width: CGFloat.infinity, height: 540), renderSize: CGSize(width: 1920, height: 1080))
        check("mapping.nonfiniteRejected", !nonfinite.isValid, "")
        let g = SpectrumPreviewGeometry(viewSize: CGSize(width: 960, height: 540), renderSize: CGSize(width: 1920, height: 1080))
        var legacy = style(); legacy.startXMilli = 192_125; legacy.startYMilli = 540_625
        check("mapping.legacyMilliReadOnly", near(g.endpoints(for: legacy)?.start, CGPoint(x: 96.0625, y: 270.3125)) &&
            legacy.startXMilli == 192_125 && legacy.startYMilli == 540_625, "no integer rewrite during guide mapping")
        check("mapping.pointSizedTargets", SpectrumPreviewGeometry.bodyHitRadius == 8 && SpectrumPreviewGeometry.handleDiameter == 9 &&
            SpectrumPreviewGeometry.handleHitRadius == 6, "AppKit points, independent of backingScaleFactor")
    }

    private static func geometry(_ check: Record) {
        let g = SpectrumPreviewGeometry(viewSize: CGSize(width: 960, height: 540), renderSize: CGSize(width: 1920, height: 1080))
        let cases = [style(), style(CGPoint(x: 960, y: 108), CGPoint(x: 960, y: 972)),
            style(CGPoint(x: 192, y: 108), CGPoint(x: 1728, y: 972)), style(CGPoint(x: 1728, y: 972), CGPoint(x: 192, y: 108)),
            style(CGPoint(x: 960, y: 540), CGPoint(x: 961, y: 540))]
        for (index, item) in cases.enumerated() {
            guard let points = g.endpoints(for: item) else { check("geometry.\(index).setup", false, "invalid endpoints"); continue }
            let middle = CGPoint(x: (points.start.x + points.end.x) / 2, y: (points.start.y + points.end.y) / 2)
            let dx = points.end.x - points.start.x, dy = points.end.y - points.start.y, length = hypot(dx, dy)
            let inside = CGPoint(x: middle.x - dy / length * 7.9, y: middle.y + dx / length * 7.9)
            let outside = CGPoint(x: middle.x - dy / length * 8.1, y: middle.y + dx / length * 8.1)
            check("geometry.\(index).capsule", g.containsBody(at: middle, style: item) && g.containsBody(at: inside, style: item) &&
                !g.containsBody(at: outside, style: item), "horizontal/vertical/diagonal/reversed/short")
            check("geometry.\(index).start", g.nearestHandle(at: points.start, style: item) == .start, "")
            check("geometry.\(index).end", g.nearestHandle(at: points.end, style: item) == .end, "")
        }
        let short = cases[4], points = g.endpoints(for: short)!
        let tie = CGPoint(x: (points.start.x + points.end.x) / 2, y: points.start.y)
        check("geometry.overlapTieStart", g.nearestHandle(at: tie, style: short) == .start, "end remains precisely reachable; Inspector remains an alternative")
        let offscreen = style(CGPoint(x: -100, y: 540), CGPoint(x: 2020, y: 540))
        check("geometry.clippedCrossing", g.containsBody(at: CGPoint(x: 480, y: 270), style: offscreen) &&
            !g.containsBody(at: CGPoint(x: -1, y: 270), style: offscreen), "new acquisition stays inside video rect")
    }

    private static func native(_ audio: MediaAsset, folder: URL, _ check: Record) throws {
        let f = try fixture(audio)
        do {
            let x = Context(f, audio: audio); defer { x.close() }
            let original = x.store.timeline, depth = x.store.history.undoDepth, point = x.midpoint
            check("native.realHitTest", x.hit(at: point) === x.overlay && x.overlay.hitTest(point) === x.overlay, "actual attached hidden NSView hierarchy")
            x.click(point)
            check("native.selectionSync", x.store.selection == f.spectrum && x.store.selectedSpectrum?.id == f.spectrum && x.overlay.selectedGuide?.id == f.spectrum, "native mouseDown→ProjectStore.select→Inspector source")
            check("native.selectionNoEdit", x.store.timeline == original && !x.store.isDirty && x.store.history.undoDepth == depth &&
                x.store.spectrumLiveSession == nil && x.store.spectrumNumericScrubToken == nil && x.store.gestureBase == nil, "")
            let points = x.overlay.geometry.endpoints(for: x.item.style)!
            for (name, p) in [("body", point), ("start", points.start), ("end", points.end)] {
                x.dragReadOnly(p, to: CGPoint(x: p.x + 120, y: p.y - 70))
                check("native.\(name).dragReadOnly", x.store.timeline == original && x.store.history.undoDepth == depth &&
                    !x.store.isDirty && x.store.timeline.audioClips == original.audioClips && x.store.timeline.media == original.media, "first slice has no geometry drag")
            }
            for frame in [9, 10, 49, 50] {
                x.store.seek(to: frame)
                let active = frame >= 10 && frame < 50
                check("native.interval.\(frame)", (x.overlay.target(at: point) != nil) == active &&
                    (x.overlay.selectedGuide != nil) == active, "fresh Store frame; [10,50)")
            }
            x.store.seek(to: 10)
            let oldStart = x.overlay.geometry.endpoints(for: x.item.style)!.start
            x.resize(CGSize(width: 1000, height: 800))
            let newStart = x.overlay.geometry.endpoints(for: x.item.style)!.start
            check("native.resizeGuide", oldStart != newStart && near(newStart, CGPoint(x: 100, y: 400)) &&
                x.overlay.target(at: newStart) == .handle(f.spectrum, .start), "fresh bounds, same milli values")
            check("native.letterboxPassThrough", x.overlay.hitTest(CGPoint(x: 500, y: 50)) == nil && x.store.timeline == original, "")
            for tool in [ProjectStore.EditTool.cut, .text] {
                _ = x.store.setTool(tool)
                check("native.tool.\(tool)", x.overlay.target(at: x.midpoint) == nil && x.overlay.selectedGuide == nil &&
                    x.hit(at: x.midpoint) !== x.overlay, "existing C/T recipient retains the event")
            }
            _ = x.store.setTool(.selection)
            x.store.select(nil)
            check("native.timelineSelectionClearsGuide", x.overlay.selectedGuide == nil, "fresh selection without representable resync")
            x.store.select(f.spectrum)
            var moved = x.item.style; moved.startXMilli = 384_000
            let changed = x.store.updateSpectrumLiveStyle(f.spectrum, style: moved, project: x.store.projectSession,
                revision: x.store.spectrumSelectionRevision, expectedGeneration: x.store.generation, kind: "numeric")
            check("native.inspectorUpdatesGuide", changed && x.overlay.selectedGuide?.style == moved &&
                near(x.overlay.geometry.endpoints(for: x.overlay.selectedGuide!.style)?.start, CGPoint(x: 200, y: 400)), "actual Store numeric edit path")
            x.store.undo()
            let canRedo = x.store.history.canRedo
            x.click(x.midpoint)
            check("native.clickPreservesRedo", canRedo && x.store.history.canRedo && x.store.timeline == original && !x.store.isDirty, "")
            x.store.redo()
            check("native.undoRedoGuideSync", x.overlay.selectedGuide?.style == moved && x.store.history.undoDepth == depth + 1, "")
        }
        try rasterAndPersistence(audio, folder: folder, check)
        try contexts(audio, check)
        try routing(audio, check)
    }

    private static func rasterAndPersistence(_ audio: MediaAsset, folder: URL, _ check: Record) throws {
        for mode in [SpectrumItemStyle.Mode.digital, .analog] {
            var st = style(); st.mode = mode; st.startXMilli = 192_125; st.endYMilli = 540_625
            let f = try fixture(audio, styles: [st], start: 0)
            let x = Context(f, audio: audio, frame: 0); defer { x.close() }
            let original = x.store.timeline, project = UUID()
            let saved = try ProjectPersistence.encode(ProjectPersistence.make(timeline: original, projectID: project), at: folder.appendingPathComponent("not-written.ontheframe"))
            let renderer = try SpectrumFrameRenderer(width: 1920, height: 1080)
            for zero in [true, false] {
                let bands = [Float](repeating: zero ? 0 : 0.75, count: st.bands)
                guard let before = try renderer.render(bands: bands, style: st) else { throw Failure(message: "missing supplied-band raster") }
                let bytes = before.image.dataProvider!.data! as Data
                x.store.select(nil)
                check("bands.\(mode).\(zero).nativeHit", x.hit(at: x.midpoint) === x.overlay, "supplied valid bands; no FFT-dependent hit area")
                x.click(x.midpoint)
                guard let after = try renderer.render(bands: bands, style: x.item.style) else { throw Failure(message: "missing post-selection raster") }
                check("boundary.\(mode).\(zero).sharedRaster", before.drawRect == after.drawRect && bytes == (after.image.dataProvider!.data! as Data) &&
                    x.store.timeline == original, "shared renderer bytes; not a new MP4 Export/parity test")
            }
            let afterSaved = try ProjectPersistence.encode(ProjectPersistence.make(timeline: x.store.timeline, projectID: project), at: folder.appendingPathComponent("not-written.ontheframe"))
            check("boundary.\(mode).applicationPersistence", saved == afterSaved && x.item.style == st && !x.store.isDirty && x.store.history.undoDepth == 0,
                "application Format10 encode; no guide fields or local project file written")
            check("boundary.\(mode).separateNativeUI", x.overlay.superview === x.host && x.overlay !== x.video && x.overlay.isFlipped,
                "guides are a separate NSView, outside shared Spectrum raster")
        }
    }

    private static func contexts(_ audio: MediaAsset, _ check: Record) throws {
        let f = try fixture(audio, styles: [style(), style()])
        do {
            let x = Context(f, audio: audio); defer { x.close() }
            let point = x.midpoint
            check("native.overlapTopLane", x.store.timeline.spectra.first?.id == f.spectrum && x.overlay.target(at: point)?.id == f.spectrum,
                "reverse of bottom-first CA paint order")
            x.store.select(f.second)
            let start = x.overlay.geometry.endpoints(for: x.item.style)!.start
            check("native.selectedHandlePriority", x.overlay.target(at: start) == .handle(f.second!, .start), "selected handle before another Spectrum body")
            x.store.seek(to: 50)
            if let stale = x.event(.leftMouseDown, at: point) { x.overlay.mouseDown(with: stale) }
            check("native.latePressAfterSeek", x.store.selection == f.second && x.overlay.selectedGuide == nil, "inactive target cannot be reacquired from an old hit")
            x.store.seek(to: 10)
            let oldState = x.overlay.state
            x.store.resetProject(); x.store.loadTimelineForTest(f.timeline); x.store.savedTimeline = f.timeline; x.store.seek(to: 10)
            x.overlay.state = oldState
            check("native.oldProjectViewRejected", x.overlay.target(at: point) == nil && x.overlay.selectedGuide == nil, "project/session mismatch")
            x.overlay.mouseDown(with: x.event(.leftMouseDown, at: point)!)
            check("native.oldProjectClickNoSelection", x.store.selection == nil && x.store.history.undoDepth == 0, "")
            x.sync(); x.click(point)
            check("native.newProjectResync", x.store.selection == f.spectrum, "")
            x.host.isHidden = true
            check("native.hiddenAncestorRejected", x.overlay.target(at: point) == nil && x.overlay.selectedGuide == nil, "")
            x.host.isHidden = false
            let liveToken = UUID()
            let began = x.store.beginSpectrumNumericScrub(liveToken, id: f.spectrum, property: .startX,
                project: x.store.projectSession, revision: x.store.spectrumSelectionRevision, expectedGeneration: x.store.generation)
            check("native.numericSessionNotFinalized", began && x.overlay.target(at: point) == nil && x.overlay.selectedGuide != nil &&
                x.store.spectrumNumericScrubToken == liveToken, "selection acquisition does not finish an Inspector pointer session")
            x.store.cancelSpectrumNumericScrub(liveToken)
            x.store.discardConfirmedForTest()
            check("native.closedContextRejected", x.overlay.target(at: point) == nil && x.overlay.selectedGuide == nil, "")
        }
        do {
            let x = Context(try fixture(audio), audio: audio); defer { x.close() }
            let point = x.midpoint
            x.overlay.removeFromSuperview()
            check("native.detachedViewRejected", x.overlay.target(at: point) == nil && x.overlay.hitTest(point) == nil, "")
        }
    }

    private static func routing(_ audio: MediaAsset, _ check: Record) throws {
        var subStyle = SubtitleStyle.default; subStyle.xMilli = 960_000; subStyle.yMilli = 600_000
        let sub = SubtitleItem(lane: UUID(), start: 0, length: 60, text: "Spectrum overlap", style: subStyle)
        let hit = SubtitleRenderer.shared.hitBounds(sub)
        let baseline = style(CGPoint(x: 192, y: hit.midY), CGPoint(x: 1728, y: hit.midY))
        do {
            let x = Context(try fixture(audio, styles: [baseline], subtitle: sub), audio: audio); defer { x.close() }
            let point = x.overlay.geometry.mapping.view(CGPoint(x: hit.midX, y: hit.midY))
            check("routing.subtitleBeforeBody", x.store.timeline.subtitleHit(atFrame: 10, output: CGPoint(x: hit.midX, y: hit.midY))?.id == sub.id &&
                x.overlay.target(at: point) == nil && x.hit(at: point) === x.subtitle, "actual subtitle hit + native sibling delivery")
            let original = x.store.timeline
            x.click(point)
            check("routing.subtitleClickPreserved", x.store.selection == sub.id && x.store.timeline == original && x.store.history.undoDepth == 0, "")
        }
        do {
            let handle = style(CGPoint(x: hit.midX, y: hit.midY), CGPoint(x: 1728, y: hit.midY))
            let x = Context(try fixture(audio, styles: [handle], subtitle: sub), audio: audio); defer { x.close() }
            x.store.select(x.fixture.spectrum)
            let point = x.overlay.geometry.endpoints(for: handle)!.start
            check("routing.selectedHandleBeforeSubtitle", x.overlay.target(at: point) == .handle(x.fixture.spectrum, .start) &&
                x.hit(at: point) === x.overlay, "")
            let began = x.store.beginInlineEdit(sub.id)
            x.sync()
            let receiver = x.hit(at: point)
            check("routing.inlineEditorFirst", began && x.subtitle.editor != nil && x.overlay.target(at: point) == nil &&
                receiver != nil && (receiver === x.subtitle || receiver!.isDescendant(of: x.subtitle)), "real inline editor, including its outside-click contract")
            x.subtitle.finishEditor(commit: false); x.sync()
        }
    }

    private static func hosting(_ audio: MediaAsset, _ check: Record) async throws {
        var subtitleStyle = SubtitleStyle.default
        subtitleStyle.xMilli = 960_000; subtitleStyle.yMilli = 600_000
        let subtitle = SubtitleItem(lane: UUID(), start: 0, length: 60, text: "Hosted overlap", style: subtitleStyle)
        let subRect = SubtitleRenderer.shared.hitBounds(subtitle)
        let st = style(CGPoint(x: 192, y: subRect.midY), CGPoint(x: 1728, y: subRect.midY))
        let f = try fixture(audio, styles: [st], subtitle: subtitle)
        let store = ProjectStore()
        store.assetCache[audio.url.standardizedFileURL.path] = audio
        store.loadTimelineForTest(f.timeline); store.savedTimeline = f.timeline; store.seek(to: 10)
        let content = NSHostingView(rootView: PreviewPane(store: store))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 960, height: 640),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false; window.contentView = content
        defer {
            if let view = LaneSelfTest.find(SubtitlePreviewView.self, content) { view.finishEditor(commit: false) }
            store.savedTimeline = store.timeline; store.resetProject()
            window.orderOut(nil); window.close()
        }
        for _ in 0..<12 { content.layoutSubtreeIfNeeded(); await Task.yield() }
        guard let overlay = LaneSelfTest.find(SpectrumPreviewOverlayView.self, content),
              let subtitleView = LaneSelfTest.find(SubtitlePreviewView.self, content),
              let parent = content.superview, let points = overlay.geometry.endpoints(for: st) else {
            check("hosting.actualPreviewPane", false, "native representables were not mounted in the hidden PreviewPane"); return
        }
        check("hosting.actualPreviewPane", overlay.bounds.width > 0 && overlay.bounds.height > 0 && overlay.window === window,
              "actual PreviewPane SwiftUI ZStack, not only a constructed native sibling stack")
        func hit(_ local: CGPoint) -> NSView? { content.hitTest(overlay.convert(local, to: parent)) }
        let body = CGPoint(x: points.start.x * 0.75 + points.end.x * 0.25,
                           y: points.start.y * 0.75 + points.end.y * 0.25)
        let receiver = hit(body)
        check("hosting.wrapperBodyDelivery", receiver === overlay, "native hitTest through NSHostingView/NSViewRepresentable wrappers")
        if let event = NSEvent.mouseEvent(with: .leftMouseDown, location: overlay.convert(body, to: nil), modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { receiver?.mouseDown(with: event) }
        check("hosting.wrapperSelection", store.selection == f.spectrum && store.timeline == f.timeline && !store.isDirty &&
            store.history.undoDepth == 0, "native selected recipient, no model transaction")
        let overlap = overlay.geometry.mapping.view(CGPoint(x: subRect.midX, y: subRect.midY))
        check("hosting.wrapperSubtitleDelivery", hit(overlap) === subtitleView,
              "actual wrapper pass-through to the pre-existing subtitle view")
        store.select(f.spectrum)
        check("hosting.wrapperHandleDelivery", hit(points.start) === overlay, "selected endpoint still reaches Spectrum overlay")
        _ = store.setTool(.text)
        check("hosting.wrapperTextToolDelivery", hit(body) === subtitleView, "T reaches its existing native recipient")
        _ = store.setTool(.cut)
        check("hosting.wrapperCutToolPassThrough", hit(body) !== overlay && overlay.target(at: body) == nil, "C is not consumed by Spectrum")
    }

    static func run(folder: URL) async {
        var checks: [Check] = []
        func check(_ name: String, _ pass: Bool, _ detail: String = "") { checks.append(Check(name: name, pass: pass, detail: detail)) }
        let shared = ProjectStore.shared
        guard EditorLayout.shared.suiteName != nil, shared.projectURL == nil, shared.timeline.isEmpty, !shared.isDirty,
              !FileManager.default.fileExists(atPath: folder.path) else {
            print("SPECTRUM_PREVIEW_CONTROLS: isolation admission failed; requires isolated layout, empty shared Store, fresh output")
            NSApp.terminate(nil); return
        }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
            let audio = try await generatedAudio(folder)
            mappings(check); geometry(check)
            try native(audio, folder: folder, check)
            try await hosting(audio, check)
        } catch { check("focusedSuite.completed", false, String(describing: error)) }
        let summary = Summary(task: "SPECTRUM-UX-02B", mode: "task-owned hidden NSViews; direct synthetic native events",
            pass: checks.filter(\.pass).count, fail: checks.filter { !$0.pass }.count, skip: 0,
            limitations: ["No physical mouse, scan-out or owner acceptance", "Alternative canvas tests are mathematical only",
                "Supplied renderer bands do not replace FFT/Seek/image regression suites", "No MP4 Export in this focused suite"])
        do {
            let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(checks).write(to: folder.appendingPathComponent("spectrum-preview-controls-checks.json"), options: .withoutOverwriting)
            try encoder.encode(summary).write(to: folder.appendingPathComponent("spectrum-preview-controls-summary.json"), options: .withoutOverwriting)
        } catch { print("SPECTRUM_PREVIEW_CONTROLS: evidence write failed: \(error)") }
        print("SPECTRUM_PREVIEW_CONTROLS: \(summary.pass) PASS, \(summary.fail) FAIL, \(summary.skip) SKIP")
        NSApp.terminate(nil)
    }
}
#endif
