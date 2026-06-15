/// The resolved information about a single symbol.
public struct SymbolDetails: Sendable {
    /// The name of the symbol these details describe.
    public let name: SystemName

    /// The platforms and versions the symbol is available on.
    public let baseAvailability: PlatformAvailability
    /// The availability of each of the symbol's layer sets, keyed by layer set name,
    /// or `nil` if the symbol has no per-layer-set availability.
    public let layerSetAvailability: [String: PlatformAvailability]?
    /// Terms that may be used to search for this symbol.
    public let searchTerms: Array<String>

    /// The system name that ``name`` is an alias _for_, or `nil` if ``name`` is not an alias.
    public let aliasTarget: SystemName?
    /// The system name that ``name`` is a legacy alias _for_, or `nil` if ``name`` is not a legacy alias.
    public let legacyAliasTarget: SystemName?
}

extension Database {
    /// Returns the details for the given symbol.
    ///
    /// Only canonical symbol names are resolved. Passing an alias name returns `nil`; look the
    /// alias up in ``aliases`` (or ``legacyAliases``) to find the canonical name first.
    ///
    /// - Parameter systemName: The symbol to look up.
    /// - Returns: The symbol's details, or `nil` if no symbol with that name exists.
    /// - Throws: ``AvailabilityResolutionError`` if the symbol references an availability year
    ///   that the database cannot resolve.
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

extension Database {
    /// Returns the details for the given symbol, following aliases until a canonical symbol is reached.
    ///
    /// Unlike ``details(for:)``, this resolves through ``aliases`` and ``legacyAliases``: if
    /// `systemName` is an alias, its target is looked up, and so on until a canonical symbol is
    /// found. The returned details describe that resolved symbol, so ``SymbolDetails/name`` may
    /// differ from `systemName`.
    ///
    /// - Parameter systemName: The symbol or alias to look up.
    /// - Returns: The resolved symbol's details, or `nil` if the name does not resolve to a symbol.
    /// - Throws: ``AliasCycleError`` if the aliases form a cycle, or ``AvailabilityResolutionError``
    ///   if the resolved symbol references an availability year that the database cannot resolve.
    public func detailsResolvingAlias(for systemName: SystemName) throws -> SymbolDetails? {
        var head: SystemName = systemName
        var seen: Set<SystemName> = []

        while true {
            if seen.contains(head) {
                throw AliasCycleError()
            }

            let details = try self.details(for: head)
            if let details {
                return details
            }

            seen.insert(head)

            if let resolvedAlias = aliases[head] {
                head = resolvedAlias
                continue
            }
            if let resolvedAlias = legacyAliases[head] {
                head = resolvedAlias
                continue
            }
            // not a known name/ alias
            return nil
        }
    }
}

public struct AliasCycleError: Swift.Error {
}
