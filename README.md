<p align="center">
  <img src="data/planlet-logo.svg" width="96" height="96" alt="Planlet logo">
</p>

<h1 align="center">Planlet</h1>

<p align="center">
  A lightweight Linux (<code>x86_64</code>) task manager with local SQLite storage, CalDAV, and Nextcloud sync.<br>
  A streamlined fork of <a href="https://github.com/alainm23/planify">Planify</a> (GTK 4, libadwaita, Vala, Rust) engineered for lower memory usage, reliable CalDAV sync, and Wayland / KDE Plasma stability.
</p>

<p align="center">
  <a href="https://github.com/skyarse/Planlet/releases/latest"><img src="https://img.shields.io/github/v/release/skyarse/Planlet?label=release" alt="Latest Release"></a>
  <a href="https://github.com/skyarse/Planlet/actions/workflows/planlet.yml"><img src="https://github.com/skyarse/Planlet/actions/workflows/planlet.yml/badge.svg" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--or--later-blue" alt="GPL-3.0-or-later"></a>
</p>

<p align="center">
  <img src="docs/screenshots/planlet-list-dark.png" alt="Planlet Project List View in Dark theme" width="880">
</p>

## Overview

**Planlet** keeps the full core workflow of [alainm23/planify](https://github.com/alainm23/planify) — local projects, sections, subtasks, labels, priorities, reminders, recurrence, List and Kanban Board views, Markdown formatting, Quick Add, CLI, and CalDAV / Baïkal / Nextcloud synchronization — while stripping out heavy GNOME-specific dependencies, Todoist coupling, memory leaks, and unused locales.

## Why Planlet vs. Upstream Planify

| Area | Upstream Planify | Planlet |
| --- | --- | --- |
| **Desktop dependencies** | Depends on Evolution Data Server (EDS), GNOME Online Accounts (GOA), GNOME Shell Search Provider, Todoist, and `org.gnome.ScreenSaver` | Removes EDS, GOA, Shell Search Provider, and Todoist completely; uses standard `org.freedesktop.ScreenSaver` and `xdg-desktop-portal` |
| **CalDAV sync & offline resilience** | Direct online sync with limited server quirk handling | Persistent offline write queue with field-level 3-way conflict merge, header offline indicator, relative `VALARM` reminders (libical 3 & 4), weak ETag / URL canonicalization / WebDAV redirect fixes, UI rollback on server errors, and project emoji/description sync via `cal:calendar-description` |
| **Memory & runtime efficiency** | Eagerly constructs heavy widgets and keeps larger caches in memory | Virtualized `Gtk.GridView` emoji picker, lazy initialization of `ItemSidebarView` / `MultiSelectToolbar` / task rows and on-demand picker popovers (calendars, labels, reminders, attachments, Markdown toolbar), deferred `libspelling` initialization, metadata-only backup listing, disconnectable model/sidebar signals, indexed SQLite WAL database, `GLib.WeakRef`-backed signal cleanup (`Utils.SignalMap`), and post-sync / post-dialog `malloc_trim` |
| **Backups & dated-page routing** | JSON backups omit reminders and attachments; only Inbox is configurable as default project | Complete JSON backups (with reminders, attachments, and settings) plus a dedicated **Full Backup (.zip)** bundling actual attached files, and a configurable **Dated Pages** default project for Today, Tomorrow, and Scheduled |
| **Wayland & KDE Plasma** | Targets GNOME defaults; narrow-window, theme, and AppImage audio issues | Built on `org.gnome.Platform//50` (GTK 4.22, libadwaita 1.9), adaptive narrow-window layout, draggable sidebar resize handle, click-outside dismissal across all dialogs and alerts, fixed Dark ↔ Dark Blue theme switching, and crash-free completion audio via `pw-play`/`paplay` in AppImage |
| **Smart natural-language dates** | Primarily English date parsing | Bilingual English & Russian date, time, and recurrence recognition in Quick Add & Date Picker committed on trailing space (with future-only year/time roll-forward, `в HH` / `HH:MM`, Russian spoken numerals, monthly/weekday/yearly recurrence like `"каждое 23 число"`, step-by-step and single-phrase start-date + recurrence composition like `"17 июля "` → `"каждые две недели "` or `"каждые две недели с 17 июля"`, live date replacement without manual clear, and automatic title stripping/capitalization) |
| **Locales & package size** | Ships dozens of locales and bundled emoji data | Keeps English and Russian (`en` / `ru`) only, with a live in-app language switcher in Preferences |
| **Linux distribution** | Flatpak via Flathub | Signed Flatpak OSTree repository (auto-updates + full Discover / GNOME Software metadata) and self-updating `x86_64` AppImage (`gh-releases-zsync` for Gear Lever) |

## Screenshots

### Kanban Board View (Dark Blue Theme)

<p align="center">
  <img src="docs/screenshots/planlet-board-darkblue.png" alt="Planlet Kanban Board View in Dark Blue theme" width="880">
</p>

### Today View (Light Theme) & Preferences

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/planlet-today-light.png" alt="Planlet Today View in Light theme" width="100%">
      <br>
      <sub><b>Today view</b> — Light theme with priorities, due times, and labels</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/planlet-preferences-dark.png" alt="Planlet Preferences dialog in Dark theme" width="100%">
      <br>
      <sub><b>Preferences</b> — Clean libadwaita settings, themes, backups, and language switcher</sub>
    </td>
  </tr>
</table>

## Installation

Pre-built Linux `x86_64` packages and `SHA256SUMS` checksums are published on the [GitHub Releases](https://github.com/skyarse/Planlet/releases/latest) page.

### Flatpak (Recommended)

Install from the signed OSTree repository for automatic updates and full AppStream metadata (icon, description, license, and release notes in KDE Discover / GNOME Software):

```sh
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak remote-add --user --if-not-exists planlet https://skyarse.github.io/Planlet/Planlet.flatpakrepo
flatpak install --user planlet io.github.skyarse.Planlet
flatpak run io.github.skyarse.Planlet
```

If you previously installed Planlet via `Planlet.flatpakref` and KDE Discover does not show the icon or metadata (due to the `no-enumerate` remote option), enable remote enumeration and refresh AppStream once:

```sh
flatpak remote-modify --user --enumerate planlet
flatpak update --user --appstream planlet
```

Alternatively, install offline from the `.flatpak` bundle on the Releases page (requires Flathub for the `org.gnome.Platform//50` runtime):

```sh
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user Planlet-*-x86_64.flatpak
flatpak run io.github.skyarse.Planlet
```

### AppImage

Download `Planlet-x86_64.AppImage`, make it executable, and run it:

```sh
chmod +x Planlet-x86_64.AppImage
./Planlet-x86_64.AppImage
```

The AppImage embeds `gh-releases-zsync` update metadata (`Planlet-x86_64.AppImage.zsync`), so managers like **Gear Lever** pick up updates from GitHub Releases automatically. It stores data and settings in an isolated profile (`~/.local/share/planlet` and `~/.config/planlet`), inherits host GTK 4 styling (`~/.config/gtk-4.0`), and migrates any existing `planify-rust-preview` profile on first launch.

### Verify Checksums

```sh
sha256sum -c SHA256SUMS
```

## Documentation

- [ARCHITECTURE.md](ARCHITECTURE.md) — module architecture, SQLite schema, and CalDAV synchronization design.
- [docs/planify-parity.md](docs/planify-parity.md) — current component status and known gaps.

## Build & CI

Automated builds, Rust + Meson test suites, Flatpak / signed OSTree / AppImage packaging, GitHub Pages publishing, and Trivy security scans run in [.github/workflows/planlet.yml](.github/workflows/planlet.yml).

## License & Attribution

Licensed under **GPL-3.0-or-later** (see [LICENSE](LICENSE)).

**Planlet** is a fork of **[Planify](https://github.com/alainm23/planify)** by Alain M. All original code and design rights remain with the upstream authors under GPL-3.0.
