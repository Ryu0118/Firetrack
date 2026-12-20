import FiretrackConfiguration
import Foundation

/// One constructor property of a generated event or item class.
struct KotlinProperty {
    /// The Firebase parameter / item field name from the plan.
    var key: String
    /// The Kotlin identifier, backtick-escaped when it is a keyword.
    var identifier: String
    /// The non-null Kotlin type (e.g. `Long`, `SourceValue`).
    var type: String
    var scalar: KotlinScalar
    var required: Bool
    /// Whether the value is a generated `{Name}Value` enum (sent as its `value`).
    var isEnum: Bool

    /// `val name: Type` / `val name: Type? = null` for a primary constructor.
    func declaration(memberPrefix: String) -> String {
        let optional = required ? "" : "? = null"
        return "\(memberPrefix)val \(identifier): \(type)\(optional),"
    }
}

/// An event with its Kotlin rendering inputs resolved once, in deterministic order.
struct KotlinResolvedEvent {
    var yamlName: String
    var className: String
    var documentation: String?
    var properties: [KotlinProperty]
    /// Generated item class name (e.g. `PurchaseItem`), or nil when the event has no items.
    var itemClassName: String?
    var items: [KotlinProperty]
}

extension KotlinAnalyticsGenerator {
    /// Simple type names the generated file references inside `AnalyticsEvent`. A nested event
    /// class with one of these names would silently shadow it, so generation refuses it.
    static let referencedTypeNames: Set<String> = [
        "Any", "AnalyticsEvent", "AnalyticsScreen", "AnalyticsValue", "Boolean", "Double", "LinkedHashMap",
        "List", "Long", "Map", "String", "Unit",
    ]

    /// Members every event class declares; a parameter with the same identifier would clash.
    static let reservedEventMembers: Set<String> = ["name", "parameters"]

    func resolvedEvents(
        _ context: KotlinGenerationContext,
        topLevelTypeNames: [String],
    ) throws -> [KotlinResolvedEvent] {
        let events = context.configuration.events.sorted { $0.key < $1.key }
        let itemClassNames = events.compactMap { name, event in
            event.items == nil ? nil : "\(name.upperCamelCased())Item"
        }
        try Self.checkUnique(
            ["AnalyticsValue", "AnalyticsScreen", "AnalyticsEvent"] + topLevelTypeNames + itemClassNames,
            scope: "top-level Kotlin type",
        )
        let shadowable = Self.referencedTypeNames.union(topLevelTypeNames).union(itemClassNames)
        let resolved = try events.map { eventName, event in
            let entry = "events.\(eventName)"
            let className = try KotlinNaming.typeName(eventName.upperCamelCased(), for: entry)
            guard !shadowable.contains(className) else {
                throw KotlinGenerationError("\(entry): class \(className) would shadow a generated or Kotlin type")
            }
            let properties = try context.configuration.effectiveParameters(for: event).map { name, parameter in
                try Self.property(name: name, parameter: parameter, entry: "\(entry).parameters.\(name)")
            }
            var reserved = Self.reservedEventMembers
            if event.items != nil {
                reserved.insert("items")
            }
            try Self.checkIdentifiers(properties, reserved: reserved, entry: entry)
            let items = try Self.itemProperties(event.items, entry: "\(entry).items")
            return KotlinResolvedEvent(
                yamlName: eventName,
                className: className,
                documentation: event.description,
                properties: properties,
                itemClassName: event.items == nil ? nil : "\(className)Item",
                items: items,
            )
        }
        try Self.checkUnique(resolved.map(\.className), scope: "AnalyticsEvent class")
        return resolved
    }

    /// Rejects two plan entries that render to the same Kotlin type name (e.g. `a_b` and `a__b`).
    private static func checkUnique(_ names: [String], scope: String) throws {
        var seen: Set<String> = []
        for name in names where !seen.insert(name).inserted {
            throw KotlinGenerationError("\(scope) \(name) is generated twice; rename one of the plan entries")
        }
    }

    private static func property(
        name: String,
        parameter: AnalyticsParameterConfiguration,
        entry: String,
    ) throws -> KotlinProperty {
        let isEnum = parameter.type == .enumeration && parameter.allowed?.isEmpty == false
        let scalar = KotlinScalar(parameter.type)
        return try KotlinProperty(
            key: name,
            identifier: KotlinNaming.identifier(name.lowerCamelCased(), for: entry),
            type: isEnum ? "\(name.upperCamelCased())Value" : scalar.kotlinType,
            scalar: scalar,
            required: parameter.required == true,
            isEnum: isEnum,
        )
    }

    private static func itemProperties(
        _ items: [String: AnalyticsItemFieldConfiguration]?,
        entry: String,
    ) throws -> [KotlinProperty] {
        let properties = try (items ?? [:]).sorted { $0.key < $1.key }.map { name, field in
            let scalar = KotlinScalar(field.type)
            return try KotlinProperty(
                key: name,
                identifier: KotlinNaming.identifier(name.lowerCamelCased(), for: "\(entry).\(name)"),
                type: scalar.kotlinType,
                scalar: scalar,
                required: field.required == true,
                isEnum: false,
            )
        }
        try checkIdentifiers(properties, reserved: ["firebaseMap"], entry: entry)
        return properties
    }

    /// Rejects identifiers that collide with each other or with a generated member.
    private static func checkIdentifiers(
        _ properties: [KotlinProperty],
        reserved: Set<String>,
        entry: String,
    ) throws {
        var seen = reserved
        for property in properties where !seen.insert(property.identifier).inserted {
            throw KotlinGenerationError(
                "\(entry).\(property.key): Kotlin property \(property.identifier) collides with another member",
            )
        }
    }
}
