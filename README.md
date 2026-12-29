# The Mall

A small 3D mall for `mall.thrasherop.dev`. Two floors, with escalators and a lift. You walk straight into the arcade, a public library, a public gallery and Block Worlds, where people take home Minecraft worlds they played on; the parts that need an account lead to their own site. There's also a plain menu for phones and slow computers.

- **Shops:** all of them come from [shops.json](shops.json). Adding one is one entry: [docs/ADD-A-SHOP.md](docs/ADD-A-SHOP.md)
- **The library and gallery, and closing an exhibit:** [docs/PUBLIC-ROOMS.md](docs/PUBLIC-ROOMS.md)
- **Block Worlds:** the list and the downloads come from a separate container, in the `worlds` repo. This repo holds the room (`room/worlds`) and its page (`site/worlds`). Test: `tests/worlds.mjs`.
- **Putting it online:** [docs/DEPLOY.md](docs/DEPLOY.md)
- **The 3D models:** [docs/MODELS.md](docs/MODELS.md)
- **The doors to the sign-in rooms:** [docs/SIGN-IN-ROOMS.md](docs/SIGN-IN-ROOMS.md)
- **Cursor, menu, loading and way out:** the room kit, copied into `site/kit` and `room/kit`

The mall holds no accounts, no data and nothing private. It's a static site.

## Run it here

Needs Node 20 or newer, Caddy, and Godot 4.7.2 with web export templates (only when the hall changes).

```sh
GODOT=/path/to/godot sh tools/build-room.sh      # exports the 3D hall
node tools/build.mjs                             # assembles dist/; finds the arcade in ../arcade/dist
MALL_BIND=127.0.0.1 MALL_PORT=8130 MALL_ROOT=dist MALL_ARCADE=../arcade/dist MALL_EXHIBITS=dist-exhibits MALL_STATE=state caddy run --config Caddyfile
npm install && node tests/check.mjs              # tries the whole mall in a headless browser
GODOT=/path/to/godot node tests/geometry.mjs     # looks for flashing surfaces and gaps, in every room and doorway
```

With Docker: `docker build -t mall . && docker run --rm -p 8130:80 mall`

`shops.local.json` (not committed) overrides shops by id, for example to point the Arcade at a copy on this computer.

## Credits

Books from Project Gutenberg, pictures from Wikimedia Commons, each with its source in `public/`. Exhibits are other people's work and aren't in this repo: see [docs/PUBLIC-ROOMS.md](docs/PUBLIC-ROOMS.md).

3D models by GPT-6.3 Astra. The music is computed from sine waves and noise by `tools/make-music.mjs`, written for this mall; no recordings or samples are in it, and it may be used freely (CC0). Fonts: Monoton, Audiowide, Righteous and Cinzel Decorative, all under the SIL Open Font License (texts beside the fonts).
