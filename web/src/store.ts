// Local saves. Every slot keeps rolling backups; the core itself checks version and checksum.
export type SaveDoc = { game: 'deliver-or-die'; v: 1; company: string; at: number; level: number; cash: number; deliveries: number; data: string };
export type Settings = {
  quality: string; auto: boolean; scale: number; fov: number; sens: number; invert: boolean; shake: number; assist: number; calm: boolean; master: number; music: number; sfx: number; units: 'metric' | 'imperial'; replays: boolean; blur: boolean; motion: boolean; subtitles: boolean; bigText: boolean; holdSprint: boolean; votes: boolean; channel: string; voteEvery: number; perf: boolean; keys: Record<string, string[]>; slot: number; touch: boolean; contrast: boolean };
export const DEFAULTS: Settings = { quality: 'high', auto: true, scale: 1, fov: 1, sens: 1, invert: false, shake: 1, assist: 0.35, calm: false, master: 0.8, music: 0.55, sfx: 0.9, units: 'metric', replays: true, blur: true, motion: true, subtitles: true, bigText: false, holdSprint: true, votes: false, channel: '', voteEvery: 90, perf: false, keys: {}, slot: 0, touch: false, contrast: false };
const K = 'dod.', SLOTS = 3, BACKUPS = 3;
const get = (k: string) => { try { return localStorage.getItem(K + k); } catch { return null; } };
const put = (k: string, v: string) => { try { localStorage.setItem(K + k, v); return true; } catch { return false; } };
export function loadSettings(): Settings { try { return { ...DEFAULTS, ...(JSON.parse(get('settings') ?? '{}') as Partial<Settings>) }; } catch { return { ...DEFAULTS }; } }
export const saveSettings = (s: Settings) => put('settings', JSON.stringify(s));
export function pack(d: Float64Array): string { const u = new Uint8Array(d.buffer, d.byteOffset, d.byteLength); let s = ''; for (let i = 0; i < u.length; i += 8192) s += String.fromCharCode(...u.subarray(i, i + 8192)); return btoa(s); }
export function unpack(t: string): Float64Array { const s = atob(t), u = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) u[i] = s.charCodeAt(i); if (u.length % 8) throw new Error('damaged'); return new Float64Array(u.buffer); }
export function parse(text: string): SaveDoc | null { try { const d = JSON.parse(text) as SaveDoc; if (d.game !== 'deliver-or-die' || d.v !== 1 || typeof d.data !== 'string') return null; unpack(d.data); d.company = String(d.company).slice(0, 24); return d; } catch { return null; } }
export const slotKeys = (i: number) => [`slot${i}`, ...Array.from({ length: BACKUPS }, (_, b) => `slot${i}.bak${b}`)];
export function read(i: number): SaveDoc | null { const t = get(`slot${i}`); return t ? parse(t) : null; }
export const slots = () => Array.from({ length: SLOTS }, (_, i) => read(i));
/** Newest first: the slot itself, then its backups. A damaged slot falls through to the next. */
export const candidates = (i: number) => slotKeys(i).map(k => ({ key: k, doc: parse(get(k) ?? '') })).filter((c): c is { key: string; doc: SaveDoc } => !!c.doc);
export function write(i: number, d: SaveDoc, rotate = false): boolean { const old = get(`slot${i}`); if (rotate && old && parse(old)) { for (let b = BACKUPS - 1; b > 0; b--) { const p = get(`slot${i}.bak${b - 1}`); if (p) put(`slot${i}.bak${b}`, p); } put(`slot${i}.bak0`, old); } return put(`slot${i}`, JSON.stringify(d)); }
export function erase(i: number) { for (const k of slotKeys(i)) try { localStorage.removeItem(K + k); } catch { /* storage is unavailable */ } }
export function download(name: string, data: BlobPart, type = 'application/json') { const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([data], { type })); a.download = name; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 4000); }
export function choose(accept: string): Promise<File | null> { return new Promise(ok => { const i = document.createElement('input'); i.type = 'file'; i.accept = accept; i.onchange = () => ok(i.files?.[0] ?? null); i.oncancel = () => ok(null); i.click(); }); }
export const keep = { get, put };
