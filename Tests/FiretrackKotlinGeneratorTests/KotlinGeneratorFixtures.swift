@testable import FiretrackConfiguration
@testable import FiretrackKotlinGenerator
import Foundation

enum KotlinGeneratorFixtures {
    static func generate(_ yaml: String, visibility: KotlinVisibility = .public) throws -> String {
        let configuration = try AnalyticsConfigurationLoader.load(yaml: yaml)
        return try KotlinAnalyticsGenerator().generate(
            configuration: configuration,
            options: .init(packageName: "com.example.analytics", visibility: visibility),
        )
    }

    /// Every parameter type, optional parameters, screens, an enum, ECommerce items, a
    /// Mentor-style `mentor_` prefix, a Kotlin keyword parameter, and a hostile description.
    static let goldenPlan = """
    version: 1
    platforms: [ios, android]
    global_parameters:
      source:
        type: enum
        allowed: [app, widget]
    screens:
      DriveRecordScreen:
        route: tab.record
      mentor_home:
        route: tab.home
    events:
      recording_completed:
        description: A drive recording finished.
        parameters:
          source:
            type: enum
            required: true
          distance_m:
            type: double
            required: true
          duration_sec:
            type: int
            required: false
          is_manual:
            type: bool
            required: true
          note:
            type: string
      app_opened:
        parameters: {}
      mentor_student_viewed:
        description: Mentor opened a student's page. Uses "quotes" and $dollar */ end.
        parameters:
          mentor_tab:
            type: enum
            required: true
            allowed: [overview, history]
          in:
            type: string
      purchase:
        parameters:
          value:
            type: double
            required: true
        items:
          item_id: { type: string, required: true }
          price: { type: double, required: true }
          quantity: { type: int }
          gift_wrap: { type: bool }
    """

    /// Plans that pass `validate` but cannot be rendered as unambiguous Kotlin.
    static let unrenderablePlans: [(String, String)] = [
        (
            "version: 1\nevents:\n  profile_updated:\n    parameters:\n      name: { type: string }\n",
            "Kotlin property name collides",
        ),
        (
            "version: 1\nevents:\n  purchase:\n    parameters:\n      items: { type: string }\n"
                + "    items:\n      item_id: { type: string }\n",
            "Kotlin property items collides",
        ),
        (
            "version: 1\nevents:\n  string:\n    parameters: {}\n",
            "class String would shadow",
        ),
        (
            "version: 1\nglobal_parameters:\n  source: { type: enum, allowed: [app] }\n"
                + "events:\n  source_value:\n    parameters: {}\n",
            "class SourceValue would shadow",
        ),
        (
            "version: 1\nevents:\n  linked_hash_map:\n    parameters: {}\n",
            "class LinkedHashMap would shadow",
        ),
        (
            "version: 1\nglobal_parameters:\n  analytics: { type: enum, allowed: [on] }\n",
            "top-level Kotlin type AnalyticsValue is generated twice",
        ),
        (
            "version: 1\nevents:\n  a_b:\n    parameters: {}\n  a__b:\n    parameters: {}\n",
            "AnalyticsEvent class AB is generated twice",
        ),
        (
            "version: 1\nscreens:\n  my-screen: {}\n",
            "cannot be turned into a Kotlin enum constant",
        ),
        (
            "version: 1\nscreens:\n  DriveScreen: {}\n  drive_screen: {}\n",
            "collides with another value as DRIVE_SCREEN",
        ),
    ]
}
