<#
.SYNOPSIS
  Reinstalls the whole MCP set for OpenCode (global config) in one run.
  Idempotent: safe to re-run after a wipe. Backs up opencode.jsonc first.

  Servers installed:
    windows-mcp   CursorTouch/Windows-MCP (uvx, protocol 2026-07-28),
                  fronted by mcp-guardrails when the .NET 10 build succeeds
    mcp-guardrails farzamtm/mcp-guardrails proxy (policy + audit + approval)
    context7      remote library docs (https://mcp.context7.com/mcp)
    github        remote GitHub MCP (OAuth via /mcps after install)
    serena        oraios/serena semantic coding tools (uv tool)

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File tools\install-mcps.ps1
#>
$ErrorActionPreference = 'Continue'
$CfgDir  = "$env:USERPROFILE\.config\opencode"
$Cfg     = "$CfgDir\opencode.jsonc"
$GuardDir = "$env:USERPROFILE\.mcp-guardrails"
$GuardBin = "$GuardDir\bin"
$GuardExe = "$GuardBin\McpGuardrails.Cli.exe"

function Read-Cfg { if (Test-Path $Cfg) { Get-Content $Cfg -Raw } else { '' } }
function Has-Server([string]$Name) { (Read-Cfg) -match ('"' + [regex]::Escape($Name) + '"\s*:') }

# --- backup -------------------------------------------------------------
if (Test-Path $Cfg) {
  $bak = "$Cfg.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
  Copy-Item $Cfg $bak -Force
  Write-Host "[backup] $bak"
}

# --- uv / uvx ------------------------------------------------------------
if (-not (Get-Command uvx -ErrorAction SilentlyContinue)) {
  Write-Host "[uv] installing via pip ..."
  & py -3 -m pip install uv
  $env:PATH += ";$env:USERPROFILE\.local\bin"
  if (-not (Get-Command uvx -ErrorAction SilentlyContinue)) { throw "uvx still not found; install uv from https://docs.astral.sh/uv/getting-started/installation/" }
}

# --- windows-mcp (direct; guardrails rewires it below when built) -------
if (-not (Has-Server 'windows-mcp')) {
  opencode mcp add windows-mcp --global -- uvx windows-mcp serve
}
# protocol patch: windows-mcp serves the 2026-07-28 protocol.
# Mouse safety (2026-12-13, user: the cursor must not jump while they work):
# --control-idle-timeout 3600 - the AI may only take the desktop after 1 h of
# user idle; screenshots stay available any time (read-only).
$raw = Read-Cfg
if ($raw -match '"windows-mcp"') {
  if ($raw -notmatch '--control-idle-timeout') {
    $raw = $raw -replace '("windows-mcp"\s*:\s*\{[^}]*?"serve"\s*)(\])', '$1, "--control-idle-timeout", "3600" ]'
  }
  if ($raw -notmatch '"protocol"\s*:\s*"2026-07-28"') {
    $raw = $raw -replace '("windows-mcp"\s*:\s*\{[^}]*?"serve"[^}]*?\]\s*)', "`$1,`r`n        `"protocol`": `"2026-07-28`"`r`n      "
  }
  Set-Content $Cfg -Value $raw -Encoding UTF8 -NoNewline
  Write-Host "[windows-mcp] protocol 2026-07-28 + control-idle-timeout 3600 set"
}

# --- mcp-guardrails (build with .NET 10 SDK) -----------------------------
$dotnet = 'C:\Program Files\dotnet\dotnet.exe'
$hasSdk10 = $false
if (Test-Path $dotnet) { $hasSdk10 = [bool](& $dotnet --list-sdks 2>$null | Select-String '^10\.') }
if (-not $hasSdk10 -and (Get-Command winget -ErrorAction SilentlyContinue)) {
  Write-Host "[dotnet] installing .NET SDK 10 via winget (one-time, ~200 MB) ..."
  winget install -e --id Microsoft.DotNet.SDK.10 --accept-package-agreements --accept-source-agreements --silent
  if (Test-Path $dotnet) { $hasSdk10 = [bool](& $dotnet --list-sdks 2>$null | Select-String '^10\.') }
}

$guardOk = $false
if ($hasSdk10) {
  $repo = "$env:USERPROFILE\mcp-guardrails"
  if (-not (Test-Path $repo)) { git clone https://github.com/farzamtm/mcp-guardrails.git $repo }
  else { git -C $repo pull --ff-only }
  New-Item -ItemType Directory -Force $GuardBin | Out-Null
  # NuGetAudit=false: NU1903 (vulnerable Microsoft.Bcl.Cryptography 10.0.2) is error-by-default upstream.
  # PublishAot=false: NativeAOT needs the VS C++ linker; framework-dependent apphost runs on the .NET 10 runtime.
  & $dotnet publish "$repo\src\McpGuardrails.Cli" -c Release -r win-x64 -o $GuardBin -p:NuGetAudit=false -p:PublishAot=false
  if (Test-Path $GuardExe) { $guardOk = $true }
} else {
  Write-Host "[guardrails] .NET 10 SDK not found and winget unavailable - skipped (windows-mcp stays direct)."
}

if ($guardOk) {
  New-Item -ItemType Directory -Force $GuardDir | Out-Null
  @'
version: 1
defaults:
  env_passthrough: [PATH, PATHEXT, SystemRoot, windir, TEMP, TMP, LOCALAPPDATA, APPDATA, USERPROFILE, HOME]
servers:
  windows-mcp:
    command: uvx
    args: ["windows-mcp", "serve"]
'@ | Set-Content "$GuardDir\servers.yaml" -Encoding UTF8

  @'
budgets:
  session:
    max_calls: 1000
rules:
  - name: approve-powershell
    match:
      tool: "windows-mcp__*PowerShell*"
    decision: require_approval
    message: "PowerShell execution needs the user's approval before it runs."
  - name: approve-registry
    match:
      tool: "windows-mcp__*Registry*"
    decision: require_approval
    message: "Registry changes need the user's approval before they run."
  - name: deny-delete-tools
    match:
      tool: "*__*delete*"
    decision: deny
    message: "Delete tools are disabled by policy. Ask the user to do the deletion manually."
  - name: deny-Delete-tools
    match:
      tool: "*__*Delete*"
    decision: deny
    message: "Delete tools are disabled by policy. Ask the user to do the deletion manually."
'@ | Set-Content "$GuardDir\policy.yaml" -Encoding UTF8

  # Gate the rewire on a live handshake: guardrails' .NET client cannot negotiate
  # the 2026-07-28 protocol windows-mcp serves (measured 2026-12-13, incl. pin 0.8.8).
  # If list-upstream fails, windows-mcp stays direct and the proxy is left ready to wire.
  $env:GUARDRAILS_SERVERS = "$GuardDir\servers.yaml"
  $env:GUARDRAILS_POLICY  = "$GuardDir\policy.yaml"
  & $GuardExe list-upstream *> $null
  $guardHandshake = ($LASTEXITCODE -eq 0)
  Remove-Item Env:GUARDRAILS_SERVERS, Env:GUARDRAILS_POLICY -ErrorAction SilentlyContinue
  if (-not $guardHandshake) {
    Write-Host "[guardrails] downstream handshake failed (protocol) - windows-mcp stays DIRECT; proxy built and ready at $GuardExe"
  }

  # rewire: windows-mcp entry -> guardrails proxy (downstream defined in servers.yaml)
  $raw = Read-Cfg
  $esc = [regex]::Escape($GuardExe)
  if ($guardHandshake -and $raw -notmatch $esc) {
    $newBlock = @"
"windows-mcp": {
        "type": "local",
        "command": [
          "$GuardExe"
        ],
        "environment": {
          "GUARDRAILS_SERVERS": "$GuardDir\servers.yaml",
          "GUARDRAILS_POLICY": "$GuardDir\policy.yaml"
        }
      }
"@
    # (?s): the entry spans lines; without dotall the pattern silently matches nothing.
    $raw = $raw -replace '(?s)"windows-mcp"\s*:\s*\{.*?\}\s*(?=[,}])', $newBlock.TrimEnd()
    Set-Content $Cfg -Value $raw -Encoding UTF8 -NoNewline
    if ((Read-Cfg) -match [regex]::Escape($GuardExe)) {
      Write-Host "[guardrails] windows-mcp now runs behind the proxy (policy: $GuardDir\policy.yaml)"
    } else {
      Write-Host "[guardrails] WARNING: rewire did not apply - windows-mcp is still direct. Check the config block shape."
    }
  }
}

# --- context7 (remote docs) ----------------------------------------------
if (-not (Has-Server 'context7')) {
  opencode mcp add context7 --global --url https://mcp.context7.com/mcp
}

# --- github (remote, OAuth after install via /mcps) ----------------------
if (-not (Has-Server 'github')) {
  opencode mcp add github --global --url https://api.githubcopilot.com/mcp/
  Write-Host "[github] added - run /mcps in OpenCode and sign in to finish."
}

# --- serena (semantic coding) --------------------------------------------
if (-not (Get-Command serena -ErrorAction SilentlyContinue)) {
  Write-Host "[serena] installing (uv tool, python 3.13) ..."
  uv tool install -p 3.13 serena-agent
  $env:PATH += ";$env:USERPROFILE\.local\bin"
}
if (Get-Command serena -ErrorAction SilentlyContinue) {
  if (-not (Test-Path "$env:USERPROFILE\.serena")) { serena init }
  if (-not (Has-Server 'serena')) {
    $serenaExe = (Get-Command serena).Source
    # CLI rejects --flags in the server command; add bare, then patch args in the config.
    opencode mcp add serena --global -- $serenaExe start-mcp-server
    $raw = Read-Cfg
    if ($raw -match '"serena"') {
      $raw = $raw -replace '("serena"\s*:\s*\{[^}]*?"start-mcp-server"\s*)(\])', '$1, "--context", "ide-assistant", "--project-from-cwd" ]'
      # serena serves the 2026-07-28 protocol (same handshake patch as windows-mcp)
      if ($raw -notmatch '"protocol"\s*:\s*"2026-07-28"') {
        $raw = $raw -replace '("--project-from-cwd" \])', "`$1,`r`n        `"protocol`": `"2026-07-28`""
      }
      Set-Content $Cfg -Value $raw -Encoding UTF8 -NoNewline
      Write-Host "[serena] args patched (--context ide-assistant --project-from-cwd) + protocol 2026-07-28"
    }
  }
} else {
  Write-Host "[serena] install failed - skipped."
}

Write-Host "`n=== opencode mcp list ==="
opencode mcp list
