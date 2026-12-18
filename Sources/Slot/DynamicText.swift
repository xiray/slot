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

/// Resolves the small template language supported in slot text.
///
/// Supported placeholders:
/// - `{date:yyyy-MM-dd}`, `{time:HH:mm}`, `{datetime:yyyy-MM-dd HH:mm}`
/// - `{calc}` asks for an expression when the slot is inserted
/// - `{calc:(1200 + 300) * 0.8}`
///
/// A missing or empty format falls back to the token's default format. Unknown
/// or invalid placeholders are left untouched so arbitrary braces in pasted
/// code/templates are never mangled. A backslash escapes a literal `{` or `\`.
enum DynamicText {
    static func render(
        _ template: String,
        now: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = Locale.current,
        calculator: String? = nil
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
                           calculator: calculator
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
        calculator: String?
    ) -> String? {
        let parts = body.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard let first = parts.first else { return nil }
        let name = first.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let argument: String? = parts.count > 1 ? String(parts[1]) : nil

        if let kind = DynamicDateKind(rawValue: name) {
            let trimmed = argument?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let pattern = trimmed.isEmpty ? kind.defaultFormat : trimmed
            return format(now, pattern: pattern, calendar: calendar, locale: locale)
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
