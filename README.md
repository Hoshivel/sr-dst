[✦ 碎界官網](https://sr.hoshivel.com/?utm_source=sr_dst&utm_medium=readme) · [▶ 網頁免登入試玩](https://demo.sr.hoshivel.com/?utm_source=sr_dst&utm_medium=readme) · [Minecraft (sr-mc)](https://github.com/Hoshivel/sr-mc) · [2D 微縮版 (sr-mini)](https://github.com/Hoshivel/sr-mini) · [互動桌布 (sr-wallpaper)](https://github.com/Hoshivel/sr-wallpaper)

# Shattered Realms: Campfire Astrolabe (`sr-dst`) v1.0.0

**《營火星樞 1.0：永恆領域元素戰棋》＋五件自製像素圖示製作物** — 專為 *Don't Starve Together*（飢荒聯機版）打造的深度元素戰棋模組（v1.0.0），內建純 Node.js 22 編譯的 **Klei KTEX v1 二進位貼圖圖集**，無需外部 `ktech` 工具即可開箱顯示全手繪哥德羊皮紙／星圖風格像素美術！

在營火旁按下 `K`、點擊右上角「營火星樞」按鈕或使用隨身製作物「營火星盤」，即可展開 6×6 元素戰棋盤，於三大模式中體驗五位碎界英雄、石質高地壓制、永恆四季同步修正與 8 關 24★ 元素煉金試煉。

## v1.0.0 核心特色

- **純 JS 編譯 KTEX v1 像素圖集（零外部依賴、無 ASCII 占位）**：
  - `modicon.tex`／`modicon.xml`（`128×128`）與 `preview.png`（`512×512`）。
  - `images/sr_astral_ui.tex`／`images/sr_astral_ui.xml`（`512×512`，內含 80 枚含 2px 間距與半紋素內縮 UV 的手繪像素圖示：10 種地形、5 位碎界英雄、6 種敵影＋永夜巨像 Boss、10 枚聖物、5 種符文、四季徽章、哥德四角雕飾與狀態徽章）。
  - `images/inventoryimages/sr_runes.tex`／`images/inventoryimages/sr_runes.xml`（`256×128`，5 件專屬物品欄圖示）。
- **模式 1 —《星途破局》五英雄戰棋 Roguelike**：
  - **五位碎界英雄五選三**：白棠（冰霜／3 層凍結）、赤焰（烈焰／浴火重生）、暗影（弱點收割）、青蘿（劇毒／藤蔓封鎖）、灰燼（灰霧護盾／裂隙位移）。
  - **完整戰棋機制**：手動移動與石質高地 `+25%` 壓制、終結技（`0..100%`）、灼燒／冰霜／3 層凍結／劇毒／纏繞／易傷／致盲／浴火重生、**18 張戰術卡牌**、**10 枚聖物**與 **8 節點永恆星軌**（遭遇戰／奇遇事件／營火休整／菁英戰／星樞寶庫／**永夜巨像 Boss**）。
  - **永恆四季即時同步**：自動讀取 DST `TheWorld.state.season`（秋平衡 `+1 AP`／冬永凍 `+1 冰霜`／春霖雨蔓生蒸氣強化／夏烈陽野火 `+1 灼燒`）。
- **模式 2 —《元素煉金試煉（8 關／24★）》**：
  - 8 道確定性可解的三星評級元素連鎖謎題，涵蓋野火蔓延、蔓火引爆、霜凝碎裂、蒸氣迷霧、裂隙墜淵與築壁撞擊，支援復原（Undo）與重置（Reset）。
- **模式 3 —《星樞圖鑑與營火聯動》**：
  - 元素反應與四季共鳴速查，並提供採**嚴格官方白名單＋兩段式確認**的生態導航（`demo.sr.hoshivel.com`、`sr.hoshivel.com`、`hoshivel.com`、`github.com/Hoshivel/sr-dst`）。
- **五件可製作專屬物件（可於設定關閉）**：
  - 四枚元素護符：`sr_flame_rune`（焰印護符）、`sr_frost_rune`（霜印護符）、`sr_vine_rune`（蔓印護符）、`sr_rift_rune`（裂隙護符）。
  - 隨身工具：`sr_campfire_astrolabe`（營火星盤），裝備後使用即可直接呼出戰棋介面。
- **伺服器端嚴格防刷營火獎勵**：
  - 依遞增成本十道閘門驗證：`ismastersim` 與存活非鬼魂狀態 → 有限伺服器時鐘 → 請求節流 → 獎勵開關 → 嚴格負載型別範圍 → O(1) 冷卻（時鐘回退失敗關閉） → **O(1) 單調里程碑**（防止重複刷取同一試煉或同進度，離線不重置） → 半徑 `12` 內燃燒火源檢查 → 伺服器無 Undo 拷貝決定論重放 → 原子發放封頂理智、溫和體溫穩固（±8°C 上限）與首次里程碑贈禮（金塊／噩夢燃料）。
- **四語完全對齊**：`zh-TW`、`zh-CN`、`en`、`ja`（243 組鍵集合完全一致且無空字串）。

## 模組設定選項

| 設定鍵 | 預設值 | 可選值 | 說明 |
| --- | --- | --- | --- |
| `hotkey` | `KEY_K` | `KEY_K`、`KEY_J`、`KEY_L`、`KEY_G`、`KEY_H`、`KEY_B`、`KEY_O`、`KEY_P`、`""` | 開啟／關閉星盤介面的快捷鍵（輸入框／暫停選單時自動略過） |
| `enable_runes` | `true` | `true`、`false` | 是否啟用四枚元素護符與隨身營火星盤 |
| `sanity_reward` | `15` | `0`、`5`、`10`、`15`、`20`、`25`、`30` | 單次理智獎勵上限（設為 `0` 關閉所有營火獎勵） |
| `sanity_cooldown` | `120` | `30`、`60`、`120`、`180`、`300`、`600` | 每名玩家的伺服器冷卻時間（秒） |
| `language` | `auto` | `auto`、`zh-TW`、`zh-CN`、`en`、`ja` | 介面語言（`auto` 依遊戲語言自動偵測） |

## 本機開發、測試與打包

本專案建置與 KTEX 編譯使用**零外部相依的 Node.js 22 內建模組**，核心邏輯與測試使用標準 **Lua 5.1**。

```sh
# 1. 編譯所有 KTEX v1 圖集、驗證 Lua<->XML 參照並確定性打包 Workshop ZIP
npm run build

# 2. 檢查所有 Lua 5.1 語法
find . -name '*.lua' -not -path './.git/*' -exec luac5.1 -p {} +

# 3. 執行完整單元測試、24★ 試煉通關、KTEX 驗證與 DST Mock 整合測試
npm test
```

建置完成後會在 `dist/` 產生：

- `dist/sr-dst-1.0.0-workshop.zip`（內含 `sr-dst/` 根目錄與全部已編譯 `.tex`／`.xml`）
- `dist/modicon.png`（128×128）
- `dist/preview.png`（512×512）
- `dist/SHA256SUMS.txt`

## 安裝至本地 DST

1. 解壓縮 `dist/sr-dst-1.0.0-workshop.zip`，使資料夾結構為 `mods/sr-dst/modinfo.lua`。
2. `modicon.tex`、`images/sr_astral_ui.tex` 與 `images/inventoryimages/sr_runes.tex` 均已由純 JS KTEX v1 編譯器直接內建，無需再跑 `ktech`。
3. 啟動 *Don't Starve Together* 並在世界設定中啟用 `Shattered Realms: Campfire Astrolabe`。

## 驗證狀態

- **已通過自動化驗證**：純 JS KTEX v1 二進位標頭／尺寸／Bottom-Up 翻轉／XML UV 驗證、Lua↔XML 貼圖全參照檢查、Lua 5.1 語法檢查、四語 243 鍵對齊檢查、8 關試煉 24/24★ 三星驗證、5 英雄星途破局（含高地、3 層凍結、浴火重生、四季修正、永夜巨像 Boss）測試、DST Mock 防刷十道閘門與單調里程碑測試、公開邊界掃描與雙次確定性建置 SHA-256 比對。
- **待驗收**：實際 *Don't Starve Together* 客戶端／專用伺服器實機啟動與 Steam Workshop／WeGame 上架目視驗收。

## 碎界衍生生態導航

| 倉庫 | 定位 | 連結 |
| --- | --- | --- |
| `sr-demo` | 網頁免登入試玩版（離線六角戰棋） | [Hoshivel/sr-demo](https://github.com/Hoshivel/sr-demo) |
| `sr-mini` | 2D 微縮版 | [Hoshivel/sr-mini](https://github.com/Hoshivel/sr-mini) |
| `sr-wallpaper` | 互動桌布 | [Hoshivel/sr-wallpaper](https://github.com/Hoshivel/sr-wallpaper) |
| `sr-mc` | Minecraft 連動模組 | [Hoshivel/sr-mc](https://github.com/Hoshivel/sr-mc) |
| **`sr-dst`** | **Don't Starve Together 營火星樞模組（本倉庫）** | [Hoshivel/sr-dst](https://github.com/Hoshivel/sr-dst) |
| `sr-balatro` | Balatro 衍生模組 | [Hoshivel/sr-balatro](https://github.com/Hoshivel/sr-balatro) |
| `sr-mindustry` | Mindustry 衍生模組 | [Hoshivel/sr-mindustry](https://github.com/Hoshivel/sr-mindustry) |
| `sr-terraria` | Terraria 衍生模組 | [Hoshivel/sr-terraria](https://github.com/Hoshivel/sr-terraria) |
| `sr-stardew` | Stardew Valley 衍生模組 | [Hoshivel/sr-stardew](https://github.com/Hoshivel/sr-stardew) |
| `sr-sts` | Slay the Spire 衍生模組 | [Hoshivel/sr-sts](https://github.com/Hoshivel/sr-sts) |

## 授權

本倉庫採 [Apache-2.0](LICENSE) 授權。
