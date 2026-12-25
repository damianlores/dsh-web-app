#!/usr/bin/env bash
# Remove the files installed by install.sh for the current user.
set -euo pipefail

PURGE=0
for arg in "$@"; do
  case "$arg" in
    --purge) PURGE=1 ;;
    -h|--help)
      echo "Usage: $0 [--purge]"
      echo "  --purge  also remove the dedicated Firefox profile and server state"
      exit 0
      ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

HOME_DIR="${HOME:?HOME must be set}"
BIN_DIR="${DSH_WEB_INSTALL_BIN:-$HOME_DIR/.local/bin}"
DATA_HOME="${XDG_DATA_HOME:-$HOME_DIR/.local/share}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME_DIR/.config}"
APPS_DIR="$DATA_HOME/applications"
ICON_DIR="$DATA_HOME/icons/hicolor/scalable/apps"
AUTOSTART_DIR="$CONFIG_HOME/autostart"
STATE_DIR="${XDG_STATE_HOME:-$HOME_DIR/.local/state}/dsh-web"

rm -f "$BIN_DIR/dsh-web-launch" "$BIN_DIR/dsh-web-tray"
rm -f "$APPS_DIR/dsh-web.desktop" "$AUTOSTART_DIR/dsh-web-tray.desktop"
rm -f "$ICON_DIR/dsh-web.svg" "$ICON_DIR/dsh-web-on.svg" "$ICON_DIR/dsh-web-off.svg"

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
fi
if command -v kbuildsycoca6 >/dev/null 2>&1; then
  kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
elif command -v kbuildsycoca5 >/dev/null 2>&1; then
  kbuildsycoca5 --noincremental >/dev/null 2>&1 || true
fi

if [ "$PURGE" = "1" ]; then
  rm -rf "$DATA_HOME/dsh-web" "$STATE_DIR"
  echo "Removed launcher, tray, desktop entries, icons, profile and state."
else
  echo "Removed launcher, tray, desktop entries and icons."
  echo "Kept profile ($DATA_HOME/dsh-web) and state ($STATE_DIR); pass --purge to remove them."
fi
echo "If the DSH web server is still running, stop it with: pkill -f 'dsh web --no-open'"
