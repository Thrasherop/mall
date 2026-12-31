# Putting the mall on the server

**First** publish the arcade's image (steps 1 to 4 of the arcade's docs/DEPLOY.md). The mall's image takes the games from it. Then the image of [mall-db](https://github.com/Thrasherop/mall-db), and make both public. Without mall-db, take its part out of the compose file; the mall works without it.

1. **GitHub:** create the repo `mall` (default branch `main`) and push this one, including `.github/workflows/build-and-push.yml`. A token needs the `workflow` right for that file.
2. **GitHub:** the workflow publishes `ghcr.io/thrasherop/mall`. Then make that package public, or the server can't pull it.
3. **Server:** make a folder for the mall and put everything from `deploy/` in it, except the nginx file. Its [README](../deploy/README.md) says how to run it from then on. Then `mkdir -p state exhibits stls mall-db && docker compose up -d`. The folder `mall-db` must belong to user 1000, or change `user:` in the compose file. Check that port 8082 is free first (`ss -ltn`). Then `curl http://127.0.0.1:8082/healthz` should say `ok`.
   The mall joins the network `mall-worlds`, which the `worlds` stack makes, so set that one up first (its docs/DEPLOY.md). Without Block by Block, take the `networks` lines out of the compose file; the shop then says its storeroom can't be reached.
4. **Server, only if there are exhibits:** they aren't in this repo or in the image. On the computer that has them, `node tools/exhibits.mjs` makes them ready in `dist-exhibits/`. Copy what's in there to `exhibits/` beside `compose.yaml` on the server, for example `rsync -a --delete --exclude README.md dist-exhibits/ <server>:<folder>/exhibits/`. The mall reads that folder and can't change it. How to add, change, close and remove them later is in [deploy/exhibits/README.md](../deploy/exhibits/README.md). Then run `./exhibit list` once: it makes the `state` folder, and until then every exhibit is closed. No restart is needed. Without the folder, the gallery simply doesn't have that room.
5. **Server, only if there are printable horses:** their STL files go to `stls/` beside `compose.yaml`, named after the horse and its round, such as `sophia-r4.stl`. The page offers what is there, see [HORSES.md](HORSES.md). They are large, so mind the server's bandwidth.
6. **Server:** add `deploy/nginx-mall.conf`, copying the certificate lines from a site you already have.
7. **Server:** extend the certificate, for `mall` and `arcade`. List every name it covers today (`sudo certbot certificates`) plus the new one: `sudo certbot --nginx --cert-name <name> --expand -d <each existing name> -d mall.thrasherop.dev -d arcade.thrasherop.dev`
8. `sudo nginx -t`, then `sudo systemctl reload nginx`.
9. Check from a computer: `node tests/check.mjs https://mall.thrasherop.dev`

**A game was updated?** The arcade publishes a new image, but the mall is pinned to one exact build of it, in the `Dockerfile`. Once a day a workflow proposes a newer one as a pull request (or at once: Actions, Look for a new arcade, Run workflow). Merge it, wait for the mall's build, then update the container. By hand, or to go back: `node tools/arcade.mjs --apply build-<number>`.

**Saved games** belong to `mall.thrasherop.dev`. That's why `arcade.thrasherop.dev` redirects instead of being a second copy. Saves from `orrery.thrasherop.dev` don't carry over.

**Undo:** remove the nginx blocks and stop the stack.
