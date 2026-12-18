<div align="center">

<img src="horse.jpg" alt="Terracotta horse, the project's emblem" width="220">

# 🪟 Win11DebloatMinimal

### *Trim. Tweak. Undo.*

**A single-file, portable Windows 11 debloater & optimizer with a compact dark GUI.**
No installer. Double-click and run.

<br>

![Windows 11](https://img.shields.io/badge/Windows-11-2441A6?style=for-the-badge&logo=windows11&logoColor=white)
![PowerShell 5.1](https://img.shields.io/badge/PowerShell-5.1-141B33?style=for-the-badge&logo=powershell&logoColor=white)
![Portable](https://img.shields.io/badge/Portable-no%20installer-10B981?style=for-the-badge)
![Undo journal](https://img.shields.io/badge/Tweaks-reversible-8B5CF6?style=for-the-badge)

<br>

### 🌐 [**Visit the website**](https://shrill-cake-1c99.dwdutta01.workers.dev/#top)

[📦 Files](#-files) · [🚀 Quick start](#-quick-start) · [🪟 Views](#-views) · [🛡️ Safety & undo](#️-safety--undo) · [🧪 Testing](#-testing-safely) · [📝 Notes](#-notes)

</div>

<br>

---

## 📦 Files

| 📄 File | 📝 Purpose |
|:--|:--|
| `Win11DebloatPortable.ps1` | 🧠 The whole app: embedded WPF/XAML UI, tweaks, app removal, Winget installer, undo journal |
| `launch.bat` | 🚀 Double-click launcher. Elevates to Administrator and runs the `.ps1` |
| `Win11DebloatMinimal.exe` | 📦 Prebuilt standalone version of the same script (no launcher needed) |
| `dayline.ico` *(optional)* | 🎨 Used as the window and taskbar icon when placed next to the script |

> 📁 Keep the files together in the same folder.

## ✅ Requirements

- 🪟 Windows 11 with Windows PowerShell 5.1 (built in)
- 🔐 Administrator rights (the tool requests them automatically)
- 🌍 Internet access for Winget installs, update checks and the GitHub repo check
- 📥 Winget (App Installer) for the Quick Install & Updates view

## 🚀 Quick start

**Double-click `launch.bat`** and accept the UAC prompt, or double-click **`Win11DebloatMinimal.exe`**.

Or run it from an elevated PowerShell:

```powershell
powershell -NoProfile -STA -ExecutionPolicy Bypass -File .\Win11DebloatPortable.ps1
```

> ⚠️ **SmartScreen / antivirus warning?** The EXE is not code-signed, so a warning on first run is expected.

---

## 🪟 Views

### 1️⃣ Overview & Presets

Shows the Windows build, RAM and GitHub repo status, plus one-click presets:

| 🎛️ Preset | 🔧 What it does |
|:--|:--|
| 🪶 **Minimal** | Telemetry, Bing Search in Start, Copilot/Recall policy & Start suggestions off |
| ⚖️ **Balanced / Dev** | Minimal + classic context menu, file extensions, hidden files & End Task on taskbar |
| 🎮 **Gaming** | Minimal + Xbox GameDVR off & End Task |
| ↩️ **Revert All** | Restores everything this tool changed (see [Undo](#️-safety--undo)) |

Also includes buttons for 🛟 **Restore Point**, ↩️ **Undo Last** and 🔄 **Check Updates**.

### 2️⃣ App Debloat

- 🔍 Searchable checkboxes for preinstalled UWP apps
- ♻️ **Select Safe** restores the defaults
- 🚫 Microsoft Store and Winget are not in the list

### 3️⃣ System Tweaks

| 🎚️ Tweak | 🎚️ Tweak |
|:--|:--|
| 📡 Telemetry | 🧠 Copilot / Recall |
| 🔎 Bing search in Start | 🚀 Start suggestions |
| 📋 Classic context menu | 📄 File extensions |
| 👁️ Hidden files | 📐 Taskbar alignment |
| ⛔ End Task on taskbar | 🎮 GameDVR |

### 4️⃣ Quick Install & Updates

Silent Winget installs for:

🗜️ 7-Zip · 🧰 PowerToys · 🦁 Brave · 📝 Notepad++ · 🎬 VLC · 🌿 Git · 💻 Windows Terminal · 🔍 Everything

Plus 🔍 **Check for updates** and ⬆️ **Update all**.

### 5️⃣ Live Log & Undo

- ⏱️ Timestamped output tagged `[OK]`, `[WARN]`, `[ERR]`
- 📁 Shortcut to the Backups folder

---

## 🛡️ Safety & undo

| 🧩 Mechanism | 📝 Details |
|:--|:--|
| 🛟 **Restore point** | "Auto Restore Point" is **on by default** and runs before app removal & tweaks |
| 💾 **`.reg` backups** | Affected registry keys are exported to `.\Backups\` before tweaks apply |
| 📓 **Undo journal** | Every registry value and the DiagTrack service state are saved to `Backups\undo_*.json` before they change |

### ↩️ How undo works

- **Undo Last** → reverts the newest journal
- **Revert All** → reverts every journal (newest first), then restarts Explorer
- Reverted journals are renamed to `.reverted`

> ❌ **App removals are not reversible by this tool.** Reinstall from the Microsoft Store or Winget.

🧯 Errors are caught per step and written to the log. One failed tweak does not stop the rest.

---

## 🧪 Testing safely

1. 🖥️ Try it in a VM or on a non-critical machine first
2. 🛟 Create a restore point manually (Overview → Restore Point)
3. 🪶 Apply **Minimal** and check the Live Log for `[OK]` lines
4. ↩️ Press **Revert All** and confirm settings return to their previous state
5. ✅ Only then use App Debloat on a real machine

## 📝 Notes

- 🧑‍💻 Tweaks write to `HKCU`, so they apply to the account that is elevated. Elevating with a different admin account writes to that account's profile.
- 🏢 `AllowTelemetry = 0` is only fully honored on Enterprise and Education editions. Home and Pro treat it as the minimum level.
- 🔔 The GitHub check polls `mydayline/Windows-Debloater` and stores the last seen commit in `Backups\repo_state.json` to flag new pushes.

<br>

<div align="center">

### ⚠️ Disclaimer

Use at your own risk. 🔍 Review the script before running it on a machine you care about.

<br>

**Made with 💙 by Dayline**

[🌐 Website](https://shrill-cake-1c99.dwdutta01.workers.dev/#top) · [⬆️ Back to top](#-win11debloatminimal)

</div>
