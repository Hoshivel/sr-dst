# Steam Workshop 與 WeGame 發布指南

本文件說明如何將 `sr-dst`（**Shattered Realms: Campfire Astrolabe**／營火旁的碎界星盤）整理並上架至 Steam Workshop 與 WeGame 模組工坊。

> **目前狀態**：本機已通過 Lua 5.1 語法檢查、純引擎與 DST Mock 單元測試及可重現建置打包；**實機 DST 客戶端／專用伺服器啟動驗收與 Klei `.tex` 圖集編譯仍為 `待驗收`**。

## 1. 上架資訊清單

- **模組名稱**：`Shattered Realms: Campfire Astrolabe`
- **建議副標（正體）**：`營火旁的碎界星盤＋四元素護符`
- **版本號**：`0.1.0`
- **授權**：Apache-2.0
- **標籤（Tags）**：`shattered_realms`, `minigame`, `puzzle`, `campfire`, `sanity`
- **導流連結（含 UTM 標記）**：
  - 網頁免登入試玩：`https://demo.sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about`
  - 碎界官網：`https://sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about`
  - 原始碼倉庫：`https://github.com/Hoshivel/sr-dst`

## 2. 產物準備與 `.tex` 轉檔步驟

執行 `node scripts/build.mjs` 後，會在 `dist/` 產生以下檔案：

- `dist/sr-dst-0.1.0-workshop.zip`（解壓縮即得 `sr-dst/` 目錄，可放入 DST `mods/`）
- `dist/modicon.png`（128×128 確定性像素圖）
- `dist/preview.png`（512×512 確定性預覽圖）
- `dist/SHA256SUMS.txt`

由於 Klei 引擎載入模組清單圖示需要 `.tex` 貼圖與 `modicon.xml` 對應，本模組特意未在 `modmain.lua` 的執行期 `Assets` 宣告未編譯的 `modicon.tex`，避免本機解壓執行時跳出缺檔錯誤；**正式上架 Steam Workshop 前必須先完成 `.tex` 轉檔**以顯示自訂圖示：

1. 在 Steam 安裝 **Don't Starve Mod Tools**（內含 `ktech` 與 `Mod Uploader`）。
2. 解壓縮 `dist/sr-dst-0.1.0-workshop.zip` 至本地工作目錄（例如 `.../Don't Starve Together/mods/sr-dst/`）。
3. 使用 `ktech` 或 `Texture Converter` 將 `modicon.png` 轉檔為同目錄下的 `modicon.tex`：
   ```sh
   ktech modicon.png modicon.tex
   ```
   （若需配合工坊預覽，也可將 `preview.png` 作為 Workshop Uploader 的預覽封面圖片上傳。）
4. 確認 `modicon.xml` 內容仍正確指向 `modicon.tex`（`u1="0" u2="1" v1="0" v2="1"`）。
5. 透過 **Don't Starve Mod Uploader** 開啟該目錄，確認 `modinfo.lua` 欄位與預覽圖無誤後提交。

## 3. 截圖與實機驗收檢核表（待驗收）

- [ ] 實機 DST 客戶端啟動模組無錯誤，左上／右上模組圖示（`modicon.tex`）正常顯示。
- [ ] 右上角「星盤」HUD 按鈕不遮擋地圖、時鐘與狀態欄。
- [ ] 聊天輸入框、暫停選單、地圖開啟時，快捷鍵 `K` 不會誤觸發星盤畫面。
- [ ] 實機通關至少一關解謎，並確認遠離火源與冷卻中會被伺服器正確拒絕。
- [ ] 實機靠近燃燒營火、石頭火坑、龍蠅火爐可正常獲得單次上限理智獎勵。
- [ ] `enable_runes = true` 時四枚元素護符可製作與裝備；`enable_runes = false` 時配方與物件完全停用。
- [ ] WeGame 與 Steam Workshop 雙平台文案、標籤與預覽圖核對完成。

## 4. 設定鍵參考

| 設定鍵 | 預設值 | 說明 |
| --- | --- | --- |
| `hotkey` | `KEY_K` | 切換星盤介面的快捷鍵（設為空字串可停用） |
| `enable_runes` | `true` | 是否啟用四枚可製作元素護符 |
| `sanity_reward` | `15` | 靠近燃燒火源時單次理智獎勵上限（`0` 停用） |
| `sanity_cooldown` | `120` | 伺服器端每名玩家的理智獎勵冷卻秒數 |
| `language` | `auto` | 介面語言（`auto`、`zh-TW`、`zh-CN`、`en`、`ja`） |
