import AppKit
import OnTheFrameEngine
import SwiftUI
import os

@main
struct OnTheFrameApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var store = ProjectStore.shared

    var body: some Scene {
        #if DEBUG
        let _ = AppDelegate.traceWindowLifecycle("scene body")
        #endif
        Window("ON THE FRAME", id: "main") {
            ContentView(store: store)
                // 최소 크기는 패널 최소 크기에서 정한다(EditorLayout). 작은 화면에서는 EditorLayout이 창 최소 크기를 쓸 수 있는 영역에 맞춰 줄인다.
                .frame(minWidth: EditorLayout.minContent.width, minHeight: EditorLayout.minContent.height)
        }
        // 창 위치·크기는 EditorLayout이 처음 70% 가운데 / 마지막 보통 창 되살리기로 직접 관리한다(SwiftUI 창 복원과 겹치지 않게 끔)
        .restorationBehavior(.disabled)
        // The singleton editor must open even when no restorable scene exists.
        .defaultLaunchBehavior(.presented)
        .commands {
            // 파일(A-013): 프로젝트 하나를 편집기 창 하나에서. 새로 만들기·열기·최근·Finder 열기는 같은 저장하지 않은 변경 처리를 거친다.
            // 알림·시트·패널이 떠 있는 동안 파일 명령은 꺼진다(CP-03, fileCommandsAvailable). 저장소 함수도 같은 확인으로 막는다.
            CommandGroup(replacing: .newItem) {
                NewProjectButton(store: store)
                Button("프로젝트 열기…") { store.requestOpenProject(nil) }.keyboardShortcut("o").disabled(!store.fileCommandsAvailable)
                Menu("최근 프로젝트") {
                    ForEach(store.recentProjects) { r in Button(r.name) { store.openRecent(r) }.disabled(!store.fileCommandsAvailable) }
                    if !store.recentProjects.isEmpty { Divider() }
                    Button("목록 지우기") { store.clearRecents() }.disabled(store.recentProjects.isEmpty)
                }
                Divider()
                Button("미디어 가져오기…") { store.presentImportPanel() }.keyboardShortcut("i").disabled(!store.fileCommandsAvailable)
                if store.imageImportBusy {
                    Button("미디어 가져오기 취소") { store.cancelImport() }
                }
                Button("내보내기…") { store.presentExportPanel() }.keyboardShortcut("e")
                    .disabled(!store.fileCommandsAvailable || (!store.canExport && store.exportBlockReason == nil))
                Button("미디어 재연결…") { store.relinkFirstMissing() }.disabled(!store.fileCommandsAvailable || store.missingMedia.isEmpty)
                #if DEBUG
                if SpectrumContinuityTrace.ownerEnabled {
                    Button("Spectrum 재생 진단 수집") {
                        do {
                            let url = try SpectrumContinuityTrace.collectOwnerPlayback(store)
                            NSWorkspace.shared.activateFileViewerSelecting([url])
                        } catch {
                            NSApp.presentError(error)
                        }
                    }.disabled(!store.fileCommandsAvailable)
                }
                #endif
            }
            CommandGroup(replacing: .saveItem) {
                Button("프로젝트 저장") { store.saveProject() }.keyboardShortcut("s").disabled(!store.fileCommandsAvailable)
                Button("다른 이름으로 저장…") { store.saveProject(saveAs: true) }.keyboardShortcut("s", modifiers: [.command, .shift]).disabled(!store.fileCommandsAvailable)
            }
            // 단축키는 흔히 쓰는 기본값(D-019·D-027, 완전 호환을 주장하지 않음). 키 입력은 KeyRouting이 실제 상태로 판단해 처리하고,
            // 메뉴는 표시·마우스 선택용이다(SwiftUI 메뉴 항목 상태는 메뉴를 열 때만 갱신되어 키 등가물로는 믿을 수 없었다).
            // 수정 키 없는 키(Space, ←/→, Home/End, Delete)는 메뉴 키 등가물로 두지 않고 제목에 키를 적는다.
            CommandGroup(replacing: .undoRedo) {
                Button("실행 취소") { store.menuUndo() }.keyboardShortcut("z").disabled(!store.undoMenuEnabled)
                Button("다시 실행") { store.menuRedo() }.keyboardShortcut("z", modifiers: [.command, .shift]).disabled(!store.redoMenuEnabled)
            }
            // 편집 > 복사하기·붙여넣기(2026-10-11): 편집기에 초점이 있으면 타임라인 클립(앱 안 클립보드), 텍스트 입력 중이면 표준 텍스트 동작.
            // 키 입력은 KeyRouting이 판단한다(텍스트 입력 중에는 이 메뉴 키 등가물 → 응답자 체인). 텍스트에서 늘 쓰도록 항목을 끄지 않는다.
            // 오려두기·모두 선택·붙여넣고 스타일 맞추기는 텍스트 전용(타임라인 잘라내기는 없음): 편집기 초점이면 경고음만(CP-07, 2026-10-22).
            // 삭제: 텍스트 입력 중이면 표준 텍스트 삭제, 편집기 초점이면 고른 클립·자막 삭제(빈틈 남김, Delete 키와 같음).
            CommandGroup(replacing: .pasteboard) {
                Button("오려두기") { store.menuTextOnly(#selector(NSText.cut(_:))) }.keyboardShortcut("x")
                Button("복사하기") { store.menuCopy() }.keyboardShortcut("c")
                Button("붙여넣기") { store.menuPaste() }.keyboardShortcut("v")
                Button("붙여넣고 스타일 맞추기") { store.menuTextOnly(#selector(NSTextView.pasteAsPlainText(_:))) }.keyboardShortcut("v", modifiers: [.command, .option, .shift])
                Button("삭제") { store.menuDelete() }
                Button("모두 선택") { store.menuTextOnly(#selector(NSText.selectAll(_:))) }.keyboardShortcut("a")
            }
            CommandMenu("타임라인") {
                // 편집 도구(D-030): 체크 표시는 지금 도구. 수정 키 없는 V·C는 메뉴 키 등가물로 두지 않고 제목에만 적는다(키는 KeyRouting).
                Picker("편집 도구", selection: Binding(get: { store.tool }, set: { store.setTool($0) })) {
                    Text("선택 도구  V").tag(ProjectStore.EditTool.selection)
                    Text("자르기 도구  C").tag(ProjectStore.EditTool.cut)
                    Text("텍스트 도구  T").tag(ProjectStore.EditTool.text)
                }
                .pickerStyle(.inline).labelsHidden().disabled(store.gestureBase != nil)
                Divider()
                Button("재생 헤드에서 자르기") { store.menuSplit() }.keyboardShortcut("k").disabled(!store.canSplit)
                // 일반 삭제는 빈틈을 남기고, 리플 삭제는 뒤 클립을 당긴다(D-020, ON THE FRAME 기본값)
                Button("선택한 클립 삭제(빈틈 남김)  Delete") { store.deleteSelection(ripple: false) }
                    .disabled(store.selection == nil || !store.editorFocused || store.gestureBase != nil)
                Button("선택한 클립 리플 삭제  ⇧Delete") { store.deleteSelection(ripple: true) }
                    .disabled(store.selection == nil || !store.editorFocused || store.gestureBase != nil)
                Divider()
                // 연결(A-012): 연결된 영상·소리는 함께 선택·편집된다. 연결 해제 뒤 따로 옮기거나 다듬을 수 있다.
                Button("연결 해제(영상·소리 따로 편집)") { store.unlinkSelection() }.disabled(!store.canUnlink || store.gestureBase != nil)
                Button("연결(⌘-클릭한 클립과)") { store.linkSelection() }.disabled(!store.canLink || store.gestureBase != nil)
                Divider()
                // 레인(A-014): 추가·순서·삭제는 레인 머리 문맥 메뉴와 정보 패널에도 있다. 새 영상 레인은 맨 위, 새 오디오 레인은 맨 아래(가운데 경계에서 바깥쪽)
                Button("영상·소리 레인 쌍 추가") { store.addLanePair() }.disabled(store.gestureBase != nil)
                Button("영상 레인 추가") { store.addLane(.video) }.disabled(store.gestureBase != nil)
                Button("오디오 레인 추가") { store.addLane(.audio) }.disabled(store.gestureBase != nil)
                Button("자막 레인 추가") { store.addLane(.subtitle) }.disabled(store.gestureBase != nil)
                Divider()
                // 레인 세로 확대(LANE-VERTICAL-ZOOM-01): 대상은 선택으로 정한다(없음 = 모든 레인, 레인 = 그 레인, 클립 = 그 클립의 레인).
                // 키는 KeyRouting이 처리하므로 메뉴 키 등가물로 두지 않고 제목에만 적는다(한 번 누름 = 한 번 동작).
                Button("레인 세로 확대  ⌥⌘=") { store.verticalZoom(step: 1) }.disabled(store.gestureBase != nil)
                Button("레인 세로 축소  ⌥⌘−") { store.verticalZoom(step: -1) }.disabled(store.gestureBase != nil)
                Button("모든 레인 맞춤") { store.fitAllLanes() }.disabled(store.gestureBase != nil)
                // task 249 UI-02: 처음부터 끝까지 보이는 폭에 맞춤(단축키 없음 — 기존 단축키와 겹치지 않게 메뉴·단추로만)
                Button("타임라인 맞춤") { store.fitTimeline() }
                Divider()
                // 자막(2026-10-22): 재생 헤드에 기본 길이(3초) 자막. 기본 단축키 없음. 자막 레인이 없으면 S1을 함께 만든다.
                Button("자막 추가") { store.addSubtitleAtPlayhead() }.disabled(store.gestureBase != nil || !store.fileCommandsAvailable)
            }
            // 보기: 패널 접기·펼치기와 기본 배치(창 위치·크기는 바꾸지 않음)
            CommandGroup(before: .toolbar) {
                Button(EditorLayout.shared.mediaCollapsed ? "왼쪽 패널 펼치기" : "왼쪽 패널 접기") { EditorLayout.shared.toggleMedia() }
                Button(EditorLayout.shared.inspectorCollapsed ? "클립 정보 펼치기" : "클립 정보 접기") { EditorLayout.shared.toggleInspector() }
                Button("기본 배치로 재설정") { EditorLayout.shared.resetToDefault() }
                Divider()
            }
            CommandMenu("재생") {
                Button(store.isPlaying ? "일시정지  Space" : store.playbackRequested ? "재생 대기 취소  Space" : "재생  Space") {
                    store.togglePlay()
                }.disabled(!store.canRequestPlayback)
                Button("이전 프레임  ←") { store.step(-1) }.disabled(store.timeline.isEmpty)
                Button("다음 프레임  →") { store.step(1) }.disabled(store.timeline.isEmpty)
                Button("처음으로  Home") { store.pauseForEdit(); store.seek(to: 0) }.disabled(store.timeline.isEmpty)
                Button("끝으로  End") { store.pauseForEdit(); store.seek(to: store.durationFrames) }.disabled(store.timeline.isEmpty)
                Divider()
                // task 249 UI-04: 재생 중 재생 헤드 따라가기(타임라인 툴바 단추와 같은 설정)
                Toggle("재생 헤드 따라가기", isOn: Binding(get: { store.followPlayhead }, set: { store.followPlayhead = $0 }))
            }
        }
    }
}

/// File > New also presents the existing editor scene when no window is attached.
private struct NewProjectButton: View {
    @Bindable var store: ProjectStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let _ = store.registerEditorScenePresenter { [openWindow] in openWindow(id: "main") }
        Button("새 프로젝트") {
            store.requestNewProject { openWindow(id: "main") }
        }
        .keyboardShortcut("n").disabled(!store.fileCommandsAvailable)
    }
}

/// Finder·`open -a`로 열린 파일 처리. Debug 빌드에서는 숨은 자체 검사(-OTFSelfTest, 개발 검증용) 진입점도 둔다.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        Self.traceWindowLifecycle("didFinishLaunching")
        #endif
        let store = ProjectStore.shared
        guard NSApp.modalWindow == nil, store.editorWindow?.attachedSheet == nil else { return }
        // Initial presentation is not a New Project transaction. If attachment is
        // still pending, retain the visibility intent for attachEditorWindow.
        store.requestInitialEditorPresentation()
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if ProcessInfo.processInfo.arguments.contains("-OTFStartupFrameContract"),
           let token = environment["OTF_CONTINUOUS_RUN"], let run = UUID(uuidString: token),
           environment["OTF_DIRECT_REGRESSION"] == "1" {
            SpectrumPlaybackSelfTest.runDirectStartupContract(runID: run)
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-OTFContinuousParityTest"),
           let fixture = environment["OTF_CONTINUOUS_FIXTURE"], let token = environment["OTF_CONTINUOUS_RUN"],
           let run = UUID(uuidString: token), environment["OTF_RESULT_FD"] != nil {
            Task { await StillFrameParitySelfTest.run(folder: URL(fileURLWithPath: fixture, isDirectory: true), launcherRun: run) }
        }
        // Task 255 (DEBUG only): a self-test result folder given as a launch argument, for a direct executable launch under the G4 watchdog
        // (LaunchServices then delivers no document). The folder is validated, then dispatched through the same open path exactly once.
        // Validated in applicationWillFinishLaunching (before any launch-time open event).
        if let reason = Self.pendingResultFolderRejection {
            Self.rejectResultFolder(reason)
        } else if let url = Self.resultFolderArgument {
            DispatchQueue.main.async { [weak self] in
                guard let self, !Self.resultFolderRefused else { return }
                Self.dispatchingResultFolder = true
                self.application(NSApp, open: [url])
                Self.dispatchingResultFolder = false
            }
        }
        #endif
    }
    #if DEBUG
    struct ResultFolderRejection: Error { let reason: String }
    static var resultFolderArgument: URL?
    static var dispatchingResultFolder = false
    static var pendingResultFolderRejection: ResultFolderRejection?
    static var resultFolderRefused = false
    static let resultFolderRoot = "/Volumes/Data/ON-THE-FRAME-Builds/Results/"
    /// Accepts only an absolute, already existing directory strictly inside the managed Results root, without symlinks or `..`,
    /// owned by this user. Anything else is refused and nothing is written.
    static func validatedResultFolder(_ args: [String], at i: Int) -> Result<URL, ResultFolderRejection> {
        guard i + 1 < args.count else { return .failure(.init(reason: "missing path")) }
        var path = args[i + 1]
        while path.count > 1 && path.hasSuffix("/") { path.removeLast() }
        guard path.hasPrefix("/"), !path.split(separator: "/").contains(where: { $0 == ".." || $0 == "." }), !path.contains("//") else {
            return .failure(.init(reason: "not a normalized absolute path"))
        }
        guard path.hasPrefix(resultFolderRoot), path.count > resultFolderRoot.count else { return .failure(.init(reason: "outside \(resultFolderRoot)")) }
        guard let real = realpath(path, nil) else { return .failure(.init(reason: "does not exist")) }
        let resolved = String(cString: real); free(real)
        guard resolved == path else { return .failure(.init(reason: "symbolic link in path (resolves to \(resolved))")) }
        var st = stat()
        guard lstat(path, &st) == 0, (Int(st.st_mode) & Int(S_IFMT)) == Int(S_IFDIR) else { return .failure(.init(reason: "not a directory")) }
        guard st.st_uid == getuid() else { return .failure(.init(reason: "not owned by this user")) }
        return .success(URL(fileURLWithPath: path, isDirectory: true))
    }
    static func rejectResultFolder(_ r: ResultFolderRejection) {
        resultFolderRefused = true
        Logger(subsystem: "dev.ontheframe.app", category: "self-test").error("OTFResultFolder rejected: \(r.reason, privacy: .public)")
        FileHandle.standardError.write(Data("OTFResultFolder rejected: \(r.reason)\n".utf8))
        NSApp.terminate(nil)
    }
    #endif
    #if DEBUG
    static func traceWindowLifecycle(_ event: String) {
        guard ProcessInfo.processInfo.arguments.contains("-OTFWindowLifecycleTrace") else { return }
        Logger(subsystem: "dev.ontheframe.app", category: "window-lifecycle").notice("event=\(event, privacy: .public) windows=\(NSApp?.windows.count ?? -1, privacy: .public) active=\(NSApp?.isActive ?? false, privacy: .public) mainThread=\(Thread.isMainThread, privacy: .public)")
    }
    /// 배치 자체 검사 준비(창이 붙기 전): 따로 둔 저장소를 비우거나(-OTFLayoutReset) 화면 밖 저장값을 넣는다(-OTFLayoutInject x,y,w,h)
    func applicationWillFinishLaunching(_ notification: Notification) {
        Self.traceWindowLifecycle("willFinishLaunching")
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-OTFResultFolder") {   // task 255 (DEBUG): validate before any launch-time open event
            switch Self.validatedResultFolder(args, at: i) {
            case .success(let url): Self.resultFolderArgument = url
            case .failure(let reason): Self.pendingResultFolderRejection = reason
            }
        }
        // CP-04 수동 확인(2026-10-12): 명시적으로 줄 때만 재연결 확인을 늦춘다. 검사 도우미는 준비된 fixture가 의도대로 되는지 스스로 본다.
        if let k = args.firstIndex(of: "-OTFManualRelinkDelay"), k + 1 < args.count, let sec = Double(args[k + 1]), sec > 0 {
            ProjectStore.shared.relinkDelayForTest = UInt64(min(sec, 120) * 1e9)
        }
        if let k = args.firstIndex(of: "-OTFManualRelinkCheck"), k + 1 < args.count {
            let replacement = URL(fileURLWithPath: args[k + 1])
            Task { await RelinkGuardSelfTest.manualFixtureCheck(replacement: replacement) }
        }
        guard let i = args.firstIndex(of: "-OTFLayoutSuite"), i + 1 < args.count, let d = UserDefaults(suiteName: args[i + 1]) else { return }
        if args.contains("-OTFLayoutReset") { d.removePersistentDomain(forName: args[i + 1]); ProjectStore.shared.recentProjects = [] }   // 이미 읽어 둔 최근 목록도 비운다
        if let j = args.firstIndex(of: "-OTFLayoutInject"), j + 1 < args.count {
            let n = args[j + 1].split(separator: ",").compactMap { Double($0) }
            if n.count == 4 { d.set(NSStringFromRect(NSRect(x: n[0], y: n[1], width: n[2], height: n[3])), forKey: EditorLayout.frameKey) }
        }
    }
    #endif
    /// 종료 때 이 프로젝트가 시작한 보안 범위 접근을 멈춘다
    func applicationWillTerminate(_ notification: Notification) {
        #if DEBUG
        ProjectStore.shared.diagnosticsAppWillTerminate()   // task 167: last compositor summary (only with -OTFPreviewDiagnostics)
        #endif
        ProjectStore.shared.stopAllScopes()
    }
    func application(_ application: NSApplication, open urls: [URL]) {
        #if DEBUG
        Self.traceWindowLifecycle("open URLs count=\(urls.count)")
        #endif
        ProjectStore.shared.ensureEditorVisible()
        // Finder에서 연 프로젝트 파일(A-013): 같은 저장하지 않은 변경 처리. 여러 개면 첫 파일만(창 하나에 프로젝트 하나).
        let projects = urls.filter { $0.pathExtension.lowercased() == ProjectFile.fileExtension }
        if let p = projects.first {
            let accepted = ProjectStore.shared.requestOpenProject(p)
            if projects.count > 1 { ProjectStore.shared.statusMessage = "프로젝트는 한 번에 하나만 엽니다: \(p.lastPathComponent)" }
            let rest = urls.filter { $0.pathExtension.lowercased() != ProjectFile.fileExtension && !$0.hasDirectoryPath }
            // 함께 연 미디어는 그 프로젝트가 열린 뒤에 들어간다(대기열). 열기 요청이 거절됐으면 현재 프로젝트에 넣지 않고 알린다(2026-11-23 소유자 결정).
            if !rest.isEmpty {
                if accepted { ProjectStore.shared.importFiles(rest) } else { ProjectStore.shared.noteMediaNotImportedWithUnopenedProject(rest.count) }
            }
            return
        }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        // Task 255: with -OTFResultFolder the argument is the only self-test folder. A folder delivered by LaunchServices as well is a conflict:
        // it is refused (never dispatched a second time, never written to).
        if Self.resultFolderRefused { return }
        if let arg = Self.resultFolderArgument, !Self.dispatchingResultFolder, urls.contains(where: { $0.hasDirectoryPath }) {
            Self.rejectResultFolder(.init(reason: "conflicting document folder \(urls.map(\.path)) besides \(arg.path)"))
            return
        }
        if args.contains("-OTFT258"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 258: app Spectrum Export perf / D-080 memory / seek / owner project (DEBUG)
            Task { await T258SelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFT255Switch"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 255: project-switch Preview release (DEBUG)
            Task { await T255SelfTest.runSwitch(folder: folder) }
            return
        }
        if args.contains("-OTFStillFrameParityTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await StillFrameParitySelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFImageLiveAccessTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await ImageSpectrumSelfTest.runAccess(folder: folder) }
            return
        }
        if args.contains("-OTFImageSpectrumTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await ImageSpectrumSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFImageEligibilityTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await ImageEligibilitySelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFImageRelinkTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await ImageRelinkSelfTest.run(folder:folder) }
            return
        }
        if args.contains("-OTFImageBookmarkTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await ImageBookmarkSelfTest.run(folder:folder) }
            return
        }
        if args.contains("-OTFImageExportTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await ImageExportSelfTest.run(folder:folder) }
            return
        }
        if args.contains("-OTFForceDirect") { LaneSelfTest.direct = true }   // 자체 검사를 직접 경로로(앱이 앞에 오지 못할 때의 경로를 재현)
        if args.contains("-OTFSavePanelTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await SavePanelSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFProjectTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await ProjectSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFGestureSwitchExperiment"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await GestureSwitchExperiment.run(folder: folder) }
            return
        }
        if args.contains("-OTFGestureGuardTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await GestureGuardSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFMakeManualRelinkFixture"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await RelinkGuardSelfTest.makeManualFixture(folder: folder) }
            return
        }
        if args.contains("-OTFPendingPressTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await PendingPressSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFRelinkGuardTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await RelinkGuardSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFFileGuardTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await FileGuardSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFColorLayoutTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await ColorLayoutSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFSubtitleTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            #if OTF_SUBTITLE_DIAGNOSTICS
            Task { await SubtitleSelfTest.run(folder: folder) }
            #else
            NSLog("Subtitle diagnostics require the OnTheFrameSubtitleDiagnostics Debug target.")
            NSApp.terminate(nil)
            #endif
            return
        }
        if args.contains("-OTFToolTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await ToolSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFCopyPasteTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await CopyPasteSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFOpenFlowTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await OpenFlowSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFOpenImportTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await OpenImportSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFClipAudioTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await ClipAudioSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFPanelTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await PanelSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFSpectrumPreviewTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await SpectrumPreviewExperiment.run(folder: folder) }
            return
        }
        if args.contains("-OTFSpectrumPauseReconcile"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await SpectrumPreviewExperiment.runPauseReconcile(folder: folder) }
            return
        }
        if args.contains("-OTFRealMediaCheck"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            let media = urls.first { !$0.hasDirectoryPath }
            Task { await SpectrumPreviewExperiment.runRealCheck(folder: folder, media: media) }
            return
        }
        if args.contains("-OTFSpectrumPausePhase"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await SpectrumPreviewExperiment.runPausePhase(folder: folder) }
            return
        }
        if args.contains("-OTFSpectrumPauseProbe"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await SpectrumPreviewExperiment.runPauseProbe(folder: folder) }
            return
        }
        if args.contains("-OTFSpectrumMarkerGeometry"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await SpectrumPreviewExperiment.runGeometry(folder: folder) }
            return
        }
        if args.contains("-OTFSpectrumPreviewManual"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            let media = urls.first { !$0.hasDirectoryPath }   // 함께 연 실제 미디어(있으면, 읽기만)
            Task { await SpectrumPreviewExperiment.runManual(folder: folder, media: media) }
            return
        }
        if args.contains("-OTFSubtitleWindowTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await SubtitleWindowSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFTimelineDrawTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await TimelineDrawSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFTransformPerfTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await TransformPerfSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFEditFixTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await EditFixSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFBlankReproV2Test"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 229: BlankRepro v2 correction contract (DEBUG)
            Task { await BlankReproV2SelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFBlankReproTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 221: Split/Undo blank reproduction (DEBUG)
            Task { await BlankReproSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFCoverContinuityTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 225: G4 edit-cover continuity (DEBUG)
            Task { await CoverContinuitySelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFCoverGeometryProbe"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 245: cover vs player on real media (DEBUG, RECORD)
            Task { await CoverGeometrySelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFSeamlessSplitTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 246 R-52: render-equivalent edits keep the item (DEBUG)
            Task { await SeamlessSplitSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFEndFrameTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 246 end policy: last valid frame at the exact end (DEBUG)
            Task { await EndFrameSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFTransformTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await TransformSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFMultiLaneTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await MultiLaneSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFLaneTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await LaneSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFLaneHeaderClipTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // LANE-SCROLL-CLIP-FIX-01, six-lane start
            Task { await LaneHeaderClipSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFStickyRulerTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // TIMELINE-STICKY-RULER-01, six-lane start
            Task { await StickyRulerSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFColorFidelityTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 251 colour fidelity + edge diagnostics (DEBUG)
            Task { await ColorFidelitySelfTest.run(folder: folder) }
            return
        }
        if let i = args.firstIndex(of: "-OTFT254Close"), i + 1 < args.count, let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 254: editor close/discard Preview release (DEBUG)
            let scenario = args[i + 1]
            Task { await T254SelfTest.runClose(folder: folder, scenario: scenario) }
            return
        }
        if args.contains("-OTFT254Keep"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 254: non-disposal paths keep the Preview (DEBUG)
            Task { await T254SelfTest.runKeep(folder: folder) }
            return
        }
        if args.contains("-OTFT253A7C"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 253: A7 consecutive supersession (DEBUG; with -OTFProductionPreviewP1)
            Task { await T253SelfTest.runA7Consecutive(folder: folder) }
            return
        }
        if args.contains("-OTFT253Life"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 253: lifecycle / teardown observations (DEBUG)
            Task { await T253SelfTest.runLifecycle(folder: folder) }
            return
        }
        if args.contains("-OTFT252FinalA7Sel"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 252 final: A7 Preview-selection stale disposal (DEBUG; with -OTFProductionPreviewP1)
            Task { await T252FinalSelfTest.runA7Selection(folder: folder) }
            return
        }
        if args.contains("-OTFT252FinalM2PF"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 252 final: M2 display round trip + vsync-aligned output (DEBUG)
            Task { await T252FinalSelfTest.runM2PF(folder: folder) }
            return
        }
        if args.contains("-OTFPresentationDiagnosticT251"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 251 S1 Preview presentation diagnostic (DEBUG, no product change)
            Task { await PresentationDiagnosticT251.run(folder: folder) }
            return
        }
        if args.contains("-OTFExportContractTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 250 shared composition contract + fidelity stage probe (DEBUG)
            Task { await ExportContractSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFUIPolishTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // task 249 UI-01…UI-06 (DEBUG)
            Task { await UIPolishSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFLaneZoomTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // LANE-VERTICAL-ZOOM-01, six-lane start
            Task { await LaneZoomSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFSpectrumParityTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // SP-EXPORT-E4d: 프리뷰 층 대 인코딩된 내보내기(Debug 전용)
            let compositor = args.firstIndex(of: "-OTFSpectrumParityCompositor").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } ?? "builtin"   // E4D-INTEGRATION-PILOT-45
            Task { await SpectrumParitySelfTest.run(folder: folder, compositor: compositor) }
            return
        }
        if let i = args.firstIndex(of: "-OTFFullPreviewParity"), i + 2 < args.count, let folder = urls.first(where: { $0.hasDirectoryPath }) {   // SP-EXPORT-E4D-G1: 전체 Preview 대 Export parity 1단계(Debug 전용, 명시적 인수로만)
            Task { await FullPreviewParitySelfTest.run(folder: folder, args: args) }
            return
        }
        if args.contains("-OTFSharedPlaybackProof"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // SP-EXPORT-E4D-SHARED-PLAYBACK-146: 공유 코어 재생·탐색 증명(Debug 전용, 명시적 인수로만)
            Task { await SharedPlaybackProofSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFSharedFrameProof"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // SP-EXPORT-E4D-SHARED-CORE-145: 공유 프레임 합성기 증명(Debug 전용, 명시적 인수로만)
            Task { await SharedFrameProofSelfTest.run(folder: folder) }
            return
        }
        if let i = args.firstIndex(of: "-OTFPreviewL1"), i + 1 < args.count, let folder = urls.first(where: { $0.hasDirectoryPath }) {   // SP-EXPORT-E4D-SEMANTIC-ORACLE-113: L1 Preview 항목 영상 출력 대 Export(Debug 전용, 명시적 인수로만)
            Task { await PreviewOutputParityL1.run(folder: folder, args: args) }
            return
        }
        if args.contains("-OTFP1ReaderParity"), let folder = P1PreviewReaderParity.runDirectory(args: args, urls: urls) {   // SP-EXPORT-E4D task 174: 설치된 P1 Preview 대 Reader 바이트 parity(Debug 전용, 명시적 인수로만)
            Task { await P1PreviewReaderParity.run(folder: folder, args: args) }
            return
        }
        if let i = args.firstIndex(of: "-OTFCompositorPilot"), i + 1 < args.count, let folder = urls.first(where: { $0.hasDirectoryPath }) {   // SP-EXPORT-E4D-INTEGRATION-PILOT-45: 실험 합성기 통합 시범(Debug 전용, 명시적 인수로만)
            Task { await CompositorPilotSelfTest.run(folder: folder, mode: args[i + 1]) }
            return
        }
        if let i = args.firstIndex(of: "-OTFCompositorPreviewDiagnostic"), i + 1 < args.count, let folder = urls.first(where: { $0.hasDirectoryPath }) {   // SP-EXPORT-E4D-REAL-PREVIEW-GATE-40: 실험 합성기 첫 재생 진단(Debug 전용, 명시적 인수로만)
            Task { await CompositorPreviewDiagnostic.run(folder: folder, mode: args[i + 1], videoOutput: args.contains("-OTFCompositorDiagVideoOutput")) }
            return
        }
        if args.contains("-OTFSpectrumOverlayTest") || args.contains("-OTFSpectrumOverlayManual"),
           let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await SpectrumOverlaySelfTest.run(folder: folder, manual: args.contains("-OTFSpectrumOverlayManual")) }
            return
        }
        if args.contains("-OTFSpectrumPlaybackTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await SpectrumPlaybackSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFSpectrumLifecycleTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await SpectrumLifecycleSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFSpectrumPublicTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // SP-PUBLIC-01(2026-11-23, 보통 Debug 앱)
            Task { await SpectrumPublicSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFSpectrumImageExportGuardTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // SP-PUBLIC-VALIDATE-05(이미지 gate 필요)
            Task { await SpectrumPublicSelfTest.runImageExportGuard(folder: folder) }
            return
        }
        #if OTF_SPECTRUM_DIAGNOSTICS
        if args.contains("-OTFSpectrumLaneTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // SP-1A 2A(2026-10-25)
            Task { await SpectrumLaneSelfTest.run(folder: folder) }
            return
        }
        if args.contains("-OTFSpectrumLaneManual"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // SP-1A 2A 소유자 화면 확인(2026-10-26)
            Task { await SpectrumLaneSelfTest.runManual(folder: folder) }
            return
        }
        if args.contains("-OTFMakeSpectrumProjects"), let folder = urls.first(where: { $0.hasDirectoryPath }) {   // SP-1A 2B-1 소유자 확인 파일(2026-10-26)
            Task { await SpectrumLaneSelfTest.makeManualProjects(folder: folder) }
            return
        }
        #else
        if ["-OTFSpectrumLaneTest", "-OTFSpectrumLaneManual", "-OTFMakeSpectrumProjects"].contains(where: args.contains) {
            NSLog("Spectrum lane diagnostics require the OnTheFrameSpectrumDiagnostics Debug target.")
            NSApp.terminate(nil)
            return
        }
        #endif
        if let i = args.firstIndex(of: "-OTFLayoutTest"), i + 1 < args.count, let folder = urls.first(where: { $0.hasDirectoryPath }) {
            let phase = args[i + 1]
            Task { await LayoutSelfTest.run(folder: folder, phase: phase) }
            return
        }
        let intervalTests: [String: PreviewSelfTest.AudioIntervalFixture] = [
            "-OTFPureAudioTest": .audio, "-OTFAudioLeadTest": .lead, "-OTFVideoGapTest": .gap, "-OTFAudioTailTest": .tail
        ]
        if let fixture = args.compactMap({ intervalTests[$0] }).first,
           let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await PreviewSelfTest.runAudioInterval(folder: folder, fixture: fixture) }
            return
        }
        if args.contains("-OTFSubtitleBoundaryProbe"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await PreviewSelfTest.runSubtitleBoundaries(folder: folder) }
            return
        }
        if args.contains("-OTFContinuousSpectrumTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await PreviewSelfTest.runSpectrum(folder: folder) }
            return
        }
        if args.contains("-OTFPreviewTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await PreviewSelfTest.run(folder: folder) }
            return
        }
        if let i = args.firstIndex(of: "-OTFCloseTest"), i + 1 < args.count, let folder = urls.first(where: { $0.hasDirectoryPath }) {
            let mode = args[i + 1]
            Task { await CloseSelfTest.run(folder: folder, mode: mode) }
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-OTFLayerDiag"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await LayerDiagSelfTest.run(folder: folder) }
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-OTFVisualTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await VisualSelfTest.run(folder: folder) }
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-OTFShortcutTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await ShortcutSelfTest.run(folder: folder) }
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-OTFSelfTest"), let folder = urls.first(where: { $0.hasDirectoryPath }) {
            Task { await SelfTest.run(folder: folder) }
            return
        }
        #endif
        ProjectStore.shared.importFiles(urls.filter { !$0.hasDirectoryPath })
    }
    /// Dock 아이콘을 눌렀는데 보이는 창이 없으면 편집기 창을 다시 보인다.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        #if DEBUG
        Self.traceWindowLifecycle("reopen visible=\(flag)")
        #endif
        let store = ProjectStore.shared
        if !flag || store.editorWindow?.isMiniaturized == true {
            // With no attached window, the helper cannot create a SwiftUI scene.
            // Let AppKit/SwiftUI perform its default reopen instead of suppressing it.
            if store.editorWindow == nil { return sender.modalWindow == nil }
            store.ensureEditorVisible()
        }
        return false
    }

    /// 마지막 창이 닫히면 끝낸다. 단, 사용자가 닫은 경우(확인했거나 확인이 필요 없던 닫기)만. 실행 직후 창 복원 과정에서
    /// 창이 잠깐 닫히는 경우에는 끝내지 않는다(자체 검사에서 실행 0.3초 만에 끝난 기록).
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { ProjectStore.shared.editorClosedByUser }
    /// 종료: 편집 작업이 있으면 버릴지 묻는다(취소가 기본). 이번 종료 요청은 바로 취소하고(terminateCancel) 확인을 띄운다.
    /// terminateLater로 기다리면 AppKit의 중첩 실행 루프에서 주 actor 작업이 돌지 않아(자체 검사로 확인), 내보내기 취소·정리를
    /// 기다리는 동안 멈출 수 있기 때문이다. 버리기를 고르면 진행 중인 내보내기를 취소하고 임시 파일을 정리한 뒤 다시 종료한다
    /// (그때는 확정 상태라 바로 끝남, 대상 파일은 만들지 않음). 이미 확인이 떠 있으면 새 확인을 만들지 않는다.
    /// 시스템 로그아웃·종료 중이면 앱이 그 과정을 한 번 취소하게 된다(저장하지 않은 작업이 있을 때의 안전한 방향).
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let s = ProjectStore.shared
        s.commitInlineEditIfAny()   // 프리뷰 위 글 편집을 확정한 뒤 저장 확인을 판단한다(§44)
        if s.canCloseWithoutPrompt, s.exportPhase == .idle {
            s.releasePreviewForDisposal()   // D-071: 확정된 종료
            #if DEBUG
            if let hold = s.terminationRequestedHookForTest { s.terminationRequestedHookForTest = nil; hold(); return .terminateCancel }
            #endif
            return .terminateNow
        }
        s.requestDiscard(.quit, proceed: { DispatchQueue.main.async { NSApp.terminate(nil) } }, cancel: {})
        return .terminateCancel
    }
}
