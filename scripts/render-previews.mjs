#!/usr/bin/env node
// Pure Node.js 22 visual preview renderer for sr-dst v1.0.0.
// Decodes the REAL compiled KTEX .tex + .xml atlases and runs REAL lua5.1 board_engine.lua
// state to render 4 crisp 1280x720 showcase PNGs into the target directory.

import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { Canvas, decodeKTEX, encodePNG } from "./gen-assets.mjs";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT = path.resolve(__dirname, "..");

const DEFAULT_OUT = path.join(ROOT, "dist", "previews");

const outArgIdx = process.argv.indexOf("--out");
const OUT_DIR = outArgIdx >= 0 && process.argv[outArgIdx + 1] ? process.argv[outArgIdx + 1] : DEFAULT_OUT;

// Crisp 5x7 ASCII bitmap font for UI labels and metrics.
const FONT_5X7 = {
  A: ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
  B: ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
  C: ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
  D: ["11100", "10010", "10001", "10001", "10001", "10010", "11100"],
  E: ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
  F: ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
  G: ["01110", "10001", "10000", "10111", "10001", "10001", "01110"],
  H: ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
  I: ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
  J: ["00111", "00010", "00010", "00010", "10010", "10010", "01100"],
  K: ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
  L: ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
  M: ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
  N: ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
  O: ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
  P: ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
  Q: ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
  R: ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
  S: ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
  T: ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
  U: ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
  V: ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
  W: ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
  X: ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
  Y: ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
  Z: ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
  "0": ["01110", "10011", "10101", "10101", "11001", "10001", "01110"],
  "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
  "2": ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
  "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
  "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
  "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
  "6": ["01110", "10000", "11110", "10001", "10001", "10001", "01110"],
  "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
  "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
  "9": ["01110", "10001", "10001", "01111", "00001", "00001", "01110"],
  " ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
  "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
  "+": ["00000", "00100", "00100", "11111", "00100", "00100", "00000"],
  ":": ["00000", "00100", "00100", "00000", "00100", "00100", "00000"],
  ".": ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
  ",": ["00000", "00000", "00000", "00000", "00000", "00100", "01000"],
  "/": ["00001", "00010", "00100", "00100", "01000", "10000", "00000"],
  "(": ["00010", "00100", "01000", "01000", "01000", "00100", "00010"],
  ")": ["01000", "00100", "00010", "00010", "00010", "00100", "01000"],
  "[": ["01110", "01000", "01000", "01000", "01000", "01000", "01110"],
  "]": ["01110", "00010", "00010", "00010", "00010", "00010", "01110"],
  "%": ["11001", "11010", "00100", "00100", "01011", "10011", "00000"],
  "*": ["00000", "10101", "01110", "11111", "01110", "10101", "00000"],
  "!": ["00100", "00100", "00100", "00100", "00100", "00000", "00100"],
  "&": ["01100", "10010", "10100", "01000", "10101", "10010", "01101"],
  "|": ["00100", "00100", "00100", "00100", "00100", "00100", "00100"],
  "_": ["00000", "00000", "00000", "00000", "00000", "00000", "11111"],
  ">": ["10000", "01000", "00100", "00010", "00100", "01000", "10000"],
  "'": ["00100", "00100", "00000", "00000", "00000", "00000", "00000"],
};

function drawText(canvas, str, x, y, scale = 2, col = [245, 236, 214], shadow = true) {
  const up = String(str).toUpperCase();
  let cursor = Math.round(x);
  for (let i = 0; i < up.length; i++) {
    const ch = FONT_5X7[up[i]] || FONT_5X7[" "];
    for (let ry = 0; ry < 7; ry++) {
      for (let rx = 0; rx < 5; rx++) {
        if (ch[ry][rx] === "1") {
          if (shadow) {
            canvas.rect(cursor + rx * scale + 1, y + ry * scale + 1, scale, scale, [10, 10, 16], 0.85);
          }
          canvas.rect(cursor + rx * scale, y + ry * scale, scale, scale, col, 1);
        }
      }
    }
    cursor += Math.round(6 * scale);
  }
}

function loadDecodedAtlas(xmlRel, texRel) {
  const ktex = decodeKTEX(fs.readFileSync(path.join(ROOT, texRel)));
  const xmlText = fs.readFileSync(path.join(ROOT, xmlRel), "utf8");
  const sprites = new Map();
  const re = /<Element\s+name="([^"]+)"\s+u1="([^"]+)"\s+u2="([^"]+)"\s+v1="([^"]+)"\s+v2="([^"]+)"\s*\/>/g;
  let m;
  while ((m = re.exec(xmlText)) !== null) {
    const name = m[1];
    const u1 = Number(m[2]);
    const u2 = Number(m[3]);
    const v1 = Number(m[4]);
    const v2 = Number(m[5]);
    const x0 = Math.floor(u1 * ktex.width);
    const x1 = Math.ceil(u2 * ktex.width);
    const y0 = Math.floor((1 - v2) * ktex.height);
    const y1 = Math.ceil((1 - v1) * ktex.height);
    const w = Math.max(1, x1 - x0);
    const h = Math.max(1, y1 - y0);
    const spr = new Canvas(w, h);
    for (let sy = 0; sy < h; sy++) {
      for (let sx = 0; sx < w; sx++) {
        const ax = Math.min(ktex.width - 1, Math.max(0, x0 + sx));
        const ay = Math.min(ktex.height - 1, Math.max(0, y0 + sy));
        const si = (ay * ktex.width + ax) * 4;
        spr.buf[(sy * w + sx) * 4] = ktex.rgba[si];
        spr.buf[(sy * w + sx) * 4 + 1] = ktex.rgba[si + 1];
        spr.buf[(sy * w + sx) * 4 + 2] = ktex.rgba[si + 2];
        spr.buf[(sy * w + sx) * 4 + 3] = ktex.rgba[si + 3];
      }
    }
    sprites.set(name, spr);
  }
  return { ktex, sprites };
}

function drawGothicBackdrop(c, uiSprites, title, subtitle, seasonSprite = "season_winter.tex", seasonText = "WINTER +1 FROST") {
  for (let y = 0; y < c.h; y++) {
    const t = y / (c.h - 1);
    for (let x = 0; x < c.w; x++) {
      c.px(x, y, [Math.round(14 + t * 12), Math.round(17 + t * 12), Math.round(28 + t * 16)], 1);
    }
  }
  c.rect(24, 20, 1232, 680, [22, 26, 40], 0.96);
  c.rectOutline(22, 18, 1236, 684, 3, [202, 164, 92], 0.95);
  c.rectOutline(28, 24, 1224, 672, 1.5, [112, 86, 44], 0.85);

  c.blitScaled(uiSprites.get("ornament_tl.tex"), 24, 20, 44, 44);
  c.blitScaled(uiSprites.get("ornament_tr.tex"), 1212, 20, 44, 44);
  c.blitScaled(uiSprites.get("ornament_bl.tex"), 24, 656, 44, 44);
  c.blitScaled(uiSprites.get("ornament_br.tex"), 1212, 656, 44, 44);

  c.rect(40, 34, 1200, 62, [16, 20, 32], 0.95);
  c.rectOutline(40, 34, 1200, 62, 1.5, [142, 112, 58], 0.85);
  c.blitScaled(uiSprites.get("emblem_campfire_sanctum.tex"), 52, 40, 50, 50);
  drawText(c, title, 114, 43, 2.5, [248, 232, 186]);
  drawText(c, subtitle, 114, 71, 1.5, [158, 184, 212]);

  // Right-aligned season/status pill with clean divider.
  c.rect(942, 41, 286, 48, [24, 30, 46], 0.96);
  c.rectOutline(942, 41, 286, 48, 1.5, [156, 126, 68], 0.9);
  c.blitScaled(uiSprites.get(seasonSprite), 950, 45, 40, 40);
  drawText(c, seasonText, 998, 59, 1.8, [148, 220, 250]);
}

function queryLuaEngineSnapshot() {
  const luaCode = `
    package.path = "./scripts/?.lua;" .. package.path
    local Engine = require("sr_dst/board_engine")
    local Data = require("sr_dst/expedition_data")

    -- 1. Build a dramatic live Node 8 Boss battle snapshot in Winter Permafrost!
    local exp = Engine.NewExpedition({"hakuto", "sekien", "aoiro"}, "winter", 7777)
    exp.relics = {"ember_lens", "cryo_prism", "world_seed", "phoenix_feather"}
    exp.nodes_cleared = 7
    Engine.EnterNode(exp, 8)
    Engine.MoveHero(exp, "hakuto", 2, 2)
    exp.heroes[1].ult = 100
    exp.heroes[2].ult = 65
    exp.heroes[3].ult = 45
    exp.heroes[2].row, exp.heroes[2].col = 4, 2
    exp.heroes[3].row, exp.heroes[3].col = 3, 1
    exp.enemies[1].hp = 19
    exp.enemies[1].frost = 2
    exp.enemies[1].vulnerable = 1
    exp.enemies[2].frozen = 2
    exp.enemies[3].burning = 2
    local reach = Engine.GetReachableTiles(exp, "aoiro")

    -- 2. Build live Trial 8 snapshot!
    local tr8 = Engine.LoadPuzzle(8)

    local function enc_grid(g)
      local rows = {}
      for r=1,6 do
        local cols = {}
        for c=1,6 do cols[c] = string.format('"%s"', g[r][c].type) end
        rows[r] = "[" .. table.concat(cols, ",") .. "]"
      end
      return "[" .. table.concat(rows, ",") .. "]"
    end
    local function enc_units(list)
      local out = {}
      for i=1,#list do
        local u = list[i]
        out[#out+1] = string.format(
          '{"id":"%s","sprite":"%s","row":%d,"col":%d,"hp":%d,"max_hp":%d,"shield":%d,"ult":%d,"frost":%d,"frozen":%d,"burning":%d,"poison":%d,"vuln":%d,"phoenix":%s}',
          u.id or u.kind, u.sprite or "", u.row, u.col, u.hp, u.max_hp, u.shield or 0, u.ult or 0,
          u.frost or 0, u.frozen or 0, u.burning or 0, u.poison or 0, u.vulnerable or 0,
          (u.phoenix_ready == true) and "true" or "false"
        )
      end
      return "[" .. table.concat(out, ",") .. "]"
    end
    local function enc_strs(list)
      local out = {}
      for i=1,#list do out[i] = string.format('"%s"', list[i]) end
      return "[" .. table.concat(out, ",") .. "]"
    end
    local function enc_reach(list)
      local out = {}
      for i=1,#list do out[i] = string.format('[%d,%d]', list[i].row, list[i].col) end
      return "[" .. table.concat(out, ",") .. "]"
    end

    print(string.format(
      '{"exp":{"turn":%d,"ap":%d,"max_ap":%d,"score":%d,"grid":%s,"heroes":%s,"enemies":%s,"hand":%s,"relics":%s,"reach":%s},"trial8":{"id":8,"par":%d,"max_moves":%d,"grid":%s,"enemies":%s,"inv":{"rift":%d,"vine":%d,"flame":%d,"wall":%d,"frost":%d}}}',
      exp.turn, exp.ap, exp.max_ap, exp.score, enc_grid(exp.grid), enc_units(exp.heroes), enc_units(exp.enemies),
      enc_strs(exp.hand), enc_strs(exp.relics), enc_reach(reach),
      tr8.par_moves, tr8.max_moves, enc_grid(tr8.grid), enc_units(tr8.enemies),
      tr8.inventory.rift, tr8.inventory.vine, tr8.inventory.flame, tr8.inventory.wall, tr8.inventory.frost
    ))
  `;
  const raw = execFileSync("lua5.1", ["-e", luaCode], { cwd: ROOT, encoding: "utf8" });
  return JSON.parse(raw.trim());
}

function render01AtlasSheet(uiAtlas) {
  const c = new Canvas(1280, 720);
  drawGothicBackdrop(
    c,
    uiAtlas.sprites,
    "SR-DST V1.0.0 KTEX ATLAS SHEET",
    "DECODED FROM IMAGES/SR_ASTRAL_UI.TEX (512X512 RGBA8888, 80 SPRITES)",
    "season_autumn.tex",
    "KTEX 0XFFF02240"
  );

  const ax = 56;
  const ay = 122;
  for (let y = 0; y < 512; y += 16) {
    for (let x = 0; x < 512; x += 16) {
      const dark = ((x >> 4) + (y >> 4)) % 2 === 0;
      c.rect(ax + x, ay + y, 16, 16, dark ? [26, 28, 38] : [36, 38, 52], 1);
    }
  }
  const atlasCanvas = new Canvas(uiAtlas.ktex.width, uiAtlas.ktex.height);
  atlasCanvas.buf = Buffer.from(uiAtlas.ktex.rgba);
  c.blit(atlasCanvas, ax, ay);
  c.rectOutline(ax - 2, ay - 2, 516, 516, 2, [218, 179, 102], 1);
  drawText(c, "RAW DECODED 512X512 KTEX ATLAS (4PX GUTTERS)", ax, ay + 524, 1.8, [226, 206, 152]);

  const gx = 602;
  const drawStrip = (title, y, names, sz = 72, gap = 10) => {
    drawText(c, title, gx, y, 1.8, [242, 214, 146]);
    names.forEach((nm, i) => {
      const sx = gx + i * (sz + gap);
      const sy = y + 22;
      c.rect(sx, sy, sz, sz, [18, 22, 34], 0.95);
      c.rectOutline(sx, sy, sz, sz, 1.5, [152, 122, 68], 0.85);
      c.blitScaled(uiAtlas.sprites.get(nm), sx + 4, sy + 4, sz - 8, sz - 8);
    });
  };

  drawStrip("5 SR HEROES: HAKUTO / SEKIEN / SHADOW / AOIRO / KAIJIN", 122, [
    "hero_hakuto.tex", "hero_sekien.tex", "hero_shadow.tex", "hero_aoiro.tex", "hero_kaijin.tex",
  ], 86, 14);

  drawStrip("6 CONSTANT ENEMIES + SHADOW COLOSSUS BOSS", 244, [
    "enemy_shade.tex", "enemy_frostling.tex", "enemy_briar_husk.tex",
    "enemy_ember_warden.tex", "enemy_hound_wraith.tex", "enemy_clockwork_rook.tex", "boss_shadow_colossus.tex",
  ], 76, 10);

  drawStrip("10 ELEMENTAL & HIGH-GROUND TERRAINS", 358, [
    "tile_grass.tex", "tile_stone.tex", "tile_chasm.tex", "tile_wall.tex", "tile_vine.tex",
    "tile_flame.tex", "tile_frost.tex", "tile_steam.tex", "tile_rift.tex", "tile_world_tree.tex",
  ], 56, 6);

  drawStrip("10 ASTRAL RELICS", 456, [
    "relic_ember_lens.tex", "relic_cryo_prism.tex", "relic_mason_seal.tex", "relic_thorn_heart.tex",
    "relic_rift_magnet.tex", "relic_campfire_aura.tex", "relic_moon_dial.tex", "relic_phoenix_feather.tex",
    "relic_shadow_censer.tex", "relic_world_seed.tex",
  ], 56, 6);

  drawStrip("4 DST SEASONS + 5 ELEMENTAL RUNE TABLETS", 554, [
    "season_autumn.tex", "season_winter.tex", "season_spring.tex", "season_summer.tex",
    "rune_flame.tex", "rune_frost.tex", "rune_wall.tex", "rune_vine.tex", "rune_rift.tex",
  ], 62, 8);

  return encodePNG(c.w, c.h, c.buf);
}

function render02ExpeditionUI(uiAtlas, snap) {
  const c = new Canvas(1280, 720);
  drawGothicBackdrop(
    c,
    uiAtlas.sprites,
    "MODE 1: CONSTELLATION EXPEDITION (NODE 8/8 BOSS)",
    "5-HERO ROGUELIKE | HIGH GROUND +25% | 18 CARDS | 10 RELICS | LIVE DST SEASON",
    "season_winter.tex",
    "WINTER +1 FROST"
  );

  const tabs = [
    ["[1] EXPEDITION", 76, 240, true],
    ["[2] ALCHEMY TRIALS (8)", 336, 300, false],
    ["[3] CODEX & LINKS", 656, 260, false],
  ];
  for (const [label, tx, tw, active] of tabs) {
    c.rect(tx, 106, tw, 30, active ? [68, 54, 34] : [26, 30, 46], 0.95);
    c.rectOutline(tx, 106, tw, 30, 1.5, active ? [242, 206, 128] : [94, 84, 68], 0.9);
    drawText(c, label, tx + 16, 114, 2, active ? [255, 242, 202] : [168, 178, 198]);
  }

  const bx0 = 76;
  const by0 = 152;
  const cell = 70;
  const gap = 4;
  const heroMap = new Map(snap.exp.heroes.map((h) => [`${h.row}:${h.col}`, h]));
  const enemyMap = new Map(snap.exp.enemies.map((e) => [`${e.row}:${e.col}`, e]));
  const reachSet = new Set(snap.exp.reach.map(([r, col]) => `${r}:${col}`));

  for (let r = 1; r <= 6; r++) {
    for (let col = 1; col <= 6; col++) {
      const px = bx0 + (col - 1) * (cell + gap);
      const py = by0 + (r - 1) * (cell + gap);
      const ttype = snap.exp.grid[r - 1][col - 1];
      c.blitScaled(uiAtlas.sprites.get(`tile_${ttype}.tex`), px, py, cell, cell);
      if (ttype === "stone") {
        c.blitScaled(uiAtlas.sprites.get("badge_highground.tex"), px + 4, py + 4, 20, 20);
      }
      const key = `${r}:${col}`;
      if (reachSet.has(key)) {
        c.blitScaled(uiAtlas.sprites.get("tile_move_range.tex"), px, py, cell, cell);
      }
      const h = heroMap.get(key);
      const e = enemyMap.get(key);
      const unit = h || e;
      if (h && h.id === "hakuto") {
        c.blitScaled(uiAtlas.sprites.get("tile_select_frame.tex"), px, py, cell, cell);
      }
      if (unit) {
        c.blitScaled(uiAtlas.sprites.get(unit.sprite), px + 5, py + 3, cell - 10, cell - 10);
        const stTex = unit.frozen > 0 ? "badge_freeze.tex"
          : unit.frost > 0 ? "badge_frost.tex"
          : unit.burning > 0 ? "badge_burn.tex"
          : unit.vuln > 0 ? "badge_vuln.tex"
          : unit.phoenix ? "badge_phoenix.tex" : null;
        if (stTex) c.blitScaled(uiAtlas.sprites.get(stTex), px + cell - 22, py + 3, 20, 20);
        const hpStr = unit.shield > 0 ? `${unit.hp}+${unit.shield}` : `${unit.hp}`;
        c.rect(px + 8, py + cell - 18, cell - 16, 15, [12, 12, 20], 0.85);
        drawText(c, hpStr, px + 18, py + cell - 16, 1.5, h ? [144, 240, 178] : [255, 142, 142], false);
      }
    }
  }

  const rx = 556;
  c.rect(rx, 152, 660, 44, [24, 30, 46], 0.96);
  c.rectOutline(rx, 152, 660, 44, 1.5, [164, 134, 76], 0.9);
  c.blitScaled(uiAtlas.sprites.get("badge_ap.tex"), rx + 12, 160, 28, 28);
  drawText(c, `TURN ${snap.exp.turn}  |  AP ${snap.exp.ap}/${snap.exp.max_ap}  |  BOSS: SHADOW COLOSSUS`, rx + 48, 166, 2, [246, 234, 198]);

  const heroNames = { hakuto: "HAKUTO (HIGH GROUND +25%)", sekien: "SEKIEN (PHOENIX READY)", aoiro: "AOIRO (WORLD TREE +HP/ULT)" };
  snap.exp.heroes.forEach((h, i) => {
    const hy = 208 + i * 94;
    c.rect(rx, hy, 660, 84, [26, 32, 48], 0.95);
    c.rectOutline(rx, hy, 660, 84, 1.5, i === 0 ? [246, 212, 128] : [102, 112, 140], 0.9);
    c.blitScaled(uiAtlas.sprites.get(h.sprite), rx + 10, hy + 10, 64, 64);
    drawText(c, heroNames[h.id] || h.id, rx + 88, hy + 12, 2, [250, 238, 206]);
    c.blitScaled(uiAtlas.sprites.get("badge_heart.tex"), rx + 88, hy + 42, 22, 22);
    drawText(c, `${h.hp}/${h.max_hp}`, rx + 114, hy + 46, 2, [255, 150, 150]);
    c.blitScaled(uiAtlas.sprites.get("badge_shield.tex"), rx + 210, hy + 42, 22, 22);
    drawText(c, `${h.shield}`, rx + 236, hy + 46, 2, [156, 204, 246]);
    c.blitScaled(uiAtlas.sprites.get("badge_ult.tex"), rx + 306, hy + 42, 22, 22);
    c.rect(rx + 334, hy + 46, 160, 16, [14, 16, 24], 1);
    c.rect(rx + 336, hy + 48, Math.round(156 * (h.ult / 100)), 12, h.ult >= 100 ? [246, 198, 76] : [96, 198, 238], 1);
    drawText(c, h.ult >= 100 ? "ULT READY!" : `${h.ult}%`, rx + 506, hy + 46, 2, h.ult >= 100 ? [255, 224, 116] : [196, 212, 234]);
  });

  const rely = 498;
  drawText(c, "ACTIVE ASTRAL RELICS:", rx, rely, 2, [232, 202, 138]);
  snap.exp.relics.forEach((rid, i) => {
    const rpx = rx + i * 74;
    c.blitScaled(uiAtlas.sprites.get(`relic_${rid}.tex`), rpx, rely + 22, 62, 62);
  });

  const nodeIcons = [
    "node_skirmish.tex", "node_event.tex", "node_skirmish.tex", "node_campfire.tex",
    "node_elite.tex", "node_relic.tex", "node_elite.tex", "node_boss.tex",
  ];
  drawText(c, "8-NODE CONSTELLATION:", rx + 324, rely, 2, [232, 202, 138]);
  nodeIcons.forEach((ico, i) => {
    const nx = rx + 324 + i * 42;
    c.rect(nx, rely + 32, 36, 36, i === 7 ? [78, 42, 108] : [30, 38, 56], 0.95);
    c.rectOutline(nx, rely + 32, 36, 36, 1.5, i === 7 ? [250, 214, 124] : [110, 128, 152], 0.9);
    c.blitScaled(uiAtlas.sprites.get(ico), nx + 4, rely + 36, 28, 28);
  });

  const cardMeta = {
    glacial_lance: ["GLACIAL LANCE", "1 AP | FROST +2", "card_attack.tex"],
    frost_nova: ["FROST NOVA", "2 AP | AOE FROST", "card_skill.tex"],
    ember_bolt: ["EMBER BOLT", "1 AP | BURN/SHATTER", "card_attack.tex"],
    solar_flare: ["SOLAR FLARE", "2 AP | CROSS FLAME", "card_attack.tex"],
    wildfire_seed: ["WILDFIRE SEED", "1 AP | VINE CHAIN", "card_tactic.tex"],
    thorn_snare: ["THORN SNARE", "1 AP | ROOT + POISON", "card_skill.tex"],
    venom_volley: ["VENOM VOLLEY", "1 AP | POISON +3", "card_attack.tex"],
    rift_shove: ["RIFT SHOVE", "1 AP | PUSH 1 TILE", "card_tactic.tex"],
    highland_shift: ["HIGHLAND SHIFT", "1 AP | STONE +25%", "card_tactic.tex"],
    world_tree_blessing: ["TREE BLESSING", "2 AP | HEAL+SHIELD", "card_ult.tex"],
    hearth_mending: ["HEARTH MENDING", "1 AP | HEAL +4", "card_skill.tex"],
    bramble_barrage: ["BRAMBLE WAVE", "2 AP | AOE VINE", "card_skill.tex"],
  };
  snap.exp.hand.slice(0, 4).forEach((cid, i) => {
    const hx = 76 + i * 288;
    const hy = 602;
    const meta = cardMeta[cid] || [cid, "1 AP | TACTIC", "card_tactic.tex"];
    c.rect(hx, hy, 272, 74, [28, 34, 52], 0.96);
    c.rectOutline(hx, hy, 272, 74, 2, i === 0 ? [246, 206, 118] : [132, 112, 74], 0.95);
    c.blitScaled(uiAtlas.sprites.get(meta[2]), hx + 12, hy + 18, 38, 38);
    drawText(c, meta[0], hx + 60, hy + 16, 2, [250, 238, 202]);
    drawText(c, meta[1], hx + 60, hy + 44, 1.5, [156, 208, 236]);
  });

  return encodePNG(c.w, c.h, c.buf);
}

function render03TrialsUI(uiAtlas, snap) {
  const c = new Canvas(1280, 720);
  drawGothicBackdrop(
    c,
    uiAtlas.sprites,
    "MODE 2: ELEMENTAL ALCHEMY TRIALS (8/8)",
    "TRIAL 8: ALCHEMIST'S GRAND CHAIN | PAR 3 MOVES | SERVER REPLAY VERIFIED",
    "season_summer.tex",
    "24/24 PAR STARS"
  );

  for (let i = 0; i < 3; i++) {
    c.blitScaled(uiAtlas.sprites.get("badge_star_full.tex"), 88 + i * 40, 108, 34, 34);
  }
  drawText(c, "TRIAL 8/8  |  TOTAL SCORE: 24/24 STARS", 224, 118, 2, [248, 218, 126]);

  const bx0 = 88;
  const by0 = 158;
  const cell = 74;
  const gap = 4;
  const enemyMap = new Map(snap.trial8.enemies.map((e) => [`${e.row}:${e.col}`, e]));

  for (let r = 1; r <= 6; r++) {
    for (let col = 1; col <= 6; col++) {
      const px = bx0 + (col - 1) * (cell + gap);
      const py = by0 + (r - 1) * (cell + gap);
      const ttype = snap.trial8.grid[r - 1][col - 1];
      c.blitScaled(uiAtlas.sprites.get(`tile_${ttype}.tex`), px, py, cell, cell);
      const e = enemyMap.get(`${r}:${col}`);
      if (e) {
        c.blitScaled(uiAtlas.sprites.get(e.sprite), px + 6, py + 4, cell - 12, cell - 12);
        c.rect(px + 14, py + cell - 20, cell - 28, 16, [12, 12, 20], 0.86);
        drawText(c, `HP ${e.hp}`, px + 20, py + cell - 18, 1.5, [255, 146, 146], false);
      }
    }
  }

  const rx = 610;
  drawText(c, "ELEMENTAL RUNE PALETTE (ZERO ASCII):", rx, 160, 2, [242, 214, 146]);
  const runes = [
    ["flame", "FLAME RUNE", snap.trial8.inv.flame],
    ["frost", "FROST RUNE", snap.trial8.inv.frost],
    ["wall", "WALL RUNE", snap.trial8.inv.wall],
    ["vine", "VINE RUNE", snap.trial8.inv.vine],
    ["rift", "RIFT RUNE (SELECTED)", snap.trial8.inv.rift],
  ];
  runes.forEach(([id, label, count], i) => {
    const ry = 192 + i * 62;
    const selected = id === "rift";
    c.rect(rx, ry, 580, 54, selected ? [58, 42, 86] : [26, 30, 46], 0.96);
    c.rectOutline(rx, ry, 580, 54, 1.5, selected ? [246, 212, 128] : [104, 100, 124], 0.9);
    c.blitScaled(uiAtlas.sprites.get(`rune_${id}.tex`), rx + 8, ry + 5, 44, 44);
    drawText(c, `${label}  X${count}`, rx + 66, ry + 19, 2, selected ? [255, 240, 192] : [206, 214, 230]);
  });

  drawText(c, "RIFT PUSH DIRECTION:", rx, 514, 2, [232, 202, 138]);
  ["dir_n.tex", "dir_s.tex", "dir_e.tex", "dir_w.tex"].forEach((tex, i) => {
    const dx = rx + 266 + i * 56;
    const sel = tex === "dir_e.tex";
    c.rect(dx, 504, 46, 46, sel ? [72, 56, 36] : [24, 28, 42], 0.95);
    c.rectOutline(dx, 504, 46, 46, 1.5, sel ? [248, 216, 132] : [104, 104, 124], 0.9);
    c.blitScaled(uiAtlas.sprites.get(tex), dx + 5, 509, 36, 36);
  });

  const btns = [["UNDO", 610], ["RESET", 770], ["CLAIM HEARTH BOON", 930]];
  for (const [label, bx] of btns) {
    const bw = label.length > 8 ? 260 : 144;
    c.rect(bx, 574, bw, 48, [46, 38, 28], 0.96);
    c.rectOutline(bx, 574, bw, 48, 2, [218, 179, 102], 0.95);
    drawText(c, label, bx + 20, 591, 2, [252, 238, 198]);
  }
  drawText(c, "PAR SOLUTION: RIFT(2,4,E) -> VINE(3,3) -> FLAME(3,3) -> 3 STARS!", 88, 646, 2, [162, 232, 174]);

  return encodePNG(c.w, c.h, c.buf);
}

function render04ModiconAndRunes(uiAtlas, runesAtlas) {
  const c = new Canvas(1280, 720);
  drawGothicBackdrop(
    c,
    uiAtlas.sprites,
    "MODICON.TEX & 5 CRAFTABLE DST PREFABS",
    "PURE-JS COMPILED KTEX V1 ASSETS | ZERO EXTERNAL KTECH REQUIRED",
    "season_spring.tex",
    "5 RUNES ATLAS"
  );

  const modiconKtex = decodeKTEX(fs.readFileSync(path.join(ROOT, "modicon.tex")));
  const modiconCanvas = new Canvas(modiconKtex.width, modiconKtex.height);
  modiconCanvas.buf = Buffer.from(modiconKtex.rgba);

  drawText(c, "MODICON.TEX (128X128)", 66, 122, 2, [242, 214, 146]);
  c.rect(66, 148, 264, 264, [16, 18, 28], 1);
  c.rectOutline(66, 148, 264, 264, 2, [218, 179, 102], 1);
  c.blitScaled(modiconCanvas, 70, 152, 256, 256);

  drawText(c, "RAW SR_RUNES.TEX (256X128)", 66, 444, 1.8, [242, 214, 146]);
  const runesCanvas = new Canvas(runesAtlas.ktex.width, runesAtlas.ktex.height);
  runesCanvas.buf = Buffer.from(runesAtlas.ktex.rgba);
  c.rect(66, 470, 264, 136, [24, 26, 36], 1);
  c.rectOutline(66, 470, 264, 136, 2, [154, 124, 72], 0.95);
  c.blit(runesCanvas, 70, 474);

  drawText(c, "5 CRAFTABLE DST PREFABS (BESPOKE INVENTORY ART + RECIPES):", 376, 122, 1.9, [242, 214, 146]);
  const items = [
    ["sr_flame_rune.tex", "SR_FLAME_RUNE", "HEAT +18 | DAPPERNESS | 2 CHARCOAL + 2 FLINT"],
    ["sr_frost_rune.tex", "SR_FROST_RUNE", "COOL -18 | DAPPERNESS | 2 ICE + 2 FLINT"],
    ["sr_vine_rune.tex", "SR_VINE_RUNE", "SANITY AURA | 2 DAYS | 4 GRASS + 4 TWIGS"],
    ["sr_rift_rune.tex", "SR_RIFT_RUNE", "220 ARMOR 25% | +6% SPD | 3 ROCKS + 1 FUEL"],
    ["sr_campfire_astrolabe.tex", "SR_CAMPFIRE_ASTROLABE", "USEABLE PORTABLE BOARD | 2 GOLD + 2 FLINT + 2 TWIGS"],
  ];
  items.forEach(([tex, name, desc], i) => {
    const iy = 152 + i * 102;
    c.rect(376, iy, 836, 90, [26, 30, 46], 0.96);
    c.rectOutline(376, iy, 836, 90, 1.5, i === 4 ? [248, 212, 124] : [132, 114, 78], 0.92);
    c.rect(390, iy + 11, 68, 68, [16, 18, 28], 1);
    c.rectOutline(390, iy + 11, 68, 68, 2, [196, 162, 92], 0.95);
    c.blitScaled(runesAtlas.sprites.get(tex), 394, iy + 15, 60, 60);
    drawText(c, name, 476, iy + 18, 2.5, [250, 236, 196]);
    drawText(c, desc, 476, iy + 52, 2, [162, 196, 224]);
  });

  return encodePNG(c.w, c.h, c.buf);
}

function main() {
  fs.mkdirSync(OUT_DIR, { recursive: true });
  const uiAtlas = loadDecodedAtlas("images/sr_astral_ui.xml", "images/sr_astral_ui.tex");
  const runesAtlas = loadDecodedAtlas("images/inventoryimages/sr_runes.xml", "images/inventoryimages/sr_runes.tex");
  const snap = queryLuaEngineSnapshot();

  const outputs = [
    ["01-atlas-sheet.png", render01AtlasSheet(uiAtlas)],
    ["02-expedition-ui.png", render02ExpeditionUI(uiAtlas, snap)],
    ["03-trials-ui.png", render03TrialsUI(uiAtlas, snap)],
    ["04-modicon-and-runes.png", render04ModiconAndRunes(uiAtlas, runesAtlas)],
  ];
  for (const [name, buf] of outputs) {
    const target = path.join(OUT_DIR, name);
    fs.writeFileSync(target, buf);
    console.log(`Rendered ${target} (${buf.length} bytes)`);
  }
}

main();
