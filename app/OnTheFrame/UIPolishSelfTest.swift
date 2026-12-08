#if DEBUG
import AppKit
import OnTheFrameEngine

/// task 249 자체 검사(Debug 전용). `open -n -W -a OnTheFrame.app <폴더> --args -OTFLayoutSuite <이름> -OTFLayoutReset -OTFUIPolishTest`.
/// 입력: <폴더>/sources/otf-TA.mp4(생성 fixture 사본, 120프레임). 결과: <폴더>/ui-polish-result.json.
/// 실제 편집기 창의 타임라인 보기 좌표를 읽는다(합성 호출·합성 이벤트이며 실제 포인터·화면 관찰이 아니다).
/// - UI-01 기본 나눔 65/35, 이전 기본 70%도 기본으로 봄
/// - UI-02 타임라인 맞춤: 빈·짧은·5분·1시간·3시간(가벼운 제어 데이터: 같은 생성 클립을 먼 위치에 놓음), 창 크기, 편집·Undo/Redo,
///   손 확대 유지, 슬라이더 왼쪽 끝 = 맞춤, 프레임 ↔ x 변환
/// - UI-03 모든 레인 맞춤(레인 추가 포함, 아래로 스크롤해 둔 상태에서 맨 위로)
/// - UI-04 재생 헤드 따라가기(실제 재생, 멈춤 규칙)
/// - UI-05 프레임 번호 글
/// - UI-06 숫자 끌기 부품(합성 이벤트), 변형 끌기 한 단계·취소·같은 값, Spectrum 미세 조정
@MainActor
enum UIPolishSelfTest {
    typealias Check = LaneSelfTest.Check

    static func run(folder: URL) async {
        let s = ProjectStore.shared, L = EditorLayout.shared
        var checks: [Check] = []
        func check(_ n: String, _ p: Bool, _ d: String = "") {
            checks.append(Check(name: n, pass: p, detail: d)); print(p ? "PASS" : "FAIL", "[t249]", n, d); fflush(stdout)
        }
        NSApp.activate()
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil }
        guard let w = s.editorWindow, let cv = w.contentView, let c = LaneSelfTest.find(TimelineContainerView.self, cv) else {
            check("setup.window", false); return finish(folder, checks)
        }
        w.makeKeyAndOrderFront(nil)
        let tv = c.timelineView, sv = c.scrollView, clip = sv.contentView
        func settleLayout() async {
            for _ in 0..<3 { await LaneSelfTest.settle() }
            try? await Task.sleep(nanoseconds: 250_000_000)
            for _ in 0..<3 { await LaneSelfTest.settle() }
        }

        // UI-01
        check("ui01.default6535", EditorLayout.defaultUpper == 0.65 && EditorLayout.legacyDefaultUpper == 0.7, "")
        await settleLayout()
        check("ui01.freshIsDefault", L.upperIsDefault && abs(L.upperFraction - 0.65) < 1e-9, "upper \(L.upperFraction)")
        if let sp = L.lastSplit {
            let availH = L.lastContentSize.height - EditorLayout.divider
            // 자동 타임라인 높이가 기본 35%보다 크게 할 수는 있다(레인이 모두 보이게) — 기본 이상이면 기본 배치
            check("ui01.split", sp.upper <= (availH * 0.65).rounded() + 0.5 && sp.upper >= EditorLayout.minUpper && sp.timeline >= EditorLayout.minTimeline,
                  "availH \(availH) upper \(sp.upper) timeline \(sp.timeline)")
        } else { check("ui01.split", false, "no split") }

        // UI-05
        check("ui05.label", PreviewPane.frameLabel(playhead: 0, duration: 0) == "F 0 / 0" && PreviewPane.frameLabel(playhead: 10, duration: 300) == "F 10 / 300"
              && PreviewPane.frameLabel(playhead: 300, duration: 300) == "F 300 / 300 끝" && PreviewPane.frameLabel(playhead: 299, duration: 300) == "F 299 / 300",
              PreviewPane.frameLabel(playhead: 300, duration: 300))

        // UI-06 pure policy
        typealias F = InspectorScrubField
        check("ui06.roundHalfAway", F.round(0.00005, decimals: 4) == 0.0001 && F.round(-0.00005, decimals: 4) == -0.0001
              && F.round(2.5, decimals: 0) == 3 && F.round(-2.5, decimals: 0) == -3 && F.round(1.0005, decimals: 3) == 1.001, "")
        check("ui06.format", F.format(100, decimals: 4) == "100" && F.format(12.5, decimals: 4) == "12.5" && F.format(-0.0001, decimals: 3) == "0"
              && F.format(-12.25, decimals: 3) == "-12.25", "\(F.format(-0.0001, decimals: 3))")
        let r: ClosedRange<Double> = 1...1000
        check("ui06.candidate", F.candidate(start: 100, displacement: 4, step: 0.5, decimals: 4, range: r) == 100
              && F.candidate(start: 100, displacement: 14, step: 0.5, decimals: 4, range: r) == 105
              && F.candidate(start: 100, displacement: -14, step: 0.05, decimals: 4, range: r) == 99.5
              && F.candidate(start: 100, displacement: 1e100, step: 0.5, decimals: 4, range: r) == 1000
              && F.candidate(start: 100, displacement: -1e100, step: 0.5, decimals: 4, range: r) == 1
              && F.candidate(start: 100, displacement: .infinity, step: 0.5, decimals: 4, range: r) == nil, "")
        check("ui06.parse", F.parse(" 12.5 ") == 12.5 && F.parse("1,000") == 1000 && F.parse("abc") == nil && F.parse("inf") == nil, "")
        for p in SpectrumNumericProperty.allCases {
            let start = p.range.contains(0) ? 0 : p.range.lowerBound
            let pts = p.pointsPerStep * SpectrumNumericProperty.fineFactor
            let ok = p.candidate(start: start, displacement: 4 + pts, fine: true) == start + 1
                && p.candidate(start: start, displacement: 4 + pts * 0.9, fine: true) == start
                && p.candidate(start: start, displacement: 4 + p.pointsPerStep) == start + 1
            if !ok { check("ui06.spectrumFine." + p.rawValue, false, "") }
        }
        check("ui06.spectrumFine", !checks.contains { $0.name.hasPrefix("ui06.spectrumFine.") }, "")
        await scrubControlChecks(check)

        // Media
        let tEmpty = s.timeline
        s.importFiles([folder.appendingPathComponent("sources").appendingPathComponent("otf-TA.mp4")])
        _ = await LaneSelfTest.waitUntil(60) { s.importing == 0 && s.assets.count == 1 }
        guard let asset = s.assets.first else { check("setup.media", false, "no asset"); return finish(folder, checks) }
        s.addToTimeline(asset.id)
        _ = await LaneSelfTest.waitUntil(10) { s.canPlay }
        await settleLayout()
        let tShort = s.timeline
        check("setup.media", tShort.durationFrames == 120, "duration \(tShort.durationFrames)")
        func timeline(_ d: Int) -> Timeline? {
            if d <= 0 { return tEmpty }
            if d == 120 { return tShort }
            return try? tShort.placing(media: asset.id, at: d - 120, videoLane: Lane.videoID, audioLane: Lane.audioID)
        }

        // UI-02 fit across durations
        func fitState(_ tag: String) -> (Bool, String) {
            let d = s.timeline.durationFrames, ppf = tv.pixelsPerFrame
            let endX = tv.x(d)
            let noScroll = abs(tv.frame.width - clip.bounds.width) < 0.5 && clip.bounds.minX == 0
            let endVisible = endX <= clip.bounds.maxX - TimelineContainerView.fitEndPad + 0.5
            let capped = ppf >= CGFloat(ProjectStore.timelineMaxZoom) - 1e-9
            let usesWidth = d == 0 || capped || endX >= clip.bounds.maxX - TimelineContainerView.fitEndPad - 1
            let published = abs(s.timelineFitPPF - Double(ppf)) < 1e-9
            var roundTrip = true
            for f in [0, d / 3, d / 2, d] where d > 0 { if tv.frame(atX: tv.x(f)) != f { roundTrip = false } }
            let ok = s.timelineFit && noScroll && endVisible && usesWidth && published && roundTrip && ppf > 0
            return (ok, "\(tag) d \(d) ppf \(ppf) doc \(tv.frame.width) vis \(clip.bounds.width) minX \(clip.bounds.minX) endX \(endX) published \(s.timelineFitPPF) roundTrip \(roundTrip)")
        }
        s.fitTimeline(); await settleLayout()
        for d in [0, 120, 9_000, 108_000, 324_000] {
            guard let t = timeline(d) else { check("ui02.fit.\(d)", false, "timeline"); continue }
            s.loadTimelineForTest(t); await settleLayout()
            let (ok, detail) = fitState("fit")
            check("ui02.fit.\(d)", ok && s.timeline.durationFrames == (d <= 0 ? 0 : d), detail)
        }
        // resize while fitted (3 h)
        let f0 = w.frame
        w.setFrame(NSRect(x: f0.minX, y: f0.minY, width: max(900, f0.width - 300), height: f0.height), display: true); await settleLayout()
        let (rs, rsd) = fitState("narrow"); check("ui02.resizeRefit", rs, rsd)
        w.setFrame(f0, display: true); await settleLayout()
        let (rs2, rsd2) = fitState("restored"); check("ui02.resizeRestore", rs2, rsd2)
        // edits and Undo/Redo while fitted (5 min: delete the far clip pair → 120, undo → 9000)
        if let t = timeline(9_000) { s.loadTimelineForTest(t); await settleLayout() }
        if let far = s.timeline.clips(inLane: Lane.videoID).first(where: { $0.start > 0 }) {
            s.select(far.id); await LaneSelfTest.settle()
            s.deleteSelection(ripple: false); await settleLayout()
            let (a, ad) = fitState("afterDelete"); check("ui02.editRefit", a && s.timeline.durationFrames == 120, ad)
            s.undo(); await settleLayout()
            let (u, ud) = fitState("afterUndo"); check("ui02.undoRefit", u && s.timeline.durationFrames == 9_000, ud)
            s.redo(); await settleLayout()
            let (rd, rdd) = fitState("afterRedo"); check("ui02.redoRefit", rd && s.timeline.durationFrames == 120, rdd)
        } else { check("ui02.editRefit", false, "no far clip") }
        // manual zoom is kept across edits; slider minimum returns to fit
        if let t = timeline(9_000) { s.loadTimelineForTest(t); await settleLayout() }
        s.timelineZoomSliderValue = 0.5; await settleLayout()
        let manual = s.timelineZoom
        check("ui02.manualLeavesFit", !s.timelineFit && abs(Double(tv.pixelsPerFrame) - manual) < 1e-9 && tv.frame.width > clip.bounds.width + 1,
              "zoom \(manual) ppf \(tv.pixelsPerFrame) doc \(tv.frame.width) vis \(clip.bounds.width)")
        if let t = timeline(108_000) { s.loadTimelineForTest(t); await settleLayout() }
        check("ui02.manualKeptOnEdit", !s.timelineFit && s.timelineZoom == manual && abs(Double(tv.pixelsPerFrame) - manual) < 1e-9, "zoom \(s.timelineZoom)")
        s.timelineZoomSliderValue = 0; await settleLayout()
        let (sm, smd) = fitState("sliderMin"); check("ui02.sliderMinIsFit", sm, smd)

        // UI-04 follow playhead (5 min timeline, manual max zoom)
        if let t = timeline(9_000) { s.loadTimelineForTest(t); await settleLayout() }
        s.timelineZoom = ProjectStore.timelineMaxZoom; s.followPlayhead = true; await settleLayout()
        clip.scroll(to: NSPoint(x: 0, y: clip.bounds.minY)); sv.reflectScrolledClipView(clip); await LaneSelfTest.settle()
        let nearEdge = max(0, tv.frame(atX: clip.bounds.maxX - 40))
        s.seek(to: min(nearEdge, 100)); await settleLayout()
        let phBefore = s.playhead
        s.play()
        _ = await LaneSelfTest.waitUntil(4) { clip.bounds.minX > 0 }
        try? await Task.sleep(nanoseconds: 300_000_000)
        let px = tv.x(s.playhead)
        let followed = clip.bounds.minX > 0 && px >= clip.bounds.minX && px <= clip.bounds.maxX
        check("ui04.followScrolls", followed && s.isPlaying, "playhead \(phBefore)->\(s.playhead) x \(px) vis \(clip.bounds.minX)...\(clip.bounds.maxX) playing \(s.isPlaying)")
        // manual horizontal scroll suspends for this playback
        c.suspendFollowForUserAction()
        let frozen = clip.bounds.minX
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        check("ui04.suspendOnUserScroll", c.followSuspended && clip.bounds.minX == frozen, "minX \(frozen)->\(clip.bounds.minX) suspended \(c.followSuspended)")
        s.pause(); await settleLayout()
        // a new playback resumes following
        s.seek(to: max(0, tv.frame(atX: clip.bounds.maxX - 30))); await settleLayout()
        let minX0 = clip.bounds.minX
        s.play()
        _ = await LaneSelfTest.waitUntil(4) { clip.bounds.minX > minX0 }
        check("ui04.resumeOnNextPlay", clip.bounds.minX > minX0 && !c.followSuspended, "minX \(minX0)->\(clip.bounds.minX)")
        s.pause(); await settleLayout()
        // follow off: no scroll
        s.followPlayhead = false
        s.seek(to: max(0, tv.frame(atX: clip.bounds.maxX - 30))); await settleLayout()
        let minX1 = clip.bounds.minX
        s.play(); try? await Task.sleep(nanoseconds: 1_200_000_000)
        check("ui04.offDoesNotScroll", clip.bounds.minX == minX1, "minX \(minX1)->\(clip.bounds.minX)")
        s.pause(); s.followPlayhead = true; await settleLayout()

        // UI-06 Transform drag semantics through the store (same calls as the field closures)
        if let t = timeline(120) { s.loadTimelineForTest(t); await settleLayout() }
        if let v = s.timeline.clips(inLane: Lane.videoID).first {
            s.select(v.id); await LaneSelfTest.settle()
            let d0 = s.history.undoDepth, base = s.timeline, dirty0 = s.isDirty
            s.beginTransformGesture()
            s.updateTransformGesture(v.id, ClipTransform(scale: 1.1, x: 0, y: 0).clamped)
            s.updateTransformGesture(v.id, ClipTransform(scale: 1.2, x: 0, y: 0).clamped)
            s.commitGesture(); await settleLayout()
            check("ui06.transformOneUndo", s.history.undoDepth == d0 + 1 && s.timeline.clip(v.id)?.transform == ClipTransform(scale: 1.2, x: 0, y: 0).clamped.normalized,
                  "depth \(d0)->\(s.history.undoDepth)")
            s.undo(); await settleLayout()
            check("ui06.transformUndo", s.timeline == base, "")
            s.redo(); await settleLayout(); s.undo(); await settleLayout()
            s.beginTransformGesture(); s.updateTransformGesture(v.id, ClipTransform(scale: 2, x: 50, y: 0).clamped)
            s.cancelGesture(); await settleLayout()
            check("ui06.transformCancel", s.timeline == base && s.gestureBase == nil, "")
            let d1 = s.history.undoDepth
            s.beginTransformGesture(); s.updateTransformGesture(v.id, ClipTransform(scale: 1.3, x: 0, y: 0).clamped)
            s.updateTransformGesture(v.id, ClipTransform.identity); s.commitGesture(); await settleLayout()
            check("ui06.transformUnchangedNoDirty", s.timeline == base && s.history.undoDepth == d1 && s.isDirty == dirty0, "dirty \(dirty0)->\(s.isDirty)")
        } else { check("ui06.transformOneUndo", false, "no clip") }

        // UI-03 (owner M1 FAIL, D-061): default six lanes while the window gets shorter. At every height the lane viewport must be inside
        // the window, either all lanes fit (when the readable minimum allows it) or every lane is reachable by real scroll-wheel events
        // (sent to the lane header, which forwards them), the header rows stay aligned, and the horizontal fit stays.
        s.select(nil); s.selectLane(nil)
        s.fitAllLanes(); s.fitTimeline(); await settleLayout()
        let wf0 = w.frame
        check("ui03.shrink.sixLanes", s.timeline.lanes == Lane.newProjectDefaults, "lanes \(s.timeline.lanes.map { $0.kind })")
        func wheel(_ dy: Int32) {
            if let cg = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: dy, wheel2: 0, wheel3: 0),
               let e = NSEvent(cgEvent: cg) { c.header.scrollWheel(with: e) }
        }
        var fitSeen = false, scrollSeen = false, wheelMoved = false, wheelTried = false
        // the smallest height a user can resize the editor to (content minimum size); setFrame itself does not enforce it
        let minH = w.frameRect(forContentRect: NSRect(origin: .zero, size: w.contentMinSize)).height.rounded(.up)
        for (n, h0) in [wf0.height, 720, 640, 580, 520, 460, minH].enumerated() {
            let h = max(h0, minH)
            w.setFrame(NSRect(x: wf0.minX, y: wf0.maxY - h, width: wf0.width, height: h), display: true); await settleLayout()
            let lanesNow = s.timeline.lanes
            let inWindow = (w.contentView.map { $0.bounds.insetBy(dx: -0.5, dy: -0.5).contains(clip.convert(clip.bounds, to: nil)) } ?? false)
            let canFit = LaneZoom.neededHeight(lanesNow, scale: LaneZoom.minScale) <= c.visibleLaneHeight + 0.5
            let bottomLane = lanesNow.last.flatMap { tv.laneRect($0.id) } ?? .zero
            var ok = inWindow && c.header.verticalOffset == clip.bounds.minY
                && abs(tv.frame.height - max(sv.contentSize.height, TimelineNSView.contentHeight(lanesNow))) < 0.5
                && fitState("shrink\(n)").0
            var detail = "h \(Int(w.frame.height)) visible \(Int(c.visibleLaneHeight)) need@min \(Int(LaneZoom.neededHeight(lanesNow, scale: LaneZoom.minScale))) fitScale \(LaneZoom.shared.fitScale) inWindow \(inWindow)"
            if canFit {
                fitSeen = true
                ok = ok && clip.bounds.minY == 0 && bottomLane.maxY <= clip.bounds.height + 0.5
                detail += " fits bottom \(Int(bottomLane.maxY))"
            } else {
                scrollSeen = true
                let before = clip.bounds.minY
                for _ in 0..<40 where bottomLane.maxY > clip.bounds.maxY + 0.5 { wheel(-60); await LaneSelfTest.settle() }
                wheelTried = true; if clip.bounds.minY > before + 0.5 { wheelMoved = true }
                if bottomLane.maxY > clip.bounds.maxY + 0.5 {   // wheel not delivered: reach the end the way the scroller does (still must be possible)
                    clip.scroll(to: NSPoint(x: clip.bounds.minX, y: max(0, tv.frame.height - clip.bounds.height))); sv.reflectScrolledClipView(clip); await settleLayout()
                }
                let reached = bottomLane.maxY <= clip.bounds.maxY + 0.5 && bottomLane.minY >= clip.bounds.minY + TimelineNSView.rulerHeight - 0.5
                ok = ok && reached && c.header.verticalOffset == clip.bounds.minY && lanesNow.allSatisfy { (tv.laneRect($0.id)?.height ?? 0) > 0 }
                detail += " scroll reached \(reached) minY \(Int(clip.bounds.minY)) bottom \(Int(bottomLane.maxY)) header \(Int(c.header.verticalOffset))"
                clip.scroll(to: NSPoint(x: clip.bounds.minX, y: 0)); sv.reflectScrolledClipView(clip); await settleLayout()
            }
            check("ui03.shrink.\(n)", ok, detail)
        }
        check("ui03.shrink.coverage", fitSeen && scrollSeen, "fit \(fitSeen) scroll \(scrollSeen) minH \(minH)")
        check("ui03.headerWheelScrolls", c.header.scrollTarget === sv && wheelTried && wheelMoved, "target \(c.header.scrollTarget === sv) tried \(wheelTried) moved \(wheelMoved)")
        check("ui03.minScale055", LaneZoom.minScale == 0.55 && (TimelineNSView.audioHeight * 0.55).rounded() == 35 && (TimelineNSView.videoHeight * 0.55).rounded() == 30, "")
        w.setFrame(wf0, display: true); await settleLayout()
        check("ui03.restoreRefits", clip.bounds.minY == 0 || LaneZoom.neededHeight(s.timeline.lanes, scale: LaneZoom.minScale) > c.visibleLaneHeight + 0.5,
              "minY \(clip.bounds.minY) fitScale \(LaneZoom.shared.fitScale)")

        // UI-03 Fit All Tracks with extra lanes, scrolled down first
        s.select(nil); s.selectLane(nil)
        s.addLane(.subtitle); s.addLane(.audio); s.addLane(.video); await settleLayout()
        s.verticalZoom(step: 1); s.verticalZoom(step: 1); await settleLayout()
        clip.scroll(to: NSPoint(x: clip.bounds.minX, y: max(0, tv.frame.height - clip.bounds.height))); sv.reflectScrolledClipView(clip); await settleLayout()
        s.fitAllLanes(); await settleLayout()
        let lanes = s.timeline.lanes
        let bottom = lanes.compactMap { tv.laneRect($0.id)?.maxY }.max() ?? 0
        let fits = LaneZoom.neededHeight(lanes, scale: LaneZoom.minScale) <= c.visibleLaneHeight + 0.5
        if fits {
            check("ui03.fitAllVisible", LaneZoom.shared.autoFit && clip.bounds.minY == 0 && bottom <= clip.bounds.height + 0.5,
                  "lanes \(lanes.count) bottom \(bottom) visible \(clip.bounds.height) minY \(clip.bounds.minY)")
        } else {
            check("ui03.fitAllScrolls", LaneZoom.shared.autoFit && tv.frame.height > clip.bounds.height && lanes.allSatisfy { (tv.laneRect($0.id)?.height ?? 0) > 0 },
                  "lanes \(lanes.count) doc \(tv.frame.height) visible \(clip.bounds.height)")
        }
        // both fits at once
        s.fitTimeline(); await settleLayout()
        let (both, bd) = fitState("bothFits")
        check("ui03.bothFits", both && LaneZoom.shared.autoFit, bd)
        // header rows stay aligned with content
        check("ui03.headerSync", c.header.verticalOffset == clip.bounds.minY, "header \(c.header.verticalOffset) clip \(clip.bounds.minY)")

        // UI-06 regression: the existing Spectrum numeric drag suite (no other launcher in this build) in its own fresh folder and stores
        for c in await SpectrumNumericScrubSelfTest.run(folder: folder.appendingPathComponent("spectrum-numeric")) {
            check("spectrumNumeric." + c.name, c.pass, c.detail)
        }

        finish(folder, checks)
    }

    /// Synthetic mouse/key events on a task-owned window (no owner store, no global input).
    static func scrubControlChecks(_ check: (String, Bool, String) -> Void) async {
        final class Log { var begins = 0, updates: [Double] = [], finishes = 0, cancels = 0, submits: [Double] = [] }
        let log = Log()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 80), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false   // ARC owns it (B2 attempt 1 crashed: close() released it a second time)
        let control = InspectorScrubControl(frame: NSRect(x: 20, y: 30, width: 120, height: 24))
        window.contentView?.addSubview(control)
        control.configure(value: 100, decimals: 4, range: 1...1000, step: 0.5, enabled: true, axLabel: "test", identifier: "t249.scrub",
                          submit: { log.submits.append($0) }, begin: { log.begins += 1; return true },
                          update: { log.updates.append($0) }, finish: { log.finishes += 1 }, cancel: { log.cancels += 1 })
        func ev(_ type: NSEvent.EventType, _ dx: CGFloat, _ dy: CGFloat = 0, _ mods: NSEvent.ModifierFlags = []) -> NSEvent {
            let p = control.convert(NSPoint(x: 60 + dx, y: 12 + dy), to: nil)
            return NSEvent.mouseEvent(with: type, location: p, modifierFlags: mods, timestamp: ProcessInfo.processInfo.systemUptime,
                                      windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        }
        control.mouseDown(with: ev(.leftMouseDown, 0))
        control.mouseDragged(with: ev(.leftMouseDragged, 3))
        control.mouseDragged(with: ev(.leftMouseDragged, 14))
        control.mouseDragged(with: ev(.leftMouseDragged, 14))   // same value: no second update
        control.mouseUp(with: ev(.leftMouseUp, 14))
        check("ui06.dragOneSession", log.begins == 1 && log.updates == [105] && log.finishes == 1 && log.cancels == 0, "\(log.updates)")
        control.mouseDown(with: ev(.leftMouseDown, 0))
        control.mouseDragged(with: ev(.leftMouseDragged, 14, 0, .option))
        check("ui06.fineOption", log.updates.last == 100.5, "\(log.updates)")
        control.keyDown(with: NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                                               context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53)!)
        control.mouseUp(with: ev(.leftMouseUp, 14))
        check("ui06.escapeCancels", log.cancels == 1 && log.finishes == 1 && control.field.stringValue == "100", control.field.stringValue)
        control.mouseDown(with: ev(.leftMouseDown, 0))
        control.mouseDragged(with: ev(.leftMouseDragged, 1, 10))
        control.mouseUp(with: ev(.leftMouseUp, 1, 10))
        check("ui06.verticalIsNotDrag", log.begins == 2 && log.cancels == 1, "begins \(log.begins)")
        control.detach()
        window.close()
    }

    static func finish(_ folder: URL, _ checks: [Check]) {
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? enc.encode(checks) { try? d.write(to: folder.appendingPathComponent("ui-polish-result.json")) }
        ProjectStore.shared.discardConfirmedForTest()
        NSApp.terminate(nil)
    }
}
#endif
