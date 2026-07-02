# Windows notifications for Claude Code

Native Windows notifications when your [Claude Code](https://claude.com/claude-code) agents **finish a task** or **need your attention**. Great when you run several agents in parallel and don't want to babysit every terminal.

Each notification is attributed to **"Claude Code"** (with its logo) and shows the project, the reason and the duration.

<p align="center">
  <img src="img/notifications-toasts.jpg" alt="Pop-up toast notifications: task finished and needs attention" width="360">
  &nbsp;&nbsp;
  <img src="img/notifications-center.jpg" alt="Windows Notification Center grouped by project" width="325">
</p>

<p align="center"><sub><b>Pop-up toasts</b> (✅ finished · ⚠️ needs attention) &nbsp;·&nbsp; <b>Notification Center</b>, grouped by project</sub></p>

---

## ✨ What it shows

| Event | Example |
|---|---|
| ⚠️ **Needs attention** (`Notification`) | Title · **project** · *the actual reason Claude reports* (e.g. "Claude needs your permission to use Bash") |
| ✅ **Task finished** (`Stop`) | Title · **project** · **finish time + duration** (e.g. "Finished 14:32 · took 2m 15s") |

Plus:
- **Background-aware finish:** the ✅ *finished* toast waits until **all** background subagents/tasks are done — no premature "finished" while agents are still working. If Claude pauses needing a **decision or permission**, you get the ⚠️ *attention* toast instead (never a false ✅).
- **Own identity:** says **"Claude Code"** with its logo, not "Windows PowerShell".
- **Grouping by project** in the Action Center (handy with multiple agents).
- **Short sound** (~1s).

---

## ✅ Requirements

- **Windows 10/11**
- **Claude Code**
- **Windows PowerShell 5.1** (ships with Windows)

> Toasts are drawn with the **native Windows API (WinRT)** — the only way to show a custom app identity. The BurntToast module is installed as a recommended base, but `notify.ps1` does not use it at runtime.

---

## 🚀 Quick install (recommended)

1. Download or clone this repository.
2. Open **PowerShell** in the repo folder.
3. Run the installer:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\install.ps1
   ```

4. **Restart** your Claude Code sessions so they pick up the hooks.

The installer does everything automatically:

1. Installs **BurntToast** (if missing).
2. Copies **`notify.ps1`** to `%USERPROFILE%\.claude\scripts\`.
3. Registers the **"Claude Code" identity** (name + icons + Start Menu shortcut).
4. Adds the **hooks** to `settings.json` **without overwriting** your existing config (idempotent: you can run it multiple times).

At the end it fires a test notification. Options: `-SkipBurntToast`, `-SkipTest`.

---

## 🔧 Manual install

<details>
<summary>See the manual steps (if you'd rather not use the installer)</summary>

### 1. Install BurntToast

```powershell
Install-Module -Name BurntToast -Scope CurrentUser -Force
```

### 2. Copy the script

```powershell
New-Item -ItemType Directory -Force -Path "$HOME\.claude\scripts"
Copy-Item ".\notify.ps1" "$HOME\.claude\scripts\notify.ps1" -Force
```

> **⚠️ `notify.ps1` must be saved as UTF-8 *with BOM*** (because of the emojis). The repo copy already is. If you edit it, save it as "UTF-8 with BOM" or you'll get *mojibake* (`✅`→`âœ…`).

### 3. Register the "Claude Code" identity

```powershell
powershell -ExecutionPolicy Bypass -File ".\register-identity.ps1"
```

Creates a Start Menu shortcut with an *AppUserModelID* (what Windows requires to show a custom app name/icon) using `img/Claude code logo.jpg` and `icon/claudecode-color.png`.

### 4. Configure the hooks

In `~/.claude/settings.json`, inside `"hooks"` (replace `YOUR_USER`):

```json
{
  "hooks": {
    "Notification":     [ { "hooks": [ { "type": "command", "command": "powershell -File \"C:\\Users\\YOUR_USER\\.claude\\scripts\\notify.ps1\"" } ] } ],
    "Stop":             [ { "hooks": [ { "type": "command", "command": "powershell -File \"C:\\Users\\YOUR_USER\\.claude\\scripts\\notify.ps1\"" } ] } ],
    "UserPromptSubmit": [ { "hooks": [ { "type": "command", "command": "powershell -File \"C:\\Users\\YOUR_USER\\.claude\\scripts\\notify.ps1\"" } ] } ]
  }
}
```

### 5. Test

```powershell
$p = "$HOME\.claude\scripts\notify.ps1"
'{"hook_event_name":"UserPromptSubmit","session_id":"demo","cwd":"C:\\Users\\YOUR_USER\\projects\\my-project"}' | powershell -File $p
Start-Sleep -Seconds 5
'{"hook_event_name":"Stop","session_id":"demo","cwd":"C:\\Users\\YOUR_USER\\projects\\my-project"}' | powershell -File $p
```

</details>

---

## ⚙️ How it works

- **Claude Code hooks** (`Notification`, `Stop`, `UserPromptSubmit`) call `notify.ps1`, passing a JSON via *stdin*.
- **`Notification`** → "needs attention" toast with the `message` field.
- **`Stop`** → "finished" toast with time and duration — **only when no background subagent/task is still running**. Claude Code lists in-flight work in the hook's `background_tasks`; if any entry is `running`, the toast is **suppressed**, so you're pinged just **once**, when everything is truly done. (On older Claude Code builds that don't send that field, it simply behaves as before.) If Claude paused needing a decision/permission, that arrives via `Notification` as ⚠️ instead.
- **`UserPromptSubmit`** → **shows nothing**; it stores the start time (in `scripts\state\`) so the duration can be computed on `Stop`. The timer starts only on a **real** prompt — background-task completions re-invoke the agent through this hook too, and those are skipped so the duration spans the whole task.
- **Identity:** `register-identity.ps1` registers an *AppUserModelID* backed by a Start Menu shortcut. Without it, Windows would attribute the toast to "Windows PowerShell".

---

## 🎨 Customization

| What | Where |
|---|---|
| **Sound** | The `<audio src="ms-winsoundevent:Notification.Mail"/>` line in `notify.ps1`. Short ones: `Mail`, `Default`, `IM`, `SMS`, `Reminder`. (`Looping.Alarm`/`.Call` loop and sound long.) |
| **Large image / icon** | Replace `img/Claude code logo.jpg` and/or `icon/claudecode-color.png`, then re-run `register-identity.ps1`. Ideal icon: square **transparent** PNG (512×512). |
| **Logo crop** | `hint-crop="circle"` (round) or remove it (square) in `notify.ps1`. |
| **Text / emojis** | The `$title` and `$line3` variables in `notify.ps1`. |
| **When to notify _finished_** | The `background_tasks` filter in `notify.ps1`'s `Stop` branch. Default: waits for **any** background task to finish. For **subagents only**, add `-and $_.type -eq 'subagent'` to the filter. |

> **Alternative icons:** `generate-icons.ps1` creates 3 options (star, check, chat bubble) in case you'd rather not use the logo.

---

## 🗑️ Uninstall

```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1
```

Removes the hooks (only `notify.ps1`'s), the shortcut, the identity registration and the copied files. Use `-KeepFiles` to keep `notify.ps1` and the icons.

---

## 🧩 Repository layout

| File | Purpose |
|---|---|
| `install.ps1` | All-in-one installer. |
| `uninstall.ps1` | Removes the whole setup. |
| `notify.ps1` | The notification script (WinRT). Copied to `~/.claude/scripts/`. |
| `register-identity.ps1` | Registers the "Claude Code" identity (name + icons + shortcut). |
| `generate-icons.ps1` | *(Optional)* generates alternative icons. |
| `img/Claude code logo.jpg` | Large image (toast body). |
| `icon/claudecode-color.png` | App icon (transparent PNG). |

---

## 🩹 Troubleshooting

| Problem | Cause / fix |
|---|---|
| No notification appears | Enable notifications in *Settings > System > Notifications*. Make sure you ran `install.ps1` (or `register-identity.ps1`). |
| Says "Windows PowerShell" instead of "Claude Code" | The shortcut/registration is missing → run `register-identity.ps1`. If you already did and it's still wrong, it's the **AUMID cache**: change `$AppId` to a new value in `register-identity.ps1` **and** `notify.ps1`, then register again. |
| Garbled text (`âœ…`, `terminÃ³`) — *mojibake* | The `.ps1` is not UTF-8 **with BOM**. Convert it: `[System.IO.File]::WriteAllText($p, [System.IO.File]::ReadAllText($p), (New-Object System.Text.UTF8Encoding($true)))` (with `$p` = script path). |
| No duration shown | The `UserPromptSubmit` hook is missing from `settings.json`. The first task after installing may have no duration. |
| No real message shown | Only the `Notification` event carries `message`; `Stop` doesn't. |
| The hook never fires | Invalid `settings.json` (extra commas/quotes). Validate it at [jsonlint.com](https://jsonlint.com). |
| Appears without the project name | Check that `cwd` arrives in the hook JSON. |
| The _finished_ toast is delayed or seems missing | **By design:** it's held back while background subagents/tasks are still running, and fires once when everything is done (a pending decision shows ⚠️ instead). See *How it works*. |

---

<sub>Built to use Claude Code on Windows without losing track of your agents. 🤖</sub>
