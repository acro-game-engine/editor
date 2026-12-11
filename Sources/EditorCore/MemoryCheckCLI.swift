import Engine
import Foundation

/// `Editor --memory-check <project> [--platform macos|linux|windows|web|default] [--json]`: the
/// project's assets estimated against its memory budgets, without a window, for CI. Exit code 0
/// when every budget holds, 3 when one is over, 1 on errors.
public enum MemoryCheckCLI {
    public static let usage = """
        Editor --memory-check <project> [--platform macos|linux|windows|web|default] [--json]

        Loads every asset of the project (importing what isn't in Library/ yet), estimates its memory by asset type
        (textures as --cook compresses them) and checks it against Project.json "memory": {"budgets": {...}} for
        --platform (default: every platform with a budget of its own, else this machine's). Prints one line per budget
        gone over; --json prints memory.check's result instead. Exit code 0 when everything fits, 3 when a budget is over.
        """

    /// The exit code when a budget is over.
    public static let overBudgetStatus: Int32 = 3

    public static func handles(_ arguments: [String]) -> Bool { arguments.first == "--memory-check" }

    @MainActor
    public static func run(_ arguments: [String], output: (String) -> Void = { print($0) }) -> Int32 {
        var rest = arguments.dropFirst()
        guard let path = rest.popFirst(), !path.hasPrefix("-") else {
            output(usage)
            return 1
        }
        var platform: String?
        var json = false
        while let argument = rest.popFirst() {
            switch argument {
            case "--platform":
                guard let value = rest.popFirst() else { output("--platform needs a value"); return 1 }
                platform = value
            case "--json": json = true
            case "--help", "-h": output(usage); return 0
            default: output("Unknown option '\(argument)'\n\n\(usage)"); return 1
            }
        }
        do {
            let (assets, scan) = try AssetDatabase.open(projectAt: URL(fileURLWithPath: path))
            if !json { for warning in scan.warnings { output("warning: \(warning)") } }
            let settings = assets.memoryBudgets
            if let problem = settings.validationError() { output("error: \(problem)"); return 1 }
            let platforms: [String]
            if let platform {
                guard platform == MemoryBudgetSettings.defaultKey || CookPlatform(rawValue: platform) != nil else {
                    output("--platform must be one of \(CookPlatform.allCases.map(\.rawValue).joined(separator: ", ")) or default")
                    return 1
                }
                platforms = [platform]
            } else {
                platforms = MemoryBudgetCheckRun.platforms(settings)
            }
            let results = MemoryBudgetCheckRun.check(assets, platforms: platforms)
            let ok = results.allSatisfy(\.overBudget.isEmpty)
            if json {
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                output(String(decoding: try encoder.encode(MemoryCheckCommand.Result(platforms: results, ok: ok)), as: UTF8.self))
            } else {
                if settings.budgets.isEmpty { output("\(assets.project.name) has no memory budgets (Project.json \"memory\": {\"budgets\": ...})") }
                for result in results {
                    output("\(result.platform): GPU " + String(format: "%.1f", result.gpuMB) + " MB, CPU " + String(format: "%.1f", result.cpuMB)
                           + " MB (estimated from \(assets.allRecords.count) assets)")
                    for violation in result.overBudget { output("over budget: " + violation.message) }
                }
                output(ok ? "Memory budgets: OK" : "Memory budgets: \(results.reduce(0) { $0 + $1.overBudget.count }) over")
            }
            return ok ? 0 : overBudgetStatus
        } catch {
            output("error: \(error)")
            return 1
        }
    }
}
