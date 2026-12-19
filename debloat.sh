#!/usr/bin/env sh
# ==============================================================================
# debloat.sh — root-cleaner Universal Android ADB Debloater & Optimizer
#
# Beginner-friendly, NO-ROOT script for macOS, Linux, Git Bash, and WSL.
# Supports all major Android brands (Xiaomi/Redmi/POCO, Samsung, OPPO/realme/
# OnePlus, vivo/iQOO, Motorola, Huawei/Honor, Tecno/Infinix/itel, Lenovo,
# Nothing, Google Pixel) across Android 5 through Android 17+ (SDK 21-37+).
#
# Features:
#   - Auto-detects brand, skin, Android SDK, and active protected roles
#   - Reversible rollback scripts (rollback.sh + rollback.bat) written BEFORE edits
#   - Smart fallbacks when OEM/Android 17 refuses uninstall (disable / bg-restrict)
#   - Mutes preinstalled app stores cleanly without breaking payments/updates
#   - Preserves smooth animations & battery via ART dexopt + --smooth-ui
#   - Measures before/after app counts, storage, RAM (PSS), CPU, and thermals
# ==============================================================================

set -u

SCRIPT_DIR=$(cd "$(dirname "$0")" 2>/dev/null && pwd || pwd)

TIER=""
BRAND_OVERRIDE="auto"
FALLBACK_MODE="ask"
MUTE_STORES=1
BG_RESTRICT=0
SMOOTH_UI=0
FIX_NOTIFICATIONS=0
CLEAN_CACHE=0
TUNE_BATTERY=0
EXTRA_NOTIFY_PKGS=""
DRY_RUN=0
DEX_MODE="speed-profile"
DEX_ONLY=0
RESTORE_TARGET=""
RESTORE_MODE=0
SERIAL=""
AUTO_YES=0
CATALOG_PATH=""
BACKUP_DIR="${DEBLOAT_LOG_DIR:-${HOME:-/tmp}/.root-cleaner}"
ADB_BIN=""

# ── Colors (only when writing to a terminal unless FORCE_COLOR=1) ────────────
if [ -z "${NO_COLOR:-}" ] && { [ -t 1 ] || [ "${FORCE_COLOR:-0}" = "1" ]; }; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    CYAN='\033[0;36m'
    BOLD='\033[1m'
    RESET='\033[0m'
else
    RED=''
    GREEN=''
    YELLOW=''
    CYAN=''
    BOLD=''
    RESET=''
fi

info()    { printf '%b\n' "${CYAN}[INFO]${RESET}  $1"; }
ok()      { printf '%b\n' "${GREEN}[DONE]${RESET}  $1"; }
drylog()  { printf '%b\n' "${CYAN}[DRY] ${RESET}  $1"; }
warn()    { printf '%b\n' "${YELLOW}[WARN]${RESET}  $1"; }
err()     { printf '%b\n' "${RED}[ERR] ${RESET}  $1" >&2; }
divider() { printf '%b\n' "${BOLD}──────────────────────────────────────────────────────────${RESET}"; }

usage() {
    cat <<'EOF'
Usage: sh debloat.sh [options]

root-cleaner Universal Android ADB Debloater & Optimizer (No Root Needed)
Works on Xiaomi, Samsung, OPPO, realme, OnePlus, vivo, iQOO, Motorola,
Huawei, Honor, Tecno, Infinix, Lenovo, Nothing, and stock Android (SDK 21-37+).

Options:
  --tier MODE        Debloat tier: safe | ecosystem | all
                     - safe:      Lock-screen feeds, ads, telemetry, OEM bloat (recommended)
                     - ecosystem: safe + optional Google/OEM cloud & media apps
                     - all:       safe + ecosystem + caution (Dialer, SMS, Gallery, etc.)
  --safe             Shortcut for --tier safe
  --ecosystem        Shortcut for --tier ecosystem
  --all              Shortcut for --tier all
  --brand NAME       Catalog brand filter: auto (default) | all | universal |
                     xiaomi | samsung | oppo | vivo | motorola | huawei | transsion | lenovo
  --fallback MODE    When phone refuses uninstall: ask (default) | disable | bg-restrict | skip
  --no-mute-stores   Do not mute notifications on protected/refused OEM app stores
  --bg-restrict      Restrict background activity on detected CPU hogs & rare apps
  --smooth-ui        Speed-compile SystemUI & active launcher for silky animations
  --fix-notifications  Whitelist & allow Autostart for installed chat/call/email apps
  --notify-pkg PKG   Include extra app package(s) (comma-separated) in notification fix
  --clean-cache      Trim rebuildable app caches safely (pm trim-caches 999G)
  --tune-battery     Disable always-on background Wi-Fi/Cast scans (manual stays working)
  --auto-tune        Recommended preset: --smooth-ui + --fix-notifications + --clean-cache + --tune-battery
  --dex-only         Skip debloating and only run ART/Dex optimization
  --dex-mode MODE    Dex mode: speed-profile (default) | speed | bg-dexopt | none
  --no-dexopt        Skip ART/Dex optimization (same as --dex-mode none)
  -n, --dry-run      Preview matched apps & protections without changing the phone
  --restore [TARGET] Restore from rollback.sh / backup file / package name
  -s, --serial ID    Target a specific ADB device serial
  --catalog FILE     Use a custom TSV bloatware catalog file (4-col or 5-col)
  --report-dir DIR   Folder for rollback.sh, rollback.bat, report.md, removal_log.csv
  -y, --yes          Skip confirmation prompts (for automation)
  -h, --help         Show this help message

Examples:
  sh debloat.sh
  sh debloat.sh --dry-run --tier safe
  sh debloat.sh --tier safe --smooth-ui --bg-restrict --yes
  sh debloat.sh --dex-only --dex-mode speed --smooth-ui
  sh debloat.sh --restore ~/.root-cleaner/debloat-backup-latest.txt
EOF
}

# ── Parse arguments ──────────────────────────────────────────────────────────
while [ "$#" -gt 0 ]; do
    case "$1" in
        --tier)
            shift
            if [ "$#" -eq 0 ] || [ -z "$1" ]; then
                err "--tier requires one of: safe, ecosystem, all"
                exit 1
            fi
            TIER="$1"
            ;;
        --tier=*)
            TIER="${1#--tier=}"
            ;;
        --safe)      TIER="safe" ;;
        --ecosystem) TIER="ecosystem" ;;
        --all)       TIER="all" ;;
        --brand)
            shift
            [ "$#" -gt 0 ] && [ -n "$1" ] || { err "--brand requires a brand name"; exit 1; }
            BRAND_OVERRIDE="$1"
            ;;
        --brand=*)
            BRAND_OVERRIDE="${1#--brand=}"
            ;;
        --fallback)
            shift
            [ "$#" -gt 0 ] && [ -n "$1" ] || { err "--fallback requires: ask, disable, bg-restrict, or skip"; exit 1; }
            FALLBACK_MODE="$1"
            ;;
        --fallback=*)
            FALLBACK_MODE="${1#--fallback=}"
            ;;
        --mute-stores)    MUTE_STORES=1 ;;
        --no-mute-stores) MUTE_STORES=0 ;;
        --bg-restrict)    BG_RESTRICT=1 ;;
        --smooth-ui)      SMOOTH_UI=1 ;;
        --fix-notifications) FIX_NOTIFICATIONS=1 ;;
        --clean-cache)    CLEAN_CACHE=1 ;;
        --tune-battery)   TUNE_BATTERY=1 ;;
        --auto-tune)
            SMOOTH_UI=1
            FIX_NOTIFICATIONS=1
            CLEAN_CACHE=1
            TUNE_BATTERY=1
            ;;
        --notify-pkg|--notify-pkgs)
            shift
            [ "$#" -gt 0 ] && [ -n "$1" ] || { err "--notify-pkg requires a package name"; exit 1; }
            EXTRA_NOTIFY_PKGS="$EXTRA_NOTIFY_PKGS $(printf '%s' "$1" | tr ',' ' ')"
            ;;
        --notify-pkg=*|--notify-pkgs=*)
            EXTRA_NOTIFY_PKGS="$EXTRA_NOTIFY_PKGS $(printf '%s' "${1#*=}" | tr ',' ' ')"
            ;;
        --dex-only)       DEX_ONLY=1 ;;
        --dex-mode)
            shift
            [ "$#" -gt 0 ] && [ -n "$1" ] || { err "--dex-mode requires: speed-profile, speed, bg-dexopt, or none"; exit 1; }
            DEX_MODE="$1"
            ;;
        --dex-mode=*)
            DEX_MODE="${1#--dex-mode=}"
            ;;
        --no-dexopt)
            DEX_MODE="none"
            ;;
        -n|--dry-run)
            DRY_RUN=1
            ;;
        --restore)
            RESTORE_MODE=1
            if [ "$#" -gt 1 ]; then
                case "$2" in
                    -*) ;;
                    *) shift; RESTORE_TARGET="$1" ;;
                esac
            fi
            ;;
        --restore=*)
            RESTORE_MODE=1
            RESTORE_TARGET="${1#--restore=}"
            ;;
        -s|--serial)
            shift
            [ "$#" -gt 0 ] && [ -n "$1" ] || { err "--serial requires a device serial"; exit 1; }
            SERIAL="$1"
            ;;
        --serial=*)
            SERIAL="${1#--serial=}"
            ;;
        --catalog)
            shift
            [ "$#" -gt 0 ] && [ -n "$1" ] || { err "--catalog requires a file path"; exit 1; }
            CATALOG_PATH="$1"
            ;;
        --catalog=*)
            CATALOG_PATH="${1#--catalog=}"
            ;;
        --report-dir)
            shift
            [ "$#" -gt 0 ] && [ -n "$1" ] || { err "--report-dir requires a directory path"; exit 1; }
            BACKUP_DIR="$1"
            ;;
        --report-dir=*)
            BACKUP_DIR="${1#--report-dir=}"
            ;;
        -y|--yes)
            AUTO_YES=1
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            err "Unknown option: $1"
            usage >&2
            exit 1
            ;;
    esac
    shift
done

if [ -n "$TIER" ]; then
    case "$TIER" in
        safe|ecosystem|all) ;;
        *) err "Invalid --tier '$TIER'. Expected: safe, ecosystem, or all."; exit 1 ;;
    esac
fi

case "$DEX_MODE" in
    speed-profile|speed|bg-dexopt|none) ;;
    *) err "Invalid --dex-mode '$DEX_MODE'. Expected: speed-profile, speed, bg-dexopt, or none."; exit 1 ;;
esac

case "$FALLBACK_MODE" in
    ask|disable|bg-restrict|skip) ;;
    *) err "Invalid --fallback '$FALLBACK_MODE'. Expected: ask, disable, bg-restrict, or skip."; exit 1 ;;
esac

# ── Locate ADB binary ────────────────────────────────────────────────────────
find_adb() {
    if command -v adb >/dev/null 2>&1; then
        ADB_BIN=$(command -v adb)
        return 0
    fi
    for candidate in \
        "/opt/homebrew/bin/adb" \
        "/usr/local/bin/adb" \
        "${HOME:-}/platform-tools/adb" \
        "${HOME:-}/Downloads/platform-tools/adb" \
        "${HOME:-}/Desktop/platform-tools/adb" \
        "${HOME:-}/Library/Android/sdk/platform-tools/adb" \
        "${HOME:-}/Android/Sdk/platform-tools/adb" \
        "/usr/bin/adb"
    do
        if [ -x "$candidate" ]; then
            ADB_BIN="$candidate"
            return 0
        fi
    done
    return 1
}

print_adb_install_help() {
    err "ADB (Android Debug Bridge) was not found on this computer."
    printf '\n'
    printf 'Install Google official Android Platform Tools first, then re-run:\n'
    printf '  - macOS (Homebrew):     brew install --cask android-platform-tools\n'
    printf '  - Ubuntu / Debian:      sudo apt update && sudo apt install -y android-tools-adb\n'
    printf '  - Fedora:               sudo dnf install -y android-tools\n'
    printf '  - Arch Linux:           sudo pacman -S android-tools\n'
    printf '  - Official ZIP:         https://developer.android.com/tools/releases/platform-tools\n\n'
}

adb_cmd() {
    if [ -n "$SERIAL" ]; then
        "$ADB_BIN" -s "$SERIAL" "$@"
    else
        "$ADB_BIN" "$@"
    fi
}

adb_prop() {
    adb_cmd shell getprop "$1" 2>/dev/null | tr -d '\r' || true
}

print_phone_setup_guide() {
    printf '\n'
    printf '%b\n' "${BOLD}How to enable USB Debugging (any Android phone):${RESET}"
    printf '  1. Open Settings -> About phone\n'
    printf '  2. Tap "Build number" 7 times (on Samsung: Software information -> Build number;\n'
    printf '     on Xiaomi: OS version / MIUI version) until you see "You are now a developer!"\n'
    printf '  3. Open Developer options (System -> Developer options, or Additional settings -> Developer options)\n'
    printf '  4. Turn ON "USB debugging"\n'
    printf '  5. (Xiaomi/Redmi/POCO only) Also turn ON "USB debugging (Security settings)"\n'
    printf '  6. Plug in a data USB cable (choose "File transfer" if asked)\n'
    printf '  7. Tick "Always allow from this computer" and tap "Allow"\n\n'
}

# ── Connect & authorize device ───────────────────────────────────────────────
ensure_device_connected() {
    "$ADB_BIN" start-server >/dev/null 2>&1 || true

    while :; do
        raw_devices=$("$ADB_BIN" devices 2>/dev/null | tr -d '\r' | awk 'NR > 1 && NF >= 2 { print $1 "\t" $2 }')

        if [ -n "$SERIAL" ]; then
            dev_state=$(printf '%s\n' "$raw_devices" | awk -v s="$SERIAL" -F'\t' '$1 == s { print $2; exit }')
            if [ "$dev_state" = "device" ]; then
                return 0
            elif [ "$dev_state" = "unauthorized" ]; then
                warn "Device '$SERIAL' is connected (state: UNAUTHORIZED)."
                printf 'Unlock your phone, tick "Always allow from this computer", and tap Allow.\n'
            elif [ -n "$dev_state" ]; then
                warn "Device '$SERIAL' is currently in state: $dev_state"
            else
                warn "Device '$SERIAL' was not found."
            fi
        else
            ready_list=$(printf '%s\n' "$raw_devices" | awk -F'\t' '$2 == "device" { print $1 }')
            unauth_list=$(printf '%s\n' "$raw_devices" | awk -F'\t' '$2 == "unauthorized" { print $1 }')
            ready_count=$(printf '%s\n' "$ready_list" | grep -c '.' || true)

            if [ "$ready_count" -eq 1 ]; then
                SERIAL=$(printf '%s\n' "$ready_list" | head -n 1)
                return 0
            elif [ "$ready_count" -gt 1 ]; then
                if [ "$AUTO_YES" -eq 1 ] || [ ! -t 0 ]; then
                    err "Multiple ADB devices detected. Re-run with --serial <ID>:"
                    printf '%s\n' "$ready_list" >&2
                    exit 1
                fi
                info "Multiple connected devices found:"
                idx=1
                for dev in $ready_list; do
                    printf '  [%d] %s\n' "$idx" "$dev"
                    idx=$((idx + 1))
                done
                printf 'Select device number [1]: '
                read -r dev_choice
                [ -z "$dev_choice" ] && dev_choice=1
                SERIAL=$(printf '%s\n' "$ready_list" | sed -n "${dev_choice}p")
                if [ -n "$SERIAL" ]; then
                    return 0
                fi
                err "Invalid selection."
                exit 1
            elif [ -n "$unauth_list" ]; then
                warn "Phone detected (state: UNAUTHORIZED), waiting for ADB permission!"
                printf 'Unlock your phone -> check "Always allow from this computer" -> tap Allow.\n'
            else
                warn "No Android device detected over ADB."
                print_phone_setup_guide
            fi
        fi

        if [ "$AUTO_YES" -eq 1 ] || [ ! -t 0 ]; then
            err "No authorized ADB device available. Enable USB debugging, accept the prompt, and try again."
            exit 1
        fi

        printf 'Press Enter to re-check connection (or type q + Enter to quit): '
        read -r retry_ans
        case "$retry_ans" in
            q|Q) exit 1 ;;
        esac
    done
}

# ── Embedded fallback universal catalog (mirrors bloatware-universal.tsv) ─────
emit_embedded_catalog() {
    cat <<'EOF'
universal	safe	Ad Privacy	com.google.android.adservices.api,com.google.android.adservices.*	Google Privacy Sandbox ad topics and measurement APIs
universal	safe	Android Setup	com.google.android.setupwizard	Initial device setup wizard (only needed after factory reset)
universal	safe	Android Switch	com.google.android.apps.restore,com.google.android.apps.pixelmigrate,com.google.android.apps.setupwizard.searchselector	Data transfer/migration from an old phone
universal	safe	AppCloud / ironSource	com.aura.oobe.*,com.ironsource.appcloud.*,com.orange.aura.oobe	Preloaded ad-supported app recommendation installer
universal	safe	Cross-Device Service Broker	com.microsoftsdk.crossdeviceservicebroker,com.microsoftsdk.crossdevice*	Microsoft cross-device SDK broker for Link to Windows
universal	safe	Device Integration Service	com.microsoft.deviceintegrationservice,com.microsoft.crossdevice*	Microsoft Phone Link / Link to Windows OS integration
universal	safe	Digital Wellbeing	com.google.android.apps.wellbeing	Screen time, app timers, and focus mode
universal	safe	Digital Turbine	com.dti.*,com.digitalturbine.*	Sponsored app preload and ad delivery service
universal	safe	Glance Lock Screen	com.glance.internet,com.glance.lockscreenM,com.glance.*	Lock-screen stories and ad feed
universal	safe	Google Events Service	com.google.android.events.*	Google background events system component
universal	safe	Google One Time Init	com.google.android.onetimeinitializer	One-time Google initialization tasks after setup
universal	safe	Google Partner Setup	com.google.android.partnersetup	Partner/OEM setup and configuration for Google services
universal	safe	Google TV	com.google.android.videos	Google TV app for movies and shows
universal	safe	Hey Google Hotword	com.android.hotwordenrollment.xgoogle,com.google.android.hotwordenrollment.xgoogle	Hey Google voice trigger enrollment
universal	safe	Indus Appstore	com.indus.appstore	Preinstalled regional app store (muted automatically if protected)
universal	safe	InMobi Lock-Screen Service	com.inmobi.weather,com.inmobi.installer,com.inmobi.*	InMobi content and ad installer used by Glance
universal	safe	Link to Windows	com.microsoft.appmanager	Link your phone to a Windows PC (Phone Link)
universal	safe	Market Feedback Agent	com.google.android.feedback	Google Play feedback and survey agent
universal	safe	Meta App Installer	com.facebook.system	Meta/Facebook preinstalled app installer stub
universal	safe	Meta App Manager	com.facebook.appmanager	Meta preinstalled app updater and manager
universal	safe	Meta Services	com.facebook.services	Meta background services for Facebook apps
universal	safe	OK Google Hotword	com.android.hotwordenrollment.okgoogle,com.google.android.hotwordenrollment.okgoogle	OK Google voice trigger enrollment
universal	safe	PAI (Play Auto Installs)	android.autoinstalls.config.*	Auto-installs OEM/carrier partner apps during setup
universal	safe	Partner Browser Customizations	com.android.partnerbrowsercustomizations.*	OEM/carrier bookmarks and partner browser overrides
universal	safe	System parental controls	com.google.android.gms.supervision	Google Family Link system parental controls
universal	safe	Taboola News Feed	com.taboola.mip,com.taboola.scoop,com.taboola.*	Lock-screen/launcher Taboola stories panel
universal	safe	XRCB	com.qualcomm.qti.xrcb	Qualcomm XR (extended reality) component
universal	safe	XRVD	com.qualcomm.qti.xrvd.service	Qualcomm XR video/display diagnostic service
universal	ecosystem	Android Accessibility Suite	com.google.android.marvin.talkback	Google TalkBack and accessibility suite
universal	ecosystem	Android Auto	com.google.android.projection.gearhead	Phone projection to car head units
universal	ecosystem	Android System Intelligence	com.google.android.as	Smart suggestions, Now Playing, Live Caption, Smart Reply
universal	ecosystem	Chrome	com.android.chrome	Google Chrome web browser (auto-protected if active WebView or default browser)
universal	ecosystem	Cross-Device Services	com.google.ambient.streaming,com.google.android.stream*	Google cross-device app streaming, call casting, and sharing
universal	ecosystem	Gemini	com.google.android.apps.bard	Standalone Google Gemini AI assistant app
universal	ecosystem	Google Health System	com.google.android.healthconnect.controller,com.google.android.health.connect.backuprestore,com.google.android.health.*	Google Health Connect system controller and backup
universal	ecosystem	Google One	com.google.android.apps.subscriptions.red	Google One storage and subscription management
universal	ecosystem	Health Connect	com.google.android.apps.healthdata,com.android.healthconnect.controller	Shared health/fitness data hub between apps
universal	ecosystem	Meet	com.google.android.apps.tachyon	Google Meet video calling
universal	ecosystem	Private Compute Services	com.google.android.as.oss	Privacy-preserving ML backend for Android System Intelligence
universal	ecosystem	Switch Access	com.google.android.accessibility.switchaccess	Accessibility via external switches or buttons
universal	ecosystem	Terminal	com.android.virtualization.terminal	Android Linux virtualization terminal
universal	ecosystem	Work Setup	com.android.managedprovisioning	Managed/work profile provisioning (needed for Shelter/Island/Work)
universal	ecosystem	YouTube	com.google.android.youtube	YouTube video app
universal	ecosystem	YouTube Music	com.google.android.apps.youtube.music	YouTube Music streaming app
universal	caution	Google Location History	com.google.android.gms.location.history	GMS Location History / Timeline component (may affect Maps Timeline or location APIs)
universal	caution	Speech Recognition & Synthesis	com.google.android.tts	Google Text-to-Speech (removing breaks Maps voice navigation and TalkBack)
xiaomi	safe	AI Services	com.miui.aiservice	Xiaomi on-device AI features backend
xiaomi	safe	AI Subtitles	com.xiaomi.aiasst.vision	Real-time AI captions/subtitles for audio and video
xiaomi	safe	Analytics	com.miui.analytics	Xiaomi usage and telemetry data collection
xiaomi	safe	App finder	com.miui.appfinder,com.mi.appfinder	Xiaomi app search tool
xiaomi	safe	App vault	com.miui.globalminusscreen,com.mi.globalminusscreen,com.mi.android.globalminusscreen	Xiaomi home-screen left-page widgets and ads
xiaomi	safe	Bullet screen notifications	com.miui.barrage,com.xiaomi.barrage	Floating bullet notifications while gaming or watching video
xiaomi	safe	Cleaner	com.miui.cleaner	Xiaomi storage/junk cleaner (contains ads/telemetry)
xiaomi	safe	Feedback	com.miui.bugreport	Send bug reports and feedback to Xiaomi
xiaomi	safe	Game Center	com.xiaomi.glb,com.xiaomi.glgm	Xiaomi games hub and launcher
xiaomi	safe	GetApps	com.xiaomi.mipicks,com.xiaomi.market	Xiaomi app store (muted automatically if protected)
xiaomi	safe	Heart rate	com.mi.healthglobal	Xiaomi Health / heart-rate measurement
xiaomi	safe	MConnService	com.miui.vsimcore	Xiaomi virtual SIM / roaming connectivity service
xiaomi	safe	Mi Browser	com.mi.globalbrowser	Xiaomi web browser
xiaomi	safe	Mi Credit / Pay	com.mipay.wallet.in,com.xiaomi.payment	Preloaded Xiaomi financial/loan promo app
xiaomi	safe	Mi Hybrid Engine	com.miui.hybrid	Quick Apps engine used for Xiaomi ad pop-ups
xiaomi	safe	Mi Store	com.mi.global.shop	Xiaomi shopping app
xiaomi	safe	Mi Video	com.miui.videoplayer	Xiaomi video player
xiaomi	safe	msa	com.miui.msa.global,com.miui.systemAdSolution	MIUI System Ads (MSA) ad delivery daemon
xiaomi	safe	Music	com.miui.player	Xiaomi music player
xiaomi	safe	Quick ball	com.miui.touchassistant	Floating shortcut ball
xiaomi	safe	Rueban (MTB)	com.xiaomi.mtb	Xiaomi/MIUI Test Bed diagnostic service
xiaomi	safe	Services & feedback	com.miui.miservice	Xiaomi help, support, and feedback app
xiaomi	safe	System Daemon	com.miui.daemon	Xiaomi telemetry and usage statistics daemon (can also revoke in Authorization & revocation)
xiaomi	safe	Wallpaper Carousel	com.miui.android.fashiongallery,com.mfashiongallery.emag	Xiaomi lock-screen wallpaper carousel / Glance feed
xiaomi	safe	Xiaomi HyperAI Engine	com.xiaomi.aicr	HyperAI background engine for Xiaomi AI features
xiaomi	safe	Yellow pages	com.miui.yellowpage	Xiaomi caller ID and business directory
xiaomi	ecosystem	Backup	com.miui.backup	Xiaomi local backup and restore
xiaomi	ecosystem	Bokeh	com.miui.extraphoto	Camera portrait/background-blur effects
xiaomi	ecosystem	Cloud backup	com.miui.cloudbackup	Backs up phone data to Xiaomi Cloud
xiaomi	ecosystem	Interconnectivity	com.xiaomi.mirror	Xiaomi cross-device connectivity (phone/PC/tablet)
xiaomi	ecosystem	Mi Ditto	com.miui.accessibility	Xiaomi accessibility service
xiaomi	ecosystem	MiCloudSync	com.miui.micloudsync	Syncs contacts, notes, and data with Xiaomi Cloud
xiaomi	ecosystem	Xiaomi Cloud	com.miui.cloudservice	Xiaomi Cloud account and sync
xiaomi	ecosystem	Xiaomi Cloud SDK	com.xiaomi.micloud.sdk	Xiaomi Cloud SDK component
xiaomi	caution	Telephony Overlay/Subpackage	com.android.phone.cust.overlay.miui,com.android.phone.recorder,com.android.phone.*	Telephony overlay/customization component (never touches com.android.phone)
xiaomi	caution	AutoUIExtension	com.miui.autoui.ext	Adaptive UI scaling / CarWith / external display helper (may cause minor layout glitches)
xiaomi	caution	Contacts and dialer	com.android.contacts	Default dialer & contacts (auto-protected if active dialer)
xiaomi	caution	Gallery	com.miui.gallery	Xiaomi gallery (auto-protected if active gallery)
xiaomi	caution	Media viewer	com.miui.mediaviewer	Xiaomi media viewer component used by Gallery/Files
xiaomi	caution	Messaging	com.android.mms	Default SMS/MMS app (auto-protected if active SMS app)
xiaomi	caution	Package installer	com.miui.global.packageinstaller	Default APK installer (removing breaks sideloading unless Google installer is present)
xiaomi	caution	Updater	com.android.updater	Xiaomi system OTA updater (removing blocks official MIUI/HyperOS updates)
xiaomi	caution	Xiaomi SIM Activation Service	com.xiaomi.simactivate.service	SIM activation (may affect Find Device, Mi Message, or carrier SMS on some ROMs)
samsung	safe	AR Zone / Emoji	com.samsung.android.arzone,com.samsung.android.aremoji,com.samsung.android.aremojieditor	AR avatar/stickers bloatware
samsung	safe	Galaxy Widget (MFI)	com.samsung.android.mfi	Promotional widget showing sponsored apps
samsung	safe	Glance (Samsung Wallpaper Services)	com.samsung.android.dynamiclock	Lock-screen Glance/stories feed (disabling may affect Good Lock LockStar)
samsung	safe	My Galaxy	com.mygalaxy,com.mygalaxy.service	Samsung deals and promotional hub
samsung	safe	Samsung Chrome Customizations	com.sec.android.app.chromecustomizations	Carrier/OEM Chrome bookmarks override
samsung	safe	Samsung Discover	com.samsung.discover,com.samsung.discover.sep	Discover pane pushing app installs
samsung	safe	Samsung Free / O	com.samsung.android.app.spage	Home-screen left-page news/ad feed
samsung	safe	Samsung Global Goals	com.samsung.sree	Ad-funded lock-screen/charging campaign app
samsung	safe	Samsung Kids Installer	com.samsung.android.kidsinstaller	Preloaded Samsung Kids stub
samsung	safe	Samsung Maps / OMC Agent	com.samsung.android.mapsagent,com.samsung.android.app.omcagent	Installs recommended partner apps after setup/updates
samsung	safe	Samsung ST Platform	com.samsung.android.service.stplatform	Sponsored-app installer service
samsung	safe	Samsung Setup TnC Nag	com.samsung.android.setupindiaservicestnc	Post-update data-collection prompt
samsung	safe	Samsung Shop	com.samsung.ecomm.global.in,com.samsung.ecomm.*	Samsung preinstalled shopping promo app
samsung	ecosystem	Bixby Voice & Vision	com.samsung.android.bixby.agent,com.samsung.android.bixby.wakeup,com.samsung.android.visionintelligence,com.samsung.android.app.routines	Samsung Bixby assistant and vision features
samsung	ecosystem	Gaming Hub	com.samsung.android.game.gamehome,com.samsung.android.game.gametools	Samsung Game Launcher and game overlay
samsung	ecosystem	Samsung Cloud	com.samsung.android.scloud	Samsung Cloud backup and sync
samsung	ecosystem	Samsung Internet	com.sec.android.app.sbrowser	Samsung web browser (auto-protected if default browser)
samsung	caution	Galaxy Store	com.sec.android.app.samsungapps	Samsung app store (needed by Samsung Pay/updates — muted instead of uninstalled)
samsung	caution	Samsung Gallery	com.sec.android.gallery3d	Samsung default gallery (auto-protected if active gallery)
oppo	safe	App Market	com.heytap.market,com.oppo.market	OEM app store (muted automatically if protected)
oppo	safe	ColorOS Pictorial (Restrict Only)	com.coloros.pictorial	Built-in lock-screen magazine hook (restricted, never uninstalled)
oppo	safe	ColorOS Tips	com.oplus.tips	Preinstalled tips and suggestions
oppo	safe	FinShell Pay	com.finshell.fin	Preloaded loan/credit/fintech app
oppo	safe	Game Center	com.nearme.gamecenter	OEM game hub creating Hot Games home tiles
oppo	safe	HeyTap Browser	com.heytap.browser	OEM browser with promotional feeds/ads
oppo	safe	Lock Screen Magazine	com.heytap.pictorial,com.haokan.pictorial	OPPO / realme / OnePlus Lock Screen Magazine feed
oppo	safe	OPPO Membership	com.oplus.member	Promotional membership app
oppo	safe	OPPO Store	com.heytap.store	OEM shopping app
oppo	safe	OnePlus Push	net.oneplus.push	OnePlus promotional push daemon
oppo	ecosystem	HeyTap Cloud	com.heytap.cloud	OPPO/realme cloud backup and sync
oppo	ecosystem	OPlus Theme Store	com.oplus.themestore,com.nearme.themespace	Themes and wallpapers store
oppo	ecosystem	Shelf / Assistant Screen	com.coloros.assistantscreen,com.oneplus.opshelf	Home-screen left widget shelf
oppo	ecosystem	realme Community / Store	com.realme.community,com.realmecomm.app	Community and shopping hub
vivo	safe	V-Appstore	com.bbk.appstore,com.vivo.appstore	vivo app store (creates Apps/Games tiles; muted automatically if protected)
vivo	safe	vivo Browser	com.vivo.browser	OEM web browser with push/ads
vivo	safe	vivo Feedback	com.vivo.feedback	vivo feedback & log reporter
vivo	safe	vivo Floating Ball	com.vivo.floatingball	Floating shortcut ball
vivo	safe	vivo Game Watch	com.vivo.gamewatch	Game telemetry/assistant daemon
vivo	safe	vivo Lock Screen Magazine	com.vivo.magazine	Lock-screen poster/stories feed
vivo	safe	vivo Push Service	com.vivo.pushservice	vivo promotional push service
vivo	safe	vivo Tips & HiBoard	com.vivo.hiboard,com.vivo.tips	Smart feed / tips assistant
vivo	ecosystem	EasyShare	com.vivo.easyshare	Phone-to-phone file migration tool
vivo	ecosystem	Jovi Assistant	com.vivo.assistant	vivo smart assistant
vivo	ecosystem	vivo Cloud	com.bbk.cloud	vivo cloud backup and sync
vivo	ecosystem	vivo Global Search	com.vivo.globalsearch	Home-screen swipe-down global search
motorola	safe	Moto App Box	com.motorola.brapps	Preinstalled partner app downloader
motorola	safe	Moto App Bundles (PAKS)	com.motorola.paks,com.motorola.paks.notification	Partner app bundle installer and nag notifications
motorola	safe	Moto Play Auto Installs	android.autoinstalls.config.motorola.layout,com.motorola.playautoinstallext	Auto-installs carrier/OEM shortcuts and Games folder links
motorola	safe	Moto Smart Feed / Newsfeed	com.motorola.smartfeed	Fills launcher Games folder with Game picks and web-game ads
motorola	safe	Moto Tips & Promo Notifications	com.motorola.ccc.notification	Tips, surveys, and promo notifications (never touches com.motorola.ccc.ota)
motorola	ecosystem	Moto Gametime	com.motorola.gamemode	Gaming overlay and tools
motorola	ecosystem	Moto Actions / Hub	com.motorola.moto	Moto gestures and personalization hub
huawei	safe	Huawei / Honor Browser	com.huawei.browser,com.hihonor.browser	OEM browser with news/ads
huawei	safe	Huawei / Honor Magazine Unlock	com.huawei.magazine,com.hihonor.magazine	Lock-screen magazine stories feed
huawei	safe	Huawei / Honor Tips	com.huawei.tips,com.hihonor.tips	Promotional tips and hints
huawei	safe	Huawei HiFolder	com.huawei.hifolder	Suggested app folder promotions
huawei	ecosystem	AppGallery / Honor App Market	com.huawei.appmarket,com.hihonor.appmarket	OEM app store (muted automatically if Google Play is absent)
huawei	ecosystem	Huawei Cloud	com.huawei.hidisk	Huawei Cloud backup and drive
transsion	safe	AHA Games	net.bat.store	Preinstalled casual games store
transsion	safe	HiOS / XOS Lock-Screen Magazine	com.transsion.magazineservice.hios,com.transsion.magazineservice.xos	Lock-screen stories feed
transsion	safe	Palm Store	com.transsnet.store	Preinstalled app store with promo notifications
transsion	safe	Transsion Chrome Customizations	com.transsion.chromecustomization	Partner Chrome bookmarks and search overrides
transsion	ecosystem	HiOS / XOS Carlcare & Themes	com.transsion.carlcare,com.transsion.themes	Support and theme hub
lenovo	safe	Lenovo Tips	com.tblenovo.lenovotips	Promotional tips app
lenovo	ecosystem	Lenovo App Store	com.lenovo.leos.appstore	OEM app store
EOF
}

read_catalog_lines() {
    if [ -n "$CATALOG_PATH" ]; then
        if [ ! -f "$CATALOG_PATH" ]; then
            err "Catalog file not found: $CATALOG_PATH"
            exit 1
        fi
        cat "$CATALOG_PATH"
    elif [ -f "$SCRIPT_DIR/bloatware-universal.tsv" ]; then
        cat "$SCRIPT_DIR/bloatware-universal.tsv"
    elif [ -f "$SCRIPT_DIR/bloatware-xiaomi-global.tsv" ]; then
        cat "$SCRIPT_DIR/bloatware-xiaomi-global.tsv"
    else
        emit_embedded_catalog
    fi
}

# ── SDK & Brand Detection ────────────────────────────────────────────────────
map_release_to_sdk() {
    rel="$1"
    case "$rel" in
        17|17.*) printf '37' ;;
        16|16.*) printf '36' ;;
        15|15.*) printf '35' ;;
        14|14.*) printf '34' ;;
        13|13.*) printf '33' ;;
        12.1|12L) printf '32' ;;
        12|12.*) printf '31' ;;
        11|11.*) printf '30' ;;
        10|10.*) printf '29' ;;
        9|9.*)   printf '28' ;;
        8.1*)    printf '27' ;;
        8|8.0*)  printf '26' ;;
        7.1*)    printf '25' ;;
        7|7.0*)  printf '24' ;;
        6|6.*)   printf '23' ;;
        5.1*)    printf '22' ;;
        5|5.0*)  printf '21' ;;
        4.*)     printf '19' ;;
        *)       printf '26' ;;
    esac
}

detect_brand_key() {
    mfg_lc=$(printf '%s %s' "$1" "$2" | tr '[:upper:]' '[:lower:]')
    case "$mfg_lc" in
        *xiaomi*|*redmi*|*poco*)     printf 'xiaomi' ;;
        *samsung*)                   printf 'samsung' ;;
        *oppo*|*realme*|*oneplus*)   printf 'oppo' ;;
        *vivo*|*iqoo*)               printf 'vivo' ;;
        *motorola*)                  printf 'motorola' ;;
        *huawei*|*honor*)            printf 'huawei' ;;
        *tecno*|*infinix*|*itel*|*transsion*) printf 'transsion' ;;
        *lenovo*|*nothing*|*cmf*)    printf 'lenovo' ;;
        *)                           printf 'universal' ;;
    esac
}

detect_skin_label() {
    oneui=$(adb_prop ro.build.version.oneui)
    hyperos=$(adb_prop ro.mi.os.version.name)
    miui=$(adb_prop ro.miui.ui.version.name)
    realmeui=$(adb_prop ro.build.version.realmeui)
    opporom=$(adb_prop ro.build.version.opporom)
    oplus_disp=$(adb_prop ro.build.version.oplusrom.display)
    oxygen=$(adb_prop ro.oxygen.version)
    vivo_name=$(adb_prop ro.vivo.os.name)
    vivo_ver=$(adb_prop ro.vivo.os.version)
    emui=$(adb_prop ro.build.version.emui)
    magic=$(adb_prop ro.build.version.magic)

    if [ -n "$hyperos" ]; then
        printf 'HyperOS %s' "$hyperos"
    elif [ -n "$miui" ]; then
        printf 'MIUI %s' "$miui"
    elif [ -n "$oneui" ]; then
        printf 'One UI (%s)' "$oneui"
    elif [ -n "$realmeui" ]; then
        printf 'realme UI %s' "$realmeui"
    elif [ -n "$oxygen" ]; then
        printf 'OxygenOS %s' "$oxygen"
    elif [ -n "$oplus_disp" ]; then
        printf 'ColorOS %s' "$oplus_disp"
    elif [ -n "$opporom" ]; then
        printf 'ColorOS %s' "$opporom"
    elif [ -n "$vivo_name" ] || [ -n "$vivo_ver" ]; then
        printf '%s %s' "${vivo_name:-Funtouch/OriginOS}" "$vivo_ver"
    elif [ -n "$magic" ]; then
        printf 'MagicOS %s' "$magic"
    elif [ -n "$emui" ]; then
        printf 'EMUI %s' "$emui"
    else
        printf 'Android'
    fi
}

# ── Measurement Helpers ──────────────────────────────────────────────────────
measure_data_df() {
    df_out=$(adb_cmd shell df /data 2>/dev/null | tr -d '\r' || true)
    [ -n "$df_out" ] || { printf 'not measured\tnot measured'; return 0; }
    printf '%s\n' "$df_out" | awk '
        NR == 1 { next }
        {
            for (i = 1; i <= NF; i++) {
                line_toks[++n] = $i
            }
        }
        END {
            # Look for numeric 1K-blocks / Used / Available sequence or human-readable Size/Used/Free
            for (i = 1; i <= n - 3; i++) {
                if (line_toks[i] ~ /^[0-9]+$/ && line_toks[i+1] ~ /^[0-9]+$/ && line_toks[i+2] ~ /^[0-9]+$/) {
                    printf "%.1f MB\t%.1f MB", line_toks[i+1]/1024, line_toks[i+2]/1024
                    exit
                }
            }
            printf "not measured\tnot measured"
        }
    '
}

measure_meminfo() {
    mem_raw=$(adb_cmd shell dumpsys meminfo 2>/dev/null | tr -d '\r' || true)
    [ -n "$mem_raw" ] || { printf 'not measured\tnot measured\tnot measured'; return 0; }
    printf '%s\n' "$mem_raw" | awk '
        function to_mb(val,    num) {
            gsub(/,/, "", val)
            if (val ~ /[0-9]+[Kk][Bb]?$/) {
                sub(/[Kk][Bb]?$/, "", val)
                return sprintf("%.1f MB", (val + 0) / 1024)
            }
            return val
        }
        /^[[:space:]]*Total RAM:/ { total = to_mb($3) }
        /^[[:space:]]*Free RAM:/  { free  = to_mb($3) }
        /^[[:space:]]*Used RAM:/  { used  = to_mb($3) }
        END {
            printf "%s\t%s\t%s", (total ? total : "not measured"), (used ? used : "not measured"), (free ? free : "not measured")
        }
    '
}

measure_uptime_sec() {
    up_raw=$(adb_cmd shell cat /proc/uptime 2>/dev/null | tr -d '\r' || true)
    printf '%s' "$up_raw" | awk '{ printf "%d", $1 + 0 }'
}

# ── Role & Safety-Net Discovery ──────────────────────────────────────────────
extract_pkg_from_resolve() {
    printf '%s\n' "$1" | tr -d '\r' | sed -n 's/^\([A-Za-z0-9_][A-Za-z0-9_.]*\)\/.*/\1/p' | head -n 1
}

discover_protected_roles() {
    prot=""

    # 1. Default Home Launcher
    if [ "$SDK_INT" -ge 24 ]; then
        home_out=$(adb_cmd shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME 2>/dev/null || true)
        home_pkg=$(extract_pkg_from_resolve "$home_out")
        [ -n "$home_pkg" ] && [ "$home_pkg" != "android" ] && HOME_LAUNCHER_PKG="$home_pkg" && prot="$prot $home_pkg"
    fi

    # 2. Default Keyboard
    ime_raw=$(adb_cmd shell settings get secure default_input_method 2>/dev/null | tr -d '\r' || true)
    ime_pkg=$(printf '%s' "$ime_raw" | cut -d/ -f1)
    [ -n "$ime_pkg" ] && [ "$ime_pkg" != "null" ] && prot="$prot $ime_pkg"

    # 3. Roles (SDK 29+)
    if [ "$SDK_INT" -ge 29 ]; then
        for role in \
            android.app.role.DIALER \
            android.app.role.SMS \
            android.app.role.BROWSER \
            android.app.role.CALL_SCREENING \
            android.app.role.ASSISTANT
        do
            r_out=$(adb_cmd shell cmd role get-role-holders "$role" 2>/dev/null | tr -d '\r' || true)
            for rp in $r_out; do
                case "$rp" in
                    *.*) prot="$prot $rp" ;;
                esac
            done
        done
    else
        d_pkg=$(adb_cmd shell telecom get-default-dialer 2>/dev/null | tr -d '\r' || true)
        [ -n "$d_pkg" ] && [ "$d_pkg" != "null" ] && prot="$prot $d_pkg"
        s_pkg=$(adb_cmd shell settings get secure sms_default_application 2>/dev/null | tr -d '\r' || true)
        [ -n "$s_pkg" ] && [ "$s_pkg" != "null" ] && prot="$prot $s_pkg"
    fi

    # 4. Active WebView (and Chrome on SDK 24-28)
    if [ "$SDK_INT" -ge 24 ]; then
        wv_pkg=$(adb_cmd shell dumpsys webviewupdate 2>/dev/null | tr -d '\r' | sed -n 's/.*Current WebView package (\([^,]*\),.*/\1/p' | head -n 1)
        [ -n "$wv_pkg" ] && prot="$prot $wv_pkg"
        if [ "$SDK_INT" -le 28 ]; then
            prot="$prot com.android.chrome"
        fi
    else
        prot="$prot com.google.android.webview com.android.webview"
    fi

    # 5. Active Accessibility services
    acc_raw=$(adb_cmd shell settings get secure enabled_accessibility_services 2>/dev/null | tr -d '\r' || true)
    if [ -n "$acc_raw" ] && [ "$acc_raw" != "null" ]; then
        for item in $(printf '%s' "$acc_raw" | tr ':' ' '); do
            apkg=$(printf '%s' "$item" | cut -d/ -f1)
            [ -n "$apkg" ] && prot="$prot $apkg"
        done
    fi

    # 6. Camera & Gallery defaults (SDK 24+)
    if [ "$SDK_INT" -ge 24 ]; then
        cam_out=$(adb_cmd shell cmd package resolve-activity --brief -a android.media.action.IMAGE_CAPTURE 2>/dev/null || true)
        cam_pkg=$(extract_pkg_from_resolve "$cam_out")
        case "$cam_pkg" in
            ""|*ResolverActivity*|android) ;;
            *) prot="$prot $cam_pkg" ;;
        esac
    fi

    PROTECTED_ROLE_PKGS="$prot"
}

# ── Rollback & Logging Helpers ───────────────────────────────────────────────
init_session_files() {
    if ! mkdir -p "$BACKUP_DIR" 2>/dev/null; then
        BACKUP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/root_cleaner_debloat.XXXXXX")
    fi
    SESSION_TS=$(date '+%Y%m%d-%H%M%S' 2>/dev/null || printf 'latest')
    safe_serial=$(printf '%s' "$SERIAL" | tr -c 'A-Za-z0-9._-' '_')
    MANIFEST_FILE="$BACKUP_DIR/debloat-backup-${safe_serial}-${SESSION_TS}.txt"
    LATEST_LINK="$BACKUP_DIR/debloat-backup-latest.txt"
    ROLLBACK_SH="$BACKUP_DIR/rollback.sh"
    ROLLBACK_BAT="$BACKUP_DIR/rollback.bat"
    REMOVAL_CSV="$BACKUP_DIR/removal_log.csv"
    REPORT_MD="$BACKUP_DIR/report.md"
    ROLLBACK_BODY=$(mktemp "${TMPDIR:-/tmp}/root_cleaner_rb.XXXXXX")

    printf '# root-cleaner ADB Debloat Backup (%s)\n' "$SESSION_TS" > "$MANIFEST_FILE"
    printf '# Device: %s %s (%s) | BrandKey: %s | Tier: %s\n' "${DEV_MFG:-Android}" "${DEV_MODEL:-Device}" "$SERIAL" "$BRAND_KEY" "${TIER:-dexonly}" >> "$MANIFEST_FILE"
    printf '# Restore with: sh debloat.sh --restore "%s"\n' "$MANIFEST_FILE" >> "$MANIFEST_FILE"

    printf 'time,package,tier,action,result\n' > "$REMOVAL_CSV"
    : > "$ROLLBACK_BODY"
}

# Prepend an undo line so newest changes are undone first (LIFO)
prepend_rollback_cmd() {
    cmd_str="$1"
    tmp_rb=$(mktemp "${TMPDIR:-/tmp}/root_cleaner_rbline.XXXXXX")
    printf '%s\n' "$cmd_str" > "$tmp_rb"
    cat "$ROLLBACK_BODY" >> "$tmp_rb"
    mv "$tmp_rb" "$ROLLBACK_BODY"
}

finalize_rollback_files() {
    {
        printf '#!/bin/sh\n'
        printf '# root-cleaner rollback script (newest changes undone first)\n'
        printf 'ADB="adb"\n'
        printf 'SERIAL_ARG=""\n'
        [ -n "$SERIAL" ] && printf 'SERIAL_ARG="-s %s"\n' "$SERIAL"
        sed 's/^/\$ADB \$SERIAL_ARG /' "$ROLLBACK_BODY"
    } > "$ROLLBACK_SH"
    chmod +x "$ROLLBACK_SH" 2>/dev/null || true

    {
        printf '@echo off\r\n'
        printf 'REM root-cleaner rollback script for Windows (newest changes undone first)\r\n'
        printf 'set ADB=adb\r\n'
        printf 'if exist "C:\\platform-tools\\adb.exe" set ADB="C:\\platform-tools\\adb.exe"\r\n'
        printf 'if exist "%%LOCALAPPDATA%%\\Android\\Sdk\\platform-tools\\adb.exe" set ADB="%%LOCALAPPDATA%%\\Android\\Sdk\\platform-tools\\adb.exe"\r\n'
        if [ -n "$SERIAL" ]; then
            sed "s/^/%ADB% -s $SERIAL /" "$ROLLBACK_BODY" | sed 's/$/\r/'
        else
            sed 's/^/%ADB% /' "$ROLLBACK_BODY" | sed 's/$/\r/'
        fi
    } > "$ROLLBACK_BAT"

    cp "$MANIFEST_FILE" "$LATEST_LINK" 2>/dev/null || true
    rm -f "$ROLLBACK_BODY"
}

log_csv() {
    now_t=$(date '+%H:%M:%S' 2>/dev/null || printf '00:00:00')
    clean_res=$(printf '%s' "$4" | tr '\n,' '; ')
    [ -n "${REMOVAL_CSV:-}" ] && printf '%s,%s,%s,%s,%s\n' "$now_t" "$1" "$2" "$3" "$clean_res" >> "$REMOVAL_CSV"
}

# ── Restore helper ───────────────────────────────────────────────────────────
run_restore() {
    target="$1"
    if [ -z "$target" ]; then
        if [ -f "$BACKUP_DIR/debloat-backup-latest.txt" ] && grep -q '^[^#]' "$BACKUP_DIR/debloat-backup-latest.txt" 2>/dev/null; then
            target="$BACKUP_DIR/debloat-backup-latest.txt"
            info "Using latest backup manifest: $target"
        elif [ -f "$BACKUP_DIR/rollback.sh" ]; then
            target="$BACKUP_DIR/rollback.sh"
            info "Using latest rollback script: $target"
        elif [ -f "$BACKUP_DIR/debloat-backup-latest.txt" ]; then
            target="$BACKUP_DIR/debloat-backup-latest.txt"
            info "Using latest backup manifest: $target"
        else
            err "No backup manifest found. Pass a package name or file: --restore <pkg|file>"
            exit 1
        fi
    fi

    # If user passed a rollback.sh directly, execute its adb restore commands cleanly
    if [ -f "$target" ] && grep -q 'install-existing\|pm enable\|pm unhide\|appops set\|deviceidle whitelist\|set-standby-bucket\|settings put\|settings delete\|compile --reset' "$target" 2>/dev/null; then
        info "Running restore commands from: $target"
        restored=0
        failed=0
        while IFS= read -r rline; do
            clean_l=$(printf '%s' "$rline" | tr -d '\r')
            case "$clean_l" in
                ""|\#*|ADB=*|SERIAL_ARG=*|@echo*|REM*|set\ *|if\ exist*) continue ;;
            esac
            # Strip leading $ADB $SERIAL_ARG or %ADB% or adb [-s ...]
            shell_part=$(printf '%s' "$clean_l" | sed 's/^.*shell /shell /')
            if [ "$DRY_RUN" -eq 1 ]; then
                drylog "Would run: adb $shell_part"
                restored=$((restored + 1))
            else
                out=$(adb_cmd $shell_part 2>&1 | tr -d '\r' || true)
                ok "Executed: $shell_part (${out:-ok})"
                restored=$((restored + 1))
            fi
        done < "$target"
        divider
        printf 'Restore finished: %d step(s) executed, %d failed.\n' "$restored" "$failed"
        return 0
    fi

    if [ -f "$target" ]; then
        restore_pkgs=$(tr -d '\r' < "$target" | grep -v '^#' | grep '.')
    else
        restore_pkgs="$target"
    fi

    if [ -z "$restore_pkgs" ]; then
        warn "Nothing to restore."
        return 0
    fi

    restored=0
    failed=0
    for pkg in $restore_pkgs; do
        if [ "$DRY_RUN" -eq 1 ]; then
            drylog "Would restore: $pkg"
            restored=$((restored + 1))
        else
            out=$(adb_cmd shell cmd package install-existing --user 0 "$pkg" 2>&1 | tr -d '\r' || true)
            case "$out" in
                *"installed for user"*|*"Success"*)
                    ok "Restored: $pkg"
                    restored=$((restored + 1))
                    ;;
                *)
                    out2=$(adb_cmd shell cmd package install-existing "$pkg" 2>&1 | tr -d '\r' || true)
                    case "$out2" in
                        *"installed"*|*"Success"*)
                            ok "Restored: $pkg"
                            restored=$((restored + 1))
                            ;;
                        *)
                            # Try re-enabling / unhiding in case it was disabled or hidden
                            out3=$(adb_cmd shell pm enable --user 0 "$pkg" 2>&1 | tr -d '\r' || true)
                            case "$out3" in
                                *"enabled"*)
                                    ok "Re-enabled: $pkg"
                                    restored=$((restored + 1))
                                    ;;
                                *)
                                    out4=$(adb_cmd shell pm unhide --user 0 "$pkg" 2>&1 | tr -d '\r' || true)
                                    case "$out4" in
                                        *"false"*)
                                            ok "Unhid: $pkg"
                                            restored=$((restored + 1))
                                            ;;
                                        *)
                                            warn "Could not restore $pkg ($out2)"
                                            failed=$((failed + 1))
                                            ;;
                                    esac
                                    ;;
                            esac
                            ;;
                    esac
                    ;;
            esac
        fi
    done

    divider
    printf 'Restore finished: %d succeeded, %d failed.\n' "$restored" "$failed"
}

# ── App Store Mute & Background Restriction Helpers ──────────────────────────
is_oem_store_pkg() {
    case "$1" in
        com.xiaomi.mipicks|com.xiaomi.market|com.mi.global.shop|\
        com.sec.android.app.samsungapps|\
        com.heytap.market|com.oppo.market|com.nearme.gamecenter|\
        com.bbk.appstore|com.vivo.appstore|\
        com.huawei.appmarket|com.hihonor.appmarket|\
        com.transsnet.store|net.bat.store|com.lenovo.leos.appstore|com.indus.appstore)
            return 0 ;;
        *)
            return 1 ;;
    esac
}

mute_app_store() {
    store_pkg="$1"
    if [ "$DRY_RUN" -eq 1 ]; then
        drylog "Would mute store notifications & background activity: $store_pkg"
        return 0
    fi

    # 1. SDK 33+: revoke POST_NOTIFICATIONS and lock USER_FIXED
    if [ "$SDK_INT" -ge 33 ]; then
        notif_state=$(adb_cmd shell dumpsys package "$store_pkg" 2>/dev/null | tr -d '\r' | grep 'android.permission.POST_NOTIFICATIONS:' | head -n 1 || true)
        case "$notif_state" in
            *"granted=true"*)
                prepend_rollback_cmd "shell pm grant $store_pkg android.permission.POST_NOTIFICATIONS"
                prepend_rollback_cmd "shell pm clear-permission-flags $store_pkg android.permission.POST_NOTIFICATIONS user-set user-fixed"
                ;;
        esac
        adb_cmd shell pm revoke "$store_pkg" android.permission.POST_NOTIFICATIONS >/dev/null 2>&1 || true
        adb_cmd shell pm set-permission-flags "$store_pkg" android.permission.POST_NOTIFICATIONS user-set user-fixed >/dev/null 2>&1 || true
    fi

    # 2. App-ops background + notification mute
    appops_blocked=0
    if [ "$SDK_INT" -ge 24 ]; then
        for op in POST_NOTIFICATION RUN_ANY_IN_BACKGROUND RUN_IN_BACKGROUND; do
            [ "$op" = "POST_NOTIFICATION" ] && [ "$SDK_INT" -lt 33 ] && continue
            [ "$op" = "RUN_ANY_IN_BACKGROUND" ] && [ "$SDK_INT" -lt 28 ] && continue
            cur_mode=$(adb_cmd shell cmd appops get "$store_pkg" "$op" 2>/dev/null | tr -d '\r' || true)
            rec_mode="default"
            case "$cur_mode" in
                *allow*)  rec_mode="allow" ;;
                *ignore*) rec_mode="ignore" ;;
                *deny*)   rec_mode="deny" ;;
            esac
            op_res=$(adb_cmd shell cmd appops set "$store_pkg" "$op" ignore 2>&1 | tr -d '\r' || true)
            case "$op_res" in
                *MANAGE_APP_OPS_MODES*|*SecurityException*)
                    appops_blocked=1
                    break
                    ;;
                *)
                    prepend_rollback_cmd "shell cmd appops set $store_pkg $op $rec_mode"
                    ;;
            esac
        done
    fi

    if [ "$appops_blocked" -eq 1 ]; then
        warn "Muted $store_pkg notifications via pm revoke (appops blocked by ColorOS)"
        log_csv "$store_pkg" "store" "mute" "pm-revoke-only (ColorOS appops blocked)"
    else
        ok "Muted store notifications & background wakeups: $store_pkg"
        log_csv "$store_pkg" "store" "mute" "Success"
    fi
}

apply_bg_restrict() {
    bg_pkg="$1"
    if [ "$DRY_RUN" -eq 1 ]; then
        drylog "Would restrict background wakeups: $bg_pkg"
        return 0
    fi
    if [ "$SDK_INT" -lt 24 ]; then
        warn "Background appops not supported on SDK $SDK_INT ($bg_pkg)"
        return 1
    fi

    appops_cmd="cmd appops"
    if [ "$SDK_INT" -ge 28 ]; then
        cur_bg=$(adb_cmd shell $appops_cmd get "$bg_pkg" RUN_ANY_IN_BACKGROUND 2>/dev/null | tr -d '\r' || true)
        rec_bg="default"
        case "$cur_bg" in *allow*) rec_bg="allow" ;; *ignore*) rec_bg="ignore" ;; esac
        res1=$(adb_cmd shell $appops_cmd set "$bg_pkg" RUN_ANY_IN_BACKGROUND ignore 2>&1 | tr -d '\r' || true)
        case "$res1" in
            *SecurityException*) ;;
            *) prepend_rollback_cmd "shell $appops_cmd set $bg_pkg RUN_ANY_IN_BACKGROUND $rec_bg" ;;
        esac
    fi

    cur_bg2=$(adb_cmd shell $appops_cmd get "$bg_pkg" RUN_IN_BACKGROUND 2>/dev/null | tr -d '\r' || true)
    rec_bg2="default"
    case "$cur_bg2" in *allow*) rec_bg2="allow" ;; *ignore*) rec_bg2="ignore" ;; esac
    res2=$(adb_cmd shell $appops_cmd set "$bg_pkg" RUN_IN_BACKGROUND ignore 2>&1 | tr -d '\r' || true)
    case "$res2" in
        *SecurityException*) ;;
        *) prepend_rollback_cmd "shell $appops_cmd set $bg_pkg RUN_IN_BACKGROUND $rec_bg2" ;;
    esac

    if [ "$SDK_INT" -ge 30 ]; then
        old_bucket=$(adb_cmd shell am get-standby-bucket "$bg_pkg" 2>/dev/null | tr -d '\r' | tr -cd '0-9' || true)
        b_name="active"
        case "$old_bucket" in
            10) b_name="active" ;;
            20) b_name="working_set" ;;
            30) b_name="frequent" ;;
            40) b_name="rare" ;;
            45) b_name="" ;;
        esac
        adb_cmd shell am set-standby-bucket "$bg_pkg" restricted >/dev/null 2>&1 || true
        [ -n "$b_name" ] && prepend_rollback_cmd "shell am set-standby-bucket $bg_pkg $b_name"
    fi

    ok "Background restricted (keeps app usable, stops drain): $bg_pkg"
    log_csv "$bg_pkg" "bg-restrict" "restrict" "Success"
}

# ── Notification, Cache, Battery & Smoothness Optimizers ─────────────────────
KNOWN_NOTIFY_PKGS="
com.whatsapp com.whatsapp.w4b
org.telegram.messenger org.telegram.messenger.web org.thunderdog.challegram tw.nekomimi.nekogram nekox.messenger
com.discord com.discord.neptune com.aliucord com.revenge.discord
com.facebook.orca com.facebook.mlite
com.google.android.gm com.microsoft.office.outlook de.tutao.tutanota ch.protonmail.android com.fsck.k9
com.Slack com.microsoft.teams us.zoom.videomeetings
org.thoughtcrime.securesms com.viber.voip jp.naver.line.android com.skype.raider
"

run_fix_notifications() {
    [ "$FIX_NOTIFICATIONS" -eq 1 ] || return 0
    printf '\n'
    divider
    printf '%b\n' "${BOLD}Fixing Instant Notifications & Calls (Doze / Standby / Autostart)${RESET}"
    divider

    if [ -z "${INSTALLED_RAW:-}" ]; then
        INSTALLED_RAW=$(adb_cmd shell pm list packages --user 0 2>/dev/null | tr -d '\r' | sed -n 's/^package://p' || true)
    fi

    cur_wl=""
    if [ "$DRY_RUN" -eq 0 ] && [ "$SDK_INT" -ge 23 ]; then
        cur_wl=$(adb_cmd shell dumpsys deviceidle whitelist 2>/dev/null | tr -d '\r' || true)
    fi

    notify_cnt=0
    for npkg in $KNOWN_NOTIFY_PKGS $EXTRA_NOTIFY_PKGS; do
        [ -z "$npkg" ] && continue
        printf '%s\n' "$INSTALLED_RAW" | grep -Fxq "$npkg" || continue

        if [ "$DRY_RUN" -eq 1 ]; then
            drylog "Would allow instant notifications & background wakeups: $npkg"
            notify_cnt=$((notify_cnt + 1))
            continue
        fi

        if [ "$SDK_INT" -ge 23 ]; then
            case "$cur_wl" in
                *",$npkg,"*) ;;
                *)
                    [ -n "${ROLLBACK_BODY:-}" ] && prepend_rollback_cmd "shell dumpsys deviceidle whitelist -$npkg"
                    adb_cmd shell dumpsys deviceidle whitelist "+$npkg" >/dev/null 2>&1 || true
                    ;;
            esac
        fi

        if [ "$SDK_INT" -ge 30 ]; then
            old_bkt=$(adb_cmd shell am get-standby-bucket "$npkg" 2>/dev/null | tr -d '\r' | tr -cd '0-9' || true)
            if [ -n "$old_bkt" ] && [ "$old_bkt" -gt 10 ] 2>/dev/null; then
                b_prev=""
                case "$old_bkt" in
                    20) b_prev="working_set" ;;
                    30) b_prev="frequent" ;;
                    40) b_prev="rare" ;;
                    45|50) b_prev="rare" ;;
                esac
                [ -n "$b_prev" ] && [ -n "${ROLLBACK_BODY:-}" ] && prepend_rollback_cmd "shell am set-standby-bucket $npkg $b_prev"
                adb_cmd shell am set-standby-bucket "$npkg" active >/dev/null 2>&1 || true
            fi
        fi

        if [ "${BRAND_KEY:-}" = "xiaomi" ] && [ "$SDK_INT" -ge 24 ]; then
            cur_miop=$(adb_cmd shell cmd appops get "$npkg" 10008 2>/dev/null | tr -d '\r' || true)
            case "$cur_miop" in
                *": allow"*) ;;
                *)
                    prev_miop="ignore"
                    case "$cur_miop" in
                        *default*|*"No operations"*) prev_miop="default" ;;
                    esac
                    [ -n "${ROLLBACK_BODY:-}" ] && prepend_rollback_cmd "shell cmd appops set $npkg 10008 $prev_miop"
                    adb_cmd shell cmd appops set "$npkg" 10008 allow >/dev/null 2>&1 || true
                    ;;
            esac
        fi

        ok "Notification/call delivery ensured: $npkg"
        log_csv "$npkg" "notify" "whitelist+active" "Success"
        notify_cnt=$((notify_cnt + 1))
    done

    if [ "$notify_cnt" -eq 0 ]; then
        info "No installed messaging/email packages matched built-in list (pass --notify-pkg <pkg> to include custom ones)."
    fi
}

run_clean_cache() {
    [ "$CLEAN_CACHE" -eq 1 ] || return 0
    printf '\n'
    info "Trimming rebuildable app caches (keeps logins & user data untouched)..."
    if [ "$DRY_RUN" -eq 1 ]; then
        drylog "Would run: adb shell pm trim-caches 999G"
        return 0
    fi
    adb_cmd shell pm trim-caches 999G >/dev/null 2>&1 || true
    log_csv "all" "cache" "trim-caches" "Success"
    ok "App caches trimmed cleanly."
}

run_tune_battery() {
    [ "$TUNE_BATTERY" -eq 1 ] || return 0
    printf '\n'
    info "Tuning background Wi-Fi/Cast scanning (keeps Always-On Display & Interconnectivity intact)..."
    for kv in "wifi_scan_always_enabled:0:background Wi-Fi location scanning" "wifi_display_on:0:idle wireless display auto-search"; do
        s_key=$(printf '%s' "$kv" | cut -d: -f1)
        s_val=$(printf '%s' "$kv" | cut -d: -f2)
        s_desc=$(printf '%s' "$kv" | cut -d: -f3-)
        if [ "$DRY_RUN" -eq 1 ]; then
            drylog "Would set global $s_key=$s_val ($s_desc)"
            continue
        fi
        cur_val=$(adb_cmd shell settings get global "$s_key" 2>/dev/null | tr -d '\r' || true)
        if [ "$cur_val" != "$s_val" ]; then
            if [ -n "${ROLLBACK_BODY:-}" ]; then
                if [ -z "$cur_val" ] || [ "$cur_val" = "null" ]; then
                    prepend_rollback_cmd "shell settings delete global $s_key"
                else
                    prepend_rollback_cmd "shell settings put global $s_key $cur_val"
                fi
            fi
            adb_cmd shell settings put global "$s_key" "$s_val" >/dev/null 2>&1 || true
            log_csv "$s_key" "battery-tune" "global=$s_val" "Success"
        fi
        ok "Disabled idle $s_desc ($s_key=$s_val)"
    done
}

# ── Dex & Smooth-UI Optimization Helper ──────────────────────────────────────
run_dex_optimization() {
    mode="$1"
    if [ "$SDK_INT" -lt 24 ]; then
        info "ART/Dex command optimization requires Android 7+ (SDK 24+); skipping on SDK $SDK_INT."
        return 0
    fi

    if [ "$mode" != "none" ]; then
        printf '\n'
        divider
        printf '%b\n' "${BOLD}Running ART / Dex Bytecode Optimization ($mode)${RESET}"
        divider

        if [ "$DRY_RUN" -eq 1 ]; then
            case "$mode" in
                speed-profile) drylog "Would run: adb -s $SERIAL shell cmd package compile -m speed-profile -a" ;;
                speed)         drylog "Would run: adb -s $SERIAL shell cmd package compile -m speed -a" ;;
                bg-dexopt)     drylog "Would run: adb -s $SERIAL shell cmd package bg-dexopt-job" ;;
            esac
        else
            info "Optimizing installed apps on device (keep USB connected; phone stays usable)..."
            dex_rc=0
            case "$mode" in
                speed-profile)
                    dex_out=$(adb_cmd shell cmd package compile -m speed-profile -a 2>&1 | tr -d '\r') || dex_rc=$?
                    ;;
                speed)
                    dex_out=$(adb_cmd shell cmd package compile -m speed -a 2>&1 | tr -d '\r') || dex_rc=$?
                    ;;
                bg-dexopt)
                    dex_out=$(adb_cmd shell cmd package bg-dexopt-job 2>&1 | tr -d '\r') || dex_rc=$?
                    ;;
            esac

            if [ "$dex_rc" -eq 0 ] && [ "$dex_out" != "Failure" ] && [ "$dex_out" != "Job cancelled" ]; then
                ok "Dex optimization ($mode) completed: ${dex_out:-Success}"
            else
                warn "Primary dexopt command returned: ${dex_out:-exit $dex_rc}"
                if [ "$mode" = "bg-dexopt" ]; then
                    info "Falling back to profile-guided compilation (cmd package compile -m speed-profile -a)..."
                    fb_rc=0
                    fb_out=$(adb_cmd shell cmd package compile -m speed-profile -a 2>&1 | tr -d '\r') || fb_rc=$?
                    if [ "$fb_rc" -eq 0 ]; then
                        ok "Fallback dex optimization completed: ${fb_out:-Success}"
                    else
                        warn "Fallback dexopt returned: ${fb_out:-exit $fb_rc}"
                    fi
                fi
            fi
        fi
    else
        info "Skipping global ART/Dex optimization (--no-dexopt)."
    fi

    # Optional --smooth-ui: speed-compile SystemUI & active launcher to eliminate gesture/shade stutter
    if [ "$SMOOTH_UI" -eq 1 ]; then
        printf '\n'
        info "Applying --smooth-ui (speed-compiling SystemUI & active launcher for fluid transitions)..."
        smooth_targets="com.android.systemui"
        [ -n "${HOME_LAUNCHER_PKG:-}" ] && smooth_targets="$smooth_targets $HOME_LAUNCHER_PKG"
        for spkg in $smooth_targets; do
            if [ "$DRY_RUN" -eq 1 ]; then
                drylog "Would speed-compile UI component: $spkg"
            else
                s_out=$(adb_cmd shell cmd package compile -m speed -f "$spkg" 2>&1 | tr -d '\r' || true)
                case "$s_out" in
                    *Success*|*""*)
                        ok "Smooth-UI compiled: $spkg"
                        [ -n "${ROLLBACK_BODY:-}" ] && prepend_rollback_cmd "shell cmd package compile --reset $spkg"
                        ;;
                    *)
                        warn "Smooth-UI skipped ($spkg): $s_out"
                        ;;
                esac
            fi
        done
    fi
}

run_life_optimizations() {
    run_clean_cache
    run_fix_notifications
    run_tune_battery
    run_dex_optimization "$DEX_MODE"
}

# ── Interactive menu ─────────────────────────────────────────────────────────
prompt_interactive_menu() {
    printf '\n'
    printf '%b\n' "${BOLD}Choose what you want to do:${RESET}"
    printf '  [1] Safe Debloat + Full Auto-Tune (Recommended) — Removes ads/bloat, fixes messaging alerts, cleans cache, optimizes UI\n'
    printf '  [2] Safe + Ecosystem Debloat                    — Also removes optional Google/OEM cloud & media apps\n'
    printf '  [3] Full Debloat (All Tiers)                    — Includes Caution apps (Dialer, SMS, Gallery, Updater)\n'
    printf '  [4] Preview Only (Dry Run)                      — Scan phone and show what would change (zero edits)\n'
    printf '  [5] Optimize Only (No App Removal)              — Fix messaging alerts, clean cache, tune battery & dexopt\n'
    printf '  [6] Restore Apps / Undo Changes                 — Restore apps or undo last optimization from rollback\n'
    printf '  [0] Exit\n\n'
    printf 'Enter choice [1]: '
    read -r menu_choice
    [ -z "$menu_choice" ] && menu_choice=1

    case "$menu_choice" in
        1) TIER="safe"; SMOOTH_UI=1; FIX_NOTIFICATIONS=1; CLEAN_CACHE=1; TUNE_BATTERY=1 ;;
        2) TIER="ecosystem"; SMOOTH_UI=1; FIX_NOTIFICATIONS=1; CLEAN_CACHE=1; TUNE_BATTERY=1 ;;
        3) TIER="all" ;;
        4) TIER="safe"; DRY_RUN=1 ;;
        5) DEX_ONLY=1; SMOOTH_UI=1; FIX_NOTIFICATIONS=1; CLEAN_CACHE=1; TUNE_BATTERY=1 ;;
        6) RESTORE_MODE=1 ;;
        0) exit 0 ;;
        *) err "Invalid choice: $menu_choice"; exit 1 ;;
    esac
}

# ══════════════════════════════════════════════════════════════════════════════
#  MAIN
# ══════════════════════════════════════════════════════════════════════════════
divider
printf '%b\n' "${BOLD}  root-cleaner Universal Android ADB Debloater & Optimizer${RESET}"
divider

if ! find_adb; then
    print_adb_install_help
    exit 1
fi

ensure_device_connected

# ── Phase 1: Identify device ─────────────────────────────────────────────────
DEV_MFG=$(adb_prop ro.product.manufacturer)
DEV_BRAND=$(adb_prop ro.product.brand)
DEV_MODEL=$(adb_prop ro.product.model)
DEV_ANDROID=$(adb_prop ro.build.version.release)
RAW_SDK=$(adb_prop ro.build.version.sdk)
LOW_RAM=$(adb_prop ro.config.low_ram)
HOME_LAUNCHER_PKG=""
PROTECTED_ROLE_PKGS=""

if printf '%s' "$RAW_SDK" | grep -Eq '^[0-9]+$'; then
    SDK_INT="$RAW_SDK"
else
    SDK_INT=$(map_release_to_sdk "${DEV_ANDROID:-8}")
fi

SKIN_LABEL=$(detect_skin_label)
if [ "$BRAND_OVERRIDE" = "auto" ]; then
    BRAND_KEY=$(detect_brand_key "${DEV_MFG:-}" "${DEV_BRAND:-}")
else
    BRAND_KEY=$(printf '%s' "$BRAND_OVERRIDE" | tr '[:upper:]' '[:lower:]')
fi

ok "Connected: ${DEV_MFG:-Android} ${DEV_MODEL:-Device} | Android ${DEV_ANDROID:-?} (SDK $SDK_INT) | ${SKIN_LABEL} | Profile: ${BRAND_KEY}"

if [ "$SDK_INT" -lt 21 ]; then
    err "Android 4.4 or older (SDK $SDK_INT) does not support non-root ADB per-user debloating."
    err "Tip: Open Settings -> Apps on your phone and tap Disable on unwanted apps."
    exit 1
fi

if [ "$RESTORE_MODE" -eq 1 ]; then
    run_restore "$RESTORE_TARGET"
    exit 0
fi

# Check work/school Device Owner guard
policy_out=$(adb_cmd shell dumpsys device_policy 2>/dev/null | tr -d '\r' || true)
case "$policy_out" in
    *"Device Owner:"*|*"Profile Owner ("*)
        warn "Work/School management (Device/Profile Owner) detected on this device."
        if [ "$AUTO_YES" -eq 0 ] && [ "$DRY_RUN" -eq 0 ]; then
            err "Refusing to modify a work-managed device. Ask your IT admin or run --dry-run to inspect."
            exit 1
        fi
        ;;
esac

if [ "$SDK_INT" -ge 37 ]; then
    info "Android 17+ (SDK $SDK_INT) detected: system apps that refuse uninstall will automatically offer Disable mode."
fi
[ "$LOW_RAM" = "true" ] && info "Android Go (low_ram) device detected: preserving Go essentials."

# Interactive menu if neither --tier nor --dex-only supplied
if [ -z "$TIER" ] && [ "$DEX_ONLY" -eq 0 ]; then
    if [ ! -t 0 ]; then
        TIER="safe"
    else
        prompt_interactive_menu
        if [ "$RESTORE_MODE" -eq 1 ]; then
            run_restore "$RESTORE_TARGET"
            exit 0
        fi
    fi
fi

discover_protected_roles

if [ "$DEX_ONLY" -eq 1 ]; then
    need_rb=0
    if [ "$DRY_RUN" -eq 0 ] && { [ "$SMOOTH_UI" -eq 1 ] || [ "$FIX_NOTIFICATIONS" -eq 1 ] || [ "$CLEAN_CACHE" -eq 1 ] || [ "$TUNE_BATTERY" -eq 1 ]; }; then
        init_session_files
        need_rb=1
    fi
    run_life_optimizations
    if [ "$need_rb" -eq 1 ] && [ -n "${ROLLBACK_BODY:-}" ]; then
        finalize_rollback_files
        info "Rollback scripts saved: $ROLLBACK_SH  and  $ROLLBACK_BAT"
    fi
    exit 0
fi

[ -z "$TIER" ] && TIER="safe"

# ── Phase 2: Inventory & Before Measurements ─────────────────────────────────
info "Scanning installed packages on device (user 0)..."
INSTALLED_RAW=$(adb_cmd shell pm list packages --user 0 2>/dev/null | tr -d '\r' | sed -n 's/^package://p')
if [ -z "$INSTALLED_RAW" ]; then
    INSTALLED_RAW=$(adb_cmd shell pm list packages 2>/dev/null | tr -d '\r' | sed -n 's/^package://p')
fi

pkg_total=$(printf '%s\n' "$INSTALLED_RAW" | grep -c '.' || true)
if [ "$pkg_total" -eq 0 ]; then
    err "Could not retrieve installed packages from device."
    exit 1
fi

INSTALLED_SYS=$(adb_cmd shell pm list packages --user 0 -s 2>/dev/null | tr -d '\r' | sed -n 's/^package://p' || true)
INSTALLED_3P=$(adb_cmd shell pm list packages --user 0 -3 2>/dev/null | tr -d '\r' | sed -n 's/^package://p' || true)
DISABLED_BEFORE=$(adb_cmd shell pm list packages --user 0 -d 2>/dev/null | tr -d '\r' | sed -n 's/^package://p' || true)
HAS_PLAY_STORE=0
printf '%s\n' "$INSTALLED_RAW" | grep -Fxq 'com.android.vending' && HAS_PLAY_STORE=1

sys_before_cnt=$(printf '%s\n' "$INSTALLED_SYS" | grep -c '.' || true)
dl_before_cnt=$(printf '%s\n' "$INSTALLED_3P" | grep -c '.' || true)
dis_before_cnt=$(printf '%s\n' "$DISABLED_BEFORE" | grep -c '.' || true)

df_before_pair=$(measure_data_df)
DF_USED_BEFORE=$(printf '%s' "$df_before_pair" | cut -f1)
DF_FREE_BEFORE=$(printf '%s' "$df_before_pair" | cut -f2)

mem_before_trio=$(measure_meminfo)
MEM_TOTAL_BEFORE=$(printf '%s' "$mem_before_trio" | cut -f1)
MEM_USED_BEFORE=$(printf '%s' "$mem_before_trio" | cut -f2)
MEM_FREE_BEFORE=$(printf '%s' "$mem_before_trio" | cut -f3)
UPTIME_BEFORE=$(measure_uptime_sec)

info "Found $pkg_total packages ($sys_before_cnt system, $dl_before_cnt user/downloaded, $dis_before_cnt disabled)."

# Snapshot CPU hogs if top is available (Phase 2 step 5)
CPU_HOGS=""
top_raw=$(adb_cmd shell "top -b -n 1 -m 10" 2>/dev/null | tr -d '\r' || true)
if [ -n "$top_raw" ]; then
    CPU_HOGS=$(printf '%s\n' "$top_raw" | awk '
        {
            for (i = 1; i <= NF; i++) {
                if ($i ~ /^[0-9]+(\.[0-9]+)?$/ && ($i+0) >= 30 && $NF !~ /^\[/ && $NF ~ /^[a-zA-Z0-9_-]+(\.[a-zA-Z0-9_-]+)+$/ && $NF !~ /^(system_server|surfaceflinger|top|com\.android\.systemui)$/) {
                    print $NF
                    break
                }
            }
        }
    ' | sort -u)
fi

# ── Phase 3: Match Candidates & Enforce Hard Denylist ────────────────────────
# Supports both 5-column (brand, tier, name, patterns, notes) and legacy 4-column TSVs.
MATCH_LIST=$(
    INSTALLED_LIST="$INSTALLED_RAW" \
    PROTECTED_LIST="$PROTECTED_ROLE_PKGS" \
    TARGET_TIER="$TIER" \
    TARGET_BRAND="$BRAND_KEY" \
    awk '
        BEGIN {
            FS = "\t"
            n_inst = split(ENVIRON["INSTALLED_LIST"], inst_arr, "\n")
            n_prot = split(ENVIRON["PROTECTED_LIST"], prot_arr, /[[:space:]]+/)
            for (i = 1; i <= n_prot; i++) {
                if (prot_arr[i] != "") role_prot[prot_arr[i]] = 1
            }
            tier_mode = ENVIRON["TARGET_TIER"]
            brand_mode = ENVIRON["TARGET_BRAND"]

            # Hard-protected core packages (never touch under any circumstance)
            core = "android com.android.systemui com.android.settings com.android.shell com.android.phone " \
                   "com.android.server.telecom com.android.packageinstaller com.google.android.packageinstaller " \
                   "com.android.permissioncontroller com.google.android.permissioncontroller com.android.bluetooth " \
                   "com.android.nfc com.android.se com.android.location.fused com.android.externalstorage " \
                   "com.android.documentsui com.google.android.documentsui com.android.mtp com.android.inputdevices " \
                   "com.android.keychain com.android.certinstaller com.android.vpndialogs com.android.captiveportallogin " \
                   "com.android.extservices com.google.android.ext.services com.android.modulemetadata " \
                   "com.google.android.modulemetadata com.android.carrierconfig com.android.provision com.android.stk " \
                   "com.google.android.gms com.google.android.gsf com.android.vending com.google.android.webview " \
                   "com.android.webview com.vivo.upslide com.vivo.secime.service com.vivo.daemonService " \
                   "com.volte.config com.mediatek.wfo.impl com.iqoo.secure com.oplus.securepay com.oplus.phonemanager " \
                   "com.heytap.mcs com.motorola.ccc.ota com.motorola.launcherconfig com.motorola.launcher3 " \
                   "com.lge.faceglance.trustagent com.samsung.android.service.pentastic com.oplus.keyguard.clock.magazine " \
                   "com.google.android.apps.magazines com.huawei.photos com.hihonor.photos " \
                   "com.miui.freeform com.xiaomi.xmsfkeeper"
            n_core = split(core, core_arr, " ")
            for (i = 1; i <= n_core; i++) hard_core[core_arr[i]] = 1
        }
        function is_hard_protected(p, row_tier,    parts, n_parts, k, w) {
            if (p == "" || (p in hard_core)) return 1
            if (p in role_prot) return 1
            # Never touch banking/UPI/govt/everyday messaging/essential Google apps or GMS overlays
            if (p ~ /^(com\.google\.android\.apps\.(nbu\.paisa\.user|maps|docs|photos|messaging|nbu\.files)|com\.google\.android\.(gm|calendar)|com\.whatsapp|in\.org\.npci\.upiapp|com\.dot\.app\.sancharsaathi)$/) return 1
            if (p ~ /^com\.google\.android\.overlay\.gmsconfig/) return 1
            # Protect Knox, FindMy, Auth, SamsungPass, VoLTE/WiFi calling, CellBroadcast
            if (p ~ /(knox|samsungpass|authfw|cellbroadcast|emergency|volte|vowifi|wfc|xdivert|qcrilmsgtunnel|biometric|fingerprint)/) return 1
            # Caution tier allows explicitly cataloged dialer/SMS/gallery/updater/simactivate only when --tier all
            if (row_tier != "caution") {
                if (p ~ /(keyguard|lockscreen|securitycenter)/ && p !~ /^com\.glance\./) return 1
            }
            return 0
        }
        /^[[:space:]]*#/ || NF < 3 { next }
        {
            # Detect 5-col vs 4-col catalog
            if (NF >= 4 && ($2 == "safe" || $2 == "ecosystem" || $2 == "caution")) {
                row_brand = $1
                row_tier  = $2
                app_name  = $3
                patterns  = $4
                note      = (NF >= 5 ? $5 : "")
            } else {
                row_brand = "universal"
                row_tier  = $1
                app_name  = $2
                patterns  = $3
                note      = (NF >= 4 ? $4 : "")
            }

            if (brand_mode != "all" && row_brand != "universal" && row_brand != brand_mode) next

            include = 0
            if (tier_mode == "safe" && row_tier == "safe") include = 1
            else if (tier_mode == "ecosystem" && (row_tier == "safe" || row_tier == "ecosystem")) include = 1
            else if (tier_mode == "all" && (row_tier == "safe" || row_tier == "ecosystem" || row_tier == "caution")) include = 1
            if (!include) next

            n_pat = split(patterns, pat_arr, ",")
            for (p = 1; p <= n_pat; p++) {
                pat = pat_arr[p]
                gsub(/^[[:space:]]+|[[:space:]]+$/, "", pat)
                if (pat == "") continue

                is_prefix = 0
                if (substr(pat, length(pat), 1) == "*") {
                    is_prefix = 1
                    pat = substr(pat, 1, length(pat) - 1)
                }

                for (i = 1; i <= n_inst; i++) {
                    pkg = inst_arr[i]
                    if (is_hard_protected(pkg, row_tier)) continue

                    matched = 0
                    if (is_prefix) {
                        if (index(pkg, pat) == 1) matched = 1
                    } else {
                        if (pkg == pat) matched = 1
                    }

                    if (matched && !(pkg in seen)) {
                        seen[pkg] = 1
                        print row_tier "\t" app_name "\t" pkg "\t" note
                    }
                }
            }
        }
    ' <<EOF_CATALOG
$(read_catalog_lines)
EOF_CATALOG
)

match_count=$(printf '%s\n' "$MATCH_LIST" | grep -c '.' || true)

printf '\n'
divider
printf '%b\n' "${BOLD}Matched Packages (Brand: $BRAND_KEY | Tier: $TIER)${RESET}"
divider

if [ "$match_count" -eq 0 ]; then
    ok "No matching bloatware packages are currently installed for user 0."
    need_opt_rb=0
    if [ "$DRY_RUN" -eq 0 ] && { { [ "$BG_RESTRICT" -eq 1 ] && [ -n "$CPU_HOGS" ]; } || [ "$SMOOTH_UI" -eq 1 ] || [ "$FIX_NOTIFICATIONS" -eq 1 ] || [ "$CLEAN_CACHE" -eq 1 ] || [ "$TUNE_BATTERY" -eq 1 ]; }; then
        init_session_files
        need_opt_rb=1
    fi
    if [ "$BG_RESTRICT" -eq 1 ] && [ -n "$CPU_HOGS" ]; then
        for hog in $CPU_HOGS; do
            apply_bg_restrict "$hog"
        done
    fi
    run_life_optimizations
    if [ "$need_opt_rb" -eq 1 ] && [ -n "${ROLLBACK_BODY:-}" ]; then
        finalize_rollback_files
        info "Rollback scripts saved: $ROLLBACK_SH  and  $ROLLBACK_BAT"
    fi
    exit 0
fi

# Print review table
printf '%s\n' "$MATCH_LIST" | while IFS='	' read -r m_tier m_name m_pkg m_note; do
    [ -z "$m_pkg" ] && continue
    tag="$m_tier"
    if [ "$m_pkg" = "com.coloros.pictorial" ]; then
        tag="restrict"
    elif is_oem_store_pkg "$m_pkg" && { [ "$HAS_PLAY_STORE" -eq 0 ] || [ "$m_pkg" = "com.sec.android.app.samsungapps" ]; }; then
        tag="mute-store"
    fi
    case "$m_tier" in
        safe)      printf '  [%-10s] %-30s %s\n' "$tag" "$m_name" "$m_pkg" ;;
        ecosystem) printf '  [%-10s] %-30s %s\n' "$tag" "$m_name" "$m_pkg" ;;
        caution)   printf '  [CAUTION   ] %-30s %s  (%s)\n' "$m_name" "$m_pkg" "$m_note" ;;
    esac
done

caution_present=0
printf '%s\n' "$MATCH_LIST" | grep -q '^caution	' && caution_present=1

printf '\nTotal matched packages: %d\n' "$match_count"
[ -n "$CPU_HOGS" ] && warn "Busy background CPU app(s) detected: $(printf '%s' "$CPU_HOGS" | tr '\n' ' ')"

if [ "$DRY_RUN" -eq 1 ]; then
    printf '\n'
    drylog "Dry-run mode: no packages were modified."
    if [ "$BG_RESTRICT" -eq 1 ] && [ -n "$CPU_HOGS" ]; then
        for hog in $CPU_HOGS; do apply_bg_restrict "$hog"; done
    fi
    run_life_optimizations
    exit 0
fi

if [ "$AUTO_YES" -eq 0 ] && [ -t 0 ]; then
    if [ "$caution_present" -eq 1 ]; then
        printf '\n'
        warn "CAUTION packages are included! Removing Dialer, SMS, Gallery, or Package Installer"
        warn "can break core features unless replacements are installed."
        printf 'Type YES in all caps to proceed with %d packages: ' "$match_count"
        read -r confirm
        if [ "$confirm" != "YES" ]; then
            info "Cancelled by user. Nothing was changed."
            exit 0
        fi
    else
        printf '\nProceed with %d matched packages for user 0? [Y/n]: ' "$match_count"
        read -r confirm
        case "$confirm" in
            ""|y|Y|yes|YES) ;;
            *)
                info "Cancelled by user. Nothing was changed."
                exit 0
                ;;
        esac
    fi
fi

# ── Phase 5: Apply Changes (Rollback-First) ──────────────────────────────────
init_session_files

removed_count=0
disabled_count=0
muted_count=0
refused_count=0
refused_list=""

tmp_matches=$(mktemp "${TMPDIR:-/tmp}/root_cleaner_pkgs.XXXXXX")
trap 'rm -f "$tmp_matches"' EXIT INT TERM
printf '%s\n' "$MATCH_LIST" > "$tmp_matches"

printf '\n'
info "Applying changes for user 0 (rollback commands written first)..."

while IFS='	' read -r m_tier m_name m_pkg m_note; do
    [ -z "$m_pkg" ] && continue

    # Special safety case: com.coloros.pictorial -> restrict only, never uninstall
    if [ "$m_pkg" = "com.coloros.pictorial" ]; then
        cur_sw=$(adb_cmd shell cmd appops get "$m_pkg" SYSTEM_ALERT_WINDOW 2>/dev/null | tr -d '\r' || true)
        rec_sw="default"
        case "$cur_sw" in *allow*) rec_sw="allow" ;; *ignore*) rec_sw="ignore" ;; esac
        adb_cmd shell cmd appops set "$m_pkg" SYSTEM_ALERT_WINDOW ignore >/dev/null 2>&1 || true
        prepend_rollback_cmd "shell cmd appops set $m_pkg SYSTEM_ALERT_WINDOW $rec_sw"
        apply_bg_restrict "$m_pkg" || true
        muted_count=$((muted_count + 1))
        continue
    fi

    # Special safety case: OEM store when Play Store is absent OR Galaxy Store
    if is_oem_store_pkg "$m_pkg" && { [ "$HAS_PLAY_STORE" -eq 0 ] || [ "$m_pkg" = "com.sec.android.app.samsungapps" ]; }; then
        if [ "$MUTE_STORES" -eq 1 ]; then
            mute_app_store "$m_pkg"
            muted_count=$((muted_count + 1))
        else
            warn "Kept required store untouched: $m_pkg"
        fi
        continue
    fi

    is_sys=0
    printf '%s\n' "$INSTALLED_SYS" | grep -Fxq "$m_pkg" && is_sys=1
    is_already_off=0
    printf '%s\n' "$DISABLED_BEFORE" | grep -Fxq "$m_pkg" && is_already_off=1

    # SDK 21-22: hide system apps instead of uninstalling
    if [ "$SDK_INT" -le 22 ] && [ "$is_sys" -eq 1 ]; then
        prepend_rollback_cmd "shell pm unhide --user 0 $m_pkg"
        res=$(adb_cmd shell pm hide --user 0 "$m_pkg" 2>&1 | tr -d '\r' || true)
        case "$res" in
            *true*)
                ok "Hidden (Android 5): $m_pkg"
                log_csv "$m_pkg" "$m_tier" "hide" "Success"
                disabled_count=$((disabled_count + 1))
                ;;
            *)
                warn "Refused hide ($m_pkg): $res"
                log_csv "$m_pkg" "$m_tier" "hide" "$res"
                refused_count=$((refused_count + 1))
                ;;
        esac
        continue
    fi

    # SDK 23-25: disable preinstalled system apps (install-existing often absent)
    if [ "$SDK_INT" -ge 23 ] && [ "$SDK_INT" -le 25 ] && [ "$is_sys" -eq 1 ]; then
        if [ "$is_already_off" -eq 1 ]; then
            info "Already disabled: $m_pkg"
            continue
        fi
        prepend_rollback_cmd "shell pm enable --user 0 $m_pkg"
        res=$(adb_cmd shell pm disable-user --user 0 "$m_pkg" 2>&1 | tr -d '\r' || true)
        case "$res" in
            *disabled-user*)
                ok "Disabled (Android 6-7): $m_pkg"
                log_csv "$m_pkg" "$m_tier" "disable" "Success"
                disabled_count=$((disabled_count + 1))
                ;;
            *)
                warn "Refused disable ($m_pkg): $res"
                log_csv "$m_pkg" "$m_tier" "disable" "$res"
                refused_count=$((refused_count + 1))
                ;;
        esac
        continue
    fi

    # SDK 26+ (or downloaded-type apps): write install-existing rollback first, then uninstall
    prepend_rollback_cmd "shell cmd package install-existing --user 0 $m_pkg"
    res=$(adb_cmd shell pm uninstall --user 0 "$m_pkg" 2>&1 | tr -d '\r' || true)
    case "$res" in
        *Success*)
            ok "Uninstalled: $m_pkg"
            printf '%s\n' "$m_pkg" >> "$MANIFEST_FILE"
            log_csv "$m_pkg" "$m_tier" "uninstall" "Success"
            removed_count=$((removed_count + 1))
            ;;
        *)
            # If an OEM store refused uninstall, automatically mute its notifications!
            if is_oem_store_pkg "$m_pkg" && [ "$MUTE_STORES" -eq 1 ]; then
                warn "Store uninstall refused ($m_pkg); muting notifications & background wakeups instead..."
                mute_app_store "$m_pkg"
                muted_count=$((muted_count + 1))
            else
                warn "Skipped/Refused ($m_pkg): ${res:-unknown error}"
                log_csv "$m_pkg" "$m_tier" "uninstall" "${res:-error}"
                refused_count=$((refused_count + 1))
                [ "$is_already_off" -eq 0 ] && refused_list="$refused_list $m_pkg"
            fi
            ;;
    esac
done < "$tmp_matches"

# Handle refused packages via fallback ladder (disable -> bg-restrict)
if [ -n "$refused_list" ]; then
    fb_action="$FALLBACK_MODE"
    if [ "$fb_action" = "ask" ]; then
        if [ "$AUTO_YES" -eq 1 ] || [ ! -t 0 ]; then
            fb_action="disable"
        else
            printf '\n'
            warn "The phone refused to uninstall some protected system packages."
            printf 'Disable them instead (stops RAM/ads/wakeups; fallback to bg-restrict if needed)? [Y/n]: '
            read -r fb_ans
            case "$fb_ans" in
                ""|y|Y|yes|YES) fb_action="disable" ;;
                *) fb_action="skip" ;;
            esac
        fi
    fi

    if [ "$fb_action" = "disable" ]; then
        info "Applying disable fallback to refused packages..."
        for rpkg in $refused_list; do
            prepend_rollback_cmd "shell pm enable --user 0 $rpkg"
            dres=$(adb_cmd shell pm disable-user --user 0 "$rpkg" 2>&1 | tr -d '\r' || true)
            case "$dres" in
                *disabled-user*)
                    ok "Disabled instead: $rpkg"
                    log_csv "$rpkg" "fallback" "disable" "Success"
                    disabled_count=$((disabled_count + 1))
                    ;;
                *)
                    warn "Disable refused ($rpkg); applying background restriction fallback..."
                    apply_bg_restrict "$rpkg" || true
                    ;;
            esac
        done
    elif [ "$fb_action" = "bg-restrict" ]; then
        for rpkg in $refused_list; do
            apply_bg_restrict "$rpkg" || true
        done
    fi
fi

# Optional Group C: restrict background CPU hogs detected in Phase 2
if [ "$BG_RESTRICT" -eq 1 ] && [ -n "$CPU_HOGS" ]; then
    printf '\n'
    info "Restricting background CPU/battery hogs..."
    for hog in $CPU_HOGS; do
        apply_bg_restrict "$hog" || true
    done
fi

printf '\n'
divider
ok "Debloat summary: $removed_count uninstalled | $disabled_count disabled/hidden | $muted_count muted | $refused_count refused"

# ── Optimization (Cache, Notifications, Battery Scan, ART/Dex, Smooth-UI) ─────
run_life_optimizations

finalize_rollback_files
info "Rollback scripts saved: $ROLLBACK_SH  and  $ROLLBACK_BAT"
info "Restore manifest saved: $MANIFEST_FILE"

# ── Phase 7: After Measurements & Report ─────────────────────────────────────
INSTALLED_AFTER=$(adb_cmd shell pm list packages --user 0 2>/dev/null | tr -d '\r' | sed -n 's/^package://p' || true)
pkg_after_cnt=$(printf '%s\n' "$INSTALLED_AFTER" | grep -c '.' || true)
df_after_pair=$(measure_data_df)
DF_USED_AFTER=$(printf '%s' "$df_after_pair" | cut -f1)
DF_FREE_AFTER=$(printf '%s' "$df_after_pair" | cut -f2)
mem_after_trio=$(measure_meminfo)
MEM_TOTAL_AFTER=$(printf '%s' "$mem_after_trio" | cut -f1)
MEM_USED_AFTER=$(printf '%s' "$mem_after_trio" | cut -f2)
MEM_FREE_AFTER=$(printf '%s' "$mem_after_trio" | cut -f3)
UPTIME_AFTER=$(measure_uptime_sec)

cat > "$REPORT_MD" <<EOF
# root-cleaner Session Report

- **Device:** ${DEV_MFG:-Android} ${DEV_MODEL:-Device}
- **OS / Skin:** Android ${DEV_ANDROID:-?} (SDK $SDK_INT) / ${SKIN_LABEL}
- **Profile / Tier:** ${BRAND_KEY} / ${TIER}
- **Date:** $(date)

## Measured Before vs. After

| Measure | Before | After |
| --- | --- | --- |
| Installed packages (user 0) | $pkg_total | ${pkg_after_cnt:-not measured} |
| Storage used on /data | $DF_USED_BEFORE | $DF_USED_AFTER |
| Storage free on /data | $DF_FREE_BEFORE | $DF_FREE_AFTER |
| Total RAM | $MEM_TOTAL_BEFORE | $MEM_TOTAL_AFTER |
| Used RAM | $MEM_USED_BEFORE | $MEM_USED_AFTER |
| Free RAM | $MEM_FREE_BEFORE | $MEM_FREE_AFTER |
| Uptime (seconds) | $UPTIME_BEFORE | $UPTIME_AFTER |

## Actions Applied

- **Uninstalled (user 0):** $removed_count
- **Disabled / Hidden:** $disabled_count
- **Muted (stores / lock-screen hook):** $muted_count
- **Refused by phone:** $refused_count
- **Dex Optimization Mode:** $DEX_MODE (Smooth-UI: $SMOOTH_UI)
- **Notification Fix / Cache Trim / Battery Tune:** ${FIX_NOTIFICATIONS} / ${CLEAN_CACHE} / ${TUNE_BATTERY}

## Manual Ad & Animation Switches (Optional)

- **Xiaomi / Redmi / POCO:** Open *Security -> Settings -> Receive recommendations* (OFF), and in *Themes / Music / File Manager -> Settings* turn off recommendations. Turn off *Lock screen -> Glance*.
- **Samsung:** Search Settings for *Customization Service* (OFF), *Lock screen -> Wallpaper services* (None).
- **OPPO / realme / OnePlus:** Long-press Home screen -> turn off *App suggestions*; in *App Market -> Settings* turn off *Security test for apps not from App Market* and *Hot apps & hot games*.
- **vivo / iQOO:** In *i Manager -> Settings* turn off installation security scan / recommendations; in *V-Appstore -> Manage -> Settings* turn off home-screen *Apps* / *Games* creation.
- **Final Safety Step:** When finished testing calls, SMS, camera, and banking apps, turn OFF **Settings -> Developer options** so banking/UPI apps open normally.

## Undo Everything Anytime

- **macOS / Linux:** \`sh "$ROLLBACK_SH"\`
- **Windows:** \`"$ROLLBACK_BAT"\`
- **Or manifest:** \`sh debloat.sh --restore "$MANIFEST_FILE"\`
EOF

printf '\n'
divider
ok "Report saved: $REPORT_MD"
ok "All done! Reboot once (adb reboot), test calls/SMS/camera, then turn off Developer options."
divider
