# Todo Manager for Noctalia v5

A local-first task manager panel for Noctalia v5. It stores tasks in Noctalia's per-plugin data directory and does not require a network connection, database, Obsidian vault, or external service.

## Features in this build

- Today, Upcoming, Inbox, All, Overdue, and Completed views
- Create, edit, complete/reopen, and delete tasks
- Subtasks
- Due dates (`YYYY-MM-DD`)
- None / Low / Medium / High / Urgent priorities
- Project lists (Inbox plus Personal, Work, Study by default), with create/rename/delete actions
- Tags and notes
- Daily, weekly, and monthly recurrence (completion creates the next occurrence)
- Search by task title, notes, or tags; filter by project and priority
- Filter by project and priority
- Sort by due date, priority, or creation time
- Open/completed/overdue counters
- Export backup to clipboard and import JSON backup
- Compact bar widget that opens the attached panel
- Persistent local JSON storage across Noctalia restarts and plugin updates

## Install

The plugin folder must be named `todo-manager` and placed in Noctalia's local plugin directory:

```bash
mkdir -p ~/.local/share/noctalia/plugins
```

Copy the `todo-manager` folder there. If you downloaded the ZIP, extract it and run:

```bash
mkdir -p ~/.local/share/noctalia/plugins
cp -r ~/Downloads/noctalia-todo-manager ~/.local/share/noctalia/plugins/todo-manager
```

If your download location differs, adjust the source path. The resulting layout must be:

```text
~/.local/share/noctalia/plugins/todo-manager/
├── plugin.toml
├── widget.luau
├── panel.luau
└── README.md
```

Then reload Noctalia's configuration (or restart Noctalia), open **Settings → Plugins**, and enable **Todo Manager**. Add its **Todo** widget to your bar from the widget picker.

You can also toggle the panel from a terminal:

```bash
noctalia msg panel-toggle chris/todo-manager:panel
```

## Data location

Tasks are stored at:

```text
$XDG_STATE_HOME/noctalia/plugins/chris/todo-manager/tasks.json
```

If `XDG_STATE_HOME` is unset, Noctalia uses its default state directory (commonly `~/.local/state`). The plugin uses `noctalia.pluginDataDir()` rather than saving inside its install folder, so updates do not overwrite task data.

## Date and recurrence notes

- Enter due dates as `YYYY-MM-DD`, for example `2026-11-20`.
- A recurring task creates its next occurrence when completed.
- Monthly recurrence preserves the day number where possible and clamps to the last day of shorter months.
- This version does not run a separate reminder daemon or send scheduled notifications while the panel is closed.

## Backup

Use **Export backup** to copy the complete JSON data to the clipboard. Paste that JSON into the import field and press Enter to restore it. Import replaces the current task data, so export a backup first if you need to preserve the current list.

## Remove

Disable the plugin in Noctalia, then remove:

```bash
rm -rf ~/.local/share/noctalia/plugins/todo-manager
```

Your task data is separate from the plugin folder and is not removed by that command. To remove the data too, first inspect the plugin data directory and delete it manually.

## Compatibility

Manifest uses `plugin_api = 9` for Noctalia v5 panel UI with callback closures. Noctalia's plugin system is evolving; if a future release changes panel APIs, compatibility may need an update.
