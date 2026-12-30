# The Stables: models of a card horse, and the collection

Two rooms behind one shopfront. In the first, models of the same horse by different AI models appear above two holographic pads. In the second, each of the 55 horses of the collection has a pedestal, and every one that has been sculpted stands on it, painted. Everything comes from `public/horses`; the room itself is never edited for it.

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

## Putting a horse on its pedestal, or a newer round of it

Two things, every time:

1. **The model** into `public/horses/pedestals/`, named after the horse and the round: `joan-of-arc-r5.glb` (small letters, dashes for spaces, no apostrophes). A light one of about 100,000 triangles and at most 6 MB, 1 unit at its longest, standing on y = 0, painted. Delete the older round.
2. **Its line** in `public/horses/pedestals.json`: `{ "name": "Joan of Arc", "round": 5, "status": "review" }`

Then build. The build stops if the file is missing or too heavy, and says which old ones can go.

| `status` | Pedestal | Means |
|---|---|---|
| `review` | blue | still needs sign-off |
| `approved` | shiny gold | signed off |

Always the best version so far: nobody has to wait for the sign-off to see a horse. "by" at the top says who sculpted them; a line can have a `"by"` of its own. Horses without a line have an empty pedestal.

`collection.json` has the names in the order of the pedestals, what each horse is and its coat. `centre` is the one at the end of the aisle.

## The close look and the notes

E at a pedestal opens the horse in the page (`site/horses/view.js`): it turns with the mouse, zooms with the wheel, and can be shown painted or plain grey, which is the same model without its paint. The plain page has the same thing, for phones and tablets.

Notes and verdicts are kept in the visitor's browser (`site/horses/notes.js`). A **reviewer** comes with a private link, `/horses/#review=<key>`, and has them saved in the mall as they type, on all their devices; notes written before that go along. The owner makes links with `./db link <name>` on the server (see [deploy/README.md](../deploy/README.md)). The part after `#` never reaches a server's log. The page says "Saved", or "Not saved yet" while the mall can't be reached; then the note waits in the browser and goes out by itself. If someone wrote about the same horse on two devices without a connection, the page shows both and asks. Nothing is ever replaced unseen, and [mall-db](https://github.com/Thrasherop/mall-db) keeps the older versions.

Everyone else's notes stay in their browser until they download them at the front of the room or on the plain page. Clearing the browser's data deletes them. A note belongs to the round it was written on: when a newer one stands there, it is shown as being about the earlier one.

The download, and `mall-db/export/horse-notes.json` on the server, which also says `"by"` whom each note is and has a time in `made`:

```json
{ "made": "2026-12-29", "notes": [ { "horse": "Sophia", "round": 4, "verdict": "changes", "note": "Ears a little shorter.", "date": "2026-12-29" } ] }
```

`verdict` is `"approved"`, `"changes"` or `null`. Every horse with a note or a verdict is in it, earlier rounds too.

## The printable files

They have up to about 100 MB each, so they are neither here nor in the image. The server has them in `stls`, beside `exhibits`, under the same name as the model: `joan-of-arc-r5.stl`. The close look offers a download, with its size, when the file is there, and nothing when it isn't. No line anywhere needs changing for that.

## What gets loaded

The build turns every model into a `.horse` file (`tools/horse-file.mjs`): the same shape, ready for the graphics card, and about 1 MB to download. It is fetched when someone picks it, or comes within 8 m of its pedestal, one at a time, and let go again from 13 m on. The first pair on the pads is fetched when someone walks in.
