import MCP

// based off of
// <https://github.com/leptos-null/XCUIAgent/blob/592dc4c40d47ff7aff8ef0d9d9ab847cabaca431/Sources/XCUIAgent/Protobuf/ProtobufStructContainer.swift>

struct ValueObjectContainer: Sendable {
    let underlying: [String: Value]

    let path: [ValuePathComponent]

    init(underlying: [String: Value], path: [ValuePathComponent] = []) {
        self.underlying = underlying
        self.path = path
    }

    func value(for key: String) -> ValueContainer {
        let underlyingValue = underlying[key] ?? .null
        var newPath = path
        newPath.append(.key(key))
        return .init(underlying: underlyingValue, path: newPath)
    }
}

enum ValueType: Hashable, Sendable {
    case null
    case bool
    case int
    case double
    case string
    case data
    case array
    case object

    init(of value: Value) {
        switch value {
        case .null: self = .null
        case .bool: self = .bool
        case .int: self = .int
        case .double: self = .double
        case .string: self = .string
        case .data: self = .data
        case .array: self = .array
        case .object: self = .object
        }
    }
}

struct ValueContainer: Sendable {
    let underlying: Value

    let path: [ValuePathComponent]
}

struct ValueReadError: Swift.Error, Sendable {
    let expected: ValueType
    let found: Value

    let path: [ValuePathComponent]
}

extension ValueContainer {
    func bool() throws(ValueReadError) -> Bool {
        guard case .bool(let bool) = underlying else {
            throw .init(expected: .bool, found: underlying, path: path)
        }
        return bool
    }

    func int() throws(ValueReadError) -> Int {
        guard case .int(let int) = underlying else {
            throw .init(expected: .int, found: underlying, path: path)
        }
        return int
    }

    func double() throws(ValueReadError) -> Double {
        guard case .double(let double) = underlying else {
            throw .init(expected: .double, found: underlying, path: path)
        }
        return double
    }

    func string() throws(ValueReadError) -> String {
        guard case .string(let string) = underlying else {
            throw .init(expected: .string, found: underlying, path: path)
        }
        return string
    }

    func array() throws(ValueReadError) -> [Self] {
        guard case .array(let array) = underlying else {
            throw .init(expected: .array, found: underlying, path: path)
        }
        return array.enumerated().map { (offset, element) in
            var newPath = path
            newPath.append(.index(offset))
            return .init(underlying: element, path: newPath)
        }
    }

    func object() throws(ValueReadError) -> ValueObjectContainer {
        guard case .object(let dictionary) = underlying else {
            throw .init(expected: .object, found: underlying, path: path)
        }
        return .init(underlying: dictionary, path: path)
    }
}

extension ValueReadError: CustomStringConvertible {
    var description: String {
        let stringyPath = ValuePathComponent.description(for: path)

        if case .null = found {
            return "missing '\(stringyPath)' parameter"
        }
        return "expected \(expected) at '\(stringyPath)', found \(ValueType(of: found))"
    }
}
