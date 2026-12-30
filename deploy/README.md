# The mall's folder

This folder runs **mall.thrasherop.dev**: a 3D mall with the arcade, library, gallery and Block Worlds. It's one container that serves a finished website. It has no accounts and no database, and it stores nothing about visitors.

## Quick reference

Run these in this folder.

| I want to | Do this |
|---|---|
| See if it's running | `docker compose ps` |
| Check that it answers | `curl http://127.0.0.1:8082/healthz` (should say `ok`) |
| Start it | `docker compose up -d` |
| Stop it | `docker compose down` |
| Update it | `docker compose pull && docker compose up -d`, or Update in Dockge |
| Read the log | `docker compose logs --tail 50` |
| Close an exhibit right now | `./exhibit close <name>` |
| Open it again | `./exhibit open <name>` |
| See which are open | `./exhibit list` |
| Add or remove an exhibit | See [exhibits/README.md](exhibits/README.md) |
| Open or close a door to the sign-in rooms | `./doors list`, `./doors open gallery`, `./doors close gallery` (and `library`) |

**Worth backing up:** `exhibits/`. It isn't on GitHub. Everything else here can be downloaded again.

**Safe to know:** stopping, updating or deleting the container loses nothing. Games are saved in each visitor's own browser.

## What's in this folder

| | |
|---|---|
| `docker-compose.yml` | How the container runs (`compose.yaml` in the repo) |
| `exhibits/` | Other people's art for the gallery. The container can only read it |
| `exhibit` | The script that opens and closes exhibits |
| `doors` | The script that opens and closes the doors to the sign-in rooms in Nextcloud |
| `state/` | Made by those two scripts: which exhibits are closed, which doors are open. The container can only read it |
| `nginx/` | If it's here: the site file and script that put the mall behind nginx |

---

## Details

### How a visitor gets here

```
Visitor -> nginx (ports 80 and 443, HTTPS) -> 127.0.0.1:8082 -> the mall's container
```

The container listens on this machine only. nginx handles HTTPS and the certificate. `arcade.thrasherop.dev` is only a redirect into the mall's arcade.

### Where the website comes from

The image is `ghcr.io/thrasherop/mall`, built by GitHub from the [mall repo](https://github.com/Thrasherop/mall). The arcade and its games are already inside it, so they need no container of their own.

Two parts are kept out of the image:

- **Exhibits** come from `exhibits/` here, because they're other people's work.
- **Block Worlds** gets its downloads from a separate container, in the [worlds repo](https://github.com/Thrasherop/worlds) (private for now). Without it, that shop says its storeroom can't be reached, and the rest of the mall works.

High scores and things visitors put down on the floor are kept by one more small container, with a folder and a README of its own. It's optional: without it the mall simply has neither, and nothing here needs to change when it comes or goes.

### Updating

Nothing updates by itself. A new version arrives when you pull it.

**A game was updated?** Its new version has to reach the mall's image first:

1. Merge the update in the [arcade repo](https://github.com/Thrasherop/arcade) and wait for its build.
2. In the mall repo on GitHub, merge the pull request "Arcade build-…". It appears within a day, or at once with Actions > Look for a new arcade > Run workflow. Wait for the build.
3. Update here.

**Going back to an older version:** every build is also tagged with its commit id. In `docker-compose.yml`, replace `latest` with that id and run `docker compose up -d`.

### What the container is allowed to do

| | |
|---|---|
| Read | `exhibits/` and `state/`, and nothing else on this machine |
| Write | Nothing in this folder, and not its own website either |
| Rights | None, except listening on its own port 80 |
| Network | It can make outgoing connections, which it needs only to look up Minecraft player names for Block Worlds |

Its settings (`read_only`, `cap_drop`, `no-new-privileges`) make sure of that. Leave them in when you change the file.

### If something's wrong

| What you see | Likely reason |
|---|---|
| 502 from nginx | The container isn't running: `docker compose up -d`, then read the log |
| "port is already allocated" | Something else uses 8082. Change it in `docker-compose.yml` and in the nginx site |
| A door says "Opening soon" | It's closed: `./doors open <door>`. People see it when they load the mall again |
| Block Worlds' storeroom can't be reached | Its container isn't running (`~/containers/worlds`, `docker compose ps`), or `docker-compose.yml` here lacks the network `mall-worlds` |
| Every exhibit is closed | `state/` is missing or empty. Run `./exhibit list` once |
| An exhibit is missing | Run `./exhibit list`. If it isn't listed there either, its folder is missing its `exhibit.json` |
| A game is still the old version | See Updating above |

### Removing it

`docker compose down --rmi all` removes the container and its image. The files in this folder stay until you delete them. Take the mall's site out of nginx first, or visitors get a 502 error.
