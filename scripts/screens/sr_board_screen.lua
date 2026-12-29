-- Campfire Astrolabe Screen for Shattered Realms: Campfire Astrolabe.
-- Renders 3 tabs (Board, Codex, About & Links) using built-in DST widgets.

local Screen = require("widgets/screen")
local Widget = require("widgets/widget")
local Text = require("widgets/text")
local Image = require("widgets/image")
local TextButton = require("widgets/textbutton")
local ImageButton = require("widgets/imagebutton")

local Engine = require("sr_dst/board_engine")
local Locales = require("sr_dst/locales")
local Constants = require("sr_dst/constants")

local TILE_COLORS = {
    empty = { 0.14, 0.18, 0.28, 0.95 },
    chasm = { 0.05, 0.05, 0.09, 0.98 },
    wall = { 0.48, 0.46, 0.42, 0.98 },
    vine = { 0.18, 0.44, 0.24, 0.98 },
    flame = { 0.85, 0.34, 0.14, 0.98 },
    frost = { 0.24, 0.58, 0.82, 0.98 },
    steam = { 0.65, 0.72, 0.78, 0.95 },
    rift = { 0.48, 0.26, 0.72, 0.98 },
}

local TILE_GLYPHS = {
    empty = ".",
    chasm = "O",
    wall = "#",
    vine = "V",
    flame = "F",
    frost = "I",
    steam = "S",
    rift = "R",
}

local ENEMY_GLYPHS = {
    shade = "SH",
    frostling = "FR",
    briar_husk = "BH",
    ember_warden = "EW",
}

local function wrap_text(widget, width, height)
    if widget == nil then
        return widget
    end
    if widget.SetRegionSize ~= nil then
        widget:SetRegionSize(width, height)
    end
    if widget.EnableWordWrap ~= nil then
        widget:EnableWordWrap(true)
    end
    return widget
end

local function make_panel(parent, w, h, r, g, b, a)
    local img = parent:AddChild(Image("images/global.xml", "square.tex"))
    if img.SetSize ~= nil then
        img:SetSize(w, h)
    end
    if img.SetTint ~= nil then
        img:SetTint(r, g, b, a)
    end
    return img
end

local function make_button(parent, label, x, y, on_click, size)
    local btn = parent:AddChild(TextButton())
    btn:SetText(label)
    if btn.SetFont ~= nil and BODYTEXTFONT ~= nil then
        btn:SetFont(BODYTEXTFONT)
    end
    if btn.SetTextSize ~= nil then
        btn:SetTextSize(size or 22)
    end
    btn:SetPosition(x, y)
    btn:SetOnClick(on_click)
    return btn
end

local function make_text(parent, str, x, y, size, font, wrap_w, wrap_h)
    local txt = parent:AddChild(Text(font or BODYTEXTFONT, size or 22, str or ""))
    txt:SetPosition(x, y)
    if wrap_w ~= nil and wrap_h ~= nil then
        wrap_text(txt, wrap_w, wrap_h)
    end
    return txt
end

local function set_cell_tint(btn, r, g, b, a)
    if btn == nil then
        return
    end
    if btn.SetImageNormalColour ~= nil then
        btn:SetImageNormalColour(r, g, b, a)
    end
    if btn.SetImageFocusColour ~= nil then
        btn:SetImageFocusColour(math.min(1, r + 0.12), math.min(1, g + 0.12), math.min(1, b + 0.12), a)
    end
    if btn.image ~= nil and btn.image.SetTint ~= nil then
        btn.image:SetTint(r, g, b, a)
    end
end

local SRBoardScreen = Class(Screen, function(self, owner, options)
    Screen._ctor(self, "SRBoardScreen")

    self.owner = owner
    self.options = options or {}
    self.locale = self.options.locale or Locales.GetLocale("auto", nil)
    self.on_close = self.options.on_close
    self.url_opener = self.options.url_opener
    self.rpc_sender = self.options.rpc_sender
    self.is_open = true
    self._closed_notified = false

    self.active_tab = "board"
    self.selected_rune = "flame"
    self.rift_dir = "E"
    self.current_puzzle_id = 1
    self.state = Engine.LoadPuzzle(1)
    self.status_message = self:T("status_playing")
    self.last_opened_url = nil

    self.root = self:AddChild(Widget("sr_dst_root"))
    if ANCHOR_MIDDLE ~= nil and self.root.SetHAnchor ~= nil then
        self.root:SetHAnchor(ANCHOR_MIDDLE)
    end
    if ANCHOR_MIDDLE ~= nil and self.root.SetVAnchor ~= nil then
        self.root:SetVAnchor(ANCHOR_MIDDLE)
    end
    if SCALEMODE_PROPORTIONAL ~= nil and self.root.SetScaleMode ~= nil then
        self.root:SetScaleMode(SCALEMODE_PROPORTIONAL)
    end

    -- Backdrop and main frame.
    self.backdrop = make_panel(self.root, 1280, 760, 0.04, 0.05, 0.09, 0.80)
    self.frame = make_panel(self.root, 980, 660, 0.09, 0.12, 0.20, 0.96)

    self.title_text = make_text(self.root, self:T("mod_title"), 0, 294, 34, TITLEFONT)
    self.subtitle_text = make_text(self.root, self:T("mod_subtitle"), 0, 262, 18, BODYTEXTFONT)

    self.close_btn = make_button(self.root, self:T("btn_close"), 425, 290, function()
        self:Close()
    end, 22)

    -- Navigation tabs.
    self.tab_buttons = {
        board = make_button(self.root, self:T("tab_board"), -220, 226, function()
            self:SelectTab("board")
        end, 24),
        codex = make_button(self.root, self:T("tab_codex"), 0, 226, function()
            self:SelectTab("codex")
        end, 24),
        about = make_button(self.root, self:T("tab_about"), 220, 226, function()
            self:SelectTab("about")
        end, 24),
    }

    self.tab_panels = {
        board = self.root:AddChild(Widget("board_panel")),
        codex = self.root:AddChild(Widget("codex_panel")),
        about = self.root:AddChild(Widget("about_panel")),
    }

    self:BuildBoardPanel(self.tab_panels.board)
    self:BuildCodexPanel(self.tab_panels.codex)
    self:BuildAboutPanel(self.tab_panels.about)

    self:SelectTab("board")
    self:RefreshBoard()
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

function SRBoardScreen:BuildBoardPanel(panel)
    -- Mode / puzzle header controls.
    self.mode_text = make_text(panel, "", -270, 178, 20)
    self.moves_text = make_text(panel, "", -270, 152, 18)
    self.score_text = make_text(panel, "", 225, 178, 20)
    self.enemies_text = make_text(panel, "", 225, 152, 18)

    self.prev_btn = make_button(panel, self:T("btn_prev_puzzle"), -400, 178, function()
        local target = self.current_puzzle_id - 1
        if target < Constants.MIN_PUZZLE_ID then
            target = Constants.MAX_PUZZLE_ID
        end
        self:StartPuzzle(target)
    end, 18)

    self.next_btn = make_button(panel, self:T("btn_next_puzzle"), -140, 178, function()
        local target = self.current_puzzle_id + 1
        if target > Constants.MAX_PUZZLE_ID then
            target = Constants.MIN_PUZZLE_ID
        end
        self:StartPuzzle(target)
    end, 18)

    self.endless_btn = make_button(panel, self:T("btn_start_endless"), 385, 178, function()
        self:StartEndless(4242)
    end, 18)

    -- 6x6 board cells backed by full-size ImageButtons with centered non-clickable Text.
    self.cell_widgets = {}
    self.cell_buttons = {}
    local cell_size = 54
    local spacing = 58
    local start_x = -230
    local start_y = 104

    for r = 1, Engine.BOARD_SIZE do
        self.cell_widgets[r] = {}
        self.cell_buttons[r] = {}
        for c = 1, Engine.BOARD_SIZE do
            local cx = start_x + (c - 1) * spacing
            local cy = start_y - (r - 1) * spacing
            local row_idx, col_idx = r, c

            local btn = panel:AddChild(ImageButton("images/global.xml", "square.tex"))
            btn:SetPosition(cx, cy)
            if btn.ForceImageSize ~= nil then
                btn:ForceImageSize(cell_size, cell_size)
            end
            if btn.SetSize ~= nil then
                btn:SetSize(cell_size, cell_size)
            end
            set_cell_tint(btn, 0.14, 0.18, 0.28, 0.95)
            btn:SetOnClick(function()
                self:ClickCell(row_idx, col_idx)
            end)

            local lbl = btn:AddChild(Text(BODYTEXTFONT, 18, "."))
            lbl:SetPosition(0, 0)
            if lbl.SetClickable ~= nil then
                lbl:SetClickable(false)
            end

            self.cell_buttons[r][c] = btn
            self.cell_widgets[r][c] = { bg = btn.image or btn, btn = btn, label = lbl }
        end
    end

    -- Right-hand controls: runes, rift direction, reactions.
    self.rune_buttons = {}
    local rx = 255
    for i = 1, #Engine.RUNES do
        local rune_id = Engine.RUNES[i]
        local ry = 100 - (i - 1) * 34
        self.rune_buttons[rune_id] = make_button(panel, self:T("rune_" .. rune_id), rx, ry, function()
            self:SelectRune(rune_id)
        end, 20)
    end

    self.dir_label = make_text(panel, self:T("btn_select_dir", self:T("dir_" .. self.rift_dir)), rx, -86, 18)
    self.dir_buttons = {
        N = make_button(panel, self:T("dir_N"), rx - 75, -114, function() self:SetRiftDirection("N") end, 18),
        S = make_button(panel, self:T("dir_S"), rx - 25, -114, function() self:SetRiftDirection("S") end, 18),
        E = make_button(panel, self:T("dir_E"), rx + 25, -114, function() self:SetRiftDirection("E") end, 18),
        W = make_button(panel, self:T("dir_W"), rx + 75, -114, function() self:SetRiftDirection("W") end, 18),
    }

    self.reactions_heading = make_text(panel, self:T("reactions_heading"), rx, -152, 18)
    self.reactions_text = make_text(panel, self:T("reactions_none"), rx, -190, 16, BODYTEXTFONT, 300, 56)

    -- Hint placed cleanly below row 6 (row 6 bottom edge = -213).
    self.hint_text = make_text(panel, "", 0, -242, 17, BODYTEXTFONT, 860, 42)

    -- Bottom action bar.
    self.undo_btn = make_button(panel, self:T("btn_undo"), -260, -276, function()
        self:UndoMove()
    end, 20)
    self.reset_btn = make_button(panel, self:T("btn_reset"), -120, -276, function()
        self:ResetBoard()
    end, 20)
    self.claim_btn = make_button(panel, self:T("btn_claim"), 120, -276, function()
        self:ClaimReward()
    end, 20)

    self.status_text = make_text(panel, self.status_message, 0, -306, 18, BODYTEXTFONT, 880, 32)

    -- Relic Draft modal (shown only in endless relic_draft phase).
    self.relic_modal = panel:AddChild(Widget("relic_draft_modal"))
    self.relic_bg = make_panel(self.relic_modal, 760, 280, 0.06, 0.08, 0.14, 0.97)
    self.relic_title = make_text(self.relic_modal, self:T("relic_modal_title"), 0, 100, 24, TITLEFONT)
    self.relic_buttons = {}
    self.relic_descs = {}
    for i = 1, 3 do
        local idx = i
        local bx = (i - 2) * 235
        self.relic_buttons[i] = make_button(self.relic_modal, "", bx, 24, function()
            local choice = self.state.relic_choices[idx]
            if choice ~= nil then
                self:PickRelic(choice.id)
            end
        end, 20)
        self.relic_descs[i] = make_text(self.relic_modal, "", bx, -36, 15, BODYTEXTFONT, 200, 68)
    end
    self.relic_modal:Hide()
end

function SRBoardScreen:BuildCodexPanel(panel)
    make_text(panel, self:T("codex_runes_heading"), -230, 168, 24, TITLEFONT)
    local runes = Engine.GetRunesCatalog()
    for i = 1, #runes do
        local r = runes[i]
        local y = 118 - (i - 1) * 68
        make_text(panel, self:T(r.name_key), -230, y, 20)
        make_text(panel, self:T(r.desc_key), -230, y - 28, 15, BODYTEXTFONT, 390, 42)
    end

    make_text(panel, self:T("codex_reactions_heading"), 230, 168, 24, TITLEFONT)
    local reactions = Engine.GetReactionsCatalog()
    for i = 1, #reactions do
        local rx = reactions[i]
        local y = 118 - (i - 1) * 58
        make_text(panel, self:T(rx.name_key), 230, y, 19)
        make_text(panel, self:T(rx.desc_key), 230, y - 25, 14, BODYTEXTFONT, 390, 38)
    end
end

function SRBoardScreen:BuildAboutPanel(panel)
    make_text(panel, self:T("about_heading"), 0, 138, 28, TITLEFONT)
    make_text(panel, self:T("about_body"), 0, 68, 19, BODYTEXTFONT, 720, 90)
    make_text(panel, self:T("about_rule"), 0, -14, 17, BODYTEXTFONT, 720, 64)
    make_text(panel, self:T("about_version", Constants.MOD_VERSION), 0, -68, 17)

    self.demo_link_btn = make_button(panel, self:T("nav_demo"), -230, -132, function()
        self:OpenNavLink("demo")
    end, 22)
    self.site_link_btn = make_button(panel, self:T("nav_site"), 0, -132, function()
        self:OpenNavLink("site")
    end, 22)
    self.repo_link_btn = make_button(panel, self:T("nav_repo"), 230, -132, function()
        self:OpenNavLink("repo")
    end, 22)

    self.about_status_text = make_text(panel, "", 0, -192, 16, BODYTEXTFONT, 780, 48)
end

function SRBoardScreen:SelectTab(tab_id)
    if self.tab_panels[tab_id] == nil then
        return false
    end
    self.active_tab = tab_id
    for id, panel in pairs(self.tab_panels) do
        if id == tab_id then
            panel:Show()
        else
            panel:Hide()
        end
    end
    return true
end

function SRBoardScreen:SelectRune(rune_id)
    if self.state.inventory[rune_id] == nil then
        return false
    end
    self.selected_rune = rune_id
    self:RefreshBoard()
    return true
end

function SRBoardScreen:SetRiftDirection(dir)
    local valid = { N = true, S = true, E = true, W = true }
    if not valid[dir] then
        return false
    end
    self.rift_dir = dir
    if self.dir_label ~= nil then
        self.dir_label:SetString(self:T("btn_select_dir", self:T("dir_" .. dir)))
    end
    return true
end

function SRBoardScreen:StartPuzzle(puzzle_id)
    local next_state, err = Engine.LoadPuzzle(puzzle_id)
    if next_state == nil then
        return false, err
    end
    self.current_puzzle_id = puzzle_id
    self.state = next_state
    self.status_message = self:T("status_playing")
    self:AutoSelectAvailableRune()
    self:RefreshBoard()
    return true
end

function SRBoardScreen:StartEndless(seed)
    self.state = Engine.NewEndless(seed or 4242)
    self.status_message = self:T("status_playing")
    self:AutoSelectAvailableRune()
    self:RefreshBoard()
    return true
end

function SRBoardScreen:AutoSelectAvailableRune()
    if (self.state.inventory[self.selected_rune] or 0) > 0 then
        return
    end
    for i = 1, #Engine.RUNES do
        local r = Engine.RUNES[i]
        if (self.state.inventory[r] or 0) > 0 then
            self.selected_rune = r
            return
        end
    end
end

function SRBoardScreen:ClickCell(r, c)
    local dir = nil
    if self.selected_rune == "rift" then
        dir = self.rift_dir
    end
    local ok, reason = Engine.ApplyRune(self.state, self.selected_rune, r, c, dir)
    if not ok then
        self.status_message = self:T("status_invalid_move", tostring(reason))
    elseif self.state.phase == "relic_draft" then
        self.status_message = self:T("status_wave_cleared")
    elseif self.state.status == "won" then
        self.status_message = self:T("status_won")
    elseif self.state.status == "lost" then
        self.status_message = self:T("status_lost")
    else
        self.status_message = self:T("status_playing")
    end
    self:AutoSelectAvailableRune()
    self:RefreshBoard()
    return ok, reason
end

function SRBoardScreen:PickRelic(relic_id)
    local ok, err = Engine.PickRelic(self.state, relic_id)
    if ok then
        self.status_message = self:T("status_playing")
        self:AutoSelectAvailableRune()
    else
        self.status_message = self:T("status_invalid_move", tostring(err))
    end
    self:RefreshBoard()
    return ok, err
end

function SRBoardScreen:UndoMove()
    local ok = Engine.UndoMove(self.state)
    if ok then
        self:AutoSelectAvailableRune()
        self.status_message = self:T("status_playing")
        self:RefreshBoard()
    end
    return ok
end

function SRBoardScreen:ResetBoard()
    self.state = Engine.Reset(self.state)
    self.status_message = self:T("status_playing")
    self:AutoSelectAvailableRune()
    self:RefreshBoard()
    return true
end

function SRBoardScreen:ClaimReward()
    local mode = self.state.mode
    if mode == "puzzle" then
        if self.state.status ~= "won" then
            self.status_message = self:T("status_claim_unsolved")
            self:RefreshBoard()
            return false, nil, mode
        end
    else
        if (self.state.waves_cleared or 0) < 1 then
            self.status_message = self:T("status_claim_unsolved")
            self:RefreshBoard()
            return false, nil, mode
        end
    end

    local claim_id = (mode == "puzzle") and (self.state.puzzle_id or self.current_puzzle_id) or self.state.waves_cleared
    local move_log, log_err = Engine.SerializeActionLog(self.state)
    if move_log == nil then
        self.status_message = self:T("status_claim_invalid")
        self:RefreshBoard()
        return false, claim_id, mode, log_err
    end
    local run_seed = (mode == "endless") and self.state.initial_seed or nil

    if type(self.rpc_sender) == "function" then
        self.rpc_sender(claim_id, mode, move_log, run_seed)
        self.status_message = self:T("status_claim_sent")
        self:RefreshBoard()
        return true, claim_id, mode, move_log, run_seed
    end

    if type(SendModRPCToServer) == "function" and type(GetModRPC) == "function" then
        local rpc = GetModRPC(Constants.MOD_ID, "claim_sanity")
        if rpc ~= nil then
            SendModRPCToServer(rpc, claim_id, mode, move_log, run_seed)
            self.status_message = self:T("status_claim_sent")
            self:RefreshBoard()
            return true, claim_id, mode, move_log, run_seed
        end
    end

    self.status_message = self:T("status_claim_invalid")
    self:RefreshBoard()
    return false, claim_id, mode
end

function SRBoardScreen:OpenNavLink(link_key)
    local url = Constants.URLS[link_key]
    if url == nil then
        return false, nil
    end
    local opened = Constants.SafeOpenURL(url, self.url_opener)
    self.last_opened_url = url
    if self.about_status_text ~= nil then
        if opened then
            self.about_status_text:SetString(self:T("nav_opened", url))
        else
            self.about_status_text:SetString(self:T("nav_unavailable", url))
        end
    end
    return opened, url
end

function SRBoardScreen:RefreshBoard()
    local snap = Engine.GetBoardSnapshot(self.state)

    if snap.mode == "puzzle" then
        self.mode_text:SetString(self:T("puzzle_label", snap.puzzle_id or 1, Constants.MAX_PUZZLE_ID))
        local title_key = "puzzle_" .. tostring(snap.puzzle_id or 1) .. "_title"
        local hint_key = "puzzle_" .. tostring(snap.puzzle_id or 1) .. "_hint"
        self.hint_text:SetString(self:T(title_key) .. " - " .. self:T(hint_key))
    else
        self.mode_text:SetString(self:T("wave_label", snap.wave or 1))
        self.hint_text:SetString(self:T("mode_endless") .. " (" .. tostring(snap.waves_cleared or 0) .. ")")
    end

    self.moves_text:SetString(self:T("moves_label", snap.moves_used, snap.max_moves))
    self.score_text:SetString(self:T("score_label", snap.score))
    self.enemies_text:SetString(self:T("enemies_left", snap.alive_enemies))
    self.status_text:SetString(self.status_message)

    -- Build lookup map for alive enemies.
    local enemy_map = {}
    for i = 1, #snap.enemies do
        local e = snap.enemies[i]
        if e.hp > 0 then
            enemy_map[e.row .. ":" .. e.col] = e
        end
    end

    for r = 1, Engine.BOARD_SIZE do
        for c = 1, Engine.BOARD_SIZE do
            local tile = snap.grid[r][c]
            local cell = self.cell_widgets[r][c]
            local color = TILE_COLORS[tile.type] or TILE_COLORS.empty
            if tile.type == "vine" and tile.burning then
                color = TILE_COLORS.flame
            end
            set_cell_tint(cell.btn, color[1], color[2], color[3], color[4])

            local e = enemy_map[r .. ":" .. c]
            local label = TILE_GLYPHS[tile.type] or "."
            if tile.type == "vine" and tile.burning then
                label = "V*"
            end
            if e ~= nil then
                local badges = ""
                if e.frozen > 0 then badges = badges .. "F" end
                if e.stunned > 0 then badges = badges .. "!" end
                if e.burning > 0 then badges = badges .. "*" end
                label = (ENEMY_GLYPHS[e.kind] or "EN") .. tostring(e.hp) .. badges
            end
            cell.label:SetString(label)
        end
    end

    for i = 1, #Engine.RUNES do
        local rune_id = Engine.RUNES[i]
        local count = snap.inventory[rune_id] or 0
        local prefix = (rune_id == self.selected_rune) and "> " or ""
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

    if snap.phase == "relic_draft" and #snap.relic_choices == 3 then
        self.relic_modal:Show()
        for i = 1, 3 do
            local rel = snap.relic_choices[i]
            self.relic_buttons[i]:SetText(self:T(rel.name_key))
            self.relic_descs[i]:SetString(self:T(rel.desc_key))
        end
    else
        self.relic_modal:Hide()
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
