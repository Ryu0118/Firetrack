@testable import FiretrackSwiftGenerator
import Foundation
import Testing

/// Compiles and runs the generated keyword contract with the real Swift compiler, so the escaped
/// spelling is checked for meaning (type checking, `self` shadowing), not just for syntax.
struct SwiftCompileTests {
    static let swiftc = URL(filePath: "/usr/bin/xcrun")

    /// Exercises the escaped parameters and item fields, exiting non-zero on any mismatch.
    static let harness = """
    let event = AnalyticsEvent.`in`(default: 3, in: "inbound", protocol: .`self`, self: true)
    let item = PurchaseItem(default: nil, in: "inbound", itemId: "sku", self: 7)
    let itemDictionary = item.firebaseDictionary
    let checks = [
        event.name == "in",
        event.parameters["in"] == .string("inbound"),
        event.parameters["default"] == .int(3),
        event.parameters["protocol"] == .string("self"),
        event.parameters["self"] == .bool(true),
        AnalyticsEvent.`self`.name == "self",
        AnalyticsScreen.`protocol`.rawValue == "Protocol",
        itemDictionary["in"] as? String == "inbound",
        itemDictionary["self"] as? Int == 7,
        itemDictionary["item_id"] as? String == "sku",
        itemDictionary["default"] == nil,
    ]
    if checks.contains(false) {
        fatalError("generated contract mismatch: \\(checks)")
    }
    """

    static var swiftcAvailable: Bool {
        FileManager.default.isExecutableFile(atPath: swiftc.path(percentEncoded: false))
    }

    @Test(.enabled(if: swiftcAvailable, "xcrun is not available"))
    func generatedKeywordContractCompilesAndRuns() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let contract = directory.appending(path: "Analytics.swift")
        let main = directory.appending(path: "main.swift")
        let binary = directory.appending(path: "contract")
        try SwiftKeywordIdentifierTests.generateKeywordPlan(accessLevel: .internal)
            .write(to: contract, atomically: true, encoding: .utf8)
        try Self.harness.write(to: main, atomically: true, encoding: .utf8)

        let compileStatus = try Self.run(Self.swiftc, arguments: [
            "swiftc",
            contract.path(percentEncoded: false),
            main.path(percentEncoded: false),
            "-o", binary.path(percentEncoded: false),
        ])
        try #require(compileStatus == 0)

        #expect(try Self.run(binary, arguments: []) == 0)
    }

    private static func run(_ executable: URL, arguments: [String]) throws -> Int32 {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        try process.run()
        process.waitUntilExit()
        return process.terminationStatus
    }
}
