# TavernLink · 酒館快連

英雄戰場用的 macOS 懸浮按鈕。按鈕會跟著爐石視窗移動，切換到其他 App 時自動隱藏。可獨立使用，也可以和 HSTracker 一起開啟。

![酒館快連懸浮按鈕的三種狀態，依序為啟用、拔線、處理中](docs/buttons.png)

**[下載 TavernLink v0.2.1（Apple Silicon · ZIP）](https://github.com/LinCheAn/TavernLink/releases/download/v0.2.1/TavernLink-v0.2.1-arm64.zip)** · [版本說明與 SHA-256](https://github.com/LinCheAn/TavernLink/releases/tag/v0.2.1)

解壓縮後，將 TavernLink.app 拖到「應用程式」。下載版使用本機簽章，未經 Apple 公證，macOS 可能阻擋開啟。也可依下方步驟自行建置。

> **使用風險**　工具會嘗試中斷目前的對戰連線，可能導致無法重連、輸掉對戰或帳號遭處分。請先確認遊戲規範。這是非官方工具，無法保證跳過戰鬥動畫。

## 在 Mac 上建置 0.2.1

請先安裝 Xcode Command Line Tools，並確認系統有 Swift、Perl 和 PF。開發環境為 Apple Silicon。建置腳本會在本機簽署 App，未經 Apple 公證。

```sh
git clone https://github.com/LinCheAn/TavernLink.git
cd TavernLink
bash build.sh
open build/TavernLink.app
```

## 操作

1. 將爐石切到前景。點一下「啟用」，確認管理員授權。首次啟用只會啟動背景服務。
2. 點「拔線」或按 **⌥ D** 手動觸發。工具不會判斷目前的遊戲模式或戰鬥階段。
3. 拖曳按鈕調整位置。選單列的「快連」可查看狀態、隱藏按鈕、重設位置或結束工具。

## 權限與限制

- Swift 主程式讀取本機 `/Applications/Hearthstone/Logs` 下最新場次的 Hearthstone.log。自訂安裝位置、缺少紀錄或 IPv6 連線可能無法使用。
- 授權前可先檢閱 [helper.pl](helper.pl)。它以管理員權限執行，透過本機 Unix socket 接收請求，核對爐石程序與已建立的 IPv4 TCP 連線。只有唯一符合對戰紀錄且遠端連接埠為 1119 或 3724 的連線才會觸發規則。
- 背景服務會啟用系統 PF，使用獨立 anchor 加入暫時規則，約 1.8 秒後清理並釋放啟用權杖。啟用 PF 可能同時使系統已有的其他規則生效。結束 App 或閒置兩小時後服務會退出。
- 「已解除暫時規則」僅表示規則已清理。既有 PF 狀態可能讓連線繼續，實際重連由遊戲處理。若顯示清理失敗，請重新啟動 Mac。

## 測試

在專案根目錄建置後執行下列指令。Python 3 測試以模擬指令代替防火牆與連線查詢，無須管理員權限。請勿在問題回報中附上未遮蔽的遊戲紀錄。

```sh
build/TavernLink.app/Contents/MacOS/TavernLink --test
build/TavernLink.app/Contents/MacOS/TavernLink --probe
python3 test.py
```
