import FiretrackConfiguration
import FiretrackKotlinGenerator
import FiretrackSwiftGenerator
import Foundation

/// Runner for the `firetrack generate` command.
package struct GenerateRunner {
    /// Creates a generate runner.
    package init() {}

    /// Generates a Swift (default) or Kotlin analytics contract from YAML.
    package func run(_ request: GenerateRequest) throws {
        let configuration = try AnalyticsConfigurationLoader.load(path: request.planPath)
        try ConfigurationValidationGate.validate(configuration)
        let target = try GenerateTarget(request)
        try target.checkPlatforms(configuration.platforms)
        let outputURL = try FileGuard.prepareOutput(request.outputPath, overwrite: request.overwrite)
        let source = try target.generate(configuration)
        try source.write(to: outputURL, atomically: true, encoding: .utf8)
        let message = "Generated \(target.languageName) analytics contract: \(outputURL.path(percentEncoded: false))"
        logger.success(message)
    }
}

/// A validated `generate` output language with its language-specific options.
enum GenerateTarget: Equatable {
    case swift(SwiftAnalyticsGeneratorOptions)
    case kotlin(KotlinAnalyticsGeneratorOptions)

    /// Parses and cross-checks the language, access level, and Kotlin package flags.
    init(_ request: GenerateRequest) throws {
        switch request.language {
        case "swift":
            guard request.kotlinPackage == nil else { throw OperationsError.kotlinPackageRequiresKotlin }
            guard let accessLevel = SwiftAccessLevel(rawValue: request.accessLevel) else {
                throw OperationsError.invalidAccessLevel(request.accessLevel)
            }
            self = .swift(.init(accessLevel: accessLevel))
        case "kotlin":
            guard let visibility = KotlinVisibility(rawValue: request.accessLevel) else {
                throw OperationsError.invalidKotlinAccessLevel(request.accessLevel)
            }
            guard let packageName = request.kotlinPackage else { throw OperationsError.missingKotlinPackage }
            self = .kotlin(.init(packageName: packageName, visibility: visibility))
        default:
            throw OperationsError.invalidLanguage(request.language)
        }
    }

    var languageName: String {
        switch self {
        case .swift: "Swift"
        case .kotlin: "Kotlin"
        }
    }

    /// Kotlin output targets Android, so a plan that lists its `platforms` must include
    /// `android`. An empty `platforms` means "unspecified". The Swift path keeps its original
    /// behavior and never checks `platforms`, so existing plans generate exactly as before.
    func checkPlatforms(_ platforms: [String]) throws {
        guard case .kotlin = self, !platforms.isEmpty, !platforms.contains("android") else { return }
        throw OperationsError.platformNotDeclared(platform: "android", declared: platforms)
    }

    func generate(_ configuration: AnalyticsTrackingConfiguration) throws -> String {
        switch self {
        case let .swift(options):
            try SwiftAnalyticsGenerator().generate(configuration: configuration, options: options)
        case let .kotlin(options):
            try KotlinAnalyticsGenerator().generate(configuration: configuration, options: options)
        }
    }
}
