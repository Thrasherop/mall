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
| `look` | `neon`, `books`, `stable`, `blocks`, `gallery` or `plain` downstairs; `neon`, `blocks`, `gallery` or `plain` upstairs |
| `colors` | The shop's main colour and its trim |
| `floor` | `1` (the default), `2`, or `[1, 2]` for a room on both floors. **A shop of a single unit goes on the ground floor until that is full**, and only then upstairs. |
| `unit` | Optional: a fixed place on its floor. 1 and 2 are the first pair, left and right; 1, 3 and 5 are neighbours on the left. |
| `wide` | Optional: how many units side by side (`2` with `"unit": 1` takes 1 and 3). Every unit gets a front with a door, on every floor of the shop. The room begins in the middle of the ground-floor fronts, and its doorways must fit them: with two units they are at x -4 and 4, and the upper ones are 1.6 m nearer the hall. |
| `url` | Must start with `https://` |
| `room` | A folder on this site that has a `room.json` (such as `arcade`) |
| `list` | For a room: where the plain menu leads |
| `members` | For a room: the door at its back that leads to a sign-in site: `name`, `about`, `url`, `soon`. With `"soon": true` the server decides when it opens: [SIGN-IN-ROOMS.md](SIGN-IN-ROOMS.md) |
| `signin` | `true` puts a "Sign-in needed" notice beside the door |

Other shops fill their floor in order, left then right, and the mall grows by itself. A gap becomes a closed "Your shop here" unit. `emptyUnits` is how many "Your shop here" units follow downstairs.

Then `node tools/build.mjs`. It stops with a clear message if something is wrong.

**A room needs a front that opens:** the part of its model that blocks the way must be a separate piece named `backdrop`. The arcade, library, gallery and block fronts have one. While the room loads, the doorway shows how far it is.

**Check the walls:** `GODOT=/path/to/godot node tests/geometry.mjs` (after a build, about five minutes; it uses the arcade the mall was built with, and says which). It builds the mall with every room in place and lists surfaces that flash because two of them lie in the same plane, holes one can look through, narrow slits into the hollow of a model or the space between two rooms, walls and ceilings the camera can look into (also in a jump), things one walks through, walls that stop one but can't be seen, ways out of the building, and rooms whose roof shows above their shopfront. It finds new rooms, floors and shop orders by itself. Each line says which two parts, where, and from where they can be seen. `--skip arcade` leaves a shop out, `--all` shows every line.

- Let each place have one surface. A room starts exactly at its z = 0 and has its own floor up to there; the shopfront brings the sides and ceiling of the way in.
- Something flat on a wall or floor should stand out by 6 mm where it can be seen from across the hall, 4 mm inside a room. What stands on a floor may reach a little way into it.
- A unit is 8 m wide and a floor 4.6 m high. A room that is wider or higher runs into the rooms beside or above it, so leave those places free. The library (9 m wide, 5.2 m high) can't have a room upstairs over it. The gallery (22 m wide) needs the units beside its own free; the one between it and the Stables stays closed.
- A `MultiMesh` needs the metadata `at`, a function from a copy's number to its place, or the check can't see it.

**Ways back:** another site can link to `https://mall.thrasherop.dev/?from=bakery`: visitors come out of that shop's door. `?in=arcade` starts inside a room. On a phone, both lead to the plain menu.
