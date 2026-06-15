public struct SymbolDetails: Sendable {
    public let name: SystemName

    public let baseAvailability: PlatformAvailability
    public let layerSetAvailability: [String: PlatformAvailability]?
    /// Terms that may be used to search for this symbol
    public let searchTerms: Array<String>

    /// The system name that ``name`` is an alias _for_
    public let aliasTarget: SystemName?
    /// The system name that ``name`` is a legacy alias _for_
    public let legacyAliasTarget: SystemName?
}

extension Database {
    public func details(for systemName: SystemName) throws -> SymbolDetails? {
        guard let baseAvailabilityYear: AvailabilityYear = baseAvailability.symbols[systemName] else {
            return nil // not found
        }

        let resolvedBaseAvailability = try baseAvailability.resolve(year: baseAvailabilityYear)

        let resolvedLayerSetAvailability = try layerSetAvailability.symbols[systemName].map { (layerSets: [String: AvailabilityYear]) in
            try layerSets.mapValues { (year: AvailabilityYear) -> PlatformAvailability in
                try layerSetAvailability.resolve(year: year)
            }
        }

        return .init(
            name: systemName,
            baseAvailability: resolvedBaseAvailability,
            layerSetAvailability: resolvedLayerSetAvailability,
            searchTerms: inverseSearchTable[systemName] ?? [],
            aliasTarget: aliases[systemName],
            legacyAliasTarget: legacyAliases[systemName]
        )
    }
}
