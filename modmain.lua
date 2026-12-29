-- Mod entrypoint for Shattered Realms: Campfire Astrolabe (v0.1.0).
-- Strictly uses GLOBAL namespace access inside the DST mod sandbox.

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

-- Do not register uncompiled modicon.tex/modicon.xml in runtime Assets to avoid missing-asset errors.
-- modinfo.lua still declares icon_atlas/icon for mod-list & Workshop display once compiled via ktech.
Assets = {}

if ENABLE_RUNES then
    PrefabFiles = { "sr_runes" }
else
    PrefabFiles = {}
end

local function recipe_atlas_for(image_name)
    if GLOBAL.GetInventoryItemAtlas ~= nil then
        local ok, atlas = pcall(GLOBAL.GetInventoryItemAtlas, image_name)
        if ok and type(atlas) == "string" and #atlas > 0 then
            return atlas
        end
    end
    return "images/inventoryimages.xml"
end

local function register_charm_strings_and_recipes()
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
        { prefab = "sr_flame_charm", key = "flame" },
        { prefab = "sr_frost_charm", key = "frost" },
        { prefab = "sr_wall_charm", key = "wall" },
        { prefab = "sr_vine_charm", key = "vine" },
    }
    for i = 1, #defs do
        local d = defs[i]
        local upper = string.upper(d.prefab)
        STRINGS.NAMES[upper] = Locales.T(ACTIVE_LOCALE, "charm_" .. d.key .. "_name")
        STRINGS.RECIPE_DESC[upper] = Locales.T(ACTIVE_LOCALE, "charm_" .. d.key .. "_desc")
        STRINGS.CHARACTERS.GENERIC.DESCRIBE[upper] = Locales.T(ACTIVE_LOCALE, "charm_" .. d.key .. "_inspect")
    end

    local Ingredient = GLOBAL.Ingredient
    local TECH = GLOBAL.TECH
    if Ingredient == nil or TECH == nil then
        return
    end

    local recipes = {
        {
            name = "sr_flame_charm",
            image = "amulet.tex",
            ingredients = { Ingredient("charcoal", 2), Ingredient("flint", 2) },
            tech = TECH.SCIENCE_ONE,
            filters = { "LIGHT", "WINTER", "CLOTHING" },
        },
        {
            name = "sr_frost_charm",
            image = "blueamulet.tex",
            ingredients = { Ingredient("ice", 2), Ingredient("flint", 2) },
            tech = TECH.SCIENCE_ONE,
            filters = { "SUMMER", "CLOTHING" },
        },
        {
            name = "sr_wall_charm",
            image = "purpleamulet.tex",
            ingredients = { Ingredient("rocks", 3), Ingredient("flint", 2) },
            tech = TECH.SCIENCE_ONE,
            filters = { "ARMOUR", "CLOTHING" },
        },
        {
            name = "sr_vine_charm",
            image = "greenamulet.tex",
            ingredients = { Ingredient("cutgrass", 4), Ingredient("twigs", 4) },
            tech = TECH.SCIENCE_ONE,
            filters = { "MAGIC", "CLOTHING" },
        },
    }

    for i = 1, #recipes do
        local r = recipes[i]
        local atlas = recipe_atlas_for(r.image)
        if AddRecipe2 ~= nil then
            AddRecipe2(r.name, r.ingredients, r.tech, {
                atlas = atlas,
                image = r.image,
            }, r.filters)
        elseif AddRecipe ~= nil then
            AddRecipe(
                r.name,
                r.ingredients,
                GLOBAL.RECIPETABS and GLOBAL.RECIPETABS.MAGIC or nil,
                r.tech,
                nil, nil, nil, nil, nil,
                atlas,
                r.image
            )
        end
    end
end

if ENABLE_RUNES then
    register_charm_strings_and_recipes()
end

-- Server-side anti-exploit Sanity claim tracking.
local player_last_claim = {}
local player_last_attempt = {}
local player_last_talk = {}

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

local function prune_player_state(player)
    if not Constants.IsObject(player) then
        return
    end
    local key = player_key(player)
    -- Always drop ephemeral talk throttle; never drop active cooldowns on disconnect.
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
        if prev ~= nil and now >= prev and (now - prev) < Constants.TALK_COOLDOWN then
            return
        end
        player_last_talk[key] = now
    end
    player.components.talker:Say(msg)
end

AddModRPCHandler(Constants.MOD_ID, "claim_sanity", function(player, puzzle_id, mode, move_log, run_seed)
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

    local now = safe_now()
    if now == nil then
        -- Fail closed if the server clock is unavailable or non-finite.
        return
    end

    local key = player_key(player)
    local prev_attempt = player_last_attempt[key]
    if prev_attempt ~= nil and now >= prev_attempt and (now - prev_attempt) < Constants.MIN_RPC_ATTEMPT_INTERVAL then
        return
    end
    player_last_attempt[key] = now

    if SANITY_REWARD <= 0 then
        say_rate_limited(player, key, Locales.T(ACTIVE_LOCALE, "status_claim_disabled"), now, false)
        return
    end

    local valid_req = Constants.IsValidClaimRequest(puzzle_id, mode, SANITY_REWARD, SANITY_COOLDOWN)
    if not valid_req then
        say_rate_limited(player, key, Locales.T(ACTIVE_LOCALE, "status_claim_invalid"), now, false)
        return
    end

    -- Deterministically replay and verify completion server-side before checking cooldown or granting Sanity.
    local verified = Engine.VerifyCompletion(mode, puzzle_id, move_log, run_seed)
    if not verified then
        say_rate_limited(player, key, Locales.T(ACTIVE_LOCALE, "status_claim_unsolved"), now, false)
        return
    end

    if not Constants.IsNearLitFire(player, Constants.FIRE_CHECK_RADIUS) then
        say_rate_limited(player, key, Locales.T(ACTIVE_LOCALE, "status_claim_need_fire"), now, false)
        return
    end

    local last = player_last_claim[key]
    if last ~= nil and now >= last and (now - last) < SANITY_COOLDOWN then
        local remaining = math.ceil(SANITY_COOLDOWN - (now - last))
        say_rate_limited(player, key, Locales.T(ACTIVE_LOCALE, "status_claim_cooldown", remaining), now, false)
        return
    end

    if not Constants.IsObject(player.components)
        or not Constants.IsObject(player.components.sanity)
        or type(player.components.sanity.DoDelta) ~= "function"
    then
        return
    end

    local grant = math.min(SANITY_REWARD, Constants.MAX_SANITY_REWARD)
    player_last_claim[key] = now
    player.components.sanity:DoDelta(grant)
    say_rate_limited(player, key, Locales.T(ACTIVE_LOCALE, "status_claim_granted", grant), now, true)
end)

-- Client UI controller (hotkey + collapsible HUD button).
local active_screen = nil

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
    if active_screen ~= nil and active_screen.is_open then
        -- Only close when SRBoardScreen is the topmost active screen (never pop under PauseScreen/chat).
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
        on_close = function()
            active_screen = nil
        end,
    })
    if GLOBAL.TheFrontEnd ~= nil and type(GLOBAL.TheFrontEnd.PushScreen) == "function" then
        GLOBAL.TheFrontEnd:PushScreen(active_screen)
    end
end

GLOBAL.SR_DST_OpenBoard = toggle_board_screen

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
