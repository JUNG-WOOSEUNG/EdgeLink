@testable import EdgeLinkCore
import Foundation
import Testing

/// 가짜 도우미: 받은 명령을 모아 두고, ping·flush에는 바로 답한다.
private final class FakeLink: HelperLink {
    let pid: Int32
    let handlers: HelperLinkHandlers
    private let lock = NSLock()
    private var _sent: [HelperCommand] = []
    private(set) var terminated = false
    private(set) var closed = false

    init(pid: Int32, handlers: HelperLinkHandlers) {
        self.pid = pid
        self.handlers = handlers
    }

    var sent: [HelperCommand] { lock.lock(); defer { lock.unlock() }; return _sent }

    func send(_ frame: [UInt8]) -> Bool {
        var d = HelperFrameDecoder()
        guard let cmd = d.append(frame).first.flatMap(HelperCommand.decode) else { return false }
        lock.lock(); _sent.append(cmd); lock.unlock()
        switch cmd {
        case .ping(let s): handlers.onEvent(.pong(s))
        case .flush(let s): handlers.onEvent(.flushed(s, ok: true))
        default: break
        }
        return true
    }

    func close() { closed = true }
    func terminate() { terminated = true; handlers.onExit(15) }
    func waitForExit(timeout: TimeInterval) -> Bool { true }

    /// 도우미가 보낸 것처럼
    func emit(_ ev: HelperEvent) { handlers.onEvent(ev) }
    func exit(_ status: Int32) { handlers.onExit(status) }
}

private final class Recorder: HIDHelperClientDelegate {
    private let lock = NSLock()
    private var _states: [BluetoothHID.State] = []
    private var _stalls = 0
    private var _rejected: [String] = []
    var states: [BluetoothHID.State] { lock.lock(); defer { lock.unlock() }; return _states }
    var stalls: Int { lock.lock(); defer { lock.unlock() }; return _stalls }
    var rejected: [String] { lock.lock(); defer { lock.unlock() }; return _rejected }

    func hid(_ hid: HIDHelperClient, didChange state: BluetoothHID.State) { lock.lock(); _states.append(state); lock.unlock() }
    func hidTransportStalled(_ hid: HIDHelperClient) { lock.lock(); _stalls += 1; lock.unlock() }
    func hid(_ hid: HIDHelperClient, didRejectIncoming address: String, name: String) {
        lock.lock(); _rejected.append(address); lock.unlock()
    }
}

/// 가짜 도우미를 띄우는 시험대
private final class Bench {
    let queue = DispatchQueue(label: "test.hid.client")
    let client: HIDHelperClient
    let recorder = Recorder()
    private let lock = NSLock()
    private var _links: [FakeLink] = []
    var links: [FakeLink] { lock.lock(); defer { lock.unlock() }; return _links }

    init(timing: HIDHelperClient.Timing = Bench.fastTiming()) {
        var made: (HelperLinkHandlers) -> HelperLink = { _ in fatalError() }
        let client = HIDHelperClient(launcher: { made($0) }, queue: queue, timing: timing)
        self.client = client
        made = { [unowned self] handlers in
            let l = FakeLink(pid: Int32(100 + self.links.count), handlers: handlers)
            self.lock.lock(); self._links.append(l); self.lock.unlock()
            return l
        }
        client.bluetoothPoweredOn = { true }
        client.delegate = recorder
    }

    static func fastTiming() -> HIDHelperClient.Timing {
        var t = HIDHelperClient.Timing()
        t.heartbeatTimeout = 60
        t.silentStall = 60
        t.watchInterval = 0.02
        t.freshRestartDelay = 0.05
        t.restart = HelperRestartPolicy(delays: [0.05])
        t.reconnectDelays = [0.1]
        t.freshRestartMinInterval = 0.2
        t.pauseAfterUnreachable = 100   // 간격·새 도우미 시험용. 멈춤은 따로 시험한다
        return t
    }

    /// 모든 도우미에 보낸 연결 명령 수
    var connectCount: Int {
        links.reduce(0) { n, l in n + l.sent.filter { if case .connect = $0 { return true } else { return false } }.count }
    }

    /// 지금 도우미가 연결 실패를 알린 것처럼 (기본: 아이폰이 근처에 없어 시간 초과)
    func failAttempt(stage: String = "기기 연결", code: IOReturn = kIOReturnTimeout) {
        links.last?.emit(.state(.disconnected(.openFailed(stage: stage, code: code))))
    }

    var paused: Bool { onQueue { client.reconnectPaused } }
    var nextReconnectAt: Date? { onQueue { client.nextReconnectAt } }

    func onQueue<T>(_ work: () throws -> T) rethrows -> T { try queue.sync(execute: work) }
    var state: BluetoothHID.State { onQueue { client.state } }

    /// 조건이 맞을 때까지 기다린다 (큐의 남은 일도 처리되게)
    func wait(_ timeout: TimeInterval = 3, _ cond: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            queue.sync {}
            if cond() { return true }
            usleep(10_000)
        }
        return cond()
    }
}

@Suite("도우미 대리 객체")
struct HIDHelperClientTests {
    private let address = "00-11-22-33-44-55"

    @Test func launchesLazilyAndReplaysSettings() throws {
        let b = Bench()
        b.onQueue {
            b.client.autoReconnect = true
            b.client.defaultAddress = address
            b.client.acceptPolicy = .init(address: address, acceptAll: false)
            b.client.sendEmptyReports()   // 도우미가 없으면 버린다 (띄우지 않음)
        }
        #expect(b.links.isEmpty)
        try b.onQueue { try b.client.publishServiceRecord(name: "EdgeLink") }
        b.onQueue { b.client.listen() }
        #expect(b.links.count == 1)
        let sent = b.links[0].sent
        #expect(Array(sent.prefix(5)) == [
            .setAutoReconnect(false), .setKeepAlive(false), .setDefaultAddress(address),
            .setAcceptPolicy(address: address, acceptAll: false), .publish(name: "EdgeLink"),
        ])
        #expect(sent.contains(.listen))
    }

    @Test func reportsGoStraightThroughInOrder() {
        let b = Bench()
        b.onQueue { b.client.startHelper() }
        DispatchQueue.global().sync {   // 메인이 아닌 스레드에서 보내도 된다
            b.client.move(dx: 5, dy: -5)
            b.client.setButtons(1)
            b.client.send(KeyboardReport(keys: [0x04]))
            b.client.click(button: 4, hold: 0.1)
            b.client.send([KeyboardReport(modifiers: 1)], gap: 0.02)
        }
        let reports = b.links[0].sent.filter {
            switch $0 { case .move, .buttons, .keyboard, .click, .keyboardSequence: return true; default: return false }
        }
        #expect(reports == [.move(dx: 5, dy: -5), .buttons(1), .keyboard(KeyboardReport(keys: [0x04])),
                            .click(button: 4, holdMs: 100), .keyboardSequence([KeyboardReport(modifiers: 1)], gapMs: 20)])
        #expect(b.client.flushWrites())
    }

    @Test func helperExitReportsLossAndReconnects() throws {
        let b = Bench()
        b.onQueue { b.client.autoReconnect = true }
        try b.onQueue { try b.client.connect(address: address) }
        b.links[0].emit(.state(.connected(address: address)))
        #expect(b.wait { b.state == .connected(address: address) })

        b.links[0].exit(9)   // kill -9 된 것처럼
        #expect(b.wait { b.recorder.states.contains(.disconnected(.helperLost)) })
        #expect(b.wait { b.links.count == 2 })
        // 새 도우미에 설정을 다시 보내고 기본 기기에 다시 연결한다
        let sent = b.links[1].sent
        // 자동 재연결은 앱이 맡으므로 도우미 것은 늘 끈다
        #expect(sent.first == .setAutoReconnect(false))
        // 연결된 채로 잃었으니 바로 다시 연결한다
        #expect(sent.last == .connect(address: address))
        #expect(b.state == .connecting(address: address))
    }

    @Test func noReconnectAfterUserDisconnect() throws {
        let b = Bench()
        b.onQueue { b.client.autoReconnect = true; b.client.defaultAddress = address }
        try b.onQueue { try b.client.connect(address: address) }
        b.links[0].emit(.state(.connected(address: address)))
        b.onQueue { b.client.disconnect() }
        b.links[0].emit(.state(.disconnected(.user)))
        #expect(b.wait { b.state == .disconnected(.user) })
        b.links[0].exit(1)
        #expect(b.wait { b.links.count == 2 })
        #expect(!b.links[1].sent.contains { if case .connect = $0 { return true } else { return false } })
        // 재연결 간격이 지나도 기본 기기로 다시 부르지 않는다
        usleep(300_000)
        #expect(b.connectCount == 1)
        #expect(b.nextReconnectAt == nil)
        // 끊긴 상태였으니 helperLost로 바꾸지 않는다
        #expect(!b.recorder.states.contains(.disconnected(.helperLost)))
    }

    @Test func eventsFromOldHelperAreIgnored() throws {
        let b = Bench()
        b.onQueue { b.client.startHelper() }
        let old = b.links[0]
        old.exit(9)
        #expect(b.wait { b.links.count == 2 })
        old.emit(.state(.connected(address: address)))
        b.links[1].emit(.state(.connecting(address: address)))
        #expect(b.wait { b.state == .connecting(address: address) })
        #expect(!b.recorder.states.contains(.connected(address: address)))
    }

    @Test func unresponsiveHelperIsKilledAndRelaunched() {
        var t = Bench.fastTiming()
        t.heartbeatTimeout = 0.3
        let b = Bench(timing: t)
        b.onQueue { b.client.startHelper() }
        // 하트비트를 보내는 동안엔 그대로
        for _ in 0..<5 { b.links[0].emit(.heartbeat); usleep(100_000) }
        #expect(b.links.count == 1)
        // 끊기면 죽이고 새로 띄운다
        #expect(b.wait { b.links.count == 2 })
        #expect(b.links[0].terminated)
    }

    @Test func silentHelperWhileConnectedAsksToReturnToMac() throws {
        var t = Bench.fastTiming()
        t.silentStall = 0.15
        let b = Bench(timing: t)
        try b.onQueue { try b.client.connect(address: address) }
        b.links[0].emit(.state(.connected(address: address)))
        #expect(b.wait { b.recorder.stalls == 1 })
        usleep(200_000)
        #expect(b.recorder.stalls == 1)   // 한 번만
        #expect(b.links.count == 1)       // 도우미는 아직 그대로
    }

    @Test func freshRestartIsRateLimitedAndReconnects() throws {
        let b = Bench()
        b.onQueue {
            b.client.autoReconnect = false   // 꺼져 있어도 거절 때문에 새로 띄운 것은 다시 연결한다
            b.client.defaultAddress = address
        }
        try b.onQueue { try b.client.connect(address: address) }
        b.links[0].emit(.state(.disconnected(.openFailed(stage: "제어 채널(0x11)", code: -536870212))))
        b.links[0].emit(.needsFreshProcess)
        #expect(b.wait { b.links.count == 2 })
        #expect(b.links[0].terminated)
        #expect(b.links[1].sent.last == .connect(address: address))
        // 30초 안에 또 오면 그대로 둔다
        b.links[1].emit(.needsFreshProcess)
        usleep(200_000)
        #expect(b.links.count == 2)
    }

    @Test func reconnectAfterFailureUsesFreshHelper() throws {
        let b = Bench()
        b.onQueue { b.client.defaultAddress = address }
        try b.onQueue { try b.client.connect(address: address) }
        b.links[0].emit(.state(.disconnected(.openFailed(stage: "기기 연결", code: -536870186))))
        #expect(b.wait { b.state != .connecting(address: address) })
        // 실패한 뒤 직접 다시 연결: 지금 도우미는 끝내고 새 도우미로 연결
        try b.onQueue { try b.client.connect(address: address) }
        #expect(b.wait { b.links.count == 2 })
        #expect(b.links[0].terminated)
        #expect(b.links[1].sent.last == .connect(address: address))
        // 연결되면 셈을 비워서, 그 뒤 직접 연결은 같은 도우미로
        b.links[1].emit(.state(.connected(address: address)))
        #expect(b.wait { b.state == .connected(address: address) })
        try b.onQueue { try b.client.connect(address: address) }
        usleep(150_000)
        #expect(b.links.count == 2)
    }

    @Test func twoAutomaticFailuresUseFreshHelperAfterTheDelay() throws {
        let b = Bench()
        b.onQueue { b.client.autoReconnect = true; b.client.defaultAddress = address }
        try b.onQueue { try b.client.connect(address: address) }
        b.failAttempt()
        // 바로 다시 부르지 않고 간격을 기다린 뒤 같은 도우미로
        usleep(30_000)
        #expect(b.connectCount == 1)
        #expect(b.wait { b.connectCount == 2 })
        #expect(b.links.count == 1)
        // 두 번째 실패 뒤엔 바로 새로 띄우지 않고, 간격이 지난 다음 시도를 새 도우미로
        b.failAttempt()
        usleep(30_000)
        #expect(b.links.count == 1)
        #expect(b.wait { b.links.count == 2 })
        #expect(b.links[0].terminated)
        #expect(b.wait { b.links[1].sent.last == .connect(address: address) })
    }

    /// 실사용 제보: 아이폰을 두고 나간 동안 도우미를 새로 띄울 때마다 간격이 15초로 돌아가 끝없이 불렀다
    @Test func backoffKeepsGrowingAcrossFreshHelpers() throws {
        var t = Bench.fastTiming()
        t.reconnectDelays = [0.05, 0.05, 0.15, 0.3]
        t.freshRestartMinInterval = 0
        t.pauseAfterUnreachable = 100
        let b = Bench(timing: t)
        b.onQueue { b.client.autoReconnect = true; b.client.defaultAddress = address }
        try b.onQueue { try b.client.connect(address: address) }
        var times: [Date] = [Date()]
        for n in 2...6 {
            b.failAttempt()
            #expect(b.wait { b.connectCount == n && b.links.last?.sent.last == .connect(address: address) })
            times.append(Date())
        }
        let gaps = zip(times.dropFirst(), times).map { $0.timeIntervalSince($1) }
        // 새 도우미(2·4번째 실패 뒤)를 거쳐도 0.05 → 0.05 → 0.15 → 0.3 → 0.3으로 이어진다
        #expect(b.links.count >= 3)
        #expect(gaps[2] >= 0.14)
        #expect(gaps[3] >= 0.29)
        #expect(gaps[4] >= 0.29)
    }

    @Test func unreachableIPhonePausesAutoReconnect() throws {
        var t = Bench.fastTiming()
        t.reconnectDelays = [0.05]
        t.pauseAfterUnreachable = 3
        let b = Bench(timing: t)
        b.onQueue { b.client.autoReconnect = true; b.client.defaultAddress = address }
        try b.onQueue { try b.client.connect(address: address) }
        b.failAttempt()
        #expect(b.wait { b.connectCount == 2 })
        b.failAttempt()
        #expect(b.wait { b.connectCount == 3 })
        b.failAttempt()   // 3번 연달아 응답 없음 → 멈춤
        #expect(b.wait { b.paused })
        #expect(b.nextReconnectAt == nil)
        usleep(400_000)
        #expect(b.connectCount == 3)
        // 직접 연결하면 다시 시작
        try b.onQueue { try b.client.connect(address: address) }
        #expect(!b.paused)
        #expect(b.wait { b.connectCount == 4 })
        b.failAttempt()
        #expect(b.wait { b.connectCount == 5 })   // 셈을 비웠으니 다시 자동으로
    }

    @Test func connectionFromIPhoneEndsPause() throws {
        var t = Bench.fastTiming()
        t.reconnectDelays = [0.05]
        t.pauseAfterUnreachable = 1
        let b = Bench(timing: t)
        b.onQueue { b.client.autoReconnect = true; b.client.defaultAddress = address }
        try b.onQueue { try b.client.connect(address: address) }
        b.failAttempt()
        #expect(b.wait { b.paused })
        // 아이폰이 연결해 옴
        b.links.last?.emit(.state(.connected(address: address)))
        #expect(b.wait { b.state == .connected(address: address) })
        #expect(!b.paused)
        // 다시 끊기면 자동 재연결이 다시 돈다
        b.links.last?.emit(.state(.disconnected(.channelClosed)))
        #expect(b.wait { b.connectCount == 2 })
    }

    @Test func channelRefusalsDoNotPause() throws {
        var t = Bench.fastTiming()
        t.reconnectDelays = [0.05]
        t.pauseAfterUnreachable = 2
        let b = Bench(timing: t)
        b.onQueue { b.client.autoReconnect = true; b.client.defaultAddress = address }
        try b.onQueue { try b.client.connect(address: address) }
        // 채널 단계 실패는 아이폰이 근처에 있다는 뜻이라 멈추지 않는다
        for n in 2...4 {
            b.failAttempt(stage: "제어 채널(0x11)", code: kIOReturnTimeout)
            #expect(b.wait { b.connectCount == n && b.links.last?.sent.last == .connect(address: address) })
        }
        #expect(!b.paused)
        // 응답 없음 사이에 채널 실패가 끼면 연달아로 세지 않는다
        b.failAttempt()
        #expect(b.wait { b.connectCount == 5 && b.links.last?.sent.last == .connect(address: address) })
        b.failAttempt(stage: "인터럽트 채널(0x13)", code: kIOReturnError)
        #expect(b.wait { b.connectCount == 6 && b.links.last?.sent.last == .connect(address: address) })
        b.failAttempt()
        #expect(b.wait { b.connectCount == 7 && b.links.last?.sent.last == .connect(address: address) })
        #expect(!b.paused)
    }

    @Test func helperLostWhileConnectingWaitsForTheDelay() throws {
        var t = Bench.fastTiming()
        t.reconnectDelays = [0.3]
        let b = Bench(timing: t)
        b.onQueue { b.client.autoReconnect = true; b.client.defaultAddress = address }
        try b.onQueue { try b.client.connect(address: address) }
        #expect(b.state == .connecting(address: address))
        b.links[0].exit(9)   // 아이폰을 부르는 중에 도우미가 끝남
        #expect(b.wait { b.links.count == 2 })
        // 새 도우미가 바로 부르지 않는다
        usleep(150_000)
        #expect(b.connectCount == 1)
        #expect(b.nextReconnectAt != nil)
        #expect(b.wait { b.connectCount == 2 })
    }

    @Test func turningOffAutoReconnectCancelsTheSchedule() throws {
        let b = Bench()
        b.onQueue { b.client.autoReconnect = true; b.client.defaultAddress = address }
        try b.onQueue { try b.client.connect(address: address) }
        b.failAttempt()
        #expect(b.wait { b.nextReconnectAt != nil })
        b.onQueue { b.client.autoReconnect = false }
        #expect(b.nextReconnectAt == nil)
        usleep(300_000)
        #expect(b.connectCount == 1)
        // 도우미 쪽 자동 재연결은 켜라고 보낸 적이 없다
        #expect(!b.links.flatMap(\.sent).contains(.setAutoReconnect(true)))
    }

    /// 끊기 직전에 도우미가 보낸 실패 소식이 늦게 와도 다시 붙지 않는다 (코드 검토에서 찾은 경쟁)
    @Test func lateFailureAfterUserDisconnectDoesNotReconnect() throws {
        let b = Bench()
        b.onQueue { b.client.autoReconnect = true; b.client.defaultAddress = address }
        try b.onQueue { try b.client.connect(address: address) }
        b.onQueue { b.client.disconnect() }
        b.failAttempt()
        b.links[0].emit(.state(.disconnected(.channelClosed)))
        #expect(b.wait { b.state == .disconnected(.channelClosed) })
        #expect(b.nextReconnectAt == nil)
        usleep(300_000)
        #expect(b.connectCount == 1)
        // 다시 직접 연결하면 자동 재연결도 다시 돈다
        try b.onQueue { try b.client.connect(address: address) }
        #expect(b.wait { b.connectCount == 2 })
        b.failAttempt()
        #expect(b.wait { b.connectCount == 3 })
    }

    /// 멈춘 상태에서 앱이 알아서 하는 연결(잠 깨기 등)은 한 번만 불러 보고 다시 멈춘다
    @Test func automaticConnectWhilePausedTriesOnlyOnce() throws {
        var t = Bench.fastTiming()
        t.reconnectDelays = [0.05]
        t.pauseAfterUnreachable = 3
        let b = Bench(timing: t)
        b.onQueue { b.client.autoReconnect = true; b.client.defaultAddress = address }
        try b.onQueue { try b.client.connect(address: address) }
        for n in 2...3 { b.failAttempt(); #expect(b.wait { b.connectCount == n }) }
        b.failAttempt()
        #expect(b.wait { b.paused })
        // 잠 깨기: 한 번 부름
        try b.onQueue { try b.client.connect(address: address, automatic: true) }
        #expect(b.wait { b.connectCount == 4 })
        #expect(!b.paused)
        b.failAttempt()
        #expect(b.wait { b.paused })   // 바로 다시 멈춤
        usleep(300_000)
        #expect(b.connectCount == 4)
        // 직접 연결하면 셈을 비우고 평소처럼 자동 재연결
        try b.onQueue { try b.client.connect(address: address) }
        #expect(b.wait { b.connectCount == 5 && b.links.last?.sent.last == .connect(address: address) })
        b.failAttempt()
        #expect(b.wait { b.connectCount == 6 })
        #expect(!b.paused)
    }

    /// 기본값: 아이폰이 응답하지 않으면 한 번만 부르고 멈춘다
    @Test func byDefaultStopsAfterOneUnreachableAttempt() throws {
        var t = Bench.fastTiming()
        t.pauseAfterUnreachable = HIDHelperClient.Timing().pauseAfterUnreachable
        #expect(t.pauseAfterUnreachable == 1)
        let b = Bench(timing: t)
        b.onQueue { b.client.autoReconnect = true; b.client.defaultAddress = address }
        try b.onQueue { try b.client.connect(address: address, automatic: true) }
        b.failAttempt()
        #expect(b.wait { b.paused })
        #expect(b.nextReconnectAt == nil)
        usleep(300_000)
        #expect(b.connectCount == 1)
        // 연결됐다가 끊기면(아이폰을 들고 나감) 간격 뒤 한 번만 부르고 멈춘다
        try b.onQueue { try b.client.connect(address: address) }
        // 실패한 뒤라 새 도우미로 연결한다
        #expect(b.wait { b.links.count == 2 && b.links[1].sent.last == .connect(address: address) })
        b.links[1].emit(.state(.connected(address: address)))
        #expect(b.wait { b.state == .connected(address: address) })
        b.links[1].emit(.state(.disconnected(.channelClosed)))
        #expect(b.wait { b.connectCount == 3 })
        b.failAttempt()
        #expect(b.wait { b.paused })
        usleep(300_000)
        #expect(b.connectCount == 3)
    }

    @Test func classifiesUnreachableFailures() {
        #expect(HIDHelperClient.isUnreachable(stage: "기기 연결", code: kIOReturnTimeout))
        #expect(HIDHelperClient.isUnreachable(stage: "연결", code: kIOReturnTimeout))
        #expect(HIDHelperClient.isUnreachable(stage: "기기 연결", code: kIOReturnNoDevice))
        #expect(!HIDHelperClient.isUnreachable(stage: "제어 채널(0x11)", code: kIOReturnTimeout))
        #expect(!HIDHelperClient.isUnreachable(stage: "기기 연결", code: kIOReturnError))
        #expect(UInt32(bitPattern: kIOReturnTimeout) == 0xE00002D6)   // 제보 로그의 코드
    }

    @Test func forwardsRejectedIncomingAndFailures() throws {
        let b = Bench()
        try b.onQueue { try b.client.connect(address: address) }
        b.links[0].emit(.incomingRejected(address: "00-11-22-33-44-66", name: "지민의 iPhone"))
        #expect(b.wait { b.recorder.rejected == ["00-11-22-33-44-66"] })
        b.links[0].emit(.failure("Mac 블루투스가 꺼져 있어요"))
        #expect(b.wait { b.state == .idle })   // "연결 중"에 머물지 않는다
    }

    @Test func rejectsBadInputWithoutLaunching() {
        let b = Bench()
        #expect(throws: BluetoothHID.HIDError.self) { try b.onQueue { try b.client.connect(address: "아이폰") } }
        b.client.bluetoothPoweredOn = { false }
        #expect(throws: BluetoothHID.HIDError.self) { try b.onQueue { try b.client.connect(address: address) } }
        #expect(b.links.isEmpty)
        #expect(!b.client.flushWrites(timeout: 0.05))
        #expect(b.client.takeMotionDiagnostics(timeout: 0.05) == nil)
    }

    @Test func restartPolicyBacksOffAndResetsWhenStable() {
        var p = HelperRestartPolicy()
        let t0 = Date()
        p.noteLaunched(at: t0)
        #expect([p.nextDelay(now: t0), p.nextDelay(now: t0), p.nextDelay(now: t0)] == [0.5, 2, 5])
        #expect([p.nextDelay(now: t0), p.nextDelay(now: t0), p.nextDelay(now: t0)] == [15, 30, 30])
        // 1분 넘게 잘 돌았으면 처음부터
        #expect(p.nextDelay(now: t0.addingTimeInterval(61)) == 0.5)
    }

    @Test func validatesAddresses() {
        #expect(HIDHelperClient.isValidAddress("00-11-22-33-44-55"))
        #expect(HIDHelperClient.isValidAddress("aa:bb:cc:dd:ee:ff"))
        #expect(!HIDHelperClient.isValidAddress("00-11-22-33-44"))
        #expect(!HIDHelperClient.isValidAddress(""))
    }
}

/// 실제 edgelink-hid를 띄워 블루투스 없이 주고받기만 확인한다 (SDP·연결은 하지 않음)
@Suite("도우미 프로세스", .serialized)
struct HelperProcessTests {
    static var helperURL: URL? {
        // 테스트 번들 옆, 없으면 패키지의 .build/debug (swift test가 실행 파일도 같이 만든다)
        var dirs = Bundle.allBundles.map { $0.bundleURL }.filter { $0.pathExtension == "xctest" }
            .map { $0.deletingLastPathComponent() }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        dirs.append(root.appendingPathComponent(".build/debug"))
        for d in dirs {
            let u = d.appendingPathComponent("edgelink-hid")
            if FileManager.default.isExecutableFile(atPath: u.path) { return u }
        }
        return nil
    }

    @Test(.enabled(if: helperURL != nil, "swift build로 edgelink-hid를 먼저 만들어야 해요"))
    func pingFlushKillAndRelaunch() throws {
        let queue = DispatchQueue(label: "test.hid.process")
        var t = HIDHelperClient.Timing()
        t.restart = HelperRestartPolicy(delays: [0.1])
        let client = HIDHelperClient(launcher: HIDHelperClient.processLauncher(executable: Self.helperURL), queue: queue, timing: t)
        queue.sync { client.startHelper() }
        let pid1 = try #require(client.helperPID)
        // 도우미 메인 스레드가 답한다 (상태 질의)
        #expect(client.ping(timeout: 3))
        // 연결이 없어도 쓰기 큐 확인과 진단은 답한다
        client.move(dx: 1, dy: 1)
        #expect(client.flushWrites(timeout: 2))
        #expect(client.takeMotionDiagnostics(timeout: 2) != nil)

        // 강제 종료하면 다시 띄운다
        kill(pid1, SIGKILL)
        let end = Date().addingTimeInterval(5)
        var pid2: Int32?
        while Date() < end {
            if let p = queue.sync(execute: { client.helperPID }), p != pid1 { pid2 = p; break }
            usleep(20_000)
        }
        let newPID = try #require(pid2)
        #expect(queue.sync { client.launchCount } == 2)
        #expect(client.ping(timeout: 3))

        // 끝낼 때 도우미도 끝난다
        queue.sync { client.shutdown(timeout: 2) }
        #expect(kill(newPID, 0) != 0)
    }

    @Test(.enabled(if: helperURL != nil, "swift build로 edgelink-hid를 먼저 만들어야 해요"))
    func helperExitsWhenAppSideCloses() throws {
        // 앱이 죽은 것처럼 stdin만 닫아도 도우미는 스스로 끝난다
        let exited = DispatchSemaphore(value: 0)
        let link = try ProcessHelperLink(executable: try #require(Self.helperURL),
                                         handlers: HelperLinkHandlers(onEvent: { _ in }, onExit: { _ in exited.signal() }))
        #expect(link.send(HelperProtocol.frame(HelperCommand.ping(1).encode())))
        link.close()
        #expect(exited.wait(timeout: .now() + 4) == .success)
    }
}
