-- Pure Lua 5.1 data catalog for Shattered Realms: Campfire Astrolabe v1.0.0.
-- Defines 5 SR Heroes, 18 Tactical Cards, 10 Relics, 4 DST Seasons, 6 Enemies + Boss,
-- 8 Constellation Nodes, and 8 Par-scored Elemental Alchemy Trials (24 stars).

local M = {}

M.HERO_ORDER = { "hakuto", "sekien", "shadow", "aoiro", "kaijin" }

M.HEROES = {
    hakuto = {
        id = "hakuto",
        name_key = "hero_hakuto_name",
        title_key = "hero_hakuto_title",
        role_key = "hero_hakuto_role",
        ult_key = "hero_hakuto_ult",
        ult_desc_key = "hero_hakuto_ult_desc",
        sprite = "hero_hakuto.tex",
        element = "frost",
        max_hp = 14,
        atk = 3,
        move = 2,
        range = 3,
        phoenix = false,
        starter_cards = { "glacial_lance", "frost_nova", "hearth_mending" },
    },
    sekien = {
        id = "sekien",
        name_key = "hero_sekien_name",
        title_key = "hero_sekien_title",
        role_key = "hero_sekien_role",
        ult_key = "hero_sekien_ult",
        ult_desc_key = "hero_sekien_ult_desc",
        sprite = "hero_sekien.tex",
        element = "flame",
        max_hp = 13,
        atk = 4,
        move = 2,
        range = 2,
        phoenix = true,
        starter_cards = { "ember_bolt", "solar_flare", "wildfire_seed" },
    },
    shadow = {
        id = "shadow",
        name_key = "hero_shadow_name",
        title_key = "hero_shadow_title",
        role_key = "hero_shadow_role",
        ult_key = "hero_shadow_ult",
        ult_desc_key = "hero_shadow_ult_desc",
        sprite = "hero_shadow.tex",
        element = "rift",
        max_hp = 12,
        atk = 5,
        move = 3,
        range = 1,
        phoenix = false,
        starter_cards = { "shadow_step", "rift_shove", "void_pull" },
    },
    aoiro = {
        id = "aoiro",
        name_key = "hero_aoiro_name",
        title_key = "hero_aoiro_title",
        role_key = "hero_aoiro_role",
        ult_key = "hero_aoiro_ult",
        ult_desc_key = "hero_aoiro_ult_desc",
        sprite = "hero_aoiro.tex",
        element = "vine",
        max_hp = 12,
        atk = 3,
        move = 2,
        range = 4,
        phoenix = false,
        starter_cards = { "thorn_snare", "venom_volley", "bramble_barrage" },
    },
    kaijin = {
        id = "kaijin",
        name_key = "hero_kaijin_name",
        title_key = "hero_kaijin_title",
        role_key = "hero_kaijin_role",
        ult_key = "hero_kaijin_ult",
        ult_desc_key = "hero_kaijin_ult_desc",
        sprite = "hero_kaijin.tex",
        element = "ash",
        max_hp = 13,
        atk = 3,
        move = 2,
        range = 3,
        phoenix = false,
        starter_cards = { "ash_veil", "basalt_pillar", "astral_surge" },
    },
}

M.SEASONS = {
    autumn = {
        id = "autumn",
        name_key = "season_autumn_name",
        desc_key = "season_autumn_desc",
        sprite = "season_autumn.tex",
        turn1_bonus_ap = 1,
        frost_bonus = 0,
        burn_bonus = 0,
        vine_boost = false,
        score_mult = 1.1,
    },
    winter = {
        id = "winter",
        name_key = "season_winter_name",
        desc_key = "season_winter_desc",
        sprite = "season_winter.tex",
        turn1_bonus_ap = 0,
        frost_bonus = 1,
        burn_bonus = 0,
        vine_boost = false,
        score_mult = 1.0,
    },
    spring = {
        id = "spring",
        name_key = "season_spring_name",
        desc_key = "season_spring_desc",
        sprite = "season_spring.tex",
        turn1_bonus_ap = 0,
        frost_bonus = 0,
        burn_bonus = 0,
        vine_boost = true,
        score_mult = 1.0,
    },
    summer = {
        id = "summer",
        name_key = "season_summer_name",
        desc_key = "season_summer_desc",
        sprite = "season_summer.tex",
        turn1_bonus_ap = 0,
        frost_bonus = 0,
        burn_bonus = 1,
        vine_boost = false,
        score_mult = 1.0,
    },
}

M.SEASON_ORDER = { "autumn", "winter", "spring", "summer" }

-- 18 Tactical Cards for Mode 1 Expedition Roguelike.
M.CARDS = {
    { id = "ember_bolt", cost = 1, kind = "attack", element = "flame", range = 3, dmg = 3, burn = 2, target = "enemy", icon = "card_attack.tex" },
    { id = "wildfire_seed", cost = 1, kind = "tactic", element = "vine", range = 4, dmg = 1, target = "tile", icon = "card_tactic.tex" },
    { id = "glacial_lance", cost = 1, kind = "attack", element = "frost", range = 3, dmg = 2, frost = 2, target = "enemy", icon = "card_attack.tex" },
    { id = "frost_nova", cost = 2, kind = "skill", element = "frost", range = 3, dmg = 2, frost = 2, aoe = 1, target = "any", icon = "card_skill.tex" },
    { id = "thorn_snare", cost = 1, kind = "skill", element = "vine", range = 4, dmg = 2, poison = 2, root = 1, target = "any", icon = "card_skill.tex" },
    { id = "venom_volley", cost = 1, kind = "attack", element = "vine", range = 4, dmg = 2, poison = 3, target = "enemy", icon = "card_attack.tex" },
    { id = "rift_shove", cost = 1, kind = "tactic", element = "rift", range = 4, dmg = 1, push = 1, target = "enemy", icon = "card_tactic.tex" },
    { id = "void_pull", cost = 1, kind = "tactic", element = "rift", range = 4, dmg = 1, pull = 1, target = "enemy", icon = "card_tactic.tex" },
    { id = "basalt_pillar", cost = 1, kind = "tactic", element = "wall", range = 4, shield = 3, target = "empty", icon = "card_tactic.tex" },
    { id = "highland_shift", cost = 1, kind = "tactic", element = "wall", range = 4, target = "any", icon = "card_tactic.tex" },
    { id = "shadow_step", cost = 1, kind = "tactic", element = "rift", range = 3, vuln = 2, target = "empty", icon = "card_tactic.tex" },
    { id = "ash_veil", cost = 1, kind = "skill", element = "ash", range = 3, shield = 4, blind = 2, target = "any", icon = "card_skill.tex" },
    { id = "hearth_mending", cost = 1, kind = "skill", element = "flame", range = 4, heal = 4, cleanse = true, target = "ally", icon = "card_skill.tex" },
    { id = "astral_surge", cost = 1, kind = "skill", element = "ash", range = 0, ult = 35, draw = 1, target = "self", icon = "card_ult.tex" },
    { id = "solar_flare", cost = 2, kind = "attack", element = "flame", range = 3, dmg = 3, burn = 2, aoe = 1, target = "any", icon = "card_attack.tex" },
    { id = "cryo_shatter", cost = 2, kind = "attack", element = "frost", range = 3, dmg = 4, shatter_mult = 2, target = "enemy", icon = "card_attack.tex" },
    { id = "bramble_barrage", cost = 2, kind = "skill", element = "vine", range = 4, dmg = 2, poison = 2, aoe = 1, target = "any", icon = "card_skill.tex" },
    { id = "world_tree_blessing", cost = 2, kind = "skill", element = "ash", range = 4, heal = 2, shield = 2, target = "any", icon = "card_ult.tex" },
}

M.CARD_MAP = {}
for i = 1, #M.CARDS do
    M.CARD_MAP[M.CARDS[i].id] = M.CARDS[i]
end

-- 10 Relics (shared across Expedition & Endless).
M.RELICS = {
    { id = "ember_lens", name_key = "relic_ember_lens", desc_key = "relic_ember_lens_desc", sprite = "relic_ember_lens.tex", effect = "flame_bonus" },
    { id = "cryo_prism", name_key = "relic_cryo_prism", desc_key = "relic_cryo_prism_desc", sprite = "relic_cryo_prism.tex", effect = "shatter_bonus" },
    { id = "mason_seal", name_key = "relic_mason_seal", desc_key = "relic_mason_seal_desc", sprite = "relic_mason_seal.tex", effect = "slam_bonus" },
    { id = "thorn_heart", name_key = "relic_thorn_heart", desc_key = "relic_thorn_heart_desc", sprite = "relic_thorn_heart.tex", effect = "extra_vine" },
    { id = "rift_magnet", name_key = "relic_rift_magnet", desc_key = "relic_rift_magnet_desc", sprite = "relic_rift_magnet.tex", effect = "extra_rift" },
    { id = "campfire_aura", name_key = "relic_campfire_aura", desc_key = "relic_campfire_aura_desc", sprite = "relic_campfire_aura.tex", effect = "campfire_aura" },
    { id = "moon_dial", name_key = "relic_moon_dial", desc_key = "relic_moon_dial_desc", sprite = "relic_moon_dial.tex", effect = "extra_draw" },
    { id = "phoenix_feather", name_key = "relic_phoenix_feather", desc_key = "relic_phoenix_feather_desc", sprite = "relic_phoenix_feather.tex", effect = "post_heal" },
    { id = "shadow_censer", name_key = "relic_shadow_censer", desc_key = "relic_shadow_censer_desc", sprite = "relic_shadow_censer.tex", effect = "start_vuln" },
    { id = "world_seed", name_key = "relic_world_seed", desc_key = "relic_world_seed_desc", sprite = "relic_world_seed.tex", effect = "start_ult" },
}

M.RELIC_MAP = {}
for i = 1, #M.RELICS do
    M.RELIC_MAP[M.RELICS[i].id] = M.RELICS[i]
end

M.ENEMY_TEMPLATES = {
    shade = { kind = "shade", hp = 7, atk = 2, move = 2, range = 1, sprite = "enemy_shade.tex" },
    frostling = { kind = "frostling", hp = 8, atk = 2, move = 1, range = 3, sprite = "enemy_frostling.tex", applies = "frost" },
    briar_husk = { kind = "briar_husk", hp = 10, atk = 3, move = 1, range = 1, sprite = "enemy_briar_husk.tex", applies = "root" },
    ember_warden = { kind = "ember_warden", hp = 11, atk = 3, move = 1, range = 2, sprite = "enemy_ember_warden.tex", applies = "burn" },
    hound_wraith = { kind = "hound_wraith", hp = 7, atk = 3, move = 3, range = 1, sprite = "enemy_hound_wraith.tex", applies = "vuln" },
    clockwork_rook = { kind = "clockwork_rook", hp = 12, atk = 4, move = 2, range = 2, sprite = "enemy_clockwork_rook.tex" },
    shadow_colossus = { kind = "shadow_colossus", hp = 26, atk = 4, move = 1, range = 2, is_boss = true, sprite = "boss_shadow_colossus.tex", applies = "vuln" },
}

-- 8-Node Constant Constellation Map for Expedition Mode.
M.CONSTELLATION_NODES = {
    {
        id = 1,
        type = "SKIRMISH",
        icon = "node_skirmish.tex",
        title_key = "node_1_title",
        tiles = { { 2, 2, "stone" }, { 4, 2, "vine" }, { 3, 5, "chasm" }, { 5, 3, "world_tree" } },
        enemies = {
            { kind = "shade", row = 2, col = 5, hp = 6 },
            { kind = "briar_husk", row = 4, col = 5, hp = 8 },
        },
    },
    {
        id = 2,
        type = "EVENT",
        icon = "node_event.tex",
        title_key = "node_2_title",
        choices = {
            { id = "event_heal", label_key = "event_choice_heal", desc_key = "event_choice_heal_desc" },
            { id = "event_card", label_key = "event_choice_card", desc_key = "event_choice_card_desc" },
        },
    },
    {
        id = 3,
        type = "SKIRMISH",
        icon = "node_skirmish.tex",
        title_key = "node_3_title",
        tiles = { { 2, 3, "frost" }, { 3, 2, "stone" }, { 4, 4, "wall" }, { 5, 5, "chasm" } },
        enemies = {
            { kind = "frostling", row = 2, col = 5, hp = 8 },
            { kind = "hound_wraith", row = 3, col = 5, hp = 7 },
            { kind = "shade", row = 5, col = 4, hp = 6 },
        },
    },
    {
        id = 4,
        type = "CAMPFIRE_REST",
        icon = "node_campfire.tex",
        title_key = "node_4_title",
        choices = {
            { id = "rest_heal", label_key = "rest_choice_heal", desc_key = "rest_choice_heal_desc" },
            { id = "rest_temper", label_key = "rest_choice_temper", desc_key = "rest_choice_temper_desc" },
        },
    },
    {
        id = 5,
        type = "ELITE",
        icon = "node_elite.tex",
        title_key = "node_5_title",
        tiles = { { 2, 2, "stone" }, { 4, 2, "stone" }, { 3, 4, "vine" }, { 2, 4, "vine" }, { 5, 5, "chasm" }, { 3, 1, "world_tree" } },
        enemies = {
            { kind = "clockwork_rook", row = 3, col = 5, hp = 12 },
            { kind = "ember_warden", row = 2, col = 6, hp = 10 },
            { kind = "frostling", row = 5, col = 4, hp = 8 },
        },
    },
    {
        id = 6,
        type = "RELIC",
        icon = "node_relic.tex",
        title_key = "node_6_title",
    },
    {
        id = 7,
        type = "ELITE",
        icon = "node_elite.tex",
        title_key = "node_7_title",
        tiles = { { 2, 3, "stone" }, { 4, 3, "stone" }, { 3, 3, "rift" }, { 2, 5, "chasm" }, { 5, 4, "vine" }, { 4, 4, "vine" } },
        enemies = {
            { kind = "hound_wraith", row = 2, col = 4, hp = 9 },
            { kind = "ember_warden", row = 3, col = 6, hp = 12 },
            { kind = "briar_husk", row = 5, col = 5, hp = 11 },
        },
    },
    {
        id = 8,
        type = "BOSS",
        icon = "node_boss.tex",
        title_key = "node_8_title",
        tiles = { { 2, 2, "stone" }, { 5, 2, "stone" }, { 3, 1, "world_tree" }, { 3, 4, "vine" }, { 4, 4, "vine" }, { 1, 5, "chasm" }, { 6, 5, "chasm" } },
        enemies = {
            { kind = "shadow_colossus", row = 3, col = 5, hp = 26, is_boss = true },
            { kind = "shade", row = 2, col = 6, hp = 7 },
            { kind = "frostling", row = 5, col = 6, hp = 7 },
        },
    },
}

-- 8 Deterministic Handcrafted Par-Scored Elemental Alchemy Trials (24 stars total).
M.PUZZLES = {
    {
        id = 1,
        title_key = "puzzle_1_title",
        hint_key = "puzzle_1_hint",
        par_moves = 1,
        max_moves = 2,
        inventory = { rift = 1, wall = 1 },
        tiles = {
            { 3, 4, "chasm", false },
            { 2, 2, "stone", false },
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
        max_moves = 2,
        inventory = { rift = 1, flame = 1 },
        tiles = {
            { 3, 4, "wall", false },
            { 4, 2, "stone", false },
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
        max_moves = 2,
        inventory = { flame = 1, vine = 1 },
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
        max_moves = 3,
        inventory = { frost = 1, flame = 1, wall = 1 },
        tiles = {
            { 2, 3, "stone", false },
        },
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
        max_moves = 3,
        inventory = { frost = 1, flame = 1, vine = 1 },
        tiles = {
            { 1, 1, "world_tree", false },
        },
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
        max_moves = 3,
        inventory = { vine = 1, flame = 1, wall = 1 },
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
    {
        id = 7,
        title_key = "puzzle_7_title",
        hint_key = "puzzle_7_hint",
        par_moves = 3,
        max_moves = 4,
        inventory = { wall = 1, frost = 1, rift = 1, vine = 1 },
        tiles = {
            { 3, 1, "stone", false },
            { 5, 5, "world_tree", false },
        },
        enemies = {
            { id = "e1", kind = "clockwork_rook", row = 3, col = 2, hp = 4 },
        },
        solution = {
            { rune = "wall", row = 3, col = 3 },
            { rune = "frost", row = 3, col = 2 },
            { rune = "rift", row = 3, col = 2, dir = "E" },
        },
    },
    {
        id = 8,
        title_key = "puzzle_8_title",
        hint_key = "puzzle_8_hint",
        par_moves = 3,
        max_moves = 4,
        inventory = { rift = 1, vine = 1, flame = 1, wall = 1 },
        tiles = {
            { 2, 5, "chasm", false },
            { 3, 2, "vine", false },
            { 3, 4, "vine", false },
            { 1, 3, "world_tree", false },
        },
        enemies = {
            { id = "e1", kind = "ember_warden", row = 2, col = 4, hp = 5 },
            { id = "e2", kind = "hound_wraith", row = 4, col = 2, hp = 2 },
            { id = "e3", kind = "briar_husk", row = 4, col = 3, hp = 2 },
        },
        solution = {
            { rune = "rift", row = 2, col = 4, dir = "E" },
            { rune = "vine", row = 3, col = 3 },
            { rune = "flame", row = 3, col = 3 },
        },
    },
}

return M
