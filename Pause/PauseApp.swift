import SwiftUI
import BackgroundTasks
import FamilyControls
import Combine

private final class RefreshCompletion: @unchecked Sendable {
    private let lock = NSLock()
    private var task: BGTask?
    init(_ task: BGTask) { self.task = task }
    func complete(_ success: Bool) {
        lock.lock()
        let current = task
        task = nil
        lock.unlock()
        current?.setTaskCompleted(success:success)
    }
}

final class Delegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey:Any]? = nil) -> Bool {
        BGTaskScheduler.shared.register(forTaskWithIdentifier:Engine.taskID, using:nil) { task in
            let completion = RefreshCompletion(task)
            task.expirationHandler = { completion.complete(false) }
            Engine.queue.async {
                let result = Engine.run(inspect:true)
                completion.complete(result.error == nil)
            }
        }
        return true
    }
}

@main
struct PauseApp: App {
    @UIApplicationDelegateAdaptor(Delegate.self) var delegate
    var body: some Scene { WindowGroup { Dashboard() } }
}

@MainActor final class Model: ObservableObject {
    @Published var state = PauseState()
    @Published var busy = false
    @Published var error: String?
    @Published var lastCheck: Int64 = 0
    @Published var now = Disk.now
    @Published var approved = false
    func update() {
        now = Disk.now
        if let s = try? Disk.read() { state = s }
        if !busy && pa_wake(state)>0 && pa_wake(state)<=now { check() }
    }
    func check(_ action: Int = Int(PA_TICK)) {
        guard !busy else { return }
        busy = true
        approved = AuthorizationCenter.shared.authorizationStatus == .approved
        Engine.queue.async {
            let r = Engine.run(action,inspect:true)
            DispatchQueue.main.async {
                self.busy = false
                self.error = r.error
                self.lastCheck = Disk.now
                self.now = Disk.now
                if let s = r.state { self.state = s }
            }
        }
    }
    func start() async {
        guard !busy else { return }
        busy = true
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for:.child)
            busy = false
            check(state.off ? Int(PA_BEGIN) : Int(PA_TICK))
        } catch {
            busy = false
            self.error = "無法授權。請使用家庭共享中的兒童帳號，並由監護人核准。\n" + error.localizedDescription
        }
    }
}
