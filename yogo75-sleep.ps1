param(
    [ValidateSet('menu', 'status', 'set-sleep', 'patch', 'rollback')]
    [string]$Action = 'menu',
    [int]$SleepSec = -1,
    [int]$DeepSleepSec = -1,
    [double]$SleepMin = -1,
    [double]$DeepSleepMin = -1,
    [int]$LowLatency = -1,
    [ValidateSet('auto', 'en', 'ru')]
    [string]$Lang = 'auto',
    [switch]$NoPause
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$LangPrefFile = Join-Path $PSScriptRoot ".yogo75-lang"

function Resolve-AppLanguage([string]$requested) {
    if ($requested -eq 'en' -or $requested -eq 'ru') {
        return $requested
    }
    if (Test-Path $LangPrefFile) {
        $saved = (Get-Content $LangPrefFile -Raw -ErrorAction SilentlyContinue).Trim().ToLower()
        if ($saved -eq 'en' -or $saved -eq 'ru') { return $saved }
    }
    try {
        if ([System.Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName -eq 'ru') {
            return 'ru'
        }
    } catch {}
    return 'en'
}

$script:CurrentLang = Resolve-AppLanguage $Lang

$I18N = @{
    en = @{
        NeverFmt          = "Never ({0})"
        ZeroBroken        = "0 sec (CORRUPTED / INSTANT SLEEP!)"
        OverflowWarnFmt   = "{0} sec (~{1} min) [>65535 16-bit limit!]"
        SecMinFmt         = "{0} sec (~{1} min)"
        ClampNoteFmt      = "[i] Timer {0} sec exceeds safe 16-bit finite ceiling (65535 = Never); clamped to 64800 sec (18 hours / 1080 min)."
        NotFoundWarn      = "[!] ATK YOGO 75 / 75 PRO keyboard not detected via USB cable or 2.4G dongle."
        AsleepOrBusyWarn  = "  [i] Dongle found, but keyboard did not respond (asleep or open in ATK HUB — tap any key to wake it up, or close ATK HUB)."
        ModeWired         = "USB Cable ({0}, PID {1})"
        ModeDongle        = "2.4G Wireless Dongle ({0}, PID {1})"
        DetectedHdr       = "=== Keyboard detected: {0}, FW v{1}.{2} ==="
        LblLightSleep     = "  Light sleep (backlight, bytes 46..48) : {0}"
        LblDeepSleep      = "  Deep 2.4G radio sleep (bytes 49..51)  : {0}"
        LblSmartSpeed     = "  Low-latency mode (Smart SpeedX)       : {0}"
        SpeedOn           = "Enabled (scanDelay=0 — if keys freeze after light sleep, press [6] to disable)"
        SpeedOff          = "Disabled (scanDelay={0}, standard safe mode)"
        MissingPatcher    = "[!] Patch script not found: {0}"
        MissingNode       = "[!] Node.js (v18+) is required to patch ATK HUB, but 'node' was not found in PATH."
        ClosingAtk        = "Closing running ATK HUB process before patching..."
        PressEnterClose   = "Press Enter to close the Administrator window"
        RequestingUac     = "Requesting Administrator privileges (UAC) to update C:\Program Files\ATK HUB..."
        ExitCodeErr       = "[!] Operation exited with code {0}"
        ErrNoKeyboard     = "YOGO 75 / 75 PRO keyboard not found!"
        WirelessWriteNote = "[i] Writing over 2.4G dongle (make sure the keyboard is awake — tap any key first)..."
        WriteSuccess      = "[OK] Settings written and verified in keyboard onboard memory!"
        VerifyLight       = "  Light sleep (backlight)   : {0}"
        VerifyDeep        = "  Deep 2.4G radio sleep     : {0}"
        VerifyScanDelay   = "  scanDelay (Smart SpeedX)  : {0}"
        BannerTitle       = "   ATK YOGO 75 / 75 PRO — Sleep & ATK HUB Patch Utility"
        SelectAction      = "Select an action:"
        Menu1             = "  [1] Set custom sleep timers (in minutes up to 1080 = 18h, or 0 = Never)"
        Menu2             = "  [2] Quick preset: 5 min backlight / 60 min deep sleep (recommended)"
        Menu3             = "  [3] Quick preset: 3 min backlight / 30 min deep sleep"
        Menu4             = "  [4] Apply ATK HUB patch (saves .orig.bak backup)"
        Menu5             = "  [5] Rollback ATK HUB patch (restore original from .orig.bak)"
        Menu6             = "  [6] Toggle Smart SpeedX (scanDelay=2 safe default <-> scanDelay=0 low latency)"
        MenuLang          = "  [L] Switch language: English -> Русский"
        Menu0             = "  [0] Exit"
        PromptChoice      = "Your choice"
        ConnectFirstErr   = "[!] Please connect the keyboard first (USB cable in USB mode recommended if 2.4G is asleep)!"
        PromptLightMin    = "Light backlight sleep in minutes (1..1080, e.g. 5, or 0 = Never)"
        PromptDeepMin     = "Deep 2.4G radio sleep in minutes (1..1080 = up to 18h, e.g. 60, or 0 = Never)"
        UpdatedOk         = "[OK] Sleep timers updated and verified!"
        Preset5_60Ok      = "[OK] Applied preset: 5 min light sleep / 60 min deep 2.4G sleep!"
        Preset3_30Ok      = "[OK] Applied preset: 3 min light sleep / 30 min deep 2.4G sleep!"
        ToggledSpeedOkFmt = "[OK] Smart SpeedX updated: {0}"
        ErrPrefix         = "[Error] {0}"
    }
    ru = @{
        NeverFmt          = "Никогда (Never / {0})"
        ZeroBroken        = "0 сек (СБИТ / МГНОВЕННЫЙ СОН!)"
        OverflowWarnFmt   = "{0} сек (~{1} мин) [>65535, выход за 16 бит!]"
        SecMinFmt         = "{0} сек (~{1} мин)"
        ClampNoteFmt      = "[i] Таймер {0} сек превышает безопасный 16-битный предел (65535 = Никогда); ограничен до 64800 сек (18 часов / 1080 мин)."
        NotFoundWarn      = "[!] Клавиатура ATK YOGO 75 / 75 PRO не найдена по USB-кабелю или 2.4G-донглу."
        AsleepOrBusyWarn  = "  [i] Донгл виден, но сама клавиатура не ответила (спит или занята открытым ATK HUB — нажмите любую клавишу или закройте ATK HUB)."
        ModeWired         = "По кабелю ({0}, PID {1})"
        ModeDongle        = "По 2.4G-донглу ({0}, PID {1})"
        DetectedHdr       = "=== Клавиатура обнаружена: {0}, прошивка v{1}.{2} ==="
        LblLightSleep     = "  Лёгкий сон (подсветка, байты 46..48) : {0}"
        LblDeepSleep      = "  Глубокий радио-сон (2.4G, байты 49..51): {0}"
        LblSmartSpeed     = "  Режим низкой задержки (Smart SpeedX)   : {0}"
        SpeedOn           = "Включён (scanDelay=0 — если после сна не реагируют клавиши, отключите через [6])"
        SpeedOff          = "Выключен (scanDelay={0}, штатный безопасный режим)"
        MissingPatcher    = "[!] Не найден скрипт патчера: {0}"
        MissingNode       = "[!] Для патча ATK HUB нужен установленный Node.js (v18+), но команда 'node' не найдена в PATH."
        ClosingAtk        = "Закрываю запущенный ATK HUB перед операцией..."
        PressEnterClose   = "Нажмите Enter для закрытия окна администратора"
        RequestingUac     = "Запрашиваю права администратора (UAC) для записи в C:\Program Files\ATK HUB..."
        ExitCodeErr       = "[!] Операция завершилась с кодом {0}"
        ErrNoKeyboard     = "Клавиатура YOGO 75 / 75 PRO не найдена!"
        WirelessWriteNote = "[i] Запись идёт по 2.4G-донглу (убедитесь, что клавиатура не спит — нажмите любую клавишу)..."
        WriteSuccess      = "[OK] Настройки успешно записаны и проверены в памяти клавиатуры!"
        VerifyLight       = "  Лёгкий сон (подсветка)   : {0}"
        VerifyDeep        = "  Глубокий радио-сон (2.4G): {0}"
        VerifyScanDelay   = "  scanDelay (Smart SpeedX) : {0}"
        BannerTitle       = "   ATK YOGO 75 / 75 PRO — Управление сном и патчем ATK HUB"
        SelectAction      = "Выберите действие:"
        Menu1             = "  [1] Задать свои таймеры сна (в минутах до 1080 = 18 ч, либо 0 = Никогда)"
        Menu2             = "  [2] Быстрый пресет: 5 мин подсветка / 60 мин глубокий сон (рекомендуется)"
        Menu3             = "  [3] Быстрый пресет: 3 мин подсветка / 30 мин глубокий сон"
        Menu4             = "  [4] Накатить патч на ATK HUB (сохранит резервную копию .orig.bak)"
        Menu5             = "  [5] Откатить патч ATK HUB (вернуть оригинальные файлы из .orig.bak)"
        Menu6             = "  [6] Переключить Smart SpeedX (scanDelay=2 штатный <-> scanDelay=0 низкая задержка)"
        MenuLang          = "  [L] Сменить язык / Switch language: Русский -> English"
        Menu0             = "  [0] Выход"
        PromptChoice      = "Ваш выбор"
        ConnectFirstErr   = "[!] Сначала подключите клавиатуру (по кабелю в режиме USB, если донгл спит)!"
        PromptLightMin    = "Лёгкий сон подсветки в минутах (1..1080, например 5, или 0 = Никогда)"
        PromptDeepMin     = "Глубокий радио-сон 2.4G в минутах (1..1080 = до 18 ч, например 60, или 0 = Никогда)"
        UpdatedOk         = "[OK] Таймеры успешно обновлены и проверены!"
        Preset5_60Ok      = "[OK] Установлено: 5 мин лёгкий сон / 60 мин глубокий радио-сон!"
        Preset3_30Ok      = "[OK] Установлено: 3 мин лёгкий сон / 30 мин глубокий радио-сон!"
        ToggledSpeedOkFmt = "[OK] Режим Smart SpeedX обновлён: {0}"
        ErrPrefix         = "[Ошибка] {0}"
    }
}

function Tr([string]$key, [object[]]$fmtArgs = @()) {
    $tmpl = $I18N[$script:CurrentLang][$key]
    if (-not $tmpl) { return $key }
    if ($fmtArgs -and $fmtArgs.Count -gt 0) {
        return ($tmpl -f $fmtArgs)
    }
    return $tmpl
}

function Normalize-SleepSec([int]$sec) {
    if ($sec -lt 0) { return -1 }
    if ($sec -eq 0 -or $sec -eq 65535 -or $sec -eq 16777215) { return 65535 }
    if ($sec -gt 64800) {
        Write-Host (Tr 'ClampNoteFmt' @($sec)) -ForegroundColor Yellow
        return 64800
    }
    return $sec
}

Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;

public class Yogo75Hid {
    [StructLayout(LayoutKind.Sequential)]
    public struct SP_DEVICE_INTERFACE_DATA {
        public int cbSize;
        public Guid InterfaceClassGuid;
        public int Flags;
        public IntPtr Reserved;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
    public struct SP_DEVICE_INTERFACE_DETAIL_DATA {
        public int cbSize;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 512)]
        public string DevicePath;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct HIDD_ATTRIBUTES {
        public int Size;
        public ushort VendorID;
        public ushort ProductID;
        public ushort VersionNumber;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct HIDP_CAPS {
        public ushort Usage;
        public ushort UsagePage;
        public ushort InputReportByteLength;
        public ushort OutputReportByteLength;
        public ushort FeatureReportByteLength;
        [MarshalAs(UnmanagedType.ByValArray, SizeConst = 17)]
        public ushort[] Reserved;
        public ushort NumberLinkCollectionNodes;
        public ushort NumberInputButtonCaps;
        public ushort NumberInputValueCaps;
        public ushort NumberInputDataIndices;
        public ushort NumberOutputButtonCaps;
        public ushort NumberOutputValueCaps;
        public ushort NumberOutputDataIndices;
        public ushort NumberFeatureButtonCaps;
        public ushort NumberFeatureValueCaps;
        public ushort NumberFeatureDataIndices;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct OVERLAPPED {
        public IntPtr Internal;
        public IntPtr InternalHigh;
        public uint Offset;
        public uint OffsetHigh;
        public IntPtr hEvent;
    }

    [DllImport("hid.dll")] static extern void HidD_GetHidGuid(out Guid hidGuid);
    [DllImport("hid.dll", SetLastError = true)] static extern bool HidD_GetAttributes(SafeFileHandle h, ref HIDD_ATTRIBUTES attr);
    [DllImport("hid.dll", SetLastError = true)] static extern bool HidD_GetPreparsedData(SafeFileHandle h, out IntPtr preparsed);
    [DllImport("hid.dll", SetLastError = true)] static extern bool HidD_FreePreparsedData(IntPtr preparsed);
    [DllImport("hid.dll")] static extern int HidP_GetCaps(IntPtr preparsed, out HIDP_CAPS caps);

    [DllImport("setupapi.dll", SetLastError = true, CharSet = CharSet.Auto)]
    static extern IntPtr SetupDiGetClassDevs(ref Guid classGuid, IntPtr enumerator, IntPtr hwndParent, uint flags);
    [DllImport("setupapi.dll", SetLastError = true)]
    static extern bool SetupDiEnumDeviceInterfaces(IntPtr devInfo, IntPtr devInfoData, ref Guid interfaceClassGuid, uint memberIndex, ref SP_DEVICE_INTERFACE_DATA devInterfaceData);
    [DllImport("setupapi.dll", SetLastError = true, CharSet = CharSet.Auto)]
    static extern bool SetupDiGetDeviceInterfaceDetail(IntPtr devInfo, ref SP_DEVICE_INTERFACE_DATA devInterfaceData, ref SP_DEVICE_INTERFACE_DETAIL_DATA detailData, uint detailSize, out uint requiredSize, IntPtr devInfoData);
    [DllImport("setupapi.dll")] static extern bool SetupDiDestroyDeviceInfoList(IntPtr devInfo);

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Auto)]
    static extern SafeFileHandle CreateFile(string fileName, uint desiredAccess, uint shareMode, IntPtr securityAttributes, uint creationDisposition, uint flagsAndAttributes, IntPtr templateFile);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool WriteFile(SafeFileHandle hFile, byte[] lpBuffer, uint nNumberOfBytesToWrite, out uint lpNumberOfBytesWritten, ref OVERLAPPED lpOverlapped);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool ReadFile(SafeFileHandle hFile, byte[] lpBuffer, uint nNumberOfBytesToRead, out uint lpNumberOfBytesRead, ref OVERLAPPED lpOverlapped);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool GetOverlappedResult(SafeFileHandle hFile, ref OVERLAPPED lpOverlapped, out uint lpNumberOfBytesTransferred, bool bWait);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern IntPtr CreateEvent(IntPtr lpEventAttributes, bool bManualReset, bool bInitialState, string lpName);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern uint WaitForSingleObject(IntPtr hHandle, uint dwMilliseconds);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool CloseHandle(IntPtr hObject);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool CancelIoEx(SafeFileHandle hFile, IntPtr lpOverlapped);

    const uint DIGCF_PRESENT = 0x02;
    const uint DIGCF_DEVICEINTERFACE = 0x10;
    const uint GENERIC_READ = 0x80000000;
    const uint GENERIC_WRITE = 0x40000000;
    const uint FILE_SHARE_READ = 0x01;
    const uint FILE_SHARE_WRITE = 0x02;
    const uint OPEN_EXISTING = 3;
    const uint FILE_FLAG_OVERLAPPED = 0x40000000;
    const uint ERROR_IO_PENDING = 997;

    public class DeviceTarget {
        public string Path;
        public ushort Pid;
        public ushort Version;
        public int InLen;
        public int OutLen;
        public bool IsWired;
    }

    public static DeviceTarget FindYogo() {
        Guid hidGuid;
        HidD_GetHidGuid(out hidGuid);
        IntPtr devInfo = SetupDiGetClassDevs(ref hidGuid, IntPtr.Zero, IntPtr.Zero, DIGCF_PRESENT | DIGCF_DEVICEINTERFACE);
        if (devInfo == IntPtr.Zero || devInfo == new IntPtr(-1)) return null;

        DeviceTarget wired = null;
        DeviceTarget dongle = null;

        try {
            uint idx = 0;
            while (true) {
                SP_DEVICE_INTERFACE_DATA ifData = new SP_DEVICE_INTERFACE_DATA();
                ifData.cbSize = Marshal.SizeOf(ifData);
                if (!SetupDiEnumDeviceInterfaces(devInfo, IntPtr.Zero, ref hidGuid, idx++, ref ifData)) break;

                SP_DEVICE_INTERFACE_DETAIL_DATA detail = new SP_DEVICE_INTERFACE_DETAIL_DATA();
                detail.cbSize = IntPtr.Size == 8 ? 8 : (4 + Marshal.SystemDefaultCharSize);
                uint reqSize;
                if (!SetupDiGetDeviceInterfaceDetail(devInfo, ref ifData, ref detail, 1024, out reqSize, IntPtr.Zero)) continue;

                using (SafeFileHandle h = CreateFile(detail.DevicePath, 0, FILE_SHARE_READ | FILE_SHARE_WRITE, IntPtr.Zero, OPEN_EXISTING, 0, IntPtr.Zero)) {
                    if (h.IsInvalid) continue;
                    HIDD_ATTRIBUTES attr = new HIDD_ATTRIBUTES();
                    attr.Size = Marshal.SizeOf(attr);
                    if (!HidD_GetAttributes(h, ref attr)) continue;
                    if (attr.VendorID != 0x373B) continue;

                    IntPtr prep;
                    if (HidD_GetPreparsedData(h, out prep)) {
                        HIDP_CAPS caps;
                        HidP_GetCaps(prep, out caps);
                        HidD_FreePreparsedData(prep);

                        if (caps.UsagePage == 0xFF60 && caps.Usage == 0x0061) {
                            if (attr.ProductID == 4507 || attr.ProductID == 4508) {
                                wired = new DeviceTarget {
                                    Path = detail.DevicePath, Pid = attr.ProductID, Version = attr.VersionNumber,
                                    InLen = caps.InputReportByteLength, OutLen = caps.OutputReportByteLength, IsWired = true
                                };
                            } else if (attr.ProductID == 4607 || attr.ProductID == 4608) {
                                dongle = new DeviceTarget {
                                    Path = detail.DevicePath, Pid = attr.ProductID, Version = attr.VersionNumber,
                                    InLen = caps.InputReportByteLength, OutLen = caps.OutputReportByteLength, IsWired = false
                                };
                            }
                        }
                    }
                }
            }
        } finally {
            SetupDiDestroyDeviceInfoList(devInfo);
        }
        return wired ?? dongle;
    }

    private static byte[] SendCmd(SafeFileHandle h, int outLen, int inLen, ref byte seq, byte cmd, ushort offset, byte len, byte[] payload) {
        byte mySeq = seq++;
        if (seq > 250) seq = 1;
        byte[] outBuf = new byte[outLen];
        outBuf[0] = 0x00;
        outBuf[1] = 0xAA;
        outBuf[2] = cmd;
        outBuf[3] = (byte)(offset & 0xFF);
        outBuf[4] = (byte)((offset >> 8) & 0xFF);
        outBuf[5] = len;
        outBuf[6] = mySeq;
        outBuf[7] = 0x00;
        outBuf[8] = 0x00;
        if (payload != null && payload.Length > 0) {
            Array.Copy(payload, 0, outBuf, 9, Math.Min(payload.Length, outLen - 9));
        }

        IntPtr evW = CreateEvent(IntPtr.Zero, true, false, null);
        try {
            OVERLAPPED ovW = new OVERLAPPED { hEvent = evW };
            uint written = 0;
            if (!WriteFile(h, outBuf, (uint)outBuf.Length, out written, ref ovW)) {
                int err = Marshal.GetLastWin32Error();
                if (err != ERROR_IO_PENDING) throw new IOException("HID write error " + err + " on cmd 0x" + cmd.ToString("X2"));
                if (WaitForSingleObject(evW, 900) != 0) {
                    CancelIoEx(h, IntPtr.Zero);
                    throw new TimeoutException("HID write timeout (keyboard asleep) on cmd 0x" + cmd.ToString("X2"));
                }
                GetOverlappedResult(h, ref ovW, out written, false);
            }
        } finally {
            CloseHandle(evW);
        }

        DateTime deadline = DateTime.UtcNow.AddMilliseconds(2200);
        while (DateTime.UtcNow < deadline) {
            byte[] inBuf = new byte[inLen];
            IntPtr evR = CreateEvent(IntPtr.Zero, true, false, null);
            try {
                OVERLAPPED ovR = new OVERLAPPED { hEvent = evR };
                uint read = 0;
                if (!ReadFile(h, inBuf, (uint)inBuf.Length, out read, ref ovR)) {
                    int err = Marshal.GetLastWin32Error();
                    if (err != ERROR_IO_PENDING) throw new IOException("HID read error " + err + " on cmd 0x" + cmd.ToString("X2"));
                    if (WaitForSingleObject(evR, 800) != 0) {
                        CancelIoEx(h, IntPtr.Zero);
                        throw new TimeoutException("HID response timeout on cmd 0x" + cmd.ToString("X2"));
                    }
                    GetOverlappedResult(h, ref ovR, out read, false);
                }
                int start = (read > 1 && inBuf[0] != 0xAA && inBuf[1] == 0xAA) ? 1 : 0;
                byte[] pkt = new byte[read - start];
                Array.Copy(inBuf, start, pkt, 0, pkt.Length);
                if (pkt.Length >= 7 && pkt[0] == 0xAA) {
                    if (pkt[2] == 0xFF) throw new Exception("Device rejected command 0x" + cmd.ToString("X2"));
                    ushort respSeq = (ushort)(pkt[5] | (pkt[6] << 8));
                    if (respSeq == mySeq || pkt[1] == cmd) return pkt;
                }
            } finally {
                CloseHandle(evR);
            }
        }
        throw new TimeoutException("No matching response received for cmd 0x" + cmd.ToString("X2"));
    }

    public static byte[] ReadConfig(DeviceTarget dev) {
        using (SafeFileHandle h = CreateFile(dev.Path, GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, IntPtr.Zero, OPEN_EXISTING, FILE_FLAG_OVERLAPPED, IntPtr.Zero)) {
            if (h.IsInvalid) throw new IOException("Failed to open HID interface (Win32 error " + Marshal.GetLastWin32Error() + ")");
            try {
                byte seq = 1;
                SendCmd(h, dev.OutLen, dev.InLen, ref seq, 16, 0, 0, null);
                byte[] cfg = new byte[64];
                int[][] chunks = new int[][] { new int[]{0, 24}, new int[]{24, 24}, new int[]{48, 16} };
                foreach (var ch in chunks) {
                    var resp = SendCmd(h, dev.OutLen, dev.InLen, ref seq, 20, (ushort)ch[0], (byte)ch[1], null);
                    Array.Copy(resp, 8, cfg, ch[0], Math.Min(ch[1], resp.Length - 8));
                }
                return cfg;
            } finally {
                CancelIoEx(h, IntPtr.Zero);
            }
        }
    }

    public static byte[] WriteSleepAndLatency(DeviceTarget dev, int sleepSec, int deepSleepSec, int lowLatency) {
        using (SafeFileHandle h = CreateFile(dev.Path, GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, IntPtr.Zero, OPEN_EXISTING, FILE_FLAG_OVERLAPPED, IntPtr.Zero)) {
            if (h.IsInvalid) throw new IOException("Failed to open HID interface (Win32 error " + Marshal.GetLastWin32Error() + ")");
            try {
                byte seq = 1;
                SendCmd(h, dev.OutLen, dev.InLen, ref seq, 16, 0, 0, null);

                // 1. Read full 64-byte config first so all user RGB/TFT/keymap settings remain untouched
                byte[] cfg = new byte[64];
                int[][] chunks = new int[][] { new int[]{0, 24}, new int[]{24, 24}, new int[]{48, 16} };
                foreach (var ch in chunks) {
                    var resp = SendCmd(h, dev.OutLen, dev.InLen, ref seq, 20, (ushort)ch[0], (byte)ch[1], null);
                    Array.Copy(resp, 8, cfg, ch[0], Math.Min(ch[1], resp.Length - 8));
                }

                if (sleepSec >= 0) {
                    cfg[46] = (byte)(sleepSec & 0xFF);
                    cfg[47] = (byte)((sleepSec >> 8) & 0xFF);
                    cfg[48] = (byte)((sleepSec >> 16) & 0xFF);
                }
                if (deepSleepSec >= 0) {
                    cfg[49] = (byte)(deepSleepSec & 0xFF);
                    cfg[50] = (byte)((deepSleepSec >> 8) & 0xFF);
                    cfg[51] = (byte)((deepSleepSec >> 16) & 0xFF);
                }
                if (lowLatency >= 0) {
                    cfg[42] = (byte)(lowLatency >= 1 ? 0 : 2);
                }

                // 2. Write back cleanly using 24/24/16 chunks (works identically on wired 65B and wireless 33B)
                SendCmd(h, dev.OutLen, dev.InLen, ref seq, 47, 0, 0, null);
                foreach (var ch in chunks) {
                    byte[] slice = new byte[ch[1]];
                    Array.Copy(cfg, ch[0], slice, 0, ch[1]);
                    SendCmd(h, dev.OutLen, dev.InLen, ref seq, 21, (ushort)ch[0], (byte)ch[1], slice);
                }

                // 3. Read back to verify onboard flash
                byte[] verify = new byte[64];
                foreach (var ch in chunks) {
                    var resp = SendCmd(h, dev.OutLen, dev.InLen, ref seq, 20, (ushort)ch[0], (byte)ch[1], null);
                    Array.Copy(resp, 8, verify, ch[0], Math.Min(ch[1], resp.Length - 8));
                }

                return verify;
            } finally {
                CancelIoEx(h, IntPtr.Zero);
            }
        }
    }
}
"@

function Format-SleepValue([int]$sec) {
    if ($sec -eq 65535 -or $sec -eq 16777215) { return (Tr 'NeverFmt' @($sec)) }
    if ($sec -eq 0) { return (Tr 'ZeroBroken') }
    $min = [math]::Round($sec / 60.0, 2)
    if ($sec -gt 65535) { return (Tr 'OverflowWarnFmt' @($sec, $min)) }
    return (Tr 'SecMinFmt' @($sec, $min))
}

function Show-KeyboardStatus {
    $dev = [Yogo75Hid]::FindYogo()
    if (-not $dev) {
        Write-Host (Tr 'NotFoundWarn') -ForegroundColor Yellow
        return $null
    }
    $modelName = if ($dev.Pid -eq 4507 -or $dev.Pid -eq 4607) { "YOGO 75 PRO" } else { "YOGO 75" }
    $modeStr = if ($dev.IsWired) { Tr 'ModeWired' @($modelName, $dev.Pid) } else { Tr 'ModeDongle' @($modelName, $dev.Pid) }
    $verHex = "{0:X4}" -f $dev.Version
    Write-Host "`n$(Tr 'DetectedHdr' @($modeStr, $verHex.Substring(0,2), $verHex.Substring(2,2)))" -ForegroundColor Cyan
    try {
        $cfg = [Yogo75Hid]::ReadConfig($dev)
        $sleep = ([int]$cfg[46]) -bor (([int]$cfg[47]) -shl 8) -bor (([int]$cfg[48]) -shl 16)
        $dsSleep = ([int]$cfg[49]) -bor (([int]$cfg[50]) -shl 8) -bor (([int]$cfg[51]) -shl 16)
        $smartSpeed = if ($cfg[42] -eq 0) { Tr 'SpeedOn' } else { Tr 'SpeedOff' @($cfg[42]) }

        Write-Host (Tr 'LblLightSleep' @((Format-SleepValue $sleep)))
        Write-Host (Tr 'LblDeepSleep' @((Format-SleepValue $dsSleep)))
        Write-Host (Tr 'LblSmartSpeed' @($smartSpeed))
    } catch {
        Write-Host (Tr 'AsleepOrBusyWarn') -ForegroundColor Yellow
    }
    return $dev
}

function Invoke-PatchTool([string]$subcmd) {
    $patchScript = Join-Path $PSScriptRoot "patch-atkhub.mjs"
    if (-not (Test-Path $patchScript)) {
        Write-Host (Tr 'MissingPatcher' @($patchScript)) -ForegroundColor Red
        return
    }
    $nodeCmd = Get-Command node -ErrorAction SilentlyContinue
    if (-not $nodeCmd) {
        if ($subcmd -ne 'status') {
            Write-Host (Tr 'MissingNode') -ForegroundColor Yellow
        }
        return
    }
    $langFlag = "--lang=$($script:CurrentLang)"
    if ($subcmd -eq 'status') {
        & node $patchScript status $langFlag
        return
    }

    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    $atkProcs = Get-Process "ATK HUB" -ErrorAction SilentlyContinue
    if ($atkProcs) {
        Write-Host (Tr 'ClosingAtk') -ForegroundColor Yellow
        $atkProcs | Stop-Process -Force
        Start-Sleep -Seconds 1
    }
    if ($isAdmin) {
        & node $patchScript $subcmd $langFlag
        if (-not $NoPause) {
            Write-Host ""
            Read-Host (Tr 'PressEnterClose') | Out-Null
        }
    } else {
        Write-Host (Tr 'RequestingUac') -ForegroundColor Yellow
        $psExe = Join-Path $PSHOME "powershell.exe"
        $selfAction = if ($subcmd -eq 'apply') { 'patch' } else { 'rollback' }
        $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Action', $selfAction, '-Lang', $script:CurrentLang)
        if ($NoPause) { $argList += '-NoPause' }
        $p = Start-Process -FilePath $psExe -ArgumentList $argList -Verb RunAs -Wait -PassThru
        if ($p.ExitCode -ne 0) {
            Write-Host (Tr 'ExitCodeErr' @($p.ExitCode)) -ForegroundColor Red
        } else {
            & node $patchScript status $langFlag
        }
    }
}

if ($SleepMin -ge 0) {
    $SleepSec = if ($SleepMin -le 0) { 65535 } else { [int][math]::Round($SleepMin * 60) }
}
if ($DeepSleepMin -ge 0) {
    $DeepSleepSec = if ($DeepSleepMin -le 0) { 65535 } else { [int][math]::Round($DeepSleepMin * 60) }
}
if ($SleepSec -ge 0) { $SleepSec = Normalize-SleepSec $SleepSec }
if ($DeepSleepSec -ge 0) { $DeepSleepSec = Normalize-SleepSec $DeepSleepSec }

if ($Action -eq 'status') {
    Show-KeyboardStatus | Out-Null
    Write-Host ""
    Invoke-PatchTool 'status'
    exit 0
}

if ($Action -eq 'set-sleep') {
    $dev = [Yogo75Hid]::FindYogo()
    if (-not $dev) { throw (Tr 'ErrNoKeyboard') }
    if (-not $dev.IsWired) {
        Write-Host (Tr 'WirelessWriteNote') -ForegroundColor Yellow
    }
    $verify = [Yogo75Hid]::WriteSleepAndLatency($dev, $SleepSec, $DeepSleepSec, $LowLatency)
    $sNew = ([int]$verify[46]) -bor (([int]$verify[47]) -shl 8) -bor (([int]$verify[48]) -shl 16)
    $dsNew = ([int]$verify[49]) -bor (([int]$verify[50]) -shl 8) -bor (([int]$verify[51]) -shl 16)
    Write-Host (Tr 'WriteSuccess') -ForegroundColor Green
    Write-Host (Tr 'VerifyLight' @((Format-SleepValue $sNew)))
    Write-Host (Tr 'VerifyDeep' @((Format-SleepValue $dsNew)))
    Write-Host (Tr 'VerifyScanDelay' @($verify[42]))
    exit 0
}

if ($Action -eq 'patch') {
    Invoke-PatchTool 'apply'
    exit 0
}

if ($Action -eq 'rollback') {
    Invoke-PatchTool 'rollback'
    exit 0
}

# Interactive Menu
while ($true) {
    Write-Host "`n================================================================" -ForegroundColor DarkCyan
    Write-Host (Tr 'BannerTitle') -ForegroundColor Cyan
    Write-Host "================================================================" -ForegroundColor DarkCyan
    Show-KeyboardStatus | Out-Null
    Write-Host ""
    Invoke-PatchTool 'status'
    Write-Host "`n$(Tr 'SelectAction')" -ForegroundColor White
    Write-Host (Tr 'Menu1')
    Write-Host (Tr 'Menu2')
    Write-Host (Tr 'Menu3')
    Write-Host (Tr 'Menu4')
    Write-Host (Tr 'Menu5')
    Write-Host (Tr 'Menu6')
    Write-Host (Tr 'MenuLang')
    Write-Host (Tr 'Menu0')
    $choice = (Read-Host "`n$(Tr 'PromptChoice')").Trim().ToUpper()

    try {
        switch ($choice) {
            '1' {
                $dev = [Yogo75Hid]::FindYogo()
                if (-not $dev) { Write-Host (Tr 'ConnectFirstErr') -ForegroundColor Red; continue }
                $in1 = (Read-Host (Tr 'PromptLightMin')) -replace ',', '.'
                $in2 = (Read-Host (Tr 'PromptDeepMin')) -replace ',', '.'
                $m1 = [double]::Parse($in1, [System.Globalization.CultureInfo]::InvariantCulture)
                $m2 = [double]::Parse($in2, [System.Globalization.CultureInfo]::InvariantCulture)
                $s1 = Normalize-SleepSec $(if ($m1 -le 0) { 65535 } else { [int][math]::Round($m1 * 60) })
                $s2 = Normalize-SleepSec $(if ($m2 -le 0) { 65535 } else { [int][math]::Round($m2 * 60) })
                [Yogo75Hid]::WriteSleepAndLatency($dev, $s1, $s2, -1) | Out-Null
                Write-Host (Tr 'UpdatedOk') -ForegroundColor Green
            }
            '2' {
                $dev = [Yogo75Hid]::FindYogo()
                if (-not $dev) { Write-Host (Tr 'ConnectFirstErr') -ForegroundColor Red; continue }
                [Yogo75Hid]::WriteSleepAndLatency($dev, 300, 3600, -1) | Out-Null
                Write-Host (Tr 'Preset5_60Ok') -ForegroundColor Green
            }
            '3' {
                $dev = [Yogo75Hid]::FindYogo()
                if (-not $dev) { Write-Host (Tr 'ConnectFirstErr') -ForegroundColor Red; continue }
                [Yogo75Hid]::WriteSleepAndLatency($dev, 180, 1800, -1) | Out-Null
                Write-Host (Tr 'Preset3_30Ok') -ForegroundColor Green
            }
            '4' { Invoke-PatchTool 'apply' }
            '5' { Invoke-PatchTool 'rollback' }
            '6' {
                $dev = [Yogo75Hid]::FindYogo()
                if (-not $dev) { Write-Host (Tr 'ConnectFirstErr') -ForegroundColor Red; continue }
                $curCfg = [Yogo75Hid]::ReadConfig($dev)
                $nextLowLatency = if ($curCfg[42] -eq 0) { 0 } else { 1 }
                $verCfg = [Yogo75Hid]::WriteSleepAndLatency($dev, -1, -1, $nextLowLatency)
                $stateStr = if ($verCfg[42] -eq 0) { Tr 'SpeedOn' } else { Tr 'SpeedOff' @($verCfg[42]) }
                Write-Host (Tr 'ToggledSpeedOkFmt' @($stateStr)) -ForegroundColor Green
            }
            'L' {
                $script:CurrentLang = if ($script:CurrentLang -eq 'ru') { 'en' } else { 'ru' }
                Set-Content -Path $LangPrefFile -Value $script:CurrentLang -Encoding ascii -NoNewline
            }
            '0' { break }
        }
    } catch {
        Write-Host (Tr 'ErrPrefix' @($_.Exception.Message)) -ForegroundColor Red
    }
}
