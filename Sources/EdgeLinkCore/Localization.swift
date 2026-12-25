import Foundation

// MARK: - 언어

/// 화면·로그 문구의 언어. macOS 언어 목록에서 한국어가 영어보다 앞에 있으면 한국어, 아니면 영어.
/// 앱이 정한 언어를 블루투스 도우미도 따르게 환경 변수(EDGELINK_LANG)로 넘긴다.
public enum Lang: String, Sendable {
    case ko, en

    public static let environmentKey = "EDGELINK_LANG"

    /// 처음 한 번 정하고 바꾸지 않는다 (macOS도 앱 언어는 다시 켜야 바뀐다)
    public static let current: Lang = resolve(environment: ProcessInfo.processInfo.environment[environmentKey],
                                              preferred: Locale.preferredLanguages)

    public static var isKorean: Bool { current == .ko }

    /// 환경 변수가 있으면 그것, 없으면 macOS 언어 목록에서 ko·en 중 먼저 나오는 것, 둘 다 없으면 영어
    public static func resolve(environment: String?, preferred: [String]) -> Lang {
        if let environment, let lang = Lang(rawValue: environment) { return lang }
        for id in preferred {
            let code = id.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init)?.lowercased()
            if code == "ko" { return .ko }
            if code == "en" { return .en }
        }
        return .en
    }

    /// 도우미 같은 자식 프로세스가 같은 언어를 쓰게 환경 변수에 적는다
    public static func exportToChildProcesses() {
        setenv(environmentKey, current.rawValue, 1)
    }
}

// MARK: - 번역 문구

/// `L("한국어 \(값)")`의 인자. 한국어 원문이 키가 되고, 끼워 넣은 값은 모두 `%@` 자리로 바뀐다.
/// 원문의 `%`는 키에서 `%%`가 된다. 영어 문구는 `%1$@`처럼 순서를 바꿔 쓸 수 있다.
public struct LocalizedText: ExpressibleByStringInterpolation, Sendable {
    public let key: String
    public let arguments: [String]

    public init(stringLiteral value: String) {
        key = value.replacingOccurrences(of: "%", with: "%%")
        arguments = []
    }

    public init(stringInterpolation: StringInterpolation) {
        key = stringInterpolation.key
        arguments = stringInterpolation.arguments
    }

    public struct StringInterpolation: StringInterpolationProtocol, Sendable {
        var key = ""
        var arguments: [String] = []

        public init(literalCapacity: Int, interpolationCount: Int) {
            key.reserveCapacity(literalCapacity + interpolationCount * 2)
        }

        public mutating func appendLiteral(_ literal: String) {
            key += literal.replacingOccurrences(of: "%", with: "%%")
        }

        public mutating func appendInterpolation<T>(_ value: T) {
            key += "%@"
            arguments.append(String(describing: value))
        }
    }
}

/// 화면·로그에 보이는 문구. 한국어 원문을 그대로 쓰고, 영어일 때는 en.lproj/Localizable.strings에서 찾는다.
/// 영어 문구가 없으면 한국어 원문을 보인다 (`L10nCoverageTests`가 빠진 문구를 잡는다).
public func L(_ text: LocalizedText) -> String {
    Localizer.shared.format(key: text.key, arguments: text.arguments)
}

/// 같은 한국어가 자리마다 다른 영어가 될 때 (예: 탭 이름 "연결" = Connection, 버튼 "연결" = Connect).
/// 한국어 화면은 원문 그대로, 영어 화면은 `en`을 그대로 (`en`은 다시 풀지 않아서 값 속 `%`도 안전).
public func L(_ text: LocalizedText, en: String) -> String {
    Localizer.shared.lang == .en ? en : Localizer.apply(text.key, text.arguments)
}

/// 문자열 변수에 담긴 문구를 번역한다. 그 원문은 코드 어딘가에 `LK("…")`로 적어 둬야 시험이 영어 문구를 확인한다.
public func L(dynamic key: String) -> String {
    Localizer.shared.format(key: key.replacingOccurrences(of: "%", with: "%%"), arguments: [])
}

/// 나중에 `L(dynamic:)`로 번역할 원문 표시. 값은 그대로 돌려준다 (내부 식별자로도 쓰는 한국어 문구).
@inline(__always)
public func LK(_ key: String) -> String { key }

public final class Localizer: @unchecked Sendable {
    public static let shared = Localizer(lang: Lang.current, table: Localizer.loadEnglishTable())

    public let lang: Lang
    private let table: [String: String]

    public init(lang: Lang, table: [String: String]) {
        self.lang = lang
        self.table = table
    }

    public func format(key: String, arguments: [String]) -> String {
        let pattern = lang == .en ? (table[key] ?? key) : key
        return Localizer.apply(pattern, arguments)
    }

    /// `%@`·`%1$@`·`%%`만 쓴다. String(format:)과 달리 인자가 모자라도 죽지 않는다.
    public static func apply(_ pattern: String, _ arguments: [String]) -> String {
        var out = ""
        out.reserveCapacity(pattern.count + arguments.reduce(0) { $0 + $1.count })
        var next = 0
        var i = pattern.startIndex
        while i < pattern.endIndex {
            let c = pattern[i]
            guard c == "%" else { out.append(c); i = pattern.index(after: i); continue }
            let rest = pattern[pattern.index(after: i)...]
            if rest.hasPrefix("%") {
                out.append("%"); i = pattern.index(i, offsetBy: 2); continue
            }
            if rest.hasPrefix("@") {
                if next < arguments.count { out += arguments[next] }
                next += 1
                i = pattern.index(i, offsetBy: 2); continue
            }
            // %1$@ 꼴
            let digits = rest.prefix(while: { $0.isNumber })
            if !digits.isEmpty, let n = Int(digits) {
                let after = rest[digits.endIndex...]
                if after.hasPrefix("$@") {
                    if n >= 1, n <= arguments.count { out += arguments[n - 1] }
                    i = pattern.index(digits.endIndex, offsetBy: 2); continue
                }
            }
            out.append(c)
            i = pattern.index(after: i)
        }
        return out
    }

    /// 앱 번들의 en.lproj/Localizable.strings. 블루투스 도우미(Contents/MacOS/edgelink-hid)도 앱 번들에서 찾는다.
    public static func loadEnglishTable() -> [String: String] {
        var candidates: [URL] = []
        if let url = Bundle.main.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: "en") {
            candidates.append(url)
        }
        if let exe = Bundle.main.executableURL?.resolvingSymlinksInPath() {
            // Contents/MacOS/<실행 파일> → Contents/Resources/en.lproj
            candidates.append(exe.deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("Resources/en.lproj/Localizable.strings"))
        }
        for url in candidates {
            if let data = try? Data(contentsOf: url), let table = parse(data) { return table }
        }
        return [:]
    }

    public static func parse(_ data: Data) -> [String: String]? {
        (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: String]
    }
}

// MARK: - 실패 문구 분류

/// 연결 실패 문구가 어느 단계에서 났는지. 문구가 한국어든 영어든 같은 답을 낸다.
public enum FailureText {
    public static func mentionsChannel(_ m: String) -> Bool {
        m.contains("채널") || m.range(of: "channel", options: .caseInsensitive) != nil  // l10n:ignore
    }
    public static func mentionsPairing(_ m: String) -> Bool {
        m.contains("페어링") || m.range(of: "pair", options: .caseInsensitive) != nil  // l10n:ignore
    }
    public static func mentionsDevice(_ m: String) -> Bool {
        m.contains("기기 연결") || m.contains("기기 없음")  // l10n:ignore
            || m.range(of: "device connection", options: .caseInsensitive) != nil
            || m.range(of: "no device", options: .caseInsensitive) != nil
    }
    public static func mentionsTimeout(_ m: String) -> Bool {
        m.contains("시간") || m.range(of: "timeout", options: .caseInsensitive) != nil  // l10n:ignore
            || m.range(of: "timed out", options: .caseInsensitive) != nil
    }
}
