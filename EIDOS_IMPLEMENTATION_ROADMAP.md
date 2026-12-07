# Eidos — Full Implementation Roadmap

## 1. 🌐 Fluid Status Bar & Control Center

The core floating island.

- Floating status pill
- Time/status indicator
- Context-aware indicators:
  - Wi-Fi
  - Audio
  - Bluetooth
  - Battery
  - Do Not Disturb
  - Airplane mode
  - Recording state
- Control Center
- Music/media controls
- Sliders
- Dynamic island expansion/morphing

**Status:** 🟢 Started  
**Already built:** Floating Status Pill  
**Next:** Control Center + remaining contextual states

## 2. 🚀 Physics-Based App Launcher

Eidos's main application launcher.

- Application search
- Native `.desktop` application discovery
- Native icons
- Keyboard navigation
- Mouse navigation
- Physics/fluid selection
- Smooth expansion from the island
- Inline calculator using `qalc`
- Calculator result inside the same island
- Clipboard history using `cliphist`
- Search across applications, calculator, and clipboard
- Context-aware results

**Status:** 🟢 Started  
**Already built:** App search + launcher physics + calculator integration

## 3. 🔔 Custom Notification Daemon & Notification Center

Eidos's notification system.

- Native notification daemon
- Floating notification presentation
- Notification history
- Persistent notification center
- Notification grouping
- App icon
- Timestamp
- Dismiss
- Clear all
- Notification actions
- Do Not Disturb integration
- Notification indicator on the status island

**Status:** ⚪ Not started

## 4. 🎛️ Hardware On-Screen Displays

Temporary contextual feedback inside the existing Eidos island.

- Volume Up
- Volume Down
- Mute
- Brightness Up
- Brightness Down
- Keyboard lock state
- Potential future hardware states

### Example

#### Idle

```text
╭──────────────────╮
│ ▂▃   12:57 AM    │
╰──────────────────╯
```

#### Volume Up

```text
╭────────────────────────────────╮
│ 🔊 ━━━━━━━━━━━━━━━        36% │
╰────────────────────────────────╯
```

#### Timeout

```text
╭──────────────────╮
│ ▂▃   12:57 AM    │
╰──────────────────╯
```

**Important:** No separate OSD windows.

**Status:** 🟢 Started  
**Already built:** Volume + Brightness behavior  
**Current task:** Visual correction to match Eidos design system

## 5. 🔒 Bespoke Lock Screen

Eidos's complete lock experience.

- Full-screen lock surface
- PAM authentication
- Clock
- Date
- Wallpaper
- User identity
- Authentication field
- Password feedback
- Failed-attempt feedback
- Lock/unlock animation
- Suspend/resume integration
- Screen locking
- Secure authentication

**Status:** ⚪ Not started

## 6. ⏻ Custom Power / Logout Menu

A floating power-management interface.

- Lock
- Logout
- Suspend
- Hibernate
- Restart
- Shutdown
- Confirmations where appropriate
- Keyboard navigation
- Fluid animation
- Same Eidos floating design
- Power state feedback

**Status:** ⚪ Not started

## 7. 🖥️ Live Workspace Overview

A custom overview system.

- Workspaces
- Current workspace
- Window thumbnails
- Live window previews
- Workspace switching
- Window selection
- Window movement
- Monitor awareness
- Keyboard navigation
- Mouse interaction
- Fluid transitions
- Full-screen overview

This is where Eidos starts becoming a real shell experience, rather than just a collection of widgets.

**Status:** ⚪ Not started

## 8. 🔐 Custom Polkit Agent

Eidos's authentication UI for privileged operations.

- Custom Polkit agent
- Floating authentication dialog
- Application requesting permission
- Authentication message
- Password field
- Authenticate / Cancel
- Error states
- PAM/Polkit integration
- Secure process handling
- Eidos visual language

### Example

```text
╭────────────────────────────╮
│                            │
│       Authentication       │
│                            │
│  An application requires   │
│  administrator privileges  │
│                            │
│  Password                  │
│  ┌──────────────────────┐  │
│  │ ••••••••             │  │
│  └──────────────────────┘  │
│                            │
│       Cancel   Authenticate│
╰────────────────────────────╯
```

**Status:** ⚪ Not started

## 9. 🖼️ Dynamic Wallpaper Switcher

Eidos's wallpaper system.

- Wallpaper browser
- Wallpaper switching
- Image preview
- Current wallpaper state
- Persistence
- Random wallpaper option
- Keyboard/mouse control
- Smooth wallpaper transition
- Integration with Eidos theme generation

**Status:** ⚪ Not started

## 10. 🎨 Global Theme Switcher

The final layer that connects everything.

### Theme pipeline

```text
Wallpaper
    ↓
matugen
    ↓
Eidos palette
    ↓
Status
Launcher
Notifications
OSD
Lock Screen
Power
Overview
Polkit
```

It should dynamically update:

- Background
- Surface
- Border
- Accent
- Text
- Secondary text
- Progress
- Glow/elevation
- Icons where applicable

The goal is that changing wallpaper changes the entire Eidos environment.

**Status:** ⚪ Not started

## Current Eidos Progress

| # | System | Status |
|---:|---|---|
| 1 | Status Bar / Control Center | 🟢 In progress |
| 2 | App Launcher | 🟢 In progress |
| 3 | Notifications | ⚪ |
| 4 | Hardware OSDs | 🟢 In progress |
| 5 | Lock Screen | ⚪ |
| 6 | Power / Logout | ⚪ |
| 7 | Workspace Overview | ⚪ |
| 8 | Polkit Agent | ⚪ |
| 9 | Wallpaper Switcher | ⚪ |
| 10 | Global Theme / Matugen | ⚪ |

## Eidos Foundation

Underneath all ten systems is the Eidos foundation:

```text
                 EIDOS
                    │
             ┌──────┴──────┐
             │ Design      │
             │ System      │
             └──────┬──────┘
                    │
          ┌─────────┴─────────┐
          │ Floating Surface  │
          │ Motion / Physics  │
          │ State Management  │
          └─────────┬─────────┘
                    │
             Eidos Island
                    │
      ┌─────────────┼─────────────┐
      │             │             │
    Status       Launcher        OSD
      │             │             │
 Control Center   Apps       Volume/Brightness
                  qalc
                cliphist
```

The important principle is that Eidos is one coherent floating environment, not ten unrelated widgets. Each feature should feel like it belongs to Eidos and should reuse the same surface, typography, spacing, color, and motion system.
