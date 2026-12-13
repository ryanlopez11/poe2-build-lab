// Paste-in snippets for the Claude desktop app's built-in browser pane (javascript_tool).
// curl/WebFetch get a Cloudflare page or an empty app shell from poe.ninja, so scraping
// happens in the pane. Wait ~2.5 s after navigation before running these (the page is a SPA).
// Selectors were last checked on 2026-12-13. If poe.ninja changes layout, fix them here.

// 1) On a build list page (https://poe.ninja/poe2/builds/<league>?class=<Ascendancy>[&skills=...]):
//    returns the "Found N characters" count, the class share text, and character page links in ladder order.
(() => {
  const text = document.body.innerText;
  const found = (text.match(/Found\s+([\d,]+)\s+characters/i) || [])[1];
  const links = [...document.querySelectorAll('a[href*="/character/"]')]
    .map(a => a.href).filter((h, i, all) => all.indexOf(h) === i);
  return JSON.stringify({ found: found && Number(found.replace(/,/g, '')), links: links.slice(0, 50) });
})();

// 2) On one character page: returns one snapshot entry. The PoB code is the input whose
//    value is longer than 200 characters. Also decodes it in-page as a sanity check.
(async () => {
  const input = [...document.querySelectorAll('input, textarea')].find(e => (e.value || '').length > 200);
  if (!input) return 'NO_CODE_FOUND';
  const code = input.value.trim();
  const b64 = code.replace(/-/g, '+').replace(/_/g, '/');
  const bytes = Uint8Array.from(atob(b64 + '='.repeat((4 - b64.length % 4) % 4)), c => c.charCodeAt(0));
  const xml = await new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream('deflate'))).text();
  const doc = new DOMParser().parseFromString(xml, 'text/xml');
  const b = doc.querySelector('Build');
  const parts = location.pathname.split('/');            // .../character/<account>/<name>
  return JSON.stringify({
    name: decodeURIComponent(parts[parts.length - 1]),
    account: decodeURIComponent(parts[parts.length - 2]),
    level: Number(b.getAttribute('level')),
    ascendancy: b.getAttribute('ascendClassName'),
    mainSkill: (() => { const g = doc.querySelectorAll('Skills Skill')[Number(b.getAttribute('mainSocketGroup')) - 1];
                        return g && g.querySelector('Gem') && g.querySelector('Gem').getAttribute('nameSpec'); })(),
    ninjaDps: Number((doc.querySelector('PlayerStat[stat="CombinedDPS"]') || {getAttribute: () => 0}).getAttribute('value')),
    url: location.href,
    code,
  });
})();
