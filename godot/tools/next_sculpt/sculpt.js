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
  const k = v * ({ stone: 0.6, metal: 0.8, wood: 1.4 }[g.kind] || 2.4), rd = v * (g.kind === 'stone' ? 0.15 : 0.35);
  const solid = all.map(prep).filter(p => p.t !== 'raw');
  const field = (x, y, z, soft) => {
    let d = 1e9;
    for (const p of thick) {
      const far = len(x - p.o[0], y - p.o[1], z - p.o[2]) - p.R; if (far > d + k) continue;
      const e = sd(p, x, y, z), h = Math.max(k - Math.abs(d - e), 0) / k; d = Math.min(d, e) - (d > 1e8 ? 0 : h * h * k * 0.25);
    }
    return d - rd + (soft && Math.abs(d) < v * 4 ? relief(g.kind, x, y, z, v) : 0);
  };
  const scene = (x, y, z) => { let d = 1e9; for (const p of solid) { if (len(x-p.o[0],y-p.o[1],z-p.o[2]) - p.R > d) continue; d = Math.min(d, sd(p, x, y, z)); } return d; };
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
const out = {}; let tris = 0; const t0 = Date.now();
for (const g of groups) { if (out[g.sig]) continue; const m = sculpt(g, by[g.pivot]); if (!m.I.length) continue; tris += m.I.length / 3;
  out[g.sig] = { p: Buffer.from(new Float32Array(m.P).buffer).toString('base64'), n: Buffer.from(new Float32Array(m.N).buffer).toString('base64'), c: Buffer.from(m.C).toString('base64'), i: Buffer.from(new Int32Array(m.I).buffer).toString('base64') }; }
fs.writeFileSync(process.argv[3], JSON.stringify(out));
console.log(Object.keys(out).length, 'groupes', tris, 'triangles', Date.now() - t0, 'ms');
