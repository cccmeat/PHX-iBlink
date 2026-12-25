# 工程接續

本庫以 [G1](../AGENTS.md) 為基準。初始需求見 [IB-001/r1](../_gov/intent.md)。從乾淨 checkout 可依 [README](../README.md) 驗證，不依賴先前的對話。

1. 核對生效治理、Git HEAD 與未提交變更、[Issues](https://github.com/cccmeat/PHX-iBlink/issues)、[Actions](https://github.com/cccmeat/PHX-iBlink/actions/workflows/verify.yml) 的實際結果與目前負責人。重接先確認中斷點，不能把已開始視為完成。
2. 工程 State 預設放在工作副本以外的私有目錄 `~/.local/state/PHX-iBlink/`，由 ENG 依需要建立。保存未完成目標、關聯版本、負責人、相依、下一步與阻礙。跨主機時核對可用資源，缺少本機 State 時由 Git、需求及 CI 重建可證實部分。不可將私人資料貼入 Issue。無常駐 Agent 或自動接手保證。
3. 每輪記錄關聯需求、執行者、時間、適用治理、版本、實作／研究、驗證結果、停止原因及接續。保留含失敗研究的有用證據，能公開的決策與實作知識更新到 docs，執行細節及未去識別資料留私有。以 commit、run ID、步驟日誌與實機觀察核實；可用時保留耗時及成本。確認可恢復後再清理過時狀態。
4. 修改計時規則時擴充可重現的回歸測試，跑 `sh Tests/run.sh` 與 `python3 Tests/check.py`。涉及 Xcode 產生器時核對再產生的差異及三個嵌入套件。保持簽章設定私有。依影響核對動態路徑及真實服務，不能只看靜態引用決定刪除。
5. 對照實際 commit 的 CI 與 [實機矩陣](../Tests/iPad.md)。報告首個根因、重現條件、修復與回歸證據，區分已驗、未驗及未知。無法驗證的部分指出缺口。交付採用版本與可追溯證據，回饋治理缺口；勿以降低測試門檻換取通過。
