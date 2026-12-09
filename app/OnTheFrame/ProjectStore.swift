import AppKit
import UniformTypeIdentifiers
import AVFoundation
import IOKit.pwr_mgt
import Observation
import OnTheFrameEngine
import os

/// 앱 상태(M1, 창 하나·메모리 안 프로젝트). 타임라인은 불변 스냅샷이고 편집 기록(EditHistory)이 실행 취소를 맡는다.
/// 편집 → 새 스냅샷 → CompositionPlanner(프리뷰·내보내기 공유) → 프리뷰 항목 교체. 오래된 재구성 결과는 세대 번호로 버린다.
@MainActor
@Observable
final class ProjectStore {
    static let shared = ProjectStore()
    static let log = Logger(subsystem: "dev.ontheframe.app", category: "store")

    @ObservationIgnored let spectrumPreview: SpectrumPreviewSession
    /// WAVEFORM-01: in-memory timeline waveform peaks per audio source (not saved; dropped when media leave the project).
    let waveforms = WaveformStore()

    let settings = RenderSettings.m1
    /// 쓸 수 있는(찾은) 원본 미디어. 프로젝트의 미디어 목록(timeline.media)과 검사 결과 캐시에서 만든다(refreshAssets).
    var assets: [MediaAsset] = []
    // MARK: 프로젝트(A-013)
    /// 현재 프로젝트 파일 위치(처음 저장 전에는 nil)
    var projectURL: URL?
    var projectID = UUID()
    /// 프로젝트 회차: 프로젝트를 바꿀 때마다(새 프로젝트·열기, 같은 파일을 다시 열어도) 1 는다. 저장된 프로젝트 ID는 같은 프로젝트를 다시 열면 같아서
    /// 확인 요청을 묶는 데 쓰기에 모자라다(CP-02, 2026-10-12).
    @ObservationIgnored private(set) var projectSession = 0
    /// 진행 중인 재연결 확인의 표식(CP-04, 아래 relinkMedia(_:to:) 설명)
    private(set) var pendingImageRelinkID: UUID?
    @ObservationIgnored fileprivate var relinkOp: UUID? {
        didSet { if relinkOp != nil { previewHost?.spectrumOverlay.discardNaturalEnd() } }
    }
    /// 마지막으로 저장하거나 연 상태. 지금 상태와 다르면 저장하지 않은 변경이 있다(실행 취소로 돌아오면 사라짐).
    var savedTimeline = ProjectStore.newProjectTimeline()
    var isDirty: Bool { history.timeline != savedTimeline }
    /// 이 프로젝트를 마지막으로 성공해 저장했거나 열었을 때의 파일 형식 버전(SP-PUBLIC-UX-IMPLEMENT-04, 2026-11-23). 한 번도 저장하지 않은 새 프로젝트는 nil.
    /// 연 파일의 머리 버전(ProjectPersistence.decode) 또는 성공한 쓰기의 버전에서만 정한다 — 추측하지 않는다. 저장 형식 안내(saveProject)가 쓴다. 파일에 저장하지 않는 값.
    private(set) var lastPersistedFormat: Int?
    /// 저장 형식 안내가 떠 있거나 그 뒤 저장을 잇는 중(겹친 저장을 받지 않는다)
    @ObservationIgnored private var formatWarningPending = false
    #if DEBUG
    /// 자체 검사 전용: 이미 이 형식으로 저장된 프로젝트처럼 둔다(저장 형식 안내가 아닌 것을 보는 이전 검사가 그 경로를 그대로 쓰게)
    func setLastPersistedFormatForTest(_ v: Int?) { lastPersistedFormat = v }
    #endif
    var projectName: String { projectURL?.deletingPathExtension().lastPathComponent ?? "제목 없음" }
    /// 창 제목: 프로젝트 이름과 저장하지 않은 변경 표시
    var windowTitle: String { projectName + (isDirty ? " — 편집됨" : "") }
    /// 찾을 수 없거나 쓸 수 없는 원본 미디어(미디어 id → 이유)
    var missingMedia: [UUID: String] = [:]
    /// 원본 경로(MediaRef.path) → 검사 결과(실제 위치). 재연결 실행 취소·다시 실행이 여기서 원본을 바꿔 낀다.
    @ObservationIgnored var assetCache: [String: MediaAsset] = [:]
    /// 미디어 id → 샌드박스 접근 북마크(저장 파일에 넣음)
    @ObservationIgnored var bookmarks: [UUID: Data] = [:]
    @ObservationIgnored var relativePaths: [UUID: String] = [:]
    @ObservationIgnored private var imageRelinkBindings: [ImageRelinkBinding] = []
    @ObservationIgnored private var imageSourceURLs: [UUID: URL] = [:]
    #if DEBUG || OTF_PERSIST_TESTS
    @ObservationIgnored var persistenceBeforeCommitForTest: (() throws -> Void)?
    @ObservationIgnored var persistenceCandidateForTest: ((Int) async throws -> Void)?
    @ObservationIgnored var persistenceBookmarkForTest: ((Data) throws -> URL)?
    @ObservationIgnored var persistenceScopeStartForTest: ((URL) -> Bool)?
    @ObservationIgnored var persistenceScopeStopForTest: ((URL) -> Void)?
    #endif

    /// 이 프로젝트가 시작한 보안 범위 접근(프로젝트를 바꾸거나 앱을 끝낼 때 모두 멈춘다)
    @ObservationIgnored var scopedURLs: [URL] = []
    var recentProjects: [RecentProject] = []
    #if DEBUG
    /// 자체 검사 전용: 실제 저장 패널을 띄운 뒤 이 위치·이름으로 확인한다
    @ObservationIgnored var savePanelAutoConfirmForTest: (directory: URL, name: String)?
    @ObservationIgnored var autoConfirmTimer: Timer?
    /// 자체 검사 전용: 다음 저장 패널이 확인으로 이 위치를 돌려준 것처럼 한다(패널을 띄우지 않음)
    @ObservationIgnored var savePanelResultForTest: URL?
    /// 자체 검사 전용: 다음 프로젝트 저장을 승격 직전에 실패시킨다
    @ObservationIgnored var saveFailureForTest = false
    #endif
    private(set) var history = EditHistory(ProjectStore.newProjectTimeline())
    /// ON-THE-FRAME-DEFAULT-LANES-01: 앱 시작·새 프로젝트의 빈 타임라인. 기본 레인 둘 위·아래에 빈 영상 레인 둘·빈 오디오 레인 둘(모두 보통 레인).
    /// 기존 파일을 열 때는 쓰지 않는다(저장된 레인 배치를 그대로 읽고 레인을 더하지 않음, 자동 보충 없음).
    /// Release와 일반 Debug 실행(소유자 수동 시험의 `-OTFEnableImageImport`·`-OTFLayoutSuite` 포함)은 늘 이 여섯 레인 시작이다.
    static func newProjectTimeline() -> Timeline {
        #if DEBUG
        if newProjectFixtureForTest(ProcessInfo.processInfo.arguments) == .legacyTwoLanes { return Timeline() }
        #endif
        return Timeline.newProject()
    }
    #if DEBUG
    /// Debug 시험의 새 프로젝트 시작 fixture. 실행 인수 이름 모양으로 추측하지 않고 명시적으로 고른다(DEFAULT-LANES-REVIEW-02).
    enum NewProjectFixture: Equatable { case productionSixLanes, legacyTwoLanes }
    /// 명시 선택: `-OTFNewProjectLanes6`(여섯 레인 제품 경로) 또는 `-OTFNewProjectLanes2`(이전 두 레인). 둘 다 주면 여섯 레인이 이긴다.
    /// 아무것도 주지 않으면 `legacyTwoLaneEntryPoints`의 진입 인수가 있을 때만 두 레인이다.
    static func newProjectFixtureForTest(_ args: [String]) -> NewProjectFixture {
        if args.contains("-OTFNewProjectLanes6") { return .productionSixLanes }
        if args.contains("-OTFNewProjectLanes2") || args.contains(where: legacyTwoLaneEntryPoints.contains) { return .legacyTwoLanes }
        return .productionSixLanes
    }
    /// DEFAULT-LANES-01 이전에 있던 Debug 자체 검사·진단·fixture 생성 진입 인수(OnTheFrameApp·SelfTest 진입점과 app/scripts에서 그대로 옮김).
    /// 모두 두 레인 새 프로젝트를 전제로 쓰였으므로 기존 회귀 호환을 위해 두 레인 fixture를 쓴다. 고정 목록이다:
    /// 새 시험은 여기에 넣지 않으며(기본으로 여섯 레인 제품 경로), 두 레인이 필요하면 `-OTFNewProjectLanes2`를 명시한다.
    /// 실행 방식 인수(-OTFLayoutSuite·-OTFLayoutReset·-OTFLayoutInject·-OTFForceDirect·-OTFEnableImageImport·추적 인수 등)는 넣지 않는다.
    static let legacyTwoLaneEntryPoints: Set<String> = [
        "-OTFAudioLeadTest", "-OTFAudioTailTest", "-OTFClipAudioTest", "-OTFCloseTest", "-OTFColorLayoutTest", "-OTFContinuousParityTest",
        "-OTFContinuousSpectrumTest", "-OTFCopyPasteTest", "-OTFEditFixTest", "-OTFFileGuardTest", "-OTFGestureGuardTest",
        "-OTFGestureSwitchExperiment", "-OTFImageBookmarkTest", "-OTFImageEligibilityTest", "-OTFImageExportTest", "-OTFImageLiveAccessTest",
        "-OTFImageRelinkTest", "-OTFImageSpectrumTest", "-OTFLaneTest", "-OTFLayerDiag", "-OTFLayoutTest", "-OTFMakeManualRelinkFixture",
        "-OTFMakeSpectrumProjects", "-OTFManualRelinkCheck", "-OTFMultiLaneTest", "-OTFOpenFlowTest", "-OTFOpenImportTest", "-OTFPanelTest",
        "-OTFPendingPressTest", "-OTFPreviewTest", "-OTFProjectTest", "-OTFPureAudioTest", "-OTFRealMediaCheck", "-OTFRelinkGuardTest",
        "-OTFSavePanelTest", "-OTFSelfTest", "-OTFShortcutTest", "-OTFSpectrumLaneManual", "-OTFSpectrumLaneTest", "-OTFSpectrumLifecycleTest",
        "-OTFSpectrumMarkerGeometry", "-OTFSpectrumOverlayManual", "-OTFSpectrumOverlayTest", "-OTFSpectrumPausePhase", "-OTFSpectrumPauseProbe",
        "-OTFSpectrumPauseReconcile", "-OTFSpectrumPlaybackTest", "-OTFSpectrumPreviewManual", "-OTFSpectrumPreviewTest",
        "-OTFStartupFrameContract", "-OTFStillFrameParityTest", "-OTFSubtitleBoundaryProbe", "-OTFSubtitleTest", "-OTFSubtitleWindowTest",
        "-OTFTimelineDrawTest", "-OTFToolTest", "-OTFTransformPerfTest", "-OTFTransformTest", "-OTFVideoGapTest", "-OTFVisualTest",
    ]
    #endif
    var timeline: Timeline { history.timeline }
    /// 선택한 클립(주 선택). 연결된 짝도 함께 선택된 것으로 보인다(selectedIDs).
    private(set) var spectrumSelectionRevision = 0
    var selection: UUID? {
        willSet { if newValue != selection { finishSpectrumLiveSession() } }
        didSet {
            if selection != oldValue { spectrumSelectionRevision &+= 1 }
            if selection == nil || selection == linkCandidate { linkCandidate = nil }
        }
    }
    /// ⌘-클릭으로 더한 둘째 클립(연결 후보, 다른 레인). 편집 동작은 주 선택의 묶음에만 적용된다.
    var linkCandidate: UUID?
    /// 화면에 선택으로 보이는 클립: 주 선택의 묶음 + 연결 후보
    var selectedIDs: Set<UUID> {
        var s = Set(selection.map { timeline.group(of: $0).map(\.id) } ?? [])
        if let sel = selection, timeline.subtitle(sel) != nil || timeline.spectrum(sel) != nil { s.insert(sel) }   // 자막(2026-10-22)·스펙트럼(2B-2)은 묶음이 없다
        if let c = linkCandidate { s.insert(c) }
        return s
    }
    /// 고른 스펙트럼(SP-1A 2B-2): 누르면 고르고 끌어 옮기며(2C-1) 가장자리를 끌어 트림한다(2C-2). 복사·자르기는 아직 없다.
    var selectedSpectrum: SpectrumItem? { selection.flatMap { timeline.spectrum($0) } }
    /// 이 타임라인에서 고를 수 있는 항목인가(클립·자막·스펙트럼) — 실행 취소·레인 편집 뒤 선택을 남길지
    func isSelectable(_ id: UUID) -> Bool { timeline.clip(id) != nil || timeline.subtitle(id) != nil || timeline.spectrum(id) != nil }
    static let spectrumEditUnsupported = "스펙트럼은 아직 자르거나 복사할 수 없습니다. 지우려면 Delete를 누르세요."
    /// 스펙트럼 옮기기를 놓은 자리가 같은 스펙트럼 레인의 다른 스펙트럼과 겹칠 때(2C-1). 소스 조각 겹침(계보 경고)·클립 겹침과 다른 제약이다.
    static let spectrumMoveOverlap = "같은 스펙트럼 레인의 다른 스펙트럼과 겹쳐 옮기지 않았습니다. 빈 곳이나 다른 스펙트럼 레인에 놓으세요."
    /// 스펙트럼 트림을 놓은 구간이 같은 스펙트럼 레인의 다른 스펙트럼과 겹칠 때(2C-2). 소스 조각 겹침 경고와 다른 제약이다.
    static let spectrumTrimOverlap = "같은 스펙트럼 레인의 다른 스펙트럼과 겹쳐 길이를 바꾸지 않았습니다. 그 스펙트럼 앞까지만 늘일 수 있습니다."
    /// 트림한 스펙트럼 구간에 소스 소리 조각이 없는 프레임이 있을 때(2C-2, 2C 결정 1 — 막지 않는 안내, 소스·구간은 그대로)
    static let spectrumSilenceNotice = "선택한 오디오 소스가 없는 구간에서는 스펙트럼이 반응하지 않습니다(무음으로 다룸). 소스 지정은 그대로입니다."
    private(set) var playhead = 0 {            // 0…durationFrames(끝 위치 포함)
        // 프리뷰 자막 그림의 시간 창(§49): 재생 헤드 근처 자막만 그림을 붙잡는다. 보임·숨김은 동기 층 애니메이션 그대로다.
        didSet { if playhead != oldValue { previewHost?.subtitlePlayheadMoved(to: playhead) } }
    }
    /// 타임라인 확대(프레임당 포인트). 보기를 다시 만들어도 유지한다. 손으로 정한 값이며, 정하면 타임라인 맞춤 상태를 끝낸다(task 249 UI-02).
    var timelineZoom: Double = 2 { didSet { if timelineFit { timelineFit = false } } }
    /// task 249 UI-02: 타임라인 맞춤(Fit Timeline). 켜져 있으면 보이는 가로 폭에 처음(0)부터 논리 끝까지 들어가는 배율을
    /// 타임라인 보기가 그때그때 계산해 쓴다(창·나눔선·패널 크기, 길이 변경, 편집·Undo/Redo, 프로젝트 열기에 따라 다시 계산).
    /// 저장하지 않는 화면 상태다. 슬라이더·확대 명령으로 배율을 손으로 바꾸면 꺼진다(그 뒤 편집해도 손 배율을 유지).
    var timelineFit = false
    /// 지금 보이는 폭에서의 맞춤 배율(타임라인 보기가 알려 준다, 슬라이더의 가장 작은 값). 최대 확대(12)를 넘지 않는다.
    var timelineFitPPF: Double = 2
    static let timelineMaxZoom = 12.0
    /// 타임라인 맞춤 켜기(메뉴·단추). 배율은 보기가 다음 배치에서 맞춘다.
    func fitTimeline() { if !timelineFit { timelineFit = true } }
    /// 슬라이더 위치(0…1, 로그 눈금): 0 = 맞춤 배율(가장 작게), 1 = 최대 확대.
    var timelineZoomSliderValue: Double {
        get {
            let lo = timelineFitPPF, hi = Self.timelineMaxZoom
            guard !timelineFit, hi > lo * 1.0001 else { return 0 }
            return min(1, max(0, Foundation.log(timelineZoom / lo) / Foundation.log(hi / lo)))
        }
        set {
            let lo = timelineFitPPF, hi = Self.timelineMaxZoom
            if newValue <= 0.0005 || hi <= lo * 1.0001 { fitTimeline(); return }
            timelineZoom = lo * pow(hi / lo, min(1, newValue))
        }
    }
    /// task 249 UI-04: 재생 중 재생 헤드 따라가기(기본 켬). 재생 헤드가 보이는 영역 밖으로 나가면 가로 스크롤만 옮긴다(재생 헤드는 옮기지 않음).
    /// 손으로 가로 스크롤·끌기·스크럽·확대하면 그 재생 동안 멈추고, 다음 재생 시작이나 단추로 다시 켜면 이어진다.
    var followPlayhead = true
    private(set) var isPlaying = false
    /// A queued Play changes the next toggle action, never the active transport state.
    var playbackRequested: Bool { isPlaying || pendingImagePlay != nil }
    private(set) var imagePreviewError: String?
    var statusMessage: String?
    /// 표시 중인 알림(관찰·검사용 사본). 실제 표시는 AlertPresenter(AppKit 시트)가 맡고,
    /// 표시 중인 알림은 바꾸거나 코드로 닫지 않는다(2026-10-10 충돌 대응, app/README.md 충돌 기록).
    private(set) var alert: AlertInfo?

    // MARK: 파일 명령 보호(CP-03, 2026-10-12)

    /// 지금 돌고 있는 저장·열기·가져오기·내보내기·재연결 패널 수(runModal 동안 1 이상). 메뉴 사용 가능 상태에 쓴다.
    private(set) var panelsRunning = 0
    /// 앱의 저장·열기 패널을 앱 모달로 돌린다(돌고 있는 동안 파일 명령을 받지 않는다)
    func runPanel(_ p: NSSavePanel) -> NSApplication.ModalResponse {
        panelsRunning += 1
        defer { panelsRunning -= 1 }
        return p.runModal()
    }
    #if DEBUG
    /// 자체 검사 전용: 실제 패널 대신 검사용 창을 같은 방식(패널 수 + 앱 모달)으로 돌린다
    func runModalLikePanelForTest(_ w: NSWindow) {
        panelsRunning += 1
        defer { panelsRunning -= 1 }
        NSApp.runModal(for: w)
    }
    #endif
    /// 사용자가 시작하는 파일 명령(새 프로젝트·열기·최근 프로젝트·가져오기·내보내기·저장·다른 이름으로 저장·재연결)을 지금 받을 수 있는가.
    /// 알림(확인·오류·완료 시트)이 떠 있거나 대기 중, 편집기 창에 시트가 붙어 있음, 앱 모달(저장·열기 패널 등)이 돌고 있으면 받지 않는다.
    /// 그 상태에서 저장·열기 패널을 runModal 하면 패널이 보이지 않고 곧바로 끝나거나(§24), 확인이 떠 있는 동안 프로젝트가 바뀌었다(CP-02의 한 계기).
    /// 창 초점만 잃은 것(다른 앱·다른 창이 앞에 있음)은 막지 않는다. 이어지는 흐름(저장 → 새 프로젝트·열기, 열기 확인 뒤의 열기 패널)은
    /// 이 확인을 거치지 않는 내부 경로라 막히지 않는다.
    var fileCommandsAvailable: Bool {
        alert == nil && panelsRunning == 0 && !alerts.isShowing && editorWindow?.attachedSheet == nil && NSApp.modalWindow == nil
    }
    /// 파일 명령 진입점에서 부른다. 받을 수 없으면 경고음과 상태 문구를 내고 true(아무것도 하지 않음).
    func fileCommandBlocked() -> Bool {
        guard !fileCommandsAvailable else { return false }
        NSSound.beep()
        statusMessage = "확인 창이나 패널이 열려 있는 동안에는 파일 명령을 쓸 수 없습니다. 닫은 뒤 다시 시도하세요."
        Self.trace.info("file command blocked (sheet/alert/modal)")
        return true
    }
    let alerts = AlertPresenter()
    /// 가져오기 진행(표시용). nil이면 진행 중인 가져오기 묶음이 없다.
    /// 가져오기 진행(2026-10-11: 현재 단계·시작 시각 추가 — 첫 파일 확인이 길어도 멈춘 것처럼 보이지 않게). 단계는 진행률이 아니다.
    struct ImportProgress: Equatable { let total: Int; var completed: Int; var currentName: String?; var cancelling = false
                                       var stage: String? = nil; var startedAt: Double = 0
        /// 전체 진행률(2026-10-11): 처리한 파일(받아들임·거부 모두) ÷ 전체. 묶음 반영 전에는 1.0이 되지 않는다
        /// (마지막 파일을 처리해도 (n−1)/n에 머문다). 1.0은 반영에 성공한 뒤의 완료 카드(ImportDone)에서만 보인다.
        /// 파일 하나의 진행률은 믿을 만하게 잴 수 없어(검사 단계만 있고 전체 샘플 수를 모름) 넣지 않는다. 시계로 꾸미지 않는다.
        var fraction: Double { total > 0 ? Double(min(completed, total - 1)) / Double(total) : 0 }
    }
    /// 가져오기 완료(2026-10-11): 묶음을 반영하고 하나 이상 추가했을 때만. 100%를 보이는 유일한 상태다.
    /// 취소·창 닫기·버리기·모두 거부(추가 0)에는 만들지 않는다. 잠깐 보인 뒤 사라지고, 다른 작업이 시작되면 바로 사라진다.
    struct ImportDone: Equatable { let total: Int; let added: Int; let rejected: Int; let skipped: Int; let elapsed: Double }
    private(set) var importDone: ImportDone?
    @ObservationIgnored private var importDoneToken = 0
    static let importDoneSeconds = 1.2
    /// 프로젝트 열기 진행(2026-10-11): 파일 읽기 → 원본 확인(k/n, 현재 원본 이름·검사 단계). 취소하면 현재 프로젝트 그대로.
    struct OpenProgress: Equatable { var stage: String; var completed = 0; var total = 0; var currentName: String?; var cancelling = false; var startedAt: Double = 0 }
    private(set) var openProgress: OpenProgress?
    /// 열기 요청부터 끝(적용·실패·취소)까지(2026-10-11 리뷰): 그동안 가져오기·내보내기를 시작하지 않고 대기열에 둔다.
    /// openProgress는 열기 작업이 실제로 시작될 때에야 생겨, Finder에서 프로젝트와 미디어를 함께 열면 가져오기가 먼저 시작돼 이전 프로젝트에 들어갔다.
    private(set) var openRequested = false
    /// 열기 요청의 끝. 프로젝트가 열리지 않았으면(실패·취소·파일 없음) 그 요청 동안 대기열에 들어온 가져오기는 이전 프로젝트에 넣지 않고 버리며 알린다
    /// (2026-11-23 소유자 결정 — DECISIONS "Finder로 프로젝트와 미디어를 함께 열기"). 열렸으면 대기한 가져오기가 열린 프로젝트에 들어간다.
    private func endOpenRequest(opened: Bool = false) {
        openRequested = false
        if !opened { discardImportsQueuedForUnopenedProject() }
        runNextOp()
    }
    static let unopenedProjectMediaTitle = "미디어를 가져오지 않았습니다"
    /// 열리지 않은 프로젝트와 함께 들어온 가져오기를 대기열에서 빼고 알린다(조용히 버리거나 현재 프로젝트에 넣지 않는다). 내보내기 대기는 건드리지 않는다.
    private func discardImportsQueuedForUnopenedProject() {
        let count = pendingOps.reduce(0) { if case .importFiles(let urls) = $1 { return $0 + urls.count }; return $0 }
        guard count > 0 else { return }
        pendingOps.removeAll { if case .importFiles = $0 { return true }; return false }
        noteMediaNotImportedWithUnopenedProject(count)
    }
    /// 프로젝트가 열리지 않아 함께 열려던 미디어를 가져오지 않았음을 알린다(대기열을 거치지 않은 경우에도 쓴다 — Finder 열기 요청이 거절됐을 때).
    func noteMediaNotImportedWithUnopenedProject(_ count: Int) {
        statusMessage = "프로젝트를 열지 않아 함께 열려던 미디어 \(count)개를 가져오지 않았습니다."
        presentAlert(AlertInfo(title: Self.unopenedProjectMediaTitle,
                               message: "프로젝트를 열지 않아, 함께 열려던 미디어 \(count)개를 가져오지 않았습니다.\n\n현재 프로젝트는 그대로입니다. 필요하면 미디어 가져오기로 다시 넣어 주세요."))
    }
    @ObservationIgnored private var openTask: Task<Void, Never>?
    /// 열기 회차. 취소마다 1 늘고, 이전 회차의 늦은 결과는 버린다.
    @ObservationIgnored private var openEpoch = 0
    #if DEBUG
    /// 자체 검사 전용: 열기·가져오기 패널 대신 고른 파일(메뉴 동작 → 요청 → 확인 → 열기 경로는 그대로)
    @ObservationIgnored var openPanelOverrideForTest: (() -> URL?)?
    @ObservationIgnored var importPanelOverrideForTest: (() -> [URL]?)?
    /// 자체 검사 전용: 내보내기 저장 패널 대신 부른다(패널을 띄우려 했는지만 기록, 내보내기는 시작하지 않음)
    @ObservationIgnored var exportPanelOverrideForTest: (() -> Void)?
    /// 자체 검사 전용: 원본 확인 전에 기다릴 시간(취소 검사가 빨리 끝나는 확인 사이에 끼어들 수 있게. 일반 실행에서는 0)
    @ObservationIgnored var probeDelayForTest: UInt64 = 0
    /// Deterministic gate after candidate validation, before cancellation/conflict checks.
    @ObservationIgnored var candidatePreparedForTest: ((Int) async -> Void)?
    @ObservationIgnored var spectrumLifecycleEventForTest: ((String, Int) -> Void)?
    /// 수동 확인 전용(`-OTFManualRelinkDelay <초>`로만 켬): 재연결 확인만 늦춘다(열기·가져오기는 늦추지 않음). 기본 0.
    @ObservationIgnored var relinkDelayForTest: UInt64 = 0
    /// 자체 검사 전용: 실제 저장·열기 패널을 runModal 하기 직전에 넘긴다(패널이 실제로 보이는지 관찰·조작, OpenFlowSelfTest)
    @ObservationIgnored var panelWillRunForTest: ((NSSavePanel) -> Void)?
    #endif
    /// 진단 기록(2026-10-11): 가져오기·열기 단계와 걸린 시간. 경로·파일 이름·북마크는 남기지 않는다(파일 번호만).
    static let trace = Logger(subsystem: "dev.ontheframe.app", category: "trace")
    private(set) var importProgress: ImportProgress?
    /// 아직 결과가 나지 않은 파일 수(진행 중 묶음의 남은 파일 + 대기 중 묶음). 검사·자체 검사용.
    var importing: Int { (importProgress.map { $0.total - $0.completed } ?? 0) + (imageImportTask != nil || imageImportBusy ? 1 : 0) + pendingOps.reduce(0) { if case .importFiles(let u) = $1 { return $0 + u.count }; return $0 } }
    /// 가져오기·내보내기는 겹치지 않게 차례로 한다(카드 하나, 같은 미디어 목록을 동시에 바꾸지 않음). 진행 중이면 대기열에 넣는다.
    enum PendingOp { case importFiles([URL]), export(ExportDestination) }
    private(set) var pendingOps: [PendingOp] = []
    @ObservationIgnored private var importTask: Task<Void, Never>?
    /// 가져오기 회차. 취소·버리기마다 1 늘고, 이전 회차의 늦은 결과는 버린다.
    @ObservationIgnored private var importEpoch = 0

    struct AlertInfo: Identifiable {
        let id = UUID(); let title: String; let message: String; var revealURL: URL? = nil
        /// 지정하면 이 단추들과 처리기를 쓴다(buttons[0]이 기본 단추)
        var buttons: [String]? = nil; var destructiveIndex: Int? = nil; var cancelIndex: Int? = nil; var bringToFront = false; var onButton: (@MainActor (Int) -> Void)? = nil
        /// 내보내기 완료(검증·승격 성공 뒤에만): 완료 시트로 보인다(파일 이름, "걸린 시간 MM:SS")
        var completion: (fileName: String, detail: String)? = nil
    }

    enum ExportPhase: Equatable { case idle, running(Double) }
    private(set) var exportPhase: ExportPhase = .idle
    /// 내보내기 시간 표시(단조 시계 ContinuousClock 기준 초). 시스템 시계 변경과 무관하다.
    @ObservationIgnored private let monoClock = ContinuousClock()
    @ObservationIgnored private lazy var monoBase = monoClock.now
    func monoSeconds() -> Double {
        let c = (monoClock.now - monoBase).components
        return Double(c.seconds) + Double(c.attoseconds) / 1e18
    }
    /// 현재 내보내기의 경과·남은 시간 추정(내보내기마다 새로 시작)
    private(set) var exportEstimator = ExportTimeEstimator()
    private(set) var exportCancelling = false
    /// 마지막으로 끝난 내보내기의 경과 시간(성공·실패·취소 모두, 끝난 시점에 멈춤)
    private(set) var lastExportElapsed: Double?
    private var exportTask: Task<Void, Never>?
    /// 시험용 내보내기 선택 사항(Debug 자체 검사만 바꾼다)
    var exportOptions = ExportService.Options()

    let player = AVPlayer()
    /// 프리뷰 재구성 세대. 편집마다 1 늘고, 마지막 세대의 결과만 적용한다.
    private(set) var generation = 0 {
        didSet {
            if generation != oldValue {
                invalidateImagePlaybackReconstruction()
                previewHost?.spectrumOverlay.discardNaturalEnd()
            }
            #if DEBUG
            if generation != oldValue { EditTrace.generationChanged(from: oldValue, to: generation, reason: generationReasonForTrace) }   // task 229: trace only
            generationReasonForTrace = nil
            #endif
        }
    }
    /// 프리뷰에 적용된 세대(재구성·탐색까지 끝난 것)
    private(set) var appliedGeneration = 0
    #if DEBUG
    /// 자체 검사 전용(task 229): 바로 다음 generation 증가의 원인 이름(EditTrace 기록용, 제품 동작에 쓰지 않음)
    @ObservationIgnored var generationReasonForTrace: String?
    /// 자체 검사 전용: 세대별 적용 전 지연(오래된 재구성이 늦게 끝나는 경우를 일부러 만든다)
    @ObservationIgnored var testRebuildDelay: [Int: UInt64] = [:]
    /// 자체 검사 전용(task 225 G4): 이 세대의 재구성을 계획 뒤 실패시킨다(기존 실패 처리 경로 확인)
    @ObservationIgnored var testRebuildFailure: Set<Int> = []
    /// 자체 검사 전용(task 252 A7 선택 계층): P1 선택이 돌아온 뒤, 그 세대 확인 전에 기다린다(대체된 선택이 늦게 도착하는 경우를 일부러 만든다)
    @ObservationIgnored var testSelectionDelay: [Int: UInt64] = [:]
    /// 자체 검사 전용(task 252 A7): P1 선택이 돌아온 세대(지연 전에 부른다)
    @ObservationIgnored var selectionReturnedHookForTest: ((Int) -> Void)?
    /// 자체 검사 전용(task 252 A7): 버린 오래된 P1 선택의 세대와 그 선택의 video composition·계획 composition(해제 확인용: 약한 참조로만 보관할 것)
    @ObservationIgnored var staleSelectionDroppedHookForTest: ((Int, [AnyObject]) -> Void)?
    /// 자체 검사 전용: 버린 오래된 재구성 수
    private(set) var staleRebuildsDropped = 0
    /// P1 제품 Preview 통합(D-051, task 158): DEBUG 실행 인수로만 켜진다. 기본은 꺼짐(기존 Preview). Release 앱에는 이 경로가 없다.
    /// 과거 DEBUG 증명(`-OTFSharedPlaybackProof`, task 155)과 섞이지 않게, 그 인수가 있으면 켜지지 않는다.
    static let productionPreviewP1Enabled: Bool = {
        let args = ProcessInfo.processInfo.arguments
        return args.contains("-OTFProductionPreviewP1") && !args.contains("-OTFSharedPlaybackProof")
    }()
    /// P1: 설치한 항목의 렌더링 경로(계획 세대, 항목 식별, 경로·사유). 지금 항목과 식별이 같을 때만 그 항목을 설명한다(overlay만 바뀐 갱신은 세대만 늘고 항목·경로는 그대로다).
    private(set) var previewRenderPath: PreviewRenderPathRecord?
    var installedPreviewRenderPath: PreviewRenderPathRecord? {
        guard let r = previewRenderPath, r.describes(itemID: player.currentItem.map { ObjectIdentifier($0) }) else { return nil }
        return r
    }
    /// Task 167 (P2 진단, `-OTFPreviewDiagnostics`일 때만): 지금 항목이 player에서 빠지기 직전에 그 항목과 합성기 요약을 남긴다.
    private func diagnosticsDetachCurrentItem(_ reason: String) {
        guard SharedFramePreviewDiagnostics.isEnabled, let old = player.currentItem else { return }
        let id = String(UInt(bitPattern: ObjectIdentifier(old).hashValue), radix: 16)
        SharedFramePreviewDiagnostics.log.info("item detach reason=\(reason, privacy: .public) item=\(id, privacy: .public) t=\(SharedFramePreviewDiagnostics.now(), privacy: .public)")
        SharedFramePreviewDiagnostics.noteItemDetached(old.customVideoCompositor, reason: reason, item: id)
    }
    func diagnosticsAppWillTerminate() { diagnosticsDetachCurrentItem("appWillTerminate") }
    #endif
    /// 설치한 항목의 계획(CompositionPlanner 출력). P1이 켜져도 이 값은 planner 계획 그대로이며, P1 video composition은 항목에만 붙는다.
    private(set) var currentPlan: PlannedComposition?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var endObservationSerial = 0
    private var sleepAssertion: IOPMAssertionID = 0
    /// 드래그 시작 시점의 타임라인(트림·이동 미리 보기 계산 기준)
    private(set) var gestureBase: Timeline?
    /// 끼워 넣기 이동이 거부된 이유(놓을 때 상태 줄에 보인다)
    @ObservationIgnored private var moveRejection: EditError?
    /// 이동 드래그 중 끼워 넣을 자리(표시용)
    private(set) var moveInsertionIndex: Int?

    init(spectrumPreview: SpectrumPreviewSession? = nil) {
        self.spectrumPreview = spectrumPreview ?? SpectrumPreviewSession()
        interactive.onUnsupported = { [weak self] error in self?.rejectUnsupportedContent(error) }
        player.actionAtItemEnd = .pause
        loadRecents()
        timeObserver = player.addPeriodicTimeObserver(forInterval: settings.frameDuration, queue: .main) { [weak self] t in
            MainActor.assumeIsolated {
                guard let self, self.isPlaying else { return }
                self.playhead = min(self.settings.frame(containing: t), self.timeline.durationFrames)
            }
        }
    }

    // MARK: 단축키 경로(KeyRouting)

    /// 편집기 창(약한 참조, 관찰 대상 아님)
    @ObservationIgnored private(set) weak var editorWindow: NSWindow?
    /// 메뉴 항목 사용 가능 상태용: 편집기 창이 키 창이고 텍스트 입력에 초점이 없는가
    private(set) var editorFocused = false
    @ObservationIgnored private var focusObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var responderKVO: NSKeyValueObservation?
    @ObservationIgnored private var keyMonitor: Any?

    func attachEditorWindow(_ w: NSWindow) {
        guard editorWindow !== w else { return }
        #if DEBUG
        AppDelegate.traceWindowLifecycle("attach editor")
        #endif
        editorWindow = w
        EditorLayout.shared.attach(w)   // 처음 70% 가운데 또는 마지막 보통 창 되살리기(A-012)
        alerts.windowProvider = { [weak self] in self?.editorWindow }
        if wantsEditorVisible { w.makeKeyAndOrderFront(nil) }
        // 창 닫기 보호: SwiftUI의 창 대리자를 감싸 windowShouldClose만 가로채고 나머지는 원래 대리자에 넘긴다
        let g = WindowCloseGuard(original: w.delegate)
        closeGuard = g
        w.delegate = g
        focusObservers.forEach { NotificationCenter.default.removeObserver($0) }
        focusObservers = [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification].map {
            NotificationCenter.default.addObserver(forName: $0, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refreshFocus() }
            }
        }
        // 끌기 중단(D-031): 편집기 창이 키 상태를 잃거나 앱이 비활성이 되면 진행 중인 끌기를 취소한다(놓기 이벤트를 받지 못할 수 있으므로).
        // 포인터가 타임라인·창 밖으로 나가는 것만으로는 취소하지 않는다(보통 끌기는 창 밖에서도 놓을 수 있다).
        focusObservers.append(NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: w, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.interruptGesture(reason: "editorResignKey", clearViewDrags: true) }
        })
        focusObservers.append(NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.interruptGesture(reason: "appResignActive", clearViewDrags: true) }
        })
        #if DEBUG
        // 끌기 진단(Debug 전용, CP-01): 앱 활성·편집기 창 키 상태가 돌아온 때와, 왼쪽 버튼을 누른 채 ⌘가 바뀐 때(⌘Tab 전환 화면과 실제 비활성 구분)
        // ⌘ 추적 값은 앱이 활성일 때 받는 로컬 이벤트로만 바뀐다 — 비활성 동안 ⌘를 떼면 "누름"으로 남아 다음 ⌘ 누름이 기록되지 않았다(2026-10-26 소유자 기록). 비활성이 될 때 되돌린다.
        focusObservers.append(NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let was = self.commandDownForDebug
                self.commandDownForDebug = false
                self.traceGestureDebug("lifecycle appResignActive commandTrackerReset=\(was)")
            }
        })
        focusObservers.append(NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.traceGestureDebug("lifecycle appBecomeActive") }
        })
        focusObservers.append(NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: w, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.traceGestureDebug("lifecycle editorBecomeKey") }
        })
        if flagsMonitorForDebug == nil {
            flagsMonitorForDebug = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { e in
                let ev = UncheckedEvent(e)
                MainActor.assumeIsolated {
                    let cmd = ev.e.modifierFlags.contains(.command)
                    let s = ProjectStore.shared
                    if cmd != s.commandDownForDebug {
                        s.commandDownForDebug = cmd
                        if (NSEvent.pressedMouseButtons & 1) != 0 { s.traceGestureDebug("key command\(cmd ? "Down" : "Up") whileLeftButtonHeld", event: ev.e) }
                    }
                }
                return e
            }
        }
        #endif
        responderKVO = w.observe(\.firstResponder, options: [.new]) { _, _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { ProjectStore.shared.refreshFocus() } }
        }
        if keyMonitor == nil {
            // 1차 처리: 로컬 키 감시(주 스레드에서 불림). 소비했으면 nil. 보조 처리 층은 KeyRouting 설명 참조.
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
                let ev = UncheckedEvent(e)
                let consumed = MainActor.assumeIsolated {
                    KeyRouting.route(ev.e, layer: "localMonitor", store: ProjectStore.shared)
                }
                return consumed ? nil : e
            }
        }
        refreshFocus()
    }
    func refreshFocus() {
        let f = KeyRouting.editorAcceptsShortcuts(self)
        if f != editorFocused { editorFocused = f }
    }

    var canPlay: Bool { !timeline.isEmpty && player.currentItem != nil }
    /// Keep canPlay's existing item-availability meaning for readiness consumers.
    var canRequestPlayback: Bool {
        if let rebuilding = imagePlaybackReconstruction, isCurrentImagePlaybackReconstruction(rebuilding) {
            return !timeline.isEmpty
        }
        if Self.imageImportEnabled && InternalImagePreview.containsImages(timeline) {
            return canPlay && imagePreviewEligibility(for: player.currentItem, session: projectSession,
                                                     generation: generation) == .validatedAtInstallation
        }
        return canPlay
    }
    var canSplit: Bool { !timeline.isEmpty && editorFocused && alert == nil && gestureBase == nil }

    /// ⌘Z: 편집기에 초점이 있으면 타임라인 실행 취소, 텍스트 입력·다른 창이면 응답자 체인(표준 텍스트 실행 취소)
    func menuUndo() {
        KeyTrace.note("menuAction=undo type=\(NSApp.currentEvent?.type.rawValue ?? 0)")
        if KeyRouting.menuTargetsEditor(self) { undo() } else { NSApp.sendAction(Selector(("undo:")), to: nil, from: nil) }
    }
    func menuRedo() {
        if KeyRouting.menuTargetsEditor(self) { redo() } else { NSApp.sendAction(Selector(("redo:")), to: nil, from: nil) }
    }
    /// ⌘K: 편집기에 초점이 있을 때만(텍스트 입력·시트·드래그 중에는 하지 않음)
    func menuSplit() {
        KeyTrace.note("menuAction=split currentEventCode=\(NSApp.currentEvent?.keyCode ?? 0) type=\(NSApp.currentEvent?.type.rawValue ?? 0)")
        guard KeyRouting.menuTargetsEditor(self), gestureBase == nil else { return }
        splitAtPlayhead()
    }
    var undoMenuEnabled: Bool { !editorFocused || ((history.canUndo || colorSession != nil || spectrumLiveSession != nil) && alert == nil) }   // 색 조정 세션은 끝내고 되돌림
    var redoMenuEnabled: Bool { !editorFocused || (history.canRedo && alert == nil) }

    var mediaByID: [UUID: MediaAsset] { Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0) }) }
    var durationFrames: Int { timeline.durationFrames }
    var canExport: Bool { !timeline.isEmpty && exportPhase == .idle && importProgress == nil && !imageImportBusy && imageImportTask == nil && pendingOps.isEmpty && exportBlockReason == nil && openProgress == nil && !openRequested }

    // MARK: 가져오기

    /// 한 번에 고른 파일 묶음을 가져온다(A-011).
    /// - 파일을 고른 순서대로 하나씩 검사하고, 카드에 현재 파일 이름과 끝난 수/전체 수를 보인다. 파일 안의 진행률은 알 수 없어
    ///   막대는 진행률 없는 형태다. 검사가 끝난 파일만 "끝남"으로 센다.
    /// - 묶음 반영: 받은 파일은 묶음이 모두 끝난 뒤 고른 순서대로 한꺼번에 목록에 들어간다. 거부 이유는 알림 하나로 모은다.
    /// - 취소: 남은 파일은 검사하지 않고, 검사 중인 파일은 읽기를 멈춘다. 이번 묶음에서 이미 검사를 마친 파일도 목록에 넣지 않는다
    ///   (묶음 반영 전이므로). 앞서 가져온 영상과 편집은 그대로다. 대기 중인 가져오기 묶음도 함께 버린다.
    /// - 취소·버리기·창 닫기 뒤에 도착한 결과는 회차 번호로 버린다.
    /// - 내보내는 중이면 끝난 뒤 시작한다(대기열).
    /// - 이미지가 섞인 선택은 연속된 영상·소리 묶음과 개별 이미지로 나눠 같은 대기열에서 처리한다.
    ///   이미지는 영상·소리와 같이 목록에만 등록한다. 타임라인 배치는 미디어의 + 단추로 따로 한다.
    ///   취소하면 아직 반영하지 않은 부분만 버린다.
    func importFiles(_ urls: [URL]) {
        guard !urls.isEmpty, !discardConfirmed, !editorClosedByUser else { return }
        finishSpectrumNumericScrubIfAny()
        // 메뉴·미디어 목록·Finder 모두 같은 대기열을 쓴다. 이미지는 기존 이미지 검증으로,
        // 영상·소리는 기존 묶음 검사로 보내며, 섞어 고른 파일도 선택 순서대로 처리한다.
        pendingOps.append(.importFiles(urls))
        runNextOp()
    }

    /// 대기열에서 다음 작업을 시작한다(가져오기·내보내기 중 하나만 진행).
    private func runNextOp() {
        guard openProgress == nil, !openRequested, importProgress == nil, importTask == nil, exportPhase == .idle, exportTask == nil, !imageImportBusy, imageImportTask == nil, !pendingOps.isEmpty, fileCommandsAvailable else { return }
        clearImportDone()
        switch pendingOps.removeFirst() {
        case .importFiles(let urls):
            guard !urls.isEmpty else { runNextOp(); return }
            if Self.isEnabledImageImport(urls[0]) {
                if urls.count > 1 { pendingOps.insert(.importFiles(Array(urls.dropFirst())), at: 0) }
                runImageImport(urls[0])
            } else {
                let end = urls.firstIndex(where: Self.isEnabledImageImport) ?? urls.endIndex
                if end < urls.endIndex { pendingOps.insert(.importFiles(Array(urls[end...])), at: 0) }
                runImport(Array(urls[..<end]))
            }
        case .export(let d): beginExport(d)
        }
    }

    private static func isEnabledImageImport(_ url: URL) -> Bool {
        imageImportEnabled && ["jpg", "jpeg", "png"].contains(url.pathExtension.lowercased())
    }

    private func runImageImport(_ url: URL) {
        let session = projectSession
        imageImportTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.imageImportTask = nil; self.runNextOp() }
            let imported = await self.importStillImage(at: url)
            if !imported, !Task.isCancelled, !self.discardConfirmed, !self.editorClosedByUser,
               self.projectSession == session {
                let message: String
                if let failure = self.statusMessage, failure.hasPrefix("\(url.lastPathComponent)을(를) 가져오지 못했습니다:") {
                    message = failure
                } else {
                    message = "\(url.lastPathComponent)을(를) 가져오지 못했습니다. 편집 내용이 바뀌었거나 미디어를 등록할 수 없는 상태입니다. 진행 중인 작업을 마친 뒤 다시 시도하세요."
                }
                self.presentAlert(AlertInfo(title: Self.rejectTitle, message: message))
            }
        }
    }

    private func runImport(_ urls: [URL]) {
        let epoch = importEpoch, s = settings, t0 = monoSeconds()
        clearImportDone()
        importProgress = ImportProgress(total: urls.count, completed: 0, currentName: urls.first?.lastPathComponent, startedAt: t0)
        Self.trace.info("import start files=\(urls.count, privacy: .public)")
        importTask = Task { [weak self] in
            var results: [(URL, Result<MediaAsset, Error>)] = []
            for (i, url) in urls.enumerated() {
                guard let self, self.importEpoch == epoch, !Task.isCancelled else { break }
                self.importProgress?.currentName = url.lastPathComponent
                self.importProgress?.stage = nil
                let f0 = self.monoSeconds()
                #if DEBUG
                if self.probeDelayForTest > 0 { try? await Task.sleep(nanoseconds: self.probeDelayForTest) }
                #endif
                let r: Result<MediaAsset, Error>
                do {
                    r = .success(try await MediaProbe.inspect(url, settings: s) { st in
                        Task { @MainActor [weak self] in self?.importStage(epoch: epoch, file: i, st, since: f0) }
                    })
                } catch { r = .failure(error) }
                guard self.importEpoch == epoch, !Task.isCancelled else {   // 취소 뒤 늦게 끝난 검사 결과는 버린다
                    Self.trace.info("import file#\(i + 1, privacy: .public) result dropped (cancelled) after \(self.monoSeconds() - f0, format: .fixed(precision: 3), privacy: .public)s")
                    break
                }
                Self.trace.info("import file#\(i + 1, privacy: .public) \({ if case .success = r { return "ok" } else { return "rejected" } }(), privacy: .public) in \(self.monoSeconds() - f0, format: .fixed(precision: 3), privacy: .public)s")
                results.append((url, r))
                self.importProgress?.completed += 1
            }
            if let self { Self.trace.info("import end epochMatch=\(self.importEpoch == epoch, privacy: .public) results=\(results.count, privacy: .public)/\(urls.count, privacy: .public) total \(self.monoSeconds() - t0, format: .fixed(precision: 3), privacy: .public)s") }
            self?.finishImport(epoch: epoch, total: urls.count, results: results)
        }
    }
    /// 검사 단계(표시·진단). 다른 회차·끝난 가져오기의 늦은 단계 알림은 버린다.
    private func importStage(epoch: Int, file i: Int, _ st: MediaProbe.Stage, since f0: Double) {
        guard epoch == importEpoch, importProgress != nil, importProgress?.completed == i else { return }
        importProgress?.stage = st.label
        if case .scanningFrames(let n) = st, n > 0 { return }   // 중간 개수는 기록하지 않는다
        Self.trace.info("import file#\(i + 1, privacy: .public) stage \(Self.stageName(st), privacy: .public) at \(self.monoSeconds() - f0, format: .fixed(precision: 3), privacy: .public)s")
    }
    static func stageName(_ st: MediaProbe.Stage) -> String {
        switch st { case .opening: return "open"; case .checkingFormat: return "format"; case .scanningFrames(let n): return "scan\(n)"; case .finished: return "done" }
    }

    private func finishImport(epoch: Int, total: Int, results: [(URL, Result<MediaAsset, Error>)]) {
        importTask = nil
        let startedAt = importProgress?.startedAt
        importProgress = nil
        defer { runNextOp() }
        // 취소·버리기·창 닫기 뒤: 아무것도 반영하지 않는다
        guard epoch == importEpoch, results.count == total, !discardConfirmed, !editorClosedByUser else {
            if !discardConfirmed && !editorClosedByUser { statusMessage = "가져오기를 취소했습니다. 이번에 고른 파일은 추가하지 않았습니다." }
            return
        }
        var rejected: [String] = [], added = 0, skipped = 0
        for (url, r) in results {   // 고른 순서대로 목록에 넣는다
            switch r {
            case .success(let a):
                if assets.contains(where: { $0.identity.sameFile(as: a.identity) }) {
                    statusMessage = "이미 가져온 파일입니다: \(url.lastPathComponent)"; skipped += 1; continue
                }
                // 가져오기는 실행 취소로 사라지지 않는다(모든 단계에 등록). 프로젝트 변경이라 저장하지 않은 상태가 된다.
                assetCache[a.url.standardizedFileURL.path] = a
                history.mapAll { $0.registering(a) }
                // 끌기 중이면 저장소의 끌기 시작 상태도 같이(끌기 갱신·놓기가 이 미디어를 지우지 않게, 2026-10-11 리뷰)
                gestureBase = gestureBase?.registering(a); gestureTimeline = gestureTimeline?.registering(a)
                refreshAssets()
                added += 1
                Self.log.info("imported media frames=\(a.frameCount) timing=\(a.timing.detail, privacy: .public)")
            case .failure(let e):
                rejected.append("\(url.lastPathComponent): \((e as? ProbeError)?.description ?? e.localizedDescription)")
            }
        }
        if !rejected.isEmpty { presentAlert(AlertInfo(title: Self.rejectTitle, message: rejected.joined(separator: "\n\n"))) }
        // 반영에 성공하고 하나 이상 추가했을 때만 100% 완료 카드(다음 작업이 대기 중이면 runNextOp가 바로 지운다)
        if added > 0 {
            importDoneToken += 1
            let token = importDoneToken
            importDone = ImportDone(total: total, added: added, rejected: rejected.count, skipped: skipped, elapsed: monoSeconds() - (startedAt ?? monoSeconds()))
            Self.trace.info("import applied added=\(added, privacy: .public) rejected=\(rejected.count, privacy: .public) skipped=\(skipped, privacy: .public)")
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(Self.importDoneSeconds * 1_000_000_000))
                if let self, self.importDoneToken == token { self.importDone = nil }
            }
        }
    }
    /// 완료 카드를 지운다(다음 가져오기·내보내기·열기 시작, 버리기).
    func clearImportDone() { importDoneToken += 1; importDone = nil }

    /// 가져오기 취소(진행 중 묶음과 대기 중 가져오기 묶음). 결과는 버리고, 카드는 검사가 멈출 때까지 "취소하는 중"을 보인다.
    func cancelImport() {
        pendingOps.removeAll { if case .importFiles = $0 { return true }; return false }
        cancelImageImport()
        guard importTask != nil else { return }
        importEpoch += 1
        importProgress?.cancelling = true
        importTask?.cancel()
    }
    static let rejectTitle = "가져올 수 없는 파일"

    /// 알림 표시: 떠 있는 알림이 있으면 대기열에 넣고, 사용자가 닫은 뒤 차례로 띄운다.
    func presentAlert(_ a: AlertInfo) {
        let buttons = a.buttons ?? (a.revealURL == nil ? ["확인"] : ["Finder에서 보기", "닫기"])
        let req = AlertPresenter.Request(title: a.title, message: a.message, buttons: buttons, destructiveIndex: a.destructiveIndex, cancelIndex: a.cancelIndex, bringToFront: a.bringToFront,
                                         completion: a.completion) { [weak self] i in
            if a.buttons == nil, i == 0, let u = a.revealURL { self?.reveal(u) }
            self?.shownAlerts.removeFirst()
            self?.alert = self?.shownAlerts.first
            a.onButton?(i)
            self?.runNextOp()
        }
        shownAlerts.append(a)
        if alert == nil { alert = a }
        alerts.enqueue(req)
    }
    private func reveal(_ u: URL) {
        #if DEBUG
        if let h = revealOverrideForTest { h(u); return }   // 자체 검사: Finder 창을 실제로 열지 않고 기록
        #endif
        NSWorkspace.shared.activateFileViewerSelecting([u])
    }
    #if DEBUG
    @ObservationIgnored var revealOverrideForTest: ((URL) -> Void)?
    #endif
    /// 표시 중·대기 중 알림 사본(순서대로). 첫 항목이 화면에 떠 있는 알림이다.
    private var shownAlerts: [AlertInfo] = []

    /// Internal import requires BOTH a custom build and an explicit launch argument.
    static var imageImportEnabled: Bool {
        #if DEBUG && OTF_IMAGE_IMPORT
        return ProcessInfo.processInfo.arguments.contains("-OTFEnableImageImport")
        #else
        return false
        #endif
    }
    private(set) var imageImportBusy = false
    @ObservationIgnored private var imageImportEpoch = 0
    @ObservationIgnored private var imageImportTask: Task<Void, Never>?
    #if OTF_PERSIST_TESTS
    @ObservationIgnored var imageImportBeforeProbeForTest: (() async throws -> Void)?
    @ObservationIgnored var imageImportDidValidateForTest: (() async throws -> Void)?
    @ObservationIgnored var imageImportBookmarkForTest: ((URL) throws -> Data)?
    #endif

    func presentStillImageImportPanel() {
        // Compatibility for existing callers; the owner has one normal import operation.
        presentImportPanel()
    }
    /// Also used for a single JPEG/PNG Finder-open event in the explicitly gated build.
    func requestStillImageImport(_ url: URL) {
        guard Self.imageImportEnabled, !fileCommandBlocked() else { return }
        importFiles([url])
    }
    /// 가져오기 취소(사용자 취소·버리기): 대기 중인 가져오기 묶음을 버리고 진행 중인 이미지 가져오기를 취소한다.
    func cancelImageImport() {
        pendingOps.removeAll { if case .importFiles = $0 { return true }; return false }
        cancelInFlightImageImport()
    }
    /// 진행 중인 이미지 가져오기만 취소한다(회차를 올려 늦은 결과를 버림). 대기열은 건드리지 않는다.
    /// 프로젝트 교체가 쓴다(SP-PUBLIC-OPENIMPORT-TRIAGE-14, 2026-11-23): 열기 요청부터 끝까지 대기열에서 기다린 가져오기는 열린 프로젝트에 들어가야 한다
    /// (2026-10-11 리뷰 — Finder로 프로젝트와 미디어를 함께 연 경우). a153b99에서 `cancelImageImport`가 대기열까지 비우게 되면서
    /// 교체 때 그 가져오기가 알림 없이 사라졌다. 교체 전에 대기 중이던 가져오기는 있을 수 없다(대기열이 있으면 교체 요청을 거절한다 — projectReplaceBlocked).
    private func cancelInFlightImageImport() {
        imageImportEpoch += 1
        imageImportTask?.cancel()
        if imageImportBusy { statusMessage = "이미지 가져오기를 취소하는 중입니다." }
    }
    @discardableResult
    func importStillImage(at url: URL) async -> Bool {
        // The mutation boundary, not just the menu, enforces development gating.
        guard Self.imageImportEnabled else { statusMessage = "이 빌드에서는 이미지 가져오기를 사용할 수 없습니다."; return false }
        finishSpectrumNumericScrubIfAny()
        guard !Task.isCancelled, !imageImportBusy, importTask == nil, exportTask == nil,
              openProgress == nil, !openRequested, !discardConfirmed, !editorClosedByUser,
              gestureBase == nil, fileCommandsAvailable else { return false }
        let before = timeline, session = projectSession, epoch = imageImportEpoch
        imageImportBusy = true
        statusMessage = "이미지 가져오는 중… \(url.lastPathComponent)"
        let acquired = startPersistenceScope(url)
        var transferred = false
        defer {
            if acquired && !transferred { stopPersistenceScope(url) }
            Self.trace.info("internal image import access retired scopeReleased=\(acquired && !transferred, privacy: .public) scopeTransferred=\(transferred, privacy: .public)")
            imageImportBusy = false
            if session == projectSession, timeline == before, epoch != imageImportEpoch || Task.isCancelled {
                statusMessage = "이미지 가져오기를 취소했습니다. 프로젝트는 그대로입니다."
            }
            if imageImportTask == nil { runNextOp() }
        }
        func current() -> Bool {
            !Task.isCancelled && epoch == imageImportEpoch && session == projectSession && timeline == before
                && !discardConfirmed && !editorClosedByUser && gestureBase == nil && openProgress == nil && !openRequested
        }
        do {
            #if OTF_PERSIST_TESTS
            try await imageImportBeforeProbeForTest?()
            #endif
            guard current() else { return false }
            let prepared = try await StillImageImport.prepare(url)
            #if OTF_PERSIST_TESTS
            try await imageImportDidValidateForTest?()
            #endif
            guard current() else { return false }
            let bookmark: Data
            #if OTF_PERSIST_TESTS
            if let hook = imageImportBookmarkForTest { bookmark = try hook(url) }
            else { bookmark = try url.bookmarkData(options:[.withSecurityScope],includingResourceValuesForKeys:nil,relativeTo:nil) }
            #else
            bookmark = try url.bookmarkData(options:[.withSecurityScope],includingResourceValuesForKeys:nil,relativeTo:nil)
            #endif
            let mid = UUID()
            // Build every history snapshot locally. Registration is non-Undo, like AV import,
            // but the throwing identity check must never leave a partially updated real history.
            var candidate = history
            var registrationError: Error?
            candidate.mapAll { snapshot in
                guard registrationError == nil else { return snapshot }
                do { return try StillImageImport.registering(prepared,into:snapshot,mediaID:mid) }
                catch { registrationError = error; return snapshot }
            }
            if let registrationError { throw registrationError }
            guard current() else { return false }
            history = candidate
            bookmarks[mid] = bookmark; imageSourceURLs[mid] = prepared.url
            if acquired { scopedURLs.append(url); transferred = true }
            Self.trace.info("image import registered media=\(mid.uuidString, privacy: .public) scopeTransferred=\(acquired, privacy: .public) sessionScopes=\(self.scopedURLs.count, privacy: .public) bookmarks=\(self.bookmarks.count, privacy: .public)")
            // The current image preview capability validates the complete catalog. A nonempty
            // project therefore keeps its existing pause/rebuild behavior after registration.
            // An empty browser-only project has no render interval and must not build a zero-duration plan.
            if timeline.durationFrames > 0 { timelineChanged() }
            else { refreshAssets(); updateWindowDocumentState() }
            statusMessage = nil
            return true
        } catch {
            Self.trace.info("internal image import rejected before commit")
            if current() {
                let reason = (error as? EditError)?.description ?? error.localizedDescription
                statusMessage = "\(url.lastPathComponent)을(를) 가져오지 못했습니다: \(reason)"
            }
            return false
        }
    }

    /// The normal menu and Cmd-I share the same gated format list and validated importer.
    func makeImportPanel() -> NSOpenPanel {
        let p = NSOpenPanel()
        p.allowsMultipleSelection = true
        p.canChooseDirectories = false
        p.allowedContentTypes = Self.imageImportEnabled ? [.movie, .audio, .png, .jpeg] : [.movie, .audio]
        p.message = Self.imageImportEnabled ? "가져올 영상·오디오·JPEG/PNG 이미지를 선택하세요. 이미지당 최대 8 MiB, 각 변 4096 px·총 16,777,216픽셀입니다." : "가져올 영상 또는 오디오 파일을 선택하세요."
        return p
    }
    func presentImportPanel() {
        guard !fileCommandBlocked() else { return }
        let p = makeImportPanel()
        #if DEBUG
        if let o = importPanelOverrideForTest { if let urls = o() { importFiles(urls) }; return }
        #endif
        if runPanel(p) == .OK { importFiles(p.urls) }
    }

    // MARK: 편집(실행 취소 대상)

    /// rebuild가 false면 프리뷰 재구성은 부르는 쪽이 맡는다(변형 편집의 정지 화면 경로)
    /// 끌기 중(gestureBase가 있음)에는 아무것도 하지 않는다: 끌기 기준과 기록이 어긋나지 않게 하고, 기록의 끌기 중 확인(precondition)에 닿지 않게 한다
    /// (CP-01, 2026-10-11: 끌기 중 문맥 메뉴·끝나지 않은 끌기에서 부른 편집이 앱을 멈췄다). 끌기는 놓기(한 단계)나 Esc(취소)로만 끝난다.
    /// task 246 (R-52): returns true when the edit was render-equivalent and the installed Preview item was kept (no pause, no cover, no
    /// rebuild); the caller must then not rebuild. Every other edit pauses and rebuilds exactly as before.
    @discardableResult
    func commit(_ make: (Timeline) throws -> Timeline, focus: UUID?, select: UUID? = nil, rebuild: Bool = true) -> Bool {
        commitInlineEditIfAny()   // 프리뷰 위 글 편집을 먼저 확정(§44)
        guard gestureBase == nil else { return false }
        cancelPendingPress()
        do {
            let t: Timeline
            do { t = try make(timeline) } catch { pauseForEdit(); throw error }
            let keep = previewKeepsItem(for: t)
            if !keep { pauseForEdit() }
            guard Self.imageImportEnabled || supportedProductionTimeline(ProductionContent(t)) != nil else { return false }
            history.apply(t, focus: focus)
            selection = select ?? focus
            linkCandidate = nil
            statusMessage = nil
            if keep { applyRenderEquivalentEdit("commit"); return true }
            if rebuild { timelineChanged() } else { updateWindowDocumentState() }
        } catch let e as EditError {
            statusMessage = e.description
        } catch { statusMessage = error.localizedDescription }
        return false
    }

    /// 목록의 + 단추(2026-10-11): 고른 대상 레인(쌍)의 마지막으로 차지한 끝 뒤에 놓는다(리플 없음, 재생 헤드와 무관).
    /// 대상 레인이 비었으면(빈 타임라인의 첫 추가 포함) 0에서 시작한다. 기존 빈틈은 그대로 둔다.
    func addToTimeline(_ mediaID: UUID) {
        if let image = ProjectPersistence.references(timeline).first(where: { $0.id == mediaID && $0.kind == .stillImage }) {
            guard Self.imageImportEnabled else { return }
            guard missingMedia[mediaID] == nil else {
                statusMessage = "\(image.name)을(를) 타임라인에 추가하지 못했습니다. 이미지 원본을 먼저 재연결하세요."
                return
            }
            let d = addDestination(hasVideo: true, hasAudio: false), cid = UUID()
            commit({ try $0.appending(media: mediaID, videoLane: d.video, audioLane: nil, clipID: cid) }, focus: cid)
            if timeline.clip(cid) == nil {
                statusMessage = "\(image.name)을(를) 타임라인에 추가하지 못했습니다: \(statusMessage ?? "진행 중인 편집을 마친 뒤 다시 시도하세요.")"
            }
            return
        }
        guard let ref = timeline.media.first(where: { $0.id == mediaID }) else { return }
        let d = addDestination(hasVideo: ref.hasVideo, hasAudio: ref.hasAudio)
        let cid = UUID()
        commit({ try $0.appending(media: mediaID, videoLane: d.video, audioLane: d.audio, clipID: cid) }, focus: cid)
    }
    /// + 단추의 대상: 레인 머리에서 고른 레인이 있으면 그 레인과 같은 번호의 짝(V2 ↔ A2, 짝이 없으면 기본 레인), 없으면 V1·A1.
    func addDestination(hasVideo: Bool, hasAudio: Bool) -> (video: UUID?, audio: UUID?) {
        let t = timeline, chosen = selectedLane.flatMap { t.laneInfo($0) }
        var v: UUID? = nil, a: UUID? = nil
        if hasVideo {
            v = chosen?.kind == .video ? chosen?.id : (chosen.flatMap { t.pairedLane(of: $0.id)?.id } ?? t.baseLane(.video)?.id)
        }
        if hasAudio {
            if chosen?.kind == .audio { a = chosen?.id }
            else { a = v.flatMap { t.pairedLane(of: $0)?.id } ?? t.baseLane(.audio)?.id }
        }
        return (v, a)
    }

    /// 분할: 대상 클립을 재생 헤드에서 나눈다(task 247 R-55 규칙 — 선택한 클립, 그 밖이면 같은 레인의 재생 헤드 클립, 고른 레인, 하나뿐인 대상). 연결된 짝도 함께.
    /// 고른 것이 자막이면 그 자막을 나눈다(두 조각 같은 글자·모양, 2026-10-22).
    func splitAtPlayhead() {
        #if DEBUG
        EditTrace.record("edit.split", detail: "playhead=\(playhead) selection=\(selection.map { $0.uuidString } ?? "nil")")
        #endif
        // task 247 (R-55 refinement, owner approval 2026-12-08): a selected Spectrum is not split itself; the video / sound target at the playhead
        // is resolved by Timeline.splitTarget (bound sound, then chosen clip lane, then the single unambiguous target). The Spectrum stays selected.
        if let id = selection, timeline.subtitle(id) != nil {
            let right = UUID()
            commit({ try $0.splittingSubtitle(id, atFrame: playhead, newIDs: (UUID(), right)) }, focus: right)
            return
        }
        // task 247 (R-55): deterministic target (Timeline.splitTarget). Nothing to split → status only: no pause, no timeline / history change.
        guard case .clip(let id) = timeline.splitTarget(selection: selection, selectedLane: selectedLane, at: playhead) else {
            if case .none(let why) = timeline.splitTarget(selection: selection, selectedLane: selectedLane, at: playhead) { statusMessage = why }
            return
        }
        let right = UUID()
        let before = timeline, videoClip = timeline.lane(of: id) == .video, keepSpectrum = selectedSpectrum?.id
        let kept = commit({ try $0.splitting(clip: id, atFrame: playhead, newIDs: (UUID(), right)) }, focus: right, select: keepSpectrum, rebuild: false)
        guard timeline != before, !kept else { return }   // task 246 (R-52): a render-equivalent split keeps the Preview item
        // task 225: video-clip split rebuilds under the still cover (approved scope); an audio-clip split keeps the existing rebuild
        if videoClip { rebuildPreviewAfterEdit() } else { timelineChanged() }
    }

    /// 선택한 클립 삭제(D-020). ripple이 false면 빈틈을 남기고(다른 클립 위치·길이 그대로), true면 그 구간을 지우고 뒤를 당긴다.
    func deleteSelection(ripple: Bool = false) {
        guard let id = selection else { return }
        if timeline.subtitle(id) != nil { commit({ try ripple ? $0.rippleDeletingSubtitle(id) : $0.liftingSubtitle(id) }, focus: nil); return }
        // 스펙트럼(SP-1A 2B-2, Debug·Release): 일반 삭제만(빈틈 남김, 한 단계, 레인은 그대로). 스펙트럼 리플 삭제는 아직 없다.
        if timeline.spectrum(id) != nil {
            if ripple { statusMessage = "스펙트럼 리플 삭제는 아직 지원하지 않습니다. Delete로 지우면 빈틈을 남깁니다."; return }
            commit({ try $0.liftingSpectrum(id) }, focus: nil); return
        }
        commit({ try ripple ? $0.rippleDeleting(clip: id) : $0.lifting(clip: id) }, focus: nil)
    }

    func undo() {
        #if DEBUG
        EditTrace.record("edit.undo", detail: "canUndo=\(history.canUndo) playhead=\(playhead)")
        #endif
        spectrumColorEventRevision &+= 1
        commitInlineEditIfAny()   // 프리뷰 위 글 편집을 먼저 확정(§44)
        guard history.canUndo else { return }
        cancelPendingPress()
        let keep = history.undoTarget.map(previewKeepsItem(for:)) ?? false   // task 246 (R-52)
        if !keep { pauseForEdit() }
        let f = history.undo()
        selection = f.flatMap { isSelectable($0) ? $0 : nil }
        if keep { applyRenderEquivalentEdit("undo"); return }
        rebuildPreviewAfterEdit()   // task 225
    }
    func redo() {
        #if DEBUG
        EditTrace.record("edit.redo", detail: "canRedo=\(history.canRedo) playhead=\(playhead)")
        #endif
        spectrumColorEventRevision &+= 1
        commitInlineEditIfAny()   // 프리뷰 위 글 편집을 먼저 확정(§44)
        guard history.canRedo else { return }
        cancelPendingPress()
        let keep = history.redoTarget.map(previewKeepsItem(for:)) ?? false   // task 246 (R-52)
        if !keep { pauseForEdit() }
        let f = history.redo()
        selection = f.flatMap { isSelectable($0) ? $0 : nil }
        if keep { applyRenderEquivalentEdit("redo"); return }
        rebuildPreviewAfterEdit()   // task 225
    }

    // MARK: 연결·레인 이름(A-012)

    /// 클릭 선택. extend(⌘-클릭)이면 다른 레인의 클립을 연결 후보로 더하거나 뺀다.
    func select(_ id: UUID?, extend: Bool = false) {
        if inlineEdit != nil, id != inlineEdit?.existingID { commitInlineEditIfAny() }   // 다른 것을 고르면 글 편집 확정(§44)
        if let c = colorSession, c.id != id { finishColorSession() }                    // 색 조정 세션도(D-039)
        // 자막은 연결이 없어 ⌘-클릭도 보통 선택이다(2026-10-22)
        guard extend, let id, let sel = selection, sel != id, timeline.subtitle(id) == nil, timeline.subtitle(sel) == nil,
              timeline.spectrum(id) == nil, timeline.spectrum(sel) == nil else { selection = id; if id != nil { selectedLane = nil }; return }
        if timeline.group(of: sel).contains(where: { $0.id == id }) { return }
        linkCandidate = linkCandidate == id ? nil : id
    }
    /// 연결 가능: 주 선택과 후보가 연결되지 않은 같은 원본의 영상·소리 클립
    var canLink: Bool {
        guard let a = selection, let b = linkCandidate else { return false }
        return (try? timeline.linking(a, b)) != nil
    }
    var canUnlink: Bool { selection.flatMap { timeline.partner(of: $0) } != nil }
    func linkSelection() {
        guard let a = selection else { return }
        guard let b = linkCandidate else { statusMessage = EditError.linkNeedsPair.description; return }
        commit({ try $0.linking(a, b) }, focus: a)
    }
    func unlinkSelection() {
        guard let a = selection else { return }
        commit({ try $0.unlinking(clip: a) }, focus: a)
    }
    /// 레인 이름 바꾸기(실행 취소 한 단계). 비었거나 같으면 바꾸지 않는다(이전 이름 유지). 바꿨으면 true.
    @discardableResult
    func renameLane(_ id: UUID, to name: String) -> Bool {
        guard gestureBase == nil else { return false }   // 끌기 중에는 기록을 바꾸지 않는다(CP-01)
        let old = timeline.lanes.first { $0.id == id }?.name
        do {
            let t = try timeline.renamingLane(id, to: name)
            guard t.lanes.first(where: { $0.id == id })?.name != old else { return false }
            history.apply(t, focus: selection)
            statusMessage = nil
            return true
        } catch let e as EditError { statusMessage = e.description; return false } catch { return false }
    }

    // MARK: 레인(A-014)

    /// 레인 머리에서 고른 레인(정보 패널에 레인 설정을 보인다). 클립을 고르면 그 클립의 레인을 보인다.
    var selectedLane: UUID?
    /// 정보 패널이 보일 레인: 고른 레인, 없으면 선택한 클립의 레인
    var inspectedLane: Lane? {
        if let l = selectedLane, let lane = timeline.laneInfo(l) { return lane }
        return selection.flatMap { timeline.laneID(of: $0) ?? timeline.subtitle($0)?.lane ?? timeline.spectrum($0)?.lane }.flatMap { timeline.laneInfo($0) }
    }
    func selectLane(_ id: UUID?) { selectedLane = id; if id != nil { selection = nil } }
    /// 레인 편집(실행 취소 한 단계). 편집 중(드래그)에는 하지 않는다.
    func commitLane(_ make: (Timeline) throws -> Timeline, select lane: UUID? = nil) {
        commitInlineEditIfAny()   // 프리뷰 위 글 편집을 먼저 확정(§44)
        guard gestureBase == nil else { return }
        pauseForEdit()
        do {
            let t = try make(timeline)
            guard Self.imageImportEnabled || supportedProductionTimeline(ProductionContent(t)) != nil else { return }
            guard t != timeline else { return }
            history.apply(t, focus: selection)
            if let lane { selectedLane = lane }
            if let l = selectedLane, t.laneInfo(l) == nil { selectedLane = nil }
            if let s = selection, !isSelectable(s) { selection = nil }
            statusMessage = nil
            timelineChanged()
        } catch let e as EditError { statusMessage = e.description } catch { statusMessage = error.localizedDescription }
    }
    /// 새 레인의 기본 이름: "영상"·"오디오". 번호(V2·A2)는 위치에서 따로 보이므로 이름에 넣지 않는다(순서를 바꿔도 어긋나지 않게).
    func newLaneName(_ kind: LaneKind) -> String {
        switch kind { case .video: "영상"; case .audio: "오디오"; case .subtitle: "자막"; case .spectrum: "스펙트럼" }
    }
    /// 레인 종류 이름(정보 패널·클립 조정). 종류마다 따로 적는다(2026-10-25 SP-1A 2A: "그 밖 = 자막"이던 삼항식 정리 — 스펙트럼 레인이 자막 레인으로 보였다).
    static func laneKindName(_ kind: LaneKind) -> String {
        switch kind { case .video: "영상 레인"; case .audio: "오디오 레인"; case .subtitle: "자막 레인"; case .spectrum: "스펙트럼 레인" }
    }
    /// 영상·오디오는 그 종류의 마지막 레인이 아니면, 자막·스펙트럼 레인은 내용 유무와 관계없이 지울 수 있다.
    func canRemoveLane(_ lane: Lane) -> Bool {
        switch lane.kind {
        case .video, .audio: timeline.lanes(lane.kind).count > 1
        case .subtitle, .spectrum: true
        }
    }

    /// 스펙트럼 추가(SP-1A 2B-2. SP-PUBLIC-01 2026-11-23: Debug 전용 gate를 풀어 Debug·Release 공통 — 내보내기는 여전히 막힘): 타임라인 문맥 메뉴나
    /// 클립 조정 패널이 대상 소리 클립 ID와 메뉴·패널을 만든 때의 프로젝트 회차를 넘긴다(그 뒤 고른 클립이 아니라 누른 클립). 프로젝트가 바뀌었거나 클립이 없어졌거나 끌기·알림 중이면 아무것도 하지 않는다.
    /// 구간·소스는 엔진 그대로(누른 조각의 구간, 그 조각의 계보 키). 알맞은 스펙트럼 레인이 없으면 새 레인과 함께 한 단계. 만든 스펙트럼을 고른다.
    func addSpectrum(fromAudioClip id: UUID, session: Int) {
        guard session == projectSession, gestureBase == nil, alert == nil, timeline.audioClips.contains(where: { $0.id == id }) else {
            statusMessage = "스펙트럼을 추가하지 않았습니다(메뉴를 연 뒤 프로젝트나 클립이 바뀜)."
            return
        }
        let sid = UUID()
        commit({ try $0.addingSpectrum(fromAudioClip: id, id: sid, newLaneName: newLaneName(.spectrum)) }, focus: sid)
    }

    // MARK: 스펙트럼 소스(SP-1A 2B-3, 2026-10-26 — Debug·Release)

    /// 소스 목록의 한 항목: 값은 계보 키(저장되는 sourceKey), 글은 보이기만(정체가 아님 — 편집으로 바뀔 수 있음)
    struct SpectrumSourceOption: Identifiable, Equatable { let key: UUID; let label: String; var id: UUID { key } }
    /// 클립 조정 패널의 소스 목록: 엔진 spectrumSources() 차례 그대로(계보 하나 = 항목 하나, 복사본은 따로).
    /// 글 = "파일 이름 — 첫 조각의 레인 라벨 — 전체 구간" + 조각이 여럿이면 " · 조각 n개". 같은 글이 둘 이상이면 차례대로 " (2)"·" (3)"을 붙인다(화면만).
    func spectrumSourceOptions() -> [SpectrumSourceOption] {
        let t = timeline, tc = settings.timecode
        let srcs = t.spectrumSources()
        let labels = Self.disambiguated(srcs.map { src in
            let lane = src.pieces.first?.lane.map { t.laneLabel($0) } ?? "—"
            let name = t.media.first { $0.id == src.mediaID }?.name ?? "소리"
            return "\(name) — \(lane) — \(tc(src.range.lowerBound))–\(tc(src.range.upperBound))" + (src.pieces.count > 1 ? " · 조각 \(src.pieces.count)개" : "")
        })
        return zip(srcs, labels).map { SpectrumSourceOption(key: $0.key, label: $1) }
    }
    /// 같은 글에 차례 번호를 붙여 서로 다르게(첫 번째는 그대로). 순서는 들어온 차례.
    static func disambiguated(_ labels: [String]) -> [String] {
        var seen: [String: Int] = [:]
        return labels.map { l in seen[l, default: 0] += 1; return seen[l]! == 1 ? l : "\(l) (\(seen[l]!))" }
    }
    /// 스펙트럼의 소스 경고(서로 다른 상태 — 패널·타임라인 표시). 엔진 상태(고르지 않음·소스 없음·정상)에 앱의 원본 파일 없음(missingMedia)과
    /// 엔진 겹침 판정(분석 창이 닿는 범위 — 내보내기 막음과 같은 범위)을 더한다. 소스 키는 바꾸지 않는다.
    enum SpectrumWarning: Equatable { case unset, missingSource, missingMedia(String), overlap([SpectrumOverlap]) }
    static func spectrumWarnings(_ s: SpectrumItem, in t: Timeline, missing: Set<UUID>) -> [SpectrumWarning] {
        switch t.spectrumSourceState(s) {
        case .unset: return [.unset]
        case .missing: return [.missingSource]
        case .ok:
            var w: [SpectrumWarning] = []
            if let m = t.spectrumMediaID(s), missing.contains(m) { w.append(.missingMedia(t.media.first { $0.id == m }?.name ?? "원본")) }
            if let k = s.sourceKey {
                let o = t.spectrumOverlaps(key: k, within: t.spectrumAnalysisReach(s))
                if !o.isEmpty { w.append(.overlap(o)) }
            }
            return w
        }
    }
    func spectrumWarnings(_ s: SpectrumItem) -> [SpectrumWarning] { Self.spectrumWarnings(s, in: timeline, missing: Set(missingMedia.keys)) }
    /// 소스가 덮지 않는 보이는 구간(2C-2, 2C 결정 1): 소스가 정상(그 계보의 소리 조각이 타임라인에 있음)일 때, 스펙트럼 [start, end) 안에서 그 계보의
    /// 어느 조각 [start, end)에도 들지 않는 프레임 구간(시작 순, 이어진 것은 합침). 레인과 무관하게 모든 조각의 합집합이다(첫 조각 시작 ~ 마지막 조각 끝의
    /// 묶음 범위가 아님 — 조각 사이 빈틈도 셈). 같은 시각에 겹친 조각은 덮은 것으로 센다(겹침은 따로 경고). 그 프레임은 무음으로 분석된다.
    /// 고르지 않음·소스 없음은 빈 배열(그 경고가 따로 있음). 원본 파일 없음은 조각이 있으므로 계산한다. 레인·클립 음소거·음량, 분석 창의 앞뒤 번짐·오프셋은 보지 않는다.
    static func spectrumUncoveredRanges(_ s: SpectrumItem, in t: Timeline) -> [Range<Int>] {
        guard t.spectrumSourceState(s) == .ok, let k = s.sourceKey, let src = t.spectrumSource(key: k) else { return [] }
        var out: [Range<Int>] = [], cur = s.start
        for p in src.pieces where p.end > cur {   // 조각은 시작 순
            if p.start >= s.end { break }
            if p.start > cur { out.append(cur..<p.start) }
            cur = max(cur, p.end)
            if cur >= s.end { break }
        }
        if cur < s.end { out.append(cur..<s.end) }
        return out
    }
    func spectrumUncoveredRanges(_ s: SpectrumItem) -> [Range<Int>] { Self.spectrumUncoveredRanges(s, in: timeline) }
    /// 소스가 덮지 않는 구간 안내 글(클립 조정 패널에 늘 보임 — 경고가 아니라 설명. 이 구간 자체는 내보내기 막음 판정에 들지 않는다)
    func spectrumCoverageText(_ ranges: [Range<Int>]) -> String {
        let tc = settings.timecode
        let first = ranges.first.map { "\(tc($0.lowerBound))–\(tc($0.upperBound))" } ?? ""
        let frames = ranges.reduce(0) { $0 + $1.count }
        return "선택한 오디오 소스가 없는 구간(\(first)\(ranges.count > 1 ? " 외 \(ranges.count - 1)곳" : ""), 모두 \(frames)프레임)에서는 스펙트럼이 반응하지 않습니다 — 무음으로 다룹니다. 소스 지정은 그대로입니다."
    }
    /// 경고 글(클립 조정 패널에 늘 보임 — 잠깐 뜨는 상태 줄만으로 알리지 않음)
    func spectrumWarningText(_ w: SpectrumWarning) -> String {
        switch w {
        case .unset: return "소스를 고르지 않았습니다. 이 스펙트럼은 그릴 소리가 없어 내보낼 수 없습니다."
        case .missingSource: return "소스 오디오가 타임라인에 없습니다(그 소리 클립을 모두 지움). 다른 소스로 바꾸지 않았습니다 — 실행 취소로 되살리거나 목록에서 고르세요."
        case .missingMedia(let n): return "소스의 원본 파일을 찾을 수 없습니다: \(n). 파일 > 미디어 재연결…로 다시 연결하세요(소스는 그대로)."
        case .overlap(let o):
            let tc = settings.timecode
            let lanes = Set(o.flatMap(\.clipIDs).compactMap { timeline.clip($0)?.lane }).map { timeline.laneLabel($0) }.sorted().joined(separator: "·")
            let r = o.first.map { "\(tc($0.range.lowerBound))–\(tc($0.range.upperBound))" } ?? ""
            return "같은 소스의 조각이 같은 시각에 겹칩니다(\(lanes), \(r)\(o.count > 1 ? " 외 \(o.count - 1)곳" : "")). 겹친 곳은 그리지 않고 내보내기를 막습니다."
        }
    }
    /// 소스 바꾸기(클립 조정 패널, 한 단계). project = 패널을 그린 프로젝트 회차, from = 그때 보인 소스(그 사이 실행 취소 등으로 바뀌었으면 늦은 값 — 무시).
    /// 고른 스펙트럼이 아니거나 없어졌거나, 끌기·알림 중이거나, 같은 값이면 아무것도 하지 않는다. 목록에 없는 소스(지워진 계보)는 넣지 않는다 — 다른 소스로 바꾸지도 않는다.
    func setSpectrumSource(_ id: UUID, key: UUID?, from: UUID?, project: Int) {
        guard project == projectSession, gestureBase == nil, alert == nil, selection == id, let sp = timeline.spectrum(id), sp.sourceKey == from else { return }
        guard sp.sourceKey != key else { return }
        if let k = key, timeline.spectrumSource(key: k) == nil { statusMessage = EditError.spectrumUnknownSource.description; return }
        commit({ try $0.settingSpectrumSource(id, key) }, focus: id)
    }

    /// One explicit style Apply. A draft cannot survive selection/project/history changes.
    /// Return feedback without touching history on rejection or an unchanged value.
    func setSpectrumStyle(_ id: UUID, style: SpectrumItemStyle, from original: SpectrumItemStyle,
                          project: Int, selectionRevision: Int, generation draftGeneration: Int) -> String? {
        guard project == projectSession, selectionRevision == spectrumSelectionRevision,
              draftGeneration == generation, selection == id,
              let item = timeline.spectrum(id), item.style == original else {
            return "프로젝트나 선택이 바뀌었습니다. 현재 스펙트럼을 다시 선택해 주세요."
        }
        guard gestureBase == nil, fileCommandsAvailable, !openRequested, openProgress == nil,
              importProgress == nil, !imageImportBusy, !relinkInProgress,
              exportPhase == .idle, !discardConfirmed, !editorClosedByUser else {
            return "현재 작업이나 확인 창을 마친 뒤 적용해 주세요."
        }
        var allowed = original
        allowed.startXMilli = style.startXMilli; allowed.startYMilli = style.startYMilli
        allowed.endXMilli = style.endXMilli; allowed.endYMilli = style.endYMilli
        allowed.maxHeightMilli = style.maxHeightMilli
        allowed.thicknessMilli = style.thicknessMilli; allowed.sides = style.sides; allowed.mode = style.mode
        allowed.red = style.red; allowed.green = style.green; allowed.blue = style.blue
        allowed.outsideRGB = style.outsideRGB
        allowed.hueInterpolationDegrees = style.hueInterpolationDegrees
        allowed.reactionPercent = style.reactionPercent
        allowed.lowHz = style.lowHz; allowed.highHz = style.highHz; allowed.bands = style.bands
        allowed.windowMs = style.windowMs; allowed.offsetMs = style.offsetMs
        allowed.floorDB = style.floorDB   // task 246 (R-54): owner-approved configurable dB floor
        guard style == allowed, style.isValid else { return "스펙트럼의 위치·모양·색상·오디오 분석 값의 범위를 확인해 주세요." }
        guard style != original else { return nil }
        commit({ try $0.settingSpectrumStyle(id, style) }, focus: id)
        return timeline.spectrum(id)?.style == style ? nil : (statusMessage ?? "모양을 적용하지 못했습니다.")
    }

    // Spectrum-only live history session. Updates use the existing current Timeline;
    // finalization records exactly one transition from the original Timeline.
    struct SpectrumLiveSession {
        let id: UUID, project: Int, revision: Int, kind: String, base: Timeline
        var scrubToken: UUID? = nil
        var colorToken: UUID? = nil
    }
    @ObservationIgnored let spectrumColorEditing = SpectrumColorEditing()
    @discardableResult
    func beginSpectrumColorEdit(_ token: UUID, target: SpectrumColorTarget, id: UUID,
                                project: Int, revision: Int, expectedGeneration: Int) -> Bool {
        guard project == projectSession, revision == spectrumSelectionRevision,
              expectedGeneration == generation, selection == id, timeline.spectrum(id) != nil,
              spectrumNumericEditingAvailable else { return false }
        commitInlineEditIfAny(); pauseForEdit()
        guard project == projectSession, revision == spectrumSelectionRevision,
              selection == id, timeline.spectrum(id) != nil, spectrumNumericEditingAvailable else { return false }
        spectrumColorEditing.begin(self, token: token, target: target, id: id)
        return true
    }
    @discardableResult
    func cancelSpectrumColorEdit(_ token: UUID) -> Bool {
        guard spectrumLiveSession?.colorToken == token, let owned = spectrumColorEditing.state,
              owned.token == token else { return false }
        let current = spectrumColorEditing.isCurrent(self, token: token)
        spectrumColorEditing.retire(); spectrumColorEventRevision &+= 1; spectrumLiveSession = nil
        guard current else { return false }
        if timeline != owned.base {
            history.replaceWithoutUndo(owned.base)
            publishSpectrumStylePreview(analysisChanged: false)
        }
        return true
    }
    private struct SpectrumNumericScrub {
        let token: UUID, id: UUID, project: UUID
        let session: Int, revision: Int, property: SpectrumNumericProperty
        let original: SpectrumItemStyle
        var generation: Int
        var last: Timeline
    }
    private var spectrumNumericScrub: SpectrumNumericScrub?
    var spectrumNumericScrubToken: UUID? { spectrumNumericScrub?.token }

    @discardableResult
    func beginSpectrumNumericScrub(_ token: UUID, id: UUID, property: SpectrumNumericProperty,
                                   project: Int, revision: Int, expectedGeneration: Int) -> Bool {
        guard project == projectSession, revision == spectrumSelectionRevision,
              expectedGeneration == generation, selection == id, timeline.spectrum(id) != nil,
              spectrumNumericEditingAvailable else { return false }
        commitInlineEditIfAny()
        pauseForEdit()
        guard project == projectSession, revision == spectrumSelectionRevision,
              selection == id, let item = timeline.spectrum(id), spectrumNumericEditingAvailable else { return false }
        spectrumColorEventRevision &+= 1 // Retire bindings captured by an older ColorPicker session.
        spectrumNumericScrub = SpectrumNumericScrub(token: token, id: id, project: projectID,
            session: project, revision: revision, property: property, original: item.style,
            generation: generation, last: timeline)
        return true
    }
    private var spectrumNumericEditingAvailable: Bool {
        gestureBase == nil && fileCommandsAvailable && !openRequested && openProgress == nil &&
        importProgress == nil && !imageImportBusy && !relinkInProgress && exportPhase == .idle &&
        !discardConfirmed && !editorClosedByUser
    }
    func updateSpectrumNumericScrub(_ token: UUID, value: Int) -> SpectrumNumericScrubUpdate {
        guard var scrub = spectrumNumericScrub, scrub.token == token,
              scrub.project == projectID, scrub.session == projectSession,
              scrub.revision == spectrumSelectionRevision, selection == scrub.id,
              scrub.generation == generation, timeline == scrub.last,
              spectrumNumericEditingAvailable else { return .obsolete }
        guard let style = scrub.property.applying(value, to: scrub.original) else { return .rejected }
        guard updateSpectrumLiveStyle(scrub.id, style: style, project: scrub.session,
            revision: scrub.revision, expectedGeneration: scrub.generation, kind: "numeric-scrub") else { return .obsolete }
        scrub.generation = generation; scrub.last = timeline
        spectrumNumericScrub = scrub
        return .accepted
    }
    func finishSpectrumNumericScrub(_ token: UUID) {
        guard spectrumNumericScrub?.token == token else { return }
        finishSpectrumLiveSession()
    }
    private func finishSpectrumNumericScrubIfAny() {
        if spectrumNumericScrub != nil { finishSpectrumLiveSession() }
    }
    func cancelSpectrumNumericScrub(_ token: UUID) {
        guard let scrub = spectrumNumericScrub, scrub.token == token else { return }
        spectrumNumericScrub = nil
        guard let session = spectrumLiveSession, session.scrubToken == token else { return }
        spectrumLiveSession = nil
        // Only our own still-current model may be rolled back. A retired view never
        // replaces a newer project, selection or external edit with its old Timeline.
        guard scrub.project == projectID, scrub.session == projectSession,
              scrub.revision == spectrumSelectionRevision, selection == scrub.id,
              timeline == scrub.last else { return }
        let analysisChanged = timeline.spectrum(scrub.id)?.style.analysisSettings !=
            session.base.spectrum(scrub.id)?.style.analysisSettings
        history.replaceWithoutUndo(session.base)
        publishSpectrumStylePreview(analysisChanged: analysisChanged)
    }
    var spectrumLiveSession: SpectrumLiveSession?
    private(set) var spectrumColorEventRevision = 0
    @ObservationIgnored var spectrumColorPanelObserver: NSObjectProtocol?
    @ObservationIgnored var spectrumColorFocusObserver: NSObjectProtocol?
    func finishSpectrumLiveSession() {
        spectrumNumericScrub = nil
        let currentColor: Bool
        if let token = spectrumLiveSession?.colorToken { currentColor = spectrumColorEditing.isCurrent(self, token: token) }
        else { currentColor = true }
        spectrumColorEditing.retire()
        guard let session = spectrumLiveSession else { return }
        spectrumLiveSession = nil
        guard session.project == projectSession, currentColor else { return }
        let final = timeline
        history.replaceWithoutUndo(session.base)
        history.apply(final, focus: session.id)
        updateWindowDocumentState()
    }
    @discardableResult
    func updateSpectrumLiveStyle(_ id: UUID, style: SpectrumItemStyle, project: Int,
                                 revision: Int, expectedGeneration: Int, kind: String) -> Bool {
        if kind == "native-color" {
            guard let token = spectrumLiveSession?.colorToken,
                  spectrumColorEditing.isCurrent(self, token: token) else { return false }
        }
        if kind == "numeric-scrub" {
            guard let scrub = spectrumNumericScrub, scrub.id == id, scrub.session == project,
                  scrub.revision == revision, scrub.generation == expectedGeneration else { return false }
        }
        guard project == projectSession, revision == spectrumSelectionRevision,
              expectedGeneration == generation, selection == id, let item = timeline.spectrum(id),
              gestureBase == nil, fileCommandsAvailable, !openRequested, openProgress == nil,
              importProgress == nil, !imageImportBusy, !relinkInProgress,
              exportPhase == .idle, !discardConfirmed, !editorClosedByUser else { return false }
        var allowed = item.style
        allowed.startXMilli = style.startXMilli; allowed.startYMilli = style.startYMilli
        allowed.endXMilli = style.endXMilli; allowed.endYMilli = style.endYMilli
        allowed.maxHeightMilli = style.maxHeightMilli; allowed.thicknessMilli = style.thicknessMilli
        allowed.sides = style.sides; allowed.mode = style.mode
        allowed.red = style.red; allowed.green = style.green; allowed.blue = style.blue
        allowed.outsideRGB = style.outsideRGB
        allowed.hueInterpolationDegrees = style.hueInterpolationDegrees
        allowed.reactionPercent = style.reactionPercent
        allowed.lowHz = style.lowHz; allowed.highHz = style.highHz; allowed.bands = style.bands
        allowed.windowMs = style.windowMs; allowed.offsetMs = style.offsetMs
        allowed.floorDB = style.floorDB   // task 246 (R-54): owner-approved configurable dB floor
        guard style == allowed, style.isValid else { return false }
        if kind != "numeric-scrub" { finishSpectrumNumericScrubIfAny() }
        if let session = spectrumLiveSession, session.kind != kind { finishSpectrumLiveSession() }
        guard style != item.style else { return true }
        guard let changed = try? timeline.settingSpectrumStyle(id, style) else { return false }
        if spectrumLiveSession == nil {
            if kind != "numeric-scrub" { commitInlineEditIfAny(); pauseForEdit() }
            spectrumLiveSession = SpectrumLiveSession(id: id, project: project, revision: revision, kind: kind,
                base: timeline, scrubToken: kind == "numeric-scrub" ? spectrumNumericScrub?.token : nil)
            if kind == "color", spectrumColorPanelObserver == nil {
                spectrumColorPanelObserver = NotificationCenter.default.addObserver(forName: NSColorPanel.willCloseNotification, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { if self?.spectrumLiveSession?.kind == "color" { self?.finishSpectrumLiveSession() } }
                }
                spectrumColorFocusObserver = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: NSColorPanel.shared, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { if self?.spectrumLiveSession?.kind == "color" { self?.finishSpectrumLiveSession() } }
                }
            }
        }
        let analysisChanged = timeline.spectrum(id)?.style.analysisSettings !=
            changed.spectrum(id)?.style.analysisSettings
        history.replaceWithoutUndo(changed)
        publishSpectrumStylePreview(analysisChanged: analysisChanged)
        if kind == "discrete" || kind == "numeric" { finishSpectrumLiveSession() }
        return true
    }

    /// Style-only publication keeps the current player item, seek proof and subtitles.
    /// Geometry-only edits retain the current paused raster. Analysis edits retire
    /// that raster and pending batches before requesting the changed settings.
    private func publishSpectrumStylePreview(analysisChanged: Bool) {
        guard player.currentItem != nil, appliedGeneration == generation else {
            timelineChanged(); return
        }
        // Spectrum style does not change image sources, composition or player item.
        // Carry only an already-current installation proof across this style revision.
        // The live access lease keeps its original deadline and all source/seek guards.
        let imageProof = imagePreviewEligibility(for: player.currentItem, session: projectSession,
                                                generation: generation) == .validatedAtInstallation ? appliedImagePreview : nil
        generation += 1
        appliedGeneration = generation
        if let imageProof {
            appliedImagePreview = AppliedImagePreview(item: imageProof.item, composition: imageProof.composition,
                session: imageProof.session, generation: generation, accessRevision: imageProof.accessRevision)
        }
        updateWindowDocumentState()
        if analysisChanged {
            // Advance the session fence before a new request; update preserves the
            // bounded PCM/band caches, while refresh clears obsolete paused batches.
            spectrumPreview.update(timeline: timeline, media: assets)
            previewHost?.spectrumOverlay.refresh()
        } else if let overlay = previewHost?.spectrumOverlay {
            overlay.refresh(retainingStyleFrame: true)
        } else {
            spectrumPreview.update(timeline: timeline, media: assets)
        }
    }

    // MARK: 복사·붙여넣기(2026-10-11)

    /// 앱 안 클립 클립보드: 복사한 프로젝트 ID, 내용(클립 값), 복사할 때 고른 클립. 시스템 클립보드와 따로다(텍스트 복사·붙여넣기는 그대로).
    /// 프로젝트를 바꾸면(새 프로젝트·열기) 비운다. 다른 프로젝트의 미디어 ID는 쓰지 않는다(붙여넣기 때 이 프로젝트 ID와 미디어로 다시 확인).
    struct ClipClipboard: Equatable { let project: UUID; let content: ClipboardContent; let selected: UUID }
    private(set) var clipClipboard: ClipClipboard?
    var canCopy: Bool { selection.map { timeline.clip($0) != nil || timeline.subtitle($0) != nil } == true && gestureBase == nil }
    var canPaste: Bool { clipClipboard?.project == projectID && gestureBase == nil && openProgress == nil && !openRequested }
    /// 복사(⌘C): 고른 클립과 연결된 짝. 프로젝트를 바꾸지 않고 실행 취소 기록도 없다.
    func copySelection() {
        finishColorSession()   // 열린 모양 조정 세션(효과 켜기 등)을 먼저 넣어 복사본이 보이는 모양을 갖게(2026-10-23 검토)
        if selectedSpectrum != nil { statusMessage = Self.spectrumEditUnsupported; return }   // 스펙트럼 복사는 아직 없다(2B-2)
        guard gestureBase == nil, let id = selection,
              let c = (timeline.subtitle(id) != nil ? try? timeline.copying(subtitle: id) : try? timeline.copying(clip: id)) else { statusMessage = "복사할 클립을 먼저 고르세요."; return }
        clipClipboard = ClipClipboard(project: projectID, content: c, selected: id)
        statusMessage = !c.subtitles.isEmpty ? "자막을 복사했습니다." : (c.all.count > 1 ? "연결된 클립 \(c.all.count)개를 복사했습니다." : "클립을 복사했습니다.")
    }
    /// 붙여넣기(⌘V): 재생 헤드에 복사한 묶음의 가장 이른 시작을 둔다. 한 단계. 붙여 넣은 클립(복사할 때 고른 클립의 복제)을 고른다.
    /// TIMELINE-OVERWRITE-PASTE-01: 원래 레인에 덮어쓰기(겹친 구간만 바꾸고 양쪽 남은 부분은 지킴, 리플·겹침 회피용 새 레인 없음, `Timeline.pastingOverwrite`).
    func pasteAtPlayhead() {
        // 진행 중인 모양 조정·패널 글 입력을 먼저 한 단계로 넣는다(다른 문서 편집과 같은 경계, commit과 같음 — 2026-10-23 전체 검토:
        // 붙여넣기가 열린 조정 세션을 건너뛰어 조정한 모양이 사라지거나 실행 취소 순서가 어긋났다). 글 칸의 붙여넣기는 여기로 오지 않는다(KeyRouting).
        commitInlineEditIfAny()
        guard gestureBase == nil, openProgress == nil, !openRequested else { return }
        guard let cb = clipClipboard, cb.project == projectID else { statusMessage = EditError.clipboardEmpty.description; return }
        cancelPendingPress()
        pauseForEdit()
        do {
            // TIMELINE-OVERWRITE-PASTE-01 (owner-approved): same-lane overwrite at the playhead, one undo step.
            let r = try timeline.pastingOverwrite(cb.content, at: playhead, newLaneName: newLaneName)
            let focus = r.ids[cb.selected]
            history.apply(r.timeline, focus: focus)
            selection = focus
            linkCandidate = nil
            statusMessage = r.replacedItems > 0 ? "겹친 구간을 덮어써 붙여 넣었습니다(기존 항목 \(r.replacedItems)개 조정)."
                : (r.createdLanes.isEmpty ? nil : "해당 종류의 레인이 없어 새 레인 \(r.createdLanes.count)개에 붙여 넣었습니다.")
            timelineChanged()
        } catch let e as EditError {
            statusMessage = e.description
        } catch { statusMessage = error.localizedDescription }
    }
    /// 메뉴 "복사하기"·"붙여넣기": 편집기에 초점이 있으면 클립, 텍스트 입력·다른 창이면 응답자 체인(표준 텍스트 복사·붙여넣기)
    func menuCopy() {
        if KeyRouting.menuTargetsEditor(self) { if canCopy { copySelection() } else { NSSound.beep(); if selectedSpectrum != nil { statusMessage = Self.spectrumEditUnsupported } } }
        else { NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: nil) }
    }
    /// 텍스트 전용 편집 메뉴(CP-07): 편집기 초점이면 경고음, 아니면 응답자 체인의 표준 동작
    func menuTextOnly(_ action: Selector) {
        if KeyRouting.menuTargetsEditor(self) { NSSound.beep() } else { NSApp.sendAction(action, to: nil, from: nil) }
    }
    /// 편집 > 삭제(CP-07): 편집기 초점이면 고른 클립·자막 삭제(빈틈 남김), 아니면 표준 텍스트 삭제
    func menuDelete() {
        if KeyRouting.menuTargetsEditor(self) { if selection != nil, gestureBase == nil { deleteSelection(ripple: false) } else { NSSound.beep() } }
        else { NSApp.sendAction(#selector(NSText.delete(_:)), to: nil, from: nil) }
    }
    func menuPaste() {
        if KeyRouting.menuTargetsEditor(self) { if canPaste { pasteAtPlayhead() } else { NSSound.beep(); if clipClipboard == nil { statusMessage = EditError.clipboardEmpty.description } } }
        else { NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil) }
    }
    // MARK: 편집 도구(2026-10-11, D-030): 선택(V)·자르기(C)

    /// 타임라인 편집 도구. 앱을 열 때 선택 도구이고, 새 프로젝트·열기에서도 그대로이며 프로젝트 파일에 저장하지 않는다.
    /// 텍스트(T, 2026-10-22): 자막 레인을 눌러 자막을 만들거나 기존 자막을 골라 글을 고친다. T를 누르는 것만으로는 아무것도 만들지 않는다.
    enum EditTool: Equatable { case selection, cut, text }
    private(set) var tool: EditTool = .selection
    /// 프리뷰 위 글 편집(2026-10-22, §44): 문서 밖 상태. 편집 중인 기존 자막은 프리뷰 그림에서 숨긴다(편집 칸과 겹쳐 두 번 보이지 않게).
    var inlineEdit: InlineSubtitleEdit? { didSet { previewHost?.editingSubtitle = inlineEdit?.existingID } }
    /// 색 조정 세션(문서 밖, 정보 패널·프리뷰가 보임). SubtitleUI.swift colorEditChange·finishColorSession(D-039).
    struct ColorEditSession: Equatable { let id: UUID; let project: Int; let initial: SubtitleStyle; var current: SubtitleStyle }
    var colorSession: ColorEditSession?
    @ObservationIgnored var colorPanelObserver: NSObjectProtocol?
    /// 정보 패널 글 칸이 편집 중이면 그 칸의 확정(commitInlineEditIfAny가 부름). 프로젝트 교체 때는 버린다.
    @ObservationIgnored var panelTextCommit: (() -> Void)?
    /// 자체 검사 전용(§45.3 측정): true면 이전 동작을 재현한다 — 프리뷰 자막 끌기가 이벤트마다 문서(관찰되는 타임라인)를 바꾸고,
    /// 모양 칸이 자막 전체(시각 포함)에 의존한다. Release에서는 늘 false.
    #if DEBUG
    @ObservationIgnored var legacySubtitleUIForTest = false
    #endif
    #if DEBUG
    /// 자체 검사 전용: 자막 끌기가 끌기 기록(관찰되는 타임라인)을 바꾼 수
    @ObservationIgnored var subtitleGestureUpdatesForTest = 0
    #endif
    @ObservationIgnored var inlineSerial = 0
    @ObservationIgnored var inlineFinishing = false
    /// 프리뷰 편집 칸이 등록하는 끝내기(true = 확정). 칸이 글자(조합 중 글자 포함)를 읽어 finishInlineEdit을 부른다.
    @ObservationIgnored var inlineEditorFinish: ((Bool) -> Void)?
    /// 도구 바꾸기(키·툴바·메뉴 모두 이 길). 끌기 중이면 바꾸지 않는다. 재생·재생 헤드·선택·타임라인·기록·저장 상태는 그대로다.
    @discardableResult func setTool(_ t: EditTool) -> Bool {
        if t != tool { commitInlineEditIfAny() }   // 도구를 바꾸면 글 편집 확정(§44)
        guard gestureBase == nil else { return false }
        if tool != t { tool = t }
        return true
    }
    /// 자르기 도구 판정(안내선과 실제 자르기가 같은 판정을 쓴다): 기존 분할 규칙(연결된 짝도 같은 원본 위치)으로 자를 수 있는가
    enum CutCheck: Equatable { case valid, rejected, linkedOutside }
    func cutCheck(_ id: UUID, atFrame f: Int) -> CutCheck {
        if timeline.subtitle(id) != nil { return (try? timeline.splittingSubtitle(id, atFrame: f)) != nil ? .valid : .rejected }
        do { _ = try timeline.splitting(clip: id, atFrame: f); return .valid }
        catch EditError.linkedSplitOutside { return .linkedOutside }
        catch { return .rejected }
    }
    /// 자르기 도구로 클립을 누름: 재생을 멈추고 누른 클립(과 연결된 짝)을 그 프레임에서 한 번 자른다(기존 commit·분할 경로, 한 단계,
    /// 오른쪽 조각 선택, 재생 헤드 그대로). 경계·클립 밖은 조용히 무시하고, 짝이 그 위치를 덮지 않으면 상태 줄에 이유만 보인다.
    /// 거부되면 타임라인·선택·기록·저장 상태가 그대로다. 끌기 중에는 아무것도 하지 않는다(commit에 닿기 전 국소 보호).
    func cutClip(_ id: UUID, atFrame f: Int) {
        guard gestureBase == nil, timeline.clip(id) != nil || timeline.subtitle(id) != nil else { return }
        pauseForEdit()
        switch cutCheck(id, atFrame: f) {
        case .valid:
            let right = UUID()
            if timeline.subtitle(id) != nil { commit({ try $0.splittingSubtitle(id, atFrame: f, newIDs: (UUID(), right)) }, focus: right); return }
            commit({ try $0.splitting(clip: id, atFrame: f, newIDs: (UUID(), right)) }, focus: right)
        case .linkedOutside:
            statusMessage = EditError.linkedSplitOutside.description
        case .rejected:
            break
        }
    }

    /// 레인 추가: 경계에서 바깥쪽 끝(영상은 맨 위 새 Vn, 오디오는 맨 아래 새 An)
    func addLane(_ kind: LaneKind) {
        let id = UUID()
        commitLane({ try $0.addingLane(kind, name: newLaneName(kind), id: id, outward: true) }, select: id)
    }
    /// 영상·소리 레인 쌍 추가(한 단계): 새 영상 레인은 맨 위, 새 오디오 레인은 맨 아래
    func addLanePair() {
        let v = UUID(), a = UUID()
        commitLane({ try $0.addingLane(.video, name: newLaneName(.video), id: v, outward: true)
                          .addingLane(.audio, name: newLaneName(.audio), id: a, outward: true) }, select: v)
    }
    /// 레인 순서(같은 종류 안에서 한 칸). 영상 레인 순서는 겹친 영상 중 무엇이 보이는지를 바꾼다.
    func moveLane(_ id: UUID, by step: Int) { commitLane({ try $0.movingLane(id, by: step) }) }
    func canMoveLane(_ id: UUID, by step: Int) -> Bool {
        guard let i = timeline.lanes.firstIndex(where: { $0.id == id }) else { return false }
        let j = i + step
        return timeline.lanes.indices.contains(j) && timeline.lanes[j].kind == timeline.lanes[i].kind
    }
    /// 스펙트럼 레인은 내용과 함께 확인 없이 한 단계로 삭제한다(SP-7A-01 소유자 결정).
    /// 다른 종류는 기존 정책대로 내용이 있으면 확인하며, 마지막 영상·오디오 레인은 지우지 않는다.
    func requestRemoveLane(_ id: UUID) {
        guard let lane = timeline.laneInfo(id), gestureBase == nil else { return }
        guard canRemoveLane(lane) else {   // 자막·스펙트럼 레인은 0개여도 된다
            statusMessage = EditError.lastLane.description
            return
        }
        if lane.kind == .spectrum { commitLane({ try $0.removingLane(id) }); return }
        let ids = Self.laneContentIDs(timeline, id)
        let n = ids.count
        guard n > 0 else { commitLane({ try $0.removingLane(id) }); return }
        let request = LaneRemovalRequest(session: projectSession, lane: id, kind: lane.kind, clipIDs: ids)
        let linked = timeline.clips(inLane: id).filter { $0.link != nil }.count
        var msg = "‘\(lane.name)’ 레인과 그 안의 \(lane.kind == .subtitle ? "자막" : "클립") \(n)개를 지웁니다."
        if linked > 0 { msg += " 다른 레인에 있는 연결된 짝 \(linked)개는 지우지 않고 연결만 해제합니다." }
        msg += "\n\n실행 취소(⌘Z)로 되돌릴 수 있습니다. 원본 파일은 그대로입니다."
        presentAlert(AlertInfo(title: "레인을 삭제할까요?", message: msg, buttons: ["레인 삭제", "취소"], destructiveIndex: 0, cancelIndex: 1,
                               onButton: { [weak self] i in if i == 0 { self?.confirmRemoveLane(request) } }))
    }
    /// 레인 삭제 확인이 묶인 대상(CP-02): 확인을 띄운 프로젝트 회차, 레인, 그 종류, 확인 문구에 센 클립들
    struct LaneRemovalRequest: Equatable { let session: Int; let lane: UUID; let kind: LaneKind; let clipIDs: Set<UUID> }
    /// 레인의 내용(클립 또는 자막) ID
    static func laneContentIDs(_ t: Timeline, _ lane: UUID) -> Set<UUID> {
        Set(t.clips(inLane: lane).map(\.id) + t.subtitles(inLane: lane).map(\.id) + t.spectra(inLane: lane).map(\.id))
    }
    /// "레인 삭제"를 누른 때: 확인을 띄운 뒤 프로젝트가 바뀌었거나(같은 파일을 다시 연 경우 포함), 레인이 없어졌거나, 그 안의 클립이 확인 문구와
    /// 달라졌거나, 그 종류의 마지막 레인이 되었으면 아무것도 지우지 않는다(기록·저장 상태 그대로, 상태 문구만). 삭제했으면 true.
    @discardableResult
    func confirmRemoveLane(_ r: LaneRemovalRequest) -> Bool {
        guard r.session == projectSession, gestureBase == nil, let lane = timeline.laneInfo(r.lane), lane.kind == r.kind,
              Self.laneContentIDs(timeline, r.lane) == r.clipIDs, canRemoveLane(lane) else {
            statusMessage = "확인한 뒤 프로젝트나 레인이 바뀌어 레인을 지우지 않았습니다."
            Self.trace.info("lane removal confirmation ignored (stale) sameSession=\(r.session == self.projectSession, privacy: .public)")
            return false
        }
        commitLane({ try $0.removingLane(r.lane) })
        return true
    }
    func setLaneMuted(_ id: UUID, _ muted: Bool) { commitLane({ try $0.settingLaneAudio(id, muted: muted) }) }
    /// 음량(0–100%). 슬라이더는 놓을 때 한 번 부른다(한 단계).
    func setLaneVolume(_ id: UUID, _ percent: Int) { commitLane({ try $0.settingLaneAudio(id, volumePercent: max(0, min(100, percent))) }) }

    // MARK: 소리 클립 음량·음소거·페이드(2026-10-11)

    /// 고른 클립의 소리 대상: 소리 클립이면 그 클립, 영상 클립이면 연결된 소리 클립(없으면 nil)
    var audioTargetClip: Clip? { selection.flatMap { timeline.audioTarget(of: $0) }.flatMap { timeline.clip($0) } }
    /// 소리 클립 설정(한 단계). 다른 클립·레인은 그대로다. 페이드는 프레임(1/30 s), 다른 쪽 페이드와 겹치지 않게 줄인다.
    func setClipAudio(_ id: UUID, volumePercent: Int? = nil, muted: Bool? = nil, fadeInFrames: Int? = nil, fadeOutFrames: Int? = nil) {
        guard gestureBase == nil else { return }
        let before = timeline
        let kept = commit({ try $0.settingClipAudio(clip: id, volumePercent: volumePercent.map { max(0, min(100, $0)) }, muted: muted,
                                         fadeInFrames: fadeInFrames.map { max(0, $0) }, fadeOutFrames: fadeOutFrames.map { max(0, $0) }) },
               focus: selection ?? id, rebuild: false)
        if timeline != before, !kept { timelineChanged() }
    }
    enum FadeEdge { case fadeIn, fadeOut }
    /// 타임라인 페이드 손잡이 끌기 중(beginGesture → updateFade… → commitGesture 한 단계, Esc는 cancelGesture).
    /// frames는 손잡이 위치에서 잰 페이드 길이(반올림한 프레임)이고 다른 쪽 페이드와 겹치지 않게 줄인다. 선택은 바꾸지 않는다.
    func updateFade(_ id: UUID, edge: FadeEdge, frames: Int) {
        guard let base = gestureBase, let t = try? base.settingClipAudio(clip: id, fadeInFrames: edge == .fadeIn ? max(0, frames) : nil,
                                                                       fadeOutFrames: edge == .fadeOut ? max(0, frames) : nil) else { return }
        history.updateGesture(t, focus: selection ?? id)
    }
    /// 페이드 손잡이 끌기 시작(선택은 그대로: 영상 클립을 골랐으면 연결된 소리의 페이드를 바꾼다)
    func beginFadeGesture() {
        commitInlineEditIfAny()   // 프리뷰 위 글 편집을 먼저 확정(§44)
        interruptGesture()   // D-031
        pauseForEdit()
        previewHost?.spectrumOverlay.invalidate()
        history.beginGesture()
        gestureBase = timeline
        #if DEBUG
        gestureSerialForDebug += 1; traceGestureDebug("begin kind=fade")
        #endif
    }

    /// 끌어 놓기(A-014, 2026-10-11 갱신): 미디어를 고른 레인의 놓은 시각(frame)에 놓는다(한 단계, 리플·끼워 넣기 없음, 겹치면 거부).
    /// - 영상 레인에 영상 파일: 그 레인에. 연결된 소리는 같은 번호의 오디오 레인(V2 → A2)이 그 구간에서 비었으면 거기, 아니면 경계에서 가까운
    ///   빈 오디오 레인, 없으면 파일 이름의 새 오디오 레인(맨 아래)에.
    /// - 오디오 레인에 소리 파일: 그 레인에.
    /// - 레인 아래 빈 곳(lane nil): 파일 이름의 새 레인을 바깥쪽에 만든다. 소리가 있는 영상은 새 영상 레인(맨 위)과 새 오디오 레인(맨 아래)
    ///   쌍, 소리 없는 영상은 영상 레인만, 소리 파일은 오디오 레인만.
    func placeMedia(_ mediaID: UUID, atFrame f: Int, lane: UUID?) {
        guard let ref = timeline.media.first(where: { $0.id == mediaID }), let n = timeline.mediaFrames[mediaID] else { return }
        let name = (ref.name as NSString).deletingPathExtension.trimmingCharacters(in: .whitespaces).isEmpty ? newLaneName(ref.hasVideo ? .video : .audio)
            : (ref.name as NSString).deletingPathExtension
        let start = max(0, f)
        let kind = lane.flatMap { timeline.laneInfo($0)?.kind }
        if ref.hasVideo {
            if kind == .audio { statusMessage = "영상 파일은 영상 레인에 놓으세요. 소리는 연결된 클립으로 오디오 레인에 함께 들어갑니다."; return }
            let cid = UUID()
            commit({ t in
                var t = t
                var vl = lane, al: UUID? = nil
                if vl == nil {
                    let id = UUID(); t = try t.addingLane(.video, name: name, id: id, outward: true); vl = id
                    if ref.hasAudio { let a = UUID(); t = try t.addingLane(.audio, name: name, id: a, outward: true); al = a }
                } else if ref.hasAudio, let v = vl {
                    al = Self.freeAudioLane(t, pairedWith: v, range: start..<(start + n))
                    if al == nil { let id = UUID(); t = try t.addingLane(.audio, name: name, id: id, outward: true); al = id }
                }
                return try t.placing(media: mediaID, at: start, videoLane: vl, audioLane: al, clipID: cid)
            }, focus: cid)
        } else {
            if kind == .video { statusMessage = "소리 파일은 오디오 레인에 놓거나, 레인 아래 빈 곳에 놓아 새 오디오 레인을 만드세요."; return }
            let cid = UUID()
            commit({ t in
                var t = t
                var al = lane
                if al == nil { let id = UUID(); t = try t.addingLane(.audio, name: name, id: id, outward: true); al = id }
                return try t.placing(media: mediaID, at: start, videoLane: nil, audioLane: al, clipID: cid)
            }, focus: cid)
        }
    }
    /// 연결된 소리를 놓을 오디오 레인: 같은 번호의 짝 레인이 그 구간에서 비었으면 그 레인, 아니면 경계에서 가까운 빈 오디오 레인
    static func freeAudioLane(_ t: Timeline, pairedWith v: UUID, range r: Range<Int>) -> UUID? {
        let free: (Lane) -> Bool = { l in !t.clips(inLane: l.id).contains { $0.start < r.upperBound && r.lowerBound < $0.end } }
        if let p = t.pairedLane(of: v), p.kind == .audio, free(p) { return p.id }
        return t.lanesFromBoundary(.audio).first(where: free)?.id
    }

    /// 선택한 클립(과 연결된 짝)을 다른 레인으로(정보 패널). 위치는 그대로, 겹치면 아무것도 옮기지 않는다(한 단계).
    func relocateSelection(lane: UUID?, partnerLane: UUID?) {
        guard let id = selection, gestureBase == nil else { return }
        commit({ try $0.relocating(clip: id, lane: lane, partnerLane: partnerLane) }, focus: id)
    }

    // MARK: 영상 크기·위치(A-015)

    /// 프리뷰에서 편집할 영상 클립: 선택한 영상 클립(소리 클립을 골랐으면 연결된 영상)이 재생 헤드 위치에 있을 때만.
    var overlayTarget: (clip: Clip, asset: MediaAsset)? {
        guard let sel = selection, let c0 = timeline.clip(sel) else { return nil }
        let c = timeline.lane(of: sel) == .video ? c0 : timeline.partner(of: sel)
        guard let c, timeline.lane(of: c.id) == .video, playhead >= c.start, playhead < c.end, missingMedia[c.mediaID] == nil,
              let a = mediaByID[c.mediaID] else { return nil }
        return (c, a)
    }
    /// 선택한 클립의 영상(정보 패널): 재생 헤드와 무관
    var transformClip: Clip? {
        guard let sel = selection else { return nil }
        if timeline.lane(of: sel) == .video { return timeline.clip(sel) }
        return timeline.partner(of: sel).flatMap { timeline.lane(of: $0.id) == .video ? $0 : nil }
    }
    /// 정보 패널 입력·초기화(한 단계). 범위 밖 값은 범위 안으로 맞춘다.
    /// 프리뷰는 새 상태의 정지 화면(InteractivePreview)을 먼저 띄운 뒤 다시 만들고, 새 항목이 표시될 준비가 되면 정지 화면을 내린다(깜박임 없음).
    func setTransform(_ id: UUID, _ t: ClipTransform?) {
        guard gestureBase == nil, let c = timeline.clip(id), c.transform != t?.clamped.normalized else { return }
        let before = timeline
        let kept = commit({ try $0.settingTransform(clip: id, t?.clamped) }, focus: selection ?? id, rebuild: false)
        guard timeline != before, !kept else { return }
        if !stillRebuild(from: before) { timelineChanged() }
    }

    // MARK: 프리뷰 끌기의 정지 화면(2026-10-11 깜박임 수정)
    //
    // 원인(코드와 자체 검사로 확인): 끌기 중 마우스가 움직일 때마다 composition을 다시 만들고 AVPlayer 항목을 바꿨다
    // (replaceCurrentItem). 새 항목의 첫 프레임이 준비될 때까지 AVPlayerLayer가 비어 검정이 보였다.
    // 수정: 끌기 중에는 항목을 바꾸지 않고, 재생 헤드 시각의 원본 프레임을 한 번 디코딩해 둔 뒤 같은 쌓음·변형 해석
    // (CompositionPlanner.layeredSegments·layerTransform)으로 겹친 화면을 그려 프리뷰 위 정지 화면 층에 보인다.
    // 놓으면 최종 상태로 한 번 다시 만들고, 새 항목이 표시될 준비가 된 뒤에 정지 화면을 내린다. Esc는 정지 화면만 내린다
    // (항목은 끌기 전 상태 그대로다).

    let interactive = InteractivePreview()
    /// 프리뷰 화면 호스트(PlayerNSView, 약한 참조). 정지 화면 표시·해제를 맡는다.
    @ObservationIgnored weak var previewHost: PlayerNSView? {
        didSet {
            guard oldValue !== previewHost else { return }
            spectrumPreview.playback.stop()
            oldValue?.spectrumOverlay.detach()
            previewHost?.spectrumOverlay.attach(self)
        }
    }
    /// 정지 화면을 내릴 세대(이 세대 이상의 재구성이 적용되고 표시 준비가 되면 내린다)
    @ObservationIgnored private var stillReleaseGeneration: Int?
    #if DEBUG
    /// 자체 검사 전용: 이전(깜박이는) 경로 — 끌기 중 마우스 이동마다 다시 만든다. 원인 재현에만 쓴다.
    @ObservationIgnored var legacyTransformPreviewForTest = false
    @ObservationIgnored private var pendingPreviewRebuild = false
    /// 자체 검사 전용: 프리뷰 항목 교체 수
    private(set) var itemReplacements = 0
    #endif

    /// 정지 화면 경로를 쓸 수 있으면 시작한다(재생 헤드 아래 영상 원본 프레임을 미리 디코딩)
    private func beginStill(_ base: Timeline) {
        if Self.imageImportEnabled && InternalImagePreview.containsImages(base) { return }
        guard supportedProductionTimeline(ProductionContent(base)) != nil else { return }
        interactive.onItems = { [weak self] items in
            #if DEBUG
            EditTrace.record("cover.decodeComplete", detail: "items=\(items.count) playhead=\(self?.playhead ?? -1)")
            #endif
            guard let self else { return }
            // task 237 (S3b): an edit cover is activated only while it still owns the latest state; an obsolete result is never shown
            if var c = self.pendingCover {
                if let why = self.coverObsolescence(c) {
                    c.rejected = why; self.pendingCover = c
                    #if DEBUG
                    self.coverRejectionsForTest += 1
                    EditTrace.record("cover.reject", request: c.request, detail: "reason=\(why) frame=\(c.frame) playhead=\(c.playhead)->\(self.playhead) gen=\(c.generation)->\(self.generation) seekToken=\(c.seekToken)->\(self.seekToken) request=\(c.request)/\(self.stillRequest) original=\(c.original)")
                    #endif
                    return
                }
                c.activated = true; self.pendingCover = c
                #if DEBUG
                EditTrace.record("cover.activate", request: c.request, detail: "frame=\(c.frame) playhead=\(self.playhead) seekToken=\(c.seekToken) gen=\(c.generation) original=\(c.original) regenerations=\(c.regenerations) layers=\(items.count)")
                #endif
            }
            self.previewHost?.showStage(items)
            #if DEBUG
            if let (id, _) = self.liveTransform ?? self.selection.map({ ($0, ClipTransform.identity) }),
               let t = self.interactive.lastTimeline?.clip(id)?.effectiveTransform {
                PerfProbe.shared.didShow(.init(scale: t.scale, x: t.x, y: t.y))
            }
            #endif
        }
        interactive.begin(base.excludingMedia(missingUsedMedia), frame: min(playhead, max(0, base.durationFrames - 1)), media: mediaByID, settings: settings)
    }
    /// 변형만 바뀐 편집: 새 상태의 정지 화면을 띄우고 그 뒤에 다시 만든다(정지 화면이 뜨기 전에는 항목을 바꾸지 않는다). 할 수 없으면 false.
    private func stillRebuild(from before: Timeline) -> Bool {
        if Self.imageImportEnabled && InternalImagePreview.containsImages(timeline) { return false }
        guard previewHost != nil, player.currentItem != nil else { return false }
        #if DEBUG
        EditTrace.record("cover.begin", detail: "playhead=\(playhead) pendingRelease=\(stillReleaseGeneration.map(String.init) ?? "nil")")
        #endif
        // task 237: the request id advances BEFORE begin. begin finishes a waiting request synchronously (done(false)); that superseded
        // request's callback must see itself as not current (its rebuild would only be invalidated again below).
        stillRequest += 1
        let request = stillRequest
        beginStill(before)
        #if DEBUG
        EditTrace.record("cover.decodeBegin", detail: "active=\(interactive.isActive) token=\(interactive.token) frame=\(min(playhead, max(0, before.durationFrames - 1)))")
        #endif
        let target = timeline
        #if DEBUG
        generationReasonForTrace = "stillRebuild.invalidate"
        #endif
        generation += 1   // 진행 중인 재구성 결과는 버린다(새 상태로 다시 만든다)
        #if DEBUG
        EditTrace.record("cover.request", request: request)
        #endif
        pendingCover = CoverRequest(request: request, original: request, playhead: playhead, frame: min(playhead, max(0, before.durationFrames - 1)),
                                    generation: generation, seekToken: seekToken, session: projectSession, regenerations: 0)
        requestCover(target, request)
        return true
    }
    /// 정지 화면 요청과 그 완료 처리(task 237: stillRebuild와 다시 만들기가 같이 쓴다)
    private func requestCover(_ target: Timeline, _ request: Int) {
        interactive.request(target.excludingMedia(missingUsedMedia)) { [weak self] shown in
            // 더 새 정지 화면 요청이 있으면 그쪽이 다시 만든다. 그 밖에는 그사이 타임라인이 바뀌었어도(예: 가져오기 반영) 지금 상태로 다시 만들고
            // 정지 화면을 내린다(generation을 이미 올려 진행 중 재구성을 버렸으므로 건너뛰면 프리뷰가 옛 항목·정지 화면에 남았다, 2026-10-11 리뷰).
            #if DEBUG
            let c = self?.pendingCover?.request == request ? self?.pendingCover : nil
            EditTrace.record("cover.callback", request: request, detail: "shown=\(shown) current=\(self?.stillRequest ?? -1) timelineChanged=\(self.map { $0.timeline != target } ?? false) activated=\(c.map { "\($0.activated)" } ?? "n/a") rejected=\(c?.rejected ?? "nil")")
            #endif
            self?.coverRequestFinished(request, target: target, shown: shown)
        }
    }
    private func coverRequestFinished(_ request: Int, target: Timeline, shown: Bool) {
        guard request == stillRequest else { return }
        let cover = pendingCover?.request == request ? pendingCover : nil
        pendingCover = nil
        if let c = cover, let why = c.rejected {
            // task 237: the decoded cover was obsolete and was not shown. Regenerate for the latest state at most once per original edit request;
            // beyond that (or when a cover cannot be valid: playing, gesture, other project) withdraw it and rebuild as before (exposure possible).
            if c.regenerations < Self.coverRegenerationLimit, coverRegenerable(why) { regenerateCover(from: c, reason: why); return }
            #if DEBUG
            coverFallbacksForTest += 1
            EditTrace.record("cover.fallback", request: request, detail: "reason=\(why) regenerations=\(c.regenerations) limit=\(Self.coverRegenerationLimit) original=\(c.original) exposure=possible")
            #endif
        }
        let activated = cover.map(\.activated) ?? shown
        if activated || timeline != target { stillReleaseGeneration = generation + 1; armCoverDeadline() }
        // task 244: the deadline above is armed once per stage epoch; a regenerated cover shown on the still visible stage keeps the first deadline
        releasedCover = nil
        if var c = cover, c.activated, let r = stillReleaseGeneration { c.retarget = nil; c.releaseTarget = r; releasedCover = c }
        #if DEBUG
        EditTrace.record("cover.releaseTarget", g: stillReleaseGeneration, request: request)
        #endif
        timelineChanged()
    }

    // MARK: 편집 덮개 요청의 소유(task 237, 2026-12-07 소유자 승인: S3b Option B)
    //
    // T235 S3b: 덮개 디코드 중 다른 프레임으로 탐색하면 seek(to:)는 해제 대기(stillReleaseGeneration)만 보고 덮개를 두었고, 디코드 완료는
    // InteractivePreview 회차만 확인해 이전 프레임(90)의 덮개를 탐색 뒤에 띄웠다. 이제 stillRebuild의 덮개 요청은 요청 번호·프로젝트 회차·
    // 세대(그 뒤 타임라인 변경 없음)·탐색 번호·재생 헤드를 함께 기록하고, 디코드가 끝나 무대에 올리기 직전에 정수 비교로 다시 확인한다.
    // 하나라도 바뀌었으면 그 결과를 띄우지 않는다. 원래 편집 요청마다 한 번만 최신 상태로 다시 만들고(탐색 프레임 변경은 탐색 시점에 바로),
    // 그다음은 덮개 없이 기존처럼 재구성한다(기록 "cover.fallback", 노출 가능). 끌기 덮개는 이 기록이 없다(gestureBase 경로 그대로).

    private struct CoverRequest {
        let request: Int, original: Int, playhead: Int, frame: Int, generation: Int, seekToken: Int, session: Int
        var regenerations: Int
        var activated = false
        var rejected: String?
        /// task 240: token of the one deferred retarget scheduled for this request (nil = none). Seeks before it runs only move the playhead.
        var retarget: Int?
        /// task 244: for an activated cover waiting for release, the release target its callback set (ownership of that wait)
        var releaseTarget: Int?
    }
    /// 디코드 중이거나 띄운 직후(콜백 전)인 편집 덮개 요청. 콜백·dropStill에서 지운다.
    @ObservationIgnored private var pendingCover: CoverRequest?
    /// task 244 (S3): the activated edit cover now on the stage waiting for release (set by its callback; cleared at release, drop, a Transform
    /// release target and when regenerated). Its request, project session and release target must still match before a seek may regenerate it.
    @ObservationIgnored private var releasedCover: CoverRequest?
    /// 원래 편집 요청마다 덮개를 다시 만드는 최대 횟수(소유자 승인 1회, task 244 소유자 승인 2회). 같은 차례 탐색은 합쳐져 한 번만 쓴다.
    static let coverRegenerationLimit = 2
    /// 덮개가 지금 상태의 것이 아니게 된 이유(nil이면 아직 유효). 정수 식별자만 비교한다(타임라인 비교 없음).
    private func coverObsolescence(_ c: CoverRequest) -> String? {
        if c.request != stillRequest { return "request" }
        if c.session != projectSession { return "project" }
        if c.generation != generation { return "timeline" }
        if c.seekToken != seekToken || c.playhead != playhead { return "seek" }
        if isPlaying { return "playing" }
        if gestureBase != nil { return "gesture" }
        return nil
    }
    private func coverRegenerable(_ why: String) -> Bool {
        (why == "seek" || why == "timeline") && gestureBase == nil && !isPlaying && previewHost != nil && player.currentItem != nil
    }
    /// 최신 재생 헤드·타임라인으로 덮개를 다시 만든다. 진행 중 재구성은 stillRebuild처럼 버린다(덮개 없이 항목을 바꾸지 않게).
    private func regenerateCover(from c: CoverRequest, reason: String) {
        stillRequest += 1   // begin보다 먼저: begin이 동기로 끝내는 이전 요청의 콜백은 현재가 아니다
        let request = stillRequest, target = timeline
        #if DEBUG
        coverRegenerationsForTest += 1
        EditTrace.record("cover.regenerate", request: request, detail: "reason=\(reason) original=\(c.original) replaced=\(c.request) fromFrame=\(c.frame) toPlayhead=\(playhead) count=\(c.regenerations + 1)")
        #endif
        beginStill(target)
        #if DEBUG
        EditTrace.record("cover.decodeBegin", detail: "active=\(interactive.isActive) token=\(interactive.token) frame=\(min(playhead, max(0, target.durationFrames - 1))) regenerated=true")
        generationReasonForTrace = "coverRegenerate.invalidate"
        #endif
        generation += 1
        pendingCover = CoverRequest(request: request, original: c.original, playhead: playhead, frame: min(playhead, max(0, target.durationFrames - 1)),
                                    generation: generation, seekToken: seekToken, session: projectSession, regenerations: c.regenerations + 1)
        #if DEBUG
        EditTrace.record("cover.request", request: request)
        #endif
        requestCover(target, request)
    }
    // MARK: 같은 차례 탐색 합치기(task 240, 2026-12-07 소유자 승인: §0.67 Option 1(a))
    //
    // T238 S3c: 디코드 중 같은 main-actor 차례에 탐색 두 번(80→210→260)이 오면 첫 탐색이 바로 다시 만들기(상한 1)를 써 버리고, 둘째는
    // fallback(덮개 없는 교체, blank 7/2)으로 갔다. 이제 다시 만들 수 있는 첫 탐색은 다시 만들기를 바로 하지 않고 main queue에 정확히 하나의
    // 재목표 작업을 예약한다(번호 retarget). 경계: 그 블록이 실행되기 전의 탐색은 모두 재생 헤드만 바꾸고 같은 예약에 합쳐진다. main queue는
    // 직렬 FIFO이고 블록은 지금 실행 중인 main-thread 작업이 끝난 뒤에만 실행되므로, 같은 차례의 연속 호출은 항상 합쳐진다. 그 밖의 순서
    // (다른 main-actor 작업과의 앞뒤)에는 기대지 않는다: 예약 실행 때 요청 번호·재목표 번호·프로젝트 회차·활성화·거부를 다시 확인하고,
    // 하나라도 다르면 아무것도 하지 않는다. 디코드가 먼저 끝나면 기존 경로(거부 → 다시 만들기 1회)가 최신 재생 헤드로 처리하고 예약은 버려진다.
    // 상한(원래 요청마다 다시 만들기 1회)·그 뒤 fallback·다른 차례 탐색 동작은 그대로다. 시간 간격·대기열·새 시간 정책은 없다.

    /// 탐색이 디코드 중인 편집 덮개를 따라간다(seek(to:)에서 재생 헤드를 바꾼 직후). 같은 프레임이면 탐색 번호만 다시 묶는다.
    private func coverFollowSeek() {
        guard var c = pendingCover, !c.activated, c.rejected == nil, gestureBase == nil else { return }
        if c.retarget != nil {   // task 240: already scheduled for this request; the playhead is updated and the target is read when it runs
            #if DEBUG
            EditTrace.record("cover.coalesce", request: c.request, detail: "retarget=\(c.retarget.map(String.init) ?? "nil") toPlayhead=\(playhead) seekToken=\(seekToken)")
            #endif
            return
        }
        if c.playhead != playhead, c.regenerations < Self.coverRegenerationLimit, coverRegenerable("seek") {
            coverRetargetToken &+= 1
            let tok = coverRetargetToken
            c.retarget = tok; pendingCover = c
            #if DEBUG
            EditTrace.record("cover.retargetScheduled", request: c.request, detail: "retarget=\(tok) fromFrame=\(c.frame) toPlayhead=\(playhead) seekToken=\(seekToken) original=\(c.original)")
            #endif
            DispatchQueue.main.async { [weak self] in self?.applyCoverRetarget(tok) }
            return
        }
        followSeekNow(c)
    }
    /// task 240: the single deferred retarget. Runs only while the same request still owns the pending cover; otherwise nothing.
    private func applyCoverRetarget(_ tok: Int) {
        guard var c = pendingCover, c.retarget == tok, c.request == stillRequest, c.session == projectSession, !c.activated, c.rejected == nil else {
            #if DEBUG
            EditTrace.record("cover.retargetDiscard", request: pendingCover?.request, detail: "retarget=\(tok) pending=\(pendingCover.map { "r\($0.request)/t\($0.retarget.map(String.init) ?? "nil")" } ?? "nil") current=\(stillRequest)")
            #endif
            return
        }
        c.retarget = nil; pendingCover = c
        #if DEBUG
        EditTrace.record("cover.retargetApply", request: c.request, detail: "retarget=\(tok) fromFrame=\(c.frame) toPlayhead=\(playhead) seekToken=\(seekToken)")
        #endif
        guard gestureBase == nil else { return }   // a drag supersedes the edit cover through its own begin (unchanged path)
        followSeekNow(c)
    }
    /// 탐색을 지금 상태로 처리한다: 같은 프레임이면 다시 묶고, 상한 안이면 다시 만들고, 아니면 덮개를 내린다(task 237 동작 그대로).
    private func followSeekNow(_ c0: CoverRequest) {
        var c = c0
        if c.playhead == playhead {
            c = CoverRequest(request: c.request, original: c.original, playhead: c.playhead, frame: c.frame, generation: c.generation,
                             seekToken: seekToken, session: c.session, regenerations: c.regenerations)
            pendingCover = c
            #if DEBUG
            EditTrace.record("cover.reassociate", request: c.request, detail: "frame=\(c.frame) seekToken=\(seekToken)")
            #endif
            return
        }
        if c.regenerations < Self.coverRegenerationLimit, coverRegenerable("seek") { regenerateCover(from: c, reason: "seek"); return }
        #if DEBUG
        coverFallbacksForTest += 1
        EditTrace.record("cover.fallback", request: c.request, detail: "reason=seek phase=decode exhausted=\(c.regenerations >= Self.coverRegenerationLimit) regenerations=\(c.regenerations) limit=\(Self.coverRegenerationLimit) original=\(c.original) toPlayhead=\(playhead) exposure=possible")
        #endif
        dropStill(reason: "seekFallback")   // 이전 결과는 띄우지 않는다. 콜백(shown=false)이 지금 상태로 덮개 없이 재구성한다
    }
    // MARK: 해제 대기 중 탐색의 덮개 다시 만들기(task 244, 2026-12-08 소유자 승인: S3, 원래 편집 요청마다 다시 만들기 2회)
    //
    // T243 S3: 덮개가 띄워져 해제를 기다리는 동안 다른 프레임으로 탐색하면 seek(to:)가 덮개를 내렸고(dropStill "seek"), 새 항목이 준비될 때까지
    // 프리뷰가 비었다(blank 10/4). 이제 그 덮개가 아직 이 기다림을 소유하면(요청 번호·프로젝트 회차·해제 목표가 그대로) 내리지 않고, 같은 차례
    // 합치기(task 240)와 같은 방식으로 main queue에 재목표 작업 하나를 예약한다. 작업은 실행 때 소유를 다시 확인하고 최신 재생 헤드로 덮개를 다시
    // 만든다(regenerateCover: 세대를 올려 진행 중 재구성을 버림 → 오래된 항목 설치 없음, 새 덮개는 디코드가 끝나 최신 상태와 맞을 때만 무대에 오른다).
    // 그동안 무대는 이전 덮개 그림을 그대로 둔다(새로 띄우지 않음; 탐색 동안 이전 프레임이 남는 것과 같다). 무대 회차가 바뀌지 않으므로 1000 ms 상한은
    // 처음 건 것 그대로다(연장·재설정 없음). 상한(2회)을 다 쓴 뒤에는 기록("cover.fallback phase=releasePending")과 함께 덮개를 내리고 기존처럼
    // 재구성한다(노출 가능). 재생 중·끌기·호스트·항목 없음·Transform 무대는 전과 같이 내린다("seek").

    /// seek(to:)에서 재생 헤드를 바꾸기 전에: true면 덮개 경로가 이 탐색을 맡았다(내리지 않거나 이미 fallback으로 내렸다).
    private func coverOwnsReleasePendingSeek(to f: Int) -> Bool {
        if let c = pendingCover, !c.activated, c.rejected == nil { return true }   // unpublished cover: coverFollowSeek() follows after the playhead update
        guard var c = releasedCover, c.request == stillRequest, c.session == projectSession, let r = c.releaseTarget, r == stillReleaseGeneration else { return false }
        if c.retarget != nil {   // same turn: already scheduled; the playhead is read when it runs
            #if DEBUG
            EditTrace.record("cover.coalesce", request: c.request, detail: "phase=releasePending retarget=\(c.retarget.map(String.init) ?? "nil") toPlayhead=\(f) seekToken=\(seekToken &+ 1)")
            #endif
            return true
        }
        guard coverRegenerable("seek") else { return false }   // playing / host / item: unchanged drop
        guard c.regenerations < Self.coverRegenerationLimit else {
            #if DEBUG
            coverFallbacksForTest += 1
            EditTrace.record("cover.fallback", request: c.request, detail: "reason=seek phase=releasePending exhausted=true regenerations=\(c.regenerations) limit=\(Self.coverRegenerationLimit) original=\(c.original) toPlayhead=\(f) exposure=possible")
            #endif
            dropStill(reason: "seekFallback")
            return true
        }
        coverRetargetToken &+= 1
        let tok = coverRetargetToken
        c.retarget = tok; releasedCover = c
        #if DEBUG
        EditTrace.record("cover.retargetScheduled", request: c.request, detail: "phase=releasePending retarget=\(tok) fromFrame=\(c.frame) toPlayhead=\(f) seekToken=\(seekToken &+ 1) original=\(c.original) regenerations=\(c.regenerations)")
        #endif
        DispatchQueue.main.async { [weak self] in self?.applyReleasedCoverRetarget(tok) }
        return true
    }
    /// task 244: the single deferred retarget of a cover waiting for release. Runs only while that cover still owns the wait and the stage.
    private func applyReleasedCoverRetarget(_ tok: Int) {
        guard var c = releasedCover, c.retarget == tok else {
            #if DEBUG
            EditTrace.record("cover.retargetDiscard", request: releasedCover?.request, detail: "phase=releasePending retarget=\(tok) released=\(releasedCover.map { "r\($0.request)/t\($0.retarget.map(String.init) ?? "nil")" } ?? "nil") current=\(stillRequest)")
            #endif
            return
        }
        c.retarget = nil; releasedCover = c
        guard c.request == stillRequest, c.session == projectSession, let r = c.releaseTarget, r == stillReleaseGeneration, previewHost?.isShowingStill == true else {
            #if DEBUG
            EditTrace.record("cover.retargetDiscard", request: c.request, detail: "phase=releasePending retarget=\(tok) ownership=changed current=\(stillRequest) releaseTarget=\(stillReleaseGeneration.map(String.init) ?? "nil") showing=\(previewHost?.isShowingStill ?? false)")
            #endif
            releasedCover = nil
            return
        }
        #if DEBUG
        EditTrace.record("cover.retargetApply", request: c.request, detail: "phase=releasePending retarget=\(tok) fromFrame=\(c.frame) toPlayhead=\(playhead) seekToken=\(seekToken)")
        #endif
        if c.playhead == playhead {   // back at the shown frame: the shown cover is the latest target again
            #if DEBUG
            EditTrace.record("cover.reassociate", request: c.request, detail: "phase=releasePending frame=\(c.frame) seekToken=\(seekToken)")
            #endif
            return
        }
        guard gestureBase == nil else { return }   // a drag owns the stage through its own path (unchanged)
        guard coverRegenerable("seek") else { dropStill(reason: "seek"); return }   // e.g. playback started in between: unchanged drop
        releasedCover = nil
        regenerateCover(from: c, reason: "seek")
    }
    /// task 240: a timeline change (any generation change, also at an unchanged playhead) while an edit cover is still unpublished. That cover
    /// can no longer be valid, so it is revalidated now instead of at decode completion: within the limit it is regenerated for the current
    /// timeline (the regeneration's generation bump discards any rebuild already in flight, so no uncovered direct rebuild installs first) and the
    /// caller skips its own rebuild (the regenerated request's callback rebuilds). Beyond the limit, or when a cover cannot be valid, false: the
    /// existing path runs (the decoded result is rejected as obsolete at completion and the recorded fallback follows; exposure possible).
    private func revalidateCoverForTimelineChange() -> Bool {
        guard let c = pendingCover, !c.activated, c.rejected == nil, gestureBase == nil else { return false }
        #if DEBUG
        EditTrace.record("cover.revalidate", request: c.request, detail: "reason=timeline immediate=true frame=\(c.frame) playhead=\(c.playhead)->\(playhead) gen=\(c.generation)->\(generation) regenerations=\(c.regenerations) retarget=\(c.retarget.map(String.init) ?? "nil") original=\(c.original)")
        #endif
        guard c.regenerations < Self.coverRegenerationLimit, coverRegenerable("timeline") else { return false }
        regenerateCover(from: c, reason: "timeline")
        return true
    }
    #if DEBUG
    /// 자체 검사 전용(task 237): 덮개를 거부한 수·다시 만든 수·덮개 없이 넘어간 수
    @ObservationIgnored private(set) var coverRejectionsForTest = 0
    @ObservationIgnored private(set) var coverRegenerationsForTest = 0
    @ObservationIgnored private(set) var coverFallbacksForTest = 0
    #endif
    @ObservationIgnored private var stillRequest = 0
    /// task 240: retarget tokens (one per scheduled deferred retarget; the pending request records its own)
    @ObservationIgnored private var coverRetargetToken = 0
    /// 지금 프리뷰 항목을 만든 타임라인(자막 제외). 자막만 바뀐 편집을 가려낸다.
    @ObservationIgnored private var appliedVideoSnap: Timeline?
    #if DEBUG
    /// 자체 검사 전용: 항목을 바꾸지 않고 자막 층만 바꾼 수
    @ObservationIgnored private(set) var subtitleOnlyRefreshes = 0
    #endif
    /// 프리뷰 화면이 새로 만들어졌을 때: 지금 항목에 자막 층을 다시 묶는다
    func refreshPreviewSubtitles() {
        let snap = timeline.excludingMedia(missingUsedMedia)
        previewHost?.editingSubtitle = inlineEdit?.existingID
        previewHost?.setSubtitles(player.currentItem == nil ? [] : snap.renderedSubtitles, durationFrames: snap.durationFrames, fps: Double(settings.fps), item: player.currentItem)
    }
    /// 재구성이 적용된 뒤: 정지 화면을 내릴 차례면 새 항목이 표시될 준비가 됐을 때 내린다.
    /// 영상 트랙이 없는 항목(소리만, task 225)은 표시 준비가 오지 않으므로 적용 시점에 바로 내린다(덮개는 이미 검정 무대).
    private func releaseStillIfDue(_ g: Int, item: AVPlayerItem, hasVideo: Bool) {
        #if DEBUG
        EditTrace.record("apply.releaseCheck", g: g, item: item, detail: "target=\(stillReleaseGeneration.map(String.init) ?? "nil") hasVideo=\(hasVideo)")
        #endif
        guard let r = stillReleaseGeneration, g >= r else { return }
        stillReleaseGeneration = nil
        releasedCover = nil   // task 244
        interactive.end()
        if hasVideo { previewHost?.releaseStill(when: item) } else { previewHost?.hideStill(reason: "audioOnly") }
    }
    /// 정지 화면을 바로 내린다(Esc·프로젝트 교체: 항목은 이미 맞는 상태). reason은 DEBUG 기록에만 쓴다(정상 해제 "ready"와 구별).
    private func dropStill(reason: String = "drop") {
        #if DEBUG
        EditTrace.record("cover.drop", detail: "reason=\(reason) pending=\(stillReleaseGeneration != nil) decoding=\(pendingCover.map { "\($0.request)" } ?? "nil")")
        #endif
        pendingCover = nil   // task 237: a withdrawn cover request is never activated later
        releasedCover = nil   // task 244
        stillReleaseGeneration = nil
        interactive.end()
        previewHost?.hideStill(reason: reason)
    }

    // MARK: 편집 재구성의 정지 화면(task 225, 2026-12-06 소유자 승인: Option A)
    //
    // Split(영상 클립)·Undo·Redo는 항목을 바꾸는 재구성 동안 새 항목의 첫 프레임이 준비될 때까지 프리뷰가 비었다(T223: 40/40 대리 재현).
    // 영상 입력이 실제로 바뀐 경우에만 기존 정지 화면 경로(stillRebuild)를 편집 뒤 타임라인으로 쓴다: 편집 뒤 재생 헤드 프레임을 무대에
    // 띄운 뒤에 다시 만들고, 새 항목이 표시될 준비가 되면 내린다. 자막·Spectrum만 바뀐 편집은 기존 항목 유지 경로 그대로다.
    // 무대를 띄울 수 없으면(원본 프레임 없음·지원하지 않는 내용·항목 없음) 이전과 같은 재구성으로 간다(그림을 지어내지 않는다).

    // MARK: render-equivalent 편집의 항목 유지(task 246, R-52, 2026-12-08 소유자 승인)
    //
    // Split과 그 Undo/Redo처럼 렌더 결과가 같은 편집(Timeline.renderEquivalent: ID만 다르고, 이어지는 같은 조각을 합치면 입력이 같음)은
    // 설치된 PlayerItem을 그대로 둔다: 재생 중이면 계속 재생하고, 정지 중이면 정지 그대로이며, 정지 화면 덮개·항목 교체·탐색이 없다.
    // 모델(기록·선택·저장 상태)만 바뀐다. 조건 하나라도 맞지 않으면(재구성·덮개 대기, 이미지 경로, 빈 타임라인, 다른 입력) 기존 경로다.
    // 설치된 항목의 계획(currentPlan)·Spectrum 분석 타임라인은 이전 것 그대로다 — 둘은 렌더 동등이므로 같은 그림·소리·Spectrum 값을 낸다
    // (엔진 RenderEquivalenceTests의 프레임·PCM·내보내기 비교, SpectrumTimelineSourceTests의 나눈 소스 값 비교). 다음의 동등하지 않은
    // 편집은 기존 timelineChanged가 둘 다 새로 만든다.

    /// DEBUG 자체 검사 전용: 참이면 R-52 경로를 쓰지 않는다(G1/G4의 역사적 Split 덮개 계약을 같은 조건으로 계속 시험하기 위해).
    #if DEBUG
    @ObservationIgnored var forceHistoricalEditPathForTest = false
    @ObservationIgnored private(set) var renderEquivalentEditsForTest = 0
    #endif
    /// 이 편집 뒤 타임라인 t를 지금 설치된 항목이 그대로 그리는가(보수적: 모르면 false)
    func previewKeepsItem(for t: Timeline) -> Bool {
        #if DEBUG
        if forceHistoricalEditPathForTest { return false }
        #endif
        guard t != timeline, gestureBase == nil, !(Self.imageImportEnabled && (InternalImagePreview.containsImages(t) || InternalImagePreview.containsImages(timeline))),
              let applied = appliedVideoSnap, appliedGeneration == generation, stillReleaseGeneration == nil, pendingCover == nil,
              imagePlaybackReconstruction == nil, player.currentItem != nil, currentPlan != nil,
              Timeline.renderEquivalent(timeline, t) else { return false }
        let snap = t.excludingMedia(missingUsedMedia)
        guard !snap.isEmpty, supportedProductionTimeline(ProductionContent(t)) != nil else { return false }
        return Timeline.renderEquivalent(applied, Self.previewVideoInputs(snap))
    }
    /// 항목 유지 편집의 적용: 세대·항목·재생 상태·덮개·Spectrum 세션을 건드리지 않고 문서 상태만 갱신한다.
    private func applyRenderEquivalentEdit(_ op: String) {
        updateWindowDocumentState()
        #if DEBUG
        renderEquivalentEditsForTest += 1
        EditTrace.record("rebuild.renderEquivalentKept", g: generation, detail: "op=\(op) playing=\(isPlaying) rate=\(player.rate) playhead=\(playhead)")
        #endif
    }

    /// 편집 뒤 프리뷰 재구성: 영상 입력이 바뀌었고 정지 화면을 쓸 수 있으면 그 경로, 아니면 기존 재구성
    private func rebuildPreviewAfterEdit() {
        let snap = timeline.excludingMedia(missingUsedMedia)
        if !snap.isEmpty, let applied = appliedVideoSnap, applied != Self.previewVideoInputs(snap), stillRebuild(from: timeline) { return }
        #if DEBUG
        EditTrace.record("edit.directRebuild", detail: "empty=\(snap.isEmpty) appliedSnap=\(appliedVideoSnap != nil) videoInputsChanged=\(appliedVideoSnap.map { $0 != Self.previewVideoInputs(snap) } ?? true)")
        #endif
        timelineChanged()
    }

    /// 덮개 최대 유지 시간(소유자 승인 1000 ms, task 225). 안전 상한일 뿐 표시 목표나 성능 수락 기준이 아니다.
    static let coverRetentionLimitNs: UInt64 = 1_000_000_000
    /// 지금 걸린 상한(무대 회차, 번호). 같은 무대 회차에는 다시 걸지 않는다(콜백으로 늘어나지 않음).
    @ObservationIgnored private var coverDeadline: (epoch: Int, token: Int)?
    @ObservationIgnored private var coverDeadlineToken = 0
    /// 해제 대기 중인 덮개에 단조 시계(uptime) 상한을 건다. 상한에 닿으면 그 무대 회차가 아직 보이고 끌기가 아닐 때만 내린다("timeout").
    /// 더 새 무대 회차·새 상한·해제가 있으면 오래된 상한은 아무것도 하지 않는다.
    private func armCoverDeadline() {
        guard let host = previewHost, host.isShowingStill else { return }
        let epoch = host.stageEpoch
        #if DEBUG
        if let d = coverDeadline, d.epoch == epoch { EditTrace.record("deadline.armSkipSameEpoch", detail: "token=\(d.token) epoch=\(epoch)") }
        #endif
        if let d = coverDeadline, d.epoch == epoch { return }
        coverDeadlineToken &+= 1
        let token = coverDeadlineToken
        coverDeadline = (epoch, token)
        let deadline = DispatchTime.now().uptimeNanoseconds &+ Self.coverRetentionLimitNs
        #if DEBUG
        coverDeadlineArmsForTest += 1
        EditTrace.record("deadline.arm", detail: "token=\(token) epoch=\(epoch) due=\(deadline)")
        #endif
        Task { @MainActor [weak self, weak host] in
            var now = DispatchTime.now().uptimeNanoseconds
            while now < deadline {   // 단조 시계: 일찍 깨면 남은 만큼 다시 잔다
                try? await Task.sleep(nanoseconds: deadline - now)
                now = DispatchTime.now().uptimeNanoseconds
            }
            #if DEBUG
            EditTrace.record("deadline.fire", detail: Self.deadlineFireDetailForTest(self, host, token: token, epoch: epoch))
            #endif
            guard let self, let host, self.coverDeadline?.token == token else { return }
            self.coverDeadline = nil
            guard self.previewHost === host, host.isShowingStill, host.stageEpoch == epoch, self.gestureBase == nil else { return }
            #if DEBUG
            self.coverTimeoutsForTest += 1
            EditTrace.record("deadline.timeoutDrop", detail: "token=\(token) epoch=\(epoch)")
            #endif
            self.dropStill(reason: "timeout")
        }
    }
    #if DEBUG
    /// 자체 검사 전용(task 225): 상한을 건 수·상한으로 내린 수
    @ObservationIgnored private(set) var coverDeadlineArmsForTest = 0
    @ObservationIgnored private(set) var coverTimeoutsForTest = 0
    var stillReleasePendingForTest: Bool { stillReleaseGeneration != nil }
    /// 자체 검사 전용(task 229): 상한이 깬 순간의 판단 조건(바로 아래 guard와 같은 값을 같은 차례에서 읽는다; 상태를 바꾸지 않음)
    static func deadlineFireDetailForTest(_ store: ProjectStore?, _ host: PlayerNSView?, token: Int, epoch: Int) -> String {
        let current = store?.coverDeadline?.token
        let sameHost = store != nil && host != nil && store?.previewHost === host, showing = host?.isShowingStill ?? false
        let stage = host?.stageEpoch ?? -1, gesture = store?.gestureBase != nil
        let outcome = store == nil || host == nil ? "released(nil)" : (current != token ? "staleToken" : (sameHost && showing && stage == epoch && !gesture ? "timeout" : "noop"))
        return "token=\(token) currentToken=\(current.map(String.init) ?? "nil") armedEpoch=\(epoch) stageEpoch=\(stage) showing=\(showing) sameHost=\(sameHost) gesture=\(gesture) outcome=\(outcome)"
    }
    #endif

    /// 프리뷰 끌기 중: 끌기 시작 상태에서 변형만 바꾼다(기록은 놓을 때 한 단계, Esc는 시작 상태로).
    /// 프리뷰 항목은 바꾸지 않고 무대 레이어의 변형만 바꾼다. 편집 기록(관찰되는 타임라인)도 놓을 때까지 바꾸지 않는다:
    /// 끌기 중 타임라인을 바꾸면 그것을 읽는 모든 SwiftUI 보기와 타임라인 보기를 매번 다시 계산·그렸다(§19 측정).
    /// 끌기 중 값은 gestureTimeline(관찰 안 함)과 liveTransform(조정 칸 표시용, 관찰)에만 둔다. 호출은 화면 갱신마다 한 번(PreviewOverlayView).
    func updateTransformGesture(_ id: UUID, _ t: ClipTransform) {
        guard let base = gestureBase, let next = try? base.settingTransform(clip: id, t.clamped) else { return }
        #if DEBUG
        if legacyTransformPreviewForTest {
            history.updateGesture(next, focus: selection)
            if appliedGeneration == generation { timelineChanged() } else { pendingPreviewRebuild = true }; return
        }
        #endif
        gestureTimeline = next
        if liveTransform?.clip != id || liveTransform?.transform != t.clamped { liveTransform = (id, t.clamped) }
        if !(Self.imageImportEnabled && InternalImagePreview.containsImages(next)) { interactive.request(next.excludingMedia(missingUsedMedia)) }
    }
    /// 프리뷰 끌기 중 최신 상태(편집 기록에는 놓을 때 넣는다). 끌기가 아니면 nil.
    @ObservationIgnored private(set) var gestureTimeline: Timeline?
    /// 프리뷰 끌기 중 변형(조정 칸이 끌기 중 값을 보이는 데만 쓴다)
    private(set) var liveTransform: (clip: UUID, transform: ClipTransform)?
    /// 프리뷰 끌기 시작(선택은 그대로 둔다: 소리 클립을 골랐어도 연결된 영상의 변형을 바꾼다)
    func beginTransformGesture() {
        commitInlineEditIfAny()   // 프리뷰 위 글 편집을 먼저 확정(§44)
        interruptGesture()   // D-031
        pauseForEdit()
        previewHost?.spectrumOverlay.invalidate()
        history.beginGesture()
        gestureBase = timeline
        transformGesture = true
        #if DEBUG
        gestureSerialForDebug += 1; traceGestureDebug("begin kind=transform")
        #endif
        #if DEBUG
        if legacyTransformPreviewForTest { return }
        #endif
        if previewHost != nil, player.currentItem != nil { beginStill(timeline) }
    }
    @ObservationIgnored private var transformGesture = false

    // MARK: 드래그 제스처(완료한 드래그 하나 = 한 단계, 취소하면 원래 상태)

    enum TrimEdge { case start, end }
    func beginGesture(select id: UUID) {
        commitInlineEditIfAny()   // 프리뷰 위 글 편집을 먼저 확정(§44)
        interruptGesture()   // 끝나지 않은 끌기가 남아 있으면 먼저 취소(새 끌기에 섞어 확정하지 않음, D-031)
        pauseForEdit()
        if !snapMarkers.isEmpty { snapMarkers = [] }   // TIMELINE-UI-POLISH-01: scrub markers never carry into a clip drag
        selection = id
        previewHost?.spectrumOverlay.invalidate()
        history.beginGesture()
        gestureBase = timeline
        #if DEBUG
        gestureSerialForDebug += 1; traceGestureDebug("begin kind=timeline target=\(debugTargetKind(id))")
        #endif
    }
    /// 프리뷰에서 자막 옮기기(V 끌기, §44): 시작·놓기·취소는 다른 끌기와 같은 beginGesture·commitGesture·cancelGesture(한 단계, Esc 취소, D-031)

    /// 끌기 중 위치: 끌기 시작 모양에서 출력 픽셀 (dx, dy)만큼(누적 오차 없음), 출력 화면 안으로 맞춤. 바뀐 자막을 돌려준다.
    /// 끌기 시작 모양에서 출력 픽셀 (dx, dy)만큼 옮긴 모양(누적 오차 없음), 출력 화면 안으로 맞춤
    static func movedStyle(_ style0: SubtitleStyle, dx: Double, dy: Double) -> SubtitleStyle {
        var st = style0
        st.xMilli = Int((min(max(style0.x + dx, 0), Double(SubtitleStyle.outputWidth)) * 1000).rounded())
        st.yMilli = Int((min(max(style0.y + dy, 0), Double(SubtitleStyle.outputHeight)) * 1000).rounded())
        return st
    }
    /// 끌기 기록에 놓은 위치를 넣는다(놓을 때 한 번, 확정은 commitGesture). 바뀐 자막을 돌려준다.
    @discardableResult func updateSubtitleMove(_ id: UUID, to style: SubtitleStyle) -> SubtitleItem? {
        guard let base = gestureBase, base.subtitle(id) != nil, let t = try? base.settingSubtitleStyle(id, style) else { return nil }
        #if DEBUG
        subtitleGestureUpdatesForTest += 1
        #endif
        history.updateGesture(t, focus: id)
        return t.subtitle(id)
    }
    /// TIMELINE-EDITING-01: `rawDelta` is the fractional pointer distance in frames. With snapping on, the
    /// dragged edge snaps to the nearest target within `snapFrames` (0, other clip/item edges by the move rule,
    /// the playhead); the existing trim rules (1-frame minimum, source bounds, overlap) then apply unchanged.
    /// The guide is shown only when the applied edge actually lands on the target.
    func updateTrim(_ id: UUID, edge: TrimEdge, delta: Int, rawDelta: Double? = nil, snapFrames: Double = 0) {
        guard let base = gestureBase else { return }
        var delta = delta, target: Int?
        if snapEnabled, snapFrames > 0, let raw = rawDelta, let pos = Self.trimEdge(base, id, edge) {
            let r = Timeline.nearestSnap(edges: [pos], raw: raw, threshold: snapFrames,
                                         targets: base.trimSnapTargets(for: id, extra: [playhead]))
            delta = r.delta; target = r.snap
        }
        applyTrim(id, edge: edge, delta: delta)
        let guide = target.flatMap { gestureBase != nil && Self.trimEdge(timeline, id, edge) == $0 ? $0 : nil }
        if snapGuide != guide { snapGuide = guide }
    }
    /// Edge position of a clip, subtitle or Spectrum item in `t`.
    static func trimEdge(_ t: Timeline, _ id: UUID, _ edge: TrimEdge) -> Int? {
        if let s = t.subtitle(id) { return edge == .start ? s.start : s.end }
        if let s = t.spectrum(id) { return edge == .start ? s.start : s.end }
        if let c = t.clip(id) { return edge == .start ? c.start : c.end }
        return nil
    }
    private func applyTrim(_ id: UUID, edge: TrimEdge, delta: Int) {
        guard let base = gestureBase else { return }
        if let s = base.subtitle(id) {   // 자막 트림(리플 없음): 가장자리를 그대로 옮긴다. 1프레임·0·겹침 안으로 제한
            let ns = edge == .start ? max(0, min(s.start + delta, s.end - 1)) : s.start, ne = edge == .end ? max(s.start + 1, s.end + delta) : s.end
            // 결과가 지금과 같으면(프레임 사이 움직임) 관찰되는 값을 다시 넣지 않는다(§45.3)
            do {
                let t = try base.trimmingSubtitle(id, start: ns, end: ne)
                var changed = t != timeline
                #if DEBUG
                changed = changed || legacySubtitleUIForTest
                #endif
                if changed { history.updateGesture(t, focus: id) }
                if moveRejection != nil { moveRejection = nil }
            } catch let e as EditError {
                if timeline != base { history.updateGesture(base, focus: id) }
                let r: EditError? = delta == 0 ? nil : e
                if moveRejection != r { moveRejection = r }
            } catch {}
            return
        }
        if let sp = base.spectrum(id) {   // 스펙트럼 트림(SP-1A 2C-2, 리플 없음): 자막과 같은 제한(1프레임·0). 소스·모양·레인·ID 그대로, 소리 클립은 건드리지 않음
            spectrumTrimID = id
            let ns = edge == .start ? max(0, min(sp.start + delta, sp.end - 1)) : sp.start, ne = edge == .end ? max(sp.start + 1, sp.end + delta) : sp.end
            if let t = try? base.trimmingSpectrum(id, start: ns, end: ne) {
                if t != timeline { history.updateGesture(t, focus: id) }   // 같은 결과면 다시 넣지 않음(§45.3)
                if spectrumTrimRejected != nil { spectrumTrimRejected = nil }
            } else {   // 같은 레인 겹침: 시작 상태로 두고 제안 구간을 빨갛게(놓으면 바꾸지 않음)
                if timeline != base { history.updateGesture(base, focus: id) }
                if spectrumTrimRejected?.id != id || spectrumTrimRejected?.range != ns..<ne { spectrumTrimRejected = (id, ns..<ne) }
            }
            return
        }
        if edge == .end, let c = base.clip(id), ProjectPersistence.imageRevision(base, mediaID: c.mediaID) != nil {
            do {
                guard (-Timeline.maxFrames...Timeline.maxFrames).contains(delta) else { throw EditError.frameLimit }
                let next = try base.resizingStillImage(clip: id, length: max(1, c.length + delta))
                history.updateGesture(next, focus: id); moveRejection = nil
            } catch let e as EditError { history.updateGesture(base, focus: id); moveRejection = delta == 0 ? nil : e } catch {}
            return
        }
        do { history.updateGesture(try edge == .start ? base.trimmingStart(clip: id, by: delta) : base.trimmingEnd(clip: id, by: delta), focus: id); moveRejection = nil }
        catch let e as EditError { history.updateGesture(base, focus: id); moveRejection = delta == 0 ? nil : e } catch {}
    }
    /// 끌어 옮기기 미리 보기(2026-10-11: 연결된 쌍·연결되지 않은 클립 모두): 드래그 시작 위치 + delta, lane이 있으면 같은 종류의 그 레인으로.
    /// 연결된 짝은 같은 양만큼 옮기고(상대 위치 그대로) 자기 레인에 둔다. 묶음의 가장 이른 시작이 0보다 앞서지 않게 막는다.
    /// snapFrames > 0이면 0과 다른 클립 경계에 그 거리(프레임) 안에서 붙인다. 리플 없음, 원래 자리는 빈틈.
    /// TIMELINE-EDITING-01: 재생 헤드도 붙는 곳이며, `snapEnabled`가 꺼져 있으면 붙지 않는다(정수 프레임 반올림만).
    /// 겹치면 원래 자리에 두고 제안 위치를 빨갛게 보인다(놓으면 아무것도 옮기지 않음).
    /// delta는 포인터에서 잰 소수 프레임(붙음 거리를 반올림 전 값으로 잰다).
    func updateFreeMove(_ id: UUID, delta: Double, lane: UUID? = nil, snapFrames: Double = 0) {
        if let base = gestureBase, let sub = base.subtitle(id) {   // 자막 옮기기(리플 없음): 자막 레인 사이에서만
            let (d, snap) = base.snappedSubtitleDelta(id, delta: max(Double(-sub.start), delta), threshold: snapEnabled ? snapFrames : 0, extra: [playhead])
            let s = sub.start + d
            let l = lane.flatMap { base.laneInfo($0)?.kind == .subtitle ? $0 : nil } ?? sub.lane
            // 같은 프레임·레인이면 아무것도 바꾸지 않는다(§45.3): 프레임 사이의 포인터 움직임마다 관찰되는 값(기록·안내선·제안)을 다시 넣어
            // 타임라인을 읽는 모든 보기가 다시 계산되었다. 정수 프레임·붙음 규칙은 그대로다.
            var skipSame = true
            #if DEBUG
            skipSame = !legacySubtitleUIForTest
            #endif
            if skipSame, let p = freeMoveProposal, p.id == id, p.start == s, p.lane == l, snapGuide == snap { return }
            #if DEBUG
            subtitleGestureUpdatesForTest += 1
            #endif
            if snapGuide != snap { snapGuide = snap }
            if let t = try? base.relocatingSubtitle(id, toStart: s, lane: l) { freeMoveProposal = (id, s, true, l); history.updateGesture(t, focus: id) }
            else { freeMoveProposal = (id, s, false, l); history.updateGesture(base, focus: id) }
            return
        }
        if let base = gestureBase, let sp = base.spectrum(id) {   // 스펙트럼 옮기기(SP-1A 2C-1, 리플 없음): 스펙트럼 레인 사이에서만, 소스·모양·ID 그대로
            let (d, snap) = base.snappedSpectrumDelta(id, delta: max(Double(-sp.start), delta), threshold: snapEnabled ? snapFrames : 0, extra: [playhead])
            let s = sp.start + d
            let l = lane.flatMap { base.laneInfo($0)?.kind == .spectrum ? $0 : nil } ?? sp.lane   // 다른 종류 레인 위면 원래 레인(새 레인을 만들지 않음)
            if let p = freeMoveProposal, p.id == id, p.start == s, p.lane == l, snapGuide == snap { return }   // 같은 프레임·레인이면 다시 넣지 않음(§45.3)
            if snapGuide != snap { snapGuide = snap }
            if let t = try? base.relocatingSpectrum(id, toStart: s, lane: l) { freeMoveProposal = (id, s, true, l); history.updateGesture(t, focus: id) }
            else { freeMoveProposal = (id, s, false, l); history.updateGesture(base, focus: id) }
            return
        }
        guard let base = gestureBase, let c = base.clip(id) else { return }
        let earliest = base.group(of: id).map(\.start).min() ?? c.start
        let (d, snap) = base.snappedDelta(clip: id, delta: max(Double(-earliest), delta), threshold: snapEnabled ? snapFrames : 0, extra: [playhead])
        let s = c.start + d
        let l = lane.flatMap { base.laneInfo($0)?.kind == base.lane(of: id) ? $0 : nil } ?? c.lane
        snapGuide = snap
        if let t = try? base.relocating(clip: id, toStart: s, lane: l) {
            freeMoveProposal = (id, s, true, l); history.updateGesture(t, focus: id)
        } else {
            freeMoveProposal = (id, s, false, l); history.updateGesture(base, focus: id)
        }
    }
    /// 끌어 옮기기 중 제안 위치(표시용): (클립, 시작, 놓을 수 있음, 레인)
    private(set) var freeMoveProposal: (id: UUID, start: Int, ok: Bool, lane: UUID?)?
    /// 스펙트럼 트림 중 거부된 제안(2C-2, 표시용 — 같은 레인 겹침): (스펙트럼, 제안 구간). 받아들일 수 있는 제안이면 nil.
    private(set) var spectrumTrimRejected: (id: UUID, range: Range<Int>)?
    /// 지금 끌기가 스펙트럼 트림이면 그 ID(놓을 때 안내를 고름)
    @ObservationIgnored private var spectrumTrimID: UUID?
    /// 끌어 옮기기 중 붙은 위치(프레임, 표시용 안내선). 붙지 않았으면 nil.
    private(set) var snapGuide: Int?
    /// TIMELINE-EDITING-01: 스냅(자석) 켜기·끄기. 옮기기·트림 모두에 적용한다. 편집기 상태이며 프로젝트 파일에 저장하지 않는다(기본 켜짐 —
    /// 이전의 늘 켜진 옮기기 붙음과 같다). 바꾸기는 `setSnapEnabled`만 한다(끌기 중에는 거부).
    private(set) var snapEnabled = true
    /// TIMELINE-EDITING-FIX-02: the only way to change the magnet. Rejected (false, value unchanged) during an
    /// active drag, so a gesture's preview and commit always use one snapping state. No self-assignment.
    @discardableResult func setSnapEnabled(_ on: Bool) -> Bool {
        guard gestureBase == nil else { return false }
        if snapEnabled != on { snapEnabled = on }
        if !on, !snapMarkers.isEmpty { snapMarkers = []; snapGuide = nil }   // TIMELINE-UI-POLISH-01: a Shift-scrub snap ends with the magnet
        return true
    }
    /// TIMELINE-OVERWRITE-PASTE-01: ruler scrub to `raw` (fractional frames from the pointer). Ordinary scrubbing seeks the
    /// nearest frame exactly as before. With the magnet on and Shift held, the playhead snaps to the nearest clip start/end
    /// on any lane within `snapFrames` (same rule as `Timeline.nearestSnap`) and shows the guide; Shift alone does nothing.
    func scrubPlayhead(raw: Double, snapFrames: Double, shift: Bool) {
        var frame = Int(raw.rounded()), guide: Int?
        if shift, snapEnabled, snapFrames > 0, gestureBase == nil {
            var targets = Set<Int>()
            for c in timeline.clips + timeline.audioClips { targets.insert(c.start); targets.insert(c.end) }
            if let s = Timeline.nearestSnap(edges: [0], raw: raw, threshold: snapFrames, targets: targets).snap { frame = s; guide = s }
        }
        if gestureBase == nil, snapGuide != guide { snapGuide = guide }
        // TIMELINE-UI-POLISH-01: the boundaries the playhead actually snapped to (display only; the frame choice above is unchanged).
        let markers = gestureBase == nil ? guide.map { Self.snapEdges(timeline, frame: $0) } ?? [] : []
        if snapMarkers != markers { snapMarkers = markers }
        seek(to: frame)
    }
    /// Ends a ruler scrub: removes its guide and edge markers (gesture guides are cleared by their own commit/cancel).
    func endScrub() {
        if gestureBase == nil, snapGuide != nil { snapGuide = nil }
        if !snapMarkers.isEmpty { snapMarkers = [] }
    }
    /// TIMELINE-UI-POLISH-01: one clip edge that a Shift playhead snap landed on (display only, not saved).
    struct SnapMarker: Equatable { let clip: UUID; let lane: UUID?; let edge: TrimEdge; let frame: Int }
    /// Edge markers of the current Shift playhead snap: every video/audio clip (the scrub snap targets) whose start or
    /// end equals the snapped frame, in timeline order. Empty when the playhead is not snapped.
    private(set) var snapMarkers: [SnapMarker] = []
    /// Clip edges at `frame` among the Shift-scrub targets (video and audio clips on any lane).
    static func snapEdges(_ t: Timeline, frame: Int) -> [SnapMarker] {
        (t.clips + t.audioClips).compactMap { c in
            c.start == frame ? SnapMarker(clip: c.id, lane: c.lane, edge: .start, frame: frame)
                : c.end == frame ? SnapMarker(clip: c.id, lane: c.lane, edge: .end, frame: frame) : nil
        }
    }
    /// 끼워 넣기 이동(리플). 2026-10-11부터 일반 끌기에서는 쓰지 않는다(이전 자체 검사의 저장소 경로로만 남김).
    func updateMove(_ id: UUID, toIndex: Int) {
        guard let base = gestureBase else { return }
        moveInsertionIndex = toIndex
        // 걸친 클립 때문에 거부되면 원래 자리에 둔다(놓을 때 이유를 보인다)
        do { history.updateGesture(try base.moving(clip: id, toIndex: toIndex), focus: id); moveRejection = nil }
        catch let e as EditError { history.updateGesture(base, focus: id); moveRejection = e } catch {}
    }
    /// 끌기 끝(한 단계). 바뀐 것이 없으면 프리뷰를 다시 만들지 않는다(항목을 바꾸지 않아 깜박이지 않음).
    /// 변형 끌기는 정지 화면을 띄운 채 최종 상태로 다시 만들고, 새 항목이 표시될 준비가 되면 정지 화면을 내린다.
    func commitGesture() {
        #if DEBUG
        traceGestureDebug("commit")
        #endif
        guard let base = gestureBase else { return }
        if transformGesture, let g = gestureTimeline { history.updateGesture(g, focus: selection) }   // 마지막(놓은 위치) 값 그대로
        gestureTimeline = nil; liveTransform = nil
        if let p = freeMoveProposal, !p.ok { statusMessage = base.spectrum(p.id) != nil ? Self.spectrumMoveOverlap : EditError.overlap.description }
        if let r = moveRejection { statusMessage = r.description; moveRejection = nil }
        // 스펙트럼 트림(2C-2): 거부면 스펙트럼 겹침 문구(바뀌지 않음), 바뀐 구간에 소스 소리가 없는 프레임이 있으면 막지 않는 무음 안내
        if spectrumTrimRejected != nil { statusMessage = Self.spectrumTrimOverlap }
        else if let id = spectrumTrimID, let a = base.spectrum(id), let b = timeline.spectrum(id), a != b, !Self.spectrumUncoveredRanges(b, in: timeline).isEmpty {
            statusMessage = Self.spectrumSilenceNotice
        }
        spectrumTrimID = nil; spectrumTrimRejected = nil
        history.commitGesture(); gestureBase = nil; moveInsertionIndex = nil; freeMoveProposal = nil; snapGuide = nil
        #if DEBUG
        traceGestureDebug("committed changed=\(timeline != base)")   // 확정 결과(기록 한 단계 = changed true, depth는 줄 끝)
        #endif
        let wasTransform = transformGesture; transformGesture = false
        #if DEBUG
        if legacyTransformPreviewForTest && wasTransform { pendingPreviewRebuild = false; timelineChanged(); return }
        #endif
        guard timeline != base else { if wasTransform { dropStill() }; updateWindowDocumentState(); previewHost?.spectrumOverlay.refresh(); return }
        if wasTransform, previewHost?.isShowingStill == true || interactive.isActive {
            releasedCover = nil   // task 244: the Transform stage owns this release wait (no edit cover regeneration)
            stillReleaseGeneration = generation + 1
            interactive.request(timeline.excludingMedia(missingUsedMedia))   // 마지막 위치의 정지 화면(이미 그렸으면 같은 그림)
            armCoverDeadline()   // task 225: 해제 대기부터 상한
        }
        timelineChanged()
    }
    /// 끌기 중단(D-031, 2026-10-11): 놓기 이벤트를 받지 못할 수 있는 상황(편집기 창이 키 상태를 잃음, 앱 비활성, 끝나지 않은 끌기 위의 새 누름)에서
    /// 진행 중인 끌기를 Esc와 같이 취소하고(끌기 전 타임라인·기록·저장 상태, 재생은 다시 시작하지 않음), 타임라인·프리뷰 보기의 끌기 상태도 지우게 알린다.
    /// 끌기가 없으면 취소하지 않는다(알림이 여러 번 와도 한 번만 취소). 끝나지 않은 끌기를 다음 끌기와 함께 확정하지 않는다.
    /// clearViewDrags(창·앱 상태 바뀜, 프로젝트 교체): 저장소 끌기가 없어도 보기에 알린다. 타임라인 옮기기는 4 pt를 넘겨 끌 때 저장소 끌기를 시작하므로,
    /// 그 전(누름 대기)에 초점을 잃으면 저장소 끌기가 없다. 그 대기 상태를 지우지 않으면 같은 누름의 늦은 끌기가 새 옮기기를 시작하고 놓기가 확정했다
    /// (2026-10-12 소유자 로그 조사). 끌기 시작 직전의 확인(인자 없음)은 보기에 알리지 않는다(프리뷰는 끌기 상태를 정한 뒤 끌기를 시작한다).
    static let gestureInterruptedNotification = Notification.Name("dev.ontheframe.gestureInterrupted")
    /// 누름 대기 지우기(CP-08, 2026-10-12): 타임라인 클립을 누른 채 4 pt 전(누름 대기, 저장소 끌기 없음)에 편집 명령(삭제·실행 취소·다시 실행·붙여넣기·
    /// commit을 거치는 자르기 등)이 타임라인이나 선택을 바꾸면, 같은 누름의 늦은 끌기가 누를 때의 클립 ID로 끌기를 시작했다
    /// (지운 클립 ID를 다시 고름, 되돌린 클립을 다시 옮겨 다시 실행 기록을 지움, 붙여 넣은 클립 대신 원래 클립을 고름).
    /// 명령을 실행하기 직전에 보기의 누름 대기를 지운다. 이어지는 끌기·놓기는 아무것도 하지 않고, 다음 끌기는 새 누름부터다.
    /// 끌기 중(gestureBase가 있음)에는 아무것도 하지 않는다(그때 편집 명령은 각자 막힌다, CP-01).
    private func cancelPendingPress() {
        guard gestureBase == nil else { return }
        interruptGesture(reason: "editCommand", clearViewDrags: true)
    }
    func interruptGesture(reason: String = "staleGesture", clearViewDrags: Bool = false) {
        let active = gestureBase != nil
        #if DEBUG
        traceGestureDebug("interrupt reason=\(reason) hadGesture=\(active) clearViews=\(clearViewDrags)")
        #endif
        guard active || clearViewDrags else { return }
        if active {
            cancelGesture()
            #if DEBUG
            interruptCountForTest += 1
            #endif
        }
        NotificationCenter.default.post(name: Self.gestureInterruptedNotification, object: self)
    }
    #if DEBUG
    /// 끌기 진단(Debug 전용, CP-01 2026-10-12): 끌기 번호·이벤트(종류, 시스템 시각)·저장소 끌기·앱 활성·편집기 창 키·왼쪽 버튼 상태를 `trace`에 남긴다.
    /// 누름·놓기·끌기 시작·확정·취소·중단·창/앱 상태 바뀜에서만 부른다(포인터 움직임마다 남기지 않음). 경로·이름은 남기지 않는다.
    @ObservationIgnored private(set) var gestureSerialForDebug = 0
    @ObservationIgnored private var flagsMonitorForDebug: Any?
    @ObservationIgnored var commandDownForDebug = false
    func traceGestureDebug(_ what: String, event: NSEvent? = nil) {
        let ev = event.map { " ev=\($0.type.rawValue) t=\(String(format: "%.3f", $0.timestamp))" } ?? ""
        let g = gestureBase != nil ? "#\(gestureSerialForDebug)\(transformGesture ? "(transform)" : "")" : "none"
        let line = "dbg \(what)\(ev) gesture=\(g) appActive=\(NSApp.isActive) editorKey=\(editorWindow?.isKeyWindow == true) leftButton=\((NSEvent.pressedMouseButtons & 1) != 0) depth=\(history.undoDepth)"
        Self.trace.info("\(line, privacy: .public)")
        traceLinesForTest.append(line); if traceLinesForTest.count > 400 { traceLinesForTest.removeFirst(100) }
    }
    /// 자체 검사 전용: 최근 `dbg` 줄(최대 400 — 같은 프로세스 안 검사가 기록 내용을 단언)
    @ObservationIgnored var traceLinesForTest: [String] = []
    /// 끌기 대상 종류(진단 전용 — ID·이름·경로는 남기지 않음)
    func debugTargetKind(_ id: UUID) -> String {
        if timeline.spectrum(id) != nil { return "spectrum" }
        if timeline.subtitle(id) != nil { return "subtitle" }
        switch timeline.lane(of: id) { case .video?: return "videoClip"; case .audio?: return "audioClip"; default: return "other" }
    }
    @ObservationIgnored var interruptCountForTest = 0
    /// 자체 검사 전용: 프리뷰가 정지 화면(무대)을 보이는 중인가
    var previewHostShowingStillForTest: Bool { previewHost?.isShowingStill == true }
    #endif
    /// 끌기 취소(Esc): 끌기 전 상태로. 끌기 중에는 프리뷰 항목을 바꾸지 않았으므로 다시 만들지 않고 정지 화면만 내린다.
    func cancelGesture() {
        #if DEBUG
        traceGestureDebug("cancel")
        #endif
        guard gestureBase != nil else { return }
        gestureTimeline = nil; liveTransform = nil
        history.cancelGesture(); gestureBase = nil; moveInsertionIndex = nil; freeMoveProposal = nil; snapGuide = nil
        spectrumTrimID = nil; spectrumTrimRejected = nil
        let wasTransform = transformGesture; transformGesture = false
        #if DEBUG
        traceGestureDebug("cancelled")   // 끌기 전 상태로 되돌린 뒤(depth는 줄 끝)
        if legacyTransformPreviewForTest && wasTransform { pendingPreviewRebuild = false; timelineChanged(); return }
        #endif
        if wasTransform { dropStill() }
        updateWindowDocumentState()
        previewHost?.spectrumOverlay.refresh()
    }

    /// Check complete content before filtering missing media or reusing cached preview inputs.
    /// The isolated adapter is never installed as project state.
    func supportedProductionTimeline(_ content: ProductionContent) -> Timeline? {
        do { return try content.supportedTimeline() }
        catch let error as ProductionContent.Unsupported { rejectUnsupportedContent(error); return nil }
        catch { statusMessage = "지원 여부를 확인하지 못했습니다: \(error)"; return nil }
    }
    private func rejectUnsupportedContent(_ error: ProductionContent.Unsupported) {
        #if DEBUG
        generationReasonForTrace = "rejectUnsupported"
        #endif
        generation += 1 // Pending planner/seek results cannot publish into this diagnostic state.
        appliedVideoSnap = nil
        currentPlan = nil
        #if DEBUG
        diagnosticsDetachCurrentItem("nil:unsupportedContent")
        #endif
        player.replaceCurrentItem(with:nil)
        previewHost?.setSubtitles([],durationFrames:0,fps:Double(settings.fps),item:nil)
        previewHost?.spectrumOverlay.invalidate(forgetFrame:true)
        updateWindowDocumentState()
        interactive.invalidateUnsupportedContent()
        dropStill()
        pauseForEdit()
        statusMessage = error.description
    }

    // MARK: 프리뷰

    /// Installation validation only: decoded image textures belong to the applied plan.
    /// This does NOT certify that source files remain accessible. A future fallback must
    /// separately enforce its live media-access and playback/seek policy. No I/O here.
    enum ImagePreviewEligibility: Equatable {
        case absent, pending, invalidated, cancelled, failed, validatedAtInstallation
    }
    private struct AppliedImagePreview {
        let item: AVPlayerItem
        let composition: AVComposition
        let session: Int
        let generation: Int
        let accessRevision: Int
    }
    @ObservationIgnored private var appliedImagePreview: AppliedImagePreview?
    @ObservationIgnored private var imageEligibilityState: ImagePreviewEligibility = .absent
    @ObservationIgnored private var imageAccessRevision = 0

    /// Query every time; a returned enum is a snapshot, never a reusable authorization.
    /// Expected context lets asynchronous consumers reject their own stale requests.
    func imagePreviewEligibility(for item: AVPlayerItem?, session: Int, generation: Int) -> ImagePreviewEligibility {
        guard Self.imageImportEnabled else { return .absent }
        guard session == projectSession, generation == self.generation else { return .invalidated }
        guard pendingImageRelinkID == nil else { return .pending }
        guard let proof = appliedImagePreview else { return imageEligibilityState }
        guard let item, player.currentItem === item, proof.item === item,
              proof.session == projectSession, proof.generation == self.generation,
              appliedGeneration == self.generation, proof.accessRevision == imageAccessRevision,
              let plan = currentPlan, plan.isImagePreviewOnly,
              plan.composition === proof.composition, item.asset === proof.composition else { return .invalidated }
        guard imagePreviewError == nil, item.status != .failed else { return .failed }
        guard item.status == .readyToPlay else { return .pending }
        return .validatedAtInstallation
    }

    // A one-second lease measured from validation START, not completion. It bounds
    // undetected external loss; it never promises continuous filesystem availability.
    // One task slot survives cancellation until its worker drains (no task storms).
    @ObservationIgnored private var imagePlaybackAccessTask: Task<Void, Never>?
    @ObservationIgnored private var imagePlaybackAccessSerial = 0
    @ObservationIgnored private var imagePlaybackAccessUntil: Double = 0
    @ObservationIgnored private var imagePlaybackAccessRetry: Double = 0
    private var imagePlaybackAccessNow: Double {
        #if DEBUG
        if let clock = imagePlaybackAccessClockForTest { return clock }
        #endif
        return ProcessInfo.processInfo.systemUptime
    }
    #if DEBUG
    @ObservationIgnored var imagePlaybackAccessClockForTest: Double?
    var imagePlaybackLeaseForTest: (until: Double, retry: Double, pending: Bool) {
        (imagePlaybackAccessUntil, imagePlaybackAccessRetry, imagePlaybackAccessTask != nil)
    }
    @ObservationIgnored var imagePlaybackAccessPreparedForTest: (() async -> Void)?
    @ObservationIgnored private(set) var imagePlaybackAccessStaleForTest = 0
    @ObservationIgnored private(set) var imagePlaybackAccessChecksForTest = 0
    var imagePlaybackAccessStateForTest: String {
        guard let item = player.currentItem,
              imagePreviewEligibility(for: item, session: projectSession, generation: generation) == .validatedAtInstallation else { return "invalidated" }
        if imagePlaybackAccessNow < imagePlaybackAccessUntil { return "valid" }
        if imagePlaybackAccessTask != nil { return "pending" }
        if imagePlaybackAccessUntil > 0 { return "expired" }
        return imagePlaybackAccessRetry > 0 ? "failed" : "unknown"
    }
    #endif

    /// MainActor-only, no disk work. Renewal retains only the original unexpired lease.
    /// The caller separately enforces playing, pending-seek and visual coverage rules.
    func imagePlaybackAccessIsCurrent(for item: AVPlayerItem, allowProactiveRenewal: Bool = false,
                                      onGrant: (@MainActor () -> Void)? = nil) -> Bool {
        let eligibility = imagePreviewEligibility(for: item, session: projectSession, generation: generation)
        guard eligibility == .validatedAtInstallation, let proof = appliedImagePreview else {
            #if DEBUG
            if let capture = SpectrumContinuityTrace.ownerCaptureID {
                let reason: Int64
                switch eligibility {
                case .absent: reason = 1
                case .pending: reason = 2
                case .invalidated: reason = 3
                case .cancelled: reason = 4
                case .failed: reason = 5
                case .validatedAtInstallation: reason = 6
                }
                SpectrumContinuityTrace.recordOwner(capture, 160, SpectrumContinuityTrace.lease, reason, SpectrumContinuityTrace.id(item))
            }
            #endif
            return false
        }
        let now = imagePlaybackAccessNow
        let authorized = now < imagePlaybackAccessUntil
        if imagePlaybackAccessTask != nil {
            #if DEBUG
            SpectrumContinuityTrace.record(11, SpectrumContinuityTrace.lease, authorized ? 3 : 1)
            #endif
            return authorized
        }
        // Only an active playback tick opts into periodic proactive renewal.
        // Explicit callers may still acquire an absent/expired lease.
        // A full valid reference check can take ~0.17 s for an admitted PNG.
        // Start the next check with enough lead; the original one-second expiry,
        // one-worker bound and failure retry deadline remain unchanged.
        if authorized && (!allowProactiveRenewal || now < imagePlaybackAccessUntil - Self.imageAccessRenewalLead) { return true }
        #if DEBUG
        SpectrumContinuityTrace.record(11, SpectrumContinuityTrace.lease, authorized ? 4 : 2, Int64(imagePlaybackAccessUntil * 1_000_000))
        #endif
        guard now >= imagePlaybackAccessRetry else { return authorized }
        let serial = imagePlaybackAccessSerial, snapshot = timeline, id = projectID
        let urls = imageSourceURLs, settings = settings
        #if DEBUG
        let traceCapture = SpectrumContinuityTrace.ownerCaptureID
        let traceLease = SpectrumContinuityTrace.next()
        SpectrumContinuityTrace.lease = traceLease
        SpectrumContinuityTrace.record(10, traceLease, Int64(now * 1_000_000), Int64((now + 1) * 1_000_000),
            Int64(serial), Int64(imageAccessRevision), Int64(projectSession), Int64(generation), Int64(appliedGeneration))
        SpectrumContinuityTrace.record(15, traceLease, SpectrumContinuityTrace.id(item), SpectrumContinuityTrace.id(proof.composition))
        #endif
        imagePlaybackAccessRetry = now + 0.75
        #if DEBUG
        imagePlaybackAccessChecksForTest += 1
        #endif
        imagePlaybackAccessTask = Task { @MainActor [weak self] in
            let worker = Task.detached(priority: .userInitiated) { () -> Bool in
                #if DEBUG
                let workerStart = traceCapture == nil ? 0 : ProcessInfo.processInfo.systemUptime
                var workerValid = false
                defer {
                    if let traceCapture {
                        let elapsed = ProcessInfo.processInfo.systemUptime - workerStart
                        SpectrumContinuityTrace.recordOwner(traceCapture, 161, traceLease, workerValid ? 1 : 0, Int64(elapsed * 1_000_000))
                    }
                }
                #endif
                do {
                    let project = try ProjectPersistence.make(timeline: snapshot, projectID: id, settings: settings)
                    let references = ProjectPersistence.references(snapshot).filter { $0.kind == .stillImage }
                    guard !references.isEmpty else { return false }
                    for reference in references {
                        try Task.checkCancellation()
                        guard let url = urls[reference.id] else { return false }
                        // Relative URLs may be readable under the owner's directory grant
                        // without yielding a new URL scope. Match the existing planner:
                        // balance any new lease, and require the actual full read to pass.
                        let scoped = url.startAccessingSecurityScopedResource()
                        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                        try await ProjectPersistence.validateImageReference(project, mediaID: reference.id, at: url)
                    }
                    try Task.checkCancellation()
                    #if DEBUG
                    workerValid = true
                    #endif
                    return true
                } catch { return false }
            }
            let valid = await withTaskCancellationHandler(operation: { await worker.value }, onCancel: { worker.cancel() })
            guard let self else { return }
            #if DEBUG
            if traceCapture == SpectrumContinuityTrace.ownerCaptureID {
                SpectrumContinuityTrace.record(12, traceLease, valid ? 1 : 0, Task.isCancelled ? 1 : 0)
            }
            #endif
            defer { self.imagePlaybackAccessTask = nil }
            #if DEBUG
            if valid { await self.imagePlaybackAccessPreparedForTest?() }
            #endif
            let publishedAt = self.imagePlaybackAccessNow
            if !valid || publishedAt >= now + 1 {
                self.imagePlaybackAccessRetry = max(self.imagePlaybackAccessRetry, now + 1)
            }
            guard !Task.isCancelled, serial == self.imagePlaybackAccessSerial,
                  self.player.currentItem === item, self.projectSession == proof.session,
                  self.generation == proof.generation, self.imageAccessRevision == proof.accessRevision,
                  self.currentPlan?.composition === proof.composition,
                  self.imagePreviewEligibility(for: item, session: proof.session, generation: proof.generation) == .validatedAtInstallation else {
                #if DEBUG
                self.imagePlaybackAccessStaleForTest += 1
                if traceCapture == SpectrumContinuityTrace.ownerCaptureID {
                    SpectrumContinuityTrace.record(14, traceLease)
                }
                if let traceCapture {
                    var mask: Int64 = 0
                    if Task.isCancelled { mask |= 1 }
                    if serial != self.imagePlaybackAccessSerial { mask |= 2 }
                    if self.player.currentItem !== item { mask |= 4 }
                    if self.projectSession != proof.session { mask |= 8 }
                    if self.generation != proof.generation { mask |= 16 }
                    if self.imageAccessRevision != proof.accessRevision { mask |= 32 }
                    if self.currentPlan?.composition !== proof.composition { mask |= 64 }
                    if self.imagePreviewEligibility(for: item, session: proof.session, generation: proof.generation) != .validatedAtInstallation { mask |= 128 }
                    SpectrumContinuityTrace.recordOwner(traceCapture, 162, traceLease, 4,
                        Int64((publishedAt - now) * 1_000_000), Int64((now + 1) * 1_000_000), mask)
                }
                #endif
                return
            }
            #if DEBUG
            if let traceCapture {
                SpectrumContinuityTrace.recordOwner(traceCapture, 162, traceLease, valid ? (publishedAt < now + 1 ? 1 : 3) : 2,
                    Int64((publishedAt - now) * 1_000_000), Int64((now + 1) * 1_000_000))
            }
            #endif
            if valid && publishedAt < now + 1 {
                self.imagePlaybackAccessUntil = now + 1
                onGrant?()
            } else {
                self.imagePlaybackAccessUntil = 0
                self.clearImagePlaybackSpectrum()
            }
            #if DEBUG
            if traceCapture == SpectrumContinuityTrace.ownerCaptureID {
                SpectrumContinuityTrace.record(13, traceLease, Int64(self.imagePlaybackAccessUntil * 1_000_000))
            }
            #endif
        }
        return authorized
    }

    /// Renewal lead before the one-second lease expires (provisional; 100 ms in SP-3C2-34, 250 ms since a153b99).
    /// The retry spacing (start + 0.75 s) makes the earliest renewal start exactly at this lead.
    static let imageAccessRenewalLead: Double = 0.25

    /// IMAGE-SPECTRUM-FLICKER-FIX-01: pure query for presentation retention. True only for the
    /// installed, validated item with an unexpired lease. Never starts validation; an expired lease
    /// or a pending check without an unexpired lease is not valid.
    func imageAccessIsValidNow(for item: AVPlayerItem) -> Bool {
        guard appliedImagePreview != nil,
              imagePreviewEligibility(for: item, session: projectSession, generation: generation) == .validatedAtInstallation
        else { return false }
        return imagePlaybackAccessNow < imagePlaybackAccessUntil
    }

    /// Seconds the current lease stays valid for this item (0 when not valid). Pure query.
    func imageAccessValidRemaining(for item: AVPlayerItem) -> TimeInterval {
        imageAccessIsValidNow(for: item) ? max(0, imagePlaybackAccessUntil - imagePlaybackAccessNow) : 0
    }

    /// IMAGE-SPECTRUM-FLICKER-FIX-01: one bounded paused renewal step for a visible paused Spectrum.
    /// Uses the existing worker, one-second lease, renewal lead and retry spacing; acquires when the
    /// lease is absent or expired (that check grants nothing until it succeeds). Failure clears the
    /// presentation through the existing path. Returns the delay until the next step, or nil when the
    /// installation is not validated (no further work).
    func renewPausedImageAccess(for item: AVPlayerItem) -> TimeInterval? {
        guard appliedImagePreview != nil,
              imagePreviewEligibility(for: item, session: projectSession, generation: generation) == .validatedAtInstallation
        else { return nil }
        _ = imagePlaybackAccessIsCurrent(for: item, allowProactiveRenewal: true)
        let now = imagePlaybackAccessNow
        if imagePlaybackAccessTask != nil { return 0.1 }
        let due = now < imagePlaybackAccessUntil
            ? max(imagePlaybackAccessUntil - Self.imageAccessRenewalLead, imagePlaybackAccessRetry)
            : imagePlaybackAccessRetry
        return max(0.02, due - now)
    }

    private func clearImagePlaybackSpectrum() {
        spectrumPreview.playback.stop(detachTiming: false)
        previewHost?.spectrumOverlay.invalidate()
    }

    private func invalidateImagePlaybackAccess() {
        #if DEBUG
        SpectrumContinuityTrace.record(16, SpectrumContinuityTrace.lease, Int64(imagePlaybackAccessSerial), Int64(imageAccessRevision), Int64(projectSession), Int64(generation))
        #endif
        let affectsImagePresentation = appliedImagePreview != nil || imagePlaybackAccessUntil > 0 || imagePlaybackAccessTask != nil
        imagePlaybackAccessSerial &+= 1
        imagePlaybackAccessUntil = 0
        // Preserve the store-wide start throttle across invalidation/replacement.
        imagePlaybackAccessTask?.cancel()
        if affectsImagePresentation { clearImagePlaybackSpectrum() }
    }

    private func invalidateImageEligibility(_ state: ImagePreviewEligibility) {
        invalidateImagePlaybackReconstruction()
        invalidateImagePlaybackAccess()
        appliedImagePreview = nil
        imageEligibilityState = state
    }

    @ObservationIgnored private var imagePreviewTask: Task<Void,Never>?
    @ObservationIgnored private var imagePreviewCache = InternalImagePreview.Cache()
    /// One replacement lifecycle, not a queue or an owner of retired items/images.
    @MainActor private final class ImagePlaybackReconstruction {
        let project: UUID
        let session, generation: Int
        weak var item: AVPlayerItem?
        var installed = false
        var seekToken: Int?
        var seekFinished: Bool?
        var itemObservation, statusObservation: NSKeyValueObservation?
        init(project: UUID, session: Int, generation: Int) {
            self.project = project; self.session = session; self.generation = generation
        }
    }
    @ObservationIgnored private var imagePlaybackReconstruction: ImagePlaybackReconstruction?
    private var pendingImagePlay: ImagePlaybackReconstruction?

    private func isCurrentImagePlaybackReconstruction(_ rebuilding: ImagePlaybackReconstruction) -> Bool {
        guard imagePlaybackReconstruction === rebuilding, rebuilding.project == projectID,
              rebuilding.session == projectSession, rebuilding.generation == generation,
              !editorClosedByUser, !discardConfirmed, pendingImageRelinkID == nil else { return false }
        if rebuilding.installed {
            guard let item = rebuilding.item else { return false }
            return player.currentItem === item
        }
        return player.currentItem == nil
    }

    /// An older task/observer may retire only its own lifecycle, never the next one.
    private func invalidateImagePlaybackReconstruction(_ expected: ImagePlaybackReconstruction? = nil) {
        if let expected, imagePlaybackReconstruction !== expected { return }
        pendingImagePlay = nil
        imagePlaybackReconstruction?.itemObservation = nil
        imagePlaybackReconstruction?.statusObservation = nil
        imagePlaybackReconstruction = nil
    }

    private func finishImagePlaybackReconstruction(_ rebuilding: ImagePlaybackReconstruction) {
        guard imagePlaybackReconstruction === rebuilding else { return }
        guard isCurrentImagePlaybackReconstruction(rebuilding) else {
            invalidateImagePlaybackReconstruction(rebuilding); return
        }
        guard let item = rebuilding.item else { return }
        guard item.status != .failed, rebuilding.seekFinished != false else {
            invalidateImagePlaybackReconstruction(rebuilding); return
        }
        guard rebuilding.seekFinished == true else { return }
        guard rebuilding.seekToken == seekToken else {
            invalidateImagePlaybackReconstruction(rebuilding); return
        }
        // KVO supplies a readiness event if the exact seek finishes before status.
        guard item.status == .readyToPlay else { return }
        guard imagePreviewEligibility(for: item, session: rebuilding.session,
                                      generation: rebuilding.generation) == .validatedAtInstallation else {
            invalidateImagePlaybackReconstruction(rebuilding); return
        }
        let shouldPlay = pendingImagePlay === rebuilding
        invalidateImagePlaybackReconstruction(rebuilding)
        if shouldPlay {
            #if DEBUG
            imagePlayIntentApplicationsForTest += 1
            #endif
            startPlayback()
        }
    }
    #if DEBUG || OTF_PREVIEW_COMPAT_TESTS
    @ObservationIgnored var imageSourceValidatedForTest: ((UUID) -> Void)?
    @ObservationIgnored var imagePreviewPreparedForTest: ((Int) async -> Void)?
    @ObservationIgnored var imagePreviewSeekCompletedForTest: ((Int, Bool) async -> Void)?
    @ObservationIgnored private(set) var imagePreviewStaleDropsForTest = 0
    func imagePreviewCacheStatisticsForTest() async -> InternalImagePreview.Cache.Statistics {
        await imagePreviewCache.statistics
    }
    #endif
    #if DEBUG
    var imagePlayIntentPendingForTest: Bool { pendingImagePlay != nil }
    @ObservationIgnored private(set) var imagePlayIntentApplicationsForTest = 0
    #endif

    /// 타임라인이 바뀌면 composition을 다시 만들고 오래된 결과는 버린다.
    func timelineChanged() {
        imagePreviewError = nil
        restoreImageRelinkBindings()
        if Self.imageImportEnabled && InternalImagePreview.containsImages(timeline) {
            // Registered images can exist without any timeline clips. Import, Undo of
            // the first insertion and reopen must leave an empty Preview, not ask the
            // image planner to construct a zero-duration playback item.
            if timeline.durationFrames == 0 {
                imagePreviewTask?.cancel()
                pauseForEdit()
                #if DEBUG
                generationReasonForTrace = "timelineChanged.imageEmpty"
                #endif
                generation += 1; seekToken &+= 1
                invalidateImageEligibility(.absent)
                refreshAssets(refreshSpectrum: false)
                currentPlan = nil; appliedVideoSnap = nil
                player.currentItem?.cancelPendingSeeks()
                #if DEBUG
                diagnosticsDetachCurrentItem("nil:missingMedia")
                #endif
                player.replaceCurrentItem(with: nil)
                previewHost?.setSubtitles([], durationFrames: 0, fps: Double(settings.fps), item: nil)
                previewHost?.spectrumOverlay.invalidate(forgetFrame: true)
                appliedGeneration = generation
                playhead = 0
                dropStill(reason: "image"); updateWindowDocumentState()
                return
            }
            if stillReleaseGeneration != nil { dropStill(reason: "image") }   // task 225: 이미지 경로는 정지 화면을 내리지 않으므로 대기 중 덮개를 먼저 내린다
            rebuildInternalImagePreview(); return
        }
        imagePreviewTask?.cancel()
        invalidateImageEligibility(.absent)
        refreshAssets(refreshSpectrum:false) // Metadata/cache refresh does not render or filter the Timeline.
        guard supportedProductionTimeline(ProductionContent(timeline)) != nil else { return }
        updateWindowDocumentState()
        playhead = min(playhead, timeline.durationFrames)
        if revalidateCoverForTimelineChange() { return }   // task 240: an unpublished edit cover follows this change now (regenerated once)
        #if DEBUG
        generationReasonForTrace = "timelineChanged"
        #endif
        generation += 1
        // 찾을 수 없는 원본의 클립은 프리뷰에서 빼고(검정·무음) 화면에 따로 표시한다. 편집 상태는 그대로다.
        let g = generation, snap = timeline.excludingMedia(missingUsedMedia), media = mediaByID, s = settings
        guard !snap.isEmpty else {
            previewHost?.spectrumOverlay.invalidate(forgetFrame: true)
            currentPlan = nil
            #if DEBUG
            diagnosticsDetachCurrentItem("nil:emptyTimeline")
            #endif
            player.replaceCurrentItem(with: nil)
            appliedVideoSnap = nil
            previewHost?.setSubtitles([], durationFrames: 0, fps: Double(s.fps), item: nil)
            appliedGeneration = g
            dropStill(reason: "emptyTimeline")
            return
        }
        // Overlay-only edits: preserve the player item when ALL video/audio inputs and full duration match.
        // Spectrum items/lane metadata do not feed the video composition; subtitles retain their existing refresh path.
        // An in-flight rebuild or drag still must settle through the existing rebuild path.
        if let prev = appliedVideoSnap, appliedGeneration == g - 1, stillReleaseGeneration == nil, let item = player.currentItem,
           prev == Self.previewVideoInputs(snap) {
            currentPlan?.subtitles = snap.renderedSubtitles
            previewHost?.setSubtitles(snap.renderedSubtitles, durationFrames: snap.durationFrames, fps: Double(s.fps), item: item)
            appliedGeneration = g
            previewHost?.spectrumOverlay.refresh()
            #if DEBUG
            subtitleOnlyRefreshes += 1
            EditTrace.record("rebuild.overlayOnly", g: g)
            #endif
            return
        }
        previewHost?.spectrumOverlay.invalidate(forgetFrame: true)
        #if DEBUG
        // Task 216 (L-4 D4/D5, `-OTFPreviewDiagnostics` only): item-reconstruction start. The footprint is taken before the start time so
        // that its own cost stays outside the timed interval. Only timestamps are added below: no await, ordering or cancellation change.
        let diagRebuildStartFootprint: SharedFramePreviewDiagnostics.Footprint? = SharedFramePreviewDiagnostics.isEnabled ? SharedFramePreviewDiagnostics.physicalFootprint() : nil
        let diagRebuildStart: UInt64? = SharedFramePreviewDiagnostics.isEnabled ? SharedFramePreviewDiagnostics.now() : nil
        #endif
        #if DEBUG
        EditTrace.record("rebuild.start", g: g, detail: "playhead=\(playhead) releaseTarget=\(stillReleaseGeneration.map(String.init) ?? "nil")")
        #endif
        Task {
            do {
                let plan = try await CompositionPlanner.plan(snap, media: media, settings: s)
                #if DEBUG
                let diagPlannedAt: UInt64? = diagRebuildStart != nil ? SharedFramePreviewDiagnostics.now() : nil
                #endif
                #if DEBUG
                if let d = self.testRebuildDelay[g] { try? await Task.sleep(nanoseconds: d) }
                if self.testRebuildFailure.contains(g) { throw NSError(domain: "OTFInjectedRebuildFailureForTest", code: g) }   // task 225 G4
                #endif
                guard g == self.generation else {
                    Self.log.debug("stale rebuild dropped")
                    #if DEBUG
                    self.staleRebuildsDropped += 1
                    EditTrace.record("rebuild.discard", g: g, detail: "stage=plan current=\(self.generation)")
                    #endif
                    return
                }
                #if DEBUG
                // P1(D-051): 플래그가 꺼져 있으면 아무 작업도 하지 않는다(대기 지점도 없음). 켜져 있으면 계획 전체를 적응하고,
                // 적격하지 않거나 실패하면 이 항목 전체가 기존 video composition을 쓴다(항목 안에서 경로를 바꾸지 않는다).
                var p1Path: PreviewRenderPath = .legacyFlagDisabled
                var p1VideoComposition = plan.renderingVideoComposition   // task 251: 제품 합성기(원본 색 → BT.709, 가장자리 전체)
                var diagSelectedAt: UInt64?   // task 216: set only when the P1 selection ran and diagnostics are on
                if Self.productionPreviewP1Enabled && plan.hasVideo {
                    let selection = await SharedFramePreview.select(plan: plan, enabled: true)
                    if diagRebuildStart != nil { diagSelectedAt = SharedFramePreviewDiagnostics.now() }
                    self.selectionReturnedHookForTest?(g)   // task 252 A7(자체 검사 전용, 일반 실행에서는 nil)
                    if let d = self.testSelectionDelay[g] { try? await Task.sleep(nanoseconds: d) }   // task 252 A7: 대체된 선택을 늦게 도착시킨다
                    guard g == self.generation else {   // 적응 중에 더 새 편집이 왔다: 오래된 항목·경로를 설치하지 않는다
                        Self.log.debug("stale P1 selection dropped")
                        if SharedFramePreviewDiagnostics.isEnabled {
                            SharedFramePreviewDiagnostics.log.info("stale P1 selection dropped generation=\(g, privacy: .public) current=\(self.generation, privacy: .public) path=\(String(describing: selection.path), privacy: .public)")
                        }
                        EditTrace.record("rebuild.discard", g: g, detail: "stage=p1Selection current=\(self.generation)")
                        self.staleSelectionDroppedHookForTest?(g, [selection.videoComposition, plan.composition])   // task 252 A7
                        self.staleRebuildsDropped += 1
                        return
                    }
                    p1Path = selection.path
                    if case .sharedFrameP1 = selection.path { p1VideoComposition = selection.videoComposition }   // 부적격·실패: 제품 렌더링 composition 그대로
                    if case .legacyAdaptationFailed(let detail) = p1Path { Self.log.error("P1 adaptation failed: \(detail, privacy: .public)") }
                }
                #endif
                self.currentPlan = plan
                let item = AVPlayerItem(asset: plan.composition)
                #if DEBUG
                if plan.hasVideo { item.videoComposition = p1VideoComposition }   // 플래그 꺼짐·부적격·실패: plan.renderingVideoComposition 그대로
                #else
                if plan.hasVideo { item.videoComposition = plan.renderingVideoComposition }   // 소리 파일만 있으면 영상 트랙이 없다(검정). task 251: 제품 합성기
                #endif
                item.audioMix = plan.audioMix   // 오디오 레인 음량(A-014, 내보내기와 같은 믹스)
                #if DEBUG
                self.itemCreatedHookForTest?(item, g)   // 진단 전용: 새 항목에 비디오 출력을 붙인다(일반 실행에서는 nil)
                #endif
                #if DEBUG
                self.diagnosticsDetachCurrentItem("replace")
                EditTrace.record("rebuild.replaceCall", g: g, item: item)   // task 229: immediately before the replacement call (KVO follows)
                #endif
                self.player.replaceCurrentItem(with: item)
                self.previewHost?.noteItemInstalled(item)   // task 225: 표시 준비 사건을 이 설치에 묶는다
                #if DEBUG
                EditTrace.record("rebuild.install", g: g, item: item, detail: "path=\(String(describing: p1Path)) hasVideo=\(plan.hasVideo)")
                let diagInstalledAt: UInt64? = diagRebuildStart != nil ? SharedFramePreviewDiagnostics.now() : nil   // task 216: right after the replacement call
                self.previewRenderPath = PreviewRenderPathRecord(generation: g, itemID: ObjectIdentifier(item), path: p1Path)   // 실제로 설치한 항목
                if SharedFramePreviewDiagnostics.isEnabled, let installed = self.installedPreviewRenderPath {   // 실제 설치 상태(지금 항목과 같을 때만)
                    SharedFramePreviewDiagnostics.log.info("installed item=\(String(UInt(bitPattern: installed.itemID.hashValue), radix: 16), privacy: .public) generation=\(installed.generation, privacy: .public) p1Flag=\(Self.productionPreviewP1Enabled, privacy: .public) hasVideo=\(plan.hasVideo, privacy: .public) path=\(String(describing: installed.path), privacy: .public) t=\(SharedFramePreviewDiagnostics.now(), privacy: .public)")
                }
                if let diagRebuildStart, let diagPlannedAt, let diagInstalledAt {   // task 216 (L-4 D4/D5): one line per installed rebuild
                    let footprint = SharedFramePreviewDiagnostics.physicalFootprint()
                    let itemHex = String(UInt(bitPattern: ObjectIdentifier(item).hashValue), radix: 16)
                    let selectNs = diagSelectedAt.map { "\($0 &- diagPlannedAt)" } ?? "none"
                    let selectedT = diagSelectedAt.map { "\($0)" } ?? "none"
                    let pathText = String(describing: p1Path)
                    SharedFramePreviewDiagnostics.log.info("l4 rebuild installed generation=\(g, privacy: .public) item=\(itemHex, privacy: .public) path=\(pathText, privacy: .public) startT=\(diagRebuildStart, privacy: .public) plannedT=\(diagPlannedAt, privacy: .public) selectedT=\(selectedT, privacy: .public) installedT=\(diagInstalledAt, privacy: .public) planNs=\(diagPlannedAt &- diagRebuildStart, privacy: .public) selectNs=\(selectNs, privacy: .public) startToInstallNs=\(diagInstalledAt &- diagRebuildStart, privacy: .public) footprintBytes[start,installed]=[\(diagRebuildStartFootprint?.description ?? "none", privacy: .public),\(footprint.description, privacy: .public)]")
                }
                #endif
                self.appliedVideoSnap = Self.previewVideoInputs(snap)
                self.previewHost?.setSubtitles(snap.renderedSubtitles, durationFrames: snap.durationFrames, fps: Double(s.fps), item: item)
                #if DEBUG
                self.itemReplacements += 1
                #endif
                self.seekToken &+= 1
                let seekToken = self.seekToken, frame = self.playhead
                if self.isPlaying { self.observeEnd(item, allowEndPreview: frame < snap.durationFrames) }
                let finishSeek: @MainActor (Bool) -> Void = { [weak host = self.previewHost] finished in
                    host?.subtitleSeekFinished(token: seekToken, frame: frame, finished: finished)
                }
                self.previewHost?.subtitleSeekRequested(token: seekToken, frame: frame)
                let finished = await self.player.seek(to: s.time(frame), toleranceBefore: .zero, toleranceAfter: .zero)
                #if DEBUG
                EditTrace.record("rebuild.seekDone", g: g, item: item, detail: "finished=\(finished) frame=\(frame) current=\(g == self.generation)")
                #endif
                if g == self.generation {
                    self.appliedGeneration = g
                    #if DEBUG
                    EditTrace.record("rebuild.applied", g: g, item: item)
                    #endif
                    self.releaseStillIfDue(g, item: item, hasVideo: plan.hasVideo)   // 정지 화면은 새 항목이 표시될 준비가 된 뒤에 내린다
                    finishSeek(finished)
                    #if DEBUG
                    if self.pendingPreviewRebuild { self.pendingPreviewRebuild = false; self.timelineChanged() }   // 이전 경로 재현용
                    #endif
                }
            } catch {
                #if DEBUG
                EditTrace.record("rebuild.failure", g: g, detail: "current=\(g == self.generation) error=\(error)")
                #endif
                guard g == self.generation else { return }
                self.dropStill(reason: "failure")
                self.statusMessage = "프리뷰를 만들지 못했습니다: \(error)"
            }
        }
    }

    func applyImageAvailability(_ available: Bool, id: UUID, snapshot: Timeline, session: Int, generation: Int) {
        guard !Task.isCancelled, generation == self.generation, session == projectSession else { return }
        let wasAvailable = missingMedia[id] == nil
        guard available != wasAvailable,
              let revision = ProjectPersistence.imageRevision(snapshot, mediaID: id),
              revision == ProjectPersistence.imageRevision(timeline, mediaID: id) else { return }

        imageAccessRevision &+= 1
        if !available || appliedImagePreview != nil { invalidateImageEligibility(.invalidated) }
        let reason = available ? nil : "이미지 원본을 검증하지 못했습니다(없음·권한·변경)."
        missingMedia[id] = reason
        // A later timeline rebuild can restore this revision's access binding again.
        if let index = imageRelinkBindings.firstIndex(where: { $0.id == id && $0.revision == revision }) {
            imageRelinkBindings[index].missing = reason
        }
    }

    /// Separate opt-in preview capability. Never passes the export eligibility gate.
    /// Serial task chaining keeps canceled decodes/plans from accumulating resources.
    private func rebuildInternalImagePreview() {
        invalidateImageEligibility(.pending)
        refreshAssets(refreshSpectrum:false)
        let previous=imagePreviewTask
        previous?.cancel()
        #if DEBUG
        generationReasonForTrace = "imagePreviewRebuild"
        #endif
        pauseForEdit();generation += 1;seekToken &+= 1
        let g=generation,session=projectSession,snap=timeline,media=mediaByID,s=settings,resolved=imageSourceURLs,cache=imagePreviewCache
        appliedVideoSnap=nil;currentPlan=nil
        player.currentItem?.cancelPendingSeeks()
        player.replaceCurrentItem(with:nil)
        previewHost?.setSubtitles([],durationFrames:0,fps:Double(s.fps),item:nil)
        previewHost?.spectrumOverlay.invalidate(forgetFrame:true)
        dropStill();updateWindowDocumentState()
        playhead=min(playhead,snap.durationFrames)
        let rebuilding = ImagePlaybackReconstruction(project: projectID, session: session, generation: g)
        imagePlaybackReconstruction = rebuilding
        rebuilding.itemObservation = player.observe(\.currentItem, options: [.new]) { [weak self, weak rebuilding] _, _ in
            Task { @MainActor [weak self, weak rebuilding] in
                if let rebuilding { self?.finishImagePlaybackReconstruction(rebuilding) }
            }
        }
        imagePreviewTask=Task { @MainActor [weak self] in
            await previous?.value
            guard let self,!Task.isCancelled,g==self.generation,session==self.projectSession else{return}
            do {
                let plan=try await InternalImagePreview.plan(snap,media:media,enabled:Self.imageImportEnabled,settings:s,resolvedImages:resolved,cache:cache) { id, available in
                    self.applyImageAvailability(available, id: id, snapshot: snap, session: session, generation: g)
                    #if DEBUG || OTF_PREVIEW_COMPAT_TESTS
                    if available { self.imageSourceValidatedForTest?(id) }
                    #endif
                }
                let accessRevision = self.imageAccessRevision
                #if DEBUG || OTF_PREVIEW_COMPAT_TESTS
                await self.imagePreviewPreparedForTest?(g)
                #endif
                guard !Task.isCancelled,g==self.generation,session==self.projectSession else{
                    #if DEBUG || OTF_PREVIEW_COMPAT_TESTS
                    self.imagePreviewStaleDropsForTest += 1
                    #endif
                    self.invalidateImagePlaybackReconstruction(rebuilding)
                    return
                }
                let item=AVPlayerItem(asset:plan.composition);item.videoComposition=plan.videoComposition;item.audioMix=plan.audioMix
                rebuilding.item = item; rebuilding.installed = true
                self.currentPlan=plan;self.player.replaceCurrentItem(with:item)
                rebuilding.statusObservation = item.observe(\.status, options: [.initial, .new]) { [weak self, weak rebuilding] _, _ in
                    Task { @MainActor [weak self, weak rebuilding] in
                        if let rebuilding { self?.finishImagePlaybackReconstruction(rebuilding) }
                    }
                }
                self.previewHost?.setSubtitles(snap.renderedSubtitles,durationFrames:snap.durationFrames,fps:Double(s.fps),item:item)
                self.seekToken &+= 1
                let token=self.seekToken,frame=min(self.playhead,max(0,snap.durationFrames-1))
                rebuilding.seekToken = token
                self.previewHost?.subtitleSeekRequested(token:token,frame:frame)
                let finished=await self.player.seek(to:s.time(frame),toleranceBefore:.zero,toleranceAfter:.zero)
                #if DEBUG || OTF_PREVIEW_COMPAT_TESTS
                await self.imagePreviewSeekCompletedForTest?(g, finished)
                #endif
                guard !Task.isCancelled,g==self.generation,session==self.projectSession,self.player.currentItem === item else{
                    self.invalidateImagePlaybackReconstruction(rebuilding); return
                }
                self.appliedGeneration=g
                if finished, plan.isImagePreviewOnly, self.currentPlan?.composition === plan.composition,
                   accessRevision == self.imageAccessRevision {
                    self.appliedImagePreview = AppliedImagePreview(item: item, composition: plan.composition,
                        session: session, generation: g, accessRevision: accessRevision)
                    self.imageEligibilityState = .validatedAtInstallation
                } else {
                    self.invalidateImageEligibility(.invalidated)
                }
                self.previewHost?.subtitleSeekFinished(token:token,frame:frame,finished:finished)
                self.previewHost?.spectrumOverlay.refresh()
                rebuilding.seekFinished = finished
                self.finishImagePlaybackReconstruction(rebuilding)
            } catch {
                guard !Task.isCancelled,g==self.generation,session==self.projectSession else{return}
                self.invalidateImageEligibility(.failed)
                Self.trace.error("image preview error: \(String(describing: error), privacy: .private)")
                self.imagePreviewError = "이미지 프리뷰를 표시할 수 없습니다: \(Self.imagePreviewFailureText(error)). 프로젝트와 클립은 유지했습니다."
            }
        }
    }

    /// Observe this playback run and seek. A queued notification from an earlier
    /// run on the same AVPlayerItem must not authorize its last Spectrum frame.
    private func observeEnd(_ item: AVPlayerItem, allowEndPreview: Bool) {
        if let o = endObserver { NotificationCenter.default.removeObserver(o) }
        endObservationSerial &+= 1
        let serial = endObservationSerial, token = seekToken, session = projectSession
        endObserver = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self, weak item] _ in
            MainActor.assumeIsolated {
                guard let self, let item, self.isPlaying, self.player.currentItem === item,
                      self.endObservationSerial == serial, self.seekToken == token, self.projectSession == session else { return }
                let position = item.currentTime(), itemEnd = item.duration
                if self.player.rate != 0, position.isNumeric, itemEnd.isNumeric, position < itemEnd { return }
                let end = self.timeline.durationFrames
                // Transport still stops normally for a shorter/unsupported composition.
                // Only an item that finished at the exact project boundary can authorize a raster.
                let authorizesEnd = allowEndPreview && position == self.settings.time(end) && itemEnd == self.settings.time(end)
                self.setPlaying(false, retainingNaturalEnd: authorizesEnd)
                self.playhead = end
                if authorizesEnd {
                    self.previewHost?.spectrumOverlay.naturalPlaybackEnded(item: item)
                }
                self.previewHost?.spectrumOverlay.releaseUnclaimedNaturalEnd()
            }
        }
    }

    /// Reuse the bounded live access worker for image compositions. A short play
    /// may finish while its first check is still pending. Its eventual grant applies
    /// only to the same installation. Audio identity is checked again by the overlay.
    func imageAccessAtNaturalEnd(for item: AVPlayerItem) async -> Bool {
        guard currentPlan?.isImagePreviewOnly == true else { return true }
        if imagePlaybackAccessIsCurrent(for: item) { return true }
        await imagePlaybackAccessTask?.value
        return imagePreviewEligibility(for: item, session: projectSession, generation: generation) == .validatedAtInstallation
            && imagePlaybackAccessNow < imagePlaybackAccessUntil
    }

    func togglePlay() { playbackRequested ? pause() : play() }
    func play() {
        #if DEBUG
        if SpectrumContinuityTrace.ownerEnabled, !playbackRequested {
            SpectrumContinuityTrace.startOwnerCapture()
            SpectrumContinuityTrace.ownerSnapshot("beforePlay", store: self)
        }
        SpectrumContinuityTrace.record(60, Int64(playhead), Int64(projectSession), Int64(generation))
        #endif
        commitInlineEditIfAny()   // 프리뷰 위 글 편집을 먼저 확정(§44)
        guard !timeline.isEmpty else { return }
        if let rebuilding = imagePlaybackReconstruction {
            guard isCurrentImagePlaybackReconstruction(rebuilding) else {
                invalidateImagePlaybackReconstruction(rebuilding); return
            }
            if pendingImagePlay !== rebuilding { pendingImagePlay = rebuilding }
            finishImagePlaybackReconstruction(rebuilding)
            return
        }
        guard canRequestPlayback, player.currentItem != nil else { return }
        startPlayback()
    }
    private func startPlayback() {
        if playhead >= timeline.durationFrames { seek(to: 0) }
        if let item = player.currentItem { observeEnd(item, allowEndPreview: true) }
        let pausedFrame = previewHost?.spectrumOverlay.confirmedFrame
        player.play(); setPlaying(true, startFrame: pausedFrame == playhead ? pausedFrame : nil)
        guard let frame = pausedFrame, frame == playhead, let host = previewHost,
              host.window != nil, !host.isShowingStill, !host.hasPendingSpectrumSeek,
              gestureBase == nil, !relinkInProgress, appliedGeneration == generation,
              let item = player.currentItem, item.status == .readyToPlay,
              timeline.spectra.contains(where: { $0.visible(atFrame: frame) }) else { return }
        let run = endObservationSerial, token = seekToken, g = generation
        let epoch = spectrumPreview.epoch, revision = spectrumPreview.revision
        let prepare: @MainActor () -> Void = { [weak self, weak host, weak item] in
            guard let self, let host, let item, self.isPlaying, run == self.endObservationSerial,
                  token == self.seekToken, g == self.generation, self.player.currentItem === item,
                  self.spectrumPreview.epoch == epoch, self.spectrumPreview.revision == revision,
                  self.previewHost === host, host.window != nil, !host.hasPendingSpectrumSeek,
                  !host.isShowingStill, self.gestureBase == nil, !self.relinkInProgress,
                  SpectrumPlaybackTiming.frame(item.currentTime(), duration: self.timeline.durationFrames) == frame else { return }
            self.spectrumPreview.playback.prepareStartingFrame(frame, timeline: self.timeline)
        }
        // An image project with a cold access lease can prepare on grant, even
        // before the first display tick. The worker never blocks audio transport.
        if !InternalImagePreview.containsImages(timeline) || imagePlaybackAccessIsCurrent(for: item, onGrant: prepare) {
            prepare()
        }
    }
    func pause() {
        #if DEBUG
        SpectrumContinuityTrace.record(61, Int64(playhead), Int64(projectSession), Int64(generation))
        #endif
        let wasPlaying = isPlaying
        previewHost?.spectrumOverlay.discardNaturalEnd()
        let awaitingImage = imagePlaybackReconstruction != nil
        pendingImagePlay = nil
        player.pause()
        // The Pause position is unchanged: the frame containing the paused player time.
        let target = min(settings.frame(containing: player.currentTime()), timeline.durationFrames)
        let seeks = wasPlaying && !timeline.spectra.isEmpty && previewHost?.hasPendingSpectrumSeek == false
        // PAUSE-FLICKER-FIX-01: only a Pause that issues its own exact seek may offer that target to the
        // overlay; the overlay keeps the playing presentation only if it shows exactly this frame.
        var offer = target
        #if DEBUG
        if let hook = pauseOfferFrameForTest { offer = hook(target) } // retention offer only, never the playhead
        #endif
        setPlaying(false, pauseFrame: seeks ? offer : nil)
        // A nil or not-yet-sought replacement has no authoritative playhead yet.
        if awaitingImage && !wasPlaying { return }
        playhead = target
        if seeks { seek(to: playhead, pauseOwned: true) }
    }
    #if DEBUG
    /// PAUSE-FLICKER-FIX-01 tests: substitutes the frame offered to the overlay (forces a mismatch).
    @ObservationIgnored var pauseOfferFrameForTest: ((Int) -> Int)?
    #endif
    func pauseForEdit() { pendingImagePlay = nil; if isPlaying { pause() } }
    func step(_ k: Int) { pauseForEdit(); seek(to: playhead + k) }
    @ObservationIgnored private(set) var seekToken = 0
    /// `pauseOwned` is set only by `pause()` for its own exact seek to the Pause position.
    func seek(to frame: Int, pauseOwned: Bool = false) {
        finishSpectrumNumericScrubIfAny()
        #if DEBUG
        SpectrumContinuityTrace.record(62, Int64(frame), Int64(projectSession), Int64(generation))
        #endif
        // An external seek supersedes an installed replacement's initial seek.
        // Planning without an item still uses the latest playhead at installation.
        if let rebuilding = imagePlaybackReconstruction, rebuilding.installed {
            invalidateImagePlaybackReconstruction(rebuilding)
        }
        if hasPendingSubtitleEdits, frame != playhead { commitInlineEditIfAny() }   // 재생 헤드를 옮기면 글 편집 확정(§44)
        let f = max(0, min(frame, timeline.durationFrames))
        #if DEBUG
        EditTrace.record("seek.request", detail: "from=\(playhead) to=\(f) pendingRelease=\(stillReleaseGeneration != nil) showing=\(previewHost?.isShowingStill ?? false) gesture=\(gestureBase != nil)")
        #endif
        // task 225: 해제 대기 중인 덮개는 지금 재생 헤드 프레임이다. 다른 프레임으로 가면 덮개가 틀린 프레임이 되므로 내린다(끌기 중 무대는 그대로).
        // task 244 (S3): an edit cover that still owns the wait (or an unpublished cover, followed below) is regenerated for the latest seek instead.
        if f != playhead, stillReleaseGeneration != nil, gestureBase == nil, !coverOwnsReleasePendingSeek(to: f) { dropStill(reason: "seek") }
        previewHost?.spectrumOverlay.flushPendingStyleBeforeTransition()
        // 프리뷰 자막 창에 탐색 시작·끝(완료·취소)을 번호와 함께 알린다(§49.6, Codex 검토): 탐색이 끝날 때까지 화면은 이전에 끝난 탐색의 프레임이라
        // 그 프레임과 아직 끝나지 않은 탐색의 프레임에 보이는 자막 그림을 놓지 않는다. 재생 헤드를 바꾸기 전에 알린다(재생 헤드 didSet이 창을 맞춘다).
        seekToken &+= 1
        let token = seekToken
        if isPlaying, let item = player.currentItem {
            observeEnd(item, allowEndPreview: f < timeline.durationFrames)
        }
        let host = previewHost
        // The host retires frame approval and output before the exact seek.
        // A hostless seek still fences playback.
        if host == nil { spectrumPreview.playback.stop() }
        // PAUSE-FLICKER-FIX-01: bind a Pause retention to this exact seek before the host's seek
        // request runs; any other seek (or a different frame) still clears there as before.
        if pauseOwned { previewHost?.spectrumOverlay.claimPauseSeek(token: token, frame: f) }
        previewHost?.subtitleSeekRequested(token: token, frame: f)
        playhead = f
        coverFollowSeek()   // task 237 (S3b) / task 240 / task 244: an edit cover still being decoded follows this seek (same-turn seeks coalesced; regenerate within the budget of 2, else withdraw)
        nonisolated(unsafe) let seekDone: (Bool) -> Void = { [weak host] finished in
            MainActor.assumeIsolated { host?.subtitleSeekFinished(token: token, frame: f, finished: finished) }
        }
        player.seek(to: settings.time(f), toleranceBefore: .zero, toleranceAfter: .zero) { finished in
            DispatchQueue.main.async { seekDone(finished) }
        }
    }

    /// 재생 중에만 디스플레이 유휴 절전을 막는다(E3-1: 디스플레이가 꺼지면 화면 표시가 멈춤).
    /// `startFrame` and `retainingNaturalEnd` only let the overlay keep an exactly matching
    /// presentation across this edge. Every other transition clears it as before.
    private func setPlaying(_ p: Bool, startFrame: Int? = nil, retainingNaturalEnd: Bool = false, pauseFrame: Int? = nil) {
        if !p { pendingImagePlay = nil }
        if p { previewHost?.spectrumOverlay.flushPendingStyleBeforeTransition() }
        if let host = previewHost, host.window != nil, let item = player.currentItem {
            spectrumPreview.playback.prepareForTransition(item: item, view: host)
        } else { spectrumPreview.playback.stop() }
        if p || isPlaying {
            if p { previewHost?.spectrumOverlay.beginPlaybackTransition(at: startFrame) }
            else if retainingNaturalEnd { previewHost?.spectrumOverlay.suspendForNaturalEnd() }
            else if let pauseFrame { previewHost?.spectrumOverlay.suspendForPause(at: pauseFrame) }
            else { previewHost?.spectrumOverlay.invalidate(forgetFrame: true) }
        }
        isPlaying = p
        previewHost?.spectrumOverlay.updatePlaybackLink()
        #if DEBUG
        if SpectrumContinuityTrace.ownerCapturing {
            SpectrumContinuityTrace.record(64, p ? 1 : 0, Int64(playhead), Int64(projectSession), Int64(generation),
                                           SpectrumContinuityTrace.id(player.currentItem), Int64(player.timeControlStatus.rawValue))
            SpectrumContinuityTrace.ownerSnapshot(p ? "playing" : "paused", store: self)
        }
        #endif
        if p, sleepAssertion == 0 {
            IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                        "ON THE FRAME playback" as CFString, &sleepAssertion)
        } else if !p, sleepAssertion != 0 {
            IOPMAssertionRelease(sleepAssertion); sleepAssertion = 0
        }
    }

    #if OTF_PREVIEW_COMPAT_TESTS
    /// Isolated native clock experiment only. Not installed in normal or image-import builds.
    func installClockCompatibilityForTest(timeline t: Timeline, media: [MediaAsset], item: AVPlayerItem) {
        pauseForEdit()
        generation += 1; seekToken &+= 1
        previewHost?.spectrumOverlay.invalidate(forgetFrame:true)
        history = EditHistory(t)
        assetCache = Dictionary(uniqueKeysWithValues:media.map { ($0.url.standardizedFileURL.path,$0) })
        refreshAssets(refreshSpectrum:false)
        spectrumPreview.update(timeline:t,media:media)
        player.replaceCurrentItem(with:item)
        appliedGeneration = generation
        previewHost?.setSubtitles(t.renderedSubtitles,durationFrames:t.durationFrames,fps:30,item:item)
    }
    #endif

    // MARK: 내보내기

    func presentExportPanel() {
        commitInlineEditIfAny()   // 프리뷰 위 글 편집을 먼저 확정(§44)
        guard !fileCommandBlocked() else { return }
        if let r = exportBlockReason { presentAlert(AlertInfo(title: "내보낼 수 없습니다", message: r)); return }
        guard canExport else { return }
        pauseForEdit()
        let p = NSSavePanel()
        p.allowedContentTypes = [.mpeg4Movie]
        p.nameFieldStringValue = projectName + ".mp4"
        p.canCreateDirectories = true
        p.message = "내보낼 위치를 고르세요(1920×1080, 30 fps, H.264/AAC MP4)."
        let missingFonts = missingSubtitleFonts   // 없는 글꼴: 막지 않고 알린다(시스템 글꼴로 그림, 2026-10-22)
        if !missingFonts.isEmpty { p.message = (p.message ?? "") + "\n주의: 이 Mac에 없는 자막 글꼴(\(missingFonts.joined(separator: ", ")))은 시스템 글꼴로 그립니다." }
        #if DEBUG
        if let o = exportPanelOverrideForTest { o(); return }   // 자체 검사: 실제 저장 패널을 띄우지 않고 "패널을 띄우려 함"만 기록
        #endif
        guard runPanel(p) == .OK, let url = p.url else { return }
        // 저장 패널이 기존 파일 대치를 확인했으면 그 시점의 파일 식별을 기록한다.
        startExport(ExportDestination.fromSavePanel(url))
    }

    /// 내보내기 시작. 가져오는 중이면 끝난 뒤 시작한다(대기열, 일반 화면에서는 가져오는 동안 내보내기 단추가 꺼져 있다).
    func startExport(_ d: ExportDestination) {
        guard !discardConfirmed, !editorClosedByUser else { return }
        if InternalImagePreview.containsImages(timeline), let reason = exportBlockReason {
            presentAlert(AlertInfo(title:"내보낼 수 없습니다",message:reason)); return
        }
        pendingOps.append(.export(d))
        runNextOp()
    }

    /// 실제 내보내기 작업 시작. 경과 시간은 여기서(저장 패널을 닫은 뒤) 재기 시작해 준비·인코딩·검증·승격을 모두 포함하고,
    /// 성공·실패·취소가 끝난 시점에 멈춘다. 내보내기마다 추정을 새로 시작한다.
    private func beginExport(_ d: ExportDestination) {
        let imageExport = Self.imageImportEnabled && InternalImagePreview.containsImages(timeline)
        guard imageExport || supportedProductionTimeline(ProductionContent(timeline)) != nil else { runNextOp(); return }
        let snap = timeline, media = mediaByID, s = settings, sources = assets, options = exportOptions
        let imageURLs = imageSourceURLs
        exportEstimator.reset(at: monoSeconds())
        exportCancelling = false
        lastExportElapsed = nil
        exportPhase = .running(0)
        #if DEBUG
        exportProgressLog = []
        exportStageLog = [.preparing]
        #endif
        exportTask = Task {
            let outcome: ExportOutcome
            do {
                if imageExport {
                    outcome = await ExportService.exportImages(snap,media:media,enabled:Self.imageImportEnabled,
                        resolvedImages:imageURLs,to:d,settings:s,options:options,
                        stage:{ st in await MainActor.run { ProjectStore.shared.reportExportStage(st) } }) { p in
                            await MainActor.run { ProjectStore.shared.reportExportProgress(p) }
                        }
                } else {
                    let plan = try await CompositionPlanner.plan(snap, media: media, settings: s)   // 시작 시점 스냅샷
                    if Task.isCancelled { outcome = .cancelled } else {
                        outcome = await ExportService.export(plan, to: d, sources: sources, options: options,
                                                             stage: { st in await MainActor.run { ProjectStore.shared.reportExportStage(st) } }) { p in
                            await MainActor.run { ProjectStore.shared.reportExportProgress(p) }   // 순서대로 전달
                        }
                    }
                }
            } catch { outcome = Task.isCancelled ? .cancelled : .failed(.export("\(error)")) }
            let elapsed = exportEstimator.elapsed(at: monoSeconds())
            lastExportElapsed = elapsed
            exportPhase = .idle
            exportCancelling = false
            exportTask = nil
            let took = ClockText.format(elapsed)
            switch outcome {
            case .completed(let u):   // 검증·승격 성공 뒤에만(ExportService). 취소·실패는 완료 시트를 쓰지 않는다.
                presentAlert(AlertInfo(title: "내보내기 완료", message: "\(u.lastPathComponent)\n\n걸린 시간 \(took)", revealURL: u,
                                       completion: (u.lastPathComponent, "걸린 시간 \(took)")))
            case .cancelled: statusMessage = "내보내기를 취소했습니다(경과 \(took)). 대상 파일은 만들지 않았습니다."
            case .failed(let f): presentAlert(AlertInfo(title: "내보내기 실패", message: "\(f.description)\n\n경과 \(took)"))
            }
            runNextOp()
        }
    }
    func cancelExport() {
        pendingOps.removeAll { if case .export = $0 { return true }; return false }
        guard exportTask != nil else { return }
        exportCancelling = true
        exportTask?.cancel()
    }

    /// 단계 반영(ExportService가 순서대로 부른다). 추정 표시용이며 진행률은 바꾸지 않는다.
    private func reportExportStage(_ st: ExportStage) {
        guard case .running = exportPhase else { return }
        exportEstimator.setStage(st)
        #if DEBUG
        exportStageLog.append(st)
        #endif
    }

    // MARK: 닫기·종료 보호(저장 기능은 M1 범위 밖)

    enum CloseIntent { case window, quit, newProject, openProject }
    /// 버리면 잃는 편집 작업이 있는가: 마지막 저장(또는 연) 상태와 다르면(A-013). 내보낸 MP4는 프로젝트 저장이 아니다.
    var hasUnsavedWork: Bool { isDirty }
    /// 사용자가 "버리고 닫기/종료"를 고른 뒤(이 실행이 끝날 때까지 유지)
    @ObservationIgnored private(set) var discardConfirmed = false
    /// 닫기 확인이 떠 있거나 대기 중(같은 확인을 겹쳐 띄우지 않음)
    @ObservationIgnored private(set) var closePromptPending = false
    @ObservationIgnored private var closeGuard: WindowCloseGuard?

    /// 확인 없이 닫을 수 있는가
    var canCloseWithoutPrompt: Bool { discardConfirmed || (!hasUnsavedWork && exportPhase == .idle) }

    /// 저장하지 않은 변경이 있을 때의 확인(A-013): 저장 / 취소 / 저장 안 함. 새 프로젝트·열기·창 닫기·종료가 같은 처리를 쓴다.
    /// - 저장: 저장 패널(처음) 또는 현재 위치에 저장. 저장을 취소했거나 실패하면 이어지는 동작을 하지 않는다.
    /// - 저장 안 함: 변경을 버리고 진행. 취소(Esc): 아무것도 하지 않음.
    /// 창 닫기·종료는 진행 전에 진행 중인 가져오기·내보내기를 취소·정리한다(finishDiscard). proceed는 그 뒤에 불린다.
    func requestDiscard(_ intent: CloseIntent, proceed: @escaping @MainActor () -> Void, cancel: @escaping @MainActor () -> Void) {
        let closing = intent == .window || intent == .quit
        let go: @MainActor () -> Void = { [weak self] in
            guard let self else { return }
            if closing { self.discardConfirmed = true; self.finishDiscard(proceed) } else { proceed() }
        }
        if closing ? canCloseWithoutPrompt : !isDirty { go(); return }
        if closePromptPending { cancel(); return }
        closePromptPending = true
        pauseForEdit()
        let action: String
        switch intent {
        case .window: action = "창을 닫으면"
        case .quit: action = "종료하면"
        case .newProject: action = "새 프로젝트를 만들면"
        case .openProject: action = "다른 프로젝트를 열면"
        }
        var msg = "‘\(projectName)’에 저장하지 않은 변경 사항이 있습니다. 저장하지 않고 \(action) 마지막 저장 이후의 변경 사항이 사라집니다.\n\n내보낸 MP4는 프로젝트 저장이 아닙니다. 원본 파일과 이미 내보낸 파일은 그대로 남습니다."
        if exportPhase != .idle { msg += "\n\n진행 중인 내보내기는 취소되고 임시 파일은 정리됩니다. 대상 파일은 만들어지지 않습니다." }
        if importProgress != nil || !pendingOps.isEmpty { msg += "\n\n진행 중인 가져오기는 취소되고, 이번에 고른 파일은 추가되지 않습니다." }
        presentAlert(AlertInfo(title: "변경 사항을 저장할까요?", message: msg, buttons: ["저장", "취소", "저장 안 함"], destructiveIndex: 2, cancelIndex: 1, bringToFront: true,
                               onButton: { [weak self] i in
            guard let self else { return }
            self.closePromptPending = false
            // 확인 시트가 완전히 사라진 뒤에 잇는다(2026-10-11 소유자 보고 재현: 시트 끝 처리 안에서 바로 저장·열기 패널을 runModal 하면
            // 패널이 보이지 않은 채 곧바로(약 0.04 s) OK가 아닌 값으로 끝나, "저장"은 저장 취소로, "저장 안 함"은 열기 취소로 처리됐다)
            self.afterSheetSettles({
                switch i {
                case 0: self.saveProject { ok in if ok { go() } else { cancel() } }   // 저장 실패·취소면 진행하지 않음
                case 2: go()
                default: cancel()
                }
            }, abort: {
                // 앞의 시트·패널이 사라지지 않아 다음 패널을 띄울 수 없다: 고른 동작(저장·저장 안 함)을 하지 않고 취소와 같게 멈춘다
                cancel()
                self.statusMessage = "확인 창이 닫히지 않아 작업을 멈췄습니다. 현재 프로젝트와 변경 사항은 그대로입니다."
                self.presentAlert(AlertInfo(title: "작업을 계속할 수 없습니다",
                                            message: "앞의 확인 창이나 패널이 아직 닫히지 않아, 고른 동작(저장·저장 안 함)을 하지 않고 멈췄습니다.\n\n현재 프로젝트와 변경 사항은 그대로입니다. 열려 있는 창을 닫은 뒤 다시 시도하세요."))
            })
        }))
    }
    /// 확인 시트에서 고른 동작을 잇는다(2026-10-11). 편집기 창에 붙은 시트·보이는 시트 창·앱 모달이 모두 없어진 것을 확인한 뒤에만 f를 부른다
    /// (시트 처리기 안이나 다른 시트·패널이 떠 있는 동안 저장·열기 패널을 runModal 하면 패널이 보이지 않고 곧바로 끝났다).
    /// 사라짐은 처음엔 다음 주 대기열 차례에, 그 뒤 20 ms마다 확인한다. promptSettleTimeout 안에 사라지지 않으면 f를 부르지 않고 abort를 부른다
    /// (부르는 쪽이 취소와 같게 멈추고 상태를 푼다). f·abort는 합쳐 한 번만 불린다.
    private func afterSheetSettles(_ f: @escaping @MainActor () -> Void, abort: @escaping @MainActor () -> Void) {
        let deadline = Date().addingTimeInterval(Self.promptSettleTimeout)
        var finished = false, checks = 0
        func busy() -> Bool {
            #if DEBUG
            if promptSettleBlockedForTest { return true }
            #endif
            return editorWindow?.attachedSheet != nil || NSApp.modalWindow != nil || NSApp.windows.contains { $0.isSheet && $0.isVisible }
        }
        func check() {
            guard !finished else { return }
            checks += 1
            if !busy() {
                finished = true
                Self.trace.info("prompt continuation after sheet dismissed (checks \(checks, privacy: .public))")
                f()
            } else if Date() >= deadline {
                finished = true
                Self.trace.error("prompt continuation aborted: sheet or modal still present after \(Self.promptSettleTimeout, privacy: .public)s")
                abort()
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) { MainActor.assumeIsolated { check() } }
            }
        }
        DispatchQueue.main.async { MainActor.assumeIsolated { check() } }
    }
    #if DEBUG
    static var promptSettleTimeout: TimeInterval = 2
    /// 자체 검사 전용: 시트·패널이 사라지지 않는 상황을 흉내 낸다(시간 초과 → 중단 경로)
    @ObservationIgnored var promptSettleBlockedForTest = false
    #else
    static let promptSettleTimeout: TimeInterval = 2
    #endif
    /// 진행 중인 내보내기가 있으면 취소하고 정리(임시 디렉터리 삭제)가 끝난 뒤 proceed
    /// 진행 중인 가져오기도 취소하고(늦은 결과는 버림) 검사가 멈춘 뒤 proceed.
    private func finishDiscard(_ proceed: @escaping @MainActor () -> Void) {
        abandonBackgroundWork()
        releasePreviewForDisposal()   // D-071: 버리기·닫기가 확정됐다(내보내기 취소·정리는 위에서 따로 진행)
        guard exportPhase != .idle || importTask != nil else { proceed(); return }
        Task { @MainActor in
            while self.exportPhase != .idle || self.importTask != nil { try? await Task.sleep(nanoseconds: 20_000_000) }
            proceed()
        }
    }
    /// 대기 중 작업을 버리고 진행 중인 가져오기·내보내기를 취소한다(버리기·창 닫기)
    private func abandonBackgroundWork() {
        invalidateImagePlaybackReconstruction()
        pendingOps.removeAll()
        cancelImport()
        cancelExport()
    }
    /// D-071(task 254): 사용자가 편집기·프로젝트 버리기나 닫기를 확정한 뒤에만 부른다. 재생을 멈추고, 세대를 올려 진행 중인 계획·P1 선택·
    /// 이미지 재구성·탐색 결과가 항목을 다시 설치하지 못하게 하고(설치 전 `g == generation` 검사), 대기 중인 탐색을 취소한 뒤 Preview 항목을 뗀다.
    /// 항목과 그 composition·제품 합성기는 이 참조가 풀리면서 해제된다. 따로 소유하는 내보내기는 건드리지 않는다(취소·정리는 abandonBackgroundWork).
    /// 여러 번 불러도 같은 결과다(멈춘 재생, 비어 있는 항목). 확인 취소·최소화·초점 변경에서는 부르지 않는다.
    func releasePreviewForDisposal() {
        pauseForEdit()
        #if DEBUG
        generationReasonForTrace = "editorDisposal"
        #endif
        generation += 1; seekToken &+= 1
        imagePreviewTask?.cancel()
        invalidateImagePlaybackReconstruction()
        appliedVideoSnap = nil; currentPlan = nil
        player.currentItem?.cancelPendingSeeks()
        #if DEBUG
        if player.currentItem != nil { diagnosticsDetachCurrentItem("nil:editorDisposal") }
        previewDisposalsForTest += 1
        #endif
        player.replaceCurrentItem(with: nil)
        previewHost?.setSubtitles([], durationFrames: 0, fps: Double(settings.fps), item: nil)
        previewHost?.spectrumOverlay.invalidate(forgetFrame: true)
    }
    #if DEBUG
    /// 자체 검사 전용: releasePreviewForDisposal이 불린 횟수
    @ObservationIgnored private(set) var previewDisposalsForTest = 0
    /// 자체 검사 전용(task 254): 확정된 종료 요청을 한 번 붙잡는다. 설정돼 있으면 applicationShouldTerminate가 Preview 정리 뒤 이것을 부르고
    /// 이번 종료를 취소한다(검사가 해제를 관측한 뒤 직접 다시 끝낸다). 일반 실행에서는 nil.
    @ObservationIgnored var terminationRequestedHookForTest: (() -> Void)?
    #endif
    /// 창 닫기(닫기 단추, ⌘W, 모두 닫기 — 모두 windowShouldClose를 거친다)
    /// 편집기 창을 화면 앞으로(파일을 열며 실행했거나 Dock 아이콘을 눌렀는데 보이는 창이 없을 때).
    /// 파일을 열며 실행하면 창 복원 상태에 따라 편집기 창이 화면에 나오지 않는 경우를 자체 검사에서 보았다.
    @ObservationIgnored private var wantsEditorVisible = false
    @ObservationIgnored private var editorScenePresenter: (() -> Void)?
    @ObservationIgnored private var initialEditorPresentationPending = false

    /// The command view supplies the same SwiftUI scene action as File > New.
    /// Registration itself neither presents a window nor changes a project.
    func registerEditorScenePresenter(_ present: @escaping () -> Void) {
        guard editorScenePresenter == nil else { return }
        editorScenePresenter = present
        #if DEBUG
        AppDelegate.traceWindowLifecycle("register scene presenter")
        #endif
        fulfillInitialEditorPresentation()
    }

    func requestInitialEditorPresentation() {
        initialEditorPresentationPending = true
        fulfillInitialEditorPresentation()
    }

    private func fulfillInitialEditorPresentation() {
        guard initialEditorPresentationPending, let present = editorScenePresenter else { return }
        initialEditorPresentationPending = false
        // Run after scene/command registration; never repeat during later panels.
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.editorClosedByUser, !self.discardConfirmed,
                  NSApp.modalWindow == nil, self.editorWindow?.attachedSheet == nil else { return }
            #if DEBUG
            AppDelegate.traceWindowLifecycle("initial scene presentation")
            #endif
            if self.editorWindow == nil { present() }
            self.ensureEditorVisible()
        }
    }

    func ensureEditorVisible() {
        wantsEditorVisible = true
        guard let w = editorWindow else { return }   // 아직 없으면 붙을 때(attachEditorWindow) 앞으로
        if w.isMiniaturized { w.deminiaturize(nil) }
        NSApp.activate()
        w.makeKeyAndOrderFront(nil)
    }

    /// 사용자가 편집기 창을 닫았는가(확인했거나 확인이 필요 없던 닫기). 마지막 창 닫힘 뒤 종료 판단에 쓴다.
    @ObservationIgnored private(set) var editorClosedByUser = false

    func windowShouldClose(_ w: NSWindow, original: NSWindowDelegate?) -> Bool {
        commitInlineEditIfAny()   // 프리뷰 위 글 편집을 먼저 확정(§44)
        if canCloseWithoutPrompt, exportPhase == .idle {
            let ok = original?.windowShouldClose?(w) ?? true
            if ok { editorClosedByUser = true; abandonBackgroundWork(); releasePreviewForDisposal() }   // 닫힌 창에 가져오기 결과를 넣지 않는다. D-071: Preview 정리
            return ok
        }
        requestDiscard(.window, proceed: { [weak w] in w?.performClose(nil) }, cancel: {})
        return false
    }
    #if DEBUG
    /// 자체 검사 전용: 검사 끝에 앱을 끝낼 때 확인 없이 끝낸다
    func discardConfirmedForTest() { discardConfirmed = true }
    /// 자체 검사 전용: 확인 알림 없이 실제 버리기 처리(진행 중 작업 취소·정리 대기)만 한다. 앱을 끝내지 않는다.
    func discardWithoutPromptForTest(_ done: @escaping @MainActor () -> Void) { discardConfirmed = true; finishDiscard(done) }
    var closeGuardInstalled: Bool { editorWindow?.delegate === closeGuard && closeGuard != nil }
    #endif

    /// 진행률 반영(ExportService가 순서대로 부른다). 값을 고치지 않고 그대로 보인다.
    private func reportExportProgress(_ p: Double) {
        guard case .running = exportPhase else { return }
        exportPhase = .running(p)
        exportEstimator.record(progress: p, at: monoSeconds())
        #if DEBUG
        exportProgressLog.append(p)
        #endif
    }
    #if DEBUG
    /// 자체 검사 전용: 현재 내보내기에서 받은 진행률 순서
    var exportProgressLog: [Double] = []
    /// 자체 검사 전용: 현재 내보내기의 단계 순서
    var exportStageLog: [ExportStage] = []
    /// 진단 전용(A-010 프레임 0 조사): 새 프리뷰 항목이 만들어진 직후(교체 전) 불린다
    @ObservationIgnored var itemCreatedHookForTest: ((AVPlayerItem, Int) -> Void)?
    /// 진단 전용: 타임라인을 통째로 바꾼다(편집 기록 없이). 프리뷰 재구성은 일반 경로(timelineChanged)를 그대로 쓴다.
    func loadTimelineForTest(_ t: Timeline) { history.replaceWithoutUndo(t); timelineChanged() }
    /// 자체 검사 전용: 진행 카드 테두리와 편집기 루트 크기(가운데 배치 확인)
    @ObservationIgnored var progressCardFrame: CGRect = .zero   // 화면 갱신을 일으키지 않게 관찰 제외
    @ObservationIgnored var editorRootSize: CGSize = .zero
    #endif
}

/// 안전성(@unchecked Sendable): 주 스레드에서 불리는 로컬 이벤트 감시 안에서만 같은 스레드로 넘긴다.
private struct UncheckedEvent: @unchecked Sendable { let e: NSEvent; init(_ e: NSEvent) { self.e = e } }

/// 창 대리자 감싸기: windowShouldClose만 처리하고 다른 메시지는 원래(SwiftUI) 대리자에 넘긴다.
final class WindowCloseGuard: NSObject, NSWindowDelegate {
    weak var original: NSWindowDelegate?
    init(original: NSWindowDelegate?) { self.original = original }
    override func responds(to aSelector: Selector!) -> Bool {
        super.responds(to: aSelector) || (original?.responds(to: aSelector) ?? false)
    }
    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        (original?.responds(to: aSelector) ?? false) ? original : nil
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        MainActor.assumeIsolated { ProjectStore.shared.windowShouldClose(sender, original: original) }
    }
    /// 내보내기 완료 시트를 내용 영역 가운데에(다른 시트는 원래 대리자·기본 위치)
    func window(_ window: NSWindow, willPositionSheet sheet: NSWindow, using rect: NSRect) -> NSRect {
        if let r = MainActor.assumeIsolated({ ProjectStore.shared.alerts.sheetPosition(for: window, sheet: sheet) }) { return r }
        return original?.window?(window, willPositionSheet: sheet, using: rect) ?? rect
    }
}

// MARK: - 프로젝트 저장·열기·최근·재연결(A-013)

/// 최근 프로젝트(앱 설정, 프로젝트 파일 밖). 경로와 앱 범위 보안 북마크.
struct RecentProject: Codable, Equatable, Identifiable {
    var id: String { path }
    let path: String
    let name: String
    let bookmark: Data?
}

extension ProjectStore {
    static let projectType = UTType(exportedAs: "dev.ontheframe.project", conformingTo: .json)
    static let recentKey = "recentProjects", recentLimit = 10

    // MARK: 상태

    /// 프로젝트 미디어 목록에서 쓸 수 있는 원본(검사 결과)과 찾을 수 없는 원본을 다시 만든다
    func refreshAssets(refreshSpectrum: Bool = true) {
        let images = Set(ProjectPersistence.references(timeline).filter { $0.kind == .stillImage }.map(\.id))
        var list: [MediaAsset] = [], missing = missingMedia.filter { images.contains($0.key) }
        for r in timeline.media {
            if let a = assetCache[r.path] { list.append(a.withID(r.id)) } else { missing[r.id] = missingMedia[r.id] ?? "원본 파일을 찾을 수 없습니다." }
        }
        if list != assets { assets = list }
        if missing != missingMedia { missingMedia = missing }
        waveforms.retain(list)   // WAVEFORM-01: forget sources no longer in the project (or changed/relinked)
        previewHost?.spectrumOverlay.invalidate()
        spectrumPreview.update(timeline: timeline, media: assets)
        VideoCadenceIndex.shared.preload(assets) // REAL-MEDIA-FIX-01: sample tables for repeated-image timing
        previewHost?.spectrumOverlay.updatePlaybackLink()
        if refreshSpectrum { previewHost?.spectrumOverlay.refresh() }
    }
    /// 타임라인 클립이 쓰는 찾을 수 없는 원본
    var missingUsedMedia: Set<UUID> {
        guard !missingMedia.isEmpty else { return [] }
        return Set(missingMedia.keys).intersection((timeline.clips + timeline.audioClips).map(\.mediaID))
    }
    /// 재생 헤드 아래(모든 레인) 클립 중 찾을 수 없는 원본의 이름
    var missingNameAtPlayhead: String? {
        guard !missingMedia.isEmpty else { return nil }
        let ids = (timeline.clips + timeline.audioClips).filter { playhead >= $0.start && playhead < $0.end }.map(\.mediaID)
        return ids.first { missingMedia[$0] != nil }.flatMap { id in ProjectPersistence.references(timeline).first { $0.id == id }?.name }
    }
    /// 스펙트럼 항목이 있으면 내보낼 수 없는 이유(공개 Spectrum Export 미구현). 내보내기 단추는 이 이유가 있을 때 꺼지지 않고 눌러서 설명을 본다.
    var spectrumExportBlockReason: String? {
        timeline.spectra.isEmpty ? nil : "이 프로젝트에는 스펙트럼이 있어 아직 내보낼 수 없습니다. 스펙트럼 없이 내보내려면 스펙트럼을 삭제해 주세요."
    }
    /// 내보내기를 할 수 없는 이유(찾을 수 없는 원본, 또는 영상 원본이 하나도 없음)
    var exportBlockReason: String? {
        // 스펙트럼(SP-PUBLIC-UX-IMPLEMENT-04, 2026-11-23): 영상·이미지 프로젝트 모두 대상 파일을 고르기 전에 막는다(엔진 거부는 마지막 방어선으로 그대로).
        if let r = spectrumExportBlockReason { return r }
        let internalImages = Self.imageImportEnabled && InternalImagePreview.containsImages(timeline)
        if !internalImages {
            do { _ = try ProductionContent(timeline).supportedTimeline() }
            catch { return String(describing:error) }
        } else {
            if !missingMedia.isEmpty { return "원본 접근·검증이 필요해 이미지 프로젝트를 내보낼 수 없습니다." }
        }
        let names = timeline.media.filter { missingUsedMedia.contains($0.id) }.map(\.name)
        if !names.isEmpty { return "찾을 수 없는 원본 미디어(\(names.joined(separator: ", ")))가 있어 내보낼 수 없습니다. 파일 > 미디어 재연결…로 다시 연결하세요." }
        if !internalImages, !timeline.isEmpty, !timeline.media.contains(where: { $0.hasVideo && missingMedia[$0.id] == nil }) {
            return "영상 원본이 없어 내보낼 수 없습니다(소리 파일만 있음). 출력 영상(1920×1080)의 바탕을 만들 영상 파일을 하나 이상 가져오세요."
        }
        // 그리지 못하는 자막(2026-10-23): 내보내기 서비스도 같은 판정으로 대상 파일을 건드리기 전에 거부한다
        // 화면 갱신마다 불리므로 그림이 아니라 결과만 기억하는 판정을 쓴다(§49: 그림 캐시보다 많은 자막에서 매번 다시 그렸다)
        if let bad = timeline.renderedSubtitles.first(where: { SubtitleRenderer.shared.renderFailed($0) }) {
            return "그릴 수 없는 자막이 있어 내보낼 수 없습니다(\(settings.timecode(bad.start))에서 시작하는 자막). 그 자막의 글을 줄이거나 글자 크기를 줄이세요."
        }
        return nil
    }
    func updateWindowDocumentState() {
        guard let w = editorWindow else { return }
        if w.isDocumentEdited != isDirty { w.isDocumentEdited = isDirty }
        if w.representedURL != projectURL { w.representedURL = projectURL }
    }
    /// 프로젝트를 바꿀 수 있는가(가져오기·내보내기 중이면 아니다)
    func projectReplaceBlocked() -> Bool {
        guard openProgress != nil || openRequested || importProgress != nil || !pendingOps.isEmpty || exportPhase != .idle || relinkInProgress else { return false }
        // 재연결 확인 중(CP-04): 요청을 미루거나 재연결을 취소하지 않고 거절한다(확인이 끝나거나 실패하면 다시 쓸 수 있음)
        presentAlert(AlertInfo(title: "프로젝트를 바꿀 수 없습니다",
                               message: openProgress != nil || openRequested ? "다른 프로젝트를 여는 중입니다. 끝나거나 취소한 뒤 다시 시도하세요."
                                      : relinkInProgress ? Self.relinkBusyMessage
                                      : "가져오기 또는 내보내기가 진행 중입니다. 끝나거나 취소한 뒤 다시 시도하세요."))
        return true
    }
    func stopAllScopes() {
        spectrumColorEditing.retire()
        invalidateImageEligibility(.cancelled)
        imagePreviewTask?.cancel()
        // Old cancelled work may retain its own bounded cache until it drains;
        // a new/opened project never shares that representation owner.
        imagePreviewCache = InternalImagePreview.Cache()
        generation += 1 // Fence image decode/plan publication before source access ends.
        // Commit/termination only. Candidate validation must keep the old session alive.
        // Fence callbacks synchronously BEFORE old access ends; engine reset is queued.
        previewHost?.spectrumOverlay.invalidate(forgetFrame: true)
        spectrumPreview.resetProject()
        #if DEBUG
        spectrumLifecycleEventForTest?("oldInvalidated", scopedURLs.count)
        #endif
        for u in scopedURLs { stopPersistenceScope(u) }
        scopedURLs.removeAll()
        #if DEBUG
        spectrumLifecycleEventForTest?("oldScopesReleased", 0)
        #endif
    }

    // MARK: 새 프로젝트

    func requestNewProject(presentEditor: (() -> Void)? = nil) {
        commitInlineEditIfAny()   // 프리뷰 위 글 편집을 먼저 확정(§44)
        guard !fileCommandBlocked(), !projectReplaceBlocked() else { return }
        // Present before discard confirmation so an existing minimized window can
        // host its sheet. Scene creation is supplied by the SwiftUI command only
        // when no editor window is attached; transaction guards remain unchanged.
        ensureEditorVisible()
        if editorWindow == nil { presentEditor?() }
        requestDiscard(.newProject, proceed: { [weak self] in self?.resetProject() }, cancel: {})
    }
    /// 빈 프로젝트로(창 배치·최근 목록은 그대로)
    func resetProject() {
        stopAllScopes()
        replaceProject(timeline: Self.newProjectTimeline(), url: nil, id: UUID(), cache: [:], bookmarks: [:], missing: [:])
    }
    private func replaceProject(timeline t: Timeline, url: URL?, id: UUID, cache: [String: MediaAsset], bookmarks bm: [UUID: Data], missing: [UUID: String], relativePaths: [UUID: String] = [:], imageURLs: [UUID: URL] = [:], persistedFormat: Int? = nil) {
        #if DEBUG
        SpectrumContinuityTrace.ownerProjectWillChange(self)
        #endif
        cancelInFlightImageImport()   // 진행 중인 이미지 가져오기만(이전 프로젝트 대상). 열기 동안 대기한 가져오기는 새 프로젝트에 들어간다.
        pauseForEdit()
        interruptGesture(reason: "replaceProject", clearViewDrags: true)   // 끌기 중이면 취소하고 보기의 끌기 상태(옮기기 누름 대기 포함)도 지운다(D-031)
        inlineEdit = nil   // 남은 글 편집은 이 프로젝트에 넣지 않고 버린다(교체 요청 앞에서 이미 확정했다, §44)
        spectrumNumericScrub = nil
        spectrumLiveSession = nil
        colorSession = nil   // 색 조정 세션도 버린다(회차 확인으로 늦은 패널 값이 새 프로젝트를 바꾸지 않음)
        SubtitleRenderer.shared.removeAll()   // 이전 프로젝트의 자막 그림을 놓는다(§49: 캐시는 상한 안이지만 프로젝트를 바꾸면 쓸 일이 없다)
        panelTextCommit = nil   // 정보 패널 글 칸도(칸이 늦게 초점을 잃어도 회차 확인으로 넣지 않음)
        dropStill(reason: "project")
        history = EditHistory(t)
        savedTimeline = t
        LaneZoom.shared.reset()   // 레인 높이는 화면 상태: 새 프로젝트·열기마다 자동 맞춤으로(LANE-VERTICAL-ZOOM-01, 저장하지 않음)
        projectURL = url; projectID = id
        lastPersistedFormat = persistedFormat; formatWarningPending = false   // 새 프로젝트는 nil, 연 프로젝트는 그 파일의 형식(저장 형식 안내의 기준)
        projectSession += 1   // 같은 프로젝트를 다시 열어도 새 회차(그 전 회차에 묶인 확인은 동작하지 않음, CP-02)
        pendingImageRelinkID = nil
        relinkOp = nil        // 진행 중이던 재연결은 늦은 결과가 된다(CP-04, 바쁨 표식은 새 프로젝트에 남기지 않음)
        clipClipboard = nil   // 복사한 클립은 그 프로젝트에만(다른 프로젝트 미디어·권한을 다루지 않는다)
        assetCache = cache; bookmarks = bm; missingMedia = missing
        imageRelinkBindings.removeAll()
        self.relativePaths = relativePaths; imageSourceURLs = imageURLs
        refreshAssets(refreshSpectrum:false)
        if (try? ProductionContent(t).supportedTimeline()) == nil {
            currentPlan = nil; appliedVideoSnap = nil
            player.replaceCurrentItem(with:nil)
            previewHost?.setSubtitles([],durationFrames:0,fps:Double(settings.fps),item:nil)
            previewHost?.spectrumOverlay.invalidate(forgetFrame:true)
        }
        selection = nil; linkCandidate = nil; selectedLane = nil; statusMessage = nil
        seek(to: 0)
        timelineChanged()
        #if DEBUG
        spectrumLifecycleEventForTest?("projectInstalled", assets.count)
        #endif
    }

    // MARK: 저장

    /// 프로젝트 저장. 위치가 없거나 saveAs면 저장 패널. done(true)는 저장에 성공했을 때.
    /// 주의(2026-10-10 저장 실패 원인): `done?(writeProject(to: u))`처럼 쓰면 done이 nil일 때(메뉴·⌘S) Swift 선택적 호출이
    /// 인자 계산까지 건너뛰어 writeProject가 불리지 않는다. 결과를 먼저 계산한 뒤 done에 넘긴다.
    /// 사용자가 시작한 저장(메뉴·⌘S·⇧⌘S, done 없음)은 시트·알림·패널 중이면 하지 않는다(CP-03). done이 있는 호출은 확인 시트가 사라진 뒤 잇는
    /// 내부 흐름(저장 → 새 프로젝트·열기·닫기·종료)이라 막지 않는다.
    /// 저장 형식 안내(SP-PUBLIC-UX-IMPLEMENT-04, 2026-11-23 소유자 승인): 이 저장이 프로젝트를 형식 8(소리 계보·스펙트럼 레인) 또는 형식 11(스펙트럼 항목)로
    /// 처음 올리면 쓰기·저장 패널 앞에서 한 번 묻는다. "취소"면 아무것도 쓰지 않고 저장 위치·저장 상태·편집 내용이 그대로이며 done(false). "저장"이면 아래 기존 경로 그대로.
    func saveProject(saveAs: Bool = false, done: (@MainActor (Bool) -> Void)? = nil) {
        commitInlineEditIfAny()   // 프리뷰 위 글 편집을 먼저 확정(§44)
        if done == nil, fileCommandBlocked() { return }
        if formatWarningPending { done?(false); return }   // 안내가 떠 있거나 잇는 중: 겹친 저장은 하지 않는다
        if let target = Self.formatUpgradeNeedingWarning(target: saveTargetFormat(), last: lastPersistedFormat) {
            confirmFormatUpgrade(to: target) { [weak self] proceed in
                guard let self else { return }
                if proceed { self.performSave(saveAs: saveAs, done: done) } else {
                    self.statusMessage = "프로젝트 저장을 취소했습니다. 저장하지 않은 변경 사항은 그대로입니다."
                    done?(false)
                }
            }
            return
        }
        performSave(saveAs: saveAs, done: done)
    }
    /// 이 저장이 쓸 형식 버전: 실제 쓰기(writeProject)와 같은 판정(ProjectPersistence.make). 판정할 수 없으면 nil(안내하지 않고 기존 저장 경로가 오류를 알린다).
    func saveTargetFormat() -> Int? {
        (try? ProjectPersistence.make(timeline: timeline, projectID: projectID, settings: settings, bookmarks: bookmarks, relativePaths: relativePaths))?.version
    }
    /// 안내할 형식 올림: 쓸 형식이 8 또는 11이고, 마지막으로 저장된 형식이 없거나(새 프로젝트의 첫 저장) 그보다 낮을 때 그 형식. 같은 형식·더 낮은 형식으로의 저장은 nil.
    /// 8을 안내받은 프로젝트가 뒤에 11로 올라가면 다시 안내한다(8 < 11). 그 밖의 형식(5·6·7·이미지 9)은 안내 대상이 아니다.
    static func formatUpgradeNeedingWarning(target: Int?, last: Int?) -> Int? {
        // task 246 (R-54): format 12 (Analog Both direction) is announced the same way; 8/11 behaviour unchanged.
        guard let target, target == ProjectFile.spectrumVersion || target == ProjectFile.appearanceVersion || target == ProjectFile.directionVersion else { return nil }
        if let last, last >= target { return nil }
        return target
    }
    static let formatWarningTitle = "프로젝트 저장 형식 안내"
    static func formatWarningMessage(_ target: Int) -> String {
        let why = target == ProjectFile.directionVersion ? "Analog 양쪽 번갈아(Both) 방향의 스펙트럼이 들어 있어"
            : target == ProjectFile.appearanceVersion ? "스펙트럼이 들어 있어" : "자른 소리 클립의 연결 정보나 스펙트럼 레인이 들어 있어"
        return "이 프로젝트는 \(why) 새로운 저장 형식(형식 \(target))으로 저장됩니다. 이전 버전의 ON THE FRAME에서는 열리지 않을 수 있습니다.\n\n원본 미디어는 바뀌지 않습니다. \"취소\"를 누르면 아무것도 저장하지 않습니다."
    }
    /// 안내 시트. 처리는 시트가 완전히 사라진 뒤에 잇는다(저장 패널을 시트 처리기 안에서 띄우지 않게 — afterSheetSettles 주석 참조).
    /// 그 사이 프로젝트가 바뀌었으면(다른 회차) 저장하지 않는다.
    private func confirmFormatUpgrade(to target: Int, decide: @escaping @MainActor (Bool) -> Void) {
        formatWarningPending = true
        let session = projectSession
        presentAlert(AlertInfo(title: Self.formatWarningTitle, message: Self.formatWarningMessage(target), buttons: ["저장", "취소"], cancelIndex: 1, bringToFront: true,
                               onButton: { [weak self] i in
            guard let self else { return }
            guard i == 0, self.projectSession == session else { self.formatWarningPending = false; decide(false); return }
            self.afterSheetSettles({
                self.formatWarningPending = false
                decide(self.projectSession == session)
            }, abort: {
                self.formatWarningPending = false
                decide(false)
                self.statusMessage = "확인 창이 닫히지 않아 저장하지 않았습니다. 현재 프로젝트와 변경 사항은 그대로입니다."
            })
        }))
    }
    private func performSave(saveAs: Bool, done: (@MainActor (Bool) -> Void)?) {
        SaveTrace.note("saveProject saveAs=\(saveAs) hasURL=\(projectURL != nil) dirty=\(isDirty)")
        if let u = projectURL, !saveAs {
            let ok = writeProject(to: u)
            done?(ok)
            return
        }
        let p = NSSavePanel()
        p.allowedContentTypes = [Self.projectType]
        p.nameFieldStringValue = projectName + "." + ProjectFile.fileExtension
        p.canCreateDirectories = true
        p.message = "프로젝트를 저장할 위치를 고르세요. 원본 미디어는 복사하지 않고 위치만 기록합니다."
        #if DEBUG
        if let auto = savePanelAutoConfirmForTest {
            // 자체 검사: 실제 패널이 떠 있는 동안(모달 패널 실행 루프 모드) 위치·이름을 정하고 확인 단추(ok:)를 누른다.
            // 주 대기열 블록은 runModal 동안 돌지 않아 패널이 닫힌 뒤에 ok:를 불러 예외가 났다(진단 실행에서 확인).
            var step = 0
            let t = Timer(timeInterval: 0.5, repeats: true) { _ in
                MainActor.assumeIsolated {
                    guard p.isVisible, step < 4 else { return }
                    step += 1
                    if step == 2 { p.directoryURL = auto.directory; p.nameFieldStringValue = auto.name }
                    if step == 4 { SaveTrace.note("autoConfirm ok:"); p.ok(nil) }
                }
            }
            RunLoop.main.add(t, forMode: .modalPanel)
            autoConfirmTimer = t
        }
        #endif
        var resp: NSApplication.ModalResponse
        var chosen: URL?
        #if DEBUG
        if let injected = savePanelResultForTest {   // 자체 검사: 패널이 "확인 + 이 위치"를 돌려준 것과 같게(패널 뒤 경로 회귀)
            savePanelResultForTest = nil; resp = .OK; chosen = injected
        } else { panelWillRunForTest?(p); resp = runPanel(p); chosen = p.url }
        autoConfirmTimer?.invalidate(); autoConfirmTimer = nil
        #else
        resp = runPanel(p); chosen = p.url
        #endif
        SaveTrace.note("panel response=\(resp.rawValue) url=\(chosen?.path ?? "nil")")
        guard resp == .OK else {
            statusMessage = "프로젝트 저장을 취소했습니다. 저장하지 않은 변경 사항은 그대로입니다."
            done?(false); return
        }
        guard let u = chosen else {
            presentAlert(AlertInfo(title: "프로젝트를 저장하지 못했습니다", message: "저장 패널이 위치를 돌려주지 않았습니다. 다시 저장해 보세요. 편집 내용은 그대로입니다."))
            done?(false); return
        }
        let ok = writeProject(to: u)
        done?(ok)
    }

    /// 프로젝트 파일 쓰기: 원본 미디어 보호 → 북마크 → 임시 위치에 쓰기 → 원자적으로 옮기기. 실패하면 이전 파일·상태 그대로.
    @discardableResult
    func writeProject(to url: URL) -> Bool {
        let dest = url.standardizedFileURL
        let scoped = startPersistenceScope(dest)
        defer { if scoped { stopPersistenceScope(dest) } }
        if let reason = protectedProjectDestination(dest) {
            presentAlert(AlertInfo(title:"프로젝트를 저장할 수 없습니다",message:reason)); return false
        }
        // Candidate-only metadata: no bookmark/session mutation before a successful commit.
        let activeIDs = Set(ProjectPersistence.references(timeline).map(\.id))
        var candidateBookmarks = bookmarks.filter { activeIDs.contains($0.key) }
        var resolved = imageSourceURLs.filter { activeIDs.contains($0.key) }
        // Rebase even unavailable relative references from the old project location.
        // These are path hints, not probe validation or file-access grants.
        if let oldURL = projectURL {
            for record in ProjectPersistence.references(timeline) {
                if resolved[record.id] == nil, let hint = relativePaths[record.id] {
                    resolved[record.id] = oldURL.deletingLastPathComponent().appendingPathComponent(hint).standardizedFileURL
                }
            }
        }
        for a in assets {
            resolved[a.id] = a.url
            if let b = try? a.url.bookmarkData(options:[.withSecurityScope],includingResourceValuesForKeys:nil,relativeTo:nil) { candidateBookmarks[a.id] = b }
        }
        for (id,url) in imageSourceURLs where activeIDs.contains(id) {
            if let b = try? url.bookmarkData(options:[.withSecurityScope],includingResourceValuesForKeys:nil,relativeTo:nil) { candidateBookmarks[id] = b }
        }
        do {
            let project = try ProjectPersistence.make(timeline:timeline,projectID:projectID,settings:settings,bookmarks:candidateBookmarks,relativePaths:relativePaths.filter { activeIDs.contains($0.key) })
            let receipt = try ProjectPersistence.write(project,to:dest,resolvedURLs:resolved) {
                if let reason = self.protectedProjectDestination(dest) { throw ProjectPersistence.Failure.invalid(reason) }
                #if DEBUG
                if self.saveFailureForTest { self.saveFailureForTest = false; throw CocoaError(.fileWriteUnknown) }
                #endif
                #if DEBUG || OTF_PERSIST_TESTS
                try self.persistenceBeforeCommitForTest?()
                #endif
            }
            if let warning = receipt.postCommitWarning {
                let message = "프로젝트 파일 교체는 완료됐지만 후속 확인에 실패했습니다: \(warning)"
                statusMessage = message
                presentAlert(AlertInfo(title:"저장 후 확인이 필요합니다",message:message))
                return false // Do not proceed through a discard prompt as though verification succeeded.
            }
            projectURL = dest; savedTimeline = timeline; bookmarks = candidateBookmarks
            lastPersistedFormat = project.version   // 확인된 성공 뒤에만(실패·후속 확인 실패는 그대로)
            relativePaths = Dictionary(uniqueKeysWithValues:receipt.project.media.compactMap { r in r.relativePath.map { (r.id,$0) } })
            addRecent(dest); updateWindowDocumentState()
            statusMessage = "프로젝트를 저장했습니다: \(dest.lastPathComponent)"
            return true
        } catch {
            let what = String(describing:error)
            presentAlert(AlertInfo(title:"프로젝트를 저장하지 못했습니다",message:"\(dest.lastPathComponent): \(what)\n\n교체 전 실패입니다. 이전 파일과 편집 상태를 유지했습니다."))
            statusMessage = "프로젝트를 저장하지 못했습니다: \(what)"
            return false
        }
    }
    private func resolvePersistenceBookmark(_ data: Data, stale: inout Bool) throws -> URL {
        #if DEBUG || OTF_PERSIST_TESTS
        if let hook = persistenceBookmarkForTest { return try hook(data) }
        #endif
        return try URL(resolvingBookmarkData:data,options:[.withSecurityScope],relativeTo:nil,bookmarkDataIsStale:&stale)
    }
    private func startPersistenceScope(_ url: URL) -> Bool {
        #if DEBUG || OTF_PERSIST_TESTS
        if let hook = persistenceScopeStartForTest { return hook(url) }
        #endif
        return url.startAccessingSecurityScopedResource()
    }
    private func stopPersistenceScope(_ url: URL) {
        #if DEBUG || OTF_PERSIST_TESTS
        if let hook = persistenceScopeStopForTest { hook(url); return }
        #endif
        url.stopAccessingSecurityScopedResource()
    }
    /// 가져온 원본 미디어(같은 경로·심볼릭 링크·하드 링크)에는 프로젝트를 저장하지 않는다
    func protectedProjectDestination(_ dest: URL) -> String? {
        let d = dest.resolvingSymlinksInPath().path
        let did = FileIdentity.of(dest)
        let paths = assets.map { $0.url.standardizedFileURL } + Array(imageSourceURLs.values) + ProjectPersistence.references(timeline).map { URL(fileURLWithPath:$0.path) }
        for u in paths {
            if u.resolvingSymlinksInPath().path == d { return "‘\(u.lastPathComponent)’은(는) 프로젝트가 쓰는 원본 미디어입니다. 원본을 덮어쓰지 않도록 다른 이름을 고르세요." }
            if let did, let sid = FileIdentity.of(u), did.sameFile(as: sid) { return "고른 파일이 원본 미디어 ‘\(u.lastPathComponent)’와 같은 파일(링크)입니다. 다른 이름을 고르세요." }
        }
        return nil
    }

    // MARK: 오류 설명(SP-PUBLIC-REGRESSION-FIX-10, 2026-11-23)

    static let malformedProjectText = "프로젝트 파일이 손상되었거나 형식이 맞지 않습니다."
    /// 프로젝트를 읽은 뒤 해석하지 못했을 때 알림에 쓸 설명. 종류를 구분한다(모두 "손상"으로 묶지 않는다):
    /// - 더 새로운 형식·지원하지 않는 형식·내용 검증 실패: 엔진이 주는 설명 그대로(`ProjectFile.LoadError`, `ProjectPersistence.Failure`).
    /// - 디코더 오류(JSON이 아님, 필요한 값이 없거나 형식이 다름): 손상·형식 불일치. 디코더 원문(DecodingError)은 싣지 않는다.
    /// - 그 밖의 엔진 오류: 이전처럼 그 설명. 다만 디코더 원문이 그대로 든 설명은 손상·형식 불일치로 바꾼다.
    /// 파일 읽기 실패(없음·권한 등 입출력)는 이 함수가 아니라 읽기 단계에서 시스템 설명으로 따로 알린다.
    static func projectDecodeFailureText(_ error: Error) -> String {
        if let e = error as? ProjectFile.LoadError { return e.description }
        if let e = error as? ProjectPersistence.Failure { return e.description }
        if error is DecodingError { return malformedProjectText }
        let text = String(describing: error)
        return text.contains("DecodingError") ? malformedProjectText : text
    }
    /// 이미지 프리뷰 실패 설명: 오류의 지역화된 설명 그대로(끝 마침표만 뗀다 — 알림 글이 붙인다). 엔진의 두 번째 읽기 실패(`SecondReadFailure`)는
    /// 종류마다 설명(없음·권한 없음·검증 뒤 변경·디코딩 실패·자원·재확인 실패)을 지역화된 설명으로 내놓는다(InternalImagePreview.swift). 오류의 종류는 바꾸지 않는다.
    static func imagePreviewFailureText(_ error: Error) -> String {
        var text = error.localizedDescription
        while text.hasSuffix(".") { text.removeLast() }
        return text
    }

    // MARK: 열기

    /// 프로젝트 열기(메뉴·최근·Finder). url이 nil이면 열기 패널. 가져오기·내보내기 중이면 거절, 저장하지 않은 변경은 확인.
    /// 돌려주는 값: 열기 요청을 받아들였는가(거절되면 거짓 — 확인 창·패널 중이거나 다른 작업 중).
    @discardableResult
    func requestOpenProject(_ url: URL?, scoped: Bool = false) -> Bool {
        commitInlineEditIfAny()   // 프리뷰 위 글 편집을 먼저 확정(§44)
        guard !fileCommandBlocked(), !projectReplaceBlocked() else { if scoped { url?.stopAccessingSecurityScopedResource() }; return false }
        Self.trace.info("open requested fromRecent=\(url != nil, privacy: .public)")
        openRequested = true
        requestDiscard(.openProject, proceed: { [weak self] in
            guard let self else { return }
            var target = url
            if target == nil {
                #if DEBUG
                if let o = self.openPanelOverrideForTest { target = o(); Self.trace.info("open panel (test override) chosen=\(target != nil, privacy: .public)") }
                #endif
                if target == nil, !self.openPanelOverridden {
                    let p = NSOpenPanel()
                    p.allowedContentTypes = [Self.projectType]
                    p.allowsMultipleSelection = false
                    p.message = "열 프로젝트(.ontheframe)를 선택하세요."
                    #if DEBUG
                    self.panelWillRunForTest?(p)
                    #endif
                    let r = self.runPanel(p)
                    Self.trace.info("open panel response=\(r.rawValue, privacy: .public)")
                    // 취소·실패면 target이 nil로 남아 아래에서 열기 요청을 끝낸다. 2026-10-11 결함: 여기서 바로 return해
                    // openRequested가 남았고, 그 뒤 모든 열기·새 프로젝트가 "프로젝트를 바꿀 수 없습니다"로 거부되고 가져오기·내보내기가 대기열에 멈췄다.
                    if r == .OK, let u = p.url { target = u }
                }
            }
            guard let target else {
                Self.trace.info("open ended without a file (panel cancelled)")
                self.endOpenRequest(); return
            }
            self.openTask = Task { @MainActor in
                let ok = await self.openProject(at: target)
                if scoped, !ok { target.stopAccessingSecurityScopedResource() }
                if scoped, ok { self.scopedURLs.append(target) }   // 최근 목록 북마크로 연 프로젝트 파일: 프로젝트가 바뀔 때 멈춘다
                self.openTask = nil
                self.endOpenRequest(opened: ok)
            }
        }, cancel: { [weak self] in
            Self.trace.info("open cancelled at unsaved-changes prompt")
            self?.endOpenRequest()
            if scoped { url?.stopAccessingSecurityScopedResource() }
        })
        return true
    }
    #if DEBUG
    private var openPanelOverridden: Bool { openPanelOverrideForTest != nil }
    #else
    private var openPanelOverridden: Bool { false }
    #endif
    /// 프로젝트 열기 취소(원본 확인 중): 현재 프로젝트는 그대로, 늦게 끝난 확인 결과는 버린다
    func cancelOpen() {
        guard openProgress != nil else { return }
        openEpoch += 1
        openProgress?.cancelling = true
        openTask?.cancel()
        Self.trace.info("open cancel requested")
    }

    /// 전체를 읽고 검사한 뒤에만 현재 프로젝트를 바꾼다. 실패하면 알림만(현재 상태 그대로). 성공하면 true.
    /// 2026-10-11: 파일 읽기는 주 스레드 밖에서, 원본 확인은 진행 카드(단계·경과·취소)와 함께. 단계와 걸린 시간을 진단 기록에 남긴다(경로 없음).
    @discardableResult
    func openProject(at url: URL) async -> Bool {
        guard openProgress == nil else { return false }
        openEpoch += 1
        let epoch = openEpoch, t0 = monoSeconds(), s = settings, before = timeline, beforeSession = projectSession, beforeID = projectID
        let rootScoped = startPersistenceScope(url)
        var rootTransferred = false
        defer { if rootScoped && !rootTransferred { stopPersistenceScope(url) } }
        clearImportDone()
        openProgress = OpenProgress(stage: "프로젝트 파일 읽는 중", startedAt: t0)
        defer { openProgress = nil }   // 성공·실패·취소 모두(열기는 한 번에 하나: projectReplaceBlocked)
        func cancelled() -> Bool { epoch != openEpoch || Task.isCancelled }
        func abandon(_ scopes: [URL]) -> Bool {
            for u in scopes { stopPersistenceScope(u) }
            #if DEBUG
            spectrumLifecycleEventForTest?("candidateScopesReleased", scopes.count)
            #endif
            statusMessage = "프로젝트 열기를 취소했습니다. 현재 프로젝트는 그대로입니다."
            Self.trace.info("open abandoned (cancelled) after \(self.monoSeconds() - t0, format: .fixed(precision: 3), privacy: .public)s")
            return false
        }
        func fail(_ msg: String, _ stage: String) -> Bool {
            Self.trace.info("open failed at \(stage, privacy: .public) after \(self.monoSeconds() - t0, format: .fixed(precision: 3), privacy: .public)s")
            presentAlert(AlertInfo(title: "프로젝트를 열 수 없습니다", message: "\(url.lastPathComponent): \(msg)\n\n현재 프로젝트는 그대로입니다."))
            return false
        }
        Self.trace.info("open read start")
        let data: Data, decoded: ProjectPersistence.Project
        do { data = try await Task.detached { try Data(contentsOf: url) }.value } catch { return fail(error.localizedDescription, "read") }
        if cancelled() { return abandon([]) }
        Self.trace.info("open read bytes=\(data.count, privacy: .public) at \(self.monoSeconds() - t0, format: .fixed(precision: 3), privacy: .public)s")
        do { decoded = try ProjectPersistence.decode(data, settings:s) } catch {
            // 기술 오류 원문은 로그에만 남기고 알림에는 종류에 맞는 설명을 쓴다(SP-PUBLIC-REGRESSION-FIX-10).
            Self.trace.error("open decode error: \(String(describing: error), privacy: .private)")
            return fail(Self.projectDecodeFailureText(error), "decode")
        }
        // 스펙트럼(형식 8): 2026-10-25 SP-1A 1단계의 임시 열기 거부는 2B-1(2026-10-26)에서 뺐다 — 타임라인이 스펙트럼 레인·항목을 제 종류로
        // 읽기 전용 표시하고(2A), 엔진 편집·저장이 스펙트럼을 그대로 들고 간다. 검사는 decode 그대로(지원하지 않는 미래 형식·형식 7 이하의 형식 8 값·잘못된 값 거부).
        // 소스 키는 바꾸지 않는다(조각이 없으면 "소스 없음", 원본 파일이 없으면 missingMedia — 서로 다른 상태). 내보내기는 엔진이 계속 거부한다.
        Self.trace.info("open decoded version=\(decoded.version, privacy: .public) media=\(decoded.media.count, privacy: .public) clips=\(decoded.timeline.clips.count + decoded.timeline.audioClips.count, privacy: .public) at \(self.monoSeconds() - t0, format: .fixed(precision: 3), privacy: .public)s")
        openProgress?.total = decoded.media.count
        openProgress?.stage = "원본 미디어 확인 중"
        // 원본 미디어 찾기(북마크 → 프로젝트 기준 상대 경로 → 절대 경로). 찾지 못해도 편집 구조는 연다.
        var t = decoded.timeline
        var cache: [String: MediaAsset] = [:], bm: [UUID: Data] = [:], missing: [UUID: String] = [:], scopes: [URL] = []
        var imageURLs: [UUID: URL] = [:]
        let relative = Dictionary(uniqueKeysWithValues:decoded.media.compactMap { r in r.relativePath.map { (r.id,$0) } })
        let dir = url.deletingLastPathComponent()
        for (i, e) in decoded.media.enumerated() {
            if cancelled() { return abandon(scopes) }
            openProgress?.completed = i; openProgress?.currentName = e.name; openProgress?.stage = "원본 미디어 확인 중"
            let m0 = monoSeconds()
            #if DEBUG
            if probeDelayForTest > 0 { try? await Task.sleep(nanoseconds: probeDelayForTest) }
            #endif
            if let b = e.bookmark { bm[e.id] = b }
            var candidates: [(URL, Bool)] = []
            if let b = e.bookmark {
                var stale = false
                do {
                    let u = try resolvePersistenceBookmark(b,stale:&stale)
                    candidates.append((u,startPersistenceScope(u)))
                } catch let fatal as ProjectPersistence.Failure {
                    for u in scopes { stopPersistenceScope(u) }
                    return fail(fatal.description,"bookmark handling")
                } catch {
                    // Unavailable/stale OS bookmarks retain legacy relative/absolute fallback.
                    // They do not invalidate a portable missing-media document.
                }
            }
            if let rel = e.relativePath { candidates.append((dir.appendingPathComponent(rel).standardizedFileURL, false)) }
            candidates.append((URL(fileURLWithPath: e.path), false))
            var reason = "원본 파일을 찾을 수 없습니다(이동·삭제됐거나 접근 권한이 없음)."
            var found = false
            for (k, candidate) in candidates.enumerated() {
                var (u, started) = candidate
                if e.kind == .stillImage {
                    guard !found, !cancelled() else { if started { stopPersistenceScope(u) }; continue }
                    // A fallback may be readable only because the current session owns access.
                    // Acquire an independent candidate lease before releasing that session at commit.
                    if !started, let owned = scopedURLs.first(where: { $0.standardizedFileURL == u.standardizedFileURL }) {
                        guard startPersistenceScope(owned) else { continue }
                        u = owned; started = true
                    }
                    do {
                        try await ProjectPersistence.validateImageReference(decoded,mediaID:e.id,at:u)
                        if cancelled() { if started { stopPersistenceScope(u) }; continue }
                        imageURLs[e.id] = u
                        if started { scopes.append(u) }
                        found = true // Availability only. Persisted descriptor remains unverified in the Timeline.
                    } catch {
                        if started { stopPersistenceScope(u) }
                        reason = "이미지 원본을 검증하지 못했습니다(없음·권한·변경). 저장된 참조와 편집 구조는 유지했습니다."
                    }
                    continue
                }
                guard !found, !cancelled(), FileManager.default.isReadableFile(atPath: u.path), let a = try? await MediaProbe.inspect(u, settings: s, stage: { st in
                    Task { @MainActor [weak self] in
                        guard let self, epoch == self.openEpoch, self.openProgress?.completed == i else { return }
                        self.openProgress?.stage = "원본 미디어 확인 중 · " + st.label
                    }
                }) else {
                    if started { stopPersistenceScope(u) }; continue
                }
                Self.trace.info("open media#\(i + 1, privacy: .public) candidate\(k + 1, privacy: .public) inspected")
                let asset = a.withID(e.id)
                var ref = MediaRef(asset); ref.path = e.path   // 저장된 경로를 키로 쓴다(실제 위치는 검사 결과에)
                do {
                    t = try t.relinking(media: e.id, to: ref)
                    cache[e.path] = asset
                    if started { scopes.append(u) }
                    found = true
                } catch let err as EditError {
                    reason = "원본이 바뀌어 쓸 수 없습니다: \(err.description)"
                    if started { stopPersistenceScope(u) }
                } catch { if started { stopPersistenceScope(u) } }
            }
            if !found { missing[e.id] = reason }
            Self.trace.info("open media#\(i + 1, privacy: .public) \(found ? "found" : "missing", privacy: .public) in \(self.monoSeconds() - m0, format: .fixed(precision: 3), privacy: .public)s")
        }
        #if DEBUG
        await candidatePreparedForTest?(scopes.count)
        #endif
        #if DEBUG || OTF_PERSIST_TESTS
        do { try await persistenceCandidateForTest?(scopes.count) }
        catch { for u in scopes { stopPersistenceScope(u) }; return fail(String(describing:error),"candidate") }
        #endif
        if cancelled() { return abandon(scopes) }
        do { _ = try ProjectPersistence.make(timeline:t,projectID:decoded.projectID,settings:s,bookmarks:bm,relativePaths:relative) }
        catch { for u in scopes { stopPersistenceScope(u) }; return fail(String(describing:error),"candidate validation") }
        // 여는 동안 현재 프로젝트를 편집했으면 바꾸지 않는다(확인 없이 그 편집을 버리지 않게, 2026-10-11 리뷰)
        if gestureBase != nil || timeline != before || projectSession != beforeSession || projectID != beforeID {
            for u in scopes { stopPersistenceScope(u) }
            #if DEBUG
            spectrumLifecycleEventForTest?("candidateScopesReleased", scopes.count)
            #endif
            Self.trace.info("open abandoned (edited during open)")
            presentAlert(AlertInfo(title: "프로젝트를 열지 않았습니다", message: "여는 동안 현재 프로젝트가 바뀌었습니다. 변경 사항을 지키려고 \(url.lastPathComponent)을(를) 열지 않았습니다.\n\n현재 프로젝트는 그대로입니다. 다시 열어 주세요."))
            return false
        }
        stopAllScopes()
        scopedURLs = scopes
        if rootScoped { scopedURLs.append(url); rootTransferred = true }
        #if DEBUG
        spectrumLifecycleEventForTest?("candidateScopesTransferred", scopedURLs.count)
        #endif
        replaceProject(timeline: t, url: url.standardizedFileURL, id: decoded.projectID, cache:cache,bookmarks:bm,missing:missing,relativePaths:relative,imageURLs:imageURLs,persistedFormat:decoded.version)
        addRecent(url.standardizedFileURL)
        Self.trace.info("open applied missing=\(missing.count, privacy: .public) total \(self.monoSeconds() - t0, format: .fixed(precision: 3), privacy: .public)s")
        if !missing.isEmpty {
            let names = decoded.media.filter { missing[$0.id] != nil }.map(\.name)
            let guidance = decoded.media.contains(where: { $0.kind == .stillImage })
                ? "저장된 이미지 참조와 편집 구조는 보존했습니다. 미디어 목록의 재연결 버튼으로 JPEG/PNG 원본을 다시 선택하세요. 누락 원본을 복구하기 전에는 내보낼 수 없습니다."
                : "이 원본을 쓰는 구간은 프리뷰에서 비어 보이고, 내보내기는 다시 연결할 때까지 할 수 없습니다. 파일 > 미디어 재연결…을 쓰세요."
            presentAlert(AlertInfo(title:"찾을 수 없는 원본 미디어가 있습니다",message:"\(names.joined(separator:", "))\n\n편집 내용은 그대로 열었습니다. \(guidance)"))
        }
        return true
    }

    // MARK: 최근 프로젝트

    func loadRecents() {
        let d = EditorLayout.shared.defaults
        if let data = d.data(forKey: Self.recentKey), let list = try? JSONDecoder().decode([RecentProject].self, from: data) { recentProjects = list }
    }
    private func saveRecents() {
        if let data = try? JSONEncoder().encode(recentProjects) { EditorLayout.shared.defaults.set(data, forKey: Self.recentKey) }
    }
    /// 성공적으로 열거나 저장한 프로젝트만(맨 앞, 중복 없음, 최대 10개)
    func addRecent(_ url: URL) {
        let b = try? url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
        let item = RecentProject(path: url.standardizedFileURL.path, name: url.deletingPathExtension().lastPathComponent, bookmark: b)
        recentProjects = Array(([item] + recentProjects.filter { $0.path != item.path }).prefix(Self.recentLimit))
        saveRecents()
    }
    /// 목록만 지운다(프로젝트 파일은 그대로)
    func clearRecents() { recentProjects = []; saveRecents() }
    func openRecent(_ r: RecentProject) {
        guard !fileCommandBlocked() else { return }
        var stale = false
        if let b = r.bookmark, let u = try? URL(resolvingBookmarkData: b, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &stale),
           u.startAccessingSecurityScopedResource() {
            guard FileManager.default.isReadableFile(atPath: u.path) else {
                u.stopAccessingSecurityScopedResource(); recentUnavailable(r); return
            }
            requestOpenProject(u, scoped: true)
        } else if FileManager.default.isReadableFile(atPath: r.path) {
            requestOpenProject(URL(fileURLWithPath: r.path))
        } else { recentUnavailable(r) }
    }
    private func recentUnavailable(_ r: RecentProject) {
        presentAlert(AlertInfo(title: "최근 프로젝트를 열 수 없습니다",
                               message: "‘\(r.name)’을(를) 찾을 수 없거나 접근 권한이 없습니다. 이동·삭제됐을 수 있습니다. 프로젝트 열기…로 다시 고르거나 최근 프로젝트 > 목록 지우기로 정리하세요."))
    }

    // Each source revision keeps its own metadata while it remains undoable.
    // Scope leases remain session-owned and are released by stopAllScopes.
    struct ImageRelinkBinding {
        let id: UUID
        let revision: ProjectPersistence.ImageRevision
        let url: URL?
        let bookmark: Data?
        let relativePath: String?
        let projectURL: URL?
        var missing: String?
    }
    func rememberImageRelinkBinding(_ id: UUID) {
        guard let revision = ProjectPersistence.imageRevision(timeline,mediaID:id) else { return }
        imageRelinkBindings.removeAll { $0.id == id && $0.revision == revision }
        imageRelinkBindings.append(.init(id:id,revision:revision,url:imageSourceURLs[id],bookmark:bookmarks[id],relativePath:relativePaths[id],projectURL:projectURL,missing:missingMedia[id]))
    }
    func restoreImageRelinkBindings() {
        for binding in imageRelinkBindings where ProjectPersistence.imageRevision(timeline,mediaID:binding.id) == binding.revision {
            imageSourceURLs[binding.id] = binding.url
            bookmarks[binding.id] = binding.bookmark
            if let hint=binding.relativePath, let old=binding.projectURL, let current=projectURL {
                relativePaths[binding.id] = ProjectPersistence.relativePath(to:old.deletingLastPathComponent().appendingPathComponent(hint),from:current)
            } else { relativePaths[binding.id] = binding.relativePath }
            missingMedia[binding.id] = binding.missing
        }
    }
    func presentImageRelink(_ id: UUID) {
        guard Self.imageImportEnabled, !fileCommandBlocked(), !projectReplaceBlocked(),
              let ref=ProjectPersistence.references(timeline).first(where:{$0.id == id && $0.kind == .stillImage}) else { return }
        let session=projectSession
        let panel=NSOpenPanel()
        panel.allowedContentTypes=[.jpeg,.png];panel.allowsMultipleSelection=false
        panel.directoryURL=URL(fileURLWithPath:ref.path).deletingLastPathComponent()
        panel.message="‘\(ref.name)’ 대신 쓸 JPEG 또는 PNG를 고르세요. 클립과 편집 내용은 유지됩니다."
        #if DEBUG
        panelWillRunForTest?(panel)   // 자체 검사 전용: 이 패널을 띄우기 직전에 넘긴다(프로젝트 열기 패널과 같은 연결점). 보통 실행에서는 nil.
        #endif
        guard runPanel(panel) == .OK, let url=panel.url, session == projectSession else { return }
        Task { @MainActor in _ = await self.relinkStillImage(id,to:url) }
    }
    @discardableResult
    func relinkStillImage(_ id: UUID, to url: URL) async -> Bool {
        guard Self.imageImportEnabled, !Task.isCancelled, !fileCommandBlocked(), !projectReplaceBlocked(),
              !imageImportBusy, gestureBase == nil, (ProjectPersistence.imageRevision(timeline,mediaID:id) != nil) else { return false }
        let op=UUID(), session=projectSession, before=timeline
        relinkOp=op
        pendingImageRelinkID = id
        invalidateImagePlaybackAccess()
        let acquired=startPersistenceScope(url)
        var transferred=false
        defer {
            if acquired && !transferred { stopPersistenceScope(url) }
            if relinkOp == op {
                pendingImageRelinkID = nil
                relinkOp=nil
            }
        }
        func current() -> Bool {
            !Task.isCancelled && relinkOp == op && projectSession == session && timeline == before && gestureBase == nil && !openRequested && openProgress == nil && !discardConfirmed && !editorClosedByUser && exportPhase == .idle && exportTask == nil && importTask == nil && !imageImportBusy && pendingOps.isEmpty
        }
        do {
            // Native selection must create its own lease; never borrow the old source grant.
            guard acquired else { throw CocoaError(.fileReadNoPermission) }
            let old=try ProjectPersistence.make(timeline:before,projectID:projectID,settings:settings,bookmarks:bookmarks,relativePaths:relativePaths)
            let (candidate,change)=try await ProjectPersistence.relinkImage(old,mediaID:id,to:url)
            guard current() else { return false }
            if change.requiresNotification {
                var accepted: Bool?
                let prompt=AlertInfo(title:"이미지 크기·방향 변경",message:"기존 \(change.oldWidth)×\(change.oldHeight), 방향 \(change.oldOrientation) → 새 \(change.newWidth)×\(change.newHeight), 방향 \(change.newOrientation). 클립 길이와 변형 값은 유지하지만 화면 모습은 달라질 수 있습니다.",buttons:["재연결","취소"],cancelIndex:1,onButton:{ accepted = $0 == 0 })
                presentAlert(prompt)
                while accepted == nil && current() {
                    try? await Task.sleep(nanoseconds:10_000_000)
                }
                guard accepted == true, current() else {
                    if alert?.id == prompt.id { alerts.cancelCurrent() }   // 낡은 확인을 그 알림의 취소 단추로 치운다(승인 단추는 누르지 않음)
                    return false
                }
            }
            // A user confirmation can suspend arbitrarily: fully probe again before commit.
            try await ProjectPersistence.validateImageReference(candidate,mediaID:id,at:url)
            guard current() else { return false }
            let bookmark=try url.bookmarkData(options:[.withSecurityScope],includingResourceValuesForKeys:nil,relativeTo:nil)
            rememberImageRelinkBinding(id)
            pauseForEdit()
            history.apply(candidate.timeline,focus:selection)
            imageSourceURLs[id]=url;bookmarks[id]=bookmark;relativePaths[id]=nil;missingMedia[id]=nil
            scopedURLs.append(url);transferred=true
            rememberImageRelinkBinding(id)
            timelineChanged()
            statusMessage="‘\(url.lastPathComponent)’로 이미지를 다시 연결했습니다."
            return true
        } catch {
            if current() {
                let reason = (error as? EditError)?.description ?? error.localizedDescription
                presentAlert(AlertInfo(title:"이미지를 다시 연결할 수 없습니다",message:"\(url.lastPathComponent)을(를) 다시 연결하지 못했습니다: \(reason)\n기존 프로젝트는 유지했습니다."))
            }
            return false
        }
    }

    // MARK: 미디어 재연결

    /// 찾을 수 없는 원본 하나를 고른 파일로 다시 연결한다(실행 취소 한 단계). 모든 원본 구간이 새 파일 안에 있어야 한다(클립을 줄이지 않음).
    func relinkMedia(_ id: UUID) {
        if ProjectPersistence.references(timeline).contains(where: { $0.id == id && $0.kind == .stillImage }) {
            presentImageRelink(id)
            return
        }
        guard !fileCommandBlocked(), let r = timeline.media.first(where: { $0.id == id }) else { return }
        guard !relinkInProgress else { NSSound.beep(); statusMessage = Self.relinkBusyMessage; return }
        let p = NSOpenPanel()
        p.allowedContentTypes = [.movie, .audio]
        p.allowsMultipleSelection = false
        p.message = "‘\(r.name)’ 대신 쓸 파일을 고르세요(같은 원본, 길이 \(store_tc(r.frameCount)) 이상)."
        p.directoryURL = URL(fileURLWithPath: r.path).deletingLastPathComponent()
        guard runPanel(p) == .OK, let u = p.url else { return }
        Task { @MainActor in await self.relinkMedia(id, to: u) }
    }
    private func store_tc(_ f: Int) -> String { settings.timecode(f) }
    /// 진행 중인 재연결 확인(CP-04, 2026-10-12). 확인이 도는 동안(파일 검사부터 적용·거절까지) 이 작업의 표식이 있다.
    /// 프로젝트 교체 요청(새 프로젝트·열기·최근·Finder 열기)은 이 동안 거절한다(projectReplaceBlocked). 프로젝트가 강제로 바뀌면(replaceProject)
    /// 표식을 지워 그 작업은 늦은 결과가 된다. 작업은 끝날 때 자기 표식일 때만 지운다(이전 작업의 끝이 새 작업의 표식을 지우지 않음).
    var relinkInProgress: Bool { relinkOp != nil }
    static let relinkBusyMessage = "미디어 재연결 확인이 진행 중입니다. 끝난 뒤 다시 시도하세요."
    /// 재연결 실행(검사 → 실행 취소 가능한 변경). 성공하면 true.
    /// 다른 재연결 확인이 진행 중이면 시작하지 않는다(겹친 확인이 서로 덮어쓰지 않게, 상태 문구만).
    /// 적용 직전에 이 작업이 아직 현재인지(표식), 시작 때의 프로젝트 회차인지(같은 파일을 다시 연 경우 포함), 열기 요청·진행이 없는지,
    /// 대상 미디어가 아직 있는지 확인한다. 아니면 아무것도 바꾸지 않는다(늦은 결과, 상태 문구만, 오류 알림도 띄우지 않음).
    @discardableResult
    func relinkMedia(_ id: UUID, to url: URL) async -> Bool {
        if (ProjectPersistence.imageRevision(timeline,mediaID:id) != nil) { return await relinkStillImage(id, to:url) }
        guard relinkOp == nil else { statusMessage = Self.relinkBusyMessage; return false }
        let op = UUID(), session = projectSession
        relinkOp = op
        defer { if relinkOp == op { relinkOp = nil } }
        func current() -> Bool {
            relinkOp == op && projectSession == session && !openRequested && openProgress == nil && timeline.media.contains { $0.id == id }
        }
        func stale() -> Bool {
            statusMessage = "프로젝트가 바뀌어 다시 연결하지 않았습니다."
            Self.trace.info("relink result ignored (stale) sameSession=\(self.projectSession == session, privacy: .public)")
            return false
        }
        do {
            #if DEBUG
            let delay = max(probeDelayForTest, relinkDelayForTest)   // 자체 검사·수동 확인: 오래 걸리는 확인(경합 재현)
            if delay > 0 {
                if relinkDelayForTest > 0 { statusMessage = "재연결 확인 중…(Debug 수동 확인용 지연 \(relinkDelayForTest / 1_000_000_000)초)" }
                try? await Task.sleep(nanoseconds: delay)
            }
            #endif
            let a = try await MediaProbe.inspect(url, settings: settings).withID(id)
            // 검사 중 시작한 끌기가 끝날 때까지 기다린다(끌기 중 기록 변경은 precondition 실패, 2026-10-11 리뷰). 그사이 프로젝트가 바뀌면 그만둔다.
            while gestureBase != nil { try? await Task.sleep(nanoseconds: 50_000_000) }
            guard current() else { return stale() }
            let t = try timeline.relinking(media: id, to: MediaRef(a))
            assetCache[a.url.standardizedFileURL.path] = a
            missingMedia[id] = nil
            history.apply(t, focus: selection)
            timelineChanged()
            statusMessage = "‘\(url.lastPathComponent)’로 다시 연결했습니다."
            return true
        } catch let e as EditError {
            guard current() else { return stale() }
            presentAlert(AlertInfo(title: "다시 연결할 수 없습니다", message: e.description)); return false
        } catch let e as ProbeError {
            guard current() else { return stale() }
            presentAlert(AlertInfo(title: "다시 연결할 수 없습니다", message: e.description)); return false
        } catch {
            guard current() else { return stale() }
            presentAlert(AlertInfo(title: "다시 연결할 수 없습니다", message: error.localizedDescription)); return false
        }
    }
    func relinkFirstMissing() {
        if let id = ProjectPersistence.references(timeline).first(where: { missingMedia[$0.id] != nil })?.id { relinkMedia(id) }
    }
}
