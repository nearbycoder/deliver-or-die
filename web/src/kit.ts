// The Bloodshot model library, as packed by tools/pack.mjs.
export type Mesh = { name: string; c: number[]; h: number[]; r: number; lods: [number, number, number][] };
export type Kit = { meshes: Mesh[]; vertices: Uint8Array<ArrayBuffer>; indices: Uint8Array<ArrayBuffer>; id: Record<string, number> };
export async function loadKit(base: string, progress: (t: number) => void): Promise<Kit> {
  const [meta, bin] = await Promise.all([fetch(base + 'kit.json').then(r => r.json()), fetch(base + 'kit.bin')]); if (!bin.ok || !bin.body) throw new Error('could not load the model library');
  const total = +(bin.headers.get('content-length') ?? 0) || 8e6; let got = 0; const seen = new TransformStream<Uint8Array<ArrayBuffer>, Uint8Array<ArrayBuffer>>({ transform(c, k) { got += c.length; progress(Math.min(1, got / total)); k.enqueue(c); } });
  let stream: ReadableStream<Uint8Array<ArrayBuffer>> = bin.body.pipeThrough(seen); const [peek, rest] = stream.tee(); const rd = peek.getReader(), head = await rd.read(); void rd.cancel().catch(() => {}); stream = rest;
  if (head.value && head.value[0] === 0x1f && head.value[1] === 0x8b) stream = stream.pipeThrough(new DecompressionStream('gzip'));
  const raw = new Uint8Array(await new Response(stream).arrayBuffer()), n: number = meta.vertices, m: number = meta.indices; if (raw.length !== n * 13 + m * 2) throw new Error('the model library is damaged');
  // Undo the difference coding from tools/pack.mjs: positions, then single bytes, then indices counted down from the newest vertex.
  const vertices = new Uint8Array(n * 16), p16 = new Int16Array(vertices.buffer), ix = new Uint16Array(m); for (let a = 0; a < 3; a++) { const o = a * n * 2; let p = 0; for (let k = 0; k < n; k++) { const z = raw[o + k] | (raw[o + n + k] << 8); p += (z >> 1) ^ -(z & 1); p16[k * 8 + a] = p << 2; } }
  [8, 9, 10, 12, 13, 14, 15].forEach((at, i) => { const o = n * (6 + i); let p = 0; for (let k = 0; k < n; k++) { p = (p + raw[o + k]) & 255; vertices[k * 16 + at] = p; } });
  const starts = new Set<number>(meta.meshes.flatMap((x: Mesh) => x.lods.map(l => l[0]))), o = n * 13; let top = 0; for (let k = 0; k < m; k++) { if (starts.has(k)) top = 0; const i = top - (raw[o + k] | (raw[o + m + k] << 8)); if (i === top) top++; ix[k] = i; } progress(1);
  return { meshes: meta.meshes, vertices, indices: new Uint8Array(ix.buffer), id: Object.fromEntries(meta.meshes.map((m: Mesh, i: number) => [m.name, i])) };
}
