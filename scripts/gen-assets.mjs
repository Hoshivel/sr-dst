#!/usr/bin/env node
// Pure Node.js 22 KTEX v1 binary (.tex) + DST Atlas (.xml) + PNG asset compiler for sr-dst v1.0.0.
// Zero external dependencies (node:fs, node:path, node:zlib only).
// Produces deterministic, hand-inked Gothic / Celestial-Atlas spritesheets ready for DST without external ktech.

import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { fileURLToPath } from "node:url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT = path.resolve(__dirname, "..");

// ---------------------------------------------------------------------------
// 1. Deterministic PRNG, CRC32, PNG & Klei KTEX v1 Binary Encoder / Decoder
// ---------------------------------------------------------------------------

export function makeRng(seed = 1337) {
  let s = (Math.abs(Math.floor(seed)) % 2147483647) || 1337;
  return () => {
    s = (s * 16807) % 2147483647;
    return s / 2147483647;
  };
}

const CRC_TABLE = new Uint32Array(256);
for (let i = 0; i < 256; i++) {
  let c = i;
  for (let k = 0; k < 8; k++) {
    c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1);
  }
  CRC_TABLE[i] = c >>> 0;
}

export function crc32(buf) {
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

export function encodePNG(width, height, rgba) {
  const sig = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8; // 8-bit depth
  ihdr[9] = 6; // RGBA
  ihdr[10] = 0;
  ihdr[11] = 0;
  ihdr[12] = 0;

  const stride = width * 4;
  const raw = Buffer.alloc((stride + 1) * height);
  for (let y = 0; y < height; y++) {
    raw[y * (stride + 1)] = 0;
    rgba.copy(raw, y * (stride + 1) + 1, y * stride, (y + 1) * stride);
  }
  const idat = zlib.deflateSync(raw, { level: 9 });
  return Buffer.concat([sig, pngChunk("IHDR", ihdr), pngChunk("IDAT", idat), pngChunk("IEND", Buffer.alloc(0))]);
}

// Klei KTEX v1 Constants (uncompressed RGBA8888 2D texture, 1 mipmap, platform=0 default -> 0xFFF02240).
export const KTEX_MAGIC = "KTEX";
export const KTEX_PLATFORM_DEFAULT = 0; // 4 bits (0..3): default cross-platform PC/OpenGL
export const KTEX_PIXEL_FORMAT_RGBA = 4; // 5 bits (4..8): ARGB/RGBA8888 uncompressed
export const KTEX_TYPE_2D = 1; // 4 bits (9..12): 2D texture
export const KTEX_REMAINDER_V1 = 0xfff; // 12 bits (20..31)

export function encodeKTEX(width, height, rgbaTopDown, opts = {}) {
  const platform = opts.platform ?? KTEX_PLATFORM_DEFAULT;
  const pixelFormat = KTEX_PIXEL_FORMAT_RGBA;
  const textureType = KTEX_TYPE_2D;
  const numMips = 1;
  const flags = opts.flags ?? 0;
  const remainder = KTEX_REMAINDER_V1;
  const premultiply = opts.premultiply !== false;

  const pitch = width * 4;
  const dataSize = pitch * height;

  // 4 (magic) + 4 (header bitfield) + 10 (mip0 header) + dataSize
  const out = Buffer.alloc(18 + dataSize);
  out.write(KTEX_MAGIC, 0, "ascii");

  const headerBits = (
    ((platform & 0x0f))
    | ((pixelFormat & 0x1f) << 4)
    | ((textureType & 0x0f) << 9)
    | ((numMips & 0x1f) << 13)
    | ((flags & 0x03) << 18)
    | ((remainder & 0xfff) << 20)
  ) >>> 0;
  out.writeUInt32LE(headerBits, 4);

  // Mipmap 0 descriptor (10 bytes).
  out.writeUInt16LE(width, 8);
  out.writeUInt16LE(height, 10);
  out.writeUInt16LE(pitch, 12);
  out.writeUInt32LE(dataSize, 14);

  // Write bottom-up RGBA8888 rows for OpenGL / DST.
  const payloadOffset = 18;
  for (let dstY = 0; dstY < height; dstY++) {
    const srcY = height - 1 - dstY;
    const srcRow = srcY * pitch;
    const dstRow = payloadOffset + dstY * pitch;
    for (let x = 0; x < width; x++) {
      const si = srcRow + x * 4;
      const di = dstRow + x * 4;
      const a = rgbaTopDown[si + 3];
      if (premultiply && a < 255) {
        if (a === 0) {
          out[di] = 0;
          out[di + 1] = 0;
          out[di + 2] = 0;
          out[di + 3] = 0;
        } else {
          const f = a / 255;
          out[di] = Math.round(rgbaTopDown[si] * f);
          out[di + 1] = Math.round(rgbaTopDown[si + 1] * f);
          out[di + 2] = Math.round(rgbaTopDown[si + 2] * f);
          out[di + 3] = a;
        }
      } else {
        out[di] = rgbaTopDown[si];
        out[di + 1] = rgbaTopDown[si + 1];
        out[di + 2] = rgbaTopDown[si + 2];
        out[di + 3] = a;
      }
    }
  }
  return out;
}

export function decodeKTEX(buf) {
  if (!Buffer.isBuffer(buf) || buf.length < 18) {
    throw new Error("KTEX buffer too short");
  }
  const magic = buf.subarray(0, 4).toString("ascii");
  if (magic !== KTEX_MAGIC) {
    throw new Error(`Invalid KTEX magic: ${magic}`);
  }
  const bits = buf.readUInt32LE(4);
  const platform = bits & 0x0f;
  const pixelFormat = (bits >>> 4) & 0x1f;
  const textureType = (bits >>> 9) & 0x0f;
  const numMips = (bits >>> 13) & 0x1f;
  const flags = (bits >>> 18) & 0x03;
  const remainder = (bits >>> 20) & 0xfff;
  const width = buf.readUInt16LE(8);
  const height = buf.readUInt16LE(10);
  const pitch = buf.readUInt16LE(12);
  const dataSize = buf.readUInt32LE(14);
  if (pixelFormat !== KTEX_PIXEL_FORMAT_RGBA) {
    throw new Error(`Unsupported KTEX pixelFormat for JS decode: ${pixelFormat}`);
  }
  if (buf.length < 18 + dataSize) {
    throw new Error("KTEX pixel data truncated");
  }
  // Flip bottom-up back to top-down straight RGBA for inspection / preview rendering.
  const rgba = Buffer.alloc(width * height * 4);
  for (let dstY = 0; dstY < height; dstY++) {
    const srcY = height - 1 - dstY;
    const srcRow = 18 + srcY * pitch;
    const dstRow = dstY * width * 4;
    for (let x = 0; x < width; x++) {
      const si = srcRow + x * 4;
      const di = dstRow + x * 4;
      const a = buf[si + 3];
      if (a === 0) {
        rgba[di] = 0; rgba[di + 1] = 0; rgba[di + 2] = 0; rgba[di + 3] = 0;
      } else if (a < 255) {
        const inv = 255 / a;
        rgba[di] = Math.min(255, Math.round(buf[si] * inv));
        rgba[di + 1] = Math.min(255, Math.round(buf[si + 1] * inv));
        rgba[di + 2] = Math.min(255, Math.round(buf[si + 2] * inv));
        rgba[di + 3] = a;
      } else {
        rgba[di] = buf[si]; rgba[di + 1] = buf[si + 1]; rgba[di + 2] = buf[si + 2]; rgba[di + 3] = 255;
      }
    }
  }
  return { magic, platform, pixelFormat, textureType, numMips, flags, remainder, width, height, pitch, dataSize, rgba };
}

function fmtUV(val) {
  if (val === 0) return "0";
  if (val === 1) return "1";
  return Number(val.toFixed(6)).toString();
}

export function buildAtlasXML(texFilename, width, height, elements, opts = {}) {
  const halfTexel = opts.halfTexelInset === true;
  const lines = [
    `<Atlas>`,
    `  <Texture filename="${texFilename}" />`,
    `  <Elements>`,
  ];
  for (const el of elements) {
    const inset = halfTexel ? 0.5 : 0;
    const u1 = (el.x + inset) / width;
    const u2 = (el.x + el.w - inset) / width;
    // OpenGL / Klei V coordinates are bottom-up: v=0 at bottom, v=1 at top.
    const v1 = 1 - (el.y + el.h - inset) / height;
    const v2 = 1 - (el.y + inset) / height;
    lines.push(
      `    <Element name="${el.name}" u1="${fmtUV(u1)}" u2="${fmtUV(u2)}" v1="${fmtUV(v1)}" v2="${fmtUV(v2)}" />`
    );
  }
  lines.push(`  </Elements>`);
  lines.push(`</Atlas>`);
  return lines.join("\n") + "\n";
}

// ---------------------------------------------------------------------------
// 2. Gothic / Celestial-Atlas Raster Drawing Primitives
// ---------------------------------------------------------------------------

function clampByte(v) {
  return v < 0 ? 0 : v > 255 ? 255 : Math.round(v);
}

export class Canvas {
  constructor(w, h) {
    this.w = w;
    this.h = h;
    this.buf = Buffer.alloc(w * h * 4);
  }

  clear(col = [0, 0, 0, 0]) {
    const [r, g, b, a = 255] = col;
    for (let i = 0; i < this.buf.length; i += 4) {
      this.buf[i] = r;
      this.buf[i + 1] = g;
      this.buf[i + 2] = b;
      this.buf[i + 3] = a;
    }
  }

  px(x, y, col, alpha = 1) {
    const ix = Math.floor(x);
    const iy = Math.floor(y);
    if (ix < 0 || ix >= this.w || iy < 0 || iy >= this.h) return;
    const ca = (col.length >= 4 ? col[3] / 255 : 1) * alpha;
    if (ca <= 0) return;
    const idx = (iy * this.w + ix) * 4;
    const dstA = this.buf[idx + 3] / 255;
    const outA = ca + dstA * (1 - ca);
    if (outA <= 0) return;
    this.buf[idx] = clampByte((col[0] * ca + this.buf[idx] * dstA * (1 - ca)) / outA);
    this.buf[idx + 1] = clampByte((col[1] * ca + this.buf[idx + 1] * dstA * (1 - ca)) / outA);
    this.buf[idx + 2] = clampByte((col[2] * ca + this.buf[idx + 2] * dstA * (1 - ca)) / outA);
    this.buf[idx + 3] = clampByte(outA * 255);
  }

  rect(x, y, w, h, col, alpha = 1) {
    const x0 = Math.max(0, Math.floor(x));
    const y0 = Math.max(0, Math.floor(y));
    const x1 = Math.min(this.w, Math.ceil(x + w));
    const y1 = Math.min(this.h, Math.ceil(y + h));
    for (let py = y0; py < y1; py++) {
      for (let px = x0; px < x1; px++) {
        this.px(px, py, col, alpha);
      }
    }
  }

  rectOutline(x, y, w, h, t, col, alpha = 1) {
    this.rect(x, y, w, t, col, alpha);
    this.rect(x, y + h - t, w, t, col, alpha);
    this.rect(x, y, t, h, col, alpha);
    this.rect(x + w - t, y, t, h, col, alpha);
  }

  disc(cx, cy, r, col, alpha = 1, soft = false) {
    const x0 = Math.max(0, Math.floor(cx - r - 1));
    const x1 = Math.min(this.w - 1, Math.ceil(cx + r + 1));
    const y0 = Math.max(0, Math.floor(cy - r - 1));
    const y1 = Math.min(this.h - 1, Math.ceil(cy + r + 1));
    for (let py = y0; py <= y1; py++) {
      for (let px = x0; px <= x1; px++) {
        const d = Math.hypot(px + 0.5 - cx, py + 0.5 - cy);
        if (d <= r) {
          const t = soft ? Math.pow(Math.max(0, 1 - d / r), 1.8) : Math.min(1, r - d + 0.6);
          this.px(px, py, col, t * alpha);
        }
      }
    }
  }

  ellipse(cx, cy, rx, ry, col, alpha = 1) {
    const x0 = Math.max(0, Math.floor(cx - rx - 1));
    const x1 = Math.min(this.w - 1, Math.ceil(cx + rx + 1));
    const y0 = Math.max(0, Math.floor(cy - ry - 1));
    const y1 = Math.min(this.h - 1, Math.ceil(cy + ry + 1));
    for (let py = y0; py <= y1; py++) {
      for (let px = x0; px <= x1; px++) {
        const nx = (px + 0.5 - cx) / rx;
        const ny = (py + 0.5 - cy) / ry;
        const d = Math.hypot(nx, ny);
        if (d <= 1) {
          this.px(px, py, col, Math.min(1, (1 - d) * Math.min(rx, ry) + 0.5) * alpha);
        }
      }
    }
  }

  ring(cx, cy, r, thickness, col, alpha = 1) {
    const half = thickness * 0.5;
    const x0 = Math.max(0, Math.floor(cx - r - half - 2));
    const x1 = Math.min(this.w - 1, Math.ceil(cx + r + half + 2));
    const y0 = Math.max(0, Math.floor(cy - r - half - 2));
    const y1 = Math.min(this.h - 1, Math.ceil(cy + r + half + 2));
    for (let py = y0; py <= y1; py++) {
      for (let px = x0; px <= x1; px++) {
        const edge = Math.abs(Math.hypot(px + 0.5 - cx, py + 0.5 - cy) - r);
        if (edge <= half + 0.8) {
          const aa = Math.max(0, Math.min(1, half + 0.8 - edge));
          this.px(px, py, col, aa * alpha);
        }
      }
    }
  }

  line(x0, y0, x1, y1, thickness, col, alpha = 1) {
    const dx = x1 - x0;
    const dy = y1 - y0;
    const steps = Math.max(1, Math.ceil(Math.hypot(dx, dy) * 2.2));
    const rad = Math.max(0.55, thickness * 0.5);
    for (let i = 0; i <= steps; i++) {
      const t = i / steps;
      this.disc(x0 + dx * t, y0 + dy * t, rad, col, alpha, false);
    }
  }

  polyFill(pts, col, alpha = 1) {
    let minX = this.w, maxX = 0, minY = this.h, maxY = 0;
    for (const [x, y] of pts) {
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
    const y0 = Math.max(0, Math.floor(minY));
    const y1 = Math.min(this.h - 1, Math.ceil(maxY));
    const x0 = Math.max(0, Math.floor(minX));
    const x1 = Math.min(this.w - 1, Math.ceil(maxX));
    for (let py = y0; py <= y1; py++) {
      const fy = py + 0.5;
      for (let px = x0; px <= x1; px++) {
        const fx = px + 0.5;
        let inside = false;
        for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
          const [xi, yi] = pts[i];
          const [xj, yj] = pts[j];
          const intersect = ((yi > fy) !== (yj > fy)) && (fx < ((xj - xi) * (fy - yi)) / ((yj - yi) || 1e-9) + xi);
          if (intersect) inside = !inside;
        }
        if (inside) this.px(px, py, col, alpha);
      }
    }
  }

  polyOutline(pts, thickness, col, alpha = 1) {
    for (let i = 0; i < pts.length; i++) {
      const a = pts[i];
      const b = pts[(i + 1) % pts.length];
      this.line(a[0], a[1], b[0], b[1], thickness, col, alpha);
    }
  }

  diamond(cx, cy, rx, ry, col, alpha = 1) {
    this.polyFill([[cx, cy - ry], [cx + rx, cy], [cx, cy + ry], [cx - rx, cy]], col, alpha);
  }

  star(cx, cy, rOuter, rInner, points, col, alpha = 1, rot = -Math.PI / 2) {
    const pts = [];
    for (let i = 0; i < points * 2; i++) {
      const a = rot + (Math.PI / points) * i;
      const r = i % 2 === 0 ? rOuter : rInner;
      pts.push([cx + Math.cos(a) * r, cy + Math.sin(a) * r]);
    }
    this.polyFill(pts, col, alpha);
  }

  // Adds Don't Starve's signature dark charcoal hand-inked outline around opaque pixels.
  inkOutline(inkCol = [16, 13, 21], radius = 1, threshold = 110) {
    const copy = Buffer.from(this.buf);
    const out = Buffer.from(this.buf);
    const offsets = [];
    for (let dy = -radius; dy <= radius; dy++) {
      for (let dx = -radius; dx <= radius; dx++) {
        if (dx === 0 && dy === 0) continue;
        if (Math.hypot(dx, dy) <= radius + 0.35) offsets.push([dx, dy]);
      }
    }
    for (let y = 0; y < this.h; y++) {
      for (let x = 0; x < this.w; x++) {
        const idx = (y * this.w + x) * 4;
        if (copy[idx + 3] >= threshold) continue;
        let near = false;
        for (let k = 0; k < offsets.length; k++) {
          const nx = x + offsets[k][0];
          const ny = y + offsets[k][1];
          if (nx >= 0 && nx < this.w && ny >= 0 && ny < this.h) {
            if (copy[(ny * this.w + nx) * 4 + 3] >= threshold) {
              near = true;
              break;
            }
          }
        }
        if (near) {
          out[idx] = inkCol[0];
          out[idx + 1] = inkCol[1];
          out[idx + 2] = inkCol[2];
          out[idx + 3] = 245;
        }
      }
    }
    this.buf = out;
  }

  blit(src, dx, dy) {
    for (let sy = 0; sy < src.h; sy++) {
      const ty = dy + sy;
      if (ty < 0 || ty >= this.h) continue;
      for (let sx = 0; sx < src.w; sx++) {
        const tx = dx + sx;
        if (tx < 0 || tx >= this.w) continue;
        const si = (sy * src.w + sx) * 4;
        const sa = src.buf[si + 3];
        if (sa === 0) continue;
        this.px(tx, ty, [src.buf[si], src.buf[si + 1], src.buf[si + 2], sa], 1);
      }
    }
  }

  blitScaled(src, dx, dy, dw, dh) {
    for (let ty = 0; ty < dh; ty++) {
      const sy = Math.min(src.h - 1, Math.floor((ty * src.h) / dh));
      for (let tx = 0; tx < dw; tx++) {
        const sx = Math.min(src.w - 1, Math.floor((tx * src.w) / dw));
        const si = (sy * src.w + sx) * 4;
        const sa = src.buf[si + 3];
        if (sa === 0) continue;
        this.px(dx + tx, dy + ty, [src.buf[si], src.buf[si + 1], src.buf[si + 2], sa], 1);
      }
    }
  }
}

// ---------------------------------------------------------------------------
// 3. Shared Gothic / Celestial-Atlas Palette
// ---------------------------------------------------------------------------

const PAL = {
  ink: [15, 13, 21],
  parchmentDark: [31, 28, 38],
  slate: [36, 42, 60],
  slateLight: [56, 66, 92],
  brass: [218, 179, 102],
  brassBright: [248, 224, 158],
  brassDark: [130, 98, 48],
  ivory: [246, 238, 218],
  flame: [246, 114, 48],
  flameBright: [255, 198, 92],
  flameDeep: [164, 46, 24],
  frost: [108, 206, 248],
  frostBright: [212, 246, 255],
  frostDeep: [46, 112, 168],
  vine: [86, 196, 112],
  vineBright: [162, 238, 148],
  vineDeep: [38, 102, 58],
  rift: [168, 108, 242],
  riftBright: [224, 186, 255],
  riftDeep: [74, 38, 136],
  crimson: [220, 66, 74],
  crimsonBright: [255, 132, 132],
  ash: [168, 172, 186],
  ashDark: [88, 92, 108],
  stone: [134, 132, 128],
  stoneLight: [182, 178, 170],
  stoneDark: [72, 70, 74],
};

// ---------------------------------------------------------------------------
// 4. Individual Bespoke Sprite Painters (64x64 & 32x32)
// ---------------------------------------------------------------------------

function makeTileBase(baseCol, accentCol, seed, borderCol = PAL.ink) {
  const c = new Canvas(64, 64);
  const rng = makeRng(seed);
  for (let y = 0; y < 64; y++) {
    for (let x = 0; x < 64; x++) {
      const n = (rng() - 0.5) * 16;
      const edge = Math.min(x, y, 63 - x, 63 - y);
      const shade = edge < 4 ? 0.72 + edge * 0.07 : 1.0;
      const col = [
        clampByte((baseCol[0] + n) * shade),
        clampByte((baseCol[1] + n) * shade),
        clampByte((baseCol[2] + n) * shade),
      ];
      c.px(x, y, col, 1);
    }
  }
  // Subtle parchment bevel highlight on top-left & shadow on bottom-right.
  c.rect(2, 2, 60, 2, accentCol, 0.25);
  c.rect(2, 2, 2, 60, accentCol, 0.22);
  c.rect(2, 60, 60, 2, PAL.ink, 0.45);
  c.rect(60, 2, 2, 60, PAL.ink, 0.45);
  c.rectOutline(0, 0, 64, 64, 2, borderCol, 0.95);
  return c;
}

function drawTileGrass() {
  const c = makeTileBase([42, 66, 48], [108, 152, 96], 101);
  const rng = makeRng(102);
  // Hand-inked Don't Starve grass tufts.
  for (let i = 0; i < 9; i++) {
    const gx = 10 + rng() * 44;
    const gy = 14 + rng() * 40;
    c.line(gx, gy, gx - 3, gy - 7, 1.8, PAL.ink, 0.7);
    c.line(gx, gy, gx + 1, gy - 8, 1.8, PAL.vine, 0.85);
    c.line(gx + 1, gy, gx + 4, gy - 6, 1.6, [118, 178, 102], 0.8);
  }
  c.rectOutline(2, 2, 60, 60, 1, PAL.brassDark, 0.35);
  return c;
}

function drawTileStone() {
  // Elevated High-Ground flagstone plateau (+25% damage!).
  const c = makeTileBase([88, 90, 98], PAL.stoneLight, 201, PAL.ink);
  // Stepped 3D cliff rim at bottom.
  c.rect(3, 48, 58, 13, PAL.stoneDark, 0.95);
  c.rect(5, 5, 54, 44, [126, 128, 136], 0.92);
  c.rect(6, 6, 52, 3, PAL.stoneLight, 0.7);
  // Carved masonry mortar lines.
  c.line(6, 26, 57, 26, 1.6, PAL.ink, 0.55);
  c.line(31, 6, 31, 26, 1.6, PAL.ink, 0.55);
  c.line(20, 26, 20, 48, 1.6, PAL.ink, 0.55);
  c.line(44, 26, 44, 48, 1.6, PAL.ink, 0.55);
  // Gilded brass high-ground chevron engraving.
  c.line(24, 22, 32, 14, 2.2, PAL.brass, 0.85);
  c.line(32, 14, 40, 22, 2.2, PAL.brass, 0.85);
  c.line(26, 28, 32, 22, 1.8, PAL.brassBright, 0.75);
  c.line(32, 22, 38, 28, 1.8, PAL.brassBright, 0.75);
  c.rectOutline(2, 2, 60, 60, 1.5, PAL.brass, 0.55);
  return c;
}

function drawTileChasm() {
  const c = makeTileBase([16, 14, 26], PAL.riftDeep, 301, PAL.ink);
  c.disc(32, 32, 26, [8, 6, 14], 0.95);
  c.ring(32, 32, 24, 3.0, PAL.riftDeep, 0.85);
  c.ring(32, 32, 17, 2.0, PAL.rift, 0.45);
  c.disc(32, 32, 13, [4, 3, 8], 0.98);
  // Swirling abyssal tendrils.
  for (let i = 0; i < 4; i++) {
    const a = i * (Math.PI / 2) + 0.4;
    c.line(32 + Math.cos(a) * 14, 32 + Math.sin(a) * 14, 32 + Math.cos(a + 0.6) * 24, 32 + Math.sin(a + 0.6) * 24, 2.0, PAL.rift, 0.65);
  }
  return c;
}

function drawTileWall() {
  const c = makeTileBase([56, 54, 62], PAL.stoneLight, 401, PAL.ink);
  // Basalt monolithic pillar block.
  c.polyFill([[10, 56], [10, 14], [18, 7], [46, 7], [54, 14], [54, 56]], [96, 94, 102], 1);
  c.polyFill([[12, 15], [18, 9], [46, 9], [52, 15], [46, 21], [18, 21]], PAL.stoneLight, 0.92);
  c.rect(12, 21, 40, 33, [76, 74, 84], 0.95);
  c.rect(36, 21, 16, 33, PAL.stoneDark, 0.55);
  // Glowing runic crack & brass collar.
  c.line(18, 30, 32, 36, 2.0, PAL.brass, 0.88);
  c.line(32, 36, 46, 28, 2.0, PAL.brass, 0.88);
  c.line(32, 22, 32, 50, 2.0, PAL.brassDark, 0.78);
  c.polyOutline([[10, 56], [10, 14], [18, 7], [46, 7], [54, 14], [54, 56]], 2.2, PAL.ink, 1);
  return c;
}

function drawTileVine() {
  const c = makeTileBase([30, 58, 38], PAL.vine, 501, PAL.ink);
  // Twisting thorny star-bramble vines across the tile.
  const pts1 = [[6, 52], [18, 36], [34, 42], [48, 22], [58, 12]];
  const pts2 = [[10, 14], [24, 24], [30, 48], [52, 50]];
  for (let i = 0; i < pts1.length - 1; i++) {
    c.line(pts1[i][0], pts1[i][1], pts1[i + 1][0], pts1[i + 1][1], 5.5, PAL.ink, 0.9);
    c.line(pts1[i][0], pts1[i][1], pts1[i + 1][0], pts1[i + 1][1], 3.4, PAL.vine, 0.95);
  }
  for (let i = 0; i < pts2.length - 1; i++) {
    c.line(pts2[i][0], pts2[i][1], pts2[i + 1][0], pts2[i + 1][1], 4.8, PAL.ink, 0.85);
    c.line(pts2[i][0], pts2[i][1], pts2[i + 1][0], pts2[i + 1][1], 2.8, PAL.vineDeep, 0.95);
  }
  // Leaves & bright emerald thorns.
  for (const [lx, ly] of [[18, 36], [34, 42], [48, 22], [24, 24], [44, 48]]) {
    c.ellipse(lx + 4, ly - 4, 5, 3, PAL.vineBright, 0.92);
    c.disc(lx - 3, ly + 3, 2, PAL.brassBright, 0.85);
  }
  return c;
}

function drawTileFlame() {
  const c = makeTileBase([78, 30, 22], PAL.flame, 601, PAL.ink);
  c.disc(32, 36, 26, PAL.flame, 0.45, true);
  // Layered licking hearth flames.
  const flames = [[20, 46, 9, 20], [44, 46, 9, 18], [32, 44, 14, 28]];
  for (const [fx, fy, rx, ry] of flames) {
    c.polyFill([[fx, fy - ry], [fx + rx, fy - 4], [fx + rx * 0.6, fy + 8], [fx - rx * 0.6, fy + 8], [fx - rx, fy - 4]], PAL.flame, 0.95);
    c.polyFill([[fx, fy - ry * 0.65], [fx + rx * 0.55, fy], [fx, fy + 6], [fx - rx * 0.55, fy]], PAL.flameBright, 0.95);
  }
  c.diamond(32, 38, 6, 10, PAL.ivory, 0.95);
  return c;
}

function drawTileFrost() {
  const c = makeTileBase([36, 78, 118], PAL.frostBright, 701, PAL.ink);
  c.disc(32, 32, 26, PAL.frost, 0.35, true);
  // Crisp geometric ice facets.
  c.polyFill([[8, 16], [30, 8], [52, 22], [38, 52], [12, 44]], PAL.frost, 0.55);
  c.line(10, 20, 50, 44, 2.2, PAL.frostBright, 0.85);
  c.line(48, 14, 16, 50, 2.2, PAL.frostBright, 0.85);
  c.line(32, 8, 32, 56, 1.8, PAL.ivory, 0.72);
  c.diamond(32, 32, 10, 10, PAL.frostBright, 0.88);
  return c;
}

function drawTileSteam() {
  const c = makeTileBase([56, 74, 86], PAL.ivory, 801, PAL.ink);
  const puffs = [[20, 38, 14], [34, 30, 16], [46, 38, 13], [28, 44, 12], [40, 22, 11]];
  for (const [px, py, r] of puffs) {
    c.disc(px, py, r, [168, 198, 212], 0.55, true);
    c.disc(px, py - 2, r * 0.65, [226, 240, 246], 0.65, false);
  }
  return c;
}

function drawTileRift() {
  const c = makeTileBase([36, 22, 62], PAL.riftBright, 901, PAL.ink);
  c.disc(32, 32, 25, PAL.rift, 0.35, true);
  c.ring(32, 32, 21, 2.8, PAL.rift, 0.9);
  c.ring(32, 32, 13, 2.0, PAL.riftBright, 0.85);
  c.diamond(32, 32, 8, 18, PAL.ink, 0.95);
  c.diamond(32, 32, 4, 14, PAL.riftBright, 0.95);
  return c;
}

function drawTileWorldTree() {
  // Shattered Realms Tree (碎界樹) sacred sanctuary tile.
  const c = makeTileBase([34, 44, 52], PAL.brassBright, 1001, PAL.brass);
  c.disc(32, 32, 28, PAL.brassBright, 0.32, true);
  c.ring(32, 32, 24, 2.0, PAL.brass, 0.9);
  // Golden ivory roots & trunk.
  c.line(32, 50, 32, 24, 4.5, PAL.brassDark, 1);
  c.line(32, 50, 32, 24, 2.4, PAL.brassBright, 1);
  c.line(32, 48, 18, 55, 2.4, PAL.brass, 0.95);
  c.line(32, 48, 46, 55, 2.4, PAL.brass, 0.95);
  // Radiant luminous canopy branches.
  c.line(32, 28, 18, 18, 2.2, PAL.brassBright, 0.95);
  c.line(32, 28, 46, 18, 2.2, PAL.brassBright, 0.95);
  c.disc(32, 18, 10, PAL.brassBright, 0.72, false);
  c.disc(21, 22, 7, PAL.ivory, 0.78, false);
  c.disc(43, 22, 7, PAL.ivory, 0.78, false);
  c.star(32, 17, 6, 2.5, 4, PAL.ivory, 1);
  return c;
}

// --- 5 SR Heroes (Hand-Inked Bust / Chibi Tactical Portraits, 64x64) ---

function drawHeroHakuto() {
  // 白棠: Frost Caster — snow-white hair, icy cyan gown, blossom hairpin, crystal staff.
  const c = new Canvas(64, 64);
  c.disc(32, 34, 24, PAL.frost, 0.25, true);
  // Staff on right.
  c.line(48, 56, 50, 12, 3.0, PAL.brassDark, 1);
  c.diamond(50, 11, 6, 8, PAL.frostBright, 1);
  c.diamond(50, 11, 3, 4, PAL.ivory, 1);
  // Flowing icy cloak & robes.
  c.polyFill([[14, 58], [20, 34], [44, 34], [50, 58]], PAL.frostDeep, 1);
  c.polyFill([[22, 58], [26, 36], [38, 36], [42, 58]], PAL.frostBright, 1);
  c.polyFill([[26, 40], [32, 46], [38, 40]], PAL.brass, 1);
  // White hair silhouette.
  c.ellipse(32, 25, 15, 15, PAL.ivory, 1);
  c.polyFill([[17, 26], [15, 44], [23, 42], [23, 28]], [222, 234, 246], 1);
  c.polyFill([[47, 26], [49, 44], [41, 42], [41, 28]], [222, 234, 246], 1);
  // Face.
  c.ellipse(32, 26, 10, 10, [252, 236, 224], 1);
  // Bangs & plum-blossom hairpin.
  c.polyFill([[20, 21], [27, 13], [37, 13], [44, 21], [37, 23], [32, 19], [27, 23]], PAL.ivory, 1);
  c.disc(22, 17, 4.5, PAL.frost, 1);
  c.disc(22, 17, 2.0, PAL.ivory, 1);
  // Eyes.
  c.disc(28, 27, 2.0, PAL.frostDeep, 1);
  c.disc(36, 27, 2.0, PAL.frostDeep, 1);
  c.px(27, 26, PAL.ivory, 1);
  c.px(35, 26, PAL.ivory, 1);
  c.inkOutline(PAL.ink, 2);
  return c;
}

function drawHeroSekien() {
  // 赤焰: Flame Vanguard — blazing crimson-gold spiky hair, solar ember mantle, flame blade.
  const c = new Canvas(64, 64);
  c.disc(32, 34, 25, PAL.flame, 0.30, true);
  // Flame blade behind shoulder.
  c.polyFill([[46, 54], [54, 14], [59, 8], [56, 28], [50, 54]], PAL.flame, 1);
  c.line(48, 52, 57, 12, 2.2, PAL.flameBright, 1);
  // Ember cape & tunic.
  c.polyFill([[12, 58], [19, 34], [45, 34], [52, 58]], PAL.flameDeep, 1);
  c.polyFill([[21, 58], [24, 35], [40, 35], [43, 58]], [46, 36, 44], 1);
  c.polyFill([[22, 35], [32, 43], [42, 35]], PAL.brass, 1);
  c.diamond(32, 44, 4, 5, PAL.flameBright, 1);
  // Spiky flame hair.
  c.polyFill([
    [16, 28], [14, 17], [22, 18], [25, 8], [32, 14], [40, 8], [43, 18], [50, 17], [48, 28],
  ], PAL.flame, 1);
  c.polyFill([[22, 18], [27, 11], [33, 16], [39, 11], [42, 19]], PAL.flameBright, 0.9);
  // Face.
  c.ellipse(32, 27, 10, 9.5, [250, 224, 206], 1);
  c.disc(28, 27, 2.1, PAL.flameDeep, 1);
  c.disc(36, 27, 2.1, PAL.flameDeep, 1);
  c.px(28, 26, PAL.flameBright, 1);
  c.px(36, 26, PAL.flameBright, 1);
  c.inkOutline(PAL.ink, 2);
  return c;
}

function drawHeroShadow() {
  // 暗影: Lord of Shadows — dark hooded assassin cloak, glowing amethyst eyes, twin shadow daggers.
  const c = new Canvas(64, 64);
  c.disc(32, 34, 24, PAL.riftDeep, 0.35, true);
  // Twin curved shadow daggers.
  c.polyFill([[10, 46], [16, 26], [19, 32], [14, 48]], PAL.rift, 1);
  c.polyFill([[54, 46], [48, 26], [45, 32], [50, 48]], PAL.rift, 1);
  // Obsidian mantle & pointed hood.
  c.polyFill([[14, 58], [20, 34], [44, 34], [50, 58]], [28, 24, 42], 1);
  c.polyFill([[24, 58], [27, 36], [37, 36], [40, 58]], [46, 36, 72], 1);
  c.polyFill([[16, 33], [22, 12], [32, 7], [42, 12], [48, 33]], [34, 28, 52], 1);
  c.polyOutline([[18, 33], [23, 14], [32, 9], [41, 14], [46, 33]], 1.8, PAL.rift, 0.75);
  // Shadowed face void + glowing violet eyes.
  c.ellipse(32, 26, 9, 9, [12, 10, 20], 1);
  c.polyFill([[25, 25], [30, 27], [26, 28]], PAL.riftBright, 1);
  c.polyFill([[39, 25], [34, 27], [38, 28]], PAL.riftBright, 1);
  // Silver-purple scarf clasp.
  c.diamond(32, 37, 4, 5, PAL.riftBright, 1);
  c.inkOutline(PAL.ink, 2);
  return c;
}

function drawHeroAoiro() {
  // 青蘿: Star-Devouring Bramble — emerald ranger cloak, braided teal hair, thorn crossbow.
  const c = new Canvas(64, 64);
  c.disc(32, 34, 24, PAL.vine, 0.25, true);
  // Thorn bow arc on left.
  c.line(12, 18, 12, 50, 2.4, PAL.vineBright, 0.9);
  c.line(12, 18, 20, 34, 3.0, PAL.vineDeep, 1);
  c.line(12, 50, 20, 34, 3.0, PAL.vineDeep, 1);
  // Ranger cloak & collar.
  c.polyFill([[16, 58], [21, 34], [44, 34], [49, 58]], PAL.vineDeep, 1);
  c.polyFill([[24, 58], [26, 36], [39, 36], [41, 58]], [44, 66, 54], 1);
  c.line(21, 36, 44, 48, 2.5, PAL.vineBright, 0.9);
  // Emerald braided hair.
  c.ellipse(33, 24, 14, 14, [48, 148, 114], 1);
  c.polyFill([[42, 26], [48, 48], [41, 49], [38, 30]], [38, 124, 96], 1);
  // Face.
  c.ellipse(32, 26, 9.5, 9.5, [248, 232, 218], 1);
  c.polyFill([[21, 21], [28, 13], [39, 14], [44, 22], [35, 21], [29, 23]], [62, 174, 132], 1);
  c.disc(28, 27, 2.0, PAL.vineBright, 1);
  c.disc(36, 27, 2.0, PAL.vineBright, 1);
  c.px(28, 27, PAL.ink, 1);
  c.px(36, 27, PAL.ink, 1);
  c.inkOutline(PAL.ink, 2);
  return c;
}

function drawHeroKaijin() {
  // 灰燼: Ashen Chronicler — ink-wash hooded robe, spectral mist hands, chained chronicle book.
  const c = new Canvas(64, 64);
  c.disc(32, 34, 24, PAL.ash, 0.24, true);
  // Floating dark chained chronicle grimoire.
  c.rect(44, 34, 13, 17, [48, 44, 58], 1);
  c.rect(46, 36, 9, 13, PAL.ivory, 0.88);
  c.line(48, 40, 53, 40, 1.4, PAL.ink, 0.8);
  c.line(48, 44, 53, 44, 1.4, PAL.ink, 0.8);
  // Ink-wash ash robe.
  c.polyFill([[14, 58], [20, 34], [44, 34], [48, 58]], [66, 70, 82], 1);
  c.polyFill([[22, 58], [26, 35], [38, 35], [40, 58]], PAL.ash, 0.92);
  // Low-drawn chronicler hood.
  c.polyFill([[16, 32], [21, 12], [32, 8], [43, 12], [48, 32]], [52, 56, 68], 1);
  // Pale lower face beneath shadowed brow.
  c.ellipse(32, 27, 9, 8.5, [226, 224, 232], 1);
  c.rect(22, 18, 20, 7, [34, 36, 46], 1);
  c.disc(28, 25, 1.7, PAL.brassBright, 1);
  c.disc(36, 25, 1.7, PAL.brassBright, 1);
  // Silver feather quill on left.
  c.line(14, 48, 22, 30, 2.2, PAL.ivory, 0.95);
  c.inkOutline(PAL.ink, 2);
  return c;
}

// --- 6 Enemies + Shadow Colossus Boss ---

function drawEnemyShade() {
  const c = new Canvas(64, 64);
  c.disc(32, 34, 22, PAL.riftDeep, 0.30, true);
  c.polyFill([[16, 56], [14, 34], [22, 14], [32, 8], [42, 14], [50, 34], [48, 56], [40, 48], [32, 58], [24, 48]], [24, 18, 34], 1);
  c.polyFill([[22, 28], [29, 31], [23, 33]], PAL.crimsonBright, 1);
  c.polyFill([[42, 28], [35, 31], [41, 33]], PAL.crimsonBright, 1);
  c.polyFill([[28, 39], [32, 43], [36, 39], [32, 41]], PAL.crimson, 0.9);
  c.inkOutline(PAL.rift, 1);
  c.inkOutline(PAL.ink, 1);
  return c;
}

function drawEnemyFrostling() {
  const c = new Canvas(64, 64);
  c.disc(32, 32, 22, PAL.frost, 0.32, true);
  c.polyFill([[32, 7], [49, 24], [43, 54], [32, 59], [21, 54], [15, 24]], PAL.frostDeep, 1);
  c.polyFill([[32, 10], [44, 24], [38, 48], [32, 52], [26, 48], [20, 24]], PAL.frost, 1);
  c.polyFill([[32, 12], [40, 24], [32, 34], [24, 24]], PAL.frostBright, 0.9);
  c.diamond(26, 29, 3, 2, PAL.ivory, 1);
  c.diamond(38, 29, 3, 2, PAL.ivory, 1);
  c.inkOutline(PAL.ink, 2);
  return c;
}

function drawEnemyBriarHusk() {
  const c = new Canvas(64, 64);
  // DST Treeguard-inspired thorny wooden husk.
  c.polyFill([[18, 56], [16, 22], [24, 12], [40, 12], [48, 22], [46, 56]], [82, 58, 42], 1);
  c.line(22, 16, 12, 8, 3.5, [72, 50, 36], 1);
  c.line(42, 16, 52, 8, 3.5, [72, 50, 36], 1);
  c.line(20, 36, 44, 46, 3.2, PAL.vine, 1);
  c.line(44, 30, 20, 44, 3.0, PAL.vineBright, 0.9);
  c.disc(26, 26, 3.0, PAL.flameBright, 1);
  c.disc(38, 26, 3.0, PAL.flameBright, 1);
  c.inkOutline(PAL.ink, 2);
  return c;
}

function drawEnemyEmberWarden() {
  const c = new Canvas(64, 64);
  c.disc(32, 34, 24, PAL.flame, 0.28, true);
  // Heavy furnace-iron golem silhouette.
  c.polyFill([[12, 56], [12, 24], [20, 14], [44, 14], [52, 24], [52, 56]], [58, 48, 54], 1);
  c.rect(18, 18, 28, 34, [78, 66, 70], 1);
  // Glowing furnace grate & visor.
  c.rect(22, 23, 20, 6, PAL.flame, 1);
  c.rect(25, 24, 14, 4, PAL.flameBright, 1);
  c.rect(24, 35, 16, 12, PAL.flameDeep, 1);
  c.line(28, 35, 28, 47, 2.0, PAL.flameBright, 0.95);
  c.line(32, 35, 32, 47, 2.0, PAL.flameBright, 0.95);
  c.line(36, 35, 36, 47, 2.0, PAL.flameBright, 0.95);
  c.inkOutline(PAL.ink, 2);
  return c;
}

function drawEnemyHoundWraith() {
  const c = new Canvas(64, 64);
  // Nightmare hound silhouette.
  c.polyFill([[12, 48], [16, 32], [28, 24], [42, 16], [52, 24], [48, 36], [52, 52], [42, 52], [38, 40], [24, 42], [18, 54]], [34, 26, 46], 1);
  c.polyFill([[36, 18], [41, 8], [44, 18]], [48, 34, 68], 1);
  c.polyFill([[44, 19], [49, 10], [51, 21]], [48, 34, 68], 1);
  c.disc(43, 24, 2.4, PAL.crimsonBright, 1);
  c.polyFill([[48, 31], [52, 34], [47, 35]], PAL.ivory, 1);
  c.inkOutline(PAL.ink, 2);
  return c;
}

function drawEnemyClockworkRook() {
  const c = new Canvas(64, 64);
  // DST Clockwork Brass-and-Marble Rook.
  c.polyFill([[14, 54], [18, 26], [46, 26], [50, 54]], PAL.stoneLight, 1);
  c.rect(16, 14, 10, 14, PAL.brass, 1);
  c.rect(27, 11, 10, 17, PAL.brassBright, 1);
  c.rect(38, 14, 10, 14, PAL.brass, 1);
  c.ring(32, 40, 10, 3.0, PAL.brassDark, 1);
  c.disc(32, 40, 6.5, PAL.rift, 1);
  c.disc(32, 40, 3.0, PAL.riftBright, 1);
  c.inkOutline(PAL.ink, 2);
  return c;
}

function drawBossShadowColossus() {
  // 永夜巨像 Boss: Towering horned nightmare titan with floating crown & glowing amethyst core!
  const c = new Canvas(64, 64);
  c.disc(32, 32, 30, PAL.rift, 0.35, true);
  // Massive horns & crown shards.
  c.polyFill([[10, 22], [6, 6], [20, 16]], [42, 26, 66], 1);
  c.polyFill([[54, 22], [58, 6], [44, 16]], [42, 26, 66], 1);
  c.polyFill([[24, 14], [32, 4], [40, 14]], PAL.brass, 1);
  // Armored obsidian torso & pauldrons.
  c.polyFill([[8, 58], [10, 26], [22, 16], [42, 16], [54, 26], [56, 58]], [26, 18, 40], 1);
  c.polyFill([[18, 20], [46, 20], [44, 54], [20, 54]], [40, 28, 62], 1);
  // Burning triple eyes.
  c.diamond(24, 25, 4, 2, PAL.crimsonBright, 1);
  c.diamond(40, 25, 4, 2, PAL.crimsonBright, 1);
  c.diamond(32, 20, 2.5, 4, PAL.brassBright, 1);
  // Amethyst core crystal on chest.
  c.ring(32, 41, 10, 2.5, PAL.brass, 1);
  c.diamond(32, 41, 8, 10, PAL.rift, 1);
  c.diamond(32, 41, 4, 6, PAL.ivory, 1);
  c.inkOutline(PAL.ink, 2);
  return c;
}

function drawEmblemCampfireSanctum() {
  const c = new Canvas(64, 64);
  c.disc(32, 32, 29, PAL.flame, 0.28, true);
  c.ring(32, 32, 26, 3.2, PAL.brass, 1);
  c.ring(32, 32, 20, 1.5, PAL.brassDark, 0.9);
  // Crossed logs.
  c.line(18, 48, 46, 40, 5.0, [94, 58, 34], 1);
  c.line(18, 40, 46, 48, 5.0, [74, 44, 26], 1);
  // Radiant hearth flame.
  c.polyFill([[32, 12], [44, 34], [38, 44], [26, 44], [20, 34]], PAL.flame, 1);
  c.polyFill([[32, 18], [39, 34], [32, 42], [25, 34]], PAL.flameBright, 1);
  c.diamond(32, 34, 4, 7, PAL.ivory, 1);
  c.inkOutline(PAL.ink, 1);
  return c;
}

// --- 10 Relics (64x64) ---

function makeRelicFrame(glowCol) {
  const c = new Canvas(64, 64);
  c.disc(32, 32, 26, glowCol, 0.24, true);
  c.ring(32, 32, 25, 2.5, PAL.brassDark, 0.9);
  c.disc(32, 32, 23, [24, 24, 34], 0.92);
  c.ring(32, 32, 23, 1.6, PAL.brass, 0.9);
  return c;
}

function drawRelic(kind) {
  let c;
  if (kind === "ember_lens") {
    c = makeRelicFrame(PAL.flame);
    c.ring(30, 30, 13, 3.4, PAL.brass, 1);
    c.disc(30, 30, 10, PAL.flame, 0.72);
    c.disc(27, 27, 4, PAL.flameBright, 0.95);
    c.line(40, 40, 50, 50, 4.2, PAL.brassDark, 1);
  } else if (kind === "cryo_prism") {
    c = makeRelicFrame(PAL.frost);
    c.polyFill([[32, 12], [48, 32], [32, 52], [16, 32]], PAL.frostDeep, 1);
    c.polyFill([[32, 14], [43, 32], [32, 48], [21, 32]], PAL.frost, 1);
    c.polyFill([[32, 16], [38, 32], [32, 36], [26, 32]], PAL.frostBright, 1);
  } else if (kind === "mason_seal") {
    c = makeRelicFrame(PAL.stoneLight);
    c.rect(18, 28, 28, 18, PAL.stone, 1);
    c.rect(24, 16, 16, 14, PAL.brass, 1);
    c.rectOutline(21, 31, 22, 12, 2, PAL.brassBright, 0.9);
  } else if (kind === "thorn_heart") {
    c = makeRelicFrame(PAL.vine);
    c.disc(25, 28, 9, PAL.vineDeep, 1);
    c.disc(39, 28, 9, PAL.vineDeep, 1);
    c.polyFill([[17, 31], [47, 31], [32, 49]], PAL.vine, 1);
    c.diamond(32, 32, 5, 7, PAL.vineBright, 1);
  } else if (kind === "rift_magnet") {
    c = makeRelicFrame(PAL.rift);
    c.ring(32, 34, 13, 5.0, PAL.riftDeep, 1);
    c.rect(16, 34, 32, 18, [24, 24, 34], 1);
    c.rect(17, 32, 6, 14, PAL.brass, 1);
    c.rect(41, 32, 6, 14, PAL.brass, 1);
    c.line(23, 42, 32, 37, 2.2, PAL.riftBright, 1);
    c.line(32, 37, 41, 42, 2.2, PAL.riftBright, 1);
  } else if (kind === "campfire_aura") {
    c = makeRelicFrame(PAL.flameBright);
    c.rect(24, 14, 16, 4, PAL.brass, 1);
    c.rect(22, 46, 20, 4, PAL.brass, 1);
    c.rect(23, 18, 18, 28, PAL.flameDeep, 0.85);
    c.diamond(32, 32, 6, 11, PAL.flameBright, 1);
    c.diamond(32, 34, 3, 5, PAL.ivory, 1);
  } else if (kind === "moon_dial") {
    c = makeRelicFrame(PAL.frostBright);
    c.disc(32, 32, 14, PAL.ivory, 0.95);
    c.disc(37, 29, 11, [24, 24, 34], 1);
    c.star(40, 24, 5, 2, 4, PAL.brassBright, 1);
  } else if (kind === "phoenix_feather") {
    c = makeRelicFrame(PAL.flame);
    c.line(18, 48, 46, 16, 3.0, PAL.brassBright, 1);
    c.polyFill([[22, 42], [28, 22], [46, 16], [42, 34]], PAL.flame, 0.95);
    c.polyFill([[28, 36], [33, 24], [43, 20], [39, 31]], PAL.flameBright, 0.95);
  } else if (kind === "shadow_censer") {
    c = makeRelicFrame(PAL.rift);
    c.line(32, 12, 32, 26, 2.2, PAL.brass, 1);
    c.ellipse(32, 37, 13, 10, [52, 44, 68], 1);
    c.rect(22, 35, 20, 4, PAL.brass, 1);
    c.disc(32, 22, 5, PAL.riftBright, 0.65, true);
  } else {
    // world_seed
    c = makeRelicFrame(PAL.brassBright);
    c.polyFill([[32, 12], [44, 30], [38, 48], [32, 52], [26, 48], [20, 30]], PAL.brass, 1);
    c.polyFill([[32, 16], [39, 30], [32, 46], [25, 30]], PAL.brassBright, 1);
    c.star(32, 30, 7, 2.8, 4, PAL.ivory, 1);
  }
  c.inkOutline(PAL.ink, 1);
  return c;
}

// --- 5 Elemental Rune Tablets (64x64) ---

function drawRuneTablet(element) {
  const c = new Canvas(64, 64);
  const cols = {
    flame: [PAL.flame, PAL.flameBright, PAL.flameDeep],
    frost: [PAL.frost, PAL.frostBright, PAL.frostDeep],
    wall: [PAL.stoneLight, PAL.brassBright, PAL.stoneDark],
    vine: [PAL.vine, PAL.vineBright, PAL.vineDeep],
    rift: [PAL.rift, PAL.riftBright, PAL.riftDeep],
  }[element];

  const hex = [];
  for (let i = 0; i < 6; i++) {
    const a = (Math.PI / 3) * i - Math.PI / 2;
    hex.push([32 + Math.cos(a) * 26, 32 + Math.sin(a) * 26]);
  }
  c.disc(32, 32, 29, cols[0], 0.25, true);
  c.polyFill(hex, [28, 26, 38], 1);
  c.polyOutline(hex, 3.4, PAL.brass, 1);

  if (element === "flame") {
    c.polyFill([[32, 13], [44, 34], [38, 48], [26, 48], [20, 34]], cols[0], 1);
    c.polyFill([[32, 22], [38, 36], [32, 44], [26, 36]], cols[1], 1);
  } else if (element === "frost") {
    for (let i = 0; i < 3; i++) {
      const a = (Math.PI / 3) * i;
      c.line(32 - Math.cos(a) * 16, 32 - Math.sin(a) * 16, 32 + Math.cos(a) * 16, 32 + Math.sin(a) * 16, 3.2, cols[0], 1);
    }
    c.diamond(32, 32, 7, 7, cols[1], 1);
  } else if (element === "wall") {
    c.rect(18, 20, 28, 26, cols[2], 1);
    c.rect(20, 22, 11, 10, cols[0], 1);
    c.rect(33, 22, 11, 10, cols[0], 1);
    c.rect(25, 34, 14, 10, cols[0], 1);
  } else if (element === "vine") {
    c.line(18, 46, 46, 18, 3.6, cols[0], 1);
    c.ellipse(26, 28, 8, 4.5, cols[1], 1);
    c.ellipse(38, 38, 8, 4.5, cols[1], 1);
    c.ellipse(38, 22, 6, 4, cols[0], 1);
  } else {
    c.ring(32, 32, 14, 3.2, cols[0], 1);
    c.diamond(32, 32, 7, 16, cols[1], 1);
    c.diamond(32, 32, 3, 10, PAL.ink, 1);
  }
  c.inkOutline(PAL.ink, 1);
  return c;
}

// --- Tactical Overlays, Season Emblems, Corner Ornaments (64x64) ---

function drawSelectFrame() {
  const c = new Canvas(64, 64);
  const L = 16;
  const T = 3.5;
  // Gilded brass corner brackets with transparent interior.
  c.rect(1, 1, L, T, PAL.brassBright, 1); c.rect(1, 1, T, L, PAL.brassBright, 1);
  c.rect(63 - L, 1, L, T, PAL.brassBright, 1); c.rect(63 - T, 1, T, L, PAL.brassBright, 1);
  c.rect(1, 63 - T, L, T, PAL.brassBright, 1); c.rect(1, 63 - L, T, L, PAL.brassBright, 1);
  c.rect(63 - L, 63 - T, L, T, PAL.brassBright, 1); c.rect(63 - T, 63 - L, T, L, PAL.brassBright, 1);
  c.rectOutline(4, 4, 56, 56, 1, PAL.brass, 0.5);
  return c;
}

function drawMoveRangeTile() {
  const c = new Canvas(64, 64);
  c.rectOutline(3, 3, 58, 58, 2.5, [104, 228, 212], 0.85);
  c.diamond(32, 32, 16, 16, [104, 228, 212], 0.35);
  c.diamond(32, 32, 6, 6, PAL.ivory, 0.72);
  return c;
}

function drawSeasonEmblem(season) {
  const c = new Canvas(64, 64);
  const glow = {
    autumn: [224, 152, 64],
    winter: PAL.frost,
    spring: PAL.vine,
    summer: PAL.flame,
  }[season];
  c.disc(32, 32, 27, glow, 0.25, true);
  c.disc(32, 32, 22, [24, 24, 34], 0.94);
  c.ring(32, 32, 22, 2.4, PAL.brass, 1);
  if (season === "autumn") {
    c.polyFill([[32, 14], [40, 26], [48, 24], [42, 36], [46, 44], [32, 42], [18, 44], [22, 36], [16, 24], [24, 26]], [226, 134, 48], 1);
    c.line(32, 20, 32, 50, 2.2, PAL.brassBright, 1);
  } else if (season === "winter") {
    for (let i = 0; i < 3; i++) {
      const a = (Math.PI / 3) * i;
      c.line(32 - Math.cos(a) * 16, 32 - Math.sin(a) * 16, 32 + Math.cos(a) * 16, 32 + Math.sin(a) * 16, 2.8, PAL.frostBright, 1);
    }
    c.disc(32, 32, 5, PAL.ivory, 1);
  } else if (season === "spring") {
    c.polyFill([[32, 14], [44, 34], [32, 48], [20, 34]], [78, 198, 212], 1);
    c.ellipse(36, 36, 7, 4, PAL.vineBright, 1);
    c.ellipse(28, 32, 6, 3.5, PAL.vine, 1);
  } else {
    c.star(32, 32, 18, 11, 8, PAL.flame, 1);
    c.disc(32, 32, 10, PAL.flameBright, 1);
    c.disc(32, 32, 5, PAL.ivory, 1);
  }
  c.inkOutline(PAL.ink, 1);
  return c;
}

function drawCornerOrnament(corner) {
  const c = new Canvas(64, 64);
  const flipX = corner === "tr" || corner === "br";
  const flipY = corner === "bl" || corner === "br";
  const mapX = (x) => (flipX ? 63 - x : x);
  const mapY = (y) => (flipY ? 63 - y : y);
  const pts = [[4, 54], [4, 4], [54, 4], [48, 12], [12, 12], [12, 48]].map(([x, y]) => [mapX(x), mapY(y)]);
  c.polyFill(pts, PAL.brass, 1);
  c.polyOutline(pts, 1.8, PAL.ink, 1);
  c.disc(mapX(14), mapY(14), 5, PAL.brassBright, 1);
  c.disc(mapX(14), mapY(14), 2, PAL.brassDark, 1);
  c.line(mapX(18), mapY(18), mapX(30), mapY(30), 2.2, PAL.brassDark, 0.9);
  return c;
}

// --- 32x32 Crisp Badges & Icons ---

function drawBadge32(kind) {
  const c = new Canvas(32, 32);
  if (kind === "star_full") {
    c.star(16, 16, 13, 5.5, 5, PAL.brassBright, 1);
    c.star(16, 16, 7, 3, 5, PAL.ivory, 0.8);
  } else if (kind === "star_empty") {
    c.star(16, 16, 12, 5.2, 5, [54, 52, 62], 0.95);
    c.star(16, 16, 8, 3.5, 5, [28, 26, 34], 0.95);
  } else if (kind === "heart") {
    c.disc(11, 12, 6, PAL.crimson, 1);
    c.disc(21, 12, 6, PAL.crimson, 1);
    c.polyFill([[6, 14], [26, 14], [16, 27]], PAL.crimson, 1);
    c.disc(11, 11, 2.2, PAL.crimsonBright, 0.9);
  } else if (kind === "shield") {
    c.polyFill([[6, 6], [26, 6], [25, 18], [16, 27], [7, 18]], [132, 162, 198], 1);
    c.polyOutline([[6, 6], [26, 6], [25, 18], [16, 27], [7, 18]], 2.0, PAL.brass, 1);
    c.line(16, 8, 16, 24, 1.8, PAL.ivory, 0.7);
  } else if (kind === "ult") {
    c.disc(16, 16, 12, PAL.flameBright, 0.35, true);
    c.star(16, 16, 12, 4.5, 6, PAL.brassBright, 1);
    c.disc(16, 16, 4.5, PAL.ivory, 1);
  } else if (kind === "ap") {
    c.diamond(16, 16, 10, 13, [86, 214, 198], 1);
    c.diamond(16, 15, 5, 7, PAL.ivory, 0.9);
  } else if (kind === "burn") {
    c.polyFill([[16, 4], [24, 18], [20, 27], [12, 27], [8, 18]], PAL.flame, 1);
    c.polyFill([[16, 11], [20, 20], [16, 25], [12, 20]], PAL.flameBright, 1);
  } else if (kind === "frost") {
    c.diamond(16, 16, 9, 13, PAL.frost, 1);
    c.diamond(16, 16, 4, 7, PAL.frostBright, 1);
  } else if (kind === "freeze") {
    c.rect(5, 5, 22, 22, PAL.frostDeep, 0.95);
    c.rect(8, 8, 16, 16, PAL.frostBright, 0.92);
    c.line(6, 6, 26, 26, 2, PAL.ivory, 0.9);
    c.line(26, 6, 6, 26, 2, PAL.ivory, 0.9);
  } else if (kind === "poison") {
    c.polyFill([[16, 5], [24, 19], [20, 26], [12, 26], [8, 19]], PAL.vine, 1);
    c.disc(13, 18, 2.5, PAL.vineBright, 1);
  } else if (kind === "root") {
    c.line(7, 25, 25, 7, 3.5, PAL.vineDeep, 1);
    c.line(7, 7, 25, 25, 3.5, PAL.vine, 1);
    c.ring(16, 16, 9, 2.4, PAL.vineBright, 0.9);
  } else if (kind === "vuln") {
    c.ring(16, 16, 10, 2.8, PAL.crimson, 1);
    c.line(16, 3, 16, 29, 2.0, PAL.crimsonBright, 1);
    c.line(3, 16, 29, 16, 2.0, PAL.crimsonBright, 1);
  } else if (kind === "phoenix") {
    c.polyFill([[4, 14], [16, 18], [28, 14], [22, 24], [16, 20], [10, 24]], PAL.flame, 1);
    c.diamond(16, 13, 4, 6, PAL.flameBright, 1);
  } else if (kind === "stun") {
    c.star(10, 14, 5, 2, 4, PAL.flameBright, 1);
    c.star(22, 12, 5, 2, 4, PAL.brassBright, 1);
    c.star(16, 22, 4.5, 1.8, 4, PAL.ivory, 1);
  } else if (kind === "blind") {
    c.ellipse(16, 16, 11, 6.5, PAL.ash, 1);
    c.disc(16, 16, 4, PAL.ink, 1);
    c.line(6, 26, 26, 6, 3.0, PAL.crimson, 1);
  } else if (kind === "highground") {
    c.polyFill([[6, 24], [16, 9], [26, 24]], PAL.brass, 1);
    c.polyFill([[10, 24], [16, 14], [22, 24]], PAL.brassBright, 1);
  } else if (kind === "node_skirmish") {
    c.line(7, 25, 25, 7, 3.2, PAL.ivory, 1);
    c.line(25, 25, 7, 7, 3.2, PAL.ash, 1);
    c.line(6, 19, 13, 26, 2.8, PAL.brass, 1);
    c.line(26, 19, 19, 26, 2.8, PAL.brass, 1);
  } else if (kind === "node_elite") {
    c.disc(16, 16, 10, PAL.crimson, 1);
    c.polyFill([[7, 12], [5, 4], [13, 10]], PAL.brassBright, 1);
    c.polyFill([[25, 12], [27, 4], [19, 10]], PAL.brassBright, 1);
    c.disc(12, 16, 2.2, PAL.ivory, 1);
    c.disc(20, 16, 2.2, PAL.ivory, 1);
  } else if (kind === "node_campfire") {
    c.line(7, 24, 25, 21, 3.2, [110, 68, 38], 1);
    c.line(7, 21, 25, 24, 3.2, [84, 50, 28], 1);
    c.polyFill([[16, 6], [23, 19], [16, 23], [9, 19]], PAL.flame, 1);
    c.diamond(16, 17, 3, 5, PAL.flameBright, 1);
  } else if (kind === "node_event") {
    c.ring(16, 16, 11, 2.4, PAL.brassBright, 1);
    c.star(16, 16, 7, 2.8, 4, PAL.frostBright, 1);
  } else if (kind === "node_relic") {
    c.rect(6, 12, 20, 14, PAL.brassDark, 1);
    c.rect(6, 9, 20, 6, PAL.brass, 1);
    c.rect(14, 13, 4, 6, PAL.brassBright, 1);
  } else if (kind === "node_boss") {
    c.polyFill([[6, 24], [6, 10], [12, 15], [16, 6], [20, 15], [26, 10], [26, 24]], PAL.rift, 1);
    c.diamond(16, 18, 4, 4, PAL.crimsonBright, 1);
  } else if (kind === "dir_n") {
    c.polyFill([[16, 5], [26, 17], [20, 17], [20, 27], [12, 27], [12, 17], [6, 17]], PAL.brassBright, 1);
  } else if (kind === "dir_s") {
    c.polyFill([[16, 27], [26, 15], [20, 15], [20, 5], [12, 5], [12, 15], [6, 15]], PAL.brassBright, 1);
  } else if (kind === "dir_e") {
    c.polyFill([[27, 16], [15, 6], [15, 12], [5, 12], [5, 20], [15, 20], [15, 26]], PAL.brassBright, 1);
  } else if (kind === "dir_w") {
    c.polyFill([[5, 16], [17, 6], [17, 12], [27, 12], [27, 20], [17, 20], [17, 26]], PAL.brassBright, 1);
  } else if (kind === "attack_range") {
    c.rectOutline(2, 2, 28, 28, 2.2, PAL.crimsonBright, 0.9);
    c.ring(16, 16, 8, 2.0, PAL.crimson, 0.85);
    return c;
  } else if (kind === "card_attack") {
    c.line(8, 24, 24, 8, 3.8, PAL.crimsonBright, 1);
    c.line(8, 17, 15, 24, 2.8, PAL.brass, 1);
  } else if (kind === "card_skill") {
    c.diamond(16, 16, 10, 10, PAL.frost, 1);
    c.diamond(16, 16, 5, 5, PAL.ivory, 1);
  } else if (kind === "card_tactic") {
    c.ring(16, 16, 10, 2.4, PAL.vineBright, 1);
    c.diamond(16, 16, 4, 9, PAL.brassBright, 1);
  } else if (kind === "card_ult") {
    c.star(16, 16, 12, 5, 5, PAL.brassBright, 1);
  } else if (kind === "ui_parchment_tile") {
    const rng = makeRng(808);
    for (let y = 0; y < 32; y++) {
      for (let x = 0; x < 32; x++) {
        const n = (rng() - 0.5) * 10;
        c.px(x, y, [clampByte(28 + n), clampByte(32 + n), clampByte(46 + n)], 1);
      }
    }
    return c;
  }
  c.inkOutline(PAL.ink, 1);
  return c;
}

// --- 5 Craftable DST Inventory Icons (64x64) ---

function drawInventoryRuneIcon(kind) {
  const c = new Canvas(64, 64);
  if (kind === "sr_campfire_astrolabe") {
    // Handheld gilded brass Campfire Astrolabe with glowing 碎界樹 core!
    c.disc(32, 34, 25, PAL.brassBright, 0.22, true);
    c.ring(32, 10, 6, 3.0, PAL.brass, 1);
    c.disc(32, 36, 21, [24, 28, 44], 1);
    c.ring(32, 36, 21, 3.8, PAL.brass, 1);
    c.ring(32, 36, 14, 1.8, PAL.brassBright, 0.9);
    // Crossbars & glowing core.
    c.line(15, 36, 49, 36, 1.8, PAL.brassDark, 0.9);
    c.line(32, 19, 32, 53, 1.8, PAL.brassDark, 0.9);
    c.disc(23, 29, 3.5, PAL.frost, 1);
    c.disc(41, 29, 3.5, PAL.vine, 1);
    c.disc(23, 43, 3.5, PAL.flame, 1);
    c.disc(41, 43, 3.5, PAL.rift, 1);
    c.diamond(32, 36, 6, 8, PAL.flameBright, 1);
    c.diamond(32, 36, 3, 4, PAL.ivory, 1);
    c.inkOutline(PAL.ink, 2);
    return c;
  }

  const meta = {
    sr_flame_rune: [PAL.flame, PAL.flameBright, PAL.flameDeep, "flame"],
    sr_frost_rune: [PAL.frost, PAL.frostBright, PAL.frostDeep, "frost"],
    sr_vine_rune: [PAL.vine, PAL.vineBright, PAL.vineDeep, "vine"],
    sr_rift_rune: [PAL.rift, PAL.riftBright, PAL.riftDeep, "rift"],
  }[kind];

  // Amulet chain loop at top + carved octagonal elemental rune gem.
  c.ring(32, 14, 9, 2.8, PAL.brassDark, 1);
  c.disc(32, 38, 22, meta[0], 0.25, true);
  const oct = [];
  for (let i = 0; i < 8; i++) {
    const a = (Math.PI / 4) * i + Math.PI / 8;
    oct.push([32 + Math.cos(a) * 19, 38 + Math.sin(a) * 19]);
  }
  c.polyFill(oct, [32, 28, 40], 1);
  c.polyOutline(oct, 3.6, PAL.brass, 1);
  c.diamond(32, 38, 11, 13, meta[2], 1);
  c.diamond(32, 38, 8, 10, meta[0], 1);
  c.diamond(32, 36, 4, 5, meta[1], 1);
  c.inkOutline(PAL.ink, 2);
  return c;
}

// ---------------------------------------------------------------------------
// 5. Atlas & Cover Builders
// ---------------------------------------------------------------------------

export function buildAstralUIAtlas() {
  const W = 512;
  const H = 512;
  const atlas = new Canvas(W, H);
  const elements = [];

  // 2px transparent gutter on every side (4px between adjacent sprites) prevents OpenGL bilinear bleed.
  const place64 = (col, row, name, sprite) => {
    const x = col * 64 + 2;
    const y = row * 64 + 2;
    atlas.blitScaled(sprite, x, y, 60, 60);
    elements.push({ name, x, y, w: 60, h: 60 });
  };

  const place32 = (col, row32, name, sprite) => {
    const x = col * 32 + 2;
    const y = 384 + row32 * 32 + 2;
    atlas.blitScaled(sprite, x, y, 28, 28);
    elements.push({ name, x, y, w: 28, h: 28 });
  };

  // Row 0: 8 Terrain Tiles
  place64(0, 0, "tile_grass.tex", drawTileGrass());
  place64(1, 0, "tile_stone.tex", drawTileStone());
  place64(2, 0, "tile_chasm.tex", drawTileChasm());
  place64(3, 0, "tile_wall.tex", drawTileWall());
  place64(4, 0, "tile_vine.tex", drawTileVine());
  place64(5, 0, "tile_flame.tex", drawTileFlame());
  place64(6, 0, "tile_frost.tex", drawTileFrost());
  place64(7, 0, "tile_steam.tex", drawTileSteam());

  // Row 1: 2 More Terrain Tiles + 5 SR Heroes + Select Frame
  place64(0, 1, "tile_rift.tex", drawTileRift());
  place64(1, 1, "tile_world_tree.tex", drawTileWorldTree());
  place64(2, 1, "hero_hakuto.tex", drawHeroHakuto());
  place64(3, 1, "hero_sekien.tex", drawHeroSekien());
  place64(4, 1, "hero_shadow.tex", drawHeroShadow());
  place64(5, 1, "hero_aoiro.tex", drawHeroAoiro());
  place64(6, 1, "hero_kaijin.tex", drawHeroKaijin());
  place64(7, 1, "tile_select_frame.tex", drawSelectFrame());

  // Row 2: 6 Enemies + Shadow Colossus Boss + Campfire Sanctum Emblem
  place64(0, 2, "enemy_shade.tex", drawEnemyShade());
  place64(1, 2, "enemy_frostling.tex", drawEnemyFrostling());
  place64(2, 2, "enemy_briar_husk.tex", drawEnemyBriarHusk());
  place64(3, 2, "enemy_ember_warden.tex", drawEnemyEmberWarden());
  place64(4, 2, "enemy_hound_wraith.tex", drawEnemyHoundWraith());
  place64(5, 2, "enemy_clockwork_rook.tex", drawEnemyClockworkRook());
  place64(6, 2, "boss_shadow_colossus.tex", drawBossShadowColossus());
  place64(7, 2, "emblem_campfire_sanctum.tex", drawEmblemCampfireSanctum());

  // Row 3: 8 Relics
  const row3Relics = [
    "ember_lens", "cryo_prism", "mason_seal", "thorn_heart",
    "rift_magnet", "campfire_aura", "moon_dial", "phoenix_feather",
  ];
  row3Relics.forEach((id, i) => place64(i, 3, `relic_${id}.tex`, drawRelic(id)));

  // Row 4: 2 More Relics + 5 Runes + Move Range Overlay
  place64(0, 4, "relic_shadow_censer.tex", drawRelic("shadow_censer"));
  place64(1, 4, "relic_world_seed.tex", drawRelic("world_seed"));
  place64(2, 4, "rune_flame.tex", drawRuneTablet("flame"));
  place64(3, 4, "rune_frost.tex", drawRuneTablet("frost"));
  place64(4, 4, "rune_wall.tex", drawRuneTablet("wall"));
  place64(5, 4, "rune_vine.tex", drawRuneTablet("vine"));
  place64(6, 4, "rune_rift.tex", drawRuneTablet("rift"));
  place64(7, 4, "tile_move_range.tex", drawMoveRangeTile());

  // Row 5: 4 Seasons + 4 Gothic Corner Ornaments
  place64(0, 5, "season_autumn.tex", drawSeasonEmblem("autumn"));
  place64(1, 5, "season_winter.tex", drawSeasonEmblem("winter"));
  place64(2, 5, "season_spring.tex", drawSeasonEmblem("spring"));
  place64(3, 5, "season_summer.tex", drawSeasonEmblem("summer"));
  place64(4, 5, "ornament_tl.tex", drawCornerOrnament("tl"));
  place64(5, 5, "ornament_tr.tex", drawCornerOrnament("tr"));
  place64(6, 5, "ornament_bl.tex", drawCornerOrnament("bl"));
  place64(7, 5, "ornament_br.tex", drawCornerOrnament("br"));

  // Row 6 (32x32): 16 Status & Core Badges
  const badgesRow0 = [
    ["badge_star_full.tex", "star_full"],
    ["badge_star_empty.tex", "star_empty"],
    ["badge_heart.tex", "heart"],
    ["badge_shield.tex", "shield"],
    ["badge_ult.tex", "ult"],
    ["badge_ap.tex", "ap"],
    ["badge_burn.tex", "burn"],
    ["badge_frost.tex", "frost"],
    ["badge_freeze.tex", "freeze"],
    ["badge_poison.tex", "poison"],
    ["badge_root.tex", "root"],
    ["badge_vuln.tex", "vuln"],
    ["badge_phoenix.tex", "phoenix"],
    ["badge_stun.tex", "stun"],
    ["badge_blind.tex", "blind"],
    ["badge_highground.tex", "highground"],
  ];
  badgesRow0.forEach(([name, kind], i) => place32(i, 0, name, drawBadge32(kind)));

  // Row 7 (32x32): 16 Constellation Nodes, Direction Arrows, Card Types, Parchment Tile
  const badgesRow1 = [
    ["node_skirmish.tex", "node_skirmish"],
    ["node_elite.tex", "node_elite"],
    ["node_campfire.tex", "node_campfire"],
    ["node_event.tex", "node_event"],
    ["node_relic.tex", "node_relic"],
    ["node_boss.tex", "node_boss"],
    ["dir_n.tex", "dir_n"],
    ["dir_s.tex", "dir_s"],
    ["dir_e.tex", "dir_e"],
    ["dir_w.tex", "dir_w"],
    ["tile_attack_range.tex", "attack_range"],
    ["card_attack.tex", "card_attack"],
    ["card_skill.tex", "card_skill"],
    ["card_tactic.tex", "card_tactic"],
    ["card_ult.tex", "card_ult"],
    ["ui_parchment_tile.tex", "ui_parchment_tile"],
  ];
  badgesRow1.forEach(([name, kind], i) => place32(i, 1, name, drawBadge32(kind)));

  return {
    width: W,
    height: H,
    rgba: atlas.buf,
    tex: encodeKTEX(W, H, atlas.buf, { premultiply: true }),
    xml: buildAtlasXML("sr_astral_ui.tex", W, H, elements, { halfTexelInset: true }),
    elements,
  };
}

export function buildInventoryRunesAtlas() {
  const W = 256;
  const H = 128;
  const atlas = new Canvas(W, H);
  const elements = [];

  const items = [
    [0, 0, "sr_flame_rune.tex", "sr_flame_rune"],
    [64, 0, "sr_frost_rune.tex", "sr_frost_rune"],
    [128, 0, "sr_vine_rune.tex", "sr_vine_rune"],
    [192, 0, "sr_rift_rune.tex", "sr_rift_rune"],
    [0, 64, "sr_campfire_astrolabe.tex", "sr_campfire_astrolabe"],
  ];
  for (const [cx, cy, name, kind] of items) {
    const x = cx + 2;
    const y = cy + 2;
    atlas.blitScaled(drawInventoryRuneIcon(kind), x, y, 60, 60);
    elements.push({ name, x, y, w: 60, h: 60 });
  }

  return {
    width: W,
    height: H,
    rgba: atlas.buf,
    tex: encodeKTEX(W, H, atlas.buf, { premultiply: true }),
    xml: buildAtlasXML("sr_runes.tex", W, H, elements, { halfTexelInset: true }),
    elements,
  };
}

export function buildModIcon() {
  const W = 128;
  const H = 128;
  const c = new Canvas(W, H);
  const cx = 64;
  const cy = 64;

  // Deep Gothic celestial slate backdrop with warm radial hearth glow.
  for (let y = 0; y < H; y++) {
    for (let x = 0; x < W; x++) {
      const d = Math.hypot(x - cx, y - cy) / 76;
      const g = Math.max(0, 1 - d);
      c.px(x, y, [clampByte(18 + g * 24), clampByte(22 + g * 24), clampByte(40 + g * 34)], 1);
    }
  }
  c.disc(cx - 22, cy - 12, 42, PAL.frost, 0.24, true);
  c.disc(cx + 22, cy + 12, 42, PAL.flame, 0.26, true);

  // Brass astrolabe rings & hexagonal rune frame.
  c.ring(cx, cy, 54, 4.0, PAL.brass, 0.98);
  c.ring(cx, cy, 45, 1.8, PAL.brassBright, 0.78);
  c.ring(cx, cy, 28, 1.5, PAL.brassDark, 0.72);
  const hex = [];
  for (let i = 0; i < 6; i++) {
    const a = (Math.PI / 3) * i - Math.PI / 2;
    hex.push([cx + Math.cos(a) * 43, cy + Math.sin(a) * 43]);
  }
  c.polyOutline(hex, 2.4, PAL.brass, 0.92);

  // Opposing Frost / Flame crystals + transparent golden 碎界樹 (Shattered Realms Tree) crest.
  c.polyFill([[64, 24], [38, 64], [64, 102]], PAL.frostDeep, 0.85);
  c.polyFill([[64, 28], [44, 64], [64, 96]], PAL.frost, 0.85);
  c.polyFill([[64, 24], [90, 64], [64, 102]], PAL.flameDeep, 0.85);
  c.polyFill([[64, 28], [84, 64], [64, 96]], PAL.flame, 0.85);
  c.line(64, 24, 64, 102, 2.0, PAL.brassBright, 0.9);
  // Central dark medallion backing so the golden tree pops with crisp contrast.
  c.disc(cx, cy, 24, [18, 22, 36], 0.92);
  c.ring(cx, cy, 24, 2.4, PAL.brass, 0.98);
  // Golden-ivory 碎界樹 trunk, roots & radiant canopy.
  c.line(cx, cy + 16, cx, cy - 4, 4.2, PAL.brassDark, 1);
  c.line(cx, cy + 16, cx, cy - 4, 2.4, PAL.brassBright, 1);
  c.line(cx, cy + 14, cx - 12, cy + 19, 2.2, PAL.brass, 0.95);
  c.line(cx, cy + 14, cx + 12, cy + 19, 2.2, PAL.brass, 0.95);
  c.line(cx, cy - 2, cx - 11, cy - 11, 2.2, PAL.brassBright, 0.95);
  c.line(cx, cy - 2, cx + 11, cy - 11, 2.2, PAL.brassBright, 0.95);
  c.disc(cx, cy - 10, 8, PAL.brassBright, 0.85, false);
  c.disc(cx - 10, cy - 7, 5.5, PAL.ivory, 0.88, false);
  c.disc(cx + 10, cy - 7, 5.5, PAL.ivory, 0.88, false);
  c.star(cx, cy - 11, 6.5, 2.6, 4, PAL.ivory, 1);

  // Cardinal brass ticks & corner bolts.
  for (let i = 0; i < 4; i++) {
    const a = (Math.PI / 2) * i;
    c.line(cx + Math.cos(a) * 45, cy + Math.sin(a) * 45, cx + Math.cos(a) * 59, cy + Math.sin(a) * 59, 2.6, PAL.brassBright, 0.98);
  }
  c.rectOutline(2, 2, 124, 124, 3, PAL.ink, 1);
  c.rectOutline(5, 5, 118, 118, 1.5, PAL.brassDark, 0.85);

  const elements = [{ name: "modicon.tex", x: 0, y: 0, w: W, h: H }];
  return {
    width: W,
    height: H,
    rgba: c.buf,
    png: encodePNG(W, H, c.buf),
    tex: encodeKTEX(W, H, c.buf, { premultiply: true }),
    xml: buildAtlasXML("modicon.tex", W, H, elements),
  };
}

export function buildPreviewCover() {
  const W = 512;
  const H = 512;
  const c = new Canvas(W, H);
  const cx = 256;
  const astY = 216;
  const rng = makeRng(20261231);

  // Starry Constant night sky melting into warm campfire horizon.
  for (let y = 0; y < H; y++) {
    const t = y / (H - 1);
    const horizon = Math.pow(Math.max(0, (t - 0.52) / 0.48), 1.8);
    for (let x = 0; x < W; x++) {
      const dx = (x - cx) / 250;
      const heat = horizon * Math.exp(-dx * dx * 2.1);
      c.px(x, y, [
        clampByte(14 + t * 18 + heat * 148),
        clampByte(18 + t * 20 + heat * 72),
        clampByte(38 + (1 - t) * 20 + heat * 16),
      ], 1);
    }
  }

  for (let i = 0; i < 120; i++) {
    c.disc(rng() * W, rng() * 310, rng() > 0.85 ? 2.0 : 1.1, PAL.ivory, 0.35 + rng() * 0.55, false);
  }

  // Gilded Celestial Astrolabe frame.
  c.disc(cx, astY, 178, PAL.frost, 0.12, true);
  c.ring(cx, astY, 166, 6.0, PAL.brass, 0.95);
  c.ring(cx, astY, 146, 2.5, PAL.brassBright, 0.78);
  c.ring(cx, astY, 118, 1.8, PAL.brassDark, 0.55);

  // Miniature 3x3 mosaic of real terrain tiles + Boss & Heroes inside the Astrolabe!
  const miniTiles = [
    drawTileFrost(), drawTileWorldTree(), drawTileFlame(),
    drawTileStone(), drawTileRift(), drawTileVine(),
    drawTileGrass(), drawTileStone(), drawTileSteam(),
  ];
  const cell = 46;
  const gx0 = Math.floor(cx - (cell * 3) / 2);
  const gy0 = Math.floor(astY - (cell * 3) / 2);
  for (let r = 0; r < 3; r++) {
    for (let col = 0; col < 3; col++) {
      c.blitScaled(miniTiles[r * 3 + col], gx0 + col * cell, gy0 + r * cell, cell, cell);
    }
  }
  c.rectOutline(gx0 - 3, gy0 - 3, cell * 3 + 6, cell * 3 + 6, 3, PAL.brass, 0.95);

  // Five SR Heroes orbiting the Astrolabe!
  const heroes = [
    [drawHeroHakuto(), -Math.PI * 0.82],
    [drawHeroSekien(), -Math.PI * 0.18],
    [drawHeroShadow(), Math.PI * 0.85],
    [drawHeroAoiro(), Math.PI * 0.15],
    [drawHeroKaijin(), -Math.PI * 0.5],
  ];
  for (const [spr, ang] of heroes) {
    const hx = Math.round(cx + Math.cos(ang) * 164 - 28);
    const hy = Math.round(astY + Math.sin(ang) * 164 - 28);
    c.disc(hx + 28, hy + 28, 30, [20, 22, 34], 0.9);
    c.ring(hx + 28, hy + 28, 30, 2.4, PAL.brass, 0.95);
    c.blitScaled(spr, hx, hy, 56, 56);
  }
  // Shadow Colossus looming at center of miniature board.
  c.blitScaled(drawBossShadowColossus(), Math.round(cx - 32), Math.round(astY - 34), 64, 64);

  // Silhouetted Constant pines & hill horizon.
  for (let y = 408; y < H; y++) {
    for (let x = 0; x < W; x++) {
      const hill = 420 + Math.sin(x * 0.015) * 12;
      if (y >= hill) c.px(x, y, [14, 13, 22], 1);
    }
  }
  for (const px of [44, 96, 412, 464]) {
    c.polyFill([[px, 340], [px - 24, 424], [px + 24, 424]], [12, 11, 20], 1);
    c.polyFill([[px, 366], [px - 28, 428], [px + 28, 428]], [14, 13, 22], 1);
  }

  // Warm Campfire Sanctum at bottom center.
  c.disc(cx, 428, 132, PAL.flame, 0.34, true);
  c.blitScaled(drawEmblemCampfireSanctum(), cx - 44, 376, 88, 88);

  // Ornate Gothic corners.
  c.blitScaled(drawCornerOrnament("tl"), 10, 10, 48, 48);
  c.blitScaled(drawCornerOrnament("tr"), W - 58, 10, 48, 48);
  c.blitScaled(drawCornerOrnament("bl"), 10, H - 58, 48, 48);
  c.blitScaled(drawCornerOrnament("br"), W - 58, H - 58, 48, 48);
  c.rectOutline(4, 4, W - 8, H - 8, 3, PAL.brassDark, 0.9);

  return encodePNG(W, H, c.buf);
}

// ---------------------------------------------------------------------------
// 6. Write All Compiled DST Assets Deterministically
// ---------------------------------------------------------------------------

export function generateAllAssets(rootDir = ROOT) {
  const astralUI = buildAstralUIAtlas();
  const invRunes = buildInventoryRunesAtlas();
  const modIcon = buildModIcon();
  const previewPng = buildPreviewCover();

  fs.mkdirSync(path.join(rootDir, "images", "inventoryimages"), { recursive: true });

  fs.writeFileSync(path.join(rootDir, "modicon.tex"), modIcon.tex);
  fs.writeFileSync(path.join(rootDir, "modicon.xml"), modIcon.xml, "utf8");

  fs.writeFileSync(path.join(rootDir, "images", "sr_astral_ui.tex"), astralUI.tex);
  fs.writeFileSync(path.join(rootDir, "images", "sr_astral_ui.xml"), astralUI.xml, "utf8");

  fs.writeFileSync(path.join(rootDir, "images", "inventoryimages", "sr_runes.tex"), invRunes.tex);
  fs.writeFileSync(path.join(rootDir, "images", "inventoryimages", "sr_runes.xml"), invRunes.xml, "utf8");

  return {
    modIcon,
    astralUI,
    invRunes,
    previewPng,
  };
}

if (process.argv[1] && path.resolve(process.argv[1]) === __filename) {
  const res = generateAllAssets(ROOT);
  console.log(
    `Generated KTEX v1 assets: modicon.tex (${res.modIcon.tex.length}B), `
    + `images/sr_astral_ui.tex (${res.astralUI.tex.length}B, ${res.astralUI.elements.length} sprites), `
    + `images/inventoryimages/sr_runes.tex (${res.invRunes.tex.length}B, ${res.invRunes.elements.length} icons)`
  );
}
