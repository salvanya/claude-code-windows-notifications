# ============================================================
#  uninstall.ps1  -  Removes the Claude Code notifications
#  setup (hooks, identity, shortcut and copied files).
#
#  Usage:  powershell -ExecutionPolicy Bypass -File .\uninstall.ps1
#  Option: -KeepFiles   Keep notify.ps1 and icons (only remove hooks/identity).
# ============================================================
param([switch]$KeepFiles)
$ErrorActionPreference = 'Continue'

$AppId      = "ClaudeCode.Notifier"
$scriptsDir = Join-Path $HOME '.claude\scripts'

Write-Host "== Claude Code notifications uninstaller ==" -ForegroundColor Yellow

# --- 1) Remove the hooks from settings.json (only the ones pointing to notify.ps1) ---
$settingsPath = Join-Path $HOME '.claude\settings.json'
if (Test-Path $settingsPath) {
    $settings = [System.IO.File]::ReadAllText($settingsPath) | ConvertFrom-Json
    if ($settings.PSObject.Properties['hooks']) {
        foreach ($evt in 'Notification','Stop','UserPromptSubmit') {
            if ($settings.hooks.PSObject.Properties[$evt]) {
                $kept = @(@($settings.hooks.$evt) | Where-Object {
                    -not (@($_.hooks) | Where-Object { $_.command -like '*notify.ps1*' })
                })
                if ($kept.Count -eq 0) { $settings.hooks.PSObject.Properties.Remove($evt) }
                else { $settings.hooks.$evt = [object[]]$kept }
            }
        }
        if (@($settings.hooks.PSObject.Properties).Count -eq 0) { $settings.PSObject.Properties.Remove('hooks') }
    }
    $json = $settings | ConvertTo-Json -Depth 30
    [System.IO.File]::WriteAllText($settingsPath, $json, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "Removed notify.ps1 hooks from settings.json."
}

# --- 2) Remove the Start Menu shortcut ---
$lnk = Join-Path ([Environment]::GetFolderPath('Programs')) 'Claude Code.lnk'
if (Test-Path $lnk) { Remove-Item $lnk -Force -ErrorAction SilentlyContinue; Write-Host "Removed the shortcut." }

# --- 3) Remove the AppId registration ---
Remove-Item "HKCU:\Software\Classes\AppUserModelId\$AppId" -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "Removed the identity registration ($AppId)."

# --- 4) Files ---
if ($KeepFiles) {
    Write-Host "Kept files (-KeepFiles)."
} else {
    Remove-Item (Join-Path $scriptsDir 'notify.ps1') -Force -ErrorAction SilentlyContinue
    Remove-Item (Join-Path $scriptsDir 'icons') -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item (Join-Path $scriptsDir 'state') -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "Removed files (notify.ps1, icons, state)."
}

Write-Host "`n[OK] Uninstall complete. Restart your Claude Code sessions." -ForegroundColor Green
