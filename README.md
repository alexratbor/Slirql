<div align="center">
  <img src="assets/logo.png" alt="Slirql Logo" width="128" height="128" />
  <h1>Slirql</h1>
  <p><strong>Lightweight, fast, two-tier menu bar icon manager for macOS 27+ (Golden Gate).</strong></p>

  <p>
    🇺🇸 English | <a href="README.ru.md">🇷🇺 Русский</a>
  </p>

  <p>
    <img src="https://img.shields.io/badge/macOS-27.0%2B%20(Golden%20Gate)-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 27.0+" />
    <img src="https://img.shields.io/badge/Arch-Apple%20Silicon-blue?style=flat-square" alt="Apple Silicon" />
    <img src="https://img.shields.io/badge/Swift-5.9%2B%20%7C%20AppKit-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift & AppKit" />
    <img src="https://img.shields.io/badge/Version-0.2.1-FFCC00?style=flat-square" alt="Version 0.2.1" />
    <img src="https://img.shields.io/badge/License-MIT-green?style=flat-square" alt="MIT License" />
  </p>
</div>

---

## Why Slirql?

The macOS menu bar gets cluttered fast, and **macOS 27 (Golden Gate)** made legacy tools break: Apple completely rewrote the menu bar architecture, merging individual status-item windows into a single WindowServer layer.

Because of this shift, older menu bar managers built around `CGWindowListCopyWindowInfo` and per-window manipulation **stopped working or became unreliable**:
- **Ice** — gets stuck on an endless *"Loading menu bar items..."* state and cannot hide items.
- **Hidden Bar** (especially the Mac App Store and older builds) — the toggle animates, yet icons remain visible.
- **Bartender 6** and earlier releases — throw permission errors and are incompatible with the new layout (requiring a paid upgrade).

**Slirql** is built natively for the **macOS 27+** architecture and works **reliably out of the box**:
- uses native integration with **`MenuBarClientCore`** on macOS 27+ instead of legacy window-list hacks;
- reads item positions directly via Accessibility coordinates with zero background polling and zero icon flicker;
- introduces a **two-tier hiding system** disguised as subtle **bird-footprint** status icons (supporting both system monochrome and signature canary gradient), written in pure **Swift + AppKit** with zero third-party dependencies.

---

## How It Works

Slirql splits your menu bar into three zones using two bird-footprint toggles (**Primary** and **Secondary**):

<div align="center">
  <img src="assets/menubar-preview.png" alt="Three menu bar states in Slirql" width="760" />
</div>

1. **Collapsed** — only **Always Visible** items and the **Primary** footprint (pointing left) are shown. The **Secondary** footprint takes exactly **0 px** in this state.
2. **Tier 1 Expanded** — clicking the Primary footprint reveals regular **Hidden** items alongside the **Secondary** footprint.
3. **Tier 2 Expanded** — clicking the Secondary footprint reveals rarely used **Deep Hidden** items.

---

## Features

| Feature | Description |
| :--- | :--- |
| **Two-tier hiding** | Separate everyday hidden utilities (Tier 1) from rarely used icons (Tier 2). |
| **0 px secondary footprint** | When Tier 1 is collapsed, the Secondary toggle disappears completely and consumes zero space. |
| **`⌘`-Drag reordering** | Hold `⌘` and drag any icon or footprint to rearrange — zones are detected automatically by screen coordinates without manual lists. |
| **Auto-Hide timer** | Automatically collapses the menu bar after a configurable delay (`Never`, `3s`, `5s`, `10s`, `15s`, `30s`) once the cursor moves away. |
| **Icon Color styles** | Choose between `System (Monochrome)` (adaptive macOS template) and `Signature Canary` (vibrant canary gradient). |
| **Wake & display recovery** | Accurately recalculates and restores item visibility after sleep or display changes. |
| **Zero dependencies** | Pure Swift Package Manager (`SlirqlCore` + `SlirqlApp`), no Electron and no external libraries. |

---

## Requirements

- **macOS 27.0+** (*Golden Gate*) on **Apple Silicon** (`arm64`)
- **Xcode / Swift 5.9+** (when building from source)
- **Accessibility permission** — requested on first launch to read menu bar item coordinates

---

## Installation

### Prebuilt Installer (`.dmg`)

Download the latest **`Slirql-x.x.x.dmg`** from the [**Releases**](https://github.com/alexratbor/Slirql/releases/latest) page, open the disk image, and drag **Slirql.app** into **Applications**.

> **First launch & Gatekeeper notice:**  
> Because this open-source build is signed locally (without a paid Apple Developer ID / notarization), macOS Gatekeeper may block the first launch with an *"Apple cannot verify..."* warning. To allow it:
> 1. Try opening **Slirql.app**, then go to *System Settings → Privacy & Security* and click **Open Anyway**, **or**
> 2. Run in Terminal after copying to Applications:
>    ```bash
>    xattr -cr /Applications/Slirql.app
>    ```
> On first launch, macOS will also prompt you to grant permission in *System Settings → Privacy & Security → Accessibility*.

### Build from Source

Clone the repository and run the build script:

```bash
git clone https://github.com/alexratbor/Slirql.git
cd Slirql
./scripts/build.sh
```

`scripts/build.sh` will:
1. Compile the release binary (`swift build -c release`).
2. Package `build/Slirql.app` with `Resources/Info.plist` and the canary `Resources/AppIcon.icns`.
3. Sign the bundle with a stable ad-hoc designated requirement.
4. Install the app into `/Applications/Slirql.app` and launch it.

---

## Controls

- **Left-click Primary footprint** — expand/collapse Tier 1 hidden icons.
- **Left-click Secondary footprint** (visible when Tier 1 is expanded) — expand/collapse Tier 2 deep-hidden icons.
- **`⌘` + drag** — move any menu bar icon between **Always Visible**, **Hidden (Tier 1)**, and **Deep Hidden (Tier 2)**.
- **Right-click either footprint** to open settings:
  - **Auto-Hide** (`Never`, `3s`, `5s`, `10s`, `15s`, `30s`)
  - **Icon Color** — `System (Monochrome)` or `Signature Canary`
  - **Launch at Login** (`SMAppService`)
  - **Reset Zones (Show All)** — immediately reveal all hidden icons
  - **About Slirql** and **Quit**

---

## Architecture

```text
Slirql/
├── Sources/
│   ├── SlirqlCore/          # ZoneManager (coordinates), AXScanner, MenuBarAgentBridge
│   └── SlirqlApp/           # AppKit UI, StatusIcon (bird footprints), AppDelegate
├── Tests/
│   └── SlirqlCoreTests/     # Unit tests for zone classification and recalculation
├── Resources/               # Info.plist and canary AppIcon.icns
├── scripts/
│   ├── build.sh             # Release build, codesign, and /Applications install
│   └── package_dmg.sh       # Creates distributable Slirql-x.x.x.dmg
└── assets/                  # README illustrations
```

---

## Running Tests

```bash
swift test
```

---

## Author & License

Author: **Alex Ratbor**  
License: [MIT](LICENSE)
