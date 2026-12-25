import AppKit
import EdgeLinkCore
import SwiftUI

// 설정 창 탭: 일반 · 배치 · 연결 · 정보 (입력은 SettingsInputTab.swift). 캔버스 3-1, 3-2, 5-2.

// MARK: - 일반

struct GeneralTab: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var permissions: Permissions
    @State private var loginOn = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            // 카드 셋은 한 덩어리(카드 사이 l), 권한은 다른 섹션(xl)
            VStack(alignment: .leading, spacing: Space.l) {
                SettingsGroup {
                    ToggleRow(title: L("로그인할 때 자동 실행"), hint: L("Mac을 켜면 EdgeLink가 메뉴 막대에서 바로 시작해요"),
                              isOn: Binding(get: { loginOn }, set: { on in
                                  model.setLoginItem(on)
                                  loginOn = model.loginItemEnabled
                              }))
                    RowDivider()
                    ToggleRow(title: L("가장자리 유리 효과"), hint: L("화면 끝으로 밀 때 볼록하게 부풀어요"), isOn: $settings.glassEnabled)
                    RowDivider()
                    ToggleRow(title: L("전환할 때 소리"), hint: L("넘어가고 돌아올 때 짧은 효과음을 내요"), isOn: $settings.soundEnabled)
                }

                SettingsCard {
                    // 오른쪽(꾹)으로 갈수록 덜 넘어간다. 이름도 그 방향에 맞춘다.
                    RowText(title: L("넘어갈 때 밀어야 하는 정도"), hint: L("실수로 자주 넘어가면 ‘꾹’ 쪽으로 옮기세요"))
                    HStack(spacing: Space.m) {
                        Text(L("살짝")).font(Typo.secondary).foregroundStyle(Color.textSecondary)
                        Slider(value: $settings.sensitivityValue, in: 0...1)
                            .tint(Color.brand)
                            .accessibilityLabel(L("넘어갈 때 밀어야 하는 정도"))
                            .accessibilityValue(L("\(Int((settings.sensitivityValue * 100).rounded()))퍼센트"))
                        Text(L("꾹")).font(Typo.secondary).foregroundStyle(Color.textSecondary)
                    }
                }

                SettingsCard {
                    RowText(title: L("메뉴 막대 표시"), hint: L("기기 이름은 아이폰이 연결됐을 때만 보여요"))
                    SegmentedChoice(label: L("메뉴 막대 표시"),
                                    options: [(false, L("아이콘만")), (true, L("아이콘 + 기기 이름"))],
                                    selection: $settings.showDeviceNameInMenuBar)
                }
            }

            // 권한이 꺼져 문제가 생기면 정보 탭보다 일반 탭을 먼저 열어 본다
            SettingsSection(title: L("권한")) {
                SettingsGroup {
                    ForEach(Array(Permissions.Kind.allCases.enumerated()), id: \.element.id) { i, kind in
                        if i > 0 { RowDivider() }
                        permissionRow(kind)
                    }
                }
            }

            Button(L("처음 설정 다시 하기 ›")) { model.openOnboarding(at: .welcome) }
                .buttonStyle(TextLinkStyle(color: .brandText))
                .accessibilityLabel(L("처음 설정 다시 하기"))
        }
        .onAppear { loginOn = model.loginItemEnabled }
    }

    private func permissionRow(_ kind: Permissions.Kind) -> some View {
        let granted = permissions.isGranted(kind)
        return HStack(spacing: Space.m) {
            StatusDot(color: granted ? .success : .danger)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(kind.title).font(Typo.itemTitle)
                Text(granted ? L("허용됨 · \(kind.why)") : L("꺼져 있어요 · \(kind.why)"))
                    .font(Typo.secondary)
                    .foregroundStyle(granted ? Color.textSecondary : .dangerText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if granted {
                // 허용된 줄은 시선을 끌지 않게 글자 버튼으로
                Button(L("설정 열기")) { permissions.open(kind) }
                    .buttonStyle(TextLinkStyle(color: .textSecondary))
                    .accessibilityLabel(L("\(kind.title) 시스템 설정 열기"))
            } else {
                Button(L("허용하기")) { permissions.request(kind) }
                    .buttonStyle(PillButtonStyle(kind: .primary, height: 32))
                    .accessibilityLabel(L("\(kind.title) 허용하기"))
            }
        }
        .padding(.vertical, Space.m)
        .frame(minHeight: 60)
    }
}

// MARK: - 배치

struct LayoutTab: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var settings: AppSettings
    /// 캡처용: 놓을 수 있는 자리를 바꿔 보여준다 (빈 상태 등)
    var previewPlacements: [Placement]?
    @State private var dismissedConflict: String?

    /// 놓을 수 있는 자리. 모니터 순서는 그대로 두고, 모니터 안에선 왼쪽·오른쪽·위·아래 순.
    private var placements: [Placement] { Layout.pickerOrder(previewPlacements ?? model.placements) }
    /// 저장한 자리. 저장한 모니터가 없으면 nil.
    private var saved: Placement? { Layout.find(settings.phoneLayout, in: placements) }
    /// 배치도에 보여줄 자리 (저장한 자리가 없으면 임시로 쓰는 기본 위치)
    private var shown: Placement? { saved ?? Layout.defaultPlacement(placements) }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            if placements.isEmpty {
                emptyState
            } else {
                arrangement
            }
            // 아이폰 쪽 맞춤 카드 둘은 한 덩어리
            VStack(alignment: .leading, spacing: Space.l) {
                deviceCard
                calibrationCard
            }
        }
        .onAppear { if previewPlacements == nil { model.reloadScreens() } }
    }

    // 배치도 + 자리 고르기 + 상태
    private var arrangement: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            HStack(spacing: Space.xs) {
                Text(L("아이폰을 실제로 놓은 쪽 가장자리를 고르세요"))
                    .font(Typo.body).foregroundStyle(Color.textSecondary)
                InfoTip(L("배치도의 파란 구간을 밀면 아이폰으로 넘어가요. 모서리 구석은 핫 코너를 쓸 수 있게 비워 둬요."))
            }
            ArrangementView(screens: model.screens, placements: placements, selected: shown, landscape: settings.profile.landscape)
                .frame(height: 240)
            FlowRow(spacing: Space.s) {
                ForEach(placements) { p in
                    Button(label(p)) {
                        settings.phoneLayout = PhoneLayout(screenID: p.screen.id, edge: p.edge, offset: p.passage.start)
                    }
                    .buttonStyle(OptionChipStyle(on: p == shown))
                    .focusable(false)
                    .accessibilityLabel(L("아이폰 위치: \(p.label)"))
                    .accessibilityAddTraits(p == shown ? .isSelected : [])
                }
            }
            if let p = shown { status(p) }
            if settings.phoneLayout != nil, saved == nil {
                Notice(title: L("저장한 모니터가 연결돼 있지 않아요."), message: L("그동안은 임시로 \(shown.map(label) ?? L("다른 빈 가장자리"))를 써요. 모니터를 다시 연결하면 원래 자리로 돌아가요."))
            }
            if let p = shown, let conflict = Layout.conflict(p), dismissedConflict != p.id {
                conflictCard(p, title: conflict)
            }
        }
    }

    private func status(_ p: Placement) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: Space.s) {
                StatusDot(color: .success)
                (Text(L("모니터 \(model.screens.count)대 · 아이폰: ")) + Text(p.label).fontWeight(.semibold))
                    .font(Typo.body)
            }
            // 점(8) + 간격(8) 만큼 들여 윗줄 글자와 시작선을 맞춘다
            Text(L("\(Self.direction(p.edge)) 끝으로 밀면 넘어가고, 반대로 밀면 Mac으로 돌아와요"))
                .font(Typo.secondary).foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, Space.l)
        }
        .accessibilityElement(children: .combine)
    }

    /// 문장 가운데에 들어가서 영어는 소문자
    static func direction(_ e: ScreenEdge) -> String {
        switch e {
        case .left: return L("왼쪽", en: "left")
        case .right: return L("오른쪽", en: "right")
        case .top: return L("위쪽", en: "top")
        case .bottom: return L("아래쪽", en: "bottom")
        }
    }

    /// Dock · 메뉴 막대와 같은 쪽 (캔버스 3-2 모니터 아래)
    private func conflictCard(_ p: Placement, title: String) -> some View {
        // Layout.conflict는 위쪽이면 메뉴 막대, 그 밖에는 Dock 문구를 낸다 (번역된 문구로 가리지 않는다)
        let isDock = p.edge != .top
        return HStack(alignment: .top, spacing: Space.m) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 15, weight: .semibold))
                .padding(.top, 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.s) {
                Text(title.replacingOccurrences(of: ".", with: "")).font(Typo.font(13, .semibold))
                HStack(spacing: Space.xs) {
                    Text(L("이 위치는 조금 더 길게 밀어야 넘어가요"))
                        .font(Typo.secondary)
                    InfoTip(isDock
                            ? L("밀 때 Dock이 먼저 나타날 수 있어서 조금 더 밀어야 넘어가게 했어요. 넘어가는 순간 Dock은 바로 닫혀요.")
                            : L("밀 때 메뉴 막대가 먼저 나타날 수 있어서 조금 더 밀어야 넘어가게 했어요."))
                }
                HStack(spacing: Space.s) {
                    if isDock {
                        Button(L("Dock 위치 설정 열기")) {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension")!)
                        }
                        .buttonStyle(WarningButtonStyle(filled: true))
                    }
                    Button(L("이대로 쓸게요")) { dismissedConflict = p.id }
                        .buttonStyle(WarningButtonStyle(filled: false))
                }
                .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.warningText)
        .padding(.horizontal, Space.l).padding(.vertical, Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.warningBg))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.warningLine, lineWidth: 1))
    }

    /// 놓을 가장자리가 없을 때 (캔버스 4-3)
    private var emptyState: some View {
        SettingsCard(spacing: Space.l) {
            BlockedArrangementView(screens: model.screens)
                .frame(height: 140)
            HStack(alignment: .top, spacing: Space.s) {
                StatusDot(color: .danger).padding(.top, 6)
                VStack(alignment: .leading, spacing: Space.xs) {
                    HStack(spacing: Space.xs) {
                        Text(L("아이폰을 놓을 수 있는 가장자리가 없어요")).font(Typo.font(14, .bold))
                        InfoTip(L("모든 가장자리가 다른 모니터와 맞닿아 있거나 너무 짧아요."))
                    }
                    Text(L("모니터 배치를 바꿔 바깥쪽 가장자리를 만들어 주세요. 그동안은 단축키로만 넘어갈 수 있어요."))
                        .font(Typo.secondary).foregroundStyle(Color.textSecondary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Button(L("디스플레이 설정 열기")) {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Displays-Settings.extension")!)
            }
            .buttonStyle(PillButtonStyle(kind: .secondary, height: 34))
        }
    }

    // 기기 모델 · 방향
    private var deviceCard: some View {
        SettingsCard {
            RowText(title: L("아이폰 모델과 방향"), hint: L("실제 아이폰과 같게 고르면 돌아오는 위치가 정확해져요"))
            HStack(spacing: Space.m) {
                Text(L("모델")).font(Typo.body).foregroundStyle(Color.textSecondary)
                modelField
                // 세로/가로는 선택 칸 바로 옆 (캔버스 3-1)
                SegmentedChoice(label: L("아이폰 방향"), options: [(false, L("세로")), (true, L("가로"))], selection: $settings.profile.landscape)
                    .frame(width: 160)
                Spacer(minLength: 0)
            }
        }
    }

    /// 모델 선택 칸 (캔버스 3-1: 높이 32, 최소 너비 220, 바탕 흰색, 테두리 1, 둥글기 6).
    /// 시스템 팝업 버튼의 테두리를 없애고 디자인 모양으로 감싼다.
    private var modelField: some View {
        let title = settings.profile.manual ? settings.profile.model.label : L("자동 (\(inferred.label))")
        return Menu {
            Picker(L("모델"), selection: modelBinding) {
                Text(L("자동 (\(inferred.label))")).tag(DeviceProfile.Model?.none)
                Divider()
                ForEach(DeviceProfile.Model.allCases) { Text($0.label).tag(DeviceProfile.Model?.some($0)) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            Text(title)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .font(Typo.font(13, .regular))
        .foregroundStyle(Color.textPrimary)
        .padding(.leading, 10)
        .padding(.trailing, 28)
        .frame(minWidth: 220, alignment: .leading)
        .frame(height: 32)
        .fixedSize()
        .background(RoundedRectangle(cornerRadius: 6).fill(Color.bgWindow))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.control, lineWidth: 1))
        .overlay(alignment: .trailing) {
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Color.textSecondary)
                .padding(.trailing, 10)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .accessibilityLabel(L("기기 모델"))
        .accessibilityValue(title)
    }

    /// 이름으로 고른 모델 (모르면 지금 값)
    private var inferred: DeviceProfile.Model {
        DeviceProfile.Model.infer(from: settings.lastDeviceName) ?? (settings.profile.manual ? .iPhone : settings.profile.model)
    }

    /// nil = 자동 (이름으로 고름)
    private var modelBinding: Binding<DeviceProfile.Model?> {
        Binding(get: { settings.profile.manual ? settings.profile.model : nil }, set: { m in
            if let m {
                settings.profile.model = m
                settings.profile.manual = true
            } else {
                settings.profile.model = inferred
                settings.profile.manual = false
            }
        })
    }

    // 돌아오는 위치 맞추기. 보정값은 숫자로 보이지 않고 도우미로만 맞춘다
    // (처음 설정으로 되돌리기는 도우미 실패 화면에 있다).
    private var calibrationCard: some View {
        SettingsCard {
            // 다른 카드와 같은 줄 모양(이름 + 부제, 조작은 오른쪽 끝).
            // 누를 수 없을 땐 부제 자리에 이유를 쓴다 (버튼 아래 한 줄을 더 두지 않게)
            HStack(spacing: Space.m) {
                RowText(title: L("돌아오는 위치 맞추기"),
                        hint: model.isConnected ? L("Mac으로 돌아온 자리가 어긋날 때 써요") : L("아이폰을 연결하면 쓸 수 있어요"))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(L("위치 맞추기")) { model.present(.calibration) }
                    .buttonStyle(DimmablePillStyle(kind: .secondary, height: 32))
                    .disabled(!model.isConnected)
            }
        }
    }

    /// 모니터가 하나면 "화면 오른쪽"처럼 가장자리만
    private func label(_ p: Placement) -> String {
        Set(placements.map(\.screen.id)).count > 1 ? p.label : L("화면 \(p.edge.label)")
    }
}

/// 놓을 가장자리가 없을 때의 배치도 (캔버스 4-3). 모니터마다 회색 점선을 둘러 놓을 수 없는 변임을 보인다.
/// 다크에서도 카드 바탕과 구분되게 한 단계 어두운 바탕을 쓴다.
struct BlockedArrangementView: View {
    let screens: [ScreenInfo]

    var body: some View {
        GeometryReader { geo in
            let box = bounds
            let margin: CGFloat = 20
            let scale = min((geo.size.width - margin * 2) / max(box.width, 1),
                            (geo.size.height - margin * 2) / max(box.height, 1))
            let originX = (geo.size.width - box.width * scale) / 2
            let originY = (geo.size.height - box.height * scale) / 2
            ZStack(alignment: .topLeading) {
                ForEach(screens) { s in
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(light: 0xE3F2FB, dark: 0x2B3A4A))
                        .overlay(RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(Color.textDecor, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                        .frame(width: s.frame.width * scale, height: s.frame.height * scale)
                        .offset(x: originX + (s.frame.x - box.minX) * scale,
                                y: originY + (box.maxY - s.frame.maxY) * scale)
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(light: 0xF5F5F7, dark: 0x1A1A1C)))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityElement()
        .accessibilityLabel(L("배치도: 아이폰을 놓을 수 있는 가장자리 없음"))
    }

    private var bounds: (minX: Double, maxY: Double, width: Double, height: Double) {
        guard !screens.isEmpty else { return (0, 1, 1, 1) }
        let minX = screens.map(\.frame.x).min()!, maxX = screens.map(\.frame.maxX).max()!
        let minY = screens.map(\.frame.y).min()!, maxY = screens.map(\.frame.maxY).max()!
        return (minX, maxY, maxX - minX, maxY - minY)
    }
}

/// 안내 카드 안 버튼 (캔버스 3-2: 테두리 #7A4B00, 글자 warningText)
struct WarningButtonStyle: ButtonStyle {
    var filled: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.font(12, .semibold))
            .foregroundStyle(Color.warningText)
            .padding(.horizontal, filled ? 14 : 6)
            .frame(height: 32)
            .background(Capsule().fill(filled ? Color.bgWindow : .clear))
            .overlay(Capsule().strokeBorder(filled ? Color.warningText.opacity(0.7) : .clear, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Capsule())
    }
}

// MARK: - 연결

struct ConnectionTab: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var devices: DeviceDirectory
    /// 캡처용: 기기 목록과 기본 기기 주소를 바꿔 보여준다
    var preview: (items: [DeviceDirectory.Item], defaultAddress: String?)?

    private var defaultAddress: String? { preview?.defaultAddress ?? settings.lastDeviceAddress }

    /// 페어링된 아이폰·아이패드 (기본 기기는 이름으로 종류를 몰라도 보여준다)
    private var items: [DeviceDirectory.Item] {
        let all = preview?.items ?? devices.items
        return all.filter { $0.paired && ($0.kind != .other || same($0.address, defaultAddress)) }
            .sorted { (same($0.address, defaultAddress) ? 0 : 1, $0.name) < (same($1.address, defaultAddress) ? 0 : 1, $1.name) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            SettingsSection(title: L("기기")) {
                if items.isEmpty {
                    emptyState
                } else {
                    // 글자 버튼은 높이 32 안에서 가운데라, 목록에 바짝 붙여도 위아래 여백이 남는다
                    VStack(alignment: .leading, spacing: Space.xs) {
                        SettingsGroup {
                            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                                if i > 0 { RowDivider() }
                                row(item)
                            }
                        }
                        HStack(spacing: Space.s) {
                            Button(L("+ 새 기기 페어링")) { model.openOnboarding(at: .pairing) }
                                .buttonStyle(TextLinkStyle(color: .brandText))
                                .accessibilityLabel(L("새 기기 페어링"))
                                .frame(height: 32)
                            Spacer(minLength: 0)
                            if !model.bluetoothPoweredOn { DisabledReason(text: L("Mac 블루투스를 켜면 연결할 수 있어요")) }
                        }
                    }
                }
            }

            SettingsGroup {
                ToggleRow(title: L("기본 기기만 연결 허용"), hint: L("다른 기기가 연결해 오면 허용할지 물어봐요"), isOn: $settings.onlyDefaultDevice)
                if !settings.onlyDefaultDevice {
                    Notice(title: L("확인 없이 연결돼요."), message: L("페어링한 다른 기기가 연결해 오면 입력이 그 기기로 갈 수 있어요. 꼭 필요할 때만 끄세요."))
                        .padding(.bottom, Space.m)
                }
                RowDivider()
                ToggleRow(title: L("자동으로 다시 연결"), hint: L("앱을 켜거나 Mac이 깨어날 때 기본 기기에 연결해요"),
                          isOn: Binding(get: { settings.autoReconnectValue }, set: { on in
                              settings.autoReconnectValue = on
                              model.hid.autoReconnect = on
                          }))
                RowDivider()
                ToggleRow(title: L("잠자기 중엔 연결 끊기"), hint: L("Mac이 잠들면 연결을 끊어 아이폰 배터리를 아껴요"), isOn: $settings.disconnectOnSleep)
            }

            SettingsSection(title: L("문제 해결")) {
                HStack(alignment: .top, spacing: Space.s) {
                    Button(L("연결 로그 보기")) { model.present(.connectionLog) }
                        .buttonStyle(PillButtonStyle(kind: .plain))
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Button(L("페어링 초기화")) { model.present(.resetPairing) }
                            .buttonStyle(DimmablePillStyle(kind: .danger))
                            .disabled(items.isEmpty)
                        if items.isEmpty { DisabledReason(text: L("페어링한 기기가 없어서 지울 게 없어요")) }
                    }
                }
            }
        }
        .onAppear { if preview == nil { devices.reloadPaired() } }
    }

    private func same(_ a: String?, _ b: String?) -> Bool {
        guard let a, let b else { return false }
        return a.lowercased() == b.lowercased()
    }

    private enum RowState { case connected, connecting, failed, idle }

    private func state(_ item: DeviceDirectory.Item) -> RowState {
        let target = model.connectingAddress ?? defaultAddress
        switch model.connection {
        case .connected: return same(item.address, defaultAddress) ? .connected : .idle
        case .connecting, .pairing: return same(item.address, target) ? .connecting : .idle
        case .failed: return same(item.address, target) ? .failed : .idle
        case .idle: return .idle
        }
    }

    private func row(_ item: DeviceDirectory.Item) -> some View {
        let st = state(item)
        let isDefault = same(item.address, defaultAddress)
        let status: String = {
            switch st {
            case .connected: return isDefault ? L("연결됨 · 기본 기기") : L("연결됨")
            case .connecting: return L("연결 중…")
            case .failed: return isDefault ? L("연결하지 못했어요 · 기본 기기") : L("연결하지 못했어요")
            case .idle: return isDefault ? L("페어링됨 · 기본 기기") : L("페어링됨")
            }
        }()
        return HStack(spacing: Space.m) {
            Image(systemName: item.kind == .pad ? "ipad" : "iphone")
                .font(.system(size: 18))
                .foregroundStyle(Color.textSecondary)
                .frame(width: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(item.name).font(Typo.itemTitle)
                HStack(spacing: Space.xs) {
                    if st == .connecting { Spinner(size: 11) }
                    Text(status).font(Typo.secondary)
                        .foregroundStyle(st == .connected ? Color.successText : st == .failed ? .dangerText : .textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            switch st {
            case .connected:
                Button(L("연결 끊기")) { model.disconnect() }
                    .buttonStyle(PillButtonStyle(kind: .plain, height: 32))
                    .accessibilityLabel(L("\(item.name) 연결 끊기"))
            case .connecting:
                Button(L("취소")) { model.disconnect() }
                    .buttonStyle(PillButtonStyle(kind: .plain, height: 32))
                    .accessibilityLabel(L("\(item.name) 연결 취소"))
            case .failed, .idle:
                // 키 "연결"은 연결 단계·탭 이름(Connection)으로 이미 쓰여서, 버튼(Connect)은 따로 고른다
                Button(L("연결", en: "Connect")) { model.connect(address: item.address) }
                    .buttonStyle(DimmablePillStyle(kind: .primary, height: 32))
                    .disabled(!model.bluetoothPoweredOn)
                    .accessibilityLabel(L("\(item.name) 연결"))
            }
        }
        .padding(.vertical, Space.m)
        .frame(minHeight: 60)
    }

    /// 페어링된 기기가 없을 때 (캔버스 4-3)
    private var emptyState: some View {
        VStack(spacing: Space.m) {
            Image(systemName: "iphone")
                .font(.system(size: 24))
                .foregroundStyle(Color.textSecondary)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color.textSecondary)
                        .background(Circle().fill(Color.segmentBg))
                        .offset(x: 6, y: 3)
                }
                .frame(width: 56, height: 56)
                .background(Circle().fill(Color.segmentBg))
                .accessibilityHidden(true)
            Text(L("아직 페어링한 기기가 없어요")).font(Typo.sectionTitle)
            Text(L("아이폰에서 설정\u{00A0}›\u{00A0}Bluetooth 화면을 열어두고 아래 버튼을 눌러 주세요."))
                .font(Typo.secondary).foregroundStyle(Color.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .frame(maxWidth: 340)
                .fixedSize(horizontal: false, vertical: true)
            Button(L("새 기기 페어링")) { model.openOnboarding(at: .pairing) }
                .buttonStyle(PillButtonStyle())
                .padding(.top, Space.xs)
        }
        .padding(Space.xl)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.settingsCard))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.line, lineWidth: 1))
    }
}

// MARK: - 정보

struct AboutTab: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var model: AppModel
    @ObservedObject var updater: Updater

    private var updateHint: String {
        switch updater.state {
        case .upToDate: return L("최신 버전이에요")
        case let .available(r): return L("새 버전 \(Josa.subject(r.version)) 있어요")
        case .failed(let m): return m
        default:
            guard let last = updater.lastChecked else { return L("새 버전이 있는지 바로 알아봐요") }
            let f = RelativeDateTimeFormatter()
            f.locale = Locale(identifier: Lang.isKorean ? "ko_KR" : "en_US")
            return L("마지막 확인 \(f.localizedString(for: last, relativeTo: Date()))")
        }
    }

    private func checkNow() {
        if case let .available(r) = updater.state {
            model.dialogs.present(.update(version: r.version))
        } else {
            updater.check(userInitiated: true)
        }
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? L("개발판")
        let build = info?["CFBundleVersion"] as? String
        return build.map { "\(short) (\($0))" } ?? short
    }

    var body: some View {
        VStack(spacing: Space.xl) {
            VStack(spacing: Space.s) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 88, height: 88)
                .accessibilityHidden(true)
                Text("EdgeLink").font(Typo.font(20, .bold)).padding(.top, Space.xs)
                Text(L("버전 \(version) · Mac 하나로 아이폰까지")).font(Typo.body).foregroundStyle(Color.textSecondary)
            }
            .padding(.top, Space.xl) // 스크롤 내용 위 여백 24와 합쳐 48 (캔버스 3-1)

            SettingsSection(title: L("업데이트", en: "Updates")) {
                SettingsGroup {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: Space.m) {
                            RowText(title: L("자동으로 업데이트 확인"),
                                    hint: settings.autoUpdateAllowed ? L("하루 한 번 GitHub 릴리스에서 확인해요") : L("회사 정책으로 꺼져 있어요"))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Toggle(L("자동으로 업데이트 확인"), isOn: $settings.autoUpdateCheck)
                                .toggleStyle(SettingsSwitchStyle())
                                .labelsHidden()
                                .disabled(!settings.autoUpdateAllowed)
                                .accessibilityLabel(L("자동으로 업데이트 확인"))
                        }
                        .padding(.vertical, Space.m)
                        .frame(minHeight: 60)
                        RowDivider()
                        HStack(spacing: Space.m) {
                            RowText(title: L("업데이트 확인"), hint: updateHint)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button(updater.state == .checking ? L("확인 중…") : L("지금 확인")) { checkNow() }
                                .buttonStyle(DimmablePillStyle(kind: .plain, height: 32))
                                .disabled(updater.state == .checking)
                        }
                        .padding(.vertical, Space.m)
                        .frame(minHeight: 60)
                    }
                }
            }

            SettingsSection(title: L("후원")) {
                SettingsGroup {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(SupportLinks.all.enumerated()), id: \.offset) { i, link in
                            if i > 0 { RowDivider() }
                            HStack(spacing: Space.m) {
                                RowText(title: link.title, hint: link.hint)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                // 누를 때만 브라우저로 연다. 앱이 이 주소에 따로 접속하지는 않는다.
                                Button(L("후원하기")) {
                                    // 휴대폰에서만 열리는 곳은 QR을 보여 주고, 나머지는 브라우저로
                                    if link.mobileOnly { model.dialogs.present(.supportQR) } else { NSWorkspace.shared.open(link.url) }
                                }
                                    .buttonStyle(DimmablePillStyle(kind: .plain, height: 32))
                                    .accessibilityLabel(L("\(link.title) 후원하기"))
                                    .accessibilityHint(link.mobileOnly ? L("휴대폰으로 스캔할 QR 코드를 보여 줘요") : L("브라우저에서 후원 페이지를 열어요"))
                            }
                            .padding(.vertical, Space.m)
                            .frame(minHeight: 60)
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: Space.xs) {
                Text(L("MIT 라이선스로 배포해요. 글꼴 SUIT는 SIL Open Font License를 따라요."))
                Text(L("iPhone, iPad, Mac, macOS, AssistiveTouch는 Apple Inc.의 상표예요. EdgeLink는 Apple과 관련이 없는 독립 프로젝트예요."))
            }
            .font(Typo.caption)
            .foregroundStyle(Color.textSecondary)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// 후원 링크 (README·.github/FUNDING.yml과 같은 주소)
/// 계좌번호가 드러나는 송금 QR·링크는 넣지 않는다 (공개 저장소).
enum SupportLinks {
    struct Link {
        let title: String
        let hint: String
        let url: URL
        /// 휴대폰 앱에서만 열린다 (Mac 브라우저로 열면 "모바일에서 열어 주세요"만 보임) → QR로 보여 준다
        var mobileOnly = false
    }

    static let kakaoPay = Link(title: L("카카오페이로 후원"), hint: L("휴대폰으로 QR을 스캔해 보내요"),
                               url: URL(string: "https://qr.kakaopay.com/Ej8eYI4W9")!, mobileOnly: true)
    static let buyMeACoffee = Link(title: L("Buy Me a Coffee로 후원"), hint: L("해외 카드로 커피 한 잔 보낼 수 있어요"),
                                   url: URL(string: "https://buymeacoffee.com/ai.creator.zom")!)
    static let all: [Link] = [kakaoPay, buyMeACoffee]
}
