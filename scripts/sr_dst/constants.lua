-- Shared constants and validation helpers for Shattered Realms: Campfire Astrolabe (v1.0.0).
-- Pure Lua 5.1 module with lazy lookups for DST runtime globals.

local M = {}

M.MOD_ID = "sr_dst"
M.MOD_VERSION = "1.0.0"

M.ATLAS_UI = "images/sr_astral_ui.xml"
M.ATLAS_RUNES = "images/inventoryimages/sr_runes.xml"

M.URLS = {
    demo = "https://demo.sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about",
    site = "https://sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about",
    hoshivel = "https://hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about",
    repo = "https://github.com/Hoshivel/sr-dst",
}

-- Strict ecosystem host allowlist (string value enforces path prefix).
M.ALLOWED_HOSTS = {
    ["demo.sr.hoshivel.com"] = true,
    ["sr.hoshivel.com"] = true,
    ["hoshivel.com"] = true,
    ["github.com"] = "/Hoshivel/sr-dst",
}

M.FIRE_PREFABS = {
    campfire = true,
    firepit = true,
    coldfire = true,
    coldfirepit = true,
    dragonflyfurnace = true,
    nightlight = true,
}

M.FIRE_CHECK_RADIUS = 12

M.ALLOWED_MODES = {
    puzzle = true,
    expedition = true,
    endless = true,
}

M.SEASONS = {
    autumn = true,
    winter = true,
    spring = true,
    summer = true,
}

M.MIN_PUZZLE_ID = 1
M.MAX_PUZZLE_ID = 8
M.MAX_TRIAL_STARS = 24
M.MIN_EXPEDITION_NODE = 1
M.MAX_EXPEDITION_NODE = 8
M.MAX_ENDLESS_WAVE_CLAIM = 1000

M.DEFAULT_HOTKEY = "KEY_K"
M.DEFAULT_SANITY_REWARD = 15
M.MIN_SANITY_REWARD = 0
M.MAX_SANITY_REWARD = 30
M.DEFAULT_SANITY_COOLDOWN = 120
M.MIN_SANITY_COOLDOWN = 30
M.MAX_SANITY_COOLDOWN = 600
M.MIN_RPC_ATTEMPT_INTERVAL = 1
M.TALK_COOLDOWN = 5

-- Modest temperature stabilization toward comfortable 25C (capped per valid campfire claim).
M.TEMP_TARGET = 25
M.TEMP_MAX_DELTA = 8

M.VALID_HOTKEYS = {
    [""] = true,
    KEY_K = true,
    KEY_J = true,
    KEY_L = true,
    KEY_G = true,
    KEY_H = true,
    KEY_B = true,
    KEY_O = true,
    KEY_P = true,
}

M.RUNE_PREFABS = {
    "sr_flame_rune",
    "sr_frost_rune",
    "sr_vine_rune",
    "sr_rift_rune",
    "sr_campfire_astrolabe",
}
M.CHARM_PREFABS = M.RUNE_PREFABS

-- DST exposes native handles such as TheSim, Transform, and Light as userdata.
local function is_object(value)
    local t = type(value)
    return t == "table" or t == "userdata"
end

M.IsObject = is_object

function M.IsFiniteNumber(value)
    if type(value) ~= "number" then
        return false
    end
    return value == value and value > -math.huge and value < math.huge
end

function M.IsFiniteInteger(value)
    if not M.IsFiniteNumber(value) then
        return false
    end
    return math.floor(value) == value
end

function M.ClampInteger(value, min_val, max_val, fallback)
    if not M.IsFiniteInteger(value) then
        return fallback
    end
    if value < min_val then
        return min_val
    end
    if value > max_val then
        return max_val
    end
    return value
end

function M.NormalizeSeason(season)
    if type(season) == "string" then
        local lower = string.lower(season)
        if M.SEASONS[lower] then
            return lower
        end
    end
    return "autumn"
end

function M.GetWorldSeason(world_override)
    local world = world_override or _G.TheWorld
    if not is_object(world) then
        return "autumn"
    end
    local ok, season = pcall(function()
        if is_object(world.state) then
            return world.state.season
        end
        return nil
    end)
    if ok then
        return M.NormalizeSeason(season)
    end
    return "autumn"
end

function M.ComputeTempDelta(current_temp)
    if not M.IsFiniteNumber(current_temp) then
        return 0
    end
    local diff = M.TEMP_TARGET - current_temp
    if math.abs(diff) < 1 then
        return 0
    end
    if diff > M.TEMP_MAX_DELTA then
        return M.TEMP_MAX_DELTA
    end
    if diff < -M.TEMP_MAX_DELTA then
        return -M.TEMP_MAX_DELTA
    end
    return math.floor(diff + 0.5)
end

function M.GetMilestoneLoot(mode, claim_id)
    if mode == "puzzle" then
        if claim_id >= 1 and claim_id <= 4 then
            return { "goldnugget" }
        elseif claim_id >= 5 and claim_id <= M.MAX_PUZZLE_ID then
            return { "nightmarefuel" }
        end
    elseif mode == "expedition" then
        if claim_id == M.MAX_EXPEDITION_NODE then
            return { "nightmarefuel", "goldnugget" }
        elseif claim_id == 5 or claim_id == 7 then
            return { "goldnugget" }
        end
    end
    return nil
end

function M.IsValidClaimRequest(claim_id, mode, sanity_reward_cap, cooldown_sec)
    if type(mode) ~= "string" or not M.ALLOWED_MODES[mode] then
        return false, "invalid_mode"
    end
    if not M.IsFiniteInteger(claim_id) then
        return false, "invalid_id"
    end
    if mode == "puzzle" then
        if claim_id < M.MIN_PUZZLE_ID or claim_id > M.MAX_PUZZLE_ID then
            return false, "invalid_id"
        end
    elseif mode == "expedition" then
        if claim_id < M.MIN_EXPEDITION_NODE or claim_id > M.MAX_EXPEDITION_NODE then
            return false, "invalid_id"
        end
    else
        if claim_id < 1 or claim_id > M.MAX_ENDLESS_WAVE_CLAIM then
            return false, "invalid_id"
        end
    end
    if sanity_reward_cap ~= nil then
        if not M.IsFiniteInteger(sanity_reward_cap) or sanity_reward_cap <= 0 then
            return false, "reward_disabled"
        end
    end
    if cooldown_sec ~= nil then
        if not M.IsFiniteInteger(cooldown_sec) or cooldown_sec < M.MIN_SANITY_COOLDOWN then
            return false, "invalid_cooldown"
        end
    end
    return true, "ok"
end

local function is_light_enabled(ent)
    if not is_object(ent.Light) or type(ent.Light.IsEnabled) ~= "function" then
        return nil
    end
    local ok, enabled = pcall(ent.Light.IsEnabled, ent.Light)
    if not ok then
        return false
    end
    return enabled == true
end

function M.IsLitFireEntity(ent)
    if not is_object(ent) then
        return false
    end
    if not M.FIRE_PREFABS[ent.prefab] then
        return false
    end
    if type(ent.IsValid) == "function" then
        local ok, valid = pcall(ent.IsValid, ent)
        if not ok or not valid then
            return false
        end
    end
    if type(ent.HasTag) == "function" then
        local ok, inlimbo = pcall(ent.HasTag, ent, "INLIMBO")
        if not ok or inlimbo then
            return false
        end
    end

    local has_state_check = false
    if is_object(ent.components) then
        local fueled = ent.components.fueled
        if is_object(fueled) and type(fueled.IsEmpty) == "function" then
            has_state_check = true
            local ok, empty = pcall(fueled.IsEmpty, fueled)
            if not ok or empty then
                return false
            end
        end

        local burnable = ent.components.burnable
        if is_object(burnable) and type(burnable.IsBurning) == "function" then
            has_state_check = true
            local ok, burning = pcall(burnable.IsBurning, burnable)
            if not ok or not burning then
                return false
            end
        end
    end

    if ent.prefab == "dragonflyfurnace" then
        local light_state = is_light_enabled(ent)
        if light_state ~= nil then
            return light_state
        end
        return false
    end

    if has_state_check then
        return true
    end

    local light_state = is_light_enabled(ent)
    if light_state == true then
        return true
    end

    if type(ent.HasTag) == "function" then
        local ok, has_fire = pcall(ent.HasTag, ent, "fire")
        if ok and has_fire then
            return true
        end
    end

    return false
end

function M.IsNearLitFire(player, radius, sim_override, find_entity_override)
    if not is_object(player) then
        return false
    end
    local r = radius or M.FIRE_CHECK_RADIUS
    if type(r) ~= "number" or r <= 0 then
        r = M.FIRE_CHECK_RADIUS
    end

    local sim = sim_override or _G.TheSim
    if is_object(sim) and type(sim.FindEntities) == "function"
        and is_object(player.Transform)
        and type(player.Transform.GetWorldPosition) == "function"
    then
        local pos_ok, x, y, z = pcall(player.Transform.GetWorldPosition, player.Transform)
        if pos_ok and type(x) == "number" and type(y) == "number" and type(z) == "number" then
            local ok, ents = pcall(sim.FindEntities, sim, x, y, z, r, nil, { "INLIMBO" })
            if ok and type(ents) == "table" then
                for i = 1, #ents do
                    if M.IsLitFireEntity(ents[i]) then
                        return true
                    end
                end
                return false
            end
        end
    end

    local find_fn = find_entity_override or _G.FindEntity
    if type(find_fn) == "function" then
        local ok, found = pcall(find_fn, player, r, M.IsLitFireEntity, nil, { "INLIMBO" })
        if ok and found ~= nil then
            return M.IsLitFireEntity(found)
        end
    end

    return false
end

function M.IsAllowlistedURL(url)
    if type(url) ~= "string" then
        return false
    end
    if string.sub(url, 1, 8) ~= "https://" then
        return false
    end
    if string.find(url, "[%s%c\\]") ~= nil then
        return false
    end
    local rest = string.sub(url, 9)
    local authority, path_and_query = string.match(rest, "^([^/%?#]+)(.*)$")
    if authority == nil or #authority == 0 then
        return false
    end
    -- Reject userinfo (@) or explicit port tricks.
    if string.find(authority, "[@:]") ~= nil then
        return false
    end
    local host = string.lower(authority)
    local rule = M.ALLOWED_HOSTS[host]
    if rule == nil then
        return false
    end
    if type(rule) == "string" then
        local path_only = string.match(path_and_query or "", "^([^%?#]*)") or ""
        if path_only ~= rule and string.sub(path_only, 1, #rule + 1) ~= (rule .. "/") then
            return false
        end
    end
    return true
end

function M.SafeOpenURL(url, opener_override)
    if not M.IsAllowlistedURL(url) then
        return false, url
    end
    local opener = opener_override or _G.VisitURL
    if type(opener) == "function" then
        local ok = pcall(opener, url)
        return ok == true, url
    end
    return false, url
end

return M
