#!/usr/bin/env node
// Deterministic zero-dependency build, KTEX/XML cross-reference verification, & packaging script for sr-dst v1.0.0.
// Node.js 22 built-ins only: node:fs, node:path, node:zlib, node:crypto.

import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import crypto from "node:crypto";
import { fileURLToPath } from "node:url";
import {
  crc32,
  decodeKTEX,
  generateAllAssets,
  KTEX_PIXEL_FORMAT_RGBA,
  KTEX_PLATFORM_DEFAULT,
  KTEX_REMAINDER_V1,
  KTEX_TYPE_2D,
} from "./gen-assets.mjs";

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
  { label: "Local home path leak", re: new RegExp(["/", "home", "/", "[A-Za-z0-9._-]+/"].join(""), "i") },
  { label: "Agent dotdir leak", re: new RegExp(["\\.", "gem", "ini\\b"].join(""), "i") },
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

function isPowerOfTwo(n) {
  return n > 0 && (n & (n - 1)) === 0;
}

function parseAtlasXML(xmlText) {
  const texMatch = xmlText.match(/<Texture\s+filename="([^"]+)"\s*\/>/);
  if (!texMatch) {
    throw new Error("Atlas XML missing <Texture filename=... />");
  }
  const texFilename = texMatch[1];
  if (texFilename.includes("/") || texFilename.includes("\\")) {
    throw new Error(`Atlas XML Texture filename must be relative (no slash): ${texFilename}`);
  }
  const elements = [];
  const re = /<Element\s+name="([^"]+)"\s+u1="([^"]+)"\s+u2="([^"]+)"\s+v1="([^"]+)"\s+v2="([^"]+)"\s*\/>/g;
  let m;
  while ((m = re.exec(xmlText)) !== null) {
    elements.push({
      name: m[1],
      u1: Number(m[2]),
      u2: Number(m[3]),
      v1: Number(m[4]),
      v2: Number(m[5]),
    });
  }
  return { texFilename, elements };
}

function verifyKtexAndAtlases() {
  const atlasSpecs = [
    { xml: "modicon.xml", tex: "modicon.tex", expectedW: 128, expectedH: 128 },
    { xml: "images/sr_astral_ui.xml", tex: "images/sr_astral_ui.tex", expectedW: 512, expectedH: 512 },
    { xml: "images/inventoryimages/sr_runes.xml", tex: "images/inventoryimages/sr_runes.tex", expectedW: 256, expectedH: 128 },
  ];

  const allSpriteNames = new Set();

  for (const spec of atlasSpecs) {
    const texBuf = fs.readFileSync(path.join(ROOT, spec.tex));
    const parsed = decodeKTEX(texBuf);
    if (parsed.platform !== KTEX_PLATFORM_DEFAULT) {
      throw new Error(`${spec.tex}: expected platform=${KTEX_PLATFORM_DEFAULT}, got ${parsed.platform}`);
    }
    if (parsed.pixelFormat !== KTEX_PIXEL_FORMAT_RGBA) {
      throw new Error(`${spec.tex}: expected pixelFormat=${KTEX_PIXEL_FORMAT_RGBA}, got ${parsed.pixelFormat}`);
    }
    if (parsed.textureType !== KTEX_TYPE_2D || parsed.numMips !== 1 || parsed.remainder !== KTEX_REMAINDER_V1) {
      throw new Error(`${spec.tex}: unexpected KTEX header fields`);
    }
    if (!isPowerOfTwo(parsed.width) || !isPowerOfTwo(parsed.height)) {
      throw new Error(`${spec.tex}: non-power-of-two dimensions ${parsed.width}x${parsed.height}`);
    }
    if (parsed.width !== spec.expectedW || parsed.height !== spec.expectedH) {
      throw new Error(`${spec.tex}: dimension mismatch ${parsed.width}x${parsed.height}`);
    }
    if (parsed.pitch !== parsed.width * 4 || parsed.dataSize !== parsed.width * parsed.height * 4) {
      throw new Error(`${spec.tex}: invalid pitch/dataSize`);
    }
    if (texBuf.length !== 18 + parsed.dataSize) {
      throw new Error(`${spec.tex}: exact file size mismatch (${texBuf.length} vs ${18 + parsed.dataSize})`);
    }
    let nonTransparent = 0;
    for (let i = 3; i < parsed.rgba.length; i += 4) {
      if (parsed.rgba[i] > 0) nonTransparent++;
    }
    if (nonTransparent === 0) {
      throw new Error(`${spec.tex}: texture is completely transparent`);
    }

    const xmlText = fs.readFileSync(path.join(ROOT, spec.xml), "utf8");
    const atlas = parseAtlasXML(xmlText);
    if (atlas.texFilename !== path.basename(spec.tex)) {
      throw new Error(`${spec.xml}: Texture filename ${atlas.texFilename} != ${path.basename(spec.tex)}`);
    }
    if (atlas.elements.length === 0) {
      throw new Error(`${spec.xml}: no <Element> entries`);
    }
    const seen = new Set();
    for (const el of atlas.elements) {
      if (seen.has(el.name)) {
        throw new Error(`${spec.xml}: duplicate element ${el.name}`);
      }
      seen.add(el.name);
      allSpriteNames.add(el.name);
      if (!(el.u1 >= 0 && el.u2 <= 1 && el.u1 < el.u2 && el.v1 >= 0 && el.v2 <= 1 && el.v1 < el.v2)) {
        throw new Error(`${spec.xml}: invalid UV rect for ${el.name}`);
      }
    }
  }

  // Cross-reference every .tex sprite literal used in Lua source files against our compiled atlases.
  const ignoredVanillaTex = new Set(["square.tex", "sr_astral_ui.tex", "sr_runes.tex"]);
  const luaFiles = ["modinfo.lua", "modmain.lua", ...walkFiles(path.join(ROOT, "scripts"), ROOT).filter((f) => f.endsWith(".lua"))];
  const missingRefs = [];
  const texLiteralRe = /"([a-z0-9_]+\.tex)"/g;
  for (const rel of luaFiles) {
    const src = fs.readFileSync(path.join(ROOT, rel), "utf8");
    let m;
    while ((m = texLiteralRe.exec(src)) !== null) {
      const name = m[1];
      if (!ignoredVanillaTex.has(name) && !allSpriteNames.has(name)) {
        missingRefs.push(`${rel}: missing atlas element "${name}"`);
      }
    }
  }
  if (missingRefs.length > 0) {
    throw new Error(`Lua <-> Atlas XML cross-reference failed:\n- ${missingRefs.join("\n- ")}`);
  }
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
    lfh.writeUInt16LE(20, 4);
    lfh.writeUInt16LE(0x0800, 6);
    lfh.writeUInt16LE(method, 8);
    lfh.writeUInt16LE(0, 10);
    lfh.writeUInt16LE(0x0021, 12);
    lfh.writeUInt32LE(crc, 14);
    lfh.writeUInt32LE(payload.length, 18);
    lfh.writeUInt32LE(rawData.length, 22);
    lfh.writeUInt16LE(nameBuf.length, 26);
    lfh.writeUInt16LE(0, 28);
    localParts.push(lfh, nameBuf, payload);

    // Central directory header (46 bytes + name) with UTF-8 flag (0x0800).
    const cdh = Buffer.alloc(46);
    cdh.writeUInt32LE(0x02014b50, 0);
    cdh.writeUInt16LE(0x0314, 4);
    cdh.writeUInt16LE(20, 6);
    cdh.writeUInt16LE(0x0800, 8);
    cdh.writeUInt16LE(method, 10);
    cdh.writeUInt16LE(0, 12);
    cdh.writeUInt16LE(0x0021, 14);
    cdh.writeUInt32LE(crc, 16);
    cdh.writeUInt32LE(payload.length, 20);
    cdh.writeUInt32LE(rawData.length, 24);
    cdh.writeUInt16LE(nameBuf.length, 28);
    cdh.writeUInt16LE(0, 30);
    cdh.writeUInt16LE(0, 32);
    cdh.writeUInt16LE(0, 34);
    cdh.writeUInt16LE(0, 36);
    cdh.writeUInt32LE((0o100644 << 16) >>> 0, 38);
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
  // 1. Compile all KTEX v1 .tex + .xml atlases and PNG covers deterministically.
  const assets = generateAllAssets(ROOT);

  // 2. Public boundary & KTEX/XML/Lua cross-reference verification.
  runBoundaryScan();
  verifyKtexAndAtlases();

  // 3. Clean stale Workshop ZIPs in dist/ and write fresh artifacts.
  fs.mkdirSync(DIST, { recursive: true });
  for (const name of fs.readdirSync(DIST)) {
    if (name.endsWith("-workshop.zip") && name !== ZIP_NAME) {
      fs.unlinkSync(path.join(DIST, name));
    }
  }

  fs.writeFileSync(path.join(DIST, "modicon.png"), assets.modIcon.png);
  fs.writeFileSync(path.join(DIST, "preview.png"), assets.previewPng);

  const staticFiles = [
    "modinfo.lua",
    "modmain.lua",
    "modicon.xml",
    "modicon.tex",
    "images/sr_astral_ui.xml",
    "images/sr_astral_ui.tex",
    "images/inventoryimages/sr_runes.xml",
    "images/inventoryimages/sr_runes.tex",
    "LICENSE",
    "README.md",
  ];
  const zipEntries = [];

  for (const rel of staticFiles) {
    zipEntries.push({
      name: `${MOD_FOLDER}/${rel}`,
      data: fs.readFileSync(path.join(ROOT, rel)),
    });
  }

  zipEntries.push({ name: `${MOD_FOLDER}/modicon.png`, data: assets.modIcon.png });
  zipEntries.push({ name: `${MOD_FOLDER}/preview.png`, data: assets.previewPng });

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
    `${sha256Hex(assets.modIcon.tex)}  modicon.tex`,
    `${sha256Hex(assets.astralUI.tex)}  images/sr_astral_ui.tex`,
    `${sha256Hex(assets.invRunes.tex)}  images/inventoryimages/sr_runes.tex`,
    `${sha256Hex(assets.modIcon.png)}  modicon.png`,
    `${sha256Hex(assets.previewPng)}  preview.png`,
  ].join("\n") + "\n";
  fs.writeFileSync(path.join(DIST, "SHA256SUMS.txt"), sums, "utf8");

  console.log(`Built ${ZIP_NAME} (${zipBuf.length} bytes, ${zipEntries.length} entries)`);
  console.log(sums.trimEnd());
}

main();
