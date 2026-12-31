# The 3D models

GPT-6.3 Astra (medium) made every model in `room/mall/models`, as Blender scripts, over several rounds.

| Set | Pieces |
|---|---|
| Shopfronts | arcade, library, gallery, general shop, empty unit, closed grille, sign-in notice, pillar |
| Upstairs | block-world shop, gallery, general shop, empty unit, grille, walkway, wall |
| Library | bookcase, book, wall, ceiling, chandelier, end wall with door, desk, tube station and capsule, table, armchair, globe, ladder |
| Gallery | arch, closed gate, ticket desk, bench, picture lamp, text stand, plant, door to the private galleries |
| Block by Block | wall, end wall, chest, pedestal, three floating islands, counter, notice board, lantern, mine cart |
| Moving | escalator frame and step, lift shaft, cab and door |
| Hall | fountain, palm and hedge planters, bench, lamp, bin, directory, snack cart, banner, landing, wall, glass roof, end wall |

The scripts and briefs are kept outside this repo. The files hold no textures, only named colours, which `room/kit/build.gd` fills in. That's how one general front can be any shop.

To change a piece, replace its `.glb`: same file name, same size, front facing +Z, origin on the floor. Named points (`sign`, `poster`, `text`, `face`) tell the code where lettering goes. Then run `tests/geometry.mjs`: in some pieces a few corners were moved by hand so that nothing gapes or flashes, and a new export brings the old ones back.

The arcade's cabinets, walls, arch, rotunda and Orrery machine are Astra's too, in the arcade repo.
