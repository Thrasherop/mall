# Putting the mall on the server

Nothing here has been done yet.

1. create the GitHub repo `mall` (default branch `main`) and push this one, including `.github/workflows/build-and-push.yml`. a token can't change workflow files, so that one has to come from the owner.
2. **GitHub:** the workflow publishes `ghcr.io/thrasherop/mall`. Then **the owner** makes that package public, or the server can't pull it.
3. **Server:** add `deploy/compose.yaml`. Check that port 8086 is free first (`ss -ltn`). Then `curl http://127.0.0.1:8086/healthz` should say `ok`.
4. **Server:** add `deploy/nginx-mall.conf`, copying the certificate lines from the existing block.
5. **Server:** extend the certificate. List every name it covers today (`sudo certbot certificates`) plus the new one: `sudo certbot --nginx --cert-name <name> --expand -d <each existing name> -d mall.thrasherop.dev`
6. `sudo nginx -t`, then `sudo systemctl reload nginx`.
7. Check from a computer: `node tests/check.mjs https://mall.thrasherop.dev`

**Order:** put the arcade up first or at the same time. Until then, set `"soon": true` on it here, or its door leads nowhere.

**Undo:** remove the nginx block and stop the stack.
