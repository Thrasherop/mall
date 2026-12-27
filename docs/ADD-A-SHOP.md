# Adding a shop

Add one entry to `shops.json`:

```json
{ "id": "bakery", "name": "The Bakery", "sign": "BAKERY", "tagline": "One short sentence about it.",
  "look": "plain", "colors": ["#0f7f86", "#f2b84b"], "url": "https://bakery.example.com/", "signin": false }
```

| Field | Meaning |
|---|---|
| `id` | Lowercase letters, digits and dashes. Other sites use it for their way back, so don't change it later. |
| `sign` | The lettering over the door, 16 letters at most |
| `look` | `neon` (arcade), `space` (observatory), `books` (library) or `plain` (any shop) |
| `colors` | The shop's main colour and its trim |
| `url` | Where the door leads. It must start with `https://`. |
| `signin` | `true` puts a "Sign-in needed" notice beside the door and says so in the menu |
| `soon` | `true` closes the shop with a grille and "Opening soon". Remove it to open. |

Shops fill the hall in order, left then right, and the hall grows by itself. `emptyUnits` is how many "Your shop here" units follow.

Then `node tools/build.mjs`. It stops with a clear message if something is wrong.

**A way back:** the other site can link to `https://mall.thrasherop.dev/?from=bakery`. Visitors come out of that shop's door, or land on the plain menu if that's what they use.
