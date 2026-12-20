import Foundation
import SwiftParser

/// Swift identifier rendering rules.
enum SwiftNaming {
    /// `name` as a Swift identifier, backtick-escaped when SwiftParser cannot read it as a plain
    /// identifier (`in` → `` `in` ``, `self` → `` `self` ``). The escaped spelling is valid in every
    /// position the generator emits: declarations, labels, pattern bindings, and `.member` access.
    static func identifier(_ name: String) -> String {
        name.isValidSwiftIdentifier(for: .variableName) ? name : "`\(name)`"
    }

    /// A stored property read from inside its own type. Escaped names are qualified with `self.`,
    /// because a bare `` `self` `` is the instance itself rather than a property named `self`.
    static func propertyReference(_ name: String) -> String {
        let escaped = identifier(name)
        return escaped == name ? name : "self.\(escaped)"
    }
}
