import FiretrackConfiguration
import Foundation

extension KotlinAnalyticsGenerator {
    /// The closed `AnalyticsValue` scalar type (Swift's `AnalyticsValue` enum).
    func analyticsValue(_ context: KotlinGenerationContext) -> String {
        let member = context.visibility.memberPrefix
        let cases = KotlinScalar.allCases.map { scalar in
            "\(member)data class \(scalar.caseName)(\(member)val value: \(scalar.kotlinType)) : AnalyticsValue"
        }
        return """
        /** A closed set of scalar values Firebase Analytics accepts as event parameters. */
        \(context.visibility.topLevelPrefix)sealed interface AnalyticsValue {
        \(Self.indent(cases.joined(separator: "\n\n")))
        }
        """
    }

    /// The `firebaseValue` bridge that boxes a scalar for Firebase's untyped parameter map.
    func analyticsValueBridge(_ context: KotlinGenerationContext) -> String {
        """
        /**
         * The underlying value, boxed for Firebase's untyped parameter map.
         *
         * Firebase Analytics on Android accepts only String, Long, and Double values, so a
         * Boolean is sent as `1L` (true) or `0L` (false).
         */
        \(context.visibility.topLevelPrefix)val AnalyticsValue.firebaseValue: Any
            get() = when (this) {
                is AnalyticsValue.StringValue -> value
                is AnalyticsValue.IntValue -> value
                is AnalyticsValue.DoubleValue -> value
                is AnalyticsValue.BoolValue -> if (value) 1L else 0L
            }
        """
    }
}

/// The four plan scalar types and their Kotlin rendering.
enum KotlinScalar: CaseIterable {
    case string
    case int
    case double
    case bool

    /// The scalar a plan type is carried as; `enum` values travel as strings.
    init(_ type: AnalyticsParameterType) {
        switch type {
        case .string, .enumeration: self = .string
        case .int: self = .int
        case .double: self = .double
        case .bool: self = .bool
        }
    }

    /// The nested `AnalyticsValue` subtype name.
    var caseName: String {
        switch self {
        case .string: "StringValue"
        case .int: "IntValue"
        case .double: "DoubleValue"
        case .bool: "BoolValue"
        }
    }

    /// The Kotlin type. Plan `int` is 64-bit, like Swift's `Int`, so it maps to `Long`.
    var kotlinType: String {
        switch self {
        case .string: "String"
        case .int: "Long"
        case .double: "Double"
        case .bool: "Boolean"
        }
    }
}
