-- Pure Lua 5.1 deterministic 6x6 elemental chain engine.
-- Zero DST global dependencies; safe to run standalone under lua5.1.

local M = {}

M.BOARD_SIZE = 6
M.WILDFIRE_CHAIN_LIMIT = 12
M.MAX_ACTION_LOG_LEN = 1024
M.MAX_ACTION_LOG_TOKENS = 64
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

local RELIC_POOL = {
    { id = "ember_lens", name_key = "relic_ember_lens", desc_key = "relic_ember_lens_desc", effect = "flame_bonus" },
    { id = "cryo_prism", name_key = "relic_cryo_prism", desc_key = "relic_cryo_prism_desc", effect = "shatter_bonus" },
    { id = "mason_seal", name_key = "relic_mason_seal", desc_key = "relic_mason_seal_desc", effect = "slam_bonus" },
    { id = "thorn_heart", name_key = "relic_thorn_heart", desc_key = "relic_thorn_heart_desc", effect = "extra_vine" },
    { id = "rift_magnet", name_key = "relic_rift_magnet", desc_key = "relic_rift_magnet_desc", effect = "extra_rift" },
    { id = "campfire_aura", name_key = "relic_campfire_aura", desc_key = "relic_campfire_aura_desc", effect = "campfire_aura" },
}

local RUNE_CATALOG = {
    { id = "flame", name_key = "rune_flame", desc_key = "rune_flame_desc", directional = false },
    { id = "frost", name_key = "rune_frost", desc_key = "rune_frost_desc", directional = false },
    { id = "wall", name_key = "rune_wall", desc_key = "rune_wall_desc", directional = false },
    { id = "vine", name_key = "rune_vine", desc_key = "rune_vine_desc", directional = false },
    { id = "rift", name_key = "rune_rift", desc_key = "rune_rift_desc", directional = true },
}

local REACTION_CATALOG = {
    { id = "wildfire_spread", name_key = "reaction_wildfire_spread", desc_key = "reaction_wildfire_spread_desc" },
    { id = "vine_detonation", name_key = "reaction_vine_detonation", desc_key = "reaction_vine_detonation_desc" },
    { id = "frost_shatter", name_key = "reaction_frost_shatter", desc_key = "reaction_frost_shatter_desc" },
    { id = "steam_cloud", name_key = "reaction_steam_cloud", desc_key = "reaction_steam_cloud_desc" },
    { id = "rift_chasm_kill", name_key = "reaction_rift_chasm_kill", desc_key = "reaction_rift_chasm_kill_desc" },
    { id = "rift_wall_slam", name_key = "reaction_rift_wall_slam", desc_key = "reaction_rift_wall_slam_desc" },
}

local ENEMY_KINDS = { "shade", "frostling", "briar_husk", "ember_warden" }

-- Park-Miller LCG safe within IEEE-754 double precision (max product ~3.6e13 << 2^53).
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

local function make_empty_grid()
    local grid = {}
    for r = 1, M.BOARD_SIZE do
        grid[r] = {}
        for c = 1, M.BOARD_SIZE do
            grid[r][c] = { type = "empty", burning = false }
        end
    end
    return grid
end

local function new_enemy(id, kind, r, c, hp)
    return {
        id = id,
        name = "enemy_" .. kind,
        kind = kind,
        row = r,
        col = c,
        hp = hp,
        max_hp = hp,
        frozen = 0,
        stunned = 0,
        burning = 0,
        blinded = 0,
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

local function count_alive_enemies(state)
    local n = 0
    for i = 1, #state.enemies do
        if state.enemies[i].hp > 0 then
            n = n + 1
        end
    end
    return n
end

local function cell_key(r, c)
    return r * 10 + c
end

local function record_reaction(state, turn_reactions, seen_map, reaction_id, score_value)
    local bonus = 0
    if state.bonuses.score_bonus and state.bonuses.score_bonus > 0 then
        bonus = state.bonuses.score_bonus
    end
    state.score = state.score + score_value + bonus
    if not seen_map[reaction_id] then
        seen_map[reaction_id] = true
        table.insert(turn_reactions, reaction_id)
        table.insert(state.reactions_triggered, reaction_id)
    end
end

local function deal_damage(enemy, dmg)
    if enemy == nil or enemy.hp <= 0 or dmg <= 0 then
        return 0
    end
    enemy.hp = enemy.hp - dmg
    if enemy.hp < 0 then
        enemy.hp = 0
    end
    return dmg
end

local function maybe_shatter(state, enemy, turn_reactions, seen_map, touched_status, base_bonus)
    if enemy == nil or enemy.hp <= 0 or enemy.frozen <= 0 then
        return false
    end
    local shatter_dmg = (base_bonus or 0) + 2 + (state.bonuses.shatter_bonus or 0)
    deal_damage(enemy, shatter_dmg)
    enemy.frozen = 0
    enemy.stunned = math.max(enemy.stunned, 1)
    touched_status[enemy.id] = true
    record_reaction(state, turn_reactions, seen_map, "frost_shatter", 180)
    return true
end

local function is_adjacent_or_same(r1, c1, r2, c2)
    local dr = math.abs(r1 - r2)
    local dc = math.abs(c1 - c2)
    return dr + dc <= 1
end

local function apply_steam_cloud(state, r, c, turn_reactions, seen_map, touched_status)
    state.grid[r][c] = { type = "steam", burning = false }
    record_reaction(state, turn_reactions, seen_map, "steam_cloud", 120)
    for i = 1, #state.enemies do
        local e = state.enemies[i]
        if e.hp > 0 and is_adjacent_or_same(r, c, e.row, e.col) then
            deal_damage(e, 1)
            e.blinded = 2
            touched_status[e.id] = true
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
        local det_dmg = 2 + (state.bonuses.flame_bonus or 0)
        record_reaction(state, turn_reactions, seen_map, "vine_detonation", 140)
        for i = 1, #chain do
            local vr, vc = chain[i][1], chain[i][2]
            for j = 1, #state.enemies do
                local e = state.enemies[j]
                if e.hp > 0 and is_adjacent_or_same(vr, vc, e.row, e.col) then
                    deal_damage(e, det_dmg)
                    e.burning = 2
                    touched_status[e.id] = true
                end
            end
            state.grid[vr][vc] = { type = "empty", burning = false }
        end
    end

    return #chain
end

local function make_base_state(mode, seed)
    local norm_seed = normalize_seed(seed)
    return {
        mode = mode,
        phase = "playing", -- "playing" | "relic_draft"
        status = "playing", -- "playing" | "won" | "lost"
        puzzle_id = nil,
        wave = 1,
        waves_cleared = 0,
        score = 0,
        moves_used = 0,
        par_moves = 0,
        max_moves = 6,
        initial_seed = norm_seed,
        rng_seed = norm_seed,
        grid = make_empty_grid(),
        enemies = {},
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
        puzzle_id = state.puzzle_id,
        wave = state.wave,
        waves_cleared = state.waves_cleared,
        score = state.score,
        moves_used = state.moves_used,
        par_moves = state.par_moves,
        max_moves = state.max_moves,
        initial_seed = state.initial_seed,
        rng_seed = state.rng_seed,
        grid = deep_copy(state.grid),
        enemies = deep_copy(state.enemies),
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

function M.CopyState(state)
    local copy = copy_state_for_undo(state)
    copy.undo_stack = deep_copy(state.undo_stack)
    return copy
end

local PUZZLE_DEFS = {
    {
        id = 1,
        title_key = "puzzle_1_title",
        hint_key = "puzzle_1_hint",
        par_moves = 1,
        max_moves = 1,
        inventory = { rift = 1 },
        tiles = {
            { 3, 4, "chasm", false },
        },
        enemies = {
            { id = "e1", kind = "shade", row = 3, col = 3, hp = 3 },
        },
        solution = {
            { rune = "rift", row = 3, col = 3, dir = "E" },
        },
    },
    {
        id = 2,
        title_key = "puzzle_2_title",
        hint_key = "puzzle_2_hint",
        par_moves = 1,
        max_moves = 1,
        inventory = { rift = 1 },
        tiles = {
            { 3, 4, "wall", false },
        },
        enemies = {
            { id = "e1", kind = "ember_warden", row = 3, col = 3, hp = 2 },
        },
        solution = {
            { rune = "rift", row = 3, col = 3, dir = "E" },
        },
    },
    {
        id = 3,
        title_key = "puzzle_3_title",
        hint_key = "puzzle_3_hint",
        par_moves = 1,
        max_moves = 1,
        inventory = { flame = 1 },
        tiles = {
            { 3, 2, "vine", false },
            { 3, 3, "vine", false },
            { 3, 4, "vine", false },
        },
        enemies = {
            { id = "e1", kind = "shade", row = 2, col = 2, hp = 2 },
            { id = "e2", kind = "briar_husk", row = 4, col = 4, hp = 2 },
        },
        solution = {
            { rune = "flame", row = 3, col = 2 },
        },
    },
    {
        id = 4,
        title_key = "puzzle_4_title",
        hint_key = "puzzle_4_hint",
        par_moves = 2,
        max_moves = 2,
        inventory = { frost = 1, flame = 1 },
        tiles = {},
        enemies = {
            { id = "e1", kind = "briar_husk", row = 3, col = 3, hp = 3 },
        },
        solution = {
            { rune = "frost", row = 3, col = 3 },
            { rune = "flame", row = 3, col = 3 },
        },
    },
    {
        id = 5,
        title_key = "puzzle_5_title",
        hint_key = "puzzle_5_hint",
        par_moves = 2,
        max_moves = 2,
        inventory = { frost = 1, flame = 1 },
        tiles = {},
        enemies = {
            { id = "e1", kind = "shade", row = 2, col = 3, hp = 1 },
            { id = "e2", kind = "frostling", row = 3, col = 4, hp = 1 },
        },
        solution = {
            { rune = "frost", row = 3, col = 3 },
            { rune = "flame", row = 3, col = 3 },
        },
    },
    {
        id = 6,
        title_key = "puzzle_6_title",
        hint_key = "puzzle_6_hint",
        par_moves = 2,
        max_moves = 2,
        inventory = { vine = 1, flame = 1 },
        tiles = {
            { 2, 4, "vine", false },
        },
        enemies = {
            { id = "e1", kind = "shade", row = 3, col = 3, hp = 2 },
            { id = "e2", kind = "shade", row = 3, col = 5, hp = 2 },
        },
        solution = {
            { rune = "vine", row = 3, col = 4 },
            { rune = "flame", row = 3, col = 4 },
        },
    },
}

function M.GetPuzzles()
    return deep_copy(PUZZLE_DEFS)
end

function M.GetAvailableRelics()
    return deep_copy(RELIC_POOL)
end

function M.GetRunesCatalog()
    return deep_copy(RUNE_CATALOG)
end

function M.GetReactionsCatalog()
    return deep_copy(REACTION_CATALOG)
end

function M.LoadPuzzle(id)
    local def = nil
    for i = 1, #PUZZLE_DEFS do
        if PUZZLE_DEFS[i].id == id then
            def = PUZZLE_DEFS[i]
            break
        end
    end
    if def == nil then
        return nil, "invalid_puzzle"
    end

    local state = make_base_state("puzzle", id * 101)
    state.puzzle_id = def.id
    state.par_moves = def.par_moves
    state.max_moves = def.max_moves
    for k, v in pairs(def.inventory) do
        state.inventory[k] = v
    end
    for i = 1, #def.tiles do
        local t = def.tiles[i]
        state.grid[t[1]][t[2]] = { type = t[3], burning = t[4] == true }
    end
    for i = 1, #def.enemies do
        local e = def.enemies[i]
        table.insert(state.enemies, new_enemy(e.id, e.kind, e.row, e.col, e.hp))
    end
    return state
end

local function spawn_endless_wave(state)
    state.grid = make_empty_grid()
    state.enemies = {}
    state.moves_used = 0
    state.last_turn_reactions = {}
    state.undo_stack = {}
    state.phase = "playing"
    state.status = "playing"

    local w = state.wave
    state.max_moves = 5 + math.min(w, 5) + (state.bonuses.extra_moves or 0)
    -- Scale base rune pool with wave so extra moves from campfire_aura remain usable on Wave 3+.
    state.inventory = {
        flame = 2 + math.floor(w / 2),
        frost = 2 + math.floor((w - 1) / 2),
        wall = 1 + math.floor(w / 3),
        vine = 1 + math.floor(w / 2) + (state.bonuses.extra_vine or 0),
        rift = 2 + math.floor((w + 1) / 2) + (state.bonuses.extra_rift or 0),
    }

    -- Place deterministic terrain features (chasm, wall, vine).
    local chasm_r = rand_int(state, 2, 5)
    local chasm_c = rand_int(state, 2, 5)
    state.grid[chasm_r][chasm_c] = { type = "chasm", burning = false }

    local placed_wall = false
    for _ = 1, 10 do
        local wr = rand_int(state, 1, M.BOARD_SIZE)
        local wc = rand_int(state, 1, M.BOARD_SIZE)
        if state.grid[wr][wc].type == "empty" then
            state.grid[wr][wc] = { type = "wall", burning = false }
            placed_wall = true
            break
        end
    end
    if not placed_wall then
        state.grid[1][1] = { type = "wall", burning = false }
    end

    local vine_count = math.min(2 + math.floor(w / 2), 4)
    local v_placed = 0
    for _ = 1, 20 do
        if v_placed >= vine_count then
            break
        end
        local vr = rand_int(state, 2, 5)
        local vc = rand_int(state, 2, 5)
        if state.grid[vr][vc].type == "empty" then
            state.grid[vr][vc] = { type = "vine", burning = false }
            v_placed = v_placed + 1
        end
    end

    -- Spawn enemies scaled modestly by wave index.
    local enemy_count = math.min(1 + w, 5)
    local spawned = 0
    for attempt = 1, 40 do
        if spawned >= enemy_count then
            break
        end
        local er = rand_int(state, 1, M.BOARD_SIZE)
        local ec = rand_int(state, 1, M.BOARD_SIZE)
        if state.grid[er][ec].type == "empty" and find_enemy_at(state, er, ec) == nil then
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

local function roll_relic_choices(state)
    local indices = {}
    for i = 1, #RELIC_POOL do
        indices[i] = i
    end
    -- Deterministic Fisher-Yates shuffle.
    for i = #indices, 2, -1 do
        local j = rand_int(state, 1, i)
        indices[i], indices[j] = indices[j], indices[i]
    end
    local choices = {}
    for i = 1, 3 do
        table.insert(choices, deep_copy(RELIC_POOL[indices[i]]))
    end
    state.relic_choices = choices
end

function M.NewEndless(seed)
    local state = make_base_state("endless", seed or 4242)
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
                    deal_damage(e, 1)
                end
                e.burning = e.burning - 1
            end
        end
    end
end

function M.ApplyRune(state, rune, r, c, dir)
    if state == nil then
        return false, "invalid_state", {}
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

    -- Validate placement rules before mutating state.
    if rune == "flame" or rune == "frost" then
        if tile.type == "chasm" or tile.type == "wall" then
            return false, "blocked_tile", {}
        end
    elseif rune == "wall" or rune == "vine" then
        if target_enemy ~= nil then
            return false, "occupied", {}
        end
        if tile.type ~= "empty" and tile.type ~= "steam" then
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

    -- Save snapshot for undo before applying action.
    table.insert(state.undo_stack, copy_state_for_undo(state))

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
                deal_damage(target_enemy, flame_dmg)
                target_enemy.burning = 2
                touched_status[target_enemy.id] = true
            end
        end

        if tile.type == "frost" then
            apply_steam_cloud(state, r, c, turn_reactions, seen_map, touched_status)
        elseif tile.type == "vine" then
            trigger_vine_chain(state, r, c, turn_reactions, seen_map, touched_status)
        elseif tile.type == "empty" or tile.type == "steam" then
            state.grid[r][c] = { type = "flame", burning = false }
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
        elseif target_enemy == nil and (tile.type == "empty" or tile.type == "steam") then
            state.grid[r][c] = { type = "frost", burning = false }
        end

    elseif rune == "wall" then
        state.grid[r][c] = { type = "wall", burning = false }

    elseif rune == "vine" then
        state.grid[r][c] = { type = "vine", burning = false }
        for d = 1, #ORTHO_DIRS do
            local nr = r + ORTHO_DIRS[d][1]
            local nc = c + ORTHO_DIRS[d][2]
            if M.InBounds(nr, nc) and state.grid[nr][nc].type == "flame" then
                trigger_vine_chain(state, r, c, turn_reactions, seen_map, touched_status)
                break
            end
        end

    elseif rune == "rift" then
        local nr = r + dir_spec.dr
        local nc = c + dir_spec.dc
        local slam_bonus = state.bonuses.slam_bonus or 0

        if not M.InBounds(nr, nc) then
            deal_damage(target_enemy, 1 + slam_bonus)
            target_enemy.stunned = math.max(target_enemy.stunned, 1)
            touched_status[target_enemy.id] = true
            record_reaction(state, turn_reactions, seen_map, "rift_wall_slam", 130)
            maybe_shatter(state, target_enemy, turn_reactions, seen_map, touched_status, 0)
        else
            local dest_tile = state.grid[nr][nc]
            local blocker = find_enemy_at(state, nr, nc)

            if dest_tile.type == "chasm" then
                target_enemy.row = nr
                target_enemy.col = nc
                target_enemy.hp = 0
                record_reaction(state, turn_reactions, seen_map, "rift_chasm_kill", 250)
            elseif dest_tile.type == "wall" then
                deal_damage(target_enemy, 2 + slam_bonus)
                target_enemy.stunned = math.max(target_enemy.stunned, 1)
                touched_status[target_enemy.id] = true
                record_reaction(state, turn_reactions, seen_map, "rift_wall_slam", 160)
                maybe_shatter(state, target_enemy, turn_reactions, seen_map, touched_status, 0)
            elseif blocker ~= nil then
                local col_dmg = 1 + slam_bonus
                deal_damage(target_enemy, col_dmg)
                deal_damage(blocker, col_dmg)
                target_enemy.stunned = math.max(target_enemy.stunned, 1)
                blocker.stunned = math.max(blocker.stunned, 1)
                touched_status[target_enemy.id] = true
                touched_status[blocker.id] = true
                record_reaction(state, turn_reactions, seen_map, "rift_wall_slam", 150)
                maybe_shatter(state, target_enemy, turn_reactions, seen_map, touched_status, 0)
                maybe_shatter(state, blocker, turn_reactions, seen_map, touched_status, 0)
            else
                target_enemy.row = nr
                target_enemy.col = nc
                if dest_tile.type == "flame" then
                    deal_damage(target_enemy, 1 + (state.bonuses.flame_bonus or 0))
                    target_enemy.burning = 2
                    touched_status[target_enemy.id] = true
                elseif dest_tile.type == "vine" and dest_tile.burning then
                    trigger_vine_chain(state, nr, nc, turn_reactions, seen_map, touched_status)
                elseif dest_tile.type == "frost" then
                    target_enemy.frozen = 2
                    target_enemy.burning = 0
                    touched_status[target_enemy.id] = true
                end
            end
        end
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

function M.PickRelic(state, relic_id)
    if state == nil or state.mode ~= "endless" or state.phase ~= "relic_draft" then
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
    if chosen.effect == "flame_bonus" then
        state.bonuses.flame_bonus = state.bonuses.flame_bonus + 1
    elseif chosen.effect == "shatter_bonus" then
        state.bonuses.shatter_bonus = state.bonuses.shatter_bonus + 1
    elseif chosen.effect == "slam_bonus" then
        state.bonuses.slam_bonus = state.bonuses.slam_bonus + 1
    elseif chosen.effect == "extra_vine" then
        state.bonuses.extra_vine = state.bonuses.extra_vine + 1
    elseif chosen.effect == "extra_rift" then
        state.bonuses.extra_rift = state.bonuses.extra_rift + 1
    elseif chosen.effect == "campfire_aura" then
        state.bonuses.extra_moves = state.bonuses.extra_moves + 1
        state.bonuses.score_bonus = state.bonuses.score_bonus + 30
    end

    state.relic_choices = {}
    state.wave = state.wave + 1
    spawn_endless_wave(state)
    return true, "ok"
end

function M.SerializeActionLog(state)
    if type(state) ~= "table" or type(state.action_log) ~= "table" then
        return nil, "invalid_state"
    end
    if #state.action_log > M.MAX_ACTION_LOG_TOKENS then
        return nil, "too_many_actions"
    end
    local encoded = table.concat(state.action_log, ";")
    if #encoded > M.MAX_ACTION_LOG_LEN then
        return nil, "log_too_long"
    end
    return encoded, "ok"
end

function M.VerifyCompletion(mode, puzzle_id, action_log, run_seed)
    if mode ~= "puzzle" and mode ~= "endless" then
        return false, nil, "invalid_mode"
    end
    if not is_finite_int(puzzle_id) then
        return false, nil, "invalid_id"
    end
    if mode == "puzzle" then
        if puzzle_id < 1 or puzzle_id > #PUZZLE_DEFS then
            return false, nil, "invalid_id"
        end
    else
        if puzzle_id < 1 or puzzle_id > M.MAX_ENDLESS_WAVE_CLAIM then
            return false, nil, "invalid_id"
        end
        if not is_finite_int(run_seed) or run_seed < 1 or run_seed >= RNG_MOD then
            return false, nil, "invalid_seed"
        end
    end

    if type(action_log) ~= "string" or #action_log == 0 or #action_log > M.MAX_ACTION_LOG_LEN then
        return false, nil, "invalid_action_log"
    end

    local state = (mode == "puzzle") and M.LoadPuzzle(puzzle_id) or M.NewEndless(run_seed)
    if state == nil then
        return false, nil, "init_failed"
    end

    local count = 0
    local pos = 1
    local len = #action_log
    while pos <= len do
        local sep = string.find(action_log, ";", pos, true)
        local token = sep and string.sub(action_log, pos, sep - 1) or string.sub(action_log, pos)
        if token == "" then
            return false, nil, "empty_action_token"
        end
        count = count + 1
        if count > M.MAX_ACTION_LOG_TOKENS then
            return false, nil, "too_many_actions"
        end

        local relic_id = string.match(token, "^relic,([a-z_]+)$")
        if relic_id ~= nil then
            if mode ~= "endless" then
                return false, nil, "unexpected_relic"
            end
            local ok, err = M.PickRelic(state, relic_id)
            if not ok then
                return false, nil, err
            end
        else
            local rune, rs, cs, dir = string.match(token, "^([a-z]+),(%d+),(%d+),([NSEW])$")
            if rune == nil then
                rune, rs, cs = string.match(token, "^([a-z]+),(%d+),(%d+)$")
                dir = nil
            end
            if rune == nil then
                return false, nil, "malformed_action"
            end
            local r = tonumber(rs)
            local c = tonumber(cs)
            local ok, err = M.ApplyRune(state, rune, r, c, dir)
            if not ok then
                return false, nil, err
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
    end

    if state.waves_cleared < 1 or state.waves_cleared < puzzle_id then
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
    end
    return M.NewEndless(state.initial_seed)
end

function M.GetBoardSnapshot(state)
    return {
        mode = state.mode,
        phase = state.phase,
        status = state.status,
        puzzle_id = state.puzzle_id,
        wave = state.wave,
        waves_cleared = state.waves_cleared,
        initial_seed = state.initial_seed,
        score = state.score,
        moves_used = state.moves_used,
        par_moves = state.par_moves,
        max_moves = state.max_moves,
        alive_enemies = count_alive_enemies(state),
        grid = deep_copy(state.grid),
        enemies = deep_copy(state.enemies),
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
        puzzle_id = state.puzzle_id,
        wave = state.wave,
        waves_cleared = state.waves_cleared,
        score = state.score,
        moves_used = state.moves_used,
        par_moves = state.par_moves,
        max_moves = state.max_moves,
        alive_enemies = count_alive_enemies(state),
        relic_count = #state.relics,
        reaction_count = #state.reactions_triggered,
    }
end

return M
