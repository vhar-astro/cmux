import Foundation

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

enum CLIPlatformCompat {
    static func currentExecutableURL() -> URL? {
#if canImport(Darwin)
        var size: UInt32 = 0
        _ = _NSGetExecutablePath(nil, &size)
        if size > 0 {
            var buffer = Array<CChar>(repeating: 0, count: Int(size))
            if _NSGetExecutablePath(&buffer, &size) == 0 {
                return URL(fileURLWithPath: String(cString: buffer)).standardizedFileURL
            }
        }
#else
        let procSelf = "/proc/self/exe"
        if let resolved = try? FileManager.default.destinationOfSymbolicLink(atPath: procSelf),
           !resolved.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return URL(fileURLWithPath: resolved).standardizedFileURL
        }
#endif
        return Bundle.main.executableURL?.standardizedFileURL
    }

    static func fileModificationTime(_ status: stat) -> TimeInterval {
#if canImport(Darwin)
        return TimeInterval(status.st_mtimespec.tv_sec)
            + TimeInterval(status.st_mtimespec.tv_nsec) / 1_000_000_000
#else
        return TimeInterval(status.st_mtim.tv_sec)
            + TimeInterval(status.st_mtim.tv_nsec) / 1_000_000_000
#endif
    }

    static func randomHex(byteCount: Int) -> String {
        var generator = SystemRandomNumberGenerator()
        return (0..<byteCount).map { _ in
            let value = UInt8.random(in: UInt8.min...UInt8.max, using: &generator)
            return String(format: "%02x", value)
        }.joined()
    }

    static func closeFileDescriptor(_ fd: Int32) {
        _ = close(fd)
    }

    static func connectSocket(
        _ fd: Int32,
        _ address: UnsafePointer<sockaddr>,
        _ length: socklen_t
    ) -> Int32 {
        connect(fd, address, length)
    }

    static func writeBytes(
        _ fd: Int32,
        _ buffer: UnsafeRawPointer,
        _ count: Int
    ) -> Int {
        write(fd, buffer, count)
    }

    static func readBytes(
        _ fd: Int32,
        _ buffer: UnsafeMutableRawPointer,
        _ count: Int
    ) -> Int {
        read(fd, buffer, count)
    }

    static func bindSocket(
        _ fd: Int32,
        _ address: UnsafePointer<sockaddr>,
        _ length: socklen_t
    ) -> Int32 {
        bind(fd, address, length)
    }

    static func killProcess(_ pid: Int32, signal: Int32) -> Int32 {
        kill(pid, signal)
    }
}
