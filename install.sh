#!/usr/bin/env bash
#
# window-tiler installer.
#
#   curl -fsSL https://raw.githubusercontent.com/ryanfrigo/window-tiler/main/install.sh | bash
#
# Installs the window-tiler command, then (unless told not to) installs skhd and
# binds a hotkey to it.
#
# Knobs, all optional:
#   WINDOW_TILER_BIN_DIR   where to install       (default: ~/.local/bin)
#   WINDOW_TILER_HOTKEY    skhd hotkey to bind    (default: "cmd + alt - t")
#   WINDOW_TILER_ARGS      args for the hotkey    (default: none, so no gaps)
#   WINDOW_TILER_NO_HOTKEY set to 1 to install the command only
#   WINDOW_TILER_REF       branch or tag to fetch (default: main)

set -euo pipefail

REPO="${WINDOW_TILER_REPO:-ryanfrigo/window-tiler}"
REF="${WINDOW_TILER_REF:-main}"
BIN_DIR="${WINDOW_TILER_BIN_DIR:-$HOME/.local/bin}"
# cmd + shift - t is "reopen closed tab" in every browser, so it is not a
# neighbourly default to steal. skhd grabs hotkeys globally.
HOTKEY="${WINDOW_TILER_HOTKEY:-cmd + alt - t}"
# Empty by default, so windows tile flush against each other. Set it to
# something like "--gap 8" if you want breathing room between them.
HOTKEY_ARGS="${WINDOW_TILER_ARGS-}"
NO_HOTKEY="${WINDOW_TILER_NO_HOTKEY:-0}"
SKHDRC="${WINDOW_TILER_SKHDRC:-$HOME/.skhdrc}"
TARGET="$BIN_DIR/window-tiler"
HOTKEY_CMD="$TARGET${HOTKEY_ARGS:+ $HOTKEY_ARGS}"

say()  { printf '  %s\n' "$1"; }
step() { printf '\n==> %s\n' "$1"; }
warn() { printf '  !  %s\n' "$1" >&2; }
die()  { printf '\nwindow-tiler install failed: %s\n' "$1" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || die "macOS only."

printf 'window-tiler installer\n'

# --- 1. the command ----------------------------------------------------------
step "Installing window-tiler to $BIN_DIR"
mkdir -p "$BIN_DIR" || die "could not create $BIN_DIR"

SRC="https://raw.githubusercontent.com/$REPO/$REF/bin/window-tiler"
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT

if [ -f "./bin/window-tiler" ]; then
  # Running from a clone.
  cp "./bin/window-tiler" "$TMP"
  say "copied from local checkout"
else
  curl -fsSL "$SRC" -o "$TMP" || die "could not download $SRC"
  say "downloaded from $REPO@$REF"
fi

# Refuse to install something that isn't the script we expect.
head -n 1 "$TMP" | grep -q '^#!/usr/bin/env bash' || die "downloaded file is not a shell script"
grep -q 'window-tiler' "$TMP" || die "downloaded file does not look like window-tiler"

install -m 0755 "$TMP" "$TARGET" || die "could not write $TARGET"
say "installed $TARGET"

case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *) warn "$BIN_DIR is not on your PATH. Add this to your shell profile:"
     warn "    export PATH=\"$BIN_DIR:\$PATH\"" ;;
esac

# --- 2. the hotkey -----------------------------------------------------------
if [ "$NO_HOTKEY" = "1" ]; then
  step "Skipping hotkey setup (WINDOW_TILER_NO_HOTKEY=1)"
else
  step "Setting up the $HOTKEY hotkey"

  if ! command -v skhd >/dev/null 2>&1; then
    if command -v brew >/dev/null 2>&1; then
      say "installing skhd (hotkey daemon)..."
      # </dev/null matters: piped into bash, stdin *is* the rest of this
      # script, and brew reads from it. Without this, brew eats the remaining
      # lines and the install stops here, halfway done.
      brew install koekeishiya/formulae/skhd >/dev/null </dev/null || die "brew install skhd failed"
    else
      warn "Homebrew not found, so skhd could not be installed."
      warn "Install Homebrew (https://brew.sh) and re-run, or bind the hotkey yourself:"
      warn "    $HOTKEY_CMD"
      NO_HOTKEY=1
    fi
  fi
fi

if [ "$NO_HOTKEY" != "1" ]; then
  BINDING="$HOTKEY : $HOTKEY_CMD"

  if [ -f "$SKHDRC" ] && grep -qF "$TARGET" "$SKHDRC"; then
    say "binding already present in $SKHDRC, leaving it alone"
  elif [ -f "$SKHDRC" ] && grep -q "^[[:space:]]*$(printf '%s' "$HOTKEY" | sed 's/[][\.*^$/]/\\&/g')[[:space:]]*:" "$SKHDRC"; then
    # Somebody else already owns this hotkey. Never silently steal it.
    warn "$HOTKEY is already bound to something else in $SKHDRC."
    warn "Leaving your config untouched. To bind a different key, add:"
    warn "    <your hotkey> : $HOTKEY_CMD"
  else
    if [ -f "$SKHDRC" ]; then
      BACKUP="$SKHDRC.backup.$(date +%Y%m%d%H%M%S)"
      cp "$SKHDRC" "$BACKUP"
      say "backed up $SKHDRC to $BACKUP"
      printf '\n' >>"$SKHDRC"
    fi
    {
      printf '# Tile the frontmost app'\''s windows into a grid (window-tiler).\n'
      printf '%s\n' "$BINDING"
    } >>"$SKHDRC"
    say "added binding to $SKHDRC"
  fi

  if skhd --restart-service >/dev/null 2>&1 </dev/null; then
    say "restarted the skhd service"
  elif skhd --start-service >/dev/null 2>&1 </dev/null; then
    say "started the skhd service"
  else
    warn "could not start skhd automatically. Run: skhd --start-service"
  fi
fi

# --- 3. what's left for the human -------------------------------------------
step "Done"
say "Try it:   window-tiler --dry-run"
say "Tile now: window-tiler"
if [ "$NO_HOTKEY" != "1" ]; then
  say "Hotkey:   $HOTKEY"
fi

cat <<'EOF'

  One thing macOS needs from you: Accessibility permission. Moving another
  app's windows is a privileged action, so grant it to whatever triggers the
  tiling, then try again:

    System Settings > Privacy & Security > Accessibility

  Enable skhd there if you use the hotkey, and your terminal if you run
  window-tiler by hand. macOS usually prompts on the first attempt.

EOF
