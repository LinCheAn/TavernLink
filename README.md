# TavernLink · 酒館快連

TavernLink 是用於《爐石戰記》英雄戰場的 macOS 懸浮按鈕。按鈕會跟著爐石視窗移動，切換到其他 App 時自動隱藏。可以獨立執行，也能與 HSTracker 同時開啟。

**[下載 v0.3.1 完整安裝包（Apple Silicon）](https://github.com/LinCheAn/TavernLink/releases/download/v0.3.1/TavernLink-install-0.3.1-arm64.pkg)** · [更新包、移除工具與 SHA-256](https://github.com/LinCheAn/TavernLink/releases/tag/v0.3.1)

> **使用風險**　這是非官方工具。中斷對戰可能導致重連失敗、輸掉對戰或帳號遭處分。請先確認遊戲規範。安裝會加入常駐的系統管理員服務。套用暫時規則時會啟用 PF，系統已有的其他規則也可能同時生效。

## 安裝與升級

| 目前版本 | 操作 |
| --- | --- |
| 首次安裝或 0.2.x | 結束舊版，若已在 /Applications 放置同名 App，請先移走。執行 `install` 安裝包並在 macOS 授權。 |
| 原始 0.3.0 | 結束快連，執行 [patch 更新包](https://github.com/LinCheAn/TavernLink/releases/download/v0.3.1/TavernLink-patch-0.3.1-arm64.pkg) 後重開。只更新背景腳本，App 版本仍顯示 0.3.0。已套用此更新者不需重裝。 |
| 完整移除 0.3.x | 結束快連，執行 [remove 移除工具](https://github.com/LinCheAn/TavernLink/releases/download/v0.3.1/TavernLink-remove-0.3.1-arm64.pkg)，移除常駐服務、主程式與偏好設定。 |

安裝包未經 Apple 公證或 Developer ID 簽署，macOS 可能阻擋開啟。請先核對下載檔的 SHA-256，或檢閱原始碼後自行建置。完整安裝包綁定安裝時登入圖形桌面的本機帳號（UID 501 以上）。請使用預計操作的帳號安裝。舊版更新包只接受原始 0.3.0 背景腳本。

## 使用

1. 從「應用程式」開啟 TavernLink，程式會自動連上背景服務。一般啟動無須再次輸入管理員密碼。
2. 在爐石位於前景時點擊「拔線」或按 **⌥ Option + D**。拖曳按鈕可調整位置。
3. 按鈕會依據遊戲紀錄顯示「未見斷線」、「已斷線」或「已重連」。選單列的「快連」可查看詳細狀態、隱藏按鈕、重設位置或結束 App。結束後背景服務仍會待命。

## 運作方式與限制

- [主程式](main.swift) 從 `/Applications/Hearthstone/Logs` 讀取最近一次啟動的 Hearthstone.log。自訂安裝路徑、紀錄缺失或 IPv6 連線可能不適用。
- [常駐服務](daemon.m) 透過本機 Unix socket 核對使用者與客戶端程式簽章雜湊。只替換 App 可能導致驗證失敗，請使用成套建置的 App 和服務。
- [背景腳本](helper.pl) 核對爐石程序、所屬帳號與唯一符合對戰紀錄的 IPv4 TCP 連線，僅接受遠端連接埠 1119 或 3724。操作時才會加入暫時 PF 規則。每約 0.45 秒檢查原連線，消失或改變時提前解除，等待上限為 7 秒，另計系統指令執行時間。
- 最近一次診斷存於 `/Library/PrivilegedHelperTools/local.tavernlink.service/last-result`，包含時間、狀態、原連線是否改變、封包計數和經過秒數，不記錄 IP。規則已清理不代表遊戲已重連。若顯示清理失敗，請重新啟動 Mac。

## 自行建置與測試

在 Apple Silicon Mac 上安裝 Xcode Command Line Tools。建置使用 Swift、Clang、系統 Perl 和 pkgbuild。測試需 Python 3。

```sh
git clone https://github.com/LinCheAn/TavernLink.git
cd TavernLink
bash build.sh
python3 test.py
bash test.sh
```

建置會將完整安裝包、更新包與移除工具放入 `build/`。Python 測試以模擬指令驗證連線篩選、等待及清理流程。Shell 測試使用臨時 socket 驗證客戶端身分和重複連線。兩者都不需要管理員權限，也不會修改防火牆。
