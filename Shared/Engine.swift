import Foundation
import DeviceActivity
import ManagedSettings
import BackgroundTasks
import OSLog

struct Request {
    let id: DeviceActivityName
    let schedule: DeviceActivitySchedule
    var events: [DeviceActivityEvent.Name: DeviceActivityEvent] = [:]

    init(_ tag: String, _ start: Int64, count: Int = 0, length: Int64 = 86399) {
        id = DeviceActivityName("pp.\(tag).\(start)")
        func parts(_ time: Int64) -> DateComponents {
            Calendar.current.dateComponents([.year,.month,.day,.hour,.minute,.second],
                from: Date(timeIntervalSince1970:Double(time)))
        }
        schedule = DeviceActivitySchedule(intervalStart:parts(start), intervalEnd:parts(start+length), repeats:false)
        for n in 0..<count {
            events[DeviceActivityEvent.Name("m\(n+1)")] = DeviceActivityEvent(
                applications: [], categories: [], webDomains: [],
                threshold: DateComponents(minute:n+1), includesPastActivity:false)
        }
    }
    init() {
        id = DeviceActivityName("pp.daily")
        schedule = DeviceActivitySchedule(intervalStart:DateComponents(hour:5,minute:0),
            intervalEnd:DateComponents(hour:4,minute:59,second:59), repeats:true)
    }
    func matches(_ center: DeviceActivityCenter) -> Bool {
        // The absolute start is in the ID. Ignore harmless Calendar component normalization.
        guard let current = center.schedule(for:id), current.repeats == schedule.repeats else { return false }
        let saved = center.events(for:id)
        return events.count == saved.count && events.allSatisfy { saved[$0.key] == $0.value }
    }
}

enum Engine {
    static var taskID: String {
        (Bundle.main.object(forInfoDictionaryKey: "PauseRefresh") as? String) ?? "local.pause.refresh"
    }
    static let queue = DispatchQueue(label:"pause.check", qos:.userInitiated)
    static let store = ManagedSettingsStore(named: ManagedSettingsStore.Name("pause"))
    static func plans(_ s: PauseState, _ now: Int64) -> [Request] {
        if s.off { return [] }
        let g = s.generation
        var list = [Request("B.\(g)",s.start,count:30-Int(s.offset)), Request()]
        if s.phase == Int64(PA_EXTRA) {
            list.append(Request("X.\(g)",s.accepted,count:10,length:900))
            list.append(Request("A.\(g)",s.anchor+600))
        }
        if s.phase == Int64(PA_LONG) {
            list.append(Request("A.\(g)",s.anchor+3600))
        }
        if !s.normal {
            let backup = s.accepted > 0 ? s.anchor+1500 : s.start+300
            if backup > now { list.append(Request("C.\(g)",backup)) }
        }
        return list
    }
    static func applyShield(_ s: PauseState) {
        if s.locked {
            store.shield.applicationCategories = .all()
            store.shield.webDomainCategories = .all()
        } else {
            store.clearAllSettings()
        }
    }
    static func requestCheck(_ s: PauseState, now: Int64) {
        if s.off {
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier:taskID)
            return
        }
        let request = BGAppRefreshTaskRequest(identifier:taskID)
        let due = pa_wake(s)
        request.earliestBeginDate = Date(timeIntervalSince1970:Double(due > now ? due : now+900))
        do { try BGTaskScheduler.shared.submit(request) }
        catch { Disk.log.error("Optional background check failed: \(error.localizedDescription,privacy:.public)") }
    }
    struct Result {
        let state: PauseState?
        let error: String?
    }
    // Synchronous for extension callbacks. Shadowed/old callbacks only reconcile time.
    @discardableResult
    static func run(_ action: Int = Int(PA_TICK), activity: String = "", minute: Int64 = 0,
                    inspect: Bool = false) -> Result {
        let t = Disk.now
        do {
            let (old, next) = try Disk.change { s in
                let g = s.generation
                let expected = action == Int(PA_EXTRA_MINUTE) ? "pp.X.\(g).\(s.accepted)" : "pp.B.\(g).\(s.start)"
                return pa_step(s,Int32(action),t,activity == expected ? g : -1,minute)
            }
            Disk.log.info("\(activity,privacy:.public) event=\(minute) phase=\(next.phase) cycle=\(next.generation)")
            let changed = old.generation != next.generation || old.phase != next.phase || old.start != next.start
            if !changed && !inspect { return Result(state:next,error:nil) }
            return try reconcile(next, allowRepair:inspect && !changed)
        } catch {
            Disk.log.error("Storage unavailable: \(error.localizedDescription,privacy:.public)")
            // A transient inability to read protected data must not erase valid state.
            return Result(state:nil,error:"無法讀取共用資料，請確認 App Group 與裝置解鎖狀態。")
        }
    }
    private static func reconcile(_ initial: PauseState, allowRepair: Bool) throws -> Result {
        let center = DeviceActivityCenter()
        var s = initial
        var repair = allowRepair
        for _ in 0..<4 {
            s = try Disk.read()
            let now = Disk.now
            if pa_wake(s) > 0 && now >= pa_wake(s) {
                s = try Disk.change { pa_step($0,Int32(PA_TICK),now,0,0) }.1
            }
            let desired = plans(s,now)
            let existing = Set(center.activities.filter { $0.rawValue.hasPrefix("pp.") })
            let missing = desired.filter { !existing.contains($0.id) || !$0.matches(center) }
            // Old absolute schedules expire. Re-arm with confirmed use and a fresh epoch.
            if s.normal && (now >= s.start+86399 || (repair && missing.contains { $0.id.rawValue.hasPrefix("pp.B.") })) {
                repair = false
                let generation = s.generation
                s = try Disk.change { pa_step($0,Int32(PA_REARM),now,generation,0) }.1
                continue
            }
            let key = s.key
            guard try Disk.read().key == key else { continue }
            applyShield(s)
            var failure: String?
            for plan in missing {
                do { try center.startMonitoring(plan.id,during:plan.schedule,events:plan.events) }
                catch {
                    Disk.log.error("Registration failed \(plan.id.rawValue,privacy:.public): \(error.localizedDescription,privacy:.public)")
                    failure = "部分監控註冊失敗，請檢查授權後按「檢查監控」。"
                }
            }
            guard try Disk.read().key == key else { continue }
            // Never pass [] to stopMonitoring; that stops ALL activities.
            let wanted = Set(desired.map(\.id))
            let obsolete = Array(existing.subtracting(wanted))
            if !obsolete.isEmpty { center.stopMonitoring(obsolete) }
            requestCheck(s,now:now)
            guard try Disk.read().key == key else { continue }
            return Result(state:s,error:failure)
        }
        return Result(state:s,error:"監控狀態正在變更，請稍後再檢查。")
    }
}
