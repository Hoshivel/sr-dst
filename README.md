[✦ 碎界官網](https://sr.hoshivel.com/?utm_source=sr_dst&utm_medium=readme) · [▶ 網頁免登入試玩](https://demo.sr.hoshivel.com/?utm_source=sr_dst&utm_medium=readme) · [Minecraft (sr-mc)](https://github.com/Hoshivel/sr-mc) · [2D 微縮版 (sr-mini)](https://github.com/Hoshivel/sr-mini) · [互動桌布 (sr-wallpaper)](https://github.com/Hoshivel/sr-wallpaper)

# Shattered Realms: Campfire Astrolabe (`sr-dst`)

**《營火旁的碎界星盤》＋四元素護符** — 專為 *Don't Starve Together*（飢荒聯機版）打造的輕量元素連鎖棋盤模組（v0.1.0）。

在營火旁按下 `K` 或點擊右上角「星盤」按鈕，即可展開 6×6 元素連鎖棋盤，體驗《Shattered Realms》（碎界）的五種元素符文、六種連鎖反應、6 道精選 1～2 步解謎關卡與無盡波次聖物構築。靠近燃燒中的火源時，還能透過伺服器端防刷驗證領取少量理智獎勵。

## 功能特色

- **6×6 元素連鎖棋盤（純 Lua 5.1 核心引擎）**：
  - **5 種符文**：焰印（`flame`）、霜印（`frost`）、壁印（`wall`）、蔓印（`vine`）、裂隙（`rift`，含上／下／左／右四向推移）。
  - **6 種命名元素反應**：野火蔓延（`wildfire_spread`）、蔓火引爆（`vine_detonation`）、霜凝碎裂（`frost_shatter`）、蒸氣迷霧（`steam_cloud`）、裂隙墜淵（`rift_chasm_kill`）、裂隙撞壁（`rift_wall_slam`）。
  - **6 道 1～2 步解謎關卡**：每關聚焦展示特定連鎖機制，支援復原（Undo）與重置（Reset）。
  - **無盡波次與聖物三選一**：確定性種子 PRNG 生成波次，清場後於 6 枚聖物池中隨機抽 3 選 1 強化後續波次。
- **三頁式模組介面**：`碎界星盤`、`元素圖鑑`、`關於碎界 & 導航`（內建安全外部連結導覽）。
- **四枚可選元素護符（可於設定關閉）**：焰印護符、霜印護符、壁印護符、蔓印護符，皆重用原版 DST 護符資源以維持高相容性與平衡性。
- **伺服器端防刷理智獎勵**：
  - 驗證玩家存活且非鬼魂狀態。
  - 驗證 `mode`、`puzzle_id` 型別、有限整數與合法範圍，並於伺服器端重放確定性行動日誌（`VerifyCompletion`）確認真實通關／波次達成後才會發放。
  - 驗證玩家半徑 `12` 內存在**燃燒中**的合法火源（`campfire`、`firepit`、`coldfire`、`coldfirepit`、`dragonflyfurnace`、`nightlight`）。
  - 每名玩家獨立冷卻時間、請求節流、提示訊息節流與上限封頂（玩家離線時自動清理記憶體狀態，時鐘異常時失敗關閉）。
- **四語完全對齊**：`zh-TW`、`zh-CN`、`en`、`ja`（鍵集合一致，無缺漏或空字串）。

## 模組設定選項

| 設定鍵 | 預設值 | 可選值 | 說明 |
| --- | --- | --- | --- |
| `hotkey` | `KEY_K` | `KEY_K`、`KEY_J`、`KEY_L`、`KEY_G`、`KEY_H`、`KEY_B`、`KEY_O`、`KEY_P`、`""` | 開啟／關閉星盤介面的快捷鍵（輸入框／暫停選單時自動略過） |
| `enable_runes` | `true` | `true`、`false` | 是否啟用四枚可製作元素護符 |
| `sanity_reward` | `15` | `0`、`5`、`10`、`15`、`20`、`25`、`30` | 單次理智獎勵上限（設為 `0` 停用） |
| `sanity_cooldown` | `120` | `30`、`60`、`120`、`180`、`300`、`600` | 每名玩家的理智獎勵冷卻時間（秒） |
| `language` | `auto` | `auto`、`zh-TW`、`zh-CN`、`en`、`ja` | 介面語言（`auto` 依遊戲語言自動偵測） |

## 本機開發、測試與打包

本專案建置工具使用**零外部相依的 Node.js 22 內建模組**，核心測試使用標準 **Lua 5.1**。

```sh
# 1. 檢查所有 Lua 5.1 語法
find . -name '*.lua' -not -path './.git/*' -exec luac5.1 -p {} +

# 2. 執行完整單元測試與 DST Mock 整合測試
lua5.1 tests/run_tests.lua

# 3. 公開邊界掃描 + 確定性產生 PNG 與 Workshop ZIP
node scripts/build.mjs
```

建置完成後會在 `dist/` 產生：

- `dist/sr-dst-0.1.0-workshop.zip`（內含 `sr-dst/` 根目錄）
- `dist/modicon.png`（128×128）
- `dist/preview.png`（512×512）
- `dist/SHA256SUMS.txt`

## 安裝至本地 DST

1. 解壓縮 `dist/sr-dst-0.1.0-workshop.zip`，使資料夾結構為 `mods/sr-dst/modinfo.lua`。
2. `modmain.lua` 不會在執行期 `Assets` 註冊尚未編譯的 `modicon.tex`／`modicon.xml`，因此解壓後直接啟動遊戲不會出現缺檔錯誤，星盤介面與護符均使用內建原版貼圖。
3. 若要在模組清單顯示自訂圖示或正式上架 Steam Workshop，`modinfo.lua` 已宣告 `modicon.xml`／`modicon.tex`，請依 [docs/publishing.md](docs/publishing.md) 使用 Klei Mod Tools（`ktech`）將 `modicon.png` 轉檔為 `modicon.tex`。
4. 啟動 *Don't Starve Together* 並在世界設定中啟用 `Shattered Realms: Campfire Astrolabe`。

## 驗證狀態

- **已通過自動化驗證**：Lua 5.1 語法檢查、四語鍵集合一致性檢查、6 關解謎／6 種反應／無盡波次引擎測試、DST 沙盒 Mock（防刷 RPC、快捷鍵焦點閘門、UI 流程、護符 prefab）、公開邊界掃描與雙次確定性建置 SHA-256 比對。
- **待驗收**：實際 *Don't Starve Together* 客戶端／專用伺服器啟動測試，以及透過 Klei Mod Tools 將 `modicon.png` 編譯為 `modicon.tex` 的工坊上傳驗收。

## 碎界衍生生態導航

| 倉庫 | 定位 | 連結 |
| --- | --- | --- |
| `sr-demo` | 網頁免登入試玩版（離線六角戰棋） | [Hoshivel/sr-demo](https://github.com/Hoshivel/sr-demo) |
| `sr-mini` | 2D 微縮版 | [Hoshivel/sr-mini](https://github.com/Hoshivel/sr-mini) |
| `sr-wallpaper` | 互動桌布 | [Hoshivel/sr-wallpaper](https://github.com/Hoshivel/sr-wallpaper) |
| `sr-mc` | Minecraft 連動模組 | [Hoshivel/sr-mc](https://github.com/Hoshivel/sr-mc) |
| **`sr-dst`** | **Don't Starve Together 營火星盤模組（本倉庫）** | [Hoshivel/sr-dst](https://github.com/Hoshivel/sr-dst) |
| `sr-balatro` | Balatro 衍生模組 | [Hoshivel/sr-balatro](https://github.com/Hoshivel/sr-balatro) |
| `sr-mindustry` | Mindustry 衍生模組 | [Hoshivel/sr-mindustry](https://github.com/Hoshivel/sr-mindustry) |
| `sr-terraria` | Terraria 衍生模組 | [Hoshivel/sr-terraria](https://github.com/Hoshivel/sr-terraria) |
| `sr-stardew` | Stardew Valley 衍生模組 | [Hoshivel/sr-stardew](https://github.com/Hoshivel/sr-stardew) |
| `sr-sts` | Slay the Spire 衍生模組 | [Hoshivel/sr-sts](https://github.com/Hoshivel/sr-sts) |

## 授權

本倉庫採 [Apache-2.0](LICENSE) 授權。
