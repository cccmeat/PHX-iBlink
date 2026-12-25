import SwiftUI
import Combine

private let ink = Color(red:0.055,green:0.17,blue:0.24)
private let sea = Color(red:0.02,green:0.40,blue:0.38)
private let mint = Color(red:0.86,green:0.95,blue:0.92)

struct Dashboard: View {
    @Environment(\.scenePhase) private var scene
    @StateObject private var m = Model()
    @State private var showParent = false
    private let timer = Timer.publish(every:1,on:.main,in:.common).autoconnect()
    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment:.leading,spacing:24) {
                    HStack {
                        Image(systemName:"water.waves").font(.title2.bold()).foregroundStyle(sea)
                        Text("企鵝休息站").font(.title2.bold())
                        Spacer()
                        Button { showParent = true } label: {
                            Label("家長設定",systemImage:"lock.fill").font(.headline)
                        }.buttonStyle(.bordered).controlSize(.large).disabled(m.busy)
                    }
                    let layout = proxy.size.width > 760
                        ? AnyLayout(HStackLayout(alignment:.center,spacing:44))
                        : AnyLayout(VStackLayout(alignment:.center,spacing:16))
                    layout {
                        dial.frame(maxWidth:440)
                        VStack(alignment:.leading,spacing:18) {
                            Text(m.state.title).font(.system(size:34,weight:.bold,design:.rounded))
                            Text(hint).font(.title3).foregroundStyle(ink.opacity(0.78)).fixedSize(horizontal:false,vertical:true)
                            VStack(spacing:16) {
                                row("play.circle","一般使用","30 分鐘")
                                Divider()
                                row("leaf","眼睛休息","10 分鐘")
                                Divider()
                                row("plus.circle","每輪可延長一次","最多 10 分鐘")
                            }.padding(22).background(.white,in:RoundedRectangle(cornerRadius:24))
                            if m.state.off || !m.approved {
                                Button("家長啟用與授權") { showParent = true }
                                    .buttonStyle(.borderedProminent).controlSize(.large).disabled(m.busy)
                            } else if pa_offer(m.state,m.now) != 0 {
                                Button("延長到 " + Disk.clock(m.state.start)) { m.check(Int(PA_EXTEND)) }
                                    .buttonStyle(.borderedProminent).controlSize(.large).disabled(m.busy)
                                Text("每多玩 1 分鐘，另補休 30 秒。").font(.footnote)
                            }
                        }.frame(maxWidth:480,alignment:.leading)
                    }.frame(maxWidth:.infinity).padding(.vertical,12)
                    Divider()
                    HStack {
                        VStack(alignment:.leading,spacing:4) {
                            Text(m.state.off ? "管控未啟用" : (m.approved ? "已取得家長授權" : "請檢查家長授權")).font(.headline)
                            if m.lastCheck>0 { Text("上次檢查  " + Disk.clock(m.lastCheck)).font(.footnote).monospacedDigit() }
                        }
                        Spacer()
                        Button { m.check() } label: { Label("檢查監控",systemImage:"arrow.clockwise") }
                            .buttonStyle(.bordered).controlSize(.large).disabled(m.busy)
                    }
                    if let error=m.error { Text(error).foregroundStyle(.red).font(.callout) }
                }
                .frame(maxWidth:980,minHeight:max(0,proxy.size.height-84))
                .padding(proxy.size.width>760 ? 42 : 20).frame(maxWidth:.infinity)
            }
        }
        .background(Color(red:0.96,green:0.975,blue:0.96).ignoresSafeArea())
        .foregroundStyle(ink).tint(sea).preferredColorScheme(.light)
        .sheet(isPresented:$showParent) { ParentPanel(m:m) }
        .onAppear { m.check() }
        .onChange(of:scene) { _, phase in
            if phase == .active { m.check() }
            if phase == .background { showParent=false }
        }
        .onReceive(timer) { _ in if scene == .active { m.update() } }
    }
    private func row(_ icon: String,_ title: String,_ value:String) -> some View {
        HStack {
            Image(systemName:icon).frame(width:24).foregroundStyle(sea)
            Text(title)
            Spacer()
            Text(value).bold()
        }
    }
    private var hint: String {
        let s=m.state
        if s.off { return "請爸爸或媽媽先設定 PIN，開啟螢幕使用時間權限。" }
        if s.normal { return "玩累了就休息一下。連續休息滿 10 分鐘，下一次計時時會重新計算。" }
        if s.locked { return "看一看遠方，伸個懶腰。預計 " + Disk.clock(s.start) + " 可以繼續。" }
        if s.phase == Int64(PA_LONG) { return "可以玩到 " + Disk.clock(pa_wake(s)) + "，接著休息 20 分鐘。" }
        return "延長到 " + Disk.clock(pa_wake(s)) + "。目前已多玩 \(s.extra) 分鐘，預計 " + Disk.clock(s.start) + " 結束休息。"
    }
    private var dial: some View {
        let s=m.state
        let left=max(0,pa_wake(s)-m.now)
        let value = s.off ? "30" : s.normal ? String(30-s.total) : String(format:"%02d:%02d",Int(left/60),Int(left%60))
        let span:Double = s.phase == Int64(PA_LONG) ? 3600 : s.phase == Int64(PA_LONG_REST) ? 1200 : s.phase == Int64(PA_REPAY) ? max(1,Double(s.extra)*90) : 600
        let progress = s.off ? 1 : s.normal ? Double(30-s.total)/30 : min(1,Double(left)/span)
        return ZStack {
            Circle().fill(mint.opacity(0.60))
            Circle().stroke(mint,lineWidth:14)
            Circle().trim(from:0,to:CGFloat(progress))
                .stroke(s.locked ? Color.orange : sea,style:StrokeStyle(lineWidth:14,lineCap:.round))
                .rotationEffect(.degrees(-90))
            VStack(spacing:6) {
                Image("Penguin").resizable().scaledToFit().frame(maxHeight:110).accessibilityHidden(true)
                Text(value).font(.system(size:68,weight:.bold,design:.rounded)).monospacedDigit().minimumScaleFactor(0.45).lineLimit(1)
                Text(s.off ? "每輪分鐘數" : s.normal ? "剩餘分鐘" : s.locked ? "休息倒數" : "可用時間").bold()
            }.padding(30)
        }.aspectRatio(1,contentMode:.fit).padding(14).accessibilityElement(children:.combine)
    }
}

private struct ParentPanel: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var m: Model
    @State private var create = false
    @State private var pin = ""
    @State private var confirm = ""
    @State private var message: String?
    @State private var ready = false
    var body: some View {
        NavigationStack {
            Form {
                Section(create ? "建立家長專用 PIN" : "執行前請輸入家長 PIN") {
                    SecureField("6 位數字",text:$pin).keyboardType(.numberPad).privacySensitive()
                    if create {
                        SecureField("再輸入一次",text:$confirm).keyboardType(.numberPad).privacySensitive()
                        Text("請由家長完成第一次設定，這個 PIN 與 Apple 密碼無關。").font(.footnote)
                    }
                }
                if let message { Text(message).foregroundStyle(.red) }
                Section {
                    if m.state.off || !m.approved {
                        Button("授權並啟用") { perform { Task { await m.start() } } }
                    }
                    if !m.state.off && !create {
                        if m.approved {
                            Button("現在核准完整 60 分鐘") { perform { m.check(Int(PA_GRANT)) } }
                        }
                        Button("停用本 App 的管控",role:.destructive) { perform { m.check(Int(PA_STOP)) } }
                    }
                } footer: {
                    Text("核准會取代本輪，從現在起連續計時 60 分鐘，包含關閉螢幕的時間。結束後休息 20 分鐘，接著回到一般規則。")
                }.disabled(!ready || m.busy)
            }.navigationTitle("家長設定").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.cancellationAction) { Button("取消") { dismiss() } } }
        }.onAppear {
            do { create = try Gate.load() == nil; ready=true }
            catch { message=error.localizedDescription }
        }
    }
    private func perform(_ action: () -> Void) {
        defer { pin=""; confirm="" }
        do {
            if create { try Gate.create(pin,confirm) } else { try Gate.verify(pin) }
            action()
            dismiss()
        } catch { message=error.localizedDescription }
    }
}
