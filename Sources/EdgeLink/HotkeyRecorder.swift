import AppKit
import EdgeLinkCore
import SwiftUI

/// 단축키를 기록하는 중인지. 기록하는 동안은 ⌘, 같은 앱 단축키를 받지 않고,
/// InputRouter도 Mac 조작 단축키를 처리하지 않는다.
/// 키를 가로채는 로컬 모니터도 여기서 하나만 들고 있어서, 앱이 비활성화되거나 창이 닫히면
/// 기록 줄이 사라지지 않았어도 확실히 정리된다 (모니터가 남으면 앱 전체 keyDown을 삼킨다).
enum HotkeyRecorderState {
    private(set) static var isRecording = false
    private static var monitor: Any?
    private static var observers: [NSObjectProtocol] = []

    /// 기록이 밖에서 끝났을 때 (앱 비활성화, 창 닫힘). 기록 줄이 받아서 표시를 되돌린다.
    static let didEndNotification = Notification.Name("EdgeLinkHotkeyRecordingDidEnd")

    /// 기록 시작. 기록하는 동안 keyDown·flagsChanged는 handler로만 간다.
    static func begin(_ handler: @escaping (NSEvent) -> Void) {
        end(notify: false)
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            handler(event)
            return nil // 기록 중엔 다른 곳으로 보내지 않는다
        }
        let center = NotificationCenter.default
        // 다른 앱으로 가거나 설정 창이 키 창이 아니게 되면 기록을 끝낸다
        observers.append(center.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { _ in end() })
        // 기록을 시작한 창(설정 창)이 키 창에서 내려갈 때만. 다른 창이 열렸다 닫히는 건 상관없음.
        let recordingWindow = NSApp.keyWindow
        observers.append(center.addObserver(forName: NSWindow.didResignKeyNotification, object: recordingWindow, queue: .main) { _ in end() })
    }

    /// 기록 끝. 모니터와 관찰자를 모두 지운다. notify면 기록 줄에 알린다.
    static func end(notify: Bool = true) {
        if let m = monitor { NSEvent.removeMonitor(m) }
        monitor = nil
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
        let was = isRecording
        isRecording = false
        if was, notify { NotificationCenter.default.post(name: didEndNotification, object: nil) }
    }
}

// MARK: - 겹침 확인

/// macOS 시스템 단축키와 VoiceOver 조작키 겹침 (설계 문서 › 단축키 기본값)
enum SystemShortcuts {
    struct Entry {
        let name: String
        let hotkey: Hotkey
    }

    /// com.apple.symbolichotkeys 번호와 macOS 기본값. 사용자가 바꿨거나 껐으면 그 값을 따른다.
    private static let symbolic: [(id: Int, name: String, keyCode: UInt16, modifiers: UInt64)] = [
        (60, L("입력 소스 전환"), 0x31, Hotkey.control),                       // ⌃Space 이전 입력 소스
        (61, L("입력 소스 전환"), 0x31, Hotkey.control | Hotkey.option),       // ⌃⌥Space 다음 입력 소스
        (32, "Mission Control", 0x7E, Hotkey.control),                      // ⌃↑
        (33, L("앱 윈도우"), 0x7D, Hotkey.control),                             // ⌃↓
        (79, L("왼쪽 공간으로 이동"), 0x7B, Hotkey.control),                    // ⌃←
        (81, L("오른쪽 공간으로 이동"), 0x7C, Hotkey.control),                  // ⌃→
        (64, "Spotlight", 0x31, Hotkey.command),                            // ⌘Space
        (65, L("Finder 검색"), 0x31, Hotkey.option | Hotkey.command),          // ⌥⌘Space
        (28, L("화면 캡처"), 0x14, Hotkey.shift | Hotkey.command),             // ⇧⌘3
        (30, L("화면 캡처"), 0x15, Hotkey.shift | Hotkey.command),             // ⇧⌘4
        (184, L("화면 캡처"), 0x17, Hotkey.shift | Hotkey.command),            // ⇧⌘5
    ]

    /// 바꿀 수 없는 시스템 단축키
    private static let fixed: [Entry] = [
        Entry(name: L("앱 전환"), hotkey: Hotkey(keyCode: 0x30, modifiers: Hotkey.command)),               // ⌘Tab
        Entry(name: L("화면 잠금"), hotkey: Hotkey(keyCode: 0x0C, modifiers: Hotkey.control | Hotkey.command)), // ⌃⌘Q
    ]

    /// 지금 켜져 있는 시스템 단축키
    static func current() -> [Entry] {
        let dict = UserDefaults(suiteName: "com.apple.symbolichotkeys")?.dictionary(forKey: "AppleSymbolicHotKeys") ?? [:]
        var out = fixed
        for s in symbolic {
            var hotkey = Hotkey(keyCode: s.keyCode, modifiers: s.modifiers)
            if let entry = dict[String(s.id)] as? [String: Any] {
                if let enabled = entry["enabled"] as? NSNumber, !enabled.boolValue { continue }
                if let value = entry["value"] as? [String: Any], let p = value["parameters"] as? [NSNumber], p.count >= 3 {
                    // 65535는 키가 지정되지 않음. 시스템 설정 파일이라 범위 밖 값은 건너뛴다.
                    guard let code = UInt16(exactly: p[1].intValue), code != 65535 else { continue }
                    hotkey = Hotkey(keyCode: code, modifiers: p[2].uint64Value & Hotkey.all)
                }
            }
            out.append(Entry(name: s.name, hotkey: hotkey))
        }
        return out
    }

    /// 겹치는 시스템 단축키 이름. 없으면 nil.
    static func conflict(_ hotkey: Hotkey) -> String? {
        let mods = hotkey.modifiers & Hotkey.all
        if NSWorkspace.shared.isVoiceOverEnabled, mods == Hotkey.control | Hotkey.option {
            return L("VoiceOver 조작키")
        }
        return current().first { $0.hotkey.keyCode == hotkey.keyCode && $0.hotkey.modifiers & Hotkey.all == mods }?.name
    }
}

// MARK: - 기록 버튼

/// 단축키 버튼. 누르면 기록을 시작하고, 수정키와 함께 키를 누르면 저장한다. Esc는 취소.
struct HotkeyRecorderRow: View {
    enum Phase: Equatable {
        case idle
        case recording(held: UInt64)
        /// 저장하지 않음 (다른 동작과 겹침, 수정키 없음, 시스템 단축키와 겹침)
        case rejected(attempt: Hotkey, message: String)
    }

    @EnvironmentObject var model: AppModel
    @EnvironmentObject var settings: AppSettings
    let action: HotkeyAction
    var title: String
    /// 지금 기록 중인 동작 (한 번에 하나만)
    @Binding var active: HotkeyAction?
    /// 캡처용: 처음 보여줄 상태
    var initialPhase: Phase = .idle

    @State private var phase: Phase = .idle
    @State private var noModifierHint = false

    private var hotkey: Hotkey { settings.hotkeys[action] ?? Hotkey.defaults[action]! }

    var body: some View {
        VStack(alignment: .trailing, spacing: Space.xs) {
            HStack(spacing: Space.m) {
                Text(title).font(Typo.font(14, .regular))
                    .frame(maxWidth: .infinity, alignment: .leading)
                // 기본값과 다를 때만 보이는 되돌리기 (오른쪽 클릭 메뉴는 찾기 어렵다)
                if isIdle, hotkey != Hotkey.defaults[action] {
                    Button(action: resetToDefault) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.textSecondary)
                            .frame(width: 26, height: 26)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(L("기본값으로 되돌리기"))
                    .accessibilityLabel(L("\(title) 단축키 기본값으로 되돌리기"))
                }
                Button(action: toggleRecording) {
                    Text(buttonText)
                        .font(Typo.font(13, .semibold))
                        .foregroundStyle(foreground)
                        .padding(.horizontal, Space.m)
                        .frame(minWidth: 130)
                        .frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: 6).fill(background))
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(border, lineWidth: isIdle ? 1 : 2))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("\(title) 단축키"))
                .accessibilityValue(accessibilityValue)
                .accessibilityHint(L("누르고 새 조합을 입력하세요. Esc는 취소예요."))
                .contextMenu {
                    Button(L("기본값으로"), action: resetToDefault)
                        .disabled(hotkey == Hotkey.defaults[action])
                }
            }
            switch phase {
            case .recording:
                Text(L("⌃ ⌥ ⇧ ⌘ 중 하나 이상과 함께 누르세요 · Esc 취소"))
                    .font(Typo.secondary)
                    .foregroundStyle(noModifierHint ? Color.dangerText : .textSecondary)
            case let .rejected(_, message):
                Text(message).font(Typo.secondary).foregroundStyle(Color.dangerText)
            case .idle:
                EmptyView()
            }
        }
        .padding(.vertical, Space.s)
        .frame(minHeight: 48)
        .onAppear { if phase == .idle, initialPhase != .idle { phase = initialPhase } }
        .onChange(of: active) { a in if a != action, isRecording { stop(keep: .idle) } }
        // 확인 창에서 "그래도 쓰기"로 저장했거나 기본값으로 되돌리면 "아직 저장하지 않았어요"를 지운다
        .onChange(of: settings.hotkeys[action]) { _ in if case .rejected = phase { phase = .idle } }
        // 앱이 비활성화되거나 창이 닫혀 기록이 끝났다
        .onReceive(NotificationCenter.default.publisher(for: HotkeyRecorderState.didEndNotification)) { _ in
            if isRecording {
                phase = .idle
                if active == action { active = nil }
            }
        }
        .onDisappear { if isRecording { stop(keep: .idle) } }
    }

    private func resetToDefault() {
        settings.hotkeys[action] = Hotkey.defaults[action]
        phase = .idle
    }

    private var isRecording: Bool { if case .recording = phase { return true } else { return false } }

    private var isIdle: Bool { if case .idle = phase { return true } else { return false } }

    private var buttonText: String {
        switch phase {
        case .idle: return hotkey.display
        case let .recording(held): return held == 0 ? L("키를 누르세요…") : Hotkey.modifierSymbols(held) + "…"
        case let .rejected(attempt, _): return attempt.display
        }
    }

    private var accessibilityValue: String {
        switch phase {
        case .idle: return hotkey.spoken
        case .recording: return L("기록 중")
        case let .rejected(attempt, message): return "\(attempt.spoken), \(message)"
        }
    }

    private var foreground: Color {
        switch phase {
        case .idle: return .textPrimary
        case .recording: return .brandStrong
        case .rejected: return .dangerText
        }
    }

    private var background: Color {
        switch phase {
        case .idle: return Color(light: 0xF5F5F7, dark: 0x333336)
        case .recording: return .brandTint
        case .rejected: return .errorBg
        }
    }

    private var border: Color {
        switch phase {
        case .idle: return .control
        case .recording: return .brand
        case .rejected: return .danger
        }
    }

    private func toggleRecording() {
        if case .recording = phase { return stop(keep: .idle) }
        start()
    }

    private func start() {
        active = action
        noModifierHint = false
        phase = .recording(held: 0)
        HotkeyRecorderState.begin { handle($0) }
    }

    private func stop(keep next: Phase) {
        HotkeyRecorderState.end(notify: false)
        if active == action { active = nil }
        phase = next
    }

    private func handle(_ event: NSEvent) {
        let mods = UInt64(event.modifierFlags.intersection([.control, .option, .shift, .command]).rawValue) & Hotkey.all
        if event.type == .flagsChanged {
            phase = .recording(held: mods)
            return
        }
        if event.isARepeat { return }
        if event.keyCode == 0x35, mods == 0 { return stop(keep: .idle) } // Esc
        guard mods != 0 else {
            noModifierHint = true
            NSSound.beep()
            return
        }
        let candidate = Hotkey(keyCode: event.keyCode, modifiers: mods)
        if candidate == hotkey { return stop(keep: .idle) }
        // 안전 조합은 아이폰 조작 중 늘 Mac으로 돌아오는 데 쓰여서, 다른 동작에 주면 그 동작은 영영 동작하지 않는다
        if action != .toggleRemote, candidate == Hotkey.safetyCombo {
            return stop(keep: .rejected(attempt: candidate, message: L("Mac ↔ 아이폰 전환에 쓰는 조합이라 다른 동작에 쓸 수 없어요")))
        }
        if let other = HotkeyAction.allCases.first(where: { $0 != action && settings.hotkeys[$0] == candidate }) {
            return stop(keep: .rejected(attempt: candidate, message: L("‘\(other.label)’에서 이미 쓰는 조합이에요")))
        }
        if let system = SystemShortcuts.conflict(candidate) {
            // 저장하지 않고 확인 창에서 고르게 한다 ("그래도 쓰기"를 누르면 확인 창이 저장)
            stop(keep: .rejected(attempt: candidate, message: L("\(Josa.with("‘\(system)’")) 겹쳐서 아직 저장하지 않았어요")))
            model.present(.shortcutConflict(action: action, hotkey: candidate, conflictsWith: system))
            return
        }
        settings.hotkeys[action] = candidate
        stop(keep: .idle)
    }
}

extension Hotkey {
    /// ⌃⌥⌘Space. 아이폰 조작 중엔 설정과 상관없이 Mac으로 돌아온다 (InputRouter.safetyCombo와 같은 조합).
    static let safetyCombo = Hotkey(keyCode: 0x31, modifiers: ctrlOptCmd)

    static func modifierSymbols(_ m: UInt64) -> String {
        var s = ""
        if m & control != 0 { s += "⌃" }
        if m & option != 0 { s += "⌥" }
        if m & shift != 0 { s += "⇧" }
        if m & command != 0 { s += "⌘" }
        return s
    }

    /// VoiceOver가 읽는 이름 ("Control Option Command Space")
    var spoken: String {
        var parts: [String] = []
        if modifiers & Self.control != 0 { parts.append("Control") }
        if modifiers & Self.option != 0 { parts.append("Option") }
        if modifiers & Self.shift != 0 { parts.append("Shift") }
        if modifiers & Self.command != 0 { parts.append("Command") }
        let arrows: [UInt16: String] = [0x7E: L("위쪽 화살표"), 0x7D: L("아래쪽 화살표"), 0x7B: L("왼쪽 화살표"), 0x7C: L("오른쪽 화살표"),
                                        0x24: "Return", 0x30: "Tab", 0x33: "Delete", 0x35: "Escape"]
        parts.append(arrows[keyCode] ?? Self.keyName(keyCode))
        return parts.joined(separator: " ")
    }
}
