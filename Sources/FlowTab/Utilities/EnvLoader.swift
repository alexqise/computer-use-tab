import Foundation

struct EnvLoader {
    /// Loads key-value pairs from a .env file. Falls back to process environment.
    static func load(from path: String? = nil) {
        let envPath = path ?? findEnvFile()
        guard let envPath = envPath,
              let contents = try? String(contentsOfFile: envPath, encoding: .utf8) else {
            print("[FlowTab] No .env file found")
            return
        }

        print("[FlowTab] Loading .env from: \(envPath)")
        var count = 0
        for line in contents.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }

            let parts = trimmed.split(separator: "=", maxSplits: 1)
            guard parts.count == 2 else { continue }

            let key = String(parts[0]).trimmingCharacters(in: .whitespaces)
            let value = String(parts[1]).trimmingCharacters(in: .whitespaces)
                .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))

            setenv(key, value, 1)
            count += 1
            print("[FlowTab] Loaded env: \(key)=\(value.prefix(8))...")
        }
        print("[FlowTab] Loaded \(count) env var(s)")
    }

    private static func findEnvFile() -> String? {
        // Check next to the executable, then working directory
        let candidates = [
            Bundle.main.bundlePath + "/../.env",
            FileManager.default.currentDirectoryPath + "/.env",
        ]
        return candidates.first { FileManager.default.fileExists(atPath: $0) }
    }
}
