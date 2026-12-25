# 初版設計與查證入口

2026-12-25 · GOV 將已確認決策和原型交付 ENG。初始匯入見 [原型 commit](https://github.com/cccmeat/PHX-iBlink/commit/f15770ea573ccb56b5c362a72d6161a16d753127)。原始 ZIP SHA-256 為 `fe5f931d7a59d22dd89c1ec973f930cd8ba28222ca88b8be6e84b69e01c0ec07`。下列內容供工程驗證，受控意圖見 [IB-001](../_gov/intent.md)。

- 原型的內部名稱保留 Pause，顯示名稱改為企鵝休息站。採 SwiftUI + 系統 Extension 以使用家庭共享授權。網頁介面無法代替這些系統入口。為避免要求重置、監管或改變兒童日常操作，不採 MDM、必須按休息、前景常駐或依賴捷徑。台灣使用情境不依賴具地區限制的 [FamilyActivityData](https://developer.apple.com/documentation/familycontrols/familyactivitydata)。
- [DeviceActivityEvent](https://developer.apple.com/documentation/deviceactivity/deviceactivityevent) 以受監控前景活動為準。三組篩選皆空，includesPastActivity 為 false。60 秒與 15 秒粒度在四小時使用中約有 240 與 960 個門檻。選 60 秒降低回呼數，尚未量測耗電。收件間隔 11 分鐘而用量只加 1 分鐘，就算中間分為兩段 5 分鐘也會重算。可接受這項近似。門檻漏送時依有效差值扣除使用量。延長未報到的一分鐘可帶來近 90 秒結算差，漏送可能更大。
- [DeviceActivityCenter](https://developer.apple.com/documentation/deviceactivity/deviceactivitycenter) 同時監控上限 20 個 activity，與同一活動的 30 個 Event 需分開驗證。監控區間至少 15 分鐘，於開始點檢查、留長區間。排程開始與門檻達成是不同回呼，沒有漏送後另一項必達的保證。參見 [提前回呼案例](https://developer.apple.com/forums/thread/808470)。B 先掛門檻以降低主 App 未執行的影響。更新 B 的成本及漏送率待測。
- 20:30 封鎖、20:30:50 選延長、實際多玩 1 分鐘，窗口仍於 20:40 截止，B 於 20:41:30 到期。20:40:30 喚醒應剩 60 秒。21:00 才喚醒時 A、B、C 不論先後只結算一次。若正常使用第 11 個門檻才判定已休息，須另掛剩餘 29 分鐘，不能只沿用剩下的 19 個門檻。
- [封鎖畫面](https://developer.apple.com/documentation/managedsettingsui/shieldconfigurationdatasource) 的 sandbox、快取、是否計入使用量及自動解鎖副作用均未驗證。初版只讀，透過 ShieldAction 操作，支援時可請求打開主 App。[背景檢查](https://developer.apple.com/documentation/backgroundtasks/bgtaskrequest/earliestbegindate) 只有最早時間。靜默推播需要外部服務且無必送保證，先不做。回呼沉默無法單獨區分裝置閒置與監控故障。
- 檔案與資料流詳見 [README](../README.md)。從 Shared/Rules.c 的 pa_step、Shared/Storage.swift 的 Disk.change、Shared/Engine.swift 的 reconcile，到 Monitor、Actions 與 Shield 分別查證。C 核心測試和參照檢查已在 Linux 原型執行，雲端編譯依當前 run，實機行為仍待 [驗收](../Tests/iPad.md)。
