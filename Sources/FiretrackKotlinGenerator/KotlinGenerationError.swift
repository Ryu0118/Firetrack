import Foundation

/// A tracking plan that cannot be rendered as valid, unambiguous Kotlin.
package struct KotlinGenerationError: Error, Equatable, CustomStringConvertible {
    /// Human-readable reason, naming the offending plan entry.
    package var description: String

    init(_ description: String) {
        self.description = description
    }
}
