# Changelog

All notable changes to **root-cleaner** will be documented in this file.

## [1.1.0] - 2026-12-18

### Added
- **Universal Multi-Manufacturer Support (`bloatware-universal.tsv`, `debloat.sh`, `debloat.ps1`)**:
  - Auto-detects manufacturer, skin, and Android SDK (`21`–`37+` / Android 5–17) across **Xiaomi/Redmi/POCO**, **Samsung One UI**, **OPPO/realme/OnePlus**, **vivo/iQOO**, **Motorola**, **Huawei/Honor**, **Tecno/Infinix/itel**, **Lenovo/Nothing**, and stock Android.
  - Dynamic **Protected Role Safety Net** (Home Launcher, Keyboard, Dialer, SMS, Browser, Caller ID, Assistant, WebView, Camera, Accessibility) plus hard protection for `com.android.phone`, Knox, Samsung Pass, `com.vivo.upslide`, `com.vivo.secime.service`, VoLTE/Wi-Fi calling, and banking/UPI apps.
  - Smart SDK-aware fallback ladder (`uninstall` → `disable`/`hide` → `bg-restrict`) for Android 17 and OEM-protected apps, plus automatic notification & background **store muting** (`Galaxy Store`, `App Market`, `V-Appstore`, `GetApps`, `Indus Appstore`, `AppGallery`).
  - Dual LIFO **rollback-first** scripts (`rollback.sh` + `rollback.bat` UTF-8 without BOM), `removal_log.csv`, and measured before/after `report.md`.
- **Smoothness, Battery & Memory Optimization**:
  - `--smooth-ui` / `-SmoothUi`: speed-compiles `com.android.systemui` and the active home launcher for fluid animations without disabling transitions or bloating storage.
  - `--bg-restrict` / `-BgRestrict`: detects >=30% CPU background hogs and restricts background wakeups without breaking foreground usability.
- **10-Year-Old-Friendly Guidebook & Web Studio**:
  - Added [`GUIDE.md`](GUIDE.md) with jargon-free, brand-by-brand instructions for beginners.
  - Upgraded [`docs/index.html`](docs/index.html) and [`README.md`](README.md) with multi-manufacturer filters, smoothness/battery toggles, and command builder.

## [1.0.0] - 2026-12-08

### Added
- **No-root ADB Xiaomi Global (MIUI / HyperOS) Debloater & ART/Dex Optimizer**:
  - `debloat.sh`: Beginner-friendly POSIX shell script for macOS, Linux, Git Bash, and WSL with interactive ADB setup guide, authorization retry loop, multi-device selector, 3 safety tiers (`safe`, `ecosystem`, `all`), `--dry-run`, automatic backup manifests, `--restore`, and ART/Dex optimization (`speed-profile`, `speed`, `bg-dexopt`).
  - `debloat.ps1` & `debloat-windows.bat`: Full Windows PowerShell equivalent and double-click launcher.
  - `bloatware-xiaomi-global.tsv`: Curated 72-app catalog grouped into `safe` (41), `ecosystem` (23), and `caution` (8) tiers, with strict protection against ever touching `com.android.phone`.
- **Unit & Integration Tests**:
  - Expanded `tests/run_tests.sh` to 11 test suites (159 assertions) covering `debloat.sh` mocked ADB workflows, catalog parity across TSV/`sh`/`ps1`, `com.android.phone` protection, `--restore`, and standalone fallback mode.
- **Documentation**:
  - Updated `README.md` with step-by-step beginner instructions for Mac, Windows, and Linux alongside the full 72-app catalog.

### Existing Foundation
- `clean.sh`, `aggressive-clean.sh`, and `cleanup.sh` for rooted Android devices (`mksh` / `/system/bin/sh`, Termux, ADB shell).
