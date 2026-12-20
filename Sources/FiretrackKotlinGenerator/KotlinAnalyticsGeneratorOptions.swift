import Foundation

/// Visibility modifier emitted onto generated Kotlin declarations.
///
/// Kotlin has no `package` visibility, so only `public` and `internal` exist.
package enum KotlinVisibility: String {
    /// Emit `public` declarations (explicit-API-mode friendly).
    case `public`
    /// Emit module-scoped `internal` declarations.
    case `internal`

    /// Modifier written before a top-level declaration.
    var topLevelPrefix: String {
        "\(rawValue) "
    }

    /// Modifier written before a member. Members of an internal type are already internal.
    var memberPrefix: String {
        self == .public ? "public " : ""
    }
}

/// Options controlling Kotlin analytics contract generation.
package struct KotlinAnalyticsGeneratorOptions: Equatable {
    /// Fully qualified Kotlin package of the generated file, e.g. `com.example.analytics`.
    package var packageName: String
    /// Visibility for generated declarations.
    package var visibility: KotlinVisibility

    /// Creates generator options.
    package init(packageName: String, visibility: KotlinVisibility = .internal) {
        self.packageName = packageName
        self.visibility = visibility
    }
}
