#!/usr/bin/env node
// Deterministic zero-dependency build & packaging script for sr-dst.
// Node.js 22 built-ins only: node:fs, node:path, node:zlib, node:crypto.

import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import crypto from "node:crypto";
import { fileURLToPath } from "node:url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT = path.resolve(__dirname, "..");
const DIST = path.join(ROOT, "dist");

const pkg = JSON.parse(fs.readFileSync(path.join(ROOT, "package.json"), "utf8"));
const VERSION = pkg.version;
const MOD_FOLDER = "sr-dst";
const ZIP_NAME = `${MOD_FOLDER}-${VERSION}-workshop.zip`;

// Generic credential and private-network checks only (no internal names in public repo).
const FORBIDDEN_LITERALS = [
  ["session", "_"].join(""),
];

const FORBIDDEN_REGEXES = [
  {
    label: "Private key header",
    re: new RegExp(["-----BEGIN ", "(?:RSA |EC |OPENSSH |DSA |PGP )?", "PRIVATE KEY-----"].join(""), "i"),
  },
  { label: "RFC1918 10.x.x.x", re: /\b10\.\d{1,3}\.\d{1,3}\.\d{1,3}\b/ },
  { label: "RFC1918 192.168.x.x", re: /\b192\.168\.\d{1,3}\.\d{1,3}\b/ },
  { label: "RFC1918 172.16-31.x.x", re: /\b172\.(1[6-9]|2\d|3[01])\.\d{1,3}\.\d{1,3}\b/ },
  { label: "IPv6 ULA/link-local", re: /\b(?:fc[0-9a-f]{2}|fd[0-9a-f]{2}|fe80):[0-9a-f:]*\b/i },
  { label: "GitHub PAT", re: /\bgh[pousr]_[A-Za-z0-9]{20,}\b/ },
];

const SKIP_DIRS = new Set([".git", "dist", "node_modules"]);
const TEXT_EXTS = new Set([
  ".lua", ".xml", ".md", ".json", ".mjs", ".js", ".yml", ".yaml", ".txt",
  ".sh", ".py", ".ts", ".tsx", ".toml", ".css", ".html", "",
]);

const cmpCodeUnit = (a, b) => (a < b ? -1 : a > b ? 1 : 0);

function walkFiles(dir, base = dir, out = []) {
  const entries = fs.readdirSync(dir, { withFileTypes: true }).sort((a, b) => cmpCodeUnit(a.name, b.name));
  for (const ent of entries) {
    if (SKIP_DIRS.has(ent.name)) continue;
    const full = path.join(dir, ent.name);
    if (ent.isDirectory()) {
      walkFiles(full, base, out);
    } else if (ent.isFile()) {
      out.push(path.relative(base, full).split(path.sep).join("/"));
    }
  }
  return out;
}

function runBoundaryScan() {
  const files = walkFiles(ROOT);
  const findings = [];
  for (const rel of files) {
    const ext = path.extname(rel).toLowerCase();
    if (!TEXT_EXTS.has(ext) && rel !== "LICENSE" && rel !== ".gitignore") continue;
    const content = fs.readFileSync(path.join(ROOT, rel), "utf8");
    const lower = content.toLowerCase();
    for (const token of FORBIDDEN_LITERALS) {
      if (lower.includes(token.toLowerCase())) {
        findings.push(`${rel}: forbidden token matched`);
      }
    }
    for (const rule of FORBIDDEN_REGEXES) {
      if (rule.re.test(content)) {
        findings.push(`${rel}: forbidden pattern matched (${rule.label})`);
      }
    }
  }
  if (findings.length > 0) {
    throw new Error(`Public boundary scan failed:\n- ${findings.join("\n- ")}`);
  }
}

// Standard IEEE 802.3 CRC32 table for PNG and ZIP.
const CRC_TABLE = new Uint32Array(256);
for (let i = 0; i < 256; i++) {
  let c = i;
  for (let k = 0; k < 8; k++) {
    c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1);
  }
  CRC_TABLE[i] = c >>> 0;
}

function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) {
    c = CRC_TABLE[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  }
  return (c ^ 0xffffffff) >>> 0;
}

function pngChunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length, 0);
  const typeBuf = Buffer.from(type, "ascii");
  const crcBuf = Buffer.alloc(4);
  crcBuf.writeUInt32BE(crc32(Buffer.concat([typeBuf, data])), 0);
  return Buffer.concat([len, typeBuf, data, crcBuf]);
}

function encodePNG(width, height, rgba) {
  const sig = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8; // bit depth
  ihdr[9] = 6; // RGBA
  ihdr[10] = 0; // compression
  ihdr[11] = 0; // filter
  ihdr[12] = 0; // interlace

  const stride = width * 4;
  const raw = Buffer.alloc((stride + 1) * height);
  for (let y = 0; y < height; y++) {
    raw[y * (stride + 1)] = 0; // filter type None
    rgba.copy(raw, y * (stride + 1) + 1, y * stride, (y + 1) * stride);
  }
  const idat = zlib.deflateSync(raw, { level: 9 });
  return Buffer.concat([sig, pngChunk("IHDR", ihdr), pngChunk("IDAT", idat), pngChunk("IEND", Buffer.alloc(0))]);
}

function clampByte(v) {
  return v < 0 ? 0 : v > 255 ? 255 : Math.round(v);
}

function blendPixel(buf, w, h, x, y, r, g, b, a = 1) {
  const ix = Math.floor(x);
  const iy = Math.floor(y);
  if (ix < 0 || ix >= w || iy < 0 || iy >= h || a <= 0) return;
  const idx = (iy * w + ix) * 4;
  const inv = 1 - a;
  buf[idx] = clampByte(buf[idx] * inv + r * a);
  buf[idx + 1] = clampByte(buf[idx + 1] * inv + g * a);
  buf[idx + 2] = clampByte(buf[idx + 2] * inv + b * a);
  buf[idx + 3] = 255;
}

function drawRing(buf, w, h, cx, cy, r, thickness, col, alpha = 1) {
  const r0 = Math.max(0, Math.floor(cx - r - thickness - 2));
  const r1 = Math.min(w - 1, Math.ceil(cx + r + thickness + 2));
  const y0 = Math.max(0, Math.floor(cy - r - thickness - 2));
  const y1 = Math.min(h - 1, Math.ceil(cy + r + thickness + 2));
  const half = thickness * 0.5;
  for (let y = y0; y <= y1; y++) {
    for (let x = r0; x <= r1; x++) {
      const dist = Math.hypot(x - cx, y - cy);
      const edge = Math.abs(dist - r);
      if (edge <= half + 1) {
        const aa = Math.max(0, Math.min(1, half + 1 - edge)) * alpha;
        blendPixel(buf, w, h, x, y, col[0], col[1], col[2], aa);
      }
    }
  }
}

function drawDisc(buf, w, h, cx, cy, r, col, alpha = 1, soft = false) {
  const x0 = Math.max(0, Math.floor(cx - r - 1));
  const x1 = Math.min(w - 1, Math.ceil(cx + r + 1));
  const y0 = Math.max(0, Math.floor(cy - r - 1));
  const y1 = Math.min(h - 1, Math.ceil(cy + r + 1));
  for (let y = y0; y <= y1; y++) {
    for (let x = x0; x <= x1; x++) {
      const d = Math.hypot(x - cx, y - cy);
      if (d <= r) {
        const t = soft ? Math.pow(1 - d / r, 2) : Math.min(1, r - d + 0.5);
        blendPixel(buf, w, h, x, y, col[0], col[1], col[2], t * alpha);
      }
    }
  }
}

function drawLine(buf, w, h, x0, y0, x1, y1, thickness, col, alpha = 1) {
  const dx = x1 - x0;
  const dy = y1 - y0;
  const steps = Math.max(1, Math.ceil(Math.hypot(dx, dy) * 2));
  for (let i = 0; i <= steps; i++) {
    const t = i / steps;
    drawDisc(buf, w, h, x0 + dx * t, y0 + dy * t, thickness * 0.5, col, alpha, false);
  }
}

function drawPolygonOutline(buf, w, h, pts, thickness, col, alpha = 1) {
  for (let i = 0; i < pts.length; i++) {
    const a = pts[i];
    const b = pts[(i + 1) % pts.length];
    drawLine(buf, w, h, a[0], a[1], b[0], b[1], thickness, col, alpha);
  }
}

function fillDiamond(buf, w, h, cx, cy, rx, ry, col, alpha = 1) {
  for (let y = Math.floor(cy - ry); y <= Math.ceil(cy + ry); y++) {
    for (let x = Math.floor(cx - rx); x <= Math.ceil(cx + rx); x++) {
      const v = Math.abs(x - cx) / rx + Math.abs(y - cy) / ry;
      if (v <= 1) {
        const aa = Math.min(1, (1 - v) * 6) * alpha;
        blendPixel(buf, w, h, x, y, col[0], col[1], col[2], aa);
      }
    }
  }
}

function generateModIcon() {
  const W = 128;
  const H = 128;
  const buf = Buffer.alloc(W * H * 4);
  const cx = 63.5;
  const cy = 63.5;

  // Deep indigo-slate backdrop (#14192b) with subtle radial illumination.
  for (let y = 0; y < H; y++) {
    for (let x = 0; x < W; x++) {
      const d = Math.hypot(x - cx, y - cy) / 76;
      const g = Math.max(0, 1 - d);
      const idx = (y * W + x) * 4;
      buf[idx] = clampByte(0x14 + g * 18);
      buf[idx + 1] = clampByte(0x19 + g * 20);
      buf[idx + 2] = clampByte(0x2b + g * 26);
      buf[idx + 3] = 255;
    }
  }

  // Opposing frost (#6fd3ff) and ember (#ff8647) soft auras.
  drawDisc(buf, W, H, cx - 22, cy - 10, 44, [0x6f, 0xd3, 0xff], 0.24, true);
  drawDisc(buf, W, H, cx + 22, cy + 10, 44, [0xff, 0x86, 0x47], 0.26, true);

  // Brass astrolabe concentric rings (#d6b46c).
  const gold = [0xd6, 0xb4, 0x6c];
  drawRing(buf, W, H, cx, cy, 52, 3.0, gold, 0.96);
  drawRing(buf, W, H, cx, cy, 42, 1.5, gold, 0.72);
  drawRing(buf, W, H, cx, cy, 24, 1.4, gold, 0.65);

  // Hexagonal rune frame.
  const hex = [];
  for (let i = 0; i < 6; i++) {
    const a = (Math.PI / 3) * i - Math.PI / 2;
    hex.push([cx + Math.cos(a) * 40, cy + Math.sin(a) * 40]);
  }
  drawPolygonOutline(buf, W, H, hex, 2.2, gold, 0.92);

  // Opposing elemental crystal facets (frost cyan left, ember amber right).
  for (let y = 32; y <= 96; y++) {
    for (let x = 28; x <= 63; x++) {
      const v = Math.abs(x - cx) / 26 + Math.abs(y - cy) / 30;
      if (v <= 1) {
        const shade = 0.7 + 0.3 * (1 - v);
        blendPixel(buf, W, H, x, y, 0x6f * shade, 0xd3 * shade, 0xff * shade, 0.92);
      }
    }
    for (let x = 64; x <= 100; x++) {
      const v = Math.abs(x - cx) / 26 + Math.abs(y - cy) / 30;
      if (v <= 1) {
        const shade = 0.7 + 0.3 * (1 - v);
        blendPixel(buf, W, H, x, y, 0xff * shade, 0x86 * shade, 0x47 * shade, 0.92);
      }
    }
  }

  // Cardinal tick marks.
  for (let i = 0; i < 4; i++) {
    const a = (Math.PI / 2) * i;
    drawLine(buf, W, H, cx + Math.cos(a) * 43, cy + Math.sin(a) * 43, cx + Math.cos(a) * 57, cy + Math.sin(a) * 57, 2.0, gold, 0.95);
  }

  // Luminous core diamond (#fff3d1).
  drawDisc(buf, W, H, cx, cy, 18, [0xff, 0xf3, 0xd1], 0.35, true);
  fillDiamond(buf, W, H, cx, cy, 10, 14, [0xff, 0xf3, 0xd1], 0.98);
  drawRing(buf, W, H, cx, cy, 59, 2.0, [0x0c, 0x10, 0x1c], 0.9);

  return encodePNG(W, H, buf);
}

function generatePreview() {
  const W = 512;
  const H = 512;
  const buf = Buffer.alloc(W * H * 4);
  const cx = 255.5;
  const astY = 216;

  // Starry night sky gradient transitioning into warm ember horizon.
  for (let y = 0; y < H; y++) {
    const t = y / (H - 1);
    const horizon = Math.pow(Math.max(0, (t - 0.55) / 0.45), 1.8);
    for (let x = 0; x < W; x++) {
      const dx = (x - cx) / 260;
      const fireHeat = horizon * Math.exp(-dx * dx * 2.2);
      const idx = (y * W + x) * 4;
      buf[idx] = clampByte(14 + t * 20 + fireHeat * 140);
      buf[idx + 1] = clampByte(19 + t * 22 + fireHeat * 68);
      buf[idx + 2] = clampByte(42 + (1 - t) * 18 + fireHeat * 18);
      buf[idx + 3] = 255;
    }
  }

  // Deterministic stars via Park-Miller LCG.
  let seed = 918273;
  const rand = () => {
    seed = (seed * 16807) % 2147483647;
    return seed / 2147483647;
  };
  for (let i = 0; i < 110; i++) {
    const sx = Math.floor(rand() * W);
    const sy = Math.floor(rand() * 320);
    const r = rand() > 0.86 ? 1.8 : 1.0;
    const a = 0.35 + rand() * 0.55;
    drawDisc(buf, W, H, sx, sy, r, [240, 236, 220], a, false);
  }

  // Subtle 6x6 grid floating inside the astrolabe ring.
  const gold = [0xd6, 0xb4, 0x6c];
  const gridSpan = 168;
  const cell = gridSpan / 6;
  const gx0 = cx - gridSpan * 0.5;
  const gy0 = astY - gridSpan * 0.5;
  for (let i = 0; i <= 6; i++) {
    const lx = gx0 + i * cell;
    const ly = gy0 + i * cell;
    drawLine(buf, W, H, lx, gy0, lx, gy0 + gridSpan, 1.2, gold, 0.28);
    drawLine(buf, W, H, gx0, ly, gx0 + gridSpan, ly, 1.2, gold, 0.28);
  }

  // Ornate brass astrolabe rings & hex frame.
  drawDisc(buf, W, H, cx, astY, 170, [0x6f, 0xd3, 0xff], 0.10, true);
  drawRing(buf, W, H, cx, astY, 156, 5.0, gold, 0.92);
  drawRing(buf, W, H, cx, astY, 134, 2.2, gold, 0.72);
  drawRing(buf, W, H, cx, astY, 108, 1.8, gold, 0.50);

  const hex = [];
  for (let i = 0; i < 6; i++) {
    const a = (Math.PI / 3) * i - Math.PI / 2;
    hex.push([cx + Math.cos(a) * 130, astY + Math.sin(a) * 130]);
  }
  drawPolygonOutline(buf, W, H, hex, 3.0, gold, 0.80);

  // Cardinal elemental glyph orbs: Flame (left-bottom), Frost (left-top), Vine (right-top), Rift (right-bottom).
  const glyphs = [
    { a: -Math.PI * 0.75, col: [0x6f, 0xd3, 0xff] }, // frost
    { a: -Math.PI * 0.25, col: [0x66, 0xd1, 0x7a] }, // vine
    { a: Math.PI * 0.75, col: [0xff, 0x86, 0x47] },  // flame
    { a: Math.PI * 0.25, col: [0xa9, 0x76, 0xf2] },  // rift
  ];
  for (const g of glyphs) {
    const px = cx + Math.cos(g.a) * 145;
    const py = astY + Math.sin(g.a) * 145;
    drawDisc(buf, W, H, px, py, 34, g.col, 0.35, true);
    drawDisc(buf, W, H, px, py, 12, g.col, 0.95, false);
    drawDisc(buf, W, H, px, py, 5, [0xff, 0xf3, 0xd1], 0.92, false);
  }

  // Center luminous core.
  drawDisc(buf, W, H, cx, astY, 54, [0xff, 0xf3, 0xd1], 0.28, true);
  fillDiamond(buf, W, H, cx, astY, 20, 28, [0xff, 0xf3, 0xd1], 0.96);

  // Ground silhouette & warm campfire glow at bottom.
  for (let y = 418; y < H; y++) {
    for (let x = 0; x < W; x++) {
      const hill = 426 + Math.sin(x * 0.014) * 10;
      if (y >= hill) {
        const idx = (y * W + x) * 4;
        buf[idx] = 16;
        buf[idx + 1] = 15;
        buf[idx + 2] = 24;
        buf[idx + 3] = 255;
      }
    }
  }

  // Campfire logs & layered flame.
  drawDisc(buf, W, H, cx, 424, 150, [0xff, 0x86, 0x47], 0.32, true);
  drawDisc(buf, W, H, cx, 420, 74, [0xff, 0xba, 0x62], 0.42, true);
  drawLine(buf, W, H, cx - 34, 434, cx + 34, 420, 9, [78, 44, 24], 0.98);
  drawLine(buf, W, H, cx - 32, 420, cx + 32, 434, 9, [62, 34, 18], 0.98);
  fillDiamond(buf, W, H, cx, 404, 18, 38, [0xff, 0x70, 0x33], 0.95);
  fillDiamond(buf, W, H, cx, 409, 11, 24, [0xff, 0xc8, 0x5c], 0.96);
  fillDiamond(buf, W, H, cx, 414, 6, 13, [0xff, 0xf6, 0xd8], 0.98);

  // Floating embers.
  for (let i = 0; i < 24; i++) {
    const ex = cx + (rand() - 0.5) * 120;
    const ey = 320 + rand() * 95;
    drawDisc(buf, W, H, ex, ey, 1.5 + rand() * 1.4, [0xff, 0xc8, 0x6c], 0.65 + rand() * 0.3, false);
  }

  return encodePNG(W, H, buf);
}

// Deterministic ZIP builder with fixed DOS timestamp (1980-01-01 00:00:00).
function buildZip(entries) {
  const sorted = [...entries].sort((a, b) => cmpCodeUnit(a.name, b.name));
  const localParts = [];
  const centralParts = [];
  let offset = 0;

  for (const entry of sorted) {
    const cleanName = entry.name.split(path.sep).join("/");
    if (
      cleanName.length === 0
      || cleanName.startsWith("/")
      || cleanName.includes("\\")
      || /^[A-Za-z]:/.test(cleanName)
      || cleanName.split("/").includes("..")
    ) {
      throw new Error(`Unsafe ZIP entry path: ${cleanName}`);
    }
    const nameBuf = Buffer.from(cleanName, "utf8");
    const rawData = entry.data;
    const crc = crc32(rawData);
    const compressed = zlib.deflateRawSync(rawData, { level: 9 });
    const useDeflate = compressed.length < rawData.length;
    const method = useDeflate ? 8 : 0;
    const payload = useDeflate ? compressed : rawData;

    // Local file header (30 bytes + name) with UTF-8 flag (0x0800).
    const lfh = Buffer.alloc(30);
    lfh.writeUInt32LE(0x04034b50, 0);
    lfh.writeUInt16LE(20, 4); // version needed
    lfh.writeUInt16LE(0x0800, 6); // UTF-8 filename flag
    lfh.writeUInt16LE(method, 8);
    lfh.writeUInt16LE(0, 10); // mod time 00:00:00
    lfh.writeUInt16LE(0x0021, 12); // mod date 1980-01-01
    lfh.writeUInt32LE(crc, 14);
    lfh.writeUInt32LE(payload.length, 18);
    lfh.writeUInt32LE(rawData.length, 22);
    lfh.writeUInt16LE(nameBuf.length, 26);
    lfh.writeUInt16LE(0, 28); // extra len
    localParts.push(lfh, nameBuf, payload);

    // Central directory header (46 bytes + name) with UTF-8 flag (0x0800).
    const cdh = Buffer.alloc(46);
    cdh.writeUInt32LE(0x02014b50, 0);
    cdh.writeUInt16LE(0x0314, 4); // version made by (Unix, 2.0)
    cdh.writeUInt16LE(20, 6); // version needed
    cdh.writeUInt16LE(0x0800, 8); // UTF-8 filename flag
    cdh.writeUInt16LE(method, 10);
    cdh.writeUInt16LE(0, 12); // mod time
    cdh.writeUInt16LE(0x0021, 14); // mod date
    cdh.writeUInt32LE(crc, 16);
    cdh.writeUInt32LE(payload.length, 20);
    cdh.writeUInt32LE(rawData.length, 24);
    cdh.writeUInt16LE(nameBuf.length, 28);
    cdh.writeUInt16LE(0, 30); // extra len
    cdh.writeUInt16LE(0, 32); // comment len
    cdh.writeUInt16LE(0, 34); // disk start
    cdh.writeUInt16LE(0, 36); // internal attrs
    cdh.writeUInt32LE((0o100644 << 16) >>> 0, 38); // external attrs
    cdh.writeUInt32LE(offset, 42);
    centralParts.push(cdh, nameBuf);

    offset += lfh.length + nameBuf.length + payload.length;
  }

  const centralBuf = Buffer.concat(centralParts);
  const eocd = Buffer.alloc(22);
  eocd.writeUInt32LE(0x06054b50, 0);
  eocd.writeUInt16LE(0, 4);
  eocd.writeUInt16LE(0, 6);
  eocd.writeUInt16LE(sorted.length, 8);
  eocd.writeUInt16LE(sorted.length, 10);
  eocd.writeUInt32LE(centralBuf.length, 12);
  eocd.writeUInt32LE(offset, 16);
  eocd.writeUInt16LE(0, 20);

  return Buffer.concat([...localParts, centralBuf, eocd]);
}

function sha256Hex(buf) {
  return crypto.createHash("sha256").update(buf).digest("hex");
}

function main() {
  runBoundaryScan();

  fs.mkdirSync(DIST, { recursive: true });

  const modiconPng = generateModIcon();
  const previewPng = generatePreview();

  fs.writeFileSync(path.join(DIST, "modicon.png"), modiconPng);
  fs.writeFileSync(path.join(DIST, "preview.png"), previewPng);

  const staticFiles = ["modinfo.lua", "modmain.lua", "modicon.xml", "LICENSE", "README.md"];
  const zipEntries = [];

  for (const rel of staticFiles) {
    zipEntries.push({
      name: `${MOD_FOLDER}/${rel}`,
      data: fs.readFileSync(path.join(ROOT, rel)),
    });
  }

  zipEntries.push({ name: `${MOD_FOLDER}/modicon.png`, data: modiconPng });
  zipEntries.push({ name: `${MOD_FOLDER}/preview.png`, data: previewPng });

  const scriptFiles = walkFiles(path.join(ROOT, "scripts"), ROOT);
  for (const rel of scriptFiles) {
    if (!rel.endsWith(".lua")) continue;
    zipEntries.push({
      name: `${MOD_FOLDER}/${rel}`,
      data: fs.readFileSync(path.join(ROOT, rel)),
    });
  }

  const zipBuf = buildZip(zipEntries);
  fs.writeFileSync(path.join(DIST, ZIP_NAME), zipBuf);

  const sums = [
    `${sha256Hex(zipBuf)}  ${ZIP_NAME}`,
    `${sha256Hex(modiconPng)}  modicon.png`,
    `${sha256Hex(previewPng)}  preview.png`,
  ].join("\n") + "\n";
  fs.writeFileSync(path.join(DIST, "SHA256SUMS.txt"), sums, "utf8");

  console.log(`Built ${ZIP_NAME} (${zipBuf.length} bytes, ${zipEntries.length} entries)`);
  console.log(sums.trimEnd());
}

main();
