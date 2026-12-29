#!/usr/bin/env node
// Which build of the arcade is in this mall? The Dockerfile names exactly one, by number and by contents.
//   node tools/arcade.mjs             says if there's a newer one, on one line: <this build> <newest build>
//   node tools/arcade.mjs --apply     writes the newest into the Dockerfile
//   node tools/arcade.mjs --apply build-3     or an older one, to go back
// The daily workflow turns a newer one into a pull request. Nothing changes until that is merged.
import fs from 'node:fs'; import path from 'node:path';
const file = path.resolve(import.meta.dirname, '../Dockerfile'), text = fs.readFileSync(file, 'utf8'), line = /^ARG ARCADE=(ghcr\.io\/([a-z0-9/-]+)):(build-(\d+))@(sha256:[0-9a-f]{64})$/m, now = line.exec(text), apply = process.argv.includes('--apply'), want = process.argv.find((a) => /^build-\d+$/.test(a));
if (!now) { console.error('The Dockerfile has no line ARG ARCADE=ghcr.io/…:build-<number>@sha256:…'); process.exit(1); }
const [, image, repo, build, number, digest] = now, ask = async (url, o) => { const r = await fetch(url, o); if (!r.ok) throw new Error(`${url} answered ${r.status}`); return r; };
const { token } = await (await ask(`https://ghcr.io/token?scope=repository:${repo}:pull`)).json(), headers = { Authorization: `Bearer ${token}`, Accept: 'application/vnd.oci.image.index.v1+json, application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.list.v2+json, application/vnd.docker.distribution.manifest.v2+json' };
const newest = (await (await ask(`https://ghcr.io/v2/${repo}/tags/list?n=1000`, { headers })).json()).tags.map((t) => +/^build-(\d+)$/.exec(t)?.[1] || 0).reduce((a, b) => Math.max(a, b), 0);
const next = want ?? (newest > +number ? `build-${newest}` : null); if (!next || next === build) { if (apply || process.stdout.isTTY) console.error(`${build} is ${want ? 'in already' : 'the newest'}`); process.exit(0); }
const sum = (await ask(`https://ghcr.io/v2/${repo}/manifests/${next}`, { method: 'HEAD', headers })).headers.get('docker-content-digest'); if (!/^sha256:[0-9a-f]{64}$/.test(sum ?? '')) throw new Error(`the registry gave no checksum for ${next}`);
console.log(`${build} ${next}`); if (apply) fs.writeFileSync(file, text.replace(now[0], `ARG ARCADE=${image}:${next}@${sum}`));
