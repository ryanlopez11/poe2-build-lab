// svg2png.js: render an SVG file to PNG at its own size with the pre-installed Chromium.
// Usage: node tools/svg2png.js in.svg out.png [scale]
const { chromium } = require('playwright'); const fs = require('fs');
(async () => {
  const [inp, outp, sc] = process.argv.slice(2);
  const svg = fs.readFileSync(inp, 'utf8');
  const w = +svg.match(/width="(\d+)/)[1], h = +svg.match(/height="(\d+)/)[1];
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: +(sc || 1) });
  await p.setContent(`<html><body style="margin:0;background:#120f0d">${svg}</body></html>`);
  await p.screenshot({ path: outp, clip: { x: 0, y: 0, width: w, height: h } });
  await b.close();
})();
