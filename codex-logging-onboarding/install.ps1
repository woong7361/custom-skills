param(
  [string]$VaultRoot = "$env:USERPROFILE\Documents\Obsidian Vault",
  [string]$LogModel = "gpt-5.5",
  [string]$ReasoningEffort = "medium"
)

$ErrorActionPreference = "Stop"

$PackageRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$SourceCodex = Join-Path $PackageRoot "files\.codex"
$CodexHome = Join-Path $env:USERPROFILE ".codex"
$HooksDir = Join-Path $CodexHome "hooks"
$SkillsDir = Join-Path $CodexHome "skills"
$HookStateRoot = Join-Path $CodexHome "hook-state\logging"
$VaultRoot = [System.IO.Path]::GetFullPath($VaultRoot)

function Write-Step {
  param(
    [string]$Message
  )

  Write-Host "[install] $Message"
}

if (!(Test-Path -LiteralPath $SourceCodex)) {
  throw "files\.codex was not found. Run install.ps1 from the docs\codex-logging-onboarding directory."
}

Write-Step "Starting Codex logging onboarding install."
Write-Step "Preparing Codex directories..."
New-Item -ItemType Directory -Force -Path $HooksDir | Out-Null
New-Item -ItemType Directory -Force -Path $SkillsDir | Out-Null
New-Item -ItemType Directory -Force -Path `
  (Join-Path $HookStateRoot "turns"), `
  (Join-Path $HookStateRoot "subagent-input"), `
  (Join-Path $HookStateRoot "locks"), `
  (Join-Path $HookStateRoot "done"), `
  (Join-Path $HookStateRoot "failed"), `
  (Join-Path $HookStateRoot "debug") | Out-Null
Write-Step "Codex directories ready."

Write-Step "Copying bundled hooks..."
Copy-Item -Path (Join-Path $SourceCodex "hooks\*") -Destination $HooksDir -Recurse -Force
Write-Step "Hooks copied."

Write-Step "Copying bundled skills..."
Copy-Item -Path (Join-Path $SourceCodex "skills\*") -Destination $SkillsDir -Recurse -Force
Write-Step "Skills copied."

$WorkRoot = Join-Path $VaultRoot "90_Work_Local_Only"
Write-Step "Preparing Vault workspace..."
New-Item -ItemType Directory -Force -Path `
  (Join-Path $WorkRoot "work-log"), `
  (Join-Path $WorkRoot "knowledge-log-pending"), `
  (Join-Path $WorkRoot "wiki"), `
  (Join-Path $WorkRoot "daily-report"), `
  (Join-Path $WorkRoot "weekly-report"), `
  (Join-Path $WorkRoot "templates") | Out-Null
Write-Step "Vault workspace ready."

$HooksJsonPath = Join-Path $CodexHome "hooks.json"
if (Test-Path -LiteralPath $HooksJsonPath) {
  Write-Step "Backing up existing hooks.json..."
  $BackupPath = "$HooksJsonPath.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss-fff')"
  Copy-Item -LiteralPath $HooksJsonPath -Destination $BackupPath -Force
  Write-Step "Backed up existing hooks.json: $BackupPath"
}

$UserPromptHook = Join-Path $HooksDir "codex_log_user_prompt.py"
$StopHook = Join-Path $HooksDir "codex_log_stop.py"

if (Test-Path -LiteralPath $HooksJsonPath) {
  Write-Step "Reading existing hooks.json..."
  $HooksConfig = Get-Content -LiteralPath $HooksJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
} else {
  Write-Step "Creating new hooks.json..."
  $HooksConfig = [pscustomobject]@{ hooks = [pscustomobject]@{} }
}

if (-not $HooksConfig.PSObject.Properties["hooks"]) {
  $HooksConfig | Add-Member -MemberType NoteProperty -Name "hooks" -Value ([pscustomobject]@{})
}

function Add-CodexLoggingHook {
  param(
    [pscustomobject]$Config,
    [string]$EventName,
    [string]$Command,
    [int]$Timeout
  )

  if (-not $Config.hooks.PSObject.Properties[$EventName]) {
    $Config.hooks | Add-Member -MemberType NoteProperty -Name $EventName -Value @()
  }

  $existingEntries = @($Config.hooks.$EventName)
  $filteredEntries = @()
  foreach ($entry in $existingEntries) {
    $innerHooks = @($entry.hooks)
    $hasSameCommand = $false
    foreach ($innerHook in $innerHooks) {
      if ($innerHook.command -eq $Command) {
        $hasSameCommand = $true
      }
    }
    if (-not $hasSameCommand) {
      $filteredEntries += $entry
    }
  }

  $filteredEntries += [pscustomobject]@{
    hooks = @(
      [pscustomobject]@{
        type = "command"
        command = $Command
        timeout = $Timeout
      }
    )
  }

  $Config.hooks.$EventName = $filteredEntries
}

Write-Step "Merging logging hooks..."
Add-CodexLoggingHook -Config $HooksConfig -EventName "UserPromptSubmit" -Command "python `"$UserPromptHook`"" -Timeout 3
Add-CodexLoggingHook -Config $HooksConfig -EventName "Stop" -Command "python `"$StopHook`"" -Timeout 5

Write-Step "Writing hooks.json..."
$HooksConfig | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $HooksJsonPath -Encoding UTF8

Write-Step "Saving logging settings..."
[Environment]::SetEnvironmentVariable("CODEX_LOG_VAULT_ROOT", $VaultRoot, "User")
[Environment]::SetEnvironmentVariable("CODEX_LOG_MODEL", $LogModel, "User")
[Environment]::SetEnvironmentVariable("CODEX_LOG_REASONING_EFFORT", $ReasoningEffort, "User")

$env:CODEX_LOG_VAULT_ROOT = $VaultRoot
$env:CODEX_LOG_MODEL = $LogModel
$env:CODEX_LOG_REASONING_EFFORT = $ReasoningEffort
Write-Step "Logging settings saved."

Write-Host ""
Write-Host "Install complete."
Write-Host "- Codex home: $CodexHome"
Write-Host "- Vault: $VaultRoot"
Write-Host "- Hook config: $HooksJsonPath"
Write-Host "- Hook state: $HookStateRoot"
Write-Host "- Worker model: $LogModel / reasoning=$ReasoningEffort"
Write-Host ""
Write-Host "Next steps:"
Write-Host "1. Fully quit Codex, then start it again."
Write-Host "2. If Codex asks whether to trust hook execution, confirm the file path and approve it."
Write-Host "3. Ask Codex to make a small file edit, then check work-log / knowledge-log-pending output."
