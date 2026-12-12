# window-tiler

Tile macOS windows into an even grid that fills the screen. One keystroke, no window manager to configure.

Most tiling tools make you memorize a direction per window: left half, top-right quarter, and so on. This one just takes whatever windows you have and works out a sensible grid for them. Five windows on a wide display becomes a 3×2. Two windows becomes side by side. You press the key and stop thinking about it.

```
┌───────────┬───────────┬───────────┐
│           │           │           │
│           │           │           │
├───────────┴─────┬─────┴───────────┤
│                 │                 │
│                 │                 │
└─────────────────┴─────────────────┘
   5 windows, tiled onto a 3 x 2 grid
```

It picks the grid shape from the screen size and the window count, aiming for cells close to a target aspect ratio, so you get usable rectangles instead of thin slivers. A short final row stretches to fill the width.

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/ryanfrigo/window-tiler/main/install.sh | bash
```

That installs the `window-tiler` command to `~/.local/bin`, installs [skhd](https://github.com/koekeishiya/skhd) if you don't have it, and binds <kbd>⌘</kbd><kbd>⌥</kbd><kbd>T</kbd> to tile the frontmost app. Windows tile flush by default; pass `--gap` if you want space between them.

skhd grabs hotkeys globally, so the default deliberately avoids <kbd>⌘</kbd><kbd>⇧</kbd><kbd>T</kbd> — that's "reopen closed tab" in every browser. Pick your own with `WINDOW_TILER_HOTKEY`:

```sh
curl -fsSL https://raw.githubusercontent.com/ryanfrigo/window-tiler/main/install.sh \
  | WINDOW_TILER_HOTKEY="ctrl + alt - t" bash
```

Note that <kbd>⌘</kbd><kbd>⌥</kbd><kbd>T</kbd> toggles the toolbar in Finder, Safari and Mail. Tiling is the more useful verb on that chord for most people, but if you disagree, the variable above is how you say so.

macOS will ask for Accessibility permission the first time, because moving another app's windows is privileged. Grant it to `skhd` (for the hotkey) or to your terminal (for running the command by hand) under **System Settings → Privacy & Security → Accessibility**.

Prefer to keep your hotkeys to yourself:

```sh
curl -fsSL https://raw.githubusercontent.com/ryanfrigo/window-tiler/main/install.sh | WINDOW_TILER_NO_HOTKEY=1 bash
```

Or skip the installer entirely — it's one file with no dependencies:

```sh
curl -fsSL https://raw.githubusercontent.com/ryanfrigo/window-tiler/main/bin/window-tiler -o ~/.local/bin/window-tiler
chmod +x ~/.local/bin/window-tiler
```

## Use

```sh
window-tiler                      # tile the frontmost app's windows
window-tiler --app "Google Chrome"  # tile a specific app
window-tiler --all                # tile everything on screen
window-tiler --left               # tile into the left half of the screen
window-tiler --right              # tile into the right half of the screen
window-tiler --gap 8              # leave 8px between windows
window-tiler --aspect 1.6         # prefer wider cells
window-tiler --dry-run            # print the layout, change nothing
window-tiler --list               # show which windows it considers tileable
```

`--dry-run` is worth knowing about before you point `--all` at a busy desktop.

### Options

| Option | What it does |
| --- | --- |
| `-a`, `--app NAME` | Tile `NAME` instead of the frontmost app. Use the process name (`iTerm2`, `Safari`, `Code`). |
| `--all` | Tile visible windows of every ordinary app. |
| `--left`, `--right` | Tile into that half of the screen only. The grid is worked out for the half, so the other half stays free. |
| `--aspect N` | Preferred cell width/height ratio. Default `1.1`. Higher is wider. |
| `--gap N` | Pixels between windows and around the screen edge. Default `0`. |
| `-n`, `--dry-run` | Print the layout it would apply. |
| `-l`, `--list` | List tileable windows and exit. |
| `-h`, `--help` | Help. |
| `-v`, `--version` | Version. |

`WINDOW_TILER_ASPECT` and `WINDOW_TILER_GAP` set the defaults if you'd rather not pass flags every time.

### Changing the hotkey

The installer writes a line to `~/.skhdrc`. Edit it to taste:

```
cmd + alt - t : /Users/you/.local/bin/window-tiler
```

Then `skhd --restart-service`. skhd's syntax is documented [here](https://github.com/koekeishiya/skhd).

Handy variants:

```
# tile every app, not just the front one
cmd + alt - a : ~/.local/bin/window-tiler --all

# a little breathing room between windows
cmd + alt - g : ~/.local/bin/window-tiler --gap 8

# wide cells, for browsers and editors
cmd + alt - e : ~/.local/bin/window-tiler --aspect 1.6
```

Whatever you pick, check it isn't already load-bearing somewhere — skhd binds globally, so it wins over the app underneath and the app just stops responding to that chord. <kbd>⌘</kbd><kbd>⌥</kbd><kbd>W</kbd> is the one to avoid: it closes every window of the front app, which is a memorable thing to lose.

## What it leaves alone

Minimized windows, full-screen windows (they own their own Space, and moving them is a mess), and anything that isn't a standard window — palettes, sheets, dialogs, the Dock.

Windows are tiled onto the active screen, meaning the one holding the focused window. Windows sitting on another display get pulled over to it. That's deliberate: gathering scattered windows is usually the point.

## How it works

A bash script wrapping two `osascript` calls, and nothing else:

1. **AppKit** (via JavaScript for Automation) reports the active screen's usable area, already excluding the menu bar and the Dock, and converts it from AppKit's bottom-left origin to the Accessibility API's top-left one.
2. **System Events** (via AppleScript) enumerates windows, computes the grid, and moves them through the macOS Accessibility API.

No compiled binary, no background process, no window manager taking over your desktop. The whole thing is about 300 readable lines, and `--dry-run` shows you exactly what it plans to do.

Two macOS details that the script handles, and that cost real time to find:

- Window lists are snapshots and can contain references to windows that have already closed. Those throw on every attribute read, so unreadable windows are dropped rather than tiled.
- Placement is AppleScript rather than JXA on purpose. Apple Event errors in JXA can surface outside the `try`/`catch` meant to contain them, which turns one dead window into a failed run. AppleScript's `try` blocks behave.

After moving each window the script reads its frame back and only counts it as tiled if it actually landed, so apps with a minimum size or a fixed aspect ratio get reported honestly instead of assumed.

## Requirements

macOS, and Accessibility permission for whatever runs it. skhd only if you want the hotkey. Tested on macOS 15 (Darwin 25) with iTerm2, Chrome, Preview, Notes and Obsidian.

## License

MIT
