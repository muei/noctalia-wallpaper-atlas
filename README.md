# Wallpaper Atlas

An independent Noctalia community plugin: browse wallpaper sources without
confusing refreshing the catalog with replacing the wallpaper.

Plugin ID: `muei/wallpaper-atlas`. First source: Bing (up to eight recent images).
Requires Noctalia plugin API 22 or later and `xdg-open` for source links.

## Behavior

- **Refresh list** requests recent metadata and the selected thumbnail only.
- **Previous / Next** browse the catalog, wrapping at the ends; they never apply.
- **Download & apply** explicitly downloads UHD (1080p fallback), then calls
  Noctalia's native `setWallpaper`. Already downloaded originals are reused.
- There is no automatic rotation, no change on startup, and no infinite random
  Bing feed. Bing may ignore the requested market and return regional results.
- English and Chinese UI. Set `market` (default `en-US`) in plugin settings.
- Cached images live in Noctalia's per-plugin `pluginDataDir`, not this repo.
  Cache pruning and persistent offline catalogs are not implemented in v0.1.
- TLS verification stays enabled; no credentials or external downloader needed.
  Downloaded originals use a `.part` path and are renamed before applying.

## Local development

```sh
noctalia plugins lint .
lua tests/run.lua
```

Add the parent directory (`~/github/muei`) as a **path plugin source** in
Noctalia's plugin settings, then enable `muei/wallpaper-atlas`. Keep the existing
Daily Wallpaper plugin disabled while explicitly testing wallpaper application
to prevent its automatic daily changes competing with this browser.

Open without adding a bar widget:

```sh
noctalia msg panel-toggle muei/wallpaper-atlas:browser
noctalia msg plugin muei/wallpaper-atlas:service all refresh
noctalia msg plugin muei/wallpaper-atlas:service all next
```

Optional bar widget type: `muei/wallpaper-atlas:widget`. This project does not
modify your Noctalia config, install itself, or replace built-in Wallpaper.

## Architecture

`providers/bing.luau` implements pure URL construction and response mapping to
`{id, source, title, credit, date, link, thumbnailUrl, imageUrl, fallbackUrl}`.
`service.luau` owns asynchronous I/O and shared state. `panel.luau` observes state
and sends fixed IPC actions. `widget.luau` only opens the browser.

Future sources implement the same contract and are registered in the service;
the panel does not depend on Bing response fields.

The source intentionally uses the Lua-compatible subset of Luau, so offline
tests run with Lua 5.5 and mocked Noctalia APIs. They cover URL validation,
duplicate records, list refresh vs apply, wrapped navigation, original-cache
reuse, UHD fallback, stale async callbacks and network failures. Tests never
change real wallpapers, write actual cache images or call the network.

Native panel rendering and live Noctalia module loading still require a manual
local-plugin test; manifest lint and offline mocks are not that acceptance test.

## License and image rights

Plugin code is MIT licensed. Bing images remain subject to their respective
copyrights and source terms; this repository contains no redistributed images.
