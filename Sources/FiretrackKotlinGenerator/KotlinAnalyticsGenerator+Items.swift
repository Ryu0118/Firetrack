import Foundation

extension KotlinAnalyticsGenerator {
    /// One `{Event}Item` data class per event that declares `items`: typed scalar fields plus a
    /// `firebaseMap` that maps them into Firebase's untyped item map.
    func itemClasses(_ events: [KotlinResolvedEvent], context: KotlinGenerationContext) throws -> [String] {
        events.compactMap { event in
            event.itemClassName.map { itemClass(event, className: $0, context: context) }
        }
    }

    /// A scalar as Firebase stores it: Booleans become `1L` / `0L`, everything else is unchanged.
    static func firebaseScalar(_ expression: String, _ scalar: KotlinScalar) -> String {
        scalar == .bool ? "if (\(expression)) 1L else 0L" : expression
    }

    private func itemClass(
        _ event: KotlinResolvedEvent,
        className: String,
        context: KotlinGenerationContext,
    ) -> String {
        let member = context.visibility.memberPrefix
        let fields = event.items.map { $0.declaration(memberPrefix: member) }
        let assignments = event.items.map(Self.itemAssignment)
        return """
        /** One entry of the `items` array of the `\(event.yamlName)` event. */
        \(context.visibility.topLevelPrefix)data class \(className)(
        \(Self.indent(fields.joined(separator: "\n")))
        ) {
            /** The item's fields mapped into Firebase's untyped item map. */
            internal val firebaseMap: Map<String, Any>
                get() {
                    val result = LinkedHashMap<String, Any>()
        \(Self.indent(assignments.joined(separator: "\n"), levels: 3))
                    return result
                }
        }
        """
    }

    /// `result["key"] = this.field`, or a null-guarded assignment for an optional field.
    private static func itemAssignment(_ field: KotlinProperty) -> String {
        let key = KotlinNaming.stringLiteral(field.key)
        guard field.required else {
            return "this.\(field.identifier)?.let { result[\(key)] = \(firebaseScalar("it", field.scalar)) }"
        }
        return "result[\(key)] = \(firebaseScalar("this.\(field.identifier)", field.scalar))"
    }
}
