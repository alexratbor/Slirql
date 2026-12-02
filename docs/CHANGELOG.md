# Changelog

## [0.2.1] - 2026-12-02
### Fixed
- Fixed hidden menu bar items occasionally dropping out of `normalHidden` / `rareHidden` during `ZoneManager.reconcile` when an app's status item did not respond or appear in time during an AX scan (`ZoneManager.swift`).
- Increased `AXExtrasMenuBar` messaging timeout from `0.4s` to `0.6s` (`AXScanner.swift`).
### Documentation
- Added Gatekeeper first-launch instructions (`Open Anyway` / `xattr -cr`) to `README.md` and `README.ru.md`.

## [0.2.0] - 2026-12-02
### Added
- Added **Icon Color** submenu (`System (Monochrome)` and `Signature Canary`) with miniature bird-track swatches in the context menu (`AppDelegate.swift`, `StatusIcon.swift`, `ZoneStore`).

## [0.1.4] - 2026-12-02
### Changed
- Shortened side toes on the bird footprint glyph (`StatusIcon.swift`) so the middle toe extends clearly further forward, matching the reference proportions.

## [0.1.3] - 2026-12-02
### Changed
- Redesigned bird footprint glyph (`StatusIcon.swift`, `22x18 pt`) to match the classic 4-toe bird track silhouette with a rear hallux, U-notches, and stepped claws.

## [0.1.2] - 2026-12-02
### Changed
- Refined bird footprint glyph (`StatusIcon.swift`): slender, straighter toes with deeper separation at the heel and sharp claws at the tips.

## [0.1.1] - 2026-12-02
### Changed
- Enlarged and thickened the bird footprint menu bar glyphs (`StatusIcon.swift`, `20x18 pt`) for clearer visibility on macOS menu bars.

## [0.1.0] - 2026-12-02
### Added
- Initial clean implementation of **Slirql** using Swift Package Manager (`SlirqlCore` + `SlirqlApp`).
- Two-tier chevron architecture (`Primary` + zero-width collapsed `Secondary`) with coordinate-based `ZoneManager`.
- Idempotent `MenuBarAgentBridge` for macOS 27+ (`MenuBarClientCore`).
- Configurable auto-hide timer (`Never`, `3s`, `5s`, `10s`, `15s`, `30s`), wake/screen-change recovery, and `Reset Zones (Show All)` menu action.
- Unit tests in `SlirqlCoreTests` (`ZoneManagerTests`).
