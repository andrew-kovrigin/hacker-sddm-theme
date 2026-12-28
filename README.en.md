# Command Core — SDDM login theme + KSplash splash

[Русский](README.md) | **English**

A live Matrix scene that matches the desktop wallpaper 1-to-1
(`org.local.hackermatrix`, `~/.local/share/plasma/wallpapers/org.local.hackermatrix/contents/ui/main.qml`)
on the SDDM login screen and the Plasma splash: the same native QML Canvas
engine (`wallpaper.js`), the same 4 rain layers with smooth falling (`frac`),
the same colours, and the same two live panels at the edges:

- on the left — `PROCESS SNAPSHOT / TOP CPU` (output of `code/procs.sh`, `ps --sort=-pcpu`);
- on the right — `SYSTEM TELEMETRY / LIVE` (output of `code/sysinfo.sh`).

The login form and the splash composition sit in the centre, in the free
corridor between the panels — the rain field is not filled with anything
(no "clean channel" on the left).

The theme is installed to `/usr/share/sddm/themes/hacker-matrix` (`Current=hacker-matrix`
in `/etc/sddm.conf`); the splash goes to the local KSplash package `org.local.hackermatrix`
(`Engine=KSplashQML`, `Theme=org.local.hackermatrix` in `~/.config/ksplashrc`).

## Screenshots

![SDDM login screen](preview.png)

*SDDM login screen: the login console in the centre, the live
`PROCESS SNAPSHOT / TOP CPU` panel on the left and `SYSTEM TELEMETRY / LIVE`
on the right — over the same Matrix rain as the wallpaper.*

![KSplash splash "Command core"](splash-package/contents/previews/splash.png)

*Plasma splash (KSplash): the same rain scene and the same live panels, with
the "Command core" composition in the centre.*

## Quick start

```bash
# Preview in a browser (no reboot needed): the same wallpaper.js + login form
xdg-open /home/unknown/hacker-sddm-theme/preview-login.html

# Check that the greeter loads the theme (render strictly in Xvfb, the window
# never reaches the desktop — WAYLAND_DISPLAY must be unset, otherwise the
# greeter switches to Wayland):
xvfb-run -a -s "-screen 0 1920x1080x24 -ac +extension RANDR" bash -c \
  'unset WAYLAND_DISPLAY; export QT_QPA_PLATFORM=xcb; \
   sddm-greeter-qt6 --test-mode --theme /home/unknown/hacker-sddm-theme'

# Check the splash the same way:
xvfb-run -a -s "-screen 0 1920x1080x24 -ac +extension RANDR" bash -c \
  'unset WAYLAND_DISPLAY; export QT_QPA_PLATFORM=xcb; \
   ksplashqml --test --nofork /home/unknown/hacker-sddm-theme/splash-package'

# Install: the SDDM theme (sudo required) + the local splash
bash /home/unknown/hacker-sddm-theme/install.sh
# Splash only, no sudo:
bash /home/unknown/hacker-sddm-theme/install.sh --splash-only
```

The new login screen appears at the next logout or reboot.

## File contents

| File | Purpose |
| --- | --- |
| `Main.qml` | SDDM theme: the wallpaper Canvas scene + a centred login console |
| `wallpaper.js` | Shared scene engine: layers, `tick()`, `paint()`, panels (QML and browser) |
| `code/procs.sh`, `code/sysinfo.sh` | Live panel data (copies of the wallpaper scripts) |
| `metadata.desktop`, `theme.conf` | Metadata for `hacker-matrix` (SDDM API 2.0, Qt 6) |
| `preview.png` | 1600×900 screenshot of the theme from a real greeter render |
| `preview-login.html`, `wallpaper.html` | Browser preview of the login form and the background |
| `install.sh` | Installs the theme to `/usr/share/sddm/themes/hacker-matrix`, syncs the splash, selects SDDM |
| `splash-package/` | Source of the KSplash theme `org.local.hackermatrix`: `Splash.qml` + the same `wallpaper.js`, `code/`, the Parrot APNG in `images/` |
| `design/` | Archive of the previous "Quiet Gate" design (a FigCraft mockup) — does not match the current theme |
| `HISTORY.md` | Development history |

## Design

The login form palette is the previous "Quiet Gate" one (`surface #0C1712`, `pine #1C3A2B`,
`sage #8AA897`, `phosphor #6CF2A8`, `ink #E6F5EC`, error — `amber #E7A85B`),
but the background is an exact copy of the wallpaper scene: base `#020604`,
trail fade 0.18, tails `rgba(0,150,75,…)`, heads `rgba(200,255,225,…)`; there are
no more stars, scanline, mouse parallax or fake telemetry. Under the form text
there is a thin dark outline (`Text.Outline #020604`) so it stays readable
over the rain.

Form states: `ready` → `verifying` ("Signing in…" with animated dots) → `denied`
("Password not recognised. Try again.", amber field border and marker).
User selection is chips, session selection is a single clickable selector,
`Esc` clears the password. On narrow screens the console width is limited to
the corridor between the panels (`corridorW`), and the height is scaled if needed.

Splash: an animated Parrot (`images/parrot-green.png`, APNG) in the centre with
the "Command core" heading, the "Starting Parrot Security" subtitle and a
cyclic 6-second progress bar.

## Architecture and performance

**Why QML Canvas, not QtWebEngine:** in this SDDM 0.21 / Qt 6.8 build,
`WebEngineView` crashed the greeter (`QtWebEngineQuick::initialize() must be called
from the Qt gui thread`). All graphics are a native `QML Canvas`
(`FramebufferObject` + `Cooperative`, as in the wallpaper), a frame every 33 ms
from a `Timer` with `running: root.visible` — the same `tick()` rate and physics
as on the desktop.

**Live data** — `P5Support.DataSource` (the `org.kde.plasma.plasma5support` module
is installed and works inside the greeter). The cadence is the same as in the
wallpaper: telemetry every 15 s, processes every third tick (~45 s). One
adjustment for the short-lived screens: `TOP CPU` is additionally loaded 600 ms
after start, otherwise the login screen would sit on
`[loading process snapshot...]` forever. Scripts are called via `Qt.resolvedUrl()`
relative to the theme itself, so they work both from the sources and from
`/usr/share/sddm/themes/hacker-matrix`.

## Possible gotchas

- **Virtual keyboard.** SDDM forcibly enables the `qtvirtualkeyboard` input context;
  `Main.qml` calls `Qt.inputMethod.hide()` at startup and on visibility changes,
  so the login screen stays clean and the physical keyboard works as usual.
- **Autologin.** `/etc/sddm.conf` currently contains `[Autologin] Session=plasma` —
  because of it, the login screen is skipped at boot. Comment out the section
  to see the theme.
- **Checking in `--test-mode`.** The message
  `Socket error: QLocalSocket::connectToServer: Invalid name` is normal:
  there is no SDDM daemon in this mode. Empty Canvas screenshots happen if
  `WAYLAND_DISPLAY` is not unset or the Xvfb screen is smaller than the greeter
  window — see the commands above.
- **Rolling back to LightDM:**

  ```bash
  sudo ln -sfn /lib/systemd/system/lightdm.service /etc/systemd/system/display-manager.service
  sudo reboot
  ```
