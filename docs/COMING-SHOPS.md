# Two shops that aren't open yet

Both have a front upstairs marked "Opening soon". Nothing behind them is built.

## Block Worlds: Minecraft downloads

**What makes it hard:** worlds are large, and a server folder is full of private things: chat logs, IP addresses, passwords in settings files.

**How it will work**

- **A separate small service** in its own container, with no internet, no way to write, and no port of its own. It sees only the world folders on its list, read-only. The mall passes downloads through.
- **Only the world itself is ever sent,** chosen by a list of what may go and not by what may not: the world folder, with its players' inventories, and its Nether and End. Settings, logs, plugins and everything else in the server folder stay behind because nobody listed them. A Nether and End kept in separate folders are put back where the normal game expects them.
- **You give your player name.** Only someone who has played on a world can download it. This is a light gate and not a login: anyone who knows a player's name can use it.
- **A running world** can copy badly. The shop says so and lets people try anyway.
- **Against scanners and overuse:** each download needs a fresh one-time link that the shop asks for, a few run at a time at a limited speed, and there are totals per day and week. Reaching one closes the shop ("Closed for restocking") until it's opened again by hand.
- **Adding a world** is one command on the server. It shows exactly what would be shared, and asks first. The list of worlds stays on the server and isn't in this repo.

## The Gallery: photos in Nextcloud

A Nextcloud app like the library, so the photos never leave Nextcloud and its permissions decide. Its design comes next, together with the library's. What the two can share:

| Shared | Library only | Gallery only |
|---|---|---|
| The page and its rules, the kit, opening files, the plain list, the tests | bookcases, books, requests at the desk | frames, rooms laid out from albums |

A small public library and gallery, open to everyone inside the mall, are planned as well. They would use only files placed in this repo by hand, with the source and licence of each.
