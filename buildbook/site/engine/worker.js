// Runs Path of Building's math in the background. Messages in: {id, start, v} or {id, q}. Out: {id, r} | {id, error, trace} | {progress}.

let M;

async function unpack(res, total) {
  // count bytes as they arrive, so the page can show a real progress bar
  let got = 0;
  const counted = res.body.pipeThrough(new TransformStream({
    transform(chunk, c) { got += chunk.byteLength; postMessage({ progress: { stage: 'download', part: Math.min(1, got / total) } }); c.enqueue(chunk); }
  }));
  return new Uint8Array(await new Response(counted.pipeThrough(new DecompressionStream('gzip'))).arrayBuffer());
}

async function start({ v, bytes }) {
  const { default: init } = await import(`./engine.mjs?v=${v}`);
  const [mod, res] = await Promise.all([
    init({ locateFile: f => new URL(`${f}?v=${v}`, import.meta.url).href, print() {}, printErr() {} }),
    fetch(new URL(`pob.pack?v=${v}`, import.meta.url)),
  ]);
  if (!res.ok) throw new Error('The math files could not be downloaded.');
  const raw = await unpack(res, bytes);
  M = mod;
  const n = new DataView(raw.buffer).getUint32(0, true);
  let at = 4 + n;
  const dirs = new Set();
  for (const [name, size] of JSON.parse(new TextDecoder().decode(raw.subarray(4, at)))) {
    const dir = '/pob/' + name.slice(0, name.lastIndexOf('/') + 1);
    if (!dirs.has(dir)) { M.FS.mkdirTree(dir); dirs.add(dir); }
    M.FS.writeFile('/pob/' + name, raw.subarray(at, at + size), { canOwn: true });
    at += size;
  }
  M.FS.chdir('/pob/src');
  postMessage({ progress: { stage: 'start', part: 1 } });
  const err = M.ccall('engine_boot', 'string', ['string'], ['../lab/prelude.lua']);
  if (err) throw new Error(err);
}

let queue = Promise.resolve();
onmessage = e => { queue = queue.then(() => handle(e.data)); };

async function handle({ id, start: s, q }) {
  try {
    if (s) { await start(s); return postMessage({ id, r: { memory: M.HEAPU8.length } }); }
    const t = performance.now();
    const a = JSON.parse(M.ccall('engine_call', 'string', ['string'], [JSON.stringify(q)]));
    postMessage(a.ok ? { id, r: a.r, ms: performance.now() - t, memory: M.HEAPU8.length } : { id, error: a.error, trace: a.trace });
  } catch (err) {
    postMessage({ id, error: s ? "The math engine couldn't start on this device." : 'The math engine stopped. Reload the page to start it again.', trace: String(err && err.stack || err) });
  }
}
