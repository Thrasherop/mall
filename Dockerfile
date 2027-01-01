# syntax=docker/dockerfile:1
# 1. Export the 3D hall.  2. Assemble and compress the site.  3. Serve it with Caddy.

# The arcade this mall is built with: one exact build. tools/arcade.mjs changes it, and a pull request proposes each new one.
ARG ARCADE=ghcr.io/thrasherop/arcade:build-13@sha256:20f032d7c03624a227214d3c4a2b6155f70e561bf50b21222c0d29b8d1e89cca

# The room kit, exactly the release and commit in package-lock.json. It lands in site/kit and room/kit.
FROM node:22-bookworm-slim AS kit
WORKDIR /src
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --no-audit --no-fund

FROM node:22-bookworm-slim AS room
ARG GODOT_VERSION=4.7.2
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip && rm -rf /var/lib/apt/lists/*
COPY tools/fetch-from-zip.mjs /tools/
# Only the one web template is fetched, not the 1.3 GB bundle. Change both checksums when changing the version.
RUN set -eux; base="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"; \
    curl -fsSL -o /tmp/godot.zip "$base/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip"; \
    echo "9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65  /tmp/godot.zip" | sha512sum -c -; \
    unzip -q /tmp/godot.zip -d /tmp; mv /tmp/Godot_v${GODOT_VERSION}-stable_linux.x86_64 /usr/local/bin/godot; rm /tmp/godot.zip; \
    t="/root/.local/share/godot/export_templates/${GODOT_VERSION}.stable"; mkdir -p "$t"; \
    node /tools/fetch-from-zip.mjs "$base/Godot_v${GODOT_VERSION}-stable_export_templates.tpz" "$t" 'web_nothreads_release.zip|version.txt'; \
    echo "d3ee2f08cef0cf3cf6678a6355a92a8db48ccdd35cbd2e8bfd5f0e8a0b4032a0  $t/web_nothreads_release.zip" | sha256sum -c -
WORKDIR /src
COPY room ./room
COPY --from=kit /src/room/kit ./room/kit
COPY tools/build-room.sh tools/presets.mjs tools/pictures.mjs ./tools/
RUN sh tools/build-room.sh

FROM ${ARCADE} AS arcade

FROM node:22-bookworm-slim AS site
WORKDIR /src
COPY . .
COPY --from=kit /src/site/kit ./site/kit
COPY --from=kit /src/room/kit ./room/kit
COPY --from=room /src/room/build ./room/build
# The games: the finished site out of the arcade's own image. Give another one with --build-arg ARCADE=...
COPY --from=arcade /srv /arcade
# Over it the arcade's room in this building, and the newer cabinets.
RUN node tools/new-arcade.mjs /arcade && node tools/build.mjs --no-local --arcade /arcade

FROM caddy:2-alpine
COPY Caddyfile /etc/caddy/Caddyfile
COPY --from=site /src/dist /srv
COPY --from=site /arcade /srv-arcade
EXPOSE 80
HEALTHCHECK CMD wget -qO- http://127.0.0.1/healthz || exit 1
