import Foundation

struct ShellResult {
    let status: Int32
    let stdout: String
    let stderr: String
    let timedOut: Bool

    var ok: Bool { status == 0 && !timedOut }

    var combinedOutput: String {
        [stdout, stderr]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }
}

enum Shell {
    /// Runs a short-lived command off the main thread.
    static func run(
        _ executable: String,
        _ arguments: [String],
        timeout: TimeInterval = 20,
        environment: [String: String]? = nil
    ) async -> ShellResult {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: runBlocking(executable, arguments, timeout: timeout, environment: environment))
            }
        }
    }

    /// Runs a short-lived command synchronously. Only call from a background executor.
    static func runSync(
        _ executable: String,
        _ arguments: [String],
        timeout: TimeInterval = 8
    ) -> ShellResult {
        runBlocking(executable, arguments, timeout: timeout, environment: nil)
    }

    private static func runBlocking(
        _ executable: String,
        _ arguments: [String],
        timeout: TimeInterval,
        environment: [String: String]?
    ) -> ShellResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        if let environment {
            var merged = ProcessInfo.processInfo.environment
            merged.merge(environment) { _, new in new }
            process.environment = merged
        }

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe
        process.standardInput = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return ShellResult(status: -1, stdout: "", stderr: error.localizedDescription, timedOut: false)
        }

        let finished = DispatchSemaphore(value: 0)
        var timedOut = false
        let lock = NSLock()

        process.terminationHandler = { _ in finished.signal() }

        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout) {
            lock.lock()
            let stillRunning = process.isRunning
            if stillRunning {
                timedOut = true
                process.terminate()
            }
            lock.unlock()
        }

        // Drain pipes before waiting so large outputs cannot fill the pipe buffer.
        var outData = Data()
        var errData = Data()
        let readGroup = DispatchGroup()
        readGroup.enter()
        DispatchQueue.global(qos: .utility).async {
            outData = outPipe.fileHandleForReading.readDataToEndOfFile()
            readGroup.leave()
        }
        readGroup.enter()
        DispatchQueue.global(qos: .utility).async {
            errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            readGroup.leave()
        }

        let waitResult = finished.wait(timeout: .now() + timeout + 2)
        if waitResult == .timedOut {
            lock.lock()
            timedOut = true
            lock.unlock()
            if process.isRunning { process.terminate() }
            _ = finished.wait(timeout: .now() + 1)
        }
        readGroup.wait()

        let status = process.isRunning ? -2 : process.terminationStatus
        let out = String(decoding: outData, as: UTF8.self)
        let err = String(decoding: errData, as: UTF8.self)
        return ShellResult(status: status, stdout: out, stderr: err, timedOut: timedOut)
    }
}

// MARK: - defaults helpers

enum Prefs {
    static func readBool(domain: String, key: String, defaultValue: Bool) -> Bool {
        let result = Shell.runSync("/usr/bin/defaults", ["read", domain, key])
        guard result.ok else { return defaultValue }
        let value = result.stdout.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if ["1", "true", "yes"].contains(value) { return true }
        if ["0", "false", "no"].contains(value) { return false }
        return defaultValue
    }

    static func readString(domain: String, key: String) -> String? {
        let result = Shell.runSync("/usr/bin/defaults", ["read", domain, key])
        guard result.ok else { return nil }
        return result.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func writeBool(domain: String, key: String, value: Bool) async throws {
        let result = await Shell.run("/usr/bin/defaults", ["write", domain, key, "-bool", value ? "true" : "false"])
        guard result.ok else {
            let detail = result.combinedOutput.isEmpty
                ? L10n.t("prefs.writeFailed.fallback")
                : result.combinedOutput
            throw SwitchError(L10n.f("prefs.writeFailed", detail))
        }
    }
}

// MARK: - Error mapping

enum AppleScriptErrorMapper {
    static func message(for result: ShellResult, fallback: String, permissionLink: URL? = PermissionLinks.automation) -> String {
        let text = result.combinedOutput
        let lower = text.lowercased()
        // Match the raw system output; these literals are not display text.
        if lower.contains("-1743") || lower.contains("not authorized") || lower.contains("未获得授权") || lower.contains("不允许") {
            return L10n.t("appleScript.error.permission")
        }
        if lower.contains("-128") || lower.contains("user canceled") || lower.contains("用户取消") || lower.contains("取消") {
            return L10n.t("appleScript.error.cancelled")
        }
        if lower.contains("-600") || lower.contains("isn’t running") || lower.contains("isn't running") || lower.contains("未运行") {
            return L10n.t("appleScript.error.systemEventsNotRunning")
        }
        if result.timedOut {
            return L10n.t("appleScript.error.timeout")
        }
        let detail = text.isEmpty ? fallback : text
        return L10n.f("appleScript.error.fallback", fallback, detail)
    }
}
