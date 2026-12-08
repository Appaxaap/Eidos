![Eidos: your desktop, given form](docs/banner.png)

Eidos is a customizable desktop shell for KDE Plasma, built with [Quickshell](https://quickshell.org). It brings status, apps and system controls into one floating interface at the top of the screen.

*Eidos* (Greek εἶδος, roughly "AY-doss") means form, shape or appearance.

> **Version 0.1.0.** Early and still changing. Developed on one machine: CachyOS (Arch), Plasma 6.8 on Wayland, Quickshell 0.3.2, Qt 6.12, one 1920×1080 laptop screen. Other setups are untested.

## Contents

- [Features](#features)
- [Gallery](#gallery)
- [Requirements](#requirements)
- [Install](#install)
- [Using Eidos](#using-eidos)
- [Configuration](#configuration)
- [Use the design in your own project](#use-the-design-in-your-own-project)
- [Project layout](#project-layout)
- [Development](#development)
- [Uninstall](#uninstall)
- [Credits](#credits)
- [License](#license)

## Features

- **Three styles:** a notch stuck to the top, a floating island, or a full-width bar, whose app menu button shows the icon of the app in front (hover it to see that app's windows, open a new one or close one)
- **App menu** with search, calculator, KDE settings search and four pinned apps
- **Wi-Fi and Bluetooth:** enter a network password or pair a new device (code or PIN) without leaving the panel
- **Quick settings:** Wi-Fi, Bluetooth, brightness, volume, Night Light, Focus (do not disturb)
- **Battery:** click the percentage for time left, health and the Eco, Balanced and Turbo power modes
- **System tray:** apps running in the background, with their menus, inside quick settings
- **Notifications** with pop-ups, history and a choice of sounds
- **Media player** with a hover card and seek bar
- **Home and calendar** cards
- **Clipboard history** and **emoji picker**
- **Screenshots:** drag an area, then copy, save or edit it, or copy the text in it (needs `tesseract`); window, whole screen, 5-second timer and screen recording, with a choice of shutter sounds, including lo-fi ones. Settings can switch back to Spectacle
- **PC usage meters:** processor, memory, disk
- **Power menu** with an update counter (Arch-based systems)
- **Overview:** push the mouse into the top-left corner to see your virtual desktops and open windows drop from the top. Click a window to open it, close it, drag it to another desktop, or type to find it. Settings can switch back to KDE's Overview
- **Alt+Tab switchers:** *Cards* and *Drop down*
- **Lock screen**
- **Accent colour from your wallpaper**
- **Settings window** in plain language

## Gallery

| Notch | Island |
|---|---|
| ![Notch style](docs/screenshots/notch.png) | ![Island style](docs/screenshots/island.png) |

![Bar style](docs/screenshots/bar.png)

| App menu | Quick settings |
|---|---|
| ![App menu](docs/screenshots/app-menu.png) | ![Quick settings](docs/screenshots/quick-settings.png) |

| Calendar | Emoji picker |
|---|---|
| ![Calendar](docs/screenshots/calendar.png) | ![Emoji picker](docs/screenshots/emoji.png) |

| Home | Power menu |
|---|---|
| ![Home card](docs/screenshots/home.png) | ![Power menu](docs/screenshots/power.png) |

| Music player | Notification pop-up |
|---|---|
| ![Music player card](docs/screenshots/player.png) | ![Notification pop-up](docs/screenshots/notification-popup.png) |

| Notification history | Clipboard history |
|---|---|
| ![Notifications in quick settings](docs/screenshots/notifications.png) | ![Clipboard history](docs/screenshots/clipboard.png) |

| Lock screen | Lock screen: password |
|---|---|
| ![Lock screen clock](docs/screenshots/lock.png) | ![Lock screen password field](docs/screenshots/lock-password.png) |

| Alt+Tab: Cards | Alt+Tab: Drop down |
|---|---|
| ![Cards switcher](docs/screenshots/alt-tab-cards.png) | ![Drop down switcher](docs/screenshots/alt-tab-drop.png) |

| Settings | About |
|---|---|
| ![Settings window](docs/screenshots/settings.png) | ![About page](docs/screenshots/about.png) |

## Requirements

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
| `pacman-contrib`, `paru`, `flatpak` | counting updates |
| `libqalculate` (`qalc`) | calculator in the app menu |
| `sound-theme-freedesktop` | the *Camera* shutter sound |
| `tesseract`, `tesseract-data-*`, `imagemagick` | copying text out of a screenshot |
| `ghostty`, `arch-update` | installing updates from the power menu |

NetworkManager, BlueZ and UPower provide Wi-Fi, Bluetooth and battery, as on a normal Plasma install.

On Arch-based systems:

```bash
sudo pacman -S quickshell python python-gobject wl-clipboard qt6-tools spectacle libnotify
```

## Install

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
- Gives the "unlock your keyring" password box the Eidos look (only that program uses the theme)

When Eidos first runs it also sets KWin's Alt+Tab to the *Cards* switcher, and gives the top-left screen corner to its own overview instead of KDE's. Choose **KDE's own** in Settings to give either one back.

Only one program can show notifications. If Plasma's own notification widget is running, disable it so Eidos can receive them.

### Lock screen (separate, optional)

```bash
bash scripts/lockscreen-preview.sh      # try it without locking
bash scripts/lockscreen-preview.sh --island   # the second design
bash scripts/install-lockscreen.sh      # use it
bash scripts/install-lockscreen.sh island      # or pick one: classic, island (also in Settings)
bash scripts/install-lockscreen.sh --remove
```

## Using Eidos

| Keys | Opens |
|---|---|
| `Windows` or `Windows + Space` | App menu |
| `Windows + N` | Quick settings |
| `Windows + Shift + N` | Settings |
| `Windows + V` | Clipboard history |
| `Windows + .` | Emoji picker |
| `Print Screen` or `Windows + Shift + S` | Screenshot |
| `Windows + X` | Power menu |
| `Windows + Alt + 1…4` | Pinned apps |
| `Alt + Tab` | Window switcher |

### Command line

Everything can be driven over Quickshell IPC, for your own scripts and key bindings:

```bash
qs -p ~/.config/quickshell/eidos ipc call notch <command>
```

| Command | Action |
|---|---|
| `launcher`, `controls`, `settings` | toggle app menu, quick settings, settings |
| `home`, `calendar`, `power` | toggle those panels |
| `clipboard`, `emoji`, `wifi`, `bluetooth`, `battery`, `sound` | toggle those panels |
| `screenshot` | open or close the screenshot tool |
| `appmenu` | menu for the app in front: new window, close (spread-out bar) |
| `search <text>` | open the app menu with a search typed in |
| `app1` … `app4` | start a pinned app |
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
| `PageHeader` | back button, title, switch | `title`, `checked`, `back()`, `toggled()` |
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

Commit rules are in [`GIT_WORKFLOW.md`](GIT_WORKFLOW.md). Planned work is in [`EIDOS_IMPLEMENTATION_ROADMAP.md`](EIDOS_IMPLEMENTATION_ROADMAP.md).

## Uninstall

First choose **KDE's own** under Settings → Alt + Tab and Settings → Overview. Then, from the cloned folder:

```bash
python3 ~/.config/quickshell/eidos/scripts/install-shortcuts.py --remove
bash scripts/install-lockscreen.sh --remove   # if you installed the lock screen
systemctl --user disable --now eidos.service
pkill -f 'quickshell/eidos'                  # anything still running
rm ~/.config/systemd/user/eidos.service
rm -r ~/.config/quickshell/eidos
rm -r ~/.local/share/kwin/tabbox/eidos-*
rm -f ~/.config/fontconfig/conf.d/99-eidos-emoji.conf
rm -f ~/.local/share/dbus-1/services/org.gnome.keyring.SystemPrompter.service
rm -rf ~/.local/share/themes/Eidos-prompt
```

If the installer created `~/.config/xdg-desktop-portal/kde-portals.conf`, delete it and run `systemctl --user restart xdg-desktop-portal`.

## Credits

- [Quickshell](https://quickshell.org), which runs the shell
- [Solar icons](https://www.figma.com/community/file/1166831539721848736) by 480 Design, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
- Google Sans Flex font, SIL Open Font License 1.1 ([license](ui/fonts/LICENSE))
- The lock screen builds on KDE Plasma's lock screen code (GPL-2.0-or-later); authors are named in the file headers
- Emoji names and search words come from KDE's emoji list

## License

Eidos is free software under the [GNU General Public License v3.0 or later](LICENSE). You may use, study, change and share it, including parts of its design code, as long as what you distribute stays under the GPL.

The font and icons keep their own licenses, listed above.

Made by [Appaxaap](https://github.com/Appaxaap).
