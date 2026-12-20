import Foundation

/// Structural check run on generated Kotlin before it is returned. The Swift contract is valid
/// by construction (a SwiftSyntax tree); Kotlin is rendered from strings and there is no Kotlin
/// parser in-process, so this verifies what string rendering can get wrong: balanced `()` / `{}` / `[]` outside string
/// literals and comments, no unescaped `$` or newline inside a string literal, and that every
/// string literal and block comment closes.
enum KotlinSourceValidator {
    static func validate(_ source: String) throws {
        var scanner = KotlinSourceScanner(characters: Array(source))
        while !scanner.isAtEnd {
            try scanner.step()
        }
        try scanner.finish()
    }
}

/// Single-pass scanner behind ``KotlinSourceValidator``.
private struct KotlinSourceScanner {
    private static let pairs: [Character: Character] = [")": "(", "}": "{", "]": "["]

    private let characters: [Character]
    private var index = 0
    private var stack: [Character] = []
    private var line = 1

    init(characters: [Character]) {
        self.characters = characters
    }

    var isAtEnd: Bool {
        index >= characters.count
    }

    /// Consumes one token: a string literal, a comment, or a single character.
    mutating func step() throws {
        let character = characters[index]
        switch (character, peek(1)) {
        case ("\"", _):
            try skipStringLiteral()
        case ("/", "/"):
            skipLineComment()
        case ("/", "*"):
            try skipBlockComment()
        default:
            try track(character)
        }
        index += 1
    }

    func finish() throws {
        if let open = stack.last {
            throw malformed("unclosed \(open)")
        }
    }

    private func peek(_ offset: Int) -> Character? {
        index + offset < characters.count ? characters[index + offset] : nil
    }

    private func malformed(_ reason: String) -> KotlinGenerationError {
        KotlinGenerationError("generated Kotlin is malformed: \(reason) on line \(line)")
    }

    private mutating func track(_ character: Character) throws {
        switch character {
        case "\n":
            line += 1
        case "(", "{", "[":
            stack.append(character)
        case ")", "}", "]":
            guard stack.popLast() == Self.pairs[character] else {
                throw malformed("unbalanced \(character)")
            }
        default:
            break
        }
    }

    /// Advances to the closing quote of a single-line string literal, honouring escapes.
    private mutating func skipStringLiteral() throws {
        index += 1
        while index < characters.count, characters[index] != "\"" {
            try advanceInString()
        }
        guard index < characters.count else {
            throw malformed("unterminated string")
        }
    }

    /// Steps over one string character (two for an escape); a template `$` or newline is an error.
    private mutating func advanceInString() throws {
        let character = characters[index]
        if character == "\n" || character == "$" {
            throw malformed("unescaped newline or $ in a string")
        }
        index += character == "\\" ? 2 : 1
    }

    private mutating func skipLineComment() {
        while peek(1).map({ $0 != "\n" }) == true {
            index += 1
        }
    }

    private mutating func skipBlockComment() throws {
        index += 2
        while index + 1 < characters.count, !(characters[index] == "*" && characters[index + 1] == "/") {
            guard !(characters[index] == "/" && characters[index + 1] == "*") else {
                throw malformed("nested comment")
            }
            line += characters[index] == "\n" ? 1 : 0
            index += 1
        }
        guard index + 1 < characters.count else {
            throw malformed("unterminated comment")
        }
        index += 1
    }
}
