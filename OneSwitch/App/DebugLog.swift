import Foundation

enum DebugLog {
    private static let url = URL(fileURLWithPath: "/tmp/oneswitch-debug.log")
    private static let queue = DispatchQueue(label: "oneswitch.debug.log")

    static func write(_ message: String) {
        #if DEBUG
        queue.async {
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm:ss.SSS"
            let line = "[\(formatter.string(from: Date()))] \(message)\n"
            if let data = line.data(using: .utf8) {
                if FileManager.default.fileExists(atPath: url.path) {
                    if let handle = try? FileHandle(forWritingTo: url) {
                        handle.seekToEndOfFile()
                        handle.write(data)
                        try? handle.close()
                    }
                } else {
                    try? data.write(to: url)
                }
            }
        }
        #endif
    }
}
