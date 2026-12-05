# typeless-cleaner

**Remove Typeless desktop app leftovers on Windows — program, cache, recordings, history, credentials, registry entries, and shortcuts.**

Typeless has no in-app "log out", and its uninstaller leaves a lot behind: encrypted login state, a local history database, hundreds of recordings, a Windows Credential Manager entry, and a silent auto-start registry key. This script inventories all of it and, with one flag, removes it.

> This is an **uninstall / cleanup** tool. It only touches local data on your own machine. It is not affiliated with Typeless, and it contains no device-ID reset, account pooling, or service-limit bypass logic.

---

## Who is this for

- You uninstalled Typeless, but data and login state are still on disk.
- You care about local privacy and want recordings, history, and credentials removed.
- You are reinstalling, or moving to another machine, and want a clean slate.
- You support other users and need a repeatable cleanup procedure.

## What it removes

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
| Updater cache | `%LOCALAPPDATA%\typeless-updater` |

## What it does NOT do

- Does **not** contact Typeless servers or change your account.
- Does **not** migrate or restore data.
- Does **not** reset or evade device/account limits.
- Does **not** support macOS. The storage locations differ on macOS.
- Does **not** touch browser site data (for example Chrome's data for `typeless.com`). Clear that in your browser if needed.
- Does **not** clean other Windows user profiles. Run it as the user who installed Typeless.

## Requirements

- Windows 10 / 11
- Windows PowerShell 5.1+ (built in)
- No administrator rights needed (Typeless installs per-user)
- Run as the same Windows user who installed Typeless

## Get it

```bash
git clone https://github.com/tulong66/typeless-cleaner.git
cd typeless-cleaner
```

No git? On GitHub, click **Code → Download ZIP**, then extract it.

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

## What a dry run looks like

```text
Typeless Cleaner (Windows)
===========================
[step] Found 5 item(s):

Kind     Path
----     ----
Data     C:\Users\<you>\AppData\Roaming\Typeless.exe
Data     C:\Users\<you>\AppData\Roaming\Typeless
Program  C:\Users\<you>\AppData\Local\Programs\Typeless
Updater  C:\Users\<you>\AppData\Local\typeless-updater
Shortcut C:\Users\<you>\Desktop\Typeless.lnk

[warn] Dry run only. Nothing was changed.
Re-run with -Apply to perform the cleanup:
  .\clean-typeless.ps1 -Apply
Add -Backup to keep recordings and history first.
```

## Parameters

| Parameter | Description |
|-----------|-------------|
| *(none)* | Dry run: print the inventory only |
| `-Apply` | Actually perform the cleanup |
| `-Backup` | Copy `Recordings/` and `typeless.db` to `%USERPROFILE%\typeless-backup-<timestamp>` before deletion |
| `-BackupPath <dir>` | Custom backup destination |
| `-KeepApp` | Keep the installed program; only clear data and login state |

`-Backup` deliberately **does not** back up `user-data.json` (it contains login tokens).

To restore a backup, copy `Recordings/` and `typeless.db` back into the app's data directory after reinstalling.

## Safety

- **Dry run by default.** Nothing is deleted unless you pass `-Apply`.
- Stops all Typeless processes first, so files are not locked.
- Uses the official uninstaller when present, then removes what it left behind.
- Re-scans after cleanup and exits `0` only when nothing remains.
- Deletion is permanent — deleted recordings and history cannot be recovered.
- Read the script before running it. It deletes files and registry keys under your user account.

## Exit codes

| Code | Meaning |
|------|---------|
| `0` | Nothing found, or cleanup completed with no leftovers (a kept program directory under `-KeepApp` is expected) |
| `1` | Cleanup finished but some items remain, or an item could not be removed |

## Troubleshooting

**`running scripts is disabled on this system`**
Use a one-off execution policy:
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\clean-typeless.ps1 -Apply
```

**`Access denied` / file in use**
Make sure Typeless is fully closed. The script stops its processes, but Explorer previews or antivirus scans can still lock files; retry after a moment.

**Antivirus flags the script**
PowerShell scripts that remove registry keys and credentials can trigger heuristics. Review the script and run it only from this repository.

**The taskbar icon is still there**
Sign out and back in, or restart Explorer.

**Still listed in Settings → Apps**
Refresh the page; the uninstaller removes the registry entry, so it should disappear.

**`powershell.exe` not found under WSL**
Enable Windows interoperability in WSL, or run the `.ps1` directly on Windows.

**Dry run finds nothing, but files still exist**
A different Typeless version may store data elsewhere. Open an issue with your Windows version, Typeless version, and the dry-run output.

## Supported versions

| Component | Supported |
|-----------|-----------|
| Windows | 10 / 11 |
| PowerShell | Windows PowerShell 5.1+ |
| Typeless for Windows | Written against the 2.14.0 layout; other versions untested |

Newer Typeless versions may change storage paths. Run the dry run first and compare the inventory.

## FAQ

**Does this log me out / reset my device identity?**
It removes local app data, including the local identifier cache and credential. That is a side effect of a full uninstall, not a feature. This project is not intended for evading device or account limits.

**Will it delete my recordings?**
Only with `-Apply`. Add `-Backup` to keep a copy of recordings and the history database first.

**Does it work on macOS?**
No. This project targets the Windows build. The storage locations differ on macOS.

**Do I need administrator rights?**
No. Typeless installs per-user, and the script only touches `HKCU` and the current user's AppData.

## Contributing

Issues and pull requests are welcome. When reporting a problem, include:

- Windows version and Typeless version
- The dry-run output (redact your username if you prefer)
- What you expected and what happened

## Disclaimer

Not affiliated with Typeless. Use at your own risk. Make sure you really want to delete local data before running with `-Apply`, and comply with the terms of service of any software you use.

## License

MIT — see [LICENSE](LICENSE).

---

## 中文说明

**Typeless 桌面端残留清理工具（Windows）**

Typeless 没有退出登录入口，卸载器又只删程序目录，会留下加密登录态、历史库、录音、Windows 凭据、注册表自启项等。本脚本先盘点、再按需清理。

### 适合谁

- 已卸载 Typeless，但磁盘上还有数据和登录态；
- 在意本地隐私，想删除录音、历史和凭证；
- 准备重装或换机，想先做一次干净清理；
- 需要帮别人做可重复的清理流程。

### 它不做什么

- 不连接 Typeless 服务器，不修改你的账号；
- 不迁移或恢复数据；
- 不重置设备 ID，也不绕过设备/账号限制；
- 不支持 macOS；
- 不处理浏览器站点数据（如 Chrome 里 `typeless.com` 的数据），需要时请在浏览器里单独清除；
- 不清理其他 Windows 用户目录，请用安装 Typeless 的那个用户运行。

### 获取

```bash
git clone https://github.com/tulong66/typeless-cleaner.git
cd typeless-cleaner
```

不想用 git，可在 GitHub 页面点 **Code → Download ZIP** 解压。

### 使用

```powershell
.\clean-typeless.ps1                 # 看清单，不改任何东西
.\clean-typeless.ps1 -Backup -Apply  # 备份录音/历史库后卸载清理
.\clean-typeless.ps1 -KeepApp -Apply # 只清数据，保留程序
```

执行策略被拦时：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\clean-typeless.ps1 -Apply
```

WSL 下用 `./clean-typeless.sh`，参数相同。

### 参数

| 参数 | 说明 |
|------|------|
| 无 | dry-run，只列出将被清理的项 |
| `-Apply` | 真正执行清理 |
| `-Backup` | 删除前把 `Recordings/` 和 `typeless.db` 备份到 `%USERPROFILE%\typeless-backup-<时间戳>` |
| `-BackupPath <dir>` | 自定义备份目录 |
| `-KeepApp` | 保留已安装程序，只清数据和登录态 |

`-Backup` **不会**备份 `user-data.json`（含登录令牌）。恢复时，把 `Recordings/` 和 `typeless.db` 拷回应用数据目录即可。

### 支持范围与退出码

- Windows 10/11，Windows PowerShell 5.1+，Typeless for Windows（按 2.14.0 的目录结构编写，其他版本未测试）。
- 退出码 `0`：无残留或清理成功；`1`：仍有项目未清理掉。

### 安全提示

默认 dry-run，必须加 `-Apply` 才会删除；删除不可恢复，运行前请确认。脚本只操作当前用户目录和 `HKCU`，不需要管理员权限。
