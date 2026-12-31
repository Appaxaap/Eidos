<div align="center">

<img src="docs/logo.png" alt="Eidos logo" width="96">

<img src="docs/banner.png" alt="Eidos: your desktop, given form">

<p>
  <img src="https://img.shields.io/badge/KDE%20Plasma-6-1d99f3?style=for-the-badge&labelColor=0e0e11&logo=kdeplasma&logoColor=white" alt="KDE Plasma: 6">
  <img src="https://img.shields.io/badge/Wayland-only-dc93aa?style=for-the-badge&labelColor=0e0e11&logo=wayland&logoColor=white" alt="Wayland: only">
  <img src="https://img.shields.io/badge/Arch-tested-1793d1?style=for-the-badge&labelColor=0e0e11&logo=archlinux&logoColor=white" alt="Arch: tested">
  <a href="https://quickshell.org"><img src="https://img.shields.io/badge/Quickshell-0.3-41cd52?style=for-the-badge&labelColor=0e0e11&logo=qt&logoColor=white" alt="Quickshell: 0.3"></a>
</p>
<p>
  <a href="https://github.com/Appaxaap/Eidos/releases/latest"><img src="https://img.shields.io/github/v/release/Appaxaap/Eidos?label=version&style=for-the-badge&labelColor=0e0e11&color=6a4c78" alt="Latest version"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--or--later-6a4c78?style=for-the-badge&labelColor=0e0e11" alt="license: GPL-3.0-or-later"></a>
  <img src="https://img.shields.io/badge/status-beta-d9a441?style=for-the-badge&labelColor=0e0e11" alt="status: beta">
  <a href="https://github.com/Appaxaap/Eidos/actions/workflows/check.yml"><img src="https://img.shields.io/github/actions/workflow/status/Appaxaap/Eidos/check.yml?branch=master&label=checks&style=for-the-badge&labelColor=0e0e11" alt="Checks"></a>
</p>

**A desktop shell for KDE Plasma, built with [Quickshell](https://quickshell.org).**<br>
Status, apps and system controls in one clean surface at the top of your screen.

[Features](#features) · [Screenshots](#screenshots) · [Performance](#performance) · [Install](#install) · [Shortcuts](#shortcuts) · [Reuse the design](#use-the-design-in-your-own-project) · [Known limits](#known-limits) · [Uninstall](#uninstall)

</div>

> [!IMPORTANT]
> **Eidos is in beta.** It works well every day on the machine it is made on, but it has had little testing elsewhere. See [Known limits](#known-limits) before you install it.
>
> **Eidos only works on KDE Plasma 6 running on Wayland.** It will not work on GNOME, Hyprland, Sway, other desktops, or X11.
> It is developed and tested on one machine: CachyOS (Arch), Plasma 6.8, Quickshell 0.3.2, Qt 6.12, one 1920×1080 laptop screen. Other Arch-based systems should work; other distributions are untested.

<div align="center">
<img src="docs/eidos-motion.gif" alt="Animation of Eidos on a desert wallpaper, opening its real panels and changing between notch, island and bar">
</div>

*Eidos* (Greek εἶδος, roughly "AY-doss") means form, shape or appearance.

## Features

### The top of your screen
- **Three styles:** a notch stuck to the top, a floating island, or a full-width bar
- **One click, one thing:** on the bar, the Wi-Fi, Bluetooth, speaker and battery icons each open only their own small panel
- **App in front:** the bar's menu button shows its icon; hover to see its windows, open a new one or close one
- **Autohide:** the notch and island slip away when idle. Push the mouse to the top edge to bring them back; notifications and shortcuts show them as usual. On by default, turn it off in Settings under Mouse and windows. The full bar never hides
- **More than one screen:** the full Eidos stays on the main screen (the one KDE marks as primary). Every other screen gets a slim bar with the app in front, the date and time, and a brightness button. The date opens the calendar and the button opens brightness and dimming on that screen. Brightness uses DDC (`ddcutil`); dimming works on any screen. Turn the slim bar off in Settings, under Look
- **Accent colour from your wallpaper**
- **Background colour:** black, a few dark colours, a dark shade of the accent colour, or any colour you pick (Settings → Look)

### Quick settings and system
- **Quick settings** (`Windows + N`): Wi-Fi, Bluetooth, Focus (do not disturb), Night Light, Keep awake, brightness and volume, with notifications in their own column
- **Wi-Fi:** type a network's password right under its name, and turn your hotspot on or off (needs `plasma-nm`, and a single Wi-Fi adapter must be disconnected first)
- **Bluetooth:** pair new devices in the panel, by confirming a code or typing a PIN
- **Sound:** volume and a choice of where it plays
- **Battery:** time left, health, and Eco, Balanced and Turbo power modes
- **System tray** with app menus, and **PC usage meters** for processor, memory and disk

### Everyday tools
- **App menu** with search, calculator, KDE settings search and up to eight pinned apps (drag to reorder)
- **Notifications** with pop-ups, history and a choice of sounds
- **Media player** with a hover card and seek bar
- **Clipboard history** and **emoji picker**
- **Wallpaper switcher:** a carousel of the pictures in a folder; the colours follow the one you pick
- **Password box** for programs that ask for more rights (off by default: Settings → Password box. Switching it off gives KDE's box back, and KDE's box also returns by itself if Eidos stops)
- **Screenshots:** drag an area, then copy, save, edit or copy the text in it; also window, full screen, timer and screen recording
- **Timer and stopwatch:** a small panel (the timer button in the Home card, or Quick settings); the timer opens it and plays a sound when time is up
- **Weather** in the Home card and Quick settings, for a city you type in Settings → Weather (off by default; only the city name is sent, to Open-Meteo)
- **Home and calendar** cards (the Home card shows your next calendar event when no player is on), and a **power menu** that counts and installs updates (Arch, Fedora, openSUSE, Debian and Ubuntu)

### Windows and locking
- **Overview** (`Windows + W`): push the mouse into the top-left corner, or press the keys, to see desktops and windows; click, close, drag or type to find
- **Alt+Tab switchers:** *Cards* and *Drop down*
- **Two lock screens:** *Classic* and *Island*
- **Settings window** written in plain language, with search

## Screenshots

### Styles

<table>
<tr><th>Notch</th><th>Island</th></tr>
<tr><td align="center" valign="top"><img src="docs/screenshots/notch.png" alt="Notch"></td><td align="center" valign="top"><img src="docs/screenshots/island.png" alt="Island"></td></tr>
</table>

<img src="docs/screenshots/bar.png" alt="Bar style">

### Panels from the bar

<table>
<tr><th>Wi-Fi: new network</th><th>Bluetooth: pairing</th></tr>
<tr><td align="center" valign="top"><img src="docs/screenshots/panel-wifi.png" alt="Wi-Fi: new network"></td><td align="center" valign="top"><img src="docs/screenshots/panel-bluetooth.png" alt="Bluetooth: pairing"></td></tr>
</table>

<table>
<tr><th>Battery</th><th>Sound</th></tr>
<tr><td align="center" valign="top"><img src="docs/screenshots/panel-battery.png" alt="Battery"></td><td align="center" valign="top"><img src="docs/screenshots/panel-sound.png" alt="Sound"></td></tr>
</table>

### Menus

<table>
<tr><th>App menu</th><th>Quick settings</th></tr>
<tr><td align="center" valign="top"><img src="docs/screenshots/app-menu.png" alt="App menu"></td><td align="center" valign="top"><img src="docs/screenshots/quick-settings.png" alt="Quick settings"></td></tr>
<tr><th>Clipboard history</th><th>Emoji picker</th></tr>
<tr><td align="center" valign="top"><img src="docs/screenshots/clipboard.png" alt="Clipboard history"></td><td align="center" valign="top"><img src="docs/screenshots/emoji.png" alt="Emoji picker"></td></tr>
</table>

### Lock screens

<table>
<tr><th>Classic</th><th>Island</th></tr>
<tr><td align="center" valign="top"><img src="docs/screenshots/lock.png" alt="Classic"></td><td align="center" valign="top"><img src="docs/screenshots/lock-island.png" alt="Island"></td></tr>
</table>

<details>
<summary><b>More screenshots</b>: calendar, home, timer, player, notifications, power menu, Alt+Tab, settings</summary>
<br>

<table>
<tr><th colspan="2">Calendar: events and the day's agenda</th></tr>
<tr><td colspan="2" align="center" valign="top"><img src="docs/screenshots/calendar-agenda.png" alt="Calendar with a day's agenda (demo events)"></td></tr>
<tr><th>Calendar</th><th>Home</th></tr>
<tr><td align="center" valign="top"><img src="docs/screenshots/calendar.png" alt="Calendar"></td><td align="center" valign="top"><img src="docs/screenshots/home.png" alt="Home"></td></tr>
<tr><th>Music player</th><th>Notification pop-up</th></tr>
<tr><td align="center" valign="top"><img src="docs/screenshots/player.png" alt="Music player"></td><td align="center" valign="top"><img src="docs/screenshots/notification-popup.png" alt="Notification pop-up"></td></tr>
<tr><th>Power menu</th><th>Lock screen: password</th></tr>
<tr><td align="center" valign="top"><img src="docs/screenshots/power.png" alt="Power menu"></td><td align="center" valign="top"><img src="docs/screenshots/lock-password.png" alt="Lock screen: password"></td></tr>
<tr><th>Alt+Tab: Cards</th><th>Alt+Tab: Drop down</th></tr>
<tr><td align="center" valign="top"><img src="docs/screenshots/alt-tab-cards.png" alt="Alt+Tab: Cards"></td><td align="center" valign="top"><img src="docs/screenshots/alt-tab-drop.png" alt="Alt+Tab: Drop down"></td></tr>
<tr><th colspan="2">Settings in the notch</th></tr>
<tr><td align="center" valign="top" colspan="2"><img src="docs/screenshots/settings-grid.png" alt="Settings grid in the notch" width="420"></td></tr>
<tr><th>Settings</th><th>About</th></tr>
<tr><td align="center" valign="top"><img src="docs/screenshots/settings.png" alt="Settings"></td><td align="center" valign="top"><img src="docs/screenshots/about.png" alt="About"></td></tr>
<tr><th colspan="2">Timer</th></tr>
<tr><td align="center" valign="top" colspan="2"><img src="docs/screenshots/timer.png" alt="Timer, counting down"></td></tr>
</table>

</details>

## Performance

Eidos is made to stay small and quiet. These are measured numbers, not estimates.

<div align="center">
<img src="docs/screenshots/memory-live.png" alt="Terminal showing Eidos using about 127 MB of memory and under 1% of one processor core while idle" width="560">
</div>

| | Result |
|---|---|
| **Memory, idle** | about **100 MB** of its own; **110 to 180 MB** counting its fair share of the libraries it uses alongside KDE (PSS) |
| **Processor, idle** | about **0.3 to 0.5% of one core**, with the processor and memory meters showing on the bar |
| **Start-up** | **0.3 s** from launch to a loaded shell |
| **Smoothness** | **24,097 frames** drawn while opening panels: all were prepared and drawn within **16 ms**, 99.98% within 8 ms (a 60 Hz screen gives 16.7 ms per frame) |
| **Memory over time** | 330 panel openings in a row: **163 MB at the end**, level for the last 12 rounds, see below |
| **Leak check** | 360 panel openings and 8 Settings windows in a row: its own memory was **122 MB before and 108 MB after** |

<div align="center">
<img src="docs/screenshots/performance-memory.png" alt="Chart of memory use over 30 rounds of opening all panels" width="760">
</div>

**How this was measured.** One laptop (Intel UHD Graphics, 12 threads, 15 GB, on battery), CachyOS, Plasma 6.8, Quickshell 0.3.2, with the same settings the installer gives the service. *Memory* is PSS from `/proc/<pid>/smaps_rollup`, which counts each shared library once, so it is what Eidos really adds (RSS, which counts shared parts in full, reads about 230 MB). About 100 MB of that is Eidos's own; the rest is program code it shares, mostly the graphics driver's shader compiler (about 25 MB) and Qt. Linux can drop that code when memory runs short and read it back later, so the PSS figure moves between about 110 and 180 MB. The *stress test* ran on a private virtual screen at 1920×1080 and 60 Hz, using the Intel graphics chip: it opened and closed all 11 panels (quick settings, app menu, home, calendar, Wi-Fi, Bluetooth, battery, sound, clipboard, emoji, power) 30 times. Memory grew from 103 to 143 MB as panels loaded for the first time, then rose once more to about 163 MB around round 19 and stayed there; it did not keep climbing. Frame times come from Qt's own render timing (`QSG_RENDER_TIMING`).

Not measured: other computers, other screens, or a 144 Hz display. Numbers will differ with your tray apps, clipboard history size and graphics driver. Check your own machine while Eidos runs:

```bash
bash scripts/measure.sh        # memory and 30 s of idle processor use
```

## Install

### Requirements

KDE Plasma 6 on Wayland.

| Needed | Used for |
|---|---|
| `quickshell` | running the shell |
| `python`, `python-gobject` | helper scripts and shortcut registration |
| `wl-clipboard` | clipboard history and emoji |
| `qt6-tools` (`qdbus6`), `kconfig` | talking to KDE and KWin |
| `plasma-desktop` | emoji list |
| `pipewire-audio` (`pw-play`) | notification and shutter sounds |
| `spectacle`, `libnotify` | screenshots and screen recording |

| Optional | Used for |
|---|---|
| `brightnessctl` | brightness, if PowerDevil is not available |
| `ddcutil` | real brightness of an external monitor (needs a monitor that supports DDC) |
| `pacman-contrib`, `paru` or `yay`, `flatpak` | counting updates on Arch-based systems (other systems use their own package manager) |
| `libqalculate` (`qalc`) | calculator in the app menu |
| `plasma-nm` | the hotspot button in the Wi-Fi panel |
| `sound-theme-freedesktop` | the *Camera* shutter sound |
| `tesseract`, `tesseract-data-*`, `imagemagick` | copying text out of a screenshot |
| `arch-update` | installing updates from the power menu on Arch (otherwise paru, yay or pacman, in Ghostty or your default terminal) |

NetworkManager, BlueZ and UPower provide Wi-Fi, Bluetooth and battery, as on a normal Plasma install.

> [!NOTE]
> **Updates.** The power menu counts updates with the system's own package manager: pacman (with paru or yay for the AUR) on Arch, dnf on Fedora, zypper on openSUSE and apt on Debian or Ubuntu, plus Flatpak apps. *Update* opens a terminal that runs the matching upgrade and asks before installing anything. The Fedora, openSUSE and Debian commands are tested in containers, not on a real desktop yet. On Debian and Ubuntu the count comes from the package lists the system last fetched, so it can lag until Discover or `apt update` refreshes them.

On Arch-based systems:

```bash
sudo pacman -S quickshell python python-gobject wl-clipboard qt6-tools spectacle libnotify
```

### Quick start

The installer first checks that everything needed is there, and changes nothing if something is missing.

```bash
git clone https://github.com/Appaxaap/eidos.git
cd eidos
bash scripts/install.sh
systemctl --user start eidos.service
```

### What the installer changes

Read this before running it.

- Copies the shell to `~/.config/quickshell/eidos`
- Starts Eidos at login, and restarts it if it is ever killed (`~/.config/systemd/user/eidos.service`)
- Gives the shell memory-saving settings; on laptops that draw the screen with Intel or AMD, it also keeps NVIDIA's driver out of the shell (apps you open are not affected)
- Takes over **Windows key**, **Windows + V** and **Windows + .** from Plasma
- Takes over **Print Screen** and **Windows + Shift + S** from Spectacle (its other shortcuts stay)
- Sends notifications from sandboxed apps (Flatpak) to Eidos, through `~/.config/xdg-desktop-portal/kde-portals.conf`, only if you don't already have that file
- If *Apple Color Emoji* is already installed, makes it your emoji font
- Turns off KDE's own volume and brightness popups, since Eidos shows its own (`~/.config/plasmarc`; the uninstaller puts back what you had)
- Gives the "unlock your keyring" password box the Eidos look (only that program uses the theme)

When Eidos first runs it also sets KWin's Alt+Tab to the *Cards* switcher, and gives the top-left screen corner and `Windows + W` to its own overview instead of KDE's. Choose **KDE's own** in Settings to give either one back.

Only one program can show notifications. If Plasma's own notification widget is running, disable it so Eidos can receive them.

### Long commands in the notch

A command that runs longer than 8 seconds shows in the notch, then "Done" or "Failed". Click it to see everything running, go back to the window a command was started in, or hide it. Right click hides it straight away. fish works after installing (open a new terminal). For zsh, add this line to `~/.zshrc`:

```sh
source ~/.config/quickshell/eidos/terminal/eidos-activity.zsh
```

### Calendar events and meeting countdown

Paste your calendar's private iCal address (or the path of an `.ics` file) in Settings, Calendar. The calendar panel then marks the days that have events, and a click on a day lists them hour by hour beside the month, with place, guests and notes, and a button that opens the event in Google Calendar (or its own page, if it has one). Both can be turned off there. Events from a year back to a year ahead are read. Ten minutes before a meeting the notch shows its name with a sound, with a Join button for Meet, Zoom, Teams, Webex and Jitsi links; ten seconds later a normal notification follows (Focus mode keeps both quiet). The address is a secret: anyone who has it can read your calendar.

### Lock screen (separate, optional)

```bash
bash scripts/lockscreen-preview.sh      # try it without locking
bash scripts/lockscreen-preview.sh --island   # the second design
bash scripts/install-lockscreen.sh      # use it
bash scripts/install-lockscreen.sh island      # or pick one: classic, island (also in Settings)
bash scripts/install-lockscreen.sh --remove
```

It uses parts of KDE's own lock screen that a Plasma feature update (6.8 to 6.9, say) can change. So after such an update, KDE's lock screen is used until you pick a design in Settings again, which Settings tells you about. If a lock screen ever won't unlock, switch to a console with `Ctrl + Alt + F3`, log in and run `loginctl unlock-sessions`.

## Shortcuts

| Keys | Opens |
|---|---|
| `Windows` or `Windows + Space` | App menu |
| `Windows + N` | Quick settings |
| `Windows + Shift + N` | Settings |
| `Windows + V` | Clipboard history |
| `Windows + .` | Emoji picker |
| `Windows + Shift + W` | Wallpaper switcher |
| `Windows + Shift + T` | Timer and stopwatch |
| `Print Screen` or `Windows + Shift + S` | Screenshot |
| `Windows + X` | Power menu |
| `Windows + W` | Overview |
| `Windows + Alt + 1…8` | Pinned apps |
| `Alt + Tab` | Window switcher |
| `Windows + /` | All of these on one card |

### Command line

Everything can be driven over Quickshell IPC, for your own scripts and key bindings:

```bash
qs -p ~/.config/quickshell/eidos ipc call notch <command>
```

| Command | Action |
|---|---|
| `launcher`, `controls`, `settings` | toggle app menu, quick settings, settings |
| `home`, `calendar`, `power` | toggle those panels |
| `clipboard`, `emoji`, `wallpaper`, `timer`, `wifi`, `bluetooth`, `battery`, `sound` | toggle those panels |
| `screenshot` | open or close the screenshot tool |
| `shortcuts` | show all keyboard shortcuts |
| `awake` | turn Keep awake on or off |
| `appmenu` | menu for the app in front: new window, close (spread-out bar) |
| `monitor <screen> <panel>` | open `calendar` or `monitor` (brightness and dimming) on another screen, e.g. `monitor HDMI-A-1 calendar` |
| `search <text>` | open the app menu with a search typed in |
| `app1` … `app8` | start a pinned app |
| `style` | cycle notch, island, bar |
| `close` | close any panel |

## Configuration

Use the Settings window (`Windows + Shift + N`). Choices are saved to `settings.json` in Quickshell's state folder (`~/.local/state/quickshell/by-shell/<id>/`). The available keys and their defaults are listed in [`services/Prefs.qml`](services/Prefs.qml).

Colours, spacing, corner radius, text sizes and animation timings live in [`ui/Theme.qml`](ui/Theme.qml).

## Use the design in your own project

You don't need to fork Eidos to use parts of it. The [`ui/`](ui) folder holds the design tokens, font, icons and components, and does not depend on the rest of the shell.

1. Copy `ui/` into your Quickshell project.
2. Import it:

```qml
import QtQuick
import Quickshell
import "ui"
import "ui/components"

ShellRoot {
    FloatingWindow {
        implicitWidth: 320
        implicitHeight: 200
        color: theme.colors.notch
        Theme { id: theme }

        Column {
            anchors.centerIn: parent
            width: 260
            spacing: theme.spacing.md

            StyledText { text: "Hello from my shell"; color: theme.colors.primaryText; font.pixelSize: theme.typography.heading2 }
            ToggleTile { width: parent.width; code: "wifi"; title: "Wi-Fi"; subtitle: "On"; active: true; onToggled: active = !active }
            Row {
                spacing: theme.spacing.sm
                Glyph { code: "bluetooth"; size: 24; color: theme.colors.accent }
                Toggle { checked: true; onToggled: checked = !checked }
            }
        }
    }
}
```

### Design tokens (`Theme`)

| Group | Examples |
|---|---|
| `theme.colors` | `notch` `#000000`, `card` `#0E0E11`, `primaryText` `#ECECEF`, `secondaryText` `#83838C`, `accent` |
| `theme.radius` | `xs` 8, `sm` 12, `md` 16, `lg` 20, `xl` 28, `pill` |
| `theme.spacing` | `xs` 4, `sm` 8, `md` 12, `lg` 16, `xl` 24 |
| `theme.typography` | `heading1` 24, `body` 14, `status` 13, `caption` 12 |
| `theme.animation` | `fast` 120 ms, `normal` 180 ms, `slow` 300 ms |

### Components

| Component | What it is | Main properties and signals |
|---|---|---|
| `StyledText` | text in the Eidos font | any `Text` property |
| `Glyph` | icon by name | `code`, `size`, `color` |
| `IconButton` | round icon button | `code`, `active`, `clicked()` |
| `Toggle` | on/off switch | `checked`, `toggled()` |
| `ToggleTile` | quick-settings tile | `code`, `title`, `subtitle`, `active`, `toggled()`, `opened()` |
| `LevelBar` | icon, track and percentage | `code`, `value`, `moved(value)` |
| `SliderCard` | titled card with a thick slider | `title`, `code`, `value`, `moved(value)` |
| `DeviceRow` | network or device row | `code`, `title`, `subtitle`, `connected`, `activated()` |
| `PageHeader` | back button, title, switch | `title`, `checked`, `backable`, `switchable`, `back()`, `toggled()` |
| `PromptCard` | question with a code or text box | `message`, `code`, `input`, `secret`, `accept`, `accepted()`, `cancelled()` |
| `WorkspaceDots` | virtual desktop dots | `workspaces` (see `services/Workspaces.qml`) |
| `NotificationIcon` | notification picture or app icon | `notification` |
| `FloatingSurface` | raised panel with shadow | `surfaceColor`, `cornerRadius` |

Icon names are the keys in [`ui/Icons.js`](ui/Icons.js). To add one, add a line to [`scripts/make-icons.py`](scripts/make-icons.py) and run it.

### Good to know when reusing

- `Accent` reads KDE's wallpaper and colour settings. Outside KDE it falls back to a default blue.
- `Accent` also writes its colour into Ghostty's config folder if you use Ghostty. Delete the `Timer` named `share` in [`ui/Accent.qml`](ui/Accent.qml) if you don't want that.
- Keep the license notes below with whatever you copy.

### Other self-contained parts

| Part | Where | Notes |
|---|---|---|
| Alt+Tab switchers | `scripts/switcher/`, `scripts/switcher.sh` | plain KWin window switchers; work without the rest of Eidos |
| Overview | `scripts/overview/`, `scripts/overview.sh` | a plain KWin script; works without the rest of Eidos |
| Lock screen | `lockscreen/` | a Plasma lock screen package |
| Terminal setup | `terminal/` | fish, Starship and Ghostty settings; the prompt and the `commits` command link to GitHub (Ctrl+click) |

## Project layout

```text
shell.qml          entry point
modules/
  notch/           the top surface and every panel; Notch.qml ties them together
  launcher/        app search and calculator
  screenshot/      choose, copy, save or edit a screenshot
  frame/           rounded screen corners
services/          state and system access: preferences, audio, notifications, clipboard
ui/                design tokens, font, icons and shared components
lockscreen/        Plasma lock screen
scripts/           installers, helpers, the Alt+Tab switchers and the overview
sounds/            notification and shutter sounds
terminal/          optional terminal setup
docs/screenshots/  pictures used in this README
```

## Development

Run straight from the source folder (quit the installed copy first, so they don't overlap):

```bash
qs -p .
```

Quickshell reloads when files change and prints QML errors to the terminal. To update the installed copy, run `bash scripts/install.sh` again, then `systemctl --user restart eidos.service`.

## Privacy

The clipboard history is the only part of Eidos that keeps what you copy. It stays on your computer.

- **Memory only by default.** New installs keep unpinned items in memory, which is cleared at logout. Pinned items are always kept on disk, so they survive logout. Turn off *Keep unpinned items in memory only* to save unpinned items to disk too.
- **Cleared on lock.** When the screen locks, unpinned items are removed. Pinned items stay. Turn off *Clear when the screen locks* to keep them.
- **Not encrypted.** A saved history is a plain file, readable only by your user account. Full-disk encryption, which you can set up when you install your system, also protects it.
- **Secrets are skipped.** Copies that a password manager marks as secret are not kept.
- **Limits.** 200 unpinned entries, 50 pinned, 300 MB in all. Copies bigger than the limit are refused.

## Known limits

Eidos is in beta. These are the things that are not done or not checked yet:

- **One test machine.** It is built and checked on one laptop with one 1920×1080 screen, plus one second 1920×1080 monitor (CachyOS, Plasma 6.8). More than two screens, a screen on the left or above, high-resolution scaling and fast refresh rates have not been tested.
- **Second screens.** The slim bar shows the app in front on any screen, not only the apps on that screen. Brightness needs `ddcutil` and a monitor that answers DDC; without it only dimming shows. Dimming is a dark layer over the screen, not real backlight.
- **Hotspot with one Wi-Fi adapter.** The hotspot button cannot start while that adapter is connected to a network, so disconnect first. The start and stop itself has not been tried on a real connection.
- **Other distributions.** Eidos itself should run anywhere Plasma 6 and Quickshell do, but only Arch-based systems have been tried. The package names in this README and in `check-requirements.sh` are Arch's; other systems need their own names.
- **Updates outside Arch.** Counting and installing updates on Fedora, openSUSE, Debian and Ubuntu is tested in containers, not on a real desktop.
- **Long running.** Memory stays level in stress tests of a few hundred panel openings, but it has not been watched over several days without a restart.
- **KDE changes.** The overview, Alt + Tab and the lock screen plug into parts of KDE that can change between Plasma releases. A Plasma update may break them until Eidos is updated.
- **No automated tests.** CI checks the shell scripts, the Python and the QML for mistakes, but nothing clicks through the panels. qmllint still reports about 290 warnings, mostly names that KDE's lock screen and KWin only provide while running, which the checker cannot see.

Found a problem? Please [open an issue](https://github.com/Appaxaap/Eidos/issues) with your distribution, Plasma version and what happened.

## Uninstall

```bash
bash scripts/uninstall.sh
```

It asks first, then stops Eidos, gives KDE its shortcuts, Alt + Tab, overview, lock screen and password box back, and removes what the installer added, including the clipboard history. Your Eidos settings are kept, and it tells you where. If you no longer have the cloned folder, run `bash ~/.config/quickshell/eidos/scripts/uninstall.sh`.

## Credits

- [Quickshell](https://quickshell.org), which runs the shell
- [Material Symbols](https://fonts.google.com/icons) (Rounded) by Google, [Apache 2.0](https://www.apache.org/licenses/LICENSE-2.0)
- Google Sans Flex font, SIL Open Font License 1.1 ([license](ui/fonts/LICENSE))
- Emoji names and search words come from KDE's emoji list

## License

Eidos is free software under the [GNU General Public License v3.0 or later](LICENSE). You may use, study, change and share it, including parts of its design code, as long as what you distribute stays under the GPL.

The font and icons keep their own licenses, listed above.

Made by [Appaxaap](https://github.com/Appaxaap).
