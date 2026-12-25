import UIKit
import ManagedSettings
import ManagedSettingsUI

// The configuration sandbox only renders. Do not rely on mutating the shield here.
final class Shield: ShieldConfigurationDataSource {
    private func view() -> ShieldConfiguration {
        let s = try? Disk.read()
        let now = Disk.now
        let extend = s.map { pa_offer($0,now) != 0 } ?? false
        let end = s.map { pa_until($0) } ?? 0
        let message = end > now
            ? "預計 \(Disk.clock(end)) 可以繼續。\n" + (extend ? "最多再玩到 \(Disk.clock(end))，玩得越久，接著休息越久。" : "看看遠方，讓眼睛放鬆一下。")
            : "如果時間已到，按下方按鈕檢查。"
        let ink = UIColor(red:0.06,green:0.18,blue:0.24,alpha:1)
        let teal = UIColor(red:0.02,green:0.38,blue:0.36,alpha:1)
        return ShieldConfiguration(backgroundBlurStyle:nil,
            backgroundColor:UIColor(red:0.93,green:0.98,blue:0.96,alpha:1),
            icon:UIImage(systemName:"leaf.circle.fill")?.withTintColor(teal,renderingMode:.alwaysOriginal),
            title:.init(text:"眼睛休息一下",color:ink),
            subtitle:.init(text:message,color:ink),
            primaryButtonLabel:.init(text:"我休息好了",color:.white),
            primaryButtonBackgroundColor:teal,
            secondaryButtonLabel:extend ? .init(text:"我想再玩一下",color:teal) : nil)
    }
    override func configuration(shielding application: Application) -> ShieldConfiguration { view() }
    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration { view() }
    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration { view() }
    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration { view() }
}
