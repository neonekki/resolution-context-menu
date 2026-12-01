# Resolution Context Menu for Windows (V2.1.1)

Adds a **Resolution** submenu to the Windows desktop right-click menu. It switches resolution instantly, provides a one-click **Console Mode**, and can turn monitor devices on or off.

Built for multi-monitor Windows 11 setups: changing resolution uses a CCD **source-only** mode change, so the other monitors keep their signal and do not blink or re-handshake.

## Features

- Desktop right-click → **Resolution**
- Resolution entries with refresh rate, for example `1920x1080 @ 360Hz`
- Instant switching when the display's target timing can host the requested size
- **Console Mode** — turns the primary display off, makes another display primary, and restores the exact previous layout when turned off
- **Monitors On / Off** — disables or enables monitor devices in Device Manager (useful for true stretched setups)
- Installer menu to install/update, remove, pick from a catalog, reset defaults, and show/hide Console Mode entries
- Helper executable is compiled once on first run; no PowerShell or VBScript runs when a menu item is clicked
- Error dialogs and log files instead of silent failures
- Context menu is built under a temporary registry key, then swapped into place

## Requirements

- Windows 10 or Windows 11 (x64)
- Windows PowerShell 5.1 for the one-time helper build (included with Windows)
- .NET Framework 4.x
- Administrator approval (UAC) for **Monitors On/Off**
- Any custom resolution must already exist in the GPU control panel (NVIDIA / AMD / Intel)

## Install

1. Download [`Resolution_Context_Menu_V2.bat`](https://github.com/neonekki/resolution-context-menu/raw/refs/heads/main/Resolution_Context_Menu_V2.bat).
2. Double-click it.
3. Choose **[1] On**. The first run compiles the helper, which takes a few seconds.
4. Right-click the desktop → **Resolution**.

The helper is stored in `%LOCALAPPDATA%\Resolution\Resolution.exe`. The menu uses an absolute path to it, so the `.bat` can be moved or deleted after installation. Keep the `.bat` if you want to change the list or uninstall the menu.

## Installer menu

| Option | Action |
| --- | --- |
| `[1] On` | Add or update the desktop right-click menu |
| `[2] Off` | Restore Console Mode if needed, then remove the menu and helper |
| `[3] Pick` | Choose resolutions from a catalog of common sizes |
| `[4] Reset` | Remove the custom list and go back to the `DEFAULT` list in the `.bat` |
| `[5] Console` | Show or hide the Console Mode entries |
| `[6] Method` | Choose switching method: **Fast** (default, CCD source-only) or **Legacy** (experimental, driver mode set) |
| `[7] Exit` | Close the installer |

The resolution list is stored in `HKCU\Software\Resolution`. `[3] Pick` writes a `List` value; `[4] Reset` deletes it so the `DEFAULT` list from the top of the `.bat` is used again.

## Command line

```
Resolution_Context_Menu_V2.bat 1728 1080
Resolution_Context_Menu_V2.bat install
Resolution_Context_Menu_V2.bat uninstall
Resolution_Context_Menu_V2.bat mon on
Resolution_Context_Menu_V2.bat mon off
Resolution_Context_Menu_V2.bat console on
Resolution_Context_Menu_V2.bat console off
Resolution_Context_Menu_V2.bat method fast|legacy|status
```

The helper also accepts commands directly:

```
%LOCALAPPDATA%\Resolution\Resolution.exe 1920 1080
%LOCALAPPDATA%\Resolution\Resolution.exe console on|off|status
%LOCALAPPDATA%\Resolution\Resolution.exe mon on|off|status
%LOCALAPPDATA%\Resolution\Resolution.exe method fast|legacy|status
%LOCALAPPDATA%\Resolution\Resolution.exe install [--default "1920x1080 1728x1080"]
%LOCALAPPDATA%\Resolution\Resolution.exe uninstall-menu
%LOCALAPPDATA%\Resolution\Resolution.exe info
```

## Switching methods

The helper supports two resolution switching methods:

- **Fast (default)** — Uses CCD (QueryDisplayConfig / SetDisplayConfig) to change only the desktop source surface (width/height). The monitor's target timing is untouched, so other displays do not blink or retrain. This matches how Windows Settings changes resolution. Selected automatically when the current target timing can host the requested size.
- **Legacy (experimental)** — Forces a driver-level mode change via `ChangeDisplaySettingsEx`, matching the original V1 behavior. This changes the monitor's active timing and will cause a brief blink/retrain. Useful if the fast path cannot produce a specific mode, or for comparison.

The method is selected in the **installer** (option `[6] Method`), not in the context menu. The choice is persisted in `HKCU\Software\Resolution\Method` and can also be changed via:
- Command line: `Resolution_Context_Menu_V2.bat method fast|legacy|status`
- Direct helper: `%LOCALAPPDATA%\Resolution\Resolution.exe method fast|legacy|status`

## How it works

The `.bat` embeds a C# helper between `::RESOLUTION_V2_BEGIN` and `::RESOLUTION_V2_END`. On first run it extracts that source and compiles a small Windows application with `Add-Type`. Menu clicks launch that executable directly.

Resolution switching uses `QueryDisplayConfig` / `SetDisplayConfig`:

1. Find the primary display and its current target timing.
2. Check whether the requested size is supported and at what refresh rate.
3. If the current target timing is at least as fast as the requested size's best mode, change **only** the source mode's width and height.
4. Apply with `SDC_APPLY | SDC_USE_SUPPLIED_DISPLAY_CONFIG | SDC_ALLOW_CHANGES | SDC_SAVE_TO_DATABASE`.

Because the target timing is untouched, the GPU does not retrain the link and the other monitors do not blink. If a real timing change is required, it falls back to `ChangeDisplaySettingsEx` at the highest supported refresh rate.

Console Mode saves the complete CCD path/mode set to `%LOCALAPPDATA%\Resolution\console.dat` before changing the topology. Turning it off restores that snapshot exactly. If the exact restore fails, it falls back to the Windows saved configuration, then to an extended topology. Stale saved state is detected and cleaned up automatically.

## Logs and troubleshooting

Logs are written to `%LOCALAPPDATA%\Resolution\`:

- `last.log` — resolution switches
- `console.log` — Console Mode
- `mon.log` — monitor device changes
- `install.log` — menu install/uninstall
- `compile.err` — first-run build errors

Common fixes:

- **Menu does not appear** — close and reopen the desktop menu. If it is still missing, run the `.bat` and choose `[1] On`.
- **Menu items do nothing** — the helper was deleted or blocked. Run the `.bat` and choose `[1] On`. Some antivirus tools may block a self-compiled, unsigned executable; allow it or whitelist `%LOCALAPPDATA%\Resolution`.
- **Monitors On/Off does nothing** — approve the UAC prompt. These commands need administrator rights.
- **A resolution is missing** — create it in the GPU control panel first. Some resolutions are only available at certain refresh rates or color depths.
- **Console Mode cannot restore** — the saved file is kept for another attempt. Run `console off` again, or use Windows Display Settings to re-enable the display.
- **Refresh rate labels are stale** — reinstall the menu with `[1] On` after changing the GPU driver or adding custom modes.

> **Monitors Off warning:** this disables every present monitor device, matching the original behavior used for true stretched workflows. It persists across a reboot until **Monitors On** or Device Manager enables the devices. Make sure you can recover the display before using it remotely or unattended.

## Uninstall

Choose `[2] Off` in the installer, or run:

```
Resolution_Context_Menu_V2.bat uninstall
```

Console Mode is restored first when possible. The menu and `%LOCALAPPDATA%\Resolution` are removed. Settings under `HKCU\Software\Resolution` are kept, so a later reinstall remembers your list.

## License

MIT. See `LICENSE`.
