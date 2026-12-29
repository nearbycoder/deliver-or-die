const run = async (b: Uint8Array<ArrayBuffer>, s: CompressionStream | DecompressionStream) => new Uint8Array(await new Response(new Blob([b]).stream().pipeThrough(s)).arrayBuffer());
export const gzip = (b: Uint8Array<ArrayBuffer>) => run(b, new CompressionStream('gzip')), gunzip = (b: Uint8Array<ArrayBuffer>) => run(b, new DecompressionStream('gzip'));
