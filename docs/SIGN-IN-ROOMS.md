# The doors to the sign-in rooms

At the back of the public library and gallery are doors to a members' reading room and to private galleries. Those rooms are an app inside Nextcloud, at another address, so photos and documents never leave it and its sign-in decides. That app has its own, private repo.

**A door says "Opening soon" until the server opens it,** at once and without a build or restart:

```sh
./doors list
./doors open gallery
./doors close gallery
```

- `deploy/doors` writes `state/doors.json`, the folder the mall can read. The page asks for it once, when it's loaded. Without that file every door is closed.
- Where the doors lead is in `shops.json` under `members`. The file on the server can't change that; it only says open or closed. `"soon": false` there would open a door for good.
- **The way back:** the rooms link to `https://<the mall>/?from=gallery` (or `library`), and people step out of that shop's door.
- **Sign in once:** Nextcloud asks for it if needed and then goes straight on to the room.
