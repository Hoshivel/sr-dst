-- Shared constants and validation helpers for Shattered Realms: Campfire Astrolabe.
-- Pure Lua 5.1 module with lazy lookups for DST runtime globals.

local M = {}

M.MOD_ID = "sr_dst"
M.MOD_VERSION = "0.1.0"

M.URLS = {
    demo = "https://demo.sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about",
    site = "https://sr.hoshivel.com/?utm_source=sr_dst&utm_medium=mod_about",
    repo = "https://github.com/Hoshivel/sr-dst",
    ecosystem_mc = "https://github.com/Hoshivel/sr-mc",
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
    endless = true,
}

M.MIN_PUZZLE_ID = 1
M.MAX_PUZZLE_ID = 6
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

M.CHARM_PREFABS = {
    "sr_flame_charm",
    "sr_frost_charm",
    "sr_wall_charm",
    "sr_vine_charm",
}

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

function M.IsValidClaimRequest(puzzle_id, mode, sanity_reward_cap, cooldown_sec)
    if type(mode) ~= "string" or not M.ALLOWED_MODES[mode] then
        return false, "invalid_mode"
    end
    if not M.IsFiniteInteger(puzzle_id) then
        return false, "invalid_id"
    end
    if mode == "puzzle" then
        if puzzle_id < M.MIN_PUZZLE_ID or puzzle_id > M.MAX_PUZZLE_ID then
            return false, "invalid_id"
        end
    else
        if puzzle_id < 1 or puzzle_id > M.MAX_ENDLESS_WAVE_CLAIM then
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
        if ok and inlimbo then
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
        return true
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

function M.SafeOpenURL(url, opener_override)
    if type(url) ~= "string" then
        return false, nil
    end
    -- Restrict strictly to https:// with a non-empty host and no whitespace/control chars.
    if string.sub(url, 1, 8) ~= "https://" then
        return false, url
    end
    if string.find(url, "[%s%c]") ~= nil then
        return false, url
    end
    local rest = string.sub(url, 9)
    local host = string.match(rest, "^([^/%?#:]+)")
    if host == nil or #host == 0 then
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
