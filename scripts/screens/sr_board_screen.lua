-- Campfire Astrolabe 1.0 Screen for Shattered Realms: Constant Elemental Tactics.
-- Renders 3 full modes (Expedition Roguelike, 8 Par-Scored Trials, Codex & Ecosystem Links)
-- using compiled KTEX sprites (images/sr_astral_ui.xml) with zero ASCII tile placeholders.

local Screen = require("widgets/screen")
local Widget = require("widgets/widget")
local Text = require("widgets/text")
local Image = require("widgets/image")
local TextButton = require("widgets/textbutton")
local ImageButton = require("widgets/imagebutton")

local Engine = require("sr_dst/board_engine")
local Data = require("sr_dst/expedition_data")
local Locales = require("sr_dst/locales")
local Constants = require("sr_dst/constants")

local ATLAS_UI = Constants.ATLAS_UI
local FALLBACK_ATLAS = "images/global.xml"
local FALLBACK_TEX = "square.tex"

local FALLBACK_TINTS = {
    grass = { 0.16, 0.28, 0.20, 0.96 },
    empty = { 0.16, 0.28, 0.20, 0.96 },
    stone = { 0.44, 0.45, 0.49, 0.98 },
    chasm = { 0.06, 0.05, 0.10, 0.98 },
    wall = { 0.38, 0.37, 0.42, 0.98 },
    vine = { 0.16, 0.42, 0.24, 0.98 },
    flame = { 0.85, 0.34, 0.14, 0.98 },
    frost = { 0.24, 0.58, 0.82, 0.98 },
    steam = { 0.62, 0.72, 0.78, 0.95 },
    rift = { 0.48, 0.26, 0.72, 0.98 },
    world_tree = { 0.74, 0.62, 0.34, 0.98 },
}

local function tile_tex_for(tile_type)
    if tile_type == "empty" or tile_type == nil then
        return "tile_grass.tex"
    end
    return "tile_" .. tostring(tile_type) .. ".tex"
end

local function unit_tex_for_enemy(kind)
    if kind == "shadow_colossus" then
        return "boss_shadow_colossus.tex"
    end
    return "enemy_" .. tostring(kind or "shade") .. ".tex"
end

local function set_non_clickable(widget)
    if widget ~= nil and type(widget.SetClickable) == "function" then
        widget:SetClickable(false)
    end
    return widget
end

local function wrap_text(widget, width, height)
    if widget == nil then
        return widget
    end
    if type(widget.SetRegionSize) == "function" then
        widget:SetRegionSize(width, height)
    end
    if type(widget.EnableWordWrap) == "function" then
        widget:EnableWordWrap(true)
    end
    return widget
end

local function set_text_colour(widget, r, g, b, a)
    if widget ~= nil and type(widget.SetColour) == "function" then
        widget:SetColour(r, g, b, a or 1)
    end
    return widget
end

local function make_atlas_image(parent, tex, w, h, fallback_tint)
    local ok, img = pcall(Image, ATLAS_UI, tex)
    if not ok or img == nil then
        img = Image(FALLBACK_ATLAS, FALLBACK_TEX)
        if fallback_tint ~= nil and type(img.SetTint) == "function" then
            img:SetTint(fallback_tint[1], fallback_tint[2], fallback_tint[3], fallback_tint[4] or 1)
        end
    end
    parent:AddChild(img)
    img._sr_w = w
    img._sr_h = h
    if type(img.SetSize) == "function" and w ~= nil and h ~= nil then
        img:SetSize(w, h)
    end
    return set_non_clickable(img)
end

local function safe_set_texture(img, tex, fallback_tint)
    if img == nil then
        return
    end
    if type(img.SetTexture) == "function" then
        local ok = pcall(img.SetTexture, img, ATLAS_UI, tex)
        if ok then
            img.atlas = ATLAS_UI
            img.tex = tex
            if img._sr_w ~= nil and img._sr_h ~= nil and type(img.SetSize) == "function" then
                img:SetSize(img._sr_w, img._sr_h)
            end
            return
        end
    end
    img.atlas = ATLAS_UI
    img.tex = tex
    if img._sr_w ~= nil and img._sr_h ~= nil and type(img.SetSize) == "function" then
        img:SetSize(img._sr_w, img._sr_h)
    end
    if fallback_tint ~= nil and type(img.SetTint) == "function" then
        img:SetTint(fallback_tint[1], fallback_tint[2], fallback_tint[3], fallback_tint[4] or 1)
    end
end

local function make_atlas_button(parent, tex, w, h, on_click)
    local ok, btn = pcall(ImageButton, ATLAS_UI, tex, tex, tex)
    if not ok or btn == nil then
        btn = ImageButton(FALLBACK_ATLAS, FALLBACK_TEX)
    end
    parent:AddChild(btn)
    btn._sr_w = w
    btn._sr_h = h
    if type(btn.ForceImageSize) == "function" and w ~= nil and h ~= nil then
        btn:ForceImageSize(w, h)
    end
    if type(btn.SetSize) == "function" and w ~= nil and h ~= nil then
        btn:SetSize(w, h)
    end
    if type(btn.SetOnClick) == "function" and on_click ~= nil then
        btn:SetOnClick(on_click)
    end
    return btn
end

local function safe_set_btn_texture(btn, tex, fallback_tint)
    if btn == nil then
        return
    end
    local updated = false
    if type(btn.SetTextures) == "function" then
        local ok = pcall(btn.SetTextures, btn, ATLAS_UI, tex, tex, tex)
        if ok then
            updated = true
        end
    end
    if not updated and btn.image ~= nil then
        safe_set_texture(btn.image, tex, fallback_tint)
    end
    if btn._sr_w ~= nil and btn._sr_h ~= nil then
        if type(btn.ForceImageSize) == "function" then
            btn:ForceImageSize(btn._sr_w, btn._sr_h)
        end
        if type(btn.SetSize) == "function" then
            btn:SetSize(btn._sr_w, btn._sr_h)
        end
    end
    btn.atlas = ATLAS_UI
    btn.tex = tex
    if type(btn.SetImageNormalColour) == "function" then
        btn:SetImageNormalColour(1, 1, 1, 1)
    end
    if type(btn.SetImageFocusColour) == "function" then
        btn:SetImageFocusColour(1, 0.96, 0.86, 1)
    end
end

local function make_panel(parent, w, h, r, g, b, a)
    local img = parent:AddChild(Image(FALLBACK_ATLAS, FALLBACK_TEX))
    if type(img.SetSize) == "function" then
        img:SetSize(w, h)
    end
    if type(img.SetTint) == "function" then
        img:SetTint(r, g, b, a)
    end
    return set_non_clickable(img)
end

local function make_button(parent, label, x, y, on_click, size)
    local btn = parent:AddChild(TextButton())
    btn:SetText(label)
    if type(btn.SetFont) == "function" and BODYTEXTFONT ~= nil then
        btn:SetFont(BODYTEXTFONT)
    end
    if type(btn.SetTextSize) == "function" then
        btn:SetTextSize(size or 20)
    end
    btn:SetPosition(x, y)
    btn:SetOnClick(on_click)
    return btn
end

local function make_text(parent, str, x, y, size, font, wrap_w, wrap_h, colour)
    local txt = parent:AddChild(Text(font or BODYTEXTFONT, size or 20, str or ""))
    txt:SetPosition(x, y)
    if wrap_w ~= nil and wrap_h ~= nil then
        wrap_text(txt, wrap_w, wrap_h)
    end
    if colour ~= nil then
        set_text_colour(txt, colour[1], colour[2], colour[3], colour[4] or 1)
    end
    return set_non_clickable(txt)
end

local function primary_status_badge(unit)
    if unit == nil then return nil end
    if (unit.frozen or 0) > 0 then return "badge_freeze.tex" end
    if (unit.stunned or 0) > 0 then return "badge_stun.tex" end
    if (unit.frost or 0) > 0 then return "badge_frost.tex" end
    if (unit.burning or 0) > 0 then return "badge_burn.tex" end
    if (unit.poison or 0) > 0 then return "badge_poison.tex" end
    if (unit.root or 0) > 0 then return "badge_root.tex" end
    if (unit.vulnerable or 0) > 0 then return "badge_vuln.tex" end
    if (unit.blinded or 0) > 0 then return "badge_blind.tex" end
    if unit.phoenix_ready == true then return "badge_phoenix.tex" end
    return nil
end

local SRBoardScreen = Class(Screen, function(self, owner, options)
    Screen._ctor(self, "SRBoardScreen")

    self.owner = owner
    self.options = options or {}
    self.locale = self.options.locale or Locales.GetLocale("auto", nil)
    self.season = Constants.NormalizeSeason(self.options.season or Constants.GetWorldSeason())
    self.on_close = self.options.on_close
    self.url_opener = self.options.url_opener
    self.rpc_sender = self.options.rpc_sender
    self.is_open = true
    self._closed_notified = false

    -- Active navigation & interaction states.
    self.active_tab = "expedition" -- "expedition" | "trials" | "codex"
    self.expedition_subview = "draft" -- "draft" | "map" | "battle"
    self.draft_squad = { "hakuto", "sekien", "aoiro" }
    self._exp_run_counter = 0
    local init_seed = self.options.seed or self:NextDefaultSeed()
    self.exp_state = Engine.NewExpedition(self.draft_squad, self.season, init_seed)
    self.selected_hero_id = "hakuto"
    self.exp_action_mode = "move" -- "move" | "attack" | "card" | "ult"
    self.selected_hand_index = nil

    self.current_puzzle_id = 1
    self.trial_state = Engine.LoadPuzzle(1)
    self.state = self.trial_state -- Alias kept synced to active playable state for convenience & compatibility
    self.trial_best_stars = {}
    self.selected_rune = "rift"
    self.rift_dir = "E"

    self.pending_nav_key = nil
    self.last_opened_url = nil
    self.status_message = self:T("status_playing")

    self.root = self:AddChild(Widget("sr_dst_root"))
    if ANCHOR_MIDDLE ~= nil and type(self.root.SetHAnchor) == "function" then
        self.root:SetHAnchor(ANCHOR_MIDDLE)
    end
    if ANCHOR_MIDDLE ~= nil and type(self.root.SetVAnchor) == "function" then
        self.root:SetVAnchor(ANCHOR_MIDDLE)
    end
    if SCALEMODE_PROPORTIONAL ~= nil and type(self.root.SetScaleMode) == "function" then
        self.root:SetScaleMode(SCALEMODE_PROPORTIONAL)
    end

    -- Gothic / Celestial-Atlas frame & brass corner ornaments.
    self.backdrop = make_panel(self.root, 1280, 760, 0.03, 0.04, 0.07, 0.84)
    self.frame_border = make_panel(self.root, 1088, 688, 0.72, 0.56, 0.30, 0.94)
    self.frame = make_panel(self.root, 1080, 680, 0.09, 0.11, 0.18, 0.97)

    self.ornaments = {
        tl = make_atlas_image(self.root, "ornament_tl.tex", 44, 44),
        tr = make_atlas_image(self.root, "ornament_tr.tex", 44, 44),
        bl = make_atlas_image(self.root, "ornament_bl.tex", 44, 44),
        br = make_atlas_image(self.root, "ornament_br.tex", 44, 44),
    }
    self.ornaments.tl:SetPosition(-518, 318)
    self.ornaments.tr:SetPosition(518, 318)
    self.ornaments.bl:SetPosition(-518, -318)
    self.ornaments.br:SetPosition(518, -318)

    self.sanctum_emblem = make_atlas_image(self.root, "emblem_campfire_sanctum.tex", 46, 46)
    self.sanctum_emblem:SetPosition(-470, 304)

    self.season_emblem = make_atlas_image(self.root, "season_" .. self.season .. ".tex", 36, 36)
    self.season_emblem:SetPosition(325, 306)
    self.season_text = make_text(self.root, self:T("season_" .. self.season .. "_name"), 410, 306, 15, BODYTEXTFONT, 140, 26, { 0.95, 0.85, 0.62, 1 })

    self.title_text = make_text(self.root, self:T("mod_title"), -40, 312, 28, TITLEFONT, nil, nil, { 0.97, 0.90, 0.72, 1 })
    self.subtitle_text = make_text(self.root, self:T("mod_subtitle"), -40, 284, 15, BODYTEXTFONT, nil, nil, { 0.74, 0.82, 0.92, 1 })

    self.close_btn = make_button(self.root, self:T("btn_close"), 490, 306, function()
        self:Close()
    end, 19)

    -- 3-Mode Tab Navigation Bar.
    self.tab_buttons = {
        expedition = make_button(self.root, self:T("tab_expedition"), -250, 246, function()
            self:SelectTab("expedition")
        end, 22),
        trials = make_button(self.root, self:T("tab_trials"), 0, 246, function()
            self:SelectTab("trials")
        end, 22),
        codex = make_button(self.root, self:T("tab_codex"), 250, 246, function()
            self:SelectTab("codex")
        end, 22),
    }

    self.tab_panels = {
        expedition = self.root:AddChild(Widget("expedition_panel")),
        trials = self.root:AddChild(Widget("trials_panel")),
        codex = self.root:AddChild(Widget("codex_panel")),
    }

    self:BuildExpeditionPanel(self.tab_panels.expedition)
    self:BuildTrialsPanel(self.tab_panels.trials)
    self:BuildCodexPanel(self.tab_panels.codex)

    self.status_text = make_text(self.root, self.status_message, 0, -314, 17, BODYTEXTFONT, 980, 28, { 0.95, 0.90, 0.76, 1 })

    self:SelectTab("expedition")
    self:RefreshAll()
end)

function SRBoardScreen:T(key, ...)
    return Locales.T(self.locale, key, ...)
end

function SRBoardScreen:NotifyClosed()
    if self._closed_notified then
        return
    end
    self._closed_notified = true
    self.is_open = false
    if type(self.on_close) == "function" then
        self.on_close()
    end
end

-- ---------------------------------------------------------------------------
-- Shared Sprite Cell Grid Factory (Zero ASCII Placeholders!)
-- ---------------------------------------------------------------------------

function SRBoardScreen:BuildSpriteGrid(panel, start_x, start_y, cell_size, spacing, on_cell_click)
    local cells = {}
    local buttons = {}
    for r = 1, Engine.BOARD_SIZE do
        cells[r] = {}
        buttons[r] = {}
        for c = 1, Engine.BOARD_SIZE do
            local cx = start_x + (c - 1) * spacing
            local cy = start_y - (r - 1) * spacing
            local row_idx, col_idx = r, c

            local btn = make_atlas_button(panel, "tile_grass.tex", cell_size, cell_size, function()
                on_cell_click(row_idx, col_idx)
            end)
            btn:SetPosition(cx, cy)

            local overlay = make_atlas_image(btn, "tile_move_range.tex", cell_size, cell_size)
            overlay:SetPosition(0, 0)
            overlay:Hide()

            local unit_img = make_atlas_image(btn, "enemy_shade.tex", cell_size - 6, cell_size - 6)
            unit_img:SetPosition(0, 2)
            unit_img:Hide()

            local hg_img = make_atlas_image(btn, "badge_highground.tex", 16, 16)
            hg_img:SetPosition(-cell_size * 0.34, cell_size * 0.34)
            hg_img:Hide()

            local status_img = make_atlas_image(btn, "badge_burn.tex", 16, 16)
            status_img:SetPosition(cell_size * 0.34, cell_size * 0.34)
            status_img:Hide()

            local hp_lbl = make_text(btn, "", 0, -cell_size * 0.33, 14, BODYTEXTFONT, nil, nil, { 1, 0.96, 0.86, 1 })

            buttons[r][c] = btn
            cells[r][c] = {
                btn = btn,
                overlay = overlay,
                unit = unit_img,
                hg = hg_img,
                status = status_img,
                hp = hp_lbl,
            }
        end
    end
    return cells, buttons
end

-- ---------------------------------------------------------------------------
-- Mode 1: Expedition Panel (Squad Draft + 8-Node Constellation + Battle)
-- ---------------------------------------------------------------------------

function SRBoardScreen:BuildExpeditionPanel(panel)
    -- Sub-panel A: Squad Draft (Pick 3 of 5 SR Heroes)
    self.exp_draft_panel = panel:AddChild(Widget("exp_draft_panel"))
    make_text(self.exp_draft_panel, self:T("squad_draft_title"), 0, 190, 24, TITLEFONT, nil, nil, { 0.96, 0.86, 0.62, 1 })
    make_text(self.exp_draft_panel, self:T("squad_draft_hint"), 0, 158, 16, BODYTEXTFONT, 860, 34, { 0.82, 0.86, 0.94, 1 })

    self.draft_hero_cards = {}
    for i = 1, #Data.HERO_ORDER do
        local hid = Data.HERO_ORDER[i]
        local hdef = Data.HEROES[hid]
        local hx = (i - 3) * 195
        local hy = 25
        local card_bg = make_panel(self.exp_draft_panel, 178, 226, 0.12, 0.15, 0.24, 0.95)
        card_bg:SetPosition(hx, hy)

        local sel_frame = make_atlas_image(self.exp_draft_panel, "tile_select_frame.tex", 178, 226)
        sel_frame:SetPosition(hx, hy)

        local portrait_btn = make_atlas_button(self.exp_draft_panel, hdef.sprite, 88, 88, function()
            self:ToggleDraftHero(hid)
        end)
        portrait_btn:SetPosition(hx, hy + 46)

        make_text(self.exp_draft_panel, self:T(hdef.name_key), hx, hy - 14, 20, TITLEFONT, nil, nil, { 0.97, 0.92, 0.78, 1 })
        make_text(self.exp_draft_panel, self:T(hdef.role_key), hx, hy - 40, 13, BODYTEXTFONT, 164, 34, { 0.76, 0.86, 0.96, 1 })
        make_text(self.exp_draft_panel, self:T(hdef.ult_key), hx, hy - 74, 14, BODYTEXTFONT, 164, 26, { 0.95, 0.78, 0.44, 1 })

        self.draft_hero_cards[hid] = { btn = portrait_btn, frame = sel_frame, bg = card_bg }
    end

    self.embark_btn = make_button(self.exp_draft_panel, self:T("btn_start_expedition"), 0, -148, function()
        self:EmbarkExpedition()
    end, 24)

    -- Sub-panel B: 8-Node Constant Constellation Map
    self.exp_map_panel = panel:AddChild(Widget("exp_map_panel"))
    make_text(self.exp_map_panel, self:T("constellation_title"), 0, 190, 24, TITLEFONT, nil, nil, { 0.96, 0.86, 0.62, 1 })
    make_text(self.exp_map_panel, self:T("constellation_hint"), 0, 158, 16, BODYTEXTFONT, 860, 34, { 0.82, 0.86, 0.94, 1 })

    self.constellation_buttons = {}
    for i = 1, #Data.CONSTELLATION_NODES do
        local nd = Data.CONSTELLATION_NODES[i]
        local col_idx = ((i - 1) % 4)
        local row_idx = math.floor((i - 1) / 4)
        local nx = -330 + col_idx * 220
        local ny = 68 - row_idx * 155
        local node_id = nd.id

        local bg = make_panel(self.exp_map_panel, 190, 124, 0.12, 0.15, 0.24, 0.94)
        bg:SetPosition(nx, ny)
        local icon_btn = make_atlas_button(self.exp_map_panel, nd.icon, 48, 48, function()
            self:EnterExpeditionNode(node_id)
        end)
        icon_btn:SetPosition(nx, ny + 22)
        local title_lbl = make_text(self.exp_map_panel, tostring(node_id) .. ". " .. self:T(nd.title_key), nx, ny - 20, 15, BODYTEXTFONT, 176, 30, { 0.96, 0.91, 0.78, 1 })
        local state_lbl = make_text(self.exp_map_panel, nd.type, nx, ny - 44, 13, BODYTEXTFONT, 170, 22, { 0.70, 0.84, 0.92, 1 })
        self.constellation_buttons[node_id] = { bg = bg, btn = icon_btn, title = title_lbl, state = state_lbl }
    end

    self.exp_redraft_btn = make_button(self.exp_map_panel, self:T("btn_new_expedition"), -220, -210, function()
        self:ResetExpeditionToDraft()
    end, 19)
    self.exp_claim_btn = make_button(self.exp_map_panel, self:T("btn_claim"), 220, -210, function()
        self:ClaimReward()
    end, 19)

    -- Sub-panel C: Tactical Battle Board + Squad + 4-Card Hand
    self.exp_battle_panel = panel:AddChild(Widget("exp_battle_panel"))
    self.exp_header_text = make_text(self.exp_battle_panel, "", -140, 200, 18, BODYTEXTFONT, 420, 28, { 0.96, 0.88, 0.66, 1 })
    self.exp_ap_text = make_text(self.exp_battle_panel, "", 250, 200, 18, BODYTEXTFONT, 340, 28, { 0.64, 0.92, 0.88, 1 })

    self.exp_cells, self.exp_cell_buttons = self:BuildSpriteGrid(
        self.exp_battle_panel, -310, 146, 56, 60,
        function(r, c) self:ClickExpeditionCell(r, c) end
    )

    -- Right column: 3 Hero Status Cards + Action Mode buttons + Rift Direction
    self.hero_slots = {}
    for i = 1, 3 do
        local hy = 138 - (i - 1) * 74
        local slot_idx = i
        local bg = make_panel(self.exp_battle_panel, 360, 64, 0.13, 0.16, 0.26, 0.94)
        bg:SetPosition(280, hy)
        local icon_btn = make_atlas_button(self.exp_battle_panel, "hero_hakuto.tex", 50, 50, function()
            local h = self.exp_state.heroes[slot_idx]
            if h ~= nil and h.hp > 0 then
                self.selected_hero_id = h.id
                self:RefreshAll()
            end
        end)
        icon_btn:SetPosition(132, hy)
        local name_lbl = make_text(self.exp_battle_panel, "", 252, hy + 14, 16, TITLEFONT, 175, 24, { 0.96, 0.92, 0.80, 1 })
        local stats_lbl = make_text(self.exp_battle_panel, "", 252, hy - 14, 14, BODYTEXTFONT, 195, 24, { 0.78, 0.90, 0.96, 1 })
        local ult_btn = make_button(self.exp_battle_panel, "ULT", 408, hy, function()
            local h = self.exp_state.heroes[slot_idx]
            if h ~= nil and h.hp > 0 and (h.ult or 0) >= 100 then
                self.selected_hero_id = h.id
                self.exp_action_mode = "ult"
                self:RefreshAll()
            end
        end, 15)
        self.hero_slots[i] = { bg = bg, btn = icon_btn, name = name_lbl, stats = stats_lbl, ult_btn = ult_btn }
    end

    self.exp_move_btn = make_button(self.exp_battle_panel, self:T("btn_move_hero"), 160, -76, function()
        self.exp_action_mode = "move"
        self.selected_hand_index = nil
        self:RefreshAll()
    end, 17)
    self.exp_atk_btn = make_button(self.exp_battle_panel, self:T("btn_basic_atk"), 290, -76, function()
        self.exp_action_mode = "attack"
        self.selected_hand_index = nil
        self:RefreshAll()
    end, 17)
    self.exp_end_btn = make_button(self.exp_battle_panel, self:T("btn_end_turn"), 416, -76, function()
        self:EndExpeditionTurn()
    end, 17)

    -- Mode 1 Rift Direction selector (used by Rift Shove & Kaijin Ultimate).
    self.exp_dir_label = make_text(
        self.exp_battle_panel,
        self:T("btn_select_dir", self:T("dir_" .. self.rift_dir)),
        176, -124, 15, BODYTEXTFONT, 156, 24, { 0.90, 0.86, 0.76, 1 }
    )
    self.exp_dir_buttons = {
        N = make_atlas_button(self.exp_battle_panel, "dir_n.tex", 28, 28, function() self:SetRiftDirection("N") end),
        S = make_atlas_button(self.exp_battle_panel, "dir_s.tex", 28, 28, function() self:SetRiftDirection("S") end),
        E = make_atlas_button(self.exp_battle_panel, "dir_e.tex", 28, 28, function() self:SetRiftDirection("E") end),
        W = make_atlas_button(self.exp_battle_panel, "dir_w.tex", 28, 28, function() self:SetRiftDirection("W") end),
    }
    self.exp_dir_buttons.N:SetPosition(288, -124)
    self.exp_dir_buttons.S:SetPosition(326, -124)
    self.exp_dir_buttons.E:SetPosition(364, -124)
    self.exp_dir_buttons.W:SetPosition(402, -124)

    -- Always-reachable Redraft / Restart recovery button (prevents defeat softlock).
    self.exp_battle_redraft_btn = make_button(self.exp_battle_panel, self:T("btn_new_expedition"), 280, -172, function()
        self:ResetExpeditionToDraft()
    end, 17)

    -- Hand Cards Strip (up to 5 cards)
    self.hand_buttons = {}
    for i = 1, 5 do
        local idx = i
        local cx = -380 + (i - 1) * 190
        local cy = -246
        local bg = make_panel(self.exp_battle_panel, 178, 76, 0.14, 0.17, 0.28, 0.95)
        bg:SetPosition(cx, cy)
        local icon = make_atlas_image(self.exp_battle_panel, "card_attack.tex", 26, 26)
        icon:SetPosition(cx - 66, cy + 16)
        local btn = make_button(self.exp_battle_panel, "", cx + 10, cy + 16, function()
            self:SelectHandCard(idx)
        end, 15)
        local desc = make_text(self.exp_battle_panel, "", cx, cy - 16, 12, BODYTEXTFONT, 166, 34, { 0.80, 0.86, 0.94, 1 })
        self.hand_buttons[i] = { bg = bg, icon = icon, btn = btn, desc = desc }
    end

    -- Shared Event & Relic Draft Modals for Expedition
    self.event_modal = panel:AddChild(Widget("exp_event_modal"))
    make_panel(self.event_modal, 720, 260, 0.06, 0.08, 0.14, 0.98)
    self.event_title = make_text(self.event_modal, "", 0, 86, 24, TITLEFONT, nil, nil, { 0.96, 0.86, 0.60, 1 })
    self.event_btns = {}
    self.event_descs = {}
    for i = 1, 2 do
        local idx = i
        local bx = (i == 1) and -170 or 170
        self.event_btns[i] = make_button(self.event_modal, "", bx, 18, function()
            local ch = self.exp_state.event_choices[idx]
            if ch ~= nil then
                self:ChooseEventOption(ch.id)
            end
        end, 18)
        self.event_descs[i] = make_text(self.event_modal, "", bx, -42, 14, BODYTEXTFONT, 280, 64, { 0.82, 0.88, 0.95, 1 })
    end
    self.event_modal:Hide()

    self.relic_modal = panel:AddChild(Widget("relic_draft_modal"))
    make_panel(self.relic_modal, 780, 280, 0.06, 0.08, 0.14, 0.98)
    make_text(self.relic_modal, self:T("relic_modal_title"), 0, 102, 24, TITLEFONT, nil, nil, { 0.96, 0.86, 0.60, 1 })
    self.relic_icons = {}
    self.relic_buttons = {}
    self.relic_descs = {}
    for i = 1, 3 do
        local idx = i
        local bx = (i - 2) * 245
        self.relic_icons[i] = make_atlas_image(self.relic_modal, "relic_ember_lens.tex", 54, 54)
        self.relic_icons[i]:SetPosition(bx, 48)
        self.relic_buttons[i] = make_button(self.relic_modal, "", bx, -6, function()
            local choice = self.exp_state.relic_choices[idx]
            if choice ~= nil then
                self:PickRelic(choice.id)
            end
        end, 18)
        self.relic_descs[i] = make_text(self.relic_modal, "", bx, -62, 14, BODYTEXTFONT, 210, 64, { 0.82, 0.88, 0.95, 1 })
    end
    self.relic_modal:Hide()
end

-- ---------------------------------------------------------------------------
-- Mode 2: 8 Elemental Alchemy Trials (24 Stars Total)
-- ---------------------------------------------------------------------------

function SRBoardScreen:BuildTrialsPanel(panel)
    self.mode_text = make_text(panel, "", -270, 196, 20, TITLEFONT, nil, nil, { 0.96, 0.88, 0.64, 1 })
    self.moves_text = make_text(panel, "", -270, 168, 17, BODYTEXTFONT)
    self.score_text = make_text(panel, "", 255, 196, 19, TITLEFONT, nil, nil, { 0.96, 0.88, 0.64, 1 })
    self.enemies_text = make_text(panel, "", 255, 168, 17, BODYTEXTFONT)

    -- Par Star badges (3 stars per trial + 24-star cumulative readout).
    self.trial_star_imgs = {}
    for i = 1, 3 do
        local simg = make_atlas_image(panel, "badge_star_empty.tex", 24, 24)
        simg:SetPosition(-24 + (i - 1) * 28, 196)
        self.trial_star_imgs[i] = simg
    end
    self.total_stars_text = make_text(panel, "", 0, 168, 15, BODYTEXTFONT, 220, 24, { 0.95, 0.84, 0.56, 1 })

    self.prev_btn = make_button(panel, self:T("btn_prev_puzzle"), -420, 196, function()
        local target = self.current_puzzle_id - 1
        if target < Constants.MIN_PUZZLE_ID then target = Constants.MAX_PUZZLE_ID end
        self:StartPuzzle(target)
    end, 18)

    self.next_btn = make_button(panel, self:T("btn_next_puzzle"), -130, 196, function()
        local target = self.current_puzzle_id + 1
        if target > Constants.MAX_PUZZLE_ID then target = Constants.MIN_PUZZLE_ID end
        self:StartPuzzle(target)
    end, 18)

    -- Real KTEX sprite 6x6 board (Zero ASCII glyphs!).
    self.cell_widgets, self.cell_buttons = self:BuildSpriteGrid(
        panel, -260, 118, 56, 60,
        function(r, c) self:ClickCell(r, c) end
    )

    -- Right-hand Elemental Rune Palette with real rune_*.tex icons!
    self.rune_buttons = {}
    self.rune_icons = {}
    local rx = 285
    for i = 1, #Engine.RUNES do
        local rune_id = Engine.RUNES[i]
        local ry = 112 - (i - 1) * 44
        local icon = make_atlas_image(panel, "rune_" .. rune_id .. ".tex", 36, 36)
        icon:SetPosition(rx - 108, ry)
        self.rune_icons[rune_id] = icon
        self.rune_buttons[rune_id] = make_button(panel, self:T("rune_" .. rune_id), rx + 6, ry, function()
            self:SelectRune(rune_id)
        end, 19)
    end

    -- Directional Arrow Buttons with real dir_*.tex sprites.
    self.dir_label = make_text(panel, self:T("btn_select_dir", self:T("dir_" .. self.rift_dir)), rx, -110, 17)
    self.dir_buttons = {
        N = make_atlas_button(panel, "dir_n.tex", 32, 32, function() self:SetRiftDirection("N") end),
        S = make_atlas_button(panel, "dir_s.tex", 32, 32, function() self:SetRiftDirection("S") end),
        E = make_atlas_button(panel, "dir_e.tex", 32, 32, function() self:SetRiftDirection("E") end),
        W = make_atlas_button(panel, "dir_w.tex", 32, 32, function() self:SetRiftDirection("W") end),
    }
    self.dir_buttons.N:SetPosition(rx - 66, -142)
    self.dir_buttons.S:SetPosition(rx - 22, -142)
    self.dir_buttons.E:SetPosition(rx + 22, -142)
    self.dir_buttons.W:SetPosition(rx + 66, -142)

    self.reactions_heading = make_text(panel, self:T("reactions_heading"), rx, -178, 16, TITLEFONT, nil, nil, { 0.95, 0.85, 0.60, 1 })
    self.reactions_text = make_text(panel, self:T("reactions_none"), rx, -210, 14, BODYTEXTFONT, 300, 44)

    self.hint_text = make_text(panel, "", -90, -242, 16, BODYTEXTFONT, 640, 34, { 0.86, 0.90, 0.96, 1 })

    self.undo_btn = make_button(panel, self:T("btn_undo"), -270, -280, function()
        self:UndoMove()
    end, 19)
    self.reset_btn = make_button(panel, self:T("btn_reset"), -120, -280, function()
        self:ResetBoard()
    end, 19)
    self.claim_btn = make_button(panel, self:T("btn_claim"), 140, -280, function()
        self:ClaimReward()
    end, 19)
end

-- ---------------------------------------------------------------------------
-- Mode 3: Codex, Seasonal Synergy & Two-Step Allowlisted Ecosystem Navigation
-- ---------------------------------------------------------------------------

function SRBoardScreen:BuildCodexPanel(panel)
    make_text(panel, self:T("codex_runes_heading"), -255, 194, 21, TITLEFONT, nil, nil, { 0.96, 0.86, 0.60, 1 })
    local reactions = Engine.GetReactionsCatalog()
    for i = 1, #reactions do
        local rx = reactions[i]
        local y = 152 - (i - 1) * 48
        make_text(panel, self:T(rx.name_key), -255, y, 17, TITLEFONT, 420, 22, { 0.95, 0.90, 0.76, 1 })
        make_text(panel, self:T(rx.desc_key), -255, y - 20, 13, BODYTEXTFONT, 420, 30, { 0.78, 0.86, 0.94, 1 })
    end

    make_text(panel, self:T("codex_reactions_heading"), 255, 194, 21, TITLEFONT, nil, nil, { 0.96, 0.86, 0.60, 1 })
    local seasons = Engine.GetSeasonsCatalog()
    for i = 1, #seasons do
        local s = seasons[i]
        local y = 148 - (i - 1) * 68
        local icon = make_atlas_image(panel, s.sprite, 44, 44)
        icon:SetPosition(80, y - 6)
        make_text(panel, self:T(s.name_key), 275, y + 6, 17, TITLEFONT, 320, 24, { 0.96, 0.90, 0.76, 1 })
        make_text(panel, self:T(s.desc_key), 275, y - 18, 13, BODYTEXTFONT, 320, 34, { 0.78, 0.86, 0.94, 1 })
    end

    -- Ecosystem & Campfire Link Box (Two-step confirmed, strict allowlist).
    make_panel(panel, 980, 152, 0.07, 0.09, 0.15, 0.94):SetPosition(0, -192)
    make_text(panel, self:T("about_heading"), 0, -134, 19, TITLEFONT, nil, nil, { 0.96, 0.86, 0.60, 1 })
    make_text(panel, self:T("about_body"), 0, -166, 14, BODYTEXTFONT, 920, 40, { 0.82, 0.88, 0.95, 1 })
    make_text(panel, self:T("about_rule") .. " (" .. self:T("about_version", Constants.MOD_VERSION) .. ")", 0, -196, 13, BODYTEXTFONT, 920, 26, { 0.74, 0.84, 0.78, 1 })

    self.nav_buttons = {
        demo = make_button(panel, self:T("nav_demo"), -345, -230, function() self:OpenNavLink("demo") end, 18),
        site = make_button(panel, self:T("nav_site"), -115, -230, function() self:OpenNavLink("site") end, 18),
        hoshivel = make_button(panel, self:T("nav_hoshivel"), 115, -230, function() self:OpenNavLink("hoshivel") end, 18),
        repo = make_button(panel, self:T("nav_repo"), 345, -230, function() self:OpenNavLink("repo") end, 18),
    }
    self.about_status_text = make_text(panel, "", 0, -264, 14, BODYTEXTFONT, 940, 28, { 0.96, 0.84, 0.52, 1 })
end

-- ---------------------------------------------------------------------------
-- Mode Switching & Interaction Controllers
-- ---------------------------------------------------------------------------

function SRBoardScreen:SelectTab(tab_id)
    if tab_id == "board" then tab_id = "trials" end
    if tab_id == "about" then tab_id = "codex" end
    if self.tab_panels[tab_id] == nil then
        return false
    end
    self.active_tab = tab_id
    self.pending_nav_key = nil
    for id, panel in pairs(self.tab_panels) do
        if id == tab_id then panel:Show() else panel:Hide() end
    end
    if tab_id == "expedition" then
        self.state = self.exp_state
    elseif tab_id == "trials" then
        self.state = self.trial_state
    end
    self:RefreshAll()
    return true
end

function SRBoardScreen:ToggleDraftHero(hero_id)
    if Data.HEROES[hero_id] == nil then
        return false
    end
    for i = 1, #self.draft_squad do
        if self.draft_squad[i] == hero_id then
            table.remove(self.draft_squad, i)
            self:RefreshAll()
            return true
        end
    end
    if #self.draft_squad >= 3 then
        table.remove(self.draft_squad, 1)
    end
    table.insert(self.draft_squad, hero_id)
    self:RefreshAll()
    return true
end

function SRBoardScreen:NextDefaultSeed()
    self._exp_run_counter = (self._exp_run_counter or 0) + 1
    local t = 0
    if type(GetTime) == "function" then
        local ok, v = pcall(GetTime)
        if ok and type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge then
            t = math.floor(math.abs(v) * 1000)
        end
    end
    return ((t + self._exp_run_counter * 7919 + 104729) % 2147483645) + 1
end

function SRBoardScreen:EnsureAliveHeroSelected()
    local st = self.exp_state
    if st == nil or st.heroes == nil then
        return
    end
    for i = 1, #st.heroes do
        local h = st.heroes[i]
        if h.id == self.selected_hero_id and (h.hp or 0) > 0 then
            return
        end
    end
    for i = 1, #st.heroes do
        local h = st.heroes[i]
        if (h.hp or 0) > 0 then
            self.selected_hero_id = h.id
            return
        end
    end
end

function SRBoardScreen:ResetExpeditionToDraft()
    self.expedition_subview = "draft"
    self.exp_action_mode = "move"
    self.selected_hand_index = nil
    self.status_message = self:T("squad_draft_hint")
    self:RefreshAll()
    return true
end

function SRBoardScreen:EmbarkExpedition(seed)
    if #self.draft_squad ~= 3 then
        self.status_message = self:T("status_invalid_move", "select_3_heroes")
        self:RefreshAll()
        return false
    end
    local chosen_seed = seed
    if chosen_seed == nil then
        chosen_seed = self:NextDefaultSeed()
    end
    local st, err = Engine.NewExpedition(self.draft_squad, self.season, chosen_seed)
    if st == nil then
        self.status_message = self:T("status_invalid_move", tostring(err))
        self:RefreshAll()
        return false
    end
    self.exp_state = st
    self.state = st
    self.selected_hero_id = self.draft_squad[1]
    self.expedition_subview = "map"
    self.status_message = self:T("constellation_hint")
    self:RefreshAll()
    return true
end

function SRBoardScreen:EnterExpeditionNode(node_id)
    local ok, err = Engine.EnterNode(self.exp_state, node_id)
    if not ok then
        self.status_message = self:T("status_invalid_move", tostring(err))
        self:RefreshAll()
        return false, err
    end
    if self.exp_state.phase == "battle" then
        self.expedition_subview = "battle"
        self.exp_action_mode = "move"
        self.selected_hand_index = nil
        self:EnsureAliveHeroSelected()
    else
        self.expedition_subview = "map"
    end
    self.status_message = self:T("status_playing")
    self:RefreshAll()
    return true, "ok"
end

function SRBoardScreen:SelectHandCard(hand_index)
    if self.exp_state.hand[hand_index] == nil then
        return false
    end
    local card = Data.CARD_MAP[self.exp_state.hand[hand_index]]
    if card ~= nil and card.target == "self" then
        local ok, err = Engine.PlayCard(self.exp_state, self.selected_hero_id, hand_index)
        if not ok then
            self.status_message = self:T("status_invalid_move", tostring(err))
        else
            self.status_message = self:T("status_playing")
        end
        self.selected_hand_index = nil
        self:RefreshAll()
        return ok
    end
    self.selected_hand_index = hand_index
    self.exp_action_mode = "card"
    self:RefreshAll()
    return true
end

function SRBoardScreen:ClickExpeditionCell(r, c)
    local st = self.exp_state
    if st.phase ~= "battle" or st.status ~= "playing" then
        return false, "not_battle"
    end
    local ok, err = false, nil
    if self.exp_action_mode == "move" then
        ok, err = Engine.MoveHero(st, self.selected_hero_id, r, c)
    elseif self.exp_action_mode == "attack" then
        ok, err = Engine.HeroBasicAttack(st, self.selected_hero_id, r, c)
    elseif self.exp_action_mode == "card" and self.selected_hand_index ~= nil then
        ok, err = Engine.PlayCard(st, self.selected_hero_id, self.selected_hand_index, r, c, self.rift_dir)
        if ok then
            self.selected_hand_index = nil
            self.exp_action_mode = "move"
        end
    elseif self.exp_action_mode == "ult" then
        ok, err = Engine.CastUltimate(st, self.selected_hero_id, r, c, self.rift_dir)
        if ok then
            self.exp_action_mode = "move"
        end
    end

    if not ok then
        self.status_message = self:T("status_invalid_move", tostring(err))
    elseif st.status == "won" then
        self.expedition_subview = "map"
        self.status_message = self:T("status_won")
    elseif st.phase == "relic_draft" then
        self.expedition_subview = "map"
        self.status_message = self:T("status_wave_cleared")
    elseif st.phase == "constellation" then
        self.expedition_subview = "map"
        self.status_message = self:T("constellation_hint")
    else
        self.status_message = self:T("status_playing")
    end
    self:RefreshAll()
    return ok, err
end

function SRBoardScreen:EndExpeditionTurn()
    local ok, err = Engine.EndTurn(self.exp_state)
    self:EnsureAliveHeroSelected()
    if self.exp_state.status == "lost" then
        self.status_message = self:T("status_lost")
    elseif self.exp_state.phase ~= "battle" then
        self.expedition_subview = "map"
    end
    self:RefreshAll()
    return ok, err
end

function SRBoardScreen:ChooseEventOption(choice_id)
    local ok, err = Engine.ChooseEventOption(self.exp_state, choice_id)
    if not ok then
        self.status_message = self:T("status_invalid_move", tostring(err))
    else
        self.status_message = self:T("constellation_hint")
    end
    self:RefreshAll()
    return ok, err
end

function SRBoardScreen:PickRelic(relic_id)
    local ok, err = Engine.PickRelic(self.exp_state, relic_id)
    if ok then
        self.status_message = self:T("constellation_hint")
    else
        self.status_message = self:T("status_invalid_move", tostring(err))
    end
    self:RefreshAll()
    return ok, err
end

function SRBoardScreen:SelectRune(rune_id)
    if self.trial_state.inventory[rune_id] == nil then
        return false
    end
    self.selected_rune = rune_id
    self:RefreshAll()
    return true
end

function SRBoardScreen:RefreshDirectionButtons()
    local label_str = self:T("btn_select_dir", self:T("dir_" .. self.rift_dir))
    if self.dir_label ~= nil then
        self.dir_label:SetString(label_str)
    end
    if self.exp_dir_label ~= nil then
        self.exp_dir_label:SetString(label_str)
    end
    local groups = { self.dir_buttons, self.exp_dir_buttons }
    for g = 1, #groups do
        local grp = groups[g]
        if grp ~= nil then
            for dir_key, btn in pairs(grp) do
                local active = (dir_key == self.rift_dir)
                btn._sr_active = active
                if type(btn.SetImageNormalColour) == "function" then
                    if active then
                        btn:SetImageNormalColour(1, 0.90, 0.45, 1)
                    else
                        btn:SetImageNormalColour(0.62, 0.68, 0.78, 0.92)
                    end
                end
            end
        end
    end
end

function SRBoardScreen:SetRiftDirection(dir)
    local valid = { N = true, S = true, E = true, W = true }
    if not valid[dir] then
        return false
    end
    self.rift_dir = dir
    self:RefreshDirectionButtons()
    return true
end

function SRBoardScreen:StartPuzzle(puzzle_id)
    local next_state, err = Engine.LoadPuzzle(puzzle_id)
    if next_state == nil then
        return false, err
    end
    self.current_puzzle_id = puzzle_id
    self.trial_state = next_state
    if self.active_tab == "trials" then
        self.state = next_state
    end
    self.status_message = self:T("status_playing")
    self:AutoSelectAvailableRune()
    self:RefreshAll()
    return true
end

function SRBoardScreen:AutoSelectAvailableRune()
    if (self.trial_state.inventory[self.selected_rune] or 0) > 0 then
        return
    end
    for i = 1, #Engine.RUNES do
        local r = Engine.RUNES[i]
        if (self.trial_state.inventory[r] or 0) > 0 then
            self.selected_rune = r
            return
        end
    end
end

function SRBoardScreen:ClickCell(r, c)
    local dir = (self.selected_rune == "rift") and self.rift_dir or nil
    local ok, reason = Engine.ApplyRune(self.trial_state, self.selected_rune, r, c, dir)
    if not ok then
        self.status_message = self:T("status_invalid_move", tostring(reason))
    elseif self.trial_state.status == "won" then
        local stars = Engine.GetTrialStars(self.trial_state)
        local prev = self.trial_best_stars[self.current_puzzle_id] or 0
        if stars > prev then
            self.trial_best_stars[self.current_puzzle_id] = stars
        end
        self.status_message = self:T("status_won")
    elseif self.trial_state.status == "lost" then
        self.status_message = self:T("status_lost")
    else
        self.status_message = self:T("status_playing")
    end
    self:AutoSelectAvailableRune()
    self:RefreshAll()
    return ok, reason
end

function SRBoardScreen:UndoMove()
    local ok = Engine.UndoMove(self.trial_state)
    if ok then
        self:AutoSelectAvailableRune()
        self.status_message = self:T("status_playing")
        self:RefreshAll()
    end
    return ok
end

function SRBoardScreen:ResetBoard()
    self.trial_state = Engine.Reset(self.trial_state)
    if self.active_tab == "trials" then
        self.state = self.trial_state
    end
    self.status_message = self:T("status_playing")
    self:AutoSelectAvailableRune()
    self:RefreshAll()
    return true
end

function SRBoardScreen:ClaimReward()
    local st = (self.active_tab == "expedition") and self.exp_state or self.trial_state
    local mode = st.mode
    local claim_id = nil
    local run_seed = nil

    if mode == "puzzle" then
        if st.status ~= "won" then
            self.status_message = self:T("status_claim_unsolved")
            self:RefreshAll()
            return false, nil, mode
        end
        claim_id = st.puzzle_id or self.current_puzzle_id
    elseif mode == "expedition" then
        if (st.nodes_cleared or 0) < 1 then
            self.status_message = self:T("status_claim_unsolved")
            self:RefreshAll()
            return false, nil, mode
        end
        claim_id = st.nodes_cleared
        run_seed = st.initial_seed
    else
        if (st.waves_cleared or 0) < 1 then
            self.status_message = self:T("status_claim_unsolved")
            self:RefreshAll()
            return false, nil, mode
        end
        claim_id = st.waves_cleared
        run_seed = st.initial_seed
    end

    local move_log, log_err = Engine.SerializeActionLog(st)
    if move_log == nil then
        self.status_message = self:T("status_claim_invalid")
        self:RefreshAll()
        return false, claim_id, mode, log_err
    end

    if type(self.rpc_sender) == "function" then
        self.rpc_sender(claim_id, mode, move_log, run_seed)
        self.status_message = self:T("status_claim_sent")
        self:RefreshAll()
        return true, claim_id, mode, move_log, run_seed
    end

    if type(SendModRPCToServer) == "function" and type(GetModRPC) == "function" then
        local rpc = GetModRPC(Constants.MOD_ID, "claim_sanity")
        if rpc ~= nil then
            SendModRPCToServer(rpc, claim_id, mode, move_log, run_seed)
            self.status_message = self:T("status_claim_sent")
            self:RefreshAll()
            return true, claim_id, mode, move_log, run_seed
        end
    end

    self.status_message = self:T("status_claim_invalid")
    self:RefreshAll()
    return false, claim_id, mode
end

-- Two-step confirmed allowlisted external navigation.
function SRBoardScreen:OpenNavLink(link_key)
    local url = Constants.URLS[link_key]
    if url == nil or not Constants.IsAllowlistedURL(url) then
        return false, nil, "blocked"
    end
    if self.pending_nav_key ~= link_key then
        self.pending_nav_key = link_key
        if self.about_status_text ~= nil then
            self.about_status_text:SetString(self:T("nav_confirm_prompt", self:T("nav_" .. link_key), url))
        end
        self:RefreshNavButtons()
        return false, url, "confirm_required"
    end
    self.pending_nav_key = nil
    local opened = Constants.SafeOpenURL(url, self.url_opener)
    self.last_opened_url = url
    if self.about_status_text ~= nil then
        if opened then
            self.about_status_text:SetString(self:T("nav_opened", url))
        else
            self.about_status_text:SetString(self:T("nav_unavailable", url))
        end
    end
    self:RefreshNavButtons()
    return opened, url, "opened"
end

function SRBoardScreen:RefreshNavButtons()
    if self.nav_buttons == nil then return end
    for k, btn in pairs(self.nav_buttons) do
        local base = self:T("nav_" .. k)
        if self.pending_nav_key == k then
            btn:SetText(self:T("nav_confirm_btn", base))
        else
            btn:SetText(base)
        end
    end
end

-- ---------------------------------------------------------------------------
-- Visual State Refreshers
-- ---------------------------------------------------------------------------

function SRBoardScreen:RefreshExpedition()
    local st = self.exp_state
    if self.expedition_subview == "draft" then
        self.exp_draft_panel:Show()
        self.exp_map_panel:Hide()
        self.exp_battle_panel:Hide()
    elseif self.expedition_subview == "battle" and st.phase == "battle" then
        self.exp_draft_panel:Hide()
        self.exp_map_panel:Hide()
        self.exp_battle_panel:Show()
    else
        self.expedition_subview = "map"
        self.exp_draft_panel:Hide()
        self.exp_map_panel:Show()
        self.exp_battle_panel:Hide()
    end

    -- Refresh draft selection frames.
    local in_draft = {}
    for i = 1, #self.draft_squad do in_draft[self.draft_squad[i]] = true end
    for hid, card in pairs(self.draft_hero_cards) do
        if in_draft[hid] then card.frame:Show() else card.frame:Hide() end
    end

    -- Refresh 8-Node Constellation Map.
    for i = 1, #st.constellation do
        local node = st.constellation[i]
        local w = self.constellation_buttons[node.id]
        if w ~= nil then
            local status_tag = node.cleared and "OK" or ((node.id == st.nodes_cleared + 1) and "NEXT" or "LOCK")
            w.state:SetString(node.type .. " [" .. status_tag .. "]")
        end
    end

    -- Refresh Tactical Battle Grid.
    if self.expedition_subview == "battle" then
        self:EnsureAliveHeroSelected()
        self.exp_header_text:SetString(self:T("node_progress_label", st.current_node) .. " · " .. self:T("score_label", st.score))
        self.exp_ap_text:SetString(self:T("turn_ap_label", st.turn, st.ap, st.max_ap))
        if self.exp_battle_redraft_btn ~= nil then
            local redraft_label = self:T("btn_new_expedition")
            if st.status == "lost" then
                redraft_label = "* " .. redraft_label .. " *"
            end
            self.exp_battle_redraft_btn:SetText(redraft_label)
            self.exp_battle_redraft_btn:Show()
        end

        local hero_map = {}
        for i = 1, #st.heroes do
            local h = st.heroes[i]
            if h.hp > 0 then hero_map[h.row .. ":" .. h.col] = h end
            local slot = self.hero_slots[i]
            if slot ~= nil then
                safe_set_btn_texture(slot.btn, h.sprite)
                local prefix = (h.id == self.selected_hero_id) and "* " or ""
                slot.name:SetString(prefix .. self:T(h.name_key))
                slot.stats:SetString(string.format("HP %d/%d  SH %d  ULT %d%%", h.hp, h.max_hp, h.shield or 0, h.ult or 0))
                slot.ult_btn:SetText((h.ult or 0) >= 100 and self:T("btn_cast_ult") or (tostring(h.ult or 0) .. "%"))
            end
        end

        local enemy_map = {}
        for i = 1, #st.enemies do
            local e = st.enemies[i]
            if e.hp > 0 then enemy_map[e.row .. ":" .. e.col] = e end
        end

        local reach_map = {}
        if self.exp_action_mode == "move" then
            local reach = Engine.GetReachableTiles(st, self.selected_hero_id)
            for i = 1, #reach do
                reach_map[reach[i].row .. ":" .. reach[i].col] = true
            end
        end

        for r = 1, Engine.BOARD_SIZE do
            for c = 1, Engine.BOARD_SIZE do
                local tile = st.grid[r][c]
                local cell = self.exp_cells[r][c]
                safe_set_btn_texture(cell.btn, tile_tex_for(tile.type), FALLBACK_TINTS[tile.type])

                if tile.type == "stone" then cell.hg:Show() else cell.hg:Hide() end

                local key = r .. ":" .. c
                local h = hero_map[key]
                local e = enemy_map[key]

                if reach_map[key] then
                    safe_set_texture(cell.overlay, "tile_move_range.tex")
                    cell.overlay:Show()
                elseif h ~= nil and h.id == self.selected_hero_id then
                    safe_set_texture(cell.overlay, "tile_select_frame.tex")
                    cell.overlay:Show()
                else
                    cell.overlay:Hide()
                end

                local unit = h or e
                if unit ~= nil then
                    safe_set_texture(cell.unit, h ~= nil and h.sprite or unit_tex_for_enemy(e.kind))
                    cell.unit:Show()
                    local hp_str = tostring(unit.hp)
                    if (unit.shield or 0) > 0 then
                        hp_str = hp_str .. "+" .. tostring(unit.shield)
                    end
                    cell.hp:SetString(hp_str)
                    local badge = primary_status_badge(unit)
                    if badge ~= nil then
                        safe_set_texture(cell.status, badge)
                        cell.status:Show()
                    else
                        cell.status:Hide()
                    end
                else
                    cell.unit:Hide()
                    cell.status:Hide()
                    cell.hp:SetString("")
                end
            end
        end

        -- Hand cards strip.
        for i = 1, #self.hand_buttons do
            local hb = self.hand_buttons[i]
            local cid = st.hand[i]
            if cid ~= nil and Data.CARD_MAP[cid] ~= nil then
                local cdef = Data.CARD_MAP[cid]
                hb.bg:Show(); hb.icon:Show(); hb.btn:Show(); hb.desc:Show()
                safe_set_texture(hb.icon, cdef.icon)
                local mark = (self.selected_hand_index == i) and "* " or ""
                hb.btn:SetText(mark .. self:T("card_" .. cid) .. " (" .. tostring(cdef.cost) .. ")")
                hb.desc:SetString(self:T("card_" .. cid .. "_desc"))
            else
                hb.bg:Hide(); hb.icon:Hide(); hb.btn:Hide(); hb.desc:Hide()
            end
        end
    end

    -- Event & Relic Draft Modals (never overlay the Hero Draft screen).
    if self.expedition_subview ~= "draft" and st.phase == "event" and #st.event_choices >= 2 then
        local nd = Data.CONSTELLATION_NODES[st.current_node]
        self.event_title:SetString(nd ~= nil and self:T(nd.title_key) or "")
        for i = 1, 2 do
            self.event_btns[i]:SetText(self:T(st.event_choices[i].label_key))
            self.event_descs[i]:SetString(self:T(st.event_choices[i].desc_key))
        end
        self.event_modal:Show()
    else
        self.event_modal:Hide()
    end

    if self.expedition_subview ~= "draft" and st.phase == "relic_draft" and #st.relic_choices >= 3 then
        for i = 1, 3 do
            local rel = st.relic_choices[i]
            safe_set_texture(self.relic_icons[i], rel.sprite or "relic_ember_lens.tex")
            self.relic_buttons[i]:SetText(self:T(rel.name_key))
            self.relic_descs[i]:SetString(self:T(rel.desc_key))
        end
        self.relic_modal:Show()
    else
        self.relic_modal:Hide()
    end
end

function SRBoardScreen:RefreshTrials()
    local snap = Engine.GetBoardSnapshot(self.trial_state)
    self.mode_text:SetString(self:T("puzzle_label", snap.puzzle_id or 1, Constants.MAX_PUZZLE_ID))
    self.hint_text:SetString(self:T("puzzle_" .. tostring(snap.puzzle_id or 1) .. "_title") .. " — " .. self:T("puzzle_" .. tostring(snap.puzzle_id or 1) .. "_hint"))
    self.moves_text:SetString(self:T("moves_label", snap.moves_used, snap.max_moves) .. " (" .. self:T("par_label", snap.par_moves) .. ")")
    self.score_text:SetString(self:T("score_label", snap.score))
    self.enemies_text:SetString(self:T("enemies_left", snap.alive_enemies))

    local cur_stars = math.max(snap.stars or 0, self.trial_best_stars[snap.puzzle_id or 1] or 0)
    for i = 1, 3 do
        safe_set_texture(self.trial_star_imgs[i], (i <= cur_stars) and "badge_star_full.tex" or "badge_star_empty.tex")
    end
    local total_stars = 0
    for pid = 1, Constants.MAX_PUZZLE_ID do
        total_stars = total_stars + (self.trial_best_stars[pid] or 0)
    end
    self.total_stars_text:SetString(self:T("trials_total_stars", total_stars, Constants.MAX_TRIAL_STARS))

    local enemy_map = {}
    for i = 1, #snap.enemies do
        local e = snap.enemies[i]
        if e.hp > 0 then enemy_map[e.row .. ":" .. e.col] = e end
    end

    for r = 1, Engine.BOARD_SIZE do
        for c = 1, Engine.BOARD_SIZE do
            local tile = snap.grid[r][c]
            local cell = self.cell_widgets[r][c]
            local ttype = (tile.type == "vine" and tile.burning) and "flame" or tile.type
            safe_set_btn_texture(cell.btn, tile_tex_for(ttype), FALLBACK_TINTS[ttype])

            if tile.type == "stone" then cell.hg:Show() else cell.hg:Hide() end
            cell.overlay:Hide()

            local e = enemy_map[r .. ":" .. c]
            if e ~= nil then
                safe_set_texture(cell.unit, unit_tex_for_enemy(e.kind))
                cell.unit:Show()
                cell.hp:SetString(tostring(e.hp))
                local badge = primary_status_badge(e)
                if badge ~= nil then
                    safe_set_texture(cell.status, badge)
                    cell.status:Show()
                else
                    cell.status:Hide()
                end
            else
                cell.unit:Hide()
                cell.status:Hide()
                cell.hp:SetString("")
            end
        end
    end

    for i = 1, #Engine.RUNES do
        local rune_id = Engine.RUNES[i]
        local count = snap.inventory[rune_id] or 0
        local prefix = (rune_id == self.selected_rune) and "* " or ""
        self.rune_buttons[rune_id]:SetText(prefix .. self:T("rune_" .. rune_id) .. " (" .. tostring(count) .. ")")
    end

    if #snap.last_turn_reactions > 0 then
        local names = {}
        for i = 1, #snap.last_turn_reactions do
            table.insert(names, self:T("reaction_" .. snap.last_turn_reactions[i]))
        end
        self.reactions_text:SetString(table.concat(names, " / "))
    else
        self.reactions_text:SetString(self:T("reactions_none"))
    end
end

function SRBoardScreen:RefreshBoard()
    self:RefreshAll()
end

function SRBoardScreen:RefreshAll()
    self:RefreshExpedition()
    self:RefreshTrials()
    self:RefreshDirectionButtons()
    self:RefreshNavButtons()
    if self.status_text ~= nil then
        self.status_text:SetString(self.status_message)
    end
end

function SRBoardScreen:Close()
    if not self.is_open then
        return false
    end
    self.is_open = false
    if TheFrontEnd ~= nil and TheFrontEnd.PopScreen ~= nil then
        TheFrontEnd:PopScreen(self)
    end
    self:NotifyClosed()
    return true
end

function SRBoardScreen:OnControl(control, down)
    if SRBoardScreen._base ~= nil and SRBoardScreen._base.OnControl ~= nil then
        if SRBoardScreen._base.OnControl(self, control, down) then
            return true
        end
    end
    if not down and control == CONTROL_CANCEL then
        self:Close()
        return true
    end
    return false
end

function SRBoardScreen:OnDestroy()
    self:NotifyClosed()
    if SRBoardScreen._base ~= nil and SRBoardScreen._base.OnDestroy ~= nil then
        SRBoardScreen._base.OnDestroy(self)
    end
end

return SRBoardScreen
