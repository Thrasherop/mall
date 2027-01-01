# The public library and gallery

Two rooms of the mall that need no sign-in. Everything in them is a file in `public/`. They never contact Nextcloud.

| | |
|---|---|
| `public/library.json` | The books, in shelf order |
| `public/gallery.json` | The pictures. Where each hangs is in `room/parts/gallery/hanging.json`; one that isn't in there takes the next free place of fifteen. |
| `public/library/<id>/`, `public/gallery/<id>.webp` | The files themselves. A book is a page to read here and `<id>.epub`, Project Gutenberg's own file, unchanged, which visitors get at the desk |
| `exhibits/<name>/` | An exhibit: its own room, its own folder. **Never in this repo or in the image** |

## Swapping a book or picture

1. Change its line in the list. A book needs its Project Gutenberg number, a picture its Wikimedia Commons file name.
2. `npm ci && node tools/fetch-public.mjs`. It fetches what's missing, slowly, because Commons limits requests. Give it an id to fetch that one again.
3. Build. A new book goes to its shelf by itself, a new picture to a free place.

The build stops if anything lacks a maker, a source, a licence or its files, or if a picture still has hidden data such as a location.

Books keep Project Gutenberg's text and licence. Not every number has a web version: 15114 (Boole) doesn't.

## Exhibits

An exhibit is other people's work, shown with their name and a link. This repo is public, so exhibits stay out of it: git ignores `exhibits/`, and the image doesn't contain it either. The server gets them as a folder of its own ([DEPLOY.md](DEPLOY.md)), and the mall asks it which there are. **Without that folder everything works, and that room of the gallery stays behind its closed gate.** There is room for one exhibit at a time.

One exhibit is one folder in `exhibits/`, with small letters, digits and dashes in its name. It holds the pictures (`<id>.webp` and `<id>-small.webp`, without hidden data) and an `exhibit.json`:

```json
{ "title": "", "artist": "", "credit": "", "source": "https://…", "source_label": "", "text": "the artist's own words",
  "pictures": [ { "id": "01", "title": "", "text": "" } ] }
```

`node tools/exhibits.mjs` checks them and puts them ready in `dist-exhibits/`. To take one down for good, delete its folder on the server and run `./exhibit list`. All the steps are in [deploy/exhibits/README.md](../deploy/exhibits/README.md).

**Closing one takes effect at once, without a build or restart:**

```sh
./exhibit list
./exhibit close <name>
./exhibit open <name>
```

The script (`deploy/exhibit`) only makes or removes an empty file in `state/closed/`. The mall's web server looks for that file on every request. While it's there:

- the exhibit's pictures and words are refused, direct addresses included;
- its doorway in the gallery shows a closed gate, and the plain page doesn't mention it;
- someone already inside is moved out within about 20 seconds.

Nothing is deleted. Exhibit files are sent with `no-store`, so browsers don't keep them. A picture someone has already seen stays on their screen until the room notices, and nobody can take back a screenshot.

If the `state` folder is missing or was never set up, every exhibit is closed. In place of a list that could be half-written, each closed exhibit is one file.

## Closing from the ticket desk

An administrator can also do this in Nextcloud, at the sign-in gallery's ticket desk under "Public exhibits". Setting it up is in that repo's INSTALL.md. It works without it too, with the script above.

**The link is that same `state` folder and nothing else.** The mall's container has it read-only. Nextcloud's container may write to it.

- The desk's buttons call one address in the app. Nextcloud itself checks each time that the caller is signed in as an administrator, and its request token. Everyone else is refused.
- The app then makes or removes the file in `state/closed/`. It accepts only names listed in `state/known`, which `./exhibit` writes there. Run `./exhibit list` once after adding an exhibit.

Why this way:

- **The mall gets nothing.** It has no password, no address of Nextcloud and no access to its files. It can't even write to the folder.
- **No second login.** The only check is Nextcloud's own.
- **If Nextcloud is down**, the files stay as they are, so the last state holds.
- **If the app were taken over**, the worst it could do through this folder is open or close exhibits.
