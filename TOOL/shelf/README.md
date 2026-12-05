# Shelf — Noctalia v5.5

A small, offline-first Noctalia bar widget and panel for keeping references to local files and folders.

## What it does

- Adds a `layers` icon to the Noctalia bar.
- Shows the number of saved items beside the icon.
- Opens a compact Shelf panel.
- Lets you add a file or folder by entering its absolute path (or a `~/...` path).
- Opens saved items with `xdg-open`.
- Removes references without deleting or moving the original files.
- Persists the list in Noctalia's per-plugin data directory.

## Privacy

- No HTTP calls, remote services, telemetry, or analytics.
- Stores only the path, display name, and directory flag.
- Data is stored in `shelf.json` under `noctalia.pluginDataDir()`.
- The plugin does not copy file contents.

## Important drag-and-drop limitation

Noctalia v5.5's `ui.dragSource` / `ui.dropZone` API is internal to a single Noctalia panel or bar widget. The official documentation explicitly says it does not provide OS/Wayland drag-and-drop. Therefore this initial version uses path entry rather than claiming that dragging from Filem or another application works.

## Install

Copy the contents of this folder into:

`~/.local/share/noctalia/plugins/shelf/`

Then lint:

```bash
env -u LD_LIBRARY_PATH noctalia plugins lint ~/.local/share/noctalia/plugins/shelf/
```

Enable the plugin from Noctalia Settings → Plugins (or add the local plugin directory as a source).

Add the widget to your bar from the widget picker. The widget type is:

`chris/shelf:shelf`

## Requirements

- Noctalia v5.5
- `xdg-open` for opening saved files and folders
