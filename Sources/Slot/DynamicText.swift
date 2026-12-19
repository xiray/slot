import Foundation

/// Date/time tokens that can be inserted into a slot's text. Each occurrence
/// carries its own ICU format pattern, so the same "today" can be inserted as
/// `2026-12-18` in one slot and `2026年12月18日` in another.
enum DynamicDateKind: String, CaseIterable, Identifiable {
    case date
    case time
    case datetime

    var id: String { rawValue }

    /// Keyword used inside `{date:…}`, `{time:…}` and `{datetime:…}`.
    var token: String { rawValue }

    var title: String {
        switch self {
        case .date: return L("日期")
        case .time: return L("时间")
        case .datetime: return L("日期时间")
        }
    }

    var defaultFormat: String {
        switch self {
        case .date: return "yyyy-MM-dd"
        case .time: return "HH:mm"
        case .datetime: return "yyyy-MM-dd HH:mm"
        }
    }

    /// Ready-made formats offered in the editor menu.
    var presetFormats: [String] {
        switch self {
        case .date:
            return ["yyyy-MM-dd", "yyyy年M月d日", "yyyy/MM/dd", "M/d/yyyy", "M月d日", "EEEE"]
        case .time:
            return ["HH:mm", "HH:mm:ss", "h:mm a", "h:mm:ss a"]
        case .datetime:
            return [
                "yyyy-MM-dd HH:mm",
                "yyyy年M月d日 HH:mm",
                "yyyy-MM-dd HH:mm:ss",
                "M/d/yyyy h:mm a"
            ]
        }
    }
}

/// Result of rendering a slot template. `cursorUTF16Offset` is measured in
/// UTF-16 code units, matching AppKit's text ranges, and points at the `{|}`
/// cursor marker when the template contains one.
struct RenderedDynamicText: Equatable {
    let text: String
    let cursorUTF16Offset: Int?
}

/// Resolves the small template language supported in slot text.
///
/// Supported placeholders:
/// - `{date:yyyy-MM-dd}`, `{time:HH:mm}`, `{datetime:yyyy-MM-dd HH:mm}`
/// - offsets such as `{date+7d:yyyy-MM-dd}`, `{time+30m:HH:mm}`
/// - `{clipboard}`, `{uuid}`, `{random:A|B|C}`
/// - `{calc}` asks for an expression when the slot is inserted
/// - `{calc:(1200 + 300) * 0.8}`
///
/// A missing or empty format falls back to the token's default format. Unknown
/// or invalid placeholders are left untouched so arbitrary braces in pasted
/// code/templates are never mangled. A backslash escapes a literal `{` or `\`.
/// `{|}` marks where the caret should be placed after insertion.
enum DynamicText {
    static func render(
        _ template: String,
        now: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = Locale.current,
        calculator: String? = nil,
        clipboard: String? = nil
    ) -> String {
        renderWithCursor(
            template,
            now: now,
            calendar: calendar,
            locale: locale,
            calculator: calculator,
            clipboard: clipboard
        ).text
    }

    /// Resolves placeholders and strips unescaped `{|}` markers, reporting the
    /// caret position of the first marker in the rendered text.
    static func renderWithCursor(
        _ template: String,
        now: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = Locale.current,
        calculator: String? = nil,
        clipboard: String? = nil
    ) -> RenderedDynamicText {
        let markers = cursorMarkerRanges(in: template)
        let stripped = removingRanges(markers, from: template)
        let rendered = renderCore(
            stripped,
            now: now,
            calendar: calendar,
            locale: locale,
            calculator: calculator,
            clipboard: clipboard
        )
        guard let first = markers.first else {
            return RenderedDynamicText(text: rendered, cursorUTF16Offset: nil)
        }
        let prefix = String(template[template.startIndex..<first.lowerBound])
        let prefixRendered = renderCore(
            prefix,
            now: now,
            calendar: calendar,
            locale: locale,
            calculator: calculator,
            clipboard: clipboard
        )
        return RenderedDynamicText(
            text: rendered,
            cursorUTF16Offset: prefixRendered.utf16.count
        )
    }

    private static func cursorMarkerRanges(in template: String) -> [Range<String.Index>] {
        var ranges: [Range<String.Index>] = []
        var searchStart = template.startIndex
        while searchStart < template.endIndex,
              let range = template.range(of: "{|}", range: searchStart..<template.endIndex) {
            var backslashes = 0
            var cursor = range.lowerBound
            while cursor > template.startIndex {
                let previous = template.index(before: cursor)
                if template[previous] == "\\" {
                    backslashes += 1
                    cursor = previous
                } else {
                    break
                }
            }
            if backslashes % 2 == 0 {
                ranges.append(range)
            }
            searchStart = range.upperBound
        }
        return ranges
    }

    private static func removingRanges(
        _ ranges: [Range<String.Index>],
        from template: String
    ) -> String {
        guard !ranges.isEmpty else { return template }
        var result = ""
        var cursor = template.startIndex
        for range in ranges {
            result.append(contentsOf: template[cursor..<range.lowerBound])
            cursor = range.upperBound
        }
        result.append(contentsOf: template[cursor..<template.endIndex])
        return result
    }

    private static func renderCore(
        _ template: String,
        now: Date,
        calendar: Calendar,
        locale: Locale,
        calculator: String?,
        clipboard: String?
    ) -> String {
        var result = ""
        result.reserveCapacity(template.count)
        var index = template.startIndex

        while index < template.endIndex {
            let character = template[index]

            if character == "\\" {
                let next = template.index(after: index)
                if next < template.endIndex {
                    let escaped = template[next]
                    if escaped == "{" || escaped == "\\" {
                        result.append(escaped)
                        index = template.index(after: next)
                        continue
                    }
                }
                result.append(character)
                index = template.index(after: index)
                continue
            }

            if character == "{" {
                let afterOpen = template.index(after: index)
                if afterOpen < template.endIndex,
                   let close = template[afterOpen...].firstIndex(of: "}") {
                    let body = template[afterOpen..<close]
                    if !body.contains("{"), !body.contains("\n"),
                       let resolved = resolve(
                           String(body),
                           now: now,
                           calendar: calendar,
                           locale: locale,
                           calculator: calculator,
                           clipboard: clipboard
                       ) {
                        result.append(resolved)
                        index = template.index(after: close)
                        continue
                    }
                }
                result.append(character)
                index = template.index(after: index)
                continue
            }

            result.append(character)
            index = template.index(after: index)
        }

        return result
    }

    /// Whether the template contains a bare `{calc}` that has to be filled in
    /// by the user after choosing the slot (Return → expression → result).
    static func requiresCalculatorInput(_ template: String) -> Bool {
        var index = template.startIndex
        while index < template.endIndex {
            let character = template[index]
            if character == "\\" {
                let next = template.index(after: index)
                if next < template.endIndex,
                   template[next] == "{" || template[next] == "\\" {
                    index = template.index(after: next)
                } else {
                    index = next
                }
                continue
            }
            if character == "{" {
                let afterOpen = template.index(after: index)
                if afterOpen < template.endIndex,
                   let close = template[afterOpen...].firstIndex(of: "}") {
                    let body = template[afterOpen..<close]
                    if !body.contains("{"), !body.contains("\n") {
                        let parts = body.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
                        let name = parts.first?
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                            .lowercased() ?? ""
                        let argument = parts.count > 1
                            ? parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
                            : ""
                        if name == "calc", argument.isEmpty {
                            return true
                        }
                    }
                }
            }
            index = template.index(after: index)
        }
        return false
    }

    /// Formats `date` using an ICU date format pattern such as `yyyy-MM-dd`.
    static func format(
        _ date: Date,
        pattern: String,
        calendar: Calendar = .current,
        locale: Locale = Locale.current
    ) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }

    /// Example output shown next to each ready-made format in the editor menu.
    static func sample(kind: DynamicDateKind, format: String, now: Date = Date()) -> String {
        let trimmed = format.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = trimmed.isEmpty ? kind.defaultFormat : trimmed
        return self.format(now, pattern: pattern)
    }

    /// Evaluates an arithmetic expression and returns the display string, or
    /// `nil` when the expression is invalid (for example division by zero).
    static func calculate(_ expression: String) -> String? {
        var parser = CalculatorParser(expression)
        guard let value = parser.parse(), !value.isNaN else { return nil }
        return formatDecimal(value)
    }

    // MARK: - Placeholder resolution

    private static func resolve(
        _ body: String,
        now: Date,
        calendar: Calendar,
        locale: Locale,
        calculator: String?,
        clipboard: String?
    ) -> String? {
        let parts = body.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard let first = parts.first else { return nil }
        let name = first.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let argument: String? = parts.count > 1 ? String(parts[1]) : nil

        if let token = parseDateToken(name) {
            let trimmed = argument?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let pattern = trimmed.isEmpty ? token.kind.defaultFormat : trimmed
            let date = applyDateOffset(token, to: now, calendar: calendar)
            return format(date, pattern: pattern, calendar: calendar, locale: locale)
        }

        switch name {
        case "clipboard":
            return clipboard
        case "uuid":
            return UUID().uuidString.lowercased()
        case "random":
            guard let argument, !argument.isEmpty else { return nil }
            let options = argument.components(separatedBy: "|")
            return options.randomElement()
        default:
            break
        }

        if name == "calc" {
            if let argument, !argument.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return calculate(argument)
            }
            if let calculator {
                return calculate(calculator)
            }
        }

        return nil
    }

    private struct DateToken {
        let kind: DynamicDateKind
        let offset: Int
        let unit: String
    }

    /// Parses `date`, `time`, `datetime`, plus optional offsets such as
    /// `date+7d`, `date-1mo`, `time+30m` or `datetime+2h`.
    private static func parseDateToken(_ name: String) -> DateToken? {
        if let kind = DynamicDateKind(rawValue: name) {
            return DateToken(kind: kind, offset: 0, unit: "")
        }
        for kind in [DynamicDateKind.datetime, .date, .time] {
            let prefix = kind.token
            guard name.hasPrefix(prefix) else { continue }
            var rest = name.dropFirst(prefix.count)
            guard let sign = rest.first, sign == "+" || sign == "-" else { continue }
            rest = rest.dropFirst()
            let unit = String(rest.reversed().prefix { $0.isLetter }.reversed())
            guard !unit.isEmpty else { continue }
            let amountText = rest.dropLast(unit.count)
            guard let amount = Int(amountText), amount > 0, amount <= 100_000 else { continue }
            guard allowedUnits(for: kind).contains(unit) else { continue }
            return DateToken(kind: kind, offset: sign == "-" ? -amount : amount, unit: unit)
        }
        return nil
    }

    private static func allowedUnits(for kind: DynamicDateKind) -> Set<String> {
        switch kind {
        case .date: return ["d", "w", "mo", "y"]
        case .time: return ["h", "m", "s"]
        case .datetime: return ["d", "w", "mo", "y", "h", "m", "s"]
        }
    }

    private static func applyDateOffset(_ token: DateToken, to date: Date, calendar: Calendar) -> Date {
        guard token.offset != 0 else { return date }
        let component: Calendar.Component
        switch token.unit {
        case "d": component = .day
        case "w": component = .weekOfYear
        case "mo": component = .month
        case "y": component = .year
        case "h": component = .hour
        case "m": component = .minute
        case "s": component = .second
        default: return date
        }
        return calendar.date(byAdding: component, value: token.offset, to: date) ?? date
    }

    private static func formatDecimal(_ value: Decimal) -> String? {
        var input = value
        var rounded = Decimal()
        // Keep results readable while still giving plenty of precision for
        // currency-style calculations.
        NSDecimalRound(&rounded, &input, 10, .plain)
        if rounded.isZero { return "0" }
        let number = NSDecimalNumber(decimal: rounded)
        guard number != .notANumber else { return nil }
        return number.stringValue
    }
}

// MARK: - Calculator

/// Small recursive-descent arithmetic parser evaluated with `Decimal` so that
/// sums such as `0.1 + 0.2` come out as `0.3` instead of a binary-float tail.
private struct CalculatorParser {
    private let characters: [Character]
    private var index = 0

    init(_ expression: String) {
        let normalized = expression
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: "（", with: "(")
            .replacingOccurrences(of: "）", with: ")")
        characters = Array(normalized.filter { !$0.isWhitespace })
    }

    mutating func parse() -> Decimal? {
        guard !characters.isEmpty, let value = parseExpression(),
              index == characters.count, !value.isNaN else { return nil }
        return value
    }

    private var current: Character? {
        index < characters.count ? characters[index] : nil
    }

    private mutating func parseExpression() -> Decimal? {
        guard var value = parseTerm() else { return nil }
        while let op = current, op == "+" || op == "-" {
            index += 1
            guard let rhs = parseTerm() else { return nil }
            value = op == "+" ? value + rhs : value - rhs
            guard !value.isNaN else { return nil }
        }
        return value
    }

    private mutating func parseTerm() -> Decimal? {
        guard var value = parsePower() else { return nil }
        while let op = current, op == "*" || op == "/" {
            index += 1
            guard let rhs = parsePower() else { return nil }
            if op == "*" {
                value *= rhs
            } else {
                guard !rhs.isZero else { return nil }
                value /= rhs
            }
            guard !value.isNaN else { return nil }
        }
        return value
    }

    private mutating func parsePower() -> Decimal? {
        guard let base = parseUnary() else { return nil }
        if current == "^" {
            index += 1
            guard let exponent = parsePower() else { return nil }
            return power(base, exponent)
        }
        return base
    }

    private mutating func parseUnary() -> Decimal? {
        if current == "+" {
            index += 1
            return parseUnary()
        }
        if current == "-" {
            index += 1
            guard let value = parseUnary() else { return nil }
            return -value
        }
        return parsePostfix()
    }

    /// A trailing `%` means percent, e.g. `200 * 10%` is `20`.
    private mutating func parsePostfix() -> Decimal? {
        guard var value = parsePrimary() else { return nil }
        while current == "%" {
            index += 1
            value /= 100
        }
        return value
    }

    private mutating func parsePrimary() -> Decimal? {
        if current == "(" {
            index += 1
            guard let value = parseExpression(), current == ")" else { return nil }
            index += 1
            return value
        }
        return parseNumber()
    }

    private mutating func parseNumber() -> Decimal? {
        let start = index
        var sawDigit = false
        while let character = current, character.isASCIIDigit {
            index += 1
            sawDigit = true
        }
        if current == "." {
            index += 1
            while let character = current, character.isASCIIDigit {
                index += 1
                sawDigit = true
            }
        }
        guard sawDigit else { return nil }
        let text = String(characters[start..<index])
        return Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Only small integer exponents are supported; everything else is treated
    /// as an invalid expression rather than producing an overflowing number.
    private func power(_ base: Decimal, _ exponent: Decimal) -> Decimal? {
        guard exponent >= -64, exponent <= 64 else { return nil }
        let number = NSDecimalNumber(decimal: exponent)
        let intValue = number.intValue
        guard NSDecimalNumber(decimal: Decimal(intValue)).compare(number) == .orderedSame else {
            return nil
        }

        var result = Decimal(1)
        let count = intValue < 0 ? -intValue : intValue
        for _ in 0..<count {
            result *= base
            guard !result.isNaN else { return nil }
        }
        if intValue < 0 {
            guard !result.isZero else { return nil }
            result = 1 / result
        }
        return result
    }
}

private extension Character {
    var isASCIIDigit: Bool {
        self >= "0" && self <= "9"
    }
}
