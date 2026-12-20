@testable import FiretrackConfiguration
@testable import FiretrackOperations
@testable import FiretrackSwiftGenerator
import Foundation
import Testing

struct GenerateRunnerTests {
    private static let plan = """
    version: 1
    platforms: [ios]
    events:
      app_opened:
        parameters: {}
    """

    @Test
    func swiftOutputIgnoresKotlinSupportAndMatchesTheGenerator() throws {
        let workspace = try Workspace(plan: Self.plan)

        try GenerateRunner().run(.init(planPath: workspace.planPath, outputPath: workspace.outputPath("A.swift")))

        let written = try String(contentsOfFile: workspace.outputPath("A.swift"), encoding: .utf8)
        let configuration = try AnalyticsConfigurationLoader.load(yaml: Self.plan)
        #expect(try written == SwiftAnalyticsGenerator().generate(configuration: configuration))
    }

    @Test
    func kotlinOutputIsWrittenWhenPlatformsIncludeAndroid() throws {
        let workspace = try Workspace(plan: Self.plan.replacingOccurrences(of: "[ios]", with: "[ios, android]"))

        try GenerateRunner().run(.init(
            planPath: workspace.planPath,
            outputPath: workspace.outputPath("Analytics.kt"),
            accessLevel: "public",
            language: "kotlin",
            kotlinPackage: "com.example.analytics",
        ))

        let written = try String(contentsOfFile: workspace.outputPath("Analytics.kt"), encoding: .utf8)
        #expect(written.contains("package com.example.analytics"))
        #expect(written.contains("public data object AppOpened : AnalyticsEvent {"))
    }

    @Test
    func kotlinOutputIsAllowedWhenPlatformsIsOmitted() throws {
        let workspace = try Workspace(plan: Self.plan.replacingOccurrences(of: "platforms: [ios]\n", with: ""))

        try GenerateRunner().run(.init(
            planPath: workspace.planPath,
            outputPath: workspace.outputPath("Analytics.kt"),
            language: "kotlin",
            kotlinPackage: "com.example",
        ))

        #expect(FileManager.default.fileExists(atPath: workspace.outputPath("Analytics.kt")))
    }

    @Test(arguments: GenerateRunnerTests.inconsistentOptions)
    func rejectsInconsistentOptions(request: GenerateOptions, fragment: String) throws {
        let workspace = try Workspace(plan: Self.plan)

        let error = try #require(throws: OperationsError.self) {
            try GenerateRunner().run(.init(
                planPath: workspace.planPath,
                outputPath: workspace.outputPath("Out.txt"),
                accessLevel: request.accessLevel,
                language: request.language,
                kotlinPackage: request.kotlinPackage,
            ))
        }
        #expect(error.description.contains(fragment))
        #expect(!FileManager.default.fileExists(atPath: workspace.outputPath("Out.txt")))
    }

    /// The `generate` flags under test, minus the paths.
    struct GenerateOptions {
        var language: String
        var accessLevel: String = "internal"
        var kotlinPackage: String?
    }

    private static let inconsistentOptions: [(GenerateOptions, String)] = [
        (.init(language: "kotlin", kotlinPackage: "com.example"), "does not include android"),
        (.init(language: "kotlin"), "--kotlin-package is required"),
        (.init(language: "kotlin", accessLevel: "package", kotlinPackage: "com.example"), "for Kotlin: package"),
        (.init(language: "swift", kotlinPackage: "com.example"), "only valid with --language kotlin"),
        (.init(language: "java"), "invalid language: java"),
    ]
}

/// A temporary directory holding one tracking plan.
private struct Workspace {
    var directory: URL

    init(plan: String) throws {
        directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try plan.write(to: directory.appending(path: "firetrack.yml"), atomically: true, encoding: .utf8)
    }

    var planPath: String {
        directory.appending(path: "firetrack.yml").path(percentEncoded: false)
    }

    func outputPath(_ name: String) -> String {
        directory.appending(path: name).path(percentEncoded: false)
    }
}
