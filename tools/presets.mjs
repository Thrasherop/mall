// Writes room/export_presets.cfg: what comes at the start, and what comes as a pack with each room. Run by build-room.sh, so that a new file
// never lands in the wrong one: whatever no room claims here is there from the start.
import fs from 'node:fs'; import path from 'node:path'; const room = path.resolve(import.meta.dirname, '..', 'room');
const walk = (d = '') => fs.readdirSync(path.join(room, d), { withFileTypes: true }).flatMap((e) => /^(build|\.godot)$/.test(e.name) ? [] : e.isDirectory() ? walk(path.posix.join(d, e.name)) : /\.(import|uid|txt|cfg|html|md|godot)$/.test(e.name) ? [] : [path.posix.join(d, e.name)]), all = walk();
// A file may belong to two rooms; the one that comes second finds it already there.
const PACKS = {
  library: [/^library\//, /^parts\/library\//],
  gallery: [/^gallery\//, /^parts\/gallery\/(gallery|passage|room_\d+|frames_\d+)\.glb$/, /^parts\/gallery\/(hanging|gallery_furniture)\.json$/, /^parts\/gallery\/materials\/(boards|linen|leaf|guide|hide)\.png$/],
  horses: [/^horses\//, /^parts\/gallery\/(stable_(arch|entry|pendant|strip|tack)|truss|wall_stable)\.glb$/, /^parts\/gallery\/stable_placements\.json$/, /^parts\/gallery\/materials\/(hide|straw|linen|guide)\.png$/, /^parts\/gallery\/materials\/stable\.gdshader$/, /^parts\/stables\/(beam|board|console|holder|holopad|pedestal|projector)\.glb$/],
  worlds: [/^worlds\//, /^parts\/blocks\/(shop|passage|valley|chest|gold|pedestal|isles)\.(glb|json)$/, /^parts\/blocks\/materials\/(shop_light|horizon)\.png$/],
  arcade: [/^arcade\//, /^parts\/arcade\/(shell_\d|fittings_\d|orbit|prizes|stool|change)\.glb$/, /^parts\/arcade\/materials\/(pile|pulse|panels|pools\d)\.png$/] };
const mine = (f, id) => PACKS[id].some((r) => r.test(f)), LEFT_OUT = /^parts\/taken\.json$|^parts\/blocks\/world_display\.gd$|^kit\/models\//;
const options = ['variant/extensions_support=false', 'variant/thread_support=false', 'vram_texture_compression/for_desktop=true', 'vram_texture_compression/for_mobile=false', 'html/export_icon=false', 'html/custom_html_shell="res://shell.html"', 'html/canvas_resize_policy=2', 'html/focus_canvas_on_start=true', 'html/experimental_virtual_keyboard=false', 'progressive_web_app/enabled=false'].join('\n');
const preset = (i, name, runs, own, file) => `[preset.${i}]\n\nname="${name}"\nplatform="Web"\nrunnable=${runs}\nexport_filter="all_resources"\ninclude_filter="${own.filter((f) => f.endsWith('.json')).join(', ')}"\nexclude_filter="${['build/*', ...all.filter((f) => !own.includes(f))].join(', ')}"\nexport_path="build/${file}"\nscript_export_mode=2\n\n[preset.${i}.options]\n\n${options}\n`;
const start = all.filter((f) => !LEFT_OUT.test(f) && !Object.keys(PACKS).some((id) => mine(f, id)));
fs.writeFileSync(path.join(room, 'export_presets.cfg'), [preset(0, 'Web', true, start, 'index.html'), ...Object.keys(PACKS).map((id, i) => preset(i + 1, id, false, all.filter((f) => mine(f, id)), id + '.pck'))].join('\n'));
if (process.argv.includes('--list')) for (const id of Object.keys(PACKS)) console.log(id, all.filter((f) => mine(f, id)).length, 'files'); console.log(`presets: ${start.length} files at the start, ${all.length - start.length} with the rooms`);
