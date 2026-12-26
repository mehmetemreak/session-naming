param(
    [string]$ConfigDir = (Join-Path $HOME '.gemini\config'),
    [string]$ScriptsDir = (Join-Path $HOME '.gemini\antigravity\scratch\agy-hooks'),
    [string]$Domains = '',
    [switch]$NonInteractive
)

$ErrorActionPreference = 'Stop'

$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$RuleTemplatePath = Join-Path $ScriptRoot 'rules\session-naming.md'
$HookScriptSrc = Join-Path $ScriptRoot 'hooks\auto-rename-nudge.ps1'

if (-not (Test-Path $RuleTemplatePath)) {
    Write-Error "Missing rule template: $RuleTemplatePath"
    exit 1
}
if (-not (Test-Path $HookScriptSrc)) {
    Write-Error "Missing hook script: $HookScriptSrc"
    exit 1
}

$HooksPath = Join-Path $ConfigDir 'hooks.json'
$RulesDir = Join-Path $ConfigDir 'rules'
$RuleDest = Join-Path $RulesDir 'session-naming.md'
$HookScriptDest = Join-Path $ScriptsDir 'auto-rename-nudge.ps1'
$Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

# 1. Parse and validate existing hooks.json BEFORE changing anything
$ExistingHooks = $null
$HooksFileExists = Test-Path $HooksPath

if ($HooksFileExists) {
    $rawHooks = [System.IO.File]::ReadAllText($HooksPath)
    if (-not [string]::IsNullOrWhiteSpace($rawHooks)) {
        try {
            $parsed = $rawHooks | ConvertFrom-Json
            if ($null -eq $parsed -or ($parsed -is [System.Array]) -or ($parsed -is [string]) -or ($parsed -is [ValueType])) {
                throw 'Top-level JSON value must be an object.'
            }
            $ExistingHooks = $parsed
        } catch {
            Write-Error "ABORTED: Existing hooks.json could not be parsed ($HooksPath). No files were modified. Error: $($_.Exception.Message)"
            exit 1
        }
    }
}

# 2. Choose canonical domains only when creating the rule file for the first time
$DefaultDomains = 'Work, Design, Code, System, Life'
$RuleExists = Test-Path $RuleDest

$FormattedDomains = ''
if (-not $RuleExists) {
    if ([string]::IsNullOrWhiteSpace($Domains)) {
        if ($NonInteractive) {
            $Domains = $DefaultDomains
        } else {
            $inputDomains = Read-Host "Enter comma-separated domains (default: $DefaultDomains)"
            if ([string]::IsNullOrWhiteSpace($inputDomains)) {
                $Domains = $DefaultDomains
            } else {
                $Domains = $inputDomains
            }
        }
    }

    $tagList = @()
    foreach ($d in ($Domains -split ',')) {
        $clean = $d.Trim().Trim('[', ']')
        if (-not [string]::IsNullOrWhiteSpace($clean)) {
            $tagList += ('`[' + $clean + ']`')
        }
    }
    if ($tagList.Count -eq 0) {
        Write-Error 'ABORTED: No valid domain names provided. No files were modified.'
        exit 1
    }
    $FormattedDomains = ($tagList -join ', ')
}

# 3. Create target directories
if (-not (Test-Path $RulesDir)) {
    New-Item -ItemType Directory -Path $RulesDir -Force | Out-Null
}
if (-not (Test-Path $ScriptsDir)) {
    New-Item -ItemType Directory -Path $ScriptsDir -Force | Out-Null
}

# 4. Write rule file (never overwrite an existing one to preserve edited domains)
if ($RuleExists) {
    Write-Output "SKIP rule: Existing rule file preserved ($RuleDest)"
} else {
    $ruleContent = [System.IO.File]::ReadAllText($RuleTemplatePath)
    $ruleContent = $ruleContent.Replace('{{DOMAINS}}', $FormattedDomains)
    [System.IO.File]::WriteAllText($RuleDest, $ruleContent, $Utf8NoBom)
    Write-Output "OK   rule: Installed $RuleDest"
}

# 5. Install hook script (back up if overwriting an existing copy)
$srcContent = [System.IO.File]::ReadAllText($HookScriptSrc)
if (Test-Path $HookScriptDest) {
    $dstContent = [System.IO.File]::ReadAllText($HookScriptDest)
    if ($srcContent -eq $dstContent) {
        Write-Output "SKIP script: Already up to date ($HookScriptDest)"
    } else {
        $scriptBackup = "$HookScriptDest.bak.$Timestamp"
        Copy-Item -Path $HookScriptDest -Destination $scriptBackup -Force
        [System.IO.File]::WriteAllText($HookScriptDest, $srcContent, $Utf8NoBom)
        Write-Output "OK   script: Backed up to $scriptBackup and updated $HookScriptDest"
    }
} else {
    [System.IO.File]::WriteAllText($HookScriptDest, $srcContent, $Utf8NoBom)
    Write-Output "OK   script: Installed $HookScriptDest"
}

# 6. Merge auto-rename-nudge into hooks.json without losing existing keys
$HookCommand = 'powershell -NoProfile -ExecutionPolicy Bypass -File "' + $HookScriptDest + '"'
$HookEntry = [ordered]@{
    PreInvocation = @(
        [ordered]@{
            type    = 'command'
            command = $HookCommand
            timeout = 10
        }
    )
}

if ($null -eq $ExistingHooks) {
    $merged = [ordered]@{
        'auto-rename-nudge' = $HookEntry
    }
    $jsonOut = $merged | ConvertTo-Json -Depth 100
    if ($HooksFileExists) {
        $hooksBackup = "$HooksPath.bak.$Timestamp"
        Copy-Item -Path $HooksPath -Destination $hooksBackup -Force
        Write-Output "OK   backup: $hooksBackup"
    }
    [System.IO.File]::WriteAllText($HooksPath, $jsonOut, $Utf8NoBom)
    Write-Output "OK   hooks: Created $HooksPath"
} else {
    $alreadyMatches = $false
    $existingProp = $ExistingHooks.PSObject.Properties['auto-rename-nudge']
    if ($null -ne $existingProp) {
        $preInv = $existingProp.Value.PreInvocation
        if ($null -ne $preInv -and $preInv.Count -eq 1 -and $preInv[0].type -eq 'command' -and $preInv[0].command -eq $HookCommand -and [int]$preInv[0].timeout -eq 10) {
            $alreadyMatches = $true
        }
    }

    if ($alreadyMatches) {
        Write-Output "SKIP hooks: auto-rename-nudge already configured ($HooksPath)"
    } else {
        $hooksBackup = "$HooksPath.bak.$Timestamp"
        Copy-Item -Path $HooksPath -Destination $hooksBackup -Force
        if ($null -ne $existingProp) {
            $ExistingHooks.PSObject.Properties.Remove('auto-rename-nudge')
        }
        $ExistingHooks | Add-Member -NotePropertyName 'auto-rename-nudge' -NotePropertyValue ([pscustomobject]$HookEntry)
        $jsonOut = $ExistingHooks | ConvertTo-Json -Depth 100
        [System.IO.File]::WriteAllText($HooksPath, $jsonOut, $Utf8NoBom)
        Write-Output "OK   hooks: Backed up to $hooksBackup and merged auto-rename-nudge into $HooksPath"
    }
}

Write-Output 'Done. Restart or start a new Antigravity conversation for hooks to take effect.'
