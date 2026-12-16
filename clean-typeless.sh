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

# Auto-refresh stale WSL_INTEROP socket (common in long-lived tmux/Herdr panes).
if command -v cmd.exe >/dev/null 2>&1; then
  if ! timeout 3 cmd.exe /c exit 0 >/dev/null 2>&1 </dev/null; then
    for sock in $(ls -t /run/WSL/*_interop 2>/dev/null); do
      if timeout 3 env WSL_INTEROP="$sock" cmd.exe /c exit 0 >/dev/null 2>&1 </dev/null; then
        export WSL_INTEROP="$sock"
        break
      fi
    done
  fi
fi

win_ps1="$(wslpath -w "$ps1")"
exec powershell.exe -NoProfile -NonInteractive -InputFormat None -ExecutionPolicy Bypass -File "$win_ps1" "$@" </dev/null
