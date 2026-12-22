// Build Book site builder: node build.mjs  ->  site/content.json
import fs from 'fs';
import vm from 'vm';
const ctx = { window: {} }; vm.createContext(ctx);
vm.runInContext(fs.readFileSync('src/library.js', 'utf8'), ctx);
const L = ctx.window.LIBRARY;

// downloadable files per guide (folder under site/files/)
const F = (dir, names) => names.map(n => ({ name: n, url: `files/${dir}/${encodeURIComponent(n).replace(/\(/g, '%28').replace(/\)/g, '%29')}` }));
const fbo = 'flame-breath-oracle', gem = 'flameblast-gemling', msw = 'minion-spirit-walker';
const DL = {
  fbo: F(fbo, ['Flame Breath Oracle 1-Leveling.filter', 'Flame Breath Oracle 2-EarlyMaps.filter', 'Flame Breath Oracle 3-Endgame.filter', 'flame-breath-oracle-pob-code.txt']),
  grisst: F(fbo, ['Flame Breath Oracle (Grisst).build', 'Flame Breath Oracle 1-Leveling.filter', 'fbo-target-tree-pob-code.txt', 'Grisst passive tree in order.png']),
  mapping: F(fbo, ['Flame Breath Oracle 2-EarlyMaps.filter']),
  genesis: F(fbo, ['genesis-amulet.png', 'genesis-ring.png', 'genesis-belt.png']),
  wyvern: [],
  gemling: F(gem, ['Flameblast Ignite Gemling.build', 'Flameblast Gemling 1-Leveling.filter', 'Flameblast Gemling 2-EarlyMaps.filter', 'Flameblast Gemling 3-Endgame.filter', 'flameblast-gemling-pob-code (optimised tree).txt', 'flameblast-gemling-pob-code (ladder player tree).txt', 'Gemling passive tree in order.png']),
  friend: F(gem, ['Flameblast Ignite Gemling.build', 'Flameblast Gemling 1-Leveling.filter', 'Gemling passive tree in order.png']),
  spiritwalker: F(msw, ['Minion Army Spirit Walker (friend).build', 'Minion Spirit Walker 1-Leveling.filter', 'Minion Spirit Walker 2-EarlyMaps.filter', 'Minion Spirit Walker 3-Endgame.filter', 'Spirit Walker passive tree in order.png']),
  meatloaf: F('meatloaf', ['Meatloaf Cyclone Duelist.build', 'Meatloaf Cyclone 1-Leveling.filter', 'Meatloaf Cyclone 2-EarlyMaps.filter', 'Meatloaf Cyclone 3-Endgame.filter', 'meatloaf-pob-code (finished build, top gear).txt', 'meatloaf-pob-code (budget rares).txt', 'Meatloaf passive tree in order.png']),
  tactician: F('crossbow-tactician', ['Crossbow Tactician 1.0 (NeverSink Regular).filter'])
};
for (const list of Object.values(DL)) for (const f of list) if (!fs.existsSync('site/' + decodeURIComponent(f.url))) throw new Error('missing ' + f.url);

const ART = { RkvE28pTVdgW4hGFDmVHKL: 'fbo', ErkbjJGp6n6xPH6HzUZxPd: 'gemling', '4J1B1yqpJY3GeQdiyfgqSm': 'grisst', GuPATKicQ6rnr5pceGR3eR: 'friend', '53pLDkc7XSPQ1mawhmaNYT': 'wyvern', YWNGb5MLDkSBxnmLM1t4gb: 'tactician' };
const FIX = [
  [' from the project files, folder **buildplanner/**', ' (download it from the Files box at the top of this page)'],
  [' They are in the project files under filters/flame-breath-oracle/.', ' Download them from the Files box at the top of this page.'],
  [' in the project files (filters/flame-breath-oracle/)', ''],
  [' in the project files (grisst/)', ''],
  [' Ladder snapshot and tools: repository poe2-build-lab, branch claude/project-thread-0fvlo1.', '']
];

function md(id) {
  let s = fs.readFileSync(`src/guides/${id}.md`, 'utf8');
  s = s.replace(/^# .*\n+/, '').replace(/^\d{4}-\d\d-\d\d ·\s*\n+/, '');           // title + byline shown by the app
  s = s.replace(/https:\/\/claude\.ai\/artifact\/([\w]+)/g, (m, k) => ART[k] ? '#g-' + ART[k] : m);
  for (const [a, b] of FIX) s = s.split(a).join(b);
  for (const f of DL[id] || []) s = s.split(f.name).join(`[${f.name}](${f.url})`).split(`[[${f.name}](${f.url})](${f.url})`).join(`[${f.name}](${f.url})`);
  if (/project files|claude\.ai\/artifact/.test(s)) console.warn('check leftovers in', id);
  return s;
}

const guides = L.guides.filter(g => !g.old).map(g => {
  const { url, files, ...rest } = g;
  return { ...rest, files: DL[g.id], body: md(g.id) };
});
// Live numbers card: which ranking profile each character is scored with (src/engine.json)
const ENG = JSON.parse(fs.readFileSync('src/engine.json', 'utf8'));
const engine = id => {
  if (!ENG[id]) return null;
  const { name, skills, mechanics, defense, config, fight } = JSON.parse(fs.readFileSync('../' + ENG[id].profile, 'utf8'));
  return { name, skills, mechanics, defense, config, fight, show: ENG[id].show };
};
const characters = L.characters.map(c => {
  const planner = DL[c.roadmap][0], tree = DL[c.roadmap].find(f => /passive tree in order/.test(f.name));
  // [point, level] pairs from the planner file, so the Play view can say "you're about up to point N"
  const pts = JSON.parse(fs.readFileSync('site/' + decodeURIComponent(planner.url), 'utf8')).passives
    .map(p => (p.additional_text || '').match(/Point (\d+)\D+level (\d+)/)).filter(Boolean).map(m => [+m[1], +m[2]]);
  return { ...c, engine: engine(c.id), planner, filter: DL[c.roadmap][1],
    tree: tree ? { full: tree.url, web: tree.url.replace(/[^/]+$/, 'web-tree.webp'), pts } : null,
    // Gear upgrades card: tools/gearcard.py output, if this character has one
    gear: fs.existsSync(`src/gear/${c.id}.json`) ? JSON.parse(fs.readFileSync(`src/gear/${c.id}.json`, 'utf8')) : null,
    // Gear shopping road map (markdown with trade links), if this character has one
    buy: fs.existsSync(`src/buy/${c.id}.md`) ? fs.readFileSync(`src/buy/${c.id}.md`, 'utf8') : null };
});
const version = new Date().toISOString().replace(/[-:]/g, '').slice(0, 13);
const gems = JSON.parse(fs.readFileSync('src/gems.json', 'utf8'));   // from PoB src/Data/Gems.lua: name -> 1 if support
// armour base -> [armour, evasion, ES] (statweights.lua via gearcard.py --bases-out), for Compare-an-item on imported items
const bases = fs.existsSync('src/gear/bases.json') ? JSON.parse(fs.readFileSync('src/gear/bases.json', 'utf8')) : {};
const out = { version, updated: L.updated, classes: L.classes, ascendancies: L.ascendancies, quests: L.quests || [], guides, characters, gems, bases };
fs.writeFileSync('site/content.json', JSON.stringify(out));
fs.writeFileSync('site/version.json', JSON.stringify({ version }));
// bump the service worker cache name so installed apps pick up new files
const sw = fs.readFileSync('site/sw.js', 'utf8').replace(/const V = '[^']*'/, `const V = '${version}'`);
fs.writeFileSync('site/sw.js', sw);
console.log('content.json', (fs.statSync('site/content.json').size / 1024).toFixed(0) + ' KB', 'version', version, guides.length, 'guides');
