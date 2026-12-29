-- Comprehensive Lua 5.1 test suite for Shattered Realms: Campfire Astrolabe.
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
    assert_true(count >= 7, "expected at least 7 lua files, found " .. tostring(count))
end)

-- 2. Locale parity and formatting helpers
test_section("Locales Parity & Helpers", function()
    local Locales = require("sr_dst/locales")
    local all = Locales.GetAll()
    local base_locale = "zh-TW"
    local base_keys = sorted_keys(all[base_locale])
    assert_true(#base_keys >= 60, "base locale has rich key set")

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
    assert_eq(Locales.GetLocale("auto", "zh_SG"), "zh-CN", "auto zh_SG -> zh-CN")
    assert_eq(Locales.GetLocale("auto", "zh-sg"), "zh-CN", "auto zh-sg -> zh-CN")
    assert_eq(Locales.GetLocale("auto", "japanese"), "ja", "auto japanese -> ja")
    assert_eq(Locales.GetLocale("auto", "english"), "en", "auto english -> en")
    assert_eq(Locales.GetLocale("ja", "english"), "ja", "explicit ja overrides dst lang")
    assert_eq(Locales.T("en", "wave_label", 3), "Wave 3", "T format works")
    assert_eq(Locales.T("en", "missing_key_xyz"), "missing_key_xyz", "T missing key fallback")
    assert_eq(Locales.T("zh-TW", "charm_wall_inspect"):find("碎界樹", 1, true) ~= nil, true, "zh-TW hub name")
    assert_eq(Locales.T("zh-CN", "charm_wall_inspect"):find("碎界树", 1, true) ~= nil, true, "zh-CN hub name")
    assert_eq(Locales.T("en", "charm_wall_inspect"):find("Shattered Realms Tree", 1, true) ~= nil, true, "en hub name")
    assert_eq(Locales.T("ja", "charm_wall_inspect"):find("碎界樹", 1, true) ~= nil, true, "ja hub name")
end)

-- 3. Constants validation (userdata handles + strict SafeOpenURL)
test_section("Constants: Userdata Proxies & SafeOpenURL", function()
    local Constants = require("sr_dst/constants")

    -- Strict SafeOpenURL tests.
    local opened = {}
    local function fake_open(u) table.insert(opened, u) end
    assert_true(Constants.SafeOpenURL("https://demo.sr.hoshivel.com/?utm_source=sr_dst", fake_open), "accept https URL")
    assert_true(not Constants.SafeOpenURL("http://example.com/", fake_open), "reject http URL")
    assert_true(not Constants.SafeOpenURL("javascript:alert(1)", fake_open), "reject javascript URL")
    assert_true(not Constants.SafeOpenURL("file:///etc/passwd", fake_open), "reject file URL")
    assert_true(not Constants.SafeOpenURL("data:text/html,hi", fake_open), "reject data URL")
    assert_true(not Constants.SafeOpenURL("https://example.com/bad path", fake_open), "reject whitespace URL")
    assert_true(not Constants.SafeOpenURL("https:///nohost", fake_open), "reject empty host URL")
    assert_eq(#opened, 1, "only 1 valid URL opened")

    -- Cooldown bound check.
    local ok_cd_low = Constants.IsValidClaimRequest(1, "puzzle", 15, 0)
    assert_true(not ok_cd_low, "reject cooldown below MIN_SANITY_COOLDOWN")
    local ok_cd_good = Constants.IsValidClaimRequest(1, "puzzle", 15, 30)
    assert_true(ok_cd_good, "accept cooldown at MIN_SANITY_COOLDOWN")

    -- Userdata proxies matching live DST native handles.
    local player_ud = {
        Transform = make_userdata_proxy({
            GetWorldPosition = function() return 10, 0, 20 end,
        }),
    }
    local lit_furnace = {
        prefab = "dragonflyfurnace",
        IsValid = function() return true end,
        HasTag = function() return false end,
        Light = make_userdata_proxy({
            IsEnabled = function() return true end,
        }),
    }
    local dark_furnace = {
        prefab = "dragonflyfurnace",
        IsValid = function() return true end,
        HasTag = function() return false end,
        Light = make_userdata_proxy({
            IsEnabled = function() return false end,
        }),
    }
    local err_furnace = {
        prefab = "dragonflyfurnace",
        IsValid = function() return true end,
        HasTag = function() return false end,
        Light = make_userdata_proxy({
            IsEnabled = function() error("native error") end,
        }),
    }
    local sim_lit = make_userdata_proxy({
        FindEntities = function() return { lit_furnace } end,
    })
    local sim_dark = make_userdata_proxy({
        FindEntities = function() return { dark_furnace } end,
    })
    local sim_err = make_userdata_proxy({
        FindEntities = function() return { err_furnace } end,
    })
    assert_true(Constants.IsNearLitFire(player_ud, 12, sim_lit), "accept lit furnace via userdata handles")
    assert_true(not Constants.IsNearLitFire(player_ud, 12, sim_dark), "reject unlit furnace via userdata Light")
    assert_true(not Constants.IsNearLitFire(player_ud, 12, sim_err), "fail closed when userdata Light:IsEnabled errors")
end)

-- 4. Pure board engine tests
test_section("Board Engine: 6 Puzzles, All 6 Reactions, Replay & Endless", function()
    local Engine = require("sr_dst/board_engine")
    local puzzles = Engine.GetPuzzles()
    assert_eq(#puzzles, 6, "6 handcrafted puzzles")

    local expected_reactions = {
        [1] = { "rift_chasm_kill" },
        [2] = { "rift_wall_slam" },
        [3] = { "wildfire_spread", "vine_detonation" },
        [4] = { "frost_shatter" },
        [5] = { "steam_cloud" },
        [6] = { "wildfire_spread", "vine_detonation" },
    }

    local all_seen_reactions = {}

    for i = 1, #puzzles do
        local p = puzzles[i]
        local state = Engine.LoadPuzzle(p.id)
        assert_true(state ~= nil, "LoadPuzzle " .. p.id)

        for s = 1, #p.solution do
            local step = p.solution[s]
            local ok, reason = Engine.ApplyRune(state, step.rune, step.row, step.col, step.dir)
            assert_true(ok, "puzzle " .. p.id .. " step " .. s .. " failed: " .. tostring(reason))
        end

        assert_eq(state.status, "won", "puzzle " .. p.id .. " won")
        assert_true(state.moves_used <= p.par_moves, "puzzle " .. p.id .. " solved within par")
        for r = 1, #expected_reactions[p.id] do
            local rx = expected_reactions[p.id][r]
            assert_true(contains(state.reactions_triggered, rx), "puzzle " .. p.id .. " triggered " .. rx)
            all_seen_reactions[rx] = true
        end

        -- Verify deterministic action log replay.
        local log_str = Engine.SerializeActionLog(state)
        assert_true(type(log_str) == "string" and #log_str > 0, "serialized action log for puzzle " .. p.id)
        local ok_rep, rep_state = Engine.VerifyCompletion("puzzle", p.id, log_str)
        assert_true(ok_rep and rep_state.status == "won", "VerifyCompletion passed for puzzle " .. p.id)
    end

    for i = 1, #Engine.REACTIONS do
        local rx = Engine.REACTIONS[i]
        assert_true(all_seen_reactions[rx] == true, "all 6 reactions covered: " .. rx)
    end

    -- Verify undo truncates action_log and preserves snapshot immutability.
    local s1 = Engine.LoadPuzzle(4)
    local snap = Engine.GetBoardSnapshot(s1)
    snap.enemies[1].hp = 999
    assert_eq(s1.enemies[1].hp, 3, "mutating snapshot does not mutate engine state")
    assert_true(Engine.ApplyRune(s1, "frost", 3, 3), "puzzle 4 frost move")
    assert_eq(#s1.action_log, 1, "action_log recorded move 1")
    assert_true(Engine.UndoMove(s1), "UndoMove succeeded")
    assert_eq(#s1.action_log, 0, "UndoMove truncated action_log")
    assert_eq(s1.moves_used, 0, "moves_used restored")
    assert_eq(s1.enemies[1].frozen, 0, "enemy frozen cleared by undo")
    assert_eq(s1.inventory.frost, 1, "inventory restored by undo")

    -- Verify VerifyCompletion rejects unsolved / forged / oversized logs.
    assert_true(not Engine.VerifyCompletion("puzzle", 1, ""), "reject empty action_log")
    assert_true(not Engine.VerifyCompletion("puzzle", 1, "frost,3,3"), "reject unsolved/wrong action_log")
    assert_true(not Engine.VerifyCompletion("puzzle", 1, string.rep("a", 1025)), "reject oversized action_log")
    assert_true(not Engine.VerifyCompletion("puzzle", 1, "rift,3,3,E;"), "reject trailing separator")
    assert_true(not Engine.VerifyCompletion("puzzle", 1, "relic,ember_lens"), "reject relic token in puzzle mode")

    -- Verify invalid actions rejected cleanly.
    local ok_oob, err_oob = Engine.ApplyRune(s1, "flame", 0, 3)
    assert_true(not ok_oob and err_oob == "out_of_bounds", "reject out of bounds")
    local ok_no_rift, err_no_rift = Engine.ApplyRune(s1, "rift", 3, 3, "E")
    assert_true(not ok_no_rift and err_no_rift == "no_rune_charge", "reject missing rune charge")
    local s_p1 = Engine.LoadPuzzle(1)
    local ok_bad_dir, err_bad_dir = Engine.ApplyRune(s_p1, "rift", 3, 3, "NE")
    assert_true(not ok_bad_dir and err_bad_dir == "invalid_direction", "reject invalid rift direction")
    local ok_no_enemy, err_no_enemy = Engine.ApplyRune(s_p1, "rift", 1, 1, "E")
    assert_true(not ok_no_enemy and err_no_enemy == "no_enemy", "reject rift on empty cell")

    -- Verify enemy-to-enemy rift slam triggers frost_shatter on BOTH frozen enemies.
    local s_col = Engine.NewEndless(555)
    s_col.grid = {}
    for r = 1, 6 do
        s_col.grid[r] = {}
        for c = 1, 6 do
            s_col.grid[r][c] = { type = "empty", burning = false }
        end
    end
    s_col.enemies = {
        { id = "a", name = "enemy_shade", kind = "shade", row = 3, col = 2, hp = 4, max_hp = 4, frozen = 2, stunned = 0, burning = 0, blinded = 0 },
        { id = "b", name = "enemy_shade", kind = "shade", row = 3, col = 3, hp = 4, max_hp = 4, frozen = 2, stunned = 0, burning = 0, blinded = 0 },
    }
    s_col.inventory = { flame = 0, frost = 0, wall = 0, vine = 0, rift = 1 }
    local ok_col, _, rx_col = Engine.ApplyRune(s_col, "rift", 3, 2, "E")
    assert_true(ok_col, "enemy-to-enemy rift slam ok")
    assert_true(contains(rx_col, "rift_wall_slam"), "collision recorded rift_wall_slam")
    assert_true(contains(rx_col, "frost_shatter"), "collision recorded frost_shatter")
    assert_eq(s_col.enemies[1].hp, 1, "target enemy took 1 slam + 2 shatter dmg")
    assert_eq(s_col.enemies[2].hp, 1, "blocker enemy took 1 slam + 2 shatter dmg")
    assert_eq(s_col.enemies[1].frozen, 0, "target unfrozen after shatter")
    assert_eq(s_col.enemies[2].frozen, 0, "blocker unfrozen after shatter")

    -- Verify building a wall then slamming into it clears wave and opens relic draft.
    local s_wall = Engine.NewEndless(777)
    s_wall.grid = {}
    for r = 1, 6 do
        s_wall.grid[r] = {}
        for c = 1, 6 do
            s_wall.grid[r][c] = { type = "empty", burning = false }
        end
    end
    s_wall.enemies = {
        { id = "t1", name = "enemy_shade", kind = "shade", row = 2, col = 2, hp = 2, max_hp = 2, frozen = 0, stunned = 0, burning = 0, blinded = 0 },
    }
    s_wall.inventory = { flame = 0, frost = 0, wall = 1, vine = 0, rift = 1 }
    assert_true(Engine.ApplyRune(s_wall, "wall", 2, 3), "place wall anvil")
    local ok_slam, _, rx_slam = Engine.ApplyRune(s_wall, "rift", 2, 2, "E")
    assert_true(ok_slam, "rift slam into built wall")
    assert_true(contains(rx_slam, "rift_wall_slam"), "wall slam reaction recorded")
    assert_eq(s_wall.phase, "relic_draft", "clearing endless wave opens relic draft")
    assert_eq(s_wall.waves_cleared, 1, "waves_cleared incremented to 1")
    assert_eq(#s_wall.relic_choices, 3, "3 relics offered")
    local picked_id = s_wall.relic_choices[1].id
    assert_true(s_wall.relic_choices[1].id ~= s_wall.relic_choices[2].id, "relics distinct 1/2")
    assert_true(s_wall.relic_choices[2].id ~= s_wall.relic_choices[3].id, "relics distinct 2/3")
    assert_true(s_wall.relic_choices[1].id ~= s_wall.relic_choices[3].id, "relics distinct 1/3")
    assert_true(Engine.PickRelic(s_wall, picked_id), "pick relic advances wave")
    assert_eq(s_wall.wave, 2, "wave incremented to 2")
    assert_eq(s_wall.phase, "playing", "phase returns to playing")
    assert_eq(s_wall.relics[1], picked_id, "relic recorded")

    -- Verify campfire_aura grants extra usable move budget on Wave 3+.
    local s_w3 = Engine.NewEndless(888)
    s_w3.wave = 3
    s_w3.phase = "relic_draft"
    s_w3.relic_choices = {
        { id = "campfire_aura", name_key = "relic_campfire_aura", desc_key = "relic_campfire_aura_desc", effect = "campfire_aura" },
    }
    -- Pick campfire_aura transitioning to Wave 4 (or advance from wave 2 -> wave 3).
    s_w3.wave = 2
    assert_true(Engine.PickRelic(s_w3, "campfire_aura"), "pick campfire_aura entering wave 3")
    local total_runes_w3 = 0
    for i = 1, #Engine.RUNES do
        total_runes_w3 = total_runes_w3 + (s_w3.inventory[Engine.RUNES[i]] or 0)
    end
    assert_eq(s_w3.wave, 3, "wave is 3")
    assert_eq(s_w3.max_moves, 9, "campfire_aura raises wave 3 max_moves to 9")
    assert_true(total_runes_w3 >= s_w3.max_moves, "wave 3 rune pool supports campfire_aura extra moves")

    -- Verify Reset produces identical Wave 1 layout from initial_seed.
    local e_a = Engine.NewEndless(12345)
    Engine.ApplyRune(e_a, "flame", 1, 1)
    local e_reset = Engine.Reset(e_a)
    local e_fresh = Engine.NewEndless(12345)
    assert_eq(e_reset.wave, 1, "reset returns to wave 1")
    assert_eq(e_reset.initial_seed, 12345, "initial_seed preserved")
    assert_eq(#e_reset.enemies, #e_fresh.enemies, "reset enemy count matches fresh")
    assert_eq(e_reset.enemies[1].row, e_fresh.enemies[1].row, "reset enemy row matches fresh")
    assert_eq(e_reset.enemies[1].col, e_fresh.enemies[1].col, "reset enemy col matches fresh")
    assert_eq(e_reset.enemies[1].kind, e_fresh.enemies[1].kind, "reset enemy kind matches fresh")

    -- Verify endless loss condition.
    local e_loss = Engine.NewEndless(99)
    e_loss.inventory = { flame = 1, frost = 0, wall = 0, vine = 0, rift = 0 }
    e_loss.enemies = {
        { id = "boss", name = "enemy_shade", kind = "shade", row = 5, col = 5, hp = 5, max_hp = 5, frozen = 0, stunned = 0, burning = 0, blinded = 0 },
    }
    Engine.ApplyRune(e_loss, "flame", 1, 1)
    assert_eq(e_loss.status, "lost", "endless loss when out of runes with enemies alive")
end)

-- 5. modinfo.lua metadata checks
test_section("modinfo.lua Verification", function()
    local env = {}
    local chunk, err = loadfile("modinfo.lua")
    assert_true(chunk ~= nil, "load modinfo.lua: " .. tostring(err))
    setfenv(chunk, env)
    chunk()

    assert_eq(env.name, "Shattered Realms: Campfire Astrolabe", "modinfo name")
    assert_eq(env.version, "0.1.0", "modinfo version")
    assert_eq(env.api_version, 10, "api_version 10")
    assert_eq(env.dst_compatible, true, "dst_compatible true")
    assert_eq(env.all_clients_require_mod, true, "all_clients_require_mod true")
    assert_eq(env.client_only_mod, false, "client_only_mod false")
    assert_eq(env.icon_atlas, "modicon.xml", "icon_atlas")
    assert_eq(env.icon, "modicon.tex", "icon")
    assert_true(env.description:find("https://demo.sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about", 1, true) ~= nil, "description contains demo UTM link")
    assert_true(env.description:find("https://sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about", 1, true) ~= nil, "description contains site UTM link")
    assert_eq(#env.configuration_options, 5, "5 config options")

    local opt_map = {}
    for i = 1, #env.configuration_options do
        opt_map[env.configuration_options[i].name] = env.configuration_options[i]
    end
    assert_eq(opt_map.hotkey.default, "KEY_K", "hotkey default KEY_K")
    assert_eq(opt_map.enable_runes.default, true, "enable_runes default true")
    assert_eq(opt_map.sanity_reward.default, 15, "sanity_reward default 15")
    assert_eq(opt_map.sanity_cooldown.default, 120, "sanity_cooldown default 120")
    assert_eq(opt_map.language.default, "auto", "language default auto")
end)

-- 6. Full DST Mock Harness for modmain.lua, sr_runes.lua, and sr_board_screen.lua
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
    function cls:SetImageNormalColour(r, g, b, a) self.tint = { r, g, b, a } end
    function cls:SetImageFocusColour(r, g, b, a) self.focus_tint = { r, g, b, a } end
    function cls:SetTint(r, g, b, a) self.tint = { r, g, b, a } end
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
                if cls._ctor then
                    cls._ctor(inst, ...)
                end
                return inst
            end,
        })
        return c
    end
    return new_class
end

local function run_modmain_mock(config_overrides)
    local widget_base = make_widget_base()
    local ClassFn = make_mock_class(widget_base)
    local ScreenBase = ClassFn(function(self, name) self.name = name end)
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
    local rpc_calls = {}
    local key_handlers = {}
    local recipes = {}
    local hud_hooks = {}
    local prefab_hooks = {}
    local world_events = {}
    local visited_urls = {}
    local pushed_screens = {}
    local active_screen = { name = "HUD" }
    local near_entities = {}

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
        GetInventoryItemAtlas = function(img) return "images/inventoryimages1.xml" end,
        Ingredient = function(name, count) return { name = name, count = count } end,
        GetTime = function() return mock_time end,
        VisitURL = function(url) table.insert(visited_urls, url) end,
        TheWorld = {
            ismastersim = true,
            ListenForEvent = function(_, ev, fn) world_events[ev] = fn end,
        },
        TheSim = make_userdata_proxy({
            FindEntities = function() return near_entities end,
        }),
        TheInput = {
            AddKeyDownHandler = function(_, key, fn) key_handlers[key] = fn end,
        },
        TheFrontEnd = {
            GetActiveScreen = function() return active_screen end,
            PushScreen = function(_, s)
                table.insert(pushed_screens, s)
                active_screen = s
            end,
            PopScreen = function(_, s)
                if active_screen == s then
                    active_screen = { name = "HUD" }
                end
            end,
        },
        ThePlayer = {
            HUD = {
                has_focus = false,
                HasInputFocus = function(self) return self.has_focus end,
            },
        },
        GetModRPC = function(ns, name) return { ns = ns, name = name } end,
        SendModRPCToServer = function(rpc, ...)
            table.insert(rpc_calls, { rpc = rpc, args = { ... } })
        end,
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
        if mock_require_overrides[modname] ~= nil then
            return mock_require_overrides[modname]
        end
        return orig_require(modname)
    end
    _G.require = mock_globals.require

    local mod_env = setmetatable({
        GLOBAL = _G,
        GetModConfigData = function(k) return config_overrides[k] end,
        Asset = function(t, f) return { type = t, file = f } end,
        AddModRPCHandler = function(ns, name, fn)
            rpc_handlers[ns .. ":" .. name] = fn
        end,
        AddRecipe2 = function(name, ingredients, tech, config, filters)
            recipes[name] = { name = name, ingredients = ingredients, tech = tech, config = config, filters = filters }
        end,
        AddClassPostConstruct = function(target, fn)
            hud_hooks[target] = fn
        end,
        AddPrefabPostInit = function(prefab, fn)
            prefab_hooks[prefab] = fn
        end,
    }, { __index = _G })

    -- Simulate real DST mod-load timing where TheWorld is nil.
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
        for k, v in pairs(orig_globals) do
            _G[k] = v
        end
    end

    return {
        env = mod_env,
        rpc_handlers = rpc_handlers,
        rpc_calls = rpc_calls,
        key_handlers = key_handlers,
        recipes = recipes,
        hud_hooks = hud_hooks,
        prefab_hooks = prefab_hooks,
        world_events = world_events,
        visited_urls = visited_urls,
        pushed_screens = pushed_screens,
        set_time = function(t) mock_time = t end,
        set_entities = function(ents) near_entities = ents end,
        set_active_screen = function(s) active_screen = s end,
        cleanup = cleanup,
    }
end

test_section("DST Mock Harness: Server Anti-Exploit RPC, Replay & Config", function()
    local Engine = require("sr_dst/board_engine")

    -- enable_runes = false should skip prefab & recipe registration.
    local disabled = run_modmain_mock({ enable_runes = false, sanity_reward = 15, sanity_cooldown = 120, hotkey = "KEY_K", language = "zh-TW" })
    assert_eq(#disabled.env.Assets, 0, "runtime Assets empty (no missing modicon.tex)")
    assert_eq(#disabled.env.PrefabFiles, 0, "PrefabFiles empty when enable_runes=false")
    assert_eq(disabled.recipes.sr_flame_charm, nil, "no charm recipe when enable_runes=false")
    disabled.cleanup()

    -- enable_runes = true full anti-exploit tests.
    local m = run_modmain_mock({ enable_runes = true, sanity_reward = 15, sanity_cooldown = 120, hotkey = "KEY_K", language = "en" })
    assert_eq(#m.env.Assets, 0, "runtime Assets empty when enabled")
    assert_eq(m.env.PrefabFiles[1], "sr_runes", "sr_runes registered when enabled")
    assert_true(m.recipes.sr_flame_charm ~= nil, "sr_flame_charm recipe registered")
    assert_eq(m.recipes.sr_flame_charm.config.atlas, "images/inventoryimages1.xml", "sr_flame_charm atlas set")
    assert_eq(m.recipes.sr_flame_charm.config.image, "amulet.tex", "sr_flame_charm image set")
    assert_true(contains(m.recipes.sr_flame_charm.filters, "WINTER"), "sr_flame_charm includes WINTER filter")
    assert_eq(m.recipes.sr_frost_charm.config.image, "blueamulet.tex", "sr_frost_charm image set")
    assert_eq(m.recipes.sr_wall_charm.config.image, "purpleamulet.tex", "sr_wall_charm image set")
    assert_eq(m.recipes.sr_vine_charm.config.image, "greenamulet.tex", "sr_vine_charm image set")
    assert_true(type(m.world_events.ms_playerleft) == "function", "ms_playerleft listener registered")

    local handler = m.rpc_handlers["sr_dst:claim_sanity"]
    assert_true(type(handler) == "function", "claim_sanity RPC handler registered")

    local function make_player(opts)
        opts = opts or {}
        local p = {
            userid = opts.userid or "KU_test1",
            sanity_delta = 0,
            say_count = 0,
            last_say = nil,
            valid = opts.valid ~= false,
            ghost = opts.ghost == true,
            dead = opts.dead == true,
            Transform = make_userdata_proxy({
                GetWorldPosition = function() return 0, 0, 0 end,
            }),
            IsValid = function(self) return self.valid end,
            HasTag = function(self, tag) return tag == "playerghost" and self.ghost end,
            components = {
                health = { IsDead = function() return opts.dead == true end },
                talker = { Say = function() end },
            },
        }
        if not opts.no_sanity then
            p.components.sanity = {
                DoDelta = function(_, d) p.sanity_delta = p.sanity_delta + d end,
            }
        end
        p.components.talker.Say = function(_, msg)
            p.say_count = p.say_count + 1
            p.last_say = msg
        end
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
    local dead_fire = {
        prefab = "firepit",
        IsValid = function() return true end,
        HasTag = function() return false end,
        components = {
            fueled = { IsEmpty = function() return true end },
            burnable = { IsBurning = function() return false end },
        },
    }
    local furnace_lit = {
        prefab = "dragonflyfurnace",
        IsValid = function() return true end,
        HasTag = function(_, t) return t == "fire" end,
        Light = make_userdata_proxy({ IsEnabled = function() return true end }),
    }
    local furnace_dark = {
        prefab = "dragonflyfurnace",
        IsValid = function() return true end,
        HasTag = function(_, t) return t == "fire" end,
        Light = make_userdata_proxy({ IsEnabled = function() return false end }),
    }

    local t = 200
    local function bump(dt) t = t + (dt or 2); m.set_time(t) end

    -- Reject nil, invalid, ghost, dead players.
    local p_invalid = make_player({ valid = false })
    local p_ghost = make_player({ userid = "KU_ghost", ghost = true })
    local p_dead = make_player({ userid = "KU_dead", dead = true })
    m.set_entities({ lit_fire })
    handler(nil, 1, "puzzle", "rift,3,3,E")
    handler(p_invalid, 1, "puzzle", "rift,3,3,E")
    handler(p_ghost, 1, "puzzle", "rift,3,3,E")
    handler(p_dead, 1, "puzzle", "rift,3,3,E")
    assert_eq(p_invalid.sanity_delta, 0, "invalid player rejected")
    assert_eq(p_ghost.sanity_delta, 0, "ghost player rejected")
    assert_eq(p_dead.sanity_delta, 0, "dead player rejected")

    -- Reject non-finite server clock (fail closed).
    local p1 = make_player({ userid = "KU_p1" })
    m.set_time(0 / 0)
    handler(p1, 1, "puzzle", "rift,3,3,E")
    m.set_time(math.huge)
    handler(p1, 1, "puzzle", "rift,3,3,E")
    assert_eq(p1.sanity_delta, 0, "non-finite server clock fails closed")
    m.set_time(t)

    -- Reject unsolved turn-0, forged, and oversized move_log.
    bump(); handler(p1, 1, "puzzle", nil)                 -- t+2 (say #1)
    bump(); handler(p1, 1, "puzzle", "")                  -- t+4 (+2s < 5s, muted)
    bump(); handler(p1, 1, "puzzle", "rift,1,1,E")        -- t+6 (+4s < 5s, muted)
    assert_eq(p1.say_count, 1, "rejection talker messages rate-limited within TALK_COOLDOWN (<5s)")
    bump(); handler(p1, 1, "puzzle", string.rep("x", 1200)) -- t+8 (+6s >= 5s, say #2)
    assert_eq(p1.sanity_delta, 0, "unsolved/forged/oversized move_log rejected")
    assert_eq(p1.say_count, 2, "rejection talker allowed again after TALK_COOLDOWN (>=5s)")

    -- Reject when no fire, extinguished fire, or unlit dragonflyfurnace.
    m.set_entities({})
    bump(6); handler(p1, 1, "puzzle", "rift,3,3,E")
    assert_eq(p1.sanity_delta, 0, "no fire rejected")
    m.set_entities({ dead_fire })
    bump(6); handler(p1, 1, "puzzle", "rift,3,3,E")
    assert_eq(p1.sanity_delta, 0, "extinguished fire rejected")
    m.set_entities({ furnace_dark })
    bump(6); handler(p1, 1, "puzzle", "rift,3,3,E")
    assert_eq(p1.sanity_delta, 0, "unlit dragonflyfurnace rejected")

    -- Reject malformed mode / puzzle_id.
    m.set_entities({ lit_fire })
    local bad_calls = {
        { 1, "cheat", "rift,3,3,E" },
        { 1, 123, "rift,3,3,E" },
        { 1, nil, "rift,3,3,E" },
        { 0, "puzzle", "rift,3,3,E" },
        { -1, "puzzle", "rift,3,3,E" },
        { 7, "puzzle", "rift,3,3,E" },
        { 1.5, "puzzle", "rift,3,3,E" },
        { 0 / 0, "puzzle", "rift,3,3,E" },
        { math.huge, "puzzle", "rift,3,3,E" },
        { "1", "puzzle", "rift,3,3,E" },
        { 1001, "endless", "flame,1,1", 10 },
    }
    for i = 1, #bad_calls do
        bump()
        handler(p1, bad_calls[i][1], bad_calls[i][2], bad_calls[i][3], bad_calls[i][4])
    end
    assert_eq(p1.sanity_delta, 0, "all malformed RPC payloads rejected")

    -- Missing sanity component must NOT record cooldown or announce grant.
    local p_nosan = make_player({ userid = "KU_nosan", no_sanity = true })
    bump(); handler(p_nosan, 1, "puzzle", "rift,3,3,E")
    assert_eq(p_nosan.say_count, 0, "no grant announced without sanity component")

    -- Valid solved puzzle claim near lit campfire grants capped reward once.
    bump(); handler(p1, 1, "puzzle", "rift,3,3,E")
    assert_eq(p1.sanity_delta, 15, "valid solved puzzle claim granted 15 sanity")

    -- Spam within cooldown rejected.
    bump(6); handler(p1, 1, "puzzle", "rift,3,3,E")
    assert_eq(p1.sanity_delta, 15, "cooldown blocks repeat claim")

    -- ms_playerleft must NOT clear active cooldown (no disconnect/reconnect bypass).
    m.world_events.ms_playerleft(nil, p1)
    bump(6); m.set_entities({ furnace_lit })
    handler(p1, 1, "puzzle", "rift,3,3,E")
    assert_eq(p1.sanity_delta, 15, "ms_playerleft does not bypass active cooldown")

    -- Once cooldown elapses, pruning safely cleans expired state and lit furnace allows claim.
    bump(120)
    m.world_events.ms_playerleft(nil, p1)
    handler(p1, 1, "puzzle", "rift,3,3,E")
    assert_eq(p1.sanity_delta, 30, "after cooldown elapsed, lit furnace allowed claim")

    -- Test genuine endless wave completion log accepted after cooldown.
    local e_state = Engine.NewEndless(4242)
    -- Find a chasm/enemy combo? Simply verify programmatically against a known solvable wave seed.
    local found_seed, found_log = nil, nil
    for seed = 1, 200 do
        local st = Engine.NewEndless(seed)
        if #st.enemies > 0 then
            for i = 1, #st.enemies do
                local en = st.enemies[i]
                if en.hp == 1 and (st.inventory.flame or 0) > 0 then
                    Engine.ApplyRune(st, "flame", en.row, en.col)
                elseif en.hp >= 2 and (st.inventory.frost or 0) > 0 and (st.inventory.flame or 0) > 0 then
                    Engine.ApplyRune(st, "frost", en.row, en.col)
                    Engine.ApplyRune(st, "flame", en.row, en.col)
                end
            end
            if st.waves_cleared >= 1 then
                found_seed = seed
                found_log = Engine.SerializeActionLog(st)
                break
            end
        end
    end
    assert_true(found_seed ~= nil and found_log ~= nil, "found solvable endless wave 1 seed for server replay test")
    bump(125)
    handler(p1, 1, "endless", found_log, found_seed)
    assert_eq(p1.sanity_delta, 45, "valid endless wave replay granted 15 sanity")

    m.cleanup()
end)

test_section("DST Mock Harness: sr_runes.lua Prefabs", function()
    local orig = {
        Asset = _G.Asset,
        Prefab = _G.Prefab,
        CreateEntity = _G.CreateEntity,
        TheWorld = _G.TheWorld,
        EQUIPSLOTS = _G.EQUIPSLOTS,
        FUELTYPE = _G.FUELTYPE,
        TUNING = _G.TUNING,
        MakeInventoryFloatable = _G.MakeInventoryFloatable,
    }
    local created_prefabs = {}
    local floatable_calls = 0
    _G.Asset = function(t, f) return { t, f } end
    _G.Prefab = function(name, fn, assets)
        local p = { name = name, fn = fn, assets = assets }
        table.insert(created_prefabs, p)
        return p
    end
    _G.TheWorld = { ismastersim = true }
    _G.EQUIPSLOTS = { BODY = "body" }
    _G.FUELTYPE = { USAGE = "USAGE" }
    _G.TUNING = { DAPPERNESS_TINY = 0.01, DAPPERNESS_SMALL = 0.03, TOTAL_DAY_TIME = 480 }
    _G.MakeInventoryFloatable = function() floatable_calls = floatable_calls + 1 end
    _G.CreateEntity = function()
        local inst = {
            tags = {},
            components = {},
            banks = {},
            builds = {},
            entity = {
                AddTransform = function() end,
                AddAnimState = function() end,
                AddNetwork = function() end,
                SetPristine = function() end,
            },
            AnimState = {
                SetBank = function(_, b) end,
                SetBuild = function(_, b) end,
                PlayAnimation = function() end,
                SetMultColour = function() end,
            },
            AddTag = function(self, tag) self.tags[tag] = true end,
            AddComponent = function(self, name)
                local c = {
                    SetOnEquip = function() end,
                    SetOnUnequip = function() end,
                    SetThermics = function() end,
                    InitCondition = function() end,
                    InitializeFuelLevel = function() end,
                    SetDepletedFn = function() end,
                    ChangeImageName = function() end,
                }
                self.components[name] = c
                return c
            end,
            Remove = function() end,
        }
        inst.AnimState.SetBank = function(_, b) inst.banks[#inst.banks + 1] = b end
        inst.AnimState.SetBuild = function(_, b) inst.builds[#inst.builds + 1] = b end
        return inst
    end

    local chunk, err = loadfile("scripts/prefabs/sr_runes.lua")
    assert_true(chunk ~= nil, "load sr_runes.lua: " .. tostring(err))
    local p1, p2, p3, p4 = chunk()
    assert_eq(#created_prefabs, 4, "4 elemental charm prefabs defined")
    assert_eq(p1.name, "sr_flame_charm", "flame charm name")
    assert_eq(p2.name, "sr_frost_charm", "frost charm name")
    assert_eq(p3.name, "sr_wall_charm", "wall charm name")
    assert_eq(p4.name, "sr_vine_charm", "vine charm name")

    for i = 1, #created_prefabs do
        local pf = created_prefabs[i]
        local has_torso = false
        for a = 1, #pf.assets do
            if pf.assets[a][2] == "anim/torso_amulets.zip" then
                has_torso = true
            end
        end
        assert_true(has_torso, pf.name .. " registers anim/torso_amulets.zip")
        local inst = pf.fn()
        assert_eq(inst.banks[1], "amulet", pf.name .. " uses singular bank 'amulet'")
        assert_eq(inst.builds[1], "amulets", pf.name .. " uses build 'amulets'")
        assert_eq(inst.components.equippable.equipslot, "body", pf.name .. " uses EQUIPSLOTS.BODY")
        assert_true(inst.tags.sr_dst_charm == true, pf.name .. " tagged")
    end
    assert_eq(floatable_calls, 4, "MakeInventoryFloatable called for all 4 charms")

    for k, v in pairs(orig) do _G[k] = v end
end)

test_section("DST Mock Harness: Screen UI, ImageButton Grid, Hotkey Focus & OnDestroy", function()
    local m = run_modmain_mock({ enable_runes = true, sanity_reward = 15, sanity_cooldown = 120, hotkey = "KEY_K", language = "zh-TW" })
    local hotkey = m.key_handlers[_G.KEY_K]
    assert_true(type(hotkey) == "function", "hotkey handler registered")

    -- Ignored when typing in chat (HUD has input focus).
    _G.ThePlayer.HUD.has_focus = true
    hotkey()
    assert_eq(#m.pushed_screens, 0, "hotkey ignored when HUD has input focus")

    -- Ignored when another screen (e.g. pause menu) is active.
    _G.ThePlayer.HUD.has_focus = false
    m.set_active_screen({ name = "PauseScreen" })
    hotkey()
    assert_eq(#m.pushed_screens, 0, "hotkey ignored on PauseScreen")

    -- Opens cleanly when on HUD without input focus.
    m.set_active_screen({ name = "HUD" })
    hotkey()
    assert_eq(#m.pushed_screens, 1, "hotkey opens SRBoardScreen on HUD")
    local screen = m.pushed_screens[1]
    assert_eq(screen.is_open, true, "screen is open")

    -- Hotkey must NOT close SRBoardScreen when another modal sits on top of it.
    m.set_active_screen({ name = "PauseScreen" })
    hotkey()
    assert_eq(screen.is_open, true, "hotkey does not close board underneath PauseScreen")
    m.set_active_screen(screen)

    -- 6x6 board uses full-size ImageButtons with non-clickable Text label child.
    local cell_btn = screen.cell_buttons[3][3]
    assert_true(cell_btn ~= nil and cell_btn.w == 54 and cell_btn.h == 54, "board cell is 54x54 ImageButton")
    assert_eq(screen.cell_widgets[3][3].label.clickable, false, "cell label is non-clickable")

    -- Refuse claiming unsolved puzzle.
    assert_true(not screen:ClaimReward(), "ClaimReward blocked when puzzle unsolved")
    assert_eq(#m.rpc_calls, 0, "no RPC sent for unsolved puzzle")

    -- Tabs switch cleanly.
    assert_true(screen:SelectTab("codex"), "switch to codex tab")
    assert_eq(screen.active_tab, "codex", "active_tab codex")
    assert_true(screen:SelectTab("about"), "switch to about tab")
    assert_eq(screen.active_tab, "about", "active_tab about")

    -- Navigation links carry exact UTM params.
    local opened_demo, url_demo = screen:OpenNavLink("demo")
    assert_true(opened_demo, "demo link opened")
    assert_eq(url_demo, "https://demo.sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about", "demo UTM URL")
    local opened_site, url_site = screen:OpenNavLink("site")
    assert_true(opened_site, "site link opened")
    assert_eq(url_site, "https://sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about", "site UTM URL")
    local opened_repo, url_repo = screen:OpenNavLink("repo")
    assert_true(opened_repo, "repo link opened")
    assert_eq(url_repo, "https://github.com/Hoshivel/sr-dst", "repo URL")

    -- Drive puzzle 1 to win & claim reward with action log.
    screen:SelectTab("board")
    assert_true(screen:StartPuzzle(1), "start puzzle 1")
    assert_true(screen:SelectRune("rift"), "select rift")
    assert_true(screen:SetRiftDirection("E"), "set dir E")
    assert_true(screen:ClickCell(3, 3), "push shade into chasm")
    assert_eq(screen.state.status, "won", "puzzle 1 won via UI")
    assert_true(screen:ClaimReward(), "claim reward sent")
    assert_eq(#m.rpc_calls, 1, "SendModRPCToServer called once")
    assert_eq(m.rpc_calls[1].args[1], 1, "rpc puzzle_id = 1")
    assert_eq(m.rpc_calls[1].args[2], "puzzle", "rpc mode = puzzle")
    assert_eq(m.rpc_calls[1].args[3], "rift,3,3,E", "rpc move_log = rift,3,3,E")

    -- Verify UndoMove auto-selects available rune.
    screen:StartPuzzle(4)
    screen:SelectRune("flame")
    screen:ClickCell(3, 3)
    assert_eq(screen.selected_rune, "frost", "auto-selected frost after spending flame")
    assert_true(screen:UndoMove(), "UndoMove succeeded via screen")

    -- HUD button mounts on controls.topright_root when available.
    local fake_topright = { AddChild = function(_, child) return child end }
    local fake_hud = { controls = { topright_root = fake_topright }, root = { AddChild = function() error("should prefer topright_root") end } }
    m.hud_hooks["screens/playerhud"](fake_hud)
    assert_true(fake_hud.sr_dst_toggle_btn ~= nil, "HUD toggle button mounted on topright_root")

    -- OnDestroy notifies on_close idempotently.
    local close_calls = 0
    screen.on_close = function() close_calls = close_calls + 1 end
    screen:OnDestroy()
    screen:Close()
    assert_eq(close_calls, 1, "on_close notified exactly once across OnDestroy + Close")

    m.cleanup()
end)

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then
    os.exit(1)
end
