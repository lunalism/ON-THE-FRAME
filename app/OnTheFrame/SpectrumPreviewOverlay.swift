import AppKit
import SwiftUI
import OnTheFrameEngine

/// Preview-only selection geometry. Model coordinates remain untouched milli-units
/// in the renderer's 1920×1080 reference space; view distances are AppKit points.
struct SpectrumPreviewGeometry: Equatable {
    static let referenceSize = CGSize(width: 1920, height: 1080)
    static let bodyHitRadius: CGFloat = 8
    static let handleDiameter: CGFloat = 9
    static let handleHitRadius: CGFloat = 6

    let mapping: PreviewMapping

    init(viewSize: CGSize, renderSize: CGSize) {
        mapping = PreviewMapping(viewSize: viewSize, render: renderSize)
    }

    var isValid: Bool {
        [mapping.viewSize.width, mapping.viewSize.height, mapping.render.width, mapping.render.height]
            .allSatisfy { $0.isFinite && $0 > 0 }
    }
    var videoRect: CGRect { isValid ? mapping.videoRect : .zero }

    func viewPoint(xMilli: Int, yMilli: Int) -> CGPoint? {
        guard isValid else { return nil }
        let composition = CGPoint(x: CGFloat(xMilli) / 1000 * mapping.render.width / Self.referenceSize.width,
                                  y: CGFloat(yMilli) / 1000 * mapping.render.height / Self.referenceSize.height)
        let point = mapping.view(composition)
        return point.x.isFinite && point.y.isFinite ? point : nil
    }

    /// The inverse is a read-only mathematical conversion, not an editing/rounding policy.
    func referencePoint(atView point: CGPoint) -> CGPoint? {
        guard isValid, let composition = mapping.output(point) else { return nil }
        return CGPoint(x: composition.x * Self.referenceSize.width / mapping.render.width,
                       y: composition.y * Self.referenceSize.height / mapping.render.height)
    }

    func endpoints(for style: SpectrumItemStyle) -> (start: CGPoint, end: CGPoint)? {
        guard style.isValid,
              let start = viewPoint(xMilli: style.startXMilli, yMilli: style.startYMilli),
              let end = viewPoint(xMilli: style.endXMilli, yMilli: style.endYMilli) else { return nil }
        return (start, end)
    }

    func nearestHandle(at point: CGPoint, style: SpectrumItemStyle) -> SpectrumPreviewHandle? {
        guard isValid, mapping.output(point) != nil, let points = endpoints(for: style) else { return nil }
        let startDistance = hypot(point.x - points.start.x, point.y - points.start.y)
        let endDistance = hypot(point.x - points.end.x, point.y - points.end.y)
        guard min(startDistance, endDistance) <= Self.handleHitRadius else { return nil }
        // A very short baseline can overlap both targets. Start wins an exact tie;
        // the Inspector remains available for the other endpoint.
        return startDistance <= endDistance ? .start : .end
    }

    func containsBody(at point: CGPoint, style: SpectrumItemStyle) -> Bool {
        guard isValid, mapping.output(point) != nil, let points = endpoints(for: style) else { return false }
        let dx = points.end.x - points.start.x, dy = points.end.y - points.start.y
        let lengthSquared = dx * dx + dy * dy
        guard lengthSquared.isFinite else { return false }
        let t = lengthSquared > 0
            ? max(0, min(1, ((point.x - points.start.x) * dx + (point.y - points.start.y) * dy) / lengthSquared))
            : 0
        let nearest = CGPoint(x: points.start.x + t * dx, y: points.start.y + t * dy)
        return hypot(point.x - nearest.x, point.y - nearest.y) <= Self.bodyHitRadius
    }
}

enum SpectrumPreviewHandle: Equatable { case start, end }

enum SpectrumPreviewTarget: Equatable {
    case handle(UUID, SpectrumPreviewHandle)
    case body(UUID)
    var id: UUID {
        switch self {
        case let .handle(id, _), let .body(id): return id
        }
    }
}

/// UI-only baseline and endpoint guides. This first slice only selects: no live
/// edit session, geometry mutation, transport change or renderer/export drawing.
struct SpectrumPreviewOverlay: NSViewRepresentable {
    let store: ProjectStore
    let state: State

    struct State: Equatable {
        var project: UUID
        var session: Int
        var playhead: Int
        var tool: ProjectStore.EditTool
        var selection: UUID?
        /// Timeline order is top lane first, opposite the bottom-first CA paint order.
        var items: [SpectrumItem]
        var inlineEditing: Bool
        var interactionAllowed: Bool
        var acquisitionAllowed: Bool
    }

    @MainActor static func state(_ store: ProjectStore) -> State {
        let available = store.gestureBase == nil && store.fileCommandsAvailable &&
            !store.openRequested && store.openProgress == nil && store.importProgress == nil &&
            !store.imageImportBusy && !store.relinkInProgress && store.exportPhase == .idle &&
            !store.discardConfirmed && !store.editorClosedByUser
        return State(project: store.projectID, session: store.projectSession, playhead: store.playhead,
                     tool: store.tool, selection: store.selection, items: store.timeline.spectra,
                     inlineEditing: store.inlineEdit != nil, interactionAllowed: available,
                     acquisitionAllowed: available && store.spectrumLiveSession == nil &&
                        store.spectrumNumericScrubToken == nil && store.colorSession == nil)
    }

    static func selectedGuide(in state: State) -> SpectrumItem? {
        guard state.interactionAllowed, !state.inlineEditing, state.tool == .selection,
              let id = state.selection else { return nil }
        return state.items.first { $0.id == id && $0.visible(atFrame: state.playhead) && $0.style.isValid }
    }

    /// Explicit hit priority is independent of SwiftUI/AppKit visual z-order.
    static func target(at point: CGPoint, state: State, geometry: SpectrumPreviewGeometry,
                       subtitleHit: Bool) -> SpectrumPreviewTarget? {
        guard state.interactionAllowed, state.acquisitionAllowed, !state.inlineEditing,
              state.tool == .selection, geometry.isValid, geometry.mapping.output(point) != nil else { return nil }
        if let selected = selectedGuide(in: state), let handle = geometry.nearestHandle(at: point, style: selected.style) {
            return .handle(selected.id, handle)
        }
        guard !subtitleHit else { return nil }
        return state.items.first {
            $0.visible(atFrame: state.playhead) && geometry.containsBody(at: point, style: $0.style)
        }.map { .body($0.id) }
    }

    func makeNSView(context: Context) -> SpectrumPreviewOverlayView {
        let view = SpectrumPreviewOverlayView(store: store)
        #if DEBUG
        SpectrumSelectionDiagnostics.lifecycle(view, transition: "make")
        #endif
        return view
    }
    func updateNSView(_ view: SpectrumPreviewOverlayView, context: Context) {
        #if DEBUG
        SpectrumSelectionDiagnostics.lifecycle(view, transition: "update_before")
        #endif
        view.state = state
        #if DEBUG
        SpectrumSelectionDiagnostics.lifecycle(view, transition: "update_after")
        #endif
    }
    static func dismantleNSView(_ view: SpectrumPreviewOverlayView, coordinator: ()) {
        #if DEBUG
        SpectrumSelectionDiagnostics.lifecycle(view, transition: "dismantle")
        #endif
        view.detach()
    }
}

@MainActor final class SpectrumPreviewOverlayView: NSView {
    let store: ProjectStore
    var state: SpectrumPreviewOverlay.State { didSet { needsDisplay = true } }
    private var detached = false
    private var windowClosed = false
    private var windowObservation: SpectrumPreviewWindowObservation?
    #if DEBUG
    private weak var diagnosticObservedWindow: NSWindow?
    var diagnosticLifecycleFields: [String: Any] {
        var fields: [String: Any] = ["detached": detached, "windowClosed": windowClosed,
            "hasSuperview": superview != nil, "hiddenAncestor": isHiddenOrHasHiddenAncestor,
            "snapshotProjectMatches": state.project == store.projectID,
            "snapshotSessionMatches": state.session == store.projectSession,
            "currentStateRejection": diagnosticRejectionReason]
        fields["lifecycleView"] = SpectrumSelectionDiagnostics.lifecycleIdentity(self)
        fields["actualWindow"] = SpectrumSelectionDiagnostics.lifecycleIdentity(window)
        fields["observedWindow"] = SpectrumSelectionDiagnostics.lifecycleIdentity(diagnosticObservedWindow)
        fields["windowVisible"] = window?.isVisible ?? false
        return fields
    }
    private var diagnosticRejectionReason: String {
        if detached { return "detached" }
        if windowClosed { return "window_closed" }
        if superview == nil { return "no_superview" }
        if window == nil { return "no_window" }
        if isHiddenOrHasHiddenAncestor { return "hidden" }
        if state.project != store.projectID { return "project_mismatch" }
        if state.session != store.projectSession { return "session_mismatch" }
        if !SpectrumPreviewOverlay.state(store).interactionAllowed { return "interaction_blocked" }
        return "eligible"
    }
    #endif

    init(store: ProjectStore) {
        self.store = store
        state = SpectrumPreviewOverlay.state(store)
        super.init(frame: .zero)
        setAccessibilityLabel("스펙트럼 프리뷰 선택 및 시작점·끝점 가이드")
        setAccessibilityHelp("선택 도구에서 기준선을 클릭하여 스펙트럼을 선택합니다. 시작점과 끝점은 읽기 전용 가이드입니다. 좌표는 Inspector의 정수 입력으로 편집합니다.")
        toolTip = "스펙트럼 선택 · 시작점(S)/끝점(E) 가이드. 좌표 편집은 Inspector에서 합니다."
    }
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }

    var geometry: SpectrumPreviewGeometry {
        SpectrumPreviewGeometry(viewSize: bounds.size, renderSize: store.settings.renderSize)
    }

    /// Never let an old representable acquire an item in a replacement project.
    /// Within the same project, read fresh values so Inspector/seek/selection edits
    /// cannot leave guide geometry or a click target tied to an old snapshot.
    var currentState: SpectrumPreviewOverlay.State? {
        guard !detached, !windowClosed, superview != nil, window != nil,
              !isHiddenOrHasHiddenAncestor,
              state.project == store.projectID, state.session == store.projectSession else { return nil }
        let current = SpectrumPreviewOverlay.state(store)
        return current.interactionAllowed ? current : nil
    }
    var selectedGuide: SpectrumItem? { currentState.flatMap(SpectrumPreviewOverlay.selectedGuide(in:)) }

    func target(at point: CGPoint) -> SpectrumPreviewTarget? {
        let geometry = geometry
        guard let current = currentState, geometry.isValid,
              let output = geometry.mapping.output(point) else { return nil }
        let subtitleHit = store.timeline.subtitleHit(atFrame: current.playhead, output: output) != nil
        return SpectrumPreviewOverlay.target(at: point, state: current, geometry: geometry, subtitleHit: subtitleHit)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let superview else { return nil }
        let local = convert(point, from: superview)
        return bounds.contains(local) && target(at: local) != nil ? self : nil
    }

    override func mouseDown(with event: NSEvent) {
        guard let window, event.windowNumber == window.windowNumber,
              let hit = target(at: convert(event.locationInWindow, from: nil)) else { return }
        // Selection is the existing Store path. Acquisition is disabled while any
        // prior edit session could be finalized by changing selection.
        store.select(hit.id)
        state = SpectrumPreviewOverlay.state(store)
    }
    // Handles deliberately do not start a gesture in SPECTRUM-UX-02B. Consume the
    // remainder of an acquired press without passing a drag to underlying video UI.
    override func mouseDragged(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {}

    func detach() {
        #if DEBUG
        SpectrumSelectionDiagnostics.lifecycle(self, transition: "detach_before")
        #endif
        detached = true; windowObservation = nil; needsDisplay = true
        #if DEBUG
        diagnosticObservedWindow = nil
        SpectrumSelectionDiagnostics.lifecycle(self, transition: "detach_after")
        #endif
    }
    #if DEBUG
    override func viewWillMove(toWindow newWindow: NSWindow?) {
        SpectrumSelectionDiagnostics.lifecycle(self, transition: "will_move_window",
                                               relatedWindow: newWindow)
        super.viewWillMove(toWindow: newWindow)
    }
    #endif
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        #if DEBUG
        SpectrumSelectionDiagnostics.lifecycle(self, transition: "did_move_window_before")
        #endif
        windowObservation = nil
        windowClosed = false
        #if DEBUG
        diagnosticObservedWindow = nil
        #endif
        if let window {
            #if DEBUG
            diagnosticObservedWindow = window
            SpectrumSelectionDiagnostics.lifecycle(self, transition: "observe_window")
            #endif
            windowObservation = SpectrumPreviewWindowObservation(NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification, object: window, queue: .main
            ) { [weak self] notification in
                MainActor.assumeIsolated {
                    #if DEBUG
                    if let self {
                        SpectrumSelectionDiagnostics.lifecycle(self, transition: "will_close_before",
                                                               relatedWindow: notification.object as? NSWindow)
                    }
                    #endif
                    self?.windowClosed = true; self?.needsDisplay = true
                    #if DEBUG
                    if let self {
                        SpectrumSelectionDiagnostics.lifecycle(self, transition: "will_close_after",
                                                               relatedWindow: notification.object as? NSWindow)
                    }
                    #endif
                }
            })
        }
        #if DEBUG
        SpectrumSelectionDiagnostics.lifecycle(self, transition: "did_move_window_after")
        #endif
        needsDisplay = true
    }
    override func setFrameSize(_ newSize: NSSize) { super.setFrameSize(newSize); needsDisplay = true }

    override func draw(_ dirtyRect: NSRect) {
        guard let selected = selectedGuide, let points = geometry.endpoints(for: selected.style) else { return }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSBezierPath(rect: geometry.videoRect.intersection(bounds)).addClip()
        let baseline = NSBezierPath()
        baseline.move(to: points.start); baseline.line(to: points.end)
        baseline.lineWidth = 3
        NSColor.black.withAlphaComponent(0.6).setStroke(); baseline.stroke()
        baseline.lineWidth = 1
        NSColor.controlAccentColor.setStroke(); baseline.stroke()
        drawHandle(.start, at: points.start)
        drawHandle(.end, at: points.end)
    }

    private func drawHandle(_ handle: SpectrumPreviewHandle, at point: CGPoint) {
        let diameter = SpectrumPreviewGeometry.handleDiameter
        let rect = CGRect(x: point.x - diameter / 2, y: point.y - diameter / 2, width: diameter, height: diameter)
        let path = handle == .start ? NSBezierPath(rect: rect) : NSBezierPath(ovalIn: rect)
        NSColor.white.setFill(); path.fill()
        NSColor.controlAccentColor.setStroke(); path.lineWidth = 1.5; path.stroke()
        let label = NSAttributedString(string: handle == .start ? "S" : "E", attributes: [
            .font: NSFont.systemFont(ofSize: 10, weight: .semibold),
            .foregroundColor: NSColor.white,
            .backgroundColor: NSColor.black.withAlphaComponent(0.6)
        ])
        label.draw(at: CGPoint(x: point.x + (handle == .start ? -14 : 8),
                               y: point.y + (handle == .start ? -17 : 6)))
    }

    override func isAccessibilityElement() -> Bool { selectedGuide != nil }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityValue() -> Any? {
        guard let item = selectedGuide else { return nil }
        func integer(_ milli: Int) -> Int { Int((Double(milli) / 1000).rounded()) }
        return "시작점 \(integer(item.style.startXMilli)), \(integer(item.style.startYMilli)); 끝점 \(integer(item.style.endXMilli)), \(integer(item.style.endYMilli))"
    }
}

private final class SpectrumPreviewWindowObservation {
    let token: NSObjectProtocol
    init(_ token: NSObjectProtocol) { self.token = token }
    deinit { NotificationCenter.default.removeObserver(token) }
}
