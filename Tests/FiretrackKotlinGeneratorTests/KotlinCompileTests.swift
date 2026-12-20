@testable import FiretrackKotlinGenerator
import Foundation
import Testing

/// Compiles the generated contract with a real Kotlin compiler. Skipped unless `kotlinc` is on
/// `PATH`; the generated file has no Android or Firebase imports, so plain JVM `kotlinc` suffices.
struct KotlinCompileTests {
    static let kotlinc: URL? = (ProcessInfo.processInfo.environment["PATH"] ?? "")
        .split(separator: ":")
        .map { URL(filePath: String($0)).appending(path: "kotlinc") }
        .first { FileManager.default.isExecutableFile(atPath: $0.path(percentEncoded: false)) }

    @Test(.enabled(if: kotlinc != nil, "kotlinc is not on PATH"), arguments: [KotlinVisibility.public, .internal])
    func generatedContractCompiles(visibility: KotlinVisibility) throws {
        let compiler = try #require(Self.kotlinc)
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let sourceFile = directory.appending(path: "Analytics.kt")
        let source = try KotlinGeneratorFixtures.generate(KotlinGeneratorFixtures.goldenPlan, visibility: visibility)
        try source.write(to: sourceFile, atomically: true, encoding: .utf8)

        let process = Process()
        process.executableURL = compiler
        process.arguments = [
            sourceFile.path(percentEncoded: false),
            "-d", directory.appending(path: "classes").path(percentEncoded: false),
        ]
        try process.run()
        process.waitUntilExit()

        #expect(process.terminationStatus == 0)
    }
}
