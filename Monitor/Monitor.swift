import DeviceActivity
import Foundation

final class Monitor: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for:activity)
        Engine.run(activity:activity.rawValue,inspect:activity.rawValue=="pp.daily")
    }
    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for:activity)
        let current = try? Disk.read()
        // stopMonitoring also invokes this callback. Never rebuild an obsolete monitor.
        if let s=current, s.normal, activity.rawValue=="pp.B.\(s.generation).\(s.start)", Disk.now>=s.start+86399 {
            Engine.run(activity:activity.rawValue,inspect:true)
        } else {
            Engine.run(activity:activity.rawValue)
        }
    }
    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event,activity:activity)
        guard let n = Int64(event.rawValue.dropFirst()) else { return }
        Engine.run(activity.rawValue.hasPrefix("pp.X.") ? Int(PA_EXTRA_MINUTE) : Int(PA_MINUTE),
                   activity:activity.rawValue,minute:n)
    }
}
