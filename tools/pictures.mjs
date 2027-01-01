// Colour pictures are stored with a little loss (92 %), which nobody sees and which makes them a third as big. Maps of light and shadow, and
// numbers for shaders, stay exact. Run by build-room.sh before the import.
import fs from 'node:fs'; import path from 'node:path'; const room = path.resolve(import.meta.dirname, '..', 'room'), EXACT = /contact|overhead|bounce|spill|soffits|pools|shade|shadow|shop_light|hall_\d|glass|tube|views|weather/i; let n = 0;
const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => /^(build|\.godot)$/.test(e.name) ? [] : e.isDirectory() ? walk(path.join(d, e.name)) : /\.(png|jpg)\.import$/.test(e.name) ? [path.join(d, e.name)] : []);
for (const f of walk(path.join(room, 'parts')).concat(walk(path.join(room, 'arcade')))) { if (EXACT.test(path.basename(f))) continue; const s = fs.readFileSync(f, 'utf8'), t = s.replace(/^compress\/mode=\d/m, 'compress/mode=1').replace(/^compress\/lossy_quality=.*/m, 'compress/lossy_quality=0.92'); if (t !== s) { fs.writeFileSync(f, t); n++; } }
console.log(`pictures: ${n} changed`);
