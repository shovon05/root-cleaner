# The Super-Simple `root-cleaner` Guidebook

Welcome! This guidebook explains **every single step** in plain, everyday language so anyone—even a 10-year-old using a computer for the first time—can clean junk apps, stop lock-screen ads, make animations silky smooth, save battery, and keep the phone 100% safe and reversible.

> **No root required! No warranty voided! Nothing is permanently broken.**
> If you ever miss an app, one command puts it right back.

---

## Before You Start (2-Minute Checklist)

1. **Charge your phone above 50%** so it never turns off halfway.
2. **Use a good USB cable** that can transfer files (the cable that came in your phone box works best; cheap charging-only cables won't show the phone on your computer).
3. **Back up your photos** to Google Photos or your computer just to be extra safe.
4. **Don't worry!** `root-cleaner` automatically protects your **Phone/Dialer, SMS Messages, Keyboard, Home Screen, Camera, Gallery, Banking/UPI apps, WhatsApp, Gmail, Maps, YouTube, and System Updates**.

---

## Step 1: Install ADB on Your Computer (Do This Once)

**ADB** (*Android Debug Bridge*) is Google's official free tool that lets your computer talk to your phone safely over a USB cable.

### On a Mac
1. Open the **Terminal** app (press `Command + Space`, type `Terminal`, press **Enter**).
2. Copy and paste this line, then press **Enter**:
   ```sh
   brew install --cask android-platform-tools
   ```
   *(If it says `brew: command not found`, download Google's official Platform-Tools ZIP from [developer.android.com/tools/releases/platform-tools](https://developer.android.com/tools/releases/platform-tools) and unzip it into your **Downloads** folder—`root-cleaner` will find it automatically!)*

### On a Windows PC
1. Press the **Windows key**, type `PowerShell`, and open **Windows PowerShell**.
2. Copy and paste this line, then press **Enter**:
   ```powershell
   winget install Google.PlatformTools
   ```
3. **Close PowerShell and open a brand-new PowerShell window** so Windows sees the new tool.
   *(Or unzip Google's official Platform-Tools ZIP to `C:\platform-tools`—`root-cleaner` checks there automatically!)*

### On Linux (Ubuntu / Debian)
```sh
sudo apt update && sudo apt install -y android-tools-adb
```

### Quick Check
Type this in Terminal / PowerShell and press **Enter**:
```sh
adb version
```
If you see a version number like `Android Debug Bridge version 1.0.41`, you are ready!

---

## Step 2: Turn On "USB Debugging" on Your Phone

Think of **USB Debugging** as unlocking a walkie-talkie channel between your phone and your computer. You will turn it back OFF at the very end!

### Part A: Unlock the hidden "Developer options" menu
1. Open your phone's **Settings** app.
2. Tap **About phone** (usually near the top or very bottom).
3. Find the magic version line and tap it **7 times in a row** until a little bubble says *"You are now a developer!"*:
   - **Xiaomi / Redmi / POCO:** tap **OS version** (HyperOS) or **MIUI version** 7 times.
   - **Samsung:** tap **Software information** -> tap **Build number** 7 times.
   - **OPPO / realme / OnePlus:** tap **Version** (or **About device → Version**) -> tap **Build number** 7 times.
   - **vivo / iQOO:** tap **Software information** -> tap **Build number** 7 times.
   - **Motorola / Nothing / Pixel / Tecno / Infinix / Huawei / Honor:** tap **Build number** 7 times.
   *(Enter your phone's lock-screen PIN if asked.)*

### Part B: Turn on USB Debugging
Go back to main **Settings**, find **Developer options**, and turn ON **USB debugging**:
- **Xiaomi / Redmi / POCO:** **Settings → Additional settings → Developer options**
  - Turn ON **USB debugging**
  - **IMPORTANT:** Also scroll down and turn ON **USB debugging (Security settings)**! *(If your phone asks you to sign into a Mi Account or insert a SIM for this switch, do that first—otherwise Xiaomi blocks removing some apps.)*
- **Samsung:** **Settings → Developer options** (at the very bottom) → turn ON **USB debugging**.
- **OPPO / realme / OnePlus:** **Settings → Additional settings (or System settings) → Developer options** → turn ON **USB debugging**.
- **vivo / iQOO:** **Settings → System (or Additional settings) → Developer options** → turn ON **USB debugging**.
- **Motorola / Nothing / Pixel:** **Settings → System → Developer options** → turn ON **USB debugging**.

*(Tip: Can't find Developer options? Tap the magnifying glass 🔍 at the top of Settings and type `Developer options`!)*

### Part C: Plug in and Tap "Allow"
1. Plug your phone into your computer using the USB cable.
2. If your phone asks **"Use USB for..."**, tap **File transfer / Android Auto**.
3. Watch your phone screen! A pop-up will ask **"Allow USB debugging?"**.
4. Tick **"Always allow from this computer"** and tap **Allow**.

---

## Step 3: Run `root-cleaner`!

### On Mac or Linux
Open **Terminal**, go to the `root-cleaner` folder, and run:
```sh
git clone https://github.com/shovon05/root-cleaner.git
cd root-cleaner
sh debloat.sh
```

### On Windows
- **Easiest way:** Open the `root-cleaner` folder and **double-click `debloat-windows.bat`**.
- **Or in PowerShell:**
  ```powershell
  .\debloat.ps1
  ```

### What Do the 6 Menu Choices Mean?
When `root-cleaner` connects to your phone, it shows 6 simple choices:

| Choice | Best For | What It Does |
| --- | --- | --- |
| **`[1]` Safe Debloat + Full Auto-Tune** *(Recommended)* | Almost everyone | Removes Glance lock-screen ads, ad daemons, preinstalled Meta/OEM junk, silences nagging OEM app stores, fixes delayed messaging/email alerts, trims rebuildable cache, disables idle Wi-Fi/Cast scans, and optimizes UI smoothness. |
| **`[2]` Safe + Ecosystem Debloat** | Minimalists | Everything in `[1]`, **plus** optional Google/OEM cloud & media apps (`YouTube`, `YouTube Music`, `Chrome`, `Meet`, `Google One`, `Xiaomi Cloud`, `Bixby`, etc.). |
| **`[3]` Full Debloat (All Tiers)** | Advanced users | Includes **Caution** apps (`Contacts/Dialer`, `SMS`, `Gallery`, `Updater`). Only pick this if you already installed replacement apps! |
| **`[4]` Preview Only (Dry Run)** | Curious / nervous users | Scans your phone and prints what *would* be cleaned without touching anything at all. |
| **`[5]` Optimize Only (No App Removal)** | Already clean phones | Keeps every app intact, fixes delayed chat/call notifications (`--fix-notifications`), trims rebuildable caches (`--clean-cache`), turns off idle background Wi-Fi/Cast scans (`--tune-battery`), and optimizes ART/UI smoothness. |
| **`[6]` Restore Apps / Undo Changes** | Undo button | Brings back uninstalled apps or undoes your last optimization from rollback! |

Just press **Enter** (or type `1` and press **Enter**) for the recommended option!

### Smart Things `root-cleaner` Does Automatically
- **Protects your essentials:** Even if a community list says something is "safe", `root-cleaner` refuses to touch your active **Dialer, SMS, Keyboard, Launcher, Camera, WebView, VoLTE/Wi-Fi Calling, UPI PIN keyboard, or Banking apps**.
- **Handles Android 17 & strict phones:** If your phone says *"Failure [only root can delete system app]"* or *"Failure [-1000]"*, `root-cleaner` won't crash—it offers to **Disable** the app instead (which stops it from running, draining RAM/battery, or showing ads!).
- **Silences noisy OEM app stores:** Instead of breaking Samsung Pay or phones without Google Play, it mutes notifications & background wakeups on stores like **Galaxy Store, GetApps, App Market, V-Appstore, and Indus Appstore**.
- **Saves an undo button first:** Before changing any app, it writes the exact restore command into `~/.root-cleaner/rollback.sh` (Mac/Linux) and `%USERPROFILE%\.root-cleaner\rollback.bat` (Windows).

---

## Step 4: Smooth Animations, Battery & Performance Tips

`root-cleaner` keeps your phone **snappy without draining battery or breaking animations**:

- **`--smooth-ui` (included in Menu 1, 2, and 5):** Compiles `com.android.systemui` and your active home launcher using Android's `speed` filter so opening the notification shade, swiping home, and switching apps runs cleanly without micro-stutters (keeps your calm default `1.0x` transition pace!).
- **`--dex-mode speed-profile` (default):** Compiles only the parts of apps you actually use (via ART usage profiles), giving fast launches while keeping storage usage and battery drain low. Apps you haven't opened yet stay lightweight until Android's background dexopt promotes them after use.
- **`--fix-notifications` (included in `--auto-tune`, Menu 1, 2, and 5):** Automatically detects installed chat, VoIP, and email apps (`WhatsApp`, `Telegram`/`Nekogram`, `Discord`/`Neptune`, `Messenger`, `Gmail`, `Slack`, `Tuta`, `Signal`, etc.), exempts them from aggressive Doze delays, promotes standby buckets to `active`, and enables Xiaomi/HyperOS Autostart (`10008`).
- **`--clean-cache` & `--tune-battery` (included in `--auto-tune`):** Trims rebuildable app caches (`pm trim-caches 999G` without touching logins/files) and turns off idle always-on Wi-Fi/wireless-display background scanning (manual Wi-Fi and Cast continue working normally).
- **`--bg-restrict` (optional):** Automatically detects any background app hogging >= 30% CPU (excluding kernel threads) and restricts its background wakeups while keeping it usable when you tap it.
- **Want zero animations?** Don't use Developer Options animation scales (many phones reset them!). Instead, turn on **Settings → Accessibility → Remove animations** (or **Color and motion → Remove animations**), which stays saved forever.

---

## Step 5: Restart & Quick 1-Minute Phone Check

1. Restart your phone once (type `adb reboot` or hold the Power button → **Restart**).
2. Unlock your phone and quickly test:
   - Lock screen shows your normal wallpaper (no Glance stories/ads!)
   - Quick Settings / Control Center and Back / Home / Recents gestures work smoothly
   - Make a quick phone call & send an SMS
   - Wi-Fi, mobile data, Bluetooth, Camera, and Gallery all open normally
   - Alarms and Play Store work

---

## Step 6: IMPORTANT — Turn Off Developer Options When Done!

Once everything looks good:
1. Open **Settings → Developer options**.
2. Turn **OFF** the main switch at the very top.

**Why?** Many banking and UPI apps (like Google Pay, PhonePe, or your bank app) refuse to open if Developer Options is turned on. Turning it off makes them work right away—and your cleanup stays!

---

## Step 7: Turn Off Any Remaining In-App Ad Switches (30 Seconds)

Some built-in apps (like Security or Themes) have to stay on the phone, so they have a small ad switch inside their own settings:

- **Xiaomi / Redmi / POCO:**
  - *Security app* → gear icon (Settings) → turn OFF **Receive recommendations**.
  - *Themes / Music / File Manager* → Settings → turn OFF **Show ads / Recommendations**.
  - *Settings → Lock screen → Glance for Mi* → turn **OFF**.
- **Samsung:**
  - Search Settings for **Customization Service** → turn **OFF**.
  - *Settings → Lock screen → Wallpaper services* → choose **None**.
- **OPPO / realme / OnePlus:**
  - Long-press an empty spot on the Home screen → **Home screen settings** → turn OFF **App suggestions**.
  - In *App Market → Settings* → turn OFF **Security test for apps not from App Market** and **Hot apps & hot games**.
  - Long-press any leftover *"Hot Apps"* or *"Hot Games"* home icons → **Remove**.
- **vivo / iQOO:**
  - Open *i Manager → Settings* → turn OFF security check recommendations on app install.
  - Open *V-Appstore → Manage → gear icon* → turn OFF **Create Apps on the home screen** and **Create Games on the home screen**.
- **Motorola:**
  - *Settings → Lock screen → Glance* → turn **OFF**.
  - Long-press any empty *"Games"* promo folder on the home screen → **Remove**.

---

## Step 8: How to Undo Anything ("Oops, I Want That App Back!")

Changed your mind? Plug your phone back in, turn on **USB debugging**, and run:

- **Mac / Linux (undo everything from last run):**
  ```sh
  sh ~/.root-cleaner/rollback.sh
  ```
- **Windows (undo everything from last run):**
  Double-click `%USERPROFILE%\.root-cleaner\rollback.bat` (or run `.\debloat.ps1 -RestoreLatest`).
- **Restore just one specific app:**
  ```sh
  sh debloat.sh --restore com.example.package
  ```
  *(Or on Windows: `.\debloat.ps1 -Restore com.example.package`)*

---

## Quick Troubleshooting

| Problem | Easy Fix |
| --- | --- |
| **`adb` is not recognized / not found** | Close and reopen Terminal / PowerShell after installing ADB, or unzip Platform-Tools into `C:\platform-tools` (Windows) or `~/Downloads/platform-tools` (Mac). |
| **`adb devices` shows nothing** | Try a different USB cable (many cables only charge and have no data wires), pick **File transfer** on the phone, and unplug/replug. |
| **Phone says `unauthorized`** | Unlock your phone screen and tap **Allow** on the USB debugging popup. Still no popup? Go to **Developer options → Revoke USB debugging authorizations** and replug. |
| **`Failure [DELETE_FAILED_USER_RESTRICTED]` on Xiaomi** | Turn ON **USB debugging (Security settings)** in Developer options, then run `debloat.sh` again. |
| **`Failure [only root can delete system app]` (Android 17)** | Totally normal on Android 17! Let `root-cleaner` **Disable** those apps instead—they stop running and draining RAM/battery. |
| **My banking / UPI app won't open** | Turn OFF **Settings → Developer options** (Step 6). Banking apps check that switch! |
| **Where is my report & undo file?** | Look in `~/.root-cleaner/` (Mac/Linux) or `%USERPROFILE%\.root-cleaner\` (Windows) for `report.md`, `rollback.sh`, `rollback.bat`, and `removal_log.csv`. |
