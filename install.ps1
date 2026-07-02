# ============================================================
#  install.ps1  -  All-in-one installer for the Claude Code
#  Windows notifications.
#
#  Usage (from the repo folder):
#     powershell -ExecutionPolicy Bypass -File .\install.ps1
#
#  Options:
#     -SkipBurntToast   Do not install the BurntToast module.
#     -SkipTest         Do not fire the test notification at the end.
# ============================================================
param([switch]$SkipBurntToast, [switch]$SkipTest)
$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot

function Write-Step($n, $t) { Write-Host "`n[$n] $t" -ForegroundColor Cyan }

Write-Host "== Claude Code notifications installer (Windows) ==" -ForegroundColor Green

# --- 1) BurntToast (recommended base; notify.ps1 uses WinRT, does not need it at runtime) ---
Write-Step '1/4' 'BurntToast'
if ($SkipBurntToast) {
    Write-Host '   Skipped (-SkipBurntToast).'
} elseif (Get-Module -ListAvailable -Name BurntToast) {
    Write-Host '   Already installed.'
} else {
    try {
        Install-Module -Name BurntToast -Scope CurrentUser -Force -ErrorAction Stop
        Write-Host '   Installed.'
    } catch {
        Write-Warning "   Could not install ($($_.Exception.Message)). notify.ps1 uses WinRT, continuing."
    }
}

# --- 2) Copy notify.ps1 to the scripts folder ---
Write-Step '2/4' 'Copying notify.ps1'
$scriptsDir = Join-Path $HOME '.claude\scripts'
New-Item -ItemType Directory -Force -Path $scriptsDir | Out-Null
Copy-Item (Join-Path $repo 'notify.ps1') (Join-Path $scriptsDir 'notify.ps1') -Force
Write-Host "   -> $scriptsDir\notify.ps1"

# --- 3) Register the "Claude Code" identity (name + icons + shortcut) ---
Write-Step '3/4' 'Registering the "Claude Code" identity'
& (Join-Path $repo 'register-identity.ps1')

# --- 4) Add the hooks to settings.json (without overwriting what already exists) ---
Write-Step '4/4' 'Configuring hooks in settings.json'
$settingsPath = Join-Path $HOME '.claude\settings.json'
$cmd = 'powershell -File "' + (Join-Path $HOME '.claude\scripts\notify.ps1') + '"'
$settings = if (Test-Path $settingsPath) { [System.IO.File]::ReadAllText($settingsPath) | ConvertFrom-Json } else { [PSCustomObject]@{} }
if (-not $settings.PSObject.Properties['hooks']) {
    $settings | Add-Member -NotePropertyName hooks -NotePropertyValue ([PSCustomObject]@{})
}
$added = 0
foreach ($evt in 'Notification','Stop','UserPromptSubmit') {
    $entry = [PSCustomObject]@{ hooks = @([PSCustomObject]@{ type = 'command'; command = $cmd }) }
    if (-not $settings.hooks.PSObject.Properties[$evt]) {
        $settings.hooks | Add-Member -NotePropertyName $evt -NotePropertyValue ([object[]]@($entry))
        $added++
    } else {
        $present = $false
        foreach ($grp in @($settings.hooks.$evt)) { foreach ($h in @($grp.hooks)) { if ($h.command -eq $cmd) { $present = $true } } }
        if (-not $present) { $settings.hooks.$evt = [object[]](@($settings.hooks.$evt) + $entry); $added++ }
    }
}
$json = $settings | ConvertTo-Json -Depth 30
[System.IO.File]::WriteAllText($settingsPath, $json, (New-Object System.Text.UTF8Encoding($false)))
Write-Host "   New hooks added: $added   (file: $settingsPath)"

# --- Test ---
if (-not $SkipTest) {
    Write-Host "`nFiring a test notification..." -ForegroundColor Cyan
    $testJson = @{ hook_event_name = 'Stop'; session_id = 'installer'; cwd = (Join-Path $HOME 'my-project') } | ConvertTo-Json -Compress
    $testJson | powershell -File (Join-Path $scriptsDir 'notify.ps1')
}

Write-Host "`n[OK] Installation complete." -ForegroundColor Green
Write-Host "Restart your Claude Code sessions so they pick up the hooks."
