<#
.SYNOPSIS
    Clean up Typeless desktop app leftovers on Windows.

.DESCRIPTION
    Inventories and (with -Apply) removes Typeless data, uninstalls the app,
    and deletes residual credentials, registry entries, and shortcuts.

    Dry run by default: without -Apply, nothing is modified.

.PARAMETER Apply
    Perform the cleanup. Without this switch the script only prints an inventory.

.PARAMETER Backup
    Copy user content (Recordings/ and typeless.db) to a backup folder before
    deletion. Login credentials (user-data.json) are intentionally NOT backed up.

.PARAMETER BackupPath
    Destination for -Backup. Defaults to
    $env:USERPROFILE\typeless-backup-<timestamp>.

.PARAMETER KeepApp
    Keep the installed program. Only clear login state and local data.

.EXAMPLE
    .\clean-typeless.ps1
    Show what would be removed (dry run).

.EXAMPLE
    .\clean-typeless.ps1 -Backup -Apply
    Back up recordings and history, then fully uninstall and clean up.

.EXAMPLE
    .\clean-typeless.ps1 -KeepApp -Apply
    Keep the app installed but wipe its local data and login state.
#>
[CmdletBinding()]
param(
    [switch]$Apply,
    [switch]$Backup,
    [string]$BackupPath,
    [switch]$KeepApp
)

$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Targets (resolved dynamically so the script works for any user)
# ---------------------------------------------------------------------------
$AppData      = $env:APPDATA
$LocalAppData = $env:LOCALAPPDATA
$UserProfile  = $env:USERPROFILE

$DataDirs = @(
    (Join-Path $AppData      'Typeless.exe'),
    (Join-Path $AppData      'Typeless'),
    (Join-Path $AppData      'now.typeless.desktop'),
    (Join-Path $LocalAppData 'Typeless'),
    (Join-Path $LocalAppData 'now.typeless.desktop')
)

$ProgramDirs = @(
    (Join-Path $LocalAppData 'Programs\Typeless')
)

$UpdaterDirs = @(
    (Join-Path $LocalAppData 'typeless-updater')
)

$Shortcuts = @(
    (Join-Path $UserProfile 'Desktop\Typeless.lnk'),
    (Join-Path $UserProfile 'OneDrive\Desktop\Typeless.lnk'),
    (Join-Path $AppData     'Microsoft\Windows\Start Menu\Programs\Typeless.lnk'),
    (Join-Path $AppData     'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\Typeless.lnk')
)

$RunKey        = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$UrlProtocol   = 'HKCU:\Software\Classes\typeless'
$MicRoot       = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone\NonPackaged'
$UninstallRoot = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall'
$TileRoot      = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Start\TileProperties'
$CloudRoot     = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount'

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
function Write-Step($msg) { Write-Host "[step] $msg" -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host "[ ok ] $msg" -ForegroundColor Green }
function Write-Warn($msg) { Write-Host "[warn] $msg" -ForegroundColor Yellow }

function Get-Inventory {
    $items = New-Object System.Collections.Generic.List[object]

    foreach ($d in $DataDirs) {
        if (Test-Path -LiteralPath $d) {
            [void]$items.Add([pscustomobject]@{ Kind = 'Data'; Path = $d })
        }
    }
    foreach ($d in $ProgramDirs) {
        if (Test-Path -LiteralPath $d) {
            [void]$items.Add([pscustomobject]@{ Kind = 'Program'; Path = $d })
        }
    }
    foreach ($d in $UpdaterDirs) {
        if (Test-Path -LiteralPath $d) {
            [void]$items.Add([pscustomobject]@{ Kind = 'Updater'; Path = $d })
        }
    }
    foreach ($s in $Shortcuts) {
        if (Test-Path -LiteralPath $s) {
            [void]$items.Add([pscustomobject]@{ Kind = 'Shortcut'; Path = $s })
        }
    }

    $cred = cmdkey.exe /list 2>$null | Select-String -Pattern 'Typeless'
    if ($cred) {
        [void]$items.Add([pscustomobject]@{ Kind = 'Credential'; Path = 'Typeless.deviceIdentifier' })
    }

    if (Get-ItemProperty -Path $RunKey -Name 'Typeless.exe' -ErrorAction SilentlyContinue) {
        [void]$items.Add([pscustomobject]@{ Kind = 'Registry'; Path = "$RunKey\Typeless.exe (autostart)" })
    }
    if (Test-Path -LiteralPath $UrlProtocol) {
        [void]$items.Add([pscustomobject]@{ Kind = 'Registry'; Path = $UrlProtocol })
    }
    if (Test-Path -LiteralPath $MicRoot) {
        Get-ChildItem -LiteralPath $MicRoot -ErrorAction SilentlyContinue |
            Where-Object { $_.PSChildName -like '*Typeless*' } |
            ForEach-Object { [void]$items.Add([pscustomobject]@{ Kind = 'Registry'; Path = $_.PSPath }) }
    }
    if (Test-Path -LiteralPath $UninstallRoot) {
        Get-ChildItem -LiteralPath $UninstallRoot -ErrorAction SilentlyContinue | ForEach-Object {
            $props = Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue
            if ($props.DisplayName -like 'Typeless*') {
                [void]$items.Add([pscustomobject]@{ Kind = 'Registry'; Path = $_.PSPath })
            }
        }
    }
    if (Test-Path -LiteralPath $TileRoot) {
        Get-ChildItem -LiteralPath $TileRoot -ErrorAction SilentlyContinue |
            Where-Object { $_.PSChildName -like '*typeless*' } |
            ForEach-Object { [void]$items.Add([pscustomobject]@{ Kind = 'Registry'; Path = $_.PSPath }) }
    }
    if (Test-Path -LiteralPath $CloudRoot) {
        Get-ChildItem -LiteralPath $CloudRoot -Recurse -ErrorAction SilentlyContinue |
            Where-Object { $_.PSChildName -like '*typeless*' } |
            ForEach-Object { [void]$items.Add([pscustomobject]@{ Kind = 'Registry'; Path = $_.PSPath }) }
    }

    return $items
}

function Find-UserContentDir {
    foreach ($d in $DataDirs) {
        if ((Test-Path -LiteralPath (Join-Path $d 'Recordings')) -or
            (Test-Path -LiteralPath (Join-Path $d 'typeless.db'))) {
            return $d
        }
    }
    return $null
}

function Backup-UserContent {
    $src = Find-UserContentDir
    if (-not $src) {
        Write-Warn 'No recordings or history database found; nothing to back up.'
        return
    }
    $dest = $BackupPath
    if (-not $dest) {
        $dest = Join-Path $UserProfile ('typeless-backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    }
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    foreach ($name in @('Recordings', 'typeless.db')) {
        $p = Join-Path $src $name
        if (Test-Path -LiteralPath $p) {
            Copy-Item -LiteralPath $p -Destination $dest -Recurse -Force
            Write-Ok "Backed up $name -> $dest"
        }
    }
    Write-Warn 'Note: user-data.json (login credentials) was NOT backed up.'
}

function Stop-Typeless {
    $procs = @(Get-Process -Name 'Typeless' -ErrorAction SilentlyContinue)
    if ($procs.Count -gt 0) {
        Write-Step "Stopping $($procs.Count) Typeless process(es)..."
        $procs | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 500
        Write-Ok 'Typeless processes stopped.'
    } else {
        Write-Ok 'Typeless is not running.'
    }
}

function Uninstall-Typeless {
    $uninstaller = $null
    foreach ($d in $ProgramDirs) {
        $candidate = Join-Path $d 'Uninstall Typeless.exe'
        if (Test-Path -LiteralPath $candidate) { $uninstaller = $candidate; break }
    }
    if (-not $uninstaller -and (Test-Path -LiteralPath $UninstallRoot)) {
        Get-ChildItem -LiteralPath $UninstallRoot -ErrorAction SilentlyContinue | ForEach-Object {
            $props = Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue
            if ($props.DisplayName -like 'Typeless*' -and $props.UninstallString) {
                if ($props.UninstallString -match '^"([^"]+)"') {
                    $uninstaller = $Matches[1]
                } else {
                    $uninstaller = ($props.UninstallString -split '\s+')[0]
                }
            }
        }
    }
    if ($uninstaller -and (Test-Path -LiteralPath $uninstaller)) {
        Write-Step "Running uninstaller: $uninstaller"
        Start-Process -FilePath $uninstaller -ArgumentList '/currentuser', '/S' -Wait
        Write-Ok 'Uninstaller finished.'
    } else {
        Write-Warn 'Official uninstaller not found; removing files directly.'
    }
}

function Remove-Residuals {
    $dirs = @($DataDirs + $UpdaterDirs)
    if (-not $KeepApp) { $dirs += $ProgramDirs }
    foreach ($d in $dirs) {
        if (Test-Path -LiteralPath $d) {
            Remove-Item -LiteralPath $d -Recurse -Force -ErrorAction SilentlyContinue
            if (Test-Path -LiteralPath $d) { Write-Warn "Could not remove: $d" }
            else { Write-Ok "Removed: $d" }
        }
    }
    foreach ($s in $Shortcuts) {
        if (Test-Path -LiteralPath $s) {
            Remove-Item -LiteralPath $s -Force -ErrorAction SilentlyContinue
            Write-Ok "Removed shortcut: $s"
        }
    }

    $cred = cmdkey.exe /list 2>$null | Select-String -Pattern 'Typeless'
    if ($cred) {
        cmdkey.exe /delete:Typeless.deviceIdentifier | Out-Null
        Write-Ok 'Removed Typeless credential from Windows Credential Manager.'
    }

    Remove-ItemProperty -Path $RunKey -Name 'Typeless.exe' -ErrorAction SilentlyContinue

    if (Test-Path -LiteralPath $UrlProtocol) {
        Remove-Item -LiteralPath $UrlProtocol -Recurse -Force -ErrorAction SilentlyContinue
        Write-Ok 'Removed typeless:// URL protocol registration.'
    }

    if (Test-Path -LiteralPath $MicRoot) {
        Get-ChildItem -LiteralPath $MicRoot -ErrorAction SilentlyContinue |
            Where-Object { $_.PSChildName -like '*Typeless*' } |
            ForEach-Object { Remove-Item -LiteralPath $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue }
    }

    if (Test-Path -LiteralPath $UninstallRoot) {
        Get-ChildItem -LiteralPath $UninstallRoot -ErrorAction SilentlyContinue | ForEach-Object {
            $props = Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue
            if ($props.DisplayName -like 'Typeless*') {
                Remove-Item -LiteralPath $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
    }

    if (Test-Path -LiteralPath $TileRoot) {
        Get-ChildItem -LiteralPath $TileRoot -ErrorAction SilentlyContinue |
            Where-Object { $_.PSChildName -like '*typeless*' } |
            ForEach-Object { Remove-Item -LiteralPath $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue }
    }

    if (Test-Path -LiteralPath $CloudRoot) {
        Get-ChildItem -LiteralPath $CloudRoot -Recurse -ErrorAction SilentlyContinue |
            Where-Object { $_.PSChildName -like '*typeless*' } |
            Sort-Object { $_.PSPath.Length } -Descending |
            ForEach-Object { Remove-Item -LiteralPath $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
Write-Host ''
Write-Host 'Typeless Cleaner (Windows)' -ForegroundColor White
Write-Host '===========================' -ForegroundColor White

$inventory = @(Get-Inventory)
$running   = @(Get-Process -Name 'Typeless' -ErrorAction SilentlyContinue)

if ($inventory.Count -eq 0 -and $running.Count -eq 0) {
    Write-Ok 'Nothing found. This machine is already clean.'
    exit 0
}

Write-Step "Found $($inventory.Count) item(s):"
$inventory | Format-Table -AutoSize Kind, Path | Out-Host
if ($running.Count -gt 0) {
    Write-Warn "Typeless is running ($($running.Count) process(es))."
}

if (-not $Apply) {
    Write-Host ''
    Write-Warn 'Dry run only. Nothing was changed.'
    Write-Host 'Re-run with -Apply to perform the cleanup:' -ForegroundColor Yellow
    Write-Host '  .\clean-typeless.ps1 -Apply' -ForegroundColor Yellow
    Write-Host 'Add -Backup to keep recordings and history first.' -ForegroundColor Yellow
    exit 0
}

if ($Backup) { Backup-UserContent }

Stop-Typeless
if (-not $KeepApp) { Uninstall-Typeless }
Remove-Residuals

$remaining    = @(Get-Inventory)
$stillRunning = @(Get-Process -Name 'Typeless' -ErrorAction SilentlyContinue)

if ($KeepApp) {
    # A kept program directory is expected, not a leftover.
    $kept = @($remaining | Where-Object { $_.Kind -eq 'Program' })
    $remaining = @($remaining | Where-Object { $_.Kind -ne 'Program' })
    foreach ($k in $kept) { Write-Ok "Kept (requested): $($k.Path)" }
}

Write-Host ''
if ($remaining.Count -eq 0 -and $stillRunning.Count -eq 0) {
    Write-Ok 'Cleanup complete. No Typeless leftovers found.'
    exit 0
}

Write-Warn "Cleanup finished with $($remaining.Count) item(s) remaining:"
$remaining | Format-Table -AutoSize Kind, Path | Out-Host
exit 1
