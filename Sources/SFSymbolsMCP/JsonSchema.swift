import MCP

/// Minimal helpers for building JSON Schema documents as MCP `Value`s
///
/// per <https://json-schema.org/draft/2020-12/schema>
enum JsonSchema {
    /// An `integer` schema, optionally bounded by `minimum` and/or `maximum` (both inclusive).
    static func integer(description: String? = nil, minimum: Int? = nil, maximum: Int? = nil) -> Value {
        var fields: [String: Value] = [:]
        if let minimum {
            fields["minimum"] = .int(minimum)
        }
        if let maximum {
            fields["maximum"] = .int(maximum)
        }
        return make(type: "integer", description: description, fields: fields)
    }

    /// A `string` schema.
    static func string(description: String? = nil) -> Value {
        make(type: "string", description: description)
    }

    /// An `array` schema whose elements conform to `items`.
    static func array(of items: Value, description: String? = nil) -> Value {
        make(type: "array", description: description, fields: ["items": items])
    }

    /// An `object` schema.
    ///
    /// - Parameters:
    ///   - properties: The schema for each named property.
    ///   - requiredProperties: The names of properties that must be present.
    ///   - additionalProperties: The schema that any property not listed in `properties` must satisfy.
    static func object(
        description: String? = nil,
        properties: [String: Value] = [:],
        requiredProperties: [String] = [],
        additionalProperties: Value? = nil
    ) -> Value {
        var fields: [String: Value] = [:]
        if !properties.isEmpty {
            fields["properties"] = .object(properties)
        }
        if !requiredProperties.isEmpty {
            fields["required"] = .array(requiredProperties.map(Value.string))
        }
        if let additionalProperties {
            fields["additionalProperties"] = additionalProperties
        }
        return make(
            type: "object",
            description: description,
            fields: fields
        )
    }

    private static func make(type: Value, description: String? = nil, fields: [String: Value] = [:]) -> Value {
        var schema: [String: Value] = fields

        schema["type"] = type
        if let description {
            schema["description"] = .string(description)
        }
        return .object(schema)
    }
}
