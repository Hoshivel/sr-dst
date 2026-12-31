-- Pure Lua 5.1 deterministic tactical & elemental chain engine for sr-dst v1.0.0.
-- Zero DST global dependencies; safe to run standalone under lua5.1.
-- Supports:
--   Mode 1 ("expedition"): 5-Hero Tactical Roguelike across an 8-node Constant Constellation
--                          with elevation (+25%), 18 cards, 10 relics, Ultimates, & 4 DST Seasons.
--   Mode 2 ("puzzle"):     8 Par-scored Elemental Alchemy Trials (24 stars total).
--   Legacy ("endless"):    Endless Waves with Relic Draft.

local Data = require("sr_dst/expedition_data")

local M = {}

M.BOARD_SIZE = 6
M.WILDFIRE_CHAIN_LIMIT = 12
M.MAX_ACTION_LOG_LEN = 1024
M.MAX_ACTION_LOG_TOKENS = 64
M.MAX_EXPEDITION_LOG_LEN = 4096
M.MAX_EXPEDITION_LOG_TOKENS = 256
M.MAX_ENDLESS_WAVE_CLAIM = 1000

M.RUNES = { "flame", "frost", "wall", "vine", "rift" }

M.REACTIONS = {
    "wildfire_spread",
    "vine_detonation",
    "frost_shatter",
    "steam_cloud",
    "rift_chasm_kill",
    "rift_wall_slam",
}

local DIR_DELTAS = {
    N = { dr = -1, dc = 0, norm = "N" },
    S = { dr = 1, dc = 0, norm = "S" },
    E = { dr = 0, dc = 1, norm = "E" },
    W = { dr = 0, dc = -1, norm = "W" },
    up = { dr = -1, dc = 0, norm = "N" },
    down = { dr = 1, dc = 0, norm = "S" },
    right = { dr = 0, dc = 1, norm = "E" },
    left = { dr = 0, dc = -1, norm = "W" },
}

local ORTHO_DIRS = {
    { -1, 0 },
    { 1, 0 },
    { 0, -1 },
    { 0, 1 },
}

local RUNE_CATALOG = {
    { id = "flame", name_key = "rune_flame", desc_key = "rune_flame_desc", sprite = "rune_flame.tex", directional = false },
    { id = "frost", name_key = "rune_frost", desc_key = "rune_frost_desc", sprite = "rune_frost.tex", directional = false },
    { id = "wall", name_key = "rune_wall", desc_key = "rune_wall_desc", sprite = "rune_wall.tex", directional = false },
    { id = "vine", name_key = "rune_vine", desc_key = "rune_vine_desc", sprite = "rune_vine.tex", directional = false },
    { id = "rift", name_key = "rune_rift", desc_key = "rune_rift_desc", sprite = "rune_rift.tex", directional = true },
}

local REACTION_CATALOG = {
    { id = "wildfire_spread", name_key = "reaction_wildfire_spread", desc_key = "reaction_wildfire_spread_desc" },
    { id = "vine_detonation", name_key = "reaction_vine_detonation", desc_key = "reaction_vine_detonation_desc" },
    { id = "frost_shatter", name_key = "reaction_frost_shatter", desc_key = "reaction_frost_shatter_desc" },
    { id = "steam_cloud", name_key = "reaction_steam_cloud", desc_key = "reaction_steam_cloud_desc" },
    { id = "rift_chasm_kill", name_key = "reaction_rift_chasm_kill", desc_key = "reaction_rift_chasm_kill_desc" },
    { id = "rift_wall_slam", name_key = "reaction_rift_wall_slam", desc_key = "reaction_rift_wall_slam_desc" },
}

local ENEMY_KINDS = { "shade", "frostling", "briar_husk", "ember_warden", "hound_wraith", "clockwork_rook" }

-- Park-Miller LCG safe within IEEE-754 double precision.
local RNG_MOD = 2147483647
local RNG_MUL = 16807

local function is_finite_int(value)
    if type(value) ~= "number" then
        return false
    end
    if value ~= value or value <= -math.huge or value >= math.huge then
        return false
    end
    return math.floor(value) == value
end

local function normalize_seed(seed)
    local s = tonumber(seed) or 1
    if s ~= s or s <= -math.huge or s >= math.huge then
        return 1337
    end
    s = math.floor(math.abs(s)) % RNG_MOD
    if s == 0 then
        s = 1337
    end
    return s
end

local function next_rand(state)
    state.rng_seed = (state.rng_seed * RNG_MUL) % RNG_MOD
    return state.rng_seed / RNG_MOD
end

local function rand_int(state, min_val, max_val)
    local span = max_val - min_val + 1
    return min_val + math.floor(next_rand(state) * span)
end

local function deep_copy(value)
    if type(value) ~= "table" then
        return value
    end
    local copy = {}
    for k, v in pairs(value) do
        copy[deep_copy(k)] = deep_copy(v)
    end
    return copy
end

function M.InBounds(r, c)
    return is_finite_int(r) and is_finite_int(c)
        and r >= 1 and r <= M.BOARD_SIZE
        and c >= 1 and c <= M.BOARD_SIZE
end

local function normalize_dir(dir)
    if type(dir) ~= "string" then
        return nil
    end
    local spec = DIR_DELTAS[dir]
    if spec == nil then
        spec = DIR_DELTAS[string.upper(dir)]
    end
    if spec == nil then
        spec = DIR_DELTAS[string.lower(dir)]
    end
    return spec
end

local function normalize_season(season)
    if type(season) == "string" then
        local lower = string.lower(season)
        if Data.SEASONS[lower] ~= nil then
            return lower
        end
    end
    return "autumn"
end

local function tile_elevation(tile_type)
    if tile_type == "stone" then
        return 1
    end
    return 0
end

local function is_open_ground(tile_type)
    return tile_type == "grass" or tile_type == "empty" or tile_type == "steam"
end

local function is_passable_tile(tile_type)
    return tile_type ~= "wall" and tile_type ~= "chasm"
end

local function make_empty_grid(default_type)
    local ttype = default_type or "grass"
    local grid = {}
    for r = 1, M.BOARD_SIZE do
        grid[r] = {}
        for c = 1, M.BOARD_SIZE do
            grid[r][c] = { type = ttype, burning = false, elevation = tile_elevation(ttype) }
        end
    end
    return grid
end

local function set_tile(state, r, c, tile_type, burning)
    state.grid[r][c] = {
        type = tile_type,
        burning = burning == true,
        elevation = tile_elevation(tile_type),
    }
end

local function new_enemy(id, kind, r, c, hp, is_boss)
    local tpl = Data.ENEMY_TEMPLATES[kind] or Data.ENEMY_TEMPLATES.shade
    local final_hp = hp or tpl.hp
    return {
        id = id,
        name = "enemy_" .. kind,
        kind = kind,
        sprite = tpl.sprite or ("enemy_" .. kind .. ".tex"),
        row = r,
        col = c,
        hp = final_hp,
        max_hp = final_hp,
        atk = tpl.atk or 2,
        move = tpl.move or 1,
        range = tpl.range or 1,
        applies = tpl.applies,
        is_boss = is_boss == true or tpl.is_boss == true,
        shield = 0,
        frost = 0,
        frozen = 0,
        stunned = 0,
        burning = 0,
        poison = 0,
        root = 0,
        vulnerable = 0,
        blinded = 0,
    }
end

local function new_hero(hero_id, r, c)
    local def = Data.HEROES[hero_id]
    return {
        id = def.id,
        name_key = def.name_key,
        sprite = def.sprite,
        element = def.element,
        row = r,
        col = c,
        hp = def.max_hp,
        max_hp = def.max_hp,
        atk = def.atk,
        move = def.move,
        range = def.range,
        moves_left = 1,
        shield = 0,
        ult = 0,
        burning = 0,
        frost = 0,
        frozen = 0,
        poison = 0,
        root = 0,
        vulnerable = 0,
        phoenix_ready = def.phoenix == true,
    }
end

local function find_enemy_at(state, r, c)
    for i = 1, #state.enemies do
        local e = state.enemies[i]
        if e.hp > 0 and e.row == r and e.col == c then
            return e, i
        end
    end
    return nil, nil
end

local function find_hero_at(state, r, c)
    if state.heroes == nil then
        return nil, nil
    end
    for i = 1, #state.heroes do
        local h = state.heroes[i]
        if h.hp > 0 and h.row == r and h.col == c then
            return h, i
        end
    end
    return nil, nil
end

local function find_hero_by_id(state, hero_id)
    if state.heroes == nil then
        return nil, nil
    end
    for i = 1, #state.heroes do
        if state.heroes[i].id == hero_id then
            return state.heroes[i], i
        end
    end
    return nil, nil
end

local function count_alive_enemies(state)
    local n = 0
    for i = 1, #state.enemies do
        if state.enemies[i].hp > 0 then
            n = n + 1
        end
    end
    return n
end

local function count_alive_heroes(state)
    if state.heroes == nil then
        return 0
    end
    local n = 0
    for i = 1, #state.heroes do
        if state.heroes[i].hp > 0 then
            n = n + 1
        end
    end
    return n
end

local function cell_key(r, c)
    return r * 10 + c
end

local function manhattan(r1, c1, r2, c2)
    return math.abs(r1 - r2) + math.abs(c1 - c2)
end

local function is_adjacent_or_same(r1, c1, r2, c2)
    return manhattan(r1, c1, r2, c2) <= 1
end

local function has_relic(state, relic_id)
    if state.relics == nil then
        return false
    end
    for i = 1, #state.relics do
        if state.relics[i] == relic_id then
            return true
        end
    end
    return false
end

local function record_reaction(state, turn_reactions, seen_map, reaction_id, score_value)
    local bonus = 0
    if state.bonuses and state.bonuses.score_bonus and state.bonuses.score_bonus > 0 then
        bonus = state.bonuses.score_bonus
    end
    local season_def = Data.SEASONS[state.season or "autumn"] or Data.SEASONS.autumn
    local mult = (state.mode == "expedition") and (season_def.score_mult or 1.0) or 1.0
    state.score = state.score + math.floor((score_value + bonus) * mult + 0.5)
    if not seen_map[reaction_id] then
        seen_map[reaction_id] = true
        table.insert(turn_reactions, reaction_id)
        table.insert(state.reactions_triggered, reaction_id)
    end
end

local function add_ult(hero, amount)
    if hero == nil or hero.hp <= 0 or amount <= 0 then
        return
    end
    hero.ult = math.min(100, (hero.ult or 0) + amount)
end

local function deal_damage(unit, dmg, bypass_shield)
    if unit == nil or unit.hp <= 0 or dmg <= 0 then
        return 0
    end
    local actual = dmg
    if (unit.vulnerable or 0) > 0 then
        actual = math.max(actual + 1, math.ceil(actual * 1.35))
    end
    if not bypass_shield and (unit.shield or 0) > 0 then
        if unit.shield >= actual then
            unit.shield = unit.shield - actual
            return 0
        else
            actual = actual - unit.shield
            unit.shield = 0
        end
    end
    unit.hp = unit.hp - actual
    if unit.hp < 0 then
        unit.hp = 0
    end
    return actual
end

local function add_frost_stacks(state, enemy, stacks, touched_status)
    if enemy == nil or enemy.hp <= 0 or stacks <= 0 then
        return false
    end
    local season_def = Data.SEASONS[state.season or "autumn"] or Data.SEASONS.autumn
    local bonus = (state.mode == "expedition") and (season_def.frost_bonus or 0) or 0
    enemy.frost = (enemy.frost or 0) + stacks + bonus
    enemy.burning = 0
    if touched_status ~= nil then
        touched_status[enemy.id] = true
    end
    if enemy.frost >= 3 then
        enemy.frost = 0
        enemy.frozen = math.max(enemy.frozen or 0, 2)
        return true
    end
    return false
end

local function add_burn_stacks(state, enemy, stacks, touched_status)
    if enemy == nil or enemy.hp <= 0 or stacks <= 0 then
        return
    end
    local season_def = Data.SEASONS[state.season or "autumn"] or Data.SEASONS.autumn
    local bonus = (state.mode == "expedition") and (season_def.burn_bonus or 0) or 0
    enemy.burning = math.max(enemy.burning or 0, stacks + bonus)
    if touched_status ~= nil then
        touched_status[enemy.id] = true
    end
end

local function maybe_shatter(state, enemy, turn_reactions, seen_map, touched_status, base_bonus)
    if enemy == nil or enemy.hp <= 0 or (enemy.frozen or 0) <= 0 then
        return false
    end
    local shatter_dmg = (base_bonus or 0) + 2 + (state.bonuses.shatter_bonus or 0)
    deal_damage(enemy, shatter_dmg, false)
    enemy.frozen = 0
    enemy.frost = 0
    enemy.stunned = math.max(enemy.stunned or 0, 1)
    if touched_status ~= nil then
        touched_status[enemy.id] = true
    end
    record_reaction(state, turn_reactions, seen_map, "frost_shatter", 180)
    return true
end

local function apply_steam_cloud(state, r, c, turn_reactions, seen_map, touched_status)
    set_tile(state, r, c, "steam", false)
    record_reaction(state, turn_reactions, seen_map, "steam_cloud", 120)
    local season_def = Data.SEASONS[state.season or "autumn"] or Data.SEASONS.autumn
    local steam_dmg = (state.mode == "expedition" and season_def.vine_boost) and 2 or 1
    for i = 1, #state.enemies do
        local e = state.enemies[i]
        if e.hp > 0 and is_adjacent_or_same(r, c, e.row, e.col) then
            deal_damage(e, steam_dmg, false)
            e.blinded = math.max(e.blinded or 0, 2)
            if touched_status ~= nil then
                touched_status[e.id] = true
            end
        end
    end
end

local function trigger_vine_chain(state, start_r, start_c, turn_reactions, seen_map, touched_status)
    local start_tile = state.grid[start_r][start_c]
    if start_tile == nil or start_tile.type ~= "vine" then
        return 0
    end

    local queue = { { start_r, start_c } }
    local visited = { [cell_key(start_r, start_c)] = true }
    local chain = {}

    local head = 1
    while head <= #queue and #chain < M.WILDFIRE_CHAIN_LIMIT do
        local node = queue[head]
        head = head + 1
        local cr, cc = node[1], node[2]
        local tile = state.grid[cr][cc]
        if tile ~= nil and tile.type == "vine" then
            tile.burning = true
            table.insert(chain, { cr, cc })
            for d = 1, #ORTHO_DIRS do
                local nr = cr + ORTHO_DIRS[d][1]
                local nc = cc + ORTHO_DIRS[d][2]
                local k = cell_key(nr, nc)
                if M.InBounds(nr, nc) and not visited[k] and state.grid[nr][nc].type == "vine" then
                    visited[k] = true
                    table.insert(queue, { nr, nc })
                end
            end
        end
    end

    if #chain >= 2 then
        record_reaction(state, turn_reactions, seen_map, "wildfire_spread", 100)
    end

    if #chain >= 1 then
        local season_def = Data.SEASONS[state.season or "autumn"] or Data.SEASONS.autumn
        local summer_dmg = (state.mode == "expedition") and (season_def.burn_bonus or 0) or 0
        local det_dmg = 2 + (state.bonuses.flame_bonus or 0) + summer_dmg
        record_reaction(state, turn_reactions, seen_map, "vine_detonation", 140)
        for i = 1, #chain do
            local vr, vc = chain[i][1], chain[i][2]
            for j = 1, #state.enemies do
                local e = state.enemies[j]
                if e.hp > 0 and is_adjacent_or_same(vr, vc, e.row, e.col) then
                    deal_damage(e, det_dmg, false)
                    add_burn_stacks(state, e, 2, touched_status)
                end
            end
            set_tile(state, vr, vc, "grass", false)
        end
    end

    return #chain
end

local function make_base_state(mode, seed, season, record_undo)
    local norm_seed = normalize_seed(seed)
    return {
        mode = mode,
        phase = "playing", -- "playing" | "constellation" | "battle" | "event" | "relic_draft"
        status = "playing", -- "playing" | "won" | "lost"
        season = normalize_season(season),
        record_undo = (record_undo ~= false),
        puzzle_id = nil,
        wave = 1,
        waves_cleared = 0,
        turn = 1,
        ap = 3,
        max_ap = 3,
        score = 0,
        moves_used = 0,
        par_moves = 0,
        max_moves = 6,
        initial_seed = norm_seed,
        rng_seed = norm_seed,
        grid = make_empty_grid("grass"),
        heroes = {},
        squad_ids = {},
        enemies = {},
        deck = {},
        draw_pile = {},
        hand = {},
        discard_pile = {},
        current_node = 0,
        nodes_cleared = 0,
        constellation = {},
        event_choices = {},
        inventory = {
            flame = 0,
            frost = 0,
            wall = 0,
            vine = 0,
            rift = 0,
        },
        bonuses = {
            flame_bonus = 0,
            shatter_bonus = 0,
            slam_bonus = 0,
            extra_vine = 0,
            extra_rift = 0,
            extra_moves = 0,
            score_bonus = 0,
        },
        relics = {},
        relic_choices = {},
        reactions_triggered = {},
        last_turn_reactions = {},
        turn_log = {},
        action_log = {},
        undo_stack = {},
    }
end

local function copy_state_for_undo(state)
    return {
        mode = state.mode,
        phase = state.phase,
        status = state.status,
        season = state.season,
        puzzle_id = state.puzzle_id,
        wave = state.wave,
        waves_cleared = state.waves_cleared,
        turn = state.turn,
        ap = state.ap,
        max_ap = state.max_ap,
        score = state.score,
        moves_used = state.moves_used,
        par_moves = state.par_moves,
        max_moves = state.max_moves,
        initial_seed = state.initial_seed,
        rng_seed = state.rng_seed,
        grid = deep_copy(state.grid),
        heroes = deep_copy(state.heroes),
        squad_ids = deep_copy(state.squad_ids),
        enemies = deep_copy(state.enemies),
        deck = deep_copy(state.deck),
        draw_pile = deep_copy(state.draw_pile),
        hand = deep_copy(state.hand),
        discard_pile = deep_copy(state.discard_pile),
        current_node = state.current_node,
        nodes_cleared = state.nodes_cleared,
        constellation = deep_copy(state.constellation),
        event_choices = deep_copy(state.event_choices),
        inventory = deep_copy(state.inventory),
        bonuses = deep_copy(state.bonuses),
        relics = deep_copy(state.relics),
        relic_choices = deep_copy(state.relic_choices),
        reactions_triggered = deep_copy(state.reactions_triggered),
        last_turn_reactions = deep_copy(state.last_turn_reactions),
        turn_log = deep_copy(state.turn_log),
        action_log = deep_copy(state.action_log),
    }
end

local function push_undo(state)
    if state.record_undo then
        table.insert(state.undo_stack, copy_state_for_undo(state))
    end
end

function M.CopyState(state)
    local copy = copy_state_for_undo(state)
    copy.record_undo = state.record_undo
    copy.undo_stack = deep_copy(state.undo_stack)
    return copy
end

-- ---------------------------------------------------------------------------
-- Catalog Getters
-- ---------------------------------------------------------------------------

function M.GetPuzzles()
    return deep_copy(Data.PUZZLES)
end

function M.GetAvailableRelics()
    return deep_copy(Data.RELICS)
end

function M.GetRunesCatalog()
    return deep_copy(RUNE_CATALOG)
end

function M.GetReactionsCatalog()
    return deep_copy(REACTION_CATALOG)
end

function M.GetHeroesCatalog()
    local list = {}
    for i = 1, #Data.HERO_ORDER do
        table.insert(list, deep_copy(Data.HEROES[Data.HERO_ORDER[i]]))
    end
    return list
end

function M.GetCardsCatalog()
    return deep_copy(Data.CARDS)
end

function M.GetSeasonsCatalog()
    local list = {}
    for i = 1, #Data.SEASON_ORDER do
        table.insert(list, deep_copy(Data.SEASONS[Data.SEASON_ORDER[i]]))
    end
    return list
end

function M.GetTrialStars(state)
    if state == nil or state.mode ~= "puzzle" or state.status ~= "won" then
        return 0
    end
    if state.moves_used <= state.par_moves then
        return 3
    elseif state.moves_used == state.par_moves + 1 then
        return 2
    end
    return 1
end

-- ---------------------------------------------------------------------------
-- Mode 2: 8 Par-Scored Elemental Alchemy Trials
-- ---------------------------------------------------------------------------

function M.LoadPuzzle(id, opts)
    local def = nil
    for i = 1, #Data.PUZZLES do
        if Data.PUZZLES[i].id == id then
            def = Data.PUZZLES[i]
            break
        end
    end
    if def == nil then
        return nil, "invalid_puzzle"
    end

    local record_undo = (opts == nil) or (opts.record_undo ~= false)
    local state = make_base_state("puzzle", id * 101, "autumn", record_undo)
    state.puzzle_id = def.id
    state.par_moves = def.par_moves
    state.max_moves = def.max_moves
    for k, v in pairs(def.inventory) do
        state.inventory[k] = v
    end
    for i = 1, #def.tiles do
        local t = def.tiles[i]
        set_tile(state, t[1], t[2], t[3], t[4] == true)
    end
    for i = 1, #def.enemies do
        local e = def.enemies[i]
        table.insert(state.enemies, new_enemy(e.id, e.kind, e.row, e.col, e.hp))
    end
    return state
end

-- ---------------------------------------------------------------------------
-- Legacy Endless Waves
-- ---------------------------------------------------------------------------

local function roll_relic_choices(state)
    local candidates = {}
    for i = 1, #Data.RELICS do
        if not has_relic(state, Data.RELICS[i].id) then
            table.insert(candidates, Data.RELICS[i])
        end
    end
    if #candidates < 3 then
        candidates = {}
        for i = 1, #Data.RELICS do
            table.insert(candidates, Data.RELICS[i])
        end
    end
    for i = #candidates, 2, -1 do
        local j = rand_int(state, 1, i)
        candidates[i], candidates[j] = candidates[j], candidates[i]
    end
    local choices = {}
    for i = 1, math.min(3, #candidates) do
        table.insert(choices, deep_copy(candidates[i]))
    end
    state.relic_choices = choices
end

local function spawn_endless_wave(state)
    state.grid = make_empty_grid("grass")
    state.enemies = {}
    state.moves_used = 0
    state.last_turn_reactions = {}
    state.undo_stack = {}
    state.phase = "playing"
    state.status = "playing"

    local w = state.wave
    state.max_moves = 5 + math.min(w, 5) + (state.bonuses.extra_moves or 0)
    state.inventory = {
        flame = 2 + math.floor(w / 2),
        frost = 2 + math.floor((w - 1) / 2),
        wall = 1 + math.floor(w / 3),
        vine = 1 + math.floor(w / 2) + (state.bonuses.extra_vine or 0),
        rift = 2 + math.floor((w + 1) / 2) + (state.bonuses.extra_rift or 0),
    }

    local chasm_r = rand_int(state, 2, 5)
    local chasm_c = rand_int(state, 2, 5)
    set_tile(state, chasm_r, chasm_c, "chasm", false)

    local placed_wall = false
    for _ = 1, 10 do
        local wr = rand_int(state, 1, M.BOARD_SIZE)
        local wc = rand_int(state, 1, M.BOARD_SIZE)
        if state.grid[wr][wc].type == "grass" then
            set_tile(state, wr, wc, "wall", false)
            placed_wall = true
            break
        end
    end
    if not placed_wall then
        set_tile(state, 1, 1, "wall", false)
    end

    local vine_count = math.min(2 + math.floor(w / 2), 4)
    local v_placed = 0
    for _ = 1, 20 do
        if v_placed >= vine_count then
            break
        end
        local vr = rand_int(state, 2, 5)
        local vc = rand_int(state, 2, 5)
        if state.grid[vr][vc].type == "grass" then
            set_tile(state, vr, vc, "vine", false)
            v_placed = v_placed + 1
        end
    end

    local enemy_count = math.min(1 + w, 5)
    local spawned = 0
    for attempt = 1, 40 do
        if spawned >= enemy_count then
            break
        end
        local er = rand_int(state, 1, M.BOARD_SIZE)
        local ec = rand_int(state, 1, M.BOARD_SIZE)
        if state.grid[er][ec].type == "grass" and find_enemy_at(state, er, ec) == nil then
            local kind = ENEMY_KINDS[rand_int(state, 1, #ENEMY_KINDS)]
            local hp = 1 + math.min(math.floor((w + 1) / 2), 3)
            if attempt > 25 then
                hp = 1
            end
            spawned = spawned + 1
            table.insert(state.enemies, new_enemy("w" .. w .. "_e" .. spawned, kind, er, ec, hp))
        end
    end
end

function M.NewEndless(seed, opts)
    local record_undo = (opts == nil) or (opts.record_undo ~= false)
    local state = make_base_state("endless", seed or 4242, "autumn", record_undo)
    state.wave = 1
    spawn_endless_wave(state)
    return state
end

local function has_any_rune(state)
    for i = 1, #M.RUNES do
        if (state.inventory[M.RUNES[i]] or 0) > 0 then
            return true
        end
    end
    return false
end

local function tick_statuses_after_turn(state, touched_status)
    for i = 1, #state.enemies do
        local e = state.enemies[i]
        if e.hp > 0 and not touched_status[e.id] then
            if e.frozen > 0 then
                e.frozen = e.frozen - 1
            end
            if e.stunned > 0 then
                e.stunned = e.stunned - 1
            end
            if e.blinded > 0 then
                e.blinded = e.blinded - 1
            end
            if e.burning > 0 then
                if state.mode == "endless" then
                    deal_damage(e, 1, false)
                end
                e.burning = e.burning - 1
            end
        end
    end
end

local function apply_rift_push(state, target_enemy, dr, dc, turn_reactions, seen_map, touched_status)
    local nr = target_enemy.row + dr
    local nc = target_enemy.col + dc
    local slam_bonus = state.bonuses.slam_bonus or 0

    if not M.InBounds(nr, nc) then
        deal_damage(target_enemy, 1 + slam_bonus, false)
        target_enemy.stunned = math.max(target_enemy.stunned or 0, 1)
        if touched_status ~= nil then touched_status[target_enemy.id] = true end
        record_reaction(state, turn_reactions, seen_map, "rift_wall_slam", 130)
        maybe_shatter(state, target_enemy, turn_reactions, seen_map, touched_status, 0)
        return
    end

    local dest_tile = state.grid[nr][nc]
    local blocker = find_enemy_at(state, nr, nc)
    local hero_blocker = find_hero_at(state, nr, nc)

    if dest_tile.type == "chasm" then
        target_enemy.row = nr
        target_enemy.col = nc
        if target_enemy.is_boss then
            -- Boss resists instant chasm execution but takes massive void damage!
            deal_damage(target_enemy, 8 + slam_bonus, true)
            target_enemy.row = nr - dr
            target_enemy.col = nc - dc
            target_enemy.stunned = math.max(target_enemy.stunned or 0, 1)
            record_reaction(state, turn_reactions, seen_map, "rift_wall_slam", 220)
        else
            target_enemy.hp = 0
            record_reaction(state, turn_reactions, seen_map, "rift_chasm_kill", 250)
        end
    elseif dest_tile.type == "wall" or hero_blocker ~= nil then
        deal_damage(target_enemy, 2 + slam_bonus, false)
        target_enemy.stunned = math.max(target_enemy.stunned or 0, 1)
        if touched_status ~= nil then touched_status[target_enemy.id] = true end
        record_reaction(state, turn_reactions, seen_map, "rift_wall_slam", 160)
        maybe_shatter(state, target_enemy, turn_reactions, seen_map, touched_status, 0)
    elseif blocker ~= nil then
        local col_dmg = 1 + slam_bonus
        deal_damage(target_enemy, col_dmg, false)
        deal_damage(blocker, col_dmg, false)
        target_enemy.stunned = math.max(target_enemy.stunned or 0, 1)
        blocker.stunned = math.max(blocker.stunned or 0, 1)
        if touched_status ~= nil then
            touched_status[target_enemy.id] = true
            touched_status[blocker.id] = true
        end
        record_reaction(state, turn_reactions, seen_map, "rift_wall_slam", 150)
        maybe_shatter(state, target_enemy, turn_reactions, seen_map, touched_status, 0)
        maybe_shatter(state, blocker, turn_reactions, seen_map, touched_status, 0)
    else
        target_enemy.row = nr
        target_enemy.col = nc
        if dest_tile.type == "flame" then
            deal_damage(target_enemy, 1 + (state.bonuses.flame_bonus or 0), false)
            add_burn_stacks(state, target_enemy, 2, touched_status)
        elseif dest_tile.type == "vine" and dest_tile.burning then
            trigger_vine_chain(state, nr, nc, turn_reactions, seen_map, touched_status)
        elseif dest_tile.type == "frost" then
            if state.mode == "expedition" then
                add_frost_stacks(state, target_enemy, 2, touched_status)
            else
                target_enemy.frozen = 2
                target_enemy.burning = 0
                if touched_status ~= nil then touched_status[target_enemy.id] = true end
            end
        end
    end
end

function M.ApplyRune(state, rune, r, c, dir)
    if state == nil then
        return false, "invalid_state", {}
    end
    if state.mode == "expedition" then
        return false, "wrong_mode", {}
    end
    if state.phase ~= "playing" or state.status ~= "playing" then
        return false, "not_playing", {}
    end
    if type(rune) ~= "string" or state.inventory[rune] == nil then
        return false, "unknown_rune", {}
    end
    if state.inventory[rune] <= 0 then
        return false, "no_rune_charge", {}
    end
    if not M.InBounds(r, c) then
        return false, "out_of_bounds", {}
    end

    local tile = state.grid[r][c]
    local target_enemy = find_enemy_at(state, r, c)
    local dir_spec = nil

    if rune == "flame" or rune == "frost" then
        if tile.type == "chasm" or tile.type == "wall" then
            return false, "blocked_tile", {}
        end
    elseif rune == "wall" or rune == "vine" then
        if target_enemy ~= nil then
            return false, "occupied", {}
        end
        if not is_open_ground(tile.type) then
            return false, "tile_not_empty", {}
        end
    elseif rune == "rift" then
        dir_spec = normalize_dir(dir)
        if dir_spec == nil then
            return false, "invalid_direction", {}
        end
        if target_enemy == nil then
            return false, "no_enemy", {}
        end
    end

    push_undo(state)

    local turn_reactions = {}
    local seen_map = {}
    local touched_status = {}

    state.inventory[rune] = state.inventory[rune] - 1
    state.moves_used = state.moves_used + 1

    if rune == "flame" then
        local flame_dmg = 1 + (state.bonuses.flame_bonus or 0)
        if target_enemy ~= nil then
            if target_enemy.frozen > 0 then
                maybe_shatter(state, target_enemy, turn_reactions, seen_map, touched_status, flame_dmg)
            else
                deal_damage(target_enemy, flame_dmg, false)
                target_enemy.burning = 2
                touched_status[target_enemy.id] = true
            end
        end

        if tile.type == "frost" then
            apply_steam_cloud(state, r, c, turn_reactions, seen_map, touched_status)
        elseif tile.type == "vine" then
            trigger_vine_chain(state, r, c, turn_reactions, seen_map, touched_status)
        elseif is_open_ground(tile.type) then
            set_tile(state, r, c, "flame", false)
            for d = 1, #ORTHO_DIRS do
                local nr = r + ORTHO_DIRS[d][1]
                local nc = c + ORTHO_DIRS[d][2]
                if M.InBounds(nr, nc) and state.grid[nr][nc].type == "vine" then
                    trigger_vine_chain(state, nr, nc, turn_reactions, seen_map, touched_status)
                end
            end
        end

    elseif rune == "frost" then
        if target_enemy ~= nil then
            if target_enemy.frozen > 0 then
                maybe_shatter(state, target_enemy, turn_reactions, seen_map, touched_status, 0)
            else
                target_enemy.frozen = 2
                target_enemy.burning = 0
                touched_status[target_enemy.id] = true
            end
        end

        if tile.type == "flame" or (tile.type == "vine" and tile.burning) then
            apply_steam_cloud(state, r, c, turn_reactions, seen_map, touched_status)
        elseif target_enemy == nil and is_open_ground(tile.type) then
            set_tile(state, r, c, "frost", false)
        end

    elseif rune == "wall" then
        set_tile(state, r, c, "wall", false)

    elseif rune == "vine" then
        set_tile(state, r, c, "vine", false)
        for d = 1, #ORTHO_DIRS do
            local nr = r + ORTHO_DIRS[d][1]
            local nc = c + ORTHO_DIRS[d][2]
            if M.InBounds(nr, nc) and state.grid[nr][nc].type == "flame" then
                trigger_vine_chain(state, r, c, turn_reactions, seen_map, touched_status)
                break
            end
        end

    elseif rune == "rift" then
        apply_rift_push(state, target_enemy, dir_spec.dr, dir_spec.dc, turn_reactions, seen_map, touched_status)
    end

    tick_statuses_after_turn(state, touched_status)

    state.last_turn_reactions = deep_copy(turn_reactions)
    local token = rune .. "," .. tostring(r) .. "," .. tostring(c)
    if dir_spec ~= nil then
        token = token .. "," .. dir_spec.norm
    end
    table.insert(state.action_log, token)

    table.insert(state.turn_log, {
        move = state.moves_used,
        rune = rune,
        row = r,
        col = c,
        dir = dir_spec and dir_spec.norm or nil,
        reactions = deep_copy(turn_reactions),
    })

    local alive = count_alive_enemies(state)
    if alive == 0 then
        if state.mode == "endless" then
            state.waves_cleared = state.waves_cleared + 1
            state.phase = "relic_draft"
            state.status = "playing"
            state.score = state.score + 200 * state.wave
            roll_relic_choices(state)
        else
            state.status = "won"
            state.score = state.score + 100
        end
    elseif state.moves_used >= state.max_moves or not has_any_rune(state) then
        state.status = "lost"
    end

    return true, "ok", deep_copy(turn_reactions)
end

-- ---------------------------------------------------------------------------
-- Mode 1: 5-Hero Tactical Roguelike Expedition
-- ---------------------------------------------------------------------------

local function shuffle_list(state, list)
    for i = #list, 2, -1 do
        local j = rand_int(state, 1, i)
        list[i], list[j] = list[j], list[i]
    end
end

local function draw_cards(state, count)
    for _ = 1, count do
        if #state.draw_pile == 0 then
            if #state.discard_pile == 0 then
                break
            end
            for i = 1, #state.discard_pile do
                table.insert(state.draw_pile, state.discard_pile[i])
            end
            state.discard_pile = {}
            shuffle_list(state, state.draw_pile)
        end
        if #state.draw_pile > 0 and #state.hand < 5 then
            local cid = table.remove(state.draw_pile)
            table.insert(state.hand, cid)
        end
    end
end

local function apply_relic_effect(state, relic_id)
    local rel = Data.RELIC_MAP[relic_id]
    if rel == nil then
        return
    end
    if rel.effect == "flame_bonus" then
        state.bonuses.flame_bonus = state.bonuses.flame_bonus + 1
    elseif rel.effect == "shatter_bonus" then
        state.bonuses.shatter_bonus = state.bonuses.shatter_bonus + 2
    elseif rel.effect == "slam_bonus" then
        state.bonuses.slam_bonus = state.bonuses.slam_bonus + 2
    elseif rel.effect == "extra_vine" then
        state.bonuses.extra_vine = state.bonuses.extra_vine + 1
    elseif rel.effect == "extra_rift" then
        state.bonuses.extra_rift = state.bonuses.extra_rift + 1
    elseif rel.effect == "campfire_aura" then
        state.bonuses.extra_moves = state.bonuses.extra_moves + 1
        state.bonuses.score_bonus = state.bonuses.score_bonus + 30
    end
end

local function validate_squad(squad_ids)
    local chosen = squad_ids or { "hakuto", "sekien", "aoiro" }
    if type(chosen) ~= "table" or #chosen ~= 3 then
        return nil, "invalid_squad"
    end
    local seen = {}
    local out = {}
    for i = 1, 3 do
        local hid = chosen[i]
        if type(hid) ~= "string" or Data.HEROES[hid] == nil or seen[hid] then
            return nil, "invalid_squad"
        end
        seen[hid] = true
        table.insert(out, hid)
    end
    return out, "ok"
end

function M.NewExpedition(squad_ids, season, seed, opts)
    local squad, err = validate_squad(squad_ids)
    if squad == nil then
        return nil, err
    end
    local record_undo = (opts == nil) or (opts.record_undo ~= false)
    local state = make_base_state("expedition", seed or 7777, season or "autumn", record_undo)
    state.squad_ids = squad
    state.phase = "constellation"
    state.status = "playing"

    local spawn_pts = { { 2, 1 }, { 3, 2 }, { 5, 1 } }
    for i = 1, 3 do
        table.insert(state.heroes, new_hero(squad[i], spawn_pts[i][1], spawn_pts[i][2]))
    end

    -- Build 12-card expedition deck from 3 hero kits + 3 universal tactical staples.
    for i = 1, 3 do
        local hdef = Data.HEROES[squad[i]]
        for j = 1, #hdef.starter_cards do
            table.insert(state.deck, hdef.starter_cards[j])
        end
    end
    table.insert(state.deck, "highland_shift")
    table.insert(state.deck, "rift_shove")
    table.insert(state.deck, "world_tree_blessing")

    for i = 1, #Data.CONSTELLATION_NODES do
        local n = Data.CONSTELLATION_NODES[i]
        table.insert(state.constellation, {
            id = n.id,
            type = n.type,
            icon = n.icon,
            title_key = n.title_key,
            cleared = false,
        })
    end

    table.insert(state.action_log, "exp," .. table.concat(squad, "|") .. "," .. state.season)
    return state
end

local function start_expedition_battle(state, node_def)
    state.grid = make_empty_grid("grass")
    state.enemies = {}
    state.turn = 1
    state.last_turn_reactions = {}
    state.phase = "battle"
    state.status = "playing"

    for i = 1, #node_def.tiles do
        local t = node_def.tiles[i]
        set_tile(state, t[1], t[2], t[3], false)
    end

    local spawn_pts = { { 2, 1 }, { 4, 1 }, { 3, 2 } }
    for i = 1, #state.heroes do
        local h = state.heroes[i]
        if h.hp > 0 then
            h.row = spawn_pts[i][1]
            h.col = spawn_pts[i][2]
            h.moves_left = 1
            h.shield = has_relic(state, "world_seed") and 2 or 0
            h.root = 0
            h.burning = 0
            h.frost = 0
            h.frozen = 0
            h.poison = 0
            h.vulnerable = 0
            h.phoenix_ready = Data.HEROES[h.id].phoenix == true
            if has_relic(state, "world_seed") then
                add_ult(h, 25)
            end
        end
    end

    for i = 1, #node_def.enemies do
        local ed = node_def.enemies[i]
        local e = new_enemy("n" .. node_def.id .. "_e" .. i, ed.kind, ed.row, ed.col, ed.hp, ed.is_boss)
        if has_relic(state, "shadow_censer") then
            e.vulnerable = 1
        end
        if state.season == "winter" and state.grid[e.row][e.col].type == "frost" then
            e.frost = 1
        end
        table.insert(state.enemies, e)
    end

    local season_def = Data.SEASONS[state.season] or Data.SEASONS.autumn
    state.max_ap = 3
    state.ap = 3 + (season_def.turn1_bonus_ap or 0) + (has_relic(state, "campfire_aura") and 1 or 0)

    state.draw_pile = deep_copy(state.deck)
    state.hand = {}
    state.discard_pile = {}
    shuffle_list(state, state.draw_pile)
    draw_cards(state, has_relic(state, "moon_dial") and 5 or 4)
end

function M.EnterNode(state, node_id)
    if state == nil or state.mode ~= "expedition" or state.status ~= "playing" then
        return false, "not_expedition"
    end
    if state.phase ~= "constellation" then
        return false, "not_constellation"
    end
    if not is_finite_int(node_id) or node_id ~= (state.nodes_cleared + 1) or node_id > #Data.CONSTELLATION_NODES then
        return false, "invalid_node"
    end

    local node_def = Data.CONSTELLATION_NODES[node_id]
    state.current_node = node_id
    table.insert(state.action_log, "node," .. tostring(node_id))

    if node_def.type == "SKIRMISH" or node_def.type == "ELITE" or node_def.type == "BOSS" then
        start_expedition_battle(state, node_def)
    elseif node_def.type == "EVENT" or node_def.type == "CAMPFIRE_REST" then
        state.phase = "event"
        state.event_choices = deep_copy(node_def.choices)
    elseif node_def.type == "RELIC" then
        state.phase = "relic_draft"
        roll_relic_choices(state)
    end
    return true, "ok"
end

function M.ChooseEventOption(state, choice_id)
    if state == nil or state.mode ~= "expedition" or state.phase ~= "event" then
        return false, "not_event"
    end
    local valid = false
    for i = 1, #state.event_choices do
        if state.event_choices[i].id == choice_id then
            valid = true
            break
        end
    end
    if not valid then
        return false, "invalid_choice"
    end

    if choice_id == "event_heal" then
        for i = 1, #state.heroes do
            local h = state.heroes[i]
            if h.hp > 0 then
                h.hp = math.min(h.max_hp, h.hp + 4)
            end
        end
    elseif choice_id == "event_card" then
        table.insert(state.deck, "solar_flare")
        table.insert(state.deck, "cryo_shatter")
    elseif choice_id == "rest_heal" then
        for i = 1, #state.heroes do
            local h = state.heroes[i]
            if h.hp > 0 then
                h.hp = math.min(h.max_hp, h.hp + math.ceil(h.max_hp * 0.5))
            end
        end
    elseif choice_id == "rest_temper" then
        for i = 1, #state.heroes do
            local h = state.heroes[i]
            if h.hp > 0 then
                add_ult(h, 30)
            end
        end
        table.insert(state.deck, "astral_surge")
    end

    table.insert(state.action_log, "ev," .. choice_id)
    state.constellation[state.current_node].cleared = true
    state.nodes_cleared = state.current_node
    state.event_choices = {}
    state.score = state.score + 120
    state.phase = "constellation"
    return true, "ok"
end

local function finish_expedition_battle_if_won(state)
    if count_alive_heroes(state) == 0 then
        return false
    end
    if count_alive_enemies(state) > 0 then
        return false
    end
    local node_def = Data.CONSTELLATION_NODES[state.current_node]
    state.constellation[state.current_node].cleared = true
    state.nodes_cleared = state.current_node
    state.score = state.score + (node_def.type == "BOSS" and 800 or (node_def.type == "ELITE" and 400 or 220))

    if has_relic(state, "phoenix_feather") then
        for i = 1, #state.heroes do
            local h = state.heroes[i]
            if h.hp > 0 then
                h.hp = math.min(h.max_hp, h.hp + 2)
            end
        end
    end

    if node_def.type == "BOSS" then
        state.status = "won"
        state.phase = "constellation"
    elseif node_def.type == "ELITE" then
        state.phase = "relic_draft"
        roll_relic_choices(state)
    else
        state.phase = "constellation"
    end
    return true
end

function M.GetReachableTiles(state, hero_id)
    local out = {}
    if state == nil or state.mode ~= "expedition" or state.phase ~= "battle" then
        return out
    end
    local hero = find_hero_by_id(state, hero_id)
    if hero == nil or hero.hp <= 0 or (hero.moves_left or 0) <= 0 or (hero.root or 0) > 0 then
        return out
    end

    local queue = { { hero.row, hero.col, 0 } }
    local visited = { [cell_key(hero.row, hero.col)] = true }
    local head = 1
    while head <= #queue do
        local cur = queue[head]
        head = head + 1
        local cr, cc, dist = cur[1], cur[2], cur[3]
        if dist < hero.move then
            for d = 1, #ORTHO_DIRS do
                local nr = cr + ORTHO_DIRS[d][1]
                local nc = cc + ORTHO_DIRS[d][2]
                local k = cell_key(nr, nc)
                if M.InBounds(nr, nc) and not visited[k] and is_passable_tile(state.grid[nr][nc].type) then
                    if find_enemy_at(state, nr, nc) == nil and find_hero_at(state, nr, nc) == nil then
                        visited[k] = true
                        table.insert(out, { row = nr, col = nc, dist = dist + 1 })
                        table.insert(queue, { nr, nc, dist + 1 })
                    end
                end
            end
        end
    end
    return out
end

function M.MoveHero(state, hero_id, r, c)
    if state == nil or state.mode ~= "expedition" or state.phase ~= "battle" or state.status ~= "playing" then
        return false, "not_battle"
    end
    local hero = find_hero_by_id(state, hero_id)
    if hero == nil or hero.hp <= 0 then
        return false, "invalid_hero"
    end
    if (hero.root or 0) > 0 then
        return false, "hero_rooted"
    end
    if (hero.moves_left or 0) <= 0 then
        return false, "no_moves_left"
    end
    local reachable = M.GetReachableTiles(state, hero_id)
    local ok_dest = false
    for i = 1, #reachable do
        if reachable[i].row == r and reachable[i].col == c then
            ok_dest = true
            break
        end
    end
    if not ok_dest then
        return false, "unreachable"
    end

    hero.row = r
    hero.col = c
    hero.moves_left = hero.moves_left - 1
    table.insert(state.action_log, "mv," .. hero.id .. "," .. tostring(r) .. "," .. tostring(c))
    return true, "ok"
end

local function compute_elevation_dmg(state, attacker, target_r, target_c, base_dmg, turn_reactions, seen_map)
    local atk_elev = state.grid[attacker.row][attacker.col].elevation or 0
    local tgt_elev = state.grid[target_r][target_c].elevation or 0
    if atk_elev > tgt_elev then
        record_reaction(state, turn_reactions, seen_map, "high_ground", 40)
        return math.ceil(base_dmg * 1.25)
    end
    return base_dmg
end

function M.HeroBasicAttack(state, hero_id, target_r, target_c)
    if state == nil or state.mode ~= "expedition" or state.phase ~= "battle" or state.status ~= "playing" then
        return false, "not_battle", {}
    end
    if state.ap < 1 then
        return false, "no_ap", {}
    end
    local hero = find_hero_by_id(state, hero_id)
    if hero == nil or hero.hp <= 0 then
        return false, "invalid_hero", {}
    end
    if not M.InBounds(target_r, target_c) then
        return false, "out_of_bounds", {}
    end
    if manhattan(hero.row, hero.col, target_r, target_c) > hero.range then
        return false, "out_of_range", {}
    end
    local enemy = find_enemy_at(state, target_r, target_c)
    if enemy == nil then
        return false, "no_enemy", {}
    end

    local turn_reactions = {}
    local seen_map = {}
    local touched = {}
    state.ap = state.ap - 1

    local base_dmg = hero.atk
    if hero.id == "shadow" and ((enemy.vulnerable or 0) > 0 or (enemy.poison or 0) > 0 or (enemy.burning or 0) > 0 or (enemy.frozen or 0) > 0) then
        base_dmg = base_dmg + 2
    end
    if hero.element == "flame" then
        base_dmg = base_dmg + (state.bonuses.flame_bonus or 0)
    end
    local dmg = compute_elevation_dmg(state, hero, target_r, target_c, base_dmg, turn_reactions, seen_map)

    if hero.element == "flame" and (enemy.frozen or 0) > 0 then
        maybe_shatter(state, enemy, turn_reactions, seen_map, touched, dmg)
    else
        deal_damage(enemy, dmg, false)
    end

    if hero.id == "hakuto" then
        add_frost_stacks(state, enemy, 1, touched)
    elseif hero.id == "sekien" then
        add_burn_stacks(state, enemy, 1, touched)
        if state.grid[target_r][target_c].type == "vine" then
            trigger_vine_chain(state, target_r, target_c, turn_reactions, seen_map, touched)
        end
    elseif hero.id == "aoiro" then
        local bonus_p = has_relic(state, "thorn_heart") and 1 or 0
        enemy.poison = (enemy.poison or 0) + 2 + bonus_p
        if is_open_ground(state.grid[target_r][target_c].type) then
            set_tile(state, target_r, target_c, "vine", false)
        end
    elseif hero.id == "kaijin" then
        enemy.vulnerable = math.max(enemy.vulnerable or 0, 1)
        -- Grant +2 Shield to lowest-HP alive ally.
        local lowest = hero
        for i = 1, #state.heroes do
            local h = state.heroes[i]
            if h.hp > 0 and h.hp < lowest.hp then
                lowest = h
            end
        end
        lowest.shield = (lowest.shield or 0) + 2
    end

    add_ult(hero, 20 + (#turn_reactions > 0 and 15 or 0))
    state.last_turn_reactions = deep_copy(turn_reactions)
    table.insert(state.action_log, "atk," .. hero.id .. "," .. tostring(target_r) .. "," .. tostring(target_c))
    finish_expedition_battle_if_won(state)
    return true, "ok", deep_copy(turn_reactions)
end

function M.PlayCard(state, hero_id, hand_index, target_r, target_c, dir)
    if state == nil or state.mode ~= "expedition" or state.phase ~= "battle" or state.status ~= "playing" then
        return false, "not_battle", {}
    end
    local hero = find_hero_by_id(state, hero_id)
    if hero == nil or hero.hp <= 0 then
        return false, "invalid_hero", {}
    end
    if not is_finite_int(hand_index) or hand_index < 1 or hand_index > #state.hand then
        return false, "invalid_card", {}
    end
    local card_id = state.hand[hand_index]
    local card = Data.CARD_MAP[card_id]
    if card == nil then
        return false, "unknown_card", {}
    end
    if state.ap < card.cost then
        return false, "no_ap", {}
    end

    local tr = target_r or hero.row
    local tc = target_c or hero.col
    if not M.InBounds(tr, tc) then
        return false, "out_of_bounds", {}
    end
    if card.target ~= "self" and manhattan(hero.row, hero.col, tr, tc) > card.range then
        return false, "out_of_range", {}
    end

    local enemy = find_enemy_at(state, tr, tc)
    local ally = find_hero_at(state, tr, tc)
    local tile = state.grid[tr][tc]

    if card.target == "enemy" and enemy == nil then
        return false, "no_enemy", {}
    elseif card.target == "ally" and ally == nil then
        return false, "no_ally", {}
    elseif card.target == "empty" then
        if enemy ~= nil or ally ~= nil or not is_passable_tile(tile.type) then
            return false, "tile_occupied", {}
        end
    end

    if (card_id == "ash_veil" or card_id == "highland_shift" or card_id == "wildfire_seed" or card_id == "world_tree_blessing")
        and not is_passable_tile(tile.type)
    then
        return false, "blocked_tile", {}
    end

    local dir_spec = nil
    if card.push then
        dir_spec = normalize_dir(dir or "E")
        if dir_spec == nil then
            return false, "invalid_direction", {}
        end
    end

    state.ap = state.ap - card.cost
    table.remove(state.hand, hand_index)
    table.insert(state.discard_pile, card_id)

    local turn_reactions = {}
    local seen_map = {}
    local touched = {}
    local season_def = Data.SEASONS[state.season] or Data.SEASONS.autumn

    local function hit_enemy(e, base_dmg)
        if e == nil or e.hp <= 0 then return end
        local d = base_dmg
        if card.element == "flame" then
            d = d + (state.bonuses.flame_bonus or 0) + (season_def.burn_bonus or 0)
        elseif card.element == "vine" and has_relic(state, "thorn_heart") then
            d = d + 1
        end
        d = compute_elevation_dmg(state, hero, e.row, e.col, d, turn_reactions, seen_map)
        if card.shatter_mult and (e.frozen or 0) > 0 then
            maybe_shatter(state, e, turn_reactions, seen_map, touched, d * card.shatter_mult)
        elseif card.element == "flame" and (e.frozen or 0) > 0 then
            maybe_shatter(state, e, turn_reactions, seen_map, touched, d)
        else
            deal_damage(e, d, false)
        end
        if card.burn then add_burn_stacks(state, e, card.burn, touched) end
        if card.frost then add_frost_stacks(state, e, card.frost, touched) end
        if card.poison then
            local p_add = card.poison + (has_relic(state, "thorn_heart") and 1 or 0)
            e.poison = (e.poison or 0) + p_add
            if card_id == "venom_volley" and e.poison >= 4 then
                deal_damage(e, 2, true)
            end
        end
        if card.root then e.root = math.max(e.root or 0, card.root) end
        if card.vuln then e.vulnerable = math.max(e.vulnerable or 0, card.vuln) end
        if card.blind then e.blinded = math.max(e.blinded or 0, card.blind) end
    end

    if card_id == "wildfire_seed" then
        if is_open_ground(tile.type) then
            set_tile(state, tr, tc, "vine", false)
            if season_def.vine_boost then
                for d = 1, #ORTHO_DIRS do
                    local nr, nc = tr + ORTHO_DIRS[d][1], tc + ORTHO_DIRS[d][2]
                    if M.InBounds(nr, nc) and is_open_ground(state.grid[nr][nc].type) and find_enemy_at(state, nr, nc) == nil then
                        set_tile(state, nr, nc, "vine", false)
                        break
                    end
                end
            end
        elseif tile.type == "vine" then
            trigger_vine_chain(state, tr, tc, turn_reactions, seen_map, touched)
        end
        if enemy ~= nil then hit_enemy(enemy, card.dmg or 1) end

    elseif card_id == "basalt_pillar" then
        set_tile(state, tr, tc, "wall", false)
        hero.shield = (hero.shield or 0) + (card.shield or 3)

    elseif card_id == "highland_shift" then
        set_tile(state, tr, tc, "stone", false)
        hero.moves_left = (hero.moves_left or 0) + 1

    elseif card_id == "shadow_step" then
        hero.row = tr
        hero.col = tc
        for i = 1, #state.enemies do
            local e = state.enemies[i]
            if e.hp > 0 and is_adjacent_or_same(tr, tc, e.row, e.col) then
                e.vulnerable = math.max(e.vulnerable or 0, 2)
                deal_damage(e, 2, false)
            end
        end

    elseif card_id == "ash_veil" then
        apply_steam_cloud(state, tr, tc, turn_reactions, seen_map, touched)
        hero.shield = (hero.shield or 0) + (card.shield or 4)

    elseif card_id == "hearth_mending" then
        local target_h = ally or hero
        target_h.hp = math.min(target_h.max_hp, target_h.hp + (card.heal or 4))
        target_h.burning = 0
        target_h.poison = 0
        target_h.root = 0

    elseif card_id == "astral_surge" then
        add_ult(hero, card.ult or 35)
        draw_cards(state, card.draw or 1)

    elseif card_id == "world_tree_blessing" then
        set_tile(state, tr, tc, "world_tree", false)
        for i = 1, #state.heroes do
            local h = state.heroes[i]
            if h.hp > 0 then
                h.hp = math.min(h.max_hp, h.hp + (card.heal or 2))
                h.shield = (h.shield or 0) + (card.shield or 2)
            end
        end

    elseif card.push then
        hit_enemy(enemy, card.dmg or 1)
        if enemy.hp > 0 then
            apply_rift_push(state, enemy, dir_spec.dr, dir_spec.dc, turn_reactions, seen_map, touched)
        end
        if has_relic(state, "rift_magnet") then add_ult(hero, 15) end

    elseif card.pull then
        hit_enemy(enemy, card.dmg or 1)
        if enemy.hp > 0 then
            local dr = (hero.row > enemy.row) and 1 or ((hero.row < enemy.row) and -1 or 0)
            local dc = (hero.col > enemy.col) and 1 or ((hero.col < enemy.col) and -1 or 0)
            if math.abs(hero.row - enemy.row) >= math.abs(hero.col - enemy.col) then dc = 0 else dr = 0 end
            apply_rift_push(state, enemy, dr, dc, turn_reactions, seen_map, touched)
        end
        if has_relic(state, "rift_magnet") then add_ult(hero, 15) end

    elseif card.aoe then
        for i = 1, #state.enemies do
            local e = state.enemies[i]
            if e.hp > 0 and manhattan(tr, tc, e.row, e.col) <= card.aoe then
                hit_enemy(e, card.dmg or 2)
            end
        end
        if card.element == "frost" then
            if tile.type == "flame" then
                apply_steam_cloud(state, tr, tc, turn_reactions, seen_map, touched)
            elseif is_open_ground(tile.type) then
                set_tile(state, tr, tc, "frost", false)
            end
        elseif card.element == "flame" then
            if tile.type == "frost" then
                apply_steam_cloud(state, tr, tc, turn_reactions, seen_map, touched)
            elseif tile.type == "vine" then
                trigger_vine_chain(state, tr, tc, turn_reactions, seen_map, touched)
            elseif is_open_ground(tile.type) then
                set_tile(state, tr, tc, "flame", false)
            end
        elseif card.element == "vine" then
            if is_open_ground(tile.type) then
                set_tile(state, tr, tc, "vine", false)
            end
            for d = 1, #ORTHO_DIRS do
                local nr, nc = tr + ORTHO_DIRS[d][1], tc + ORTHO_DIRS[d][2]
                if M.InBounds(nr, nc) and is_open_ground(state.grid[nr][nc].type) and find_enemy_at(state, nr, nc) == nil then
                    set_tile(state, nr, nc, "vine", false)
                    break
                end
            end
        end
    else
        -- Targeted elemental card (ember_bolt, glacial_lance, thorn_snare, venom_volley, cryo_shatter)
        if enemy ~= nil then
            hit_enemy(enemy, card.dmg or 2)
        end
        if card.element == "flame" then
            if tile.type == "frost" then
                apply_steam_cloud(state, tr, tc, turn_reactions, seen_map, touched)
            elseif tile.type == "vine" then
                trigger_vine_chain(state, tr, tc, turn_reactions, seen_map, touched)
            end
        elseif card.element == "frost" and tile.type == "flame" then
            apply_steam_cloud(state, tr, tc, turn_reactions, seen_map, touched)
        elseif card.element == "vine" and is_open_ground(tile.type) then
            set_tile(state, tr, tc, "vine", false)
        end
    end

    add_ult(hero, 15 + (#turn_reactions > 0 and 15 or 0))
    state.last_turn_reactions = deep_copy(turn_reactions)
    local tok = "card," .. hero.id .. "," .. tostring(hand_index) .. "," .. tostring(tr) .. "," .. tostring(tc)
    if dir_spec ~= nil then
        tok = tok .. "," .. dir_spec.norm
    end
    table.insert(state.action_log, tok)
    finish_expedition_battle_if_won(state)
    return true, "ok", deep_copy(turn_reactions)
end

function M.CastUltimate(state, hero_id, target_r, target_c, dir)
    if state == nil or state.mode ~= "expedition" or state.phase ~= "battle" or state.status ~= "playing" then
        return false, "not_battle", {}
    end
    local hero = find_hero_by_id(state, hero_id)
    if hero == nil or hero.hp <= 0 then
        return false, "invalid_hero", {}
    end
    if (hero.ult or 0) < 100 then
        return false, "ult_not_ready", {}
    end
    local tr = target_r or hero.row
    local tc = target_c or hero.col
    if not M.InBounds(tr, tc) then
        return false, "out_of_bounds", {}
    end

    -- Validate single-target Ultimates BEFORE consuming hero.ult!
    local shadow_target = nil
    if hero.id == "shadow" then
        shadow_target = find_enemy_at(state, tr, tc)
        if shadow_target == nil then
            return false, "no_enemy", {}
        end
    end

    hero.ult = 0
    local turn_reactions = {}
    local seen_map = {}
    local touched = {}
    local dir_spec = normalize_dir(dir or "E")

    if hero.id == "hakuto" then
        -- 霜華永眠: AoE Frostburst + Shatter + Party Heal +2
        for i = 1, #state.enemies do
            local e = state.enemies[i]
            if e.hp > 0 and manhattan(tr, tc, e.row, e.col) <= 2 then
                if (e.frozen or 0) > 0 then
                    maybe_shatter(state, e, turn_reactions, seen_map, touched, 3)
                else
                    deal_damage(e, 3, false)
                    add_frost_stacks(state, e, 2, touched)
                end
            end
        end
        for i = 1, #state.heroes do
            local h = state.heroes[i]
            if h.hp > 0 then h.hp = math.min(h.max_hp, h.hp + 2) end
        end
    elseif hero.id == "sekien" then
        -- 鳳焰天翔: Heavy Flame AoE + Burn + Vine Detonation
        local dmg = 6 + (state.bonuses.flame_bonus or 0)
        for i = 1, #state.enemies do
            local e = state.enemies[i]
            if e.hp > 0 and manhattan(tr, tc, e.row, e.col) <= 1 then
                if (e.frozen or 0) > 0 then
                    maybe_shatter(state, e, turn_reactions, seen_map, touched, dmg)
                else
                    deal_damage(e, dmg, false)
                    add_burn_stacks(state, e, 3, touched)
                end
            end
        end
        if state.grid[tr][tc].type == "vine" then
            trigger_vine_chain(state, tr, tc, turn_reactions, seen_map, touched)
        elseif is_open_ground(state.grid[tr][tc].type) then
            set_tile(state, tr, tc, "flame", false)
        end
    elseif hero.id == "shadow" then
        -- 萬影歸一: Massive execution strike + Vulnerable
        shadow_target.vulnerable = math.max(shadow_target.vulnerable or 0, 2)
        deal_damage(shadow_target, 8, false)
    elseif hero.id == "aoiro" then
        -- 噬星過載: Venom barrage + Root + extra dmg per Poison stack
        for i = 1, #state.enemies do
            local e = state.enemies[i]
            if e.hp > 0 and manhattan(tr, tc, e.row, e.col) <= 1 then
                e.poison = (e.poison or 0) + 3
                e.root = math.max(e.root or 0, 2)
                deal_damage(e, 3 + e.poison, true)
            end
        end
    elseif hero.id == "kaijin" then
        -- 眾相歸卷: Rift AoE push + Party Shield +3
        for i = 1, #state.enemies do
            local e = state.enemies[i]
            if e.hp > 0 and manhattan(tr, tc, e.row, e.col) <= 2 then
                deal_damage(e, 3, false)
                if e.hp > 0 and dir_spec ~= nil then
                    apply_rift_push(state, e, dir_spec.dr, dir_spec.dc, turn_reactions, seen_map, touched)
                end
            end
        end
        for i = 1, #state.heroes do
            local h = state.heroes[i]
            if h.hp > 0 then h.shield = (h.shield or 0) + 3 end
        end
    end

    if has_relic(state, "rift_magnet") then
        add_ult(hero, 15)
    end
    state.last_turn_reactions = deep_copy(turn_reactions)
    local tok = "ult," .. hero.id .. "," .. tostring(tr) .. "," .. tostring(tc)
    if dir_spec ~= nil then
        tok = tok .. "," .. dir_spec.norm
    end
    table.insert(state.action_log, tok)
    finish_expedition_battle_if_won(state)
    return true, "ok", deep_copy(turn_reactions)
end

local function check_phoenix_rebirth(state, hero, turn_reactions, seen_map)
    if hero.hp > 0 or not hero.phoenix_ready then
        return false
    end
    hero.phoenix_ready = false
    hero.hp = math.ceil(hero.max_hp * 0.5)
    hero.shield = (hero.shield or 0) + 2
    record_reaction(state, turn_reactions, seen_map, "phoenix_rebirth", 150)
    for i = 1, #state.enemies do
        local e = state.enemies[i]
        if e.hp > 0 and is_adjacent_or_same(hero.row, hero.col, e.row, e.col) then
            deal_damage(e, 2 + (state.bonuses.flame_bonus or 0), false)
            add_burn_stacks(state, e, 2, nil)
        end
    end
    return true
end

function M.EndTurn(state)
    if state == nil or state.mode ~= "expedition" or state.phase ~= "battle" or state.status ~= "playing" then
        return false, "not_battle"
    end

    local turn_reactions = {}
    local seen_map = {}

    -- 1. Hero end-of-turn effects (world_tree blessing + DoT/frost/frozen tick).
    for i = 1, #state.heroes do
        local h = state.heroes[i]
        if h.hp > 0 then
            if state.grid[h.row][h.col].type == "world_tree" then
                h.hp = math.min(h.max_hp, h.hp + 1)
                add_ult(h, 15)
            end
            if (h.burning or 0) > 0 then
                deal_damage(h, 1, false)
                h.burning = h.burning - 1
                check_phoenix_rebirth(state, h, turn_reactions, seen_map)
            end
            if h.hp > 0 and (h.poison or 0) > 0 then
                deal_damage(h, 1, true)
                h.poison = h.poison - 1
                check_phoenix_rebirth(state, h, turn_reactions, seen_map)
            end
            if (h.frozen or 0) > 0 then
                h.frozen = h.frozen - 1
            end
            if (h.root or 0) > 0 then h.root = h.root - 1 end
            if (h.vulnerable or 0) > 0 then h.vulnerable = h.vulnerable - 1 end
        end
    end

    local hero_frosted = {}

    -- 2. Enemy status ticks (Burn + Poison bypass shield) and AI turn.
    for i = 1, #state.enemies do
        local e = state.enemies[i]
        if e.hp > 0 then
            if (e.burning or 0) > 0 then
                deal_damage(e, 1, false)
                e.burning = e.burning - 1
            end
            if e.hp > 0 and (e.poison or 0) > 0 then
                deal_damage(e, e.poison, true)
                e.poison = math.max(0, e.poison - 1)
            end
        end

        if e.hp > 0 then
            local skipped = false
            if (e.frozen or 0) > 0 then
                e.frozen = e.frozen - 1
                skipped = true
            elseif (e.stunned or 0) > 0 then
                e.stunned = e.stunned - 1
                skipped = true
            end

            if not skipped then
                -- Pick nearest alive hero deterministically.
                local target_h = nil
                local best_dist = 999
                for hi = 1, #state.heroes do
                    local h = state.heroes[hi]
                    if h.hp > 0 then
                        local d = manhattan(e.row, e.col, h.row, h.col)
                        if d < best_dist then
                            best_dist = d
                            target_h = h
                        end
                    end
                end

                if target_h ~= nil then
                    -- Step toward target if not rooted and out of range.
                    if (e.root or 0) == 0 and best_dist > e.range then
                        for _ = 1, (e.move or 1) do
                            local cur_d = manhattan(e.row, e.col, target_h.row, target_h.col)
                            if cur_d <= e.range then break end
                            local best_r, best_c, best_nd = e.row, e.col, cur_d
                            for d = 1, #ORTHO_DIRS do
                                local nr, nc = e.row + ORTHO_DIRS[d][1], e.col + ORTHO_DIRS[d][2]
                                if M.InBounds(nr, nc) and is_passable_tile(state.grid[nr][nc].type)
                                    and find_enemy_at(state, nr, nc) == nil
                                    and find_hero_at(state, nr, nc) == nil
                                then
                                    local nd = manhattan(nr, nc, target_h.row, target_h.col)
                                    if nd < best_nd then
                                        best_nd = nd
                                        best_r, best_c = nr, nc
                                    end
                                end
                            end
                            if best_r == e.row and best_c == e.col then break end
                            e.row, e.col = best_r, best_c
                        end
                    end

                    -- Attack if within range.
                    local final_dist = manhattan(e.row, e.col, target_h.row, target_h.col)
                    if final_dist <= e.range then
                        local dmg = e.atk
                        if (e.blinded or 0) > 0 then
                            dmg = math.max(1, math.floor(dmg * 0.5))
                        end
                        dmg = compute_elevation_dmg(state, e, target_h.row, target_h.col, dmg, turn_reactions, seen_map)
                        local dealt = deal_damage(target_h, dmg, false)
                        if dealt > 0 then
                            add_ult(target_h, 15)
                        end
                        if e.applies == "burn" then
                            target_h.burning = math.max(target_h.burning or 0, 1)
                        elseif e.applies == "frost" then
                            hero_frosted[target_h.id] = true
                            target_h.frost = (target_h.frost or 0) + 1
                            if target_h.frost >= 3 then
                                target_h.frost = 0
                                target_h.frozen = math.max(target_h.frozen or 0, 1)
                            end
                        elseif e.applies == "root" then
                            target_h.root = math.max(target_h.root or 0, 1)
                        elseif e.applies == "vuln" then
                            target_h.vulnerable = math.max(target_h.vulnerable or 0, 1)
                        end
                        check_phoenix_rebirth(state, target_h, turn_reactions, seen_map)
                    end
                end
            end

            if (e.root or 0) > 0 then e.root = e.root - 1 end
            if (e.blinded or 0) > 0 then e.blinded = e.blinded - 1 end
            if (e.vulnerable or 0) > 0 then e.vulnerable = e.vulnerable - 1 end
        end
    end

    -- Decay hero frost by 1 when not refreshed by a frost attack this turn.
    for i = 1, #state.heroes do
        local h = state.heroes[i]
        if h.hp > 0 and not hero_frosted[h.id] and (h.frost or 0) > 0 then
            h.frost = h.frost - 1
        end
    end

    table.insert(state.action_log, "end")
    state.last_turn_reactions = deep_copy(turn_reactions)

    -- Always check squad defeat BEFORE checking enemy wipe (mutual wipe = defeat!).
    if count_alive_heroes(state) == 0 then
        state.status = "lost"
        return true, "lost"
    end

    if finish_expedition_battle_if_won(state) then
        return true, "ok"
    end

    -- 3. Prepare next player turn.
    state.turn = state.turn + 1
    state.ap = state.max_ap
    for i = 1, #state.heroes do
        local h = state.heroes[i]
        if h.hp > 0 then
            h.moves_left = ((h.frozen or 0) > 0) and 0 or 1
        end
    end
    for i = 1, #state.hand do
        table.insert(state.discard_pile, state.hand[i])
    end
    state.hand = {}
    draw_cards(state, has_relic(state, "moon_dial") and 5 or 4)
    return true, "ok"
end

-- ---------------------------------------------------------------------------
-- Relic Draft (shared by Expedition & Endless)
-- ---------------------------------------------------------------------------

function M.PickRelic(state, relic_id)
    if state == nil or state.phase ~= "relic_draft" then
        return false, "not_drafting"
    end
    if state.mode ~= "endless" and state.mode ~= "expedition" then
        return false, "not_drafting"
    end
    local chosen = nil
    for i = 1, #state.relic_choices do
        if state.relic_choices[i].id == relic_id then
            chosen = state.relic_choices[i]
            break
        end
    end
    if chosen == nil then
        return false, "invalid_relic"
    end

    table.insert(state.relics, chosen.id)
    table.insert(state.action_log, "relic," .. chosen.id)
    apply_relic_effect(state, chosen.id)

    state.relic_choices = {}
    if state.mode == "endless" then
        state.wave = state.wave + 1
        spawn_endless_wave(state)
    else
        local node_def = Data.CONSTELLATION_NODES[state.current_node]
        if node_def ~= nil and node_def.type == "RELIC" then
            state.constellation[state.current_node].cleared = true
            state.nodes_cleared = state.current_node
            state.score = state.score + 150
        end
        state.phase = "constellation"
    end
    return true, "ok"
end

-- ---------------------------------------------------------------------------
-- Deterministic Action Log Serialization & Server Replay Verification
-- ---------------------------------------------------------------------------

function M.SerializeActionLog(state)
    if type(state) ~= "table" or type(state.action_log) ~= "table" then
        return nil, "invalid_state"
    end
    local max_tokens = (state.mode == "expedition") and M.MAX_EXPEDITION_LOG_TOKENS or M.MAX_ACTION_LOG_TOKENS
    local max_len = (state.mode == "expedition") and M.MAX_EXPEDITION_LOG_LEN or M.MAX_ACTION_LOG_LEN
    if #state.action_log > max_tokens then
        return nil, "too_many_actions"
    end
    local encoded = table.concat(state.action_log, ";")
    if #encoded > max_len then
        return nil, "log_too_long"
    end
    return encoded, "ok"
end

function M.VerifyCompletion(mode, claim_id, action_log, run_seed)
    if mode ~= "puzzle" and mode ~= "endless" and mode ~= "expedition" then
        return false, nil, "invalid_mode"
    end
    if not is_finite_int(claim_id) then
        return false, nil, "invalid_id"
    end
    local max_tokens = M.MAX_ACTION_LOG_TOKENS
    local max_len = M.MAX_ACTION_LOG_LEN

    if mode == "puzzle" then
        if claim_id < 1 or claim_id > #Data.PUZZLES then
            return false, nil, "invalid_id"
        end
    elseif mode == "expedition" then
        if claim_id < 1 or claim_id > #Data.CONSTELLATION_NODES then
            return false, nil, "invalid_id"
        end
        if not is_finite_int(run_seed) or run_seed < 1 or run_seed >= RNG_MOD then
            return false, nil, "invalid_seed"
        end
        max_tokens = M.MAX_EXPEDITION_LOG_TOKENS
        max_len = M.MAX_EXPEDITION_LOG_LEN
    else
        if claim_id < 1 or claim_id > M.MAX_ENDLESS_WAVE_CLAIM then
            return false, nil, "invalid_id"
        end
        if not is_finite_int(run_seed) or run_seed < 1 or run_seed >= RNG_MOD then
            return false, nil, "invalid_seed"
        end
    end

    if type(action_log) ~= "string" or #action_log == 0 or #action_log > max_len then
        return false, nil, "invalid_action_log"
    end

    -- Disable undo cloning during server-side verification to avoid O(N^2) allocations.
    local replay_opts = { record_undo = false }
    local state = nil
    local pos = 1
    local len = #action_log
    local count = 0

    if mode == "puzzle" then
        state = M.LoadPuzzle(claim_id, replay_opts)
    elseif mode == "endless" then
        state = M.NewEndless(run_seed, replay_opts)
    else
        -- Expedition log MUST start with header token: exp,h1|h2|h3,season
        local sep = string.find(action_log, ";", 1, true)
        local header = sep and string.sub(action_log, 1, sep - 1) or action_log
        local h1, h2, h3, season = string.match(header, "^exp,([a-z]+)|([a-z]+)|([a-z]+),([a-z]+)$")
        if h1 == nil then
            return false, nil, "invalid_expedition_header"
        end
        if Data.SEASONS[season] == nil then
            return false, nil, "invalid_season"
        end
        local err
        state, err = M.NewExpedition({ h1, h2, h3 }, season, run_seed, replay_opts)
        if state == nil then
            return false, nil, err or "init_failed"
        end
        count = 1
        if sep == nil then
            return false, state, "node_not_cleared"
        end
        if sep == len then
            return false, nil, "trailing_separator"
        end
        pos = sep + 1
    end

    if state == nil then
        return false, nil, "init_failed"
    end

    while pos <= len do
        local sep = string.find(action_log, ";", pos, true)
        local token = sep and string.sub(action_log, pos, sep - 1) or string.sub(action_log, pos)
        if token == "" then
            return false, nil, "empty_action_token"
        end
        count = count + 1
        if count > max_tokens then
            return false, nil, "too_many_actions"
        end

        if mode == "expedition" then
            if token == "end" then
                local ok, err = M.EndTurn(state)
                if not ok then return false, nil, err end
            else
                local nid = string.match(token, "^node,(%d+)$")
                if nid ~= nil then
                    local ok, err = M.EnterNode(state, tonumber(nid))
                    if not ok then return false, nil, err end
                else
                    local ev = string.match(token, "^ev,([a-z_]+)$")
                    if ev ~= nil then
                        local ok, err = M.ChooseEventOption(state, ev)
                        if not ok then return false, nil, err end
                    else
                        local rel = string.match(token, "^relic,([a-z_]+)$")
                        if rel ~= nil then
                            local ok, err = M.PickRelic(state, rel)
                            if not ok then return false, nil, err end
                        else
                            local mv_h, mv_r, mv_c = string.match(token, "^mv,([a-z]+),(%d+),(%d+)$")
                            if mv_h ~= nil then
                                local ok, err = M.MoveHero(state, mv_h, tonumber(mv_r), tonumber(mv_c))
                                if not ok then return false, nil, err end
                            else
                                local atk_h, atk_r, atk_c = string.match(token, "^atk,([a-z]+),(%d+),(%d+)$")
                                if atk_h ~= nil then
                                    local ok, err = M.HeroBasicAttack(state, atk_h, tonumber(atk_r), tonumber(atk_c))
                                    if not ok then return false, nil, err end
                                else
                                    local ch, ci, cr, cc, cd = string.match(token, "^card,([a-z]+),(%d+),(%d+),(%d+),([NSEW])$")
                                    if ch == nil then
                                        ch, ci, cr, cc = string.match(token, "^card,([a-z]+),(%d+),(%d+),(%d+)$")
                                    end
                                    if ch ~= nil then
                                        local ok, err = M.PlayCard(state, ch, tonumber(ci), tonumber(cr), tonumber(cc), cd)
                                        if not ok then return false, nil, err end
                                    else
                                        local uh, ur, uc, ud = string.match(token, "^ult,([a-z]+),(%d+),(%d+),([NSEW])$")
                                        if uh == nil then
                                            uh, ur, uc = string.match(token, "^ult,([a-z]+),(%d+),(%d+)$")
                                        end
                                        if uh ~= nil then
                                            local ok, err = M.CastUltimate(state, uh, tonumber(ur), tonumber(uc), ud)
                                            if not ok then return false, nil, err end
                                        else
                                            return false, nil, "malformed_action"
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        else
            local relic_id = string.match(token, "^relic,([a-z_]+)$")
            if relic_id ~= nil then
                if mode ~= "endless" then
                    return false, nil, "unexpected_relic"
                end
                local ok, err = M.PickRelic(state, relic_id)
                if not ok then return false, nil, err end
            else
                local rune, rs, cs, dir = string.match(token, "^([a-z]+),(%d+),(%d+),([NSEW])$")
                if rune == nil then
                    rune, rs, cs = string.match(token, "^([a-z]+),(%d+),(%d+)$")
                    dir = nil
                end
                if rune == nil then
                    return false, nil, "malformed_action"
                end
                local ok, err = M.ApplyRune(state, rune, tonumber(rs), tonumber(cs), dir)
                if not ok then return false, nil, err end
            end
        end

        if sep == nil then
            break
        end
        if sep == len then
            return false, nil, "trailing_separator"
        end
        pos = sep + 1
    end

    if mode == "puzzle" then
        if state.status ~= "won" then
            return false, state, "not_won"
        end
        return true, state, "ok"
    elseif mode == "expedition" then
        if state.nodes_cleared < 1 or state.nodes_cleared < claim_id then
            return false, state, "node_not_cleared"
        end
        return true, state, "ok"
    end

    if state.waves_cleared < 1 or state.waves_cleared < claim_id then
        return false, state, "wave_not_cleared"
    end
    return true, state, "ok"
end

function M.UndoMove(state)
    if state == nil or #state.undo_stack == 0 then
        return false, "nothing_to_undo"
    end
    local prev = table.remove(state.undo_stack)
    for k, v in pairs(prev) do
        state[k] = v
    end
    return true, "ok"
end

function M.Reset(state)
    if state == nil then
        return nil
    end
    if state.mode == "puzzle" then
        return M.LoadPuzzle(state.puzzle_id or 1)
    elseif state.mode == "expedition" then
        return M.NewExpedition(state.squad_ids, state.season, state.initial_seed)
    end
    return M.NewEndless(state.initial_seed)
end

function M.GetBoardSnapshot(state)
    return {
        mode = state.mode,
        phase = state.phase,
        status = state.status,
        season = state.season,
        puzzle_id = state.puzzle_id,
        stars = M.GetTrialStars(state),
        wave = state.wave,
        waves_cleared = state.waves_cleared,
        turn = state.turn,
        ap = state.ap,
        max_ap = state.max_ap,
        current_node = state.current_node,
        nodes_cleared = state.nodes_cleared,
        initial_seed = state.initial_seed,
        score = state.score,
        moves_used = state.moves_used,
        par_moves = state.par_moves,
        max_moves = state.max_moves,
        alive_enemies = count_alive_enemies(state),
        alive_heroes = count_alive_heroes(state),
        grid = deep_copy(state.grid),
        heroes = deep_copy(state.heroes),
        squad_ids = deep_copy(state.squad_ids),
        enemies = deep_copy(state.enemies),
        hand = deep_copy(state.hand),
        deck = deep_copy(state.deck),
        constellation = deep_copy(state.constellation),
        event_choices = deep_copy(state.event_choices),
        inventory = deep_copy(state.inventory),
        bonuses = deep_copy(state.bonuses),
        relics = deep_copy(state.relics),
        relic_choices = deep_copy(state.relic_choices),
        last_turn_reactions = deep_copy(state.last_turn_reactions),
        reactions_triggered = deep_copy(state.reactions_triggered),
        action_log = deep_copy(state.action_log),
    }
end

function M.GetSummary(state)
    return {
        mode = state.mode,
        phase = state.phase,
        status = state.status,
        season = state.season,
        puzzle_id = state.puzzle_id,
        stars = M.GetTrialStars(state),
        wave = state.wave,
        waves_cleared = state.waves_cleared,
        nodes_cleared = state.nodes_cleared,
        score = state.score,
        moves_used = state.moves_used,
        par_moves = state.par_moves,
        max_moves = state.max_moves,
        alive_enemies = count_alive_enemies(state),
        alive_heroes = count_alive_heroes(state),
        relic_count = #state.relics,
        reaction_count = #state.reactions_triggered,
    }
end

return M
