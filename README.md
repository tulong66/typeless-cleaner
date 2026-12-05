# typeless-cleaner

**Remove Typeless desktop app leftovers on Windows — program, cache, recordings, history, credentials, registry entries, and shortcuts.**

Typeless has no in-app "log out", and its uninstaller leaves a lot behind: encrypted login state, a local history database, hundreds of recordings, a Windows Credential Manager entry, and a silent auto-start registry key. This script inventories all of it and, with one flag, removes it.

> This is an **uninstall / cleanup** tool. It only touches local data on your own machine. It is not affiliated with Typeless, and it contains no device-ID reset, account pooling, or service-limit bypass logic.

---

## Why

A normal uninstall typically removes only the program directory. These usually remain:

| Leftover | Location |
|----------|----------|
| Encrypted login state | `%APPDATA%\Typeless.exe\user-data.json` |
| History database | `%APPDATA%\Typeless.exe\typeless.db` |
| Recordings | `%APPDATA%\Typeless.exe\Recordings\` |
| Browser/Electron caches | `%APPDATA%\Typeless.exe\Cache`, `Local Storage`, `Logs` |
| Device identifier cache | `%APPDATA%\Typeless\Cache\device.cache` |
| Windows credential | Credential Manager: `Typeless.deviceIdentifier` |
| Silent auto-start | `HKCU\...\CurrentVersion\Run\Typeless.exe` |
| URL protocol | `HKCU\Software\Classes\typeless` |
| Shortcuts | Desktop, Start Menu, taskbar pin |

`clean-typeless.ps1` clears all of the above.

## Requirements

- Windows 10 / 11
- Windows PowerShell 5.1+ (built in)
- No administrator rights needed (Typeless installs per-user)

## Quick start

Open PowerShell in this directory:

```powershell
# 1. Dry run — list what would be removed, change nothing
.\clean-typeless.ps1

# 2. Back up recordings + history, then uninstall and clean
.\clean-typeless.ps1 -Backup -Apply

# 3. Keep the app installed, only wipe its data and login state
.\clean-typeless.ps1 -KeepApp -Apply

# 4. Uninstall and clean without a backup
.\clean-typeless.ps1 -Apply
```

If script execution is blocked, run it with a one-off policy:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\clean-typeless.ps1 -Apply
```

### From WSL

```bash
./clean-typeless.sh              # dry run
./clean-typeless.sh -Backup -Apply
```

The wrapper calls `powershell.exe`, so it operates on the Windows-side installation, not on files inside WSL.

## Parameters

| Parameter | Description |
|-----------|-------------|
| *(none)* | Dry run: print the inventory only |
| `-Apply` | Actually perform the cleanup |
| `-Backup` | Copy `Recordings/` and `typeless.db` to `%USERPROFILE%\typeless-backup-<timestamp>` before deletion |
| `-BackupPath <dir>` | Custom backup destination |
| `-KeepApp` | Keep the installed program; only clear data and login state |

`-Backup` deliberately **does not** back up `user-data.json` (it contains login tokens).

## Safety

- **Dry run by default.** Nothing is deleted unless you pass `-Apply`.
- Stops all Typeless processes first, so files are not locked.
- Uses the official uninstaller when present, then removes what it left behind.
- Re-scans after cleanup and exits `0` only when nothing remains.
- Deletion is permanent — deleted recordings and history cannot be recovered.

## FAQ

**Does this log me out / reset my device identity?**
It removes local app data, including the local identifier cache and credential. That is a side effect of a full uninstall, not a feature. This project is not intended for evading device or account limits.

**Will it delete my recordings?**
Only with `-Apply`. Add `-Backup` to keep a copy of recordings and the history database first.

**Does it work on macOS?**
No. This project targets the Windows build. The storage locations differ on macOS.

**The app is still listed in Settings → Apps.**
Refresh the page; the uninstaller removes the registry entry, so it should disappear.

## Disclaimer

Not affiliated with Typeless. Use at your own risk. Make sure you really want to delete local data before running with `-Apply`, and comply with the terms of service of any software you use.

## License

MIT — see [LICENSE](LICENSE).

---

## 中文说明

**Typeless 桌面端残留清理工具（Windows）**

Typeless 没有退出登录入口，卸载器又只删程序目录，会留下加密登录态、历史库、录音、Windows 凭据、注册表自启项等。本脚本先盘点、再按需清理。

- 默认 **dry-run**，不加 `-Apply` 不改任何东西
- `-Backup` 先备份录音与历史库（**不备份登录凭证**）
- `-KeepApp` 只清数据、保留程序
- 只处理本机数据，不包含设备 ID 重置、号池等绕过服务限制的功能

```powershell
.\clean-typeless.ps1                 # 看清单
.\clean-typeless.ps1 -Backup -Apply  # 备份后卸载清理
```

WSL 下用 `./clean-typeless.sh`。清理范围、参数与上面英文部分一致。
