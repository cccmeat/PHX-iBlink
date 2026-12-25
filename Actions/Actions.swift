import ManagedSettings

final class Actions: ShieldActionDelegate {
    private func respond(_ action: ShieldAction, _ finish: @escaping (ShieldActionResponse) -> Void) {
        let wantsExtra: Bool
        switch action {
        case .secondaryButtonPressed: wantsExtra = true
        case .primaryButtonPressed: wantsExtra = false
        default: finish(.close); return
        }
        let result = Engine.run(wantsExtra ? Int(PA_EXTEND) : Int(PA_TICK), inspect:true)
        if let s = result.state, !s.locked, result.error == nil {
            finish(.none)
            return
        }
        if let s = result.state, s.locked, Disk.now < s.start {
            finish(.close)
            return
        }
        #if HAS_OPEN_PARENTAL_APP
        if #available(iOS 26.5, *) {
            finish(.openParentalControlsApp)
            return
        }
        #endif
        finish(.close)
    }
    override func handle(action: ShieldAction, for application: ApplicationToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) { respond(action,completionHandler) }
    override func handle(action: ShieldAction, for category: ActivityCategoryToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) { respond(action,completionHandler) }
    override func handle(action: ShieldAction, for webDomain: WebDomainToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) { respond(action,completionHandler) }
}
