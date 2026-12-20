@testable import FiretrackConfiguration
@testable import FiretrackSwiftGenerator
import Foundation
import SwiftParser
import Testing

/// Tracking plans whose names lower-camel-case into Swift keywords (`in`, `default`, `self`,
/// `protocol`, ...) must still produce valid Swift: every emitted identifier is backtick-escaped
/// when it cannot be used as a plain identifier, and left alone otherwise.
struct SwiftKeywordIdentifierTests {
    static let keywordPlan = """
    version: 1
    platforms: [ios]
    screens:
      Default: {}
      Protocol: {}
      Self: {}
      Type: {}
    events:
      in:
        description: An event whose name is a keyword.
        parameters:
          in:
            type: string
            required: true
          default:
            type: int
          self:
            type: bool
            required: true
          protocol:
            type: enum
            required: true
            allowed: [default, in, protocol, self, type]
      self:
        parameters: {}
      purchase:
        parameters:
          value:
            type: double
            required: true
        items:
          item_id: { type: string, required: true }
          in: { type: string, required: true }
          self: { type: int }
          default: { type: bool }
    """

    static func generateKeywordPlan(accessLevel: SwiftAccessLevel = .public) throws -> String {
        let configuration = try AnalyticsConfigurationLoader.load(yaml: keywordPlan)
        return try SwiftAnalyticsGenerator()
            .generate(configuration: configuration, options: .init(accessLevel: accessLevel))
    }

    @Test(arguments: [SwiftAccessLevel.public, .package, .internal])
    func keywordNamesProduceParseableSwift(accessLevel: SwiftAccessLevel) throws {
        let source = try Self.generateKeywordPlan(accessLevel: accessLevel)

        #expect(!Parser.parse(source: source).hasError)
    }

    @Test
    func keywordNamesMatchGoldenOutput() throws {
        let source = try Self.generateKeywordPlan()

        let expected = try String(
            contentsOf: #require(Bundle.module.url(forResource: "golden_contract_keywords", withExtension: "txt")),
            encoding: .utf8,
        )
        #expect(source == expected)
    }

    @Test
    func keywordParametersAreEscapedInEveryPosition() throws {
        let source = try Self.generateKeywordPlan()

        // Associated value labels and the pattern bindings that read them back.
        #expect(source.contains(
            "case `in`(`default`: Int?, `in`: String, `protocol`: ProtocolValue, `self`: Bool)",
        ))
        #expect(source.contains("case let .`in`(`default`, `in`, `protocol`, `self`):"))
        #expect(source.contains("if let `default` {"))
        #expect(source.contains("parameters[\"in\"] = .string(`in`)"))
        #expect(source.contains("parameters[\"protocol\"] = .string(`protocol`.rawValue)"))
        // Event, screen, and allowed-value enum cases.
        #expect(source.contains("case .`self`:"))
        #expect(source.contains("case `protocol` = \"Protocol\""))
        #expect(source.contains("case `default` = \"default\""))
    }

    @Test
    func identifiersThatAreNotKeywordsStayUnescaped() throws {
        let source = try Self.generateKeywordPlan()

        // `type` is only special as `.Type`; as a plain identifier it needs no backticks.
        #expect(source.contains("case type = \"Type\""))
        #expect(source.contains("case type = \"type\""))
        #expect(source.contains("public var itemId: String"))
        #expect(source.contains("dictionary[\"item_id\"] = itemId"))
        #expect(!source.contains("`type`"))
        #expect(!source.contains("`itemId`"))
    }

    @Test
    func escapedItemFieldsAreReadThroughSelf() throws {
        let source = try Self.generateKeywordPlan()

        // Inside the item struct a bare `self` is the struct itself, so escaped fields are read
        // through `self.` to reach the stored property.
        #expect(source.contains("public var `self`: Int?"))
        #expect(source.contains("dictionary[\"in\"] = self.`in`"))
        #expect(source.contains("if let `self` = self.`self` {"))
        #expect(source.contains("if let `default` = self.`default` {"))
    }
}
