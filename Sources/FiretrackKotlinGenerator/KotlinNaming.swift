import Foundation

/// Kotlin identifier, literal, and KDoc rendering rules.
enum KotlinNaming {
    /// Kotlin hard keywords: they can only be used as identifiers when wrapped in backticks.
    static let hardKeywords: Set<String> = [
        "as", "break", "class", "continue", "do", "else", "false", "for", "fun", "if", "in",
        "interface", "is", "null", "object", "package", "return", "super", "this", "throw",
        "true", "try", "typealias", "typeof", "val", "var", "when", "while",
    ]

    /// Whether `name` is a plain Kotlin identifier (`[A-Za-z_][A-Za-z0-9_]*`).
    static func isPlainIdentifier(_ name: String) -> Bool {
        guard let first = name.unicodeScalars.first, isIdentifierHead(first) else { return false }
        return name.unicodeScalars.allSatisfy { isIdentifierHead($0) || ("0" ... "9").contains($0) }
    }

    /// A property/parameter identifier, backtick-escaped when it is a hard keyword.
    static func identifier(_ name: String, for entry: String) throws -> String {
        guard isPlainIdentifier(name) else {
            throw KotlinGenerationError("\(entry): \(name) is not a valid Kotlin identifier")
        }
        return hardKeywords.contains(name) ? "`\(name)`" : name
    }

    /// A type name; it must be a plain identifier (upper camel case never hits a keyword).
    static func typeName(_ name: String, for entry: String) throws -> String {
        guard isPlainIdentifier(name), !hardKeywords.contains(name) else {
            throw KotlinGenerationError("\(entry): \(name) is not a valid Kotlin type name")
        }
        return name
    }

    /// `DriveRecordScreen` / `drive_record` → `DRIVE_RECORD_SCREEN` / `DRIVE_RECORD`.
    static func enumConstantName(_ name: String, for entry: String) throws -> String {
        var result = ""
        let characters = Array(name)
        for (index, character) in characters.enumerated() {
            if index > 0, character.isUppercase, needsWordBreak(characters, at: index) {
                result.append("_")
            }
            result.append(contentsOf: character.uppercased())
        }
        guard isPlainIdentifier(result) else {
            throw KotlinGenerationError("\(entry): \(name) cannot be turned into a Kotlin enum constant")
        }
        return result
    }

    /// A double-quoted Kotlin string literal with `\`, `"`, `$`, and control characters escaped.
    static func stringLiteral(_ value: String) -> String {
        var escaped = ""
        for scalar in value.unicodeScalars {
            switch scalar {
            case "\\": escaped += "\\\\"
            case "\"": escaped += "\\\""
            case "$": escaped += "\\$"
            case "\n": escaped += "\\n"
            case "\r": escaped += "\\r"
            case "\t": escaped += "\\t"
            default: escaped.unicodeScalars.append(scalar)
            }
        }
        return "\"\(escaped)\""
    }

    /// A one-line KDoc (`/** text */`), or nil for blank text. `*/` and `/*` are defused so the
    /// comment cannot terminate early or open a nested comment.
    static func kdoc(_ text: String?) -> String? {
        guard let text else { return nil }
        let collapsed = text
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
        guard !collapsed.isEmpty else { return nil }
        let safe = collapsed
            .replacingOccurrences(of: "*/", with: "* /")
            .replacingOccurrences(of: "/*", with: "/ *")
        return "/** \(safe) */"
    }

    private static func isIdentifierHead(_ scalar: Unicode.Scalar) -> Bool {
        ("a" ... "z").contains(scalar) || ("A" ... "Z").contains(scalar) || scalar == "_"
    }

    /// Break before an uppercase letter that follows a lowercase letter/digit, or that starts
    /// a new word after an acronym (`HTTPServer` → `HTTP_SERVER`).
    private static func needsWordBreak(_ characters: [Character], at index: Int) -> Bool {
        let previous = characters[index - 1]
        if previous.isLowercase || previous.isNumber {
            return true
        }
        let nextIsLowercase = index + 1 < characters.count && characters[index + 1].isLowercase
        return previous.isUppercase && nextIsLowercase
    }
}
