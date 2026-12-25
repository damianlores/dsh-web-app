# dsh-web-app

An **unofficial Linux desktop wrapper** for the [DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness) web UI.

It does not include or modify DeepSeek Harness. It assumes you have the `dsh` CLI installed,
runs its local web server for you, and makes the browser UI feel like a standalone application:

- a dedicated **Firefox window** with tabs, address bar and bookmarks bar hidden;
- its own **application menu entry, icon and taskbar entry** ("DeepSeek Harness");
- a **system tray indicator** that shows whether the local server is running and lets you
  open the app, stop the server, or show its log.  

DeepSeek Harness ships a browser UI served by `dsh web` — by default on
`http://127.0.0.1:3080`.  

No Electron app, the project is built upon:  

1. **A launcher** (`bin/dsh-web-launch`, bash) that checks whether the port is already
   listening. If not, it starts `dsh web --no-open` detached, waits for the line
   `dsh web: <url>` (which contains a per-process launch token), saves the URL and opens it.
2. **A dedicated Firefox profile** (`share/firefox-profile`). Its `user.js` enables
   `userChrome.css`, which hides `#TabsToolbar`, `#nav-bar` and `#PersonalToolbar`. The
   remaining title bar lets you move and close the window.
3. **A desktop entry** that runs the launcher and tells the window manager the app's WM class
   is `dsh-web`, so the window appears as its own app with its own icon
   (`StartupWMClass=dsh-web`).
4. **A tray indicator** (`bin/dsh-web-tray`, Python 3 + GTK 3 + AppIndicator) that polls the
   port every two seconds, shows a green-dot icon when the server is up and a grey-dot icon
   when it is down, and offers a small menu.

### Why XWayland by default

Firefox on **native Wayland** does not let a launch flag change its application id (it always
reports itself as `firefox`). Since the desktop groups windows into taskbar entries by that
id, a Wayland window would show up as Firefox with the Firefox icon, regardless of the
desktop entry.

The launcher therefore exports `MOZ_ENABLE_WAYLAND=0` by default and passes `--class=dsh-web`:
under X11/XWayland that flag does set `WM_CLASS`, so the window becomes its own app with the
DSH icon. This was verified on KDE Plasma. Set `DSH_WEB_X11=0` to use native Wayland instead,
accepting that the taskbar identity will be Firefox's.

### Authentication (why the launcher reads the log)

`dsh web` protects the UI with a per-process launch token: the URL it prints contains
`?token=...`. Opening that URL once sets a signed session cookie (30 days by default) for
`127.0.0.1:<port>`. The launcher captures that URL so the dedicated Firefox profile gets
authenticated automatically on first launch.

The token URL is saved to `~/.local/state/dsh-web/url` (mode `600`) and the server log is
`~/.local/state/dsh-web/server.log` (also mode `600`). Both are private to your user, but
treat the token like a password: anyone holding it can open the UI. If the server was started
by something else and no saved URL exists, the window may show
`dsh web authentication required; reopen the URL printed by dsh web.` — open the URL printed
in the terminal that started it, or stop the server (tray menu) and launch via the app again.

## Requirements

- Linux with a desktop environment and a system-tray host that supports
  StatusNotifierItem/AppIndicator. Tested on **KDE Plasma 6.8 (Wayland)** with Firefox 159 and
  DSH 0.2.2-rc.1. GNOME needs an AppIndicator/KStatusNotifierItem extension.
- **Firefox**
- The **DeepSeek Harness CLI**: `dsh` must be on `PATH` and `dsh --version` must work.
  Install it separately, for example system-wide with npm:  
  `sudo npm install -g @deepseek-ai/dsh`.
- Python3 with PyGObject, GTK 3 and an AppIndicator typelib
  (`AyatanaAppIndicator3` or `AppIndicator3`).
- Optional: `ss` (iproute2) and `pgrep` (procps) for the tray's *Stop server* action;
  `xdg-open` for *Show server log*; `notify-send` or `zenity` for launcher error
  notifications.

Arch:

```bash
sudo pacman -S firefox python-gobject gtk3 libappindicator
```

Debian/Ubuntu and Fedora package names differ; the tray tries `AyatanaAppIndicator3` first,
then `AppIndicator3`.

## Install

```bash
git clone https://github.com/damianlores/dsh-web-app.git
cd dsh-web-app
./install.sh
```
`install.sh` warns if Firefox, `dsh`, or the Python GTK/AppIndicator bindings are missing, but
still installs the files.

No root is needed. `install.sh` writes only into your home directory:

| Path | What |
|---|---|
| `~/.local/bin/dsh-web-launch`, `~/.local/bin/dsh-web-tray` | launcher and tray scripts |
| `~/.local/share/applications/dsh-web.desktop` | application menu entry |
| `~/.local/share/icons/hicolor/scalable/apps/dsh-web*.svg` | app and tray status icons |
| `~/.local/share/dsh-web/profile/` | dedicated Firefox profile (`user.js`, `chrome/userChrome.css`) |
| `~/.config/autostart/dsh-web-tray.desktop` | tray autostart entry |

After installing:

```bash
~/.local/bin/dsh-web-tray &      # start the tray now; it also starts at next login
```

Then open **DeepSeek Harness** from your application menu (or run
`~/.local/bin/dsh-web-launch`). The launcher starts the server if it is not running and opens
the window. The app can be pinned to the task manager (right-click its running entry → Pin).  

**Commands:**

```bash
~/.local/bin/dsh-web-tray --status      # prints "running" or "stopped"
~/.local/bin/dsh-web-launch             # launch the app manually
```

## Configuration

Environment variables (export them in your desktop session — for example in
`~/.config/environment.d/dsh-web.conf`, or edit the generated desktop file):

| Variable | Default | Meaning |
|---|---|---|
| `DSH_WEB_PORT` | `3080` | TCP port for `dsh web` and the window |
| `DSH_WEB_WORKSPACE` | `~/Documents/deepseek-harness/default-workspace` | workspace directory for `dsh web`; created if missing |
| `DSH_WEB_PROFILE_DIR` | `~/.local/share/dsh-web/profile` | Firefox profile directory |
| `DSH_WEB_X11` | `1` | `0` = use native Wayland (taskbar identity falls back to Firefox) |
| `DSH_WEB_DSH` | `dsh` found on `PATH` | path to the `dsh` executable |
| `DSH_WEB_FIREFOX` | `firefox` found on `PATH` | path to Firefox |
| `DSH_WEB_TRAY_POLL` | `2` | tray polling interval, seconds |
| `DSH_WEB_LAUNCHER` | launcher next to the tray script | launcher the tray's *Open* item runs |
| `DSH_WEB_LAUNCH_DRY` | `0` | dev: print the URL and log path instead of opening Firefox (the server is still started if needed) |

## Security notes

- `dsh web` runs with the permissions of your user and provides a coding agent UI; protect the
  token URL and the state directory as you would an SSH key.
- The launcher does not change `dsh web`'s host binding (no `--host` flag); the defaults keep
  it on loopback.
- The launch-token URL is stored in `~/.local/state/dsh-web/url` so the Firefox profile can
  re-authenticate across server restarts and cookie expiry. Delete the file to remove it.
- This is an **unofficial** wrapper and is not affiliated with DeepSeek.

## Uninstall

```bash
cd dsh-web-app
./uninstall.sh           # removes launcher, tray, desktop entry, icons; keeps profile/state
./uninstall.sh --purge   # also removes the Firefox profile and state directory
```

The running DSH server is not stopped by the uninstaller; stop it first by CLI or with the tray first.

## Development and tests

An offline smoke test (mocks `dsh`, uses a temporary `HOME`, does not start a real server):

```bash
tests/smoke.sh
```

Repository layout:

```text
dsh-web-app/
├── bin/dsh-web-launch        # bash launcher
├── bin/dsh-web-tray          # Python tray indicator
├── share/
│   ├── applications/         # .desktop templates
│   ├── firefox-profile/      # user.js + chrome/userChrome.css
│   └── icons/                # SVG icons
├── install.sh
├── uninstall.sh
├── tests/smoke.sh
├── README.md
└── LICENSE
```

## Troubleshooting

- **Window shows `dsh web authentication required...`** — the server is running but the
  Firefox profile has no valid session cookie. If you started the server from a terminal, open
  the URL it printed; otherwise stop the server from the tray and launch the app again (the
  launcher will start it and capture a fresh token URL).
- **Tray icon missing** — check the Python packages above; run `~/.local/bin/dsh-web-tray` in a
  terminal to see an error. On KDE check the hidden-icons configuration.
- **Window still shows the Firefox icon** — make sure it was opened through the launcher
  (default XWayland), and that you didn't set `DSH_WEB_X11=0`. On KDE you can rebuild the
  service cache with `kbuildsycoca6 --noincremental`.
- **Port already in use** — set `DSH_WEB_PORT` for both launcher and tray; make sure the
  generated autostart entry inherits it (desktop session environment).
- **Firefox says the profile is in use** — a DSH window is already open; close it first, or let
  the launcher fall back to handing the URL to the existing instance.
- **Server log** — `~/.local/state/dsh-web/server.log`; tail it when the window stays on a
  blank page.

## License and credits

MIT — see [LICENSE](LICENSE).

The icons are derived from the DeepSeek Harness web app icon; DeepSeek Harness is MIT-licensed,
Copyright (c) 2026 DeepSeek. DeepSeek Harness itself is not included in this repository.
