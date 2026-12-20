import Foundation

package extension AnalyticsTrackingConfiguration {
    /// An event's parameters merged over their `global_parameters` definitions, sorted by name
    /// so every generator emits them in the same deterministic order.
    func effectiveParameters(
        for event: AnalyticsEventConfiguration,
    ) -> [(key: String, value: AnalyticsParameterConfiguration)] {
        event.parameters
            .map { name, parameter in
                (name, globalParameters[name]?.merging(parameter) ?? parameter)
            }
            .sorted { $0.key < $1.key }
    }
}
