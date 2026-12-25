#!/usr/bin/env bash
# Offline smoke test for dsh-web-app. Uses a temporary HOME and a fake dsh.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
export SMOKE_TMP="$TMP"

kill_server() {
  if [ -f "$TMP/fake-dsh.pid" ]; then
    local pid
    pid="$(cat "$TMP/fake-dsh.pid" 2>/dev/null || true)"
    if [ -n "${pid:-}" ]; then
      kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
    fi
    rm -f "$TMP/fake-dsh.pid"
  fi
}
trap 'kill_server; rm -rf "$TMP"' EXIT

export HOME="$TMP/home"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_STATE_HOME="$HOME/.local/state"
mkdir -p "$HOME"

PORT="$(python3 - <<'PY'
import socket
s = socket.socket()
s.bind(("127.0.0.1", 0))
print(s.getsockname()[1])
s.close()
PY
)"
export PORT
export DSH_WEB_PORT="$PORT"

echo "1. install into a temporary HOME"
"$REPO_DIR/install.sh" >"$TMP/install.log" 2>&1 || { cat "$TMP/install.log"; exit 1; }

test -x "$HOME/.local/bin/dsh-web-launch"
test -x "$HOME/.local/bin/dsh-web-tray"
test -f "$XDG_DATA_HOME/applications/dsh-web.desktop"
test -f "$XDG_CONFIG_HOME/autostart/dsh-web-tray.desktop"
test -f "$XDG_DATA_HOME/icons/hicolor/scalable/apps/dsh-web.svg"
test -f "$XDG_DATA_HOME/icons/hicolor/scalable/apps/dsh-web-on.svg"
test -f "$XDG_DATA_HOME/icons/hicolor/scalable/apps/dsh-web-off.svg"
grep -Fq "Exec=$HOME/.local/bin/dsh-web-launch" "$XDG_DATA_HOME/applications/dsh-web.desktop"
grep -Fq "Exec=$HOME/.local/bin/dsh-web-tray" "$XDG_CONFIG_HOME/autostart/dsh-web-tray.desktop"
grep -Fq "legacyUserProfileCustomizations" "$XDG_DATA_HOME/dsh-web/profile/user.js"
grep -Fq "#nav-bar" "$XDG_DATA_HOME/dsh-web/profile/chrome/userChrome.css"

if command -v desktop-file-validate >/dev/null 2>&1; then
  desktop-file-validate "$XDG_DATA_HOME/applications/dsh-web.desktop"
  desktop-file-validate "$XDG_CONFIG_HOME/autostart/dsh-web-tray.desktop"
fi

python3 - "$HOME/.local/bin/dsh-web-tray" <<'PY'
import ast
import sys
ast.parse(open(sys.argv[1], encoding="utf-8").read())
PY

echo "2. tray --status reports stopped for a free port"
[ "$("$HOME/.local/bin/dsh-web-tray" --status)" = "stopped" ]

echo "3. launcher starts a fake dsh, parses its token URL, saves it"
mkdir -p "$TMP/fakebin"
cat >"$TMP/fakebin/dsh" <<'FAKE'
#!/usr/bin/env bash
port=""
previous=""
for arg in "$@"; do
  if [ "$previous" = "--port" ]; then port="$arg"; fi
  previous="$arg"
done
[ -n "$port" ] || port="3080"
printf 'dsh web: http://127.0.0.1:%s/?token=smoke-token\n' "$port"
echo "$$" > "${SMOKE_TMP:?}/fake-dsh.pid"
exec sleep 60
FAKE
chmod +x "$TMP/fakebin/dsh"

out="$(DSH_WEB_LAUNCH_DRY=1 \
  DSH_WEB_DSH="$TMP/fakebin/dsh" \
  DSH_WEB_PORT="$PORT" \
  DSH_WEB_WORKSPACE="$TMP/workspace" \
  "$HOME/.local/bin/dsh-web-launch" 2>"$TMP/launch.err")"
printf '%s\n' "$out" | grep -Fq "http://127.0.0.1:$PORT/?token=smoke-token"
test -s "$XDG_STATE_HOME/dsh-web/url"
grep -Fq "token=smoke-token" "$XDG_STATE_HOME/dsh-web/url"
test -d "$TMP/workspace"
[ "$(stat -c '%a' "$XDG_STATE_HOME/dsh-web/url")" = "600" ]
kill_server

echo "4. uninstall keeps profile by default, --purge removes it"
"$REPO_DIR/uninstall.sh" >/dev/null
test ! -e "$HOME/.local/bin/dsh-web-launch"
test ! -e "$XDG_DATA_HOME/applications/dsh-web.desktop"
test ! -e "$XDG_CONFIG_HOME/autostart/dsh-web-tray.desktop"
test -f "$XDG_DATA_HOME/dsh-web/profile/user.js"
"$REPO_DIR/uninstall.sh" --purge >/dev/null
test ! -e "$XDG_DATA_HOME/dsh-web"
test ! -e "$XDG_STATE_HOME/dsh-web"

echo "OK: smoke test passed"
