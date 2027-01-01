# Adding a shop

A shop is an entry in `shops.json` (its name, its words, where the plain menu leads) and a place in `layout.json`.

```json
{ "id": "bakery", "name": "The Bakery", "sign": "BAKERY", "tagline": "One short sentence about it.",
  "look": "plain", "colors": ["#0f7f86", "#f2b84b"], "room": "bakery", "list": "bakery/" }
```

| Field | Meaning |
|---|---|
| `id` | Lowercase letters, digits and dashes. Other sites use it for their way back, so don't change it later |
| `tagline` | What one reads at the door |
| `colors` | The colours of the doorway while the room is loading |
| `room`, `list` | The folder on this site that has the room (`room.json`), and where the plain menu leads |
| `members` | The door at its back that leads to a sign-in site: `name`, `about`, `url`, `soon`. With `"soon": true` the server decides when it opens: [SIGN-IN-ROOMS.md](SIGN-IN-ROOMS.md) |
| `soon` | `true`: not open yet |

`sign`, `look`, `floor`, `unit` and `wide` belong to the earlier building and are only checked.

**Its place:** in `layout.json`, one of the tiles that are for rent now: add the shop to `places`, and its id to `computed.places` for that tile. Then, in the code:

1. its room as a script in `room/<id>/<id>.gd`, with `build(host, data)`, `inside(p)` and `watch(p, here)`, like the others, and a line for its files in `tools/presets.mjs`;
2. its catalogue in `tools/public-rooms.mjs`, and its pack's name in `tools/build-room.sh`;
3. where its room begins in `look_shops.gd` (`room_of`), if that isn't the tile's own front.

**Ways back:** another site can link to `https://mall.thrasherop.dev/?from=bakery`: visitors come out of that shop's door. `?in=arcade` starts inside a room. On a phone, both lead to the plain menu.
