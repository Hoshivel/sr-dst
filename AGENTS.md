<!-- hoshivel:agent-rules v1 -> https://github.com/Hoshivel/workspace -->

# AGENTS.md — sr-dst

> 共通流程以 [workspace](https://github.com/Hoshivel/workspace) 的 `AGENTS.md`
> 為準；本檔只列本倉庫規則。外部貢獻者不需要 workspace，可略過 §0。

本倉庫為公開倉庫（Apache-2.0），實作 Don't Starve Together 模組
「Shattered Realms: Campfire Astrolabe」（營火旁的碎界星盤＋四元素護符）。

## 0. 開工前

1. 把 [workspace](https://github.com/Hoshivel/workspace) clone 到本倉庫的相鄰目錄，
   先讀其中的 `focus.md` 與 `AGENTS.md`；取不到就停止並說明。
2. 待辦與日誌寫在那個倉庫，不得在本倉庫另建副本。

## 規則

1. 僅使用標準 **Lua 5.1** 語法與語意（不得使用 `goto`、`//`、位元運算子、`table.pack`/`table.unpack`、`utf8` 函式庫）。
2. 核心引擎 `scripts/sr_dst/board_engine.lua` 與語系檔 `scripts/sr_dst/locales.lua` 必須保持零 DST 全域相依，可於純 `lua5.1` 環境獨立測試。
3. 建置與打包腳本 `scripts/build.mjs` 使用零外部相依的 Node.js 22 內建模組，產物必須可重現（位元組一致）。
4. 嚴禁提交任何內部服務名稱、私網位址、金鑰、token、憑證或非公開拓撲資訊。
5. 四語字典（`zh-TW`、`zh-CN`、`en`、`ja`）必須維持鍵集合完全一致且無空字串。
6. 文件使用正體中文（`zh-TW`），程式碼註解使用英文。

## 驗證

改動後依序執行：

```sh
find . -name '*.lua' -not -path './.git/*' -exec luac5.1 -p {} +
lua5.1 tests/run_tests.lua
node scripts/build.mjs
```
