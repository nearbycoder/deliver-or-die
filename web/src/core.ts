// Typed window onto the Blood simulation. The page never copies game rules: it reads
// the world's memory for drawing and calls the `dd_*` exports for everything else.
export const B = { JUMP: 1, SPRINT: 2, CROUCH: 4, GRAB: 8, THROW: 16, USE: 32, GRAPPLE: 64, TRICK: 128, STOW: 256, HORN: 512, RESET: 1024, REPAIR: 2048, AIM: 4096 } as const;
export const STATIC_AT = 506864, LIVE_AT = 26864, INST = 80, LIVE_MAX = 6000;
type Fn = (...a: number[]) => number;
export type Note = { kind: number; id: number; a: number; b: number };
export type Sound = { id: number; vol: number; pitch: number; x: number; y: number; z: number };
export class CoreTrap extends Error {}

export class Core {
  readonly w: number; private x: Record<string, Fn>; private mem: WebAssembly.Memory; readonly size: number;
  mx = 0; my = 0; yaw = 0; pitch = -0.2; held = 0; press = 0; zoom = 1; free = 0;
  private f32!: Float32Array; private u32!: Uint32Array; private f64!: Float64Array; private buf?: ArrayBuffer;
  static async load(url: string): Promise<WebAssembly.Module> { const r = await fetch(url); if (!r.ok) throw new Error(`could not load ${url}: ${r.status}`); try { return await WebAssembly.compileStreaming(r.clone()); } catch { return WebAssembly.compile(await r.arrayBuffer()); } }
  constructor(mod: WebAssembly.Module, seed: number, scene = 0) {
    const i = new WebAssembly.Instance(mod, {}); this.x = i.exports as unknown as Record<string, Fn>; this.mem = i.exports.memory as WebAssembly.Memory; this.x.__wasm_call_ctors?.();
    this.size = this.x.dd_size(); this.w = this.x.blood_alloc(this.size, 16) >>> 0; new Uint8Array(this.mem.buffer, this.w, this.size).fill(0); this.call('dd_init', this.w, seed, scene);
  }
  private call(n: string, ...a: number[]): number { try { return this.x[n](...a); } catch (e) { const p = (this.x.__blood_last_trap_ptr?.() ?? 0) >>> 0; let m = ''; if (p) { const u = new Uint8Array(this.mem.buffer); for (let i = p; u[i] && i < p + 400; i++) m += String.fromCharCode(u[i]); } throw new CoreTrap(`${(e as Error).message}${m ? ': ' + m : ''} (${n})`); } }
  private views() { if (this.buf !== this.mem.buffer) { this.buf = this.mem.buffer; this.f32 = new Float32Array(this.buf); this.u32 = new Uint32Array(this.buf); this.f64 = new Float64Array(this.buf); } }
  get hud(): Float32Array { this.views(); const o = (this.w + 32) >> 2; return this.f32.subarray(o, o + 128); }
  get live(): number { this.views(); return this.u32[(this.w + 544) >> 2]; }
  get bytes(): Uint8Array { return new Uint8Array(this.mem.buffer, this.w, this.size); }
  liveBytes(): Uint8Array<ArrayBuffer> { return new Uint8Array(this.mem.buffer as ArrayBuffer, this.w + LIVE_AT, this.live * INST); }
  staticBytes(): Uint8Array<ArrayBuffer> { return new Uint8Array(this.mem.buffer as ArrayBuffer, this.w + STATIC_AT, this.call('dd_statics', this.w) * INST).slice(); }
  step() { this.views(); const o = this.w >> 2, f = this.f32, u = this.u32; f[o] = this.mx; f[o + 1] = this.my; f[o + 2] = this.yaw; f[o + 3] = this.pitch; u[o + 4] = this.held; u[o + 5] = this.press; f[o + 6] = this.zoom; u[o + 7] = this.free; this.press = 0; this.call('dd_step', this.w); }
  look() { this.views(); const o = this.w >> 2; this.f32[o] = this.mx; this.f32[o + 1] = this.my; this.f32[o + 2] = this.yaw; this.f32[o + 3] = this.pitch; this.u32[o + 4] = this.held; this.f32[o + 6] = this.zoom; this.u32[o + 7] = this.free; }
  draw(alpha: number, dt: number) { this.look(); this.call('dd_draw', this.w, alpha, dt); }
  drain(sound: (s: Sound) => void, note: (n: Note) => void) {
    this.views(); const o = this.w >> 2, u = this.u32, f = this.f32; const ns = u[o + 137], nn = u[o + 138];
    for (let i = 0; i < ns; i++) { const k = (this.w + 560 + i * 24) >> 2; sound({ id: u[k], vol: f[k + 1], pitch: f[k + 2], x: f[k + 3], y: f[k + 4], z: f[k + 5] }); }
    for (let i = 0; i < nn; i++) { const k = (this.w + 2096 + i * 16) >> 2; note({ kind: u[k], id: u[k + 1], a: f[k + 2], b: f[k + 3] }); }
    u[o + 137] = 0; u[o + 138] = 0;
  }
  tell(what: number): Float64Array { const n = this.call('dd_tell', this.w, what); this.views(); const o = (this.w + 2864) >> 3; return this.f64.slice(o, o + n); }
  deed(act: number, a = 0, b = 0): number { return this.call('dd_deed', this.w, act, a >>> 0, b >>> 0) >>> 0; }
  poke(what: number, a = 0, b = 0, c = 0): number { return this.call('dd_poke', this.w, what, a, b, c); }
  event(id: number) { this.call('dd_event', this.w, id); }
  tune(assist: number, calm: boolean, shake: number) { this.call('dd_tune', this.w, assist, calm ? 1 : 0, shake); }
  away(secs: number) { this.call('dd_away', this.w, secs); }
  camera(mode: number, e: number[] = [0, 0, 0], a: number[] = [0, 0, 0], fov = 1) { this.call('dd_camera', this.w, mode, ...e, ...a, fov); }
  custom(c: { scene: number; twist: number; pack: number; client: number; count: number; drops: number; zone: number; seed: number }): boolean { return !!this.call('dd_custom', this.w, c.scene, c.twist, c.pack, c.client, c.count, c.drops, c.zone, c.seed); }
  tray(x: number, y: number, z: number, yaw: number, n: number, seed: number) { this.call('dd_tray', this.w, x, y, z, yaw, n, seed); }
  save(): Float64Array { const n = this.call('dd_save', this.w); this.views(); const o = (this.w + 2864) >> 3; return this.f64.slice(o, o + n); }
  restore(d: Float64Array): number { this.views(); this.f64.set(d.subarray(0, 3000), (this.w + 2864) >> 3); return this.call('dd_load', this.w, d.length); }
  ground(): Float32Array { const n = 233 * 215 * 3, p = this.x.blood_alloc(n * 4, 16) >>> 0; this.call('dd_ground', p, n); const out = new Float32Array(this.mem.buffer, p, n).slice(); (this.x.blood_free as Fn | undefined)?.(p, n * 4, 16); return out; }
}
