// GymNerd · AI · Agent 工具执行器
import Foundation

struct AgentToolExecutor {
    let tools: [AgentTool]

    func execute(named name: String, arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        guard let tool = tools.first(where: { $0.name == name }) else {
            throw LLMError.invalidResponse("未找到工具 \(name)")
        }
        return try await tool.execute(arguments: arguments, context: context)
    }

    var definitions: [AgentToolDefinition] {
        tools.map(\.definition)
    }
}
