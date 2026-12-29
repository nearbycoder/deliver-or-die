// A contract in fourteen characters: small enough to shout across a room, checked before it is believed.
import words from '../../assets/generated/words.json';
export type Contract = { scene: number; twist: number; pack: number; client: number; count: number; drops: number; zone: number; seed: number };
const A = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
const F: [keyof Contract, number][] = [['scene', 5], ['twist', 5], ['pack', 8], ['client', 7], ['count', 3], ['drops', 3], ['zone', 4], ['seed', 20]];
const sum = (n: bigint) => { let h = 0x5dn; for (let i = 0n; i < 64n; i += 5n) h = (h * 31n + ((n >> i) & 31n)) & 0x3ffn; return h; };
export function encode(c: Contract): string { let n = 0n; for (const [k, b] of F) n = (n << BigInt(b)) | (BigInt(Math.max(0, k === 'count' || k === 'drops' ? c[k] - 1 : c[k])) & ((1n << BigInt(b)) - 1n)); n = (n << 10n) | sum(n); let s = ''; for (let i = 0; i < 13; i++) { s = A[Number(n & 31n)] + s; n >>= 5n; } return `${s.slice(0, 4)}-${s.slice(4, 9)}-${s.slice(9)}`; }
export function decode(text: string): Contract | null {
  const s = text.toUpperCase().replace(/O/g, '0').replace(/[IL]/g, '1').replace(/[^0-9A-Z]/g, ''); if (s.length !== 13) return null; let n = 0n; for (const ch of s) { const v = A.indexOf(ch); if (v < 0) return null; n = (n << 5n) | BigInt(v); }
  const c = n & 0x3ffn; n >>= 10n; if (sum(n) !== c) return null; const o = {} as Contract; for (const [k, b] of [...F].reverse()) { o[k] = Number(n & ((1n << BigInt(b)) - 1n)); n >>= BigInt(b); } o.count++; o.drops++;
  if (n !== 0n || o.scene >= words.scenes.length || o.twist >= words.twists.length || o.pack >= words.packs.length || o.client >= words.clients.length || o.drops > 6 || (o.zone > 9 && o.zone !== 15)) return null; return o;
}
