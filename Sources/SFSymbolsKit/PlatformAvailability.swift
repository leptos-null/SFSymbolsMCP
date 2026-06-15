/// A set of platforms, each mapped to the first OS version that provides the availability.
public typealias PlatformAvailability = [String: String] // opaque since we don't have much interest in consuming this information ourselves

/// An identifier for an SF Symbols release, used to look up a ``PlatformAvailability``.
public typealias AvailabilityYear = String

/// Availability information for SF Symbols, indexed by name.
public struct NameAvailability: Codable, Sendable {
    enum CodingKeys: String, CodingKey {
        case symbols
        case availabilityResolver = "year_to_release"
    }

    let symbols: [SystemName: AvailabilityYear]
    let availabilityResolver: [AvailabilityYear: PlatformAvailability]

    /// Resolves an availability year to the platforms and versions it corresponds to.
    ///
    /// - Parameter year: The availability year to resolve.
    /// - Returns: The platform availability for `year`.
    public func resolve(year: AvailabilityYear) throws(AvailabilityResolutionError) -> PlatformAvailability {
        guard let resolved = availabilityResolver[year] else {
            throw .init(year: year)
        }
        return resolved
    }
}

/// Availability information for the individual layer sets of SF Symbols, indexed by name.
public struct LayerSetAvailability: Codable, Sendable {
    enum CodingKeys: String, CodingKey {
        case symbols
        case availabilityResolver = "year_to_release"
    }

    let symbols: [SystemName: [String: AvailabilityYear]]
    let availabilityResolver: [AvailabilityYear: PlatformAvailability]

    /// Resolves an availability year to the platforms and versions it corresponds to.
    ///
    /// - Parameter year: The availability year to resolve.
    /// - Returns: The platform availability for `year`.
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
