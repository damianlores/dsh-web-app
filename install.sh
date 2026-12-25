#!/usr/bin/env bash
# Install dsh-web-app for the current user. No root required.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOME_DIR="${HOME:?HOME must be set}"
BIN_DIR="${DSH_WEB_INSTALL_BIN:-$HOME_DIR/.local/bin}"
DATA_HOME="${XDG_DATA_HOME:-$HOME_DIR/.local/share}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME_DIR/.config}"
APPS_DIR="$DATA_HOME/applications"
ICON_DIR="$DATA_HOME/icons/hicolor/scalable/apps"
PROFILE_DIR="$DATA_HOME/dsh-web/profile"
AUTOSTART_DIR="$CONFIG_HOME/autostart"

say() { printf '==> %s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }

say "Installing DeepSeek Harness web app files..."
install -d "$BIN_DIR" "$APPS_DIR" "$ICON_DIR" "$PROFILE_DIR/chrome" "$AUTOSTART_DIR"

install -m 755 "$REPO_DIR/bin/dsh-web-launch" "$BIN_DIR/dsh-web-launch"
install -m 755 "$REPO_DIR/bin/dsh-web-tray" "$BIN_DIR/dsh-web-tray"
install -m 644 "$REPO_DIR/share/icons/dsh-web.svg" "$ICON_DIR/dsh-web.svg"
install -m 644 "$REPO_DIR/share/icons/dsh-web-on.svg" "$ICON_DIR/dsh-web-on.svg"
install -m 644 "$REPO_DIR/share/icons/dsh-web-off.svg" "$ICON_DIR/dsh-web-off.svg"
install -m 644 "$REPO_DIR/share/firefox-profile/user.js" "$PROFILE_DIR/user.js"
install -m 644 "$REPO_DIR/share/firefox-profile/chrome/userChrome.css" "$PROFILE_DIR/chrome/userChrome.css"

sed_escape() { printf '%s' "$1" | sed -e 's/[\\&|]/\\&/g'; }
render() {
  local src="$1" dest="$2"
  sed -e "s|@LAUNCHER@|$(sed_escape "$BIN_DIR/dsh-web-launch")|g" \
      -e "s|@TRAY@|$(sed_escape "$BIN_DIR/dsh-web-tray")|g" "$src" >"$dest"
  chmod 644 "$dest"
}
render "$REPO_DIR/share/applications/dsh-web.desktop.in" "$APPS_DIR/dsh-web.desktop"
render "$REPO_DIR/share/applications/dsh-web-tray.desktop.in" "$AUTOSTART_DIR/dsh-web-tray.desktop"

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
fi
if command -v kbuildsycoca6 >/dev/null 2>&1; then
  kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
elif command -v kbuildsycoca5 >/dev/null 2>&1; then
  kbuildsycoca5 --noincremental >/dev/null 2>&1 || true
fi

# Prerequisite check: warnings only, the files are already installed.
if ! command -v firefox >/dev/null 2>&1; then
  warn "Firefox was not found on PATH; the launcher needs it."
fi
if ! command -v dsh >/dev/null 2>&1; then
  warn "dsh was not found on PATH; install DeepSeek Harness first."
fi
if command -v python3 >/dev/null 2>&1; then
  if ! python3 - <<'PY' >/dev/null 2>&1
import gi
gi.require_version("Gtk", "3.0")
try:
    gi.require_version("AyatanaAppIndicator3", "0.1")
except ValueError:
    gi.require_version("AppIndicator3", "0.1")
from gi.repository import Gtk  # noqa: F401
PY
  then
    warn "Python GTK 3 / AppIndicator typelib not found; the tray icon will not start. See README."
  fi
else
  warn "python3 was not found; the tray icon needs it."
fi

cat <<EOF
Installed DeepSeek Harness web app files:
  launcher:  $BIN_DIR/dsh-web-launch
  tray:      $BIN_DIR/dsh-web-tray
  app entry: $APPS_DIR/dsh-web.desktop
  autostart: $AUTOSTART_DIR/dsh-web-tray.desktop
  profile:   $PROFILE_DIR

Next steps:
  * Start the tray now:   $BIN_DIR/dsh-web-tray &
    (it will start automatically at future logins)
  * Open "DeepSeek Harness" from your application menu, or run:
    $BIN_DIR/dsh-web-launch
  * ~/.local/bin is not necessarily on your PATH; the desktop entry uses
    absolute paths, so the app works regardless.
EOF
