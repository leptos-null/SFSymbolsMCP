import Foundation
import SFSymbolsKit
import MCP

@main
struct SFSymbolsMCP {
    /// Resolve the SF Symbols metadata directory from the environment, defaulting to the
    /// installed app. `SF_SYMBOLS_METADATA_PATH` points directly at the Metadata directory;
    /// `SF_SYMBOLS_APP_PATH` points at the `.app` bundle.
    private static func metadataDirectory() -> URL {
        let env: [String: String] = ProcessInfo.processInfo.environment
        if let metadataPath = env["SF_SYMBOLS_METADATA_PATH"], !metadataPath.isEmpty {
            return URL(filePath: metadataPath, directoryHint: .isDirectory)
        }
        let resolvedAppPath: String = if let appPath = env["SF_SYMBOLS_APP_PATH"], !appPath.isEmpty {
            appPath
        } else {
            "/Applications/SF Symbols.app"
        }
        return URL(filePath: resolvedAppPath, directoryHint: .isDirectory)
            .appending(path: "Contents/Resources/Metadata", directoryHint: .isDirectory)
    }

    static func main() async throws {
        let symbolsDatabase = try Database.load(from: self.metadataDirectory())

        let server = Server(
            name: "SFSymbolsMCP", version: "1.0.0",
            capabilities: .init(
                tools: .init(listChanged: false)
            )
        )

        let platformAvailability = JsonSchema.object(
            description: "Maps each platform name to the first OS version the symbol is available on",
            additionalProperties: JsonSchema.string()
        )
        let nameProperty = JsonSchema.string(description: "Symbol or alias name, e.g. \"circle.fill\"")

        let defaultSearchLimit: Int = 25

        let serverTools: [ServerTool] = [
            .init(
                definition: Tool(
                    name: "search",
                    description: "Find SF Symbols whose name, aliases, or search terms contain the query (case-insensitive substring match)",
                    inputSchema: JsonSchema.object(
                        properties: [
                            "query": JsonSchema.string(),
                            "limit": JsonSchema.integer(
                                description: "Maximum number of results to return (default: \(defaultSearchLimit))",
                                minimum: 1
                            ),
                        ],
                        requiredProperties: ["query"]
                    ),
                    annotations: .staticReadOnly,
                    outputSchema: JsonSchema.object(
                        properties: [
                            "names": JsonSchema.array(of: JsonSchema.string())
                        ],
                        requiredProperties: ["names"]
                    )
                )
            ) { arguments in
                let query: String = try arguments.value(for: "query").string()
                let limitValue = arguments.value(for: "limit")
                let limit: Int = if case .null = limitValue.underlying {
                    defaultSearchLimit
                } else {
                    try limitValue.int()
                }
                guard limit > 0 else {
                    return .error("limit must be > 0")
                }

                let searchResults: [Value] = symbolsDatabase
                    .search(for: query)
                    .sorted { lhs, rhs in
                        let lhsCount = lhs.count
                        let rhsCount = rhs.count
                        if lhsCount != rhsCount {
                            // shorter first means closer to the search string
                            return lhsCount < rhsCount
                        }
                        return lhs < rhs
                    }
                    .prefix(limit)
                    .map { .string($0) }
                return try .success([
                    "names": .array(searchResults)
                ])
            },
            .init(
                definition: .init(
                    name: "availability",
                    description: "Look up the platform availability of an SF Symbol",
                    inputSchema: JsonSchema.object(
                        properties: ["name": nameProperty],
                        requiredProperties: ["name"]
                    ),
                    annotations: .staticReadOnly,
                    outputSchema: JsonSchema.object(
                        properties: [
                            "name": JsonSchema.string(description: "The name of the resolved symbol. May differ from the requested name if it was exclusively an alias."),
                            "baseAvailability": platformAvailability,
                            "layerSetAvailability": JsonSchema.object(additionalProperties: platformAvailability),
                            "aliasTarget": JsonSchema.string(description: "The name this symbol is an alias for. Both names render the same glyph, but their availability can differ, so look up the target separately if you need its availability. Absent when this symbol is not an alias."),
                            "legacyAliasTarget": JsonSchema.string(description: "The name this symbol is a legacy alias for. Like \"aliasTarget\", but for legacy (older, deprecated) aliases. Absent when this symbol is not a legacy alias."),
                        ],
                        requiredProperties: ["name", "baseAvailability"]
                    )
                )
            ) { arguments in
                let name = try arguments.value(for: "name").string()

                let details = try symbolsDatabase.detailsResolvingAlias(for: name)
                guard let details else {
                    return .error("No symbol found for: \(name)")
                }

                var output: [String: Value] = [
                    "name": .string(details.name),
                    "baseAvailability": .init(details.baseAvailability),
                ]

                if let layerSetAvailability = details.layerSetAvailability {
                    let layerSetAvailabilityValues: [String: Value] = layerSetAvailability.mapValues { .init($0) }
                    output["layerSetAvailability"] = .object(layerSetAvailabilityValues)
                }

                if let aliasTarget = details.aliasTarget {
                    output["aliasTarget"] = .string(aliasTarget)
                }

                if let legacyAliasTarget = details.legacyAliasTarget {
                    output["legacyAliasTarget"] = .string(legacyAliasTarget)
                }

                return try .success(.object(output))
            },
            .init(
                definition: Tool(
                    name: "aliases",
                    description: "List the alias and legacy alias names that refer to an SF Symbol. An older alias often has wider availability than the name it stands in for, so this can help find a name usable on earlier OS versions.",
                    inputSchema: JsonSchema.object(
                        properties: ["name": nameProperty],
                        requiredProperties: ["name"]
                    ),
                    annotations: .staticReadOnly,
                    outputSchema: JsonSchema.object(
                        properties: [
                            "aliases": JsonSchema.array(of: JsonSchema.string()),
                            "legacyAliases": JsonSchema.array(of: JsonSchema.string()),
                        ],
                        requiredProperties: ["aliases", "legacyAliases"]
                    )
                )
            ) { arguments in
                let name = try arguments.value(for: "name").string()

                return try .success([
                    "aliases": .array(symbolsDatabase.aliases(for: name).map { Value.string($0) }),
                    "legacyAliases": .array(symbolsDatabase.legacyAliases(for: name).map { Value.string($0) }),
                ])
            },
        ]

        // avoid copying the implementation into this closure unnecessarily
        let toolDefinitions: [Tool] = serverTools.map(\.definition)
        await server.withMethodHandler(ListTools.self) { params in
            return .init(tools: toolDefinitions)
        }

        let toolLookup: [String: ServerTool] = serverTools.reduce(into: [:]) { partialResult, serverTool in
            partialResult[serverTool.definition.name] = serverTool
        }

        await server.withMethodHandler(CallTool.self) { params in
            guard let tool = toolLookup[params.name] else {
                return .error("Unknown tool: \(params.name)")
            }
            do {
                let argumentsContainer = ValueObjectContainer(underlying: params.arguments ?? [:])
                return try await tool.implementation(argumentsContainer)
            } catch let error as ValueReadError {
                return .error(error.description)
            } catch let error as AvailabilityResolutionError {
                return .error("Could not resolve availability for release year '\(error.year)'")
            } catch is AliasCycleError {
                return .error("Aliases for the requested symbol form a cycle")
            }
        }

        let transport = StdioTransport()
        try await server.start(transport: transport)
        await server.waitUntilCompleted()
    }
}

private extension Tool.Annotations {
    static let staticReadOnly: Self = .init(readOnlyHint: true, idempotentHint: true, openWorldHint: false)
}

private extension CallTool.Result {
    /// A successful result carrying `output` as both structured content and a JSON text block.
    static func success(_ output: Value) throws -> Self {
        // return both per <https://modelcontextprotocol.io/specification/2025-11-25/server/tools#structured-content>
        let encoder = JSONEncoder()
        let data = try encoder.encode(output)
        let json = String(decoding: data, as: UTF8.self)
        return .init(content: [.text(text: json, annotations: nil, _meta: nil)], structuredContent: Optional.some(output))
    }

    /// A failed result that reports `message` back to the model.
    static func error(_ message: String) -> Self {
        .init(content: [.text(text: message, annotations: nil, _meta: nil)], isError: true)
    }
}

extension Value {
    init(_ dictionary: [String: String]) {
        self = .object(dictionary.mapValues { .string($0) })
    }
}
