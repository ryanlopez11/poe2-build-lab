/* Build Book's Path of Building engine. PoB's own Lua runs in a background worker; this is the page's side of it.
     await BBEngine.start(p => ...)             p = {stage: 'download' | 'start', part: 0..1}
     await BBEngine.load(code, contexts, quests) -> snapshot; quests = {reward: true|false} for codes that don't list them;  contexts = [{name, profile}], profile = a lab profile.json
     await BBEngine.tryChange([change, ...])    -> {before, after, notes, problems} or {before, invalid}; nothing is kept
     await BBEngine.apply([change, ...])        -> snapshot (kept);  BBEngine.undo() -> snapshot;  BBEngine.exportCode() -> PoB code
     await BBEngine.slotsFor(text)              -> {item, slots: [{slot, worn}]}, where a pasted item can go
     await BBEngine.nodes()                     -> passives, for search
     await BBEngine.measure(ids, refund?)       -> [{id, <context>: {dps, uptime, ehp, minHit}}], many single passives quickly
   change = {item: 'Ctrl+C text' | null, slot} | {gem: [group, index], level?, quality?, name?} | {take: [ids]} | {refund: [ids]} | {level}
   Errors reject with a sentence that can be shown as it is (err.trace has the details). */
(() => {
  const base = new URL('.', document.currentScript.src);
  let worker, starting, seq = 0, onProgress;
  const waiting = new Map();

  function send(msg) {
    return new Promise((resolve, reject) => { waiting.set(++seq, { resolve, reject }); worker.postMessage({ id: seq, ...msg }); });
  }
  function fail(text, trace) { return Object.assign(new Error(text), { trace }); }

  function start(progress) {
    if (progress) onProgress = progress;
    return starting ||= (async () => {
      const pack = await (await fetch(new URL('pack.json', base), { cache: 'no-cache' })).json();
      worker = new Worker(new URL(`worker.js?v=${pack.v}`, base), { type: 'module' });
      worker.onmessage = ({ data }) => {
        if (data.progress) return onProgress && onProgress(data.progress);
        const w = waiting.get(data.id); waiting.delete(data.id);
        BBEngine.last = { ms: data.ms, memory: data.memory };
        if (data.error) w.reject(fail(data.error, data.trace)); else w.resolve(data.r);
      };
      worker.onerror = e => { for (const w of waiting.values()) w.reject(fail("The math engine couldn't start on this device.", e.message)); waiting.clear(); };
      await send({ start: pack });
      BBEngine.pob = pack.pob;
    })().catch(err => { starting = null; if (worker) worker.terminate(); throw err; });
  }
  const ask = q => start().then(() => send({ q }));

  window.BBEngine = {
    start, last: null, pob: null,
    load: (code, contexts, quests) => ask({ cmd: 'load', [code.trim().startsWith('<') ? 'xml' : 'code']: code, contexts, quests }),
    setQuests: quests => ask({ cmd: 'setQuests', quests }),
    tryChange: changes => ask({ cmd: 'tryChange', changes }),
    apply: changes => ask({ cmd: 'apply', changes }),
    undo: () => ask({ cmd: 'undo' }),
    snapshot: () => ask({ cmd: 'snapshot' }),
    exportCode: () => ask({ cmd: 'exportCode' }),
    slotsFor: item => ask({ cmd: 'slotsFor', item }),
    nodes: () => ask({ cmd: 'nodes' }),
    measure: (ids, refund) => ask({ cmd: 'measure', ids, refund }),
  };
})();
