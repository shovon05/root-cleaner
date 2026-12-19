<p align="center">
  <img src="assets/banner.svg" alt="root-cleaner & Universal Android ADB Debloater" width="100%">
</p>

<p align="center">
  <a href="GUIDE.md"><strong>10-Year-Old-Friendly Guidebook</strong></a> ·
  <a href="#quick-start-any-android-phone">Quick Start</a> ·
  <a href="#supported-manufacturers">All Brands</a> ·
  <a href="#xiaomi-global-72-app-catalog">App Catalog</a> ·
  <a href="https://shovon05.github.io/root-cleaner/">Interactive Web Studio</a> ·
  <a href="https://github.com/shovon05/root-cleaner/releases/tag/v1.0.0">Release</a>
</p>

---

Clean **any Android phone** (Xiaomi, Samsung, OPPO, realme, OnePlus, vivo, iQOO, Motorola, Huawei, Honor, Tecno, Infinix, Lenovo, Nothing, Pixel) over USB **without root**, keep smooth UI animations and battery life intact with targeted ART/Dex optimization (`--smooth-ui` + `speed-profile`), or run POSIX-safe on-device root cache cleaners.

> [!NOTE]
> **Brand-new to this?** Read **[`GUIDE.md`](GUIDE.md)** — a plain-English, step-by-step guidebook written so a 10-year-old can set up ADB, clean bloatware safely, keep banking/UPI apps working, and undo anything in one command.

## Scripts at a Glance

### No-Root PC & Mac Universal ADB Debloater + Smoothness Optimizer

| File | Platform | What It Does | Root Needed |
| --- | --- | --- | --- |
| [`debloat.sh`](debloat.sh) | macOS, Linux, Git Bash, WSL | Universal ADB debloater & auto-tuner (brand/SDK 21–37+, role safety net, fallback disable/bg-restrict, `--auto-tune`, `--fix-notifications`, `--clean-cache`, `--tune-battery`, `--smooth-ui`, `rollback.sh` + `rollback.bat`) | **No** |
| [`debloat.ps1`](debloat.ps1) | Windows (PowerShell 5.1+ / 7+) | Full Windows PowerShell equivalent (UTF-8 no-BOM rollback scripts, WinGet/Platform-Tools auto-discovery) | **No** |
| [`debloat-windows.bat`](debloat-windows.bat) | Windows | Double-click launcher for `debloat.ps1` | **No** |
| [`bloatware-universal.tsv`](bloatware-universal.tsv) | Cross-platform | Universal multi-manufacturer catalog (200+ package patterns across 9 brand profiles) | — |
| [`bloatware-xiaomi-global.tsv`](bloatware-xiaomi-global.tsv) | Cross-platform | Curated 72-app Xiaomi Global catalog (`safe`, `ecosystem`, `caution`) | — |
| [`GUIDE.md`](GUIDE.md) | Documentation | Ultra-clear beginner guidebook covering every phone brand and Mac/Windows/Linux | — |
| [`docs/index.html`](https://shovon05.github.io/root-cleaner/) | Browser | Interactive multi-brand package explorer & custom command builder | — |

### On-Device Root Cache & Junk Cleaners

| Script | Purpose | Dalvik/ART Wipe | Orphaned App Data | Auto Reboot |
| --- | --- | --- | --- | --- |
| [`clean.sh`](clean.sh) | Fast standard cache, temp, thumbnail & empty-dir cleanup | No | No | No |
| [`aggressive-clean.sh`](aggressive-clean.sh) | Deep cleanup + Dalvik/ART wipe + `sync` & reboot | Yes | No | Yes (`--no-reboot` supported) |
| [`cleanup.sh`](cleanup.sh) | Verbose 8-section cleaner with `df` free-space summary | Yes (`--no-dalvik`) | Yes (`--no-orphans`) | No |

---

## Quick Start (Any Android Phone)

> [!TIP]
> Apps are uninstalled or disabled only for `user 0` (no root or unlocked bootloader required). Before every change, `root-cleaner` writes **both `rollback.sh` and `rollback.bat`** (LIFO order) plus `removal_log.csv` and a before/after `report.md` in `~/.root-cleaner/` (or `%USERPROFILE%\.root-cleaner\`).

### 1. Install ADB on your computer

| OS | Command |
| --- | --- |
| **macOS** | `brew install --cask android-platform-tools` |
| **Windows 10 / 11** | `winget install Google.PlatformTools` |
| **Ubuntu / Debian** | `sudo apt update && sudo apt install -y android-tools-adb` |

### 2. Enable USB debugging on your phone

1. Open **Settings → About phone** and tap **Build number** (Samsung: *Software information → Build number*; Xiaomi: *OS version / MIUI version*) **7 times**.
2. Open **Developer options** and turn ON **USB debugging** *(plus **USB debugging (Security settings)** on Xiaomi/Redmi/POCO)*.
3. Connect USB (**File transfer** mode), tick **Always allow from this computer**, and tap **Allow**.

### 3. Run the debloater & smoothness optimizer

**macOS / Linux:**
```sh
git clone https://github.com/shovon05/root-cleaner.git
cd root-cleaner
sh debloat.sh
```

**Windows:**
Double-click [`debloat-windows.bat`](debloat-windows.bat) or run in PowerShell:
```powershell
.\debloat.ps1
```

### 4. Useful CLI shortcuts

```sh
# Preview matching bloatware for your connected phone without changing anything
sh debloat.sh --dry-run --tier safe

# Safe debloat + full auto-tune (notifications, cache trim, battery scans, smooth UI, CPU hogs)
sh debloat.sh --tier safe --auto-tune --bg-restrict --yes

# Fix delayed notifications/calls, clean rebuildable caches, tune scans & dexopt (no app removal)
sh debloat.sh --dex-only --auto-tune --dex-mode speed-profile

# Include an extra custom chat/email app package in instant-notification whitelisting
sh debloat.sh --dex-only --fix-notifications --notify-pkg com.example.chat

# Override detected brand (e.g., samsung, oppo, vivo, motorola, xiaomi, all)
sh debloat.sh --brand samsung --tier safe --auto-tune

# Undo everything from the latest rollback script or backup manifest
sh ~/.root-cleaner/rollback.sh
sh debloat.sh --restore
```

Windows PowerShell equivalents:
```powershell
.\debloat.ps1 -DryRun -Tier safe
.\debloat.ps1 -Tier safe -AutoTune -BgRestrict -Yes
.\debloat.ps1 -DexOnly -AutoTune -DexMode speed-profile
.\debloat.ps1 -RestoreLatest
```

---

## Supported Manufacturers

`debloat.sh` and `debloat.ps1` auto-detect your phone's manufacturer, skin, Android SDK (`21`–`37+`), and active role holders (`Launcher`, `Keyboard`, `Dialer`, `SMS`, `Browser`, `Caller ID`, `WebView`, `Camera`), so essential features **never break**:

| Brand / Skin | Lock-Screen Ads & Feeds Handled | Ad & Bloatware Coverage | Brand-Specific Safety Protections |
| --- | --- | --- | --- |
| **Xiaomi / Redmi / POCO** *(MIUI / HyperOS)* | Wallpaper Carousel (`com.miui.android.fashiongallery`, `com.mfashiongallery.emag`), Glance | `msa`, `Analytics`, `App vault`, `GetApps`, `Cleaner`, `Mi Hybrid`, `Mi Browser`, `Mi Credit`, plus all 72 catalog items | Protects `com.android.phone`, active Dialer/SMS/Gallery, and handles HyperOS `-1000` refusals via disable fallback |
| **Samsung** *(One UI)* | Glance via Wallpaper services (`com.samsung.android.dynamiclock`) | `My Galaxy`, `Samsung Shop`, `Samsung Free`, `Samsung Discover`, `OMC/Maps Agent`, `ST Platform`, `AppCloud`, `Sree` | Protects **Knox**, `Find My Mobile`, `Samsung Pass`, `authfw`, `Auto Blocker`, and **mutes** Galaxy Store (never breaks Samsung Pay) |
| **OPPO / realme / OnePlus** *(ColorOS / realme UI / OxygenOS)* | Lock Screen Magazine (`com.heytap.pictorial`, `com.haokan.pictorial`), Taboola Scoop | `HeyTap Browser`, `OPPO Store`, `ColorOS Tips`, `OnePlus Push`, `Game Center`, `FinShell Pay` | Restricts `com.coloros.pictorial` without uninstalling (keeps lock-screen settings intact); handles ColorOS `MANAGE_APP_OPS_MODES` cleanly |
| **vivo / iQOO** *(Funtouch / OriginOS / vOS)* | vivo Magazine (`com.vivo.magazine`) | `V-Appstore` (auto-muted), `vivo Browser`, `vivo Push`, `HiBoard`, `Game Watch`, `Floating Ball` | Strictly protects **`com.vivo.upslide`** (Control Center & Recents), **`com.vivo.secime.service`** (UPI PIN keyboard), **VoLTE/Wi-Fi Calling**, and `i Manager` |
| **Motorola** *(MyUX / Hello UI)* | Glance (`com.glance.lockscreenM`, `com.glance.internet`) | `Moto Smart Feed`, `App Box`, `PAKS`, `Moto Tips`, `Play Auto Installs`, `Digital Turbine`, `AppCloud` | Protects `com.motorola.ccc.ota` (system updates) and Moto Launchers (`launcherconfig`, `launcher3`) |
| **Huawei / Honor** *(EMUI / MagicOS)* | Magazine Unlock (`com.huawei.magazine`, `com.hihonor.magazine`) | `Huawei Browser`, `Tips`, `HiFolder`, `AppGallery` (auto-muted when Play Store is absent) | Protects `com.huawei.photos` / `com.hihonor.photos` and keeps store intact on Google-less devices |
| **Tecno / Infinix / itel** *(HiOS / XOS)* | `magazineservice.hios` / `magazineservice.xos` | `Palm Store`, `AHA Games`, `Chrome Customizations` | Auto-protects active role holders and core telephony |
| **Universal / Google / Nothing / Lenovo** | `Glance`, `InMobi`, `Taboola` | `Ad Privacy`, `PAI`, `Meta` stubs, `Microsoft Link to Windows`, `Qualcomm XR` | Protects `Play Store`, `GMS`, `WebView`, `Banking/UPI apps`, `WhatsApp`, `Gmail`, `Maps`, `Drive`, `Photos` |

---

## Xiaomi Global 78-App Catalog

All 78 Xiaomi Global entries ([`bloatware-xiaomi-global.tsv`](bloatware-xiaomi-global.tsv)) are included inside [`bloatware-universal.tsv`](bloatware-universal.tsv) and listed below:

### Tier 1 — Safe Bloatware (43 apps, default)

Ads, telemetry, preinstalled Meta/Microsoft stubs, Qualcomm XR diagnostics, and redundant OEM utilities.

| # | App Name | Package Name(s) | What It Does |
| --- | --- | --- | --- |
| 1 | **Ad Privacy** | `com.google.android.adservices.api`, `com.google.android.adservices.*` | Google Privacy Sandbox ad topics and measurement APIs |
| 2 | **AI Services** | `com.miui.aiservice` | Xiaomi on-device AI features backend |
| 3 | **AI Subtitles** | `com.xiaomi.aiasst.vision` | Real-time AI captions/subtitles for audio and video |
| 4 | **Analytics** | `com.miui.analytics` | Xiaomi usage and telemetry data collection |
| 5 | **Android Setup** | `com.google.android.setupwizard` | Initial device setup wizard (only needed after factory reset) |
| 6 | **Android Switch** | `com.google.android.apps.restore`, `com.google.android.apps.pixelmigrate`, `com.google.android.apps.setupwizard.searchselector` | Data transfer/migration from an old phone |
| 7 | **App finder** | `com.miui.appfinder`, `com.mi.appfinder` | Xiaomi app search tool |
| 8 | **App vault** | `com.miui.globalminusscreen`, `com.mi.globalminusscreen`, `com.mi.android.globalminusscreen` | Xiaomi home-screen left-page widgets and ads |
| 9 | **Bullet screen notifications** | `com.miui.barrage`, `com.xiaomi.barrage` | Floating bullet notifications while gaming or watching video |
| 10 | **Cleaner** | `com.miui.cleaner` | Xiaomi storage/junk cleaner (contains ads/telemetry) |
| 11 | **Google Events Service** | `com.google.android.events.*` | Google background events system component |
| 12 | **Cross-Device Service Broker** | `com.microsoftsdk.crossdeviceservicebroker`, `com.microsoftsdk.crossdevice*` | Microsoft cross-device SDK broker for Link to Windows |
| 13 | **Device Integration Service** | `com.microsoft.deviceintegrationservice`, `com.microsoft.crossdevice*` | Microsoft Phone Link / Link to Windows OS integration |
| 14 | **Digital Wellbeing** | `com.google.android.apps.wellbeing` | Screen time, app timers, and focus mode |
| 15 | **Feedback** | `com.miui.bugreport` | Send bug reports and feedback to Xiaomi |
| 16 | **Game Center** | `com.xiaomi.glb`, `com.xiaomi.glgm` | Xiaomi games hub and launcher |
| 17 | **GetApps** | `com.xiaomi.mipicks` | Xiaomi app store |
| 18 | **Google One Time Init** | `com.google.android.onetimeinitializer` | One-time Google initialization tasks after setup |
| 19 | **Google Partner Setup** | `com.google.android.partnersetup` | Partner/OEM setup and configuration for Google services |
| 20 | **Google TV** | `com.google.android.videos` | Google TV app for movies and shows |
| 21 | **Heart rate** | `com.mi.healthglobal` | Xiaomi Health / heart-rate measurement |
| 22 | **Hey Google Hotword** | `com.android.hotwordenrollment.xgoogle`, `com.google.android.hotwordenrollment.xgoogle` | Hey Google voice trigger enrollment |
| 23 | **Link to Windows** | `com.microsoft.appmanager` | Link your phone to a Windows PC (Phone Link) |
| 24 | **Market Feedback Agent** | `com.google.android.feedback` | Google Play feedback and survey agent |
| 25 | **MConnService** | `com.miui.vsimcore` | Xiaomi virtual SIM / roaming connectivity service |
| 26 | **Meta App Installer** | `com.facebook.system` | Meta/Facebook preinstalled app installer stub |
| 27 | **Meta App Manager** | `com.facebook.appmanager` | Meta preinstalled app updater and manager |
| 28 | **Meta Services** | `com.facebook.services` | Meta background services for Facebook apps |
| 29 | **Mi Browser** | `com.mi.globalbrowser` | Xiaomi web browser |
| 30 | **Mi Video** | `com.miui.videoplayer` | Xiaomi video player |
| 31 | **msa** | `com.miui.msa.global` | MIUI System Ads (MSA) ad delivery daemon |
| 32 | **Music** | `com.miui.player` | Xiaomi music player |
| 33 | **OK Google Hotword** | `com.android.hotwordenrollment.okgoogle`, `com.google.android.hotwordenrollment.okgoogle` | OK Google voice trigger enrollment |
| 34 | **PAI (Play Auto Installs)** | `android.autoinstalls.config.*` | Auto-installs OEM/carrier partner apps during setup |
| 35 | **Quick ball** | `com.miui.touchassistant` | Floating shortcut ball |
| 36 | **Rueban (MTB)** | `com.xiaomi.mtb` | Xiaomi/MIUI Test Bed diagnostic service |
| 37 | **Services & feedback** | `com.miui.miservice` | Xiaomi help, support, and feedback app |
| 38 | **System Daemon** | `com.miui.daemon` | Xiaomi telemetry and usage statistics daemon (can also revoke in Authorization & revocation) |
| 39 | **System parental controls** | `com.google.android.gms.supervision` | Google Family Link system parental controls |
| 40 | **Xiaomi HyperAI Engine** | `com.xiaomi.aicr` | HyperAI background engine for Xiaomi AI features |
| 41 | **XRCB** | `com.qualcomm.qti.xrcb` | Qualcomm XR (extended reality) component |
| 42 | **XRVD** | `com.qualcomm.qti.xrvd.service` | Qualcomm XR video/display diagnostic service |
| 43 | **Yellow pages** | `com.miui.yellowpage` | Xiaomi caller ID and business directory |

### Tier 2 — Optional Ecosystem (24 apps, `--tier ecosystem`)

Google and Xiaomi ecosystem services — safe to remove if you use alternatives or don't rely on Xiaomi Cloud / Google media apps.

| # | App Name | Package Name(s) | What It Does |
| --- | --- | --- | --- |
| 44 | **Android Accessibility Suite** | `com.google.android.marvin.talkback` | Google TalkBack and accessibility suite |
| 45 | **Android Auto** | `com.google.android.projection.gearhead` | Phone projection to car head units |
| 46 | **Android System Intelligence** | `com.google.android.as` | Smart suggestions, Now Playing, Live Caption, Smart Reply |
| 47 | **Backup** | `com.miui.backup` | Xiaomi local backup and restore |
| 48 | **Bokeh** | `com.miui.extraphoto` | Camera portrait/background-blur effects |
| 49 | **Chrome** | `com.android.chrome` | Google Chrome web browser |
| 50 | **Cloud backup** | `com.miui.cloudbackup` | Backs up phone data to Xiaomi Cloud |
| 51 | **Google Health System** | `com.google.android.healthconnect.controller`, `com.google.android.health.connect.backuprestore`, `com.google.android.health.*` | Google Health Connect system controller and backup |
| 52 | **Xiaomi Cloud SDK** | `com.xiaomi.micloud.sdk` | Xiaomi Cloud SDK component |
| 53 | **Cross-Device Services** | `com.google.ambient.streaming`, `com.google.android.stream*` | Google cross-device app streaming, call casting, and sharing |
| 54 | **Gemini** | `com.google.android.apps.bard` | Standalone Google Gemini AI assistant app |
| 55 | **Google One** | `com.google.android.apps.subscriptions.red` | Google One storage and subscription management |
| 56 | **Health Connect** | `com.google.android.apps.healthdata`, `com.android.healthconnect.controller` | Shared health/fitness data hub between apps |
| 57 | **Interconnectivity** | `com.xiaomi.mirror` | Xiaomi cross-device connectivity (phone/PC/tablet) |
| 58 | **Meet** | `com.google.android.apps.tachyon` | Google Meet video calling |
| 59 | **Mi Ditto** | `com.miui.accessibility` | Xiaomi accessibility service |
| 60 | **MiCloudSync** | `com.miui.micloudsync` | Syncs contacts, notes, and data with Xiaomi Cloud |
| 61 | **Private Compute Services** | `com.google.android.as.oss` | Privacy-preserving ML backend for Android System Intelligence |
| 62 | **Switch Access** | `com.google.android.accessibility.switchaccess` | Accessibility via external switches or buttons |
| 63 | **Terminal** | `com.android.virtualization.terminal` | Android Linux virtualization terminal |
| 64 | **Work Setup** | `com.android.managedprovisioning` | Managed/work profile provisioning (needed for Shelter/Island/Work) |
| 65 | **Xiaomi Cloud** | `com.miui.cloudservice` | Xiaomi Cloud account and sync |
| 66 | **YouTube** | `com.google.android.youtube` | YouTube video app |
| 67 | **YouTube Music** | `com.google.android.apps.youtube.music` | YouTube Music streaming app |

### Tier 3 — Caution / Core Replacement Needed (11 apps, `--tier all`)

> [!WARNING]
> Only remove these if you have already installed replacement apps (such as Fossify/Google Phone, Messages, and Gallery) and understand the trade-offs. Core `com.android.phone`, `com.miui.freeform`, `com.xiaomi.xmsfkeeper`, and `com.google.android.overlay.gmsconfig*` are **explicitly protected** and will never be removed.

| # | App Name | Package Name(s) | What It Does |
| --- | --- | --- | --- |
| 68 | **Telephony Overlay / Subpackage** | `com.android.phone.cust.overlay.miui`, `com.android.phone.recorder`, `com.android.phone.*` | Telephony overlay/customization component (never touches `com.android.phone`) |
| 69 | **AutoUIExtension** | `com.miui.autoui.ext` | Adaptive UI scaling / CarWith / external display helper (may cause minor layout glitches) |
| 70 | **Contacts and dialer** | `com.android.contacts` | Default dialer & contacts (install another dialer/contacts app first) |
| 71 | **Gallery** | `com.miui.gallery` | Xiaomi gallery (may break camera thumbnail preview without replacement) |
| 72 | **Google Location History** | `com.google.android.gms.location.history` | GMS Location History / Timeline component (may affect Maps Timeline or location APIs) |
| 73 | **Media viewer** | `com.miui.mediaviewer` | Xiaomi media viewer component used by Gallery/Files |
| 74 | **Messaging** | `com.android.mms` | Default SMS/MMS app (install another SMS app first) |
| 75 | **Package installer** | `com.miui.global.packageinstaller` | Default APK installer (removing breaks sideloading unless Google installer is present) |
| 76 | **Speech Recognition & Synthesis** | `com.google.android.tts` | Google Text-to-Speech (removing breaks Maps voice navigation and TalkBack) |
| 77 | **Updater** | `com.android.updater` | Xiaomi system OTA updater (removing blocks official MIUI/HyperOS updates) |
| 78 | **Xiaomi SIM Activation Service** | `com.xiaomi.simactivate.service` | SIM activation (may affect Find Device, Mi Message, or carrier SMS on some ROMs) |

---

## On-Device Root Cache Cleaners

For rooted Android devices (`su` via Magisk, KernelSU, APatch, or SuperSU) using Termux or `adb shell`:

- **App caches**: Clears `/data/data/*/cache`, `/data/data/*/code_cache`, `/data/user/0/*/cache`, `/data/user_de/0/*/cache`, and `/sdcard/Android/{data,obb}/*/cache` while preserving parent `cache/` directories and SELinux contexts.
- **System cache & OTA leftovers**: Cleans `/cache/*`, `/cache/ota/*`, `/cache/*.zip`, `/cache/recovery/last_log*`, `/cache/recovery/last_kmsg*`, `/data/ota_package/*`, and `/data/system/package_cache/*` while preserving `/cache/lost+found`, `/cache/recovery/`, and `/cache/recovery/command`.
- **Thumbnails & empty folders**: Clears `.thumbnails` caches while preserving `.nomedia` markers, and removes nested empty SD card directories without deleting `/sdcard/Android` or top-level media folders (`DCIM`, `Download`, etc.).
- **Logs & temp files**: Removes `/data/local/tmp/*`, `/data/log/*`, `/data/anr/*`, `/data/tombstones/*`, `/data/bugreports/*`, and incomplete downloads (`*.tmp`, `*.crdownload`, `*.part`).
- **Guarded orphaned app data cleanup (`cleanup.sh`)**: Compares `/data/data/*` against `pm list packages -u` using exact fixed-string matching and automatically aborts if `pm` is unavailable or returns empty output.

```sh
adb push clean.sh aggressive-clean.sh cleanup.sh /data/local/tmp/
adb shell 'su -c "sh /data/local/tmp/cleanup.sh --dry-run"'
```

---

## Running Unit Tests

```sh
sh tests/run_tests.sh
```

Cross-shell verification:
```sh
dash tests/run_tests.sh && bash tests/run_tests.sh
```

## Warnings

- **Use at your own risk.** Root scripts directly modify `/data` and `/cache`.
- **First boot after Dalvik/ART cleanup**: Both [`aggressive-clean.sh`](aggressive-clean.sh) and [`cleanup.sh`](cleanup.sh) (unless `--no-dalvik` is passed) wipe `/data/dalvik-cache`, forcing Android to re-optimize apps on reboot. The first boot will take longer than usual—**do not interrupt it**.
- **Orphaned app data**: In [`cleanup.sh`](cleanup.sh), Section 7 removes `/data/data/<package>` directories for packages not reported by `pm list packages -u`. Run `--dry-run` first or pass `--no-orphans` if you use multiple Android user profiles or custom package setups.

## License

[MIT](License)
