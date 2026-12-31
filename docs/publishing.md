# Steam Workshop 與 WeGame 發布指南（v1.0.0）

本文件說明如何將 `sr-dst`（**Shattered Realms: Campfire Astrolabe**／營火星樞 1.0：永恆領域元素戰棋）整理並上架至 Steam Workshop 與 WeGame 模組工坊。

> **目前狀態**：本機已通過純 JS KTEX v1 圖集編譯驗證、Lua 5.1 語法與單元測試、24★ 試煉與星途破局測試、DST Mock 防刷整合測試及雙次可重現打包；**實機 DST 客戶端／專用伺服器啟動驗收與工坊上傳仍為 `待驗收`**。

## 1. 上架資訊清單

- **模組名稱**：`Shattered Realms: Campfire Astrolabe`
- **建議副標（正體）**：`營火星樞 1.0：永恆領域元素戰棋`
- **版本號**：`1.0.0`
- **授權**：Apache-2.0
- **標籤（Tags）**：`shattered_realms`, `tactics`, `roguelike`, `puzzle`, `campfire`, `sanity`
- **導流連結（含 UTM 標記，皆於白名單內）**：
  - 網頁免登入試玩：`https://demo.sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about`
  - 碎界官網：`https://sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about`
  - Hoshivel 首頁：`https://hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about`
  - 原始碼倉庫：`https://github.com/Hoshivel/sr-dst`

## 2. 一鍵編譯產物（免外部 `ktech`）

執行 `npm run build`（即 `node scripts/build.mjs`）後，會自動透過 `scripts/gen-assets.mjs` 以純 Node.js 編譯所有 **Klei KTEX v1** 貼圖與 `.xml` 圖集，並在 `dist/` 產生：

- `dist/sr-dst-1.0.0-workshop.zip`（解壓縮即得完整可執行的 `sr-dst/` 目錄，已包含 `modicon.tex`、`images/sr_astral_ui.tex`、`images/inventoryimages/sr_runes.tex` 與對應 `.xml`）
- `dist/modicon.png`（128×128）
- `dist/preview.png`（512×512 工坊預覽封面）
- `dist/SHA256SUMS.txt`

### 上架步驟

1. 解壓縮 `dist/sr-dst-1.0.0-workshop.zip` 至本地 DST 模組工作目錄（例如 `.../Don't Starve Together/mods/sr-dst/`）。
2. 確認目錄內已包含 `modicon.tex`、`modicon.xml`、`images/sr_astral_ui.tex`／`.xml` 與 `images/inventoryimages/sr_runes.tex`／`.xml`。
3. 使用 **Don't Starve Mod Uploader** 開啟該目錄，將 `dist/preview.png` 設為工坊封面圖，核對 `modinfo.lua` 欄位後提交。

## 3. 截圖與實機驗收檢核表（待驗收）

- [ ] 實機 DST 客戶端啟動模組無錯誤，模組清單圖示（`modicon.tex`）、棋盤圖集（`sr_astral_ui.tex`）與物品欄圖示（`sr_runes.tex`）皆正確渲染無色偏／滲邊。
- [ ] 右上角「營火星樞」HUD 按鈕與快捷鍵 `K` 不遮擋原版 HUD，且於聊天輸入框／暫停選單開啟時不誤觸發。
- [ ] 實機測試模式 1《星途破局》五選三編隊、移動、石質高地 +25%、終結技、8 節點星軌與永恆四季同步徽章。
- [ ] 實機測試模式 2《元素煉金試煉》8 關 24★ 與伺服器端防刷十道閘門（遠離火源拒絕、冷卻拒絕、重複刷取同試煉拒絕、首次里程碑贈禮發放）。
- [ ] 實機測試模式 3《星樞圖鑑與營火聯動》外部連結兩段式確認流程。
- [ ] `enable_runes = true` 時四枚元素護符與「營火星盤」可正常製作、裝備與使用呼出星盤；`enable_runes = false` 時完全停用。
- [ ] WeGame 與 Steam Workshop 雙平台文案、標籤與預覽圖核對完成。

## 4. 設定鍵參考

| 設定鍵 | 預設值 | 說明 |
| --- | --- | --- |
| `hotkey` | `KEY_K` | 切換星盤介面的快捷鍵（設為空字串可停用） |
| `enable_runes` | `true` | 是否啟用四枚元素護符與隨身營火星盤 |
| `sanity_reward` | `15` | 靠近燃燒火源時單次理智獎勵上限（`0` 停用全部營火獎勵） |
| `sanity_cooldown` | `120` | 伺服器端每名玩家的獎勵冷卻秒數 |
| `language` | `auto` | 介面語言（`auto`、`zh-TW`、`zh-CN`、`en`、`ja`） |
