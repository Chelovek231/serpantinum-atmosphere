# Atmosphere for Serpantinum

Live, hitch-proof ambient desktop atmosphere effects for [Serpantinum](https://serpantinum.dev), with automatic live weather and time-of-day synchronization.

## Features
- **7 handcrafted GPU scenes + Auto mode:**
  - **Auto** — syncs with Serpantinum's live weather & time of day (rain/storm, snow, aurora/cosmos at night, seasonal sakura/fireflies/autumn by day)
  - **Aurora** — sweeping Northern Lights curtains with twinkling stars and shooting meteors
  - **Rain** — parallax rain streaks, wind tilt, bottom-edge ripples, and distant storm glow during thunderstorms
  - **Snow** — multi-depth luminous snowfall with sinusoidal breeze gusts
  - **Sakura** — fluttering cherry blossom petals with 3D-like tumble
  - **Autumn** — drifting amber, crimson, and gold autumn leaves
  - **Fireflies** — organic wandering bioluminescent orbs
  - **Cosmos** — twinkling starfield with nebula wash and occasional meteors
- **Hitch-proof single-clock engine:** pre-allocated GPU particle pool (zero per-frame allocations, zero `Canvas` CPU repaints) with delta-time clamping and stall recovery so opening heavy popups never causes particles to jump, clump, or break phase.
- **Click-through multi-monitor window:** runs on the wallpaper layer (`bottom`, behind windows) or subtle ambient overlay (`top`, above windows) across all monitors (`perScreen: true`).
- **Live control popup & bar module:** real-time mini preview, 2×4 preset selector, Intensity / Speed / Opacity / Wind sliders, Theme Tint, Desktop-only auto-pause, and Battery Saver.
- **Zero external dependencies:** no `exec`, no `network`, 0% CPU when paused.

## IPC
```bash
serpantinum plugin ipc chelovek231.atmosphere toggle
serpantinum plugin ipc chelovek231.atmosphere pause
serpantinum plugin ipc chelovek231.atmosphere next
serpantinum plugin ipc chelovek231.atmosphere preset sakura
```

## License
AGPL-3.0-or-later
