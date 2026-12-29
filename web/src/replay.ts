// The last few seconds, kept as the core's own draw list. Playback re-draws the real scene from
// a new angle, so a replay can never disagree with what happened.
import { INST } from './core.ts'; import { gzip, gunzip } from './zip.ts';
export type Frame = { n: number; d: Uint8Array<ArrayBuffer>; hud: Float32Array };
const MAX = 420, MAGIC = 0x52444f44;
export class Replay {
  private ring: Frame[] = []; private at = 0; private count = 0; clip: Frame[] | null = null; t = 0; speed = 0.4; title = ''; focus: [number, number, number] = [0, 0, 0];
  push(live: Uint8Array, hud: Float32Array) { let f = this.ring[this.at]; if (!f) { f = { n: 0, d: new Uint8Array(1500 * INST), hud: new Float32Array(128) }; this.ring[this.at] = f; } if (f.d.length < live.length) f.d = new Uint8Array(live.length + 200 * INST); f.d.set(live); f.n = live.length; f.hud.set(hud); this.at = (this.at + 1) % MAX; this.count = Math.min(MAX, this.count + 1); }
  get seconds() { return this.count / 60; }
  /** Freeze the most recent `secs` seconds for playback. */
  cut(secs: number, title: string): boolean { const n = Math.min(this.count, Math.round(secs * 60)); if (n < 20) return false; this.clip = Array.from({ length: n }, (_, i) => { const f = this.ring[(this.at - n + i + MAX * 2) % MAX]; return { n: f.n, d: f.d.slice(0, f.n), hud: f.hud.slice() }; }); this.t = 0; this.title = title; return true; }
  forget() { this.count = 0; }
  private buf = new Uint8Array(0) as Uint8Array<ArrayBuffer>;
  /** Blend two recorded frames so slow motion stays smooth. */
  sample(): { live: Uint8Array<ArrayBuffer>; hud: Float32Array } | null {
    const c = this.clip; if (!c) return null; const x = Math.min(c.length - 1.001, Math.max(0, this.t * 60)), i = Math.floor(x), k = x - i, a = c[i], b = c[i + 1] ?? a; if (this.buf.length < a.n) this.buf = new Uint8Array(a.n + 100 * INST); this.buf.set(a.d.subarray(0, a.n)); const hud = a.hud.slice(); for (let q = 0; q < 64; q++) if (q !== 21) hud[q] += (b.hud[q] - a.hud[q]) * k;
    if (a.n === b.n && k > 0.01) { const f = new Float32Array(this.buf.buffer, 0, a.n / 4), g = new Float32Array(b.d.buffer, 0, a.n / 4), u = new Uint32Array(this.buf.buffer, 0, a.n / 4), v = new Uint32Array(b.d.buffer, 0, a.n / 4); for (let o = 0; o < f.length; o += 20) { if (u[o + 14] !== v[o + 14] || Math.abs(f[o + 3] - g[o + 3]) + Math.abs(f[o + 11] - g[o + 11]) > 3) continue; for (let q = 0; q < 12; q++) f[o + q] += (g[o + q] - f[o + q]) * k; } } return { live: this.buf.subarray(0, a.n), hud };
  }
  get length() { return (this.clip?.length ?? 0) / 60; }
  async file(): Promise<Uint8Array<ArrayBuffer>> { const c = this.clip!; let n = 12; for (const f of c) n += 4 + 512 + f.n; const o = new Uint8Array(n), v = new DataView(o.buffer); v.setUint32(0, MAGIC, true); v.setUint32(4, 1, true); v.setUint32(8, c.length, true); let p = 12; for (const f of c) { v.setUint32(p, f.n, true); o.set(new Uint8Array(f.hud.buffer, 0, 512), p + 4); o.set(f.d.subarray(0, f.n), p + 516); p += 516 + f.n; } return gzip(o); }
  async open(b: Uint8Array<ArrayBuffer>): Promise<boolean> { try { const o = await gunzip(b), v = new DataView(o.buffer, o.byteOffset); if (v.getUint32(0, true) !== MAGIC || v.getUint32(4, true) !== 1) return false; const n = v.getUint32(8, true); if (n < 2 || n > 3600) return false; const c: Frame[] = []; let p = 12; for (let i = 0; i < n; i++) { const len = v.getUint32(p, true); if (len % INST || len > 6000 * INST || p + 516 + len > o.length) return false; c.push({ n: len, d: o.slice(p + 516, p + 516 + len), hud: new Float32Array(o.slice(p + 4, p + 516).buffer) }); p += 516 + len; } this.clip = c; this.t = 0; this.title = 'Imported replay'; return true; } catch { return false; } }
}
