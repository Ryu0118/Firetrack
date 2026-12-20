import ArgumentParser
import FiretrackOperations
import Foundation

struct GenerateCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "generate",
        abstract: "Generate a Swift (or Kotlin for Android) analytics contract from YAML.",
    )

    @Option(name: .customLong("config"), help: "Tracking-plan YAML path (default: ./firetrack.yml).")
    var config: String = "firetrack.yml"

    @Option(name: .long, help: "Generated source output path (.swift or .kt).")
    var output: String

    @Option(name: .long, help: "Output language: swift or kotlin.")
    var language: String = "swift"

    @Option(
        name: .long,
        help: "Generated declaration access level: public, package, or internal (Kotlin: public or internal).",
    )
    var accessLevel: String = "internal"

    @Option(name: .long, help: "Kotlin package of the generated file, e.g. com.example.analytics (Kotlin only).")
    var kotlinPackage: String?

    @Flag(help: "Overwrite output if it already exists.")
    var overwrite = false

    @OptionGroup var global: GlobalOptions

    init() {}

    func run() throws {
        global.apply()
        try GenerateRunner().run(.init(
            planPath: config,
            outputPath: output,
            accessLevel: accessLevel,
            language: language,
            kotlinPackage: kotlinPackage,
            overwrite: overwrite,
        ))
    }
}
