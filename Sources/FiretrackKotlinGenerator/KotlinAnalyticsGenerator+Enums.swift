import FiretrackConfiguration
import Foundation

/// A rendered top-level declaration together with the type name it introduces.
struct KotlinTypeDeclaration {
    var typeName: String
    var source: String
}

extension KotlinAnalyticsGenerator {
    /// The `AnalyticsScreen` enum class, or nil when no screens are declared.
    func analyticsScreenEnum(_ context: KotlinGenerationContext) throws -> String? {
        let screenNames = context.configuration.screens.keys.sorted()
        guard !screenNames.isEmpty else { return nil }
        return try stringEnum(
            typeName: "AnalyticsScreen",
            documentation: "Screens declared in the tracking plan.",
            values: screenNames,
            entry: "screens",
            context: context,
        )
    }

    /// A `{Name}Value` enum class for each parameter that declares `allowed` values.
    func allowedValueEnums(_ context: KotlinGenerationContext) throws -> [KotlinTypeDeclaration] {
        let definitions = GA4DesiredStateExtractor.parameterDefinitions(context.configuration)
        return try definitions.keys.sorted().compactMap { parameterName in
            let allowed = definitions[parameterName]?.allowed ?? []
            guard !allowed.isEmpty else { return nil }
            let typeName = try KotlinNaming.typeName(
                "\(parameterName.upperCamelCased())Value",
                for: "parameter \(parameterName)",
            )
            let source = try stringEnum(
                typeName: typeName,
                documentation: "Allowed values of the `\(parameterName)` parameter.",
                values: allowed.sorted(),
                entry: "parameter \(parameterName).allowed",
                context: context,
            )
            return KotlinTypeDeclaration(typeName: typeName, source: source)
        }
    }

    /// `enum class Name(val value: String) { CONSTANT("raw"), ... }`.
    private func stringEnum(
        typeName: String,
        documentation: String,
        values: [String],
        entry: String,
        context: KotlinGenerationContext,
    ) throws -> String {
        var seen: Set<String> = []
        let constants = try values.map { value in
            let constant = try KotlinNaming.enumConstantName(value, for: entry)
            guard seen.insert(constant).inserted else {
                throw KotlinGenerationError("\(entry): \(value) collides with another value as \(constant)")
            }
            return "\(constant)(\(KotlinNaming.stringLiteral(value))),"
        }
        let member = context.visibility.memberPrefix
        return """
        /** \(documentation) */
        \(context.visibility.topLevelPrefix)enum class \(typeName)(\(member)val value: String) {
        \(Self.indent(constants.joined(separator: "\n")))
        }
        """
    }
}
