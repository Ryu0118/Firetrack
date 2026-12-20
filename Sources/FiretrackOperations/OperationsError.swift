import FiretrackConfiguration
import Foundation

enum OperationsError: Error, CustomStringConvertible {
    case validationFailed([AnalyticsConfigurationValidationError])
    case invalidAccessLevel(String)
    case outputExists(String)
    case invalidLanguage(String)
    case invalidKotlinAccessLevel(String)
    case missingKotlinPackage
    case kotlinPackageRequiresKotlin
    case platformNotDeclared(platform: String, declared: [String])

    var description: String {
        switch self {
        case let .validationFailed(errors):
            "analytics tracking plan is invalid:\n" + errors.map { "  - \($0)" }.joined(separator: "\n")
        case let .invalidAccessLevel(value):
            "invalid access level: \(value). Use public, package, or internal."
        case let .outputExists(path):
            "output exists: \(path). Pass --overwrite to replace it."
        case let .invalidLanguage(value):
            "invalid language: \(value). Use swift or kotlin."
        case let .invalidKotlinAccessLevel(value):
            "invalid access level for Kotlin: \(value). Use public or internal."
        case .missingKotlinPackage:
            "--kotlin-package is required with --language kotlin."
        case .kotlinPackageRequiresKotlin:
            "--kotlin-package is only valid with --language kotlin."
        case let .platformNotDeclared(platform, declared):
            "platforms is [\(declared.joined(separator: ", "))] and does not include \(platform). "
                + "Add \(platform) to platforms, or remove platforms to generate for any target."
        }
    }
}

enum ConfigurationValidationGate {
    static func validate(_ configuration: AnalyticsTrackingConfiguration) throws {
        let report = AnalyticsConfigurationValidator.validate(configuration)
        if !report.isValid {
            throw OperationsError.validationFailed(report.errors)
        }
    }
}
