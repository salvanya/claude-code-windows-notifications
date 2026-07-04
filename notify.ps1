# ============================================================
#  notify.ps1  -  Windows notifications for Claude Code
#  Direct WinRT API (shows the "Claude Code" identity).
#  IMPORTANT: save as UTF-8 WITH BOM (because of the emojis).
#  Requires running 'register-identity.ps1' ONCE (name + icons).
# ============================================================

$AppId    = "ClaudeCode.Notifier"
$base     = Join-Path $HOME '.claude\scripts'
$logo     = Join-Path $base 'icons\claude-code-logo.jpg'   # large image (toast body)
$stateDir = Join-Path $base 'state'
New-Item -ItemType Directory -Force -Path $stateDir | Out-Null

# --- Read the hook JSON from stdin ---
$data      = [Console]::In.ReadToEnd() | ConvertFrom-Json
$hookEvent = $data.hook_event_name
$sessionId = $data.session_id
$project   = if ($data.cwd) { Split-Path -Leaf $data.cwd } else { "project" }
$startFile = Join-Path $stateDir ("{0}.start" -f $sessionId)

# --- UserPromptSubmit: records the start time (no notification) ---
if ($hookEvent -eq "UserPromptSubmit") {
    # Start the timer only on a REAL user prompt. Background-task completions (subagents /
    # background shell) re-invoke the agent through UserPromptSubmit too, arriving as a
    # "<task-notification>" prompt; those must NOT reset the timer, or the final ✅ duration
    # would cover only the last leg instead of the whole task.
    $isReinvoke = ([string]$data.prompt).TrimStart().StartsWith("<task-notification>")
    if ($sessionId -and -not $isReinvoke) { (Get-Date).Ticks.ToString() | Set-Content -Path $startFile -Encoding Ascii }
    # Cleanup: remove start marks older than 1 day (sessions that never ended)
    Get-ChildItem $stateDir -Filter *.start -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-1) } |
        Remove-Item -Force -ErrorAction SilentlyContinue
    return
}

# --- Helpers ---
function Format-Duration([TimeSpan]$s) {
    if ($s.TotalHours   -ge 1) { return ('{0}h {1:00}m' -f [int]$s.TotalHours,   $s.Minutes) }
    if ($s.TotalMinutes -ge 1) { return ('{0}m {1:00}s' -f [int]$s.TotalMinutes, $s.Seconds) }
    return ('{0}s' -f [int]$s.TotalSeconds)
}
function Escape-Xml([string]$s) {
    if ($null -eq $s) { return "" }
    return $s.Replace('&','&amp;').Replace('<','&lt;').Replace('>','&gt;').Replace('"','&quot;').Replace("'",'&apos;')
}

# --- Title + 3rd context line, depending on the event ---
if ($hookEvent -eq "Notification") {
    # The Notification hook fires for MANY notification_type values, and most are NOT "you must decide
    # something": idle_prompt (just idle, waiting), auth_success, agent_completed, elicitation_complete /
    # elicitation_response. Only raise the ⚠️ attention toast when Claude is genuinely WAITING ON YOU:
    # a tool-permission prompt, a subagent asking for input, or an MCP elicitation dialog. Anything else
    # is informational -> stay silent (return), so we never fire a false ⚠️. See CLAUDE.md trap #8.
    $needsInput = @('permission_prompt', 'agent_needs_input', 'elicitation_dialog')
    if ($data.notification_type -notin $needsInput) { return }
    $title = "⚠️ Claude needs your attention"
    $line3 = $data.message                      # the actual reason (e.g. "Claude needs your permission to use Bash")
} else {
    # --- Stop event ---
    # Suppress the "finished" toast while background work is still running for this session.
    # Claude Code lists in-flight work in $data.background_tasks (each entry has status "running"
    # while alive). We only announce "finished" on the FINAL Stop, when nothing is left running, so
    # background subagents no longer fire a premature toast. The .start timer file is preserved on
    # suppressed Stops, so the eventual real notification reflects the full task duration.
    # (To restrict this to subagents only, add:  -and $_.type -eq 'subagent'  to the filter.)
    $running = @($data.background_tasks | Where-Object { $_.status -eq 'running' })
    if ($running.Count -gt 0) { return }

    $title = "✅ Claude finished the task"
    $time  = (Get-Date).ToString("HH:mm")
    $dur   = $null
    if ($sessionId -and (Test-Path $startFile)) {
        try {
            $ticks = [long]((Get-Content $startFile -Raw).Trim())
            $span  = New-TimeSpan -Start (New-Object DateTime($ticks)) -End (Get-Date)
            if ($span.TotalSeconds -ge 0) { $dur = Format-Duration $span }
        } catch { }
        Remove-Item $startFile -Force -ErrorAction SilentlyContinue
    }
    if ($dur) { $line3 = "Finished $time · took $dur" } else { $line3 = "Finished $time" }
}

# --- Toast lines (project name shown only in the grouping header above, not repeated here) ---
$lines = @($title)
if ($line3) { $lines += [string]$line3 }

# --- Build the toast XML ---
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('<toast>')
[void]$sb.AppendLine('  <visual>')
[void]$sb.AppendLine('    <binding template="ToastGeneric">')
if (Test-Path $logo) {
    [void]$sb.AppendLine('      <image placement="appLogoOverride" hint-crop="circle" src="' + (Escape-Xml $logo) + '"/>')
}
foreach ($ln in $lines) {
    [void]$sb.AppendLine('      <text>' + (Escape-Xml $ln) + '</text>')
}
[void]$sb.AppendLine('    </binding>')
[void]$sb.AppendLine('  </visual>')
[void]$sb.AppendLine('  <audio src="ms-winsoundevent:Notification.Mail"/>')
# Group notifications by project in the Action Center
[void]$sb.AppendLine('  <header id="' + (Escape-Xml ("proj-" + $project)) + '" title="' + (Escape-Xml $project) + '" arguments="' + (Escape-Xml ("proj-" + $project)) + '"/>')
[void]$sb.AppendLine('</toast>')
$xmlStr = $sb.ToString()

# --- Show via WinRT with the AppId (the "Claude Code" identity) ---
try {
    $null = [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
    $null = [Windows.UI.Notifications.ToastNotification, Windows.UI.Notifications, ContentType = WindowsRuntime]
    $null = [Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom, ContentType = WindowsRuntime]
    $xml = New-Object Windows.Data.Xml.Dom.XmlDocument
    $xml.LoadXml($xmlStr)
    $toast = [Windows.UI.Notifications.ToastNotification]::new($xml)
    [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($AppId).Show($toast)
} catch { }
