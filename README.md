# The Mall

A small 3D mall for `mall.thrasherop.dev`. Every shop is a door to a different website. There's also a plain menu for phones and slow computers.

- **Shops:** all of them come from [shops.json](shops.json). Adding one is one entry: [docs/ADD-A-SHOP.md](docs/ADD-A-SHOP.md)
- **Putting it online:** [docs/DEPLOY.md](docs/DEPLOY.md)
- **The 3D models:** [docs/MODELS.md](docs/MODELS.md)

The mall holds no accounts, no data and nothing private. It's a static site that links elsewhere.

## Run it here

Needs Node 20 or newer, Caddy, and Godot 4.7.2 with web export templates (only when the hall changes).

```sh
GODOT=/path/to/godot sh tools/build-room.sh      # exports the 3D hall
node tools/build.mjs                             # assembles dist/
MALL_BIND=127.0.0.1 MALL_PORT=8130 MALL_ROOT=dist caddy run --config Caddyfile
npm install && node tests/check.mjs              # walks into every shop in a headless browser
```

With Docker: `docker build -t mall . && docker run --rm -p 8130:80 mall`

`shops.local.json` (not committed) overrides shops by id, for example to point the Arcade at a copy on this computer.

## Credits

3D models by GPT-6.3 Astra. Fonts: Monoton, Audiowide, Righteous and Cinzel Decorative, all under the SIL Open Font License (texts in `room/fonts`).
