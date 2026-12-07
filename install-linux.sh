#!/usr/bin/env bash
# MoonAGY one-command installer for Linux, using the prebuilt binary that ships
# in this bundle's bin/ directory. No Go toolchain required.
#
#   ./install-linux.sh
#
# Env overrides:
#   MOONAGY_BIN_DIR   install dir (default: ~/.local/bin)
#   MOONAGY_SKIP_DOCTOR=1   skip the final health check
#   MOONAGY_SKIP_PLUGIN=1   do not touch the installed Antigravity plugin at all
set -euo pipefail

BUNDLE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="${MOONAGY_BIN_DIR:-${HOME}/.local/bin}"
BIN_PATH="${BIN_DIR}/moonagy"

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
say() { printf '%s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }

# --- pick the right prebuilt binary -----------------------------------------
case "$(uname -m)" in
  x86_64|amd64) ARCH=amd64 ;;
  aarch64|arm64) ARCH=arm64 ;;
  *) die "Unsupported CPU architecture: $(uname -m). Build from source instead (see HUONG-DAN-LINUX.md)." ;;
esac
ASSET="moonagy-linux-${ARCH}"
SRC_BIN="${BUNDLE_DIR}/bin/${ASSET}"
[[ -f "${SRC_BIN}" ]] || die "Prebuilt binary not found: ${SRC_BIN}"

# --- verify checksum (fail closed) ------------------------------------------
if [[ -f "${BUNDLE_DIR}/bin/SHA256SUMS.txt" ]]; then
  EXPECTED="$(awk -v a="${ASSET}" '$2 == a || $2 == "*"a {print $1; exit}' "${BUNDLE_DIR}/bin/SHA256SUMS.txt")"
  if [[ -n "${EXPECTED}" ]]; then
    if have sha256sum; then
      ACTUAL="$(sha256sum "${SRC_BIN}" | awk '{print $1}')"
    elif have shasum; then
      ACTUAL="$(shasum -a 256 "${SRC_BIN}" | awk '{print $1}')"
    else
      ACTUAL=""
      say "Warning: neither sha256sum nor shasum found — skipping checksum verification."
    fi
    if [[ -n "${ACTUAL}" ]]; then
      [[ "${ACTUAL}" == "${EXPECTED}" ]] || die "Checksum mismatch for ${ASSET} — aborting."
      say "✓ Checksum verified (${ASSET})"
    fi
  fi
fi

# --- install the binary -----------------------------------------------------
say "==> Installing binary to ${BIN_PATH}"
mkdir -p "${BIN_DIR}"
install -m 755 "${SRC_BIN}" "${BIN_PATH}"
say "✓ Installed: ${BIN_PATH}"

# --- background service + Antigravity hook ----------------------------------
say "==> Installing systemd --user service & Antigravity integration..."
if ! "${BIN_PATH}" install --sync; then
  say "Warning: automatic service setup failed. You can start the gateway manually:"
  say "  ${BIN_PATH} serve"
fi

# --- plugin (extracted from the binary's embedded copy) ---------------------
# SAFETY: 'install-plugin' deletes the target folder first. If Antigravity is
# running and holds a file open, that delete can fail halfway and leave the
# plugin folder empty (panel then shows 'request failed'). Skip the step when the
# installed plugin is already identical, and roll back if it did not complete.
PLUGIN_DST="${HOME}/.gemini/config/plugins/moonagy"
MARKER="sidecars/moonagy_studio/main.mjs"
sha_of() { [[ -f "$1" ]] || { printf ''; return; }; { sha256sum "$1" 2>/dev/null || shasum -a 256 "$1" 2>/dev/null; } | awk '{print $1}'; }
say "==> Installing MoonAGY Studio plugin..."
if [[ "${MOONAGY_SKIP_PLUGIN:-}" == "1" ]]; then
  say "    Skipped (MOONAGY_SKIP_PLUGIN=1)."
elif [[ -f "${BUNDLE_DIR}/source/gateway/plugin/plugin.json" ]]; then
  PLUGIN_SRC="${BUNDLE_DIR}/source/gateway/plugin"
  SRC_SHA="$(sha_of "${PLUGIN_SRC}/${MARKER}")"
  DST_SHA="$(sha_of "${PLUGIN_DST}/${MARKER}")"
  if [[ -n "${SRC_SHA}" && "${SRC_SHA}" == "${DST_SHA}" ]]; then
    say "    Plugin already up to date — skipped (nothing was overwritten)."
  else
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
    if [[ -d "${PLUGIN_DST}" ]]; then
      say "    Updating existing plugin folder in-place (no delete)..."
      shopt -s dotglob nullglob
      for item in "${PLUGIN_SRC}"/*; do
        name="$(basename "${item}")"
        if [[ -d "${item}" ]]; then
          # copy the CONTENTS, so an existing sub-folder is merged, not nested
          mkdir -p "${PLUGIN_DST}/${name}"
          cp -a "${item}/." "${PLUGIN_DST}/${name}/" 2>/dev/null || true
        else
          cp -a "${item}" "${PLUGIN_DST}/${name}" 2>/dev/null || true
        fi
      done
      shopt -u dotglob nullglob
      rm -f "${PLUGIN_DST}/hooks.json" 2>/dev/null || true
    else
      "${BIN_PATH}" install-plugin --source "${PLUGIN_SRC}" || true
      if [[ ! -f "${PLUGIN_DST}/plugin.json" ]]; then
        [[ -n "${BACKUP}" && -d "${BACKUP}" ]] && cp -a "${BACKUP}/." "${PLUGIN_DST}/" 2>/dev/null || true
        mkdir -p "${PLUGIN_DST}"
        cp -a "${PLUGIN_SRC}/." "${PLUGIN_DST}/" 2>/dev/null || true
      fi
    fi
    [[ -f "${PLUGIN_DST}/plugin.json" ]] && say "    Plugin files are in place." || say "    Warning: could not fully restore the plugin — close Antigravity, then re-run this script."
    [[ -n "${BACKUP}" && -d "${BACKUP}" ]] && rm -rf "${BACKUP}" 2>/dev/null || true
  fi
else
  if [[ -d "${PLUGIN_DST}" ]]; then
    say "    Existing plugin kept untouched (no bundled plugin source found)."
  else
    "${BIN_PATH}" install-plugin || true
  fi
fi

# --- diagnostics ------------------------------------------------------------
if [[ "${MOONAGY_SKIP_DOCTOR:-}" != "1" ]]; then
  say "==> Running diagnostics..."
  "${BIN_PATH}" doctor || true
fi

say ""
say "Ready."
say "  1. Open Antigravity -> MoonAGY Studio panel (or: moonagy add-provider / moonagy detect-local)."
say "  2. Add your provider and click Save & Apply."
if [[ ":${PATH}:" != *":${BIN_DIR}:"* ]]; then
  say ""
  say "Note: add ${BIN_DIR} to PATH to run 'moonagy' from a terminal:"
  say "  echo 'export PATH=\"${BIN_DIR}:\$PATH\"' >> ~/.bashrc"
fi
