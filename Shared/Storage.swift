import Foundation
import Darwin
import OSLog

extension PauseState {
    var off: Bool { phase == Int64(PA_OFF) }
    var normal: Bool { phase == Int64(PA_PLAY) }
    var locked: Bool { pa_locked(self) != 0 }
    var total: Int64 { offset + threshold }
    var key: String { "\(generation)-\(phase)-\(start)-\(extra)-\(threshold)" }
    var title: String {
        switch Int(phase) {
        case Int(PA_PLAY): return "可以使用"
        case Int(PA_EXTRA): return "延長時間"
        case Int(PA_LONG): return "家長已核准"
        case Int(PA_REPAY): return "補足休息"
        case Int(PA_REST), Int(PA_LONG_REST): return "眼睛休息中"
        default: return "尚未啟用"
        }
    }
}

enum Disk {
    static let log = Logger(subsystem: "local.pause", category: "cycle")
    static var now: Int64 { Int64(Date().timeIntervalSince1970) }
    static var folder: URL? {
        guard let id = Bundle.main.object(forInfoDictionaryKey:"PauseGroup") as? String else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
    }
    enum Issue: Error { case group, busy, corrupt }
    static func read() throws -> PauseState {
        guard let dir = folder else { throw Issue.group }
        let file = dir.appendingPathComponent("v1.bin")
        let data: Data
        do { data = try Data(contentsOf: file) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile { return PauseState() }
        guard data.count == MemoryLayout<PauseState>.size else { throw Issue.corrupt }
        var s = PauseState()
        _ = withUnsafeMutableBytes(of: &s) { data.copyBytes(to: $0) }
        guard pa_valid(s) != 0 else { throw Issue.corrupt }
        return s
    }
    // Hold the interprocess lock only over the read/modify/write. No system IPC under lock.
    static func change(_ body: (PauseState) -> PauseState) throws -> (PauseState, PauseState) {
        guard let dir = folder else { throw Issue.group }
        let file = dir.appendingPathComponent("v1.bin")
        let fd = open(dir.appendingPathComponent("v1.lock").path, O_CREAT | O_RDWR, 0o600)
        guard fd >= 0 else { throw Issue.busy }
        defer { close(fd) }
        guard flock(fd, LOCK_EX) == 0 else { throw Issue.busy }
        defer { _ = flock(fd, LOCK_UN) }
        var old: PauseState
        do { old = try read() }
        catch Issue.corrupt {
            log.error("Invalid state. Releasing local restrictions until setup is restored.")
            old = PauseState()
            old.generation = now
            old = pa_step(old, Int32(PA_STOP), now, 0, 0)
            let bytes = withUnsafeBytes(of:&old) { Data($0) }
            try bytes.write(to:file, options:[.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            return (PauseState(),old)
        }
        var next = body(old)
        if next.version > 0 {
            guard pa_valid(next) != 0 else { throw Issue.corrupt }
            let bytes = withUnsafeBytes(of:&next) { Data($0) }
            try bytes.write(to:file, options:[.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
        return (old,next)
    }
    static func clock(_ t: Int64) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from:Date(timeIntervalSince1970:Double(t)))
    }
}
