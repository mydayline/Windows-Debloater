# Win11DebloatMinimal (Dayline Utility)

A single-file, portable Windows 11 debloater and optimizer with a dark WPF GUI. No installer: double-click and run.

## Files

| File | Purpose |
|------|---------|
| `Win11DebloatPortable.ps1` | The whole app: embedded WPF/XAML UI, tweaks, app removal, Winget installer, undo journal |
| `launch.bat` | Double-click launcher. Elevates to Administrator and lets you run the script directly or build the EXE first |
| `build_exe.ps1` | Compiles the script into `Win11DebloatMinimal.exe` with PS2EXE |
| `dayline.ico` | Optional. If present next to the script, it is used as the window, taskbar and EXE icon |

Keep all files in the same folder.

## Requirements

- Windows 11 with Windows PowerShell 5.1 (built in)
- Administrator rights (the tool requests them automatically)
- Internet access for Winget installs, update checks and the GitHub repo check
- Winget (App Installer) for the Quick Install and Updates view

## Quick start

1. Double-click `launch.bat` and accept the UAC prompt.
2. Choose **[1] Run PowerShell** to start immediately, or **[2] Build EXE and Run** to compile and launch the `.exe`.

Or run it directly from an elevated PowerShell:

```powershell
powershell -NoProfile -STA -ExecutionPolicy Bypass -File .\Win11DebloatPortable.ps1
```

## Building the EXE

```powershell
.\build_exe.ps1
```

This installs the `ps2exe` module (current user) if needed and produces `Win11DebloatMinimal.exe` with the admin manifest, no console window and STA threading (required for WPF). The EXE is not signed, so SmartScreen or antivirus may warn on first run.

## Views

1. **Overview and Presets**: Windows build, RAM and GitHub repo status, plus 1-click presets:
   - **Minimal**: telemetry, Bing Search in Start, Copilot/Recall policy and Start suggestions off
   - **Balanced / Dev**: Minimal plus classic context menu, file extensions, hidden files and End Task on the taskbar
   - **Gaming**: Minimal plus Xbox GameDVR off and End Task
   - **Revert All**: restores everything this tool changed (see Undo below)
   - Restore Point, Undo Last and Check Updates buttons
2. **App Debloat**: searchable checkboxes for preinstalled UWP apps. "Select Safe" restores the defaults. Store and Winget are not in the list.
3. **System Tweaks**: individual toggles for telemetry, Bing search, Copilot/Recall, Start suggestions, classic context menu, file extensions, hidden files, taskbar alignment, End Task, GameDVR.
4. **Quick Install and Updates**: silent Winget installs (7-Zip, PowerToys, Brave, Notepad++, VLC, Git, Windows Terminal, Everything), check for updates, update all.
5. **Live Log and Undo**: timestamped `[OK]`, `[WARN]`, `[ERR]` output and a shortcut to the Backups folder.

## Safety and undo

- **Restore point**: "Auto Restore Point" is on by default and runs before app removal and tweaks.
- **`.reg` backups**: before tweaks are applied, the affected registry keys are exported to `.\Backups\`.
- **Undo journal**: every registry value and the DiagTrack service state are recorded to `Backups\undo_*.json` before they change.
  - **Undo Last** reverts the newest journal.
  - **Revert All** reverts every journal, newest first, then restarts Explorer.
  - Reverted journals are renamed to `.reverted`.
- **App removals are not reversible by this tool.** Reinstall from the Microsoft Store or Winget.
- Errors are caught per step and written to the log; one failed tweak does not stop the rest.

## Testing safely

1. Try it in a VM or on a non-critical machine first.
2. Create a restore point manually (Overview, Restore Point).
3. Apply **Minimal** and check the Live Log for `[OK]` lines.
4. Press **Revert All** and confirm settings return to their previous state.
5. Only then use App Debloat on a real machine.

## Notes

- Tweaks write to `HKCU`, so they apply to the account that is elevated. If you elevate with a different admin account, the changes go to that account's profile.
- `AllowTelemetry = 0` is only fully honored on Enterprise and Education editions; Home and Pro treat it as the minimum level.
- The GitHub check polls `mydayline/Windows-Debloater` and stores the last seen commit in `Backups\repo_state.json` to flag new pushes.
- Use at your own risk. Review the script before running it on a machine you care about.
