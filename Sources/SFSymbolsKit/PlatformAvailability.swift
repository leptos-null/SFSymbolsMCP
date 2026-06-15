// opaque since we don't have much interest in consuming this information ourselves
public typealias PlatformAvailability = [String: String]

public typealias AvailabilityYear = String

public struct NameAvailability: Codable, Sendable {
    enum CodingKeys: String, CodingKey {
        case symbols
        case availabilityResolver = "year_to_release"
    }

    let symbols: [SystemName: AvailabilityYear]
    let availabilityResolver: [AvailabilityYear: PlatformAvailability]

    public func resolve(year: AvailabilityYear) throws(AvailabilityResolutionError) -> PlatformAvailability {
        guard let resolved = availabilityResolver[year] else {
            throw .init(year: year)
        }
        return resolved
    }
}

public struct LayerSetAvailability: Codable, Sendable {
    enum CodingKeys: String, CodingKey {
        case symbols
        case availabilityResolver = "year_to_release"
    }

    let symbols: [SystemName: [String: AvailabilityYear]]
    let availabilityResolver: [AvailabilityYear: PlatformAvailability]

    public func resolve(year: AvailabilityYear) throws(AvailabilityResolutionError) -> PlatformAvailability {
        guard let resolved = availabilityResolver[year] else {
            throw .init(year: year)
        }
        return resolved
    }
}

/// Failed to resolve an ``AvailabilityYear`` to a ``PlatformAvailability``
public struct AvailabilityResolutionError: Swift.Error {
    public let year: AvailabilityYear
}
