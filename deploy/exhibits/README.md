# Exhibits

Each folder in here is one exhibit in the mall's gallery: other people's art, shown with their name and a link. The gallery builds a room for each one.

## Quick reference

Run these in the folder above this one, where the `exhibit` script is. Changes work at once, with no restart.

| I want to | Do this |
|---|---|
| See what's here | `./exhibit list` |
| **Close one now** | `./exhibit close <name>` |
| Open it again | `./exhibit open <name>` |
| Add or change one | Copy its prepared folder in here, then `./exhibit list` |
| Remove one for good | `rm -r exhibits/<name>`, then `./exhibit list` |

`<name>` is the folder's name, such as `dream-worlds`.

**This folder is the only copy on the server and isn't on GitHub,** on purpose: the mall's repo and image are public, and this is other people's work. Keep a backup.

---

## Details

### What's in an exhibit

```
exhibits/
  list.json              which exhibits exist; ./exhibit keeps this up to date
  dream-worlds/
    exhibit.json         title, artist, credit, link, text and the list of pictures
    02.webp              a picture
    02-small.webp        the same picture, small, for the wall
```

Names of folders and pictures may only have small letters, digits and dashes.

### Adding one

Prepare it on a computer that has the [mall repo](https://github.com/Thrasherop/mall) and Node 20 or newer. The tool there checks that the credit is complete and that no picture still has hidden data, such as a location.

1. In the repo, make `exhibits/<name>/`. Git ignores that folder.
2. Put in the pictures, each as `<id>.webp` and `<id>-small.webp`, and an `exhibit.json`:

   ```json
   {
     "title": "Name of the exhibit",
     "artist": "Who made it",
     "credit": "Paintings by ... © the artist.",
     "source": "https://where-it-came-from",
     "source_label": "The original post",
     "text": "The artist's own words",
     "pictures": [
       { "id": "01", "title": "", "text": "" }
     ]
   }
   ```

3. Run `node tools/exhibits.mjs`. It stops and says what's wrong, or puts the finished exhibit in `dist-exhibits/<name>/`.
4. Copy **that finished folder** to the server, into this one:

   ```sh
   rsync -a --delete dist-exhibits/<name>/ <server>:<mall folder>/exhibits/<name>/
   ```

5. On the server, run `./exhibit list`. The exhibit is now open, for everyone who loads the mall from then on. Not ready to show it? Run `./exhibit close <name>` instead, and open it later.

Changing one works the same way.

### How closing works

`./exhibit close <name>` makes an empty file, `state/closed/<name>`. The mall's web server looks for it on every request. While it's there:

- the pictures and words are refused, also for someone who has a direct link;
- the doorway in the gallery shows a closed gate;
- anyone already inside is moved out within about 20 seconds.

Nothing in this folder is deleted. `./exhibit open <name>` removes that file again.

**If `state/` is missing, every exhibit is closed.** Running `./exhibit list` once makes it.

A picture someone has already seen can't be taken back, but browsers are told not to keep copies.

### Closing or removing?

- **Close** when it might come back, or when it has to go now.
- **Remove** when the artist wants it gone. Delete it from the computer it was prepared on too, so it doesn't get copied back.

### Who can see this folder

The mall's container can read it, not change it. Visitors only get `list.json`, and the `.json` and `.webp` files of exhibits that are open. Anything else in here, such as this README, is refused.
