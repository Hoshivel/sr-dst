name = "Shattered Realms: Campfire Astrolabe"
description = [[營火旁的碎界星盤 — Shattered Realms: Campfire Astrolabe

在營火旁展開 6x6 元素連鎖星盤小遊戲（五符文、六種元素反應、6 關解謎與無盡波次聖物構築），並附帶可開關的四元素平衡護符。
靠近燃燒中的火源通關時，可於伺服器驗證與冷卻限制下恢復少量理智值。

Play the 6x6 elemental chain puzzle beside your campfire with 5 runes, 6 elemental reactions, 6 handcrafted puzzles, endless roguelite waves, and 4 optional balanced charms. Claim a capped Sanity reward near a lit fire with server-side cooldown protection.

Web Demo: https://demo.sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about
Official Site: https://sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about]]

author = "Hoshivel"
version = "0.1.0"
forumthread = ""

api_version = 10
dst_compatible = true
dont_starve_compatible = false
reign_of_giants_compatible = false

all_clients_require_mod = true
client_only_mod = false

icon_atlas = "modicon.xml"
icon = "modicon.tex"

server_filter_tags = { "shattered_realms", "minigame", "puzzle", "campfire", "sanity" }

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
        label = "Elemental Charms / 四元素護符",
        hover = "Enable optional craftable Flame, Frost, Wall, and Vine charms.",
        options = {
            { description = "Enabled / 啟用", data = true },
            { description = "Disabled / 關閉", data = false },
        },
        default = true,
    },
    {
        name = "sanity_reward",
        label = "Sanity Reward / 理智獎勵",
        hover = "Sanity restored on valid claim near a lit fire (0 disables reward).",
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
        label = "Sanity Cooldown / 理智冷卻",
        hover = "Per-player server cooldown in seconds between Sanity rewards.",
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
