import Foundation

extension KotlinAnalyticsGenerator {
    /// The `AnalyticsEvent` sealed interface: one nested class/object per event.
    func analyticsEvent(_ events: [KotlinResolvedEvent], context: KotlinGenerationContext) throws -> String {
        let member = context.visibility.memberPrefix
        let header = """
        /** The Firebase Analytics event name. */
        \(member)val name: String

        /** The typed parameters, keyed by Firebase parameter name. Items are not included. */
        \(member)val parameters: Map<String, AnalyticsValue>
        """
        let bodies = [header] + events.map { eventDeclaration($0, member: member) }
        return """
        /** Every event declared in the tracking plan, with its parameters as typed properties. */
        \(context.visibility.topLevelPrefix)sealed interface AnalyticsEvent {
        \(Self.indent(bodies.joined(separator: "\n\n")))
        }
        """
    }

    /// The `firebaseParameters` bridge that maps typed parameters into Firebase's untyped map.
    /// Items, when any event has them, are appended under `"items"` (Firebase's `Param.ITEMS`).
    func analyticsEventBridge(_ events: [KotlinResolvedEvent], context: KotlinGenerationContext) -> String {
        let doc = """
        /**
         * The event's parameters mapped into Firebase's untyped map. ECommerce items, when the event
         * has them, are a `List<Map<String, Any>>` under the `"items"` key.
         */
        \(context.visibility.topLevelPrefix)val AnalyticsEvent.firebaseParameters: Map<String, Any>
        """
        let itemEvents = events.filter { $0.itemClassName != nil }
        guard !itemEvents.isEmpty else {
            return doc + "\n    get() = parameters.mapValues { it.value.firebaseValue }"
        }
        let branches = itemEvents.map { event in
            "is AnalyticsEvent.\(event.className) -> result[\"items\"] = items.map { it.firebaseMap }"
        } + ["else -> Unit"]
        return doc + "\n" + """
            get() {
                val result = parameters.mapValuesTo(LinkedHashMap<String, Any>()) { it.value.firebaseValue }
                when (this) {
        \(Self.indent(branches.joined(separator: "\n"), levels: 3))
                }
                return result
            }
        """
    }

    private func eventDeclaration(_ event: KotlinResolvedEvent, member: String) -> String {
        let doc = KotlinNaming.kdoc(event.documentation).map { $0 + "\n" } ?? ""
        let nameMember = "override val name: String get() = \(KotlinNaming.stringLiteral(event.yamlName))"
        let parametersMember = Self.parametersMember(event)
        var fields = event.properties.map { $0.declaration(memberPrefix: member) }
        if let itemClassName = event.itemClassName {
            fields.append("\(member)val items: List<\(itemClassName)>,")
        }
        let members = Self.indent(nameMember + "\n\n" + parametersMember)
        guard !fields.isEmpty else {
            return doc + "\(member)data object \(event.className) : AnalyticsEvent {\n\(members)\n}"
        }
        return doc + """
        \(member)data class \(event.className)(
        \(Self.indent(fields.joined(separator: "\n")))
        ) : AnalyticsEvent {
        \(members)
        }
        """
    }

    private static func parametersMember(_ event: KotlinResolvedEvent) -> String {
        guard !event.properties.isEmpty else {
            return "override val parameters: Map<String, AnalyticsValue> get() = emptyMap()"
        }
        let assignments = event.properties.map(parameterAssignment).joined(separator: "\n")
        return """
        override val parameters: Map<String, AnalyticsValue>
            get() {
                val result = LinkedHashMap<String, AnalyticsValue>()
        \(indent(assignments, levels: 2))
                return result
            }
        """
    }

    /// `result["key"] = AnalyticsValue.X(this.field)`, null-guarded for an optional parameter.
    private static func parameterAssignment(_ property: KotlinProperty) -> String {
        let key = KotlinNaming.stringLiteral(property.key)
        let wrap = { (expression: String) in
            "AnalyticsValue.\(property.scalar.caseName)(\(expression)\(property.isEnum ? ".value" : ""))"
        }
        guard property.required else {
            return "this.\(property.identifier)?.let { result[\(key)] = \(wrap("it")) }"
        }
        return "result[\(key)] = \(wrap("this.\(property.identifier)"))"
    }
}
