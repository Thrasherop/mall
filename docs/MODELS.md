# The 3D models

GPT-6.3 Astra (medium) made every model in `room/models`, as Blender scripts, over two rounds.

| Set | Pieces |
|---|---|
| Shopfronts | arcade, observatory (Orrery), library, general shop, empty unit, closed grille, sign-in notice, pillar |
| Hall | fountain, palm and hedge planters, bench, lamp, bin, directory, snack cart, banner, escalators, landing, gallery, wall, glass roof, end wall |

The scripts and briefs are kept outside this repo. The files hold no textures, only named colours, which `room/kit.gd` fills in. That's how one general front can be any shop.

To change a piece, replace its `.glb`: same file name, same size, front facing +Z, origin on the floor. Named points (`sign`, `poster`, `text`, `face`) tell the code where lettering goes.
