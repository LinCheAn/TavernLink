![TavernLink · 領域展開](docs/banner.png)

# TavernLink · 領域展開

<img src="icon/AppIcon.svg" alt="TavernLink App 圖示：墨黑底上的金線手勢" width="140" align="right">

TavernLink 是一款 macOS 快速拔線工具，專為《爐石戰記》英雄戰場（旅店戰場）設計。點擊懸浮按鈕或按 **⌥ Option + D**，即可暫時中斷對戰連線。

按鈕會跟著爐石視窗移動，切換到其他 App 時自動隱藏。可以獨立執行，也能與 HSTracker 同時開啟。

## 下載與安裝

適用於 Apple Silicon Mac。安裝包未經 Apple 公證或 Developer ID 簽署，macOS 可能阻擋開啟。可在[發布頁面](https://github.com/LinCheAn/TavernLink/releases/tag/v0.3.2)核對 SHA-256，或依下方說明自行建置。

> **使用風險**　這是非官方工具。中斷對戰可能導致重連失敗、輸掉對戰或帳號遭處分。請先確認遊戲規範。安裝會加入常駐的系統管理員服務。套用暫時規則時會啟用 PF，系統已有的其他規則也可能同時生效。

### 首次安裝

1. 用平常玩爐石的 Mac 帳號登入，下載完整安裝包 [TavernLink-install-0.3.2-arm64.pkg](https://github.com/LinCheAn/TavernLink/releases/download/v0.3.2/TavernLink-install-0.3.2-arm64.pkg)。
2. 按兩下安裝包，依照 macOS 提示授權安裝背景服務。
3. 從「應用程式」開啟 TavernLink。之後每次開啟都會自動連上服務，無須再次授權。

### 從 v0.3.x 升級

v0.3.2 新增 App 圖示，拔線功能與 v0.3.1 相同。已安裝 v0.3.1 且不需要新圖示的使用者可以不升級。

1. 從選單列結束快連。
2. 執行下方「解除安裝 v0.3.x」的移除工具。偏好設定會一併清除，按鈕位置需重新調整。
3. 按照上方「首次安裝」的步驟安裝完整版本。安裝程式不會覆蓋舊版，請務必先移除。

### 從 v0.2.x 升級（含 v0.2.1）

1. 在選單列點「⚡ 快連」→「結束酒館快連」。
2. 如果「應用程式」裡有舊的 `TavernLink.app`，請先把它移到其他資料夾。安裝程式不會覆蓋舊檔。
3. 按照上方「首次安裝」的步驟安裝完整版本。**從 v0.2.x 升級不需要下載 patch。**

<details>
<summary>已安裝 v0.3.0，只想更新背景腳本</summary>

若你已安裝 v0.3.0 的常駐服務，且尚未套用 v0.3.1 更新，請結束快連，執行 [TavernLink-patch-0.3.1-arm64.pkg](https://github.com/LinCheAn/TavernLink/releases/download/v0.3.1/TavernLink-patch-0.3.1-arm64.pkg)，再重新開啟 TavernLink。

這個更新包只替換背景腳本，App 仍會顯示 v0.3.0。已套用更新或已完整安裝 v0.3.1 以上版本的使用者無須再執行。

</details>

### 解除安裝 v0.3.x

先從選單列結束快連，再執行 [TavernLink-remove-0.3.2-arm64.pkg](https://github.com/LinCheAn/TavernLink/releases/download/v0.3.2/TavernLink-remove-0.3.2-arm64.pkg)。移除工具會刪除主程式、常駐服務和偏好設定。只想暫時關閉快連時，從選單列結束即可。

## 使用

1. 從「應用程式」開啟 TavernLink，程式會自動連上背景服務。一般啟動無須再次輸入管理員密碼。
2. 在爐石位於前景時點擊「拔線」或按 **⌥ Option + D**。拖曳按鈕可調整位置。
3. 按鈕會依據遊戲紀錄顯示「未見斷線」、「已斷線」或「已重連」。選單列的「快連」可查看詳細狀態、隱藏按鈕、重設位置或結束 App。結束後背景服務仍會待命。

## 運作方式與限制

完整安裝時，服務會綁定目前登入桌面的本機帳號（UID 501 以上）。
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
