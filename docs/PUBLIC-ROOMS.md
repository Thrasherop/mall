# The public library and gallery

Two rooms of the mall that need no sign-in. Everything in them is a file in `public/`. They never contact Nextcloud.

| | |
|---|---|
| `public/library.json` | The books, in shelf order |
| `public/gallery.json` | The pictures. Each `room` name becomes a room. |
| `public/library/<id>/`, `public/gallery/<id>.webp` | The files themselves |
| `public/exhibits/<id>/` | An exhibit: its own room, its own folder |

## Swapping a book or picture

1. Change its line in the list. A book needs its Project Gutenberg number, a picture its Wikimedia Commons file name.
2. `npm install && node tools/fetch-public.mjs`. It fetches what's missing, slowly, because Commons limits requests. Give it an id to fetch that one again.
3. Build. Shelves, rooms and hanging places are worked out from the list.

The build stops if anything lacks a maker, a source, a licence or its files, or if a picture still has hidden data such as a location.

Books keep Project Gutenberg's text and licence. Not every number has a web version: 15114 (Boole) doesn't.

## Exhibits

An exhibit is one folder with an `exhibit.json` and its pictures, plus its name under `exhibits` in `gallery.json`. To remove it for good, delete both and build.

**Closing one takes effect at once, without a build or restart:**

```sh
./exhibit list
./exhibit close sample-show
./exhibit open sample-show
```

The script (`deploy/exhibit`) only makes or removes an empty file in `state/closed/`. The mall's web server looks for that file on every request. While it's there:

- the exhibit's pictures and words are refused, direct addresses included;
- its doorway in the gallery shows a closed gate, and the plain page doesn't mention it;
- someone already inside is moved out within about 20 seconds.

Nothing is deleted. Exhibit files are sent with `no-store`, so browsers don't keep them. A picture someone has already seen stays on their screen until the room notices, and nobody can take back a screenshot.

If the `state` folder is missing or was never set up, every exhibit is closed. In place of a list that could be half-written, each closed exhibit is one file.

## Proposal: closing from the ticket desk

Not built yet. It comes with the Nextcloud rooms.

**The link is that same `state` folder and nothing else.** On the server, the mall's container has it read-only. Nextcloud's container gets it too, with permission to write.

1. The gallery app gets a page part at the ticket desk, "Public exhibits", that only an administrator sees.
2. Its open and close buttons call one address in the app. Nextcloud itself checks each time that the caller is signed in as an administrator, and its request token. Everyone else is refused.
3. The app makes or removes the file in `state/closed/`, with a name taken from a fixed pattern of letters, digits and dashes.

Why this way:

- **The mall gets nothing.** It has no password, no address of Nextcloud and no access to its files. It can't even write to the folder.
- **No second login.** The only check is Nextcloud's own.
- **If Nextcloud is down**, the files stay as they are, so the last state holds.
- **If the app were taken over**, the worst it could do through this folder is open or close exhibits.

The other ways are worse: a web address on the mall for closing would need a password there, and letting the mall ask Nextcloud would make every visit depend on it.

To set it up, the owner would add one line to Nextcloud's compose file (`./mall/state:/mall-state`) and make the folder writable for its user.
