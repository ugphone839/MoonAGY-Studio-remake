# fix-plugin.ps1 - repair the MoonAGY Studio plugin for Antigravity, in place.
#
# WHEN TO USE
#   The MoonAGY Studio panel shows "request failed", or the plugin folder at
#   %USERPROFILE%\.gemini\config\plugins\moonagy got emptied / half-deleted
#   (the old installer called RemoveAll on it while Antigravity held a lock).
#
# WHAT IT DOES
#   Copies the plugin files from this bundle over the installed folder.
#   It NEVER deletes the target folder - it only writes files on top of it,
#   so it cannot wipe your install and it is safe to run repeatedly.
#
#   powershell -ExecutionPolicy Bypass -File .\fix-plugin.ps1
#
# Env overrides:
#   MOONAGY_PLUGIN_DIR   target plugin dir (default: %USERPROFILE%\.gemini\config\plugins\moonagy)
#   MOONAGY_PLUGIN_SRC   use this plugin source folder instead of auto-detecting
#
# If the copy fails on sidecars\moonagy_studio\main.mjs, a process (Antigravity
# itself, or its node language server) is holding the file open: close
# Antigravity completely, run this again, then reopen it.
#
# ASCII only on purpose: Windows PowerShell 5.1 mis-reads UTF-8 files without a BOM.

$ErrorActionPreference = "Stop"

$ScriptDir =
    if ($PSScriptRoot) { $PSScriptRoot }
    elseif ($MyInvocation.MyCommand.Path) { Split-Path -Parent $MyInvocation.MyCommand.Path }
    else { (Get-Location).Path }

function Say([string]$m) { Write-Host $m }
function Fail([string]$m) { Write-Error $m; exit 1 }

$PluginDst =
    if ($env:MOONAGY_PLUGIN_DIR) { $env:MOONAGY_PLUGIN_DIR }
    else { Join-Path $env:USERPROFILE ".gemini\config\plugins\moonagy" }

# --- locate the plugin source (bundle layout, then repo layout) --------------
$candidates = New-Object System.Collections.Generic.List[string]
if ($env:MOONAGY_PLUGIN_SRC) { $candidates.Add($env:MOONAGY_PLUGIN_SRC) }
$candidates.Add((Join-Path $ScriptDir "source\gateway\plugin"))
$candidates.Add((Join-Path $ScriptDir "gateway\plugin"))
$parent = Split-Path -Parent $ScriptDir
if ($parent) { $candidates.Add((Join-Path $parent "gateway\plugin")) }

$PluginSrc = $null
foreach ($c in $candidates) {
    if (-not $c) { continue }
    if (Test-Path -LiteralPath (Join-Path $c "plugin.json")) { $PluginSrc = $c; break }
}
if (-not $PluginSrc) {
    Fail "Plugin source not found. Run this script from inside the extracted MoonAGY bundle (or the repo), or set MOONAGY_PLUGIN_SRC to the folder that contains plugin.json."
}

# --- locate the installed moonagy binary (to repoint mcp_config.json) --------
$BinPath = $null
$local = Join-Path $env:LOCALAPPDATA "moonagy\bin\moonagy.exe"
if (Test-Path -LiteralPath $local) {
    $BinPath = $local
} else {
    $cmd = Get-Command moonagy -ErrorAction SilentlyContinue
    if ($cmd) { $BinPath = $cmd.Source }
}

function Get-FileSha([string]$p) {
    if (Test-Path -LiteralPath $p) { return (Get-FileHash -Algorithm SHA256 -LiteralPath $p).Hash }
    return $null
}

# Rewrite only the value of the moonagy-telemetry "command" key, so the file
# keeps whatever formatting it already has (no full re-serialisation).
function Set-PluginMcpBinary([string]$dst, [string]$bin) {
    if (-not $bin) { return }
    $mcp = Join-Path $dst "mcp_config.json"
    if (-not (Test-Path -LiteralPath $mcp)) { return }
    try {
        $raw = [System.IO.File]::ReadAllText($mcp, [System.Text.Encoding]::UTF8)
        if ($raw -notmatch '"moonagy-telemetry"') { return }
        $esc = $bin.Replace('\', '\\').Replace('"', '\"')
        $rx = [regex]'"command"\s*:\s*"[^"]*"'
        if (-not $rx.IsMatch($raw)) { return }
        $new = $rx.Replace($raw, { param($m) '"command": "' + $esc + '"' }, 1)
        if ($new -ne $raw) {
            [System.IO.File]::WriteAllText($mcp, $new, (New-Object System.Text.UTF8Encoding($false)))
            Say "    Repointed mcp_config.json -> $bin"
        }
    } catch { Write-Warning "Could not update mcp_config.json: $_" }
}

# --- report the current state ------------------------------------------------
$markerRel = "sidecars\moonagy_studio\main.mjs"
$srcSha = Get-FileSha (Join-Path $PluginSrc $markerRel)
$dstSha = Get-FileSha (Join-Path $PluginDst $markerRel)
$before = @(Get-ChildItem -LiteralPath $PluginDst -Recurse -File -ErrorAction SilentlyContinue)

Say "==> Plugin source : $PluginSrc"
Say "==> Plugin target : $PluginDst"
Say "    files before  : $($before.Count)"
if ($srcSha -and $dstSha -and $srcSha -eq $dstSha) {
    Say "    main.mjs is already identical to the bundle copy."
}

# --- back up (never delete) --------------------------------------------------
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

# --- copy over the top (in place, no RemoveAll) ------------------------------
New-Item -ItemType Directory -Force -Path $PluginDst | Out-Null

$failed = New-Object System.Collections.Generic.List[string]
foreach ($item in (Get-ChildItem -LiteralPath $PluginSrc -Force)) {
    $dst = Join-Path $PluginDst $item.Name
    try {
        if ($item.PSIsContainer) {
            New-Item -ItemType Directory -Force -Path $dst | Out-Null
            $children = @(Get-ChildItem -LiteralPath $item.FullName -Force)
            if ($children.Count -gt 0) {
                # copy the CONTENTS, so an existing sub-folder is merged, not nested
                Copy-Item -Path (Join-Path $item.FullName '*') -Destination $dst -Recurse -Force -ErrorAction Stop
            }
        } else {
            Copy-Item -LiteralPath $item.FullName -Destination $dst -Force -ErrorAction Stop
        }
        Say "    OK  $($item.Name)"
    } catch {
        $failed.Add(("{0}  ({1})" -f $item.Name, $_.Exception.Message))
        Write-Warning "FAILED to copy $($item.Name): $($_.Exception.Message)"
    }
}

# --- stale lifecycle hook (crashed Antigravity IDE 2.5.x) --------------------
$staleHooks = Join-Path $PluginDst "hooks.json"
if (Test-Path -LiteralPath $staleHooks) {
    Remove-Item -Force -LiteralPath $staleHooks -ErrorAction SilentlyContinue
    Say "    Removed stale hooks.json"
}

Set-PluginMcpBinary $PluginDst $BinPath

# --- verify ------------------------------------------------------------------
$after = @(Get-ChildItem -LiteralPath $PluginDst -Recurse -File -ErrorAction SilentlyContinue)
$ok = (Test-Path -LiteralPath (Join-Path $PluginDst "plugin.json")) -and
      (Test-Path -LiteralPath (Join-Path $PluginDst $markerRel)) -and
      ($failed.Count -eq 0)

Say ""
Say "    files after   : $($after.Count)"
$newSha = Get-FileSha (Join-Path $PluginDst $markerRel)
if ($srcSha -and $newSha) {
    if ($srcSha -eq $newSha) { Say "    main.mjs      : matches the bundle copy (good)." }
    else { Say "    main.mjs      : STILL DIFFERS - it is locked by a running process." }
}

if (-not $ok) {
    Say ""
    Write-Warning "The plugin was NOT fully repaired. Blocker(s):"
    foreach ($f in $failed) { Say "    - $f" }
    Say ""
    Say "Fix: close Antigravity IDE completely (check Task Manager for Antigravity / node / npx),"
    Say "run this script again, then reopen Antigravity."
    if ($Backup) { Say "Your pre-repair copy is at: $Backup" }
    exit 1
}

Say ""
Say "Plugin repaired. Next:"
Say "  1. In Antigravity IDE press Ctrl+Shift+P -> 'Developer: Reload Window' -> Enter."
Say "  2. Open the MoonAGY Studio panel."
if ($Backup -and (Test-Path -LiteralPath $Backup)) {
    Remove-Item -Recurse -Force -LiteralPath $Backup -ErrorAction SilentlyContinue
}
exit 0
