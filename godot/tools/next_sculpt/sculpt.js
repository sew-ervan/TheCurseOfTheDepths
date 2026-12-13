// Sculpteur hors-ligne des modèles NEXT (œuvre originale, aucun asset tiers).
//   node tools/next_sculpt/sculpt.js <parts.json> <meshes.json>
// Chaque groupe (pièces d'un même pivot et d'une même matière) est fondu en une seule surface
// organique : union lissée de champs de distance + relief de matière (plis, éclats, muscles), maillage
// « surface nets », puis peinture par sommet : occlusion des creux, lumière haute, arêtes usées.
// Les pièces trop fines pour la grille (lames, baguettes) restent des maillages francs, peints pareil.
const fs = require('fs');
const groups = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const len = (x, y, z) => Math.sqrt(x * x + y * y + z * z);
const clamp = (v, a, b) => v < a ? a : v > b ? b : v;
const hash = (x, y, z) => { const s = Math.sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453; return s - Math.floor(s); };
function noise(x, y, z) {
  const i = Math.floor(x), j = Math.floor(y), k = Math.floor(z);
  let u = x - i, v = y - j, w = z - k; u *= u * (3 - 2 * u); v *= v * (3 - 2 * v); w *= w * (3 - 2 * w);
  const l = (a, b, t) => a + (b - a) * t, h = (a, b, c) => hash(i + a, j + b, k + c);
  return l(l(l(h(0,0,0),h(1,0,0),u), l(h(0,1,0),h(1,1,0),u), v), l(l(h(0,0,1),h(1,0,1),u), l(h(0,1,1),h(1,1,1),u), v), w);
}
function prep(p) {   // [type, a, b, c, d] + basis (colonnes) + origine
  const [bx, by, bz, o] = [p.b.slice(0, 3), p.b.slice(3, 6), p.b.slice(6, 9), p.b.slice(9, 12)];
  const sx = len(...bx), sy = len(...by), sz = len(...bz);
  const det = bx[0]*(by[1]*bz[2]-by[2]*bz[1]) - by[0]*(bx[1]*bz[2]-bx[2]*bz[1]) + bz[0]*(bx[1]*by[2]-bx[2]*by[1]);
  const c = (a, b) => [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]];
  const inv = [c(by, bz), c(bz, bx), c(bx, by)].map(r => r.map(v => v / det));
  let he;
  switch (p.t) { case 'sphere': he = [p.a, p.a, p.a]; break;
    case 'capsule': he = [p.a, p.c / 2, p.a]; break;
    case 'cyl': he = [Math.max(p.a, p.c), p.d / 2, Math.max(p.a, p.c)]; break;
    case 'box': case 'prism': he = [p.a / 2, p.c / 2, p.d / 2]; break;
    case 'torus': he = [p.c, (p.c - p.a) / 2, p.c]; break; default: he = [0, 0, 0]; }
  const s = [sx, sy, sz], ext = [0, 1, 2].map(i => Math.abs(bx[i]) * he[0] + Math.abs(by[i]) * he[1] + Math.abs(bz[i]) * he[2]);
  const thin = p.t === 'torus' ? he[1] * sy : Math.min(he[0] * sx, he[1] * sy, he[2] * sz) * (p.t === 'prism' || (p.t === 'cyl' && Math.min(p.a, p.c) < 0.4 * Math.max(p.a, p.c)) ? 0.6 : 1);
  return { ...p, inv, o, s: Math.min(...s), ext, thin, R: len(...ext) };
}
function sd(p, X, Y, Z) {
  const dx = X - p.o[0], dy = Y - p.o[1], dz = Z - p.o[2], m = p.inv;
  const x = m[0][0]*dx + m[0][1]*dy + m[0][2]*dz, y = m[1][0]*dx + m[1][1]*dy + m[1][2]*dz, z = m[2][0]*dx + m[2][1]*dy + m[2][2]*dz;
  let d;
  switch (p.t) {
    case 'sphere': {   // sphère étirée : estimation de premier ordre (plus juste que l'échelle mini)
      const r = len(x, y, z); if (r < 1e-5) return -p.a * p.s;
      const gx = (m[0][0]*x + m[1][0]*y + m[2][0]*z) / r, gy = (m[0][1]*x + m[1][1]*y + m[2][1]*z) / r, gz = (m[0][2]*x + m[1][2]*y + m[2][2]*z) / r;
      return (r - p.a) / Math.max(len(gx, gy, gz), 1e-6); }
    case 'capsule': { const h = p.c / 2 - p.a; d = len(x, y - clamp(y, -h, h), z) - p.a; break; }
    case 'cyl': { const h = p.d / 2, r1 = p.c, r2 = p.a, q = Math.sqrt(x*x + z*z);
      const k2x = r2 - r1, k2y = 2 * h, cax = q - Math.min(q, y < 0 ? r1 : r2), cay = Math.abs(y) - h;
      const t = clamp(((r2 - q) * k2x + (h - y) * k2y) / (k2x * k2x + k2y * k2y), 0, 1);
      const cbx = q - r2 + k2x * t, cby = y - h + k2y * t, sgn = cbx < 0 && cay < 0 ? -1 : 1;
      d = sgn * Math.sqrt(Math.min(cax*cax + cay*cay, cbx*cbx + cby*cby)); break; }
    case 'box': { const a = Math.abs(x) - p.a/2, b = Math.abs(y) - p.c/2, c = Math.abs(z) - p.d/2;
      d = len(Math.max(a, 0), Math.max(b, 0), Math.max(c, 0)) + Math.min(Math.max(a, b, c), 0); break; }
    case 'prism': { const w = p.a / 2, h = p.c, L = Math.hypot(w, h), s = (Math.abs(x) * h + (y - h / 2) * w) / L;
      d = Math.max(s, -h / 2 - y, Math.abs(z) - p.d / 2); break; }
    case 'torus': { const R = (p.a + p.c) / 2, r = (p.c - p.a) / 2; d = len(Math.hypot(x, z) - R, y, 0) - r; break; }
    default: return 1e9;
  }
  return d * p.s;
}
function relief(kind, x, y, z, v) {   // relief de matière (positif = creux), en fraction de voxel
  switch (kind) {
    case 'stone': { const n = noise(x/(v*5), y/(v*5), z/(v*5)), r = Math.abs(noise(x/(v*9)+9, y/(v*9), z/(v*9)) - 0.5);
      return v * (1.3 * (n > 0.62 ? (n - 0.62) * 3 : 0) + (r < 0.05 ? (0.05 - r) * 18 : 0)); }
    case 'cloth': { const a = Math.atan2(z, x), q = noise(x/(v*8), y/(v*14), z/(v*8)); return v * 0.75 * Math.sin(a * 9 + q * 7 + y / (v * 9)) * clamp(Math.hypot(x, z) / (v * 6), 0, 1); }
    case 'wood': return v * 0.5 * Math.sin((x + z) / (v * 1.2) + noise(x/(v*6), y/(v*12), z/(v*6)) * 8) * 0.8;
    case 'metal': return v * 0.35 * (noise(x/(v*4), y/(v*4), z/(v*4)) > 0.7 ? 1 : 0);
    default: return v * 0.9 * (noise(x/(v*6), y/(v*6), z/(v*6)) - 0.5);
  }
}
const CE = [[0,1],[0,2],[0,4],[1,3],[1,5],[2,3],[2,6],[3,7],[4,5],[4,6],[5,7],[6,7]];
function sculpt(g, all) {
  const v = g.v, parts = g.parts.map(prep), thick = [], fine = [];
  for (const p of parts) (p.t !== 'raw' && p.thin > v * 1.05 ? thick : fine).push(p);
  const P = [], N = [], C = [], I = [];
  const k = g.k || v * ({ stone: 0.6, metal: 0.8, wood: 1.4 }[g.kind] || 2.4), rd = v * (g.kind === 'stone' ? 0.15 : 0.35);
  // Fusion bornée par l'épaisseur de la pièce, gros volumes d'abord : une mèche, un muscle ou un bord de
  // capuche garde sa forme au lieu de se dissoudre dans le torse ou la tête.
  thick.sort((a, b) => b.thin - a.thin);
  for (const p of thick) p.k = g.k !== undefined ? k : Math.min(k, Math.max(p.thin * (g.kind === 'skin' ? 0.3 : 0.5), v * 0.4));
  const solid = all.map(prep).filter(p => p.t !== 'raw');
  const field = (x, y, z, soft) => {
    let d = 1e9;
    for (const p of thick) {
      const far = len(x - p.o[0], y - p.o[1], z - p.o[2]) - p.R; if (far > d + k) continue;
      const e = sd(p, x, y, z), q = p.k || 1e-6, h = Math.max(q - Math.abs(d - e), 0) / q; d = Math.min(d, e) - (d > 1e8 ? 0 : h * h * q * 0.25);
    }
    if (g.mod) { const q = g.mod(x, y, z, d - rd); return q + (soft && Math.abs(q) < v * 4 ? relief(g.kind, x, y, z, v) * (g.rel || (g.kind === 'wood' ? 0.25 : 0.28)) : 0); }
    return d - rd + (soft && Math.abs(d) < v * 4 ? relief(g.kind, x, y, z, v) * (g.soft || 1) : 0);
  };
  const scene = g.mod ? (x, y, z) => field(x, y, z, false) : (x, y, z) => { let d = 1e9; for (const p of solid) { if (len(x-p.o[0],y-p.o[1],z-p.o[2]) - p.R > d) continue; d = Math.min(d, sd(p, x, y, z)); } return d; };
  if (thick.length) {
    const lo = [1e9,1e9,1e9], hi = [-1e9,-1e9,-1e9];
    for (const p of thick) for (let i = 0; i < 3; i++) { lo[i] = Math.min(lo[i], p.o[i] - p.ext[i]); hi[i] = Math.max(hi[i], p.o[i] + p.ext[i]); }
    for (let i = 0; i < 3; i++) { lo[i] -= v * 3; hi[i] += v * 3; }
    const n = [0,1,2].map(i => Math.ceil((hi[i] - lo[i]) / v) + 1), [nx, ny, nz] = n, at = (x, y, z) => x + nx * (y + ny * z);
    const F = new Float32Array(nx * ny * nz), id = new Int32Array(nx * ny * nz).fill(-1);
    for (let z = 0; z < nz; z++) for (let y = 0; y < ny; y++) for (let x = 0; x < nx; x++) F[at(x,y,z)] = field(lo[0]+x*v, lo[1]+y*v, lo[2]+z*v, true);
    for (let z = 0; z < nz - 1; z++) for (let y = 0; y < ny - 1; y++) for (let x = 0; x < nx - 1; x++) {
      const f = []; let m = 0;
      for (let c = 0; c < 8; c++) { f[c] = F[at(x + (c & 1), y + (c >> 1 & 1), z + (c >> 2))]; if (f[c] < 0) m |= 1 << c; }
      if (m === 0 || m === 255) continue;
      let sx = 0, sy = 0, sz = 0, q = 0;
      for (const [a, b] of CE) if ((f[a] < 0) !== (f[b] < 0)) { const t = f[a] / (f[a] - f[b]);
        sx += (a & 1) + t * ((b & 1) - (a & 1)); sy += (a >> 1 & 1) + t * ((b >> 1 & 1) - (a >> 1 & 1)); sz += (a >> 2) + t * ((b >> 2) - (a >> 2)); q++; }
      id[at(x, y, z)] = P.length / 3; P.push(lo[0] + (x + sx / q) * v, lo[1] + (y + sy / q) * v, lo[2] + (z + sz / q) * v);
    }
    const quad = (a, b, c, d, fl) => { if (a < 0 || b < 0 || c < 0 || d < 0) return; fl ? I.push(a, b, c, a, c, d) : I.push(a, c, b, a, d, c); };
    for (let z = 1; z < nz - 1; z++) for (let y = 1; y < ny - 1; y++) for (let x = 1; x < nx - 1; x++) {
      const s = F[at(x,y,z)] < 0;
      if (s !== F[at(x+1,y,z)] < 0) quad(id[at(x,y-1,z-1)], id[at(x,y,z-1)], id[at(x,y,z)], id[at(x,y-1,z)], !s);
      if (s !== F[at(x,y+1,z)] < 0) quad(id[at(x-1,y,z-1)], id[at(x-1,y,z)], id[at(x,y,z)], id[at(x,y,z-1)], !s);
      if (s !== F[at(x,y,z+1)] < 0) quad(id[at(x-1,y-1,z)], id[at(x,y-1,z)], id[at(x,y,z)], id[at(x-1,y,z)], !s);
    }
    const e = v * 0.6;
    for (let i = 0; i < P.length; i += 3) {
      const [x, y, z] = [P[i], P[i+1], P[i+2]];
      let a = field(x+e,y,z,true) - field(x-e,y,z,true), b = field(x,y+e,z,true) - field(x,y-e,z,true), c = field(x,y,z+e,true) - field(x,y,z-e,true);
      const l = len(a, b, c) || 1; N.push(a / l, b / l, c / l);
    }
  }
  for (const p of fine) {
    const base = P.length / 3; for (const q of p.P) P.push(q); for (const q of p.N) N.push(q); for (const q of p.I) I.push(base + q);
  }
  const ymin = P.reduce((m, q, i) => i % 3 === 1 ? Math.min(m, q) : m, 1e9), ymax = P.reduce((m, q, i) => i % 3 === 1 ? Math.max(m, q) : m, -1e9);
  for (let i = 0; i < P.length; i += 3) {      // peinture
    const [x, y, z] = [P[i], P[i+1], P[i+2]], [a, b, c] = [N[i], N[i+1], N[i+2]];
    let occ = 0; for (const [t, w] of [[v*1.5, .5], [v*4, .35], [v*9, .25]]) occ += w * clamp((t - scene(x + a*t, y + b*t, z + c*t)) / t, 0, 1);
    const inn = scene(x - a*v*2.5, y - b*v*2.5, z - c*v*2.5), edge = clamp((inn + v * 1.6) / (v * 1.6), 0, 1);   // arête convexe : la matière est mince dessous
    const ao = 1 - 0.62 * clamp(occ - 0.12, 0, 1), top = 0.8 + 0.14 * b + 0.06 * ((y - ymin) / Math.max(ymax - ymin, v));
    const spot = noise(x/(v*3), y/(v*3), z/(v*3)), wear = { metal: .2, stone: .16, wood: .1, cloth: .06 }[g.kind] || .05;
    let L = clamp(ao * top * (0.9 + 0.12 * spot) + wear * edge, 0, 1), r = L, gr = L, bl = L;
    if (g.kind === 'skin') { gr *= 0.94 + 0.06 * spot; bl *= 0.9 + 0.1 * ao; } else if (g.kind === 'stone') { r *= 0.95; gr *= 0.96 + 0.04 * spot; } else { bl = Math.min(1, bl * (1.06 - 0.06 * ao)); r *= 0.96 + 0.04 * ao; }
    C.push(Math.round(r * 255), Math.round(gr * 255), Math.round(bl * 255));
  }
  return { P, N, C, I };
}
const by = {}; for (const g of groups) (by[g.pivot] ||= []).push(...g.parts);
const out = {}, fams = {}; let tris = 0; const t0 = Date.now();
for (const g of groups) (fams[g.sig] ||= new Set()).add(g.fam);
for (const g of groups) { if (out[g.sig]) continue; const m = sculpt(g, by[g.pivot]); if (!m.I.length) continue; tris += m.I.length / 3;
  out[g.sig] = { p: Buffer.from(new Float32Array(m.P).buffer).toString('base64'), n: Buffer.from(new Float32Array(m.N).buffer).toString('base64'), c: Buffer.from(m.C).toString('base64'), i: Buffer.from(new Int32Array(m.I).buffer).toString('base64') }; }
// ------------------------------------------------------------------ DÉCORS : gabarits réutilisables
// Formes NORMALISÉES (étendue ±0,5 sur chaque axe), mises à l'échelle par NextKit.deco() : blocs,
// poutres, colonnes, stalagmites, rochers, feuillages, tentes… + pans de mur propres à chaque biome.
let seed = 1;
const rnd = (a = 0, b = 1) => { seed = (seed * 16807) % 2147483647; return a + (b - a) * (seed / 2147483647); };
const fbm = (x, y, z) => noise(x, y, z) * 0.6 + noise(x * 2.1 + 5, y * 2.1, z * 2.1) * 0.3 + noise(x * 4.3, y * 4.3 + 9, z * 4.3) * 0.1 - 0.5;
function basis(rx, ry, rz, o, s = [1, 1, 1]) {       // ordre YXZ (comme Godot)
  const [cx, sx, cy, sy, cz, sz] = [Math.cos(rx), Math.sin(rx), Math.cos(ry), Math.sin(ry), Math.cos(rz), Math.sin(rz)];
  const M = [[cy*cz + sy*sx*sz, cz*sy*sx - cy*sz, cx*sy], [cx*sz, cx*cz, -sx], [cy*sx*sz - cz*sy, cy*cz*sx + sy*sz, cy*cx]], out = [];
  for (let c = 0; c < 3; c++) for (let q = 0; q < 3; q++) out.push(M[q][c] * s[c]);
  return [...out, ...o];
}
const none = { P: [], N: [], I: [] };
const Box = (x, y, z, sx, sy, sz, rx = 0, ry = 0, rz = 0) => ({ t: 'box', a: sx, c: sy, d: sz, b: basis(rx, ry, rz, [x, y, z]), ...none });
const Cyl = (x, y, z, top, bot, h, rx = 0, ry = 0, rz = 0) => ({ t: 'cyl', a: top, c: bot, d: h, b: basis(rx, ry, rz, [x, y, z]), ...none });
const Ball = (x, y, z, q, sx = 1, sy = 1, sz = 1) => ({ t: 'sphere', a: q, c: 0, d: 0, b: basis(0, 0, 0, [x, y, z], [sx, sy, sz]), ...none });
const Cap = (x, y, z, q, h, rx = 0, ry = 0, rz = 0) => ({ t: 'capsule', a: q, c: h, d: 0, b: basis(rx, ry, rz, [x, y, z]), ...none });
// Éclats : plans de coupe aléatoires sur les angles d'un volume (dx, dy, dz : demi-cotes).
function chips(n, dx, dy, dz, lo, hi) {
  const L = [];
  for (let i = 0; i < n; i++) {
    const c = [rnd() < 0.5 ? -1 : 1, rnd() < 0.5 ? -1 : 1, rnd() < 0.5 ? -1 : 1], w = [rnd(0.3, 1), rnd(0.3, 1), rnd(0.3, 1)];
    if (rnd() < 0.5) w[Math.floor(rnd(0, 3)) % 3] = 0.04;
    const l = len(...w), q = [c[0] * w[0] / l, c[1] * w[1] / l, c[2] * w[2] / l];
    L.push([...q, Math.abs(q[0]) * dx + Math.abs(q[1]) * dy + Math.abs(q[2]) * dz - rnd(lo, hi)]);
  }
  return (x, y, z, d) => { for (const p of L) d = Math.max(d, x * p[0] + y * p[1] + z * p[2] - p[3]); return d; };
}
function emit(name, kind, v, dims, parts, mod, cut) {
  const rel = name.startsWith('wall') ? 0.6 : 0;
  const m = sculpt({ sig: name, kind, v, rel, k: kind === 'cloth' ? 0 : v * .4, mod: mod || ((x, y, z, d) => d), parts }, parts);
  if (cut) { const I = []; for (let i = 0; i < m.I.length; i += 3) if (!cut([0, 1, 2].map(q => m.I[i + q]).map(q => [m.P[q*3], m.P[q*3+1], m.P[q*3+2]]))) I.push(m.I[i], m.I[i+1], m.I[i+2]);
    const map = new Map(), P = [], N = [], C = []; m.I = I.map(q => { if (!map.has(q)) { map.set(q, P.length / 3); for (let e = 0; e < 3; e++) { P.push(m.P[q*3+e]); N.push(m.N[q*3+e]); C.push(m.C[q*3+e]); } } return map.get(q); }); m.P = P; m.N = N; m.C = C; }
  for (let i = 0; i < m.P.length; i += 3) {
    const n = []; for (let e = 0; e < 3; e++) { m.P[i+e] /= dims[e]; n[e] = m.N[i+e] * dims[e]; }
    const l = len(...n) || 1; for (let e = 0; e < 3; e++) m.N[i+e] = n[e] / l;
  }
  m.C = m.C.map(q => Math.min(255, Math.round(q * 1.25)));
  put(name, m); return m.I.length / 3;
}
function put(name, m) {
  if (!m.I.length) return;
  const f32 = a => Buffer.from(new Float32Array(a).buffer).toString('base64');
  out['d:' + name] = { p: f32(m.P), n: f32(m.N), c: Buffer.from(m.C).toString('base64'), i: Buffer.from(new Int32Array(m.I).buffer).toString('base64') };
  decoTris += m.I.length / 3;
}
let decoTris = 0; const before = Object.keys(out).length;
// --- blocs : x = cote moyenne, y = grande cote, z = petite cote
const ARCH = [[[1,1,1],.075,.13],[[1,1,.35],.06,.11],[[1,1,.12],.05,.056],[[.28,1,.28],.034,.06],[[.32,1,.1],.034,.038],[[.1,1,.1],.03,.045]];
ARCH.forEach(([D, hi, lo], ai) => { for (const kind of ['stone', 'wood', 'metal', 'cloth']) for (let va = 0; va < 2; va++) for (const [tier, v] of [['h', hi], ['l', lo]]) {
  seed = 1 + ai * 977 + va * 131 + kind.length * 7919;
  const vv = ai === 0 && kind === 'wood' ? v * .62 : v, [X, Y, Z] = D, parts = [], s = Math.min(X, Z); let mod;
  if (kind === 'wood') {          // planches jointives, bouts inégaux
    const n = X > 0.8 ? 4 : X > 0.3 ? 2 : 1, w = X / n;
    for (let i = 0; i < n; i++) parts.push(Box(-X / 2 + w * (i + .5), rnd(-.012, .012), rnd(-.01, .01) * Z, w - (n > 1 ? .035 : 0), Y - rnd(0, .03), Z * (n > 1 ? rnd(.93, 1) : 1)));
    if (n > 1) parts.push(Box(0, 0, 0, X - .06, Y - .06, Z * .86));
    if (ai === 0) {               // caisse : planches sur les quatre faces, montants d'angle
      parts.length = 0; parts.push(Box(0, 0, 0, .88, .96, .88));
      for (const q of [-1, 1]) { for (const p of [-.3, 0, .3]) { parts.push(Box(p, rnd(-.02, .02), q * .45, .24, .97, .09)); parts.push(Box(q * .45, rnd(-.02, .02), p, .09, .97, .24)); parts.push(Box(p, q * .46, 0, .24, .08, .97)); } for (const p of [-1, 1]) parts.push(Box(q * .45, 0, p * .45, .13, 1, .13)); }
    }
    mod = (x, y, z, d) => d + s * .012 * Math.sin((x * 1.7 + z * 2.3) * 22 + noise(x * 5, y * 2.2, z * 5) * 9);
  } else if (kind === 'metal') {  // plaque rivetée
    parts.push(Box(0, 0, 0, X, Y, Z)); if (ai < 3) { for (const a of [-1, 1]) for (const b of [-1, 1]) parts.push(Ball(a * X * .41, b * Y * .41, Z * .5, .045, 1, 1, .6)); }
    mod = (x, y, z, d) => d + s * .012 * (noise(x * 7, y * 7, z * 7) > .68 ? 1 : 0);
  } else if (kind === 'cloth') {  // étoffe : plis et bord ondulé
    parts.push(Box(0, 0, 0, X, Y, Z)); mod = (x, y, z, d) => d + s * .07 * Math.sin(x * 21 / X + noise(x * 3, y * 2, 1) * 4) + s * .04 * Math.sin(y * 9);
  } else {                        // pierre taillée : angles éclatés, faces irrégulières
    parts.push(Box(0, 0, 0, X, Y, Z)); const c = chips(9, X / 2, Y / 2, Z / 2, s * .03, s * .16); mod = (x, y, z, d) => c(x, y, z, d + s * .09 * fbm(x * 4 / s * .5, y * 4 / s * .5, z * 4 / s * .5));
  }
  emit(`box:${kind}:${ai}:${va}:${tier}`, kind, vv, D, parts, mod);
} });
for (let va = 0; va < 2; va++) for (const [tier, e] of [['h', 1], ['l', 1.9]]) {
  seed = 41 + va * 977;
  // stalagmite : coulures, anneaux de croissance
  let a = [], o = rnd(0, 9);      // ressauts : chaque coulée déborde de la suivante, sinon l'aiguille a l'air de fondre
  const spire = (cx, cz, r, h, n) => { for (let i = 0; i < n; i++) { const t = i / n, q = (i + 1) / n; a.push(Cyl(cx + rnd(-.012, .012), -.5 + h * (t + q) / 2, cz + rnd(-.012, .012), Math.max(.006, r * Math.pow(1 - q, .8) * .86), r * Math.pow(1 - t, .8), h / n + .01)); } };
  spire(0, 0, .17, 1, 7); spire(.11, .06, .085, .5, 4); spire(-.11, -.05, .075, .36, 3); spire(.02, -.12, .06, .26, 3);
  emit(`stal:${va}:${tier}`, 'stone', .019 * e, [.4, 1, .4], a, (x, y, z, d) => { const an = Math.atan2(z, x); return d + .009 * Math.sin(an * 7 + o + noise(x * 3, y * 3, o) * 4) * clamp(.5 - y, .15, 1) + .022 * fbm(x * 9 + o, y * 5, z * 9); });
  // colonne cannelée, tambours disjoints, éclats
  const cc = chips(5, .1, .5, .1, .0, .035);
  emit(`col:${va}:${tier}`, 'stone', .023 * e, [.25, 1, .25], [Cyl(0, 0, 0, .115, .125, 1), Cyl(0, -.47, 0, .13, .14, .06), Cyl(0, .47, 0, .14, .125, .06)], (x, y, z, d) => {
    const an = Math.atan2(z, x), j = Math.abs(((y + 2 + va * .07) / .31) % 1 - .5); return cc(x, y, z, Math.abs(y) < .43 ? d + .009 * (1 - Math.abs(Math.cos(an * 5))) + (j > .475 ? .012 : 0) : d) + .012 * fbm(x * 14, y * 9, z * 14); });
  emit(`drum:${va}:${tier}`, 'stone', .055 * e, [1, .5, 1], [Cyl(0, 0, 0, .48, .5, .5)], chips(8, .36, .25, .36, .0, .07));
  // tronc : écorce, nœuds
  emit(`log:${va}:${tier}`, 'wood', .024 * e, [.22, 1, .22], [Cyl(0, 0, 0, .09, .11, 1), Cyl(.1, .12 - va * .3, .02, .02, .035, .12, 0, 0, -1), Cyl(-.08, -.2 + va * .4, -.05, .02, .03, .1, .6, 0, 1)], (x, y, z, d) => { const an = Math.atan2(z, x); return d + .011 * Math.abs(Math.sin(an * 5 + noise(x * 4, y * 5, z * 4) * 6)) + .02 * fbm(x * 8, y * 3, z * 8); });
  // rocher : facettes
  const bc = []; for (let i = 0; i < 13; i++) { const q = [rnd(-1, 1), rnd(-.8, 1), rnd(-1, 1)], l = len(...q) || 1; bc.push([q[0] / l, q[1] / l, q[2] / l, rnd(.36, .46)]); }
  emit(`rock:${va}:${tier}`, 'stone', .07 * (tier === 'h' ? 1 : 2.1), [1, 1, 1], [Ball(0, 0, 0, .5)], (x, y, z, d) => { for (const p of bc) d = Math.max(d, x * p[0] + y * p[1] + z * p[2] - p[3]); return d + .05 * fbm(x * 5 + va, y * 5, z * 5); });
  // touffe : mousse, feuillage
  a = [Ball(0, 0, 0, .34)]; for (let i = 0; i < 16; i++) { const q = [rnd(-1, 1), rnd(-.9, 1), rnd(-1, 1)], l = len(...q) || 1; a.push(Ball(q[0] / l * .33, q[1] / l * .33, q[2] / l * .33, rnd(.11, .18))); }
  emit(`bush:${va}:${tier}`, 'cloth', .052 * (tier === 'h' ? 1 : 2.2), [1, 1, 1], a, (x, y, z, d) => d + .05 * fbm(x * 13, y * 13, z * 13));
  // sapin : étages de branches
  a = [Cyl(0, -.42, 0, .04, .05, .2)]; for (let i = 0; i < 5; i++) a.push(Cyl(rnd(-.015, .015), -.25 + i * .16, rnd(-.015, .015), .02, .3 - i * .05, .26));
  emit(`fir:${va}:${tier}`, 'cloth', .036 * e, [.6, 1, .6], a, (x, y, z, d) => { const an = Math.atan2(z, x); return d + .03 * Math.sin(an * 7 + y * 30 + va) * clamp(Math.hypot(x, z) * 5, 0, 1) + .05 * fbm(x * 12, y * 12, z * 12); });
  // tente : toile tendue, plis, faîtage qui ploie
  emit(`tent:${va}:${tier}`, 'cloth', .05 * e, [1, 1, 1], [{ t: 'prism', a: 1, c: 1, d: 1, b: basis(0, 0, 0, [0, 0, 0]), ...none }], (x, y, z, d) => d + .05 * (1 - 4 * z * z) * clamp(y + .4, 0, 1) + .018 * Math.sin(z * 26 + noise(x * 3, y * 3, 2) * 4) * clamp(.5 - y, 0, 1));
}
// cristal : prisme facetté, pointe décentrée (arêtes vives)
for (let va = 0; va < 2; va++) { seed = 77 + va * 91; const n = va ? 5 : 6, P = [], N = [], C = [], I = [], ring = (y, q, j) => Array.from({ length: n }, (_, i) => { const an = i / n * 6.2832 + j, w = q * (0.85 + 0.15 * ((i * 37 + va * 11) % 5) / 4); return [Math.sin(an) * w, y + (i % 2) * .03, Math.cos(an) * w]; });
  const A = ring(-.5, .4, 0), B = ring(.12, .5, .1), T = [.07, .5, .04];
  const tri = (a, b, c, L) => { const u = [0,1,2].map(q => b[q] - a[q]), w = [0,1,2].map(q => c[q] - a[q]); const q = [u[1]*w[2]-u[2]*w[1], u[2]*w[0]-u[0]*w[2], u[0]*w[1]-u[1]*w[0]], l = len(...q) || 1; for (const p of [a, c, b]) { I.push(P.length / 3); P.push(...p); N.push(q[0]/l, q[1]/l, q[2]/l); const k = Math.round(255 * clamp(L * (0.6 + 0.5 * (p[1] + .5)), 0, 1)); C.push(k, k, k); } };
  for (let i = 0; i < n; i++) { const j = (i + 1) % n, L = .7 + .3 * ((i * 3 + va) % 4) / 3; tri(A[i], A[j], B[j], L); tri(A[i], B[j], B[i], L); tri(B[i], B[j], T, L + .05); }
  put(`crystal:${va}`, { P, N, C, I }); }
// --- pans de mur (2,4 m de long ; haut 2,2 m ou muret 0,55 m), un style par biome
const W = 2.4, DP = 0.9;
function masonry(H, rh, bw, joint, out_, miss) {
  const L = [Box(0, 0, -.06, W, H - .04, DP - .24)], rows = Math.max(1, Math.round(H / rh)); rh = H / rows;
  for (let j = 0; j < rows; j++) { const off = (j % 2) * bw / 2; for (let x = -W / 2 - off; x < W / 2 - .01; x += bw) {
    const x0 = Math.max(x, -W / 2), x1 = Math.min(x + bw, W / 2); if (x1 - x0 < .12 || (rnd() < miss * (j === rows - 1 ? 3 : 1))) continue;
    L.push(Box((x0 + x1) / 2, -H / 2 + rh * (j + .5), rnd(-out_, out_), x1 - x0 - joint, rh - joint, DP, rnd(-.02, .02), rnd(-.02, .02), rnd(-.015, .015))); } }
  return L;
}
for (let w = 0; w < 7; w++) for (const H of [2.2, .55]) for (let va = 0; va < (H > 1 ? 3 : 2); va++) for (const [tier, v] of [['h', .062], ['l', .115]]) {
  seed = 5 + w * 613 + va * 89 + (H > 1 ? 0 : 7); let L = [], mod; const o = rnd(0, 40), top = H / 2;
  switch (w) {
    case 0: L = [Box(0, -.05, -.05, W + .06, H - .1, DP - .1)];
      for (let i = 0; i < (H > 1 ? 13 : 5); i++) L.push(Ball(rnd(-1.1, 1.1), rnd(-top, top - .1), DP / 2 - .2, rnd(.2, .42), rnd(.8, 1.5), rnd(.7, 1.2), .6));
      for (let i = 0; i < 3; i++) L.push(Ball(-.85 + i * .85 + rnd(-.2, .2), top - .05, rnd(-.15, .15), rnd(.2, .34), 1.3, .6, 1));
      mod = (x, y, z, d) => d + .2 * fbm(x * 2.2 + o, y * 2.2, z * 2.2) + .07 * Math.abs(fbm(x * 5, y * 3 + o, z * 5)); break;
    case 1: L = masonry(H, H > 1 ? .5 : .45, .8, .075, .03, 0); if (H > 1) L.push(Box(0, top - .07, 0, W + .04, .16, DP + .1), Box(0, -top + .1, 0, W + .04, .2, DP + .08));
      mod = (x, y, z, d) => d + .05 * fbm(x * 4 + o, y * 4, z * 4); break;
    case 2: for (let i = 0; i < 9; i++) { const x = -W / 2 + W / 9 * (i + .5); L.push(Box(x, rnd(-.12, .1) - (i % 2) * .06, rnd(-.1, .06), .34, H + rnd(-.1, .25), .62, 0, .785 + rnd(-.25, .25), rnd(-.03, .03))); } L.push(Box(0, -.1, -.15, W + .06, H - .2, DP - .3));
      mod = (x, y, z, d) => d + .06 * fbm(x * 3 + o, y * 1.6, z * 3); break;
    case 3: L = masonry(H, .37, .62, .08, .06, .07); mod = (x, y, z, d) => d + .13 * fbm(x * 2.6 + o, y * 2.6, z * 2.6); break;
    case 4: L = [Box(0, -.04, -.1, W + .06, H - .1, DP - .25)]; for (let i = 0; i < 5; i++) L.push(Box(-1 + i * .5 + rnd(-.1, .1), rnd(-.1, .12), .05, rnd(.36, .52), H * rnd(.75, 1.02), DP - .08, rnd(-.04, .04), rnd(-.18, .18), rnd(-.12, .12)));
      mod = (x, y, z, d) => d + .03 * fbm(x * 3 + o, y * 3, z * 3); break;
    case 5: L = [Box(0, 0, -.1, W + .04, H, DP - .26)];
      if (H > 1) L.push(Box(0, -top + .16, 0, W + .04, .32, DP + .06), Box(0, top - .09, 0, W + .04, .18, DP + .1), Box(0, top - .25, 0, W + .04, .1, DP), Box(-W / 2 + .16, 0, 0, .3, H, DP + .02), Box(W / 2 - .16, 0, 0, .3, H, DP + .02), Box(0, 0, -.02, 1.5, H - 1, DP - .26), ...(va ? [Ball(0, .05, DP / 2 - .2, .3, 1, 1, .5)] : [Box(0, .05, DP / 2 - .22, .5, .5, .3, 0, 0, .785)]));
      else L.push(Box(0, top - .07, 0, W + .04, .14, DP + .06), Box(0, -top + .07, 0, W + .04, .14, DP + .06), ...[-.8, 0, .8].map(x => Box(x, 0, 0, .2, H, DP)));
      mod = (x, y, z, d) => d + .012 * fbm(x * 5 + o, y * 5, z * 5); break;
    default: L = [Box(0, -.05, -.1, W + .06, H - .1, DP - .3)]; for (let i = 0; i < 9; i++) L.push(Cap(-W / 2 + W / 9 * (i + .5) + rnd(-.08, .08), rnd(-.15, .1), rnd(.12, .28), rnd(.1, .2), H * rnd(.7, 1.1), 0, 0, rnd(-.4, .4)));
      mod = (x, y, z, d) => d + .09 * fbm(x * 3 + o, y * 3, z * 3) + .02 * Math.sin(y * 14 + x * 9 + fbm(x * 2, y * 2, z) * 9); }
  const n = emit(`wall:${w}:${H > 1 ? 't' : 'b'}:${va}:${tier}`, 'stone', v, [W, H, DP], L, mod, q => q.every(p => p[2] < -DP * .32) || q.every(p => p[1] < -H / 2 + .02));
  if (va === 0 && tier === 'h') console.log('mur', w, H, n);
}
console.log(Object.keys(out).length - before, 'gabarits de décor', decoTris, 'triangles', Date.now() - t0, 'ms');
for (const s in out) out[s].f = fams[s] ? [...fams[s]] : [s.startsWith('d:wall:') ? 'wall' + s.split(':')[2] : 'decor'];
const fd = fs.openSync(process.argv[3], 'w'); let first = true; fs.writeSync(fd, '{');      // par morceaux : une seule chaîne dépasserait la limite de Node
for (const s in out) { fs.writeSync(fd, (first ? '' : ',\n') + JSON.stringify(s) + ':' + JSON.stringify(out[s])); first = false; }
fs.writeSync(fd, '}'); fs.closeSync(fd);
console.log(Object.keys(out).length, 'groupes', tris, 'triangles', Date.now() - t0, 'ms');
