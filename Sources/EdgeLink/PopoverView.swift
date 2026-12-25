import AppKit
import EdgeLinkCore
import SwiftUI

/// 팝오버가 보여줄 상태 (캔버스 2-1 ~ 2-4)
enum PopoverState: Equatable {
    case setup
    case problem(PopoverProblem)
    case disconnected
    case connected
}

enum PopoverProblem: Equatable {
    case permission(Permissions.Kind)
    /// 1분이 지나도 권한이 켜지지 않음 (회사 정책일 수 있음)
    case policy(Permissions.Kind)
    case bluetoothOff
    case bluetoothDenied
}

/// 캡처용: 실제 설정을 건드리지 않고 상태를 정해서 그린다
struct PopoverPreview {
    var state: PopoverState
    var menuOpen = false
    /// 연결 끊김 상태에서 페어링한 기기가 없는 것처럼 (캔버스 4-3)
    var noDevice = false
    /// 설정 중 상태에서 끝낸 단계를 정한다 (nil이면 실제 설정)
    var setupStep: Int?
}

/// 메뉴 막대 팝오버. 너비 360, 높이는 내용에 맞춤(최대 640).
struct PopoverView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var permissions: Permissions
    var preview: PopoverPreview?

    init(preview: PopoverPreview? = nil) { self.preview = preview }

    var body: some View {
        let state = preview?.state ?? liveState
        return VStack(alignment: .leading, spacing: 0) {
            PopoverHeader(state: state, noDevice: noDevice)
            UpdateBanner(updater: model.updater)
            content(state)
            PopoverFooter()
        }
        .frame(width: 360)
        .frame(maxHeight: 640)
        .background(Color.bgPopover)
        .foregroundStyle(Color.textPrimary)
        .noFocusRing()
    }

    /// 페어링한 기본 기기가 없음
    private var noDevice: Bool { settings.lastDeviceAddress == nil || (preview?.noDevice ?? false) }

    private var liveState: PopoverState {
        if !settings.onboardingDone { return .setup }
        if permissions.bluetooth == .denied { return .problem(.bluetoothDenied) }
        if let k = permissions.revoked ?? permissions.firstMissing {
            return .problem(permissions.waitingTooLong ? .policy(k) : .permission(k))
        }
        if !model.bluetoothPoweredOn { return .problem(.bluetoothOff) }
        return model.isConnected ? .connected : .disconnected
    }

    static let contentInsets = EdgeInsets(top: Space.xs, leading: Space.l, bottom: Space.l, trailing: Space.l)

    @ViewBuilder private func content(_ state: PopoverState) -> some View {
        switch state {
        // 머리글 아래 16(머리글 12 + 4), 바닥 줄 위 16으로 상태마다 같게
        case .setup:
            SetupCard(previewStep: preview?.setupStep).padding(Self.contentInsets)
        case let .problem(p):
            ProblemCard(problem: p).padding(Self.contentInsets)
        case .disconnected:
            DisconnectedCard(devices: model.devices, previewNoDevice: preview?.noDevice ?? false)
                .padding(Self.contentInsets)
        case .connected:
            ConnectedPanel(devices: model.devices, menuOpen: preview?.menuOpen ?? false)
        }
    }
}

/// 새 버전이 있으면 팝오버 맨 위에 한 줄 (업데이트 창을 "나중에"로 닫아도 남는다)
private struct UpdateBanner: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var updater: Updater

    var body: some View {
        if case let .available(r) = updater.state {
            HStack(spacing: Space.s) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.brand)
                    .accessibilityHidden(true)
                Text(L("새 버전 \(Josa.subject(r.version)) 나왔어요"))
                    .font(Typo.font(12, .semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(L("업데이트")) { model.dialogs.present(.update(version: r.version)) }
                    .buttonStyle(PillButtonStyle(height: 26))
            }
            .padding(EdgeInsets(top: Space.s, leading: Space.m, bottom: Space.s, trailing: Space.s))
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.brand.opacity(0.1)))
            // 아래 내용 위 여백(4)과 더해 머리글 쪽과 같은 12
            .padding(EdgeInsets(top: 0, leading: Space.l, bottom: Space.s, trailing: Space.l))
            .accessibilityElement(children: .combine)
        }
    }
}

extension View {
    /// 알약 버튼에 네모난 초점 테두리가 겹쳐 보이지 않게 한다 (macOS 14부터)
    @ViewBuilder func noFocusRing() -> some View {
        if #available(macOS 14.0, *) { focusEffectDisabled() } else { self }
    }
}

// MARK: - 팝오버 전용 색

extension Color {
    /// 문제 있음 상태 줄 (#8A4B00)
    static let warningStrong = Color(light: 0x8A4B00, dark: 0xF5C26B)
    static let warningDot = Color(light: 0xFF9500, dark: 0xFF9F0A)
    /// 조작 기기 전환 바탕과 고른 칸
    static let segmentTrack = Color(light: 0xF0F0F2, dark: 0x1E1E20)
    static let segmentOn = Color(light: 0xFFFFFF, dark: 0x48484A)
    /// 배치 미리보기 모니터
    static let screenFill = Color(light: 0xE3F2FB, dark: 0x1F3A4D)
    static let pillBorder = Color(light: 0xCCCCCC, dark: 0x545458)
}

extension String {
    /// 영문·숫자 바로 뒤에 붙은 한글(조사)에서 줄이 갈리지 않게 한다 ("Mac이라면"이 "Mac / 이라면"으로 나뉘지 않게).
    /// 사이에 U+2060(단어 잇기)을 넣는다. 눈에는 보이지 않는다.
    var keepingWords: String {
        replacingOccurrences(of: #"([A-Za-z0-9)])(?=[가-힣])"#, with: "$1\u{2060}", options: .regularExpression)  // l10n:ignore (정규식)
    }
}

// MARK: - 머리

struct PopoverHeader: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var settings: AppSettings
    let state: PopoverState
    var noDevice = false

    var body: some View {
        HStack(spacing: Space.m) {
            icon
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("EdgeLink").font(Typo.font(15, .bold))
                status
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            // 설정은 바닥의 "설정…" 하나로 연다
        }
        .padding(EdgeInsets(top: Space.l, leading: Space.l, bottom: Space.m, trailing: Space.l))
    }

    private var isConnected: Bool { if case .connected = state { return true } else { return false } }
    private var isProblem: Bool { if case .problem = state { return true } else { return false } }

    /// 앱 아이콘. 연결되지 않았을 땐 흐리게 해서 상태를 같이 보여준다.
    private var icon: some View {
        ZStack(alignment: .topTrailing) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 40, height: 40)
                // 아이콘 왼쪽 절반이 흰색이라 라이트 모드 흰 바탕에 묻히지 않게 옅은 그림자
                .shadow(color: .black.opacity(0.18), radius: 1.5, x: 0, y: 0.5)
                .opacity(isConnected ? 1 : 0.5)
            if isProblem {
                Circle().fill(Color.warningDot)
                    .frame(width: 12, height: 12)
                    .overlay(Circle().strokeBorder(Color.bgPopover, lineWidth: 2))
                    .offset(x: 1, y: 1)
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private var status: some View {
        switch state {
        case .problem:
            // 무슨 문제인지는 바로 아래 카드 제목이 말한다
            Text(L("문제 있음 · 전환을 멈췄어요"))
                .font(Typo.font(12, .semibold))
                .foregroundStyle(Color.warningStrong)
        default:
            HStack(spacing: 6) {
                Circle().fill(dotColor).frame(width: 8, height: 8)
                Text(statusText)
                    .font(isFailed ? Typo.font(12, .semibold) : Typo.secondary)
                    .foregroundStyle(isFailed ? Color.warningStrong : .textSecondary)
                    .lineLimit(1).truncationMode(.middle)
            }
        }
    }

    /// 연결 실패는 문제 있음과 같은 주황 계열로 (빨강은 카드의 오류 줄에만). 연결됐다가 끊긴 건 실패로 보지 않는다.
    private var isFailed: Bool {
        guard case .disconnected = state, case let .failed(message) = model.connection else { return false }
        return !ConnectionError(message).dropped
    }

    private var dotColor: Color {
        switch state {
        case .connected: return .success
        case .disconnected: return isFailed ? .warningDot : .textDecor
        default: return .textDecor
        }
    }

    private var statusText: String {
        switch state {
        case .setup: return L("설정 중")
        case .disconnected:
            switch model.connection {
            case .connecting: return L("연결하는 중…")
            case .pairing: return L("페어링하는 중…")
            case .failed: return isFailed ? L("연결 실패") : L("연결 끊김")
            default: return noDevice ? L("연결된 기기 없음") : L("연결 끊김")
            }
        case .connected:
            switch model.controlMode {
            case .mac: return L("연결됨 · Mac 조작 중")
            case .phone: return L("연결됨 · \(settings.profile.model.isPad ? L("아이패드") : L("아이폰")) 조작 중")
            case .calibrating: return L("연결됨 · 위치 맞추는 중")
            }
        case .problem: return ""
        }
    }
}

/// 24×24 기준 아이폰 선 그림 (캔버스의 SVG와 같은 좌표)
struct PhoneGlyph: Shape {
    enum Kind { case linked, slashed, plain, plus }
    var kind: Kind

    func path(in r: CGRect) -> Path {
        let s = min(r.width, r.height) / 24
        let ox = r.midX - 12 * s, oy = r.midY - 12 * s
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
        var path = Path(roundedRect: CGRect(x: ox + 7 * s, y: oy + 3 * s, width: 10 * s, height: 18 * s), cornerRadius: 2.5 * s)
        switch kind {
        case .linked:
            path.move(to: p(2, 12)); path.addLine(to: p(6, 12))
            path.move(to: p(4, 10)); path.addLine(to: p(6, 12)); path.addLine(to: p(4, 14))
        case .slashed:
            path.move(to: p(3, 3)); path.addLine(to: p(21, 21))
        case .plus:
            path.move(to: p(12, 8)); path.addLine(to: p(12, 13))
            path.move(to: p(9.5, 10.5)); path.addLine(to: p(14.5, 10.5))
        case .plain:
            break
        }
        return path
    }
}

// MARK: - 바닥

struct PopoverFooter: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Color.line).frame(height: 1)
            // 단축키(⌘, ⌘Q)는 그대로 동작하지만 글자로는 보이지 않는다 (바닥 줄을 가볍게)
            HStack {
                Button(L("설정…")) { model.openSettings() }
                    .buttonStyle(FooterButtonStyle())
                    .keyboardShortcut(",", modifiers: .command)
                    .accessibilityLabel(L("설정"))
                Spacer()
                Button(L("EdgeLink 종료")) { NSApp.terminate(nil) }
                    .buttonStyle(FooterButtonStyle())
                    .keyboardShortcut("q", modifiers: .command)
                    .accessibilityLabel(L("EdgeLink 종료"))
            }
            .padding(.horizontal, Space.s).padding(.vertical, Space.xs)
        }
    }
}

struct FooterButtonStyle: ButtonStyle {
    @State private var hover = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.body)
            .lineLimit(1)
            .padding(.horizontal, Space.s)
            .frame(height: 36)
            .background(RoundedRectangle(cornerRadius: 6).fill(configuration.isPressed || hover ? Color.segmentBg : .clear))
            .contentShape(Rectangle())
            .onHover { hover = $0 }
    }
}

/// 크기를 정할 수 있는 글자 링크 버튼
struct LinkButtonStyle: ButtonStyle {
    var size: CGFloat = 12
    var color: Color = .brandText
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.font(size, .semibold))
            .foregroundStyle(isEnabled ? color : .textDecor)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(Rectangle())
    }
}

/// 팝오버의 너비를 채우는 알약 버튼 (높이 38~40, 13pt)
struct WidePillStyle: ButtonStyle {
    var kind: PillKind = .primary
    var height: CGFloat = 38
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.font(13, kind == .primary ? .bold : .semibold))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .foregroundStyle(foreground)
            .background(RoundedRectangle(cornerRadius: height / 2, style: .circular).fill(background))
            .overlay(RoundedRectangle(cornerRadius: height / 2, style: .circular).strokeBorder(border, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(RoundedRectangle(cornerRadius: height / 2, style: .circular))
    }

    private var foreground: Color {
        guard isEnabled else { return .textSecondary }
        switch kind {
        case .primary: return .white
        case .secondary: return .brandText
        case .plain: return .textPrimary
        case .danger: return .dangerText
        }
    }

    private var background: Color {
        guard isEnabled else { return .disabledFill }
        return kind == .primary ? .brandFill : .clear
    }

    private var border: Color {
        guard isEnabled else { return .clear }
        switch kind {
        case .primary: return .clear
        case .secondary: return .brand
        case .plain: return .pillBorder
        case .danger: return .danger
        }
    }
}

/// 켜기/끄기 스위치 (40×24). 줄 전체를 눌러도 바뀐다.
struct PillSwitchStyle: ToggleStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(.easeOut(duration: 0.15)) { configuration.isOn.toggle() }
        } label: {
            HStack(spacing: 12) {
                configuration.label.frame(maxWidth: .infinity, alignment: .leading)
                Capsule()
                    .fill(configuration.isOn ? Color.brand : .switchOff)
                    .frame(width: 40, height: 24)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(Color.white)
                            .shadow(color: .black.opacity(0.16), radius: 2, y: 1)
                            .frame(width: 20, height: 20)
                            .padding(2)
                    }
                    .opacity(isEnabled ? 1 : 0.5)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? L("켬") : L("끔"))
    }
}

// MARK: - 2-2 설정 중

struct SetupCard: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var permissions: Permissions
    /// 캡처용: 끝낸 단계 (nil이면 실제 설정)
    var previewStep: Int?

    var body: some View {
        let step = previewStep ?? settings.onboardingStep
        let next = previewStep.map { OnboardingStep(rawValue: min($0 + 1, OnboardingStep.done.rawValue)) ?? .welcome } ?? model.resumeStep()
        // 마지막 단계만 남았으면 "조금 남았어요" 대신
        let almost = next == .done
        // 처음 설정 창 위쪽 진행 표시와 같은 4묶음 기준 (시작 화면은 첫 묶음 앞)
        let groupCount = StepIndicator.labels.count
        let group = next.group ?? (next == .welcome ? 0 : groupCount - 1)
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(almost ? L("거의 다 됐어요") : L("설정이 조금 남았어요")).font(Typo.screenTitle)
                Text(almost ? L("마무리 화면만 보면 바로 쓸 수 있어요.") : L("멈춘 곳부터 이어서 하면 돼요."))
                    .font(Typo.body).foregroundStyle(Color.textSecondary)
            }
            VStack(alignment: .leading, spacing: Space.m) {
                HStack {
                    Text(L("다음: \(almost ? L("마무리") : next.title)")).font(Typo.font(12, .bold)).foregroundStyle(Color.brandStrong)
                    Spacer()
                    Text(L("\(group + 1) / \(groupCount)단계")).font(Typo.secondary).foregroundStyle(Color.textSecondary)
                }
                ProgressBar(value: Double(doneGroups(step: step)) / Double(groupCount))
                Button { model.openOnboarding() } label: { Text(almost ? L("마무리하기") : L("설정 이어하기")) }
                    .buttonStyle(WidePillStyle(height: 38))
            }
            .padding(Space.l)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.infoBg))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.brand, lineWidth: 1))

            checklist(step: step)
        }
    }

    private func groups(step: Int) -> [(String, Bool)] {
        let permsDone = previewStep.map { $0 >= OnboardingStep.permissions.rawValue } ?? permissions.allGranted
        return [
            (L("Mac 권한 3가지"), permsDone),
            (L("아이폰 연결"), step >= OnboardingStep.test.rawValue),
            (L("배치"), step >= OnboardingStep.layout.rawValue),
            (L("연습"), step >= OnboardingStep.practice.rawValue),
        ]
    }

    private func doneGroups(step: Int) -> Int { groups(step: step).filter(\.1).count }

    /// 캔버스 2-2: 끝낸 묶음은 한 줄씩 ✓, 남은 묶음은 빈 원 하나에 한 줄로 ("아이폰 연결 · 배치 · 연습")
    private func checklist(step: Int) -> some View {
        let groups = groups(step: step)
        let done = groups.filter(\.1).map(\.0)
        let left = groups.filter { !$0.1 }.map(\.0)
        return VStack(alignment: .leading, spacing: Space.s) {
            ForEach(done, id: \.self) { name in
                HStack(spacing: Space.s) {
                    Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(Color.successText)
                        .frame(width: 14)
                    Text(name)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L("\(name), 끝남"))
            }
            if !left.isEmpty {
                HStack(spacing: Space.s) {
                    Circle().strokeBorder(Color.textDecor, lineWidth: 1.5).frame(width: 8, height: 8)
                        .frame(width: 14)
                    Text(left.joined(separator: " · "))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L("\(left.joined(separator: ", ")), 남음"))
            }
        }
        .font(Typo.secondary).foregroundStyle(Color.textSecondary)
    }
}

struct ProgressBar: View {
    let value: Double
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.brand.opacity(0.15))
                Capsule().fill(Color.brand).frame(width: max(6, g.size.width * min(max(value, 0), 1)))
            }
        }
        .frame(height: 6)
        .accessibilityElement()
        .accessibilityLabel(L("진행 \(Int(value * 100))%"))
    }
}

// MARK: - 2-4 문제 있음

struct ProblemCard: View {
    @EnvironmentObject var permissions: Permissions
    @EnvironmentObject var settings: AppSettings
    let problem: PopoverProblem
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
                HStack(alignment: .top, spacing: Space.s) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 15, weight: .semibold))
                        .padding(.top, 1)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Space.xs) {
                        // 왜 그런지는 ⓘ에. "아이폰으로 넘어갈 수 없어요"는 머리글("전환을 멈췄어요")이 이미 말한다.
                        HStack(alignment: .center, spacing: Space.xs) {
                            Text(copy.title).font(Typo.font(14, .bold))
                                .fixedSize(horizontal: false, vertical: true)
                            InfoTip(copy.why)
                        }
                        if let body = copy.body {
                            Text(body.keepingWords).font(Typo.secondary).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .foregroundStyle(Color.warningText)
                Button { action() } label: { Text(copied ? L("복사했어요") : copy.cta) }
                    .buttonStyle(WidePillStyle(height: 38))
                Text(copy.hint.keepingWords).font(Typo.caption).foregroundStyle(Color.warningText).lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        .padding(Space.l)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.warningBg))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.warningLine, lineWidth: 1))
    }

    /// 제목, ⓘ(왜 그런지), 본문(없으면 제목만), 버튼, 버튼 아래 한 줄(할 일)
    private var copy: (title: String, why: String, body: String?, cta: String, hint: String) {
        switch problem {
        case .policy:
            return (L("회사 정책으로 막혀 있을 수 있어요"),
                    L("회사에서 관리하는 Mac은 관리자가 권한을 막아 둘 수 있어요. 복사한 내용을 관리자에게 보내 허용을 요청하세요."),
                    L("1분이 지나도 권한이 켜지지 않았어요."),
                    L("관리자에게 보낼 내용 복사"),
                    L("앱 이름과 필요한 권한 3가지, 그 이유가 복사돼요."))
        case let .permission(kind):
            return (L("\(kind.title) 권한이 꺼졌어요"),
                    L("이 권한이 없으면 아이폰을 조작하는 동안에도 입력이 Mac으로 가요. 그래서 아이폰으로 넘어가기를 멈췄어요. 다시 켜면 바로 동작해요."),
                    nil,
                    L("시스템 설정에서 다시 켜기"),
                    L("시스템 설정 › \(L("개인정보 보호 및 보안").nonBreaking) › \(kind.settingsName.nonBreaking)에서 EdgeLink를 켜 주세요."))
        case .bluetoothDenied:
            return (L("블루투스 권한이 없어요"),
                    L("블루투스 권한이 있어야 아이폰에 키보드·마우스로 연결할 수 있어요."),
                    nil,
                    L("시스템 설정에서 켜기"),
                    L("시스템 설정 › \(L("개인정보 보호 및 보안").nonBreaking) › Bluetooth에서 EdgeLink를 켜 주세요."))
        case .bluetoothOff:
            let name = settings.lastDeviceName.map(\.nonBreaking) ?? L("기본 기기")
            return (L("Mac 블루투스가 꺼져 있어요"),
                    L("블루투스가 켜져야 아이폰에 연결할 수 있어요."),
                    nil,
                    L("블루투스 설정 열기"),
                    L("켜면 \(name)에 다시 연결해요."))
        }
    }

    private func action() {
        switch problem {
        case .policy:
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(Permissions.adminRequestText, forType: .string)
            copied = true
        case let .permission(kind): permissions.request(kind)
        case .bluetoothDenied: permissions.open(.bluetooth)
        case .bluetoothOff: NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings")!)
        }
    }
}

// MARK: - 2-3 연결 끊김

struct DisconnectedCard: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var permissions: Permissions
    @ObservedObject var devices: DeviceDirectory
    var previewNoDevice = false

    private var noDevice: Bool { settings.lastDeviceAddress == nil || previewNoDevice }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            if noDevice {
                emptyState
            } else {
                // 끊긴 시각·다시 시도까지 남은 시간이 흐르게 1초마다 다시 그린다
                TimelineView(.periodic(from: .now, by: 1)) { ctx in defaultDeviceCard(now: ctx.date) }
            }
            if !others.isEmpty || !noDevice {
                list
            }
        }
        .onAppear { if permissions.bluetooth == .granted { devices.reloadPaired() } }
    }

    private var list: some View {
            VStack(alignment: .leading, spacing: Space.s) {
                if !others.isEmpty {
                    Text(L("다른 기기")).font(Typo.font(12, .semibold)).foregroundStyle(Color.textSecondary)
                    ForEach(others) { item in
                        Button { model.connect(address: item.address) } label: {
                            HStack(spacing: Space.s) {
                                Image(systemName: item.kind == .pad ? "ipad" : "iphone")
                                    .font(.system(size: 14)).foregroundStyle(Color.textSecondary)
                                    .frame(width: 18)
                                Text(item.name).font(Typo.body).lineLimit(1).truncationMode(.middle)
                                Spacer()
                                Text(L("연결", en: "Connect")).font(Typo.font(12, .semibold)).foregroundStyle(busy ? Color.textDecor : .brandText)
                            }
                            .padding(.horizontal, Space.m)
                            .frame(height: 44)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.bgPopover))
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.line, lineWidth: 1))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(busy)
                        .accessibilityLabel(L("\(item.name) 연결"))
                    }
                }
                if !noDevice {
                    Button(L("+ 새 기기 페어링")) { model.openOnboarding(at: .pairing) }
                        .buttonStyle(LinkButtonStyle(size: 12))
                        .padding(.vertical, Space.xs)
                }
            }
    }

    private var busy: Bool {
        switch model.connection {
        case .connecting, .pairing: return true
        default: return false
        }
    }

    /// 페어링한 아이폰·아이패드 중 기본 기기가 아닌 것
    private var others: [DeviceDirectory.Item] {
        let mine = settings.lastDeviceAddress?.lowercased()
        return devices.items.filter { $0.paired && $0.kind != .other && $0.address.lowercased() != mine }
    }

    private func defaultDeviceCard(now: Date) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(spacing: Space.s) {
                PhoneGlyph(kind: .plain)
                    .stroke(Color.textPrimary, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                    .frame(width: 22, height: 22)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(settings.lastDeviceName ?? L("기본 기기")).font(Typo.font(14, .bold))
                        .lineLimit(1).truncationMode(.middle)
                    Text(subtitle(now: now)).font(Typo.secondary).foregroundStyle(Color.textSecondary)
                }
                .accessibilityElement(children: .combine)
            }
            Button {
                if let a = settings.lastDeviceAddress { model.connect(address: a) }
            } label: {
                HStack(spacing: 8) {
                    if busy { Spinner(size: 12) }
                    Text(buttonTitle)
                }
            }
            .buttonStyle(WidePillStyle(height: 38))
            .disabled(busy)
            if showCancel(now: now) {
                // 연결이 오래 걸리면 멈출 수 있게
                Button(L("취소")) { model.disconnectByUser(toast: L("연결을 취소했어요")) }
                    .buttonStyle(LinkButtonStyle(size: 12, color: .textSecondary))
                    .frame(maxWidth: .infinity)
            }
            if failure != nil {
                if model.needsKeyboardPairing { KeyboardPairingHelp() }
                else if hasFailureHelp(now: now) { failureHelp(now: now) }
            } else {
                Text(reason(now: now).keepingWords).font(Typo.secondary).foregroundStyle(Color.textSecondary).lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.line, lineWidth: 1))
    }

    /// 연결하지 못했을 때 (연결됐다가 끊긴 건 nil). 오류 원문은 연결 로그에만 남긴다.
    private var failure: ConnectionError? {
        guard case let .failed(message) = model.connection else { return nil }
        let e = ConnectionError(message)
        return e.dropped ? nil : e
    }

    /// 처음엔 다음 시도 시각만. 실패가 이어질 때만 할 일을 더한다 (원인 문구는 연결 로그에만).
    private func hasFailureHelp(now: Date) -> Bool {
        (!model.disconnectedByUser && (retryIn(now: now) != nil || reconnectPaused)) || model.failureStreak >= 3
    }

    private func failureHelp(now: Date) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            // 버튼이 할 일을 이미 말하므로, 자동으로 다시 시도할 때만 언제인지 적는다
            if !model.disconnectedByUser, retryIn(now: now) != nil || reconnectPaused {
                Text(retrySentence(now: now).keepingWords)
                    .font(Typo.secondary).foregroundStyle(Color.textSecondary)
            }
            if model.failureStreak >= 3 {
                // 할 일은 한 줄로, 어떻게 하는지는 ⓘ에
                HStack(alignment: .center, spacing: Space.xs) {
                    Text(L("계속 안 되면 다시 페어링해 보세요."))
                        .font(Typo.secondary).foregroundStyle(Color.textSecondary)
                    InfoTip(L("아이폰 설정 › Bluetooth에서 이 Mac을 ‘이 기기 지우기’ 한 뒤, 아래 ‘새 기기 페어링’으로 다시 연결하세요."))
                    Spacer(minLength: Space.s)
                    Button(L("연결 로그 보기")) { model.present(.connectionLog) }
                        .buttonStyle(LinkButtonStyle(size: 12))
                }
            }
        }
    }

    /// 캔버스 4-3: 페어링한 기기가 없을 때
    private var emptyState: some View {
        VStack(spacing: Space.m) {
            Circle().fill(Color.segmentBg).frame(width: 56, height: 56)
                .overlay(PhoneGlyph(kind: .plus)
                    .stroke(Color.textSecondary, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    .frame(width: 26, height: 26))
                .accessibilityHidden(true)
            VStack(spacing: Space.xs) {
                Text(L("아직 페어링한 기기가 없어요")).font(Typo.font(15, .bold))
                // 두 줄을 비슷한 길이로 나눠 마지막 줄에 한 단어만 남지 않게
                Text(L("아이폰에서 \(L("설정 › Bluetooth").nonBreaking)를 열어 두고\n아래 버튼을 눌러 주세요."))
                    .font(Typo.secondary).foregroundStyle(Color.textSecondary).lineSpacing(3)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(L("새 기기 페어링")) { model.openOnboarding(at: .pairing) }
                .buttonStyle(PillButtonStyle(height: 36))
                .padding(.top, Space.xs)
        }
        .padding(Space.xl)
        .frame(maxWidth: .infinity)
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.line, lineWidth: 1))
    }

    /// 머리글(연결하는 중·연결 실패·연결 끊김)과 맞게. 끊긴 시각을 알면 시각만.
    private func subtitle(now: Date) -> String {
        switch model.connection {
        case .connecting, .pairing: return L("기본 기기")
        default:
            if failure != nil { return L("연결하지 못했어요") }
            return L("기본 기기") + (ago(now: now).map { " · \($0)" } ?? "")
        }
    }

    /// 연결을 시작하고 5초가 지나면 "취소"를 보인다
    private func showCancel(now: Date) -> Bool {
        guard busy, let since = model.connectingSince else { return false }
        return now.timeIntervalSince(since) >= 5
    }

    /// "3분 전에 끊겼어요" (끊긴 시각을 알 때만)
    private func ago(now: Date) -> String? {
        guard let t = model.disconnectedAt else { return nil }
        let m = Int(now.timeIntervalSince(t) / 60)
        if m < 1 { return L("방금 끊겼어요") }
        if m < 60 { return L("\(m)분 전에 끊겼어요") }
        return L("\(m / 60)시간 전에 끊겼어요")
    }

    /// 아이폰이 근처에 없어 자동 재연결을 멈췄는지
    private var reconnectPaused: Bool { settings.autoReconnect && model.hid.reconnectPaused }

    /// 다음 자동 재연결까지 남은 시간 (예약이 없으면 nil)
    private func retryIn(now: Date) -> TimeInterval? {
        guard settings.autoReconnect, let at = model.hid.nextReconnectAt else { return nil }
        return max(0, at.timeIntervalSince(now))
    }

    /// "1분 뒤에 자동으로 다시 시도해요." 예약이 없으면 할 일을 말한다.
    private func retrySentence(now: Date) -> String {
        if model.disconnectedByUser { return L("위 버튼을 누르면 다시 연결해요.") }
        guard settings.autoReconnect else { return L("자동 다시 연결이 꺼져 있어요. 설정 › 연결에서 켤 수 있어요.") }
        if reconnectPaused { return L("아이폰이 근처에 없는 것 같아 다시 시도하지 않아요. 아이폰이 가까이 있으면 위 버튼을 눌러 주세요.") }
        guard let r = retryIn(now: now) else { return L("위 버튼을 누르면 바로 연결해요.") }
        if r < 1 { return L("곧 자동으로 다시 시도해요.") }
        if r < 60 { return L("\(Int(r.rounded(.up)))초 뒤에 자동으로 다시 시도해요.") }
        return L("\(Int((r / 60).rounded(.up)))분 뒤에 자동으로 다시 시도해요.")
    }

    private var buttonTitle: String {
        switch model.connection {
        case .connecting: return L("연결하는 중…")
        case let .pairing(code): return code.map { L("번호 \(String(format: "%06d", $0)) 확인 중…") } ?? L("페어링하는 중…")
        default: return L("다시 연결")
        }
    }

    private func reason(now: Date) -> String {
        // 버튼이 할 일을 이미 말하므로 "위 버튼을 누르면…"은 붙이지 않는다
        let retry = (!model.disconnectedByUser && (retryIn(now: now) != nil || reconnectPaused)) || !settings.autoReconnect
            ? " " + retrySentence(now: now) : ""
        switch model.connection {
        case .connecting, .pairing:
            return L("아이폰 화면과 블루투스가 켜져 있는지 확인해 주세요.")
        case let .failed(message):
            // 연결됐다가 끊김 ("아이폰에서 연결을 해제했어요" 등)
            return "\(ConnectionError(message).friendly).\(retry)"
        default:
            if model.disconnectedByUser { return L("연결을 끊었어요.") }
            return L("아이폰 블루투스가 꺼져 있거나 멀리 있을 수 있어요.\(retry)")
        }
    }
}

/// 연결 실패 문구를 사용자 말로 바꾼다. 원문(단계·오류 코드)은 연결 로그에만 남긴다.
struct ConnectionError {
    let friendly: String
    /// 연결됐다가 끊긴 것 (연결하지 못한 게 아님)
    let dropped: Bool

    init(_ message: String) {
        // AppModel이 그대로 넘기는 사용자 말 (BluetoothHID 끊김 이유)
        if message == L("연결이 끊겼어요") || message == L("아이폰에서 연결을 해제했어요") {
            friendly = message; dropped = true; return
        }
        dropped = false
        // "인터럽트 채널(0x13) 실패 (기기 없음)" 같은 문구만 바꾸고, 이미 사용자 말이면 그대로
        let technical = message.range(of: #"\(.*\)|0x[0-9a-fA-F]+|실패|failed"#, options: [.regularExpression, .caseInsensitive]) != nil  // l10n:ignore
        guard technical else { friendly = message; return }
        if FailureText.mentionsChannel(message) {
            friendly = L("아이폰이 키보드 연결을 받지 않았어요")
        } else if FailureText.mentionsPairing(message) {
            friendly = L("페어링하지 못했어요")
        } else if FailureText.mentionsDevice(message) {
            friendly = L("아이폰을 찾지 못했어요")
        } else if FailureText.mentionsTimeout(message) {
            friendly = L("아이폰이 제때 답하지 않았어요")
        } else {
            friendly = L("아이폰에 연결하지 못했어요")
        }
    }
}

// MARK: - 2-1 연결됨

struct ConnectedPanel: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var permissions: Permissions
    @ObservedObject var devices: DeviceDirectory
    @State private var menuOpen: Bool

    init(devices: DeviceDirectory, menuOpen: Bool = false) {
        self.devices = devices
        _menuOpen = State(initialValue: menuOpen)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            controlSection
                .padding(EdgeInsets(top: Space.xs, leading: Space.l, bottom: Space.l, trailing: Space.l))
            divider
            LayoutSummary()
                .padding(Space.l)
            divider
            toggles
                .padding(.horizontal, Space.l).padding(.vertical, Space.s)
            actions
                .padding(EdgeInsets(top: Space.s, leading: Space.l, bottom: Space.l, trailing: Space.l))
        }
        .overlay {
            if menuOpen {
                ZStack(alignment: .bottomTrailing) {
                    // 바깥을 누르면 닫는다
                    Color.clear.contentShape(Rectangle()).onTapGesture { menuOpen = false }
                    deviceMenu
                        .padding(.trailing, Space.l)
                        // 기기 버튼(높이 40) 바로 위
                        .padding(.bottom, Space.l + 40 + Space.s)
                }
            }
        }
        .onAppear { if permissions.bluetooth == .granted { devices.reloadPaired() } }
        .onDisappear { menuOpen = false }
    }

    private var divider: some View {
        Rectangle().fill(Color.line).frame(height: 1).padding(.horizontal, 16)
    }

    private var deviceWord: String { settings.profile.model.isPad ? "iPad" : "iPhone" }
    /// "아이폰 화면 왼쪽" (자리를 모르면 "Mac 쪽")
    private var returnSide: String {
        guard let edge = model.currentPlacement?.edge else { return L("Mac 쪽") }
        // 영어는 문장 가운데에 들어가므로 소문자로 ("left edge of the iPhone screen")
        let side = edge.returnLabel
        return L("\(settings.profile.model.isPad ? L("아이패드") : L("아이폰")) 화면 \(side)")
    }
    private var toggleKey: String { (settings.hotkeys[.toggleRemote] ?? Hotkey.defaults[.toggleRemote]!).display }

    // 조작 기기 전환

    private var controlSection: some View {
        let calibrating = model.controlMode == .calibrating
        return VStack(alignment: .leading, spacing: Space.s) {
            Text(L("지금 조작 중")).font(Typo.font(12, .semibold)).foregroundStyle(Color.textSecondary)
            HStack(spacing: Space.xs) {
                segment(title: "Mac", symbol: "laptopcomputer", on: model.controlMode == .mac) {
                    model.router.returnToMac(.menu)
                }
                segment(title: deviceWord, symbol: settings.profile.model.isPad ? "ipad" : "iphone", on: model.controlMode != .mac) {
                    model.router.enterPhone(.menu)
                }
            }
            .padding(Space.xs)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.segmentTrack))
            .disabled(calibrating)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(L("조작할 기기"))
            Group {
                if calibrating {
                    Text(L("위치를 맞추는 동안엔 바꿀 수 없어요."))
                } else if model.controlMode == .phone {
                    // 아이폰 조작 중: 아이폰 화면의 어느 끝으로 밀면 돌아오는지
                    withKey(settings.edgeEnabled
                            ? L("\(returnSide) 끝으로 밀거나 \(toggleKey)로 Mac에 돌아와요.")
                            : L("\(toggleKey)로 Mac에 돌아와요."))
                } else if settings.edgeEnabled {
                    withKey(settings.crossModifier == .none
                            ? L("화면 끝으로 밀거나 \(toggleKey)로 넘어가요.")
                            : L("\(settings.crossModifier.shortLabel) 키를 누른 채 화면 끝으로 밀거나 \(toggleKey)로 넘어가요."))
                } else {
                    withKey(L("가장자리 전환이 꺼져 있어요. \(toggleKey)로 넘어가요."))
                }
            }
            .font(Typo.secondary).foregroundStyle(Color.textSecondary).lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 문장 속 단축키만 진하게. 언어마다 어순이 달라 문장 전체를 번역한 뒤 단축키 자리를 찾아 나눈다.
    private func withKey(_ sentence: String) -> Text {
        guard let r = sentence.range(of: toggleKey, options: .backwards) else { return Text(sentence) }
        return Text(sentence[..<r.lowerBound])
            + Text(toggleKey).font(Typo.font(12, .semibold)).foregroundColor(.textPrimary)
            + Text(sentence[r.upperBound...])
    }

    private func segment(title: String, symbol: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: { if !on { action() } }) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 13))
                Text(title).font(Typo.font(13, .semibold))
            }
            .foregroundStyle(on ? Color.textPrimary : .textSecondary)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(on ? Color.segmentOn : .clear)
                    .shadow(color: .black.opacity(on ? 0.14 : 0), radius: 4, y: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("\(title) 조작"))
        .accessibilityAddTraits(on ? .isSelected : [])
        .help(on ? L("\(title) 조작 중이에요") : L("\(title) 조작으로 바꿔요 (\(toggleKey))"))
    }

    // 자주 바꾸는 스위치 2개 (유리 효과 같은 꾸밈 설정은 설정 › 일반에)

    private var toggles: some View {
        VStack(spacing: 0) {
            Toggle(isOn: $settings.edgeEnabled) { switchLabel(L("가장자리 전환"), L("끄면 단축키로만 넘어가요")) }
            Toggle(isOn: $settings.mediaKeysToPhone) { switchLabel(L("미디어 키를 아이폰으로"), L("볼륨·재생 키를 아이폰에 보내요")) }
        }
        .toggleStyle(PillSwitchStyle())
    }

    private func switchLabel(_ title: String, _ hint: String) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(title).font(Typo.font(13, .semibold))
            Text(hint).font(Typo.secondary).foregroundStyle(Color.textSecondary)
        }
        .frame(minHeight: 52)
        .accessibilityElement(children: .combine)
    }

    // 클립보드 보내기, 기기 선택

    private var actions: some View {
        HStack(spacing: Space.s) {
            if settings.clipboardTypingAllowed {
                // 짧은 이름으로 버튼 폭을 줄이고, 남은 폭은 기기 이름에 준다 (자세한 설명은 마우스를 올리면)
                Button { model.requestClipboardSend() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.on.clipboard").font(.system(size: 13))
                        Text(L("클립보드 입력"))
                    }
                }
                .buttonStyle(WidePillStyle(kind: .secondary, height: 40))
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityLabel(L("클립보드를 아이폰에 입력"))
                .help(L("클립보드의 영문·숫자·기호를 아이폰에 타이핑해요 (\((settings.hotkeys[.sendClipboard] ?? Hotkey.defaults[.sendClipboard]!).display))"))
            }
            Button { menuOpen.toggle() } label: {
                HStack(spacing: 6) {
                    Text(model.connectedName ?? deviceWord).lineLimit(1).truncationMode(.middle)
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
                        .rotationEffect(.degrees(menuOpen ? 180 : 0))
                }
            }
            .buttonStyle(WidePillStyle(kind: .plain, height: 40))
            .accessibilityLabel(L("기기 선택, \(model.connectedName ?? deviceWord) 연결됨"))
        }
    }

    private var others: [DeviceDirectory.Item] {
        let mine = settings.lastDeviceAddress?.lowercased()
        return devices.items.filter { $0.paired && $0.kind != .other && $0.address.lowercased() != mine }
    }

    private var deviceMenu: some View {
        VStack(alignment: .leading, spacing: 0) {
            MenuRow(check: true, title: model.connectedName ?? deviceWord, trailing: L("연결됨"), selected: true) {
                menuOpen = false
            }
            .accessibilityLabel(L("\(model.connectedName ?? deviceWord), 연결됨"))
            ForEach(others) { item in
                MenuRow(check: false, title: item.name, trailing: L("연결", en: "Connect")) {
                    menuOpen = false
                    model.disconnect()
                    model.connect(address: item.address)
                }
                .accessibilityLabel(L("\(item.name)에 연결"))
            }
            Rectangle().fill(Color.lineSoft).frame(height: 1).padding(.vertical, 4)
            MenuRow(title: L("새 기기 페어링…")) {
                menuOpen = false
                model.openOnboarding(at: .pairing)
            }
            MenuRow(title: L("연결 끊기")) {
                menuOpen = false
                model.disconnectByUser()
            }
        }
        .padding(6)
        .frame(width: 220)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.bgPopover))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.line, lineWidth: 1))
        .shadow(color: .black.opacity(0.16), radius: 15, y: 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L("기기 선택"))
    }
}

struct MenuRow: View {
    var check: Bool? = nil
    var title: String
    var trailing: String? = nil
    var selected = false
    var action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let check {
                    Text(check ? "✓" : "").font(Typo.font(13, .semibold)).frame(width: 14)
                }
                Text(title).font(Typo.font(13, selected ? .semibold : .regular))
                    .lineLimit(1).truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let trailing {
                    Text(trailing).font(Typo.caption).foregroundStyle(selected ? Color.brandStrong : .textSecondary)
                }
            }
            .foregroundStyle(selected ? Color.brandStrong : .textPrimary)
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 6).fill(selected ? Color.brandTint : hover ? Color.segmentBg : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

// MARK: 배치 미리보기

struct LayoutSummary: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var settings: AppSettings

    var body: some View {
        let placement = model.currentPlacement
        HStack(spacing: Space.l) {
            MiniArrangement(screens: model.screens, placement: placement, landscape: settings.profile.landscape)
                .frame(width: 112, height: 64)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(title(placement)).font(Typo.font(13, .semibold)).lineLimit(1).truncationMode(.middle)
                Text(subtitle(placement)).font(Typo.secondary).foregroundStyle(Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(placement == nil ? L("배치 정하기 >") : L("배치 변경 >")) { model.openSettings(.layout) }
                    .buttonStyle(LinkButtonStyle(size: 12))
                    .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
    }

    private func title(_ p: Placement?) -> String {
        if let p { return p.label }
        return settings.phoneLayout == nil ? L("아이폰 자리를 정하지 않았어요") : L("저장한 모니터가 없어요")
    }

    private func subtitle(_ p: Placement?) -> String {
        let count = L("모니터 \(model.screens.count)대")
        guard p != nil else { return L("\(count) · 지금은 단축키로만 넘어가요") }
        return settings.edgeEnabled ? L("\(count) · 파란 구간에서 넘어가요") : L("\(count) · 가장자리 전환이 꺼져 있어요")
    }
}

/// 팝오버용 작은 배치도 (112×64). 모니터, 파란 구간, 아이폰.
struct MiniArrangement: View {
    let screens: [ScreenInfo]
    let placement: Placement?
    var landscape = false

    var body: some View {
        GeometryReader { geo in
            let box = bounds
            let pw: CGFloat = landscape ? 26 : 12, ph: CGFloat = landscape ? 12 : 26
            let edge = placement?.edge
            let extraX: CGFloat = edge == .left || edge == .right ? pw + 4 : 0
            let extraY: CGFloat = edge == .top || edge == .bottom ? ph + 4 : 0
            let scale = min((geo.size.width - extraX) / max(box.width, 1), (geo.size.height - extraY) / max(box.height, 1))
            let groupW = box.width * scale + extraX, groupH = box.height * scale + extraY
            let ox = (geo.size.width - groupW) / 2 + (edge == .left ? extraX : 0)
            let oy = (geo.size.height - groupH) / 2 + (edge == .top ? extraY : 0)
            let map: (Double, Double) -> CGPoint = { x, y in
                CGPoint(x: ox + (x - box.minX) * scale, y: oy + (box.maxY - y) * scale)
            }
            ZStack(alignment: .topLeading) {
                ForEach(screens) { s in
                    let tl = map(s.frame.x, s.frame.maxY)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.screenFill)
                        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Color.textDecor, lineWidth: 1))
                        .frame(width: s.frame.width * scale, height: s.frame.height * scale)
                        .offset(x: tl.x, y: tl.y)
                }
                if let p = placement {
                    let (gate, phone) = rects(p, map: map, pw: pw, ph: ph)
                    Capsule().fill(Color.brand)
                        .frame(width: gate.width, height: gate.height)
                        .offset(x: gate.minX, y: gate.minY)
                    RoundedRectangle(cornerRadius: 3).fill(Color.textPrimary)
                        .frame(width: phone.width, height: phone.height)
                        .offset(x: phone.minX, y: phone.minY)
                }
            }
        }
    }

    private var bounds: (minX: Double, maxY: Double, width: Double, height: Double) {
        guard !screens.isEmpty else { return (0, 1, 1, 1) }
        let minX = screens.map(\.frame.x).min()!, maxX = screens.map(\.frame.maxX).max()!
        let minY = screens.map(\.frame.y).min()!, maxY = screens.map(\.frame.maxY).max()!
        return (minX, maxY, maxX - minX, maxY - minY)
    }

    private func rects(_ p: Placement, map: (Double, Double) -> CGPoint, pw: CGFloat, ph: CGFloat) -> (CGRect, CGRect) {
        let f = p.screen.frame
        let mid = (p.passage.start + p.passage.end) / 2
        switch p.edge {
        case .right, .left:
            let x = p.edge == .right ? f.maxX : f.x
            let a = map(x, p.passage.end), b = map(x, p.passage.start), c = map(x, mid)
            let gate = CGRect(x: a.x - 2, y: a.y, width: 4, height: max(b.y - a.y, 4))
            let px = p.edge == .right ? c.x + 4 : c.x - 4 - pw
            return (gate, CGRect(x: px, y: c.y - ph / 2, width: pw, height: ph))
        case .top, .bottom:
            let y = p.edge == .top ? f.maxY : f.y
            let a = map(p.passage.start, y), b = map(p.passage.end, y), c = map(mid, y)
            let gate = CGRect(x: a.x, y: a.y - 2, width: max(b.x - a.x, 4), height: 4)
            let py = p.edge == .bottom ? c.y + 4 : c.y - 4 - ph
            return (gate, CGRect(x: c.x - pw / 2, y: py, width: pw, height: ph))
        }
    }
}
