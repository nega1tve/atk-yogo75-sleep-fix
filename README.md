# ATK YOGO 75 / 75 PRO — 2.4G Wireless Disconnect & Deep Sleep Fix

**Language / Язык:** **🇬🇧 English** | [🇷🇺 Русский](README.ru.md)

> **Disclaimer:** This is an unofficial, open-source community tool and patcher. It is **not** affiliated with, endorsed by, or supported by ATK / VXE / VGN. No proprietary binaries or archives are distributed in this repository. Use at your own risk.

---

## What Problem Does This Solve?

Owners of **ATK YOGO 75** and **ATK YOGO 75 PRO** keyboards often experience severe issues in **2.4GHz wireless dongle mode** while wired USB mode works flawlessly:

1. **Constant 2.4G disconnects after 3–5 seconds of inactivity:** As soon as you pause typing, the keyboard immediately drops the wireless link and the **`4` key starts blinking** (searching/reconnecting to the 2.4G receiver).
2. **Input lag & stuck/repeating keys (`sssssssss`):** Noticeable delay or repeated keystrokes when connected over the 2.4G dongle, especially while **ATK HUB** is running or after changing settings in ATK HUB.

### Root Cause (Found via Protocol & ATK HUB Analysis)

The `EvisionV2` controller inside **YOGO 75 / YOGO 75 PRO** stores a 64-byte onboard configuration table (`evisionConfig`) with **two separate 24-bit sleep timers** (in seconds):
- **Bytes `46..48` (`sleepL/M/H`):** Level 1 Light Sleep (turns off RGB backlight / screen).
- **Bytes `49..51` (`dsSleepL/M/H`):** Level 2 Deep Sleep (shuts down the 2.4GHz wireless radio).

Unpatched **ATK HUB** contains four bugs in its `EvisionV2` implementation that corrupt your keyboard's onboard flash memory:

1. **Wireless 3rd-chunk write buffer typo (`writeKeyFunctionWireless`):** For offsets `48..57` (where `dsSleepL/M/H` live), ATK HUB allocates a 3rd `DataView` buffer (`a`), **mistakenly writes the bytes into the 2nd chunk's buffer (`t.setUint8(...)`)**, and then transmits the **empty all-zero buffer `a`** to the keyboard. **Every wireless save in ATK HUB overwrites `dsSleep` (`49..51`) with `0` seconds** in persistent flash! With `dsSleep = 0`, the keyboard kills its 2.4G radio the instant it enters idle.
2. **Wireless read overflow (`getKeyFunctionWireless`):** ATK HUB requests `27` bytes starting at offset `48` (`48 + 27 = 75 > 64`), exceeding the wireless HID payload limit (`24` data bytes per 32-byte report) and failing to read `dsSleep` properly.
3. **High-byte typo in `setLightConfig`:** Writes `(sleep >> 8) & 0xFF` into `sleepH` (`<< 16`) instead of `sleepM` (`<< 8`).
4. **Background `dotScreen` polling flood (`PID 4607`):** On YOGO 75 PRO, ATK HUB's Electron main process opens a second raw HID handle to the 2.4G dongle every 2–4 seconds concurrently with WebHID, flooding the wireless link and causing key repeats / input lag.

---

## Supported Devices

| Model | Vendor ID | Wired PID | 2.4G Dongle PID | Controller |
| :--- | :---: | :---: | :---: | :---: |
| **ATK YOGO 75 PRO** | `0x373B` (`14139`) | `0x119B` (`4507`) | `0x11FF` (`4607`) | `EvisionV2` |
| **ATK YOGO 75** | `0x373B` (`14139`) | `0x119C` (`4508`) | `0x1200` (`4608`) | `EvisionV2` |

---

## What's Included

1. **`yogo75-menu.cmd` / `yogo75-sleep.ps1` — Standalone Onboard Sleep Configurator (Zero Dependencies)**
   - Built on native Windows Win32 HID API (PowerShell — **no Node.js or third-party packages required** to fix the keyboard itself).
   - Reads the full 64-byte config from the keyboard (preserving all your RGB, dot-matrix/TFT, and keymap settings), repairs `sleep` (`46..48`, clamped safely within the 16-bit `18h` / `Never = 65535` ceiling) and `dsSleep` (`49..51`) without silently overwriting `scanDelay` (`42`), writes them back cleanly in `24/24/16`-byte chunks, and verifies onboard flash by reading back.
   - Includes a dedicated **`[6]`** toggle for `Smart SpeedX` (`scanDelay = 2` standard safe mode ↔ `scanDelay = 0` low-latency) *(keep `Smart SpeedX` disabled / `scanDelay = 2` if keys stop responding after waking from light sleep)*.
   - Works over **USB cable** (recommended for first recovery) and over the **2.4G dongle**.
   - Supports **English and Russian** (`[L]` in the menu or `-Lang en` / `-Lang ru`).

2. **`patch-atkhub.mjs` — Reversible Local Patcher for ATK HUB *(Optional, requires Node.js 18+)***
   - Fixes all 4 bugs in `C:\Program Files\ATK HUB` so opening ATK HUB or changing RGB/macros wirelessly **never resets `dsSleep` to `0` again**.
   - Disables background `dotScreen` polling on the wireless 2.4G dongle (`PID 4607`) while keeping wired mode (`PID 4507`) intact.
   - Adds a **"Deep 2.4G Radio Sleep"** (`10min` / `30min` / `60min` / `120min` / `Never`) selector card directly inside ATK HUB's **Performance** tab (automatically matching EN/RU UI language).
   - Uses minifier-resilient regex patterns + `node --check` syntax verification before repacking, automatically backs up untouched originals to `.orig.bak`, and lets you **rollback in one click** at any time.

---

## Quick Start

### Step 1 — Repair Keyboard Flash Memory (Fixes Disconnects Immediately)

1. Close **ATK HUB** completely (check the system tray) and connect your keyboard via **USB cable**.
2. Double-click **`yogo75-menu.cmd`**.
   - *(Tip: Press **`L`** at any time to switch the menu between **English** and **Russian**.)*
3. Press **`2`** to write the recommended preset (**5 min** backlight sleep / **60 min** deep 2.4G radio sleep), or press **`1`** to enter any custom timings in minutes.
4. Unplug the USB cable and switch to 2.4G wireless mode — disconnects are gone!

### Step 2 — Patch ATK HUB (So It Doesn't Re-Corrupt `dsSleep` Later)

> Requires [Node.js 18+](https://nodejs.org/) installed on Windows. If you never launch ATK HUB again, Step 1 alone is sufficient.

1. In **`yogo75-menu.cmd`**, press **`4`** (*Apply ATK HUB patch*) and approve the Windows UAC prompt.
2. Original archives in `C:\Program Files\ATK HUB\resources\` are backed up as `app.asar.orig.bak` and `main\app.asar.orig.bak`.
3. To restore untouched factory ATK HUB files at any time, open **`yogo75-menu.cmd`** and press **`5`** (*Rollback ATK HUB patch*).

---

## CLI Usage

You can also automate everything from PowerShell or Command Prompt:

```powershell
# Show current onboard keyboard timers & ATK HUB patch status (in English)
.\yogo75-menu.cmd -Action status -Lang en

# Set custom timers: 3 min backlight sleep, 45 min deep 2.4G radio sleep
.\yogo75-menu.cmd -Action set-sleep -SleepMin 3 -DeepSleepMin 45 -Lang en

# Disable sleep completely (0 = Never / 65535)
.\yogo75-menu.cmd -Action set-sleep -SleepMin 0 -DeepSleepMin 0 -Lang en

# Apply or rollback the ATK HUB patch
.\yogo75-menu.cmd -Action patch -Lang en
.\yogo75-menu.cmd -Action rollback -Lang en
```

Direct Node.js patcher commands (run from an elevated Administrator terminal):

```powershell
node .\patch-atkhub.mjs status --lang=en
node .\patch-atkhub.mjs apply --lang=en
node .\patch-atkhub.mjs rollback --lang=en
```

---

## License

Released under the [MIT License](LICENSE).
