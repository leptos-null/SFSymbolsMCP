import Foundation

public typealias SystemName = String

public struct Database: Sendable {
    public let baseAvailability: NameAvailability
    public let layerSetAvailability: LayerSetAvailability

    public let aliases: [SystemName: SystemName]
    public let legacyAliases: [SystemName: SystemName]

    /// System name to search terms
    public let inverseSearchTable: [SystemName: Array<String>]
}

public extension Database {
    private static func readPlist<T: Decodable>(in directory: URL, name: String, decoder: PropertyListDecoder) throws -> T {
        let url = directory.appending(component: name, directoryHint: .notDirectory)
        let data = try Data(contentsOf: url)
        let decoded = try decoder.decode(T.self, from: data)
        return decoded
    }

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
    private static func keys(in table: [SystemName: SystemName], mappingTo systemName: SystemName) -> [SystemName] {
        table
            .filter { $0.value == systemName }
            .map(\.key)
    }

    public func aliases(for systemName: SystemName) -> [SystemName] {
        Self.keys(in: aliases, mappingTo: systemName)
    }

    public func legacyAliases(for systemName: SystemName) -> [SystemName] {
        Self.keys(in: legacyAliases, mappingTo: systemName)
    }
}

extension Database {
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
