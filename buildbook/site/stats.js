/* Stats screen of the Live numbers card: Path of Building's numbers as pictures.
     BBStats.draw(node, before, after, { esc, tryGem(gem, level) })
   before/after = engine snapshots; after is missing when nothing is being tried. Solid = the build on screen
   (after when there is one), dashed = what the character has now. Toughness uses the "maps" context, damage "boss". */
(() => {
  const TYPES = ['Physical', 'Chaos', 'Fire', 'Cold', 'Lightning'], MAPS = s => s.contexts.maps, BOSS = s => s.contexts.boss;
  const SPLIT = ['Physical', 'Fire', 'Cold', 'Lightning', 'Chaos'];
  const n0 = v => Math.round(v).toLocaleString('en-US');
  const view = { type: 'Physical', hit: null };   // what the player picked; kept between redraws
  let node, a, b, opt, max;

  /* What one hit does. PoE2 armour: a hit of size h is reduced by A / (A + 10h), 90% at most, then resistance.
     The result is scaled so a hit of exactly PoB's "maximum hit" empties PoB's hit pool: other "less damage taken"
     effects and Mind Over Matter are then included without modelling them one by one. */
  function through(t, h) {
    const cut = h > 0 ? 1 - Math.min(0.9, t.armour / (t.armour + 10 * h)) : 1;
    return h * cut * (1 - ((t.res || 0) - (t.pen || 0)) / 100);
  }
  function land(s, type, h) {
    const m = MAPS(s), t = m.types[type];
    if (!t.maxHit || !isFinite(t.maxHit)) return { taken: 0, life: m.life, es: m.es, dead: false };
    const taken = through(t, h) * t.pool / through(t, t.maxHit);
    const drain = type === 'Chaos' ? 2 : 1;                       // chaos strips energy shield at double rate
    const shield = Math.min(m.es / drain, t.pool);               // part of the pool that is energy shield
    const onShield = Math.min(taken, shield), lifePool = Math.max(1, t.pool - shield);
    return { taken, es: m.es - onShield * drain, life: m.life * Math.max(0, 1 - (taken - onShield) / lifePool), dead: taken >= t.pool };
  }
  const back = (m, t) => Math.min(m.life, Math.max(0, m.heal.LifeRegenRecovery || 0) * t)
    + Math.min(m.es, Math.max(0, t - (m.heal.EnergyShieldRechargeDelay || 0)) * (m.heal.EnergyShieldRecharge || 0));
  const time = s => !isFinite(s) ? 'never' : s >= 90 ? `${Math.round(s / 60)} minutes` : `${Math.max(1, Math.round(s))} seconds`;
  const ceil = (v, step) => Math.ceil(v / step) * step;
  const differ = (x, y) => y != null && Math.round(x) !== Math.round(y);

  function hits(now) {
    const at = v => Math.min(100, v / max * 100);
    return TYPES.map(t => {
      const v = MAPS(now).types[t].maxHit, old = b && MAPS(a).types[t].maxHit;
      return `<button class="bsRow" data-bstype="${t}"><span class="bsN">${t}<small></small></span><span class="bsTr"><span class="bsBar" style="width:${v ? at(v) : 100}%;background:var(--bs${t})"></span>
        <span class="bsV" style="left:${v ? at(b && old ? Math.max(v, old) : v) : 0}%">${v ? n0(v) : 'No limit'}</span>${old && differ(v, old) ? `<span class="bsGh" style="left:${at(old)}%"></span>` : ''}</span></button>`;
    }).join('');
  }
  const GLOBE = `<svg viewBox="0 0 330 330" role="img" aria-label="Life globe after the hit"><defs><clipPath id="bsC"><circle cx="165" cy="165" r="118"/></clipPath>
      <linearGradient id="bsL" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#a5382d"/><stop offset="1" stop-color="#3d0d0b"/></linearGradient>
      <radialGradient id="bsG" cx=".36" cy=".26" r=".8"><stop offset="0" stop-color="#fff" stop-opacity=".2"/><stop offset=".34" stop-color="#fff" stop-opacity=".03"/><stop offset=".72" stop-color="#000" stop-opacity=".12"/><stop offset="1" stop-color="#000" stop-opacity=".66"/></radialGradient>
      <linearGradient id="bsB" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#b89b68"/><stop offset=".45" stop-color="#5f4a2c"/><stop offset="1" stop-color="#2a1f13"/></linearGradient></defs>
      <circle cx="165" cy="165" r="124" fill="#100b09" stroke="url(#bsB)" stroke-width="10"/>
      <g clip-path="url(#bsC)"><g id="bsLiq"><path d="M-40 47 Q0 39 47 47 T165 47 T283 47 T401 47 V340 H-40Z" fill="url(#bsL)"/><path d="M-40 47 Q0 39 47 47 T165 47 T283 47 T401 47" fill="none" stroke="#c9796b" stroke-width="2" opacity=".7"/></g></g>
      <circle cx="165" cy="165" r="118" fill="url(#bsG)"/><circle cx="165" cy="165" r="144" fill="none" stroke="#1c2327" stroke-width="9"/>
      <circle id="bsEs" cx="165" cy="165" r="144" fill="none" stroke="#86a9b8" stroke-width="9" stroke-dasharray="904.8" transform="rotate(-90 165 165)"/>
      <text id="bsNum" x="165" y="172" text-anchor="middle"></text><text id="bsSub" x="165" y="200" text-anchor="middle"></text></svg>`;

  // Only this part follows the slider
  function showHit() {
    const now = b || a, $ = id => node.querySelector('#' + id), m = MAPS(now), r = land(now, view.type, view.hit);
    node.querySelectorAll('.bsRow').forEach(x => {
      const dead = land(now, x.dataset.bstype, view.hit).dead;
      x.setAttribute('aria-pressed', x.dataset.bstype === view.type); x.classList.toggle('dead', dead);
      x.querySelector('small').textContent = dead ? 'Kills you' : 'You live';
    });
    $('bsLine').style.left = view.hit / max * 100 + '%'; $('bsSize').textContent = 'Hit size: ' + n0(view.hit);
    $('bsLiq').style.transform = `translateY(${(1 - (r.dead ? 0 : r.life / m.life)) * 245}px)`;
    $('bsEs').style.strokeDashoffset = 904.8 * (1 - (m.es ? r.es / m.es : 0));
    $('bsNum').textContent = r.dead ? 0 : n0(r.life);
    $('bsSub').textContent = !m.es ? 'life' : r.es >= 1 ? `life, ${n0(r.es)} shield` : 'life, no shield left';
    $('bsVd').className = 'bsVd' + (r.dead ? ' no' : '');
    $('bsVd').textContent = r.dead ? `Dead by ${n0(Math.max(1, r.taken - m.types[view.type].pool))}` : r.taken < 1 ? 'No damage taken' : `You live with ${n0(r.life + r.es)} left`;
    let s = `${n0(r.taken)} gets through your ${view.type === 'Physical' ? 'armour' : 'armour and resistance'}.`;
    if (b) { const was = land(a, view.type, view.hit).dead; s += was === r.dead ? '' : was ? ' Without the change it would kill you.' : ' Without the change you would live.'; }
    $('bsWhy').textContent = s;
  }

  function resistances(now) {
    return ['Fire', 'Cold', 'Lightning', 'Chaos'].map(t => {
      const x = MAPS(now).types[t], cap = Math.max(75, x.res), spare = x.resTotal - cap, k = v => Math.max(0, Math.min(100, v)), old = b && MAPS(a).types[t].resTotal;
      return `<div class="bsTube"><div class="g"><i style="height:${k(x.res)}%;background:var(--bs${t})"></i>${spare > 0 ? `<i class="sp" style="bottom:${cap}%;height:${k(cap + spare) - cap}%;background-color:var(--bs${t})"></i>` : ''}<u style="bottom:${cap}%"></u>${differ(x.resTotal, old) ? `<s style="bottom:${k(old)}%"></s>` : ''}</div>
        <b>${x.res}%</b><em>${t}</em><em class="${spare < 0 || (spare < 5 && t !== 'Chaos') ? 'bad' : ''}">${spare < 0 ? `${-spare} short of ${cap}` : spare ? `${spare} spare` : 'none spare'}</em>${differ(x.resTotal, old) ? `<em>${x.resTotal > old ? '+' : '−'}${Math.abs(x.resTotal - old)}</em>` : ''}</div>`;
    }).join('');
  }

  function healing() {
    const el = node.querySelector('#bsHeal'), W = el.clientWidth, H = el.clientHeight; if (!W) return;
    const now = MAPS(b || a), old = b && MAPS(a), L = 46, R = 8, T = 16, B = 26, top = Math.max(now.life + now.es, old ? old.life + old.es : 0);
    const step = [100, 250, 500, 1000, 2000, 2500, 5000, 10000].find(s => top / s <= 4.5) || 20000, Y = ceil(top, step);
    const x = t => L + t / 60 * (W - L - R), y = v => H - B - v / Y * (H - B - T);
    const line = m => Array.from({ length: 121 }, (_, i) => `${i ? 'L' : 'M'}${x(i / 2).toFixed(1)} ${y(back(m, i / 2)).toFixed(1)}`).join('');
    const moved = old && [15, 30, 60].some(t => differ(back(now, t), back(old, t)));
    let s = ''; for (let v = 0; v <= Y; v += step) s += `<line class="gr" x1="${L}" x2="${W - R}" y1="${y(v)}" y2="${y(v)}"/><text x="${L - 8}" y="${y(v) + 4}" text-anchor="end">${n0(v)}</text>`;
    el.innerHTML = s + [0, 15, 30, 45, 60].map(t => `<text x="${x(t)}" y="${H - 6}" text-anchor="${t === 60 ? 'end' : 'middle'}">${t}s</text>`).join('')
      + `<path class="fill" d="${line(now)}L${x(60)} ${y(0)}L${x(0)} ${y(0)}Z"/>${moved ? `<path class="old" d="${line(old)}"/>` : ''}<path class="now" d="${line(now)}"/><line class="xh" y1="${T}" y2="${H - B}"/>`;
    const tip = node.querySelector('#bsTip'), xh = el.querySelector('.xh');
    el.onpointermove = e => {
      const t = Math.max(0, Math.min(60, (e.clientX - el.getBoundingClientRect().left - L) / (W - L - R) * 60));
      xh.setAttribute('x1', x(t)); xh.setAttribute('x2', x(t)); xh.style.opacity = 1; tip.style.display = 'block';
      tip.textContent = `After ${Math.round(t)}s: ${n0(back(now, t))}${moved ? ` (${n0(back(old, t))} without the change)` : ''}`;
      tip.style.left = Math.min(x(t) + 10, W - tip.offsetWidth) + 'px';
    };
    el.onpointerleave = () => { tip.style.display = 'none'; xh.style.opacity = 0; };
  }
  function healWords(now) {
    const m = MAPS(now), h = m.heal, full = s => MAPS(s).life / Math.max(0, MAPS(s).heal.LifeRegenRecovery || 0), w = time(full(now)), o = b && time(full(a));
    const extra = [h.LifeLeechGainRate > 0 && `${n0(h.LifeLeechGainRate)} from leech`, h.LifeOnHitRate > 0 && `${n0(h.LifeOnHitRate)} from life on hit`].filter(Boolean);
    const lead = h.LifeRegenRecovery < 0 ? `You lose <b>${n0(-h.LifeRegenRecovery)} life a second</b> to your own effects` : `Regeneration alone, empty to full life: <b>${w}</b>`;
    return `${lead}${o && o !== w ? ` (now: ${o})` : ''}.${m.es ? ` Energy shield starts after ${(h.EnergyShieldRechargeDelay || 0).toFixed(1)} seconds without damage.` : ''}${extra.length ? ` While hitting you also get ${extra.join(' and ')} a second, not drawn here.` : ''}`;
  }

  function damage(now) {
    const n = BOSS(now), o = b && BOSS(a), names = [n.main, ...Object.keys(n.dps).filter(k => k !== n.main).sort()], v = (c, k) => k === c.main ? c.mainDps : c.dps[k];
    const top = Math.max(1, ...names.flatMap(k => [v(n, k) || 0, (o && v(o, k)) || 0])) * 1.04, sum = SPLIT.reduce((s, t) => s + ((n.split || {})[t] || 0), 0);
    const parts = SPLIT.filter(t => sum && n.split[t] / sum >= 0.005).sort((p, q) => n.split[q] - n.split[p]);
    return names.map(k => { const d = v(n, k) || 0, w = o && v(o, k);
      return `<div class="bsSk"><div><span>${opt.esc(k)}</span><b>${n0(d)}${differ(d, w) && w ? ` <em class="${d > w ? 'up' : 'dn'}">${d > w ? '+' : '−'}${Math.abs((d / w - 1) * 100).toFixed(1)}%</em>` : ''}</b></div>
        <div class="bsTr"><span class="bsBar" style="width:${d / top * 100}%"></span>${differ(d, w) ? `<span class="bsGh" style="left:${w / top * 100}%"></span>` : ''}</div></div>`; }).join('')
      + (parts.length ? `<p class="bsOf">What ${opt.esc(n.main)}'s hits are made of</p><div class="bsMix">${parts.map(t => `<i style="flex:${n.split[t]};background:var(--bs${t})"></i>`).join('')}</div>
        <div class="bsKey">${parts.map(t => `<span><i style="background:var(--bs${t})"></i>${t} ${Math.round(n.split[t] / sum * 100)}%</span>`).join('')}</div>` : '');
  }

  function gems() {
    const list = a.gems.filter(g => !g.support && !g.fromItem && g.enabled && g.usableLevel > g.level);
    if (!list.length) return '';
    return `<section class="wide"><h4>Gems you could level up</h4><p>Each block is a level, up to the highest your character level allows. Try one to see what it does.</p><div class="bsGems">${list.map(g =>
      `<div class="bsGem"><span>${opt.esc(g.name)}<small>${g.level} of ${g.usableLevel}</small></span><span class="pips">${Array.from({ length: g.usableLevel }, (_, i) => `<i${i < g.level ? '' : ' class="miss"'}></i>`).join('')}</span><button class="btn" data-bsgem="${g.group}-${g.index}-${g.usableLevel}">Try ${g.usableLevel}</button></div>`).join('')}</div></section>`;
  }

  function onClick(e) {
    const t = e.target.closest('button'); if (!t) return;
    if (t.dataset.bstype) { view.type = t.dataset.bstype; showHit(); }
    if (t.dataset.bsgem) { const [g, i, l] = t.dataset.bsgem.split('-').map(Number); opt.tryGem([g, i], l); }
  }

  window.BBStats = {
    draw(el, before, after, options) {
      if (el !== node) {
        if (watch) watch.disconnect();
        node = el; node.addEventListener('click', onClick);
        node.addEventListener('input', e => { if (e.target.id === 'bsHit') { view.hit = +e.target.value; showHit(); } });
      }
      a = before; b = after; opt = options;
      const now = b || a, most = Math.max(...[a, b].filter(Boolean).flatMap(s => TYPES.map(t => MAPS(s).types[t].maxHit || 0)));
      const step = most > 8000 ? 1000 : most > 800 ? 100 : 10;
      max = ceil(most * 1.2 || 1000, step);
      const weak = Math.min(...TYPES.map(t => MAPS(a).types[t].maxHit || Infinity));
      if (view.hit == null || view.id !== options.id) { view.id = options.id; view.hit = ceil(weak * 0.8, step / 10); }   // open on a hit that hurts
      view.hit = Math.min(view.hit, max);
      const low = Math.min(...TYPES.map(t => MAPS(now).types[t].maxHit || Infinity)), thin = TYPES.filter(t => (MAPS(now).types[t].maxHit || Infinity) <= low * 1.1);
      node.innerHTML = `${b ? '<p class="bsNote">You are looking at the change you are trying. Dashed lines are what you have now.</p>' : ''}<section class="bsHero"><div><h4>${thin.length === TYPES.length ? 'Every damage type hits you about as hard' : `${thin.map((t, i) => i ? t.toLowerCase() : t).join(' and ')} hits are your weak spot`}</h4>
          <p>Bars show the biggest single hit you survive. Drag the hit, and pick a type to see it land.</p>
          <div class="bsPlot">${hits(now)}<div class="bsOver"><i id="bsLine"></i></div></div>
          <div class="bsSl"><input type="range" id="bsHit" min="0" max="${max}" step="${step / 10}" value="${view.hit}" aria-label="Size of the hit before your defences"><label for="bsHit"><span id="bsSize"></span><span>${n0(max)}</span></label></div></div>
        <div class="bsGlobe">${GLOBE}<p id="bsVd" aria-live="polite"></p><p id="bsWhy"></p></div></section>
        <section><h4>Resistances</h4><p>White line: your cap. Striped: spare you can lose in a swap.</p><div class="bsTubes">${resistances(now)}</div></section>
        <section><h4>Damage per second</h4><p>Against a pinnacle boss. You use one at a time, so don't add them up.</p>${damage(now)}</section>
        <section class="wide"><h4>How fast you heal</h4><p>${healWords(now)}</p><div class="bsTl"><svg id="bsHeal" role="img" aria-label="Life and energy shield coming back over 60 seconds"></svg><span id="bsTip"></span></div></section>
        ${gems()}`;
      showHit(); healing(); watch.observe(node);
    }
  };
  const watch = new ResizeObserver(() => { if (node && node.isConnected) healing(); });
})();
