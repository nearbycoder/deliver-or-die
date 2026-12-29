// The Bloodshot model library, as packed by tools/pack.mjs.
export type Mesh = { name: string; c: number[]; h: number[]; r: number; lods: [number, number, number][] };
export type Kit = { meshes: Mesh[]; vertices: Uint8Array<ArrayBuffer>; indices: Uint8Array<ArrayBuffer>; id: Record<string, number> };
export async function loadKit(base: string, progress: (t: number) => void): Promise<Kit> {
  const [meta, bin] = await Promise.all([fetch(base + 'kit.json').then(r => r.json()), fetch(base + 'kit.bin')]); if (!bin.ok || !bin.body) throw new Error('could not load the model library');
  const total = +(bin.headers.get('content-length') ?? 0) || 3.6e6; let got = 0; const seen = new TransformStream<Uint8Array<ArrayBuffer>, Uint8Array<ArrayBuffer>>({ transform(c, k) { got += c.length; progress(Math.min(1, got / total)); k.enqueue(c); } });
  let stream: ReadableStream<Uint8Array<ArrayBuffer>> = bin.body.pipeThrough(seen); const [peek, rest] = stream.tee(); const rd = peek.getReader(), head = await rd.read(); void rd.cancel().catch(() => {}); stream = rest;
  if (head.value && head.value[0] === 0x1f && head.value[1] === 0x8b) stream = stream.pipeThrough(new DecompressionStream('gzip'));
  const raw = await new Response(stream).arrayBuffer(); const vb = meta.vertices * meta.stride; if (raw.byteLength !== vb + meta.indices * 2) throw new Error('the model library is damaged'); progress(1);
  return { meshes: meta.meshes, vertices: new Uint8Array(raw, 0, vb), indices: new Uint8Array(raw, vb, meta.indices * 2), id: Object.fromEntries(meta.meshes.map((m: Mesh, i: number) => [m.name, i])) };
}
