import Foundation

/// The name used to refer to a symbol, such as `circle.fill`.
public typealias SystemName = String

/// A queryable snapshot of the SF Symbols catalog.
///
/// Load a database from the SF Symbols app's metadata with ``load(from:)``, then look up
/// symbols by name with ``details(for:)`` or find symbols matching a query with ``search(for:)``.
public struct Database: Sendable {
    /// Availability of each symbol, keyed by ``SystemName``.
    public let baseAvailability: NameAvailability
    /// Availability of each symbol's individual layer sets, keyed by ``SystemName``.
    public let layerSetAvailability: LayerSetAvailability

    /// Maps an alias to the ``SystemName`` it stands in for.
    public let aliases: [SystemName: SystemName]
    /// Maps a legacy alias to the ``SystemName`` it stands in for.
    public let legacyAliases: [SystemName: SystemName]

    /// Maps a ``SystemName`` to the terms that ``search(for:)`` will match it on.
    public let inverseSearchTable: [SystemName: Array<String>]
}

public extension Database {
    private static func readPlist<T: Decodable>(in directory: URL, name: String, decoder: PropertyListDecoder) throws -> T {
        let url = directory.appending(component: name, directoryHint: .notDirectory)
        let data = try Data(contentsOf: url)
        let decoded = try decoder.decode(T.self, from: data)
        return decoded
    }

    /// Loads a database from a directory of SF Symbols metadata.
    ///
    /// Pass the `Metadata` directory bundled with the SF Symbols app, for example
    /// `"/Applications/SF Symbols.app/Contents/Resources/Metadata"`.
    ///
    /// - Parameter url: The directory containing the metadata files to read.
    /// - Returns: A database populated from the metadata in `url`.
    /// - Throws: An error if any expected metadata file is missing or cannot be decoded.
    static func load(from url: URL) throws -> Self {
        let decoder = PropertyListDecoder()

        let baseAvailability: NameAvailability = try readPlist(in: url, name: "name_availability.plist", decoder: decoder)
        let layerSetAvailability: LayerSetAvailability = try readPlist(in: url, name: "layerset_availability.plist", decoder: decoder)

        let aliases: [SystemName: SystemName] = try readPlist(in: url, name: "name_aliases.strings", decoder: decoder)
        let legacyAliases: [SystemName: SystemName] = try readPlist(in: url, name: "legacy_aliases.strings", decoder: decoder)

        let inverseSearchTable: [SystemName: Array<String>] = try readPlist(in: url, name: "symbol_search.plist", decoder: decoder)

        return .init(
            baseAvailability: baseAvailability,
            layerSetAvailability: layerSetAvailability,
            aliases: aliases,
            legacyAliases: legacyAliases,
            inverseSearchTable: inverseSearchTable
        )
    }
}

extension Database {
    /// The names for which ``details(for:)`` returns non-nil
    ///
    /// - Note: ``details(for:)`` may still `throw`
    ///
    /// Some aliases may not be included in this collection
    public var allSystemNames: some Collection<SystemName> {
        baseAvailability.symbols.keys
    }
}

extension Database {
    private static func keys(in table: [SystemName: SystemName], mappingTo systemName: SystemName) -> [SystemName] {
        table
            .filter { $0.value == systemName }
            .map(\.key)
    }

    /// Returns the aliases that point at the given symbol.
    ///
    /// This is the reverse of the ``aliases`` table: it finds every alias whose target is
    /// `systemName`, rather than the target of an alias.
    ///
    /// - Parameter systemName: The symbol to find aliases for.
    /// - Returns: The alias names that stand in for `systemName`, or an empty array if there are none.
    public func aliases(for systemName: SystemName) -> [SystemName] {
        Self.keys(in: aliases, mappingTo: systemName)
    }

    /// Returns the legacy aliases that point at the given symbol.
    ///
    /// This is the reverse of the ``legacyAliases`` table: it finds every legacy alias whose target
    /// is `systemName`, rather than the target of a legacy alias.
    ///
    /// - Parameter systemName: The symbol to find legacy aliases for.
    /// - Returns: The legacy alias names that stand in for `systemName`, or an empty array if there are none.
    public func legacyAliases(for systemName: SystemName) -> [SystemName] {
        Self.keys(in: legacyAliases, mappingTo: systemName)
    }
}

extension Database {
    /// Returns the symbols matching the given query.
    ///
    /// Matching is case-insensitive and by substring. A symbol is included when `query` appears in
    /// its name, in an alias or legacy alias name, or in one of its search terms. The result may
    /// therefore contain alias names in addition to canonical symbol names.
    ///
    /// - Parameter query: The text to match against.
    /// - Returns: The matching symbol and alias names, in no particular order.
    public func search(for query: String) -> Set<SystemName> {
        let lowercasedQuery = query.lowercased()

        var result: Set<SystemName> = []

        func insertMatchingNames<S: Sequence>(in names: S) where S.Element == String {
            for name in names where name.contains(lowercasedQuery) {
                result.insert(name)
            }
        }
        // symbol names (in my testing) never have uppercase characters
        insertMatchingNames(in: baseAvailability.symbols.keys)
        insertMatchingNames(in: legacyAliases.keys)
        insertMatchingNames(in: aliases.keys)

        for (systemName, searchTerms) in inverseSearchTable {
            let isMatch: Bool = searchTerms.contains { searchTerm in
                // a few search terms do have uppercase characters, so
                // we need to lowercase them first
                // (the SF Symbols v7.2 app seems to miss this case)
                searchTerm.lowercased().contains(lowercasedQuery)
            }
            guard isMatch else { continue }
            result.insert(systemName)
        }

        return result
    }
}
