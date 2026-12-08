import AppKit
import SwiftUI

/// task 249 UI-06: 정보 패널 숫자 칸의 가로 끌기 조정(재사용 부품). 숫자 칸 자체가 끌기 대상이다(Spectrum 숫자 칸과 같은 조작):
/// - 눌렀다 놓기(4 pt 미만 이동) = 글 입력(칸 전체 선택). Return 또는 칸을 벗어나면 입력 값을 `submit`으로 넘긴다.
/// - 가로로 4 pt 넘게 끌기 = 값 조정. 1 pt당 `step`, Option = 1/10(미세), Shift = 10배. 시작 전에 세로로 더 많이 움직이면 끌기가 아니다.
/// - 끌기 하나 = `begin`…`update`…`finish` 한 묶음(호출 쪽이 실행 취소 한 단계로 기록). 끌기 중 Escape·창/앱 비활성·화면에서 빠짐 = `cancel`(시작 값).
/// - 값은 `decimals` 자리에서 반올림(0.5는 0에서 먼 쪽), 범위는 `range`로 자른다. 같은 값이면 `update`를 다시 부르지 않는다.
/// 렌더링 값·저장 형식은 바꾸지 않는다(호출 쪽 모델 setter가 기존 검증·범위를 그대로 적용).
struct InspectorScrubField: NSViewRepresentable {
    let value: Double
    let decimals: Int
    let range: ClosedRange<Double>
    let step: Double
    let axLabel: String
    let identifier: String
    let submit: (Double) -> Void
    let begin: () -> Bool
    let update: (Double) -> Void
    let finish: () -> Void
    let cancel: () -> Void
    @Environment(\.isEnabled) private var enabled

    func makeNSView(context: Context) -> InspectorScrubControl { InspectorScrubControl() }
    func updateNSView(_ v: InspectorScrubControl, context: Context) {
        v.configure(value: value, decimals: decimals, range: range, step: step, enabled: enabled,
                    axLabel: axLabel, identifier: identifier,
                    submit: submit, begin: begin, update: update, finish: finish, cancel: cancel)
    }
    static func dismantleNSView(_ v: InspectorScrubControl, coordinator: ()) { v.detach() }

    /// 표시 문자열(묶음 구분 없음, 뒤 0 없음)
    nonisolated static func format(_ v: Double, decimals: Int) -> String {
        let r = round(v, decimals: decimals)
        var s = String(format: "%.\(decimals)f", r)
        if decimals > 0 { while s.hasSuffix("0") { s.removeLast() }; if s.hasSuffix(".") { s.removeLast() } }
        return s == "-0" ? "0" : s
    }
    /// 자리 반올림(0.5는 0에서 먼 쪽)
    nonisolated static func round(_ v: Double, decimals: Int) -> Double {
        let m = pow(10, Double(decimals))
        return (v * m).rounded(.toNearestOrAwayFromZero) / m
    }
    /// 끌기 후보 값: 시작 값 + 단계 × (문턱을 넘은 이동 거리), 자리 반올림, 범위 안. 비정상 좌표는 nil.
    nonisolated static func candidate(start: Double, displacement: CGFloat, step: Double, decimals: Int,
                                      range: ClosedRange<Double>, threshold: CGFloat = InspectorScrubControl.threshold) -> Double? {
        guard start.isFinite, displacement.isFinite, step.isFinite, step > 0 else { return nil }
        let distance = max(0, abs(displacement) - threshold)
        let sign: Double = displacement < 0 ? -1 : 1
        let span = range.upperBound - range.lowerBound
        let delta = min(span, Double(distance) * step)   // 정수로 바꾸기 전에 범위로 묶는다(적대적 합성 좌표 포함)
        let v = round(start + sign * delta, decimals: decimals)
        return min(range.upperBound, max(range.lowerBound, v))
    }
    nonisolated static func parse(_ text: String) -> Double? {
        let t = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "")
        guard let v = Double(t), v.isFinite else { return nil }
        return v
    }
}

@MainActor
final class InspectorScrubControl: NSView, NSTextFieldDelegate {
    nonisolated static let threshold: CGFloat = 4
    enum Tracking { case idle, pressed, dragging, cancelled }
    let field = NSTextField()
    private(set) var tracking = Tracking.idle
    private var origin = NSPoint.zero
    private var startValue = 0.0
    private var lastCandidate: Double?
    private var editing = false, detaching = false, enabled = true
    private var value = 0.0, decimals = 0, range: ClosedRange<Double> = 0...1, step = 1.0
    private var submit: (Double) -> Void = { _ in }
    private var begin: () -> Bool = { false }
    private var update: (Double) -> Void = { _ in }
    private var finish: () -> Void = {}
    private var cancel: () -> Void = {}
    private var observations: [NSObjectProtocol] = []

    override init(frame: NSRect) {
        super.init(frame: frame)
        field.isEditable = true; field.isSelectable = true; field.isBezeled = true
        field.bezelStyle = .roundedBezel; field.controlSize = .small
        field.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        field.alignment = .right; field.delegate = self
        field.translatesAutoresizingMaskIntoConstraints = false
        addSubview(field)
        NSLayoutConstraint.activate([
            field.leadingAnchor.constraint(equalTo: leadingAnchor), field.trailingAnchor.constraint(equalTo: trailingAnchor),
            field.topAnchor.constraint(equalTo: topAnchor), field.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override var intrinsicContentSize: NSSize { NSSize(width: 80, height: field.intrinsicContentSize.height) }
    override var acceptsFirstResponder: Bool { enabled }
    override var canBecomeKeyView: Bool { false }   // Tab 순서에는 글 칸만
    override func resignFirstResponder() -> Bool { cancelTracking(); return true }
    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        return !editing && hit != nil ? self : hit
    }
    override func resetCursorRects() { if !editing && enabled { addCursorRect(bounds, cursor: .resizeLeftRight) } }

    func configure(value: Double, decimals: Int, range: ClosedRange<Double>, step: Double, enabled: Bool,
                   axLabel: String, identifier: String, submit: @escaping (Double) -> Void, begin: @escaping () -> Bool,
                   update: @escaping (Double) -> Void, finish: @escaping () -> Void, cancel: @escaping () -> Void) {
        self.decimals = decimals; self.range = range; self.step = step
        self.submit = submit; self.begin = begin; self.update = update; self.finish = finish; self.cancel = cancel
        if self.enabled != enabled { window?.invalidateCursorRects(for: self) }
        self.enabled = enabled
        field.isEnabled = enabled
        field.setAccessibilityLabel(axLabel)
        field.setAccessibilityIdentifier(identifier)
        field.setAccessibilityHelp("좌우로 끌어 조정(Option = 미세, Shift = 크게). 클릭하여 입력. 끌기 중 Escape로 취소.")
        if !enabled { cancelTracking() }
        self.value = value
        // 입력 중에는 칸 글을 바꾸지 않는다(입력 중이던 글 보존). 끌기 중에는 끌기 값이 들어온다.
        if !editing {
            let text = InspectorScrubField.format(value, decimals: decimals)
            if field.stringValue != text { field.stringValue = text }
        }
    }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        observations.forEach { NotificationCenter.default.removeObserver($0) }; observations = []
        guard let window else { cancelTracking(); return }
        let center = NotificationCenter.default
        for (name, object) in [(NSApplication.didResignActiveNotification, nil as AnyObject?),
                               (NSWindow.didResignKeyNotification, window as AnyObject?),
                               (ProjectStore.gestureInterruptedNotification, nil as AnyObject?)] {
            observations.append(center.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.cancelTracking() }
            })
        }
    }
    override func mouseDown(with event: NSEvent) {
        guard enabled, !editing, event.type == .leftMouseDown else { return }
        cancelTracking()
        window?.makeFirstResponder(self)
        origin = event.locationInWindow; lastCandidate = nil; tracking = .pressed
    }
    override func mouseDragged(with event: NSEvent) {
        guard tracking == .pressed || tracking == .dragging else { return }
        let dx = event.locationInWindow.x - origin.x, dy = event.locationInWindow.y - origin.y
        guard dx.isFinite, dy.isFinite else { cancelTracking(); return }
        if tracking == .pressed {
            if abs(dy) > Self.threshold && abs(dy) > abs(dx) { cancelTracking(); return }
            guard abs(dx) > Self.threshold else { return }
            startValue = value
            tracking = .dragging
            let ok = begin()
            guard ok, tracking == .dragging else { if ok { cancel() }; tracking = .cancelled; return }
        }
        let mods = event.modifierFlags
        let scale = mods.contains(.option) ? 0.1 : (mods.contains(.shift) ? 10 : 1)
        guard let v = InspectorScrubField.candidate(start: startValue, displacement: dx, step: step * scale,
                                                    decimals: decimals, range: range), v != lastCandidate else { return }
        lastCandidate = v
        field.stringValue = InspectorScrubField.format(v, decimals: decimals)
        update(v)
    }
    override func mouseUp(with event: NSEvent) {
        let old = tracking
        tracking = .idle; lastCandidate = nil
        if old == .dragging { finish() }
        else if old == .pressed, enabled, bounds.contains(convert(event.locationInWindow, from: nil)) { enterTextEditing() }
    }
    func cancelTracking() {
        guard tracking == .pressed || tracking == .dragging else { return }
        let wasDragging = tracking == .dragging
        tracking = .cancelled; lastCandidate = nil
        if wasDragging {
            field.stringValue = InspectorScrubField.format(startValue, decimals: decimals)
            cancel()
        }
    }
    override func cancelOperation(_ sender: Any?) {
        if tracking == .pressed || tracking == .dragging { cancelTracking() } else { super.cancelOperation(sender) }
    }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { cancelOperation(nil); return }
        if event.keyCode == 48 {
            cancelTracking()
            if event.modifierFlags.contains(.shift) { window?.selectPreviousKeyView(field) } else { window?.selectNextKeyView(field) }
            return
        }
        if tracking == .idle, event.keyCode == 36 || event.keyCode == 76 { enterTextEditing(); return }
        super.keyDown(with: event)
    }
    private func enterTextEditing() {
        guard enabled, !detaching else { return }
        editing = true
        window?.invalidateCursorRects(for: self)
        field.selectText(nil)
    }
    func controlTextDidBeginEditing(_ notification: Notification) { editing = true }
    func controlTextDidEndEditing(_ notification: Notification) {
        guard !detaching else { return }
        commitText(); editing = false
        window?.invalidateCursorRects(for: self)
    }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        guard !textView.hasMarkedText() else { return false }
        if commandSelector == #selector(NSResponder.insertNewline(_:)) { commitText(); return true }
        return false   // Tab·선택·클립보드·글 실행 취소는 AppKit
    }
    /// 입력 확정: 읽을 수 없는 글은 버리고 지금 값을 다시 보인다. 같은 값이면 submit을 부르지 않는다(저장 상태 불변).
    private func commitText() {
        guard let v = InspectorScrubField.parse(field.stringValue) else {
            field.stringValue = InspectorScrubField.format(value, decimals: decimals); return
        }
        let r = InspectorScrubField.round(v, decimals: decimals)
        if r != InspectorScrubField.round(value, decimals: decimals) { submit(r) }
        else { field.stringValue = InspectorScrubField.format(value, decimals: decimals) }
    }
    func detach() {
        cancelTracking(); detaching = true
        observations.forEach { NotificationCenter.default.removeObserver($0) }; observations = []
        _ = field.abortEditing(); field.delegate = nil
    }
}
