# ECLYRA-SHELL
### *A New Dimension of Linux*

Ethereal, cosmic-inspired, **lightweight-first** desktop shell built for **DriftWM 0.23.0** on **NixOS 26.11**, powered by **Quickshell 0.3.2**, **Waybar 0.16.0** (ultra-light fallback), **awww 0.12.1**, and **matugen 4.2.0**.

---

## Key Architecture Highlights

- **Built for modest hardware (tested against ThinkPad i5-8350U / 7.6 GiB RAM / Intel UHD 620 / 1366×768)**:
  - **Obsidian Rim design system**: translucent dark surfaces (`rgba(..., 0.88)`) + 1px luminous border + 1px inner top specular highlight — crisp glass aesthetic with **zero heavy fullscreen Gaussian blur shaders**.
  - **Lazy-loaded overlays (`Quickshell.LazyLoader`)**: Launcher, Control Center, Notification Center, Canvas Overview, Music Player, and Wallpaper Picker hold **zero windows/timers** while closed.
  - **Event-driven services**: native `Pipewire`, native `Mpris`, native `NotificationServer`, `nmcli monitor`, `inotifywait` on backlight, minute-aligned clock, and **dual-battery (`BAT0`+`BAT1`) energy-weighted aggregation**.
- **Native DriftWM 0.23.0 Infinite-Canvas Support**:
  - Uses `eclyra-drift-bridge` to **throttle/coalesce `driftwm msg subscribe --json`** pan/drag streams to max ~12 Hz while emitting discrete changes (focus, windows, bookmarks, layout) instantly.
  - **Celestial Canvas Overview**: spatial minimap showing real windows, camera viewport, and bookmark anchors (no expensive live screencopy streams).
- **Dynamic Adaptive Colors (`awww` + `matugen`)**:
  - 4 built-in presets: **Nebula Void** (default), **Eclipse Silver**, **Aurora Dusk**, and **Starlight Paper** (light mode).
  - Wallpaper changes regenerate `~/.local/state/eclyra/palette.json`, `colors.css` (Waybar), and `fuzzel.ini` atomically — Quickshell live-reloads colors via `FileView` with zero restart.
- **Security-First Lock Screen**:
  - Uses native `WlSessionLock` (`ext-session-lock-v1`) + `PamContext` (`login`), with automatic fallback to dynamically themed `swaylock` via `eclyra-lock`.
- **Two Mutually Exclusive Modes**:
  - Primary: `eclyra-session --mode quickshell`
  - Ultra-light fallback (e.g., when running VMs): `eclyra-session --mode waybar`

---

## Quick Start (Standalone — Non-Destructive)

Your existing Niri / Plasma 6 / Monolith setup is **not touched**.

```bash
cd ~/Projects/eclyra-shell

# Enter dev shell with quickshell, waybar, awww, qmllint, etc.
nix develop

# Test safely inside a nested DriftWM window (does not log out of Niri)
driftwm --backend winit --config ./config/driftwm/config.toml.example
```

Inside the nested DriftWM session (or directly from a terminal with `WAYLAND_DISPLAY` pointing to DriftWM):

```bash
eclyra-session --mode quickshell --no-idle
# or ultra-light fallback:
eclyra-session --mode waybar --no-idle
```

### Build Package

```bash
nix build .#eclyra-shell
./result/bin/eclyra-session --help
```

---

## Optional NixOS Flake Integration

When you are ready to integrate into `/etc/nixos/flake.nix`:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    eclyra-shell = {
      url = "path:/home/akrom/Projects/eclyra-shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, eclyra-shell, ... }: {
    nixosConfigurations.nixosbtw = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./configuration.nix
        eclyra-shell.nixosModules.default
        {
          programs.eclyra-shell = {
            enable = true;
            mode = "quickshell"; # or "waybar"
            enableIdleLock = true;
          };
        }
      ];
    };
  };
}
```

Then copy [config.toml.example](config/driftwm/config.toml.example) to `~/.config/driftwm/config.toml` and verify:

```bash
driftwm --check-config
```

---

## CLI & IPC Reference

| Command | Action |
| :--- | :--- |
| `eclyra-theme preset nebula-void` | Switch preset (`nebula-void`, `eclipse-silver`, `aurora-dusk`, `starlight-paper`) |
| `eclyra-theme from-image <path>` | Extract colors via `matugen` & live-reload shell |
| `eclyra-theme toggle-mode` | Toggle Dark / Light mode |
| `eclyra-wallpaper apply <path>` | Set wallpaper via `awww`, build `320×180` thumb, update theme |
| `eclyra-lock` | Trigger Quickshell native lock (fallback to themed `swaylock`) |
| `eclyra-lock --fallback` | Lock directly via themed `swaylock` |
| `eclyra-ipc toggleLauncher` | Toggle Application Launcher (`mod+space`) |
| `eclyra-ipc toggleClipboard` | Open Clipboard History (`mod+v`, `:clip` mode) |
| `eclyra-ipc toggleCommands` | Open Quick Commands Palette (`>` mode) |
| `eclyra-ipc toggleWindowSwitcher` | Jump to any DriftWM window (`:win` mode) |
| `eclyra-ipc toggleGlassMode` | Toggle Clear / Frosted liquid glass |
| `eclyra-ipc toggleCaffeine` | Toggle Keep Awake (`IdleInhibitor`) |
| `eclyra-ipc toggleControlCenter` | Toggle Control Center (`mod+c`) |
| `eclyra-ipc toggleOverview` | Toggle Celestial Canvas Overview (`mod+o`) |
| `eclyra-ipc toggleMusic` | Toggle MPRIS Music Player (`mod+m`) |
| `eclyra-ipc toggleWallpaper` | Toggle Wallpaper Picker (`mod+w`) |
| `eclyra-ipc toggleCapture` | Open Interactive Capture Bar (`mod+shift+s`) |
| `eclyra-ipc toggleCalendar` | Open Calendar & Dual-Battery Wh Popover (click clock) |
| `eclyra-capture region --copy` | Grab region to clipboard (`Print`) |
| `eclyra-ipc toggleNotifications` | Toggle Notification Center (`mod+n`) |

---

## Waybar CSS Note

`eclyra-session` automatically composes `$XDG_STATE_HOME/eclyra/waybar-style.css` at startup by importing `$XDG_STATE_HOME/eclyra/colors.css` ahead of `config/waybar/style.css`, so live theming works identically whether launched from a local checkout or from `/nix/store`.
