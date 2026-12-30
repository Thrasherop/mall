# The Stables: models of a card horse, and the collection

Two rooms behind one shopfront. In the first, models of the same horse by different AI models appear above two holographic pads. In the second, each of the 55 horses of the collection has a pedestal, and a finished one stands on it. Everything comes from `public/horses`; the room itself is never edited for it.

## Adding an attempt

One folder in `public/horses/attempts/`, named with small letters, digits, dots and dashes:

| | |
|---|---|
| `attempt.json` | Who made it and what came of it, see below |
| `<name>.glb` | A light model: at most 6 MB, about 100,000 triangles, 1 unit at its longest, standing on y = 0, plain clay without textures |
| `<name>.webp` | A picture of it with the same name, 720 pixels wide, for phones and the information panel |

```json
{ "model": "Name of the model", "level": "High", "level_source": "how sure that is", "where": "The program it ran in",
  "started": "2026-12-11", "ended": "2026-12-12", "task": "The job, in a sentence or two.",
  "horses": [ { "name": "Dust Bunny", "verdict": "approved",
                "versions": [ { "file": "dust-bunny-r1.glb", "label": "First version", "done": "2026-12-11", "round": 1 },
                              { "file": "dust-bunny-r2.glb", "label": "R2: head further forward", "done": "2026-12-11", "round": 2, "final": true } ] } ],
  "feedback": ["What the owner said, if it may be public"], "notes": ["Anything else"] }
```

`model`, `started`, `task` and `horses` are needed; leave out whatever isn't known. The build stops if a file is missing, a name isn't in the list, or the text names a private place such as a folder on somebody's computer.

The lists at the pads, the pairs under "Side by side" and first draft against final come from these folders.

## Finishing a horse

A horse stands on its pedestal as soon as an attempt has it with `"verdict": "approved"`; its `final` version is the one that's shown. With several, the latest. So: change the verdict, build, done. For a folder that should fill pedestals but not appear at the pads, add `"benchmark": false`.

`collection.json` has the names in the order of the pedestals, what each horse is and its coat. `centre` is the one at the end of the aisle.

## What gets loaded

A model is fetched when someone picks it, or comes within 8 m of its pedestal, and let go again from 13 m on. The first pair on the pads is fetched when someone walks in.
