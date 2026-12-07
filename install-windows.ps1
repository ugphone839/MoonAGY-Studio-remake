# MoonAGY one-command installer for Windows (PowerShell).
# Uses the prebuilt binary that ships inside this bundle (bin\moonagy-windows-amd64.exe).
# No Go toolchain required.
#
#   powershell -ExecutionPolicy Bypass -File .\install-windows.ps1
#
# Env overrides:
#   MOONAGY_BIN_DIR      install dir (default: %LOCALAPPDATA%\moonagy\bin)
#   MOONAGY_SKIP_DOCTOR=1      skip the final health check
#   MOONAGY_SKIP_CHECKSUM=1    skip SHA-256 verification (NOT recommended)
#   MOONAGY_SKIP_PLUGIN=1      do not touch the installed Antigravity plugin at all
#   MOONAGY_BASE_URL           override release base URL for the download fallback
#
# ASCII only on purpose: Windows PowerShell 5.1 mis-reads UTF-8 files without a BOM.

$ErrorActionPreference = "Stop"

$ScriptDir =
    if ($PSScriptRoot) { $PSScriptRoot }
    elseif ($MyInvocation.MyCommand.Path) { Split-Path -Parent $MyInvocation.MyCommand.Path }
    else { (Get-Location).Path }

$Asset    = "moonagy-windows-amd64.exe"
$BinDir   = if ($env:MOONAGY_BIN_DIR) { $env:MOONAGY_BIN_DIR } else { Join-Path $env:LOCALAPPDATA "moonagy\bin" }
$BinPath  = Join-Path $BinDir "moonagy.exe"
$Base     = if ($env:MOONAGY_BASE_URL) { $env:MOONAGY_BASE_URL.TrimEnd('/') } else { "https://github.com/ugphone839/MoonAGY-Studio-remake-/releases/latest/download" }

function Say([string]$m) { Write-Host $m }
function Fail([string]$m) { Write-Error $m; exit 1 }

# --- architecture check ------------------------------------------------------
$arch = $env:PROCESSOR_ARCHITECTURE
Say "==> Detected CPU architecture: $arch"
if ($arch -eq "ARM64") {
    Write-Warning "This bundle ships an x64 (amd64) binary. Windows on ARM will run it under x64 emulation."
} elseif ($arch -ne "AMD64" -and $arch -ne "x86") {
    Write-Warning "Unrecognised architecture '$arch'. If the install fails, rebuild from source (see HUONG-DAN-WINDOWS.md)."
}

# --- TLS 1.2 for older Windows PowerShell ------------------------------------
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls11
} catch { }

function Fetch([string]$url, [string]$dest) {
    Say "    downloading $url"
    $tmp = "$dest.download"
    Invoke-WebRequest -Uri $url -OutFile $tmp -UseBasicParsing
    Move-Item -Force $tmp $dest
}

# --- locate / obtain the binary ---------------------------------------------
New-Item -ItemType Directory -Force -Path $BinDir | Out-Null
$LocalBin = Join-Path $ScriptDir "bin\$Asset"
$SrcBin   = Join-Path $env:TEMP $Asset

if (Test-Path $LocalBin) {
    Say "==> Using bundled binary: $LocalBin"
    Copy-Item -Force $LocalBin $SrcBin
} else {
    Say "==> Bundled binary not found, falling back to the GitHub Release download..."
    Fetch "$Base/$Asset" $SrcBin
}

# --- verify checksum (fail closed) -------------------------------------------
if ($env:MOONAGY_SKIP_CHECKSUM -eq "1") {
    Write-Warning "Skipping checksum verification (MOONAGY_SKIP_CHECKSUM=1)."
} else {
    $SumsPath = Join-Path $ScriptDir "bin\SHA256SUMS.txt"
    if (-not (Test-Path $SumsPath)) {
        try { Fetch "$Base/SHA256SUMS.txt" $SumsPath } catch { $SumsPath = $null }
    }
    if ($SumsPath -and (Test-Path $SumsPath)) {
        $expected = $null
        foreach ($line in Get-Content $SumsPath) {
            $parts = ($line -split '\s+') | Where-Object { $_ -ne "" }
            if ($parts.Count -ge 2) {
                $name = $parts[1].TrimStart('*')
                if ($name -eq $Asset) { $expected = $parts[0].ToLower(); break }
            }
        }
        if ($expected) {
            $actual = (Get-FileHash -Algorithm SHA256 -Path $SrcBin).Hash.ToLower()
            if ($actual -ne $expected) {
                Remove-Item -Force $SrcBin -ErrorAction SilentlyContinue
                Fail "Checksum mismatch for $Asset - aborting. (expected $expected, got $actual)"
            }
            Say "    SHA-256 verified ($Asset)"
        } else {
            Write-Warning "No entry for $Asset in SHA256SUMS.txt - skipping verification."
        }
    } else {
        Write-Warning "SHA256SUMS.txt unavailable - skipping verification."
    }
}

# --- install the binary ------------------------------------------------------
$running = Get-Process -Name moonagy -ErrorAction SilentlyContinue
if ($running) {
    Say "==> Stopping the currently running moonagy gateway..."
    $running | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 800
}
Say "==> Installing binary to $BinPath"
Copy-Item -Force $SrcBin $BinPath
Remove-Item -Force $SrcBin -ErrorAction SilentlyContinue

# --- PATH --------------------------------------------------------------------
$UserPath = [Environment]::GetEnvironmentVariable("Path", "User")
$Parts = ($UserPath -split ";") | Where-Object { $_ -and $_.Trim() -ne "" }
if ($Parts -notcontains $BinDir) {
    [Environment]::SetEnvironmentVariable("Path", (($Parts + $BinDir) -join ";"), "User")
    Say "    Added $BinDir to User PATH"
}
if (("$env:Path" -split ";") -notcontains $BinDir) { $env:Path = "$env:Path;$BinDir" }

# --- background startup + Antigravity integration ---------------------------
Say "==> Installing Startup launcher & Antigravity integration..."
try {
    & $BinPath install --sync
    if ($LASTEXITCODE -ne 0) { Write-Warning "moonagy install exited with code $LASTEXITCODE" }
} catch {
    Write-Warning "Automatic startup setup failed: $_. You can start the gateway manually: `"$BinPath`" serve"
}

# --- plugin (prefer the copy in this bundle) --------------------------------
# SAFETY: 'moonagy install-plugin' calls RemoveAll on the target folder first.
# If Antigravity currently holds a file or folder handle open (very common
# while the IDE is running), RemoveAll fails midway and leaves the plugin folder
# half-empty, breaking IDE requests.
# Therefore:
#   1. Honor MOONAGY_SKIP_PLUGIN=1.
#   2. Skip completely when the installed marker file is already identical.
#   3. If the target folder already exists at all, NEVER call RemoveAll /
#      install-plugin: back up first and overlay files in-place cleanly.
#   4. Only call install-plugin on a brand-new folder, with Copy-Item fallback.
$PluginDst = Join-Path $env:USERPROFILE ".gemini\config\plugins\moonagy"
$PluginSrc = Join-Path $ScriptDir "source\gateway\plugin"
$MarkerRel = "sidecars\moonagy_studio\main.mjs"
$DstMarker = Join-Path $PluginDst $MarkerRel
$SrcMarker = Join-Path $PluginSrc $MarkerRel

function Get-FileSha([string]$p) {
    if (Test-Path -LiteralPath $p) { return (Get-FileHash -Algorithm SHA256 -LiteralPath $p).Hash }
    return $null
}

function Remove-StaleHooks([string]$dst) {
    $stale = Join-Path $dst "hooks.json"
    if (Test-Path -LiteralPath $stale) {
        Remove-Item -Force -LiteralPath $stale -ErrorAction SilentlyContinue
    }
}

function Set-PluginMcpBinary([string]$dst, [string]$bin) {
    $mcp = Join-Path $dst "mcp_config.json"
    if (-not (Test-Path -LiteralPath $mcp)) { return }
    try {
        $raw = [System.IO.File]::ReadAllText($mcp, [System.Text.Encoding]::UTF8)
        $doc = $raw | ConvertFrom-Json
        if ($doc.mcpServers -and $doc.mcpServers.'moonagy-telemetry') {
            $doc.mcpServers.'moonagy-telemetry'.command = $bin
            $json = ($doc | ConvertTo-Json -Depth 10) + "`n"
            [System.IO.File]::WriteAllText($mcp, $json, (New-Object System.Text.UTF8Encoding($false)))
        }
    } catch { }
}

Say "==> Installing MoonAGY Studio plugin..."
$srcSha = Get-FileSha $SrcMarker
$dstSha = Get-FileSha $DstMarker

if ($env:MOONAGY_SKIP_PLUGIN -eq "1") {
    Say "    Skipped (MOONAGY_SKIP_PLUGIN=1)."
} elseif ($srcSha -and $dstSha -and ($srcSha -eq $dstSha)) {
    Say "    Plugin already up to date - skipped (nothing was overwritten)."
} else {
    $Backup = $null
    if (Test-Path -LiteralPath (Join-Path $PluginDst "plugin.json")) {
        $Backup = Join-Path $env:TEMP ("moonagy-plugin-backup-" + [guid]::NewGuid().ToString("N"))
        try {
            Copy-Item -Recurse -Force -LiteralPath $PluginDst -Destination $Backup -ErrorAction Stop
            Say "    Backed up the current plugin to $Backup"
        } catch {
            $Backup = $null
            Write-Warning "Could not back up the current plugin: $_"
        }
    }

    if (Test-Path -LiteralPath $PluginDst) {
        if (Test-Path -LiteralPath (Join-Path $PluginSrc "plugin.json")) {
            Say "    Updating existing plugin folder in-place (no delete)..."
            try {
                Copy-Item -Recurse -Force (Join-Path $PluginSrc "*") $PluginDst -ErrorAction Stop
                Remove-StaleHooks $PluginDst
                Set-PluginMcpBinary $PluginDst $BinPath
            } catch {
                Write-Warning "In-place plugin update failed (Antigravity may be locking main.mjs): $_"
                if ($Backup -and (Test-Path -LiteralPath $Backup)) {
                    Say "    Rolling back to the previous plugin..."
                    Copy-Item -Recurse -Force (Join-Path $Backup "*") $PluginDst -ErrorAction SilentlyContinue
                }
            }
        } else {
            Write-Warning "Plugin folder exists and bundled plugin source is missing; keeping existing plugin untouched."
        }
    } else {
        try {
            if (Test-Path -LiteralPath (Join-Path $PluginSrc "plugin.json")) {
                & $BinPath install-plugin --source $PluginSrc
            } else {
                & $BinPath install-plugin
            }
        } catch {
            Write-Warning "install-plugin reported an error: $_"
        }
        if ((-not (Test-Path -LiteralPath (Join-Path $PluginDst "plugin.json"))) -and (Test-Path -LiteralPath (Join-Path $PluginSrc "plugin.json"))) {
            New-Item -ItemType Directory -Force -Path $PluginDst | Out-Null
            Copy-Item -Recurse -Force (Join-Path $PluginSrc "*") $PluginDst -ErrorAction SilentlyContinue
            Remove-StaleHooks $PluginDst
            Set-PluginMcpBinary $PluginDst $BinPath
        }
    }

    if (Test-Path -LiteralPath (Join-Path $PluginDst "plugin.json")) {
        Say "    Plugin files are in place."
    } else {
        Write-Warning "Could not verify plugin installation. Close Antigravity IDE completely, then copy source\gateway\plugin\* into $PluginDst."
    }

    if ($Backup -and (Test-Path -LiteralPath $Backup)) {
        Remove-Item -Recurse -Force -LiteralPath $Backup -ErrorAction SilentlyContinue
    }
}

# --- diagnostics ------------------------------------------------------------
if ($env:MOONAGY_SKIP_DOCTOR -ne "1") {
    Say "==> Running diagnostics..."
    try { & $BinPath doctor } catch { Write-Warning "doctor failed: $_" }
}

Say ""
Say "Ready."
Say "  1. Open Antigravity IDE -> MoonAGY Studio panel."
Say "  2. Add your provider (Base URL + API key), or click Detect local, then Save & Apply."
Say "  3. Reload the IDE window once: Ctrl+Shift+P -> Developer: Reload Window -> Enter."
