import MCP

struct ServerTool {
    let definition: Tool

    let implementation: @Sendable (_ arguments: ValueObjectContainer) async throws -> CallTool.Result
}
