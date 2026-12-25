# PHX-iBlink · 企鵝休息站

給 iPad 的單機家長管控初版 v0.1。SwiftUI 主程式、三個 Screen Time Extension 和一份跨平台 C 計時核心。介面使用繁體中文。[查看 GitHub Actions 編譯結果](https://github.com/cccmeat/PHX-iBlink/actions/workflows/verify.yml)。實機尚待驗收，首次測試請由家長在旁操作。

[工程入口](AGENTS.md) · [產品規格與驗收](_gov/intent.md) · [工程接續](docs/workflow.md) · [設計取捨](docs/design.md) · [iPad 驗收清單](Tests/iPad.md)

公開名稱為 PHX-iBlink，沿用原型的 PHXPause.xcodeproj 與 Pause scheme。

## 如何開始

1. 在 macOS 用 Xcode 26 或更新版本開啟 `PHXPause.xcodeproj`，選擇共用 scheme `Pause`。最低 iPadOS 26.0。專案已產生，不需要安裝套件或再跑產生器。
2. 只驗證編譯可使用文末的免簽章命令。若使用 GitHub，請將此資料夾內的檔案放在 repo 根目錄，保留隱藏的 `.github` 資料夾。工作流程在 main push、PR 或手動執行時使用 macos-26。私有 repo 可能會使用 Actions 額度。此流程只驗證編譯，不會發布或產生可安裝的 IPA。
3. 實機測試要在 `Config/Local.xcconfig` 設定自己的團隊、Bundle ID 和 App Group。該檔案已列入忽略清單。範例中的識別碼請全部換成自己的。

   ```xcconfig
   APP_ID = com.example.pause
   GROUP_ID = group.com.example.pause
   DEVELOPMENT_TEAM = ABCDE12345
   ```

4. 在 Apple Developer 團隊確認四個 App ID（主程式及後綴 .Monitor、.Actions、.Shield）支援 Family Controls，並加入同一個 App Group。Xcode 對四個 targets 使用自動簽章。若要分發，另須為主程式和相關 Extension 申請 Family Controls distribution entitlement。不要上傳私鑰或 provisioning profiles。
5. 在已加入家庭共享的兒童實機啟動。家長親自設定 6 位 PIN，核准兒童身分的 Screen Time 授權。先確認「檢查監控」沒有錯誤，再開始試用。首次建立 PIN 後即使授權取消，重試也要用該 PIN。
6. 要玩長局時，家長在主 App 的「家長設定」輸入 PIN，按「現在核准完整 60 分鐘」。當下取代舊週期，已使用的分鐘數不扣抵。這是本機操作，初版沒有遠端核准或一次性密碼。

## 裝置上看到的行為

- 全域使用量由 DeviceActivity 提供，前景使用達 1 至 30 分鐘各設一個門檻。主畫面的每秒更新只供顯示和到期檢查，不在背景輪詢使用量。
- 收到 Event 時先檢查本次與上次間隔，扣除增加的使用量。單次推算休息達 600 秒就重算，只保留這次報到的新增分鐘，不累積跨段零碎休息。即使第 30 個門檻觸發也先判定。這是估算，沒有真正偵測螢幕電源。
- 收到滿 30 分鐘的有效回呼時開始封鎖。休息從該次回呼起計 10 分鐘。前 60 秒可在封鎖頁按「我想再玩一下」，或在主 App 申請一次。逾時、重複和舊畫面的請求會重新核對。
- 延長窗口從原封鎖時間算 10 分鐘，不因晚按而順延。U 是已收到的最高合理整分鐘門檻。解鎖時間等於原封鎖時刻加 600 秒，再加 U × 90 秒。使用 2 分鐘、休息 8 分鐘時窗口結束後只需再等 3 分鐘。有效晚到事件可在本輪解鎖前調整，解鎖後不追討。
- 家長核准後預設按實際經過時間另給 60 分鐘，關螢幕也計時。預設再休息 20 分鐘，不疊加自行延長。這兩個時間策略可在 Shared/Rules.c 調整，顯示文案需同步。
- 封鎖涵蓋系統允許的 App 與網站，不會鎖住整個 iPad。其他家長管控或 Apple 內建限制仍可能生效。

## 排程與復原

| 來源 | 工作 |
|---|---|
| B | 預先註冊下一輪門檻與開始時間。若第 1 個 Event 才解鎖，額度保留 29 分鐘。 |
| X | 記錄延長整分鐘。更新 B 的開始時間與識別碼。 |
| A | 延長窗口或家長 60 分鐘到期時檢查是否需要封鎖。 |
| C | 延長時為最晚解鎖時刻，一般休息及長局休息則於截止後 5 分鐘額外檢查。 |
| 每日檢查 | 凌晨 05:00 至次日 04:59:59 的重複排程。首次有執行機會時檢查，不主動清除未完成的休息。 |
| BGAppRefreshTask | 另外向系統申請背景檢查，時間由 iPadOS 決定。 |
| 主 App | 每次進入前景和「檢查監控」比對已註冊的監控與門檻，修補遺失項目。 |

正常監控採具體日期、長度 23 小時 59 分 59 秒的單次排程。到期有回呼時重新掛上剩餘額度。正常使用中若主動休息滿 10 分鐘則建立新一輪剩餘門檻。X 的排程區間設 15 分鐘，由規則限制有效門檻。每輪以 generation 與開始時間隔離舊事件。狀態資料在 App Group 內用檔案鎖與原子替換更新，系統 API 在鎖外呼叫，跨程序套用結果再比對狀態。系統封鎖設定與檔案寫入之間仍可能有短暫差異。

### 卡住時

1. 到期後仍看到封鎖畫面，按「我休息好了」。未到期會關閉被擋的 App。按鈕會先嘗試解除已到期的限制及檢查監控。若修復失敗，使用支援的 SDK 和 iPadOS 26.5 以上可嘗試打開主 App。
2. 若未恢復，手動開啟「企鵝休息站」按「檢查監控」。仍然異常時由家長輸入 PIN「停用本 App 的管控」。不會清除其他 App 或系統設定的限制。
3. PIN 只存在本機鑰匙圈。五次錯誤暫停五分鐘。初版尚未提供忘記 PIN 的重設流程，請妥善保存。必要時由監護人在系統的螢幕使用時間管理該 App 的授權。

### 已知限制

- Fail-open 只在程式有執行機會時有效。沒有任何回呼時系統可能繼續封鎖，亦可能讓孩子繼續使用。已到期會先解除本 App 的封鎖，即使後續重掛失敗。檔案毀損會停用待重新啟用，暫時無權讀取時保留原狀。系統沒有送達門檻的可靠心跳證明。
- 封鎖頁只負責顯示。未把 ShieldConfiguration 寫入設定當作可靠能力。系統可能快取畫面，時間顯示為絕對時刻。延長按鈕是否仍可用由點按瞬間決定。
- 一分鐘是門檻間距，沒有最大誤差保證。回呼時間不等於真實達標時刻，延長尾端的延遲事件尤其需要測試。忽略時間上不可能的過早門檻。若系統漏送或提前消耗門檻，可能少算。未支援防手調時間、遠端伺服器、資料遷移或多裝置同步。
- 實機上需要驗證系統是否允許 Extension 內重掛、跨午夜排程、全域門檻是否計入封鎖頁和主 App，以及長時間執行後的可靠度。診斷用 Console 篩選 subsystem `local.pause`，不記錄 PIN 或應用程式名稱。

## 工程驗證

在 repo 根目錄執行規則測試與專案參照檢查。

```sh
sh Tests/run.sh
python3 Tests/check.py
```

在 macOS 上免簽章編譯。

```sh
xcodebuild -project PHXPause.xcodeproj -scheme Pause -configuration Debug \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

`Tools/project.py` 只在開發者需重新產生專案時使用，會覆寫 Xcode 專案及 plist。`Tools/art.py` 可透過 Pillow 重新產生企鵝原創圖。測試矩陣見 `Tests/iPad.md`。
