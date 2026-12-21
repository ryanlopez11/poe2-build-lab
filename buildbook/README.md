# Build Book (public guide site + installable app)

A static site for Ryan and his friends: every guide and road map as in-app pages, sorted by class and
ascendancy, plus a "Play" view that shows what to do at your level. Installable as an app (PWA), works
offline, and picks up new content automatically on the next open.

- Source: `src/library.js` (classes, ascendancies, guide list, level-by-level road map stages)
  and `src/guides/<id>.md` (guide text).
- Build: `node build.mjs` writes `site/content.json`, `site/version.json` and bumps the service worker cache.
- Site: everything in `site/` is what gets published (index.html, sw.js, manifest, icons, img/, files/).
- Published to https://ryanlopez11.github.io/poe2-build-lab/ by `.github/workflows/pages.yml` on every push to
  `main` that touches `buildbook/` (repo is public; Pages source = GitHub Actions). Friends' apps update on their next open.

## Adding a guide or road map (every build thread does this)

1. Export the guide doc to markdown: `src/guides/<id>.md`. Read it with the Docs tools; a large read is saved
   to a file in the container, and `x2md.py`-style conversion (buildbook/x2md.py) turns the XML into markdown.
   Replace "project files" wording with "the Files box", and links to claude.ai docs with `#g-<id>`.
2. Add the entry to `guides` in `src/library.js`, and its downloads to `DL` in `build.mjs`
   (copy the files into `site/files/<build>/`).
3. Road map with levels: add a `characters` entry whose `stages` cover levels 1-100 with no gaps. Every line
   comes from the road map doc.
4. New ascendancy or skill picture: see Pictures. `node build.mjs`, test locally
   (`cd site && python3 -m http.server`), commit, merge to main (the workflow deploys).

Charts and diagrams embedded in docs are not carried over (the converter skips embeds); put the key numbers
in a table if they matter.

## Pictures

From poe2db's CDN (`cdn.poe2db.tw`, blocked from the cloud container), fetched in the desktop browser pane:
- Ascendancy: `https://cdn.poe2db.tw/image/Art/2DArt/BaseClassIllustrations/<Name>Ascendancy.webp` (320 px)
- Class: `https://cdn.poe2db.tw/image/art/2dart/baseclassillustrations/<class>baseillustration.webp` (220 px)
- Skill icon: on `https://poe2db.tw/us/<Skill_Name>` (`skillicons/4k/*.webp`), 64 px

On any poe2db.tw page, run JS that fetches each URL, draws it on a canvas at the target width and returns
`canvas.toDataURL('image/webp', 0.75)` for all of them in one object. A result over ~100 KB is saved to a file
in the container; decode the base64 from that file. Never retype base64. Art is GGG's; the footer says the
site is fan-made and not affiliated.

## Gear road map card (Play view)

`src/buy/<character id>.md` (optional): a "what to buy next" card shown near the bottom of that
character's Play view, rendered with the guide markdown renderer. Put PoB numbers from the
character's current code and instant-buyout trade links (`?q=` JSON, status `securable`) in it,
tag every claim, and run `python3 tools/guidecheck.py src/buy/<id>.md` before publishing.
