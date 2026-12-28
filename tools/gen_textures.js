// Procedural PBR texture generator for IRONCLAD // MARK VII.
// Run: $FREEBUFF_BUN tools/gen_textures.js
// Produces seamless 512x512 PNG sets under assets/textures/:
//   <name>_albedo.png  - base color detail (mean ~0.80 so it multiplies neatly with tints)
//   <name>_normal.png  - tangent/object-space normal map (OpenGL convention, +Y up)
//   <name>_orm.png     - packed PBR: R = ambient occlusion, G = roughness, B = metallic
import { deflateSync } from "zlib";
import { writeFileSync, mkdirSync } from "fs";

const SIZE = 512;
const OUT = new URL("../assets/textures/", import.meta.url).pathname;
mkdirSync(OUT, { recursive: true });

const TAU = Math.PI * 2;
const clamp = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v));
const lerp = (a, b, t) => a + (b - a) * t;
const smooth = (a, b, x) => {
  const t = clamp((x - a) / (b - a));
  return t * t * (3 - 2 * t);
};
const fract = (x) => x - Math.floor(x);
const mod = (x, m) => ((x % m) + m) % m;

// ---------------------------------------------------------------- deterministic hash + tileable noise
function hash2(ix, iy, seed) {
  let n = Math.imul(ix | 0, 374761393) ^ Math.imul(iy | 0, 668265263) ^ Math.imul(seed | 0, 144665);
  n = Math.imul(n ^ (n >>> 13), 1274126177);
  n = n ^ (n >>> 16);
  return (n >>> 0) / 4294967296;
}

function vnoise(x, y, px, py, seed) {
  const x0 = Math.floor(x), y0 = Math.floor(y);
  const fx = x - x0, fy = y - y0;
  const sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
  const wx0 = mod(x0, px), wx1 = mod(x0 + 1, px);
  const wy0 = mod(y0, py), wy1 = mod(y0 + 1, py);
  const a = hash2(wx0, wy0, seed), b = hash2(wx1, wy0, seed);
  const c = hash2(wx0, wy1, seed), d = hash2(wx1, wy1, seed);
  return lerp(lerp(a, b, sx), lerp(c, d, sx), sy);
}

// Tileable fractal noise over u,v in 0..1.
function fbm(u, v, freq, octaves, seed, stretchX = 1, stretchY = 1) {
  let sum = 0, norm = 0, amp = 0.5;
  let fx = Math.max(1, Math.round(freq * stretchX));
  let fy = Math.max(1, Math.round(freq * stretchY));
  for (let o = 0; o < octaves; o++) {
    sum += amp * vnoise(u * fx, v * fy, fx, fy, seed + o * 131);
    norm += amp;
    amp *= 0.5;
    fx *= 2;
    fy *= 2;
  }
  return sum / norm;
}

// Thin line mask: 1 on the seam, 0 away from it.
function seamMask(t, halfWidth) {
  const d = Math.min(t, 1 - t);
  return 1 - smooth(0, halfWidth, d);
}

// ---------------------------------------------------------------- PNG encoding (RGB8)
const crcTable = (() => {
  const t = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    t[n] = c >>> 0;
  }
  return t;
})();

function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) c = crcTable[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function chunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length, 0);
  const body = Buffer.concat([Buffer.from(type, "ascii"), data]);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(body), 0);
  return Buffer.concat([len, body, crc]);
}

function writePng(name, rgb) {
  const w = SIZE, h = SIZE;
  const stride = w * 3 + 1;
  const raw = Buffer.alloc(stride * h);
  for (let y = 0; y < h; y++) {
    raw[y * stride] = 0;
    rgb.copy(raw, y * stride + 1, y * w * 3, (y + 1) * w * 3);
  }
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0);
  ihdr.writeUInt32BE(h, 4);
  ihdr[8] = 8; // bit depth
  ihdr[9] = 2; // RGB
  ihdr[10] = 0; ihdr[11] = 0; ihdr[12] = 0;
  const png = Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    chunk("IHDR", ihdr),
    chunk("IDAT", deflateSync(raw, { level: 9 })),
    chunk("IEND", Buffer.alloc(0)),
  ]);
  writeFileSync(OUT + name, png);
  return png.length;
}

function toByte(v) {
  return Math.round(clamp(v, 0, 1) * 255);
}

// Renders a full texture set from a per-pixel callback returning:
// { h, r, g, b, rough, metal, ao }  (h = height in 0..1 for normal generation)
function buildSet(name, normalStrength, shade) {
  const n = SIZE * SIZE;
  const H = new Float32Array(n);
  const A = new Float32Array(n * 3);
  const O = new Float32Array(n * 3);
  for (let y = 0; y < SIZE; y++) {
    const v = y / SIZE;
    for (let x = 0; x < SIZE; x++) {
      const u = x / SIZE;
      const i = y * SIZE + x;
      const s = shade(u, v, x, y, i);
      H[i] = s.h;
      A[i * 3] = s.r; A[i * 3 + 1] = s.g; A[i * 3 + 2] = s.b;
      O[i * 3] = s.ao; O[i * 3 + 1] = s.rough; O[i * 3 + 2] = s.metal;
    }
  }

  // Normalize albedo brightness to a mean of ~0.80 so tints stay predictable.
  let sum = 0;
  for (let i = 0; i < A.length; i++) sum += A[i];
  const gain = 0.80 / (sum / A.length || 1);

  const albedo = Buffer.alloc(n * 3);
  const orm = Buffer.alloc(n * 3);
  for (let i = 0; i < n; i++) {
    albedo[i * 3] = toByte(A[i * 3] * gain);
    albedo[i * 3 + 1] = toByte(A[i * 3 + 1] * gain);
    albedo[i * 3 + 2] = toByte(A[i * 3 + 2] * gain);
    orm[i * 3] = toByte(O[i * 3]);
    orm[i * 3 + 1] = toByte(O[i * 3 + 1]);
    orm[i * 3 + 2] = toByte(O[i * 3 + 2]);
  }

  // Normal map from height (wrapped finite differences, OpenGL +Y up).
  const normal = Buffer.alloc(n * 3);
  for (let y = 0; y < SIZE; y++) {
    const yu = mod(y - 1, SIZE), yd = mod(y + 1, SIZE);
    for (let x = 0; x < SIZE; x++) {
      const xl = mod(x - 1, SIZE), xr = mod(x + 1, SIZE);
      const dx = (H[y * SIZE + xr] - H[y * SIZE + xl]) * normalStrength;
      const dy = (H[yd * SIZE + x] - H[yu * SIZE + x]) * normalStrength;
      // Image y runs downward, tangent space +Y runs up -> ny = +dH/dy_image.
      let nx = -dx, ny = dy, nz = 1.0;
      const len = Math.hypot(nx, ny, nz);
      nx /= len; ny /= len; nz /= len;
      const i = (y * SIZE + x) * 3;
      normal[i] = Math.round((nx * 0.5 + 0.5) * 255);
      normal[i + 1] = Math.round((ny * 0.5 + 0.5) * 255);
      normal[i + 2] = Math.round((nz * 0.5 + 0.5) * 255);
    }
  }

  const sa = writePng(`${name}_albedo.png`, albedo);
  const sn = writePng(`${name}_normal.png`, normal);
  const so = writePng(`${name}_orm.png`, orm);
  console.log(`${name.padEnd(14)} albedo ${String(Math.round(sa / 1024)).padStart(4)} KB   normal ${String(Math.round(sn / 1024)).padStart(4)} KB   orm ${String(Math.round(so / 1024)).padStart(4)} KB`);
}

// ================================================================ 1. asphalt (streets, parking decks)
buildSet("asphalt", 2.6, (u, v) => {
  const patch = fbm(u, v, 3, 4, 101);
  const med = fbm(u, v, 14, 3, 211);
  const fine = fbm(u, v, 48, 2, 307);
  const grain = hash2(Math.floor(u * SIZE), Math.floor(v * SIZE), 413);
  const speck = grain > 0.88 ? 1 : grain < 0.14 ? -1 : 0;
  // Two crossing tar seams with a slight wobble.
  const cu = Math.abs(fract(u + 0.035 * Math.sin(v * TAU * 2.0) + 0.015 * Math.sin(v * TAU * 5.0)) - 0.5);
  const cv = Math.abs(fract(v + 0.03 * Math.sin(u * TAU * 2.0 + 1.3) + 0.012 * Math.sin(u * TAU * 4.0)) - 0.5);
  const crack = Math.max(1 - smooth(0.0, 0.014, cu), 1 - smooth(0.0, 0.012, cv));
  // Faint patch rectangle seams.
  const pj = Math.max(seamMask(fract(u * 2 + 0.25), 0.008), seamMask(fract(v * 2 + 0.1), 0.008)) * 0.35;
  const seam = clamp(crack + pj);
  const tone = 0.80 + 0.11 * (patch - 0.5) + 0.09 * (med - 0.5) + 0.05 * (fine - 0.5) + speck * 0.045;
  const a = lerp(tone, 0.44 + 0.06 * (fine - 0.5), seam);
  const h = 0.5 + 0.20 * (med - 0.5) + 0.16 * (fine - 0.5) + 0.10 * speck - 0.42 * seam;
  const rough = clamp(0.84 + 0.12 * (patch - 0.5) + 0.05 * (med - 0.5) - 0.30 * crack + speck * 0.03, 0.48, 0.97);
  const ao = clamp(1 - 0.45 * seam - 0.08 * smooth(0.52, 0.75, 1 - fine));
  return { h, r: a, g: a, b: a * 0.985, rough, metal: 0.0, ao };
});

// ================================================================ 2. concrete (facades, plinths, roofs)
buildSet("concrete", 3.0, (u, v) => {
  const blotch = fbm(u, v, 3, 4, 521);
  const med = fbm(u, v, 12, 3, 617);
  const fine = fbm(u, v, 44, 2, 733);
  const streaks = fbm(u, v, 6, 3, 811, 2.2, 0.35);
  // Formwork panel joints at halves (tile = 2x2 panels).
  const su = seamMask(fract(u * 2), 0.016);
  const sv = seamMask(fract(v * 2), 0.016);
  const seam = Math.max(su, sv);
  // Form-tie holes at each panel centre-ish grid.
  let holes = 0;
  for (const cx of [0.25, 0.75]) {
    for (const cy of [0.25, 0.75]) {
      const dx = fract(u - cx + 0.5) - 0.5, dy = fract(v - cy + 0.5) - 0.5;
      const d = Math.hypot(dx, dy);
      holes = Math.max(holes, 1 - smooth(0.007, 0.013, d));
    }
  }
  // Air pores (tiny dark pits).
  const poreField = hash2(Math.floor(u * 190), Math.floor(v * 190), 907);
  const pore = smooth(0.885, 0.96, poreField) * smooth(0.35, 0.62, fine) * (1 - seam);
  // Subtle horizontal pour lines inside panels.
  const lift = seamMask(fract(v * 8), 0.006) * 0.22;
  const groove = clamp(seam + lift * 0.5);
  const tone = 0.82 + 0.10 * (blotch - 0.5) + 0.05 * (med - 0.5) + 0.03 * (fine - 0.5) - 0.08 * (streaks - 0.5);
  let a = lerp(tone, 0.56 + 0.06 * (med - 0.5), groove);
  a = lerp(a, 0.48, holes * 0.8);
  a = lerp(a, a * 0.72, pore);
  const h = 0.55 + 0.12 * (med - 0.5) + 0.08 * (fine - 0.5) - 0.14 * (blotch - 0.5) - 0.48 * groove - 0.34 * holes - 0.12 * pore;
  const rough = clamp(0.78 + 0.10 * (blotch - 0.5) + 0.06 * (med - 0.5) + 0.10 * groove + 0.06 * pore, 0.55, 0.96);
  const ao = clamp(1 - 0.42 * groove - 0.4 * holes - 0.25 * pore);
  return { h, r: a, g: a * 0.99, b: a * 0.97, rough, metal: 0.0, ao };
});

// ================================================================ 3. brick (brownstone / masonry towers)
buildSet("brick", 3.4, (u, v) => {
  const rows = 14, cols = 5;
  const rowF = v * rows;
  const row = Math.floor(rowF);
  const fy = rowF - row;
  const off = (row % 2) * 0.5;
  const colF = u * cols + off;
  const col = Math.floor(colF);
  const fx = colF - col;
  const mx = 0.045, my = 0.115;
  const mX = 1 - smooth(mx * 0.55, mx * 1.25, Math.min(fx, 1 - fx));
  const mY = 1 - smooth(my * 0.55, my * 1.25, Math.min(fy, 1 - fy));
  const mortar = Math.max(mX, mY);
  const tb = hash2(mod(col, cols), mod(row, rows), 1103);
  const tb2 = hash2(mod(col, cols) + 17, mod(row, rows) + 5, 1201);
  const fine = fbm(u, v, 40, 2, 1301);
  const med = fbm(u, v, 10, 3, 1409);
  // Chamfer near brick edges.
  const edge = Math.min(Math.min(fx, 1 - fx) / mx, Math.min(fy, 1 - fy) / my);
  const chamfer = 1 - smooth(0.9, 2.2, edge);
  // Chipped corners on a few bricks.
  const chip = tb2 > 0.86 ? smooth(0.55, 0.95, fbm(u, v, 26, 2, 1511)) * 0.5 : 0;
  let brickTone = 0.76 + 0.16 * (tb - 0.5) + 0.08 * (tb2 - 0.5) + 0.05 * (fine - 0.5) - 0.04 * (med - 0.5);
  let mTone = 0.92 + 0.07 * (fine - 0.5) - 0.05 * (med - 0.5);
  const a = lerp(brickTone, mTone, mortar);
  const h = lerp(0.62 + 0.10 * (tb - 0.5) + 0.05 * (fine - 0.5) - 0.14 * chamfer - 0.3 * chip, 0.24, smooth(0.35, 0.9, mortar));
  const rough = clamp(lerp(0.70 + 0.14 * (tb - 0.5) + 0.06 * (fine - 0.5), 0.92, mortar), 0.5, 0.97);
  const ao = clamp(1 - 0.55 * mortar - 0.18 * chamfer - 0.1 * chip);
  return { h, r: a * 1.01, g: a, b: a * 0.97, rough, metal: 0.0, ao };
});

// ================================================================ 4. metal panel (hull, gunship, pad, bridges)
buildSet("metal_panel", 4.0, (u, v) => {
  const cu = u * 2, cv = v * 2;
  const pi = Math.floor(cu), pj = Math.floor(cv);
  const pu = cu - pi, pv = cv - pj;
  const pid = hash2(mod(pi, 2), mod(pj, 2), 1601);
  const pid2 = hash2(mod(pi, 2) + 9, mod(pj, 2) + 3, 1709);

  // Panel seams + bevel.
  const seam = Math.max(seamMask(pu, 0.03), seamMask(pv, 0.03));
  const edgeLo = Math.min(pu, 1 - pu, pv, 1 - pv);
  const bevel = 1 - smooth(0.012, 0.05, edgeLo);

  // Corner rivets + mid-edge rivets.
  let rivet = 0, rivetDome = 0;
  const rivetPts = [
    [0.085, 0.085], [0.915, 0.085], [0.085, 0.915], [0.915, 0.915],
    [0.5, 0.085], [0.5, 0.915],
  ];
  for (const [rx, ry] of rivetPts) {
    const dx = pu - rx, dy = pv - ry;
    const d = Math.hypot(dx * 1.0, dy * 1.0);
    if (d < 0.04) {
      const m = 1 - smooth(0.012, 0.026, d);
      rivet = Math.max(rivet, m);
      rivetDome = Math.max(rivetDome, Math.sqrt(Math.max(0, 1 - (d / 0.03) * (d / 0.03))));
    }
  }

  // Louver slots in some panels.
  let slots = 0;
  if (pid2 > 0.5) {
    const inZone = smooth(0.2, 0.26, pu) * (1 - smooth(0.74, 0.8, pu)) * smooth(0.3, 0.34, pv) * (1 - smooth(0.66, 0.7, pv));
    const band = fract(pv * 16 + pu * 0.0);
    slots = inZone * (1 - smooth(0.38, 0.5, Math.min(band, 1 - band)));
  }

  // Brushed / scratches + grime.
  const brush = fbm(u, v, 6, 3, 1811, 3.0, 0.55);
  const fine = fbm(u, v, 46, 2, 1907);
  const grime = fbm(u, v, 4, 4, 2003);
  const scratchSeed = hash2(Math.floor(u * 8), Math.floor(v * 8), 2101);

  const tone = 0.80 + 0.11 * (pid - 0.5) + 0.06 * (brush - 0.5) + 0.04 * (fine - 0.5) - 0.06 * (grime - 0.5);
  let a = tone;
  a = lerp(a, 0.93, rivet * 0.55);
  a = lerp(a, 0.42, slots * 0.8);
  a = lerp(a, 0.52, seam * 0.85);
  a = lerp(a, a * 0.86, bevel * 0.5);
  if (scratchSeed > 0.86) a -= 0.04 * smooth(0.55, 0.8, fine);

  let h = 0.52 + 0.05 * (brush - 0.5) + 0.03 * (fine - 0.5);
  h += 0.22 * rivetDome;
  h -= 0.42 * seam;
  h -= 0.24 * slots;
  h -= 0.10 * bevel;
  const rough = clamp(0.42 + 0.12 * (pid - 0.5) + 0.08 * (brush - 0.5) + 0.06 * (fine - 0.5) + 0.10 * (grime - 0.5) + 0.18 * seam + 0.16 * slots - 0.10 * rivet, 0.2, 0.82);
  const metal = clamp(0.97 - 0.35 * slots - 0.25 * seam - 0.06 * (grime - 0.5), 0.35, 1.0);
  const ao = clamp(1 - 0.48 * seam - 0.45 * slots - 0.22 * bevel - 0.12 * (1 - rivetDome) * rivet * 0.6);
  return { h, r: a * 1.0, g: a * 0.995, b: a * 0.99, rough, metal, ao };
});

// ================================================================ 5. brushed metal (suit armor, gold trim, cables)
buildSet("metal_brushed", 2.0, (u, v) => {
  const cu = u * 2, cv = v * 2;
  const pi = Math.floor(cu), pj = Math.floor(cv);
  const pu = cu - pi, pv = cv - pj;
  const pid = hash2(mod(pi, 2), mod(pj, 2), 2203);
  // Anisotropic horizontal brushing.
  const brush = vnoise(u * 3, v * 128, 3, 128, 2309) * 0.55 + vnoise(u * 6, v * 256, 6, 256, 2411) * 0.45;
  const brushWide = fbm(u, v, 4, 3, 2503, 1.0, 2.0);
  const blotch = fbm(u, v, 3, 4, 2609);
  const fine = fbm(u, v, 40, 2, 2707);
  const seam = Math.max(seamMask(pu, 0.028), seamMask(pv, 0.028));
  const edgeLo = Math.min(pu, 1 - pu, pv, 1 - pv);
  const bevel = 1 - smooth(0.01, 0.04, edgeLo);
  // Small panel fasteners.
  let rivet = 0;
  for (const [rx, ry] of [[0.08, 0.08], [0.92, 0.08], [0.08, 0.92], [0.92, 0.92]]) {
    const d = Math.hypot(pu - rx, pv - ry);
    rivet = Math.max(rivet, 1 - smooth(0.01, 0.02, d));
  }
  // Occasional hairline scratch.
  const scr = smooth(0.86, 0.93, fbm(u, v, 18, 2, 2803, 3.0, 0.5));
  const tone = 0.80 + 0.12 * (brush - 0.5) + 0.08 * (brushWide - 0.5) + 0.07 * (pid - 0.5) + 0.04 * (blotch - 0.5) - 0.05 * scr;
  let a = tone;
  a = lerp(a, 0.94, rivet * 0.5);
  a = lerp(a, 0.52, seam * 0.8);
  a = lerp(a, a * 0.9, bevel * 0.5);
  const h = 0.52 + 0.05 * (brush - 0.5) + 0.03 * (brushWide - 0.5) - 0.4 * seam + 0.15 * rivet - 0.08 * bevel - 0.03 * scr;
  const rough = clamp(0.31 + 0.16 * (brush - 0.5) + 0.08 * (blotch - 0.5) + 0.10 * (brushWide - 0.5) + 0.0 * fine + 0.24 * seam + 0.08 * scr, 0.14, 0.7);
  const metal = clamp(1.0 - 0.25 * seam + 0.0 * scr, 0.5, 1.0);
  const ao = clamp(1 - 0.38 * seam - 0.16 * bevel);
  return { h, r: a, g: a * 0.995, b: a * 0.99, rough, metal, ao };
});

// ================================================================ 6. tiles (plaza paving, landing deck)
buildSet("tiles", 3.4, (u, v) => {
  const N = 4;
  const cu = u * N, cv = v * N;
  const pi = Math.floor(cu), pj = Math.floor(cv);
  const pu = cu - pi, pv = cv - pj;
  const tid = hash2(mod(pi, N), mod(pj, N), 2903);
  const tid2 = hash2(mod(pi, N) + 3, mod(pj, N) + 11, 3001);
  const gw = 0.022;
  const seam = Math.max(seamMask(pu, gw), seamMask(pv, gw));
  const edgeLo = Math.min(pu, 1 - pu, pv, 1 - pv);
  const chamfer = 1 - smooth(0.02, 0.075, edgeLo);
  const blotch = fbm(u, v, 4, 4, 3109);
  const vein = fbm(u, v, 7, 3, 3203);
  const fine = fbm(u, v, 48, 2, 3301);
  const speck = hash2(Math.floor(u * SIZE), Math.floor(v * SIZE), 3407);
  let tileTone = 0.82 + 0.10 * (tid - 0.5) + 0.06 * (blotch - 0.5) + 0.05 * (vein - 0.5) + 0.04 * (fine - 0.5);
  if (tid2 > 0.72) tileTone -= 0.05 * smooth(0.45, 0.7, blotch);
  const groutTone = 0.58 + 0.06 * (fine - 0.5);
  const a = lerp(tileTone, groutTone, seam);
  const h = lerp(0.58 + 0.05 * (vein - 0.5) + 0.03 * (fine - 0.5) + 0.025 * (speck > 0.93 ? 1 : -0.5), 0.2, smooth(0.4, 0.95, seam)) - 0.10 * chamfer * (1 - seam);
  const rough = clamp(lerp(0.44 + 0.18 * (tid - 0.5) + 0.08 * (blotch - 0.5) + 0.05 * (fine - 0.5) + 0.07 * seam, 0.9, seam), 0.26, 0.96);
  const metal = lerp(0.06, 0.0, seam);
  const ao = clamp(1 - 0.48 * seam - 0.16 * chamfer * (1 - seam));
  return { h, r: a, g: a * 0.99, b: a * 0.98, rough, metal, ao };
});

// ================================================================ 7. rock (mountains, distant land)
buildSet("rock", 5.5, (u, v) => {
  const base = fbm(u, v, 5, 5, 3503);
  const ridge = 1 - Math.abs(2 * fbm(u, v, 4, 4, 3607) - 1);
  const ridge2 = 1 - Math.abs(2 * fbm(u, v, 9, 3, 3701) - 1);
  const strataWarp = fbm(u, v, 3, 3, 3803);
  const strata = 0.5 + 0.5 * Math.sin(TAU * (v * 7 + u * 1.0 + strataWarp * 1.4));
  const fine = fbm(u, v, 36, 3, 3907);
  const crack = 1 - smooth(0.0, 0.07, Math.abs(fbm(u, v, 6, 3, 4001) - 0.5));
  const tone = 0.80 + 0.18 * (ridge - 0.5) + 0.10 * (ridge2 - 0.5) + 0.08 * (strata - 0.5) + 0.06 * (fine - 0.5) - 0.12 * crack;
  const h = 0.5 + 0.34 * (ridge - 0.5) + 0.18 * (ridge2 - 0.5) + 0.10 * (base - 0.5) + 0.08 * (strata - 0.5) + 0.06 * (fine - 0.5) - 0.2 * crack;
  const rough = clamp(0.88 + 0.08 * (ridge - 0.5) - 0.06 * (strata - 0.5), 0.72, 0.98);
  const ao = clamp(1 - 0.3 * crack - 0.12 * (1 - ridge));
  return { h, r: tone * 1.0, g: tone * 0.98, b: tone * 0.95, rough, metal: 0.0, ao };
});

console.log("Texture generation complete.");
