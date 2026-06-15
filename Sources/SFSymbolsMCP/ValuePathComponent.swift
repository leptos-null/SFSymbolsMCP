// based off of
// <https://github.com/leptos-null/XCUIAgent/blob/592dc4c40d47ff7aff8ef0d9d9ab847cabaca431/Sources/XCUIAgent/Protobuf/ProtobufValuePathComponent.swift>

enum ValuePathComponent: Hashable, Sendable {
    case key(String)
    case index(Int)
}

extension ValuePathComponent {
    static func description<S: Sequence>(for path: S) -> String where S.Element == Self {
        path.reduce(into: "") { partialResult, pathComponent in
            switch pathComponent {
            case .key(let key):
                if !partialResult.isEmpty {
                    partialResult.append(".")
                }
                partialResult.append(key)
            case .index(let index):
                partialResult.append("[")
                partialResult.append(String(index))
                partialResult.append("]")
            }
        }
    }
}
