# Installs one session naming rule + a once-per-session reminder hook for Claude Code.
# Works in Windows PowerShell 5.1 and PowerShell 7. Safe to run again.
# Touches: CLAUDE.md, settings.json (each backed up first), hooks/session-naming.ps1
param([string]$Domains = 'Work,Design,Code,System,Life')
$ErrorActionPreference = 'Stop'
$tags = @($Domains -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$bad = @($tags | Where-Object { $_ -notmatch '^[\w-]+$' })
if (-not $tags -or $bad) { Write-Host "STOP: -Domains needs single words separated by commas. Nothing was changed." -ForegroundColor Red; exit 1 }
$root = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }
$md = Join-Path $root 'CLAUDE.md'
$settingsPath = Join-Path $root 'settings.json'
$hookDir = Join-Path $root 'hooks'
$hook = Join-Path $hookDir 'session-naming.ps1'
$utf8 = New-Object System.Text.UTF8Encoding($false)

# --- read and validate everything before writing anything ---
$settings = New-Object PSObject
if (Test-Path -LiteralPath $settingsPath) {
    $raw = [IO.File]::ReadAllText($settingsPath)
    if ($raw.Trim()) {
        try { $settings = $raw | ConvertFrom-Json }
        catch { Write-Host "STOP: settings.json is not valid JSON. Nothing was changed." -ForegroundColor Red; exit 1 }
    }
}
$mdText = ''
if (Test-Path -LiteralPath $md) { $mdText = [IO.File]::ReadAllText($md) }

$begin = '<!-- session-naming:begin -->'
$end = '<!-- session-naming:end -->'
$rule = @'
<!-- session-naming:begin -->
## Session naming

Name sessions `[Domain] Topic`, with a topic of 2-5 words. This section is the only source for the tags.

Canonical domains: @TAGS@

- Pick the closest canonical domain. If none fits, use a concise temporary tag for this session only and flag it in one line.
- Never edit this file to add or change a tag without my explicit approval.
- You cannot rename the session yourself. On turn 1, give me the exact line to run, in one sentence: `/rename [Domain] Topic`
- Never put client, company or private project names in titles.
- When I say "retitle", give me a fresh `/rename` line based on where the session is now, in the same format.
<!-- session-naming:end -->
'@
$rule = ($rule -replace "`r`n", "`n").Replace('@TAGS@', (($tags | ForEach-Object { '`[' + $_ + ']`' }) -join ', '))
$pattern = '(?s)' + [regex]::Escape($begin) + '.*?' + [regex]::Escape($end)
$outside = [regex]::Replace($mdText, $pattern, '')
if ([regex]::IsMatch($mdText, $pattern)) {
    $newMd = $mdText   # keep the user's own edits
    Write-Host 'CLAUDE.md already has the session naming section: left as it is.'
} elseif ($mdText.Trim()) { $newMd = $mdText.TrimEnd() + "`n`n" + $rule + "`n" }
else { $newMd = $rule + "`n" }

$hookText = @'
# UserPromptSubmit hook: one naming reminder per session. The tags live in CLAUDE.md, not here.
try {
    $in = [Console]::In.ReadToEnd() | ConvertFrom-Json
    $id = [string]$in.session_id
    if ($id -notmatch '^[A-Za-z0-9_-]+$') { exit 0 }
    $dir = Join-Path ([IO.Path]::GetTempPath()) 'claude-session-naming'
    $state = Join-Path $dir $id
    if (Test-Path -LiteralPath $state) { exit 0 }
    [void][IO.Directory]::CreateDirectory($dir)
    [IO.File]::WriteAllText($state, '')
    Get-ChildItem -LiteralPath $dir -File | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-30) } |
        Remove-Item -ErrorAction SilentlyContinue
    if ($in.session_title) { exit 0 }   # already named
    @{ hookSpecificOutput = @{
        hookEventName = 'UserPromptSubmit'
        additionalContext = 'This session has no name yet. Follow the "Session naming" section of the global CLAUDE.md: in one sentence, suggest the exact `/rename [Domain] Topic` line for this session, then answer the prompt as usual.'
    } } | ConvertTo-Json -Compress -Depth 5
} catch { }
exit 0
'@

# --- merge the hook into settings, keeping every other hook ---
if (-not $settings.PSObject.Properties['hooks']) { $settings | Add-Member NoteProperty hooks (New-Object PSObject) }
$groups = @()
if ($settings.hooks.PSObject.Properties['UserPromptSubmit']) { $groups = @($settings.hooks.UserPromptSubmit) }
$already = $false
foreach ($g in $groups) { foreach ($h in @($g.hooks)) { if (@($h.args) -contains $hook) { $already = $true } } }
if (-not $already) {
    $exe = if ($env:OS -eq 'Windows_NT') { 'powershell.exe' } else { 'pwsh' }
    $groups += [pscustomobject]@{ hooks = @([pscustomobject]@{
        type = 'command'; command = $exe
        args = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $hook); timeout = 10 }) }
    $settings.hooks | Add-Member NoteProperty UserPromptSubmit $groups -Force
}

# --- back up, then write ---
[void][IO.Directory]::CreateDirectory($hookDir)
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
if ($newMd -cne $mdText) {
    if (Test-Path -LiteralPath $md) { Copy-Item -LiteralPath $md "$md.$stamp.bak" }
    [IO.File]::WriteAllText($md, $newMd, $utf8)
}
[IO.File]::WriteAllText($hook, $hookText, $utf8)
if (-not $already) {
    if (Test-Path -LiteralPath $settingsPath) { Copy-Item -LiteralPath $settingsPath "$settingsPath.$stamp.bak" }
    [IO.File]::WriteAllText($settingsPath, ($settings | ConvertTo-Json -Depth 100), $utf8)
}

# --- synthetic test, run exactly as settings.json registers it ---
$check = [IO.File]::ReadAllText($settingsPath) | ConvertFrom-Json
$entry = $null
foreach ($g in @($check.hooks.UserPromptSubmit)) { foreach ($h in @($g.hooks)) { if (@($h.args) -contains $hook) { $entry = $h } } }
$id = 'synthetic-' + [guid]::NewGuid().ToString()
$json = '{"session_id":"' + $id + '","hook_event_name":"UserPromptSubmit","prompt":"test"}'
$cmd = $entry.command; $argv = @($entry.args)
$first = ($json | & $cmd @argv) -join "`n"
$second = ($json | & $cmd @argv) -join "`n"
Remove-Item -LiteralPath (Join-Path (Join-Path ([IO.Path]::GetTempPath()) 'claude-session-naming') $id) -ErrorAction SilentlyContinue
$ok1 = $false
try { $ok1 = [bool](($first | ConvertFrom-Json).hookSpecificOutput.additionalContext) } catch { }
$ok2 = -not $second
Write-Host ("first run emits context: " + $(if ($ok1) { 'PASS' } else { 'FAIL' }))
Write-Host ("second run is silent:    " + $(if ($ok2) { 'PASS' } else { 'FAIL' }))
if ($outside -match '\[Domain\]|(?i)session (naming|name|title)') {
    Write-Host "NOTE: CLAUDE.md also mentions session naming outside the new section. Remove the old rule so there is one source." -ForegroundColor Yellow
}
Write-Host "Files are in $root (backups end in .$stamp.bak)"
if (-not ($ok1 -and $ok2)) { exit 1 }
