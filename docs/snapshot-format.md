# Ladder snapshot format (schema 1)

One JSON file per scrape, committed under `snapshots/`, named
`<YYYY-MM-DD>-<league>-<class>[-<skill>].json`.

```json
{
  "schema": 1,
  "capturedAt": "2026-12-13T20:00:00Z",          // UTC time of the scrape
  "league": "conquerorsofwraeclast",
  "gamePatch": "1.0 (Conquerors of Wraeclast)",   // copied from versions.lock at creation
  "source": "https://poe.ninja/poe2/builds/conquerorsofwraeclast?class=Tactician",
  "filter": { "class": "Tactician", "skills": null },
  "foundCharacters": 4120,                         // poe.ninja "Found N characters"
  "notes": "free text: anything odd seen while scraping",
  "characters": [
    {
      "rank": 1,                  // order on poe.ninja when scraped
      "name": "SomeChar",
      "account": "someone#1234",
      "level": 96,
      "ascendancy": "Tactician",
      "mainSkill": "Explosive Shot",
      "ninjaDps": 1234567,        // the exporter's own number, kept for comparison only
      "url": "https://poe.ninja/poe2/builds/.../character/...",
      "code": "eNrtPV...",       // full PoB export code
      "scoreSkills": ["Explosive Shot", "Galvanic Shards"]   // optional: skills to score instead of the main skill
    }
  ]
}
```

Which PoB version evaluated a snapshot is recorded in every `eval.json` (`versions` field) and at the
top of every ranking, not in the snapshot, because the same snapshot can be re-evaluated after a PoB update.

Workflow: `tools/ninja_extract.js` snippet 1 on the list page, snippet 2 on each character page,
save the entries as a JSON list, then `python3 tools/snapshot.py import SNAP.json chars.json`.
