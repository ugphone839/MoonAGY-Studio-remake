#!/usr/bin/env bash
# fix-plugin.sh - repair the MoonAGY Studio plugin for Antigravity, in place.
#
# WHEN TO USE
#   The MoonAGY Studio panel shows "request failed", or the plugin folder at
#   ~/.gemini/config/plugins/moonagy got emptied / half-deleted (the old
#   installer called RemoveAll on it while Antigravity held a lock).
#
# WHAT IT DOES
#   Copies the plugin files from this bundle over the installed folder.
#   It NEVER deletes the target folder - it only writes files on top of it,
#   so it cannot wipe your install and it is safe to run repeatedly.
#
#   ./fix-plugin.sh
#
# Env overrides:
#   MOONAGY_PLUGIN_DIR   target plugin dir (default: ~/.gemini/config/plugins/moonagy)
#   MOONAGY_PLUGIN_SRC   use this plugin source folder instead of auto-detecting
#
# If the copy fails on sidecars/moonagy_studio/main.mjs, a process (Antigravity
# itself, or its node language server) is holding the file open: close
# Antigravity completely, run this again, then reopen it.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DST="${MOONAGY_PLUGIN_DIR:-${HOME}/.gemini/config/plugins/moonagy}"
MARKER="sidecars/moonagy_studio/main.mjs"

say() { printf '%s\n' "$*"; }
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

sha_of() { [[ -f "$1" ]] || { printf ''; return; }; { sha256sum "$1" 2>/dev/null || shasum -a 256 "$1" 2>/dev/null; } | awk '{print $1}'; }

# --- locate the plugin source (bundle layout, then repo layout) --------------
PLUGIN_SRC=""
for c in "${MOONAGY_PLUGIN_SRC:-}" "${SCRIPT_DIR}/source/gateway/plugin" "${SCRIPT_DIR}/gateway/plugin" "${SCRIPT_DIR}/../gateway/plugin"; do
  [[ -n "${c}" && -f "${c}/plugin.json" ]] || continue
  PLUGIN_SRC="${c}"
  break
done
[[ -n "${PLUGIN_SRC}" ]] || die "Plugin source not found. Run this from inside the extracted MoonAGY bundle (or the repo), or set MOONAGY_PLUGIN_SRC to the folder containing plugin.json."

# --- locate the installed moonagy binary (to repoint mcp_config.json) --------
BIN_PATH=""
if [[ -x "${HOME}/.local/bin/moonagy" ]]; then
  BIN_PATH="${HOME}/.local/bin/moonagy"
elif have moonagy; then
  BIN_PATH="$(command -v moonagy)"
fi

# --- report the current state ------------------------------------------------
SRC_SHA="$(sha_of "${PLUGIN_SRC}/${MARKER}")"
DST_SHA="$(sha_of "${PLUGIN_DST}/${MARKER}")"
BEFORE=0
[[ -d "${PLUGIN_DST}" ]] && BEFORE="$(find "${PLUGIN_DST}" -type f 2>/dev/null | wc -l | tr -d ' ')"

say "==> Plugin source : ${PLUGIN_SRC}"
say "==> Plugin target : ${PLUGIN_DST}"
say "    files before  : ${BEFORE}"
if [[ -n "${SRC_SHA}" && "${SRC_SHA}" == "${DST_SHA}" ]]; then
  say "    main.mjs is already identical to the bundle copy."
fi

# --- back up (never delete) --------------------------------------------------
BACKUP=""
if [[ -f "${PLUGIN_DST}/plugin.json" ]]; then
  BACKUP="$(mktemp -d)/moonagy-plugin-backup"
  if cp -a "${PLUGIN_DST}" "${BACKUP}" 2>/dev/null; then
    say "    Backed up the current plugin to ${BACKUP}"
  else
    BACKUP=""
    say "    Warning: could not back up the current plugin."
  fi
fi

# --- copy over the top (in place, no delete) --------------------------------
mkdir -p "${PLUGIN_DST}"
FAILED=0
shopt -s dotglob nullglob
for item in "${PLUGIN_SRC}"/*; do
  name="$(basename "${item}")"
  if [[ -d "${item}" ]]; then
    # copy the CONTENTS, so an existing sub-folder is merged, not nested
    mkdir -p "${PLUGIN_DST}/${name}"
    if cp -a "${item}/." "${PLUGIN_DST}/${name}/" 2>/dev/null; then
      say "    OK  ${name}"
    else
      say "    FAILED to copy ${name} (locked by a running process?)"
      FAILED=1
    fi
  else
    if cp -a "${item}" "${PLUGIN_DST}/${name}" 2>/dev/null; then
      say "    OK  ${name}"
    else
      say "    FAILED to copy ${name} (locked by a running process?)"
      FAILED=1
    fi
  fi
done
shopt -u dotglob nullglob

# --- stale lifecycle hook (crashed Antigravity IDE 2.5.x) -------------------
rm -f "${PLUGIN_DST}/hooks.json" 2>/dev/null || true

# --- repoint the MCP server command to the installed binary -----------------
# Only the value of the "command" key is rewritten, so the file keeps whatever
# formatting it already has (no full re-serialisation).
MCP="${PLUGIN_DST}/mcp_config.json"
if [[ -n "${BIN_PATH}" && -f "${MCP}" ]] && have python3; then
  python3 - "${MCP}" "${BIN_PATH}" <<'PY' || true
import re, sys
p, b = sys.argv[1], sys.argv[2]
s = open(p, encoding="utf-8").read()
if '"moonagy-telemetry"' in s:
    esc = b.replace("\\", "\\\\").replace('"', '\\"')
    s2, n = re.subn(r'"command"\s*:\s*"[^"]*"',
                    lambda m: '"command": "%s"' % esc, s, count=1)
    if n:
        open(p, "w", encoding="utf-8").write(s2)
PY
fi

# --- verify -----------------------------------------------------------------
AFTER=0
[[ -d "${PLUGIN_DST}" ]] && AFTER="$(find "${PLUGIN_DST}" -type f 2>/dev/null | wc -l | tr -d ' ')"
NEW_SHA="$(sha_of "${PLUGIN_DST}/${MARKER}")"

say ""
say "    files after   : ${AFTER}"
if [[ -n "${SRC_SHA}" && "${SRC_SHA}" == "${NEW_SHA}" ]]; then
  say "    main.mjs      : matches the bundle copy (good)."
elif [[ -n "${SRC_SHA}" ]]; then
  say "    main.mjs      : STILL DIFFERS - it is locked by a running process."
fi

if [[ "${FAILED}" -ne 0 || ! -f "${PLUGIN_DST}/plugin.json" || ! -f "${PLUGIN_DST}/${MARKER}" ]]; then
  say ""
  say "Warning: the plugin was NOT fully repaired."
  say "Fix: close Antigravity completely (check for lingering node processes),"
  say "run this script again, then reopen Antigravity."
  [[ -n "${BACKUP}" ]] && say "Your pre-repair copy is at: ${BACKUP}"
  exit 1
fi

say ""
say "Plugin repaired. Next:"
say "  1. In Antigravity press Ctrl+Shift+P -> 'Developer: Reload Window' -> Enter."
say "  2. Open the MoonAGY Studio panel."
[[ -n "${BACKUP}" && -d "${BACKUP}" ]] && rm -rf "${BACKUP}" 2>/dev/null || true
exit 0
