/* Live numbers card: change gear, gems and passives and see Path of Building's own numbers at once (engine/bbengine.js).
     BBLive.render(el, { char, code, level, esc, toast, saveCode, original })
   char = content.json character, code = its PoB code or '', saveCode(code) keeps a changed build,
   original() -> the code as it was last pasted; quests() / saveQuests(q) = {reward: true|false} set by the player. Fires "bb:snapshot" on document with {before, after, notes, problems}. */
(() => {
  const WORN = { 'Weapon 1': 'Main hand', 'Weapon 2': 'Off hand', 'Weapon 1 Swap': 'Main hand, weapon set 2', 'Weapon 2 Swap': 'Off hand, weapon set 2' };
  const slotName = s => WORN[s] || s;
  const HIT = ['Physical', 'Fire', 'Cold', 'Lightning', 'Chaos'];
  const n0 = v => v == null ? '–' : Math.round(v).toLocaleString('en-US');
  const pct = (a, b) => a > 0 && b != null ? (b / a - 1) * 100 : 0;
  const sg = v => `${v > 0 ? '+' : v < 0 ? '−' : '±'}${Math.abs(v).toFixed(1)}%`;
  const dir = v => v >= 0.05 ? 'up' : v <= -0.05 ? 'dn' : '';

  let S = null;          // state of the character on screen
  let el, ctx, esc;
  let run = 0;           // newest request; older answers are dropped

  const fresh = () => ({ id: ctx.char.id, code: ctx.code, base: null, basket: [], res: null, tab: 'item', busy: '', error: '', nodes: null, rank: null, options: null, itemText: '', q: '', nodeMode: 'take' });

  /* Two fights: damage against the standard pinnacle boss (what the lab ranks with), toughness against what the character meets now. */
  function contexts() {
    const p = ctx.char.engine, maps = ctx.level >= 65;
    const now = { ...p, show: [], name: maps ? 'Map boss, area level 80' : `Boss at level ${ctx.level + 2}`, config: { ...p.config,
      enemyIsBoss: { value: 'Boss', why: 'an ordinary boss, not a pinnacle one' },
      enemyLevel: { value: maps ? 80 : ctx.level + 2, why: 'about the level of the area' },
      ...(maps ? {} : { resistancePenalty: { value: 0, why: 'campaign: the penalty differs per act' } }) } };
    return [{ name: 'boss', profile: p }, { name: 'maps', profile: now }];
  }

  /* ---------- numbers ---------- */
  const dmg = s => s.contexts.boss.mainDps * (s.contexts.boss.uptime ?? 1);
  const minHit = s => Math.min(...HIT.map(t => s.contexts.maps.types[t].maxHit ?? Infinity));
  const tough = s => Math.sqrt(s.contexts.maps.ehp * minHit(s));      // the lab's own defence number
  const overall = (a, b) => ((1 + pct(dmg(a), dmg(b)) / 100) * Math.sqrt(1 + pct(tough(a), tough(b)) / 100) - 1) * 100;

  function verdict(a, b) {
    const d = pct(dmg(a), dmg(b)), t = pct(tough(a), tough(b));
    if (Math.abs(d) < 0.05 && Math.abs(t) < 0.05) return ['eq', 'No change'];
    if (d >= -0.05 && t >= -0.05) return ['up', 'Better'];
    if (d <= 0.05 && t <= 0.05) return ['dn', 'Worse'];
    return ['mix', d > 0 ? 'More damage, less toughness' : 'More toughness, less damage'];
  }

  const tile = (label, a, b, note) => {
    const p = b == null ? 0 : pct(a, b), changed = b != null && Math.round(a) !== Math.round(b);
    return `<div class="lvT ${changed ? dir(p) : ''}"><small>${label}</small><b>${n0(b ?? a)}</b>${changed ? `<em>${sg(p)} <s>${n0(a)}</s></em>` : `<em>${note || '&nbsp;'}</em>`}</div>`;
  };
  function resTile(t, a, b) {
    const x = a.contexts.maps.types[t], y = b && b.contexts.maps.types[t], v = (y || x), cap = t === 'Chaos' ? 75 : v.res;
    const low = t !== 'Chaos' && v.res < 75, d = y ? y.resTotal - x.resTotal : 0;
    const spare = v.resTotal - v.res;
    return `<div class="lvT r${t} ${low ? 'dn' : ''}"><small>${t} resistance</small><b>${v.res}%</b>
      <i class="lvBar"><u style="width:${Math.max(0, Math.min(100, v.res / Math.max(75, cap) * 100))}%"></u></i>
      <em>${low ? `${75 - v.res} short of 75` : spare > 0 ? `${spare} to spare` : t === 'Chaos' ? '' : 'at the cap'}${d ? ` · ${d > 0 ? '+' : '−'}${Math.abs(d)}` : ''}</em></div>`;
  }
  function numbers() {
    const a = S.base, b = S.res && S.res.after, B = a.contexts.boss, M = a.contexts.maps, B2 = b && b.contexts.boss, M2 = b && b.contexts.maps;
    const others = Object.keys(B.dps).filter(k => k !== B.main).sort();
    return `<div class="lvG">
        ${tile(`${esc(B.main)} DPS`, B.mainDps, B2 && B2.mainDps, 'pinnacle boss')}
        ${others.map(k => tile(`${esc(k)} DPS`, B.dps[k], B2 && B2.dps[k], 'pinnacle boss')).join('')}
      </div><div class="lvG">
        ${tile('Effective HP', M.ehp, M2 && M2.ehp, 'average hits')}
        ${tile('Life', M.life, M2 && M2.life)}
        ${M.es || (M2 && M2.es) ? tile('Energy shield', M.es, M2 && M2.es) : ''}
        ${tile('Biggest physical hit', M.types.Physical.maxHit, M2 && M2.types.Physical.maxHit, 'you survive')}
        ${tile('Biggest elemental hit', ...[a, b].map(s => s && Math.min(...['Fire', 'Cold', 'Lightning'].map(t => s.contexts.maps.types[t].maxHit))), 'you survive')}
        ${tile('Biggest chaos hit', M.types.Chaos.maxHit, M2 && M2.types.Chaos.maxHit, 'you survive')}
      </div><div class="lvG four">${['Fire', 'Cold', 'Lightning', 'Chaos'].map(t => resTile(t, a, b)).join('')}</div>`;
  }

  /* ---------- the changes being tried ---------- */
  const keyOf = c => c.slot ? 's:' + c.slot : c.gem ? 'g:' + c.gem : c.level ? 'l' : c.take ? 't:' + c.take : 'r:' + c.refund;
  function put(change) {
    const k = keyOf(change), i = S.basket.findIndex(c => keyOf(c) === k);
    if (i >= 0) S.basket[i] = change.gem ? { ...S.basket[i], ...change } : change; else S.basket.push(change);
    return tryBasket();
  }
  const wire = list => list.map(({ label, ...c }) => c);
  function publish(detail) { document.dispatchEvent(new CustomEvent('bb:snapshot', { detail })); }

  async function tryBasket() {
    const s = S, mine = ++run;
    s.error = '';
    if (!s.basket.length) { s.res = null; s.busy = ''; draw(); return publish({ before: s.base }); }
    s.busy = 'Calculating…'; draw();
    try {
      const r = await BBEngine.tryChange(wire(s.basket));
      if (mine !== run || s !== S) return;
      s.busy = '';
      if (r.invalid) { s.basket.pop(); await tryBasket(); s.error = r.invalid; draw(); return; }
      s.res = r; draw(); publish(r);
    } catch (e) { if (s === S) { s.busy = ''; s.error = e.message; draw(); } }
  }

  // Keep, undo, or go back: all three replace the build on this device
  async function commit(label, work) {
    const s = S; ++run; s.rank = null;
    s.busy = label; s.error = ''; draw();
    try {
      s.base = await work();
      s.code = await BBEngine.exportCode();
      s.basket = []; s.res = null; s.nodes = null; s.options = null; s.itemText = ''; s.busy = '';
      if (s === S) { ctx.saveCode(s.code); draw(); publish({ before: s.base }); if (s.tab === 'tree') loadNodes(); }
    } catch (e) { s.busy = ''; s.error = e.message; if (s === S) draw(); }
  }

  async function open(code) {
    const s = S = fresh(); s.code = code; ++run;
    s.busy = 'Starting Path of Building…'; draw();
    try {
      await BBEngine.start(p => {
        if (s !== S) return;
        s.busy = p.stage === 'download' ? `Downloading Path of Building's math, ${Math.round(p.part * 100)}% (5 MB, first time only)` : 'Starting Path of Building…';
        const b = el.querySelector('.lvBusy'); if (b) b.textContent = s.busy;
      });
      if (s !== S) return;
      s.busy = 'Reading your character…'; draw();
      s.base = await BBEngine.load(code, contexts(), ctx.quests());
      if (s !== S) return;
      s.busy = ''; draw(); publish({ before: s.base });
    } catch (e) { if (s === S) { s.busy = ''; s.error = e.message; draw(); } }
  }

  /* ---------- item ---------- */
  async function tryItem(text) {
    const s = S; s.itemText = text; s.options = null; s.error = '';
    if (!text.trim()) return draw();
    s.busy = 'Calculating…'; draw(); const mine = ++run;
    try {
      const o = await BBEngine.slotsFor(text);
      // same item in every slot it fits (two rings, two weapon sets): try each, start on the best one
      const slots = o.slots.length > 1 ? o.slots.filter(x => !/Swap/.test(x.slot)).concat(o.slots.filter(x => /Swap/.test(x.slot))).slice(0, 6) : o.slots;
      for (const x of slots) {
        const r = await BBEngine.tryChange(wire([...s.basket.filter(c => c.slot !== x.slot), { item: text, slot: x.slot }]));
        if (mine !== run || s !== S) return;
        x.gain = r.after ? overall(s.base, r.after) : null;
      }
      const usable = slots.filter(x => x.gain != null), first = usable.filter(x => !/Swap/.test(x.slot));
      const best = (first.length ? first : usable).reduce((a, b) => (!a || b.gain > a.gain ? b : a), null);
      s.options = { name: o.item.name, slots };
      if (!best) { s.busy = ''; s.error = `${o.item.name} can't be worn with the rest of this gear.`; return draw(); }
      await put({ item: text, slot: best.slot, label: `${o.item.name} in ${slotName(best.slot)}` });
    } catch (e) { if (s === S && mine === run) { s.busy = ''; s.error = e.message; draw(); } }
  }
  function itemTab() {
    const o = S.options, inUse = S.basket.filter(c => c.slot).map(c => c.slot);
    return `<textarea id="lvItem" placeholder="In game: hover the item, press Ctrl+C, then paste here (Ctrl+V). Weapons work too." aria-label="Item text from the game">${esc(S.itemText)}</textarea>
      ${o && o.slots.length > 1 ? `<div class="lvChips">${o.slots.map(x => `<button class="lvC" data-lvslot="${esc(x.slot)}" aria-pressed="${inUse.includes(x.slot)}"${x.gain == null ? ' disabled' : ''}>${esc(slotName(x.slot))}${x.worn ? ` · replaces ${esc(x.worn)}` : ' · empty'}${x.gain == null ? '' : ` <b class="${dir(x.gain)}">${sg(x.gain)}</b>`}</button>`).join('')}</div>` : ''}
      <details data-lv="worn"${S.worn ? ' open' : ''}><summary>What you're wearing</summary><ul class="lvL">${S.base.slots.filter(x => !x.jewelNode).map(x =>
        `<li><span><small>${esc(slotName(x.slot))}</small>${esc(x.name)}<small>${esc((x.lines || []).join(' · '))}</small></span><button class="btn" data-lvoff="${esc(x.slot)}">Try without</button></li>`).join('')}</ul></details>`;
  }

  /* ---------- gems ---------- */
  function gemTab() {
    const groups = {};
    for (const g of S.base.gems) (groups[g.group] ||= []).push(g);
    const names = Object.entries(ctx.gems).filter(([, sup]) => sup).map(([k]) => k);
    return `<p class="meta">Change a level or a support and the numbers follow. Names as in game, for example Rage II.</p>
      <datalist id="lvSup">${names.map(k => `<option value="${esc(k)}">`).join('')}</datalist>
      <div class="lvGems">${Object.values(groups).filter(l => l.some(g => !g.support)).map(list => `<div class="lvGrp">${list.map(g => {
        const c = S.basket.find(c => c.gem && c.gem[0] === g.group && c.gem[1] === g.index) || {}, lv = c.level || g.level, id = `${g.group}-${g.index}`;
        return g.support
          ? `<label class="lvS"><input list="lvSup" data-lvsup="${id}" value="${esc(c.name || g.name)}" aria-label="Support gem"${g.enabled ? '' : ' disabled'}></label>`
          : `<div class="lvA"><b>${esc(g.name)}</b><span class="lvStep"><button data-lvgem="${id}" data-d="-1" aria-label="${esc(g.name)} level down">−</button><span>${lv}</span><button data-lvgem="${id}" data-d="1" aria-label="${esc(g.name)} level up">+</button></span>
             ${g.usableLevel > lv && !g.fromItem ? `<small class="up">You can use level ${g.usableLevel}</small>` : g.fromItem ? '<small>from an item</small>' : ''}</div>`;
      }).join('')}</div>`).join('')}</div>`;
  }

  /* ---------- passives ---------- */
  async function loadNodes() {
    const s = S; if (s.nodes) return;
    try { s.nodes = await BBEngine.nodes(); if (s === S) draw(); } catch (e) { s.error = e.message; if (s === S) draw(); }
  }
  const sameEffect = n => n.name + '|' + n.stats.join('|') + '|' + n.cost;
  // Measures every nearby passive, so "what should I take next" is an answer instead of a guess
  async function rankNodes() {
    const s = S, seen = new Set(), take = s.nodeMode === 'take', mine = s.rank = { rows: [], done: 0, total: 0, take };
    const list = s.nodes.filter(n => take ? !n.taken && !n.locked && n.cost <= 3 && n.type !== 'Socket' : n.taken && !n.alsoLost && !n.ascendancy && n.type !== 'Socket')
      .filter(n => take ? !seen.has(sameEffect(n)) && seen.add(sameEffect(n)) : true);
    mine.total = list.length; drawNodes();
    const b = s.base, worth = c => Math.sqrt(c.ehp * c.minHit);
    for (let i = 0; i < list.length; i += 5) {
      const part = list.slice(i, i + 5), got = await BBEngine.measure(part.map(n => n.id), !take).catch(() => []);
      if (s !== S || s.rank !== mine) return;
      got.forEach((g, k) => {
        const d = pct(dmg(b), g.boss.dps * g.boss.uptime), t = pct(tough(b), worth(g.maps));
        mine.rows.push({ n: part[k], d, t, o: ((1 + d / 100) * Math.sqrt(1 + t / 100) - 1) * 100 });
      });
      mine.done += part.length; drawNodes();
    }
  }
  function nodeRows() {
    if (!S.nodes) return '<p class="meta">Reading the tree…</p>';
    const take = S.nodeMode === 'take', R = S.rank && S.rank.take === take ? S.rank : null;
    const row = (n, x) => `<li><span>${esc(n.name)}${n.type === 'Keystone' || n.type === 'Notable' ? ` <small class="lvTag">${n.type}</small>` : ''}<small>${esc(n.stats.join(' · '))}</small>
        ${x ? `<small>Damage <b class="${dir(x.d)}">${sg(x.d)}</b> · toughness <b class="${dir(x.t)}">${sg(x.t)}</b>${take && n.cost > 1 ? ` · for ${n.cost} points` : ''}</small>` : ''}</span>
      ${n.locked ? '<small>locked until a later trial</small>' : `<button class="btn" data-lvnode="${n.id}">${take ? `Try · ${n.cost} point${n.cost === 1 ? '' : 's'}` : `Try refund${n.alsoLost ? ` · ${n.alsoLost + 1}` : ''}`}</button>`}</li>`;
    const words = S.q.toLowerCase().split(/\s+/).filter(Boolean);
    if (R && !words.length) {
      const by = (x, y) => take ? y.o / y.n.cost - x.o / x.n.cost : y.o - x.o;
      return `<p class="meta">${R.done < R.total ? `Measured ${R.done} of ${R.total}…` : take ? `All ${R.total} passives within 3 points, best per point first. Mana and recovery aren't measured, so read the text before you take one.` : `All ${R.total} passives you can refund on their own, cheapest to lose first.`}</p>
        <ul class="lvL">${R.rows.slice().sort(by).slice(0, 12).map(x => row(x.n, x)).join('')}</ul>`;
    }
    if (!words.length) return `<p class="meta">${take ? 'Search by name or effect, for example "armour" or "fire damage". The cost includes the way there.' : 'Search a passive you have, to see what giving it up costs.'}</p>`;
    const seen = new Set(), hit = S.nodes.filter(n => n.taken !== take && words.every(w => (n.name + ' ' + n.stats.join(' ')).toLowerCase().includes(w)))
      .sort((a, b) => (a.cost || 0) - (b.cost || 0)).filter(n => !take || !seen.has(n.name + n.stats) && seen.add(n.name + n.stats));   // nearest copy only
    return hit.length ? `<ul class="lvL">${hit.slice(0, 25).map(n => row(n)).join('')}</ul>${hit.length > 25 ? `<p class="meta">${hit.length - 25} more, further away. Add a word to narrow it down.</p>` : ''}` : '<p class="meta">Nothing found.</p>';
  }
  function treeTab() {
    const m = S.nodeMode;
    return `<div class="lvChips"><button class="lvC" data-lvmode="take" aria-pressed="${m === 'take'}">Take</button><button class="lvC" data-lvmode="refund" aria-pressed="${m === 'refund'}">Refund</button>
        <button class="btn" data-lv="rank"${S.nodes ? '' : ' disabled'}>${m === 'take' ? 'Measure the nearest passives' : 'Find the cheapest refunds'}</button></div>
      <input type="search" id="lvQ" placeholder="Search passives" aria-label="Search passives" value="${esc(S.q)}"><div id="lvNodes">${nodeRows()}</div>`;
  }
  function drawNodes() { const b = el.querySelector('#lvNodes'); if (b) b.innerHTML = nodeRows(); }

  /* ---------- the card ---------- */
  const HOWTO = `<details><summary>Get a code without Path of Building</summary><ol>
      <li>Open <a href="https://poe.ninja/account" target="_blank" rel="noopener">poe.ninja/account</a> and sign in with your Path of Exile account. The sign-in happens on the official Path of Exile site.</li>
      <li>Open your character there. If it isn't listed, use <b>Add your character</b>.</li>
      <li>Copy the code in the box <b>Import Code for Path of Building</b> and paste it above.</li></ol>
      <p class="meta">You need this once. After that, change your character here as you play. poe.ninja is a fan site and shows your character as it was at its last update.</p></details>`;
  const LICENSE = `<details class="lvLic"><summary>About these numbers</summary><p class="meta">Calculated on this device by <a href="https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2" target="_blank" rel="noopener">Path of Building Community (PoE2)</a>, with the same settings as this site's guides. Damage is against a pinnacle boss, toughness and resistances against an ordinary boss of your level. Nothing about your character is sent anywhere.
      Path of Building, <a href="https://github.com/atty303/lua" target="_blank" rel="noopener">Lua</a> and luautf8 are under the MIT license, zlib under the zlib license: <a href="engine/LICENSES.txt" target="_blank">license texts</a>.</p></details>`;

  // Older codes don't list the campaign's permanent rewards, so the player can say which ones are done
  function quests() {
    const list = S.base.questList; if (!list) return '';
    const n = list.filter(q => q.taken).length;
    return `<details data-lv="quests"${S.questsOpen ? ' open' : ''}><summary>Quest rewards counted: ${n} of ${list.length}</summary>
      <p class="meta">This code doesn't say which permanent rewards you have. Untick what you haven't done. If your resistances in game are lower than here, one of these is the likely reason.</p>
      <ul class="lvL lvQ">${list.map(q => `<li><label><input type="checkbox" data-lvquest="${esc(q.name)}"${q.taken ? ' checked' : ''}${S.busy ? ' disabled' : ''}><span>${esc(q.gives.join(' · ') || q.name)}<small>${esc(q.from)}</small></span></label></li>`).join('')}</ul></details>`;
  }
  function basket() {
    if (!S.basket.length) return '';
    const r = S.res, v = r && r.after ? verdict(S.base, r.after) : null, label = (c, i) => (r && r.notes && r.notes[i] && r.notes[i].text) || c.label || 'Change';
    return `<div class="lvTry ${v ? v[0] : ''}"><div class="lvV"><b>${v ? v[1] : 'Trying…'}</b>${v ? `<span>Damage <b class="${dir(pct(dmg(S.base), dmg(r.after)))}">${sg(pct(dmg(S.base), dmg(r.after)))}</b></span><span>Toughness <b class="${dir(pct(tough(S.base), tough(r.after)))}">${sg(pct(tough(S.base), tough(r.after)))}</b></span>` : ''}</div>
      <ul>${S.basket.map((c, i) => `<li>${esc(label(c, i))} <button data-lvdrop="${i}" aria-label="Remove this change">✕</button></li>`).join('')}</ul>
      ${r && r.problems && r.problems.length ? r.problems.map(p => `<p class="err">${esc(p)}</p>`).join('') : ''}
      <div class="links"><button class="btn primary" data-lv="keep"${S.busy ? ' disabled' : ''}>Keep it</button><button class="btn" data-lv="clear">Clear</button></div></div>`;
  }

  function draw() {
    if (!S) return;
    const at = document.activeElement, hold = at && el.contains(at) && at.id ? { id: at.id, a: at.selectionStart, b: at.selectionEnd } : null;
    const head = `<h3>Live numbers <small>change gear, gems and passives · Path of Building's math, right here</small></h3>`;
    const busy = `<p class="lvBusy" role="status">${esc(S.busy)}</p>`, err = S.error ? `<p class="err" role="alert">${esc(S.error)}</p>` : '';
    if (!S.base) {
      el.innerHTML = head + (S.busy ? busy : `${S.code
        ? `<p style="margin-top:0">Uses the character you pasted. Downloads 5 MB the first time, then works offline.</p><div class="links"><button class="btn primary" data-lv="start">Start</button></div>`
        : `<p style="margin-top:0">Paste your character once. After that you can change it here without Path of Building.</p>
           <textarea id="lvCode" placeholder="Paste the character's code here" aria-label="Character code"></textarea><div class="links" style="margin-top:8px"><button class="btn primary" data-lv="paste">Start</button></div>`}`) + err + (S.busy ? '' : HOWTO + LICENSE);
      return;
    }
    const b = S.base, tab = (k, t) => `<button class="lvC" data-lvtab="${k}" aria-pressed="${S.tab === k}">${t}</button>`;
    el.innerHTML = head + `<div class="lvTop"><span>Level <span class="lvStep"><button data-lvlevel="-1" aria-label="Level down">−</button><span>${(S.basket.find(c => c.level && !c.gem) || b).level}</span><button data-lvlevel="1" aria-label="Level up">+</button></span> ${esc(b.ascendancy && b.ascendancy !== 'None' ? b.ascendancy : b.class)} · ${b.points.used} passives</span>
        <span class="links"><button class="btn" data-lv="undo"${b.canUndo && !S.busy ? '' : ' disabled'}>Undo</button><button class="btn" data-lv="copy">Copy code</button>${ctx.original() && ctx.original() !== S.code ? '<button class="btn" data-lv="reset">Back to pasted code</button>' : ''}</span></div>
      
      <div class="lvWork"><div><div class="lvChips">${tab('item', 'Item')}${tab('gems', 'Gems')}${tab('tree', 'Passives')}</div>${S.tab === 'item' ? itemTab() : S.tab === 'gems' ? gemTab() : treeTab()}</div>
        <div class="lvSide">${busy}${err}${basket() || (S.busy ? '' : '<p class="meta">Try something on the left. Changes add up, so you can test a new ring and the passive that fixes its resistances together. Nothing is kept until you press Keep it.</p>')}</div></div>
      <div id="bbStats"></div><details data-lv="all"${S.allOpen ? ' open' : ''}><summary>Every number</summary>${numbers()}</details>${quests()}${LICENSE}`;
    BBStats.draw(el.querySelector('#bbStats'), S.base, S.res && S.res.after, { id: S.id, esc, tryGem: (gem, level) => put({ gem, level }) });
    if (hold) { const t = el.querySelector('#' + hold.id); if (t) { t.focus(); try { t.setSelectionRange(hold.a, hold.b); } catch (e) { /* number and search boxes */ } } }
  }

  const act = {
    start: () => open(S.code),
    paste: () => { const t = el.querySelector('#lvCode').value.trim(); if (!t) { S.error = 'Paste the code first.'; return draw(); } openPasted(t); },
    keep: () => commit('Keeping it…', () => BBEngine.apply(wire(S.basket))),
    undo: () => commit('Undoing…', () => BBEngine.undo()),
    reset: () => commit('Going back…', () => BBEngine.load(ctx.original(), contexts(), ctx.quests())),
    clear: () => { S.basket = []; S.options = null; S.itemText = ''; tryBasket(); },
    rank: rankNodes,
    copy: () => navigator.clipboard.writeText(S.code).then(() => ctx.toast('Code copied'), () => { S.error = "The browser didn't allow copying."; draw(); }),
  };
  // a first paste also becomes the character of the rest of the page
  async function openPasted(t) {
    try { await ctx.importCode(t); } catch (e) { S.error = e.message; return draw(); }
    if (ctx.code) open(ctx.code);
  }

  function onClick(e) {
    const b = e.target.closest('button'); if (!b || !S) return; const d = b.dataset;
    if (d.lv) return act[d.lv]();
    if (d.lvtab) { S.tab = d.lvtab; draw(); if (S.tab === 'tree') loadNodes(); return; }
    if (d.lvmode) { S.nodeMode = d.lvmode; S.rank = null; return draw(); }
    if (d.lvslot) { S.basket = S.basket.filter(c => c.item !== S.itemText); return put({ item: S.itemText, slot: d.lvslot, label: `${S.options.name} in ${slotName(d.lvslot)}` }); }
    if (d.lvoff) return put({ item: null, slot: d.lvoff, label: `${slotName(d.lvoff)} emptied` });
    if (d.lvdrop) { const [c] = S.basket.splice(+d.lvdrop, 1); if (c.item && c.item === S.itemText) { S.itemText = ''; S.options = null; } return tryBasket(); }
    if (d.lvnode) { S.rank = S.rank && S.rank.done < S.rank.total ? null : S.rank; return put(S.nodeMode === 'take' ? { take: [+d.lvnode] } : { refund: [+d.lvnode] }); }
    if (d.lvgem) {
      const gem = d.lvgem.split('-').map(Number), g = S.base.gems.find(g => g.group === gem[0] && g.index === gem[1]);
      const c = S.basket.find(c => c.gem && c.gem.join() === gem.join()) || {};
      return put({ gem, level: Math.max(1, (c.level || g.level) + +d.d) });
    }
    if (d.lvlevel) return put({ level: Math.max(1, Math.min(100, (S.basket.find(c => c.level && !c.gem) || S.base).level + +d.lvlevel)) });
  }
  let typing;
  function onInput(e) {
    const t = e.target; if (!S) return;
    if (t.id === 'lvItem') { clearTimeout(typing); const v = t.value; typing = setTimeout(() => { S.basket = S.basket.filter(c => !c.item || c.item !== S.itemText); tryItem(v); }, 250); }
    if (t.id === 'lvQ') { S.q = t.value; drawNodes(); }
  }
  function onChange(e) {
    const t = e.target; if (!S) return;
    if (t.dataset.lvquest) {
      const q = { ...ctx.quests(), [t.dataset.lvquest]: t.checked };
      ctx.saveQuests(q);
      return commit('Calculating…', () => BBEngine.setQuests(q));
    }
    if (!t.dataset.lvsup) return;
    const gem = t.dataset.lvsup.split('-').map(Number), g = S.base.gems.find(g => g.group === gem[0] && g.index === gem[1]);
    if (t.value.trim() && t.value.trim() !== g.name) put({ gem, name: t.value.trim() });
    else { S.basket = S.basket.filter(c => !(c.gem && c.gem.join() === gem.join())); tryBasket(); }
  }

  window.BBLive = {
    render(node, c) {
      ctx = c; esc = c.esc;
      if (node !== el) {
        el = node; el.addEventListener('click', onClick); el.addEventListener('input', onInput); el.addEventListener('change', onChange);
        el.addEventListener('toggle', e => { if (!S) return; if (e.target.dataset.lv === 'worn') S.worn = e.target.open; if (e.target.dataset.lv === 'quests') S.questsOpen = e.target.open; if (e.target.dataset.lv === 'all') S.allOpen = e.target.open; }, true);
      } else if (S && S.id === c.char.id && S.code === c.code) return;   // the page re-renders often; keep what is being typed
      el.style.display = c.char.engine ? '' : 'none';
      const wasOpen = S && S.id === c.char.id && S.base;
      if (S && S.id === c.char.id && S.code === c.code) return draw();
      S = fresh(); ++run;
      if (wasOpen && S.code) open(S.code); else draw();                  // a newly pasted code replaces the one that was open
    }
  };
})();
