# Wallpaper Atlas

An independent Noctalia community plugin: browse wallpaper sources without
confusing refreshing the catalog with replacing the wallpaper.

Plugin ID: `muei/wallpaper-atlas`. Sources: Local and Bing (up to eight recent images).
Requires Noctalia plugin API 25 or later, `xdg-open` for source links, and
`realpath` for path guards. No shell helper or `gio` is required.

## Behavior

- **Refresh list** requests recent metadata and the selected thumbnail only.
- **Daily Bing wallpaper is enabled by default.** A separate service checks at
  startup and every 10 minutes and applies the latest Bing image at most once
  per local calendar day. It does not change the browser's source or selection.
  Turn it off in the plugin's native settings to use manual wallpaper changes only.
  The first enabled run may download and apply immediately.
- A persistent `daily.json` marker in `pluginDataDir` prevents repeated automatic
  changes after restarts. If Bing still returns the previous image, no reapply
  occurs; it retries later for a newly published image. Network/download failures
  retain the current wallpaper and retry no more often than every 30 minutes.
  The daily service reuses saved originals and respects the save-directory setting.
- A native toolbar, filter input, Local/Bing source buttons, scrolling three-column
  thumbnail grid and fixed selection footer follow Noctalia's Wallpaper/Wallhaven
  design. Selected thumbnails have a primary-color border. Click only selects;
  **Apply** is explicit. The footer shows title, credit/date or path and file state.
- **Local** lists folders and regular images in the current directory, sorts
  folders first by name, and offers Apply/Delete without a Download button.
  Click a folder to enter it; the up-arrow returns to its parent, stopping at
  the save directory root. It skips symlinks, empty files and non-image extensions.
  JPG/JPEG, PNG, WebP, GIF,
  BMP, AVIF and TIFF are included; host decoder support determines rendering.
- Source buttons change the current view without rewriting the default source
  setting. Filtering is local and never sends search text to Bing. Refresh scans
  Local or reloads Bing's recent metadata; it does not offer infinite random images.
- **Download** saves UHD (1080p fallback) without changing wallpaper.
- **Apply** reuses the saved original, or downloads it first, then calls
  Noctalia's native `setWallpaper`. The saved filename uses the source and
  stable image ID, not a refresh timestamp; the same image is not downloaded
  again when already present. This is ID-based, not cross-provider pixel dedup.
- **Delete…** asks for confirmation, then permanently deletes the saved image
  through Noctalia's native `removeFile()` API. **This cannot be undone and does
  not use the trash.** It never deletes the online catalog entry or preview cache.
  Active wallpapers on any output, file symlinks, directories, and files outside
  the save directory tree are refused. The disabled Delete button explains
  current-wallpaper protection in its tooltip and the footer; switch to another
  image first. Local images need not have a plugin-generated
  filename. Successful local deletion rescans the list; failures keep the image
  listed and display the native error.
- There is no infinite random Bing feed. Bing may ignore the requested market
  and return regional results. Daily automation always uses Bing; Local remains
  a manual browser. Do not simultaneously enable another automatic wallpaper
  plugin or Noctalia's built-in rotation if you want one automatic owner.
- English and Chinese UI. The panel's gear opens Noctalia's native plugin
  settings: source, `market` (default `en-US`), `save_directory`, and
  `daily_enabled` (default `true`).
- Leave `save_directory` empty to follow `noctalia.wallpaperDirectory()`; use
  an absolute or `~/` path to override it. If neither is configured, downloading
  reports an error rather than silently choosing a directory. The resolved
  directory is shown in the panel. A custom directory must be added to Noctalia's
  Wallpaper configuration separately if you want the built-in picker to scan it.
- Previews live in Noctalia's per-plugin `pluginDataDir`; saved originals go
  directly into the chosen wallpaper directory. Cache pruning and persistent
  offline catalogs are not implemented in v0.5. Existing v0.1 originals in the
  private cache are left untouched and are not automatically migrated.
- TLS verification stays enabled; no credentials or external downloader needed.
  Downloaded originals use a `.part` path and are renamed before applying.

## Local development

```sh
noctalia plugins lint .
lua tests/run.lua
lua tests/daily.lua
```

Use the official local data-directory drop-in for a single-plugin checkout:

```sh
mkdir -p ~/.local/share/noctalia/plugins
ln -s ~/github/muei/noctalia-wallpaper-atlas ~/.local/share/noctalia/plugins/wallpaper-atlas
noctalia msg config-reload
noctalia msg plugins enable muei/wallpaper-atlas
```

The drop-in directory name must be `wallpaper-atlas` (the plugin ID suffix),
not the repository name `noctalia-wallpaper-atlas`. For a multi-plugin **path
source**, each plugin must likewise live in a subdirectory matching its ID
suffix. Do not overwrite an existing drop-in; inspect it first.

Keep the existing
Daily Wallpaper plugin disabled while explicitly testing wallpaper application
to prevent its automatic daily changes competing with this browser.

Open without adding a bar widget:

```sh
noctalia msg panel-toggle muei/wallpaper-atlas:browser
noctalia msg plugin muei/wallpaper-atlas:service all refresh
noctalia msg plugin muei/wallpaper-atlas:service all next
noctalia msg plugin muei/wallpaper-atlas:service all source local
noctalia msg plugin muei/wallpaper-atlas:service all source bing
noctalia msg settings-open-plugin muei/wallpaper-atlas
```

Optional bar widget type: `muei/wallpaper-atlas:widget`. This project does not
modify your Noctalia config, install itself, or replace built-in Wallpaper.

## Architecture

`providers/bing.luau` implements pure URL construction and response mapping to
`{id, source, title, credit, date, link, thumbnailUrl, imageUrl, fallbackUrl}`.
`service.luau` owns browser I/O and shared state. `daily.luau` owns the independent
daily schedule and durable last-applied marker. `panel.luau` observes state
and sends fixed IPC actions. `widget.luau` only opens the browser.

Future sources implement the same contract and are registered in the service;
the panel does not depend on Bing response fields.

Local directory enumeration and file classification use Noctalia's native
`listDir()` / `fileInfo()` APIs and Luau sorting, not a shell scanner. Those
APIs follow symlinks and do not expose canonical paths, so a direct argv
`realpath` call validates the directory boundary and skips symlink entries.
Path checks are batched (64 entries maximum); NUL-delimited results preserve
spaces, quotes and newlines. No shell parsing is used for browsing.

Deletion validates the confirmed ID/path and canonical directory boundary,
rejects symlinks and current wallpapers, then calls native `removeFile()`.
The former trash shell helper has been removed. No Python or Node service is
needed. Local browsing stays within the
configured save-directory tree rather than scanning the whole filesystem.

The source intentionally uses the Lua-compatible subset of Luau, so offline
tests run with Lua 5.5 and mocked Noctalia APIs. They cover URL validation,
duplicate records, list refresh vs apply, wrapped navigation, original-cache
reuse, UHD fallback, stale async callbacks, directory settings, confirmation
validation, folder navigation, current-wallpaper protection, symlinks,
permission failures, native deletion and network failures.
Tests never
change real wallpapers, write actual cache images or call the network.

Local loading on Noctalia 5.8.0 has been verified: all three entries load,
the service runs, panel IPC opens the browser, and Bing previews are cached.
Native deletion has also passed a live IPC smoke test using a disposable image
created specifically for the test; no existing user image was deleted.
Visual layout and wallpaper application still need manual acceptance;
manifest lint and offline mocks are not that acceptance test.

## License and image rights

Plugin code is MIT licensed. Bing images remain subject to their respective
copyrights and source terms; this repository contains no redistributed images.
