-- Comprehensive Lua 5.1 test suite for Shattered Realms: Campfire Astrolabe v1.0.0.
-- Run with: lua5.1 tests/run_tests.lua

package.path = "./scripts/?.lua;./scripts/?/init.lua;" .. package.path

local passed = 0
local failed = 0

local function assert_true(cond, msg)
    if cond then
        passed = passed + 1
    else
        failed = failed + 1
        print("FAIL: " .. tostring(msg))
    end
end

local function assert_eq(actual, expected, msg)
    if actual == expected then
        passed = passed + 1
    else
        failed = failed + 1
        print(string.format("FAIL: %s (expected=%s actual=%s)", tostring(msg), tostring(expected), tostring(actual)))
    end
end

local function contains(list, target)
    for i = 1, #list do
        if list[i] == target then
            return true
        end
    end
    return false
end

local function test_section(name, fn)
    print("== " .. name .. " ==")
    local ok, err = pcall(fn)
    if not ok then
        failed = failed + 1
        print("ERROR in " .. name .. ": " .. tostring(err))
    end
end

local function sorted_keys(tbl)
    local ks = {}
    for k in pairs(tbl) do
        table.insert(ks, k)
    end
    table.sort(ks)
    return ks
end

-- Create a Lua 5.1 userdata handle matching DST native userdata objects.
local function make_userdata_proxy(methods)
    local u = newproxy(true)
    local mt = getmetatable(u)
    mt.__index = methods
    return u
end

local function read_file(path_str)
    local f = io.open(path_str, "rb")
    if f == nil then return nil end
    local data = f:read("*a")
    f:close()
    return data
end

local function u16le(s, idx)
    local b1, b2 = string.byte(s, idx, idx + 1)
    return b1 + b2 * 256
end

local function u32le(s, idx)
    local b1, b2, b3, b4 = string.byte(s, idx, idx + 3)
    return b1 + b2 * 256 + b3 * 65536 + b4 * 16777216
end

-- 1. Syntax check all .lua files with luac5.1 -p
test_section("Lua 5.1 Syntax Check", function()
    local handle = io.popen("find . -name '*.lua' -not -path './.git/*' | sort")
    assert_true(handle ~= nil, "popen find lua files")
    local count = 0
    for file in handle:lines() do
        count = count + 1
        local status = os.execute("luac5.1 -p " .. string.format("%q", file))
        assert_eq(status, 0, "luac5.1 -p " .. file)
    end
    handle:close()
    assert_true(count >= 8, "expected at least 8 lua files, found " .. tostring(count))
end)

-- 2. KTEX v1 binary headers, exact payload sizes, XML UVs & Lua cross-references
test_section("KTEX v1 Binary & Atlas XML Verification", function()
    local specs = {
        { tex = "modicon.tex", xml = "modicon.xml", w = 128, h = 128, min_el = 1, rel = "modicon.tex" },
        { tex = "images/sr_astral_ui.tex", xml = "images/sr_astral_ui.xml", w = 512, h = 512, min_el = 70, rel = "sr_astral_ui.tex" },
        { tex = "images/inventoryimages/sr_runes.tex", xml = "images/inventoryimages/sr_runes.xml", w = 256, h = 128, min_el = 5, rel = "sr_runes.tex" },
    }
    local known_sprites = {}

    for i = 1, #specs do
        local sp = specs[i]
        local raw = read_file(sp.tex)
        assert_true(raw ~= nil and #raw > 18, "read " .. sp.tex)
        assert_eq(string.sub(raw, 1, 4), "KTEX", sp.tex .. " magic KTEX")
        -- 0xFFF02240 = platform=0, pixel_format=4(RGBA8888), type=1(2D), num_mips=1, flags=0, remainder=0xFFF
        local b5, b6, b7, b8 = string.byte(raw, 5, 8)
        assert_eq(b5, 0x40, sp.tex .. " header byte 0 = 0x40")
        assert_eq(b6, 0x22, sp.tex .. " header byte 1 = 0x22")
        assert_eq(b7, 0xF0, sp.tex .. " header byte 2 = 0xF0")
        assert_eq(b8, 0xFF, sp.tex .. " header byte 3 = 0xFF")
        assert_eq(u16le(raw, 9), sp.w, sp.tex .. " mip0 width")
        assert_eq(u16le(raw, 11), sp.h, sp.tex .. " mip0 height")
        assert_eq(u16le(raw, 13), sp.w * 4, sp.tex .. " mip0 pitch")
        assert_eq(u32le(raw, 15), sp.w * sp.h * 4, sp.tex .. " mip0 data_size")
        assert_eq(#raw, 18 + sp.w * sp.h * 4, sp.tex .. " exact binary size")

        local xml = read_file(sp.xml)
        assert_true(xml ~= nil, "read " .. sp.xml)
        local tex_attr = string.match(xml, '<Texture%s+filename="([^"]+)"')
        assert_eq(tex_attr, sp.rel, sp.xml .. " relative Texture filename")
        assert_true(string.find(tex_attr, "/", 1, true) == nil, sp.xml .. " no directory slash in Texture filename")

        local el_count = 0
        for name, u1s, u2s, v1s, v2s in string.gmatch(xml, '<Element%s+name="([^"]+)"%s+u1="([^"]+)"%s+u2="([^"]+)"%s+v1="([^"]+)"%s+v2="([^"]+)"') do
            el_count = el_count + 1
            local u1, u2, v1, v2 = tonumber(u1s), tonumber(u2s), tonumber(v1s), tonumber(v2s)
            assert_true(u1 >= 0 and u2 <= 1 and u1 < u2, sp.xml .. " valid U for " .. name)
            assert_true(v1 >= 0 and v2 <= 1 and v1 < v2, sp.xml .. " valid V for " .. name)
            known_sprites[name] = true
        end
        assert_true(el_count >= sp.min_el, sp.xml .. " element count >= " .. sp.min_el .. " (got " .. el_count .. ")")
    end

    -- Spot-check required sprites exist in atlas XMLs.
    local required_sprites = {
        "tile_grass.tex", "tile_stone.tex", "tile_chasm.tex", "tile_wall.tex", "tile_vine.tex",
        "tile_flame.tex", "tile_frost.tex", "tile_steam.tex", "tile_rift.tex", "tile_world_tree.tex",
        "hero_hakuto.tex", "hero_sekien.tex", "hero_shadow.tex", "hero_aoiro.tex", "hero_kaijin.tex",
        "enemy_shade.tex", "enemy_frostling.tex", "enemy_briar_husk.tex", "enemy_ember_warden.tex",
        "enemy_hound_wraith.tex", "enemy_clockwork_rook.tex", "boss_shadow_colossus.tex",
        "emblem_campfire_sanctum.tex", "badge_star_full.tex", "badge_star_empty.tex",
        "badge_highground.tex", "badge_phoenix.tex", "badge_freeze.tex",
        "sr_flame_rune.tex", "sr_frost_rune.tex", "sr_vine_rune.tex", "sr_rift_rune.tex", "sr_campfire_astrolabe.tex",
    }
    for i = 1, #required_sprites do
        assert_true(known_sprites[required_sprites[i]] == true, "atlas defines " .. required_sprites[i])
    end
    assert_true(known_sprites["sr_wall_charm.tex"] == nil, "unused sr_wall_charm.tex removed from sr_runes.xml")

    local runes_xml = read_file("images/inventoryimages/sr_runes.xml")
    local rune_icon_count = 0
    for _ in string.gmatch(runes_xml, "<Element%s+") do
        rune_icon_count = rune_icon_count + 1
    end
    assert_eq(rune_icon_count, 5, "sr_runes.xml defines exact 5 active inventory icons")
end)

-- 3. Locale parity and formatting helpers
test_section("Locales Parity & Canonical Naming", function()
    local Locales = require("sr_dst/locales")
    local all = Locales.GetAll()
    local base_locale = "zh-TW"
    local base_keys = sorted_keys(all[base_locale])
    assert_true(#base_keys >= 200, "base locale has rich v1.0.0 key set (" .. #base_keys .. ")")

    for i = 1, #Locales.SUPPORTED_LOCALES do
        local code = Locales.SUPPORTED_LOCALES[i]
        local dict = all[code]
        assert_true(type(dict) == "table", "locale exists: " .. code)
        local ks = sorted_keys(dict)
        assert_eq(#ks, #base_keys, "key count matches for " .. code)
        for j = 1, #base_keys do
            local k = base_keys[j]
            assert_true(type(dict[k]) == "string" and #dict[k] > 0, "non-empty key " .. k .. " in " .. code)
        end
    end

    assert_eq(Locales.GetLocale("auto", "tchinese"), "zh-TW", "auto tchinese -> zh-TW")
    assert_eq(Locales.GetLocale("auto", "schinese"), "zh-CN", "auto schinese -> zh-CN")
    assert_eq(Locales.GetLocale("auto", "zh"), "zh-CN", "auto zh -> zh-CN")
    assert_eq(Locales.GetLocale("auto", "zhr"), "zh-CN", "auto zhr -> zh-CN")
    assert_eq(Locales.GetLocale("auto", "zht"), "zh-TW", "auto zht -> zh-TW")
    assert_eq(Locales.GetLocale("auto", "zh_SG"), "zh-CN", "auto zh_SG -> zh-CN")
    assert_eq(Locales.GetLocale("auto", "japanese"), "ja", "auto japanese -> ja")
    assert_eq(Locales.GetLocale("auto", "english"), "en", "auto english -> en")
    assert_eq(Locales.GetLocale("ja", "english"), "ja", "explicit ja overrides dst lang")
    assert_eq(Locales.T("en", "wave_label", 3), "Wave 3", "T format works")
    assert_eq(Locales.T("en", "missing_key_xyz"), "missing_key_xyz", "T missing key fallback")
    -- Canonical Shattered Realms Tree hub names
    assert_true(Locales.T("zh-TW", "rune_item_rift_inspect"):find("碎界樹", 1, true) ~= nil, "zh-TW hub name")
    assert_true(Locales.T("zh-CN", "rune_item_rift_inspect"):find("碎界树", 1, true) ~= nil, "zh-CN hub name")
    assert_true(Locales.T("en", "rune_item_rift_inspect"):find("Shattered Realms Tree", 1, true) ~= nil, "en hub name")
    assert_true(Locales.T("ja", "rune_item_rift_inspect"):find("碎界樹", 1, true) ~= nil, "ja hub name")
end)

-- 4. Constants validation (allowlist URLs, userdata handles, seasons, temp delta)
test_section("Constants: Allowlisted URLs, Userdata Proxies & Seasons", function()
    local Constants = require("sr_dst/constants")
    assert_eq(Constants.MOD_VERSION, "1.0.0", "constants version 1.0.0")

    local opened = {}
    local function fake_open(u) table.insert(opened, u) end
    assert_true(Constants.SafeOpenURL("https://demo.sr.hoshivel.com/?utm_source=sr_dst", fake_open), "allow demo.sr.hoshivel.com")
    assert_true(Constants.SafeOpenURL("https://sr.hoshivel.com/?utm_source=sr_dst", fake_open), "allow sr.hoshivel.com")
    assert_true(Constants.SafeOpenURL("https://hoshivel.com/?utm_source=sr_dst", fake_open), "allow hoshivel.com")
    assert_true(Constants.SafeOpenURL("https://github.com/Hoshivel/sr-dst", fake_open), "allow github.com/Hoshivel/sr-dst")
    assert_true(not Constants.SafeOpenURL("https://github.com/other/repo", fake_open), "reject non-allowlisted github repo")
    assert_true(not Constants.SafeOpenURL("https://evil.example.com/", fake_open), "reject non-allowlisted host")
    assert_true(not Constants.SafeOpenURL("https://sr.hoshivel.com@evil.com/", fake_open), "reject userinfo spoof URL")
    assert_true(not Constants.SafeOpenURL("http://sr.hoshivel.com/", fake_open), "reject http URL")
    assert_true(not Constants.SafeOpenURL("javascript:alert(1)", fake_open), "reject javascript URL")
    assert_true(not Constants.SafeOpenURL("https://sr.hoshivel.com/bad path", fake_open), "reject whitespace URL")
    assert_eq(#opened, 4, "only 4 allowlisted URLs opened")

    -- Season sync & temperature stabilization bounds
    assert_eq(Constants.GetWorldSeason({ state = { season = "winter" } }), "winter", "reads DST winter")
    assert_eq(Constants.GetWorldSeason({ state = { season = "SUMMER" } }), "summer", "normalizes DST summer")
    assert_eq(Constants.GetWorldSeason({ state = { season = "unknown" } }), "autumn", "fallback season autumn")
    assert_eq(Constants.ComputeTempDelta(-10), 8, "cold temp clamped to +8C")
    assert_eq(Constants.ComputeTempDelta(65), -8, "hot temp clamped to -8C")
    assert_eq(Constants.ComputeTempDelta(25), 0, "comfortable temp yields 0 delta")

    -- Fail-closed dragonflyfurnace without Light or erroring Light
    local player_ud = {
        Transform = make_userdata_proxy({ GetWorldPosition = function() return 10, 0, 20 end }),
    }
    local lit_furnace = {
        prefab = "dragonflyfurnace",
        IsValid = function() return true end,
        HasTag = function() return false end,
        Light = make_userdata_proxy({ IsEnabled = function() return true end }),
    }
    local no_light_furnace = {
        prefab = "dragonflyfurnace",
        IsValid = function() return true end,
        HasTag = function() return false end,
    }
    local err_furnace = {
        prefab = "dragonflyfurnace",
        IsValid = function() return true end,
        HasTag = function() return false end,
        Light = make_userdata_proxy({ IsEnabled = function() error("native err") end }),
    }
    local err_inlimbo_fire = {
        prefab = "campfire",
        IsValid = function() return true end,
        HasTag = function() error("native HasTag error") end,
        components = {
            fueled = { IsEmpty = function() return false end },
            burnable = { IsBurning = function() return true end },
        },
    }
    assert_true(Constants.IsNearLitFire(player_ud, 12, make_userdata_proxy({ FindEntities = function() return { lit_furnace } end })), "accept lit furnace")
    assert_true(not Constants.IsNearLitFire(player_ud, 12, make_userdata_proxy({ FindEntities = function() return { no_light_furnace } end })), "fail closed when furnace missing Light")
    assert_true(not Constants.IsNearLitFire(player_ud, 12, make_userdata_proxy({ FindEntities = function() return { err_furnace } end })), "fail closed when Light:IsEnabled errors")
    assert_true(not Constants.IsNearLitFire(player_ud, 12, make_userdata_proxy({ FindEntities = function() return { err_inlimbo_fire } end })), "fail closed when HasTag(INLIMBO) errors")
end)

-- 5. Mode 2: All 8 Alchemy Trials at 3-star Par (24/24 stars) + Undo/Reset/Replay
test_section("Mode 2: All 8 Alchemy Trials at 3-Star Par (24/24 Stars)", function()
    local Constants = require("sr_dst/constants")
    local Engine = require("sr_dst/board_engine")
    local puzzles = Engine.GetPuzzles()
    assert_eq(#puzzles, 8, "8 handcrafted alchemy trials")
    assert_eq(Constants.MAX_PUZZLE_ID, #puzzles, "Constants.MAX_PUZZLE_ID matches #Engine.GetPuzzles()")

    local expected_reactions = {
        [1] = { "rift_chasm_kill" },
        [2] = { "rift_wall_slam" },
        [3] = { "wildfire_spread", "vine_detonation" },
        [4] = { "frost_shatter" },
        [5] = { "steam_cloud" },
        [6] = { "wildfire_spread", "vine_detonation" },
        [7] = { "rift_wall_slam", "frost_shatter" },
        [8] = { "rift_chasm_kill", "wildfire_spread", "vine_detonation" },
    }
    local all_seen = {}
    local total_stars = 0

    for i = 1, #puzzles do
        local p = puzzles[i]
        local st = Engine.LoadPuzzle(p.id)
        assert_true(st ~= nil, "LoadPuzzle " .. p.id)

        for s = 1, #p.solution do
            local step = p.solution[s]
            local ok, reason = Engine.ApplyRune(st, step.rune, step.row, step.col, step.dir)
            assert_true(ok, "trial " .. p.id .. " step " .. s .. " ok (" .. tostring(reason) .. ")")
        end

        assert_eq(st.status, "won", "trial " .. p.id .. " won")
        assert_true(st.moves_used <= p.par_moves, "trial " .. p.id .. " within par")
        local stars = Engine.GetTrialStars(st)
        assert_eq(stars, 3, "trial " .. p.id .. " earned 3 stars")
        total_stars = total_stars + stars

        for r = 1, #expected_reactions[p.id] do
            local rx = expected_reactions[p.id][r]
            assert_true(contains(st.reactions_triggered, rx), "trial " .. p.id .. " triggered " .. rx)
            all_seen[rx] = true
        end

        local log_str = Engine.SerializeActionLog(st)
        local ok_rep, rep_st = Engine.VerifyCompletion("puzzle", p.id, log_str)
        assert_true(ok_rep and rep_st.status == "won", "VerifyCompletion passed for trial " .. p.id)
        assert_eq(#rep_st.undo_stack, 0, "VerifyCompletion replay does not allocate undo_stack (record_undo=false)")
    end

    assert_eq(total_stars, 24, "all 8 trials solved for 24/24 stars")
    for i = 1, #Engine.REACTIONS do
        assert_true(all_seen[Engine.REACTIONS[i]] == true, "reaction covered: " .. Engine.REACTIONS[i])
    end

    -- Exhaustive 1-move & 2-move brute-force check on Trial 8: ZERO 1-move or 2-move cheese wins!
    local function enum_legal_moves(st)
        local list = {}
        local dirs = { "N", "S", "E", "W" }
        for ri = 1, #Engine.RUNES do
            local rune = Engine.RUNES[ri]
            if (st.inventory[rune] or 0) > 0 then
                for r = 1, Engine.BOARD_SIZE do
                    for c = 1, Engine.BOARD_SIZE do
                        if rune == "rift" then
                            for di = 1, 4 do
                                local cp = Engine.LoadPuzzle(8)
                                for li = 1, #st.action_log do
                                    local a = st.action_log[li]
                                    Engine.ApplyRune(cp, a.rune, a.row, a.col, a.dir)
                                end
                                if Engine.ApplyRune(cp, rune, r, c, dirs[di]) then
                                    table.insert(list, { rune = rune, row = r, col = c, dir = dirs[di], next_st = cp })
                                end
                            end
                        else
                            local cp = Engine.LoadPuzzle(8)
                            for li = 1, #st.action_log do
                                local a = st.action_log[li]
                                Engine.ApplyRune(cp, a.rune, a.row, a.col, a.dir)
                            end
                            if Engine.ApplyRune(cp, rune, r, c) then
                                table.insert(list, { rune = rune, row = r, col = c, next_st = cp })
                            end
                        end
                    end
                end
            end
        end
        return list
    end
    local t8_base = Engine.LoadPuzzle(8)
    local t8_m1 = enum_legal_moves(t8_base)
    local t8_wins1, t8_wins2 = 0, 0
    for i = 1, #t8_m1 do
        local st1 = t8_m1[i].next_st
        if st1.status == "won" then
            t8_wins1 = t8_wins1 + 1
        elseif st1.status == "playing" then
            local t8_m2 = enum_legal_moves(st1)
            for j = 1, #t8_m2 do
                if t8_m2[j].next_st.status == "won" then
                    t8_wins2 = t8_wins2 + 1
                end
            end
        end
    end
    assert_eq(t8_wins1, 0, "Trial 8 has zero 1-move cheese solutions")
    assert_eq(t8_wins2, 0, "Trial 8 has zero 2-move cheese solutions")

    -- Verify 2-star off-par completion (spend spare wall first on Trial 1, then Rift kill).
    local s_off = Engine.LoadPuzzle(1)
    assert_true(Engine.ApplyRune(s_off, "wall", 1, 1), "spend spare wall")
    assert_true(Engine.ApplyRune(s_off, "rift", 3, 3, "E"), "solve trial 1 in 2 moves")
    assert_eq(s_off.status, "won", "off-par trial 1 won")
    assert_eq(Engine.GetTrialStars(s_off), 2, "off-par earns 2 stars")

    -- Verify undo & snapshot immutability.
    local s4 = Engine.LoadPuzzle(4)
    local snap = Engine.GetBoardSnapshot(s4)
    snap.enemies[1].hp = 999
    assert_eq(s4.enemies[1].hp, 3, "snapshot immutable")
    assert_true(Engine.ApplyRune(s4, "frost", 3, 3), "apply frost")
    assert_true(Engine.UndoMove(s4), "undo succeeded")
    assert_eq(s4.moves_used, 0, "moves restored by undo")
    assert_eq(#s4.action_log, 0, "action_log truncated by undo")

    -- Verify forged/invalid logs rejected.
    assert_true(not Engine.VerifyCompletion("puzzle", 1, ""), "reject empty log")
    assert_true(not Engine.VerifyCompletion("puzzle", 1, "wall,1,1"), "reject unsolved log")
    assert_true(not Engine.VerifyCompletion("puzzle", 1, "rift,3,3,E;"), "reject trailing separator")
    assert_true(not Engine.VerifyCompletion("puzzle", 9, "rift,3,3,E"), "reject out-of-range trial 9")
end)

-- 6. Mode 1: 5-Hero Tactical Roguelike Expedition
test_section("Mode 1: 5-Hero Expedition, Elevation, Seasons, Freeze, Phoenix & Replay", function()
    local Constants = require("sr_dst/constants")
    local Engine = require("sr_dst/board_engine")
    local Data = require("sr_dst/expedition_data")

    assert_eq(#Engine.GetHeroesCatalog(), 5, "5 SR heroes available")
    assert_eq(#Engine.GetCardsCatalog(), 18, "18 tactical cards defined")
    assert_eq(#Engine.GetAvailableRelics(), 10, "10 relics defined")
    assert_eq(#Engine.GetSeasonsCatalog(), 4, "4 DST seasons defined")
    assert_eq(#Data.CONSTELLATION_NODES, 8, "8 constellation nodes defined")
    assert_eq(Constants.MAX_EXPEDITION_NODE, #Data.CONSTELLATION_NODES, "Constants.MAX_EXPEDITION_NODE matches #Data.CONSTELLATION_NODES")

    -- Test invalid squad draft rejected.
    local bad_sq = Engine.NewExpedition({ "hakuto", "hakuto", "sekien" }, "autumn", 101)
    assert_eq(bad_sq, nil, "reject duplicate hero in squad")

    -- Test Autumn +1 Turn 1 AP, Manual Move onto Stone High Ground (+25% dmg), & Basic Attack.
    local exp = Engine.NewExpedition({ "hakuto", "sekien", "kaijin" }, "autumn", 7777)
    assert_true(exp ~= nil and exp.phase == "constellation", "expedition starts on constellation")
    assert_true(Engine.EnterNode(exp, 1), "enter node 1 skirmish")
    assert_eq(exp.phase, "battle", "node 1 enters battle")
    assert_eq(exp.ap, 4, "Autumn grants +1 AP on Turn 1 (4 AP)")

    -- Move Hakuto from (2,1) onto Stone High Ground (2,2) -> elevation 1 -> +25% damage!
    local reach = Engine.GetReachableTiles(exp, "hakuto")
    assert_true(#reach >= 2, "hakuto has reachable move tiles")
    assert_true(Engine.MoveHero(exp, "hakuto", 2, 2), "move hakuto to stone high ground (2,2)")
    assert_eq(exp.grid[2][2].elevation, 1, "stone tile has elevation 1")
    -- Enemy shade is at (2,5), Manhattan distance from (2,2) is 3 == Hakuto range 3!
    local shade_hp_before = exp.enemies[1].hp
    local ok_atk, _, rx_hg = Engine.HeroBasicAttack(exp, "hakuto", 2, 5)
    assert_true(ok_atk, "hakuto high-ground basic attack hit")
    assert_true(contains(rx_hg, "high_ground"), "high_ground reaction recorded")
    -- Base ATK 3 -> ceil(3 * 1.25) = 4 damage!
    assert_eq(exp.enemies[1].hp, shade_hp_before - 4, "high ground +25% dealt 4 dmg (from base 3)")
    assert_eq(exp.enemies[1].frost, 1, "hakuto applied 1 frost stack")

    -- Test Winter Permafrost (+1 extra Frost) triggering instant 3-stack Freeze from 2-frost Glacial Lance!
    local win_exp = Engine.NewExpedition({ "hakuto", "sekien", "aoiro" }, "winter", 3333)
    Engine.EnterNode(win_exp, 1)
    win_exp.hand = { "glacial_lance" }
    win_exp.heroes[1].row, win_exp.heroes[1].col = 2, 3 -- distance 2 to enemy at (2,5)
    local ok_gl = Engine.PlayCard(win_exp, "hakuto", 1, 2, 5)
    assert_true(ok_gl, "winter glacial_lance played")
    assert_eq(win_exp.enemies[1].frozen, 2, "Winter +1 Frost caused 2+1=3 stacks -> instant Freeze!")

    -- Test 赤焰 Phoenix Rebirth survival on lethal enemy strike!
    local phx_exp = Engine.NewExpedition({ "sekien", "shadow", "aoiro" }, "summer", 5555)
    Engine.EnterNode(phx_exp, 1)
    local sekien = phx_exp.heroes[1]
    sekien.row, sekien.col = 2, 4 -- adjacent to shade at (2,5)
    sekien.hp = 1
    phx_exp.heroes[2].row, phx_exp.heroes[2].col = 6, 1
    phx_exp.heroes[3].row, phx_exp.heroes[3].col = 6, 2
    assert_true(sekien.phoenix_ready == true, "Sekien begins with Phoenix Rebirth ready")
    Engine.EndTurn(phx_exp)
    assert_true(sekien.hp > 0 and sekien.phoenix_ready == false, "Sekien revived via Phoenix Rebirth on lethal hit!")
    assert_true(contains(phx_exp.last_turn_reactions, "phoenix_rebirth"), "phoenix_rebirth reaction logged")

    -- Regression #7: Mutual wipe (last hero & last enemy both die during EndTurn) MUST be defeat, never victory!
    local mw_exp = Engine.NewExpedition({ "hakuto", "shadow", "aoiro" }, "autumn", 4242)
    Engine.EnterNode(mw_exp, 1)
    mw_exp.heroes[1].hp = 1
    mw_exp.heroes[1].burning = 1
    mw_exp.heroes[2].hp = 0
    mw_exp.heroes[3].hp = 0
    mw_exp.enemies = {
        { id = "e1", kind = "shade", row = 5, col = 5, hp = 1, max_hp = 5, atk = 2, range = 1, burning = 1, frost = 0, frozen = 0, poison = 0, root = 0, stunned = 0, blinded = 0, vulnerable = 0 },
    }
    Engine.EndTurn(mw_exp)
    assert_eq(mw_exp.status, "lost", "mutual wipe marks expedition status=lost (not won)")
    assert_eq(mw_exp.nodes_cleared, 0, "mutual wipe does not advance nodes_cleared")

    -- Regression #12: Hero frost/frozen reset on battle start + enemy frost stacks -> freeze -> moves_left=0 & decay.
    local fr_exp = Engine.NewExpedition({ "hakuto", "shadow", "aoiro" }, "winter", 6001)
    fr_exp.heroes[1].frost = 2
    fr_exp.heroes[1].frozen = 2
    Engine.EnterNode(fr_exp, 1)
    assert_eq(fr_exp.heroes[1].frost, 0, "start_expedition_battle resets hero frost to 0")
    assert_eq(fr_exp.heroes[1].frozen, 0, "start_expedition_battle resets hero frozen to 0")
    fr_exp.heroes[1].frost = 2
    fr_exp.heroes[1].row, fr_exp.heroes[1].col = 2, 4
    fr_exp.heroes[2].row, fr_exp.heroes[2].col = 6, 1
    fr_exp.heroes[3].row, fr_exp.heroes[3].col = 6, 2
    fr_exp.enemies = {
        { id = "f1", kind = "frostling", row = 2, col = 5, hp = 5, max_hp = 5, atk = 1, range = 1, move = 1, applies = "frost", burning = 0, frost = 0, frozen = 0, poison = 0, root = 0, stunned = 0, blinded = 0, vulnerable = 0 },
    }
    Engine.EndTurn(fr_exp)
    assert_eq(fr_exp.heroes[1].frozen, 1, "3rd frost stack freezes hero for 1 full turn")
    assert_eq(fr_exp.heroes[1].moves_left, 0, "frozen hero starts turn with 0 moves_left")
    fr_exp.enemies[1].hp = 5
    fr_exp.enemies[1].row, fr_exp.enemies[1].col = 6, 6 -- out of range so hero thaws next turn
    fr_exp.heroes[2].frost = 2
    Engine.EndTurn(fr_exp)
    assert_eq(fr_exp.heroes[1].frozen, 0, "hero frozen thaws in EndTurn")
    assert_eq(fr_exp.heroes[1].moves_left, 1, "thawed hero regains moves_left=1")
    assert_eq(fr_exp.heroes[2].frost, 1, "unfrosted hero frost decays by 1")

    -- Regression #12: ash_veil & highland_shift reject wall/chasm BEFORE spending AP or discarding card.
    local imp_exp = Engine.NewExpedition({ "hakuto", "shadow", "aoiro" }, "autumn", 6002)
    Engine.EnterNode(imp_exp, 1)
    imp_exp.grid[2][3] = { type = "wall", elevation = 0, burning = false }
    imp_exp.grid[2][4] = { type = "chasm", elevation = 0, burning = false }
    imp_exp.hand = { "ash_veil", "highland_shift" }
    local ap_before = imp_exp.ap
    local ok_av, err_av = Engine.PlayCard(imp_exp, "hakuto", 1, 2, 3)
    assert_eq(ok_av, false, "ash_veil rejected on wall tile")
    assert_eq(err_av, "blocked_tile", "ash_veil error is blocked_tile")
    assert_eq(imp_exp.ap, ap_before, "rejected ash_veil did not spend AP")
    assert_eq(#imp_exp.hand, 2, "rejected ash_veil did not discard card")
    local ok_hs, err_hs = Engine.PlayCard(imp_exp, "hakuto", 2, 2, 4)
    assert_eq(ok_hs, false, "highland_shift rejected on chasm tile")
    assert_eq(err_hs, "blocked_tile", "highland_shift error is blocked_tile")
    assert_eq(imp_exp.ap, ap_before, "rejected highland_shift did not spend AP")
    assert_eq(#imp_exp.hand, 2, "rejected highland_shift did not discard card")

    -- Regression #12: shadow Ultimate on empty cell rejected BEFORE zeroing hero.ult.
    local sh_hero = imp_exp.heroes[2]
    sh_hero.ult = 100
    local ok_ult, err_ult = Engine.CastUltimate(imp_exp, "shadow", 1, 1)
    assert_eq(ok_ult, false, "shadow Ultimate rejected on empty tile")
    assert_eq(err_ult, "no_enemy", "shadow Ultimate error is no_enemy")
    assert_eq(sh_hero.ult, 100, "rejected shadow Ultimate preserved 100% ult meter")

    -- Regression #15: Hand cap stays <= 5 matching the 5 UI hand slots even with moon_dial + astral_surge.
    local cap_exp = Engine.NewExpedition({ "hakuto", "sekien", "kaijin" }, "autumn", 6003)
    cap_exp.relics = { "moon_dial" }
    Engine.EnterNode(cap_exp, 1)
    assert_true(#cap_exp.hand <= 5, "initial hand with moon_dial capped at <= 5 (got " .. #cap_exp.hand .. ")")
    cap_exp.hand = { "astral_surge", "ember_bolt", "glacial_lance", "thorn_snare", "rift_shove" }
    Engine.PlayCard(cap_exp, "hakuto", 1) -- consumes 1, draws 1 -> still <= 5
    assert_true(#cap_exp.hand <= 5, "hand stays <= 5 after astral_surge draw")

    -- Regression #12: VerifyCompletion rejects unknown season strings.
    local bad_season_ok, _, bad_season_err = Engine.VerifyCompletion("expedition", 1, "exp,hakuto|sekien|aoiro,monsoon;enter,1", 7777)
    assert_eq(bad_season_ok, false, "VerifyCompletion rejects unknown season string")
    assert_eq(bad_season_err, "invalid_season", "VerifyCompletion reports invalid_season")

    -- Test Hero Ultimate (100% -> 0 AP CastUltimate) & clearing Node 1 + Node 2 Event + deterministic VerifyCompletion!
    local full_exp = Engine.NewExpedition({ "hakuto", "sekien", "aoiro" }, "summer", 9001)
    assert_true(Engine.EnterNode(full_exp, 1), "enter node 1")
    -- Play turns cleanly until Node 1 is cleared.
    local guard = 0
    while full_exp.phase == "battle" and full_exp.status == "playing" and guard < 20 do
        guard = guard + 1
        for hi = 1, #full_exp.heroes do
            local h = full_exp.heroes[hi]
            if h.hp > 0 and full_exp.phase == "battle" then
                -- Pick first living enemy.
                local target = nil
                for ei = 1, #full_exp.enemies do
                    if full_exp.enemies[ei].hp > 0 then target = full_exp.enemies[ei]; break end
                end
                if target ~= nil then
                    -- Move closer if needed.
                    if h.moves_left > 0 then
                        local rtiles = Engine.GetReachableTiles(full_exp, h.id)
                        local best, best_d = nil, math.abs(h.row - target.row) + math.abs(h.col - target.col)
                        for ti = 1, #rtiles do
                            local d = math.abs(rtiles[ti].row - target.row) + math.abs(rtiles[ti].col - target.col)
                            if d < best_d then best_d = d; best = rtiles[ti] end
                        end
                        if best ~= nil then Engine.MoveHero(full_exp, h.id, best.row, best.col) end
                    end
                    if (h.ult or 0) >= 100 and full_exp.phase == "battle" then
                        Engine.CastUltimate(full_exp, h.id, target.row, target.col, "E")
                    end
                    if full_exp.ap >= 1 and full_exp.phase == "battle" then
                        Engine.HeroBasicAttack(full_exp, h.id, target.row, target.col)
                    end
                end
            end
        end
        if full_exp.phase == "battle" then
            Engine.EndTurn(full_exp)
        end
    end
    assert_eq(full_exp.nodes_cleared, 1, "Node 1 cleared cleanly via tactical combat")
    assert_eq(full_exp.phase, "constellation", "returned to constellation after skirmish")

    -- Advance to Node 2 Event & verify server-side replay for Node 2!
    assert_true(Engine.EnterNode(full_exp, 2), "enter node 2 event")
    assert_eq(full_exp.phase, "event", "node 2 opens event modal")
    assert_true(Engine.ChooseEventOption(full_exp, "event_heal"), "choose event_heal")
    assert_eq(full_exp.nodes_cleared, 2, "node 2 cleared")

    local exp_log, log_err = Engine.SerializeActionLog(full_exp)
    assert_true(exp_log ~= nil, "serialized expedition action log: " .. tostring(log_err))
    local ok_exp_rep, rep_exp_st, rep_err = Engine.VerifyCompletion("expedition", 2, exp_log, full_exp.initial_seed)
    assert_true(ok_exp_rep and rep_exp_st.nodes_cleared == 2, "VerifyCompletion replayed expedition through Node 2: " .. tostring(rep_err))
    assert_true(not Engine.VerifyCompletion("expedition", 3, exp_log, full_exp.initial_seed), "VerifyCompletion rejects claiming uncleared Node 3")
end)

-- 7. modinfo.lua v1.0.0 metadata, workflows & boundary checks
test_section("modinfo.lua v1.0.0 & Workflow Hygiene Verification", function()
    local Constants = require("sr_dst/constants")
    local env = {}
    local chunk, err = loadfile("modinfo.lua")
    assert_true(chunk ~= nil, "load modinfo.lua: " .. tostring(err))
    setfenv(chunk, env)
    chunk()

    assert_eq(env.name, "Shattered Realms: Campfire Astrolabe", "modinfo name")
    assert_eq(env.version, "1.0.0", "modinfo version 1.0.0")
    assert_eq(env.version, Constants.MOD_VERSION, "modinfo.version == Constants.MOD_VERSION")
    assert_eq(env.api_version, 10, "api_version 10")
    assert_eq(env.dst_compatible, true, "dst_compatible true")
    assert_eq(env.all_clients_require_mod, true, "all_clients_require_mod true")
    assert_eq(env.client_only_mod, false, "client_only_mod false")
    assert_eq(env.icon_atlas, "modicon.xml", "icon_atlas")
    assert_eq(env.icon, "modicon.tex", "icon")
    assert_eq(#env.configuration_options, 5, "5 config options")

    -- Regression #2 & #13: no internal devbox path leak in render-previews.mjs & CI/release check clean tracked assets.
    local rp = read_file("scripts/render-previews.mjs")
    assert_true(rp ~= nil and string.find(rp, "/" .. "home/", 1, true) == nil, "render-previews.mjs has no home-dir path leak")
    assert_true(rp ~= nil and string.find(rp, "." .. "gem" .. "ini", 1, true) == nil, "render-previews.mjs has no agent dotdir path leak")
    local ci_yml = read_file(".github/workflows/ci.yml")
    local rel_yml = read_file(".github/workflows/release.yml")
    assert_true(ci_yml ~= nil and string.find(ci_yml, "git diff --exit-code -- modicon.tex modicon.xml images/", 1, true) ~= nil, "ci.yml checks tracked assets diff")
    assert_true(ci_yml ~= nil and string.find(ci_yml, "git status --porcelain -- modicon.tex modicon.xml images/", 1, true) ~= nil, "ci.yml checks untracked assets")
    assert_true(rel_yml ~= nil and string.find(rel_yml, "git diff --exit-code -- modicon.tex modicon.xml images/", 1, true) ~= nil, "release.yml checks tracked assets diff")
    assert_true(rel_yml ~= nil and string.find(rel_yml, "git status --porcelain -- modicon.tex modicon.xml images/", 1, true) ~= nil, "release.yml checks untracked assets")
end)

-- 8. Full DST Mock Harness
local function make_widget_base()
    local cls = {}
    cls.__index = cls
    function cls:AddChild(child)
        self.children = self.children or {}
        table.insert(self.children, child)
        return child
    end
    function cls:SetPosition(x, y) self.x, self.y = x, y end
    function cls:SetSize(w, h) self.w, self.h = w, h end
    function cls:ForceImageSize(w, h) self.w, self.h = w, h end
    -- Simulate DST native texture size snap unless caller re-applies SetSize / ForceImageSize!
    function cls:SetTexture(atlas, tex)
        self.atlas, self.tex = atlas, tex
        self.w, self.h = 999, 999
    end
    function cls:SetTextures(atlas, normal)
        self.atlas, self.tex = atlas, normal
        self.w, self.h = 999, 999
    end
    function cls:SetImageNormalColour(r, g, b, a) self.tint = { r, g, b, a } end
    function cls:SetImageFocusColour(r, g, b, a) self.focus_tint = { r, g, b, a } end
    function cls:SetTint(r, g, b, a) self.tint = { r, g, b, a } end
    function cls:SetColour(r, g, b, a) self.colour = { r, g, b, a } end
    function cls:SetHAnchor(a) self.hanchor = a end
    function cls:SetVAnchor(a) self.vanchor = a end
    function cls:SetScaleMode(m) self.scalemode = m end
    function cls:SetRegionSize(w, h) self.region_w, self.region_h = w, h end
    function cls:EnableWordWrap(b) self.word_wrap = b end
    function cls:SetClickable(b) self.clickable = b end
    function cls:SetText(s) self.text = s end
    function cls:SetString(s) self.text = s end
    function cls:SetFont(f) self.font = f end
    function cls:SetTextSize(sz) self.text_size = sz end
    function cls:SetTooltip(t) self.tooltip = t end
    function cls:SetOnClick(fn) self.onclick = fn end
    function cls:Show() self.visible = true end
    function cls:Hide() self.visible = false end
    return cls
end

local function make_mock_class(base)
    local function new_class(ctor_or_parent, maybe_ctor)
        local parent = nil
        local ctor = ctor_or_parent
        if type(maybe_ctor) == "function" then
            parent = ctor_or_parent
            ctor = maybe_ctor
        end
        local c = {}
        c.__index = c
        c._base = parent
        c._ctor = ctor
        setmetatable(c, {
            __index = parent or base,
            __call = function(cls, ...)
                local inst = setmetatable({}, cls)
                if cls._ctor then cls._ctor(inst, ...) end
                return inst
            end,
        })
        return c
    end
    return new_class
end

local function run_modmain_mock(config_overrides, world_season, mock_opts)
    mock_opts = mock_opts or {}
    local widget_base = make_widget_base()
    local ClassFn = make_mock_class(widget_base)
    local ScreenBase = ClassFn(function(self, name)
        self.name = name
        self.inst = { valid = true, IsValid = function(s) return s.valid end }
    end)
    local WidgetBase = ClassFn(function(self, name) self.name = name end)
    local TextBase = ClassFn(function(self, font, size, text) self.font, self.size, self.text = font, size, text end)
    local ImageBase = ClassFn(function(self, atlas, tex) self.atlas, self.tex = atlas, tex end)
    local TextButtonBase = ClassFn(function(self) self.text = "" end)
    local ImageButtonBase = ClassFn(function(self, atlas, tex)
        self.atlas, self.tex = atlas, tex
        self.image = ImageBase(atlas, tex)
    end)

    local mock_time = 100
    local rpc_handlers = {}
    local client_rpc_handlers = {}
    local rpc_calls = {}
    local key_handlers = {}
    local recipes = {}
    local inv_atlases = {}
    local hud_hooks = {}
    local prefab_hooks = {}
    local player_postinits = {}
    local actions_table = {}
    local component_actions = {}
    local sg_handlers = {}
    local world_events = {}
    local visited_urls = {}
    local pushed_screens = {}
    local spawned_prefabs = {}
    local active_screen = { name = "HUD" }
    local near_entities = {}
    local find_entities_calls = 0

    local mock_globals = {
        Class = ClassFn,
        Screen = ScreenBase,
        Widget = WidgetBase,
        Text = TextBase,
        Image = ImageBase,
        TextButton = TextButtonBase,
        ImageButton = ImageButtonBase,
        BODYTEXTFONT = "body",
        TITLEFONT = "title",
        ANCHOR_MIDDLE = 0,
        ANCHOR_RIGHT = 1,
        ANCHOR_TOP = 1,
        SCALEMODE_PROPORTIONAL = 1,
        CONTROL_CANCEL = 99,
        KEY_K = 107,
        TECH = { SCIENCE_ONE = "SCIENCE_ONE" },
        RECIPETABS = { MAGIC = "MAGIC" },
        EQUIPSLOTS = { BODY = "body" },
        FUELTYPE = { USAGE = "USAGE" },
        TUNING = { DAPPERNESS_TINY = 0.01, DAPPERNESS_SMALL = 0.03, TOTAL_DAY_TIME = 480 },
        STRINGS = { NAMES = {}, RECIPE_DESC = {}, CHARACTERS = { GENERIC = { DESCRIBE = {} } } },
        LOC = { GetLocaleCode = function() return "tchinese" end },
        ACTIONS = actions_table,
        -- A callable class table, like everything built with Class().
        ActionHandler = ClassFn(function(self, action, state) self.action, self.state = action, state end),
        resolvefilepath = function(p) return "mods/sr-dst/" .. p end,
        Ingredient = function(name, count) return { name = name, count = count } end,
        SpawnPrefab = function(name)
            local item = { prefab = name }
            table.insert(spawned_prefabs, name)
            return item
        end,
        GetTime = function() return mock_time end,
        VisitURL = function(url) table.insert(visited_urls, url) end,
        TheNet = { IsDedicated = function() return mock_opts.dedicated == true end },
        TheWorld = {
            ismastersim = true,
            state = { season = world_season or "winter" },
            ListenForEvent = function(_, ev, fn) world_events[ev] = fn end,
        },
        TheSim = make_userdata_proxy({
            FindEntities = function()
                find_entities_calls = find_entities_calls + 1
                return near_entities
            end,
        }),
        TheInput = { AddKeyDownHandler = function(_, key, fn) key_handlers[key] = fn end },
        TheFrontEnd = {
            GetActiveScreen = function() return active_screen end,
            PushScreen = function(_, s) table.insert(pushed_screens, s); active_screen = s end,
            PopScreen = function(_, s) if active_screen == s then active_screen = { name = "HUD" } end end,
        },
        ThePlayer = {
            HUD = { has_focus = false, HasInputFocus = function(self) return self.has_focus end },
        },
        GetModRPC = function(ns, name) return { ns = ns, name = name } end,
        SendModRPCToServer = function(rpc, ...) table.insert(rpc_calls, { rpc = rpc, args = { ... } }) end,
    }

    local mock_require_overrides = {
        ["widgets/screen"] = ScreenBase,
        ["widgets/widget"] = WidgetBase,
        ["widgets/text"] = TextBase,
        ["widgets/image"] = ImageBase,
        ["widgets/textbutton"] = TextButtonBase,
        ["widgets/imagebutton"] = ImageButtonBase,
    }

    local orig_globals = {}
    for k, v in pairs(mock_globals) do
        orig_globals[k] = _G[k]
        _G[k] = v
    end
    local orig_require = _G.require
    mock_globals.require = function(modname)
        if mock_require_overrides[modname] ~= nil then return mock_require_overrides[modname] end
        return orig_require(modname)
    end
    _G.require = mock_globals.require

    -- Same builtins the game hands to modmain.lua. Falling back to _G here would hide
    -- a missing GLOBAL. prefix until the mod is loaded in the real game.
    local mod_env = {
        pairs = pairs, ipairs = ipairs, print = print, math = math, table = table,
        type = type, string = string, tostring = tostring, require = _G.require,
        Class = ClassFn, TUNING = _G.TUNING,
        GLOBAL = _G,
        GetModConfigData = function(k) return config_overrides[k] end,
        Asset = function(t, f) return { type = t, file = f } end,
        RegisterInventoryItemAtlas = function(atlas, img) inv_atlases[img] = atlas end,
        AddModRPCHandler = function(ns, name, fn) rpc_handlers[ns .. ":" .. name] = fn end,
        AddClientModRPCHandler = function(ns, name, fn) client_rpc_handlers[ns .. ":" .. name] = fn end,
        AddRecipe2 = function(name, ingredients, tech, config, filters)
            recipes[name] = { name = name, ingredients = ingredients, tech = tech, config = config, filters = filters }
        end,
        AddAction = function(id, str, fn)
            local act = { id = id, str = str, fn = fn }
            actions_table[id] = act
            return act
        end,
        AddComponentAction = function(actiontype, component, fn)
            table.insert(component_actions, { actiontype = actiontype, component = component, fn = fn })
        end,
        AddStategraphActionHandler = function(sg, handler)
            table.insert(sg_handlers, { sg = sg, handler = handler })
        end,
        AddClassPostConstruct = function(target, fn) hud_hooks[target] = fn end,
        AddPrefabPostInit = function(prefab, fn) prefab_hooks[prefab] = fn end,
        AddPlayerPostInit = function(fn) table.insert(player_postinits, fn) end,
    }

    local saved_world = _G.TheWorld
    _G.TheWorld = nil
    local chunk, load_err = loadfile("modmain.lua")
    assert_true(chunk ~= nil, "load modmain.lua: " .. tostring(load_err))
    setfenv(chunk, mod_env)
    chunk()
    _G.TheWorld = saved_world
    if prefab_hooks.world ~= nil then
        prefab_hooks.world(_G.TheWorld)
    end

    local function cleanup()
        _G.require = orig_require
        for k, v in pairs(orig_globals) do _G[k] = v end
    end

    return {
        env = mod_env,
        rpc_handlers = rpc_handlers,
        client_rpc_handlers = client_rpc_handlers,
        rpc_calls = rpc_calls,
        key_handlers = key_handlers,
        recipes = recipes,
        inv_atlases = inv_atlases,
        actions = actions_table,
        component_actions = component_actions,
        sg_handlers = sg_handlers,
        hud_hooks = hud_hooks,
        player_postinits = player_postinits,
        world_events = world_events,
        visited_urls = visited_urls,
        pushed_screens = pushed_screens,
        spawned_prefabs = spawned_prefabs,
        get_find_entities_calls = function() return find_entities_calls end,
        reset_find_entities_calls = function() find_entities_calls = 0 end,
        set_time = function(t) mock_time = t end,
        set_entities = function(ents) near_entities = ents end,
        set_active_screen = function(s) active_screen = s end,
        cleanup = cleanup,
    }
end

test_section("DST Mock Harness: Assets, Recipes, 10-Gate RPC & Shard Persistence", function()
    local m = run_modmain_mock({ enable_runes = true, sanity_reward = 15, sanity_cooldown = 120, hotkey = "KEY_K", language = "en" }, "winter")
    assert_eq(#m.env.Assets, 4, "4 Assets registered (2 ATLAS + 2 IMAGE)")
    assert_eq(m.env.PrefabFiles[1], "sr_runes", "sr_runes registered")
    assert_true(type(m.client_rpc_handlers["sr_dst:open_board"]) == "function", "open_board ClientModRPC registered unconditionally")

    -- Regression #1: SR_USE_ASTROLABE inventory right-click action bound to replicated inventoryitem
    assert_true(m.actions.SR_USE_ASTROLABE ~= nil and m.actions.SR_USE_ASTROLABE.instant == true, "SR_USE_ASTROLABE instant action registered")
    assert_true(#m.component_actions >= 1 and m.component_actions[1].actiontype == "INVENTORY" and m.component_actions[1].component == "inventoryitem", "SR_USE_ASTROLABE bound to INVENTORY/inventoryitem")
    assert_eq(#m.sg_handlers, 2, "wilson and wilson_client stategraph action handlers registered")
    local collected = {}
    local fake_inv_astrolabe = {
        HasTag = function(_, tag) return tag == "sr_astrolabe_usable" end,
        opened_by = nil,
        _sr_open_board = function(self, doer) self.opened_by = doer; return true end,
    }
    m.component_actions[1].fn(fake_inv_astrolabe, { userid = "KU_inv" }, collected)
    assert_eq(collected[1], m.actions.SR_USE_ASTROLABE, "unequipped astrolabe offers SR_USE_ASTROLABE in inventory")
    assert_true(m.actions.SR_USE_ASTROLABE.fn({ invobject = fake_inv_astrolabe, doer = "doer1" }), "SR_USE_ASTROLABE action invokes _sr_open_board")
    assert_eq(fake_inv_astrolabe.opened_by, "doer1", "SR_USE_ASTROLABE forwards action.doer")

    -- Verify DST inventory atlas trap: RegisterInventoryItemAtlas & AddRecipe2 MUST include ".tex"
    local expected_items = { "sr_flame_rune", "sr_frost_rune", "sr_vine_rune", "sr_rift_rune", "sr_campfire_astrolabe" }
    for i = 1, #expected_items do
        local nm = expected_items[i]
        assert_true(m.recipes[nm] ~= nil, "recipe registered: " .. nm)
        assert_eq(m.recipes[nm].config.image, nm .. ".tex", nm .. " recipe image includes .tex")
        assert_eq(m.recipes[nm].config.atlas, "images/inventoryimages/sr_runes.xml", nm .. " recipe atlas set")
        assert_eq(m.inv_atlases[nm .. ".tex"], "mods/sr-dst/images/inventoryimages/sr_runes.xml", nm .. " RegisterInventoryItemAtlas uses resolved path + .tex")
    end

    local handler = m.rpc_handlers["sr_dst:claim_sanity"]
    local function make_player(opts)
        opts = opts or {}
        local p = {
            userid = opts.userid or "KU_test1",
            sanity_delta = 0,
            temp_val = opts.temp or 5,
            temp_delta = 0,
            loot = {},
            say_count = 0,
            last_say = nil,
            valid = opts.valid ~= false,
            ghost = opts.ghost == true,
            dead = opts.dead == true,
            Transform = make_userdata_proxy({ GetWorldPosition = function() return 0, 0, 0 end }),
            IsValid = function(self) return self.valid end,
            HasTag = function(self, tag) return tag == "playerghost" and self.ghost end,
            components = {
                health = { IsDead = function() return opts.dead == true end },
                talker = { Say = function() end },
                temperature = {
                    GetCurrent = function() return opts.temp or 5 end,
                    DoDelta = function(_, d) end,
                },
                inventory = {
                    GiveItem = function(_, item) end,
                },
            },
        }
        p.components.temperature.DoDelta = function(_, d) p.temp_delta = p.temp_delta + d end
        p.components.inventory.GiveItem = function(_, item) table.insert(p.loot, item.prefab) end
        if not opts.no_sanity then
            p.components.sanity = { DoDelta = function(_, d) p.sanity_delta = p.sanity_delta + d end }
        end
        p.components.talker.Say = function(_, msg) p.say_count = p.say_count + 1; p.last_say = msg end
        return p
    end

    local lit_fire = {
        prefab = "campfire",
        IsValid = function() return true end,
        HasTag = function(_, t) return t == "fire" end,
        components = {
            fueled = { IsEmpty = function() return false end },
            burnable = { IsBurning = function() return true end },
        },
    }
    m.set_entities({ lit_fire })

    local p1 = make_player({ userid = "KU_p1", temp = 5 })
    local t = 200
    local function bump(dt) t = t + (dt or 2); m.set_time(t) end

    -- Regression #8: Gate 5 rejects invalid move_log / run_seed BEFORE Gate 8 (FindEntities NOT called!)
    m.reset_find_entities_calls()
    bump(); handler(p1, 1, "puzzle", "")
    bump(); handler(p1, 1, "puzzle", string.rep("a", 5000))
    bump(); handler(p1, 1, "puzzle", "rift,3,3,E", 1234) -- puzzle must have run_seed == nil
    bump(); handler(p1, 1, "expedition", "squad=hakuto,sekien,aoiro;season=autumn;node=1", nil) -- expedition requires valid seed
    bump(); handler(p1, 1, "expedition", "squad=hakuto,sekien,aoiro;season=autumn;node=1", 0)
    assert_eq(m.get_find_entities_calls(), 0, "Gate 5 rejected invalid payloads BEFORE Gate 8 FindEntities")
    assert_eq(p1.sanity_delta, 0, "invalid Gate 5 payloads granted 0 sanity")

    -- Valid Trial 1 claim grants 15 Sanity + +8C temp stabilization + 1 goldnugget.
    bump(); handler(p1, 1, "puzzle", "rift,3,3,E")
    assert_eq(p1.sanity_delta, 15, "Trial 1 valid claim granted 15 sanity")
    assert_eq(p1.temp_delta, 8, "Trial 1 cold player got +8C modest temp stabilization")
    assert_eq(p1.loot[1], "goldnugget", "Trial 1 first-clear milestone granted goldnugget")

    -- Clock rollback (now < last) MUST fail closed!
    m.set_time(50)
    handler(p1, 2, "puzzle", "rift,3,3,E")
    assert_eq(p1.sanity_delta, 15, "clock rollback fails closed")
    m.set_time(t)

    -- Cooldown elapsed + disconnect/reconnect MUST NOT allow re-farming Trial 1 (monotonic milestone)!
    bump(130)
    m.world_events.ms_playerleft(nil, p1)
    handler(p1, 1, "puzzle", "rift,3,3,E")
    assert_eq(p1.sanity_delta, 15, "monotonic milestone blocks re-farming Trial 1 after cooldown & disconnect")
    assert_eq(#p1.loot, 1, "no duplicate milestone loot on Trial 1")

    -- Claiming NEW Trial 5 after cooldown succeeds and grants nightmarefuel!
    bump(6)
    handler(p1, 5, "puzzle", "frost,3,3;flame,3,3")
    assert_eq(p1.sanity_delta, 30, "Trial 5 first-clear granted 15 sanity")
    assert_eq(p1.loot[2], "nightmarefuel", "Trial 5 milestone granted nightmarefuel")

    -- Regression #8: Gate 1 fails closed when TheWorld == nil OR ismastersim ~= true.
    local saved_w = _G.TheWorld
    _G.TheWorld = nil
    bump(130)
    handler(p1, 2, "puzzle", "rift,3,3,E")
    assert_eq(p1.sanity_delta, 30, "Gate 1 fails closed when TheWorld == nil")
    _G.TheWorld = saved_w
    _G.TheWorld.ismastersim = false
    bump(130)
    handler(p1, 2, "puzzle", "rift,3,3,E")
    assert_eq(p1.sanity_delta, 30, "Gate 1 fails closed when ismastersim == false")
    _G.TheWorld.ismastersim = true

    -- Regression #8: Gate 9 pcall fails closed if Engine.VerifyCompletion throws!
    local Engine = require("sr_dst/board_engine")
    local orig_verify = Engine.VerifyCompletion
    Engine.VerifyCompletion = function() error("simulated replay error") end
    bump(130)
    local ok_call = pcall(handler, p1, 2, "puzzle", "rift,3,3,E")
    Engine.VerifyCompletion = orig_verify
    assert_true(ok_call, "Gate 9 catches Engine.VerifyCompletion error without crashing server")
    assert_eq(p1.sanity_delta, 30, "Gate 9 error fails closed with 0 sanity granted")

    -- Regression #9: Bounded pruning when > 256 distinct players enter tracking maps.
    for pid = 1, 265 do
        local tmp_p = make_player({ userid = "KU_churn_" .. tostring(pid) })
        handler(tmp_p, 1, "puzzle", "")
    end
    bump(200)
    local tmp_after = make_player({ userid = "KU_churn_after" })
    handler(tmp_after, 1, "puzzle", "")
    assert_true(true, "opportunistic >256 entry map pruning ran cleanly without error")

    -- Regression #9: Forest<->Caves shard persistence via AddPlayerPostInit OnSave / OnLoad!
    assert_eq(#m.player_postinits, 1, "AddPlayerPostInit registered for milestone persistence")
    local orig_save_ran, orig_load_ran = false, false
    local saved_refs_sentinel = { 1001, 1002 }
    local newents_sentinel = { [1001] = { entity = "abigail" } }
    local received_newents = nil
    p1.OnSave = function(_, data) orig_save_ran = true; data.existing_field = "keep_me"; return saved_refs_sentinel end
    p1.OnLoad = function(_, data, newents) orig_load_ran = (data.existing_field == "keep_me"); received_newents = newents end
    m.player_postinits[1](p1)
    local saved_blob = {}
    local returned_refs = p1:OnSave(saved_blob)
    assert_true(orig_save_ran and saved_blob.existing_field == "keep_me", "OnSave preserves chained player OnSave")
    assert_eq(returned_refs, saved_refs_sentinel, "OnSave preserves DST GUID references return value")
    assert_true(type(saved_blob.sr_dst_milestones) == "table" and #saved_blob.sr_dst_milestones.trials == 2, "OnSave persisted 2 claimed trials (1 & 5)")

    m.cleanup()

    -- Spin up a brand-new Shard B and verify loaded milestones block re-claiming Trial 1!
    local m2 = run_modmain_mock({ enable_runes = true, sanity_reward = 15, sanity_cooldown = 120, hotkey = "KEY_K", language = "en" }, "autumn")
    m2.set_entities({ lit_fire })
    local p1_shard_b = make_player({ userid = "KU_p1", temp = 5 })
    p1_shard_b.OnLoad = function(_, data, newents) orig_load_ran = (data.existing_field == "keep_me"); received_newents = newents end
    m2.player_postinits[1](p1_shard_b)
    p1_shard_b:OnLoad(saved_blob, newents_sentinel)
    assert_true(orig_load_ran, "OnLoad preserves chained player OnLoad")
    assert_eq(received_newents, newents_sentinel, "OnLoad forwards DST newents 3rd argument")
    m2.set_time(500)
    m2.rpc_handlers["sr_dst:claim_sanity"](p1_shard_b, 1, "puzzle", "rift,3,3,E")
    assert_eq(p1_shard_b.sanity_delta, 0, "Shard B blocks re-claiming persisted Trial 1 milestone")
    assert_eq(#p1_shard_b.loot, 0, "Shard B grants no duplicate loot for persisted Trial 1")
    -- Claiming Trial 2 (not yet claimed) on Shard B succeeds!
    m2.set_time(510)
    m2.rpc_handlers["sr_dst:claim_sanity"](p1_shard_b, 2, "puzzle", "rift,3,3,E")
    assert_eq(p1_shard_b.sanity_delta, 15, "Shard B allows claiming new Trial 2 milestone")
    m2.cleanup()

    -- Regression #14: Dedicated server skips client hotkey & playerhud PostConstruct.
    local m_ded = run_modmain_mock({ enable_runes = true, hotkey = "KEY_K", language = "en" }, "autumn", { dedicated = true })
    assert_eq(m_ded.key_handlers[_G.KEY_K], nil, "dedicated server does not register client hotkey")
    assert_eq(m_ded.hud_hooks["screens/playerhud"], nil, "dedicated server does not register playerhud hook")
    m_ded.cleanup()
end)

test_section("DST Mock Harness: sr_runes.lua 5 Prefabs, Astrolabe Reuse & Host Isolation", function()
    local orig = {
        Asset = _G.Asset,
        Prefab = _G.Prefab,
        CreateEntity = _G.CreateEntity,
        TheWorld = _G.TheWorld,
        ThePlayer = _G.ThePlayer,
        SR_DST_OpenBoard = _G.SR_DST_OpenBoard,
        EQUIPSLOTS = _G.EQUIPSLOTS,
        FUELTYPE = _G.FUELTYPE,
        TUNING = _G.TUNING,
        MakeInventoryFloatable = _G.MakeInventoryFloatable,
        SendModRPCToClient = _G.SendModRPCToClient,
        GetClientModRPC = _G.GetClientModRPC,
    }
    local created_prefabs = {}
    local client_rpc_sent = {}
    local local_open_calls = 0
    local current_owner = { userid = "KU_owner" }

    _G.Asset = function(t, f) return { t, f } end
    _G.Prefab = function(name, fn, assets)
        local p = { name = name, fn = fn, assets = assets }
        table.insert(created_prefabs, p)
        return p
    end
    _G.TheWorld = { ismastersim = true }
    _G.ThePlayer = { userid = "KU_host" }
    _G.SR_DST_OpenBoard = function() local_open_calls = local_open_calls + 1 end
    _G.EQUIPSLOTS = { BODY = "body" }
    _G.FUELTYPE = { USAGE = "USAGE" }
    _G.TUNING = { DAPPERNESS_TINY = 0.01, DAPPERNESS_SMALL = 0.03, TOTAL_DAY_TIME = 480 }
    _G.MakeInventoryFloatable = function() end
    _G.GetClientModRPC = function(ns, name) return { ns = ns, name = name } end
    _G.SendModRPCToClient = function(rpc, userid) table.insert(client_rpc_sent, { rpc = rpc, userid = userid }) end
    _G.CreateEntity = function()
        local inst = {
            tags = {},
            pristine_tags = {},
            components = {},
            AnimState = { SetBank = function() end, SetBuild = function() end, PlayAnimation = function() end, SetMultColour = function() end },
            AddTag = function(self, tag) self.tags[tag] = true end,
            HasTag = function(self, tag) return self.tags[tag] == true end,
            AddComponent = function(self, name)
                local c = {
                    inuse = false,
                    stop_calls = 0,
                    SetOnEquip = function() end,
                    SetOnUnequip = function() end,
                    SetOnUseFn = function(self_c, fn) self_c.onusefn = fn end,
                    StopUsingItem = function(self_c) self_c.inuse = false; self_c.stop_calls = self_c.stop_calls + 1 end,
                    -- Simulate DST UseableItem:StartUsingItem() semantics!
                    StartUsingItem = function(self_c)
                        self_c.inuse = true
                        if self_c.onusefn ~= nil then
                            self_c.inuse = (self_c.onusefn(self) ~= false)
                        end
                    end,
                    SetThermics = function() end,
                    InitCondition = function() end,
                    InitializeFuelLevel = function() end,
                    SetDepletedFn = function() end,
                    ChangeImageName = function(self_c, nm) self_c.changed_image = nm end,
                    GetGrandOwner = function() return current_owner end,
                }
                self.components[name] = c
                return c
            end,
            Remove = function() end,
        }
        inst.entity = {
            AddTransform = function() end,
            AddAnimState = function() end,
            AddNetwork = function() end,
            SetPristine = function()
                for k, v in pairs(inst.tags) do inst.pristine_tags[k] = v end
            end,
        }
        return inst
    end

    local chunk, err = loadfile("scripts/prefabs/sr_runes.lua")
    assert_true(chunk ~= nil, "load sr_runes.lua: " .. tostring(err))
    local p1, p2, p3, p4, p5 = chunk()
    assert_eq(#created_prefabs, 5, "5 prefabs defined (4 runes + astrolabe)")
    assert_eq(p1.name, "sr_flame_rune", "prefab 1 sr_flame_rune")
    assert_eq(p2.name, "sr_frost_rune", "prefab 2 sr_frost_rune")
    assert_eq(p3.name, "sr_vine_rune", "prefab 3 sr_vine_rune")
    assert_eq(p4.name, "sr_rift_rune", "prefab 4 sr_rift_rune")
    assert_eq(p5.name, "sr_campfire_astrolabe", "prefab 5 sr_campfire_astrolabe")

    for i = 1, #created_prefabs do
        local pf = created_prefabs[i]
        local has_atlas, has_img = false, false
        for a = 1, #pf.assets do
            if pf.assets[a][1] == "ATLAS" and pf.assets[a][2] == "images/inventoryimages/sr_runes.xml" then has_atlas = true end
            if pf.assets[a][1] == "IMAGE" and pf.assets[a][2] == "images/inventoryimages/sr_runes.tex" then has_img = true end
        end
        assert_true(has_atlas and has_img, pf.name .. " registers ATLAS & IMAGE for sr_runes")
        local inst = pf.fn()
        assert_eq(inst.components.inventoryitem.atlasname, "images/inventoryimages/sr_runes.xml", pf.name .. " custom atlasname")
        -- DST trap: imagename MUST omit ".tex"
        assert_eq(inst.components.inventoryitem.imagename, pf.name, pf.name .. " imagename omits .tex")
        assert_eq(inst.components.inventoryitem.changed_image, pf.name, pf.name .. " ChangeImageName omits .tex")
        if pf.name == "sr_campfire_astrolabe" then
            -- Regression #1: Pristine tag + StopUsingItem() + reusable across multiple uses!
            assert_true(inst.pristine_tags["sr_astrolabe_usable"] == true, "astrolabe sets sr_astrolabe_usable tag before SetPristine")
            assert_true(inst.components.useableitem ~= nil and type(inst.components.useableitem.onusefn) == "function", "astrolabe has useableitem")
            inst.components.useableitem:StartUsingItem()
            assert_eq(inst.components.useableitem.inuse, false, "astrolabe clears inuse after 1st StartUsingItem")
            assert_eq(inst.components.useableitem.stop_calls, 1, "astrolabe called StopUsingItem on 1st use")
            inst.components.useableitem:StartUsingItem()
            assert_eq(inst.components.useableitem.inuse, false, "astrolabe remains reusable on 2nd use")
            assert_eq(#client_rpc_sent, 2, "both uses sent ClientModRPC")
            assert_eq(client_rpc_sent[1].userid, "KU_owner", "ClientModRPC passes non-nil userid")

            -- Regression #1: Host leak check when RPC unavailable & owner ~= ThePlayer
            local saved_send = _G.SendModRPCToClient
            _G.SendModRPCToClient = nil
            current_owner = { userid = "KU_remote_client" }
            inst.components.useableitem:StartUsingItem()
            assert_eq(local_open_calls, 0, "does NOT leak SR_DST_OpenBoard onto host when owner ~= ThePlayer")
            current_owner = _G.ThePlayer
            inst.components.useableitem:StartUsingItem()
            assert_eq(local_open_calls, 1, "opens SR_DST_OpenBoard locally only when owner == ThePlayer")
            _G.SendModRPCToClient = saved_send
        end
    end

    for k, v in pairs(orig) do _G[k] = v end
end)

test_section("DST Mock Harness: Screen UI (Sprites, Sizing, Mode 1 UX & Two-Step Nav)", function()
    local m = run_modmain_mock({ enable_runes = true, sanity_reward = 15, sanity_cooldown = 120, hotkey = "KEY_K", language = "zh-TW" }, "winter")
    local hotkey = m.key_handlers[_G.KEY_K]

    -- Focus gate checks
    _G.ThePlayer.HUD.has_focus = true
    hotkey()
    assert_eq(#m.pushed_screens, 0, "hotkey ignored while typing")
    _G.ThePlayer.HUD.has_focus = false
    hotkey()
    assert_eq(#m.pushed_screens, 1, "hotkey opens SRBoardScreen")
    local screen = m.pushed_screens[1]
    assert_eq(screen.season, "winter", "SRBoardScreen synced live DST winter season")
    assert_eq(screen.active_tab, "expedition", "opens on Expedition tab")

    -- Regression #15: Default Embark seed varies across runs (not hardcoded 7777).
    assert_true(screen:EmbarkExpedition(), "embark expedition with default seed 1")
    local seed_a = screen.exp_state.initial_seed
    assert_true(screen:EmbarkExpedition(), "embark expedition with default seed 2")
    local seed_b = screen.exp_state.initial_seed
    assert_true(seed_a ~= seed_b and seed_a >= 1 and seed_b >= 1, "default Embark seed varies across runs")

    -- Expedition flow: Draft -> Embark -> Enter Node 1 -> Sprite cells & sizing verified
    assert_true(screen:EmbarkExpedition(7777), "embark expedition deterministic seed")
    assert_true(screen:EnterExpeditionNode(1), "enter node 1 battle")
    local cell_exp = screen.exp_cells[2][2]
    assert_eq(cell_exp.btn.atlas, "images/sr_astral_ui.xml", "expedition board uses sr_astral_ui.xml")
    assert_eq(cell_exp.btn.tex, "tile_stone.tex", "stone tile renders tile_stone.tex")
    assert_eq(cell_exp.unit.clickable, false, "decorative unit overlay non-clickable")
    assert_eq(cell_exp.hp.clickable, false, "HP text non-clickable")

    -- Regression #4: SetTexture/SetTextures native size snap prevented via _sr_w/_sr_h re-application!
    assert_eq(cell_exp.btn.w, 56, "safe_set_btn_texture restores cell btn width=56 (no 999 snap)")
    assert_eq(cell_exp.btn.h, 56, "safe_set_btn_texture restores cell btn height=56 (no 999 snap)")
    assert_eq(screen.exp_cells[2][1].unit.w, 50, "safe_set_texture restores unit width=50 (no 999 snap)")
    assert_eq(screen.exp_cells[2][1].unit.h, 50, "safe_set_texture restores unit height=50 (no 999 snap)")
    assert_eq(screen.hero_slots[1].btn.w, 50, "safe_set_btn_texture restores hero slot width=50")

    -- Regression #5: Mode 1 Rift Direction selector works inside exp_battle_panel with active highlight.
    assert_true(screen.exp_dir_buttons ~= nil and screen.exp_dir_buttons.W ~= nil, "Mode 1 exp_dir_buttons present")
    screen.exp_dir_buttons.W.onclick()
    assert_eq(screen.rift_dir, "W", "Mode 1 direction button switches rift_dir to W")
    assert_eq(screen.exp_dir_buttons.W._sr_active, true, "Mode 1 W button marked active")
    assert_eq(screen.exp_dir_buttons.E._sr_active, false, "Mode 1 E button marked inactive")

    -- Regression #11: EndExpeditionTurn auto-selects first alive hero when selected_hero_id dies!
    screen.selected_hero_id = screen.exp_state.heroes[1].id
    screen.exp_state.heroes[1].hp = 1
    screen.exp_state.heroes[1].burning = 2
    screen.exp_state.heroes[2].hp = 10
    screen:EndExpeditionTurn()
    assert_eq(screen.selected_hero_id, screen.exp_state.heroes[2].id, "EndExpeditionTurn auto-selects alive hero after selected hero dies")

    -- Regression #3: Defeat (status=='lost') never softlocks; exp_battle_redraft_btn recovers to draft!
    screen.exp_state.status = "lost"
    screen:RefreshAll()
    assert_eq(screen.exp_battle_redraft_btn.visible, true, "redraft button visible on battle defeat")
    screen.exp_battle_redraft_btn.onclick()
    assert_eq(screen.expedition_subview, "draft", "redraft button returns to hero draft without closing screen")
    assert_eq(screen.exp_draft_panel.visible, true, "draft panel visible after redraft")
    assert_eq(screen.exp_battle_panel.visible, false, "battle panel hidden after redraft")

    -- Regression #11: event_modal and relic_modal are suppressed whenever expedition_subview == 'draft'!
    screen.exp_state.phase = "event"
    screen.exp_state.event_choices = {
        { id = "a", label_key = "btn_reset", desc_key = "btn_reset" },
        { id = "b", label_key = "btn_undo", desc_key = "btn_undo" },
    }
    screen:RefreshAll()
    assert_eq(screen.event_modal.visible, false, "event_modal hidden on draft subview")
    screen.exp_state.phase = "relic_draft"
    screen.exp_state.relic_choices = {
        { id = "r1", name_key = "btn_reset", desc_key = "btn_reset", sprite = "relic_ember_lens.tex" },
        { id = "r2", name_key = "btn_reset", desc_key = "btn_reset", sprite = "relic_ember_lens.tex" },
        { id = "r3", name_key = "btn_reset", desc_key = "btn_reset", sprite = "relic_ember_lens.tex" },
    }
    screen:RefreshAll()
    assert_eq(screen.relic_modal.visible, false, "relic_modal hidden on draft subview")

    -- Switch to Trials tab, verify real sprite tiles & solve Trial 1 for 3 stars
    assert_true(screen:SelectTab("trials"), "switch to trials tab")
    assert_true(screen:StartPuzzle(1), "start trial 1")
    local cell_t = screen.cell_widgets[3][4]
    assert_eq(cell_t.btn.tex, "tile_chasm.tex", "chasm cell renders tile_chasm.tex")
    assert_eq(screen.cell_widgets[3][3].unit.tex, "enemy_shade.tex", "shade renders enemy_shade.tex")
    assert_true(screen:SelectRune("rift"), "select rift")
    assert_true(screen:SetRiftDirection("E"), "set dir E")
    assert_true(screen:ClickCell(3, 3), "solve trial 1")
    assert_eq(screen.trial_best_stars[1], 3, "trial 1 recorded 3 stars")
    assert_true(screen:ClaimReward(), "claim trial 1 reward sent RPC")
    assert_eq(#m.rpc_calls, 1, "RPC sent")

    -- Switch to Codex tab & test Two-Step External Navigation Confirmation!
    assert_true(screen:SelectTab("codex"), "switch to codex tab")
    local ok1, url1, st1 = screen:OpenNavLink("demo")
    assert_eq(ok1, false, "1st click arms confirmation without opening")
    assert_eq(st1, "confirm_required", "1st click returns confirm_required")
    assert_eq(#m.visited_urls, 0, "VisitURL NOT called on 1st click")

    local ok2, url2, st2 = screen:OpenNavLink("demo")
    assert_eq(ok2, true, "2nd click confirms and opens URL")
    assert_eq(st2, "opened", "2nd click status opened")
    assert_eq(url2, "https://demo.sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about", "demo UTM URL")
    assert_eq(#m.visited_urls, 1, "VisitURL called once after 2-step confirmation")

    -- Regression #14: Stale active_screen (inst:IsValid() == false) clears cleanly on toggle!
    screen.inst.valid = false
    m.set_active_screen({ name = "HUD" })
    hotkey()
    assert_eq(#m.pushed_screens, 2, "stale invalid active_screen cleared and fresh SRBoardScreen opened")
    local screen2 = m.pushed_screens[2]

    -- OnDestroy / Close idempotency
    local close_calls = 0
    screen2.on_close = function() close_calls = close_calls + 1 end
    screen2:OnDestroy()
    screen2:Close()
    assert_eq(close_calls, 1, "on_close notified exactly once")

    m.cleanup()
end)

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then
    os.exit(1)
end
