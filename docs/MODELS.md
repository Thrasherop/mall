# The 3D models

GPT-6.3 Astra made every model in `room/parts` and `arcade`, over several rounds, as scripts that are kept outside this repo. The pictures on them are made for the mall, too; nothing is downloaded from elsewhere.

| `room/parts/` | |
|---|---|
| `hall` | The building, fronts, skylight and signs, with its light at every hour |
| `transport` | Escalators and lifts |
| `living` | Plants, seats, lounges, the entry and the forest outside |
| `bathrooms`, `lockers` | Also the offices' hallway and the umbrella stand |
| `arcade`, `library`, `gallery`, `blocks`, `stables` | The rooms. Block by Block's is put together from the parts of the first one |
| `things` | Pretzel stand, drinks machine, fountain, and what one can carry |

**To change a piece,** replace its file: same name, same size, same origin, same named parts and materials. The code finds doors, screens and plates by those names. Then build, `node tests/record.mjs`, `node tests/walks.mjs 2` and `node tests/look.mjs`.

Colour pictures are stored with a little loss, maps of light and shadow exactly: `tools/pictures.mjs` decides by name.

The games' cabinets in `arcade/` stand in for the ones their own packages bring. A game without one here keeps its own.
