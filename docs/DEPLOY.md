# Putting the mall on the server

Nothing here has been done yet.

**First** publish the arcade's image (steps 1 to 4 of the arcade's docs/DEPLOY.md). The mall's image takes the games from it.

1. create the GitHub repo `mall` (default branch `main`) and push this one, including `.github/workflows/build-and-push.yml`. a token can't change workflow files, so that one has to come from the owner.
2. **GitHub:** the workflow publishes `ghcr.io/thrasherop/mall`. Then **the owner** makes that package public, or the server can't pull it.
3. **Server:** add `deploy/compose.yaml`, with `deploy/exhibit` beside it. Run `./exhibit list` once: it makes the `state` folder. Until then every exhibit is closed ([PUBLIC-ROOMS.md](PUBLIC-ROOMS.md)). Check that port 8086 is free first (`ss -ltn`). Then `curl http://127.0.0.1:8086/healthz` should say `ok`.
   The mall joins the `mall-worlds` network, so start the `worlds` stack first (its docs/DEPLOY.md). Without it, make the network by hand (`docker network create --internal mall-worlds`); Block Worlds then says its storeroom can't be reached.
4. **Server:** add `deploy/nginx-mall.conf`, copying the certificate lines from the existing block.
5. **Server:** extend the certificate, for `mall` and `arcade`. List every name it covers today (`sudo certbot certificates`) plus the new one: `sudo certbot --nginx --cert-name <name> --expand -d <each existing name> -d mall.thrasherop.dev -d arcade.thrasherop.dev`
6. `sudo nginx -t`, then `sudo systemctl reload nginx`.
7. Check from a computer: `node tests/check.mjs https://mall.thrasherop.dev`

**A game was updated?** The arcade publishes a new image, but the mall keeps the one it was built with. Run the mall's workflow again ("Run workflow"), then update the container.

**Saved games** belong to `mall.thrasherop.dev`. That's why `arcade.thrasherop.dev` redirects instead of being a second copy. Saves from `orrery.thrasherop.dev` don't carry over.

**Undo:** remove the nginx blocks and stop the stack.
