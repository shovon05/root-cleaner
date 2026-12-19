<#
.SYNOPSIS
    root-cleaner Universal Android ADB Debloater & Optimizer for Windows.

.DESCRIPTION
    Beginner-friendly, NO-ROOT PowerShell script for Windows PCs (PowerShell 5.1+ / 7+).
    Works on Xiaomi/Redmi/POCO, Samsung, OPPO/realme/OnePlus, vivo/iQOO, Motorola,
    Huawei/Honor, Tecno/Infinix/itel, Lenovo, Nothing, and stock Android (SDK 21-37+).

    Features:
      - Auto-detects brand, skin, Android SDK, and active protected roles
      - Writes rollback.bat + rollback.sh (UTF-8 no BOM) BEFORE making changes
      - Smart fallbacks when OEM/Android 17 refuses uninstall (disable / bg-restrict)
      - Mutes preinstalled app stores cleanly without breaking payments/updates
      - Preserves smooth animations & battery via ART dexopt + -SmoothUi
      - Measures before/after app counts, storage, RAM, and saves report.md

.EXAMPLE
    .\debloat.ps1
    .\debloat.ps1 -DryRun -Tier safe
    .\debloat.ps1 -Tier safe -SmoothUi -BgRestrict -Yes
    .\debloat.ps1 -DexOnly -DexMode speed -SmoothUi
    .\debloat.ps1 -Restore "$env:USERPROFILE\.root-cleaner\debloat-backup-latest.txt"
#>

[CmdletBinding()]
param(
    [ValidateSet("safe", "ecosystem", "all", "")]
    [string]$Tier = "",

    [ValidateSet("auto", "all", "universal", "xiaomi", "samsung", "oppo", "vivo", "motorola", "huawei", "transsion", "lenovo")]
    [string]$Brand = "auto",

    [ValidateSet("ask", "disable", "bg-restrict", "skip")]
    [string]$Fallback = "ask",

    [switch]$NoMuteStores,
    [switch]$BgRestrict,
    [switch]$SmoothUi,
    [switch]$FixNotifications,
    [switch]$CleanCache,
    [switch]$TuneBattery,
    [switch]$AutoTune,
    [string]$NotifyPkg = "",

    [ValidateSet("speed-profile", "speed", "bg-dexopt", "none")]
    [string]$DexMode = "speed-profile",

    [switch]$DexOnly,
    [switch]$NoDexopt,
    [switch]$DryRun,
    [string]$Restore = "",
    [switch]$RestoreLatest,
    [string]$Serial = "",
    [string]$Catalog = "",
    [string]$ReportDir = "",
    [switch]$Yes,
    [switch]$Help
)

$ErrorActionPreference = "Continue"

if ($NoDexopt) {
    $DexMode = "none"
}
if ($AutoTune) {
    $SmoothUi = $true
    $FixNotifications = $true
    $CleanCache = $true
    $TuneBattery = $true
}
$MuteStores = -not $NoMuteStores

if ($Help) {
    Write-Host @"
Usage: .\debloat.ps1 [options]  (or double-click debloat-windows.bat)

root-cleaner Universal Android ADB Debloater & Optimizer (No Root Needed)

Options:
  -Tier <mode>       Debloat tier: safe | ecosystem | all
  -Brand <name>      auto (default) | all | universal | xiaomi | samsung | oppo |
                     vivo | motorola | huawei | transsion | lenovo
  -Fallback <mode>   When phone refuses uninstall: ask | disable | bg-restrict | skip
  -NoMuteStores      Do not mute notifications on protected/refused OEM app stores
  -BgRestrict        Restrict background wakeups on detected CPU hogs
  -SmoothUi          Speed-compile SystemUI & active launcher for fluid transitions
  -FixNotifications  Whitelist & allow Autostart for installed chat/call/email apps
  -NotifyPkg <pkgs>  Comma-separated extra package(s) to include in -FixNotifications
  -CleanCache        Trim rebuildable app caches safely (pm trim-caches 999G)
  -TuneBattery       Disable always-on background Wi-Fi/Cast scans (manual stays working)
  -AutoTune          Recommended preset: -SmoothUi -FixNotifications -CleanCache -TuneBattery
  -DexOnly           Skip debloating and only run ART/Dex optimization
  -DexMode <mode>    speed-profile (default) | speed | bg-dexopt | none
  -NoDexopt          Skip ART/Dex optimization
  -DryRun            Preview matched apps without changing anything
  -Restore <target>  Restore from rollback.bat / backup file / package name
  -RestoreLatest     Restore from the latest backup manifest
  -Serial <id>       Target a specific ADB device serial
  -Catalog <file>    Use a custom TSV bloatware catalog file
  -ReportDir <dir>   Folder for rollback.bat, rollback.sh, report.md, removal_log.csv
  -Yes               Skip confirmation prompts
  -Help              Show this help message
"@
    exit 0
}

$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$BackupDir = if ($ReportDir) { $ReportDir } elseif ($env:DEBLOAT_LOG_DIR) { $env:DEBLOAT_LOG_DIR } else { Join-Path $env:USERPROFILE ".root-cleaner" }
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Write-Info([string]$Msg)   { Write-Host "[INFO]  $Msg" -ForegroundColor Cyan }
function Write-Ok([string]$Msg)     { Write-Host "[DONE]  $Msg" -ForegroundColor Green }
function Write-Dry([string]$Msg)    { Write-Host "[DRY]   $Msg" -ForegroundColor Cyan }
function Write-Warn([string]$Msg)   { Write-Host "[WARN]  $Msg" -ForegroundColor Yellow }
function Write-Err([string]$Msg)    { Write-Host "[ERR]   $Msg" -ForegroundColor Red }
function Write-Divider { Write-Host "----------------------------------------------------------" -ForegroundColor White }

function Write-Utf8NoBom([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path, $Text, $Utf8NoBom)
}

function Find-Adb {
    $cmd = Get-Command adb -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }

    $candidates = @(
        "C:\platform-tools\adb.exe",
        (Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools\adb.exe"),
        (Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links\adb.exe"),
        (Join-Path $env:USERPROFILE "Downloads\platform-tools\adb.exe"),
        (Join-Path $env:USERPROFILE "Desktop\platform-tools\adb.exe"),
        (Join-Path $env:USERPROFILE "scoop\shims\adb.exe"),
        "C:\ProgramData\chocolatey\bin\adb.exe",
        "C:\Program Files (x86)\Android\android-sdk\platform-tools\adb.exe"
    )
    foreach ($c in $candidates) {
        if ($c -and (Test-Path $c)) { return $c }
    }
    return $null
}

function Invoke-Adb {
    param([string[]]$AdbArgs)
    if ($Serial) {
        & $script:AdbBin -s $Serial @AdbArgs 2>&1
    } else {
        & $script:AdbBin @AdbArgs 2>&1
    }
}

function Get-AdbProp([string]$PropName) {
    $out = (Invoke-Adb @("shell", "getprop", $PropName) | Out-String)
    return ($out -replace "`r", "").Trim()
}

function Show-PhoneSetupGuide {
    Write-Host ""
    Write-Host "How to enable USB Debugging (any Android phone):" -ForegroundColor White
    Write-Host "  1. Open Settings -> About phone"
    Write-Host "  2. Tap 'Build number' 7 times (Samsung: Software information -> Build number;"
    Write-Host "     Xiaomi: OS version / MIUI version) until you see 'You are now a developer!'"
    Write-Host "  3. Open Developer options (System -> Developer options, or Additional settings -> Developer options)"
    Write-Host "  4. Turn ON 'USB debugging'"
    Write-Host "  5. (Xiaomi/Redmi/POCO only) Also turn ON 'USB debugging (Security settings)'"
    Write-Host "  6. Plug in a data USB cable (choose 'File transfer' if asked)"
    Write-Host "  7. Tick 'Always allow from this computer' and tap 'Allow'"
    Write-Host ""
}

function Connect-AdbDevice {
    & $script:AdbBin start-server | Out-Null

    while ($true) {
        $lines = & $script:AdbBin devices 2>$null
        $devices = @()
        foreach ($line in $lines) {
            $clean = ($line -replace "`r", "").Trim()
            if (-not $clean -or $clean.StartsWith("List of devices")) { continue }
            $parts = $clean -split "\s+"
            if ($parts.Count -ge 2) {
                $devices += [PSCustomObject]@{ Serial = $parts[0]; State = $parts[1] }
            }
        }

        if ($Serial) {
            $match = $devices | Where-Object { $_.Serial -eq $Serial } | Select-Object -First 1
            if ($match -and $match.State -eq "device") { return }
            elseif ($match -and $match.State -eq "unauthorized") {
                Write-Warn "Device '$Serial' is connected (state: UNAUTHORIZED)."
                Write-Host "Unlock your phone, tick 'Always allow from this computer', and tap Allow."
            } elseif ($match) {
                Write-Warn "Device '$Serial' is in state: $($match.State)"
            } else {
                Write-Warn "Device '$Serial' was not found."
            }
        } else {
            $ready = @($devices | Where-Object { $_.State -eq "device" })
            $unauth = @($devices | Where-Object { $_.State -eq "unauthorized" })

            if ($ready.Count -eq 1) {
                $script:Serial = $ready[0].Serial
                return
            } elseif ($ready.Count -gt 1) {
                if ($Yes) {
                    Write-Err "Multiple ADB devices detected. Re-run with -Serial <ID>."
                    $ready | ForEach-Object { Write-Host "  $($_.Serial)" }
                    exit 1
                }
                Write-Info "Multiple connected devices found:"
                for ($i = 0; $i -lt $ready.Count; $i++) {
                    Write-Host "  [$($i + 1)] $($ready[$i].Serial)"
                }
                $pick = Read-Host "Select device number [1]"
                if (-not $pick) { $pick = "1" }
                $idx = [int]$pick - 1
                if ($idx -ge 0 -and $idx -lt $ready.Count) {
                    $script:Serial = $ready[$idx].Serial
                    return
                }
                Write-Err "Invalid selection."
                exit 1
            } elseif ($unauth.Count -gt 0) {
                Write-Warn "Phone detected (state: UNAUTHORIZED), waiting for ADB permission!"
                Write-Host "Unlock your phone -> tick 'Always allow from this computer' -> tap Allow."
            } else {
                Write-Warn "No Android device detected over ADB."
                Show-PhoneSetupGuide
            }
        }

        if ($Yes) {
            Write-Err "No authorized ADB device available. Enable USB debugging, accept the prompt, and try again."
            exit 1
        }

        $ans = Read-Host "Press Enter to re-check connection (or type q + Enter to quit)"
        if ($ans -eq "q" -or $ans -eq "Q") { exit 1 }
    }
}

function Get-EmbeddedCatalog {
    return @'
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
'@ -split "`r?`n"
}

function Get-CatalogRows {
    if ($Catalog) {
        if (-not (Test-Path $Catalog)) { Write-Err "Catalog file not found: $Catalog"; exit 1 }
        $rawLines = Get-Content -Path $Catalog -Encoding UTF8
    } else {
        $univ = Join-Path $ScriptDir "bloatware-universal.tsv"
        $xiao = Join-Path $ScriptDir "bloatware-xiaomi-global.tsv"
        if (Test-Path $univ) { $rawLines = Get-Content -Path $univ -Encoding UTF8 }
        elseif (Test-Path $xiao) { $rawLines = Get-Content -Path $xiao -Encoding UTF8 }
        else { $rawLines = Get-EmbeddedCatalog }
    }

    $rows = @()
    foreach ($line in $rawLines) {
        $t = $line.Trim()
        if (-not $t -or $t.StartsWith("#")) { continue }
        $cols = $line -split "`t"
        if ($cols.Count -lt 3) { continue }
        if ($cols.Count -ge 4 -and ($cols[1] -in @("safe", "ecosystem", "caution"))) {
            $rows += [PSCustomObject]@{
                Brand = $cols[0].Trim(); Tier = $cols[1].Trim(); AppName = $cols[2].Trim()
                Patterns = $cols[3].Trim(); Note = if ($cols.Count -ge 5) { $cols[4].Trim() } else { "" }
            }
        } else {
            $rows += [PSCustomObject]@{
                Brand = "universal"; Tier = $cols[0].Trim(); AppName = $cols[1].Trim()
                Patterns = $cols[2].Trim(); Note = if ($cols.Count -ge 4) { $cols[3].Trim() } else { "" }
            }
        }
    }
    return $rows
}

function Resolve-BrandKey([string]$Mfg, [string]$BrandStr) {
    $both = "$Mfg $BrandStr".ToLowerInvariant()
    if ($both -match "xiaomi|redmi|poco") { return "xiaomi" }
    if ($both -match "samsung") { return "samsung" }
    if ($both -match "oppo|realme|oneplus") { return "oppo" }
    if ($both -match "vivo|iqoo") { return "vivo" }
    if ($both -match "motorola") { return "motorola" }
    if ($both -match "huawei|honor") { return "huawei" }
    if ($both -match "tecno|infinix|itel|transsion") { return "transsion" }
    if ($both -match "lenovo|nothing|cmf") { return "lenovo" }
    return "universal"
}

function Get-SkinLabel {
    $hyper = Get-AdbProp "ro.mi.os.version.name"
    $miui  = Get-AdbProp "ro.miui.ui.version.name"
    $oneui = Get-AdbProp "ro.build.version.oneui"
    $relme = Get-AdbProp "ro.build.version.realmeui"
    $oxy   = Get-AdbProp "ro.oxygen.version"
    $oplus = Get-AdbProp "ro.build.version.oplusrom.display"
    $oppo  = Get-AdbProp "ro.build.version.opporom"
    $vname = Get-AdbProp "ro.vivo.os.name"
    $vver  = Get-AdbProp "ro.vivo.os.version"
    $magic = Get-AdbProp "ro.build.version.magic"
    $emui  = Get-AdbProp "ro.build.version.emui"

    if ($hyper) { return "HyperOS $hyper" }
    if ($miui)  { return "MIUI $miui" }
    if ($oneui) { return "One UI ($oneui)" }
    if ($relme) { return "realme UI $relme" }
    if ($oxy)   { return "OxygenOS $oxy" }
    if ($oplus) { return "ColorOS $oplus" }
    if ($oppo)  { return "ColorOS $oppo" }
    if ($vname -or $vver) { return "$vname $vver".Trim() }
    if ($magic) { return "MagicOS $magic" }
    if ($emui)  { return "EMUI $emui" }
    return "Android"
}

function Test-OemStore([string]$Pkg) {
    return $Pkg -in @(
        "com.xiaomi.mipicks", "com.xiaomi.market", "com.mi.global.shop",
        "com.sec.android.app.samsungapps", "com.heytap.market", "com.oppo.market",
        "com.nearme.gamecenter", "com.bbk.appstore", "com.vivo.appstore",
        "com.huawei.appmarket", "com.hihonor.appmarket", "com.transsnet.store",
        "net.bat.store", "com.lenovo.leos.appstore", "com.indus.appstore"
    )
}

$script:RollbackLines = New-Object System.Collections.Generic.List[string]
$script:CsvRows = New-Object System.Collections.Generic.List[string]
$script:CsvRows.Add("time,package,tier,action,result")

function Add-RollbackHead([string]$CmdLine) {
    $script:RollbackLines.Insert(0, $CmdLine)
}

function Add-CsvEntry([string]$Pkg, [string]$RowTier, [string]$Action, [string]$Result) {
    $t = Get-Date -Format "HH:mm:ss"
    $clean = ($Result -replace "`r|`n|,", "; ").Trim()
    $script:CsvRows.Add("$t,$Pkg,$RowTier,$Action,$clean")
}

function Save-RollbackAndLogs([string]$ManifestPath, [string]$LatestPath, [string]$RollbackBat, [string]$RollbackSh, [string]$CsvPath) {
    $serialArg = if ($Serial) { "-s $Serial " } else { "" }

    $batList = New-Object System.Collections.Generic.List[string]
    $batList.Add("@echo off")
    $batList.Add("REM root-cleaner rollback script for Windows (newest changes undone first)")
    $batList.Add("set ADB=adb")
    $batList.Add('if exist "C:\platform-tools\adb.exe" set ADB="C:\platform-tools\adb.exe"')
    $batList.Add('if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" set ADB="%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"')
    $batList.Add('if exist "%LOCALAPPDATA%\Microsoft\WinGet\Links\adb.exe" set ADB="%LOCALAPPDATA%\Microsoft\WinGet\Links\adb.exe"')
    foreach ($l in $script:RollbackLines) {
        $batList.Add("%ADB% ${serialArg}$l")
    }
    Write-Utf8NoBom $RollbackBat ($batList -join "`r`n")

    $shList = New-Object System.Collections.Generic.List[string]
    $shList.Add("#!/bin/sh")
    $shList.Add("# root-cleaner rollback script (newest changes undone first)")
    $shList.Add('ADB="adb"')
    $shList.Add("SERIAL_ARG=`"$($serialArg.Trim())`"")
    foreach ($l in $script:RollbackLines) {
        $shList.Add('$ADB $SERIAL_ARG ' + $l)
    }
    Write-Utf8NoBom $RollbackSh (($shList -join "`n") + "`n")
    Write-Utf8NoBom $CsvPath (($script:CsvRows -join "`n") + "`n")
    Copy-Item -Path $ManifestPath -Destination $LatestPath -Force -ErrorAction SilentlyContinue
}

function Invoke-MuteStore([string]$Pkg, [int]$SdkInt) {
    if ($DryRun) {
        Write-Dry "Would mute store notifications & background wakeups: $Pkg"
        return
    }
    if ($SdkInt -ge 33) {
        $dump = (Invoke-Adb @("shell", "dumpsys", "package", $Pkg) | Out-String)
        if ($dump -match "android\.permission\.POST_NOTIFICATIONS:\s*granted=true") {
            Add-RollbackHead "shell pm grant $Pkg android.permission.POST_NOTIFICATIONS"
            Add-RollbackHead "shell pm clear-permission-flags $Pkg android.permission.POST_NOTIFICATIONS user-set user-fixed"
        }
        Invoke-Adb @("shell", "pm", "revoke", $Pkg, "android.permission.POST_NOTIFICATIONS") | Out-Null
        Invoke-Adb @("shell", "pm", "set-permission-flags", $Pkg, "android.permission.POST_NOTIFICATIONS", "user-set", "user-fixed") | Out-Null
    }
    $blocked = $false
    if ($SdkInt -ge 24) {
        foreach ($op in @("POST_NOTIFICATION", "RUN_ANY_IN_BACKGROUND", "RUN_IN_BACKGROUND")) {
            if ($op -eq "POST_NOTIFICATION" -and $SdkInt -lt 33) { continue }
            if ($op -eq "RUN_ANY_IN_BACKGROUND" -and $SdkInt -lt 28) { continue }
            $cur = (Invoke-Adb @("shell", "cmd", "appops", "get", $Pkg, $op) | Out-String)
            $rec = if ($cur -match "allow") { "allow" } elseif ($cur -match "ignore") { "ignore" } elseif ($cur -match "deny") { "deny" } else { "default" }
            $res = (Invoke-Adb @("shell", "cmd", "appops", "set", $Pkg, $op, "ignore") | Out-String)
            if ($res -match "MANAGE_APP_OPS_MODES|SecurityException") {
                $blocked = $true
                break
            }
            Add-RollbackHead "shell cmd appops set $Pkg $op $rec"
        }
    }
    if ($blocked) {
        Write-Warn "Muted $Pkg via pm revoke (appops blocked by ColorOS)"
        Add-CsvEntry $Pkg "store" "mute" "pm-revoke-only (ColorOS appops blocked)"
    } else {
        Write-Ok "Muted store notifications & background wakeups: $Pkg"
        Add-CsvEntry $Pkg "store" "mute" "Success"
    }
}

function Invoke-BgRestrict([string]$Pkg, [int]$SdkInt) {
    if ($DryRun) { Write-Dry "Would restrict background wakeups: $Pkg"; return }
    if ($SdkInt -lt 24) { Write-Warn "Background appops not supported on SDK $SdkInt ($Pkg)"; return }
    if ($SdkInt -ge 28) {
        $cur = (Invoke-Adb @("shell", "cmd", "appops", "get", $Pkg, "RUN_ANY_IN_BACKGROUND") | Out-String)
        $rec = if ($cur -match "allow") { "allow" } elseif ($cur -match "ignore") { "ignore" } else { "default" }
        $r1 = (Invoke-Adb @("shell", "cmd", "appops", "set", $Pkg, "RUN_ANY_IN_BACKGROUND", "ignore") | Out-String)
        if ($r1 -notmatch "SecurityException") { Add-RollbackHead "shell cmd appops set $Pkg RUN_ANY_IN_BACKGROUND $rec" }
    }
    $cur2 = (Invoke-Adb @("shell", "cmd", "appops", "get", $Pkg, "RUN_IN_BACKGROUND") | Out-String)
    $rec2 = if ($cur2 -match "allow") { "allow" } elseif ($cur2 -match "ignore") { "ignore" } else { "default" }
    $r2 = (Invoke-Adb @("shell", "cmd", "appops", "set", $Pkg, "RUN_IN_BACKGROUND", "ignore") | Out-String)
    if ($r2 -notmatch "SecurityException") { Add-RollbackHead "shell cmd appops set $Pkg RUN_IN_BACKGROUND $rec2" }

    if ($SdkInt -ge 30) {
        $oldB = ((Invoke-Adb @("shell", "am", "get-standby-bucket", $Pkg) | Out-String) -replace "[^\d]", "")
        $bMap = @{ "10" = "active"; "20" = "working_set"; "30" = "frequent"; "40" = "rare" }
        Invoke-Adb @("shell", "am", "set-standby-bucket", $Pkg, "restricted") | Out-Null
        if ($oldB -and $bMap.ContainsKey($oldB)) {
            Add-RollbackHead "shell am set-standby-bucket $Pkg $($bMap[$oldB])"
        } elseif ($oldB -ne "45") {
            Add-RollbackHead "shell am set-standby-bucket $Pkg active"
        }
    }
    Write-Ok "Background restricted: $Pkg"
    Add-CsvEntry $Pkg "bg-restrict" "restrict" "Success"
}

function Invoke-RestorePackages([string]$Target) {
    if (-not $Target) {
        $latest = Join-Path $BackupDir "debloat-backup-latest.txt"
        $rb = Join-Path $BackupDir "rollback.bat"
        $hasPkgs = $false
        if (Test-Path $latest) {
            $nonComments = Get-Content $latest | Where-Object { $_ -and -not $_.Trim().StartsWith("#") }
            if ($nonComments.Count -gt 0) { $hasPkgs = $true }
        }
        if ($hasPkgs) { $Target = $latest }
        elseif (Test-Path $rb) { $Target = $rb }
        elseif (Test-Path $latest) { $Target = $latest }
        else { Write-Err "No backup manifest found. Pass -Restore <file_or_package>."; exit 1 }
        Write-Info "Using latest backup: $Target"
    }

    if ((Test-Path $Target) -and ((Get-Content $Target -Raw) -match "install-existing|pm enable|pm unhide|appops set|deviceidle whitelist|set-standby-bucket|settings put|settings delete|compile --reset")) {
        $lines = Get-Content -Path $Target | ForEach-Object { ($_ -replace "`r", "").Trim() }
        $count = 0
        foreach ($l in $lines) {
            if (-not $l -or $l.StartsWith("#") -or $l.StartsWith("@echo") -or $l.StartsWith("REM") -or $l.StartsWith("set ") -or $l.StartsWith("if exist") -or $l.StartsWith("ADB=") -or $l.StartsWith("SERIAL_ARG=")) { continue }
            if ($l -match "(shell\s+.+)$") {
                $cmdArgs = $Matches[1] -split "\s+"
                if ($DryRun) { Write-Dry "Would run: adb $($Matches[1])" }
                else {
                    $out = (Invoke-Adb $cmdArgs | Out-String).Trim()
                    Write-Ok "Executed: $($Matches[1]) ($out)"
                }
                $count++
            }
        }
        Write-Divider
        Write-Host "Restore finished: $count step(s) executed."
        return
    }

    $pkgs = if (Test-Path $Target) {
        Get-Content -Path $Target | ForEach-Object { ($_ -replace "`r", "").Trim() } | Where-Object { $_ -and -not $_.StartsWith("#") }
    } else {
        @($Target.Trim())
    }

    $restored = 0; $failed = 0
    foreach ($pkg in $pkgs) {
        if ($DryRun) { Write-Dry "Would restore: $pkg"; $restored++; continue }
        $out = (Invoke-Adb @("shell", "cmd", "package", "install-existing", "--user", "0", $pkg) | Out-String)
        if ($out -match "installed for user|Success") { Write-Ok "Restored: $pkg"; $restored++ }
        else {
            $out2 = (Invoke-Adb @("shell", "pm", "enable", "--user", "0", $pkg) | Out-String)
            if ($out2 -match "enabled") { Write-Ok "Re-enabled: $pkg"; $restored++ }
            else {
                $out3 = (Invoke-Adb @("shell", "pm", "unhide", "--user", "0", $pkg) | Out-String)
                if ($out3 -match "false") { Write-Ok "Unhid: $pkg"; $restored++ }
                else { Write-Warn "Could not restore $pkg ($($out.Trim()))"; $failed++ }
            }
        }
    }
    Write-Divider
    Write-Host "Restore finished: $restored succeeded, $failed failed."
}

function Invoke-DexOptimization([string]$Mode, [int]$SdkInt, [string]$HomeLauncherPkg) {
    if ($SdkInt -lt 24) {
        Write-Info "ART/Dex command optimization requires Android 7+ (SDK 24+); skipping on SDK $SdkInt."
        return
    }
    if ($Mode -ne "none") {
        Write-Host ""
        Write-Divider
        Write-Host "Running ART / Dex Bytecode Optimization ($Mode)" -ForegroundColor White
        Write-Divider

        if ($DryRun) {
            switch ($Mode) {
                "speed-profile" { Write-Dry "Would run: adb -s $Serial shell cmd package compile -m speed-profile -a" }
                "speed"         { Write-Dry "Would run: adb -s $Serial shell cmd package compile -m speed -a" }
                "bg-dexopt"     { Write-Dry "Would run: adb -s $Serial shell cmd package bg-dexopt-job" }
            }
        } else {
            Write-Info "Optimizing installed apps on device (keep USB connected)..."
            $dexArgs = switch ($Mode) {
                "speed-profile" { @("shell", "cmd", "package", "compile", "-m", "speed-profile", "-a") }
                "speed"         { @("shell", "cmd", "package", "compile", "-m", "speed", "-a") }
                "bg-dexopt"     { @("shell", "cmd", "package", "bg-dexopt-job") }
            }
            $dexOut = (Invoke-Adb $dexArgs | Out-String).Trim()
            if ($LASTEXITCODE -eq 0 -and $dexOut -ne "Failure" -and $dexOut -ne "Job cancelled") {
                Write-Ok "Dex optimization ($Mode) completed: $(if ($dexOut) { $dexOut } else { 'Success' })"
            } else {
                Write-Warn "Primary dexopt returned: $dexOut"
                if ($Mode -eq "bg-dexopt") {
                    Write-Info "Falling back to profile-guided compilation (speed-profile)..."
                    $fbOut = (Invoke-Adb @("shell", "cmd", "package", "compile", "-m", "speed-profile", "-a") | Out-String).Trim()
                    if ($LASTEXITCODE -eq 0) { Write-Ok "Fallback dexopt completed: $fbOut" }
                }
            }
        }
    }

    if ($SmoothUi) {
        Write-Host ""
        Write-Info "Applying -SmoothUi (speed-compiling SystemUI & active launcher for fluid transitions)..."
        $targets = @("com.android.systemui")
        if ($HomeLauncherPkg) { $targets += $HomeLauncherPkg }
        foreach ($spkg in $targets) {
            if ($DryRun) { Write-Dry "Would speed-compile UI component: $spkg" }
            else {
                $sout = (Invoke-Adb @("shell", "cmd", "package", "compile", "-m", "speed", "-f", $spkg) | Out-String).Trim()
                if (-not $sout -or $sout -match "Success") {
                    Write-Ok "Smooth-UI compiled: $spkg"
                    Add-RollbackHead "shell cmd package compile --reset $spkg"
                } else {
                    Write-Warn "Smooth-UI skipped ($spkg): $sout"
                }
            }
        }
    }
}

$script:KnownNotifyPkgs = @(
    "com.whatsapp", "com.whatsapp.w4b",
    "org.telegram.messenger", "org.telegram.messenger.web", "org.thunderdog.challegram", "tw.nekomimi.nekogram", "nekox.messenger",
    "com.discord", "com.discord.neptune", "com.aliucord", "com.revenge.discord",
    "com.facebook.orca", "com.facebook.mlite",
    "com.google.android.gm", "com.microsoft.office.outlook", "de.tutao.tutanota", "ch.protonmail.android", "com.fsck.k9",
    "com.Slack", "com.microsoft.teams", "us.zoom.videomeetings",
    "org.thoughtcrime.securesms", "com.viber.voip", "jp.naver.line.android", "com.skype.raider"
)

function Invoke-FixNotifications([string[]]$InstalledPkgs, [int]$SdkInt, [string]$BrandKey) {
    if (-not $FixNotifications) { return }
    Write-Host ""
    Write-Divider
    Write-Host "Fixing Instant Notifications & Calls (Doze / Standby / Autostart)" -ForegroundColor White
    Write-Divider

    if (-not $InstalledPkgs -or $InstalledPkgs.Count -eq 0) {
        $InstalledPkgs = @()
        foreach ($l in (Invoke-Adb @("shell", "pm", "list", "packages", "--user", "0"))) {
            $c = ($l -replace "`r", "").Trim()
            if ($c.StartsWith("package:")) { $InstalledPkgs += $c.Substring(8) }
        }
    }

    $instSet = @{}
    foreach ($p in $InstalledPkgs) { if ($p) { $instSet[$p] = $true } }
    $targets = New-Object System.Collections.Generic.List[string]
    foreach ($p in $script:KnownNotifyPkgs) { $targets.Add($p) }
    if ($NotifyPkg) {
        foreach ($ep in ($NotifyPkg -split ",")) {
            $t = $ep.Trim()
            if ($t) { $targets.Add($t) }
        }
    }

    $curWl = if (-not $DryRun -and $SdkInt -ge 23) { (Invoke-Adb @("shell", "dumpsys", "deviceidle", "whitelist") | Out-String) } else { "" }
    $cnt = 0
    foreach ($npkg in ($targets | Select-Object -Unique)) {
        if (-not $instSet.ContainsKey($npkg)) { continue }
        if ($DryRun) {
            Write-Dry "Would allow instant notifications & background wakeups: $npkg"
            $cnt++; continue
        }
        if ($SdkInt -ge 23 -and ($curWl -notmatch ",$([regex]::Escape($npkg)),")) {
            Add-RollbackHead "shell dumpsys deviceidle whitelist -$npkg"
            Invoke-Adb @("shell", "dumpsys", "deviceidle", "whitelist", "+$npkg") | Out-Null
        }
        if ($SdkInt -ge 30) {
            $oldB = ((Invoke-Adb @("shell", "am", "get-standby-bucket", $npkg) | Out-String) -replace "[^\d]", "")
            if ($oldB -and ([int]$oldB -gt 10)) {
                $bMap = @{ "20" = "working_set"; "30" = "frequent"; "40" = "rare"; "45" = "rare"; "50" = "rare" }
                if ($bMap.ContainsKey($oldB)) { Add-RollbackHead "shell am set-standby-bucket $npkg $($bMap[$oldB])" }
                Invoke-Adb @("shell", "am", "set-standby-bucket", $npkg, "active") | Out-Null
            }
        }
        if ($BrandKey -eq "xiaomi" -and $SdkInt -ge 24) {
            $curMi = (Invoke-Adb @("shell", "cmd", "appops", "get", $npkg, "10008") | Out-String)
            if ($curMi -notmatch ":\s*allow") {
                $prevMi = if ($curMi -match "default|No operations") { "default" } else { "ignore" }
                Add-RollbackHead "shell cmd appops set $npkg 10008 $prevMi"
                Invoke-Adb @("shell", "cmd", "appops", "set", $npkg, "10008", "allow") | Out-Null
            }
        }
        Write-Ok "Notification/call delivery ensured: $npkg"
        Add-CsvEntry $npkg "notify" "whitelist+active" "Success"
        $cnt++
    }
    if ($cnt -eq 0) { Write-Info "No installed messaging/email packages matched built-in list." }
}

function Invoke-CleanCache {
    if (-not $CleanCache) { return }
    Write-Host ""
    Write-Info "Trimming rebuildable app caches (keeps logins & user data untouched)..."
    if ($DryRun) { Write-Dry "Would run: adb shell pm trim-caches 999G"; return }
    Invoke-Adb @("shell", "pm", "trim-caches", "999G") | Out-Null
    Add-CsvEntry "all" "cache" "trim-caches" "Success"
    Write-Ok "App caches trimmed cleanly."
}

function Invoke-TuneBattery {
    if (-not $TuneBattery) { return }
    Write-Host ""
    Write-Info "Tuning background Wi-Fi/Cast scanning (keeps Always-On Display & Interconnectivity intact)..."
    $pairs = @(
        @{ Key = "wifi_scan_always_enabled"; Val = "0"; Desc = "background Wi-Fi location scanning" },
        @{ Key = "wifi_display_on"; Val = "0"; Desc = "idle wireless display auto-search" }
    )
    foreach ($item in $pairs) {
        if ($DryRun) { Write-Dry "Would set global $($item.Key)=$($item.Val) ($($item.Desc))"; continue }
        $cur = (Invoke-Adb @("shell", "settings", "get", "global", $item.Key) | Out-String).Trim()
        if ($cur -ne $item.Val) {
            if (-not $cur -or $cur -eq "null") { Add-RollbackHead "shell settings delete global $($item.Key)" }
            else { Add-RollbackHead "shell settings put global $($item.Key) $cur" }
            Invoke-Adb @("shell", "settings", "put", "global", $item.Key, $item.Val) | Out-Null
            Add-CsvEntry $item.Key "battery-tune" "global=$($item.Val)" "Success"
        }
        Write-Ok "Disabled idle $($item.Desc) ($($item.Key)=$($item.Val))"
    }
}

function Invoke-LifeOptimizations([string[]]$InstalledPkgs, [int]$SdkInt, [string]$BrandKey, [string]$HomeLauncherPkg) {
    Invoke-CleanCache
    Invoke-FixNotifications $InstalledPkgs $SdkInt $BrandKey
    Invoke-TuneBattery
    Invoke-DexOptimization $DexMode $SdkInt $HomeLauncherPkg
}

function Save-AdHocRollback {
    if ($DryRun -or $script:RollbackLines.Count -eq 0) { return }
    if (-not (Test-Path $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null }
    $ts = Get-Date -Format "yyyyMMdd-HHmmss"
    $safeSerial = $Serial -replace "[^A-Za-z0-9._-]", "_"
    $manP = Join-Path $BackupDir "debloat-backup-$safeSerial-$ts.txt"
    $rbBat = Join-Path $BackupDir "rollback.bat"
    $rbSh = Join-Path $BackupDir "rollback.sh"
    Write-Utf8NoBom $manP "# root-cleaner ADB Optimize Backup ($ts)`r`n"
    Save-RollbackAndLogs $manP (Join-Path $BackupDir "debloat-backup-latest.txt") $rbBat $rbSh (Join-Path $BackupDir "removal_log.csv")
    Write-Info "Rollback scripts saved: $rbBat  and  $rbSh"
}

# ==============================================================================
#  MAIN
# ==============================================================================
Write-Divider
Write-Host "  root-cleaner Universal Android ADB Debloater & Optimizer (Windows)" -ForegroundColor White
Write-Divider

$script:AdbBin = Find-Adb
if (-not $script:AdbBin) {
    Write-Err "ADB (Android Debug Bridge) was not found on this PC."
    Write-Host "Install Google official Android Platform Tools first:"
    Write-Host "  - Windows 10/11 (winget): winget install Google.PlatformTools"
    Write-Host "  - Scoop:                  scoop install adb"
    Write-Host "  - Official ZIP:           https://developer.android.com/tools/releases/platform-tools"
    exit 1
}

Connect-AdbDevice

$devMfg     = Get-AdbProp "ro.product.manufacturer"
$devBrand   = Get-AdbProp "ro.product.brand"
$devModel   = Get-AdbProp "ro.product.model"
$devAndroid = Get-AdbProp "ro.build.version.release"
$rawSdk     = Get-AdbProp "ro.build.version.sdk"
$sdkInt     = if ($rawSdk -match "^\d+$") { [int]$rawSdk } else { 26 }
$skinLabel  = Get-SkinLabel
$brandKey   = if ($Brand -eq "auto") { Resolve-BrandKey $devMfg $devBrand } else { $Brand.ToLowerInvariant() }

Write-Ok "Connected: $(if ($devMfg) { $devMfg } else { 'Android' }) $(if ($devModel) { $devModel } else { 'Device' }) | Android $devAndroid (SDK $sdkInt) | $skinLabel | Profile: $brandKey"

if ($sdkInt -lt 21) {
    Write-Err "Android 4.4 or older (SDK $sdkInt) does not support non-root ADB per-user debloating."
    exit 1
}

if ($Restore -or $RestoreLatest) {
    Invoke-RestorePackages $Restore
    exit 0
}

$policy = (Invoke-Adb @("shell", "dumpsys", "device_policy") | Out-String)
if ($policy -match "Device Owner:|Profile Owner \(" -and -not $Yes -and -not $DryRun) {
    Write-Err "Work/School management (Device/Profile Owner) detected. Ask your IT admin or use -DryRun."
    exit 1
}

if (-not $Tier -and -not $DexOnly) {
    Write-Host ""
    Write-Host "Choose what you want to do:" -ForegroundColor White
    Write-Host "  [1] Safe Debloat + Full Auto-Tune (Recommended) - Removes ads/bloat, fixes messaging alerts, cleans cache, optimizes UI"
    Write-Host "  [2] Safe + Ecosystem Debloat                    - Also removes optional Google/OEM cloud & media apps"
    Write-Host "  [3] Full Debloat (All Tiers)                    - Includes Caution apps (Dialer, SMS, Gallery, Updater)"
    Write-Host "  [4] Preview Only (Dry Run)                      - Scan phone and show matching bloatware"
    Write-Host "  [5] Optimize Only (No App Removal)              - Fix messaging alerts, clean cache, tune battery & dexopt"
    Write-Host "  [6] Restore Apps / Undo Changes                 - Restore apps or undo last optimization from rollback"
    Write-Host "  [0] Exit"
    Write-Host ""
    $choice = Read-Host "Enter choice [1]"
    if (-not $choice) { $choice = "1" }
    switch ($choice) {
        "1" { $Tier = "safe"; $SmoothUi = $true; $FixNotifications = $true; $CleanCache = $true; $TuneBattery = $true }
        "2" { $Tier = "ecosystem"; $SmoothUi = $true; $FixNotifications = $true; $CleanCache = $true; $TuneBattery = $true }
        "3" { $Tier = "all" }
        "4" { $Tier = "safe"; $DryRun = $true }
        "5" { $DexOnly = $true; $SmoothUi = $true; $FixNotifications = $true; $CleanCache = $true; $TuneBattery = $true }
        "6" { Invoke-RestorePackages ""; exit 0 }
        "0" { exit 0 }
        default { Write-Err "Invalid choice: $choice"; exit 1 }
    }
}

# Detect active home launcher & protected roles
$homeLauncher = ""
$protectedRoles = @{}
if ($sdkInt -ge 24) {
    $homeOut = (Invoke-Adb @("shell", "cmd", "package", "resolve-activity", "--brief", "-a", "android.intent.action.MAIN", "-c", "android.intent.category.HOME") | Out-String)
    if ($homeOut -match "([A-Za-z0-9_][A-Za-z0-9_.]+)/") {
        $homeLauncher = $Matches[1]
        if ($homeLauncher -ne "android") { $protectedRoles[$homeLauncher] = $true }
    }
    $wvOut = (Invoke-Adb @("shell", "dumpsys", "webviewupdate") | Out-String)
    if ($wvOut -match "Current WebView package \(([^,]+),") { $protectedRoles[$Matches[1]] = $true }
    if ($sdkInt -le 28) { $protectedRoles["com.android.chrome"] = $true }
}
$imeOut = (Invoke-Adb @("shell", "settings", "get", "secure", "default_input_method") | Out-String).Trim()
if ($imeOut -and $imeOut -ne "null") { $protectedRoles[($imeOut -split "/")[0]] = $true }

if ($sdkInt -ge 29) {
    foreach ($role in @("android.app.role.DIALER", "android.app.role.SMS", "android.app.role.BROWSER", "android.app.role.CALL_SCREENING", "android.app.role.ASSISTANT")) {
        $rout = (Invoke-Adb @("shell", "cmd", "role", "get-role-holders", $role) | Out-String)
        foreach ($tok in ($rout -split "\s+")) {
            if ($tok -match "\.") { $protectedRoles[$tok.Trim()] = $true }
        }
    }
}

if ($DexOnly) {
    Invoke-LifeOptimizations @() $sdkInt $brandKey $homeLauncher
    Save-AdHocRollback
    exit 0
}
if (-not $Tier) { $Tier = "safe" }

Write-Info "Scanning installed packages on device (user 0)..."
$installed = @()
foreach ($l in (Invoke-Adb @("shell", "pm", "list", "packages", "--user", "0"))) {
    $c = ($l -replace "`r", "").Trim()
    if ($c.StartsWith("package:")) { $installed += $c.Substring(8) }
}
if ($installed.Count -eq 0) {
    foreach ($l in (Invoke-Adb @("shell", "pm", "list", "packages"))) {
        $c = ($l -replace "`r", "").Trim()
        if ($c.StartsWith("package:")) { $installed += $c.Substring(8) }
    }
}
if ($installed.Count -eq 0) { Write-Err "Could not retrieve installed packages."; exit 1 }

$sysSet = @{}
foreach ($l in (Invoke-Adb @("shell", "pm", "list", "packages", "--user", "0", "-s"))) {
    $c = ($l -replace "`r", "").Trim()
    if ($c.StartsWith("package:")) { $sysSet[$c.Substring(8)] = $true }
}
$disSet = @{}
foreach ($l in (Invoke-Adb @("shell", "pm", "list", "packages", "--user", "0", "-d"))) {
    $c = ($l -replace "`r", "").Trim()
    if ($c.StartsWith("package:")) { $disSet[$c.Substring(8)] = $true }
}
$hasPlay = $installed -contains "com.android.vending"

$hardCore = @(
    "android", "com.android.systemui", "com.android.settings", "com.android.shell", "com.android.phone",
    "com.android.server.telecom", "com.android.packageinstaller", "com.google.android.packageinstaller",
    "com.android.permissioncontroller", "com.google.android.permissioncontroller", "com.android.bluetooth",
    "com.android.nfc", "com.android.se", "com.android.location.fused", "com.android.externalstorage",
    "com.android.documentsui", "com.google.android.documentsui", "com.android.mtp", "com.android.inputdevices",
    "com.android.keychain", "com.android.certinstaller", "com.android.vpndialogs", "com.android.captiveportallogin",
    "com.android.extservices", "com.google.android.ext.services", "com.android.modulemetadata",
    "com.google.android.modulemetadata", "com.android.carrierconfig", "com.android.provision", "com.android.stk",
    "com.google.android.gms", "com.google.android.gsf", "com.android.vending", "com.google.android.webview",
    "com.android.webview", "com.vivo.upslide", "com.vivo.secime.service", "com.vivo.daemonService",
    "com.volte.config", "com.mediatek.wfo.impl", "com.iqoo.secure", "com.oplus.securepay",
    "com.oplus.phonemanager", "com.heytap.mcs", "com.motorola.ccc.ota", "com.motorola.launcherconfig",
    "com.motorola.launcher3", "com.lge.faceglance.trustagent", "com.samsung.android.service.pentastic",
    "com.oplus.keyguard.clock.magazine", "com.google.android.apps.magazines", "com.huawei.photos", "com.hihonor.photos",
    "com.miui.freeform", "com.xiaomi.xmsfkeeper"
)

$catalogRows = Get-CatalogRows
$seen = @{}
$matches = @()

foreach ($row in $catalogRows) {
    if ($brandKey -ne "all" -and $row.Brand -ne "universal" -and $row.Brand -ne $brandKey) { continue }
    $include = ($Tier -eq "safe" -and $row.Tier -eq "safe") -or
               ($Tier -eq "ecosystem" -and ($row.Tier -eq "safe" -or $row.Tier -eq "ecosystem")) -or
               ($Tier -eq "all")
    if (-not $include) { continue }

    foreach ($rawPat in ($row.Patterns -split ",")) {
        $pat = $rawPat.Trim()
        if (-not $pat) { continue }
        $isPrefix = $pat.EndsWith("*")
        $prefix = if ($isPrefix) { $pat.Substring(0, $pat.Length - 1) } else { $pat }

        foreach ($pkg in $installed) {
            if (-not $pkg -or ($pkg -in $hardCore) -or $protectedRoles.ContainsKey($pkg)) { continue }
            if ($pkg -match "^com\.google\.android\.overlay\.gmsconfig") { continue }
            if ($pkg -match "(knox|samsungpass|authfw|cellbroadcast|emergency|volte|vowifi|wfc|xdivert|qcrilmsgtunnel|biometric|fingerprint)") { continue }
            if ($row.Tier -ne "caution" -and $pkg -match "(keyguard|lockscreen|securitycenter)" -and $pkg -notmatch "^com\.glance\.") { continue }

            $hit = if ($isPrefix) { $pkg.StartsWith($prefix) } else { $pkg -eq $pat }
            if ($hit -and -not $seen.ContainsKey($pkg)) {
                $seen[$pkg] = $true
                $matches += [PSCustomObject]@{ Tier = $row.Tier; AppName = $row.AppName; Package = $pkg; Note = $row.Note }
            }
        }
    }
}

Write-Host ""
Write-Divider
Write-Host "Matched Packages (Brand: $brandKey | Tier: $Tier)" -ForegroundColor White
Write-Divider

if ($matches.Count -eq 0) {
    Write-Ok "No matching bloatware packages are currently installed for user 0."
    Invoke-LifeOptimizations $installed $sdkInt $brandKey $homeLauncher
    Save-AdHocRollback
    exit 0
}

$hasCaution = $false
foreach ($m in $matches) {
    $tag = $m.Tier
    if ($m.Package -eq "com.coloros.pictorial") { $tag = "restrict" }
    elseif ((Test-OemStore $m.Package) -and (-not $hasPlay -or $m.Package -eq "com.sec.android.app.samsungapps")) { $tag = "mute-store" }
    if ($m.Tier -eq "caution") {
        Write-Host ("  [CAUTION   ] {0,-28} {1}  ({2})" -f $m.AppName, $m.Package, $m.Note) -ForegroundColor Yellow
        $hasCaution = $true
    } else {
        Write-Host ("  [{0,-10}] {1,-28} {2}" -f $tag, $m.AppName, $m.Package)
    }
}

Write-Host "`nTotal matched packages: $($matches.Count)"

if ($DryRun) {
    Write-Dry "Dry-run mode: no packages were modified."
    Invoke-LifeOptimizations $installed $sdkInt $brandKey $homeLauncher
    exit 0
}

if (-not $Yes) {
    if ($hasCaution) {
        Write-Warn "CAUTION packages are included! Type YES in all caps to proceed with $($matches.Count) packages:"
        $confirm = Read-Host
        if ($confirm -cne "YES") { Write-Info "Cancelled."; exit 0 }
    } else {
        $confirm = Read-Host "Proceed with $($matches.Count) matched packages for user 0? [Y/n]"
        if ($confirm -and $confirm -notmatch "^(y|yes)$") { Write-Info "Cancelled."; exit 0 }
    }
}

if (-not (Test-Path $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null }
$ts = Get-Date -Format "yyyyMMdd-HHmmss"
$safeSerial = $Serial -replace "[^A-Za-z0-9._-]", "_"
$manifestPath = Join-Path $BackupDir "debloat-backup-$safeSerial-$ts.txt"
$latestPath   = Join-Path $BackupDir "debloat-backup-latest.txt"
$rollbackBat  = Join-Path $BackupDir "rollback.bat"
$rollbackSh   = Join-Path $BackupDir "rollback.sh"
$csvPath      = Join-Path $BackupDir "removal_log.csv"
$reportPath   = Join-Path $BackupDir "report.md"

$manifestLines = New-Object System.Collections.Generic.List[string]
$manifestLines.Add("# root-cleaner ADB Debloat Backup ($ts)")
$manifestLines.Add("# Device: $devMfg $devModel ($Serial) | Brand: $brandKey | Tier: $Tier")
$manifestLines.Add("# Restore with: .\debloat.ps1 -Restore `"$manifestPath`"")

$removed = 0; $disabled = 0; $muted = 0; $refused = 0
$refusedList = @()

Write-Host ""
Write-Info "Applying changes for user 0 (rollback commands recorded first)..."
foreach ($m in $matches) {
    $pkg = $m.Package
    if ($pkg -eq "com.coloros.pictorial") {
        $cur = (Invoke-Adb @("shell", "cmd", "appops", "get", $pkg, "SYSTEM_ALERT_WINDOW") | Out-String)
        $rec = if ($cur -match "allow") { "allow" } elseif ($cur -match "ignore") { "ignore" } else { "default" }
        Invoke-Adb @("shell", "cmd", "appops", "set", $pkg, "SYSTEM_ALERT_WINDOW", "ignore") | Out-Null
        Add-RollbackHead "shell cmd appops set $pkg SYSTEM_ALERT_WINDOW $rec"
        Invoke-BgRestrict $pkg $sdkInt
        $muted++; continue
    }
    if ((Test-OemStore $pkg) -and (-not $hasPlay -or $pkg -eq "com.sec.android.app.samsungapps")) {
        if ($MuteStores) { Invoke-MuteStore $pkg $sdkInt; $muted++ }
        continue
    }

    $isSys = $sysSet.ContainsKey($pkg)
    $isOff = $disSet.ContainsKey($pkg)

    if ($sdkInt -le 22 -and $isSys) {
        Add-RollbackHead "shell pm unhide --user 0 $pkg"
        $r = (Invoke-Adb @("shell", "pm", "hide", "--user", "0", $pkg) | Out-String).Trim()
        if ($r -match "true") { Write-Ok "Hidden: $pkg"; Add-CsvEntry $pkg $m.Tier "hide" "Success"; $disabled++ }
        else { Write-Warn "Refused hide ($pkg): $r"; Add-CsvEntry $pkg $m.Tier "hide" $r; $refused++ }
        continue
    }
    if ($sdkInt -ge 23 -and $sdkInt -le 25 -and $isSys) {
        if ($isOff) { Write-Info "Already disabled: $pkg"; continue }
        Add-RollbackHead "shell pm enable --user 0 $pkg"
        $r = (Invoke-Adb @("shell", "pm", "disable-user", "--user", "0", $pkg) | Out-String).Trim()
        if ($r -match "disabled-user") { Write-Ok "Disabled: $pkg"; Add-CsvEntry $pkg $m.Tier "disable" "Success"; $disabled++ }
        else { Write-Warn "Refused disable ($pkg): $r"; Add-CsvEntry $pkg $m.Tier "disable" $r; $refused++ }
        continue
    }

    Add-RollbackHead "shell cmd package install-existing --user 0 $pkg"
    $res = (Invoke-Adb @("shell", "pm", "uninstall", "--user", "0", $pkg) | Out-String).Trim()
    if ($res -match "Success") {
        Write-Ok "Uninstalled: $pkg"
        $manifestLines.Add($pkg)
        Add-CsvEntry $pkg $m.Tier "uninstall" "Success"
        $removed++
    } elseif ((Test-OemStore $pkg) -and $MuteStores) {
        Write-Warn "Store uninstall refused ($pkg); muting notifications instead..."
        Invoke-MuteStore $pkg $sdkInt
        $muted++
    } else {
        Write-Warn "Skipped/Refused ($pkg): $res"
        Add-CsvEntry $pkg $m.Tier "uninstall" $res
        $refused++
        if (-not $isOff) { $refusedList += $pkg }
    }
}

if ($refusedList.Count -gt 0) {
    $fb = $Fallback
    if ($fb -eq "ask") {
        if ($Yes) { $fb = "disable" }
        else {
            $ans = Read-Host "Disable $($refusedList.Count) refused system app(s) instead? [Y/n]"
            $fb = if (-not $ans -or $ans -match "^(y|yes)$") { "disable" } else { "skip" }
        }
    }
    if ($fb -eq "disable") {
        foreach ($rpkg in $refusedList) {
            Add-RollbackHead "shell pm enable --user 0 $rpkg"
            $dr = (Invoke-Adb @("shell", "pm", "disable-user", "--user", "0", $rpkg) | Out-String).Trim()
            if ($dr -match "disabled-user") { Write-Ok "Disabled instead: $rpkg"; Add-CsvEntry $rpkg "fallback" "disable" "Success"; $disabled++ }
            else { Invoke-BgRestrict $rpkg $sdkInt }
        }
    } elseif ($fb -eq "bg-restrict") {
        foreach ($rpkg in $refusedList) { Invoke-BgRestrict $rpkg $sdkInt }
    }
}

Write-Utf8NoBom $manifestPath (($manifestLines -join "`r`n") + "`r`n")

Invoke-LifeOptimizations $installed $sdkInt $brandKey $homeLauncher
Save-RollbackAndLogs $manifestPath $latestPath $rollbackBat $rollbackSh $csvPath

$reportText = @"
# root-cleaner Session Report

- **Device:** $devMfg $devModel
- **OS / Skin:** Android $devAndroid (SDK $sdkInt) / $skinLabel
- **Profile / Tier:** $brandKey / $Tier
- **Date:** $(Get-Date)

## Actions Applied

- **Uninstalled (user 0):** $removed
- **Disabled / Hidden:** $disabled
- **Muted (stores / lock-screen hook):** $muted
- **Refused:** $refused
- **Dex Optimization Mode:** $DexMode (Smooth-UI: $SmoothUi)
- **Notification Fix / Cache Trim / Battery Tune:** $FixNotifications / $CleanCache / $TuneBattery

## Undo Everything Anytime

- **Windows:** ``"$rollbackBat"``
- **macOS / Linux:** ``sh "$rollbackSh"``
"@
Write-Utf8NoBom $reportPath $reportText

Write-Host ""
Write-Divider
Write-Ok "Debloat summary: $removed uninstalled | $disabled disabled | $muted muted | $refused refused"
Write-Info "Rollback scripts saved: $rollbackBat  and  $rollbackSh"
Write-Info "Report saved: $reportPath"
Write-Ok "All done! Reboot once (adb reboot), test calls/SMS/camera, then turn off Developer options."
Write-Divider
