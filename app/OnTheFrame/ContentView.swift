import AVFoundation
import OnTheFrameEngine
import SwiftUI
import UniformTypeIdentifiers

/// 화면 배치: 위 툴바(프로젝트 이름·가져오기·내보내기), 왼쪽 패널(탭: 미디어 목록 / 클립 조정), 가운데 프리뷰·재생 제어,
/// 오른쪽 선택한 클립 정보(읽기 전용), 아래 타임라인. 편집할 수 있는 값은 왼쪽 "클립 조정" 탭과 레인 머리 메뉴에만 둔다(2026-10-11).
struct ContentView: View {
    @Bindable var store: ProjectStore
    @Bindable var layout = EditorLayout.shared

    var body: some View {
        // 편집기 배치(A-012, task 249 UI-01): 위 패널 65% · 타임라인 35%, 위는 목록 15% · 프리뷰 70% · 정보 15%(나눔선 두께 제외).
        // 나눔선을 끌면 비율을 바꾸고 기억한다(EditorLayout). 패널은 최소 크기를 지키고 안에서 스크롤한다.
        GeometryReader { g in
            let sp = layout.split(for: g.size, lanes: store.timeline.lanes)   // 레인이 모두 보이도록 타임라인 자동 높이(LANE-VERTICAL-ZOOM-01)
            let availW = max(1, g.size.width - 2 * EditorLayout.divider), availH = max(1, g.size.height - EditorLayout.divider)
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    if !layout.mediaCollapsed {
                        LeftPanel(store: store, layout: layout).frame(width: sp.media)
                        SplitDivider(axis: .vertical, help: "목록 너비") { start, d in
                            let w = min(max(start * availW + d, EditorLayout.minMedia), availW - sp.inspector - EditorLayout.minPreview)
                            layout.mediaFraction = Double(w / availW)
                        } begin: { layout.mediaFraction } end: { layout.saveFractions() }
                    }
                    PreviewPane(store: store).frame(width: sp.preview)
                    if !layout.inspectorCollapsed {
                        SplitDivider(axis: .vertical, help: "정보 너비") { start, d in
                            let w = min(max(start * availW - d, EditorLayout.minInspector), availW - sp.media - EditorLayout.minPreview)
                            layout.inspectorFraction = Double(w / availW)
                        } begin: { layout.inspectorFraction } end: { layout.saveFractions() }
                        InspectorView(store: store).frame(width: sp.inspector)
                    }
                }
                .frame(height: sp.upper)
                SplitDivider(axis: .horizontal, help: "타임라인 높이") { start, d in
                    let h = min(max(start * availH + d, EditorLayout.minUpper), availH - EditorLayout.minTimeline)
                    layout.upperFraction = Double(h / availH)
                } begin: { Double(sp.upper / availH) } end: { layout.saveFractions() }   // 보이는 위치에서 시작(자동 타임라인 높이 포함, LANE-VERTICAL-ZOOM-01)
                TimelinePane(store: store).frame(height: sp.timeline)
            }
            .onAppear { layout.lastContentSize = g.size; layout.lastSplit = sp }
            .onChange(of: sp) { _, v in layout.lastContentSize = g.size; layout.lastSplit = v }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Text(store.projectName + (store.isDirty ? " •" : "")).font(.headline).padding(.horizontal, 6)
                    .help(store.isDirty ? "저장하지 않은 변경 사항이 있습니다" : (store.projectURL?.path ?? "아직 저장하지 않은 프로젝트"))
            }
            // 목록·정보 패널 접기/펼치기(펼치면 이전 너비, 남는 폭은 프리뷰가 쓴다)
            ToolbarItemGroup(placement: .navigation) {
                Button { layout.toggleMedia() } label: { Label(layout.mediaCollapsed ? "왼쪽 패널 펼치기" : "왼쪽 패널 접기", systemImage: "sidebar.left") }
                    .help(layout.mediaCollapsed ? "미디어·클립 조정 패널 펼치기" : "미디어·클립 조정 패널 접기")
                Button { layout.toggleInspector() } label: { Label(layout.inspectorCollapsed ? "정보 펼치기" : "정보 접기", systemImage: "sidebar.right") }
                    .help(layout.inspectorCollapsed ? "클립 정보 펼치기" : "클립 정보 접기")
            }
            // 편집 도구(D-030): 선택(V)·자르기(C). 도구만 바꾼다(끌기 중에는 바꾸지 않음).
            ToolbarItem(placement: .principal) {
                Picker("편집 도구", selection: Binding(get: { store.tool }, set: { store.setTool($0) })) {
                    Label("선택 도구", systemImage: "cursorarrow").tag(ProjectStore.EditTool.selection).help("선택 도구 (V)")
                    Label("자르기 도구", systemImage: "scissors").tag(ProjectStore.EditTool.cut).help("자르기 도구 (C): 클립을 누른 위치에서 자르기")
                    Label("텍스트 도구", systemImage: "textformat").tag(ProjectStore.EditTool.text).help("텍스트 도구 (T): 프리뷰 화면을 눌러 그 자리에 자막 만들기·고치기")
                }
                .pickerStyle(.segmented).labelStyle(.iconOnly).fixedSize()
                .help("편집 도구: 선택 (V) · 자르기 (C) · 텍스트 (T)")
            }
            ToolbarItemGroup(placement: .primaryAction) {
                Button { store.presentImportPanel() } label: { Label("미디어 가져오기", systemImage: "square.and.arrow.down") }.disabled(!store.fileCommandsAvailable)
                    .help(ProjectStore.imageImportEnabled ? "영상·소리·이미지 파일 가져오기(⌘I)" : "영상·소리 파일 가져오기(⌘I)")
                Button { store.presentExportPanel() } label: { Label("내보내기", systemImage: "square.and.arrow.up") }
                    .help("MP4로 내보내기(⌘E)")
                    // 스펙트럼 때문에 막힌 내보내기는 단추를 끄지 않는다: 누르면 대상 파일을 고르기 전에 이유를 알린다(SP-PUBLIC-UX-IMPLEMENT-04)
                    .disabled(!store.fileCommandsAvailable || (!store.canExport && store.spectrumExportBlockReason == nil))
            }
        }
        .navigationTitle(store.windowTitle)
        .onChange(of: store.isDirty) { _, _ in store.updateWindowDocumentState() }
        .background(WindowAccessor { store.attachEditorWindow($0) })
        // 가져오기·내보내기 진행은 창을 막지 않는 카드로 보인다(A-011). 두 작업은 차례로만 진행하므로 카드는 하나다.
        // 내보내기는 시작 시점 스냅샷이므로 편집을 계속해도 결과가 바뀌지 않는다.
        // 카드는 편집기 루트 겹침의 가운데(창 크기를 바꿔도 가운데). 겹침은 카드 크기만 차지해 카드만 포인터를 받는다.
        .overlay(alignment: .center) {
            Group {
                if store.exportPhase != .idle { ExportProgressCard(store: store) }
                else if let ip = store.importProgress { ImportProgressCard(store: store, progress: ip) { store.cancelImport() } }
                else if let op = store.openProgress { OpenProgressCard(store: store, progress: op) { store.cancelOpen() } }
                else if let d = store.importDone { ImportDoneCard(done: d) }
            }
            #if DEBUG
            .background(GeometryReader { g in Color.clear.preference(key: CardFrameKey.self, value: g.frame(in: .named("editorRoot"))) })
            #endif
            .padding(.horizontal, 24)   // 좁은 창에서도 양옆 여백
        }
        .coordinateSpace(name: "editorRoot")
        #if DEBUG
        .background(GeometryReader { g in Color.clear.onAppear { store.editorRootSize = g.size }.onChange(of: g.size) { _, v in store.editorRootSize = v } })
        .onPreferenceChange(CardFrameKey.self) { f in store.progressCardFrame = f }
        #endif
        // 알림은 AlertPresenter가 AppKit 시트로 띄운다(SwiftUI .alert 다리를 쓰지 않음, AlertPresenter.swift 참조).
        .onAppear { store.alerts.windowAvailable() }
    }
}

/// 편집기 창을 store에 알린다(단축키 경로가 키 창·시트·첫 응답자를 판단하는 데 쓴다).
struct WindowAccessor: NSViewRepresentable {
    let onWindow: (NSWindow) -> Void
    func makeNSView(context: Context) -> AccessorView { AccessorView(onWindow: onWindow) }
    func updateNSView(_ v: AccessorView, context: Context) {}
    final class AccessorView: NSView {
        let onWindow: (NSWindow) -> Void
        init(onWindow: @escaping (NSWindow) -> Void) { self.onWindow = onWindow; super.init(frame: .zero) }
        required init?(coder: NSCoder) { fatalError() }
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); if let w = window { onWindow(w) } }
        /// 보조 처리 층: 창이 키 등가물(⌘ 조합)을 보기 계층에 물을 때(주 메뉴보다 먼저). 로컬 감시가 이미 처리했으면 여기 오지 않는다.
        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            if event.modifierFlags.contains(.command), KeyRouting.route(event, layer: "performKeyEquivalent", store: ProjectStore.shared) { return true }
            return super.performKeyEquivalent(with: event)
        }
    }
}

/// 끌 수 있는 나눔선(1 pt 선 + 넓은 잡는 영역, 크기 조절 커서). change(시작 비율, 끈 거리).
struct SplitDivider: View {
    enum Axis { case vertical, horizontal }
    let axis: Axis
    let help: String
    let change: (CGFloat, CGFloat) -> Void
    let begin: () -> Double
    let end: () -> Void
    @State private var start: CGFloat?
    init(axis: Axis, help: String, change: @escaping (CGFloat, CGFloat) -> Void, begin: @escaping () -> Double, end: @escaping () -> Void) {
        self.axis = axis; self.help = help; self.change = change; self.begin = begin; self.end = end
    }
    var body: some View {
        Rectangle().fill(Color(nsColor: .separatorColor))
            .frame(width: axis == .vertical ? EditorLayout.divider : nil, height: axis == .horizontal ? EditorLayout.divider : nil)
            .overlay {
                Color.clear
                    .frame(width: axis == .vertical ? 9 : nil, height: axis == .horizontal ? 9 : nil)
                    .contentShape(Rectangle())
                    .onHover { inside in
                        if inside { (axis == .vertical ? NSCursor.resizeLeftRight : NSCursor.resizeUpDown).push() } else { NSCursor.pop() }
                    }
                    .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                        .onChanged { v in
                            if start == nil { start = CGFloat(begin()) }
                            change(start!, axis == .vertical ? v.translation.width : v.translation.height)
                        }
                        .onEnded { _ in start = nil; end() })
                    .help(help)
            }
            .zIndex(1)
            .accessibilityLabel(help)
    }
}

// MARK: - 왼쪽: 탭(미디어 목록 / 클립 조정)

/// 왼쪽 패널(2026-10-11): 맨 위 탭으로 미디어 목록과 클립 조정을 바꾼다. 고른 탭은 EditorLayout이 기억하고, 클립을 골라도 탭을 바꾸지 않는다.
struct LeftPanel: View {
    @Bindable var store: ProjectStore
    @Bindable var layout: EditorLayout
    var body: some View {
        VStack(spacing: 0) {
            Picker("왼쪽 패널", selection: $layout.leftTab) {
                Text("미디어").tag(EditorLayout.LeftTab.media)
                Text("클립 조정").tag(EditorLayout.LeftTab.adjust)
            }
            .pickerStyle(.segmented).labelsHidden().controlSize(.small)
            .padding(.horizontal, 8).padding(.vertical, 6)
            .accessibilityLabel("왼쪽 패널 탭")
            Divider()
            switch layout.leftTab {
            case .media: MediaListView(store: store)
            case .adjust: AdjustmentsView(store: store)
            }
        }
    }
}

struct MediaListView: View {
    @Bindable var store: ProjectStore
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { store.presentImportPanel() } label: { Label("미디어 가져오기", systemImage: "square.and.arrow.down") }
                .disabled(!store.fileCommandsAvailable)
                .padding(.horizontal, 8).padding(.vertical, 6)
            // 재연결은 누락 원본 복구, 교체는 사용 가능한 이미지의 선택 동작이다.
            if !store.missingMedia.isEmpty || (ProjectStore.imageImportEnabled && ProjectPersistence.references(store.timeline).contains { $0.kind == .stillImage }) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(ProjectPersistence.references(store.timeline).filter { ($0.kind == .stillImage && ProjectStore.imageImportEnabled) || ($0.kind != .stillImage && store.missingMedia[$0.id] != nil) }, id: \.id) { r in
                        let warning = store.missingMedia[r.id]
                        let pending = store.pendingImageRelinkID == r.id
                        HStack(spacing: 8) {
                            Image(systemName: warning == nil ? "photo" : "exclamationmark.triangle.fill")
                                .foregroundStyle(warning == nil ? Color.secondary : Color.orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r.name).lineLimit(1).truncationMode(.middle)
                                Text(pending ? "교체할 이미지 확인 중…" : (warning ?? "정지 이미지")).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            }
                            Spacer()
                            if r.kind == .stillImage, warning == nil {
                                Button { store.addToTimeline(r.id) } label: { Image(systemName: "plus.circle") }
                                    .buttonStyle(.borderless)
                                    .help("V1(또는 고른 영상 레인)의 마지막 클립 뒤에 추가 — 비었으면 0에서 시작")
                                    .accessibilityLabel("\(r.name)을(를) 타임라인에 추가")
                                    .disabled(pending || !store.fileCommandsAvailable || store.gestureBase != nil)
                            }
                            Button(r.kind != .stillImage ? "미디어 재연결…" : (warning == nil ? "교체…" : "재연결…")) { store.relinkMedia(r.id) }
                                .controlSize(.small)
                                .fixedSize(horizontal: r.kind == .stillImage, vertical: false)
                                .disabled(pending || !store.fileCommandsAvailable)
                        }
                        .padding(8)
                        .background(warning == nil ? Color.clear : Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel("\(warning == nil ? "정지 이미지" : "찾을 수 없는 원본") \(r.name)")
                    }
                }
                .padding(.horizontal, 8).padding(.top, 6)
            }
            if store.assets.isEmpty && store.missingMedia.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "film.stack").font(.system(size: 30)).foregroundStyle(.tertiary)
                    Text(ProjectPersistence.references(store.timeline).contains(where: { $0.kind == .stillImage })
                         ? (ProjectStore.imageImportEnabled ? "미디어의 + 단추로 타임라인에 추가하세요."
                            : "정지 이미지는 타임라인에서 편집합니다. 프리뷰·내보내기는 아직 지원하지 않습니다.")
                         : "가져온 미디어가 없습니다").foregroundStyle(.secondary)
                    Text("파일을 여기로 끌어 놓아도 됩니다.").font(.caption).foregroundStyle(.tertiary)
                    Spacer()
                }.frame(maxWidth: .infinity)
            } else {
                List(store.assets) { a in
                    HStack(spacing: 8) {
                        Image(systemName: a.hasVideo ? "film" : "waveform").foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(a.name).lineLimit(1).truncationMode(.middle)
                            Text(a.hasVideo ? "\(store.settings.timecode(a.frameCount)) · \(Int(a.displaySize.width))×\(Int(a.displaySize.height)) · \(a.timing.label)\(a.hasAudio ? "" : " · 소리 없음")"
                                 : "\(AudioFormatText.duration(a)) · \(AudioFormatText.describe(a))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button { store.addToTimeline(a.id) } label: { Image(systemName: "plus.circle") }
                            .buttonStyle(.borderless).help(a.hasVideo ? "V1·A1(또는 고른 레인 쌍)의 마지막 클립 뒤에 추가 — 비었으면 0에서 시작" : "A1(또는 고른 오디오 레인)의 마지막 클립 뒤에 추가 — 비었으면 0에서 시작")
                    }
                    .draggable(a.id.uuidString)
                }
            }
        }
        .dropDestination(for: URL.self) { urls, _ in store.importFiles(urls); return true }
    }
}

// MARK: - 가운데: 프리뷰와 재생 제어

struct PreviewPane: View {
    @Bindable var store: ProjectStore
    /// task 249 UI-05: "F 번호 / 전체" (끝 위치면 " 끝"). 시험할 수 있게 순수 함수로 둔다.
    nonisolated static func frameLabel(playhead: Int, duration: Int) -> String {
        "F \(playhead) / \(duration)" + (duration > 0 && playhead >= duration ? " 끝" : "")
    }
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Color.black
                PlayerLayerView(store: store)
                // 편집 테두리(A-015): 화면 위 보기일 뿐 내보내기에는 들어가지 않는다
                PreviewOverlay(store: store, state: PreviewOverlay.state(store))
                // 자막 만들기·고르기·옮기기·글 편집(§44): 텍스트 도구·자막 위·편집 중에만 누름을 받고, 그 밖은 아래로 넘긴다
                SubtitlePreview(store: store, state: SubtitlePreview.state(store))
                // 찾을 수 없는 원본을 쓰는 구간: 의도한 빈틈과 구별해 알린다(A-013)
                if let name = store.missingNameAtPlayhead {
                    VStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 28)).foregroundStyle(.orange)
                        Text("원본 미디어를 찾을 수 없는 구간입니다").foregroundStyle(.white)
                        Text("\(name) — 파일 > 미디어 재연결…").font(.caption).foregroundStyle(.white.opacity(0.75))
                    }
                    .padding(12).background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
                }
                if store.timeline.isEmpty && store.durationFrames == 0 {   // 빈틈만 남은 타임라인은 검정(안내 없음)
                    VStack(spacing: 6) {
                        Image(systemName: "play.rectangle").font(.system(size: 34)).foregroundStyle(.white.opacity(0.35))
                        Text("영상을 가져와 타임라인에 놓으면 여기에서 재생됩니다").foregroundStyle(.white.opacity(0.6))
                    }
                }
            }
            HStack(spacing: 14) {
                Button { store.step(-1) } label: { Image(systemName: "backward.frame.fill") }.help("이전 프레임(←)")
                Button { store.togglePlay() } label: { Image(systemName: store.playbackRequested ? "pause.fill" : "play.fill").frame(width: 18) }
                    .disabled(!store.canRequestPlayback)
                    .help(store.playbackRequested && !store.isPlaying ? "재생 대기 취소(Space)" : "재생/일시정지(Space)")
                Button { store.step(1) } label: { Image(systemName: "forward.frame.fill") }.help("다음 프레임(→)")
                Text("\(store.settings.timecode(store.playhead)) / \(store.settings.timecode(store.durationFrames))")
                    .font(.system(.body, design: .monospaced)).foregroundStyle(.secondary)
                // task 249 UI-05: 지금 프레임 번호(타임코드는 그대로). 번호는 타임라인 처음 = 0인 재생 헤드 위치(프로젝트 프레임 속도 settings.fps 기준,
                // 타임코드의 FF와 같은 격자). 오른쪽은 전체 프레임 수(= 끝 위치). 재생 헤드가 끝 위치에 있으면 번호가 전체 수와 같고 "끝"을 붙인다
                // (끝 위치는 마지막 프레임(전체 − 1) 바로 뒤의 경계다).
                Text(Self.frameLabel(playhead: store.playhead, duration: store.durationFrames))
                    .font(.system(.body, design: .monospaced)).foregroundStyle(.secondary)
                    .help("프레임 번호: 타임라인 처음이 0, 오른쪽은 전체 프레임 수(\(store.settings.fps) fps). 끝 위치에서는 전체 수와 같고 '끝'으로 표시합니다")
                    .accessibilityLabel("프레임 \(store.playhead), 전체 \(store.durationFrames)")
            }
            .buttonStyle(.borderless)
            .disabled(store.timeline.isEmpty)
            .padding(8)
        }
    }
}

/// AVPlayerLayer 호스트(재생 제어는 SwiftUI 쪽에 둔다). 저장소의 프리뷰 화면 호스트로 등록한다(정지 화면).
struct PlayerLayerView: NSViewRepresentable {
    let store: ProjectStore
    func makeNSView(context: Context) -> PlayerNSView {
        let v = PlayerNSView(); v.playerLayer.player = store.player; store.previewHost = v; store.refreshPreviewSubtitles(); return v
    }
    static func dismantleNSView(_ v: PlayerNSView, coordinator: ()) { v.spectrumOverlay.store?.spectrumPreview.playback.stop(); v.spectrumOverlay.detach() }
    func updateNSView(_ v: PlayerNSView, context: Context) {
        if v.playerLayer.player !== store.player { v.playerLayer.player = store.player }
        if store.previewHost !== v { store.previewHost = v; store.refreshPreviewSubtitles() }
    }
}
/// 프리뷰 화면: AVPlayerLayer 위에 끌기 무대(2026-10-11). 무대는 프리뷰 끌기 중 겹친 화면(InteractivePreview의 레이어 목록)을 보이고,
/// 새 프리뷰 항목이 표시될 준비가 되면(isReadyForDisplay) 내린다. 그동안 마지막으로 보인 화면을 유지해 검정이 비치지 않는다.
/// - 무대 구성: 검정 바탕 위에 출력 화면 크기(1920×1080)의 캔버스 레이어를 AVPlayerLayer의 resizeAspect와 같은 사각형에 맞춰 놓고
///   (배율 k = min(보기 너비/1920, 보기 높이/1080), 가운데), 캔버스 밖은 자른다(화면 밖으로 나간 부분은 내보내기에서도 잘림).
///   원본 프레임마다 CALayer 하나(내용 = 디코딩한 프레임, 끌기 중 바꾸지 않음)를 아래 레이어부터 쌓고 변형만 바꾼다.
///   그래서 끌기 중에는 GPU가 합성하고, 프레임마다 그림을 새로 만들거나 색을 다시 바꾸지 않는다.
/// - 레이어 변형: 레이어 안(왼쪽 아래 원점, 위 +Y) → 원본 픽셀(왼쪽 위 원점) → CompositionPlanner.layerTransform(출력, 아래 +Y)
///   → 캔버스(왼쪽 아래 원점). 암시적 애니메이션은 끈다.
final class PlayerNSView: NSView {
    let playerLayer = AVPlayerLayer()
    let spectrumCanvas = CALayer()
    lazy var spectrumOverlay = PausedSpectrumOverlay(view: self)
    let stageLayer = CALayer()
    let canvas = CALayer()
    private var clipLayers: [UUID: CALayer] = [:]
    var renderSize = CGSize(width: 1920, height: 1080)
    private var readyKVO: NSKeyValueObservation?
    private var spectrumWindowObserver: SpectrumWindowObservation?
    /// 이 항목이 표시될 준비가 되면 무대를 내린다
    private var releaseItem: AVPlayerItem?
    var isShowingStill: Bool { !stageLayer.isHidden }
    /// 무대 회차(task 225): 숨김 → 보임마다 1 늘어난다. 덮개 상한은 회차로 소유를 가린다.
    private(set) var stageEpoch = 0
    // 표시 준비의 소유(task 225): 준비 KVO 사건은 콜백 스레드에서 설치 회차·순번을 찍어 주 스레드로 넘긴다. 해제는 지금 설치한 항목에 대해
    // 교체 뒤 준비가 거짓이었다가(설치 시점에 이미 거짓 포함) 참이 된 사건을 본 뒤에만 한다. 이전 설치의 사건, 순서가 뒤바뀌어 늦게 온 사건,
    // 교체 전 항목의 남은 "준비됨"으로는 내리지 않는다(그런 경우는 덮개 상한이 정리한다). 콜백이 실행될 때의 현재 항목으로 소유를 정하지 않는다.
    private let readinessStamp = ReadinessStamp()
    private var installSerial = 0
    private weak var installedItem: AVPlayerItem?
    private var readinessDropSeen = false
    private weak var readyItem: AVPlayerItem?
    private var lastReadinessSeq = 0
    static let noActions: [String: CAAction] = ["contents": NSNull(), "hidden": NSNull(), "bounds": NSNull(), "position": NSNull(), "transform": NSNull(),
                                                "sublayers": NSNull(), "onOrderIn": NSNull(), "onOrderOut": NSNull(), "anchorPoint": NSNull()]
    #if DEBUG
    /// 자체 검사 전용: 무대 표시(목록 적용)·해제 수
    private(set) var stillShows = 0, stillReleases = 0
    /// 자체 검사 전용(task 225 G4): 무대 보임·해제(이유)·설치·표시 준비 소유 사건(단조 시각, 상한 있음)
    struct StillEvent { let kind: String; let t: UInt64; let epoch: Int }
    private(set) var stillEventsForTest: [StillEvent] = []
    private(set) var stillEventsDroppedForTest = 0
    private func logStill(_ kind: String) {
        if stillEventsForTest.count < 4096 { stillEventsForTest.append(StillEvent(kind: kind, t: DispatchTime.now().uptimeNanoseconds, epoch: stageEpoch)) }
        else { stillEventsDroppedForTest += 1 }
    }
    #endif
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        playerLayer.videoGravity = .resizeAspect
        layer?.addSublayer(playerLayer)
        stageLayer.backgroundColor = NSColor.black.cgColor
        stageLayer.isHidden = true
        stageLayer.actions = Self.noActions
        canvas.anchorPoint = .zero
        canvas.masksToBounds = true
        canvas.backgroundColor = NSColor.black.cgColor
        canvas.actions = Self.noActions
        stageLayer.addSublayer(canvas)
        layer?.addSublayer(stageLayer)
        spectrumCanvas.anchorPoint = .zero
        spectrumCanvas.masksToBounds = true
        spectrumCanvas.actions = Self.noActions
        layer?.addSublayer(spectrumCanvas)
        subtitleHost.actions = Self.noActions
        layer?.addSublayer(subtitleHost)
        let stamp = readinessStamp
        readyKVO = playerLayer.observe(\.isReadyForDisplay, options: [.new]) { [weak self] _, change in
            let mark = stamp.stamp(), ready = change.newValue ?? false
            Task { @MainActor [weak self] in self?.readinessChanged(ready, install: mark.install, seq: mark.seq) }
        }
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() {
        super.layout()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        playerLayer.frame = bounds; stageLayer.frame = bounds
        let k = min(bounds.width / renderSize.width, bounds.height / renderSize.height)
        canvas.bounds = CGRect(origin: .zero, size: renderSize)
        canvas.position = CGPoint(x: (bounds.width - renderSize.width * k) / 2, y: (bounds.height - renderSize.height * k) / 2)
        canvas.setAffineTransform(CGAffineTransform(scaleX: k, y: k))
        fit(spectrumCanvas, in: bounds.size)
        subtitleHost.frame = bounds
        if let sync = subtitleSync { sync.frame = subtitleHost.bounds; fit(subtitleCanvas, in: sync.bounds.size) }
        CATransaction.commit()
    }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        spectrumWindowObserver = nil
        if let window {
            spectrumWindowObserver = SpectrumWindowObservation(NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.spectrumOverlay.stopPlaybackLink(); self?.spectrumOverlay.store?.spectrumPreview.playback.stop(); self?.spectrumOverlay.invalidate(forgetFrame: true) }
            })
        }
        spectrumOverlay.updatePlaybackLink()
        if window == nil { spectrumOverlay.store?.spectrumPreview.playback.stop(); spectrumOverlay.invalidate(forgetFrame: true) }
        else if let store = spectrumOverlay.store, !store.isPlaying,
                store.player.currentItem != nil, store.appliedGeneration == store.generation {
            store.seek(to: store.playhead) // reacquire through the existing exact-seek completion contract
        }
    }
    /// 출력 화면(1920×1080) 캔버스를 보기 안 resizeAspect 사각형에 맞춘다(무대 캔버스와 같은 식)
    private func fit(_ c: CALayer, in size: CGSize) {
        let k = min(size.width / renderSize.width, size.height / renderSize.height)
        c.bounds = CGRect(origin: .zero, size: renderSize)
        c.position = CGPoint(x: (size.width - renderSize.width * k) / 2, y: (size.height - renderSize.height * k) / 2)
        c.setAffineTransform(CGAffineTransform(scaleX: k, y: k))
    }

    // MARK: 자막 층(2026-10-22, docs/SUBTITLE-DESIGN.md §43)
    //
    // 프리뷰 항목 시각에 묶인 AVSynchronizedLayer 안에 자막마다 CALayer 하나(내용 = 내보내기와 같은 SubtitleRenderer 그림, 같은 출력 사각형).
    // 불투명도 기본 0, [시작, 끝) 초 구간에만 1인 애니메이션으로 보인다(재생·멈춤·탐색 모두 항목 시각을 따른다).
    // 묶기는 항목이 readyToPlay가 된 뒤에 한다: 준비 전에 묶으면 묶이지 않은 채 남는 경우가 있었다(§21).
    // 타임라인 끝에서 끝나는 자막은 끝 위치(마지막 프레임 유지, D-018)에서도 보이도록 한 프레임 더 둔다.
    // 위 레인이 아래 레인 위에 그린다(그리기 순서 = 내보내기와 같음). 무대(정지 화면) 위에 둔다.
    let subtitleHost = CALayer()
    private(set) var subtitleSync: AVSynchronizedLayer?
    let subtitleCanvas = CALayer()
    /// 자막 ID → 층(편집 중 숨김·끌기 중 위치 바꿈, §44)
    private var subtitleLayers: [UUID: CALayer] = [:]
    /// 프리뷰 위에서 글을 고치는 자막: 그림을 숨긴다(편집 칸과 두 번 보이지 않게). 확정·취소하면 다시 보인다.
    var editingSubtitle: UUID? {
        didSet {
            guard oldValue != editingSubtitle else { return }
            CATransaction.begin(); CATransaction.setDisableActions(true)
            for (id, l) in subtitleLayers { l.isHidden = id == editingSubtitle }
            CATransaction.commit()
        }
    }
    /// 끌기 중 자막 하나의 그림·위치만 바꾼다(동기 층은 그대로). 놓거나 취소하면 저장소가 층 전체를 다시 넣는다.
    func moveSubtitleLayer(_ s: SubtitleItem) {
        guard let l = subtitleLayers[s.id] else { return }
        let r = SubtitleRenderer.shared.raster(s)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        l.contents = r.image
        l.frame = CGRect(x: r.drawRect.minX, y: renderSize.height - r.drawRect.maxY, width: r.drawRect.width, height: r.drawRect.height)
        CATransaction.commit()
        subtitleOverrides.insert(s.id); resident.insert(s.id)   // 시간 창이 건드리지 않음(다음 setSubtitles까지)
    }

    // MARK: 자막 그림 시간 창(2026-10-23, docs/SUBTITLE-DESIGN.md §49)
    //
    // 층은 모든 자막에 두고(보임·숨김 = 동기 층의 불투명도 애니메이션, 그리기 순서 그대로) 그림(contents)은 재생 헤드 근처 창 안의 자막만 붙잡는다.
    // 예전에는 자막마다 줄바꿈 폭 그림을 층이 붙잡아 두 줄 자막 500개에 약 880 MB였다(측정). 창 밖으로 나가면 그림을 놓는다.
    // - 창: 재생 헤드 1초 전 ~ 10초 뒤. 재생은 앞의 자막을 미리 준비한다(한 번에 하나, 뒤에서 그림 → 주 스레드에서 넣음).
    // - 건너뛰기(탐색·끌기·되감기·처음부터 다시)와 묶음 바꿈: 그 프레임에 보이는 자막은 바로(동기) 그림을 넣는다 — 멈춘 화면에 빠지지 않게.
    // - 뒤에서 온 그림은 자막 묶음 회차·글자·모양·창 안인지 확인하고 아니면 버린다(편집·탐색·프로젝트 바꿈 뒤 늦은 결과).
    static let residentBefore = 30, residentAhead = 300
    /// 자막 묶음(시작 순서)과 회차
    private var subtitleEntries: [SubtitleItem] = []
    private var subtitleLookup: [UUID: SubtitleItem] = [:]
    private var subtitleGeneration = 0
    /// 그림을 가진 층, 끌기·모양 조정 미리 보기로 덮어쓴 층(창이 건드리지 않음)
    private var resident = Set<UUID>(), subtitleOverrides = Set<UUID>()
    private var subtitleFrame = 0, residencyCenter = Int.min
    /// 뒤에서 그리는 중인 자막(한 번에 하나)
    private var rasterInFlight: UUID?
    private static let rasterQueue = DispatchQueue(label: "dev.ontheframe.subtitle-raster", qos: .userInitiated)
    #if DEBUG
    /// 자체 검사 전용: 그림을 가진 층 수, 뒤에서 넣은 그림 수, 뒤에서 그리는 중인가
    var residentSubtitleCount: Int { resident.count }
    private(set) var residentAsyncAssigns = 0
    var subtitleRasterPending: Bool { rasterInFlight != nil }
    #endif

    /// 재생 헤드가 움직였다(저장소 재생 헤드의 didSet). 차례로 나아가면 15프레임마다, 건너뛰면 바로 창을 다시 맞춘다.
    func subtitlePlayheadMoved(to f: Int) {
        let jump = abs(f - subtitleFrame) > 2
        // 건너뛰기: 탐색이 끝날 때까지 화면은 이전 프레임이다(Codex 검토 2026-10-24). 화면에 나와 있을 수 있는 프레임 — 마지막으로 처리한 완료 탐색의
        // 프레임, 완료·취소를 아직 처리하지 않은 탐색들의 프레임, 바로 전 재생 헤드 — 에 보이는 자막 그림은 놓지 않는다(heldIDs).
        // 유지는 저장소를 거친 탐색이 진행 중일 때만 만든다(Codex 검토: 재생 중 멈칫해 3프레임 넘게 건너뛴 갱신이 탐색 없이 유지를 만들어 풀리지 않았다).
        // 진행 중인 탐색이 없으면 화면 프레임 = 재생 헤드이고 남은 유지도 없다.
        if jump && !pendingSeeks.isEmpty {
            seekHeld = (seekHeld ?? []).union(heldIDs(extra: subtitleFrame))
        } else if pendingSeeks.isEmpty {
            displayedFrame = f; seekHeld = nil
        }
        subtitleFrame = f
        guard !subtitleEntries.isEmpty else { return }
        if jump || abs(f - residencyCenter) >= 15 { updateResidency(syncVisible: true) }
        else { fillShown(f) }   // 한 칸씩 넘김·재생: 지금 보일 자막에 그림이 없으면 바로 넣는다(Codex 검토: 뒤에서 그리는 동안 한 칸 넘기면 빈 층이 보였다)
    }
    /// 그 프레임에 보이는 자막인가: [시작, 끝), 타임라인 끝에서 끝나는 자막은 끝 위치도(불투명도 애니메이션과 같은 규칙)
    /// 탐색 중 화면에 남았을 수 있는 자막(가장 새 탐색이 끝나면 비우고 창을 다시 맞춘다)
    private var seekHeld: Set<UUID>?
    /// 화면에 나온 것으로 아는 마지막 프레임(처리한 완료 탐색 또는 차례로 나아간 재생 헤드)
    private var displayedFrame = 0
    /// 완료·취소를 아직 처리하지 않은 탐색(번호 순). 플레이어는 새 탐색이 오면 이전 탐색을 취소하므로 몇 개를 넘지 않는다.
    private var pendingSeeks: [(token: Int, frame: Int)] = []
    /// 화면에 나와 있을 수 있는 프레임들에 보이는, 그림을 가진 자막
    private func heldIDs(extra: Int? = nil) -> Set<UUID> {
        let frames = [displayedFrame] + pendingSeeks.map(\.frame) + (extra.map { [$0] } ?? [])
        return Set(subtitleEntries.filter { s in resident.contains(s.id) && frames.contains { s.start <= $0 && shown(s, $0) } }.map(\.id))
    }
    var hasPendingSpectrumSeek: Bool { !pendingSeeks.isEmpty }
    /// 저장소가 탐색을 시작한다(재생 헤드를 바꾸기 전)
    func subtitleSeekRequested(token: Int, frame: Int) {
        if let store = spectrumOverlay.store, store.previewHost === self {
            // A live exact seek can leave a reused output without new buffers.
            // Retire it here; playback obtains a fresh output for the new target.
            store.spectrumPreview.playback.stop()
        }
        // Clears as before, except the Pause-owned exact seek claimed by the overlay (PAUSE-FLICKER-FIX-01).
        spectrumOverlay.seekRequested(token: token, frame: frame)
        pendingSeeks.append((token, frame))
    }
    /// 플레이어 탐색이 끝났다(저장소가 주 스레드에서 알림, 완료 또는 취소).
    /// 완료: 그 프레임이 화면에 나왔고, 그보다 앞서 요청한 탐색은 이제 화면에 나올 수 없다. 취소: 그 탐색만 화면에 나오지 않는다.
    /// 남은 탐색이 없으면 유지를 풀고 창을 다시 맞추고, 있으면 아직 화면에 나올 수 있는 프레임의 자막만 남긴다.
    func subtitleSeekFinished(token: Int, frame: Int, finished: Bool) {
        spectrumOverlay.seekFinished(token: token, frame: frame, finished: finished)
        if finished { displayedFrame = frame; pendingSeeks.removeAll { $0.token <= token } }
        else { pendingSeeks.removeAll { $0.token == token } }
        guard seekHeld != nil else { return }
        if pendingSeeks.isEmpty {
            seekHeld = nil
            if !subtitleEntries.isEmpty { updateResidency(syncVisible: true) }
        } else {
            seekHeld = heldIDs()
        }
    }
    #if DEBUG
    /// 자체 검사 전용: 탐색 중 유지하는 자막 수
    var seekHeldCount: Int { seekHeld?.count ?? 0 }
    /// 스펙트럼 프리뷰 실험 전용(SP-0, SpectrumPreviewExperiment): 화면에 나온 것으로 아는 프레임, 완료·취소를 처리하지 않은 탐색이 있는가
    var displayedFrameForExperiment: Int { displayedFrame }
    var hasPendingSeeksForExperiment: Bool { hasPendingSpectrumSeek }
    #endif
    private func shown(_ s: SubtitleItem, _ f: Int) -> Bool { (s.start <= f && f < s.end) || (s.end == subtitleDuration && f == s.end) }
    private var subtitleDuration = 0
    /// 지금 보이는데 그림이 없는 층에 그림을 바로 넣는다(캐시 또는 그 자리에서 그림, 보통 한두 개)
    private func fillShown(_ f: Int) {
        var changed = false
        for s in subtitleEntries where s.start <= f && shown(s, f) && !resident.contains(s.id) && !subtitleOverrides.contains(s.id) {
            if !changed { CATransaction.begin(); CATransaction.setDisableActions(true); changed = true }
            assign(s, SubtitleRenderer.shared.cachedRaster(s) ?? SubtitleRenderer.shared.raster(s))
        }
        if changed { CATransaction.commit() }
    }
    private func inWindow(_ s: SubtitleItem, _ c: Int) -> Bool { s.end > c - Self.residentBefore && s.start < c + Self.residentAhead }
    /// 창을 다시 맞춘다: 창 밖 그림을 놓고, 창 안에서 그림이 없는 것은 캐시에 있으면 바로, 지금 보이는 것은(syncVisible) 바로 그리고, 나머지는 뒤에서.
    private func updateResidency(syncVisible: Bool) {
        let c = subtitleFrame
        residencyCenter = c
        CATransaction.begin(); CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        for id in resident where !subtitleOverrides.contains(id) && seekHeld?.contains(id) != true {
            if let s = subtitleLookup[id], inWindow(s, c) { continue }
            if let l = subtitleLayers[id] { l.contents = nil; l.frame = .zero }
            resident.remove(id)
        }
        for s in subtitleEntries where inWindow(s, c) && !resident.contains(s.id) && !subtitleOverrides.contains(s.id) {
            if let r = SubtitleRenderer.shared.cachedRaster(s) ?? (syncVisible && shown(s, c) ? SubtitleRenderer.shared.raster(s) : nil) {
                assign(s, r)
            }
        }
        startNextRaster()
    }
    private func assign(_ s: SubtitleItem, _ r: SubtitleRaster) {
        guard let l = subtitleLayers[s.id] else { return }
        l.contents = r.image
        l.frame = CGRect(x: r.drawRect.minX, y: renderSize.height - r.drawRect.maxY, width: r.drawRect.width, height: r.drawRect.height)
        resident.insert(s.id)
    }
    /// 창 안에서 그림이 없는 자막 가운데 재생 헤드에 가장 가까운 것 하나를 뒤에서 그린다(끝나면 다음). 기다리는 일은 늘 하나다.
    private func startNextRaster() {
        guard rasterInFlight == nil else { return }
        let c = subtitleFrame
        let want = subtitleEntries.filter { inWindow($0, c) && !resident.contains($0.id) && !subtitleOverrides.contains($0.id) }
            .min { max(0, $0.start - c) < max(0, $1.start - c) }
        guard let s = want else { return }
        rasterInFlight = s.id
        let gen = subtitleGeneration
        // 주 스레드에서 받을 곳(약하게 붙잡음)을 먼저 만들고, 뒤에서는 그림만 그린다
        nonisolated(unsafe) let done: (SubtitleRaster) -> Void = { [weak self] r in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.rasterInFlight = nil
                // 늦은 결과 거름: 같은 자막 묶음 회차, 같은 글자·모양, 아직 창 안, 덮어쓰지 않음
                if gen == self.subtitleGeneration, let now = self.subtitleLookup[s.id], now == s, self.inWindow(s, self.subtitleFrame),
                   !self.resident.contains(s.id), !self.subtitleOverrides.contains(s.id) {
                    CATransaction.begin(); CATransaction.setDisableActions(true)
                    self.assign(s, r)
                    CATransaction.commit()
                    #if DEBUG
                    self.residentAsyncAssigns += 1
                    #endif
                }
                self.startNextRaster()
            }
        }
        Self.rasterQueue.async {
            let r = SubtitleRenderer.shared.raster(s)
            DispatchQueue.main.async { done(r) }
        }
    }
    private var subtitleKVO: NSKeyValueObservation?
    private var pendingSubtitleItem: AVPlayerItem?
    #if DEBUG || OTF_PREVIEW_COMPAT_TESTS
    /// 자체 검사 전용: 자막 층 상태(묶인 항목, 층 수)
    var subtitleBoundItem: AVPlayerItem? { subtitleSync?.playerItem }
    var subtitleGenerationForTest: Int { subtitleGeneration }
    var subtitleLayerCount: Int { subtitleCanvas.sublayers?.count ?? 0 }
    func subtitleLayerForTest(_ id: UUID) -> CALayer? { subtitleLayers[id] }
    #endif
    func setSubtitles(_ items: [SubtitleItem], durationFrames: Int, fps: Double, item: AVPlayerItem?) {
        // Transport reuse is confined to the same player item. Rebuild failures
        // install nil here too, so they must release the retired item's output.
        if let playback = spectrumOverlay.store?.spectrumPreview.playback,
           item == nil || playback.timing.item !== item { playback.stop() }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        subtitleKVO = nil; pendingSubtitleItem = nil
        subtitleSync?.removeFromSuperlayer(); subtitleSync = nil
        subtitleCanvas.removeFromSuperlayer(); subtitleCanvas.sublayers = nil; subtitleLayers = [:]
        subtitleGeneration += 1
        subtitleEntries = []; subtitleLookup = [:]; resident = []; subtitleOverrides = []; residencyCenter = Int.min; seekHeld = nil
        displayedFrame = subtitleFrame   // 진행 중인 탐색 목록(pendingSeeks)은 그대로: 저장소의 탐색 알림은 자막 묶음과 무관하게 온다
        guard let item, !items.isEmpty else { return }
        subtitleEntries = items.sorted { $0.start < $1.start }
        subtitleDuration = durationFrames
        subtitleLookup = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let sync = AVSynchronizedLayer()
        sync.actions = Self.noActions
        sync.frame = subtitleHost.bounds
        subtitleCanvas.anchorPoint = .zero
        subtitleCanvas.masksToBounds = true
        subtitleCanvas.actions = Self.noActions
        fit(subtitleCanvas, in: sync.bounds.size)
        var layers: [CALayer] = []
        for s in items {
            let l = CALayer()   // 그림·자리는 시간 창이 넣는다(창 밖 층은 비어 있음, §49). 그리기 순서는 items 차례 그대로.
            l.actions = Self.noActions
            l.magnificationFilter = .linear; l.minificationFilter = .trilinear
            l.opacity = 0
            let a = CABasicAnimation(keyPath: "opacity")
            a.fromValue = 1; a.toValue = 1
            a.beginTime = s.start == 0 ? AVCoreAnimationBeginTimeAtZero : Double(s.start) / fps
            // 끝 시각에 정확히 멈추면 애니메이션 끝이 포함되어 보였다(자체 검사: 프레임 [30,120)이 120에서 보임). 끝을 0.1 ms 당겨 반 열린 구간으로 맞춘다.
            a.duration = Double(s.length + (s.end == durationFrames ? 1 : 0)) / fps - 0.0001
            a.isRemovedOnCompletion = false
            a.fillMode = .removed
            l.add(a, forKey: "visible")
            l.isHidden = s.id == editingSubtitle
            subtitleLayers[s.id] = l
            layers.append(l)
        }
        subtitleCanvas.sublayers = layers
        sync.addSublayer(subtitleCanvas)
        subtitleHost.addSublayer(sync)
        subtitleSync = sync
        updateResidency(syncVisible: true)   // 지금 보이는 자막은 바로, 창 안 나머지는 캐시에 있으면 바로·없으면 뒤에서
        pendingSubtitleItem = item
        if item.status == .readyToPlay { bindPendingSubtitles(); return }
        subtitleKVO = item.observe(\.status, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in self?.bindPendingSubtitles() }
        }
    }
    /// 비디오 출력을 추가하거나 제거하면 동기 층이 출력 변경 전 시각에 머물 수 있다.
    /// 같은 항목에 다시 묶어 불투명도 애니메이션이 재생 시각을 따르게 한다.
    func spectrumOutputChanged(on item: AVPlayerItem) {
        guard let sync = subtitleSync, sync.playerItem === item else { return }
        sync.playerItem = nil
        sync.playerItem = item
    }

    /// 기다리던 항목이 준비되면 지금 자막 층에 묶는다(그사이 자막 층이 바뀌었으면 새 층의 항목을 본다)
    private func bindPendingSubtitles() {
        guard let it = pendingSubtitleItem, it.status == .readyToPlay, let sync = subtitleSync, sync.playerItem == nil else { return }
        sync.playerItem = it
        pendingSubtitleItem = nil; subtitleKVO = nil
    }
    /// 레이어 목록을 무대에 보인다(아래 먼저). 같은 클립의 레이어는 다시 쓰고 내용은 바뀐 때만 넣는다.
    func showStage(_ items: [InteractivePreview.DrawItem]) {
        spectrumOverlay.invalidate(forgetFrame: true)
        releaseItem = nil
        let wasHidden = stageLayer.isHidden
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let h = renderSize.height
        var order: [CALayer] = []
        for it in items {
            let l = clipLayers[it.clipID] ?? {
                let n = CALayer(); n.anchorPoint = .zero; n.position = .zero; n.actions = Self.noActions
                n.magnificationFilter = .linear; n.minificationFilter = .trilinear
                clipLayers[it.clipID] = n; return n
            }()
            if l.contents as! CGImage? !== it.image { l.contents = it.image }
            l.bounds = CGRect(origin: .zero, size: it.size)
            let flipIn = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: it.size.height)   // 레이어 안(위 +Y) → 원본 픽셀(아래 +Y)
            let flipOut = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: h)               // 출력(아래 +Y) → 캔버스(위 +Y)
            l.setAffineTransform(flipIn.concatenating(it.transform).concatenating(flipOut))
            l.isHidden = false
            order.append(l)
        }
        let current = canvas.sublayers ?? []
        if current.count != order.count || !zip(current, order).allSatisfy({ $0 === $1 }) { canvas.sublayers = order }
        let shown = Set(items.map(\.clipID))
        for (id, _) in clipLayers where !shown.contains(id) { clipLayers[id] = nil }
        stageLayer.isHidden = false
        CATransaction.commit()
        if wasHidden {
            stageEpoch &+= 1
            // task 225: 무대를 켠 변경을 지금 렌더 서버로 보낸다(이후 항목 교체보다 먼저 커밋). 실제 화면에 먼저 보였다는 보장은 아니다.
            CATransaction.flush()
            #if DEBUG
            logStill("show")
            #endif
        }
        #if DEBUG
        stillShows += 1
        EditTrace.record("cover.show", detail: "wasHidden=\(wasHidden) layers=\(order.count) epoch=\(stageEpoch)")   // task 229
        #endif
    }
    /// reason은 DEBUG 기록용: "ready"(정상 해제)와 실패·상한·탐색 등 다른 해제를 구별한다.
    func hideStill(reason: String = "drop") {
        releaseItem = nil
        #if DEBUG
        if stageLayer.isHidden { EditTrace.record("cover.hideNoop", detail: "reason=\(reason)") }
        #endif
        guard !stageLayer.isHidden else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        stageLayer.isHidden = true; canvas.sublayers = nil; clipLayers = [:]
        CATransaction.commit()
        #if DEBUG
        stillReleases += 1
        logStill("release:" + reason)
        EditTrace.record("cover.release", detail: "reason=\(reason) epoch=\(stageEpoch)")
        #endif
        spectrumOverlay.refresh()
    }
    /// 이 항목이 현재 항목이고 그 설치에 대해 표시 준비가 관측되면 내린다(이미 관측됐으면 바로)
    func releaseStill(when item: AVPlayerItem) {
        #if DEBUG
        EditTrace.record("cover.releaseArm", item: item, detail: "showing=\(isShowingStill)")
        #endif
        guard isShowingStill else { return }
        releaseItem = item
        checkRelease()
    }
    private func checkRelease() {
        #if DEBUG
        if EditTrace.enabled, let it = releaseItem {
            let why = playerLayer.player?.currentItem !== it ? "notCurrentItem" : (readyItem !== it ? "readinessNotOwned" : (playerLayer.isReadyForDisplay ? "release" : "layerNotReady"))
            EditTrace.record("cover.releaseCheck", item: it, detail: why)
        }
        #endif
        guard let it = releaseItem, playerLayer.player?.currentItem === it, readyItem === it, playerLayer.isReadyForDisplay else { return }
        hideStill(reason: "ready")
    }
    /// 재구성이 항목을 바꾼 직후(주 스레드, 교체 호출 바로 뒤). 이후 표시 준비 사건을 이 설치에 묶는다.
    func noteItemInstalled(_ item: AVPlayerItem) {
        installSerial = readinessStamp.beginInstall()
        installedItem = item; readyItem = nil
        readinessDropSeen = !playerLayer.isReadyForDisplay
        #if DEBUG
        logStill("install")
        EditTrace.record("host.install", item: item, detail: "serial=\(installSerial) readyAtInstall=\(playerLayer.isReadyForDisplay)")
        #endif
    }
    private func readinessChanged(_ ready: Bool, install: Int, seq: Int) {
        #if DEBUG
        if EditTrace.enabled {
            let why = seq <= lastReadinessSeq ? "staleSeq" : (install != installSerial ? "otherInstall" : (installedItem == nil ? "noInstalledItem"
                : (!ready ? "drop" : (!readinessDropSeen ? "noPriorDrop" : (readyItem === installedItem ? "alreadyOwned" : "owned")))))
            EditTrace.record("host.ready", item: installedItem, detail: "ready=\(ready) install=\(install) current=\(installSerial) seq=\(seq) result=\(why)")
        }
        #endif
        guard seq > lastReadinessSeq else { return }   // 순서가 뒤바뀌어 늦게 온 사건
        lastReadinessSeq = seq
        if install == installSerial, let it = installedItem {
            if !ready { readinessDropSeen = true; if readyItem === it { readyItem = nil } }
            else if readinessDropSeen, readyItem !== it {
                readyItem = it
                #if DEBUG
                logStill("readyOwned")
                #endif
            }
        }
        checkRelease()
    }
    #if DEBUG
    /// 자체 검사 전용: 무대 캔버스를 출력 크기(1920×1080, 첫 줄이 위)로 그린 그림. 화면에 보이는 것과 같은 레이어·변형을 Core Animation이 그린다.
    func stageSnapshot() -> CGImage? {
        guard isShowingStill else { return nil }
        let w = Int(renderSize.width), h = Int(renderSize.height)
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        canvas.render(in: ctx)
        return ctx.makeImage()
    }
    #endif
}

/// 표시 준비 KVO 사건의 설치 회차와 순번(task 225). 콜백은 어느 스레드에서든 올 수 있다.
/// 안전성(@unchecked Sendable): 두 정수는 lock 안에서만 읽고 쓴다.
final class ReadinessStamp: @unchecked Sendable {
    private let lock = NSLock()
    private var install = 0, seq = 0
    /// 사건 하나: 지금 설치 회차와 새 순번
    func stamp() -> (install: Int, seq: Int) { lock.lock(); defer { lock.unlock() }; seq += 1; return (install, seq) }
    /// 새 설치(주 스레드): 회차를 올린다
    func beginInstall() -> Int { lock.lock(); defer { lock.unlock() }; install += 1; return install }
}

// MARK: - 오른쪽: 선택한 클립·레인 정보(읽기 전용)

/// 소리 파일 형식 표시(A-014)
enum AudioFormatText {
    static func describe(_ a: MediaAsset) -> String {
        let codec: String
        switch a.codec { case "lpcm": codec = "PCM"; case "aac ": codec = "AAC"; case "alac": codec = "ALAC"; case ".mp3": codec = "MP3"; default: codec = a.codec.trimmingCharacters(in: .whitespaces) }
        let rate = a.audioSampleRate.map { $0 % 1000 == 0 ? "\($0 / 1000) kHz" : String(format: "%.1f kHz", Double($0) / 1000) } ?? "?"
        let ch = a.audioChannels == 1 ? "모노" : (a.audioChannels == 2 ? "스테레오" : "\(a.audioChannels ?? 0)채널")
        return "\(codec) · \(rate) · \(ch)"
    }
    /// 정확한 길이(표본 수 기준, 소수 셋째 자리 초)
    static func duration(_ a: MediaAsset) -> String {
        guard let n = a.audioSampleCount, let r = a.audioSampleRate, r > 0 else { return "?" }
        let s = Double(n) / Double(r)
        return String(format: "%d:%06.3f", Int(s) / 60, s.truncatingRemainder(dividingBy: 60))
    }
}

/// 오른쪽 "클립 정보"(2026-10-11부터 읽기 전용): 원본 이름·종류·해상도·프레임레이트·원본/타임라인 구간·길이·레인·연결/동기·화면 크기·위치.
/// 레인 머리를 고르면 레인 정보. 값을 바꾸는 칸은 왼쪽 "클립 조정" 탭과 레인 머리 메뉴에만 있다(같은 값을 두 곳에서 편집하지 않음).
struct InspectorView: View {
    @Bindable var store: ProjectStore
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("클립 정보").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                if let s = store.selectedSubtitle {
                    let tc = store.settings.timecode
                    row("종류", "자막")
                    row("글자", s.isBlank ? "(빈 자막 — 프리뷰·내보내기에 그리지 않음)" : s.text)
                    row("타임라인 구간", "\(tc(s.start)) – \(tc(s.end))")
                    row("길이", tc(s.length))
                    row("레인", laneText(s.lane))
                    row("글꼴", s.style.fontName + (SubtitleRenderer.fontAvailable(s.style.fontName) ? "" : " — 이 Mac에 없음(시스템 글꼴로 그림)"))
                    row("크기·위치", "\(NumberText.trim(s.style.size, 1)) pt · X \(NumberText.trim(s.style.x, 3)) · Y \(NumberText.trim(s.style.y, 3))")
                } else if let id = store.selection, let c = store.timeline.clip(id), let m = store.mediaByID[c.mediaID], let kind = store.timeline.lane(of: id) {
                    let tc = store.settings.timecode
                    Group {
                        row("원본", m.name)
                        row("종류", kind == .video ? "영상 클립" : (m.hasVideo ? "소리 클립(영상 파일의 소리)" : "소리 클립(소리 파일)"))
                        if m.hasVideo {
                            row("해상도", "\(Int(m.displaySize.width))×\(Int(m.displaySize.height))")
                            row("프레임레이트", m.timing.label)
                        } else {
                            row("소리 형식", AudioFormatText.describe(m))
                            row("원본 길이", AudioFormatText.duration(m))
                        }
                        row("원본 구간", "\(tc(c.sourceIn)) – \(tc(c.sourceOut))")   // 원본 시작에서 잰 시각(타임라인 30 fps 단위)
                        row("타임라인 구간", "\(tc(c.start)) – \(tc(c.end))")
                        row("길이", tc(c.length))
                        row("레인", laneText(c.lane))
                        row("연결", Self.linkText(store.timeline, id))
                        if let p = store.timeline.partner(of: id) { row(kind == .video ? "연결된 소리 레인" : "연결된 영상 레인", laneText(p.lane)) }
                        if let vc = store.transformClip { row(kind == .video ? "화면 크기·위치" : "연결된 영상의 크기·위치", Self.transformText(vc.effectiveTransform)) }
                        if let ac = store.audioTargetClip {
                            row(kind == .audio ? "클립 소리" : "연결된 소리 클립의 소리", Self.clipAudioText(ac.effectiveAudio, length: ac.length))
                        }
                    }
                    if store.linkCandidate != nil {
                        Text(store.canLink ? "⌘-클릭한 클립과 연결할 수 있습니다(타임라인 > 연결)." : "⌘-클릭한 클립과는 연결할 수 없습니다(같은 원본의 연결되지 않은 영상·소리 한 쌍만).")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } else if let l = store.inspectedLane {
                    row("레인", "\(store.timeline.laneLabel(l.id)) · \(l.name)")
                    row("종류", { switch l.kind {
                        case .video: "영상 레인(위 레인이 아래 레인을 가림)"
                        case .audio: "오디오 레인(음소거하지 않은 레인을 모두 더함)"
                        case .subtitle: "자막 레인(모든 영상 위)"
                        case .spectrum: "스펙트럼 레인(자막 아래, 영상 위)"
                    } }())
                    if l.kind == .audio { row("소리", l.muted ? "음소거" : "음량 \(l.volumePercent)%") }
                    switch l.kind {
                    case .subtitle: row("자막", "\(store.timeline.subtitles(inLane: l.id).count)개")
                    case .spectrum: row("스펙트럼", "\(store.timeline.spectra(inLane: l.id).count)개(누르면 고르고, 끌어 옮기고, 가장자리를 끌어 길이를 바꾸고, Delete로 지움)")
                    case .video, .audio: row("클립", "\(store.timeline.clips(inLane: l.id).count)개")
                    }
                    Text("번호(V1·A1…)는 가운데 경계에서 센 위치이고 이름과 따로입니다. 이름·순서·음량은 왼쪽 \"클립 조정\" 탭이나 레인 머리 메뉴에서 바꿉니다.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("타임라인에서 클립이나 레인 머리를 선택하면 정보가 표시됩니다.").foregroundStyle(.secondary).font(.callout)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
        }
    }
    func laneText(_ id: UUID?) -> String {
        guard let id, let l = store.timeline.laneInfo(id) else { return "—" }
        return "\(store.timeline.laneLabel(id)) · \(l.name)" + (l.kind == .audio && l.muted ? " (음소거)" : "")
    }
    /// 연결 상태·어긋남(프레임과 초)
    static func linkText(_ t: Timeline, _ id: UUID) -> String {
        guard t.partner(of: id) != nil else {
            guard let c = t.clip(id) else { return "연결 안 됨" }
            if t.mediaHasVideo[c.mediaID] == false { return "연결 안 됨(소리 파일)" }
            return t.mediaHasAudio[c.mediaID] == true ? "연결 안 됨(따로 이동)" : "연결 안 됨(원본에 소리 없음)"
        }
        guard let o = t.syncOffset(of: id) else { return "연결됨" }
        if o == 0 { return "연결됨 · 동기 맞음" }
        return String(format: "연결됨 · 소리 어긋남 %@%d프레임(%@%.2f초)", o > 0 ? "+" : "−", abs(o), o > 0 ? "+" : "−", Double(abs(o)) / 30)
    }
    /// 클립 음량·음소거·페이드(초, 보이는 길이). 자른 조각의 부분 페이드는 시작·끝 음량을 덧붙인다.
    static func clipAudioText(_ a: ClipAudio, length l: Int) -> String {
        var parts = [a.muted ? "클립 음소거" : "클립 음량 \(a.volumePercent)%"]
        let fi = a.fadeIn.visible(in: l), fo = a.fadeOut.visible(in: l)
        parts.append(fi == 0 ? "페이드 인 없음" : "페이드 인 \(FadeText.seconds(fi))초" + (a.fadeIn.offset > 0 ? "(\(Int((a.fadeIn.edgeGain * 100).rounded()))%부터)" : ""))
        parts.append(fo == 0 ? "페이드 아웃 없음" : "페이드 아웃 \(FadeText.seconds(fo))초" + (a.fadeOut.offset > 0 ? "(\(Int((a.fadeOut.edgeGain * 100).rounded()))%까지)" : ""))
        return parts.joined(separator: " · ")
    }
    static func transformText(_ t: ClipTransform) -> String {
        t.isIdentity ? "기본(100%, 가운데)" : "\(NumberText.trim(t.percent, 4))% · X \(NumberText.trim(t.x, 3)) · Y \(NumberText.trim(t.y, 3))"
    }
    func row(_ k: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(k).font(.caption).foregroundStyle(.secondary)
            Text(v).font(.callout).textSelection(.enabled).lineLimit(2).truncationMode(.middle)
        }
    }
}

/// 페이드 길이 표시: 프레임(1/30 s) → 초(소수 둘째 자리, 끝 0 지움)
enum FadeText {
    static func seconds(_ frames: Int) -> String { NumberText.trim(Double(frames) / 30, 2) }
}

/// 소수 표시: 끝의 0을 지운 고정 소수(예: 68.9322, 181.235, 0)
enum NumberText {
    static func trim(_ v: Double, _ digits: Int) -> String {
        var s = String(format: "%.\(digits)f", v)
        if s.contains(".") { while s.hasSuffix("0") { s.removeLast() }; if s.hasSuffix(".") { s.removeLast() } }
        return s == "-0" ? "0" : s
    }
}

// MARK: - 왼쪽 "클립 조정" 탭

/// 고른 클립(또는 레인 머리)에 맞는 편집 칸(2026-10-11): 영상 크기·위치·초기화, 소리 레인 음량·음소거, 대상 레인, 레인 이름·순서·삭제.
/// 좁은 패널에서 읽히도록 세로로 쌓고 스크롤한다. 끌기 중에는 칸을 잠근다(끌기 값은 보이기만 함).
struct AdjustmentsView: View {
    @Bindable var store: ProjectStore
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let s = store.selectedSubtitle {
                    target(icon: "captions.bubble", title: s.isBlank ? "빈 자막" : (s.text.split(separator: "\n", omittingEmptySubsequences: false).first.map(String.init) ?? "자막"),
                           subtitle: "자막 · \(laneText(s.lane))")
                    SubtitleAdjustView(store: store, item: s)
                } else if let sp = store.selectedSpectrum {
                    // 스펙트럼(SP-1A 2B-3): 오디오 소스 고르기와 소스 경고, 소스가 덮지 않는 구간 안내(2C-2). 옮기기·트림은 타임라인(2C-1·2C-2), 모양은 2C-3.
                    target(icon: "waveform.path", title: "스펙트럼",
                           subtitle: "스펙트럼 · \(laneText(sp.lane)) · \(store.settings.timecode(sp.start))–\(store.settings.timecode(sp.end))")
                    AdjustSection(title: "소스") { SpectrumSourceAdjust(store: store, item: sp) }
                    SpectrumStyleAdjust(store: store, item: sp)
                        .id("\(sp.id)-\(store.projectSession)-\(store.spectrumSelectionRevision)")
                    Text("타임라인에서 옮기거나 길이를 바꿔도 소리 클립은 그대로입니다. 모양과 반응 강도는 조정하면 반영됩니다. Delete로 지웁니다.")
                        .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                } else if let id = store.selection, let c = store.timeline.clip(id), let kind = store.timeline.lane(of: id) {
                    target(icon: kind == .video ? "film" : "waveform", title: store.mediaByID[c.mediaID]?.name ?? "클립",
                           subtitle: "\(kind == .video ? "영상 클립" : "소리 클립") · \(laneText(c.lane))")
                    if let vc = store.transformClip {
                        AdjustSection(title: kind == .video ? "화면 크기·위치" : "연결된 영상의 크기·위치") { TransformAdjust(store: store, clip: vc) }
                    }
                    if let ac = store.audioTargetClip {
                        AdjustSection(title: kind == .audio ? "이 클립만 — 클립 소리" : "연결된 소리 클립만 — 클립 소리") {
                            ClipAudioAdjust(store: store, clip: ac, lane: ac.lane.flatMap { store.timeline.laneInfo($0) }, laneText: laneText(ac.lane))
                        }
                        AdjustSection(title: "스펙트럼") { SpectrumCreateAdjust(store: store, clip: ac) }
                    }
                    AdjustSection(title: "레인") { LaneDestinationAdjust(store: store, id: id, clip: c) }
                } else if let l = store.selectedLane.flatMap({ store.timeline.laneInfo($0) }) {
                    target(icon: { switch l.kind { case .video: "rectangle.stack"; case .audio: "speaker.wave.2"; case .subtitle: "captions.bubble"; case .spectrum: "waveform.path" } }(),
                           title: l.name, subtitle: "\(store.timeline.laneLabel(l.id)) · \(ProjectStore.laneKindName(l.kind))")
                    AdjustSection(title: "레인 설정") { LaneSettingsAdjust(store: store, lane: l) }
                    if l.kind == .audio { AdjustSection(title: "레인 전체 — \(store.timeline.laneLabel(l.id))의 모든 클립") { AudioLaneAdjust(store: store, lane: l) } }
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "slider.horizontal.3").font(.system(size: 26)).foregroundStyle(.tertiary)
                        Text("조정할 클립이 없습니다").foregroundStyle(.secondary)
                        Text("타임라인에서 클립을 고르면 화면 크기·위치, 그 클립의 음량·페이드, 레인을 여기에서 바꿀 수 있습니다. 레인 머리를 고르면 레인 이름·순서와 레인 전체 음량을 바꿉니다.")
                            .font(.caption).foregroundStyle(.tertiary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity).padding(.top, 24)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(store.selectedSpectrum == nil ? 10 : 4)
        }
    }
    func target(icon: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon).foregroundStyle(.secondary).frame(width: 16)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.callout.weight(.semibold)).lineLimit(2).truncationMode(.middle).help(title).textSelection(.enabled)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(2).textSelection(.enabled)
            }
        }
    }
    func laneText(_ id: UUID?) -> String {
        guard let id, let l = store.timeline.laneInfo(id) else { return "—" }
        return "\(store.timeline.laneLabel(id)) · \(l.name)"
    }
}

// Integer UI only; model values retain milli-pixel precision until a different integer is committed.
struct SpectrumStyleDraft {
    var startX: String, startY: String, endX: String, endY: String, height: String
    var reaction: String
    var lowHz: String, highHz: String, bands: String
    var windowMs: String, offsetMs: String
    var hueInterpolationDegrees: String
    var floorDB: String   // task 246 (R-54)
    var red: String, green: String, blue: String
    var outsideRed: String, outsideGreen: String, outsideBlue: String
    var thickness: String
    var sides: SpectrumItemStyle.Sides
    var mode: SpectrumItemStyle.Mode
    // Nearest integer, with exact halves away from zero. Integer arithmetic also handles Int.min.
    static func wholePixels(_ value: Int) -> Int {
        let quotient = value / 1000, remainder = value % 1000
        return quotient + (remainder >= 500 ? 1 : remainder <= -500 ? -1 : 0)
    }
    static func pixels(_ value: Int) -> String { String(wholePixels(value)) }
    init(_ style: SpectrumItemStyle) {
        let pixels = Self.pixels
        startX = pixels(style.startXMilli); startY = pixels(style.startYMilli)
        endX = pixels(style.endXMilli); endY = pixels(style.endYMilli)
        height = pixels(style.maxHeightMilli)
        thickness = pixels(style.thicknessMilli); sides = style.sides; mode = style.mode
        reaction = String(style.reactionPercent)
        lowHz = String(style.lowHz); highHz = String(style.highHz); bands = String(style.bands)
        windowMs = String(style.windowMs); offsetMs = String(style.offsetMs)
        hueInterpolationDegrees = String(style.hueInterpolationDegrees)
        floorDB = String(style.floorDB)
        red = String(style.red); green = String(style.green); blue = String(style.blue)
        let outside = style.resolvedOutsideRGB
        outsideRed = String(outside.red); outsideGreen = String(outside.green); outsideBlue = String(outside.blue)
    }
    struct Invalid: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }
    func style(from base: SpectrumItemStyle) throws -> SpectrumItemStyle {
        func milli(_ text: String, _ label: String, original: Int, range: ClosedRange<Int>) throws -> Int {
            let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.count <= 20,
                  text.range(of: #"^[+-]?[0-9]+$"#, options: .regularExpression) != nil,
                  let integer = Int(text) else {
                throw Invalid(message: "\(label): 소수점 없이 정수 px를 입력하세요.")
            }
            let (value, overflow) = integer.multipliedReportingOverflow(by: 1000)
            guard !overflow, range.contains(value) else {
                let minimum = range.lowerBound / 1000 + (range.lowerBound % 1000 == 0 ? 0 : 1)
                throw Invalid(message: "\(label): \(minimum)–\(range.upperBound / 1000) px 범위의 정수를 입력하세요.")
            }
            // Validate first: even the original fractional text must be rejected. Identical display
            // writebacks (Tab/Return/blur or reverting a draft) must not round the stored value.
            return integer == Self.wholePixels(original) ? original : value
        }
        func color(_ text: String, _ label: String) throws -> Int {
            let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.range(of: #"^[0-9]{1,3}$"#, options: .regularExpression) != nil,
                  let value = Int(text), (0...255).contains(value) else {
                throw Invalid(message: "\(label): 0–255 사이 정수를 입력하세요.")
            }
            return value
        }
        func integer(_ text: String, _ label: String, range: ClosedRange<Int>, unit: String = "") throws -> Int {
            let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.count <= 20,
                  text.range(of: #"^[+-]?[0-9]+$"#, options: .regularExpression) != nil,
                  let value = Int(text) else {
                throw Invalid(message: "\(label): 소수점 없이 정수를 입력하세요.")
            }
            guard range.contains(value) else {
                throw Invalid(message: "\(label): \(range.lowerBound)–\(range.upperBound)\(unit) 범위의 정수를 입력하세요.")
            }
            return value
        }
        let reactionText = reaction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard reactionText.range(of: #"^[0-9]{1,3}$"#, options: .regularExpression) != nil,
              let percent = Int(reactionText), (0...200).contains(percent) else {
            throw Invalid(message: "반응 강도: 0–200 사이 정수 %를 입력하세요.")
        }
        let low = try integer(lowHz, "시작 주파수", range: 1...23_999, unit: " Hz")
        let high = try integer(highHz, "끝 주파수", range: 2...24_000, unit: " Hz")
        guard low < high else {
            throw Invalid(message: "시작 주파수는 끝 주파수보다 작아야 합니다. 반대쪽 주파수는 자동으로 바꾸지 않습니다.")
        }
        let bandCount = try integer(bands, "주파수 밴드 수", range: 1...1024)
        // Reject unbounded timing drafts before any style reaches source-overlap helpers.
        let window = try integer(windowMs, "분석 창 길이", range: 1...1000, unit: " ms")
        let offset = try integer(offsetMs, "오디오 오프셋", range: -10_000...10_000, unit: " ms")
        var result = base
        result.hueInterpolationDegrees = try integer(hueInterpolationDegrees, "색조 보간",
            range: SpectrumNumericProperty.hueInterpolationDegrees.range, unit: "°")
        result.reactionPercent = percent
        result.lowHz = low; result.highHz = high; result.bands = bandCount
        result.windowMs = window; result.offsetMs = offset
        // task 246 (R-54): an unchanged dB floor text keeps the stored value even outside the inspector range (no silent rewrite).
        let floorText = floorDB.trimmingCharacters(in: .whitespacesAndNewlines)
        result.floorDB = floorText == String(base.floorDB) ? base.floorDB
            : try integer(floorDB, "dB 바닥", range: SpectrumNumericProperty.floorDB.range, unit: " dB")
        result.startXMilli = try milli(startX, "시작 X", original: base.startXMilli, range: -10_000_000...10_000_000)
        result.startYMilli = try milli(startY, "시작 Y", original: base.startYMilli, range: -10_000_000...10_000_000)
        result.endXMilli = try milli(endX, "끝 X", original: base.endXMilli, range: -10_000_000...10_000_000)
        result.endYMilli = try milli(endY, "끝 Y", original: base.endYMilli, range: -10_000_000...10_000_000)
        result.maxHeightMilli = try milli(height, "최대 높이", original: base.maxHeightMilli, range: 0...1_080_000)
        result.thicknessMilli = try milli(thickness, "두께", original: base.thicknessMilli, range: 500...64_000)
        result.sides = sides; result.mode = mode
        let outside = SpectrumItemStyle.RGB(red: try color(outsideRed, "바깥 빨강"),
            green: try color(outsideGreen, "바깥 초록"), blue: try color(outsideBlue, "바깥 파랑"))
        result.red = try color(red, "빨강"); result.green = try color(green, "초록"); result.blue = try color(blue, "파랑")
        if result.insideRGB != base.insideRGB || outside != base.resolvedOutsideRGB { result.outsideRGB = outside }
        guard hypot(Double(result.endXMilli - result.startXMilli), Double(result.endYMilli - result.startYMilli)) >= 1000 else {
            throw Invalid(message: "시작점과 끝점의 거리는 1 px 이상이어야 합니다.")
        }
        guard result.isValid else { throw Invalid(message: "기존 스펙트럼 설정을 확인해 주세요. 적용하지 않았습니다.") }
        return result
    }
}

// Valid numeric drafts are the source of truth; the view retains only the last valid swatch.
enum SpectrumPickerRGB {
    static func channels(_ draft: SpectrumStyleDraft, outside: Bool = false) -> (Int, Int, Int)? {
        let texts = outside ? [draft.outsideRed, draft.outsideGreen, draft.outsideBlue] : [draft.red, draft.green, draft.blue]
        let values = texts.compactMap { text -> Int? in
            let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.range(of: #"^[0-9]{1,3}$"#, options: .regularExpression) != nil,
                  let value = Int(text), (0...255).contains(value) else { return nil }
            return value
        }
        guard values.count == 3 else { return nil }
        return (values[0], values[1], values[2])
    }
    static func color(_ rgb: (Int, Int, Int)) -> Color {
        Color(.sRGB, red: Double(rgb.0) / 255, green: Double(rgb.1) / 255, blue: Double(rgb.2) / 255)
    }
    static func channels(_ color: Color) -> (Int, Int, Int)? { channels(NSColor(color)) }
    static func channels(_ color: NSColor) -> (Int, Int, Int)? {
        guard let rgb = color.usingColorSpace(.extendedSRGB) else { return nil }
        return quantized([rgb.redComponent, rgb.greenComponent, rgb.blueComponent])
    }
    static func quantized(_ components: [CGFloat]?) -> (Int, Int, Int)? {
        guard let components, components.count == 3,
              components.allSatisfy({ $0.isFinite }) else { return nil }
        // Owner-approved channel clipping in extended sRGB, not perceptual gamut compression.
        // A mapped wide-gamut color need not retain its original Display P3 appearance.
        let bytes = components.map { Int((min(1, max(0, $0)) * 255).rounded()) }
        return (bytes[0], bytes[1], bytes[2])
    }
}

private struct SpectrumDisclosureStyle: DisclosureGroupStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                configuration.isExpanded.toggle()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: configuration.isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.semibold))
                        .frame(width: 12)
                        .accessibilityHidden(true)
                    configuration.label
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(configuration.isExpanded ? "펼침" : "접힘")
            .accessibilityHint("섹션을 접거나 펼칩니다")
            if configuration.isExpanded {
                configuration.content
            }
        }
    }
}

// Layout changes placement without replacing the inputs when the sidebar resizes.
private struct SpectrumPropertyRowLayout: Layout {
    var minimumControlWidth: CGFloat = 72
    private let labelWidth: CGFloat = 70, gap: CGFloat = 6

    private func resolvedWidth(_ proposed: CGFloat?) -> CGFloat {
        guard let proposed, proposed.isFinite else { return labelWidth + gap + minimumControlWidth }
        return max(min(148, minimumControlWidth), proposed)
    }
    private func measure(_ width: CGFloat, _ views: Subviews) -> (Bool, CGFloat, CGSize, CGSize) {
        let inline = width >= labelWidth + gap + minimumControlWidth
        let controlWidth = inline ? width - labelWidth - gap : width
        let label = views[0].sizeThatFits(.init(width: inline ? labelWidth : width, height: nil))
        let control = views[1].sizeThatFits(.init(width: controlWidth, height: nil))
        return (inline, controlWidth, label, control)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = resolvedWidth(proposal.width)
        let (inline, _, label, control) = measure(width, subviews)
        return CGSize(width: width, height: inline ? max(label.height, control.height) : label.height + 4 + control.height)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = resolvedWidth(bounds.width)
        let (inline, controlWidth, label, control) = measure(width, subviews)
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.minY + (inline ? (bounds.height - label.height) / 2 : 0)),
                          anchor: .topLeading, proposal: .init(width: inline ? labelWidth : width, height: label.height))
        subviews[1].place(at: CGPoint(x: bounds.minX + (inline ? labelWidth + gap : 0),
                                     y: bounds.minY + (inline ? (bounds.height - control.height) / 2 : label.height + 4)),
                          anchor: .topLeading, proposal: .init(width: controlWidth, height: control.height))
    }
}

private struct SpectrumCoordinatePairLayout: Layout {
    private let columnGap: CGFloat = 4, axisGap: CGFloat = 3

    private func resolvedWidth(_ proposed: CGFloat?) -> CGFloat {
        guard let proposed, proposed.isFinite else { return 180 }
        return max(148, proposed) // Two native inputs of at least 72pt, separated by 4pt.
    }
    private func measure(_ width: CGFloat, _ views: Subviews) -> (Bool, CGFloat, [CGSize]) {
        let inline = width >= 180
        let column = (width - columnGap) / 2
        let x = views[0].sizeThatFits(.unspecified), y = views[2].sizeThatFits(.unspecified)
        let xf = views[1].sizeThatFits(.init(width: column - (inline ? x.width + axisGap : 0), height: nil))
        let yf = views[3].sizeThatFits(.init(width: column - (inline ? y.width + axisGap : 0), height: nil))
        return (inline, column, [x, xf, y, yf])
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = resolvedWidth(proposal.width)
        let (inline, _, sizes) = measure(width, subviews)
        let axes = max(sizes[0].height, sizes[2].height), fields = max(sizes[1].height, sizes[3].height)
        return CGSize(width: width, height: inline ? max(axes, fields) : axes + 2 + fields)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (inline, column, sizes) = measure(resolvedWidth(bounds.width), subviews)
        let axes = max(sizes[0].height, sizes[2].height)
        for axis in [0, 2] {
            let x = bounds.minX + (axis == 0 ? 0 : column + columnGap)
            subviews[axis].place(at: CGPoint(x: x, y: bounds.minY + (inline ? (bounds.height - sizes[axis].height) / 2 : 0)),
                                 anchor: .topLeading, proposal: .init(width: sizes[axis].width, height: sizes[axis].height))
            let inputWidth = column - (inline ? sizes[axis].width + axisGap : 0)
            subviews[axis + 1].place(at: CGPoint(x: x + (inline ? sizes[axis].width + axisGap : 0),
                                               y: bounds.minY + (inline ? (bounds.height - sizes[axis + 1].height) / 2 : axes + 2)),
                                     anchor: .topLeading, proposal: .init(width: inputWidth, height: sizes[axis + 1].height))
        }
    }
}

struct SpectrumStyleAdjust: View {
    @Bindable var store: ProjectStore
    let item: SpectrumItem
    let project: Int, selectionRevision: Int
    @State private var generation: Int
    @State private var focusedPixel: String?
    @State private var numericScrubToken: UUID?
    @State private var draft: SpectrumStyleDraft
    @State private var feedback: String?
    @State private var pickerActive = false
    @State private var lastValidSwatch: Color
    @State private var lastValidOutsideSwatch: Color
    @State private var positionExpanded = true
    @State private var appearanceExpanded = true
    init(store: ProjectStore, item: SpectrumItem) {
        self.store = store; self.item = item
        project = store.projectSession; selectionRevision = store.spectrumSelectionRevision
        _generation = State(initialValue: store.generation)
        _draft = State(initialValue: SpectrumStyleDraft(item.style))
        _lastValidSwatch = State(initialValue: SpectrumPickerRGB.color((item.style.red, item.style.green, item.style.blue)))
        let outside = item.style.resolvedOutsideRGB
        _lastValidOutsideSwatch = State(initialValue: SpectrumPickerRGB.color((outside.red, outside.green, outside.blue)))
    }
    private var validation: String? {
        do { _ = try draft.style(from: item.style); return nil }
        catch { return error.localizedDescription }
    }
    private var pickerContextIsCurrent: Bool {
        pickerActive && store.projectSession == project && store.selection == item.id &&
        store.spectrumSelectionRevision == selectionRevision && store.generation == generation &&
        store.gestureBase == nil && store.fileCommandsAvailable
    }
    private func colorControl(_ target: SpectrumColorTarget) -> some View {
        let outside = target == .outside
        let channels = SpectrumPickerRGB.channels(draft, outside: outside)
        let fallback = outside ? lastValidOutsideSwatch : lastValidSwatch
        return SpectrumColorWell(store: store, id: item.id, target: target, project: project,
            revision: selectionRevision, color: channels.map(SpectrumPickerRGB.color) ?? fallback,
            canBegin: {
                pickerActive && store.projectSession == project && store.selection == item.id &&
                    store.spectrumSelectionRevision == selectionRevision && validation == nil
            }, accepted: { syncNumericDraft(); feedback = nil }, invalid: {
                feedback = "색상을 sRGB로 변환하지 못했거나 유효하지 않은 성분입니다. 다른 색상을 선택하세요."
            })
            .disabled(channels == nil)
            .frame(minWidth: 72, idealHeight: 23)
    }
    /// task 246 (R-54): one Undo step that applies the reference-inspired Analog preset; every value stays adjustable afterwards.
    private func applyReferenceAnalogPreset() {
        guard pickerContextIsCurrent, let current = store.timeline.spectrum(item.id) else { return }
        leaveNumericTextEditing(); store.finishSpectrumLiveSession()
        draft = SpectrumStyleDraft(current.style.applyingReferenceAnalogPreset())
        commitLive(kind: "preset")
        store.finishSpectrumLiveSession()
    }
    private func commitLive(kind: String) {
        guard pickerContextIsCurrent, let current = store.timeline.spectrum(item.id) else { return }
        do {
            let style = try draft.style(from: current.style)
            if store.updateSpectrumLiveStyle(item.id, style: style, project: project, revision: selectionRevision, expectedGeneration: generation, kind: kind) {
                generation = store.generation
                draft = SpectrumStyleDraft(store.timeline.spectrum(item.id)!.style)
                feedback = nil
            }
        } catch { feedback = error.localizedDescription }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            AdjustSection(title: "스타일", horizontalInset: 2) {
                DisclosureGroup("위치 및 크기", isExpanded: $positionExpanded) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("1920×1080 기준 정수 px · 왼쪽 위가 원점")
                            .font(.caption2).foregroundStyle(.secondary)
                        point("시작점", x: .startX, y: .startY)
                        point("끝점", x: .endX, y: .endY)
                        field(.height)
                    }.padding(.top, 4)
                }
                Divider()
                DisclosureGroup("모양 및 색상", isExpanded: $appearanceExpanded) {
                    VStack(alignment: .leading, spacing: 6) {
                        property("표시 모드", minimumControlWidth: 100) {
                            Picker("표시 모드", selection: $draft.mode) {
                                Text("Digital").tag(SpectrumItemStyle.Mode.digital)
                                Text("Analog").tag(SpectrumItemStyle.Mode.analog)
                            }.labelsHidden().accessibilityLabel("표시 모드")
                        }
                        field(.thickness)
                        Slider(value: Binding(get: {
                            Double(SpectrumStyleDraft.wholePixels(store.timeline.spectrum(item.id)?.style.thicknessMilli ?? item.style.thicknessMilli))
                        }, set: { value in
                            draft.thickness = String(Int(value.rounded()))
                            commitLive(kind: "thickness-slider")
                        }), in: 1...64, step: 1, onEditingChanged: { editing in
                            if editing { leaveNumericTextEditing(); store.finishSpectrumLiveSession() }
                            else { store.finishSpectrumLiveSession() }
                        })
                        .accessibilityLabel("스펙트럼 두께")
                        .padding(.bottom, 8)
                        property("표시 방향", minimumControlWidth: 140) {
                            Picker("표시 방향", selection: $draft.sides) {
                                Text("위쪽 (above)").tag(SpectrumItemStyle.Sides.above)
                                Text("양쪽 (mirrored)").tag(SpectrumItemStyle.Sides.mirrored)
                                Text("아래쪽 (below)").tag(SpectrumItemStyle.Sides.below)
                                if draft.mode == .analog {   // task 246 (R-54): one connected line alternating above/below (Analog only)
                                    Text("위·아래 번갈아 (Both)").tag(SpectrumItemStyle.Sides.alternating)
                                }
                            }.labelsHidden().accessibilityLabel("표시 방향")
                        }
                        Button("Analog 기준 프리셋 적용 (Both · 28 밴드 · −40 dB)") { applyReferenceAnalogPreset() }
                            .accessibilityLabel("Analog 기준 프리셋 적용")
                            .help("Analog, 위·아래 번갈아, 밴드 28, dB 바닥 −40, 최대 높이 80 px, 두께 3 px로 바꿉니다. 위치·색상 등은 그대로이며 적용 뒤에도 조정할 수 있습니다.")
                        Text("방향은 시작점→끝점 기준선의 수직 방향 기준이며, 화면 위·아래와 다를 수 있습니다.")
                            .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        property("안쪽 색상 (Inside)") { colorControl(.inside) }
                        property("바깥 색상 (Outside)") { colorControl(.outside) }
                        field(.hueInterpolationDegrees)
                        if SpectrumPickerRGB.channels(draft) == nil || SpectrumPickerRGB.channels(draft, outside: true) == nil {
                            Text("RGB 입력을 0–255 정수로 완성하면 색상 선택기를 사용할 수 있습니다.")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }.padding(.top, 4)
                }
            }
            .disclosureGroupStyle(SpectrumDisclosureStyle())
            AdjustSection(title: "오디오 분석", horizontalInset: 2) {
                field(.lowHz)
                field(.highHz)
                field(.bands)
                field(.floorDB)
                field(.windowMs)
                field(.offsetMs)
                field(.reaction)
                Slider(value: Binding(get: {
                    Double(store.timeline.spectrum(item.id)?.style.reactionPercent ?? item.style.reactionPercent)
                }, set: { value in
                    draft.reaction = String(Int(value.rounded()))
                    commitLive(kind: "reaction-slider")
                }), in: 0...200, step: 1, onEditingChanged: { editing in
                    if editing {
                        leaveNumericTextEditing()
                    }
                    store.finishSpectrumLiveSession()
                })
                .accessibilityLabel("스펙트럼 반응 강도")
            }
            if let message = feedback ?? validation {
                Text(message).font(.caption).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            }
            Text("숫자를 좌우로 끌어 조정하고 Escape로 취소합니다. 클릭하면 직접 입력하며 Return 또는 입력란을 떠날 때 반영됩니다. 숫자·슬라이더 끌기는 각각 한 단계, 색상은 패널 닫힘·다른 편집 전까지 한 단계로 묶습니다.")
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .disabled(store.gestureBase != nil || !store.fileCommandsAvailable)
        .onAppear { pickerActive = true }
        .onDisappear {
            pickerActive = false
            if let numericScrubToken { store.cancelSpectrumNumericScrub(numericScrubToken) }
            if store.spectrumNumericScrubToken == nil, store.spectrumColorEditToken == nil, store.projectSession == project,
               store.selection == item.id, store.spectrumSelectionRevision == selectionRevision { store.finishSpectrumLiveSession() }
        }
        .onChange(of: draft.sides) { _, _ in commitLive(kind: "discrete") }
        .onChange(of: draft.mode) { _, mode in
            // task 246 (R-54): Both (alternating) is Analog-only; switching to Digital uses the two-sided Digital direction (mirrored).
            if mode == .digital, draft.sides == .alternating { draft.sides = .mirrored }
            commitLive(kind: "discrete")
        }
        .onChange(of: store.generation) { _, value in
            if generation != value, let current = store.timeline.spectrum(item.id) {
                generation = value; draft = SpectrumStyleDraft(current.style); feedback = nil
            }
        }
        .onChange(of: [draft.red, draft.green, draft.blue]) { _, _ in
            if let rgb = SpectrumPickerRGB.channels(draft) { lastValidSwatch = SpectrumPickerRGB.color(rgb) }
        }
        .onChange(of: [draft.outsideRed, draft.outsideGreen, draft.outsideBlue]) { _, _ in
            if let rgb = SpectrumPickerRGB.channels(draft, outside: true) { lastValidOutsideSwatch = SpectrumPickerRGB.color(rgb) }
        }
    }
    private func field(_ number: SpectrumNumericProperty) -> some View {
        property(number.title) { input(number) }
    }
    private func point(_ title: String, x: SpectrumNumericProperty, y: SpectrumNumericProperty) -> some View {
        property(title, minimumControlWidth: 180) {
            SpectrumCoordinatePairLayout {
                Text("X").font(.caption)
                input(x)
                Text("Y").font(.caption)
                input(y)
            }
        }
    }
    private func property<C: View>(_ title: String, minimumControlWidth: CGFloat = 72, @ViewBuilder control: () -> C) -> some View {
        SpectrumPropertyRowLayout(minimumControlWidth: minimumControlWidth) {
            Text(title).font(.caption).fixedSize(horizontal: false, vertical: true)
            control().frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
    private func numericText(_ number: SpectrumNumericProperty) -> Binding<String> {
        switch number {
        case .startX: $draft.startX
        case .startY: $draft.startY
        case .endX: $draft.endX
        case .endY: $draft.endY
        case .height: $draft.height
        case .thickness: $draft.thickness
        case .reaction: $draft.reaction
        case .lowHz: $draft.lowHz
        case .highHz: $draft.highHz
        case .bands: $draft.bands
        case .windowMs: $draft.windowMs
        case .offsetMs: $draft.offsetMs
        case .hueInterpolationDegrees: $draft.hueInterpolationDegrees
        case .floorDB: $draft.floorDB
        }
    }
    private func syncNumericDraft() {
        guard store.projectSession == project, store.selection == item.id,
              store.spectrumSelectionRevision == selectionRevision,
              let current = store.timeline.spectrum(item.id) else { return }
        generation = store.generation; draft = SpectrumStyleDraft(current.style)
    }
    private func leaveNumericTextEditing() {
        if focusedPixel != nil, let window = store.editorWindow,
           let editor = window.firstResponder as? NSTextView,
           let field = editor.delegate as? NSTextField, field.superview is SpectrumNumericControl {
            window.makeFirstResponder(nil)
        }
        focusedPixel = nil
    }
    private func input(_ number: SpectrumNumericProperty) -> some View {
        SpectrumNumericField(property: number, text: numericText(number), focus: $focusedPixel, store: store,
            commit: { commitLive(kind: "numeric") },
            begin: { token in
                guard pickerContextIsCurrent, validation == nil else {
                    feedback = validation; return false
                }
                let started = store.beginSpectrumNumericScrub(token, id: item.id, property: number,
                    project: project, revision: selectionRevision, expectedGeneration: generation)
                if started { numericScrubToken = token }
                return started
            }, update: { token, value in
                let result = store.updateSpectrumNumericScrub(token, value: value)
                if result == .accepted { syncNumericDraft(); feedback = nil }
                if result == .rejected {
                    switch number {
                    case .lowHz, .highHz:
                        feedback = "주파수는 1 ≤ 시작 < 끝 ≤ 24000 Hz여야 합니다. 반대쪽 주파수는 바꾸지 않았습니다."
                    case .bands:
                        feedback = "주파수 밴드 수는 1–1024 범위의 정수여야 합니다."
                    case .windowMs:
                        feedback = "분석 창 길이는 1–1000 ms 범위의 정수여야 합니다."
                    case .offsetMs:
                        feedback = "오디오 오프셋은 −10000–10000 ms 범위의 정수여야 합니다."
                    case .hueInterpolationDegrees:
                        feedback = "색조 보간은 0–360° 범위의 정수여야 합니다."
                    case .floorDB:
                        feedback = "dB 바닥은 −120–−1 dB 범위의 정수여야 합니다."
                    default:
                        feedback = "현재 좌표·범위에서는 이 값을 적용할 수 없습니다. 시작점과 끝점의 거리는 1 px 이상이어야 합니다."
                    }
                }
                return result
            }, finish: { token in
                store.finishSpectrumNumericScrub(token)
                if numericScrubToken == token { numericScrubToken = nil; syncNumericDraft() }
            }, cancel: { token in
                store.cancelSpectrumNumericScrub(token)
                if numericScrubToken == token { numericScrubToken = nil; syncNumericDraft(); feedback = nil }
            })
            .frame(minWidth: 72, maxWidth: .infinity)
    }
}

/// 스펙트럼 오디오 소스(SP-1A 2B-3): 목록의 값은 계보 키(글·차례가 아님). "(고르지 않음)" = nil. 지금 소스가 목록에 없으면(지워진 계보)
/// "(없음 — 지워진 소스)"를 선택된 채 보인다(다시 골라도 그대로) — 다른 소스로 바꾸지 않는다. 목록을 그리는 것만으로는 타임라인을 바꾸지 않는다.
/// 고르면 그린 때의 회차·보인 값과 함께 넘긴다(setSpectrumSource가 늦은 값을 거름). 경고는 늘 보인다.
/// 소스가 정상인데 스펙트럼 구간에 그 소스 조각이 없는 프레임이 있으면 경고와 따로(정보 색) 그 구간을 알린다(2C-2, 2C 결정 1 — 무음, 막지 않음).
struct SpectrumSourceAdjust: View {
    @Bindable var store: ProjectStore
    let item: SpectrumItem
    var body: some View {
        let opts = store.spectrumSourceOptions(), project = store.projectSession, current = item.sourceKey
        let unavailable = current.map { k in !opts.contains { $0.key == k } } ?? false
        let warnings = store.spectrumWarnings(item)
        VStack(alignment: .leading, spacing: 6) {
            Picker("오디오 소스", selection: Binding(get: { current }, set: { store.setSpectrumSource(item.id, key: $0, from: current, project: project) })) {
                Text("(고르지 않음)").tag(UUID?.none)
                if unavailable { Text("(없음 — 지워진 소스)").tag(current) }   // 골라도 같은 값이라 아무것도 바뀌지 않음(SwiftUI 항목 끄기는 팝업 항목에 적용되지 않음 — 관찰)
                ForEach(opts) { Text($0.label).tag(Optional($0.key)) }
            }
            .labelsHidden().controlSize(.small).accessibilityLabel("스펙트럼 오디오 소스")
            if warnings.isEmpty {
                Text("소스 정상 — 그 소리 계보의 조각이 움직이면 따라갑니다.").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(warnings.enumerated()), id: \.offset) { _, w in
                Label(store.spectrumWarningText(w), systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(w == .unset ? Color.orange : Color.red).fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)   // 고를 수 있는 글(복사 가능) — 접근성 트리에도 글로 보인다
            }
            let uncovered = store.spectrumUncoveredRanges(item)
            if !uncovered.isEmpty {
                Label(store.spectrumCoverageText(uncovered), systemImage: "info.circle")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
        }
        .disabled(store.gestureBase != nil)
    }
}

/// 조정 묶음 제목 + 내용
struct AdjustSection<Content: View>: View {
    let title: String
    var horizontalInset: CGFloat = 8
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary).lineLimit(2)
            content
        }
        .padding(.vertical, 8)
        .padding(.horizontal, horizontalInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.6), in: RoundedRectangle(cornerRadius: 6))
    }
}

/// 화면 크기·위치(A-015, 2026-10-11 소수 값). 크기 %(100 = 기본 맞춤, 소수 넷째 자리), X·Y(출력 화면 픽셀, 화면 가운데 기준, 오른쪽·아래가 +,
/// 소수 셋째 자리). 값을 입력하고 Return(또는 칸을 벗어남)이면 한 단계로 기록한다. 범위 밖 값은 범위 안으로 맞춘다.
/// 프리뷰 끌기 중에는 끌기 값을 보인다(칸은 잠김).
struct TransformAdjust: View {
    @Bindable var store: ProjectStore
    let clip: Clip
    @State private var scale: Double = 100
    @State private var x: Double = 0
    @State private var y: Double = 0
    /// task 249 UI-06: 이 칸에서 시작한 끌기 중(프리뷰 끌기와 같은 변형 끌기 — 한 끌기 = 실행 취소 한 단계, Esc = 시작 값)
    @State private var scrubbing = false
    static let scaleRange = Double(ClipTransform.scaleMicroRange.lowerBound) / 10_000...Double(ClipTransform.scaleMicroRange.upperBound) / 10_000
    static let xRange = Double(ClipTransform.offsetXMilliRange.lowerBound) / 1000...Double(ClipTransform.offsetXMilliRange.upperBound) / 1000
    static let yRange = Double(ClipTransform.offsetYMilliRange.lowerBound) / 1000...Double(ClipTransform.offsetYMilliRange.upperBound) / 1000
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            row("크기") {
                field(scale, decimals: 4, range: Self.scaleRange, step: 0.5, ax: "크기 퍼센트", id: "transform.scale") { scale = $0 } make: { ClipTransform(scale: $0 / 100, x: x, y: y) }
                Text("%").font(.caption)
                Stepper("", onIncrement: { scale += 5; apply() }, onDecrement: { scale -= 5; apply() }).labelsHidden().accessibilityLabel("크기 5%씩")
            }
            row("X") {
                field(x, decimals: 3, range: Self.xRange, step: 1, ax: "가로 위치 픽셀", id: "transform.x") { x = $0 } make: { ClipTransform(scale: scale / 100, x: $0, y: y) }
                Text("px").font(.caption)
            }
            row("Y") {
                field(y, decimals: 3, range: Self.yRange, step: 1, ax: "세로 위치 픽셀", id: "transform.y") { y = $0 } make: { ClipTransform(scale: scale / 100, x: x, y: $0) }
                Text("px").font(.caption)
            }
            Button("크기·위치 초기화") { store.setTransform(clip.id, nil) }.controlSize(.small).disabled(clip.transform == nil)
            Text("100%는 화면에 맞춘 원래 크기, X·Y는 화면 가운데에서 옮긴 출력 픽셀입니다. 숫자 칸을 좌우로 끌면 값이 바뀝니다(Option = 미세, Shift = 크게, 끌기 중 Esc = 취소). 프리뷰에서 테두리 안을 끌면 옮기고, 모서리를 끌면 비율을 유지해 크기를 바꿉니다.")
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .textFieldStyle(.roundedBorder)
        .disabled(store.gestureBase != nil && !scrubbing)
        .onAppear(perform: sync)
        .onChange(of: clip) { _, _ in if !scrubbing { sync() } }
        .onChange(of: store.liveTransform?.transform) { _, _ in sync() }
        .onChange(of: store.gestureBase == nil) { _, idle in if idle { scrubbing = false; sync() } }   // 끌기가 밖에서 끝나거나 중단되면
    }
    func row<C: View>(_ label: String, @ViewBuilder _ c: () -> C) -> some View {
        HStack(spacing: 4) { Text(label).font(.caption).frame(width: 24, alignment: .leading); c() }
    }
    /// 숫자 칸(task 249 UI-06): 입력(Return) = 한 단계 기록(이전과 같음), 가로 끌기 = 프리뷰 변형 끌기와 같은 한 묶음.
    func field(_ v: Double, decimals: Int, range: ClosedRange<Double>, step: Double, ax: String, id: String,
               set: @escaping (Double) -> Void, make: @escaping (Double) -> ClipTransform) -> some View {
        InspectorScrubField(value: v, decimals: decimals, range: range, step: step, axLabel: ax, identifier: id,
            submit: { set($0); apply() },
            begin: {
                guard store.gestureBase == nil, store.timeline.clip(clip.id) != nil else { return false }
                scrubbing = true
                store.beginTransformGesture()
                guard store.gestureBase != nil, scrubbing else {
                    if store.gestureBase != nil { store.cancelGesture() }   // 시작 중에 중단된 경우 남기지 않는다
                    scrubbing = false; return false
                }
                return true
            },
            update: { value in
                guard scrubbing else { return }
                // 끌기 시작 값의 다른 두 성분은 그대로(프리뷰 끌기 값 liveTransform이 칸 값을 맞춘다)
                store.updateTransformGesture(clip.id, make(value).clamped)
                set(value)
            },
            finish: { guard scrubbing else { return }; scrubbing = false; store.commitGesture(); sync() },
            cancel: { guard scrubbing else { return }; scrubbing = false; store.cancelGesture(); sync() })
        .frame(minWidth: 60, maxWidth: .infinity)
    }
    func sync() {
        let t = store.liveTransform.flatMap { $0.clip == clip.id ? $0.transform : nil } ?? clip.effectiveTransform
        scale = t.percent; x = t.x; y = t.y
    }
    func apply() {
        store.setTransform(clip.id, ClipTransform(scale: scale / 100, x: x, y: y).clamped)
        sync()
    }
}

/// 오디오 레인 음소거·음량(A-014). 음량은 0–100%, 슬라이더를 놓을 때(또는 숫자 칸에서 Return) 한 단계로 기록한다. 레인 전체에 적용된다
/// (2026-10-11부터 레인 머리를 골랐을 때만 보인다. 클립을 고르면 클립 음량·페이드가 보인다).
/// 정규화·리미터가 없어 여러 레인의 합이 크면 내보낸 소리가 잘릴 수 있다.
struct AudioLaneAdjust: View {
    @Bindable var store: ProjectStore
    let lane: Lane
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle("레인 음소거", isOn: Binding(get: { lane.muted }, set: { store.setLaneMuted(lane.id, $0) }))
                .toggleStyle(.checkbox).accessibilityLabel("레인 음소거")
            VolumeRow(label: "레인 음량", value: lane.volumePercent, axLabel: "레인 음량") { store.setLaneVolume(lane.id, $0) }
                .id(lane.id)   // 다른 레인을 고르면 입력 중이던 숫자를 버린다(다음 레인에 적용되지 않게)
                .disabled(lane.muted)
            Text("이 레인의 모든 클립에 곱해집니다(클립마다 음량은 클립을 골라 따로 바꿉니다). 0%는 무음, 100%는 원래 크기이며, 자동으로 줄이지 않으므로 여러 레인의 합이 크면 소리가 잘릴 수 있습니다.")
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .disabled(store.gestureBase != nil)
    }
}

/// 음량 한 줄: 이름 + 슬라이더(끌기 한 번 = 한 단계, 끌기 중 Esc는 시작 값으로) + 숫자 칸(Return = 한 단계) + %.
/// 슬라이더는 AppKit 보기(GainSlider)라 끌기 중 Esc를 받는다(SwiftUI Slider는 끌기 중 키를 받지 못해 되돌릴 수 없었다).
struct VolumeRow: View {
    let label: String
    let value: Int
    let axLabel: String
    let commit: (Int) -> Void
    @State private var live: Int?
    @State private var text = 100
    var body: some View {
        HStack(spacing: 6) {
            Text(label).font(.caption).foregroundStyle(.secondary).fixedSize()
            // 끌기가 끝나거나 Esc로 취소되면 숫자 칸을 저장된 값으로 되돌린다(놓아서 바뀐 값은 onChange(of: value)가 다시 맞춘다)
            GainSlider(value: value, axLabel: axLabel, onLive: { live = $0; text = $0 ?? value }, onCommit: commit)
                .frame(minWidth: 50, maxWidth: .infinity, minHeight: 18, maxHeight: 18)
            TextField(label, value: $text, format: .number.grouping(.never))
                .textFieldStyle(.roundedBorder).font(.caption).monospacedDigit().frame(width: 40)
                .onSubmit { let v = max(0, min(100, text)); text = v; if v != value { commit(v) } }
                .accessibilityLabel("\(axLabel) 퍼센트")
            Text("%").font(.caption)
        }
        .onAppear { text = value }
        .onChange(of: value) { _, v in if live == nil { text = v } }
    }
}

/// 소리 클립 음량·음소거·페이드(2026-10-11). 이 클립에만 적용된다(같은 레인의 다른 클립·레인 음량은 그대로).
/// 페이드 길이는 초(1/30 s 격자로 맞춤), Return을 누르면 한 단계(누르지 않고 다른 곳을 고르면 입력은 버린다). 다른 쪽 페이드와 겹치지 않게 줄인다.
struct ClipAudioAdjust: View {
    @Bindable var store: ProjectStore
    let clip: Clip
    let lane: Lane?
    let laneText: String
    @State private var fadeIn: Double = 0
    @State private var fadeOut: Double = 0
    var body: some View {
        let a = clip.effectiveAudio
        VStack(alignment: .leading, spacing: 6) {
            Toggle("클립 음소거", isOn: Binding(get: { a.muted }, set: { store.setClipAudio(clip.id, muted: $0) }))
                .toggleStyle(.checkbox).accessibilityLabel("클립 음소거")
            VolumeRow(label: "클립 음량", value: a.volumePercent, axLabel: "클립 음량") { store.setClipAudio(clip.id, volumePercent: $0) }
                .id(clip.id)   // 다른 클립을 고르면 입력 중이던 숫자를 버린다(다음 클립에 적용되지 않게)
                .disabled(a.muted)
            fadeRow("페이드 인", $fadeIn, partial: a.fadeIn.offset > 0 ? "자른 조각: 원래 페이드의 뒷부분(\(Int((a.fadeIn.edgeGain * 100).rounded()))%에서 시작)" : nil) {
                if let f = frames(fadeIn) { store.setClipAudio(clip.id, fadeInFrames: f) }
            }
            fadeRow("페이드 아웃", $fadeOut, partial: a.fadeOut.offset > 0 ? "자른 조각: 원래 페이드의 앞부분(\(Int((a.fadeOut.edgeGain * 100).rounded()))%까지)" : nil) {
                if let f = frames(fadeOut) { store.setClipAudio(clip.id, fadeOutFrames: f) }
            }
            Text("클립 길이 \(FadeText.seconds(clip.length))초. 두 페이드는 겹치지 않게 줄어듭니다. 타임라인에서 소리 클립 위쪽 모서리의 손잡이를 끌어도 됩니다.")
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Divider()
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("레인 전체: \(laneText)" + (lane.map { $0.muted ? " — 음소거" : " — 음량 \($0.volumePercent)%" } ?? ""))
                    .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if let l = lane { Button("레인 조정…") { store.selectLane(l.id) }.controlSize(.small).help("레인 머리를 골라 레인 전체 음량·음소거를 바꿉니다") }
            }
            Text("실제 크기 = 클립 음량 × 레인 음량 × 페이드").font(.caption2).foregroundStyle(.tertiary)
        }
        .textFieldStyle(.roundedBorder)
        .disabled(store.gestureBase != nil)
        .onAppear(perform: sync)
        .onChange(of: clip) { _, _ in sync() }
    }
    func fadeRow(_ label: String, _ v: Binding<Double>, partial: String?, apply: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(label).font(.caption).frame(width: 58, alignment: .leading)
                TextField(label, value: v, format: .number.precision(.fractionLength(0...2)).grouping(.never)).onSubmit { apply(); sync() }
                    .accessibilityLabel("\(label) 초")
                Text("초").font(.caption)
            }
            if let partial { Text(partial).font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
    }
    /// 초 → 프레임(2026-10-23 전체 검토): 숫자가 아니거나 무한이면 거부(nil, 칸은 sync로 되돌림 — 이전에는 0이 되어 페이드가 지워졌다),
    /// 30을 곱하기 전에 넉넉한 범위(0…2⁴⁰)로 맞춘다(이전: "1e308"에 멈춤). 클립 길이·다른 페이드에 맞추는 것은 지금처럼 모델(settingClipAudio)이 한다.
    func frames(_ sec: Double) -> Int? { NumericInput.scaledInt(sec, scale: 30, range: 0...(1 << 40)) }
    func sync() {
        let a = clip.effectiveAudio
        fadeIn = Double(a.fadeIn.visible(in: clip.length)) / 30; fadeOut = Double(a.fadeOut.visible(in: clip.length)) / 30
    }
}

/// 스펙트럼 만들기(SP-PUBLIC-01, 2026-11-23): 고른 소리 클립(또는 고른 영상에 연결된 소리)을 소스로 하는 스펙트럼을 만든다. 타임라인 문맥 메뉴의
/// "스펙트럼 추가"와 같은 저장소 명령(`addSpectrum`)이며 새 편집 경로가 아니다. 구간 = 그 소리 클립의 구간, 소스 = 그 클립의 계보, 한 단계(실행 취소).
struct SpectrumCreateAdjust: View {
    @Bindable var store: ProjectStore
    let clip: Clip
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button("이 소리로 스펙트럼 추가") { store.addSpectrum(fromAudioClip: clip.id, session: store.projectSession) }
                .controlSize(.small).accessibilityLabel("이 소리로 스펙트럼 추가")
            Text("이 소리 클립의 구간에, 이 소리를 소스로 하는 스펙트럼을 만들고 선택합니다. 소스·모양·위치는 만든 뒤 여기에서 바꿉니다. 스펙트럼이 있는 프로젝트는 아직 내보낼 수 없고, 새 저장 형식으로 저장됩니다.")
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .disabled(store.gestureBase != nil)
    }
}

/// 대상 레인(A-014): 클립(과 연결된 짝)의 레인. 위치는 그대로이고, 어느 쪽이든 겹치면 아무것도 옮기지 않는다.
struct LaneDestinationAdjust: View {
    @Bindable var store: ProjectStore
    let id: UUID
    let clip: Clip
    var body: some View {
        let t = store.timeline
        let kind = t.lane(of: id) ?? .video
        VStack(alignment: .leading, spacing: 6) {
            Text(kind == .video ? "이 영상 클립의 레인" : "이 소리 클립의 레인").font(.caption).foregroundStyle(.secondary)
            Picker("클립 레인", selection: Binding(get: { clip.lane ?? UUID() }, set: { store.relocateSelection(lane: $0, partnerLane: nil) })) {
                ForEach(t.lanesFromBoundary(kind)) { Text("\(t.laneLabel($0.id)) · \($0.name)").tag($0.id) }
            }
            .labelsHidden().controlSize(.small).accessibilityLabel("클립 레인")
            if let p = t.partner(of: id), let pk = t.lane(of: p.id) {
                Text(pk == .audio ? "연결된 소리의 레인" : "연결된 영상의 레인").font(.caption).foregroundStyle(.secondary)
                Picker("짝", selection: Binding(get: { p.lane ?? UUID() }, set: { store.relocateSelection(lane: nil, partnerLane: $0) })) {
                    ForEach(t.lanesFromBoundary(pk)) { Text("\(t.laneLabel($0.id)) · \($0.name)").tag($0.id) }
                }
                .labelsHidden().controlSize(.small).accessibilityLabel("연결된 짝의 레인")
            }
            Text("시각은 그대로입니다. 대상 레인에서 겹치면 옮기지 않습니다.").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .disabled(store.gestureBase != nil)
    }
}

/// 레인 이름·순서·삭제(A-014). 이름은 Return을 누르면 한 단계로 바꾸고(누르지 않고 다른 곳을 고르면 입력은 버린다), 비우면 이전 이름을 유지한다.
struct LaneSettingsAdjust: View {
    @Bindable var store: ProjectStore
    let lane: Lane
    @State private var name = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text("이름").font(.caption).frame(width: 28, alignment: .leading)
                TextField("레인 이름", text: $name).textFieldStyle(.roundedBorder).onSubmit(commitName).accessibilityLabel("레인 이름")
            }
            HStack(spacing: 6) {
                Button { store.moveLane(lane.id, by: -1) } label: { Image(systemName: "arrow.up") }.help("레인을 위로").disabled(!store.canMoveLane(lane.id, by: -1))
                    .accessibilityLabel("레인을 위로")
                Button { store.moveLane(lane.id, by: 1) } label: { Image(systemName: "arrow.down") }.help("레인을 아래로").disabled(!store.canMoveLane(lane.id, by: 1))
                    .accessibilityLabel("레인을 아래로")
                Spacer(minLength: 4)
                Button(lane.kind == .spectrum ? "레인 삭제" : "삭제…", role: .destructive) { store.requestRemoveLane(lane.id) }.disabled(!store.canRemoveLane(lane))
            }
            .controlSize(.small)
            Text({ switch lane.kind {
                case .video: "위 레인이 아래 레인을 가립니다."
                case .audio: "음소거하지 않은 오디오 레인을 모두 더합니다."
                case .subtitle: "자막은 모든 영상 위에 그리고, 위 자막 레인이 아래 자막 레인 위에 그립니다."
                case .spectrum: "스펙트럼은 영상 위·자막 아래에 그립니다. 스펙트럼을 누르면 고르고, 끌어 옮기고, 가장자리를 끌어 길이를 바꾸고, Delete로 지웁니다. 레인 삭제는 이 레인의 스펙트럼을 함께 바로 지웁니다. 실행 취소로 되돌릴 수 있습니다."
            } }())
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .disabled(store.gestureBase != nil)
        .onAppear { name = lane.name }
        .onChange(of: lane) { _, l in name = l.name }
    }
    func commitName() {
        if name != lane.name, !store.renameLane(lane.id, to: name) { name = lane.name }
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { name = lane.name }
    }
}

// MARK: - 가져오기·내보내기 진행 카드

/// 진행 카드·완료 시트 공용 색(A-011 시각 조정). 영상 위·밝은/어두운 모양 어디서나 읽히도록 불투명 남색과 고정 글자색을 쓴다.
enum OTFTheme {
    static let navy = Color(red: 0x17 / 255, green: 0x23 / 255, blue: 0x34 / 255)          // #172334
    static let primaryText = Color.white
    static let secondaryText = Color(red: 0xCB / 255, green: 0xD5 / 255, blue: 0xE1 / 255)  // #CBD5E1
    static let accent = Color(red: 0x38 / 255, green: 0xBD / 255, blue: 0xF8 / 255)         // #38BDF8 청록·파랑 채움
    static let track = Color(red: 0x0B / 255, green: 0x12 / 255, blue: 0x1C / 255)          // 어두운 막대 바탕
    static let border = Color.white.opacity(0.14)
    static let buttonFill = Color(red: 0x33 / 255, green: 0x41 / 255, blue: 0x55 / 255)     // #334155
    static let cornerRadius: CGFloat = 12
}

/// 진행 막대: 진행률이 있으면 채움, 없으면(nil) 움직이는 구간(꾸민 백분율 없음).
struct OTFProgressBar: View {
    let value: Double?
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(OTFTheme.track).overlay(Capsule().stroke(Color.white.opacity(0.10), lineWidth: 1))
                if let v = value {
                    Capsule().fill(OTFTheme.accent).frame(width: max(0, min(1, v)) * g.size.width)
                } else {
                    TimelineView(.animation) { ctx in
                        let t = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6) / 1.6
                        let w = g.size.width * 0.3
                        Capsule().fill(OTFTheme.accent).frame(width: w).offset(x: (g.size.width + w) * t - w)
                    }
                    .clipShape(Capsule())
                }
            }
        }
        .frame(height: 8)
    }
}

/// 작은 회전 표시(2026-10-11, 가져오기 현재 파일): 순수 SwiftUI 호(시스템 ProgressView는 화면 밖 그림에 빈 표시로 나와 자체 검사로 볼 수 없었다).
/// 돌아가는 것은 "진행 중"을 뜻할 뿐 진행률이 아니다.
struct OTFSpinner: View {
    var body: some View {
        TimelineView(.animation) { ctx in
            let a = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1) * 360
            Circle().trim(from: 0, to: 0.72).stroke(OTFTheme.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(a))
        }
        .frame(width: 12, height: 12)
    }
}

/// 취소 단추: 보이는 바탕·흰 글자·키보드 초점 표시(전체 키보드 접근에서 Tab으로 올 때)
struct OTFCardButtonStyle: ButtonStyle {
    var primary = false
    func makeBody(configuration: Configuration) -> some View { StyledLabel(configuration: configuration, primary: primary) }
    struct StyledLabel: View {
        let configuration: Configuration
        let primary: Bool
        @Environment(\.isEnabled) private var enabled
        @Environment(\.isFocused) private var focused
        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(primary ? Color(red: 0x08 / 255, green: 0x1A / 255, blue: 0x2B / 255) : OTFTheme.primaryText)
                .padding(.horizontal, 14).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(primary ? OTFTheme.accent : OTFTheme.buttonFill)
                    .brightness(configuration.isPressed ? -0.08 : 0))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(focused ? OTFTheme.accent : Color.white.opacity(0.18), lineWidth: focused ? 2 : 1))
                .opacity(enabled ? 1 : 0.6)
        }
    }
}

/// 진행 카드(가져오기·내보내기 공용 모양). 작업 상태는 각 작업이 따로 가진다.
/// 순서: 제목·백분율 → 파일 이름·개수(있으면) → 진행 막대 → 경과·남은 시간(있으면) → 취소.
/// 편집기 루트 겹침의 가운데에 놓고, 카드 자체만 포인터를 받는다(편집기를 어둡게 하거나 막지 않음).
struct TaskProgressCard: View {
    let title: String
    let percentText: String?
    let infoLines: [String]
    /// 현재 항목(파일 이름 등)과 그 옆의 회전 표시(2026-10-11, 가져오기): 막대의 전체 진행률과 따로, 항목 하나의 진행률을 모를 때.
    var activity: String? = nil
    let progress: Double?
    let timeLine: String?
    /// nil이면 취소 단추 없음(끝난 상태 카드)
    let cancelTitle: String?
    let cancelling: Bool
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                if progress == nil {   // 길이를 모르는 작업: 막대 대신 회전 표시(채워진 비율처럼 보이지 않게)
                    ProgressView().progressViewStyle(.circular).controlSize(.small).tint(OTFTheme.accent)
                        .accessibilityLabel("진행 중(진행률 알 수 없음)")
                }
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(OTFTheme.primaryText).lineLimit(1)
                Spacer(minLength: 8)
                if let percentText {
                    Text(percentText).font(.system(size: 15, weight: .semibold)).monospacedDigit().foregroundStyle(OTFTheme.primaryText)
                }
            }
            if let activity {
                HStack(spacing: 7) {
                    OTFSpinner().accessibilityLabel("현재 파일 확인 중(파일 진행률 알 수 없음)")
                    Text(activity).font(.system(size: 13)).foregroundStyle(OTFTheme.primaryText).lineLimit(1).truncationMode(.middle).help(activity)
                }
            }
            ForEach(infoLines, id: \.self) { d in
                Text(d).font(.system(size: 13)).foregroundStyle(OTFTheme.secondaryText).lineLimit(1).truncationMode(.middle).monospacedDigit()
                    .help(d)
            }
            if let progress {
                OTFProgressBar(value: progress)
                    .accessibilityElement()
                    .accessibilityLabel(title)
                    .accessibilityValue(percentText ?? "")
            }
            HStack(spacing: 10) {
                if let timeLine {
                    Text(timeLine).font(.system(size: 13)).monospacedDigit().foregroundStyle(OTFTheme.secondaryText).lineLimit(1)
                }
                Spacer(minLength: 8)
                if let cancelTitle {
                    Button(cancelling ? "취소하는 중…" : cancelTitle, action: onCancel)
                        .buttonStyle(OTFCardButtonStyle())
                        .disabled(cancelling)
                }
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 16)
        .frame(minWidth: 0, idealWidth: 440, maxWidth: 460)
        .background(RoundedRectangle(cornerRadius: OTFTheme.cornerRadius).fill(OTFTheme.navy))
        .overlay(RoundedRectangle(cornerRadius: OTFTheme.cornerRadius).stroke(OTFTheme.border, lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// 가져오기 카드(2026-10-11 갱신): 막대는 묶음 전체 진행률(처리한 파일 ÷ 전체, 받아들임·거부 모두, 반영 전에는 100% 아님).
/// 파일 하나의 진행률은 잴 수 없어 현재 파일 이름 옆에 회전 표시를 따로 둔다(막대에 움직이는 조각·꾸민 백분율 없음).
/// 처리한 수/전체 수, 경과 시간·현재 단계. 1초마다 경과 시간을 다시 그린다(단조 시계, 진행률에는 쓰지 않음).
struct ImportProgressCard: View {
    @Bindable var store: ProjectStore
    let progress: ProjectStore.ImportProgress
    let onCancel: () -> Void
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let f = progress.fraction
            let current = progress.completed < progress.total && !progress.cancelling ? progress.currentName : nil
            let stage = progress.cancelling ? "취소하는 중" : (progress.stage ?? "확인 준비 중")
            return TaskProgressCard(title: progress.cancelling ? "가져오기 취소하는 중…" : "미디어 가져오는 중…", percentText: ImportProgressCard.percent(f),
                                    infoLines: ["\(progress.completed)/\(progress.total)개 처리"], activity: current,
                                    progress: f, timeLine: ClockText.elapsed(store.monoSeconds() - progress.startedAt) + " · " + stage,
                                    cancelTitle: "취소", cancelling: progress.cancelling, onCancel: onCancel)
        }
    }
    /// 내림한 백분율(반올림으로 100%를 미리 보이지 않게)
    static func percent(_ f: Double) -> String { "\(Int((max(0, min(1, f)) * 100).rounded(.down)))%" }
}

/// 가져오기 완료 카드(2026-10-11): 묶음을 반영하고 하나 이상 추가한 뒤에만 100%. 잠깐 보인 뒤 사라진다(취소 단추 없음).
struct ImportDoneCard: View {
    let done: ProjectStore.ImportDone
    var body: some View {
        var parts = ["추가 \(done.added)개"]
        if done.rejected > 0 { parts.append("가져올 수 없음 \(done.rejected)개") }
        if done.skipped > 0 { parts.append("이미 있음 \(done.skipped)개") }
        return TaskProgressCard(title: "가져오기 완료", percentText: "100%", infoLines: ["\(done.total)/\(done.total)개 처리 · " + parts.joined(separator: " · ")],
                                progress: 1, timeLine: ClockText.elapsed(done.elapsed), cancelTitle: nil, cancelling: false, onCancel: {})
    }
}

/// 프로젝트 열기 카드(2026-10-11): 파일 읽기 → 원본 미디어 확인(k/n, 현재 원본 이름, 검사 단계), 경과 시간, 취소(현재 프로젝트 그대로).
struct OpenProgressCard: View {
    @Bindable var store: ProjectStore
    let progress: ProjectStore.OpenProgress
    let onCancel: () -> Void
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            var lines: [String] = []
            if progress.total > 0 { lines.append("원본 \(progress.completed)/\(progress.total)개 확인 완료") }
            if let n = progress.currentName, !progress.cancelling { lines.insert(n, at: 0) }
            return TaskProgressCard(title: progress.cancelling ? "열기 취소하는 중…" : "프로젝트 여는 중…", percentText: nil, infoLines: lines,
                                    progress: nil, timeLine: ClockText.elapsed(store.monoSeconds() - progress.startedAt) + " · " + (progress.cancelling ? "취소하는 중" : progress.stage),
                                    cancelTitle: "취소", cancelling: progress.cancelling, onCancel: onCancel)
        }
    }
}

/// 내보내기 카드: 진행률(1.0은 검증·승격 성공 뒤에만), 경과 시간, 남은 시간 추정. 1초마다 다시 그린다(단조 시계).
struct ExportProgressCard: View {
    @Bindable var store: ProjectStore
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let now = store.monoSeconds()
            let p: Double = { if case .running(let v) = store.exportPhase { return v }; return 0 }()
            TaskProgressCard(title: store.exportCancelling ? "내보내기 취소하는 중…" : "내보내는 중", percentText: String(format: "%.0f%%", (p * 100).rounded(.down)),
                             infoLines: [], progress: p,
                             timeLine: ClockText.elapsed(store.exportEstimator.elapsed(at: now)) + " · "
                                + (store.exportCancelling ? "취소 중" : ClockText.remaining(store.exportEstimator.remaining(at: now))),
                             cancelTitle: "취소", cancelling: store.exportCancelling) { store.cancelExport() }
        }
    }
}

#if DEBUG
/// 자체 검사 전용: 카드 테두리(편집기 루트 좌표)
struct CardFrameKey: PreferenceKey {
    static let defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) { let n = nextValue(); if n != .zero { value = n } }
}
#endif
