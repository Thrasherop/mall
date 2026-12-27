# Adding a shop

Add one entry to `shops.json`. There are three kinds:

```json
{ "id": "bakery", "name": "The Bakery", "sign": "BAKERY", "tagline": "One short sentence about it.",
  "look": "plain", "colors": ["#0f7f86", "#f2b84b"], "url": "https://bakery.example.com/" }
```

- **Another website:** `url`. Walking in leaves the mall.
- **A room of the mall:** `room` and `list` instead of `url`. You walk straight in, without a page load.
- **Not open yet:** `"soon": true`. A grille and "Opening soon".

| Field | Meaning |
|---|---|
| `id` | Lowercase letters, digits and dashes. Other sites use it for their way back, so don't change it later. |
| `sign` | The lettering over the door, 16 letters at most |
| `look` | `neon`, `books` or `plain` downstairs; `blocks`, `gallery` or `plain` upstairs |
| `colors` | The shop's main colour and its trim |
| `floor` | `1` (the default) or `2` |
| `unit` | Optional: a fixed place on its floor. 1 and 2 are the first pair, left and right. |
| `url` | Must start with `https://` |
| `room` | A folder on this site that has a `room.json` (such as `arcade`) |
| `list` | For a room: where the plain menu leads |
| `members` | For a room: the door at its back that leads to a sign-in site: `name`, `about`, `url`, `soon` |
| `signin` | `true` puts a "Sign-in needed" notice beside the door |

Other shops fill their floor in order, left then right, and the mall grows by itself. A gap becomes a closed "Your shop here" unit. `emptyUnits` is how many "Your shop here" units follow downstairs.

Then `node tools/build.mjs`. It stops with a clear message if something is wrong.

**A room needs a front that opens:** the part of its model that blocks the way must be a separate piece named `backdrop`. The arcade, library, gallery and block fronts have one. While the room loads, the doorway shows how far it is.

**Ways back:** another site can link to `https://mall.thrasherop.dev/?from=bakery`: visitors come out of that shop's door. `?in=arcade` starts inside a room. On a phone, both lead to the plain menu.
