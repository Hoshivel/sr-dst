-- Mod entrypoint for Shattered Realms: Campfire Astrolabe (v1.0.0).
-- Strictly uses GLOBAL namespace access inside the DST mod sandbox.

-- The mod sandbox exposes only a handful of Lua builtins; pcall is not one of them,
-- and a bare call stops the whole mod from loading.
local pcall = GLOBAL.pcall

local Constants = GLOBAL.require("sr_dst/constants")
local Locales = GLOBAL.require("sr_dst/locales")
local Engine = GLOBAL.require("sr_dst/board_engine")

local function read_config(key, default_val)
    local val = GetModConfigData(key)
    if val == nil then
        return default_val
    end
    return val
end

local HOTKEY_NAME = read_config("hotkey", Constants.DEFAULT_HOTKEY)
if type(HOTKEY_NAME) ~= "string" or not Constants.VALID_HOTKEYS[HOTKEY_NAME] then
    HOTKEY_NAME = Constants.DEFAULT_HOTKEY
end

local ENABLE_RUNES = read_config("enable_runes", true) == true

local SANITY_REWARD = Constants.ClampInteger(
    read_config("sanity_reward", Constants.DEFAULT_SANITY_REWARD),
    Constants.MIN_SANITY_REWARD,
    Constants.MAX_SANITY_REWARD,
    Constants.DEFAULT_SANITY_REWARD
)

local SANITY_COOLDOWN = Constants.ClampInteger(
    read_config("sanity_cooldown", Constants.DEFAULT_SANITY_COOLDOWN),
    Constants.MIN_SANITY_COOLDOWN,
    Constants.MAX_SANITY_COOLDOWN,
    Constants.DEFAULT_SANITY_COOLDOWN
)

local CONFIGURED_LANG = read_config("language", "auto")
local dst_lang = nil
if GLOBAL.LOC ~= nil and type(GLOBAL.LOC.GetLocaleCode) == "function" then
    local ok, code = pcall(GLOBAL.LOC.GetLocaleCode)
    if ok then
        dst_lang = code
    end
elseif GLOBAL.LanguageTranslator ~= nil and GLOBAL.LanguageTranslator.defaultlang ~= nil then
    dst_lang = GLOBAL.LanguageTranslator.defaultlang
end
local ACTIVE_LOCALE = Locales.GetLocale(CONFIGURED_LANG, dst_lang)

-- Register compiled KTEX atlases and textures for UI and craftable inventory items.
Assets = {
    Asset("ATLAS", Constants.ATLAS_UI),
    Asset("IMAGE", "images/sr_astral_ui.tex"),
    Asset("ATLAS", Constants.ATLAS_RUNES),
    Asset("IMAGE", "images/inventoryimages/sr_runes.tex"),
}

if ENABLE_RUNES then
    PrefabFiles = { "sr_runes" }
else
    PrefabFiles = {}
end

local function resolved_rune_atlas()
    if type(GLOBAL.resolvefilepath) == "function" then
        local ok, p = pcall(GLOBAL.resolvefilepath, Constants.ATLAS_RUNES)
        if ok and type(p) == "string" and #p > 0 then
            return p
        end
    end
    return Constants.ATLAS_RUNES
end

local function register_rune_strings_and_recipes()
    local STRINGS = GLOBAL.STRINGS
    if STRINGS == nil then
        return
    end
    STRINGS.NAMES = STRINGS.NAMES or {}
    STRINGS.RECIPE_DESC = STRINGS.RECIPE_DESC or {}
    STRINGS.CHARACTERS = STRINGS.CHARACTERS or {}
    STRINGS.CHARACTERS.GENERIC = STRINGS.CHARACTERS.GENERIC or {}
    STRINGS.CHARACTERS.GENERIC.DESCRIBE = STRINGS.CHARACTERS.GENERIC.DESCRIBE or {}

    local defs = {
        { prefab = "sr_flame_rune", key = "rune_item_flame" },
        { prefab = "sr_frost_rune", key = "rune_item_frost" },
        { prefab = "sr_vine_rune", key = "rune_item_vine" },
        { prefab = "sr_rift_rune", key = "rune_item_rift" },
        { prefab = "sr_campfire_astrolabe", key = "astrolabe_item" },
    }
    local atlas_resolved = resolved_rune_atlas()

    for i = 1, #defs do
        local d = defs[i]
        local upper = string.upper(d.prefab)
        STRINGS.NAMES[upper] = Locales.T(ACTIVE_LOCALE, d.key .. "_name")
        STRINGS.RECIPE_DESC[upper] = Locales.T(ACTIVE_LOCALE, d.key .. "_desc")
        STRINGS.CHARACTERS.GENERIC.DESCRIBE[upper] = Locales.T(ACTIVE_LOCALE, d.key .. "_inspect")
        -- DST RegisterInventoryItemAtlas expects image name WITH ".tex".
        if type(RegisterInventoryItemAtlas) == "function" then
            RegisterInventoryItemAtlas(atlas_resolved, d.prefab .. ".tex")
        end
    end

    local Ingredient = GLOBAL.Ingredient
    local TECH = GLOBAL.TECH
    if Ingredient == nil or TECH == nil then
        return
    end

    local recipes = {
        {
            name = "sr_flame_rune",
            image = "sr_flame_rune.tex",
            ingredients = { Ingredient("charcoal", 2), Ingredient("flint", 2) },
            tech = TECH.SCIENCE_ONE,
            filters = { "LIGHT", "WINTER", "CLOTHING" },
        },
        {
            name = "sr_frost_rune",
            image = "sr_frost_rune.tex",
            ingredients = { Ingredient("ice", 2), Ingredient("flint", 2) },
            tech = TECH.SCIENCE_ONE,
            filters = { "SUMMER", "CLOTHING" },
        },
        {
            name = "sr_vine_rune",
            image = "sr_vine_rune.tex",
            ingredients = { Ingredient("cutgrass", 4), Ingredient("twigs", 4) },
            tech = TECH.SCIENCE_ONE,
            filters = { "MAGIC", "CLOTHING" },
        },
        {
            name = "sr_rift_rune",
            image = "sr_rift_rune.tex",
            ingredients = { Ingredient("rocks", 3), Ingredient("nightmarefuel", 1) },
            tech = TECH.SCIENCE_ONE,
            filters = { "ARMOUR", "MAGIC", "CLOTHING" },
        },
        {
            name = "sr_campfire_astrolabe",
            image = "sr_campfire_astrolabe.tex",
            ingredients = { Ingredient("goldnugget", 2), Ingredient("flint", 2), Ingredient("twigs", 2) },
            tech = TECH.SCIENCE_ONE,
            filters = { "TOOLS", "MAGIC" },
        },
    }

    for i = 1, #recipes do
        local r = recipes[i]
        if AddRecipe2 ~= nil then
            AddRecipe2(r.name, r.ingredients, r.tech, {
                atlas = Constants.ATLAS_RUNES,
                image = r.image,
            }, r.filters)
        elseif AddRecipe ~= nil then
            AddRecipe(
                r.name,
                r.ingredients,
                GLOBAL.RECIPETABS and GLOBAL.RECIPETABS.MAGIC or nil,
                r.tech,
                nil, nil, nil, nil, nil,
                Constants.ATLAS_RUNES,
                r.image
            )
        end
    end
end

if ENABLE_RUNES then
    register_rune_strings_and_recipes()

    -- Allow right-clicking sr_campfire_astrolabe directly from inventory without unequipping backpack/armor.
    if type(AddAction) == "function" then
        local act = AddAction("SR_USE_ASTROLABE", Locales.T(ACTIVE_LOCALE, "hud_toggle_label"), function(action)
            local obj = action ~= nil and action.invobject or nil
            if obj ~= nil and type(obj._sr_open_board) == "function" then
                return obj:_sr_open_board(action.doer)
            end
            return false
        end)
        if act ~= nil then
            act.instant = true
            act.priority = 2
        end
        if type(AddComponentAction) == "function" then
            AddComponentAction("INVENTORY", "inventoryitem", function(inst, doer, actions)
                if inst ~= nil and type(inst.HasTag) == "function" and inst:HasTag("sr_astrolabe_usable") then
                    local is_equipped = false
                    if inst.replica ~= nil and inst.replica.equippable ~= nil
                        and type(inst.replica.equippable.IsEquipped) == "function"
                    then
                        local ok_eq, eq = pcall(inst.replica.equippable.IsEquipped, inst.replica.equippable)
                        if ok_eq and eq == true then
                            is_equipped = true
                        end
                    end
                    if not is_equipped and GLOBAL.ACTIONS ~= nil and GLOBAL.ACTIONS.SR_USE_ASTROLABE ~= nil then
                        table.insert(actions, GLOBAL.ACTIONS.SR_USE_ASTROLABE)
                    end
                end
            end)
        end
        if type(AddStategraphActionHandler) == "function" and GLOBAL.ActionHandler ~= nil
            and GLOBAL.ACTIONS ~= nil and GLOBAL.ACTIONS.SR_USE_ASTROLABE ~= nil
        then
            AddStategraphActionHandler("wilson", GLOBAL.ActionHandler(GLOBAL.ACTIONS.SR_USE_ASTROLABE, "doshortaction"))
            AddStategraphActionHandler("wilson_client", GLOBAL.ActionHandler(GLOBAL.ACTIONS.SR_USE_ASTROLABE, "doshortaction"))
        end
    end
end

-- Server-side anti-exploit reward tracking (cooldowns & monotonic milestones persist across disconnect & shards).
local MAX_TRACKED_PLAYERS = 256
local player_last_claim = {}
local player_last_attempt = {}
local player_last_talk = {}
local player_claimed_trials = {}
local player_max_expedition_node = {}
local player_max_endless_wave = {}

local function player_key(player)
    if type(player.userid) == "string" and #player.userid > 0 then
        return player.userid
    end
    return tostring(player)
end

local function safe_now()
    if GLOBAL.GetTime ~= nil then
        local ok, t = pcall(GLOBAL.GetTime)
        if ok and Constants.IsFiniteNumber(t) then
            return t
        end
    end
    return nil
end

local function count_keys(tbl)
    local n = 0
    for _ in pairs(tbl) do
        n = n + 1
    end
    return n
end

local function prune_expired_map(tbl, now, ttl)
    if count_keys(tbl) <= MAX_TRACKED_PLAYERS then
        return
    end
    for k, ts in pairs(tbl) do
        if type(ts) ~= "number" or (now >= ts and (now - ts) >= ttl) then
            tbl[k] = nil
        end
    end
end

local function prune_expired_maps(now)
    if now == nil then
        return
    end
    prune_expired_map(player_last_claim, now, SANITY_COOLDOWN)
    prune_expired_map(player_last_attempt, now, Constants.MIN_RPC_ATTEMPT_INTERVAL)
    prune_expired_map(player_last_talk, now, Constants.TALK_COOLDOWN)
end

local function prune_player_state(player)
    if not Constants.IsObject(player) then
        return
    end
    local key = player_key(player)
    -- Only clear ephemeral talk throttle and expired rate limits; never clear active cooldowns or milestones.
    player_last_talk[key] = nil
    local now = safe_now()
    if now == nil then
        return
    end
    local last_claim = player_last_claim[key]
    if last_claim ~= nil and now >= last_claim and (now - last_claim) >= SANITY_COOLDOWN then
        player_last_claim[key] = nil
    end
    local last_attempt = player_last_attempt[key]
    if last_attempt ~= nil and now >= last_attempt and (now - last_attempt) >= Constants.MIN_RPC_ATTEMPT_INTERVAL then
        player_last_attempt[key] = nil
    end
    prune_expired_maps(now)
end

if type(AddPrefabPostInit) == "function" then
    AddPrefabPostInit("world", function(inst)
        if Constants.IsObject(inst) and inst.ismastersim and type(inst.ListenForEvent) == "function" then
            inst:ListenForEvent("ms_playerleft", function(_, player)
                prune_player_state(player)
            end)
        end
    end)
end

-- Persist monotonic player milestones across Forest<->Caves shard migrations and server restarts.
local function save_player_milestones(player, data)
    if not Constants.IsObject(player) or type(data) ~= "table" then
        return
    end
    local key = player_key(player)
    local trials_list = {}
    local tmap = player_claimed_trials[key]
    if type(tmap) == "table" then
        for tid = Constants.MIN_PUZZLE_ID, Constants.MAX_PUZZLE_ID do
            if tmap[tid] == true then
                table.insert(trials_list, tid)
            end
        end
    end
    local max_exp = player_max_expedition_node[key] or 0
    local max_endless = player_max_endless_wave[key] or 0
    if #trials_list > 0 or max_exp > 0 or max_endless > 0 then
        data.sr_dst_milestones = {
            trials = trials_list,
            max_expedition_node = max_exp,
            max_endless_wave = max_endless,
        }
    end
end

local function load_player_milestones(player, data)
    if not Constants.IsObject(player) or type(data) ~= "table" or type(data.sr_dst_milestones) ~= "table" then
        return
    end
    local key = player_key(player)
    local saved = data.sr_dst_milestones
    if type(saved.trials) == "table" then
        player_claimed_trials[key] = player_claimed_trials[key] or {}
        for i = 1, #saved.trials do
            local tid = saved.trials[i]
            if Constants.IsFiniteInteger(tid) and tid >= Constants.MIN_PUZZLE_ID and tid <= Constants.MAX_PUZZLE_ID then
                player_claimed_trials[key][tid] = true
            end
        end
    end
    if Constants.IsFiniteInteger(saved.max_expedition_node)
        and saved.max_expedition_node >= 1
        and saved.max_expedition_node <= Constants.MAX_EXPEDITION_NODE
    then
        local prev = player_max_expedition_node[key] or 0
        if saved.max_expedition_node > prev then
            player_max_expedition_node[key] = saved.max_expedition_node
        end
    end
    if Constants.IsFiniteInteger(saved.max_endless_wave)
        and saved.max_endless_wave >= 1
        and saved.max_endless_wave <= Constants.MAX_ENDLESS_WAVE_CLAIM
    then
        local prev = player_max_endless_wave[key] or 0
        if saved.max_endless_wave > prev then
            player_max_endless_wave[key] = saved.max_endless_wave
        end
    end
end

if type(AddPlayerPostInit) == "function" then
    AddPlayerPostInit(function(player)
        if not Constants.IsObject(player) then
            return
        end
        if not Constants.IsObject(GLOBAL.TheWorld) or GLOBAL.TheWorld.ismastersim ~= true then
            return
        end
        local prev_save = player.OnSave
        player.OnSave = function(inst, data, ...)
            local refs = nil
            if type(prev_save) == "function" then
                refs = prev_save(inst, data, ...)
            end
            save_player_milestones(inst, data)
            return refs
        end
        local prev_load = player.OnLoad
        player.OnLoad = function(inst, data, ...)
            if type(prev_load) == "function" then
                prev_load(inst, data, ...)
            end
            load_player_milestones(inst, data)
        end
    end)
end

local function say_rate_limited(player, key, msg, now, bypass_cooldown)
    if not Constants.IsObject(player)
        or not Constants.IsObject(player.components)
        or not Constants.IsObject(player.components.talker)
        or type(player.components.talker.Say) ~= "function"
    then
        return
    end
    if not bypass_cooldown then
        local prev = player_last_talk[key]
        if prev ~= nil and (now < prev or (now - prev) < Constants.TALK_COOLDOWN) then
            return
        end
        player_last_talk[key] = now
    end
    player.components.talker:Say(msg)
end

local function is_already_claimed_milestone(key, mode, claim_id)
    if mode == "puzzle" then
        local map = player_claimed_trials[key]
        return map ~= nil and map[claim_id] == true
    elseif mode == "expedition" then
        return claim_id <= (player_max_expedition_node[key] or 0)
    elseif mode == "endless" then
        return claim_id <= (player_max_endless_wave[key] or 0)
    end
    return true
end

local function commit_milestone(key, mode, claim_id)
    if mode == "puzzle" then
        player_claimed_trials[key] = player_claimed_trials[key] or {}
        player_claimed_trials[key][claim_id] = true
    elseif mode == "expedition" then
        player_max_expedition_node[key] = claim_id
    elseif mode == "endless" then
        player_max_endless_wave[key] = claim_id
    end
end

local function grant_milestone_loot(player, mode, claim_id)
    local loot_list = Constants.GetMilestoneLoot(mode, claim_id)
    if loot_list == nil or type(GLOBAL.SpawnPrefab) ~= "function" then
        return 0
    end
    if not Constants.IsObject(player.components)
        or not Constants.IsObject(player.components.inventory)
        or type(player.components.inventory.GiveItem) ~= "function"
    then
        return 0
    end
    local granted = 0
    for i = 1, #loot_list do
        local ok, item = pcall(GLOBAL.SpawnPrefab, loot_list[i])
        if ok and item ~= nil then
            player.components.inventory:GiveItem(item)
            granted = granted + 1
        end
    end
    return granted
end

-- Unconditionally register server ModRPC handler on both client and server.
-- Strictly enforces ascending-cost anti-exploit gate order.
AddModRPCHandler(Constants.MOD_ID, "claim_sanity", function(player, claim_id, mode, move_log, run_seed)
    -- Gate 1: Fail-closed MasterSim + valid, live, non-ghost player with sanity component.
    if not Constants.IsObject(GLOBAL.TheWorld) or GLOBAL.TheWorld.ismastersim ~= true then
        return
    end
    if not Constants.IsObject(player) then
        return
    end
    if type(player.IsValid) == "function" and not player:IsValid() then
        return
    end
    if type(player.HasTag) == "function" and player:HasTag("playerghost") then
        return
    end
    if Constants.IsObject(player.components)
        and Constants.IsObject(player.components.health)
        and type(player.components.health.IsDead) == "function"
        and player.components.health:IsDead()
    then
        return
    end
    if not Constants.IsObject(player.components)
        or not Constants.IsObject(player.components.sanity)
        or type(player.components.sanity.DoDelta) ~= "function"
    then
        return
    end

    -- Gate 2: Finite server clock (fail closed).
    local now = safe_now()
    if now == nil then
        return
    end

    -- Gate 3: O(1) per-player RPC attempt throttle (fail closed on clock rollback) + bounded pruning.
    prune_expired_maps(now)
    local key = player_key(player)
    local prev_attempt = player_last_attempt[key]
    if prev_attempt ~= nil and (now < prev_attempt or (now - prev_attempt) < Constants.MIN_RPC_ATTEMPT_INTERVAL) then
        return
    end
    player_last_attempt[key] = now

    -- Gate 4: Server reward enabled.
    if SANITY_REWARD <= 0 then
        say_rate_limited(player, key, Locales.T(ACTIVE_LOCALE, "status_claim_disabled"), now, false)
        return
    end

    -- Gate 5: Strict primitive payload, move_log length, & run_seed validation BEFORE fire/replay.
    local valid_req = Constants.IsValidClaimRequest(claim_id, mode, SANITY_REWARD, SANITY_COOLDOWN)
    local max_log_len = (mode == "expedition") and Engine.MAX_EXPEDITION_LOG_LEN or Engine.MAX_ACTION_LOG_LEN
    local valid_seed = false
    if mode == "puzzle" then
        valid_seed = (run_seed == nil)
    elseif mode == "expedition" or mode == "endless" then
        valid_seed = Constants.IsFiniteInteger(run_seed) and run_seed >= 1 and run_seed < 2147483647
    end
    if not valid_req
        or type(move_log) ~= "string"
        or #move_log < 1
        or #move_log > max_log_len
        or not valid_seed
    then
        say_rate_limited(player, key, Locales.T(ACTIVE_LOCALE, "status_claim_invalid"), now, false)
        return
    end

    -- Gate 6: O(1) per-player cooldown check (fail closed when now < last).
    local last = player_last_claim[key]
    if last ~= nil and (now < last or (now - last) < SANITY_COOLDOWN) then
        local remaining = (now < last) and SANITY_COOLDOWN or math.ceil(SANITY_COOLDOWN - (now - last))
        say_rate_limited(player, key, Locales.T(ACTIVE_LOCALE, "status_claim_cooldown", remaining), now, false)
        return
    end

    -- Gate 7: O(1) monotonic milestone check (prevents re-farming Trial 1 or same node).
    if is_already_claimed_milestone(key, mode, claim_id) then
        say_rate_limited(player, key, Locales.T(ACTIVE_LOCALE, "status_claim_already"), now, false)
        return
    end

    -- Gate 8: Server-side lit fire proximity verification.
    if not Constants.IsNearLitFire(player, Constants.FIRE_CHECK_RADIUS) then
        say_rate_limited(player, key, Locales.T(ACTIVE_LOCALE, "status_claim_need_fire"), now, false)
        return
    end

    -- Gate 9: Deterministic server-side action-log replay wrapped in pcall (fail closed).
    local ok_rep, verified = pcall(Engine.VerifyCompletion, mode, claim_id, move_log, run_seed)
    if not ok_rep or not verified then
        say_rate_limited(player, key, Locales.T(ACTIVE_LOCALE, "status_claim_unsolved"), now, false)
        return
    end

    -- Gate 10: Atomic commit of cooldown, monotonic milestone, Sanity, modest temperature & milestone gift.
    local grant = math.min(SANITY_REWARD, Constants.MAX_SANITY_REWARD)
    player_last_claim[key] = now
    commit_milestone(key, mode, claim_id)

    player.components.sanity:DoDelta(grant)

    if Constants.IsObject(player.components.temperature)
        and type(player.components.temperature.GetCurrent) == "function"
        and type(player.components.temperature.DoDelta) == "function"
    then
        local ok_t, cur_t = pcall(player.components.temperature.GetCurrent, player.components.temperature)
        if ok_t and Constants.IsFiniteNumber(cur_t) then
            local delta_t = Constants.ComputeTempDelta(cur_t)
            if delta_t ~= 0 then
                player.components.temperature:DoDelta(delta_t)
            end
        end
    end

    local loot_count = grant_milestone_loot(player, mode, claim_id)
    local msg = Locales.T(ACTIVE_LOCALE, "status_claim_granted", grant)
    if loot_count > 0 then
        msg = msg .. " " .. Locales.T(ACTIVE_LOCALE, "status_claim_milestone")
    end
    say_rate_limited(player, key, msg, now, true)
end)

-- Client UI controller (hotkey + collapsible HUD button + portable Astrolabe ClientRPC).
local active_screen = nil

local function is_dedicated_server()
    if Constants.IsObject(GLOBAL.TheNet) and type(GLOBAL.TheNet.IsDedicated) == "function" then
        local ok, ded = pcall(GLOBAL.TheNet.IsDedicated, GLOBAL.TheNet)
        if ok and ded == true then
            return true
        end
    end
    return false
end

local function can_open_from_hud()
    if GLOBAL.ThePlayer == nil or GLOBAL.TheFrontEnd == nil then
        return false
    end
    if type(GLOBAL.TheFrontEnd.GetActiveScreen) == "function" then
        local screen = GLOBAL.TheFrontEnd:GetActiveScreen()
        if screen == nil or screen.name ~= "HUD" then
            return false
        end
    end
    if GLOBAL.ThePlayer.HUD ~= nil and type(GLOBAL.ThePlayer.HUD.HasInputFocus) == "function" then
        if GLOBAL.ThePlayer.HUD:HasInputFocus() then
            return false
        end
    end
    return true
end

local function toggle_board_screen()
    if active_screen ~= nil and active_screen.inst ~= nil
        and type(active_screen.inst.IsValid) == "function"
        and not active_screen.inst:IsValid()
    then
        active_screen = nil
    end
    if active_screen ~= nil and active_screen.is_open then
        if GLOBAL.TheFrontEnd ~= nil and type(GLOBAL.TheFrontEnd.GetActiveScreen) == "function" then
            if GLOBAL.TheFrontEnd:GetActiveScreen() ~= active_screen then
                return
            end
        end
        active_screen:Close()
        active_screen = nil
        return
    end
    if not can_open_from_hud() then
        return
    end
    local SRBoardScreen = GLOBAL.require("screens/sr_board_screen")
    active_screen = SRBoardScreen(GLOBAL.ThePlayer, {
        locale = ACTIVE_LOCALE,
        season = Constants.GetWorldSeason(GLOBAL.TheWorld),
        on_close = function()
            active_screen = nil
        end,
    })
    if GLOBAL.TheFrontEnd ~= nil and type(GLOBAL.TheFrontEnd.PushScreen) == "function" then
        GLOBAL.TheFrontEnd:PushScreen(active_screen)
    end
end

GLOBAL.SR_DST_OpenBoard = toggle_board_screen

-- Unconditionally register ClientModRPC for portable sr_campfire_astrolabe item activation.
if type(AddClientModRPCHandler) == "function" then
    AddClientModRPCHandler(Constants.MOD_ID, "open_board", function()
        toggle_board_screen()
    end)
end

if not is_dedicated_server() then
    if HOTKEY_NAME ~= "" and GLOBAL.TheInput ~= nil and type(GLOBAL.TheInput.AddKeyDownHandler) == "function" then
        local key_code = GLOBAL[HOTKEY_NAME]
        if key_code ~= nil then
            GLOBAL.TheInput:AddKeyDownHandler(key_code, function()
                toggle_board_screen()
            end)
        end
    end

    AddClassPostConstruct("screens/playerhud", function(self)
        local parent = (self.controls ~= nil and self.controls.topright_root) or self.root
        if parent == nil then
            return
        end
        local using_topright = (self.controls ~= nil and self.controls.topright_root == parent)
        local TextButton = GLOBAL.require("widgets/textbutton")
        local btn = parent:AddChild(TextButton())
        btn:SetText(Locales.T(ACTIVE_LOCALE, "hud_toggle_label"))
        if not using_topright then
            if btn.SetHAnchor ~= nil and GLOBAL.ANCHOR_RIGHT ~= nil then
                btn:SetHAnchor(GLOBAL.ANCHOR_RIGHT)
            end
            if btn.SetVAnchor ~= nil and GLOBAL.ANCHOR_TOP ~= nil then
                btn:SetVAnchor(GLOBAL.ANCHOR_TOP)
            end
        end
        if btn.SetPosition ~= nil then
            if using_topright then
                btn:SetPosition(-140, -120)
            else
                btn:SetPosition(-240, -120)
            end
        end
        if btn.SetTooltip ~= nil then
            btn:SetTooltip(Locales.T(ACTIVE_LOCALE, "hud_toggle_tip"))
        end
        btn:SetOnClick(function()
            toggle_board_screen()
        end)
        self.sr_dst_toggle_btn = btn
    end)
end
