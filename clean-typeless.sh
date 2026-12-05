#!/usr/bin/env bash
#
# WSL wrapper for clean-typeless.ps1.
# Runs the PowerShell cleaner through Windows interop.
#
# Usage:
#   ./clean-typeless.sh                # dry run
#   ./clean-typeless.sh -Backup -Apply # back up, then uninstall and clean
#
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ps1="$here/clean-typeless.ps1"

if ! command -v powershell.exe >/dev/null 2>&1; then
  echo "[error] powershell.exe not found." >&2
  echo "        Run this from WSL with Windows interop enabled, or run the .ps1 on Windows." >&2
  exit 1
fi

if ! command -v wslpath >/dev/null 2>&1; then
  echo "[error] wslpath not found; this wrapper is for WSL only." >&2
  exit 1
fi

win_ps1="$(wslpath -w "$ps1")"
exec powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$win_ps1" "$@"
