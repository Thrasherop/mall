# The mall's folder

This folder runs **mall.thrasherop.dev**: a 3D mall with the arcade, library, gallery and Block by Block. One container serves a finished website. A second, small one, `mall-db`, keeps what visitors leave behind: high scores, things on the floor and in the lockers, and reviewers' notes about the horses. There are no accounts.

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
| See what mall-db keeps, and if it's well | `./db status` |
| Take new horse notes again after too many came in | `./db open notes` |
| Read the notes about the horses | `cat mall-db/export/horse-notes.json`, or `./db notes` |
| Remove a score, or a whole table | `./db scores`, `./db remove skyhop 3`, `./db clear skyhop` |
| Everything else mall-db can do | `./db help` |
| Set the password of the lockers' management terminal | [Lockers](#mall-db-what-visitors-leave-behind) |
| Open or close a door to the sign-in rooms | `./doors list`, `./doors open gallery`, `./doors close gallery` (and `library`) |

**Worth backing up:** `exhibits/` and `mall-db/`. They aren't on GitHub. Everything else here can be downloaded again.

**Safe to know:** stopping, updating or deleting the containers loses nothing. What mall-db keeps is in the folder `mall-db/`, and games are saved in each visitor's own browser.

## What's in this folder

| | |
|---|---|
| `docker-compose.yml` | How the containers run (`compose.yaml` in the repo) |
| `exhibits/` | Other people's art for the gallery. The container can only read it |
| `exhibit` | The script that opens and closes exhibits |
| `doors` | The script that opens and closes the doors to the sign-in rooms in Nextcloud |
| `db` | The script for everything mall-db keeps |
| `.env` | Made by you, only for the lockers' management: its password. Keep it out of any repo |
| `mall-db/` | Made by you, filled by mall-db: `mall.db`, `backups/`, and `export/horse-notes.json` for reading |
| `state/` | Made by the scripts `exhibit` and `doors`: which exhibits are closed, which doors are open. The container can only read it |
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
- **Block by Block** gets its downloads from a separate container, in the [worlds repo](https://github.com/Thrasherop/worlds) (private for now). Without it, that shop says its storeroom can't be reached, and the rest of the mall works.

### mall-db: what visitors leave behind

A small program with one SQLite file, from the [mall-db repo](https://github.com/Thrasherop/mall-db). Only the mall reaches it: it has no port here and no way to the internet. **The mall works without it:** scores, the shared floor and the lockers then aren't offered, and notes about the horses wait in the writer's browser until it is back.

**First start.** The folder has to be there first, or Docker makes one that belongs to root:

```sh
mkdir -p mall-db && ls -ldn mall-db      # should show 1000 1000; if not, change "user:" in docker-compose.yml to what it shows
docker compose up -d
./db status
```

**Horse notes.** Visitors type a name once and write; there are no accounts or links, and a name proves nothing. More than 10 KB within ten minutes, from everyone together, closes the notes until you run `./db open notes`. What was written meanwhile waits in the browser.

**Reading the notes without any program:** `mall-db/export/horse-notes.json` always has all current ones, a moment after they were written. No addresses are in it. `./db history <horse>` shows every older version.

**Lockers.** Visitors pick a number and a password and leave things there; the sweeping doesn't reach them. The management terminal in the locker room lists every locker with its password and can remove one. It is off until it has a password of its own, in a file `.env` in this folder:

```sh
( umask 077; nano .env )      # one line:  LOCKERS_PASSWORD='...'
docker compose up -d
./db status                   # should say that the management terminal is on
```

The single quotes keep signs like `$` and `#` as they are. Visitors' locker passwords are kept as typed, also in the copies, so treat those as private.

**Copies.** `mall-db/backups/` has one for each of the last 14 days, and one from before each update of the database. A copy beside the original doesn't help when the disk dies, so include `mall-db/` in your own backup. Copy from `backups/`: those files are always whole. To put one back:

```sh
docker compose stop mall-db
mkdir -p mall-db/aside && mv mall-db/mall.db* mall-db/aside/
cp mall-db/backups/mall-2026-12-30.db mall-db/mall.db
docker compose start mall-db && ./db status
```

**Limits:** 60 things on the floor, which is swept after five minutes with nobody there; ten scores an hour, 20 things a minute put down and 40 picked up for each address; 120 lockers with 12 things in each. An `environment:` with `MOST_ITEMS`, `EMPTY_SECONDS`, `SCORES_AN_HOUR`, `DROPS_A_MINUTE`, `TAKES_A_MINUTE`, `LOCKERS` or `LOCKER_THINGS` changes them. Games run in the visitor's browser, so someone determined can send a made-up score: `./db remove` takes it away.

### Updating

Nothing updates by itself. A new version arrives when you pull it.

**A game was updated?** Its new version has to reach the mall's image first:

1. Merge the update in the [arcade repo](https://github.com/Thrasherop/arcade) and wait for its build.
2. In the mall repo on GitHub, merge the pull request "Arcade build-…". It appears within a day, or at once with Actions > Look for a new arcade > Run workflow. Wait for the build.
3. Update here.

**Going back to an older version:** every build is also tagged with its commit id. In `docker-compose.yml`, replace `latest` with that id and run `docker compose up -d`.

### What the containers are allowed to do

| | `mall` | `mall-db` |
|---|---|---|
| Read | `exhibits/`, `stls/` and `state/`, and nothing else on this machine | `mall-db/` |
| Write | Nothing in this folder, and not its own website either | `mall-db/` |
| Rights | None, except listening on its own port 80 | None. It runs as user 1000 |
| Network | It can make outgoing connections, which it needs only to look up Minecraft player names for Block by Block | Only the mall and the worlds container. No internet |

Its settings (`read_only`, `cap_drop`, `no-new-privileges`) make sure of that. Leave them in when you change the file.

### If something's wrong

| What you see | Likely reason |
|---|---|
| 502 from nginx | The container isn't running: `docker compose up -d`, then read the log |
| "port is already allocated" | Something else uses 8082. Change it in `docker-compose.yml` and in the nginx site |
| A door says "Opening soon" | It's closed: `./doors open <door>`. People see it when they load the mall again |
| Block by Block' storeroom can't be reached | Its container isn't running (`~/containers/worlds`, `docker compose ps`), or `docker-compose.yml` here lacks the network `mall-worlds` |
| Every exhibit is closed | `state/` is missing or empty. Run `./exhibit list` once |
| An exhibit is missing | Run `./exhibit list`. If it isn't listed there either, its folder is missing its `exhibit.json` |
| No scores and nothing can be put down | `./db status`, then `docker compose logs --tail 30 mall-db` |
| mall-db keeps restarting: "unable to open" or "EACCES" | The folder `mall-db/` belongs to someone else: `sudo chown -R 1000:1000 mall-db` |
| mall-db says "NOT STARTED, and nothing was changed" | The file is damaged, or from a newer version. Put a copy back, see above, or update |
| "Notes are closed" in the Stables | More than 10 KB of notes came in within ten minutes. `./db notes` shows them; `./db open notes` when all is well |
| A game is still the old version | See Updating above |

### Removing it

`docker compose down --rmi all` removes the containers and their images. The files in this folder stay until you delete them. Take the mall's site out of nginx first, or visitors get a 502 error.
