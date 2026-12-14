# Build Book (Ryan's guide companion page)

Live page (private to Ryan): https://claude.ai/artifact/YVgxopRj5SuTKvGBX9oFqR
Artifact slug: `ff0cc068-9bfe-4540-a716-da3e7bb62460`

Two views:
- **Play**: pick a character, set its level, see what to do now, what to press, supports, passives, gear,
  and what unlocks next. Made for alt-tabbing (dark, large text, keys: left/right = level, 1/2 = character,
  L = library). Level is remembered per character in the browser.
- **Library**: every guide and road map, grouped by class, then ascendancy, with files in project files.

## Adding a guide or road map (every build thread does this)

All content is in `data.js`. The page code does not need changing.

1. Add an entry to `guides` (id, type `Guide` or `Road map`, title, build, asc, skill icon, forWho, date, url,
   files in project files). Set `old: true` on a replaced version.
2. For a character road map, also add an entry to `characters` with `stages`: level ranges `from`/`to`
   that cover 1-100 with no gaps, each with `do` (3-4 short steps), `press`, `supports`, `bar`, `passives`,
   `gear`, optional `play`. Take every line from the road map doc; don't add advice that isn't in it.
3. New ascendancy or skill: add its picture to `img/` (see below) and to `ascendancies`.
4. Republish only what changed: `edit_version` with `path: "data.js"` (small edits), or `publish_files`
   with the slug above and `data.js` plus any new `img/*.webp` (mode patch). Commit the same change here.

## Pictures

Artifact pages block remote images, so pictures ship as files. They come from poe2db's CDN
(`cdn.poe2db.tw`, blocked from the cloud container), fetched in the desktop browser pane:

- Ascendancy: `https://cdn.poe2db.tw/image/Art/2DArt/BaseClassIllustrations/<Name>Ascendancy.webp` (320 px)
- Class: `https://cdn.poe2db.tw/image/art/2dart/baseclassillustrations/<class>baseillustration.webp` (220 px)
- Skill icon: find it on `https://poe2db.tw/us/<Skill_Name>` (`skillicons/4k/*.webp`), save at 64 px

Method: on any poe2db.tw page, run JS that fetches each URL, draws it to a canvas at the target width and
returns `canvas.toDataURL('image/webp', 0.75)` for all of them in one object. A result over ~100 KB is saved
to a file in the container automatically; decode the base64 from that file. Never retype base64.
Art is GGG's; the page footer says it is fan-made and not affiliated.
