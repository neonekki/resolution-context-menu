@echo off
setlocal EnableExtensions EnableDelayedExpansion
set "SELF=%~f0"
set "VERSION=2.1.2"

:: ===== EDIT THIS: default resolutions (WIDTHxHEIGHT, separated by spaces) =====
set "DEFAULT=1920x1080 1728x1080 1568x1080 1440x1080 1280x960 1280x882"

:: ===== optional: Console Mode entries in the menu (1 = show, 0 = hide) =====
:: this is only the default - option [5] in the menu changes it and remembers the choice
set "CONSOLE=1"

:: ===== resolution catalog shown in the picker (Name|list) =====
set "G1=4K|3840x2160 4096x2160 3840x1600 3200x1800"
set "G2=1440p|2560x1440 3440x1440 2560x1600 2304x1440 1920x1440"
set "G3=1080p|1920x1080 1920x1200 2560x1080 1728x1080 1600x1080 1568x1080 1440x1080 1280x1080"
set "G4=Lower|1680x1050 1600x1200 1600x900 1440x900 1366x768 1280x1024 1280x960 1280x882 1280x800 1280x720 1024x768"
:: ==============================================================================

if not defined LOCALAPPDATA goto no_localappdata
set "D=%LOCALAPPDATA%\Resolution"
set "EXE=%D%\Resolution.exe"
set "K=HKCU\Software\Classes\Directory\Background\shell\Resolution"
set "S=HKCU\Software\Resolution"

if /i "%~1"=="uninstall" goto uninstall
if /i "%~1"=="mon" goto cli_mon
if /i "%~1"=="console" goto cli_console
if /i "%~1"=="method" goto cli_method
if /i "%~1"=="install" goto cli_install
if "%~1"=="" goto menu

:: ---- switch resolution: Resolution_Context_Menu_V2.bat <width> <height> ----
call :ensure
if errorlevel 1 goto fatal
start "" /wait "%EXE%" %*
exit /b %errorlevel%

:: ---- main menu ----
:menu
call :ensure
if errorlevel 1 goto fatal
call :readconsole
if "!CONSOLE!"=="1" (set "CSTATE=shown") else (set "CSTATE=hidden")
cls
echo  Resolution right-click menu (V2)
echo.
echo   [1] On      - add or update the desktop right-click menu
echo   [2] Off     - remove it from the desktop right-click menu
echo   [3] Pick    - choose resolutions from a list of popular ones
echo   [4] Reset   - go back to the default list in this file
echo   [5] Console - show or hide the Console Mode entries (now !CSTATE!)
echo   [6] Method  - choose switching method (fast/legacy)
echo   [7] Exit
echo.
choice /c 1234567 /n /m " Select: "
if errorlevel 7 goto end
if errorlevel 6 goto method_toggle
if errorlevel 5 goto console_toggle
if errorlevel 4 goto reset
if errorlevel 3 goto pick
if errorlevel 2 goto do_uninstall
if errorlevel 1 goto do_install
goto menu

:end
exit /b 0

:: ---- remembered Console Mode choice (default comes from the top of this file) ----
:readconsole
set "CVAL="
for /f "tokens=3" %%a in ('reg query "%S%" /v Console 2^>nul') do set "CVAL=%%a"
if not defined CVAL exit /b
if "!CVAL!"=="0x0" (set "CONSOLE=0") else (set "CONSOLE=1")
exit /b

:: ---- picker ----
:pick
cls
echo  Pick resolutions by number, separated by spaces (example: 4 9 15)
set /a N=0
for %%c in (1 2 3 4) do (
  if defined G%%c (
    for /f "tokens=1,2 delims=|" %%a in ("!G%%c!") do (
      echo.
      echo  %%a
      set /a C=0
      for %%r in (%%b) do call :cell %%r
      if !C! neq 0 echo.
    )
  )
)
echo.
set "SEL="
set /p "SEL= Numbers: "
if not defined SEL goto menu
set "RES="
for %%i in (%SEL%) do if defined P%%i set "RES=!RES! !P%%i!"
if not defined RES goto menu
set "RES=!RES:~1!"
reg add "%S%" /v List /t REG_SZ /d "!RES!" /f >nul
if errorlevel 1 goto registry_failed
goto do_install

:cell
set /a N+=1, C+=1
set "P!N!=%1"
set "I=[!N!]      "
set "Z=!I:~0,6!%1                    "
set "Z=!Z:~0,22!"
<nul set /p "=  !Z!"
if !C! geq 3 (echo. & set /a C=0)
exit /b

:reset
reg delete "%S%" /v List /f >nul 2>&1
goto do_install

:: ---- toggle the Console Mode menu entries ----
:console_toggle
call :readconsole
if "!CONSOLE!"=="1" (set "CONSOLE=0") else (set "CONSOLE=1")
reg add "%S%" /v Console /t REG_DWORD /d !CONSOLE! /f >nul
if errorlevel 1 goto registry_failed
echo.
if "!CONSOLE!"=="1" (echo Console Mode entries will be shown.) else (echo Console Mode entries will be hidden.)
echo Rebuilding the menu...
goto do_install

:method_toggle
call :readmethod
if "!METHOD!"=="legacy" (set "METHOD=fast") else (set "METHOD=legacy")
reg add "%S%" /v Method /t REG_SZ /d !METHOD! /f >nul
if errorlevel 1 goto registry_failed
echo.
if "!METHOD!"=="legacy" (echo Legacy driver mode selected (experimental).) else (echo Fast switching selected (default).)
echo Rebuilding the menu...
goto do_install

:readmethod
set "MVAL="
for /f "tokens=3" %%a in ('reg query "%S%" /v Method 2^>nul') do set "MVAL=%%a"
if not defined MVAL (set "METHOD=fast") else if /i "!MVAL!"=="legacy" (set "METHOD=legacy") else (set "METHOD=fast")
exit /b

:: ---- install / update ----
:do_install
call :ensure
if errorlevel 1 goto fatal
echo.
start "" /wait "%EXE%" install --default "%DEFAULT%"
if errorlevel 1 goto install_failed
if exist "%D%\install.txt" type "%D%\install.txt"
echo.
echo The right-click menu is ready. If it does not appear, close and reopen the desktop menu.
echo.
pause
exit /b 0

:cli_install
call :ensure
if errorlevel 1 goto fatal
start "" /wait "%EXE%" install --default "%DEFAULT%"
if errorlevel 1 goto install_failed
if exist "%D%\install.txt" type "%D%\install.txt"
exit /b 0

:: ---- remove the menu ----
:do_uninstall
call :ensure
if errorlevel 1 goto fatal
if exist "%D%\console.dat" (
  echo.
  echo Restoring the normal display layout first...
  start "" /wait "%EXE%" console off
)
if exist "%D%\console.dat" goto uninstall_warn
start "" /wait "%EXE%" uninstall-menu
if errorlevel 1 goto uninstall_failed
rd /s /q "%D%" >nul 2>&1
echo.
echo Resolution menu removed.
echo.
pause
exit /b 0

:uninstall_warn
echo.
echo Console Mode could not be restored automatically. The saved layout is still on disk.
choice /c YN /n /m " Remove the menu anyway? [Y/N] "
if errorlevel 2 exit /b 1
start "" /wait "%EXE%" uninstall-menu
if errorlevel 1 goto uninstall_failed
echo.
echo Resolution menu removed. The saved display state was kept in:
echo   %D%\console.dat
echo Run this file and use Console Mode Off after the display is back, then remove it again.
echo.
pause
exit /b 0

:uninstall
call :ensure
if errorlevel 1 goto fatal
if exist "%D%\console.dat" start "" /wait "%EXE%" console off
if exist "%D%\console.dat" goto uninstall_warn
start "" /wait "%EXE%" uninstall-menu
if errorlevel 1 goto uninstall_failed
rd /s /q "%D%" >nul 2>&1
echo.
echo Resolution menu removed.
exit /b 0

:: ---- command-line forwarding ----
:cli_mon
call :ensure
if errorlevel 1 goto fatal
start "" /wait "%EXE%" mon %~2
exit /b %errorlevel%

:cli_console
call :ensure
if errorlevel 1 goto fatal
start "" /wait "%EXE%" console %~2
exit /b %errorlevel%

:cli_method
call :ensure
if errorlevel 1 goto fatal
start "" /wait "%EXE%" method %~2 %~3 %~4 %~5 %~6 %~7 %~8 %~9
exit /b %errorlevel%

:: ---- helper build ----
:ensure
if not exist "%D%" md "%D%" >nul 2>&1
if not exist "%EXE%" goto compile
set "BUILT="
if exist "%D%\compiled.txt" set /p BUILT=<"%D%\compiled.txt"
if /i "!BUILT!"=="%VERSION%" exit /b 0

:compile
echo Building the display helper (first run only)...
set "ERRFILE=%D%\compile.err"
set "HELPERTMP=%D%\Resolution.tmp.exe"
if exist "%ERRFILE%" del /f /q "%ERRFILE%" >nul 2>&1
if exist "%HELPERTMP%" del /f /q "%HELPERTMP%" >nul 2>&1
where powershell.exe >nul 2>&1
if errorlevel 1 (
  echo.
  echo Windows PowerShell was not found. It is required to build the helper.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; try { $src=[IO.File]::ReadAllText($env:SELF); $open='::RESOLUTION_V2_'+'BEGIN'; $close='::RESOLUTION_V2_'+'END'; $pattern='(?s)'+[regex]::Escape($open)+'(.*?)'+[regex]::Escape($close); $m=[regex]::Match($src,$pattern); if(-not $m.Success) { throw 'Embedded helper source not found.' }; if(Test-Path -LiteralPath $env:HELPERTMP) { Remove-Item -LiteralPath $env:HELPERTMP -Force }; Add-Type -TypeDefinition $m.Groups[1].Value -OutputAssembly $env:HELPERTMP -OutputType WindowsApplication -ReferencedAssemblies 'System.dll','System.Core.dll'; Move-Item -LiteralPath $env:HELPERTMP -Destination $env:EXE -Force } catch { [IO.File]::WriteAllText($env:ERRFILE, $_.Exception.ToString()); exit 1 }"
if errorlevel 1 goto compile_failed
if not exist "%EXE%" goto compile_failed
> "%D%\compiled.txt" echo %VERSION%
echo Helper ready.
exit /b 0

:compile_failed
echo.
echo The helper could not be built. Details:
echo.
if exist "%ERRFILE%" type "%ERRFILE%"
echo.
echo Check that Windows PowerShell 5.1 is available, then run this file again.
pause
exit /b 1

:install_failed
echo.
echo The menu was not installed. Read the message box and:
echo   %D%\install.log
echo.
pause
exit /b 1

:uninstall_failed
echo.
echo The menu could not be removed. Read the message box and:
echo   %D%\install.log
echo.
pause
exit /b 1

:registry_failed
echo.
echo Could not save the setting in HKCU\Software\Resolution.
echo.
pause
exit /b 1

:no_localappdata
echo.
echo LOCALAPPDATA is not set, so there is nowhere to keep the helper.
echo.
pause
exit /b 1

:fatal
echo.
echo Setup failed.
echo.
pause
exit /b 1

exit /b 0

::RESOLUTION_V2_BEGIN
// Resolution Context Menu helper (V2)
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using Microsoft.Win32;

public static class Program
{
    const string AppName = "Resolution";
    const string Version = "2.1.2";
    const string SettingsKey = @"Software\Resolution";
    const string MenuName = "Resolution";
    const string MenuParent = @"Software\Classes\Directory\Background\shell";
    const string DefaultMenuKey = @"Software\Classes\Directory\Background\shell\Resolution";
    const string MonitorClass = "{4d36e96e-e325-11ce-bfc1-08002be10318}";

    // DEVMODE
    const int DM_POSITION = 0x00000020;
    const int DM_DISPLAYORIENTATION = 0x00000080;
    const int DM_BITSPERPEL = 0x00040000;
    const int DM_PELSWIDTH = 0x00080000;
    const int DM_PELSHEIGHT = 0x00100000;
    const int DM_DISPLAYFLAGS = 0x00200000;
    const int DM_DISPLAYFREQUENCY = 0x00400000;
    const int DM_DISPLAYFIXEDOUTPUT = 0x20000000;
    const int DM_INTERLACED = 0x00000002;
    const int ENUM_CURRENT_SETTINGS = -1;
    const int CDS_UPDATEREGISTRY = 0x00000001;

    // CCD
    const uint QDC_ALL_PATHS = 0x00000001;
    const uint QDC_ONLY_ACTIVE_PATHS = 0x00000002;
    const uint QDC_DATABASE_CURRENT = 0x00000004;
    const uint SDC_USE_SUPPLIED_DISPLAY_CONFIG = 0x00000020;
    const uint SDC_APPLY = 0x00000080;
    const uint SDC_SAVE_TO_DATABASE = 0x00000200;
    const uint SDC_ALLOW_CHANGES = 0x00000400;
    const uint SDC_USE_DATABASE_CURRENT = 0x0000000F;
    const uint SDC_TOPOLOGY_EXTEND = 0x00000004;
    const uint SDC_TOPOLOGY_INTERNAL = 0x00000001;
    const uint SDC_TOPOLOGY_CLONE = 0x00000002;
    const uint SDC_TOPOLOGY_EXTERNAL = 0x00000008;
    const uint GET_SOURCE_NAME = 1;
    const uint GET_TARGET_NAME = 2;
    const uint MODE_TYPE_SOURCE = 1;
    const uint MODE_TYPE_TARGET = 2;
    const uint MODE_IDX_INVALID = 0xFFFFFFFF;

    // SetupAPI
    const uint DIGCF_PRESENT = 0x00000002;
    const uint DIF_PROPERTYCHANGE = 0x00000012;
    const uint DICS_ENABLE = 0x00000001;
    const uint DICS_DISABLE = 0x00000002;
    const uint DICS_FLAG_GLOBAL = 0x00000001;
    const uint DN_STARTED = 0x00000008;
    const uint KEY_READ_WRITE = 0x00020019;

    static readonly IntPtr HKEY_CURRENT_USER = new IntPtr(unchecked((int)0x80000001));

    [StructLayout(LayoutKind.Sequential)]
    public struct LUID { public uint LowPart; public int HighPart; }

    [StructLayout(LayoutKind.Sequential)]
    public struct RATIONAL { public uint Numerator; public uint Denominator; }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINTL { public int x; public int y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int left; public int top; public int right; public int bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct REGION2D { public uint cx; public uint cy; }

    [StructLayout(LayoutKind.Sequential)]
    public struct PATH_SOURCE_INFO
    {
        public LUID adapterId;
        public uint id;
        public uint modeInfoIdx;
        public uint statusFlags;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct PATH_TARGET_INFO
    {
        public LUID adapterId;
        public uint id;
        public uint modeInfoIdx;
        public uint outputTechnology;
        public uint rotation;
        public uint scaling;
        public RATIONAL refreshRate;
        public uint scanLineOrdering;
        public int targetAvailable;
        public uint statusFlags;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct PATH_INFO
    {
        public PATH_SOURCE_INFO sourceInfo;
        public PATH_TARGET_INFO targetInfo;
        public uint flags;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct VIDEO_SIGNAL_INFO
    {
        public ulong pixelRate;
        public RATIONAL hSyncFreq;
        public RATIONAL vSyncFreq;
        public REGION2D activeSize;
        public REGION2D totalSize;
        public uint videoStandard;
        public uint scanLineOrdering;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct TARGET_MODE { public VIDEO_SIGNAL_INFO targetVideoSignalInfo; }

    [StructLayout(LayoutKind.Sequential)]
    public struct SOURCE_MODE
    {
        public uint width;
        public uint height;
        public uint pixelFormat;
        public POINTL position;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct DESKTOP_IMAGE_INFO
    {
        public POINTL pathSourceSize;
        public RECT desktopImageClip;
        public POINTL desktopImageOffset;
    }

    [StructLayout(LayoutKind.Explicit, Size = 64)]
    public struct MODE_INFO
    {
        [FieldOffset(0)] public uint infoType;
        [FieldOffset(4)] public uint id;
        [FieldOffset(8)] public LUID adapterId;
        [FieldOffset(16)] public TARGET_MODE targetMode;
        [FieldOffset(16)] public SOURCE_MODE sourceMode;
        [FieldOffset(16)] public DESKTOP_IMAGE_INFO desktopImageInfo;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Ansi)]
    public struct DEVMODE
    {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
        public short dmSpecVersion;
        public short dmDriverVersion;
        public short dmSize;
        public short dmDriverExtra;
        public int dmFields;
        public int dmPositionX;
        public int dmPositionY;
        public int dmDisplayOrientation;
        public int dmDisplayFixedOutput;
        public short dmColor;
        public short dmDuplex;
        public short dmYResolution;
        public short dmTTOption;
        public short dmCollate;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
        public short dmLogPixels;
        public int dmBitsPerPel;
        public int dmPelsWidth;
        public int dmPelsHeight;
        public int dmDisplayFlags;
        public int dmDisplayFrequency;
        public int dmICMMethod;
        public int dmICMIntent;
        public int dmMediaType;
        public int dmDitherType;
        public int dmReserved1;
        public int dmReserved2;
        public int dmPanningWidth;
        public int dmPanningHeight;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Ansi)]
    struct DISPLAY_DEVICE
    {
        public int cb;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceString;
        public int StateFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceID;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceKey;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct DEVICE_INFO_HEADER
    {
        public uint type;
        public uint size;
        public LUID adapterId;
        public uint id;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct SOURCE_DEVICE_NAME
    {
        public DEVICE_INFO_HEADER header;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string viewGdiDeviceName;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct TARGET_DEVICE_NAME
    {
        public DEVICE_INFO_HEADER header;
        public uint flags;
        public uint outputTechnology;
        public ushort edidManufactureId;
        public ushort edidProductCodeId;
        public uint connectorInstance;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 64)] public string monitorFriendlyDeviceName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string monitorDevicePath;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct SP_DEVINFO_DATA
    {
        public uint cbSize;
        public Guid ClassGuid;
        public uint DevInst;
        public IntPtr Reserved;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct SP_CLASSINSTALL_HEADER
    {
        public uint cbSize;
        public uint InstallFunction;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct SP_PROPCHANGE_PARAMS
    {
        public SP_CLASSINSTALL_HEADER ClassInstallHeader;
        public uint StateChange;
        public uint Scope;
        public uint HwProfile;
    }

    [DllImport("user32.dll")]
    static extern int GetDisplayConfigBufferSizes(uint flags, out uint numPathArrayElements, out uint numModeInfoArrayElements);

    [DllImport("user32.dll")]
    static extern int QueryDisplayConfig(uint flags, ref uint numPathArrayElements, [Out] PATH_INFO[] pathArray,
        ref uint numModeInfoArrayElements, [Out] MODE_INFO[] modeInfoArray, IntPtr currentTopologyId);

    [DllImport("user32.dll", EntryPoint = "SetDisplayConfig")]
    static extern int SetDisplayConfig(uint numPathArrayElements, [In] PATH_INFO[] pathArray,
        uint numModeInfoArrayElements, [In] MODE_INFO[] modeInfoArray, uint flags);

    [DllImport("user32.dll", EntryPoint = "SetDisplayConfig")]
    static extern int SetDisplayConfig(uint numPathArrayElements, IntPtr pathArray,
        uint numModeInfoArrayElements, IntPtr modeInfoArray, uint flags);

    [DllImport("user32.dll", EntryPoint = "DisplayConfigGetDeviceInfo")]
    static extern int DisplayConfigGetSourceName(ref SOURCE_DEVICE_NAME info);

    [DllImport("user32.dll", EntryPoint = "DisplayConfigGetDeviceInfo")]
    static extern int DisplayConfigGetTargetName(ref TARGET_DEVICE_NAME info);

    [DllImport("user32.dll", CharSet = CharSet.Ansi)]
    static extern bool EnumDisplaySettingsEx(string deviceName, int modeNum, ref DEVMODE devMode, int flags);

    [DllImport("user32.dll", CharSet = CharSet.Ansi, EntryPoint = "ChangeDisplaySettingsExA")]
    static extern int ChangeDisplaySettingsEx(string deviceName, ref DEVMODE devMode, IntPtr hwnd, int flags, IntPtr lParam);

    [DllImport("user32.dll", CharSet = CharSet.Ansi)]
    static extern bool EnumDisplayDevices(string device, uint devNum, ref DISPLAY_DEVICE displayDevice, uint flags);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern int MessageBoxW(IntPtr hWnd, string text, string caption, uint type);

    [DllImport("shell32.dll", EntryPoint = "SHChangeNotify")]
    static extern void SHChangeNotify(int eventId, uint flags, IntPtr item1, IntPtr item2);

    [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern int RegOpenKeyEx(IntPtr hKey, string subKey, uint options, int samDesired, out IntPtr result);

    [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern int RegRenameKey(IntPtr hKey, string subKeyName, string newKeyName);

    [DllImport("advapi32.dll")]
    static extern int RegCloseKey(IntPtr hKey);

    [DllImport("setupapi.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr SetupDiGetClassDevs(ref Guid classGuid, IntPtr enumerator, IntPtr hwndParent, uint flags);

    [DllImport("setupapi.dll", SetLastError = true)]
    static extern bool SetupDiEnumDeviceInfo(IntPtr deviceInfoSet, uint memberIndex, ref SP_DEVINFO_DATA deviceInfoData);

    [DllImport("setupapi.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool SetupDiGetDeviceInstanceId(IntPtr deviceInfoSet, ref SP_DEVINFO_DATA deviceInfoData,
        StringBuilder deviceInstanceId, int deviceInstanceIdSize, out int requiredSize);

    [DllImport("setupapi.dll", SetLastError = true)]
    static extern bool SetupDiDestroyDeviceInfoList(IntPtr deviceInfoSet);

    [DllImport("setupapi.dll", SetLastError = true)]
    static extern bool SetupDiSetClassInstallParams(IntPtr deviceInfoSet, ref SP_DEVINFO_DATA deviceInfoData,
        ref SP_PROPCHANGE_PARAMS classInstallParams, int classInstallParamsSize);

    [DllImport("setupapi.dll", SetLastError = true)]
    static extern bool SetupDiCallClassInstaller(uint installFunction, IntPtr deviceInfoSet, ref SP_DEVINFO_DATA deviceInfoData);

    [DllImport("cfgmgr32.dll")]
    static extern int CM_Get_DevNode_Status(out uint status, out uint problem, uint devInst, uint flags);

    // ---------- basic utilities ----------

    static string BaseDir
    {
        get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Resolution"); }
    }

    static string LogPath(string name) { return Path.Combine(BaseDir, name); }

    static void Log(string name, string text)
    {
        try
        {
            Directory.CreateDirectory(BaseDir);
            string path = LogPath(name);
            if (File.Exists(path) && new FileInfo(path).Length > 262144) File.Delete(path);
            File.AppendAllText(path, DateTime.Now.ToString("yyyy-MM-dd'T'HH:mm:ss") + "  " + text + "\r\n");
        }
        catch { }
    }

    static int ShowError(string message, string logName)
    {
        try
        {
            if (!string.IsNullOrEmpty(logName)) message += "\r\n\r\nLog: " + LogPath(logName);
            MessageBoxW(IntPtr.Zero, message, AppName, 0x00000010 | 0x00010000 | 0x00040000);
        }
        catch { }
        return 1;
    }

    static string ExePath
    {
        get
        {
            try { return Process.GetCurrentProcess().MainModule.FileName; }
            catch { return Assembly.GetExecutingAssembly().Location; }
        }
    }

    static object GetSetting(string name)
    {
        try
        {
            using (RegistryKey k = Registry.CurrentUser.OpenSubKey(SettingsKey, false))
            {
                if (k == null) return null;
                return k.GetValue(name);
            }
        }
        catch { return null; }
    }

    static bool ConsoleEntriesEnabled
    {
        get
        {
            object v = GetSetting("Console");
            if (v == null) return true;
            try { return Convert.ToInt32(v) != 0; } catch { return true; }
        }
    }

    static string ActiveMenuKey
    {
        get
        {
            string test = Environment.GetEnvironmentVariable("RESOLUTION_TEST_KEY");
            if (!string.IsNullOrEmpty(test)) return MenuParent + @"\" + test;
            return DefaultMenuKey;
        }
    }

    static bool IsAdministrator()
    {
        try
        {
            System.Security.Principal.WindowsIdentity id = System.Security.Principal.WindowsIdentity.GetCurrent();
            System.Security.Principal.WindowsPrincipal p = new System.Security.Principal.WindowsPrincipal(id);
            return p.IsInRole(System.Security.Principal.WindowsBuiltInRole.Administrator);
        }
        catch { return false; }
    }

    static int Main(string[] args)
    {
        try
        {
            if (args.Length == 0)
            {
                MessageBoxW(IntPtr.Zero, "Usage:\r\n  Resolution.exe <width> <height>\r\n  Resolution.exe install [--default \"list\"]\r\n  Resolution.exe console on|off|status|recover\r\n  Resolution.exe mon on|off|status\r\n  Resolution.exe method fast|legacy|status\r\n  Resolution.exe uninstall-menu\r\n  Resolution.exe refresh-labels\r\n  Resolution.exe selftest [file]\r\n  Resolution.exe info", AppName, 0x00000040);
                return 2;
            }

            string cmd = args[0].ToLowerInvariant();
            if (cmd == "install") return Install(args);
            if (cmd == "uninstall-menu") return UninstallMenu();
            if (cmd == "version")
            {
                try { File.WriteAllText(LogPath("version.txt"), Version); } catch { }
                return 0;
            }
            if (cmd == "info") return InfoCommand(args);
            if (cmd == "refresh-labels") return RefreshLabels();
            if (cmd == "method") return MethodCommand(args);
            if (cmd == "console") return ConsoleCommand(args);
            if (cmd == "mon") return MonitorCommand(args);
            if (cmd == "set") return SetCommand(args);
            if (cmd == "selftest") return SelfTest(args);

            int w, h;
            if (args.Length >= 2 && int.TryParse(args[0], out w) && int.TryParse(args[1], out h))
            {
                int disp = -1;
                if (args.Length >= 3) int.TryParse(args[2], out disp);
                return SetResolution(w, h, disp);
            }

            MessageBoxW(IntPtr.Zero, "Unknown command: " + args[0], AppName, 0x00000010);
            return 2;
        }
        catch (Exception ex)
        {
            Log("last.log", "fatal: " + ex);
            return ShowError("Unexpected error: " + ex.Message, "last.log");
        }
    }

    static int SetCommand(string[] args)
    {
        if (args.Length < 3) return ShowError("Usage: Resolution.exe set <width> <height> [displayIndex]", "last.log");
        int w, h, disp = -1;
        if (!int.TryParse(args[1], out w) || !int.TryParse(args[2], out h))
            return ShowError("Width and height must be numbers.", "last.log");
        if (args.Length >= 4) int.TryParse(args[3], out disp);
        return SetResolution(w, h, disp);
    }


    // ---------- CCD queries and resolution switching ----------

    static string Win32Text(int code)
    {
        if (code == 0) return "";
        try { return new Win32Exception(code).Message; } catch { return ""; }
    }

    static int Query(uint flags, out PATH_INFO[] paths, out MODE_INFO[] modes)
    {
        paths = null;
        modes = null;
        for (int attempt = 0; attempt < 8; attempt++)
        {
            uint pathCount, modeCount;
            int err = GetDisplayConfigBufferSizes(flags, out pathCount, out modeCount);
            if (err != 0) return err;
            PATH_INFO[] p = new PATH_INFO[pathCount];
            MODE_INFO[] m = new MODE_INFO[modeCount];
            uint gotPaths = pathCount, gotModes = modeCount;
            err = QueryDisplayConfig(flags, ref gotPaths, p, ref gotModes, m, IntPtr.Zero);
            if (err == 0)
            {
                Array.Resize(ref p, (int)gotPaths);
                Array.Resize(ref m, (int)gotModes);
                paths = p;
                modes = m;
                return 0;
            }
            if (err != 122) return err;
        }
        return 122;
    }

    static string SourceName(PATH_INFO path)
    {
        SOURCE_DEVICE_NAME name = new SOURCE_DEVICE_NAME();
        name.header.type = GET_SOURCE_NAME;
        name.header.size = (uint)Marshal.SizeOf(typeof(SOURCE_DEVICE_NAME));
        name.header.adapterId = path.sourceInfo.adapterId;
        name.header.id = path.sourceInfo.id;
        if (DisplayConfigGetSourceName(ref name) != 0) return "";
        return name.viewGdiDeviceName == null ? "" : name.viewGdiDeviceName;
    }

    static TARGET_DEVICE_NAME TargetInfo(PATH_INFO path)
    {
        TARGET_DEVICE_NAME name = new TARGET_DEVICE_NAME();
        name.header.type = GET_TARGET_NAME;
        name.header.size = (uint)Marshal.SizeOf(typeof(TARGET_DEVICE_NAME));
        name.header.adapterId = path.targetInfo.adapterId;
        name.header.id = path.targetInfo.id;
        if (DisplayConfigGetTargetName(ref name) != 0)
        {
            name.monitorFriendlyDeviceName = "";
            name.monitorDevicePath = "";
        }
        if (name.monitorFriendlyDeviceName == null) name.monitorFriendlyDeviceName = "";
        if (name.monitorDevicePath == null) name.monitorDevicePath = "";
        return name;
    }

    static string TargetPath(PATH_INFO path) { return TargetInfo(path).monitorDevicePath; }

    static string FriendlyName(PATH_INFO path)
    {
        string s = TargetInfo(path).monitorFriendlyDeviceName;
        if (string.IsNullOrEmpty(s)) s = SourceName(path);
        if (string.IsNullOrEmpty(s)) s = "display";
        return s;
    }

    static string Identity(PATH_INFO path)
    {
        string id = TargetPath(path);
        if (string.IsNullOrEmpty(id)) id = "GDI:" + SourceName(path);
        return id;
    }

    static int FindByIdentity(PATH_INFO[] paths, string id)
    {
        if (string.IsNullOrEmpty(id)) return -1;
        bool gdi = id.StartsWith("GDI:", StringComparison.OrdinalIgnoreCase);
        string name = gdi ? id.Substring(4) : "";
        for (int i = 0; i < paths.Length; i++)
        {
            if (gdi)
            {
                if (string.Equals(SourceName(paths[i]), name, StringComparison.OrdinalIgnoreCase)) return i;
            }
            else
            {
                if (string.Equals(TargetPath(paths[i]), id, StringComparison.OrdinalIgnoreCase)) return i;
            }
        }
        return -1;
    }

    static string PrimaryGdiName()
    {
        for (uint i = 0; ; i++)
        {
            DISPLAY_DEVICE dd = new DISPLAY_DEVICE();
            dd.cb = Marshal.SizeOf(typeof(DISPLAY_DEVICE));
            if (!EnumDisplayDevices(null, i, ref dd, 0)) break;
            if ((dd.StateFlags & 0x4) != 0 && (dd.StateFlags & 0x1) != 0) return dd.DeviceName;
        }
        return "";
    }

    static int FindPrimary(PATH_INFO[] paths, MODE_INFO[] modes)
    {
        string gdi = PrimaryGdiName();
        if (!string.IsNullOrEmpty(gdi))
        {
            for (int i = 0; i < paths.Length; i++)
                if (string.Equals(SourceName(paths[i]), gdi, StringComparison.OrdinalIgnoreCase)) return i;
        }
        for (int i = 0; i < paths.Length; i++)
        {
            uint idx = paths[i].sourceInfo.modeInfoIdx;
            if (idx < modes.Length && modes[idx].infoType == MODE_TYPE_SOURCE &&
                modes[idx].sourceMode.position.x == 0 && modes[idx].sourceMode.position.y == 0) return i;
        }
        return -1;
    }

    static bool TryCurrentMode(string gdi, out DEVMODE mode)
    {
        mode = new DEVMODE();
        mode.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
        if (string.IsNullOrEmpty(gdi)) return false;
        return EnumDisplaySettingsEx(gdi, ENUM_CURRENT_SETTINGS, ref mode, 0);
    }

    static string MaxHzCacheGdi = "";
    static int MaxHzCacheBpp = 32;
    static Dictionary<string, int> MaxHzAtCurrentBpp = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
    static Dictionary<string, int> MaxHzAt32Bpp = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);

    static void UpdateMax(Dictionary<string, int> map, string key, int hz)
    {
        int old;
        if (!map.TryGetValue(key, out old) || hz > old) map[key] = hz;
    }

    static void BuildMaxHzCache(string gdi)
    {
        MaxHzCacheGdi = gdi;
        MaxHzAtCurrentBpp.Clear();
        MaxHzAt32Bpp.Clear();
        DEVMODE current;
        int bpp = 32;
        if (TryCurrentMode(gdi, out current) && current.dmBitsPerPel > 0) bpp = current.dmBitsPerPel;
        MaxHzCacheBpp = bpp;
        for (int i = 0; i < 20000; i++)
        {
            DEVMODE dm = new DEVMODE();
            dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
            if (!EnumDisplaySettingsEx(gdi, i, ref dm, 0)) break;
            if ((dm.dmDisplayFlags & DM_INTERLACED) != 0) continue;
            string key = dm.dmPelsWidth + "x" + dm.dmPelsHeight;
            if (dm.dmBitsPerPel == bpp) UpdateMax(MaxHzAtCurrentBpp, key, dm.dmDisplayFrequency);
            if (dm.dmBitsPerPel == 32) UpdateMax(MaxHzAt32Bpp, key, dm.dmDisplayFrequency);
        }
    }

    static int MaxHz(string gdi, int width, int height)
    {
        if (string.IsNullOrEmpty(gdi)) return 0;
        if (!string.Equals(gdi, MaxHzCacheGdi, StringComparison.OrdinalIgnoreCase)) BuildMaxHzCache(gdi);
        string key = width + "x" + height;
        int hz;
        if (MaxHzAtCurrentBpp.TryGetValue(key, out hz)) return hz;
        if (MaxHzCacheBpp != 32 && MaxHzAt32Bpp.TryGetValue(key, out hz)) return hz;
        return 0;
    }

    static RECT GetRect(PATH_INFO path, MODE_INFO[] modes)
    {
        RECT rect = new RECT();
        uint idx = path.sourceInfo.modeInfoIdx;
        if (idx < modes.Length && modes[idx].infoType == MODE_TYPE_SOURCE)
        {
            SOURCE_MODE sm = modes[idx].sourceMode;
            rect.left = sm.position.x;
            rect.top = sm.position.y;
            rect.right = rect.left + (int)sm.width;
            rect.bottom = rect.top + (int)sm.height;
            return rect;
        }
        DEVMODE dm;
        if (TryCurrentMode(SourceName(path), out dm) && dm.dmPelsWidth > 0 && dm.dmPelsHeight > 0)
        {
            rect.left = dm.dmPositionX;
            rect.top = dm.dmPositionY;
            rect.right = rect.left + dm.dmPelsWidth;
            rect.bottom = rect.top + dm.dmPelsHeight;
        }
        return rect;
    }

    static int ApplyConfig(PATH_INFO[] paths, MODE_INFO[] modes, bool save)
    {
        uint flags = SDC_USE_SUPPLIED_DISPLAY_CONFIG | SDC_APPLY | SDC_ALLOW_CHANGES;
        if (save) flags |= SDC_SAVE_TO_DATABASE;
        return SetDisplayConfig((uint)paths.Length, paths, (uint)modes.Length, modes, flags);
    }

    struct DisplayState
    {
        public bool Found;
        public int Width;
        public int Height;
        public int TargetWidth;
        public int TargetHeight;
        public double Hz;
        public string Gdi;
    }

    static DisplayState ReadState(string identity)
    {
        DisplayState state = new DisplayState();
        PATH_INFO[] paths;
        MODE_INFO[] modes;
        if (Query(QDC_ONLY_ACTIVE_PATHS, out paths, out modes) != 0) return state;
        int i = FindByIdentity(paths, identity);
        if (i < 0) return state;
        state.Found = true;
        state.Gdi = SourceName(paths[i]);
        uint si = paths[i].sourceInfo.modeInfoIdx;
        if (si < modes.Length && modes[si].infoType == MODE_TYPE_SOURCE)
        {
            state.Width = (int)modes[si].sourceMode.width;
            state.Height = (int)modes[si].sourceMode.height;
        }
        uint ti = paths[i].targetInfo.modeInfoIdx;
        if (ti < modes.Length && modes[ti].infoType == MODE_TYPE_TARGET)
        {
            VIDEO_SIGNAL_INFO v = modes[ti].targetMode.targetVideoSignalInfo;
            state.TargetWidth = (int)v.activeSize.cx;
            state.TargetHeight = (int)v.activeSize.cy;
            if (v.vSyncFreq.Denominator != 0)
                state.Hz = (double)v.vSyncFreq.Numerator / (double)v.vSyncFreq.Denominator;
        }
        return state;
    }

    static void Reflow(PATH_INFO[] paths, MODE_INFO[] modes, int changed, int oldX, int oldY, uint oldW, uint oldH, uint newW, uint newH)
    {
        int oldRight = oldX + (int)oldW;
        int oldBottom = oldY + (int)oldH;
        int dx = (int)newW - (int)oldW;
        int dy = (int)newH - (int)oldH;
        if (dx == 0 && dy == 0) return;
        uint changedIdx = paths[changed].sourceInfo.modeInfoIdx;
        HashSet<uint> seen = new HashSet<uint>();
        for (int i = 0; i < paths.Length; i++)
        {
            if (i == changed) continue;
            uint idx = paths[i].sourceInfo.modeInfoIdx;
            if (idx >= modes.Length || modes[idx].infoType != MODE_TYPE_SOURCE) continue;
            if (idx == changedIdx) continue;
            if (!seen.Add(idx)) continue;
            int x = modes[idx].sourceMode.position.x;
            int y = modes[idx].sourceMode.position.y;
            int w = (int)modes[idx].sourceMode.width;
            int h = (int)modes[idx].sourceMode.height;
            bool toRight = x >= oldRight && y < oldBottom && (y + h) > oldY;
            bool below = y >= oldBottom && x < oldRight && (x + w) > oldX;
            if (toRight && dx != 0) modes[idx].sourceMode.position.x = x + dx;
            if (below && dy != 0) modes[idx].sourceMode.position.y = y + dy;
        }
    }

    static int SetResolution(int width, int height, int displayIndex)
    {
        const string logName = "last.log";
        Stopwatch total = Stopwatch.StartNew();
        if (width < 320 || height < 200 || width > 16384 || height > 16384)
            return ShowError("Invalid resolution: " + width + "x" + height + ".", logName);

        PATH_INFO[] paths;
        MODE_INFO[] modes;
        long queryStart = total.ElapsedMilliseconds;
        int err = Query(QDC_ONLY_ACTIVE_PATHS, out paths, out modes);
        long queryMs = total.ElapsedMilliseconds - queryStart;
        if (err != 0)
        {
            Log(logName, "query failed: " + err + " " + Win32Text(err));
            return ShowError("Could not read the display configuration (Windows error " + err + ").", logName);
        }
        if (paths.Length == 0) return ShowError("No active displays were found.", logName);

        int pi = displayIndex >= 0 ? displayIndex : FindPrimary(paths, modes);
        if (pi < 0 || pi >= paths.Length) return ShowError("Could not identify the display to change.", logName);

        string identity = Identity(paths[pi]);
        string gdi = SourceName(paths[pi]);
        string friendly = FriendlyName(paths[pi]);
        uint si = paths[pi].sourceInfo.modeInfoIdx;
        if (si >= modes.Length || modes[si].infoType != MODE_TYPE_SOURCE)
            return ShowError("Could not read the current mode of " + friendly + ".", logName);

        SOURCE_MODE currentSource = modes[si].sourceMode;
        int oldW = (int)currentSource.width;
        int oldH = (int)currentSource.height;
        int oldX = currentSource.position.x;
        int oldY = currentSource.position.y;

        int targetW = 0, targetH = 0;
        double targetHz = 0;
        uint ti = paths[pi].targetInfo.modeInfoIdx;
        if (ti < modes.Length && modes[ti].infoType == MODE_TYPE_TARGET)
        {
            VIDEO_SIGNAL_INFO v = modes[ti].targetMode.targetVideoSignalInfo;
            targetW = (int)v.activeSize.cx;
            targetH = (int)v.activeSize.cy;
            if (v.vSyncFreq.Denominator != 0)
                targetHz = (double)v.vSyncFreq.Numerator / (double)v.vSyncFreq.Denominator;
        }

        if (oldW == width && oldH == height)
        {
            Log(logName, friendly + " is already " + width + "x" + height + "; nothing to do.");
            return 0;
        }

        long maxStart = total.ElapsedMilliseconds;
        int maxHz = MaxHz(gdi, width, height);
        long maxMs = total.ElapsedMilliseconds - maxStart;
        if (maxHz <= 0)
        {
            Log(logName, "unsupported: " + width + "x" + height + " on " + friendly + " (" + gdi + ")");
            return ShowError("Could not switch to " + width + "x" + height + ".\r\n\r\n" +
                friendly + " does not offer " + width + "x" + height + ".\r\n" +
                "If this is a custom resolution, create it in your GPU control panel (NVIDIA / AMD / Intel) first.", logName);
        }

        // Fast method (default): if the monitor's current target timing can host this
        // size, only the desktop surface changes. Windows 10/11 Settings does the same,
        // so other displays do not retrain. Legacy mode skips this and forces a
        // driver-level mode set, matching the original V1 behavior.
        string method = SwitchingMethod;
        // While Console Mode is on, the active topology is temporary. Saving a
        // resolution change then would also save that reduced topology and bring
        // back the boot problem this mode is supposed to avoid.
        bool consoleActive = ConsoleStatus() == 1;
        bool useVirtual = method == "fast" && targetW > 0 && targetH > 0 &&
                          width <= targetW && height <= targetH &&
                          targetHz + 0.5 >= (double)maxHz;

        Log(logName, "target " + width + "x" + height + " on " + friendly + " [" + gdi + "]" +
            "; current " + oldW + "x" + oldH + " at " + oldX + "," + oldY +
            "; target mode " + targetW + "x" + targetH + "@" + Math.Round(targetHz, 2) +
            "; maxHz " + maxHz + "; virtual=" + useVirtual + "; method=" + method +
            "; console=" + consoleActive +
            "; query=" + queryMs + "ms max=" + maxMs + "ms");

        if (useVirtual)
        {
            MODE_INFO[] newModes = (MODE_INFO[])modes.Clone();
            newModes[si].sourceMode.width = (uint)width;
            newModes[si].sourceMode.height = (uint)height;
            Reflow(paths, newModes, pi, oldX, oldY, (uint)oldW, (uint)oldH, (uint)width, (uint)height);

            for (int attempt = 0; attempt < 2; attempt++)
            {
                if (attempt > 0) Thread.Sleep(250);
                long applyStart = total.ElapsedMilliseconds;
                err = ApplyConfig(paths, newModes, !consoleActive);
                long applyMs = total.ElapsedMilliseconds - applyStart;
                Log(logName, "virtual set attempt " + attempt + " -> " + err + " " + Win32Text(err) + " apply=" + applyMs + "ms");
                if (err == 0)
                {
                    Thread.Sleep(80);
                    DisplayState check = ReadState(identity);
                    if (check.Found && check.Width == width && check.Height == height)
                    {
                        long startup = 0;
                        try { startup = (long)(DateTime.Now - Process.GetCurrentProcess().StartTime).TotalMilliseconds; } catch { }
                        Log(logName, "virtual success: " + width + "x" + height +
                            "; target now " + check.TargetWidth + "x" + check.TargetHeight + "@" + Math.Round(check.Hz, 2) +
                            "; total=" + total.ElapsedMilliseconds + "ms process=" + startup + "ms");
                        return 0;
                    }
                    Log(logName, "virtual read-back mismatch: found=" + check.Found + " " + check.Width + "x" + check.Height);
                }
            }
            Log(logName, "virtual change failed; trying a driver mode change");
        }

        // Driver-level path. It changes the monitor timing, so it is expected to blink.
        // Used when the legacy method is selected, or when the fast path cannot
        // produce the requested mode.
        int fallback = LegacySet(gdi, width, height, identity, logName);
        if (fallback == 0) return 0;
        return ShowError("Could not switch to " + width + "x" + height + ".\r\n\r\n" +
            "The display driver did not accept the mode. If this is a custom resolution, create it in your GPU control panel (NVIDIA / AMD / Intel) first.", logName);
    }

    static int LegacySet(string gdi, int width, int height, string identity, string logName)
    {
        if (string.IsNullOrEmpty(gdi)) return -1;
        DEVMODE current;
        int bpp = 32;
        if (TryCurrentMode(gdi, out current) && current.dmBitsPerPel > 0) bpp = current.dmBitsPerPel;

        DEVMODE best = new DEVMODE();
        int bestHz = 0;
        for (int i = 0; i < 20000; i++)
        {
            DEVMODE dm = new DEVMODE();
            dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
            if (!EnumDisplaySettingsEx(gdi, i, ref dm, 0)) break;
            if (dm.dmPelsWidth != width || dm.dmPelsHeight != height) continue;
            if (dm.dmBitsPerPel != bpp) continue;
            if ((dm.dmDisplayFlags & DM_INTERLACED) != 0) continue;
            if (dm.dmDisplayFrequency > bestHz)
            {
                bestHz = dm.dmDisplayFrequency;
                best = dm;
            }
        }
        if (bestHz <= 0)
        {
            Log(logName, "driver list has no " + width + "x" + height + " mode for " + gdi);
            return -1;
        }

        for (int attempt = 0; attempt < 4; attempt++)
        {
            if (attempt > 0) Thread.Sleep(450);
            DEVMODE dm = best;
            dm.dmFields = DM_PELSWIDTH | DM_PELSHEIGHT | DM_BITSPERPEL | DM_DISPLAYFREQUENCY;
            int rc = ChangeDisplaySettingsEx(gdi, ref dm, IntPtr.Zero, CDS_UPDATEREGISTRY, IntPtr.Zero);
            Log(logName, "driver set " + width + "x" + height + "@" + bestHz + " attempt " + attempt + " -> " + rc + " " + Win32Text(rc));
            if (rc == 0)
            {
                Thread.Sleep(250);
                DisplayState check = ReadState(identity);
                if (check.Found && check.Width == width && check.Height == height)
                {
                    Log(logName, "driver mode success: " + width + "x" + height + " target " + check.TargetWidth + "x" + check.TargetHeight + "@" + Math.Round(check.Hz, 2));
                    return 0;
                }
            }
        }

        DEVMODE noHz = best;
        noHz.dmFields = DM_PELSWIDTH | DM_PELSHEIGHT | DM_BITSPERPEL;
        int rc2 = ChangeDisplaySettingsEx(gdi, ref noHz, IntPtr.Zero, CDS_UPDATEREGISTRY, IntPtr.Zero);
        Log(logName, "driver set without Hz -> " + rc2 + " " + Win32Text(rc2));
        if (rc2 == 0)
        {
            Thread.Sleep(250);
            DisplayState check = ReadState(identity);
            if (check.Found && check.Width == width && check.Height == height) return 0;
        }
        return -1;
    }

    static int SelfTest(string[] args)
    {
        string outPath = args.Length >= 2 ? args[1] : LogPath("selftest.txt");
        StringBuilder sb = new StringBuilder();
        try
        {
            sb.AppendLine("exe=" + ExePath);
            sb.AppendLine("admin=" + IsAdministrator());
            sb.AppendLine("monitorsOn=" + GetMonitorState());
            sb.AppendLine("consoleMode=" + ConsoleStatus());
            sb.AppendLine("method=" + SwitchingMethod);
            sb.AppendLine("primaryGdi=" + PrimaryGdiName());
            PATH_INFO[] paths;
            MODE_INFO[] modes;
            int err = Query(QDC_ONLY_ACTIVE_PATHS, out paths, out modes);
            sb.AppendLine("query=" + err + " paths=" + (paths == null ? 0 : paths.Length) + " modes=" + (modes == null ? 0 : modes.Length));
            if (err == 0)
            {
                for (int i = 0; i < paths.Length; i++)
                {
                    string identity = Identity(paths[i]);
                    DisplayState st = ReadState(identity);
                    TARGET_DEVICE_NAME t = TargetInfo(paths[i]);
                    sb.AppendLine("path[" + i + "] gdi=" + SourceName(paths[i]) +
                        " name=" + t.monitorFriendlyDeviceName +
                        " active=" + ((paths[i].flags & 1) != 0) +
                        " srcIdx=" + paths[i].sourceInfo.modeInfoIdx +
                        " tgtIdx=" + paths[i].targetInfo.modeInfoIdx +
                        " refresh=" + paths[i].targetInfo.refreshRate.Numerator + "/" + paths[i].targetInfo.refreshRate.Denominator);
                    sb.AppendLine("  id=" + identity);
                    sb.AppendLine("  state=" + st.Found + " " + st.Width + "x" + st.Height +
                        " target=" + st.TargetWidth + "x" + st.TargetHeight + "@" + Math.Round(st.Hz, 2));
                    DEVMODE cur;
                    if (TryCurrentMode(SourceName(paths[i]), out cur))
                        sb.AppendLine("  devmode=" + cur.dmPelsWidth + "x" + cur.dmPelsHeight + "@" + cur.dmDisplayFrequency +
                            " pos=" + cur.dmPositionX + "," + cur.dmPositionY + " bpp=" + cur.dmBitsPerPel);
                    string gdi = SourceName(paths[i]);
                    string[] test = new string[] { "1920x1080", "1728x1080", "1440x1080", "1280x960", "2560x1440", "3840x2160" };
                    for (int k = 0; k < test.Length; k++)
                    {
                        int w = int.Parse(test[k].Split('x')[0]);
                        int h = int.Parse(test[k].Split('x')[1]);
                        sb.AppendLine("  maxHz " + test[k] + "=" + MaxHz(gdi, w, h));
                    }
                }
            }
            File.WriteAllText(outPath, sb.ToString(), Encoding.UTF8);
            return 0;
        }
        catch (Exception ex)
        {
            sb.AppendLine("ERROR: " + ex);
            try { File.WriteAllText(outPath, sb.ToString(), Encoding.UTF8); } catch { }
            return 1;
        }
    }

    // ---------- menu installation ----------

    struct ResolutionSpec
    {
        public int Width;
        public int Height;
    }

    struct IconSet
    {
        public string Display;
        public string Monitor;
        public string Console;
    }

    static List<ResolutionSpec> ParseResolutions(string list, out List<string> rejected)
    {
        List<ResolutionSpec> result = new List<ResolutionSpec>();
        HashSet<string> seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        rejected = new List<string>();
        if (string.IsNullOrEmpty(list)) return result;
        string[] parts = list.Split(new char[] { ' ', '\t', '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
        for (int i = 0; i < parts.Length; i++)
        {
            string token = parts[i].Trim();
            int x = token.IndexOf('x');
            if (x < 0) x = token.IndexOf('X');
            int w, h;
            if (x <= 0 || x >= token.Length - 1 ||
                !int.TryParse(token.Substring(0, x), out w) ||
                !int.TryParse(token.Substring(x + 1), out h) ||
                w < 320 || h < 200 || w > 16384 || h > 16384)
            {
                rejected.Add(token);
                continue;
            }
            string key = w + "x" + h;
            if (seen.Add(key)) result.Add(new ResolutionSpec { Width = w, Height = h });
        }
        return result;
    }

    static string JoinResolutions(List<ResolutionSpec> list)
    {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < list.Count; i++)
        {
            if (i > 0) sb.Append(' ');
            sb.Append(list[i].Width).Append('x').Append(list[i].Height);
        }
        return sb.ToString();
    }

    static string ReadString(RegistryKey key, string name)
    {
        try
        {
            if (key == null) return "";
            object v = key.GetValue(name);
            return v == null ? "" : v.ToString();
        }
        catch { return ""; }
    }

    static string NormalizeIcon(string value, string fallback)
    {
        if (value == null) value = "";
        value = value.Trim().Trim('"');
        if (value.StartsWith("@")) value = value.Substring(1);
        int z = value.IndexOf('\0');
        if (z >= 0) value = value.Substring(0, z);
        int pipe = value.IndexOf('|');
        if (pipe >= 0) value = value.Substring(0, pipe);
        if (value.Length == 0)
        {
            if (!string.IsNullOrEmpty(fallback)) return NormalizeIcon(fallback, null);
            return "";
        }
        int comma = value.LastIndexOf(',');
        string file = comma > 0 ? value.Substring(0, comma).Trim() : value.Trim();
        string indexText = comma > 0 ? value.Substring(comma + 1).Trim() : "0";
        int index;
        if (!int.TryParse(indexText, out index)) index = 0;
        file = Environment.ExpandEnvironmentVariables(file);
        if (!Path.IsPathRooted(file))
            file = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), file);
        if (!File.Exists(file))
        {
            if (!string.IsNullOrEmpty(fallback) && !string.Equals(value, fallback, StringComparison.OrdinalIgnoreCase))
                return NormalizeIcon(fallback, null);
            return "";
        }
        return file + "," + index;
    }

    static IconSet GetIcons()
    {
        IconSet icons = new IconSet();
        string display = "";
        try
        {
            using (RegistryKey k = Registry.LocalMachine.OpenSubKey(@"SOFTWARE\Classes\DesktopBackground\Shell\Display", false))
                display = ReadString(k, "Icon");
        }
        catch { }
        icons.Display = NormalizeIcon(display, @"%SystemRoot%\System32\display.dll,-1");
        if (icons.Display.Length == 0) icons.Display = @"%SystemRoot%\System32\display.dll,-1";

        string monitor = "";
        try
        {
            using (RegistryKey k = Registry.LocalMachine.OpenSubKey(@"SYSTEM\CurrentControlSet\Control\Class\" + MonitorClass, false))
            {
                if (k != null)
                {
                    object v = k.GetValue("IconPath");
                    string[] multi = v as string[];
                    if (multi != null)
                    {
                        for (int i = 0; i < multi.Length && monitor.Length == 0; i++)
                            if (!string.IsNullOrEmpty(multi[i])) monitor = multi[i];
                    }
                    else if (v != null) monitor = v.ToString();
                    if (monitor.Length == 0) monitor = ReadString(k, "Icon");
                }
            }
        }
        catch { }
        if (monitor.StartsWith("-")) monitor = @"%SystemRoot%\System32\setupapi.dll," + monitor.TrimStart('-');
        icons.Monitor = NormalizeIcon(monitor, @"%SystemRoot%\System32\imageres.dll,-109");
        if (icons.Monitor.Length == 0) icons.Monitor = @"%SystemRoot%\System32\imageres.dll,-109";

        string console = NormalizeIcon(@"%SystemRoot%\System32\joy.cpl,0", null);
        icons.Console = console.Length > 0 ? console : icons.Monitor;
        return icons;
    }

    static void AddVerb(RegistryKey shell, string name, string caption, string icon, string command)
    {
        using (RegistryKey verb = shell.CreateSubKey(name))
        {
            verb.SetValue("", caption, RegistryValueKind.String);
            verb.SetValue("MUIVerb", caption, RegistryValueKind.String);
            if (!string.IsNullOrEmpty(icon)) verb.SetValue("Icon", icon, RegistryValueKind.ExpandString);
            if (!string.IsNullOrEmpty(command))
            {
                using (RegistryKey c = verb.CreateSubKey("command"))
                    c.SetValue("", command, RegistryValueKind.String);
            }
        }
    }

    static void SetVerbFlags(RegistryKey shell, string name, int flags)
    {
        using (RegistryKey verb = shell.OpenSubKey(name, true))
        {
            if (verb != null) verb.SetValue("CommandFlags", flags, RegistryValueKind.DWord);
        }
    }

    static void UpdateVerbCaption(RegistryKey shell, string name, string caption)
    {
        using (RegistryKey verb = shell.OpenSubKey(name, true))
        {
            if (verb == null) return;
            verb.SetValue("", caption, RegistryValueKind.String);
            verb.SetValue("MUIVerb", caption, RegistryValueKind.String);
        }
    }

    static void CopyKeyValues(RegistryKey source, RegistryKey destination)
    {
        string[] names = source.GetValueNames();
        for (int i = 0; i < names.Length; i++)
        {
            string name = names[i];
            object value = source.GetValue(name);
            if (value == null) continue;
            destination.SetValue(name, value, source.GetValueKind(name));
        }
        string[] subs = source.GetSubKeyNames();
        for (int i = 0; i < subs.Length; i++)
        {
            using (RegistryKey s = source.OpenSubKey(subs[i], false))
            using (RegistryKey d = destination.CreateSubKey(subs[i]))
                CopyKeyValues(s, d);
        }
    }

    static bool RenameKey(string parentPath, string oldName, string newName)
    {
        IntPtr parent;
        int rc = RegOpenKeyEx(HKEY_CURRENT_USER, parentPath, 0, unchecked((int)KEY_READ_WRITE), out parent);
        if (rc != 0) return false;
        try { return RegRenameKey(parent, oldName, newName) == 0; }
        finally { RegCloseKey(parent); }
    }

    static void SetSetting(string name, object value)
    {
        using (RegistryKey key = Registry.CurrentUser.CreateSubKey(SettingsKey))
            key.SetValue(name, value);
    }

    static string SwitchingMethod
    {
        get
        {
            object v = GetSetting("Method");
            if (v == null) return "fast";
            return string.Equals(v.ToString(), "legacy", StringComparison.OrdinalIgnoreCase) ? "legacy" : "fast";
        }
    }

    static int MethodCommand(string[] args)
    {
        string action = args.Length >= 2 ? args[1].ToLowerInvariant() : "status";
        if (action == "status")
        {
            try { File.WriteAllText(LogPath("method.txt"), SwitchingMethod); } catch { }
            return 0;
        }
        if (action != "fast" && action != "legacy")
            return ShowError("Usage: Resolution.exe method fast|legacy|status", "install.log");
        SetSetting("Method", action);
        Log("install.log", "switching method set to " + action + (action == "legacy" ? " (experimental)" : " (default)"));
        RefreshLabels();
        return 0;
    }

    static int Install(string[] args)
    {
        const string logName = "install.log";
        string defaultList = null;
        for (int i = 1; i < args.Length; i++)
        {
            if (string.Equals(args[i], "--default", StringComparison.OrdinalIgnoreCase) && i + 1 < args.Length)
            {
                defaultList = args[i + 1];
                i++;
            }
        }

        // Remember the list from the .bat file so menu-click commands can rebuild
        // the labels later without needing to know the .bat path.
        if (!string.IsNullOrEmpty(defaultList)) SetSetting("Default", defaultList);

        string list = "";
        object storedList = GetSetting("List");
        if (storedList != null && !string.IsNullOrEmpty(storedList.ToString()))
            list = storedList.ToString();
        else if (!string.IsNullOrEmpty(defaultList))
            list = defaultList;
        else
        {
            object storedDefault = GetSetting("Default");
            if (storedDefault != null) list = storedDefault.ToString();
        }
        if (string.IsNullOrEmpty(list))
            return ShowError("No resolution list is saved.\r\n\r\nUse option [4] Reset in the installer to restore the default list.", logName);

        List<string> rejected;
        List<ResolutionSpec> resolutions = ParseResolutions(list, out rejected);
        if (resolutions.Count == 0)
            return ShowError("The resolution list contains no valid entries.\r\n\r\n" + list + "\r\n\r\nUse option [4] Reset in the installer to restore the default list.", logName);
        if (resolutions.Count > 100)
        {
            rejected.Add("(" + (resolutions.Count - 100) + " extra entries ignored)");
            resolutions.RemoveRange(100, resolutions.Count - 100);
        }

        IconSet icons = GetIcons();
        string gdi = PrimaryGdiName();
        if (gdi.Length == 0)
        {
            PATH_INFO[] pp;
            MODE_INFO[] mm;
            if (Query(QDC_ONLY_ACTIVE_PATHS, out pp, out mm) == 0 && pp.Length > 0) gdi = SourceName(pp[0]);
        }

        bool showConsole = ConsoleEntriesEnabled;
        bool monitorOn = GetMonitorState();
        bool consoleOn = ConsoleStatus() == 1;
        bool fastMethod = SwitchingMethod == "fast";
        string exe = ExePath;
        string key = ActiveMenuKey;
        string leaf = key.Substring(key.LastIndexOf('\\') + 1);
        string tempKey = key + "New";
        string tempLeaf = leaf + "New";

        try { Registry.CurrentUser.DeleteSubKeyTree(tempKey, false); } catch { }

        try
        {
            using (RegistryKey root = Registry.CurrentUser.CreateSubKey(tempKey))
            {
                root.SetValue("MUIVerb", "Resolution", RegistryValueKind.String);
                root.SetValue("SubCommands", "", RegistryValueKind.String);
                root.SetValue("Icon", icons.Display, RegistryValueKind.ExpandString);
                using (RegistryKey shell = root.CreateSubKey("shell"))
                {
                    AddVerb(shell, "001", "Monitors On" + (monitorOn ? " X" : ""), icons.Monitor, "\"" + exe + "\" mon on");
                    AddVerb(shell, "002", "Monitors Off" + (!monitorOn ? " X" : ""), icons.Monitor, "\"" + exe + "\" mon off");
                    SetVerbFlags(shell, "002", 0x40);

                    int last = 0;
                    for (int i = 0; i < resolutions.Count; i++)
                    {
                        int idx = 101 + i;
                        int hz = MaxHz(gdi, resolutions[i].Width, resolutions[i].Height);
                        string caption = resolutions[i].Width + "x" + resolutions[i].Height;
                        if (hz > 0) caption += " @ " + hz + "Hz";
                        AddVerb(shell, idx.ToString(), caption, null, "\"" + exe + "\" " + resolutions[i].Width + " " + resolutions[i].Height);
                        using (RegistryKey verb = shell.OpenSubKey(idx.ToString(), true))
                        {
                            if (verb != null)
                                verb.SetValue("Res", resolutions[i].Width + "x" + resolutions[i].Height, RegistryValueKind.String);
                        }
                        last = idx;
                    }
                    if (showConsole)
                    {
                        if (last > 0) SetVerbFlags(shell, last.ToString(), 0x40);
                        AddVerb(shell, "901", "Console Mode On" + (consoleOn ? " X" : ""), icons.Console, "\"" + exe + "\" console on");
                        AddVerb(shell, "902", "Console Mode Off" + (!consoleOn ? " X" : ""), icons.Console, "\"" + exe + "\" console off");
                    }
                }
            }
        }
        catch (Exception ex)
        {
            Log(logName, "build failed: " + ex);
            try { Registry.CurrentUser.DeleteSubKeyTree(tempKey, false); } catch { }
            return ShowError("Could not build the context menu.\r\n\r\n" + ex.Message, logName);
        }

        bool swapped = false;
        try
        {
            try { Registry.CurrentUser.DeleteSubKeyTree(key, false); } catch { }
            swapped = RenameKey(MenuParent, tempLeaf, leaf);
            if (!swapped)
            {
                CopyKeyTree(tempKey, key);
                try { Registry.CurrentUser.DeleteSubKeyTree(tempKey, false); } catch { }
                swapped = true;
            }
        }
        catch (Exception ex)
        {
            Log(logName, "swap failed: " + ex);
            swapped = false;
        }
        if (!swapped)
            return ShowError("Could not replace the old menu with the new one. Run Install again.\r\n\r\nSee the log for details.", logName);

        SHChangeNotify(0x08000000, 0x1000, IntPtr.Zero, IntPtr.Zero);

        StringBuilder summary = new StringBuilder();
        summary.AppendLine("Menu installed with: " + JoinResolutions(resolutions));
        if (rejected.Count > 0) summary.AppendLine("Skipped invalid entries: " + string.Join(" ", rejected.ToArray()));
        summary.AppendLine("Display icon:  " + icons.Display);
        summary.AppendLine("Monitors icon: " + icons.Monitor);
        summary.AppendLine("Console mode: " + (showConsole ? "shown" : "hidden"));
        summary.AppendLine("Switching method: " + (fastMethod ? "fast (default)" : "legacy (experimental)"));
        try { File.WriteAllText(LogPath("install.txt"), summary.ToString(), Encoding.ASCII); } catch { }
        Log(logName, "installed: " + JoinResolutions(resolutions) + " console=" + showConsole + " monitorOn=" + monitorOn + " consoleOn=" + consoleOn);
        return 0;
    }

    static void CopyKeyTree(string source, string destination)
    {
        using (RegistryKey s = Registry.CurrentUser.OpenSubKey(source, false))
        {
            if (s == null) throw new InvalidOperationException("Source key not found: " + source);
            using (RegistryKey d = Registry.CurrentUser.CreateSubKey(destination))
                CopyKeyValues(s, d);
        }
    }

    static int UninstallMenu()
    {
        const string logName = "install.log";
        try
        {
            try { Registry.CurrentUser.DeleteSubKeyTree(ActiveMenuKey, false); } catch { }
            SHChangeNotify(0x08000000, 0x1000, IntPtr.Zero, IntPtr.Zero);
            Log(logName, "menu removed");
            return 0;
        }
        catch (Exception ex)
        {
            Log(logName, "uninstall failed: " + ex);
            return ShowError("Could not remove the context menu: " + ex.Message, logName);
        }
    }

    static int RefreshLabels()
    {
        try
        {
            string key = ActiveMenuKey + @"\shell";
            using (RegistryKey shell = Registry.CurrentUser.OpenSubKey(key, true))
            {
                if (shell == null) return 0;
                bool monitorOn = GetMonitorState();
                bool consoleOn = ConsoleStatus() == 1;
                RefreshResolutionLabels(shell);
                UpdateVerbCaption(shell, "001", "Monitors On" + (monitorOn ? " X" : ""));
                UpdateVerbCaption(shell, "002", "Monitors Off" + (!monitorOn ? " X" : ""));
                if (shell.OpenSubKey("901") != null)
                {
                    UpdateVerbCaption(shell, "901", "Console Mode On" + (consoleOn ? " X" : ""));
                    UpdateVerbCaption(shell, "902", "Console Mode Off" + (!consoleOn ? " X" : ""));
                }
            }
            SHChangeNotify(0x08000000, 0x1000, IntPtr.Zero, IntPtr.Zero);
            return 0;
        }
        catch (Exception ex)
        {
            Log("install.log", "refresh labels failed: " + ex);
            return 1;
        }
    }

    // ---------- elevation, monitor power, console mode ----------

    static string LastMessage = "";
    static string LastDetail = "";

    static int Fail(string what, int code)
    {
        LastMessage = what + (code != 0 ? " (Windows error " + code + ": " + Win32Text(code) + ")" : "");
        LastDetail = LastMessage;
        return code != 0 ? code : -1;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct SHELLEXECUTEINFO
    {
        public int cbSize;
        public uint fMask;
        public IntPtr hwnd;
        [MarshalAs(UnmanagedType.LPWStr)] public string lpVerb;
        [MarshalAs(UnmanagedType.LPWStr)] public string lpFile;
        [MarshalAs(UnmanagedType.LPWStr)] public string lpParameters;
        [MarshalAs(UnmanagedType.LPWStr)] public string lpDirectory;
        public int nShow;
        public IntPtr hInstApp;
        public IntPtr lpIDList;
        [MarshalAs(UnmanagedType.LPWStr)] public string lpClass;
        public IntPtr hkeyClass;
        public uint dwHotKey;
        public IntPtr hIcon;
        public IntPtr hProcess;
    }

    [DllImport("shell32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool ShellExecuteEx(ref SHELLEXECUTEINFO info);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool GetExitCodeProcess(IntPtr process, out uint exitCode);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool CloseHandle(IntPtr handle);

    [DllImport("kernel32.dll")]
    static extern ulong GetTickCount64();

    static int RunElevated(string arguments)
    {
        SHELLEXECUTEINFO info = new SHELLEXECUTEINFO();
        info.cbSize = Marshal.SizeOf(typeof(SHELLEXECUTEINFO));
        info.fMask = 0x00000040; // SEE_MASK_NOCLOSEPROCESS
        info.lpVerb = "runas";
        info.lpFile = ExePath;
        info.lpParameters = arguments;
        info.nShow = 1;
        if (!ShellExecuteEx(ref info))
        {
            int err = Marshal.GetLastWin32Error();
            if (err == 1223)
            {
                MessageBoxW(IntPtr.Zero, "Administrator rights are required for this action.", AppName, 0x00000030 | 0x00040000);
                return 1;
            }
            return ShowError("Could not start the helper with administrator rights (Windows error " + err + ").", "last.log");
        }
        if (info.hProcess == IntPtr.Zero) return 0;
        try
        {
            uint wait = WaitForSingleObject(info.hProcess, 300000);
            uint code = 1;
            if (wait == 0) GetExitCodeProcess(info.hProcess, out code);
            return (int)code;
        }
        finally { CloseHandle(info.hProcess); }
    }

    static bool GetMonitorState()
    {
        Guid guid = new Guid(MonitorClass);
        IntPtr set = SetupDiGetClassDevs(ref guid, IntPtr.Zero, IntPtr.Zero, DIGCF_PRESENT);
        if (set == new IntPtr(-1)) return false;
        try
        {
            for (uint i = 0; ; i++)
            {
                SP_DEVINFO_DATA data = new SP_DEVINFO_DATA();
                data.cbSize = (uint)Marshal.SizeOf(typeof(SP_DEVINFO_DATA));
                if (!SetupDiEnumDeviceInfo(set, i, ref data)) break;
                uint status, problem;
                if (CM_Get_DevNode_Status(out status, out problem, data.DevInst, 0) == 0 &&
                    (status & DN_STARTED) != 0 && problem == 0) return true;
            }
        }
        finally { SetupDiDestroyDeviceInfoList(set); }
        return false;
    }

    static int SetMonitorsPnp(bool enable, out int changed, out int failed)
    {
        changed = 0;
        failed = 0;
        Guid guid = new Guid(MonitorClass);
        IntPtr set = SetupDiGetClassDevs(ref guid, IntPtr.Zero, IntPtr.Zero, DIGCF_PRESENT);
        if (set == new IntPtr(-1)) { failed = 1; return Marshal.GetLastWin32Error(); }
        int lastError = 0;
        try
        {
            for (uint i = 0; ; i++)
            {
                SP_DEVINFO_DATA data = new SP_DEVINFO_DATA();
                data.cbSize = (uint)Marshal.SizeOf(typeof(SP_DEVINFO_DATA));
                if (!SetupDiEnumDeviceInfo(set, i, ref data)) break;

                uint status, problem;
                bool started = CM_Get_DevNode_Status(out status, out problem, data.DevInst, 0) == 0 &&
                               (status & DN_STARTED) != 0 && problem == 0;
                if (enable ? started : !started) continue;

                SP_PROPCHANGE_PARAMS change = new SP_PROPCHANGE_PARAMS();
                change.ClassInstallHeader.cbSize = (uint)Marshal.SizeOf(typeof(SP_CLASSINSTALL_HEADER));
                change.ClassInstallHeader.InstallFunction = DIF_PROPERTYCHANGE;
                change.StateChange = enable ? DICS_ENABLE : DICS_DISABLE;
                change.Scope = DICS_FLAG_GLOBAL;
                change.HwProfile = 0;

                if (!SetupDiSetClassInstallParams(set, ref data, ref change, Marshal.SizeOf(typeof(SP_PROPCHANGE_PARAMS))) ||
                    !SetupDiCallClassInstaller(DIF_PROPERTYCHANGE, set, ref data))
                {
                    failed++;
                    lastError = Marshal.GetLastWin32Error();
                }
                else
                {
                    changed++;
                }
            }
        }
        finally { SetupDiDestroyDeviceInfoList(set); }
        return lastError;
    }

    static int MonitorCommand(string[] args)
    {
        if (args.Length < 2)
            return ShowError("Usage: Resolution.exe mon on|off|status", "mon.log");

        string action = args[1].ToLowerInvariant();
        if (action == "status")
        {
            try { File.WriteAllText(LogPath("monitor-status.txt"), (GetMonitorState() ? "1" : "0")); } catch { }
            return 0;
        }

        if (action == "on")
        {
            if (!GetMonitorState())
            {
                if (!IsAdministrator()) return RunElevated("mon on");
                int changed, failed;
                int err = SetMonitorsPnp(true, out changed, out failed);
                Thread.Sleep(700);
                Log("mon.log", "on  enabled=" + changed + " failed=" + failed + " err=" + err);
                if (!GetMonitorState())
                    return ShowError("Could not turn the monitors back on.\r\n\r\n" +
                        "Open Device Manager and enable the monitors under Monitors, or reboot.", "mon.log");
            }
            RefreshLabels();
            return 0;
        }

        if (action == "off")
        {
            // V1 behavior: disable every monitor device. This is persistent until
            // Monitors On is run (or the devices are enabled in Device Manager).
            if (!GetMonitorState())
            {
                LastMessage = "Monitors are already off.";
                return 1;
            }
            if (!IsAdministrator()) return RunElevated("mon off");

            int changed, failed;
            int err = SetMonitorsPnp(false, out changed, out failed);
            Thread.Sleep(500);
            Log("mon.log", "off  disabled=" + changed + " failed=" + failed + " err=" + err);
            if (!GetMonitorState())
            {
                RefreshLabels();
                return 0;
            }
            return ShowError("Windows did not turn off all monitors.\r\n\r\n" +
                "Disabled: " + changed + ", failed: " + failed +
                (err != 0 ? " (Windows error " + err + ")" : "") +
                "\r\n\r\nOpen Device Manager and disable the monitors under Monitors.", "mon.log");
        }

        return ShowError("Unknown monitor action: " + action, "mon.log");
    }

    static string ConsoleStatePath { get { return LogPath("console.dat"); } }

    const string RunOnceKey = @"Software\Microsoft\Windows\CurrentVersion\RunOnce";
    const string RunOnceValue = "ResolutionConsoleRecover";

    static void SetRunOnce()
    {
        try
        {
            using (RegistryKey key = Registry.CurrentUser.CreateSubKey(RunOnceKey))
            {
                if (key == null) return;
                key.SetValue(RunOnceValue, "\"" + ExePath + "\" console recover", RegistryValueKind.String);
            }
            Log("console.log", "runonce set: console recover");
        }
        catch (Exception ex) { Log("console.log", "runonce set failed: " + ex.Message); }
    }

    static void RemoveRunOnce()
    {
        try
        {
            using (RegistryKey key = Registry.CurrentUser.OpenSubKey(RunOnceKey, true))
            {
                if (key != null) key.DeleteValue(RunOnceValue, false);
            }
        }
        catch { }
    }

    static long BootTicks()
    {
        return DateTime.UtcNow.Ticks - (long)(GetTickCount64() * 10000UL);
    }

    static bool SameBoot(long saved)
    {
        return Math.Abs(BootTicks() - saved) < 600000000L;
    }

    static byte[] StructBytes<T>(T value) where T : struct
    {
        int size = Marshal.SizeOf(typeof(T));
        IntPtr buffer = Marshal.AllocHGlobal(size);
        try
        {
            Marshal.StructureToPtr(value, buffer, false);
            byte[] bytes = new byte[size];
            Marshal.Copy(buffer, bytes, 0, size);
            return bytes;
        }
        finally { Marshal.FreeHGlobal(buffer); }
    }

    static T StructFrom<T>(byte[] bytes) where T : struct
    {
        int size = Marshal.SizeOf(typeof(T));
        IntPtr buffer = Marshal.AllocHGlobal(size);
        try
        {
            Marshal.Copy(bytes, 0, buffer, size);
            return (T)Marshal.PtrToStructure(buffer, typeof(T));
        }
        finally { Marshal.FreeHGlobal(buffer); }
    }

    static bool SaveState(string file, string id, PATH_INFO[] paths, MODE_INFO[] modes)
    {
        try
        {
            string dir = Path.GetDirectoryName(file);
            if (!string.IsNullOrEmpty(dir)) Directory.CreateDirectory(dir);
            using (FileStream stream = new FileStream(file, FileMode.Create, FileAccess.Write, FileShare.None))
            using (BinaryWriter writer = new BinaryWriter(stream))
            {
                writer.Write("CMOD");
                writer.Write(1);
                writer.Write(BootTicks());
                writer.Write(id == null ? "" : id);
                writer.Write(paths.Length);
                writer.Write(modes.Length);
                writer.Write(Marshal.SizeOf(typeof(PATH_INFO)));
                writer.Write(Marshal.SizeOf(typeof(MODE_INFO)));
                for (int i = 0; i < paths.Length; i++) writer.Write(StructBytes(paths[i]));
                for (int i = 0; i < modes.Length; i++) writer.Write(StructBytes(modes[i]));
            }
            return true;
        }
        catch { return false; }
    }

    static bool LoadState(string file, out string id, out PATH_INFO[] paths, out MODE_INFO[] modes, out long boot)
    {
        id = "";
        paths = null;
        modes = null;
        boot = 0;
        try
        {
            if (!File.Exists(file)) return false;
            using (FileStream stream = new FileStream(file, FileMode.Open, FileAccess.Read, FileShare.Read))
            using (BinaryReader reader = new BinaryReader(stream))
            {
                if (reader.ReadString() != "CMOD") return false;
                if (reader.ReadInt32() != 1) return false;
                boot = reader.ReadInt64();
                id = reader.ReadString();
                int pathCount = reader.ReadInt32();
                int modeCount = reader.ReadInt32();
                int pathSize = reader.ReadInt32();
                int modeSize = reader.ReadInt32();
                if (pathSize != Marshal.SizeOf(typeof(PATH_INFO)) || modeSize != Marshal.SizeOf(typeof(MODE_INFO))) return false;
                if (pathCount < 0 || pathCount > 128 || modeCount < 0 || modeCount > 1024) return false;
                paths = new PATH_INFO[pathCount];
                modes = new MODE_INFO[modeCount];
                for (int i = 0; i < pathCount; i++)
                {
                    byte[] bytes = reader.ReadBytes(pathSize);
                    if (bytes.Length != pathSize) return false;
                    paths[i] = StructFrom<PATH_INFO>(bytes);
                }
                for (int i = 0; i < modeCount; i++)
                {
                    byte[] bytes = reader.ReadBytes(modeSize);
                    if (bytes.Length != modeSize) return false;
                    modes[i] = StructFrom<MODE_INFO>(bytes);
                }
            }
            return true;
        }
        catch { return false; }
    }

    static void DeleteState()
    {
        try { if (File.Exists(ConsoleStatePath)) File.Delete(ConsoleStatePath); } catch { }
    }

    static MODE_INFO[] CompactModes(PATH_INFO[] paths, MODE_INFO[] modes, out bool ok)
    {
        ok = true;
        Dictionary<uint, uint> map = new Dictionary<uint, uint>();
        List<uint> order = new List<uint>();
        for (int i = 0; i < paths.Length; i++)
        {
            uint[] indexes = new uint[] { paths[i].sourceInfo.modeInfoIdx, paths[i].targetInfo.modeInfoIdx };
            for (int k = 0; k < 2; k++)
            {
                uint index = indexes[k];
                if (index == MODE_IDX_INVALID) continue;
                if (index >= modes.Length) { ok = false; return modes; }
                if (!map.ContainsKey(index))
                {
                    map[index] = (uint)order.Count;
                    order.Add(index);
                }
            }
        }
        MODE_INFO[] compact = new MODE_INFO[order.Count];
        for (int i = 0; i < order.Count; i++) compact[i] = modes[order[i]];
        for (int i = 0; i < paths.Length; i++)
        {
            if (paths[i].sourceInfo.modeInfoIdx != MODE_IDX_INVALID)
                paths[i].sourceInfo.modeInfoIdx = map[paths[i].sourceInfo.modeInfoIdx];
            if (paths[i].targetInfo.modeInfoIdx != MODE_IDX_INVALID)
                paths[i].targetInfo.modeInfoIdx = map[paths[i].targetInfo.modeInfoIdx];
        }
        return compact;
    }

    static int ApplyConsoleConfig(PATH_INFO[] paths, MODE_INFO[] modes, bool save)
    {
        // CompactModes rewrites the mode indexes in the path array. Work on a clone
        // so a retry (or the caller) still has the original indexes.
        PATH_INFO[] working = (PATH_INFO[])paths.Clone();
        bool ok;
        MODE_INFO[] compact = CompactModes(working, modes, out ok);
        uint flags = SDC_USE_SUPPLIED_DISPLAY_CONFIG | SDC_APPLY | SDC_ALLOW_CHANGES;
        if (save) flags |= SDC_SAVE_TO_DATABASE;

        int firstError = 0;
        if (ok)
        {
            firstError = SetDisplayConfig((uint)working.Length, working, (uint)compact.Length, compact, flags);
            if (firstError == 0) return 0;
        }
        int secondError = SetDisplayConfig((uint)paths.Length, paths, (uint)modes.Length, modes, flags);
        if (secondError == 0) return 0;
        return firstError != 0 ? firstError : secondError;
    }

    static int ChooseKeep(PATH_INFO[] paths, MODE_INFO[] modes, int disable)
    {
        RECT disabledRect = GetRect(paths[disable], modes);
        long dcx = disabledRect.left + (disabledRect.right - disabledRect.left) / 2;
        long dcy = disabledRect.top + (disabledRect.bottom - disabledRect.top) / 2;
        int best = -1;
        long bestScore = long.MinValue;
        for (int i = 0; i < paths.Length; i++)
        {
            if (i == disable) continue;
            RECT rect = GetRect(paths[i], modes);
            long width = rect.right - rect.left;
            long height = rect.bottom - rect.top;
            if (width <= 0 || height <= 0) continue;
            long area = width * height;
            int landscape = width >= height ? 1 : 0;
            long cx = rect.left + width / 2;
            long cy = rect.top + height / 2;
            long distance = Math.Abs(cx - dcx) + Math.Abs(cy - dcy);
            long score = (long)landscape * 1000000000000L + area - distance;
            if (score > bestScore) { bestScore = score; best = i; }
        }
        if (best < 0)
            for (int i = 0; i < paths.Length; i++) if (i != disable) { best = i; break; }
        return best;
    }

    static PATH_INFO[] BuildRemaining(PATH_INFO[] paths, MODE_INFO[] modes, int disable, int keep, out MODE_INFO[] outModes)
    {
        RECT disabledRect = GetRect(paths[disable], modes);
        PATH_INFO[] remaining = new PATH_INFO[paths.Length - 1];
        int n = 0;
        for (int i = 0; i < paths.Length; i++) if (i != disable) remaining[n++] = paths[i];

        // Close the hole in the desktop where the disabled display used to be.
        bool[] shifted = new bool[modes.Length];
        for (int i = 0; i < remaining.Length; i++)
        {
            uint index = remaining[i].sourceInfo.modeInfoIdx;
            if (index >= modes.Length || modes[index].infoType != MODE_TYPE_SOURCE || shifted[index]) continue;
            RECT rect = GetRect(remaining[i], modes);
            if (rect.left < disabledRect.left)
                modes[index].sourceMode.position.x += (int)(disabledRect.right - disabledRect.left);
            shifted[index] = true;
        }

        // Make the chosen display the primary at 0,0.
        long shiftX = 0;
        long shiftY = 0;
        uint keepIndex = paths[keep].sourceInfo.modeInfoIdx;
        if (keepIndex < modes.Length && modes[keepIndex].infoType == MODE_TYPE_SOURCE)
        {
            shiftX = modes[keepIndex].sourceMode.position.x;
            shiftY = modes[keepIndex].sourceMode.position.y;
        }
        else
        {
            RECT keepRect = GetRect(paths[keep], modes);
            shiftX = keepRect.left;
            shiftY = keepRect.top;
        }
        bool[] moved = new bool[modes.Length];
        for (int i = 0; i < remaining.Length; i++)
        {
            uint index = remaining[i].sourceInfo.modeInfoIdx;
            if (index >= modes.Length || modes[index].infoType != MODE_TYPE_SOURCE || moved[index]) continue;
            modes[index].sourceMode.position.x -= (int)shiftX;
            modes[index].sourceMode.position.y -= (int)shiftY;
            moved[index] = true;
        }

        outModes = modes;
        return remaining;
    }

    static bool DisplayActive(string id)
    {
        for (int attempt = 0; attempt < 6; attempt++)
        {
            if (attempt > 0) Thread.Sleep(200);
            PATH_INFO[] paths;
            MODE_INFO[] modes;
            if (Query(QDC_ONLY_ACTIVE_PATHS, out paths, out modes) == 0 && FindByIdentity(paths, id) >= 0)
                return true;
        }
        return false;
    }

    static int ConsoleStatus()
    {
        try
        {
            string id;
            PATH_INFO[] savedPaths;
            MODE_INFO[] savedModes;
            long boot;
            if (!File.Exists(ConsoleStatePath)) { RemoveRunOnce(); return 0; }
            if (!LoadState(ConsoleStatePath, out id, out savedPaths, out savedModes, out boot) || string.IsNullOrEmpty(id))
            {
                DeleteState();
                RemoveRunOnce();
                return 0;
            }
            PATH_INFO[] paths;
            MODE_INFO[] modes;
            if (Query(QDC_ONLY_ACTIVE_PATHS, out paths, out modes) != 0) return 0;
            if (FindByIdentity(paths, id) >= 0)
            {
                // The disabled display is active again, so the saved state is stale.
                DeleteState();
                RemoveRunOnce();
                return 0;
            }
            return 1;
        }
        catch { return 0; }
    }

    static int ConsoleOn()
    {
        LastMessage = "";
        LastDetail = "";
        try
        {
            if (!GetMonitorState())
                return Fail("Monitors are off. Turn them on first.", 0);

            PATH_INFO[] paths;
            MODE_INFO[] modes;
            int err = Query(QDC_ONLY_ACTIVE_PATHS, out paths, out modes);
            if (err != 0) return Fail("Could not read the display configuration", err);
            if (paths.Length < 2) return Fail("Console Mode needs at least two active displays", 0);

            string savedId;
            PATH_INFO[] savedPaths;
            MODE_INFO[] savedModes;
            long boot;
            bool hasState = LoadState(ConsoleStatePath, out savedId, out savedPaths, out savedModes, out boot);
            if (hasState && string.IsNullOrEmpty(savedId)) { hasState = false; DeleteState(); }

            int savedIndex = hasState ? FindByIdentity(paths, savedId) : -1;
            int preferredDisable = savedIndex;
            if (hasState && savedIndex < 0)
            {
                LastMessage = "Console Mode is already on.";
                return 1;
            }
            if (hasState && savedIndex >= 0)
            {
                // The display that Console Mode turned off is back (manual change,
                // monitor reconnect, or a reboot). The old state is stale; fall
                // through and enter Console Mode again instead of reporting "on".
                // Keep using that same display, even if the primary has changed.
                DeleteState();
                hasState = false;
            }

            int primary = FindPrimary(paths, modes);
            if (primary < 0) return Fail("Could not identify the primary display", 0);
            int disable = preferredDisable >= 0 ? preferredDisable : primary;
            int keep = ChooseKeep(paths, modes, disable);
            if (keep < 0) return Fail("Could not choose a display to keep", 0);

            string disabledId = Identity(paths[disable]);
            if (!SaveState(ConsoleStatePath, disabledId, paths, modes))
                return Fail("Could not save the current display layout", 0);
            SetRunOnce();

            MODE_INFO[] newModes;
            PATH_INFO[] newPaths = BuildRemaining(paths, modes, disable, keep, out newModes);

            // Console Mode is a temporary layout: never save it to the Windows display
            // database. Saving it used to make the next boot come up with this display
            // powered off, and some monitors would then stop responding to detection
            // until their EDID was reset. With no save, a reboot returns to the normal
            // layout automatically.
            err = ApplyConsoleConfig(newPaths, newModes, false);
            if (err == 0)
            {
                if (!DisplayActive(disabledId))
                {
                    LastMessage = "Console Mode is on. " + FriendlyName(paths[keep]) + " is now the main display.";
                    LastDetail = LastMessage;
                    return 0;
                }
                Log("console.log", "on  read-back says the disabled display is still active");
            }
            else
            {
                Log("console.log", "on  apply failed: " + err + " " + Win32Text(err));
            }

            // One retry is enough; the driver sometimes refuses the first topology change
            // after a boot or a monitor wake.
            Thread.Sleep(350);
            err = ApplyConsoleConfig(newPaths, newModes, false);
            if (err == 0 && !DisplayActive(disabledId))
            {
                LastMessage = "Console Mode is on. " + FriendlyName(paths[keep]) + " is now the main display.";
                LastDetail = LastMessage;
                return 0;
            }

            return Fail("Could not turn off the display", err);
        }
        catch (Exception ex)
        {
            LastMessage = "Console Mode failed: " + ex.Message;
            LastDetail = ex.ToString();
            return -1;
        }
    }

    static string SourceKey(PATH_INFO path)
    {
        return path.sourceInfo.adapterId.LowPart + ":" + path.sourceInfo.adapterId.HighPart + ":" + path.sourceInfo.id;
    }

    static int RestoreSavedDisplay(string savedId, string logName)
    {
        PATH_INFO[] activePaths;
        MODE_INFO[] activeModes;
        int err = Query(QDC_ONLY_ACTIVE_PATHS, out activePaths, out activeModes);
        if (err != 0) return err;
        if (FindByIdentity(activePaths, savedId) >= 0) return 0;

        PATH_INFO[] allPaths;
        MODE_INFO[] allModes;
        err = Query(QDC_ALL_PATHS, out allPaths, out allModes);
        if (err != 0) return err;

        HashSet<string> usedSources = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        for (int i = 0; i < activePaths.Length; i++) usedSources.Add(SourceKey(activePaths[i]));

        // Pick an available path for the saved display. Prefer a source that no
        // active display is using, so the result is extended instead of cloned.
        int candidate = -1;
        int fallback = -1;
        for (int i = 0; i < allPaths.Length; i++)
        {
            if ((allPaths[i].flags & 1) != 0) continue;
            if (allPaths[i].targetInfo.targetAvailable == 0) continue;
            if (!string.Equals(TargetPath(allPaths[i]), savedId, StringComparison.OrdinalIgnoreCase)) continue;
            if (fallback < 0) fallback = i;
            if (!usedSources.Contains(SourceKey(allPaths[i]))) { candidate = i; break; }
        }
        if (candidate < 0) candidate = fallback;
        if (candidate < 0)
        {
            Log(logName, "restore  saved display has no available path");
            return -1;
        }

        PATH_INFO[] newPaths = new PATH_INFO[activePaths.Length + 1];
        Array.Copy(activePaths, newPaths, activePaths.Length);
        PATH_INFO added = allPaths[candidate];
        added.flags |= 1; // DISPLAYCONFIG_PATH_ACTIVE
        added.sourceInfo.modeInfoIdx = MODE_IDX_INVALID;
        added.targetInfo.modeInfoIdx = MODE_IDX_INVALID;
        newPaths[newPaths.Length - 1] = added;

        err = ApplyConsoleConfig(newPaths, activeModes, true);
        Log(logName, "restore  rebuilt path set (" + newPaths.Length + " paths) -> " + err + " " + Win32Text(err));
        return err;
    }

    static int SaveCurrentConfig(string logName)
    {
        PATH_INFO[] paths;
        MODE_INFO[] modes;
        int err = Query(QDC_ONLY_ACTIVE_PATHS, out paths, out modes);
        if (err != 0) return err;
        err = ApplyConsoleConfig(paths, modes, true);
        Log(logName, "restore  saved current layout -> " + err + " " + Win32Text(err));
        return err;
    }

    static int RecoverAllDisplays(string logName)
    {
        PATH_INFO[] allPaths;
        MODE_INFO[] allModes;
        int err = Query(QDC_ALL_PATHS, out allPaths, out allModes);
        if (err != 0) return err;

        Dictionary<string, bool> targets = new Dictionary<string, bool>(StringComparer.OrdinalIgnoreCase);
        for (int i = 0; i < allPaths.Length; i++)
        {
            if (allPaths[i].targetInfo.targetAvailable == 0) continue;
            string id = TargetPath(allPaths[i]);
            if (string.IsNullOrEmpty(id)) continue;
            bool active = (allPaths[i].flags & 1) != 0;
            bool wasActive;
            if (!targets.TryGetValue(id, out wasActive) || active) targets[id] = active;
        }
        int total = 0;
        int activeCount = 0;
        foreach (bool active in targets.Values) { total++; if (active) activeCount++; }
        Log(logName, "recover-all  available targets=" + total + " active=" + activeCount);
        if (activeCount >= total) return 0;

        err = SetDisplayConfig(0, IntPtr.Zero, 0, IntPtr.Zero, SDC_APPLY | SDC_TOPOLOGY_EXTEND | SDC_ALLOW_CHANGES);
        Log(logName, "recover-all  extend -> " + err + " " + Win32Text(err));
        if (err == 0)
        {
            Thread.Sleep(300);
            SaveCurrentConfig(logName);
        }
        return err;
    }

    static int RestoreConsoleLayout(string savedId, PATH_INFO[] savedPaths, MODE_INFO[] savedModes, long boot, string logName)
    {
        // The saved path data contains adapter LUIDs, which are only valid for the
        // boot they were captured in. Replaying them after a reboot always fails
        // with ERROR_INVALID_PARAMETER, so only try the exact replay in the same boot.
        if (SameBoot(boot))
        {
            int exact = ApplyConsoleConfig(savedPaths, savedModes, true);
            Log(logName, "restore  exact -> " + exact + " " + Win32Text(exact));
            if (exact == 0 && DisplayActive(savedId)) return 0;
        }
        else
        {
            Log(logName, "restore  saved layout is from a previous boot; rebuilding");
        }

        // Return from the temporary topology to the last layout saved in Windows.
        int database = SetDisplayConfig(0, IntPtr.Zero, 0, IntPtr.Zero, SDC_APPLY | SDC_USE_DATABASE_CURRENT);
        Log(logName, "restore  database current -> " + database + " " + Win32Text(database));
        if (database == 0 && DisplayActive(savedId)) return 0;

        // Add the missing display to whatever is active right now, using fresh
        // adapter/source ids from the current display configuration.
        int rebuilt = RestoreSavedDisplay(savedId, logName);
        if (rebuilt == 0 && DisplayActive(savedId)) return 0;

        // Last resort: enable every connected display in extended mode.
        int extend = SetDisplayConfig(0, IntPtr.Zero, 0, IntPtr.Zero, SDC_APPLY | SDC_TOPOLOGY_EXTEND | SDC_ALLOW_CHANGES);
        Log(logName, "restore  extend -> " + extend + " " + Win32Text(extend));
        if (extend == 0 && DisplayActive(savedId))
        {
            SaveCurrentConfig(logName);
            return 0;
        }

        return rebuilt != 0 ? rebuilt : (database != 0 ? database : extend);
    }

    static int ConsoleOff()
    {
        LastMessage = "";
        LastDetail = "";
        try
        {
            if (!File.Exists(ConsoleStatePath))
            {
                RemoveRunOnce();
                LastMessage = "Console Mode is already off.";
                return 1;
            }

            string savedId;
            PATH_INFO[] savedPaths;
            MODE_INFO[] savedModes;
            long boot;
            bool loaded = LoadState(ConsoleStatePath, out savedId, out savedPaths, out savedModes, out boot);
            if (!loaded || string.IsNullOrEmpty(savedId))
            {
                DeleteState();
                RemoveRunOnce();
                Log("console.log", "off  saved state is unreadable; enabling every connected display");
                int recover = RecoverAllDisplays("console.log");
                if (recover == 0)
                {
                    LastMessage = "Console Mode is off. All connected displays are enabled.";
                    LastDetail = LastMessage;
                    return 0;
                }
                return Fail("Could not restore the display layout", recover);
            }

            if (DisplayActive(savedId))
            {
                // The display is already active again; there is nothing to restore.
                DeleteState();
                RemoveRunOnce();
                LastMessage = "Console Mode is already off.";
                return 1;
            }

            int err = RestoreConsoleLayout(savedId, savedPaths, savedModes, boot, "console.log");
            if (DisplayActive(savedId))
            {
                SaveCurrentConfig("console.log");
                DeleteState();
                RemoveRunOnce();
                LastMessage = "Console Mode is off. Display layout restored.";
                LastDetail = LastMessage;
                return 0;
            }

            return Fail("Could not restore the display layout", err);
        }
        catch (Exception ex)
        {
            LastMessage = "Console Mode failed: " + ex.Message;
            LastDetail = ex.ToString();
            return -1;
        }
    }

    static int ConsoleRecover()
    {
        LastMessage = "";
        LastDetail = "";
        try
        {
            if (!File.Exists(ConsoleStatePath))
            {
                RemoveRunOnce();
                LastMessage = "Console Mode is already off.";
                return 0;
            }

            string savedId;
            PATH_INFO[] savedPaths;
            MODE_INFO[] savedModes;
            long boot;
            bool loaded = LoadState(ConsoleStatePath, out savedId, out savedPaths, out savedModes, out boot);
            if (!loaded || string.IsNullOrEmpty(savedId))
            {
                DeleteState();
                RemoveRunOnce();
                Log("console.log", "recover  saved state is unreadable; enabling every connected display");
                int recover = RecoverAllDisplays("console.log");
                if (recover == 0)
                {
                    LastMessage = "Console Mode ended. All connected displays are enabled.";
                    LastDetail = LastMessage;
                    return 0;
                }
                LastMessage = "Console Mode state was unreadable and the displays could not be restored.";
                LastDetail = "Windows error " + recover + ": " + Win32Text(recover);
                return 1;
            }

            if (DisplayActive(savedId))
            {
                DeleteState();
                RemoveRunOnce();
                LastMessage = "Console Mode is already off.";
                LastDetail = LastMessage;
                return 0;
            }

            int err = RestoreConsoleLayout(savedId, savedPaths, savedModes, boot, "console.log");
            if (DisplayActive(savedId))
            {
                SaveCurrentConfig("console.log");
                DeleteState();
                RemoveRunOnce();
                LastMessage = "Console Mode ended. Display layout restored.";
                LastDetail = LastMessage;
                return 0;
            }

            LastMessage = "Console Mode could not be restored automatically.";
            LastDetail = "Windows error " + err + ": " + Win32Text(err);
            return 1;
        }
        catch (Exception ex)
        {
            LastMessage = "Console Mode recovery failed: " + ex.Message;
            LastDetail = ex.ToString();
            return 1;
        }
    }

    static int ConsoleCommand(string[] args)
    {
        if (args.Length < 2)
            return ShowError("Usage: Resolution.exe console on|off|status|recover", "console.log");

        string action = args[1].ToLowerInvariant();
        if (action == "status")
        {
            try { File.WriteAllText(LogPath("console-status.txt"), ConsoleStatus().ToString()); } catch { }
            return 0;
        }

        int rc;
        if (action == "on") rc = ConsoleOn();
        else if (action == "off") rc = ConsoleOff();
        else if (action == "recover") rc = ConsoleRecover();
        else return ShowError("Unknown console action: " + action, "console.log");

        Log("console.log", action + "  " + LastMessage + "\r\n" + LastDetail);
        if (rc == 0 || rc == 1)
        {
            RefreshLabels();
            return rc;
        }
        ShowError(LastMessage, "console.log");
        return rc;
    }

    static void RefreshResolutionLabels(RegistryKey shell)
    {
        string gdi = PrimaryGdiName();
        if (string.IsNullOrEmpty(gdi))
        {
            PATH_INFO[] paths;
            MODE_INFO[] modes;
            if (Query(QDC_ONLY_ACTIVE_PATHS, out paths, out modes) == 0 && paths.Length > 0)
                gdi = SourceName(paths[0]);
        }
        if (string.IsNullOrEmpty(gdi)) return;

        string[] names = shell.GetSubKeyNames();
        for (int i = 0; i < names.Length; i++)
        {
            int index;
            if (!int.TryParse(names[i], out index) || index < 101 || index > 899) continue;
            using (RegistryKey verb = shell.OpenSubKey(names[i], true))
            {
                if (verb == null) continue;
                object value = verb.GetValue("Res");
                if (value == null) continue;
                string res = value.ToString();
                int x = res.IndexOf('x');
                int width, height;
                if (x <= 0 || !int.TryParse(res.Substring(0, x), out width) ||
                    !int.TryParse(res.Substring(x + 1), out height)) continue;
                int hz = MaxHz(gdi, width, height);
                string caption = width + "x" + height + (hz > 0 ? " @ " + hz + "Hz" : "");
                verb.SetValue("", caption, RegistryValueKind.String);
                verb.SetValue("MUIVerb", caption, RegistryValueKind.String);
            }
        }
    }

    static int InfoCommand(string[] args)
    {
        StringBuilder sb = new StringBuilder();
        try
        {
            sb.AppendLine("version=" + Version);
            sb.AppendLine("admin=" + IsAdministrator());
            sb.AppendLine("primary=" + PrimaryGdiName());
            sb.AppendLine("monitors=" + (GetMonitorState() ? "on" : "off"));
            sb.AppendLine("console=" + ConsoleStatus());
            sb.AppendLine("method=" + SwitchingMethod);
            PATH_INFO[] paths;
            MODE_INFO[] modes;
            int err = Query(QDC_ONLY_ACTIVE_PATHS, out paths, out modes);
            sb.AppendLine("query=" + err);
            if (err == 0)
            {
                for (int i = 0; i < paths.Length; i++)
                {
                    DisplayState state = ReadState(Identity(paths[i]));
                    sb.AppendLine("display[" + i + "]=" + FriendlyName(paths[i]) + " " +
                        state.Width + "x" + state.Height + " target=" + state.TargetWidth + "x" + state.TargetHeight +
                        "@" + Math.Round(state.Hz, 2) + " gdi=" + SourceName(paths[i]) + " id=" + Identity(paths[i]));
                }
            }
            File.WriteAllText(LogPath("info.txt"), sb.ToString(), Encoding.UTF8);
            return 0;
        }
        catch (Exception ex)
        {
            try { File.WriteAllText(LogPath("info.txt"), "ERROR: " + ex); } catch { }
            return 1;
        }
    }
}


::RESOLUTION_V2_END
