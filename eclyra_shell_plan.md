# Implementation Plan — ECLYRA-SHELL
> *"A New Dimension of Linux"* — DriftWM 0.23.0 • NixOS 26.11 • Quickshell • Waybar (Fallback) • `awww` • `matugen`

---

## Goal Description

Merancang dan membangun **ECLYRA-SHELL**, sebuah desktop shell bernuansa *ethereal cosmic* yang **tampak mewah, bersih, dan kohesif**, sekaligus **sangat ringan** untuk penggunaan harian di laptop dengan spesifikasi terbatas.

Plan ini disusun berdasarkan hasil inspeksi langsung pada environment Anda:

| Aspek | Kondisi Terdeteksi | Implikasi Desain |
| :--- | :--- | :--- |
| **OS & Nix** | NixOS 26.11 (Zokor), `nix 2.35.6` | Reproducible via `flake.nix` + NixOS module opsional (tidak mengganggu Niri/Plasma6) |
| **Compositor** | `driftwm 0.23.0` (infinite canvas!) | **Bukan** workspace 1–9 biasa; gunakan **bookmarks, camera, zoom, & spatial minimap** |
| **CPU / GPU** | Intel i5-8350U (4C/8T) / Intel UHD 620 | Hindari shader blur multi-pass fullscreen; pakai permukaan obsidian solid-translucent + border tipis bercahaya |
| **RAM** | 7.6 GiB (+ zram 50% zstd) | Single-process Quickshell, **lazy `Loader`** untuk semua overlay, target idle **80–130 MB RSS** |
| **Layar** | `1366×768` (terdeteksi dari config SDDM) | Bar compact **32–34 px**, kepadatan seimbang, tanpa elemen raksasa |
| **Baterai** | Dual battery: `BAT0` (0%, Not charging) & `BAT1` (100%, Full, 19.25 Wh) | Wajib agregasi `BAT*` via `upower`/sysfs (`energy_now / energy_full`), bukan baca `BAT0` saja |
| **Session Existing** | Plasma 6, Niri, `monolith` aktif di [flake.nix](file:///etc/nixos/flake.nix) | Isolasi total untuk session DriftWM agar tidak bentrok notification daemon / bar dengan Niri atau Monolith |
| **Sudah Terpasang** | `driftwm`, `matugen`, `magick`, `swaylock`, `swayidle`, `wlsunset`, `wl-gammarelay-rs`, `wpctl`, `pactl`, `nmcli`, `bluetoothctl`, `brightnessctl`, `playerctl`, `powerprofilesctl`, `upower`, `cliphist`, `fuzzel`, `grim`, `slurp`, `jq`, `python3` | Gunakan langsung tanpa menambah bloat dependency baru |
| **Belum Terpasang** | `quickshell` (`qs`), `waybar`, `awww` | Dideklarasikan lewat `flake.nix` project dan diverifikasi ketersediaannya di nixpkgs 26.11 |
| **Font Terpasang** | `Space Grotesk`, `Google Sans` / `Google Sans Flex`, `Roboto`, `JetBrains Mono`, `BlexMono Nerd Font`, `Noto Color Emoji` | Langsung dipakai — nol download font tambahan |

---

## User Review Required

> [!IMPORTANT]
> **Perubahan besar pada cara pandang "Workspace" untuk DriftWM:**
> `driftwm 0.23.0` adalah compositor *infinite canvas*, bukan tiling WM dengan workspace bernomor. IPC-nya (`driftwm msg`) menyediakan `camera`, `zoom`, `bookmark`, `windows`, `outputs`, `pin`, `opacity`, `suspend`, `relaunch`, `screenshot`, dan `action`. Jadi modul **Workspace Overview** akan dibangun sebagai **Celestial Canvas Overview** (minimap koordinat jendela + bookmark region + posisi kamera + zoom), **bukan** daftar workspace palsu.

> [!WARNING]
> **Isolasi dengan `monolith` & session yang sudah ada:**
> Di [flake.nix](file:///etc/nixos/flake.nix) dan [configuration.nix](file:///etc/nixos/configuration.nix), `programs.monolith.enable = true`, Plasma 6, dan Niri masih aktif. Agar tidak terjadi konflik notification daemon atau dua bar bersamaan:
> - ECLYRA-SHELL **tidak** akan memodifikasi konfigurasi Niri, Plasma 6, maupun SDDM.
> - ECLYRA-SHELL hanya dijalankan di dalam session DriftWM (melalui wrapper `eclyra-session` atau exec di config DriftWM).
> - Quickshell dan Waybar bersifat **eksklusif** (hanya salah satu yang berjalan dalam satu waktu).

> [!CAUTION]
> **Keamanan Lock Screen:**
> Sesuai prinsip keamanan proyek, lock screen tidak akan pernah membuat autentikasi palsu atau menyimpan password sendiri. Kita akan memakai `WlSessionLock` + `PamContext` native Quickshell (jika build nixpkgs mendukung penuh) atau **`swaylock`** yang sudah terpasang sebagai mekanisme utama/fallback yang di-theme sesuai token warna ECLYRA.

---

## Open Questions

Mohon konfirmasi 4 keputusan singkat ini sebelum saya mulai menulis kode (balas langsung di chat dengan pilihan atau saran Anda):

1. **Gaya Main Panel (Top Bar) di layar `1366×768`:**
   - **(A - Recommended)** *Slim Full-Width Floating Hairline* (tinggi 32px, sedikit margin 4–6px di kiri-kanan/atas, 3 zona pill tipis yang menyatu secara visual) — maksimal ruang vertikal (~730px bersih) & terlihat sangat modern.
   - **(B)** *Docked Seamless Bar* (tinggi 30px menempel penuh di tepi atas dengan garis border bawah 1px bercahaya).
   - **(C)** *3 Floating Islands Terpisah* (kiri/tengah/kanan terpisah di atas wallpaper) — paling *ethereal*, tapi sedikit memakan ruang saat jendela full-height.

2. **Mode Default untuk Lock Screen:**
   - **(A - Recommended)** Coba *Quickshell Native Lock* (`WlSessionLock` + `PamContext`) untuk visual 100% menyatu dengan ECLYRA, **dengan auto-fallback ke `swaylock` bertema cosmic** jika `PamContext` gagal/tidak didukung.
   - **(B)** Langsung gunakan `swaylock` (sudah terpasang, paling ringan & battle-tested) yang dikustomisasi warnanya secara dinamis dari `palette.json`.

3. **Integrasi NixOS & Workflow Dev:**
   - **(A - Recommended)** Buat project ini sebagai flake mandiri di `/home/akrom/Projects/eclyra-shell` (bisa langsung dites dengan `nix develop` + `driftwm --backend winit` di dalam Niri tanpa rebuild NixOS setiap saat!), plus sediakan `nixosModules.default` agar nanti tinggal Anda tambahkan ke `/etc/nixos/flake.nix` saat sudah matang.
   - **(B)** Langsung wiring ke `/etc/nixos/flake.nix` sejak awal.

4. **Preferensi Warna / Nuansa Default:**
   - **(A - Recommended)** *Nebula Void* (gelap obsidian `#0B0D18`, aksen violet `#A78BFA` + ice-blue `#7DD3FC`) dengan dukungan auto-extract dari wallpaper via `matugen` + Light Mode preset (*Starlight Paper*).
   - **(B)** *Eclipse Silver* (lebih monokrom / minimal silver-cyan, lebih tenang).
   - **(C)** *Aurora Dusk* (nuansa teal-violet gelap).

*(Opsional)* Apakah Anda juga ingin `awww` mendukung wallpaper **GIF/WebP ringan** saja, atau tetap menyediakan toggle opsional untuk `mpvpaper` (karena `mpvpaper` sudah terpasang di sistem Anda — meski jauh lebih berat di baterai/GPU)?

---

## Arsitektur Sistem & Strategi "Ringan tapi UI Cakep"

```mermaid
flowchart TD
    subgraph WM["DriftWM 0.23.0 (Infinite Canvas)"]
        IPC["driftwm msg (IPC Socket)"]
        SUB["subscribe --json (frame-rate stream)"]
    end

    subgraph Bridge["Lightweight Event Adapter"]
        BR["eclyra-drift-bridge (Python stdin/stdout)\nCoalesce pan frames -> max 12-15 Hz\nDiff discrete state (focus, windows, bookmarks)"]
    end

    subgraph Theme["Dynamic Theme Pipeline"]
        WP["eclyra-wallpaper (awww)"]
        MG["matugen + fallback presets"]
        PAL["~/.local/state/eclyra/palette.json"]
        CSS["colors.css (Waybar) + fuzzel.ini"]
    end

    subgraph QS["Quickshell Primary Shell (1 Process)"]
        CFG["Theme.qml + Settings.qml\n(FileView watchChanges: true)"]
        SVC["Event-Driven Services\nDrift | Audio | Battery (BAT0+BAT1) |\nNetwork | Bluetooth | Media | Notif | Time"]
        PANEL["Always-On Slim Top Panel (32px)\n+ Toast Popups"]
        LAZY["Lazy Loaders (0 RAM/timer saat tertutup)\nLauncher | ControlCenter | CanvasOverview |\nWallpaperPicker | MusicPopup | Connectivity"]
        LOCK["LockScreen\n(WlSessionLock / swaylock fallback)"]
    end

    subgraph Alt["Optional Ultra-Light Mode"]
        WB["Waybar Profile (25-40 MB RSS)"]
    end

    SUB --> BR
    BR --> SVC
    IPC <--> SVC
    WP --> MG --> PAL
    MG --> CSS
    PAL --> CFG
    CSS --> WB
    CFG --> PANEL
    CFG --> LAZY
    SVC --> PANEL
    SVC --> LAZY
    SVC --> LOCK
    BR --> WB
```

### Mengapa UI-nya Bisa "Cakep" Tanpa Bikin Berat?

Alih-alih mengandalkan efek mahal seperti blur Gaussian multi-pass fullscreen (`ShaderEffect` / `MultiEffect`), keindahan visual ECLYRA dibangun dari **prinsip desain presisi**:

1. **Controlled Obsidian Translucency + Luminous 1px Rim**:
   - Background panel `rgba(11, 13, 24, 0.88)` (tajam terbaca di atas wallpaper apa pun, GPU nyaris 0%).
   - Border `1px` warna primer halus (`rgba(167, 139, 250, 0.22)`).
   - *Inner specular top highlight* (`1px` garis putih `rgba(255, 255, 255, 0.06)` di tepi atas panel/popup) — trik klasik UI modern (Linear/Raycast-style) yang menciptakan kesan kedalaman kaca premium tanpa shader berat!
2. **Tipografi Hierarkis yang Sudah Terpasang**:
   - Brand / Clock / Headings: **`Space Grotesk`** (geometris & futuristik).
   - Body UI / Lists / Labels: **`Google Sans`** (bersih & sangat terbaca di `1366×768`).
   - Numerik / Metric / Nerd Icons: **`BlexMono Nerd Font`** / **`JetBrains Mono`** dengan `font.tabularNumbers` agar angka jam/baterai/volume tidak goyang.
3. **Motion Disiplin (Snappy, Bukan Lebay)**:
   - Animasi hanya pada `opacity`, `scale`, dan `y` (composited transforms). Tidak menganimasikan `width`/`height` atau blur radius.
   - Durasi singkat: `120ms` hover, `160ms` state toggle, `190ms` popup open/close (`Easing.OutCubic`).
   - Opsi `reduceMotion: true` di `Settings.qml` untuk mode hemat baterai maksimal.

### Budget Performa & Perbandingan Pendekatan

| Subsistem | Pendekatan Berat (Dihindari) | Pendekatan ECLYRA (Ringan & Cepat) | Estimasi Dampak |
| :--- | :--- | :--- | :--- |
| **DriftWM IPC** | Quickshell parse JSON 60 FPS langsung saat pan/drag | `eclyra-drift-bridge` meng-coalesce kamera ke **max 12–15 Hz**, hanya aktif saat overview terbuka | CPU pan turun drastis |
| **Overlays** | Semua popup (`Launcher`, `Wallpaper`, `ControlCenter`) tetap hidup di RAM | **`Loader { active: isOpen }`** — tekstur & timer dihancurkan saat ditutup | Hemat ~40–80 MB RAM |
| **Audio** | Polling `wpctl` tiap 500ms | **`pactl subscribe`** (event-driven murni) | ~0% CPU saat idle |
| **Media (MPRIS)** | Timer progress bar jalan terus 1s/tick | **`playerctl --follow`** + timer progress **hanya jalan saat `Playing && popupOpen`** | ~0 wakeup saat idle |
| **Network & BT** | Scan Wi-Fi / BT discovery periodik di background | **`nmcli monitor`**; scan Wi-Fi & `bluetoothctl` discovery **hanya saat panel konektivitas dibuka** | Hemat baterai & radio |
| **Battery (Dual)** | Baca `BAT0` tiap 2s (salah tampil 0%!) | Agregasi `BAT0`+`BAT1` berdasarkan `energy_now/energy_full` setiap 30s / event UPower | Akurat & hemat wakeup |
| **Wallpaper Gallery** | Load gambar 4K asli langsung di GridView | Thumbnail cache resolusi kecil (`320px`) via `magick` di `~/.cache/eclyra/thumbs/` secara lazy | Scroll mulus di 8GB RAM |
| **Blur / Shadows** | Fullscreen multi-pass Gaussian blur per popup | Crisp translucent obsidian + 1px luminous border + inner top highlight | Sangat ringan di UHD 620 |

**Target Akhir:**
- Mode Utama (Quickshell): **~80–130 MB RSS**, idle CPU **< 1%**.
- Mode Ultra-Ringan (Waybar fallback): **~25–40 MB RSS**, idle CPU **< 0.5%**.

---

## Sistem Desain Awal (`Nebula Void` Preset)

Semua komponen **dilarang** melakukan hardcode warna. Semua membaca token dari singleton `Theme.qml` yang tersinkronisasi dengan `~/.local/state/eclyra/palette.json`:

| Token | Nebula Void (Dark Default) | Starlight Paper (Light) | Fungsi |
| :--- | :--- | :--- | :--- |
| `background` | `#0B0D18` | `#F4F5FA` | Base kanvas / lock screen |
| `surface` | `#121626` (@ 0.88) | `#FFFFFF` (@ 0.90) | Panel & card utama |
| `surfaceElevated` | `#1B2036` (@ 0.94) | `#EAECEF` (@ 0.96) | Popup, tombol hover, input |
| `primary` | `#A78BFA` (Violet) | `#5B4EE6` (Indigo) | Aksen utama, active ring, slider |
| `secondary` | `#7DD3FC` (Ice Blue) | `#0284C7` (Sky) | Highlight sekunder, badge, chart |
| `textPrimary` | `#E6E9F5` | `#141827` | Judul & teks utama |
| `textSecondary` | `#8F98B8` | `#525B78` | Subjudul, metadata, placeholder |
| `border` | `#A78BFA` (@ 0.20) | `#141827` (@ 0.12) | Garis rim 1px bercahaya |
| `hover` | `#FFFFFF` (@ 0.06) | `#141827` (@ 0.05) | State hover item interaktif |
| `active` | `#A78BFA` (@ 0.18) | `#5B4EE6` (@ 0.12) | Chip/tab/item terpilih |
| `warning` | `#FBBF24` | `#D97706` | Baterai rendah, DND, peringatan |
| `error` | `#F87171` | `#DC2626` | Error, mute kritis, disconnect |
| `success` | `#34D399` | `#059669` | Terhubung, charging penuh |

Plus preset bawaan: **Eclipse Silver** (minimal silver-cyan) dan **Aurora Dusk** (teal-violet gelap).

---

## Proposed Structure & Changes

Struktur file lengkap yang akan dibuat (di dalam `/home/akrom/Projects/eclyra-shell`):

```text
eclyra-shell/
├── flake.nix                      # Flake devShell, packages, & nixosModules.default
├── flake.lock                     # (generated saat nix flake check/build)
├── .gitignore
├── README.md                      # Dokumentasi setup, keybind DriftWM, tuning performa
├── GEMINI.md                      # (existing, dipertahankan)
│
├── config/
│   ├── driftwm/
│   │   └── config.toml.example    # Template keybind & autostart DriftWM -> eclyra-session
│   ├── waybar/
│   │   ├── config.jsonc           # Profile fallback ringan (tanpa bentrok dengan Quickshell)
│   │   └── style.css              # Mengimpor ~/.local/state/eclyra/colors.css
│   └── presets/
│       ├── nebula-void.json
│       ├── eclipse-silver.json
│       ├── aurora-dusk.json
│       └── starlight-paper.json
│
├── scripts/
│   ├── eclyra-session             # Orchestrator: pilih mode `quickshell` atau `waybar`, start awww + swayidle
│   ├── eclyra-drift-bridge        # Python coalescing adapter untuk `driftwm msg subscribe --json`
│   ├── eclyra-wallpaper           # Apply wallpaper via `awww` + buat thumbnail cache + trigger `eclyra-theme`
│   ├── eclyra-theme               # Ekstraksi `matugen` / preset -> palette.json + colors.css + fuzzel.ini
│   └── eclyra-lock                # Wrapper lock screen (Quickshell IPC atau fallback `swaylock` bertema)
│
└── quickshell/
    ├── shell.qml                  # Root ShellRoot, Panel + Lazy Loaders + IPC handlers
    ├── qmldir
    ├── config/
    │   ├── Settings.qml           # Preferensi persisten (theme mode, reduceMotion, panel mode, wallpaper dir)
    │   └── Theme.qml              # Centralized tokens, font system, FileView watcher palette.json
    ├── services/
    │   ├── DriftService.qml       # Interface ke eclyra-drift-bridge & `driftwm msg`
    │   ├── AudioService.qml       # `pactl subscribe` + `wpctl`
    │   ├── BatteryService.qml     # Dual-battery aggregator (`BAT0`+`BAT1`) + UPower/sysfs
    │   ├── NetworkService.qml     # `nmcli monitor` + lazy wifi list/toggle (tanpa log password!)
    │   ├── BluetoothService.qml   # `bluetoothctl` lazy status/pair/connect/discovery
    │   ├── BrightnessService.qml  # `brightnessctl` + `inotifywait` pada `intel_backlight`
    │   ├── MediaService.qml       # MPRIS (`playerctl --follow` / Quickshell Mpris)
    │   ├── NotificationService.qml# Quickshell native NotificationServer + history + DND
    │   ├── PowerService.qml       # `powerprofilesctl` + `wlsunset`/`wl-gammarelay-rs` + power actions
    │   └── TimeService.qml        # Jam/tanggal hemat wakeup (sync ke detik/menit tepat)
    └── components/
        ├── Common/                # Primitives: Surface, CosmicButton, CosmicSlider, CosmicToggle, PillBadge, Icon
        ├── Panel/                 # TopBar, BrandButton, BookmarkStrip, ActiveWindow, StatusCluster, ClockButton
        ├── Launcher/              # AppLauncher (DesktopEntries, fuzzy search, recent, keyboard nav)
        ├── ControlCenter/         # QuickToggles, Volume/Brightness sliders, PowerProfiles, ThemeToggle, PowerMenu
        ├── Notifications/         # ToastStack (layer popup) + NotificationCenter (history & DND)
        ├── Music/                 # MediaCard (artwork, track, artist, controls, progress bar)
        ├── Workspace/             # CanvasOverview (minimap koordinat jendela + bookmarks + zoom control)
        ├── Wallpaper/             # WallpaperPicker (thumbnail grid cache, preset selector, apply live)
        ├── Connectivity/          # NetworkPane + BluetoothPane (tabbed di ControlCenter atau overlay)
        └── LockScreen/            # CosmicLock (WlSessionLock + PamContext / fallback indicator)
```

---

### Fase 0 — Foundation, Validasi Paket & Flake
#### [NEW] `flake.nix`
- Menyediakan `devShells.x86_64-linux.default` berisi `quickshell`, `waybar`, `awww`, `matugen`, `python3`, `jq`, `imagemagick`, `qmllint` (dari `kdePackages.qtdeclarative`) untuk validasi sintaks QML.
- Menyediakan `packages.x86_64-linux.eclyra-shell` (membundel scripts + configs + quickshell module).
- Menyediakan `nixosModules.default` dengan opsi `programs.eclyra-shell = { enable, mode = "quickshell" | "waybar", enableLock = true, wallpaperDir = ... }`.
- Saat eksekusi nanti, nama atribut tepat untuk `quickshell` dan `awww` di `nixpkgs/nixos-26.11` akan diverifikasi lebih dulu via `nix eval` / `nix search` (tidak menebak!).

#### [NEW] `scripts/eclyra-session`, `config/driftwm/config.toml.example`, `.gitignore`, `README.md`
- `eclyra-session` mendukung argumen `--mode quickshell|waybar`, memastikan tidak ada duplikasi proses (`flock`), menyalakan `awww-daemon`, menerapkan wallpaper terakhir, dan menjalankan shell terpilih + `swayidle`.
- Inisialisasi git repository (`git init`) supaya setiap fase tercatat rapi dan mudah di-rollback.

---

### Fase 1 — Design System, Theme Engine & Core Services
#### [NEW] `config/presets/*.json`, `scripts/eclyra-theme`, `scripts/eclyra-drift-bridge`
- `eclyra-theme`:
  - Subcommand: `preset <name>`, `from-image <path> [--mode dark|light]`, `toggle-mode`.
  - Memanggil `matugen image <path> --json hex --mode <dark|light>` dan memetakan output Material 3 ke skema 13 token ECLYRA.
  - Fallback otomatis ke `nebula-void.json` (atau `starlight-paper.json`) jika `matugen` gagal / gambar tidak valid.
  - Menulis atomik (temp file + `mv`) ke `~/.local/state/eclyra/palette.json`, plus menghasilkan `colors.css` (Waybar) dan `fuzzel.ini`.
- `eclyra-drift-bridge`:
  - Membungkus `driftwm msg subscribe --json` di background.
  - Melakukan **diffing** dan **coalescing** (panning/zoom di-throttle max ~12–15 Hz, sedangkan perubahan fokus/window count/bookmarks/layout dikirim instan).
  - Menangani auto-reconnect jika compositor reload, dan menerima sinyal/argumen `--overview` saat minimap butuh koordinat penuh.
  - Zero external Python dependencies (stdlib saja: `sys`, `json`, `subprocess`, `time`, `signal`).

#### [NEW] `quickshell/config/Theme.qml`, `Settings.qml`, `components/Common/*`, `services/DriftService.qml`, `AudioService.qml`, `BatteryService.qml`, `TimeService.qml`
- `Theme.qml` memakai `FileView { path: ...; watchChanges: true }` agar perubahan wallpaper langsung mengganti warna seluruh UI tanpa restart.
- `BatteryService.qml` membaca seluruh `/sys/class/power_supply/BAT*` secara weighted (`sum(energy_now) / sum(energy_full)`), menangani kasus `BAT0` kosong/bypassed (`energy_full` tidak ada/0 di-skip aman!) sambil tetap menampilkan detail tiap baterai di tooltip/Control Center.

---

### Fase 2 — Slim Main Panel & Notification System
#### [NEW] `quickshell/components/Panel/*`, `services/NotificationService.qml`, `components/Notifications/*`
Layout Top Panel (32px, dioptimalkan untuk `1366×768`):
- **Kiri**: Ikon kosmik ECLYRA (buka Launcher) • **Bookmark strip** (maks 4–5 titik/label ringkas, klik pindah region) • **Zoom badge** (`100%`, klik buka Canvas Overview / scroll untuk zoom).
- **Tengah**: Judul jendela aktif (ellipsis rapi, max ~320px, ikon status pin/suspend jika aktif).
- **Kanan**: Tray (via `SystemTray`) • Indikator Media kecil (muncul *hanya* saat ada player aktif) • Network icon • Bluetooth icon (tersembunyi jika adapter off/absen? atau redup) • Volume • Baterai gabungan + persen • Bell notif + badge DND/count • Jam & tanggal singkat (`13:45`).

Notifikasi:
- Menggunakan `NotificationServer` bawaan Quickshell (tidak perlu `mako`/`swaync`/`dunst` terpisah di session DriftWM).
- Toast popup muncul di kanan-atas di bawah panel (maks 3 stack simultan, auto-dismiss sesuai urgency, klik untuk tutup/aksi).
- Riwayat notif disimpan in-memory (dibatasi misal 30 item terbaru agar hemat RAM) + toggle Do-Not-Disturb.

---

### Fase 3 — Interactive Overlays (Semua Lazy-Loaded!)
#### [NEW] `components/Launcher/*`, `components/ControlCenter/*`, `components/Workspace/*`, `services/BrightnessService.qml`, `services/PowerService.qml`
- **App Launcher**:
  - Sumber aplikasi asli dari `DesktopEntries` (tanpa entry palsu).
  - Keyboard-first: auto-focus input, `Up/Down` navigasi, `Enter` launch, `Esc` tutup, `Tab` filter kategori.
  - Pencarian cepat + skor kecocokan sederhana + daftar recent apps tersimpan di `~/.local/state/eclyra/recent.json`.
- **Control Center**:
  - Grid quick-toggle compact: Wi-Fi, Bluetooth, Night Light (`wl-gammarelay-rs` / `wlsunset`), DND, Dark/Light mode, Reduce Motion.
  - Slider Volume (sink) & Brightness (`intel_backlight`) yang responsif.
  - Selector Power Profile (`powerprofilesctl`: `power-saver` / `balanced` / `performance`).
  - Kartu info baterai dual (`BAT0` & `BAT1` status terpisah + total persentase).
  - Akses cepat Wallpaper & tombol Power (Lock, Suspend, Reboot, Shutdown dengan konfirmasi 1-klik).
- **Celestial Canvas Overview**:
  - Menggambar peta koordinat *infinite canvas* menggunakan elemen `Rectangle` ringan (bukan screenshot/screencopy GPU-berat!).
  - Menampilkan bounding box tiap window (klik = `driftwm msg focus --id <n>`), kotak viewport kamera saat ini, dan marker bookmark (klik = `go-to-bookmark`, plus tombol `+` untuk simpan posisi kamera sekarang sebagai bookmark baru!).
  - Tombol zoom preset (`50%`, `75%`, `100%`, Fit All) + shortcut `Esc` untuk tutup.

---

### Fase 4 — Music Player, Dynamic Wallpaper Manager & Connectivity
#### [NEW] `services/MediaService.qml`, `components/Music/*`, `scripts/eclyra-wallpaper`, `components/Wallpaper/*`, `services/NetworkService.qml`, `services/BluetoothService.qml`, `components/Connectivity/*`
- **Music Player**:
  - Integrasi MPRIS lengkap: album artwork (dengan placeholder kosmik elegan jika kosong), judul, artis, play/pause, prev/next, seek bar (timer **aktif hanya saat `Playing && popupOpen`**), volume, dan dropdown pemilih player bila lebih dari satu aktif.
- **Dynamic Wallpaper Manager**:
  - Memindai folder wallpaper user (`~/Pictures/Wallpapers` default, bisa diubah di Settings).
  - Membuat thumbnail cache `320×180` di `~/.cache/eclyra/thumbs/` secara on-demand memakai `magick` agar grid cepat & hemat RAM.
  - Preview, terapkan via `awww img --transition-type fade --transition-duration 0.6` (atau `none` saat `reduceMotion`), otomatis jalankan `eclyra-theme from-image`, plus selector preset warna manual & opsi auto-switch berbasis waktu (mis. pagi/malam).
- **Connectivity (Network & Bluetooth)**:
  - Terintegrasi rapi sebagai sub-view/tab di Control Center agar hemat window & memori.
  - Network: status koneksi, SSID, sinyal, daftar Wi-Fi saat dibuka, connect/disconnect (password prompt **hanya** diteruskan ke stdin `nmcli`, **tidak pernah** dicatat ke log atau file konfigurasi!).
  - Bluetooth: status adapter, toggle power, daftar paired devices, tombol connect/disconnect, dan discovery **otomatis berhenti** begitu panel ditutup. Menangani kondisi adapter tidak ada/terblokir `rfkill` secara halus.

---

### Fase 5 — Lock Screen, Waybar Fallback & Polish
#### [NEW] `components/LockScreen/*`, `scripts/eclyra-lock`, `config/waybar/*`
- **Lock Screen**:
  - Integrasi `WlSessionLock` + `PamContext` (menggunakan wallpaper aktif, jam besar elegan, avatar/username, input password masked, status error & Caps Lock).
  - Fallback otomatis ke `swaylock` dengan flag warna dinamis yang dibaca dari `palette.json` (`--color`, `--ring-color`, `--key-hl-color`, `--text-color`, dll.).
  - `swayidle` config di `eclyra-session` untuk auto-lock + DPMS off yang ramah baterai.
- **Waybar Fallback Profile**:
  - Konfigurasi Waybar 30px yang memakai token warna identik (`colors.css` hasil `eclyra-theme`) dan membaca output `eclyra-drift-bridge` untuk indikator region/window.
  - Dapat dipilih kapan saja dengan `eclyra-session --mode waybar` saat Anda butuh RAM ekstra (mis. menjalankan VM QEMU/KVM).

---

## Verification Plan

### Automated Checks (tanpa butuh GUI penuh)
1. **Validasi Flake & Paket**:
   - `nix flake check`
   - `nix build .#eclyra-shell`
2. **Validasi Script Helper**:
   - `bash -n scripts/eclyra-session scripts/eclyra-wallpaper scripts/eclyra-theme scripts/eclyra-lock`
   - `python3 -m py_compile scripts/eclyra-drift-bridge`
   - Test unit kecil untuk `eclyra-drift-bridge` (simulasi stream 60 FPS pan -> verifikasi output ter-throttle & perubahan fokus tidak ter-drop) dan `eclyra-theme` (preset fallback & output JSON valid via `jq`).
3. **Validasi Sintaks QML**:
   - Jalankan `qmllint` pada seluruh file di `quickshell/` (dalam `nix develop`) untuk menangkap typo import, binding error, atau properti invalid.
4. **Validasi Config DriftWM**:
   - `driftwm --check-config --config config/driftwm/config.toml.example`
5. **Validasi Waybar Config**:
   - Validasi JSON/CSS dan dry-check modul.

### Manual & Runtime Verification (di Nested `driftwm --backend winit` dulu!)
1. **Uji terisolasi tanpa keluar dari Niri**:
   - Jalankan `driftwm --backend winit --config ./config/driftwm/config.toml.example`, lalu luncurkan `eclyra-session --mode quickshell` di dalamnya.
2. **Uji visual & interaktif**:
   - Cek kepadatan dan keterbacaan panel di resolusi `1366×768`.
   - Uji Launcher (`DesktopEntries`, filter, keyboard nav, `Esc`), Control Center (audio, `intel_backlight`, Wi-Fi, BT, Night Light, dual battery `BAT0`+`BAT1`), Canvas Overview (bookmark jump, pan, zoom, klik window), Music Player (dengan & tanpa player aktif), Notifikasi (`notify-send` test berbagai urgency + DND).
   - Uji live theme switching: ganti wallpaper & toggle Dark/Light -> warna berubah instan tanpa restart Quickshell.
   - Uji Lock Screen di session DriftWM nyata (jangan di nested jika tidak relevan untuk `ext-session-lock`).
3. **Audit Performa**:
   - Ukur RAM & CPU idle dengan `ps -o rss,pcpu,comm -C quickshell,awww-daemon,python3` dan bandingkan dengan `--mode waybar`.
   - Pastikan saat semua overlay ditutup, timer aktif = minimal dan CPU idle < 1%.
   - Verifikasi tidak ada proses ganda atau error di stderr/journalctl.
