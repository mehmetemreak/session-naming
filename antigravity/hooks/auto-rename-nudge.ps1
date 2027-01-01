$ErrorActionPreference = 'Stop'

# Read hook payload from stdin
$raw = [Console]::In.ReadToEnd()
if ([string]::IsNullOrWhiteSpace($raw)) {
    Write-Output '{}'
    exit 0
}

try {
    $payload = $raw | ConvertFrom-Json
} catch {
    Write-Output '{}'
    exit 0
}

# Only run at the start of a user turn (invocationNum == 0)
if ($null -ne $payload.invocationNum -and [int]$payload.invocationNum -ne 0) {
    Write-Output '{}'
    exit 0
}

$artifactDir = $payload.artifactDirectoryPath
if ([string]::IsNullOrWhiteSpace($artifactDir)) {
    Write-Output '{}'
    exit 0
}

# One-shot guard per conversation so the nudge never repeats on later turns
$stateDir = Join-Path $artifactDir 'scratch'
$stateFile = Join-Path $stateDir '.rename_hook_state.json'

if (Test-Path $stateFile) {
    try {
        $state = Get-Content $stateFile -Raw | ConvertFrom-Json
        if ($state.nudged -eq $true) {
            Write-Output '{}'
            exit 0
        }
    } catch {}
}

try {
    if (-not (Test-Path $stateDir)) {
        New-Item -ItemType Directory -Path $stateDir -Force | Out-Null
    }
    (@{ conversationId = $payload.conversationId; nudged = $true } | ConvertTo-Json -Compress) | Set-Content -Path $stateFile -Encoding UTF8
} catch {}

$msg = 'Conversation naming rule: Rename this conversation now via ConversationService/UpdateConversation using the canonical `[Domain] Topic` rules in `~/.gemini/config/rules/session-naming.md` (single source of truth). Skip if it is already titled with a `[Domain] Topic` prefix.'

$out = @{
    injectSteps = @(
        @{
            systemMessage = @{
                systemMessage = $msg
            }
        }
    )
} | ConvertTo-Json -Depth 6 -Compress

Write-Output $out
