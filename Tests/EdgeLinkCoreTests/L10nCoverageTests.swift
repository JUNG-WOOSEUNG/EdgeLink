import Foundation
import Testing
@testable import EdgeLinkCore

/// 화면·로그 문구가 모두 `L("…")`로 감싸져 있고, 영어 문구(Resources/en.lproj/Localizable.strings)가 빠짐없이 있는지 본다.
/// 한국어 문자열을 일부러 번역하지 않을 때는 그 줄 끝에 `// l10n:ignore`를 단다 (내부 식별자 비교 등).
@Suite struct L10nCoverageTests {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    /// 사용자에게 보이는 코드. bthid는 1단계 검증용 개발 도구라 뺀다.
    static let sourceDirs = ["Sources/EdgeLink", "Sources/EdgeLinkCore", "Sources/edgelink-hid"]
    static let tableURL = root.appendingPathComponent("Resources/en.lproj/Localizable.strings")

    static func scanAll() throws -> SwiftLiteralScanner.Result {
        var result = SwiftLiteralScanner.Result()
        for dir in sourceDirs {
            let url = root.appendingPathComponent(dir)
            let files = try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "swift" }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
            for f in files {
                let text = try String(contentsOf: f, encoding: .utf8)
                SwiftLiteralScanner.scan(text, file: "\(dir)/\(f.lastPathComponent)", into: &result)
            }
        }
        return result
    }

    static func table() throws -> [String: String] {
        let data = try Data(contentsOf: tableURL)
        return try #require(Localizer.parse(data), "Localizable.strings를 읽지 못했어요")
    }

    @Test func everyKoreanLiteralIsLocalized() throws {
        let r = try Self.scanAll()
        // L10N_DUMP=<폴더>: 감싸지 않은 문자열(bare.txt)과 영어가 빠진 키(missing.strings)를 전부 적는다
        if let dir = ProcessInfo.processInfo.environment["L10N_DUMP"] {
            let table = (try? Self.table()) ?? [:]
            try r.bare.joined(separator: "\n").write(toFile: dir + "/bare.txt", atomically: true, encoding: .utf8)
            let missing = r.keys.keys.filter { $0.containsHangul && table[$0] == nil }.sorted { r.keys[$0]! < r.keys[$1]! }
            try missing.map { "/* \(r.keys[$0]!) */\n\"\(Self.escape($0))\" = \"\";" }.joined(separator: "\n").write(toFile: dir + "/missing.strings", atomically: true, encoding: .utf8)
        }
        #expect(r.problems.isEmpty, Comment(rawValue: "\n" + r.problems.prefix(80).joined(separator: "\n") + (r.problems.count > 80 ? "\n… 외 \(r.problems.count - 80)개" : "")))
        #expect(r.bare.isEmpty, Comment(rawValue: "L()로 감싸지 않은 한국어 \(r.bare.count)개:\n" + r.bare.prefix(80).joined(separator: "\n") + (r.bare.count > 80 ? "\n… 외 \(r.bare.count - 80)개" : "")))
    }

    @Test func everyKeyHasEnglish() throws {
        let r = try Self.scanAll()
        let table = try Self.table()
        let missing = r.keys.keys.filter { $0.containsHangul && table[$0] == nil }.sorted()
        #expect(missing.isEmpty, Comment(rawValue: "영어 문구가 없는 키 \(missing.count)개:\n" + missing.prefix(60).map { "\"\(Self.escape($0))\" = \"\";  // \(r.keys[$0]!)" }.joined(separator: "\n")))
    }

    @Test func englishHasNoUnusedOrBrokenEntries() throws {
        let r = try Self.scanAll()
        let table = try Self.table()
        let unused = table.keys.filter { r.keys[$0] == nil }.sorted()
        #expect(unused.isEmpty, Comment(rawValue: "코드에 없는 키 \(unused.count)개:\n" + unused.prefix(40).joined(separator: "\n")))
        for (key, value) in table.sorted(by: { $0.key < $1.key }) {
            #expect(!value.containsHangul, "영어 문구에 한글: \(key) = \(value)")
            #expect(!value.isEmpty, "영어 문구가 비었어요: \(key)")
            let want = Placeholders.count(inKey: key)
            let got = Placeholders.references(in: value)
            #expect(got == (want == 0 ? [] : Set(1...want)),
                    "자리 표시가 안 맞아요 (원문 \(want)개, 영어 \(got.sorted())): \(key) = \(value)")
        }
    }

    // MARK: 번역 함수

    @Test func resolvesLanguage() {
        #expect(Lang.resolve(environment: nil, preferred: ["ko-KR", "en-US"]) == .ko)
        #expect(Lang.resolve(environment: nil, preferred: ["en-US", "ko-KR"]) == .en)
        #expect(Lang.resolve(environment: nil, preferred: ["ja-JP", "ko-KR"]) == .ko)
        #expect(Lang.resolve(environment: nil, preferred: ["ja-JP", "fr-FR"]) == .en)
        #expect(Lang.resolve(environment: nil, preferred: []) == .en)
        #expect(Lang.resolve(environment: "ko", preferred: ["en-US"]) == .ko)
        #expect(Lang.resolve(environment: "xx", preferred: ["ko"]) == .ko)
    }

    @Test func formatsKeysAndTranslations() {
        let n = 3, name = "지민"
        let t: LocalizedText = "\(name)에게 \(n)번 · 100%"
        #expect(t.key == "%@에게 %@번 · 100%%")
        #expect(t.arguments == ["지민", "3"])
        let ko = Localizer(lang: .ko, table: ["%@에게 %@번 · 100%%": "%2$@ times to %1$@ · 100%%"])
        #expect(ko.format(key: t.key, arguments: t.arguments) == "지민에게 3번 · 100%")
        let en = Localizer(lang: .en, table: ["%@에게 %@번 · 100%%": "%2$@ times to %1$@ · 100%%"])
        #expect(en.format(key: t.key, arguments: t.arguments) == "3 times to 지민 · 100%")
        // 영어 문구가 없으면 원문
        #expect(en.format(key: "없는 %@", arguments: ["키"]) == "없는 키")
        // 인자가 모자라도 죽지 않는다
        #expect(Localizer.apply("%1$@ %2$@ %@", ["a"]) == "a  a")
    }

    @Test func classifiesFailuresInBothLanguages() {
        #expect(FailureText.mentionsChannel("제어 채널(0x11) 실패: 일반 오류"))
        #expect(FailureText.mentionsChannel("Control channel (0x11) failed: general error"))
        #expect(!FailureText.mentionsChannel("기기 연결 실패 (시간 초과)"))
        #expect(FailureText.mentionsDevice("기기 연결 열기 실패 (시간 초과)"))
        #expect(FailureText.mentionsTimeout("Device connection failed (timed out)"))
    }

    /// 표에 넣을 키 모양으로 (쌍따옴표·역슬래시·줄바꿈)
    static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n").replacingOccurrences(of: "\t", with: "\\t")
    }
}

enum Placeholders {
    /// 키의 `%@` 개수 (`%%`는 뺀다)
    static func count(inKey s: String) -> Int {
        refs(s).count
    }

    /// 영어 문구가 쓰는 인자 번호들. `%@`는 차례대로, `%n$@`는 n번째.
    static func references(in s: String) -> Set<Int> {
        Set(refs(s))
    }

    private static func refs(_ s: String) -> [Int] {
        var out: [Int] = []
        var next = 1
        let chars = Array(s)
        var i = 0
        while i < chars.count {
            guard chars[i] == "%", i + 1 < chars.count else { i += 1; continue }
            if chars[i + 1] == "%" { i += 2; continue }
            if chars[i + 1] == "@" { out.append(next); next += 1; i += 2; continue }
            var j = i + 1
            while j < chars.count, chars[j].isNumber { j += 1 }
            if j > i + 1, j + 1 < chars.count, chars[j] == "$", chars[j + 1] == "@", let n = Int(String(chars[(i + 1)..<j])) {
                out.append(n); i = j + 2; continue
            }
            i += 1
        }
        return out
    }
}

extension String {
    var containsHangul: Bool {
        unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) || (0x1100...0x11FF).contains($0.value) || (0x3130...0x318F).contains($0.value) }
    }
}

/// Swift 소스에서 문자열 상수를 찾는 작은 분석기. 주석은 건너뛰고, 문자열 안 `\( … )`의 코드도 따라 들어간다.
enum SwiftLiteralScanner {
    struct Result {
        /// 키 → 처음 나온 곳
        var keys: [String: String] = [:]
        /// L()로 감싸지 않은 한국어 문자열
        var bare: [String] = []
        /// L(""" … """) 같은 쓰지 말아야 할 모양
        var problems: [String] = []
    }

    static func scan(_ text: String, file: String, into result: inout Result) {
        var s = Scanner(chars: Array(text.unicodeScalars), file: file)
        s.scanCode(until: nil, result: &result)
    }

    struct Scanner {
        let chars: [Unicode.Scalar]
        let file: String
        var i = 0

        func peek(_ off: Int = 0) -> Unicode.Scalar? { i + off < chars.count ? chars[i + off] : nil }

        func line(at pos: Int) -> Int { chars[..<min(pos, chars.count)].reduce(1) { $0 + ($1 == "\n" ? 1 : 0) } }

        func lineText(at pos: Int) -> String {
            var a = pos, b = pos
            while a > 0, chars[a - 1] != "\n" { a -= 1 }
            while b < chars.count, chars[b] != "\n" { b += 1 }
            var u = String.UnicodeScalarView(); u.append(contentsOf: chars[a..<b]); return String(u)
        }

        /// 코드 영역을 읽는다. `until`이 ")"면 짝 맞는 닫는 괄호에서 멈춘다 (문자열 보간 안).
        mutating func scanCode(until close: Unicode.Scalar?, result: inout Result) {
            var depth = 0
            while let c = peek() {
                if c == "/" && peek(1) == "/" {
                    while peek() != nil, peek() != "\n" { i += 1 }
                    continue
                }
                if c == "/" && peek(1) == "*" {
                    var nest = 0
                    repeat {
                        if peek() == "/" && peek(1) == "*" { nest += 1; i += 2 }
                        else if peek() == "*" && peek(1) == "/" { nest -= 1; i += 2 }
                        else { i += 1 }
                    } while nest > 0 && i < chars.count
                    continue
                }
                if c == "#" || c == "\"" {
                    var hashes = 0
                    while peek(hashes) == "#" { hashes += 1 }
                    if peek(hashes) == "\"" {
                        let start = i
                        i += hashes
                        scanString(start: start, hashes: hashes, result: &result)
                        continue
                    }
                    i += max(1, hashes)
                    continue
                }
                if let close {
                    if c == "(" { depth += 1 }
                    if c == close {
                        if depth == 0 { i += 1; return }
                        depth -= 1
                    }
                }
                i += 1
            }
        }

        /// i는 여는 따옴표 위치. 문자열 하나를 읽고 결과에 남긴다.
        mutating func scanString(start: Int, hashes: Int, result: inout Result) {
            let multiline = peek() == "\"" && peek(1) == "\"" && peek(2) == "\""
            i += multiline ? 3 : 1
            let wrapper = callee(before: start)
            var key = String.UnicodeScalarView()
            var literalText = String.UnicodeScalarView()
            var nested: [Int] = []
            func closes(_ s: Scanner) -> Bool {
                if multiline {
                    guard s.peek() == "\"" && s.peek(1) == "\"" && s.peek(2) == "\"" else { return false }
                    for h in 0..<hashes where s.peek(3 + h) != "#" { return false }
                    return true
                }
                guard s.peek() == "\"" else { return false }
                for h in 0..<hashes where s.peek(1 + h) != "#" { return false }
                return true
            }
            while i < chars.count {
                if closes(self) { i += (multiline ? 3 : 1) + hashes; break }
                let c = chars[i]
                // 역슬래시 (+ 날 문자열이면 같은 수의 #)
                if c == "\\" {
                    var ok = true
                    for h in 0..<hashes where peek(1 + h) != "#" { ok = false }
                    if ok {
                        let e = i + 1 + hashes
                        let n = e < chars.count ? chars[e] : " "
                        if n == "(" {
                            i = e + 1
                            nested.append(i)
                            key.append(contentsOf: "%@".unicodeScalars)
                            scanCode(until: ")", result: &result)
                            continue
                        }
                        i = e + 1
                        let out: [Unicode.Scalar]
                        switch n {
                        case "n": out = ["\n"]
                        case "t": out = ["\t"]
                        case "r": out = ["\r"]
                        case "0": out = ["\0"]
                        case "\"": out = ["\""]
                        case "'": out = ["'"]
                        case "\\": out = ["\\"]
                        case "u":
                            // \u{XXXX}
                            var hex = ""
                            if peek() == "{" {
                                i += 1
                                while let d = peek(), d != "}" { hex.unicodeScalars.append(d); i += 1 }
                                i += 1
                            }
                            out = UInt32(hex, radix: 16).flatMap(Unicode.Scalar.init).map { [$0] } ?? []
                        case "\n": out = []   // 여러 줄 문자열의 줄 잇기
                        default: out = [n]
                        }
                        for o in out {
                            literalText.append(o)
                            if o == "%" { key.append(contentsOf: "%%".unicodeScalars) } else { key.append(o) }
                        }
                        continue
                    }
                }
                literalText.append(c)
                if c == "%" { key.append(contentsOf: "%%".unicodeScalars) } else { key.append(c) }
                i += 1
            }
            let text = String(literalText)
            let where_ = "\(file):\(line(at: start))"
            switch wrapper {
            case "L", "LK":
                if multiline || hashes > 0 {
                    result.problems.append("\(where_): \(wrapper)()에는 한 줄짜리 보통 문자열만 쓰세요")
                }
                if wrapper == "LK" && !nested.isEmpty {
                    result.problems.append("\(where_): LK()에는 \\( )를 쓸 수 없어요")
                }
                let k = String(key)
                if result.keys[k] == nil { result.keys[k] = where_ }
            default:
                if text.containsHangul && !lineText(at: start).contains("l10n:ignore") {
                    result.bare.append("\(where_): \(lineText(at: start).trimmingCharacters(in: .whitespaces))")
                }
            }
        }

        /// 문자열 바로 앞이 `L(`·`LK(`이면 그 이름
        func callee(before pos: Int) -> String? {
            var j = pos - 1
            while j >= 0, chars[j] == " " || chars[j] == "\n" || chars[j] == "\t" { j -= 1 }
            guard j >= 0, chars[j] == "(" else { return nil }
            j -= 1
            var name = ""
            while j >= 0, chars[j].properties.isAlphabetic || chars[j] == "_" || ("0"..."9").contains(chars[j]) {
                name = String(chars[j]) + name
                j -= 1
            }
            if j >= 0, chars[j] == "." { return nil }
            return name == "L" || name == "LK" ? name : nil
        }
    }
}
