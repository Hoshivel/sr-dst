name = "Shattered Realms: Campfire Astrolabe"
description = [[營火星樞 1.0：永恆領域元素戰棋 — Shattered Realms: Campfire Astrolabe (v1.0.0)

專為 Don't Starve Together 打造的自製像素圖集元素戰棋模組（內建純編譯 KTEX 貼圖，免外部工具）：
• 模式 1《星途破局》：五位碎界英雄（白棠／赤焰／暗影／青蘿／灰燼）五選三、石質高地 +25% 傷害、終結技、18 張戰術卡牌、10 枚聖物、8 節點永恆星軌（永夜巨像 Boss），並自動與永恆領域四季同步修正！
• 模式 2《元素煉金試煉（8 關）》：24★ 三星評級解謎，支援復原與重置。
• 模式 3《星樞圖鑑與營火聯動》：元素連鎖與四季共鳴速查，搭配兩段確認官方生態連結。
• 五件自製圖示製作物：四元素護符＋隨身「營火星盤」；靠近燃燒火源通關享伺服器防刷理智、體溫穩固與首次里程碑贈禮。

Custom KTEX pixel-art elemental tactics board beside your DST campfire: 5-Hero Roguelike Expedition across an 8-node Constant Constellation with live 4-Season modifiers, 8 Par-scored Alchemy Trials (24★), 5 craftable runes/astrolabe, and strict server-authoritative hearth rewards.

Web Demo: https://demo.sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about
Official Site: https://sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about]]

author = "Hoshivel"
version = "1.0.0"
forumthread = ""

api_version = 10
dst_compatible = true
dont_starve_compatible = false
reign_of_giants_compatible = false

all_clients_require_mod = true
client_only_mod = false

icon_atlas = "modicon.xml"
icon = "modicon.tex"

server_filter_tags = { "shattered_realms", "tactics", "roguelike", "puzzle", "campfire", "sanity" }

configuration_options = {
    {
        name = "hotkey",
        label = "Board Hotkey / 星盤快捷鍵",
        hover = "Key to toggle the Campfire Astrolabe UI when not typing in chat.",
        options = {
            { description = "K (Default)", data = "KEY_K" },
            { description = "J", data = "KEY_J" },
            { description = "L", data = "KEY_L" },
            { description = "G", data = "KEY_G" },
            { description = "H", data = "KEY_H" },
            { description = "B", data = "KEY_B" },
            { description = "O", data = "KEY_O" },
            { description = "P", data = "KEY_P" },
            { description = "Disabled", data = "" },
        },
        default = "KEY_K",
    },
    {
        name = "enable_runes",
        label = "Elemental Runes & Astrolabe / 元素護符與星盤",
        hover = "Enable craftable Flame, Frost, Vine, Rift runes and portable Campfire Astrolabe.",
        options = {
            { description = "Enabled / 啟用", data = true },
            { description = "Disabled / 關閉", data = false },
        },
        default = true,
    },
    {
        name = "sanity_reward",
        label = "Sanity Reward / 理智獎勵",
        hover = "Sanity restored on valid claim near a lit fire (0 disables all hearth rewards).",
        options = {
            { description = "0 (Disabled)", data = 0 },
            { description = "5", data = 5 },
            { description = "10", data = 10 },
            { description = "15 (Default)", data = 15 },
            { description = "20", data = 20 },
            { description = "25", data = 25 },
            { description = "30", data = 30 },
        },
        default = 15,
    },
    {
        name = "sanity_cooldown",
        label = "Sanity Cooldown / 獎勵冷卻",
        hover = "Per-player server cooldown in seconds between campfire rewards.",
        options = {
            { description = "30s", data = 30 },
            { description = "60s", data = 60 },
            { description = "120s (Default)", data = 120 },
            { description = "180s", data = 180 },
            { description = "300s", data = 300 },
            { description = "600s", data = 600 },
        },
        default = 120,
    },
    {
        name = "language",
        label = "Language / 介面語言",
        hover = "UI display language for the Campfire Astrolabe.",
        options = {
            { description = "Auto / 自動", data = "auto" },
            { description = "正體中文 (zh-TW)", data = "zh-TW" },
            { description = "简体中文 (zh-CN)", data = "zh-CN" },
            { description = "English (en)", data = "en" },
            { description = "日本語 (ja)", data = "ja" },
        },
        default = "auto",
    },
}
