@testable import FiretrackConfiguration
@testable import FiretrackKotlinGenerator
import Foundation
import Testing

struct KotlinGeneratorTests {
    @Test
    func generatesExactGoldenOutput() throws {
        let source = try KotlinGeneratorFixtures.generate(KotlinGeneratorFixtures.goldenPlan, visibility: .public)

        let expected = try String(
            contentsOf: #require(Bundle.module.url(forResource: "golden_contract_kotlin", withExtension: "txt")),
            encoding: .utf8,
        )
        #expect(source == expected)
    }

    @Test
    func generationIsDeterministic() throws {
        let first = try KotlinGeneratorFixtures.generate(KotlinGeneratorFixtures.goldenPlan)
        let second = try KotlinGeneratorFixtures.generate(KotlinGeneratorFixtures.goldenPlan)

        #expect(first == second)
    }

    @Test
    func internalVisibilityMarksTopLevelDeclarationsOnly() throws {
        let source = try KotlinGeneratorFixtures.generate(KotlinGeneratorFixtures.goldenPlan, visibility: .internal)

        #expect(!source.contains("public "))
        #expect(source.contains("internal sealed interface AnalyticsEvent {"))
        #expect(source.contains("internal enum class SourceValue(val value: String) {"))
        #expect(source.contains("internal data class PurchaseItem("))
        #expect(source.contains("internal val AnalyticsEvent.firebaseParameters: Map<String, Any>"))
        #expect(source.contains("    data class RecordingCompleted(\n        val distanceM: Double,"))
    }

    @Test
    func generatedFileDependsOnNeitherFirebaseNorAndroid() throws {
        let source = try KotlinGeneratorFixtures.generate(KotlinGeneratorFixtures.goldenPlan)

        #expect(!source.contains("import "))
        #expect(!source.contains("Bundle"))
        #expect(!source.contains("logEvent"))
        #expect(source.contains("val AnalyticsEvent.firebaseParameters: Map<String, Any>"))
    }

    @Test
    func mapsPlanTypesToKotlinTypes() throws {
        let source = try KotlinGeneratorFixtures.generate(KotlinGeneratorFixtures.goldenPlan)

        // Plan `int` is 64-bit like Swift's Int; optional parameters default to null.
        #expect(source.contains("val durationSec: Long? = null,"))
        #expect(source.contains("val distanceM: Double,"))
        #expect(source.contains("val isManual: Boolean,"))
        #expect(source.contains("val source: SourceValue,"))
        // Enum values travel as their raw string; Booleans travel as 1L / 0L.
        #expect(source.contains("result[\"source\"] = AnalyticsValue.StringValue(this.source.value)"))
        #expect(source.contains("is AnalyticsValue.BoolValue -> if (value) 1L else 0L"))
        #expect(source.contains("this.giftWrap?.let { result[\"gift_wrap\"] = if (it) 1L else 0L }"))
    }

    @Test
    func keywordParameterIsBacktickEscaped() throws {
        let source = try KotlinGeneratorFixtures.generate(KotlinGeneratorFixtures.goldenPlan)

        #expect(source.contains("val `in`: String? = null,"))
        #expect(source.contains("this.`in`?.let { result[\"in\"] = AnalyticsValue.StringValue(it) }"))
    }

    @Test
    func descriptionCannotCloseTheKDocEarly() throws {
        let source = try KotlinGeneratorFixtures.generate(KotlinGeneratorFixtures.goldenPlan)

        #expect(source.contains("/** Mentor opened a student's page. Uses \"quotes\" and $dollar * / end. */"))
    }

    @Test
    func itemsBridgeAppendsItemsForItemsEvents() throws {
        let source = try KotlinGeneratorFixtures.generate(KotlinGeneratorFixtures.goldenPlan)

        #expect(source.contains("is AnalyticsEvent.Purchase -> result[\"items\"] = items.map { it.firebaseMap }"))
        #expect(source.contains("val items: List<PurchaseItem>,"))
    }

    @Test
    func planWithoutItemsUsesTheMapValuesBridge() throws {
        let yaml = """
        version: 1
        events:
          app_opened:
            parameters: {}
        """
        let source = try KotlinGeneratorFixtures.generate(yaml)

        #expect(source.contains("    get() = parameters.mapValues { it.value.firebaseValue }"))
        #expect(source.contains("data object AppOpened : AnalyticsEvent {"))
        #expect(!source.contains("AnalyticsScreen"))
    }

    @Test(arguments: ["", "com..example", "com.example.", "1com.example", "com.package.analytics", "com.my-app"])
    func rejectsInvalidPackageNames(packageName: String) throws {
        let configuration = try AnalyticsConfigurationLoader.load(yaml: "version: 1\n")

        #expect(throws: KotlinGenerationError.self) {
            try KotlinAnalyticsGenerator().generate(
                configuration: configuration,
                options: .init(packageName: packageName),
            )
        }
    }

    @Test(arguments: KotlinGeneratorFixtures.unrenderablePlans)
    func rejectsPlansThatWouldProduceAmbiguousKotlin(yaml: String, expectedFragment: String) throws {
        let error = try #require(throws: KotlinGenerationError.self) {
            try KotlinGeneratorFixtures.generate(yaml)
        }
        #expect(error.description.contains(expectedFragment))
    }
}
