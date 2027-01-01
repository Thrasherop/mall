# The building

An oval hall with two floors (three are possible), 18 places around it on each floor, curved escalators on both sides and two glass lifts. Everything is measured in `layout.json`: change a number there and the walls, floors, rails and routes follow. The looks are models that are only looked at; what one stands on and bumps into is made from the layout beside them.

| | |
|---|---|
| `layout.json` | The only source of measures, and which shop is where (`computed.places`) |
| `room/main.gd` | Fetches a shop's room when someone is within 27 m of its door, the time of day, the light in each room |
| `room/mall.gd`, `rooms.gd` | The building: floors, walls, rails, everything solid |
| `room/look_hall.gd`, `look_living.gd`, `look_rooms.gd`, `look_shops.gd` | What one sees of the hall; of plants, seats and lounges; of bathrooms, lockers and offices; the shops' fronts and signs |
| `room/escalator.gd`, `lift.gd` | How they move and carry |
| `room/shops/` | Shop doors while the room is on its way, things to use in the hall, and the shells of the rooms |
| `room/works/` | Lockers, bathroom doors, taps, umbrellas, and the floor that keeps what visitors put down |
| `room/parts/` | The models, by maker's folder |
| `room/{arcade,library,gallery,horses,worlds}/` | One room each. They come as packs: `tools/presets.mjs` says which file belongs to which |
| `arcade/<game>.glb` | The newer cabinets. `tools/new-arcade.mjs` puts them and this building's arcade room over the arcade's finished site |

**Time of day:** everything follows the clock in Utah. `?hour=22` in the address, or the menu, shows another hour.

**Lockers** need a mall-db that knows them. Without it they say that they aren't available, and offer nothing.

**What visitors put down** is kept under zone names that begin with `Oval`. Things from an earlier building have other names and aren't shown here.

## Starting quickly

Graphics programs are most of a first start on Windows. `tools/early.js` has those of the hall made while the models download. Which ones there are is written down in `tools/shaders.json`: run `node tests/record.mjs` again after changes to models or materials. If the list is old, everything still works, only the first start takes longer.

## Checks

They start the mall themselves, with mall-db and the worlds service beside it, on this computer only (`tests/trial.mjs` says what it needs).

```sh
node tests/walks.mjs 2       # every escalator, lift, shop and walkway, and over every rail       (3: with three floors)
node tests/use.mjs           # uses everything by hand: games, books, pictures, worlds, horses, lockers, dropped things
node tests/signin.mjs        # a high score, and the sign-in doors when they are open
node tests/speed.mjs         # how long a picture takes in each place, triangles, memory, download
node tests/look.mjs          # pictures, in tests/shots
```
