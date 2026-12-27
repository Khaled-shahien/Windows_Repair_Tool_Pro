<#
    WinRTP System - Windows Repair Tool Pro
    Created By Eng / Khaled Shahien

    The tools that change Windows. WindowsRepairToolPro.bat calls this file with
    the name of the tool:  WinRTP-System.ps1 -Action clean

    Every tool follows the same rules:
      - it says what it will do, and asks before it changes something
      - it writes down the earlier setting where that is possible (see WinRTP-Core.ps1)
      - it checks the result and never says OK when something failed

    Exit code: 0 done, 1 failed, 2 cancelled, 3 done and a restart is needed,
               4 only partly done, 5 nothing was changed
#>
param([string]$Action = '')

# Only modules of Windows itself, see WinRTP-Core.ps1. No command may run before this line.
$env:PSModulePath = $PSHOME + '\Modules'
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSCommandPath) 'WinRTP-Core.ps1')

# ------------------------------------------------------------------
# Console
# ------------------------------------------------------------------
function Write-WrtpLine([string]$text = '', [string]$color = 'Gray') { Write-Host $text -ForegroundColor $color }
function Show-WrtpTitle([string]$text) {
    Write-WrtpLine ('=' * 60) 'Cyan'
    Write-WrtpLine ('   ' + $text) 'Yellow'
    Write-WrtpLine ('=' * 60) 'Cyan'
    Write-WrtpLine
}
function Show-WrtpOk([string]$text)   { Write-WrtpLine ('[OK] ' + $text) 'Green' }
function Show-WrtpBad([string]$text)  { Write-WrtpLine ('[X] ' + $text) 'Red' }
function Show-WrtpWarn([string]$text) { Write-WrtpLine ('[!] ' + $text) 'Yellow' }
function Show-WrtpStep([string]$text) { Write-WrtpLine ('> ' + $text) 'White' }
function Show-WrtpInfo([string]$text) { Write-WrtpLine ('    ' + $text) 'Gray' }
function Read-WrtpLine([string]$prompt) { return ([string](Read-Host $prompt)).Trim() }

# The window has already asked. Its answer counts once, for the first question of the tool.
$script:WrtpAsked = ($env:WINRTP_CONFIRMED -eq '1')
function Confirm-Wrtp([string]$question, [switch]$Always) {
    if ($script:WrtpAsked -and -not $Always) { $script:WrtpAsked = $false; return $true }
    return ((Read-WrtpLine ($question + ' (Y = yes, Enter = no)')) -match '^(y|yes)$')
}
function Read-WrtpChoice([string]$prompt, [string[]]$allowed) {
    while ($true) {
        $c = Read-WrtpLine ($prompt + ' (0 = cancel)')
        if ($c -eq '' -or $c -eq '0') { return '' }
        if ($allowed -contains $c) { return $c }
        Show-WrtpWarn ('Please type one of these: ' + ($allowed -join ', '))
    }
}
function Format-WrtpSize([double]$bytes) {
    $c = [Globalization.CultureInfo]::InvariantCulture
    if ($bytes -ge 1GB) { return ($bytes / 1GB).ToString('0.00', $c) + ' GB' }
    if ($bytes -ge 1MB) { return ($bytes / 1MB).ToString('0.0', $c) + ' MB' }
    if ($bytes -ge 1KB) { return ($bytes / 1KB).ToString('0', $c) + ' KB' }
    return ([string][long]$bytes + ' bytes')
}

$WrtpDone = 0; $WrtpFailed = 1; $WrtpCancelled = 2; $WrtpRestart = 3; $WrtpPartly = 4; $WrtpSeen = 5
function Stop-WrtpTool { Show-WrtpInfo 'Cancelled. Nothing was changed.'; return $WrtpCancelled }
function Get-WrtpOutcome([int]$good, [int]$bad) {
    if ($bad -eq 0) { return $WrtpDone }
    if ($good -eq 0) { return $WrtpFailed }
    return $WrtpPartly
}
function New-WrtpEntry([string]$tool, [string]$title, $items) {
    return [pscustomobject]@{ Id = (New-WrtpId); Tool = $tool; Title = $title; Time = (Get-Date).ToString('s'); Items = @($items) }
}

# ------------------------------------------------------------------
# Drives
# ------------------------------------------------------------------
function Get-WrtpSystemLetter { return ([Environment]::SystemDirectory).Substring(0, 1).ToUpperInvariant() }
function Get-WrtpDrives {
    $sys = Get-WrtpSystemLetter
    return @(Get-CimInstance Win32_LogicalDisk -ErrorAction Stop | Where-Object { $_.DriveType -in 2, 3 -and $_.Size } | ForEach-Object {
        [pscustomobject]@{
            Letter = ([string]$_.DeviceID).Substring(0, 1).ToUpperInvariant(); Name = [string]$_.VolumeName; System = (([string]$_.DeviceID).Substring(0, 1) -eq $sys)
            FileSystem = [string]$_.FileSystem; Size = [double]$_.Size; Free = [double]$_.FreeSpace; Removable = ($_.DriveType -eq 2)
        }
    } | Sort-Object Letter)
}
# Lets the person pick one of the drives of this PC. Returns $null when nothing was picked.
function Select-WrtpDrive([string]$prompt, [scriptblock]$filter = { $true }) {
    $drives = @(Get-WrtpDrives | Where-Object $filter)
    if ($drives.Count -eq 0) { Show-WrtpWarn 'No suitable drive was found.'; return $null }
    foreach ($d in $drives) {
        $note = ''
        if ($d.System) { $note = '  (Windows is on this drive)' } elseif ($d.Removable) { $note = '  (removable)' }
        Show-WrtpInfo ('{0}:  {1,-18} {2,-6} {3} free of {4}{5}' -f $d.Letter, $d.Name, $d.FileSystem, (Format-WrtpSize $d.Free), (Format-WrtpSize $d.Size), $note)
    }
    Write-WrtpLine
    while ($true) {
        $c = (Read-WrtpLine ($prompt + ' (0 = cancel)')).TrimEnd('\').TrimEnd(':').ToUpperInvariant()
        if ($c -eq '' -or $c -eq '0') { return $null }
        $hit = $drives | Where-Object { $_.Letter -eq $c } | Select-Object -First 1
        if ($hit) { return $hit }
        Show-WrtpWarn ('Type one of the letters in the list: ' + (($drives | ForEach-Object { $_.Letter }) -join ', '))
    }
}

# ------------------------------------------------------------------
# Services
# ------------------------------------------------------------------
# Restarts a service together with the services that were running on top of it
function Restart-WrtpService([string]$name) {
    $s = Get-Service -Name $name -ErrorAction SilentlyContinue
    if (-not $s) { return 'missing' }
    $on = @($s.DependentServices | Where-Object { $_.Status -eq 'Running' } | ForEach-Object { $_.Name })
    try { Restart-Service -Name $name -Force -ErrorAction Stop -WarningAction SilentlyContinue } catch { return 'failed' }
    foreach ($d in $on) { Start-Service -Name $d -ErrorAction SilentlyContinue }
    if (Test-WrtpServiceRunning $name) { return 'ok' }
    return 'failed'
}
function Restart-WrtpServiceList([string[]]$names) {
    $good = 0; $bad = 0
    foreach ($n in $names) {
        switch (Restart-WrtpService $n) {
            'ok'      { $good++; Show-WrtpOk ($n + ' was restarted.') }
            'missing' { Show-WrtpInfo ($n + ' does not exist on this PC.') }
            default   { $bad++; Show-WrtpBad ($n + ' could not be restarted.') }
        }
    }
    return (Get-WrtpOutcome $good $bad)
}
# Windows starts Explorer again by itself, without administrator rights. It is only started from here if that fails.
function Restart-WrtpExplorer([scriptblock]$between = { }) {
    $session = [Diagnostics.Process]::GetCurrentProcess().SessionId
    Get-Process -Name explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session } | Stop-Process -Force -ErrorAction SilentlyContinue
    & $between | Out-Null
    for ($i = 0; $i -lt 12; $i++) {
        if (Get-Process -Name explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session }) { return $true }
        Start-Sleep -Milliseconds 500
    }
    Start-Process -FilePath (Join-Path ([Environment]::GetFolderPath('Windows')) 'explorer.exe')
    Start-Sleep -Seconds 2
    return [bool](Get-Process -Name explorer -ErrorAction SilentlyContinue)
}

# ------------------------------------------------------------------
# Restore point
#   Windows makes at most one restore point in 24 hours and only warns about it.
#   The limit is lifted for this one call and put back afterwards.
# ------------------------------------------------------------------
$WrtpRestoreKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
function Get-WrtpLastRestorePoint {
    $p = @(Get-ComputerRestorePoint -ErrorAction SilentlyContinue) | Sort-Object SequenceNumber | Select-Object -Last 1
    if ($p) { return [int]$p.SequenceNumber }
    return 0
}
function New-WrtpRestorePoint([string]$name = 'WinRTP') {
    $before = Get-WrtpLastRestorePoint
    $limit = Get-WrtpReg $WrtpRestoreKey 'SystemRestorePointCreationFrequency'
    try {
        Enable-ComputerRestore -Drive ((Get-WrtpSystemLetter) + ':\') -ErrorAction Stop
        Set-WrtpReg $WrtpRestoreKey 'SystemRestorePointCreationFrequency' 'DWord' '0'
        Checkpoint-Computer -Description $name -RestorePointType MODIFY_SETTINGS -ErrorAction Stop -WarningAction SilentlyContinue
    } catch { return $_.Exception.Message }
    finally {
        if ($limit.HasValue) { Set-WrtpReg $WrtpRestoreKey 'SystemRestorePointCreationFrequency' $limit.Kind $limit.Text }
        else { Remove-WrtpReg $WrtpRestoreKey 'SystemRestorePointCreationFrequency' }
    }
    if ((Get-WrtpLastRestorePoint) -gt $before) { return '' }
    return 'Windows did not report a new restore point.'
}
function Invoke-WrtpCreateRestorePoint {
    Show-WrtpTitle 'System restore point'
    Show-WrtpStep 'Creating a restore point. This can take a minute...'
    $err = New-WrtpRestorePoint 'WinRTP'
    if ($err -eq '') {
        Show-WrtpOk 'The restore point was created and checked.'
        Show-WrtpInfo 'To go back to it: Start menu > Create a restore point > System Restore.'
        return $WrtpDone
    }
    Show-WrtpBad 'No restore point was created.'
    Show-WrtpInfo $err
    Show-WrtpInfo 'Check that System Protection is on for the Windows drive and that there is free space.'
    return $WrtpFailed
}

# ------------------------------------------------------------------
# System files: DISM and SFC
# ------------------------------------------------------------------
function Get-WrtpImageHealth {
    try { return [string](Repair-WindowsImage -Online -CheckHealth -ErrorAction Stop -WarningAction SilentlyContinue).ImageHealthState } catch { return '' }
}
function Invoke-WrtpDism([string[]]$arguments) { return (Invoke-WrtpNative 'dism.exe' (@('/Online', '/Cleanup-Image') + $arguments) -Show).Code }
# Returns healthy, repaired, damaged or unknown
function Repair-WrtpImage {
    Show-WrtpStep 'Scanning the Windows image. This can take several minutes...'
    if ((Invoke-WrtpDism @('/ScanHealth')) -ne 0) { return 'unknown' }
    switch (Get-WrtpImageHealth) {
        'Healthy'       { return 'healthy' }
        'NonRepairable' { return 'damaged' }
        'Repairable' {
            Show-WrtpWarn 'Damage was found. Repairing it with files from Windows Update...'
            $code = Invoke-WrtpDism @('/RestoreHealth')
            if ($code -in 0, 3010 -and (Get-WrtpImageHealth) -eq 'Healthy') { return 'repaired' }
            return 'damaged'
        }
    }
    return 'unknown'
}
function Show-WrtpImageResult([string]$state) {
    switch ($state) {
        'healthy'  { Show-WrtpOk 'The Windows image is healthy. No repair was needed.'; return $WrtpDone }
        'repaired' { Show-WrtpOk 'The Windows image was repaired and checked again.'; return $WrtpDone }
        'damaged'  {
            Show-WrtpBad 'The Windows image is damaged and could not be repaired.'
            Show-WrtpInfo 'Check the internet connection and try again. If it stays like this, Windows needs a repair install.'
            Show-WrtpInfo 'Details: C:\Windows\Logs\DISM\dism.log'
            return $WrtpFailed
        }
    }
    Show-WrtpBad 'DISM could not finish the scan. Details: C:\Windows\Logs\DISM\dism.log'
    return $WrtpFailed
}
# SFC prints its answer in the language of Windows, but its log is always in English
function Get-WrtpSfcResult([string[]]$lines) {
    $sr = @($lines | Where-Object { $_ -match '\[SR\]' })
    if (-not ($sr -match 'Verify complete|Verifying')) { return 'unknown' }
    if ($sr -match 'Cannot repair member file') { return 'damaged' }
    if ($sr -match 'Repairing corrupted file|Repaired file|Repairing [1-9]\d* components') { return 'repaired' }
    return 'healthy'
}
function Read-WrtpSfcLog([datetime]$since) {
    $log = Join-Path ([Environment]::GetFolderPath('Windows')) 'Logs\CBS\CBS.log'
    if (-not (Test-Path -LiteralPath $log)) { return @() }
    $from = $since.ToString('yyyy-MM-dd HH:mm:ss', [Globalization.CultureInfo]::InvariantCulture)
    $fs = [IO.File]::Open($log, 'Open', 'Read', 'ReadWrite,Delete')
    $r = New-Object IO.StreamReader $fs
    $out = New-Object System.Collections.Generic.List[string]
    try {
        while ($null -ne ($l = $r.ReadLine())) {
            if ($l.Length -gt 19 -and $l.Contains('[SR]') -and [string]::CompareOrdinal($l.Substring(0, 19), $from) -ge 0) { $out.Add($l) }
        }
    } finally { $r.Dispose() }
    return $out.ToArray()
}
function Repair-WrtpFiles {
    Show-WrtpStep 'Checking the protected Windows files. This can take several minutes...'
    $start = (Get-Date).AddSeconds(-1)
    $r = Invoke-WrtpNative 'sfc.exe' @('/scannow') -Show
    if ($r.Code -lt 0) { return 'unknown' }
    return (Get-WrtpSfcResult (Read-WrtpSfcLog $start))
}
function Show-WrtpFilesResult([string]$state) {
    switch ($state) {
        'healthy'  { Show-WrtpOk 'No damaged Windows files were found.'; return $WrtpDone }
        'repaired' { Show-WrtpOk 'Damaged Windows files were found and repaired. Restart the PC.'; return $WrtpRestart }
        'damaged'  {
            Show-WrtpBad 'Some damaged files could not be repaired.'
            Show-WrtpInfo 'Run "DISM Health Check & Repair" first, restart, then run this tool again.'
            return $WrtpFailed
        }
    }
    Show-WrtpWarn 'SFC ended without a clear result. Read its message above.'
    return $WrtpPartly
}
function Invoke-WrtpDismTool { Show-WrtpTitle 'Windows image check and repair (DISM)'; return (Show-WrtpImageResult (Repair-WrtpImage)) }
function Invoke-WrtpSfcTool { Show-WrtpTitle 'Windows files check and repair (SFC)'; return (Show-WrtpFilesResult (Repair-WrtpFiles)) }
function Invoke-WrtpQuickOptimize {
    Show-WrtpTitle 'Smart quick repair and cleanup'
    $codes = @()
    Show-WrtpStep '[1/3] Windows image'
    $codes += (Show-WrtpImageResult (Repair-WrtpImage)); Write-WrtpLine
    Show-WrtpStep '[2/3] Windows files'
    $codes += (Show-WrtpFilesResult (Repair-WrtpFiles)); Write-WrtpLine
    Show-WrtpStep '[3/3] Temporary files'
    $c = Invoke-WrtpCleanSet 'junk'
    # Saying no to the cleaning is a choice, not a problem
    if ($c -ne $WrtpCancelled) { $codes += $c }
    $good = @($codes | Where-Object { $_ -in $WrtpDone, $WrtpRestart, $WrtpSeen }).Count
    $res = Get-WrtpOutcome $good ($codes.Count - $good)
    if ($res -eq $WrtpDone -and $codes -contains $WrtpRestart) { return $WrtpRestart }
    return $res
}

# ------------------------------------------------------------------
# Cleaning: look first, then ask, then remove
# ------------------------------------------------------------------
function Invoke-WrtpCleanSet([string]$set) {
    Show-WrtpStep 'Looking for files that can go. Nothing is removed yet...'
    $total = [long]0; $found = @()
    foreach ($p in (Get-WrtpCleanPlaces $set)) {
        $f = Get-WrtpOldFiles $p.Path $p.MinDays $p.Filter
        if ($f.Files.Count -eq 0) { continue }
        $found += $f; $total += $f.Bytes
        Show-WrtpInfo ('{0,-36} {1,12}   {2} files' -f $p.Title, (Format-WrtpSize $f.Bytes), $f.Files.Count)
    }
    if ($found.Count -eq 0) { Show-WrtpOk 'There is nothing to clean.'; return $WrtpSeen }
    Write-WrtpLine
    Show-WrtpInfo ('Total: ' + (Format-WrtpSize $total))
    Show-WrtpInfo 'Your documents, downloads, the Recycle Bin and Windows.old are not touched.'
    if (-not (Confirm-Wrtp 'Remove these files?' -Always)) { return (Stop-WrtpTool) }
    $bytes = [long]0; $files = 0; $skipped = 0
    foreach ($f in $found) { $r = Remove-WrtpOldFiles $f; $bytes += $r.Bytes; $files += $r.Files; $skipped += $r.Skipped }
    if ($files -eq 0) { Show-WrtpBad 'No file could be removed. All of them are in use.'; return $WrtpFailed }
    Show-WrtpOk ((Format-WrtpSize $bytes) + ' freed, ' + $files + ' files removed.')
    if ($skipped -gt 0) { Show-WrtpInfo ([string]$skipped + ' files are in use and were left. That is normal.') }
    return $WrtpDone
}
function Invoke-WrtpClean { Show-WrtpTitle 'Clean temporary and junk files'; return (Invoke-WrtpCleanSet 'junk') }
function Invoke-WrtpCleanDumps { Show-WrtpTitle 'Clean crash dump files'; Show-WrtpInfo 'Dump files explain blue screens. Keep them if you are still looking for the cause.'; return (Invoke-WrtpCleanSet 'dumps') }
function Invoke-WrtpCleanGpu { Show-WrtpTitle 'Clear the graphics cache'; Show-WrtpInfo 'Games may load slower the first time after this.'; return (Invoke-WrtpCleanSet 'gpu') }
function Invoke-WrtpCleanGames { Show-WrtpTitle 'Clean the cache of game launchers'; Show-WrtpInfo 'Close Steam, Epic, EA and Discord first. Games and saves are not touched.'; return (Invoke-WrtpCleanSet 'games') }

function Invoke-WrtpCompCleanup {
    Show-WrtpTitle 'Clean the component store (WinSxS)'
    Show-WrtpInfo 'Removes older versions of Windows components. Installed updates can still be removed later.'
    if (-not (Confirm-Wrtp 'Start?')) { return (Stop-WrtpTool) }
    $code = Invoke-WrtpDism @('/StartComponentCleanup')
    if ($code -eq 0) { Show-WrtpOk 'The component store was cleaned.'; return $WrtpDone }
    if ($code -eq 3010) { Show-WrtpOk 'Done. Restart the PC to finish.'; return $WrtpRestart }
    Show-WrtpBad ('DISM stopped with code ' + $code + '. Details: C:\Windows\Logs\DISM\dism.log'); return $WrtpFailed
}
# Uses the cleaner of Windows itself, which knows how to remove this folder completely
function Invoke-WrtpRemoveWindowsOld {
    Show-WrtpTitle 'Remove the previous Windows (Windows.old)'
    $dir = (Get-WrtpSystemLetter) + ':\Windows.old'
    if (-not (Test-Path -LiteralPath $dir)) { Show-WrtpOk 'There is no Windows.old folder on this PC.'; return $WrtpSeen }
    $users = Join-Path $dir 'Users'
    if (Test-Path -LiteralPath $users) {
        $names = @(Get-ChildItem -LiteralPath $users -Directory -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin 'Public', 'Default', 'Default User', 'All Users' } | ForEach-Object { $_.Name })
        if ($names.Count -gt 0) { Show-WrtpWarn ('It holds the old files of: ' + ($names -join ', ')) }
    }
    Show-WrtpWarn 'After this you cannot go back to the previous Windows, and files that are only in Windows.old are lost.'
    if ((Read-WrtpLine 'Type DELETE to remove it, or press Enter to cancel') -cne 'DELETE') { return (Stop-WrtpTool) }
    $key = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches\Previous Installations'
    if (-not (Test-WrtpKey $key)) { Show-WrtpBad 'Windows has no cleaner for this folder. Use Settings > System > Storage.'; return $WrtpFailed }
    Set-WrtpReg $key 'StateFlags0761' 'DWord' '2'
    try {
        Show-WrtpStep 'Windows is removing the folder. This can take several minutes...'
        [void](Invoke-WrtpNative 'cleanmgr.exe' @('/sagerun:761') -Show)
    } finally { Remove-WrtpReg $key 'StateFlags0761' }
    if (Test-Path -LiteralPath $dir) { Show-WrtpWarn 'Part of the folder is still there. Restart the PC and try again.'; return $WrtpPartly }
    Show-WrtpOk 'Windows.old was removed.'; return $WrtpDone
}
function Invoke-WrtpClearEvents {
    Show-WrtpTitle 'Clear the Windows event logs'
    Show-WrtpInfo 'A copy of the System and Application logs is kept. The Security log is not cleared.'
    if (-not (Confirm-Wrtp 'Clear the logs?')) { return (Stop-WrtpTool) }
    $dir = Join-Path (Get-WrtpPrivateFolder 'Backups') ('events-' + (Get-WrtpStamp))
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $good = 0; $bad = 0
    foreach ($n in @((Invoke-WrtpNative 'wevtutil.exe' @('el')).Output -split "`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -ne 'Security' })) {
        $a = @('cl', $n)
        if ($n -in 'System', 'Application') { $a += ('/bu:' + (Join-Path $dir ($n + '.evtx'))) }
        if ((Invoke-WrtpNative 'wevtutil.exe' $a).Code -eq 0) { $good++ } else { $bad++ }
    }
    if ($good -eq 0) { Show-WrtpBad 'The logs could not be cleared.'; return $WrtpFailed }
    Show-WrtpOk ([string]$good + ' logs were cleared.')
    if ($bad -gt 0) { Show-WrtpInfo ([string]$bad + ' logs are protected by Windows and were left. That is normal.') }
    Show-WrtpInfo ('Copy: ' + $dir)
    return $WrtpDone
}
function Invoke-WrtpClearDelivery {
    Show-WrtpTitle 'Clear the Delivery Optimization cache'
    Show-WrtpInfo 'These are copies of updates that Windows keeps to share with other PCs.'
    if (-not (Confirm-Wrtp 'Remove them?')) { return (Stop-WrtpTool) }
    try { Delete-DeliveryOptimizationCache -Force -ErrorAction Stop } catch { Show-WrtpBad ('Windows could not clear the cache: ' + $_.Exception.Message); return $WrtpFailed }
    Show-WrtpOk 'The cache was cleared.'; return $WrtpDone
}

# ------------------------------------------------------------------
# Memory (Microsoft Sysinternals RAMMap)
#   Runs with administrator rights, and hourly as SYSTEM, so it is kept in Program
#   Files and only used when it carries a valid Microsoft signature.
# ------------------------------------------------------------------
$WrtpRamTask = 'WinRTP_AutoRAM'
function Test-WrtpMicrosoftFile([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return $false }
    $s = Get-AuthenticodeSignature -LiteralPath $path
    return ($s.Status -eq 'Valid' -and $null -ne $s.SignerCertificate -and $s.SignerCertificate.Subject -match '(^|, )O=Microsoft Corporation(,|$)')
}
function Get-WrtpRamMap {
    $exe = Join-Path (Get-WrtpFolder 'Tools') 'RAMMap64.exe'
    if (Test-WrtpMicrosoftFile $exe) { return $exe }
    $new = $exe + '.new'
    Show-WrtpStep 'Downloading RAMMap from Microsoft...'
    try { Get-WrtpDownload 'https://live.sysinternals.com/RAMMap64.exe' $new }
    catch { Show-WrtpBad ('The download failed: ' + $_.Exception.Message); Remove-Item -LiteralPath $new -Force -ErrorAction SilentlyContinue; return '' }
    if (-not (Test-WrtpMicrosoftFile $new)) {
        Remove-Item -LiteralPath $new -Force -ErrorAction SilentlyContinue
        Show-WrtpBad 'The downloaded file is not signed by Microsoft, so it was deleted.'; return ''
    }
    Move-Item -LiteralPath $new -Destination $exe -Force
    return $exe
}
function Set-WrtpRamTask([string]$exe) {
    $actions = @('-Ew', '-Et') | ForEach-Object { New-ScheduledTaskAction -Execute $exe -Argument ('-accepteula ' + $_) }
    $trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(5) -RepetitionInterval (New-TimeSpan -Hours 1)
    $who = New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount -RunLevel Highest
    Register-ScheduledTask -TaskName $WrtpRamTask -Action $actions -Trigger $trigger -Principal $who -Force -ErrorAction Stop | Out-Null
}
# Up to version 2.2 the hourly task ran a script from C:\WinRTP, a folder that every user can change.
# Returns '' (nothing to do), moved or removed.
function Repair-WrtpOldRamTask {
    $task = Get-ScheduledTask -TaskName $WrtpRamTask -ErrorAction SilentlyContinue
    if (-not $task) { return '' }
    $old = @($task.Actions | Where-Object { ([string]$_.Execute).Trim('"') -like ($script:WrtpOldHome + '\*') })
    if ($old.Count -eq 0) { return '' }
    $from = Join-Path $script:WrtpOldHome 'rammap64.exe'
    $exe = Join-Path (Get-WrtpFolder 'Tools') 'RAMMap64.exe'
    # Copy first and check the copy, because the original could be changed after a check
    if (Test-Path -LiteralPath $from) { Copy-Item -LiteralPath $from -Destination $exe -Force -ErrorAction SilentlyContinue }
    if (Test-WrtpMicrosoftFile $exe) { Set-WrtpRamTask $exe; $state = 'moved' }
    else {
        Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue
        Unregister-ScheduledTask -TaskName $WrtpRamTask -Confirm:$false -ErrorAction Stop; $state = 'removed'
    }
    Remove-Item -LiteralPath (Join-Path $script:WrtpOldHome 'AutoRAMClean.bat') -Force -ErrorAction SilentlyContinue
    return $state
}
function Invoke-WrtpRam {
    Show-WrtpTitle 'Free memory with Microsoft RAMMap'
    Show-WrtpInfo 'Windows uses spare memory to open programs faster, so a high number is normal.'
    Show-WrtpInfo 'Use this when a heavy program or game runs out of memory.'
    Write-WrtpLine
    Show-WrtpInfo '[1] Empty the standby list (cached files)'
    Show-WrtpInfo '[2] Empty the working sets (programs give memory back, and may be slow for a moment)'
    Show-WrtpInfo '[3] Both'
    Show-WrtpInfo '[4] Do both every hour in the background'
    Show-WrtpInfo '[5] Stop the hourly cleanup'
    $c = Read-WrtpChoice 'Your choice' @('1', '2', '3', '4', '5')
    if (-not $c) { return (Stop-WrtpTool) }
    if ($c -eq '5') {
        if (-not (Get-ScheduledTask -TaskName $WrtpRamTask -ErrorAction SilentlyContinue)) { Show-WrtpOk 'The hourly cleanup is not on.'; return $WrtpSeen }
        Unregister-ScheduledTask -TaskName $WrtpRamTask -Confirm:$false -ErrorAction Stop
        Show-WrtpOk 'The hourly cleanup was stopped.'; return $WrtpDone
    }
    $exe = Get-WrtpRamMap
    if (-not $exe) { return $WrtpFailed }
    if ($c -eq '4') { Set-WrtpRamTask $exe; Show-WrtpOk 'Memory is now freed every hour. Choose [5] to stop it.'; return $WrtpDone }
    $steps = @(); if ($c -in '2', '3') { $steps += '-Ew' }; if ($c -in '1', '3') { $steps += '-Et' }
    $bad = 0
    foreach ($s in $steps) { if ((Invoke-WrtpNative $exe @('-accepteula', $s) -Show).Code -ne 0) { $bad++ } }
    if ($bad -gt 0) { Show-WrtpBad 'RAMMap reported a problem.'; return (Get-WrtpOutcome ($steps.Count - $bad) $bad) }
    Show-WrtpOk 'Memory was freed.'; return $WrtpDone
}

# ------------------------------------------------------------------
# Network
# ------------------------------------------------------------------
function Invoke-WrtpInternet {
    Show-WrtpTitle 'Fix the internet connection'
    Show-WrtpStep '[1] Clearing the DNS cache and asking the router for a new address...'
    $a = (Invoke-WrtpNative 'ipconfig.exe' @('/flushdns')).Code
    $b = (Invoke-WrtpNative 'ipconfig.exe' @('/renew')).Code
    if ($a -eq 0) { Show-WrtpOk 'The DNS cache was cleared.' } else { Show-WrtpBad 'The DNS cache could not be cleared.' }
    if ($b -eq 0) { Show-WrtpOk 'The address was renewed.' } else { Show-WrtpInfo 'No new address. That is normal with a manual address or without a connection.' }
    Write-WrtpLine
    Show-WrtpStep '[2] Deep reset, only if the internet still does not work'
    Show-WrtpInfo 'Resets Winsock and TCP/IP. Manual IP addresses are removed and a restart is needed.'
    Show-WrtpInfo 'Your addresses and DNS servers are saved first, so you can put them back from "Undo & activity".'
    Show-WrtpInfo 'Winsock itself cannot be put back: a VPN or security program may have to be installed again.'
    if (-not (Confirm-Wrtp 'Do the deep reset as well?' -Always)) { if ($a -eq 0) { return $WrtpDone }; return $WrtpFailed }
    $file = Join-Path (Get-WrtpPrivateFolder 'Backups') ('network-' + (Get-WrtpStamp) + '.txt')
    $dump = Invoke-WrtpNative 'netsh.exe' @('interface', 'dump')
    if ($dump.Code -ne 0 -or -not $dump.Output) { Show-WrtpBad 'The current settings could not be saved, so nothing was reset.'; return $WrtpFailed }
    [IO.File]::WriteAllText($file, ($dump.Output -replace "`n", "`r`n"), [Console]::OutputEncoding)
    # That text has no DNS servers. An undo goes from the last item to the first: the addresses, then the servers.
    $dns = @()
    try { $dns = @(Get-WrtpConnections | Where-Object { $_.Manual.Count -gt 0 } | ForEach-Object { [pscustomobject]@{ Type = 'dns'; Guid = $_.Guid; Alias = $_.Alias; Old = @($_.Manual); New = @() } }) } catch { Show-WrtpInfo 'The DNS servers could not be read.' }
    Save-WrtpChange (New-WrtpEntry 'internet' 'Deep network reset' ($dns + [pscustomobject]@{ Type = 'network'; Backup = $file }))
    $w = (Invoke-WrtpNative 'netsh.exe' @('winsock', 'reset')).Code
    # netsh answers 1 when one of its keys is protected although the reset worked, so the code is only shown
    $i = (Invoke-WrtpNative 'netsh.exe' @('int', 'ip', 'reset')).Code
    if ($w -ne 0) { Show-WrtpBad 'Winsock could not be reset.'; return $WrtpPartly }
    if ($i -ne 0) { Show-WrtpInfo 'Windows kept one protected TCP/IP setting. That is normal.' }
    Show-WrtpOk 'Done. Restart the PC to finish.'
    return $WrtpRestart
}
$WrtpDns = [ordered]@{
    '1' = @{ Name = 'Cloudflare'; V4 = @('1.1.1.1', '1.0.0.1'); V6 = @('2606:4700:4700::1111', '2606:4700:4700::1001'); About = 'fast and private' }
    '2' = @{ Name = 'Google'; V4 = @('8.8.8.8', '8.8.4.4'); V6 = @('2001:4860:4860::8888', '2001:4860:4860::8844'); About = 'reliable' }
    '3' = @{ Name = 'Quad9'; V4 = @('9.9.9.9', '149.112.112.112'); V6 = @('2620:fe::fe', '2620:fe::9'); About = 'blocks known harmful sites' }
    '4' = @{ Name = 'AdGuard'; V4 = @('94.140.14.14', '94.140.15.15'); V6 = @('2a10:50c0::ad1:ff', '2a10:50c0::ad2:ff'); About = 'blocks ads and trackers' }
}
# Connections that lead to the internet, and the DNS servers that were typed in by hand
function Get-WrtpConnections {
    return @(Get-NetIPConfiguration -ErrorAction Stop | Where-Object { $_.IPv4DefaultGateway -or $_.IPv6DefaultGateway } | ForEach-Object {
        $g = [string]$_.NetAdapter.InterfaceGuid
        [pscustomobject]@{ Index = [int]$_.InterfaceIndex; Guid = $g; Alias = [string]$_.InterfaceAlias; Manual = @(Get-WrtpManualDns $g); HasV6 = [bool]$_.IPv6DefaultGateway }
    })
}
function Invoke-WrtpDns {
    Show-WrtpTitle 'Change DNS'
    $net = @(Get-WrtpConnections)
    if ($net.Count -eq 0) { Show-WrtpBad 'No working connection was found. Connect to a network first.'; return $WrtpFailed }
    foreach ($n in $net) {
        $now = 'automatic'; if ($n.Manual.Count -gt 0) { $now = $n.Manual -join ', ' }
        Show-WrtpInfo ('{0}: {1}' -f $n.Alias, $now)
    }
    Write-WrtpLine
    foreach ($k in $WrtpDns.Keys) { Show-WrtpInfo ('[{0}] {1,-11} {2,-32} {3}' -f $k, $WrtpDns[$k].Name, ($WrtpDns[$k].V4 -join ', '), $WrtpDns[$k].About) }
    Show-WrtpInfo '[5] Automatic   (from your router)'
    $c = Read-WrtpChoice 'Your choice' @('1', '2', '3', '4', '5')
    if (-not $c) { return (Stop-WrtpTool) }
    $name = 'Automatic'; if ($c -ne '5') { $name = $WrtpDns[$c].Name }
    $items = @(foreach ($n in $net) {
        $list = @(); if ($c -ne '5') { $list = @($WrtpDns[$c].V4); if ($n.HasV6) { $list += $WrtpDns[$c].V6 } }
        [pscustomobject]@{ Type = 'dns'; Guid = $n.Guid; Alias = $n.Alias; Old = @($n.Manual); New = $list }
    })
    $entry = New-WrtpEntry 'change_dns' ('DNS: ' + $name) $items
    Save-WrtpChange $entry
    $done = @(); $bad = 0
    for ($i = 0; $i -lt $net.Count; $i++) {
        try { Set-WrtpManualDns $net[$i].Index $items[$i].New; $done += $items[$i]; Show-WrtpOk ($net[$i].Alias + ': ' + $name) }
        catch { $bad++; Show-WrtpBad ($net[$i].Alias + ': ' + $_.Exception.Message) }
    }
    if ($done.Count -eq 0) { Remove-WrtpChange $entry.Id; return $WrtpFailed }
    $entry.Items = $done; Save-WrtpChange $entry
    [void](Invoke-WrtpNative 'ipconfig.exe' @('/flushdns'))
    return (Get-WrtpOutcome $done.Count $bad)
}
# Reads the saved networks from the files that Windows exports, which are the same in every language
function Get-WrtpWifiKeys {
    $dir = Join-Path (Get-WrtpPrivateFolder 'Private') ([guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    try {
        [void](Invoke-WrtpNative 'netsh.exe' @('wlan', 'export', 'profile', 'key=clear', ('folder=' + $dir)))
        return @(Get-ChildItem -LiteralPath $dir -Filter '*.xml' | ForEach-Object {
            $x = New-Object Xml.XmlDocument
            $x.Load($_.FullName)
            $key = ''
            $n = $x.GetElementsByTagName('keyMaterial')
            if ($n.Count -gt 0) { $key = $n[0].InnerText }
            [pscustomobject]@{ Name = $x.DocumentElement['name'].InnerText; Key = $key }
        } | Sort-Object Name)
    } finally { Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue }
}
function Invoke-WrtpWifi {
    Show-WrtpTitle 'Saved Wi-Fi networks and passwords'
    $all = @(Get-WrtpWifiKeys)
    if ($all.Count -eq 0) { Show-WrtpInfo 'No saved Wi-Fi network was found.'; return $WrtpSeen }
    foreach ($w in $all) {
        $k = $w.Key; if (-not $k) { $k = '(no saved password)' }
        Show-WrtpInfo ('{0,-32} {1}' -f $w.Name, $k)
    }
    return $WrtpSeen
}
# The programs that WinRTP blocked. Versions up to 2.2 used the same rule names, so rules of two programs can share a name.
function Get-WrtpBlockRules {
    return @(Get-NetFirewallRule -DisplayName 'WinRTP_Block_*' -ErrorAction SilentlyContinue | ForEach-Object {
        [pscustomobject]@{ Rule = [string]$_.Name; Program = [string](Get-NetFirewallApplicationFilter -AssociatedNetFirewallRule $_ -ErrorAction SilentlyContinue).Program }
    } | Group-Object Program | ForEach-Object { [pscustomobject]@{ Program = $_.Name; Rules = @($_.Group | ForEach-Object { $_.Rule }) } })
}
function Select-WrtpProgram([string]$title) {
    Add-Type -AssemblyName System.Windows.Forms
    $d = New-Object Windows.Forms.OpenFileDialog
    $d.Filter = 'Programs (*.exe)|*.exe'; $d.Title = $title
    if ($d.ShowDialog() -eq [Windows.Forms.DialogResult]::OK) { return $d.FileName }
    return ''
}
function Invoke-WrtpBlockApp {
    Show-WrtpTitle 'Block an app from the internet'
    Show-WrtpStep 'Choose the program (.exe) in the window that opens...'
    $path = Select-WrtpProgram 'Choose the program to block'
    if (-not $path) { return (Stop-WrtpTool) }
    if (Get-WrtpBlockRules | Where-Object { $_.Program -eq $path }) { Show-WrtpOk 'This program is blocked already.'; return $WrtpSeen }
    $made = @()
    try {
        foreach ($dir in 'Outbound', 'Inbound') {
            $id = 'WinRTP-' + [guid]::NewGuid().ToString()
            New-NetFirewallRule -Name $id -DisplayName ('WinRTP_Block_' + (Split-Path -Leaf $path)) -Direction $dir -Action Block -Program $path -Profile Any -ErrorAction Stop | Out-Null
            $made += $id
        }
    } catch {
        foreach ($id in $made) { Remove-NetFirewallRule -Name $id -ErrorAction SilentlyContinue }
        Show-WrtpBad ('The rule could not be made: ' + $_.Exception.Message); return $WrtpFailed
    }
    Show-WrtpOk ('Blocked: ' + $path)
    if (@(Get-NetFirewallProfile -ErrorAction SilentlyContinue | Where-Object { -not $_.Enabled }).Count -gt 0) { Show-WrtpWarn 'Windows Firewall is off for some networks, so the block does not work there.' }
    return $WrtpDone
}
function Invoke-WrtpUnblockApp {
    Show-WrtpTitle 'Give an app its internet back'
    $all = @(Get-WrtpBlockRules)
    if ($all.Count -eq 0) { Show-WrtpInfo 'No program is blocked by WinRTP.'; return $WrtpSeen }
    for ($i = 0; $i -lt $all.Count; $i++) { Show-WrtpInfo ('[{0}] {1}' -f ($i + 1), $all[$i].Program) }
    $c = Read-WrtpChoice 'Number of the program' @(1..$all.Count | ForEach-Object { [string]$_ })
    if (-not $c) { return (Stop-WrtpTool) }
    $r = $all[[int]$c - 1]
    try { foreach ($id in $r.Rules) { Remove-NetFirewallRule -Name $id -ErrorAction Stop } } catch { Show-WrtpBad $_.Exception.Message; return $WrtpFailed }
    Show-WrtpOk ('Allowed again: ' + $r.Program); return $WrtpDone
}

# ------------------------------------------------------------------
# Drives
# ------------------------------------------------------------------
$WrtpSessionKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager'
# Drives with a check waiting for the next start of Windows
function Get-WrtpPlannedChecks([string]$text) {
    return @($text -split "`n" | ForEach-Object { if ($_ -match '^autocheck\s+autochk\b.*\\\?\?\\([A-Za-z]):') { $Matches[1].ToUpperInvariant() } } | Select-Object -Unique)
}
# The same list without the planned checks. Also drops "/k:C", with which versions up to 2.2 switched the
# automatic check of a damaged drive off for good.
function Remove-WrtpPlannedChecks([string]$text) {
    $keep = @($text -split "`n" | Where-Object { $_ -and $_ -notmatch '^autocheck\s+autochk\b' })
    return ((@('autocheck autochk *') + $keep) -join "`n")
}
# chkdsk asks its questions in the language of Windows. Only where the questions and their letters are known
# (NTFS in English) are they answered here. In every other case the person answers in this console: on FAT32
# and exFAT one of the questions is about keeping lost data, and a wrong answer would throw it away.
function Test-WrtpEnglishWindows { return ([Globalization.CultureInfo]::InstalledUICulture.TwoLetterISOLanguageName -eq 'en' -and (Get-UICulture).TwoLetterISOLanguageName -eq 'en') }
function Invoke-WrtpChkdskRepair([string]$volume, [string]$mode, [string[]]$answers) {
    if (-not $answers) { return (Invoke-WrtpNative 'chkdsk.exe' @($volume, $mode) -Show).Code }
    $exe = Join-Path ([Environment]::SystemDirectory) 'chkdsk.exe'
    $answers | & $exe $volume $mode | Out-Host
    return $LASTEXITCODE
}
function Invoke-WrtpChkdsk {
    Show-WrtpTitle 'Check a drive for errors (CHKDSK)'
    $d = Select-WrtpDrive 'Letter of the drive' { $_.FileSystem -in 'NTFS', 'FAT32', 'exFAT', 'FAT' }
    if (-not $d) { return (Stop-WrtpTool) }
    $vol = $d.Letter + ':'
    Show-WrtpInfo '[1] Only look for errors (nothing is changed)'
    Show-WrtpInfo '[2] Repair errors'
    Show-WrtpInfo '[3] Repair errors and look for bad sectors (can take hours)'
    $c = Read-WrtpChoice 'Your choice' @('1', '2', '3')
    if (-not $c) { return (Stop-WrtpTool) }
    if ($c -eq '1') {
        $a = @($vol); if ($d.FileSystem -eq 'NTFS') { $a += '/scan' }
        $code = (Invoke-WrtpNative 'chkdsk.exe' $a -Show).Code
        if ($code -eq 0) { Show-WrtpOk 'No errors were found.'; return $WrtpSeen }
        Show-WrtpWarn 'Something was found or the check could not finish. Read the text above, then use [2].'; return $WrtpPartly
    }
    $mode = '/f'; if ($c -eq '3') { $mode = '/r' }
    # The Windows drive can only be repaired while Windows starts. Another drive that is in use is not forced
    # off, because open files would lose data: its check is planned for the next start as well.
    $answers = @('N', 'Y'); if ($d.System) { $answers = @('Y') }
    if (-not $d.System) { Show-WrtpInfo 'Close every program and folder that uses this drive.' }
    if ($d.FileSystem -ne 'NTFS' -or -not (Test-WrtpEnglishWindows)) {
        $answers = @()
        Show-WrtpInfo 'Windows may ask you something. These answers are safe:'
        Show-WrtpInfo '  - close the drive although it is in use (dismount): no'
        Show-WrtpInfo '  - check it at the next start of Windows: yes'
        Show-WrtpInfo '  - turn lost pieces (chains) into files: yes, they can hold your data'
    }
    if (-not (Confirm-Wrtp ('Repair drive ' + $vol + '?') -Always)) { return (Stop-WrtpTool) }
    $code = Invoke-WrtpChkdskRepair $vol $mode $answers
    if ((Get-WrtpPlannedChecks (Get-WrtpReg $WrtpSessionKey 'BootExecute').Text) -contains $d.Letter) {
        Show-WrtpOk ('The check of ' + $vol + ' runs at the next start of Windows.'); return $WrtpRestart
    }
    switch ($code) {
        0 { Show-WrtpOk 'No errors were found.'; return $WrtpDone }
        1 { Show-WrtpOk 'Errors were found and repaired.'; return $WrtpDone }
        2 { Show-WrtpOk 'The drive was checked and tidied up.'; return $WrtpDone }
    }
    Show-WrtpBad 'The drive could not be checked or repaired. Read the text above.'; return $WrtpFailed
}
function Invoke-WrtpCancelCheck {
    Show-WrtpTitle 'Cancel a planned drive check'
    $now = (Get-WrtpReg $WrtpSessionKey 'BootExecute').Text
    $plan = @(Get-WrtpPlannedChecks $now)
    $off = $now -match 'autochk\s+/k:'
    if ($plan.Count -eq 0 -and -not $off) { Show-WrtpOk 'No drive check is planned.'; return $WrtpSeen }
    if ($plan.Count -gt 0) { Show-WrtpInfo ('Planned for the next start: ' + (($plan | ForEach-Object { $_ + ':' }) -join ', ')) }
    if ($off) { Show-WrtpWarn 'The automatic check after a crash is off for some drives. It is turned on again.' }
    if (-not (Confirm-Wrtp 'Go on?')) { return (Stop-WrtpTool) }
    Set-WrtpReg $WrtpSessionKey 'BootExecute' 'MultiString' (Remove-WrtpPlannedChecks $now)
    if (@(Get-WrtpPlannedChecks (Get-WrtpReg $WrtpSessionKey 'BootExecute').Text).Count -gt 0) { Show-WrtpBad 'The check is still planned.'; return $WrtpFailed }
    Show-WrtpOk 'No check is planned any more. Windows still checks a drive by itself after a crash.'; return $WrtpDone
}
function Invoke-WrtpDefrag {
    Show-WrtpTitle 'Smart drive optimization'
    Show-WrtpInfo 'Windows picks the right way by itself: defragment a hard disk, TRIM an SSD.'
    $d = Select-WrtpDrive 'Letter of the drive'
    if (-not $d) { return (Stop-WrtpTool) }
    $code = (Invoke-WrtpNative 'defrag.exe' @(($d.Letter + ':'), '/O', '/U', '/V') -Show).Code
    if ($code -eq 0) { Show-WrtpOk ('Drive ' + $d.Letter + ': was optimized.'); return $WrtpDone }
    Show-WrtpBad ('Windows could not optimize this drive (code ' + $code + ').'); return $WrtpFailed
}
function Invoke-WrtpDiskSpeed {
    Show-WrtpTitle 'Drive speed test'
    $d = Select-WrtpDrive 'Letter of the drive'
    if (-not $d) { return (Stop-WrtpTool) }
    $code = (Invoke-WrtpNative 'winsat.exe' @('disk', '-drive', $d.Letter.ToLowerInvariant()) -Show).Code
    if ($code -eq 0) { Show-WrtpOk 'The test is finished. The results are above.'; return $WrtpSeen }
    Show-WrtpBad 'The test could not run on this drive.'; return $WrtpFailed
}
function Invoke-WrtpWipe {
    Show-WrtpTitle 'Overwrite the free space'
    Show-WrtpInfo 'Deleted files can no longer be recovered. The files you still have are not touched.'
    Show-WrtpInfo 'It can take hours. On an SSD it adds wear and gives no guarantee: SSDs erase deleted files by themselves.'
    $d = Select-WrtpDrive 'Letter of the drive'
    if (-not $d) { return (Stop-WrtpTool) }
    if (-not (Confirm-Wrtp ('Overwrite the free space of ' + $d.Letter + ':? This cannot be undone.') -Always)) { return (Stop-WrtpTool) }
    $code = (Invoke-WrtpNative 'cipher.exe' @('/w:' + $d.Letter + ':\') -Show).Code
    if ($code -eq 0) { Show-WrtpOk ('The free space of ' + $d.Letter + ': was overwritten.'); return $WrtpDone }
    Show-WrtpBad ('The free space could not be overwritten (code ' + $code + ').'); return $WrtpFailed
}
# Shows files again that a virus has hidden. The hidden folders of Windows itself stay hidden.
function Show-WrtpHiddenFiles([string]$root) {
    $res = [pscustomobject]@{ Shown = 0; Skipped = 0; Shortcuts = 0 }
    $skip = 'System Volume Information', '$RECYCLE.BIN', 'RECYCLER', 'Recovery', 'desktop.ini', 'Thumbs.db', 'autorun.inf'
    $hide = [IO.FileAttributes]::Hidden -bor [IO.FileAttributes]::System
    $stack = New-Object System.Collections.Generic.Stack[IO.DirectoryInfo]
    $stack.Push((New-Object IO.DirectoryInfo $root))
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        try { $list = $dir.GetFileSystemInfos() } catch { $res.Skipped++; continue }
        foreach ($f in $list) {
            if ($skip -contains $f.Name -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
            if ($f.Attributes -band $hide) {
                try { $f.Attributes = ($f.Attributes -band (-bnot $hide)); $res.Shown++ } catch { $res.Skipped++ }
            }
            if ($f -is [IO.DirectoryInfo]) { $stack.Push($f) } elseif ($f.Extension -eq '.lnk') { $res.Shortcuts++ }
        }
    }
    return $res
}
function Invoke-WrtpUsbRescue {
    Show-WrtpTitle 'Show files that a USB virus has hidden'
    $d = Select-WrtpDrive 'Letter of the USB drive' { -not $_.System }
    if (-not $d) { return (Stop-WrtpTool) }
    if (-not (Confirm-Wrtp ('Show all hidden files on ' + $d.Letter + ':?') -Always)) { return (Stop-WrtpTool) }
    $r = Show-WrtpHiddenFiles ($d.Letter + ':\')
    if ($r.Shown -eq 0 -and $r.Skipped -gt 0) { Show-WrtpBad 'The files could not be changed. The drive may be write-protected.'; return $WrtpFailed }
    if ($r.Shown -eq 0) { Show-WrtpOk 'No hidden file was found on this drive.'; $out = $WrtpSeen } else { Show-WrtpOk ([string]$r.Shown + ' files and folders are visible again.'); $out = $WrtpDone }
    if ($r.Shortcuts -gt 0) { Show-WrtpWarn ([string]$r.Shortcuts + ' shortcuts (.lnk) are on this drive. Do not open them if you did not make them.') }
    Show-WrtpInfo 'Now scan the drive: right-click it > Scan with Microsoft Defender.'
    return $out
}
function Invoke-WrtpWriteProtect {
    Show-WrtpTitle 'Remove the write protection of a USB drive'
    Show-WrtpInfo 'If the USB stick or SD card has a small lock switch, move it first.'
    $d = Select-WrtpDrive 'Letter of the USB drive' { -not $_.System }
    if (-not $d) { return (Stop-WrtpTool) }
    $disk = Get-Partition -DriveLetter $d.Letter -ErrorAction Stop | Get-Disk -ErrorAction Stop
    if ($disk.IsSystem -or $disk.IsBoot) { Show-WrtpBad 'This is the disk of Windows. Nothing was changed.'; return $WrtpFailed }
    Show-WrtpInfo ('Disk {0}: {1}, {2}' -f $disk.Number, $disk.FriendlyName, (Format-WrtpSize $disk.Size))
    if (-not (Confirm-Wrtp 'Is this the right disk?' -Always)) { return (Stop-WrtpTool) }
    $key = 'HKLM:\SYSTEM\CurrentControlSet\Control\StorageDevicePolicies'
    if ((Get-WrtpReg $key 'WriteProtect').Text -eq '1') {
        $i = New-WrtpChangeItem (New-WrtpWant $key 'WriteProtect' 'DWord' '0' $null)
        Save-WrtpChange (New-WrtpEntry 'write_protect_fix' 'USB write protection' $i)
        Set-WrtpChangeItem $i
        Show-WrtpOk 'Windows was set to protect all USB drives. That is off now.'
    }
    if ($disk.IsReadOnly) {
        Save-WrtpChange (New-WrtpEntry 'write_protect_fix' ('Write protection of ' + $disk.FriendlyName) ([pscustomobject]@{ Type = 'disk'; Disk = [string]$disk.UniqueId; Title = [string]$disk.FriendlyName }))
        Set-Disk -Number $disk.Number -IsReadOnly $false -ErrorAction Stop
    }
    if ((Get-Disk -Number $disk.Number).IsReadOnly) { Show-WrtpBad 'The disk is still write-protected. It is locked by its switch or it is worn out: copy your files from it.'; return $WrtpFailed }
    Show-WrtpOk 'The disk is not write-protected.'
    Show-WrtpInfo 'If Windows still refuses to write, the drive is damaged. Copy your files from it soon.'
    return $WrtpDone
}
function Invoke-WrtpBackup {
    Show-WrtpTitle 'Full backup of Windows'
    Show-WrtpInfo 'Copies Windows, programs, drivers and the files on the Windows drive to another drive.'
    $d = Select-WrtpDrive 'Letter of the drive for the backup' { -not $_.System -and $_.FileSystem -eq 'NTFS' }
    if (-not $d) { Show-WrtpInfo 'The backup needs a second drive with the NTFS file system.'; return (Stop-WrtpTool) }
    $sys = Get-WrtpDrives | Where-Object { $_.System } | Select-Object -First 1
    $need = $sys.Size - $sys.Free
    if ($d.Free -lt $need) { Show-WrtpWarn ('Windows uses ' + (Format-WrtpSize $need) + ' but this drive has only ' + (Format-WrtpSize $d.Free) + ' free.') }
    if (-not (Confirm-Wrtp ('Start the backup to ' + $d.Letter + ':? Keep the PC on until it ends.') -Always)) { return (Stop-WrtpTool) }
    $code = (Invoke-WrtpNative 'wbadmin.exe' @('start', 'backup', ('-backupTarget:' + $d.Letter + ':'), ('-include:' + $sys.Letter + ':'), '-allCritical', '-quiet') -Show).Code
    if ($code -ne 0) { Show-WrtpBad 'The backup failed. Read the text above.'; return $WrtpFailed }
    Show-WrtpOk ('The backup is on ' + $d.Letter + ':\WindowsImageBackup')
    Show-WrtpInfo 'To restore it: hold Shift and click Restart > Troubleshoot > Advanced options > System Image Recovery.'
    return $WrtpDone
}

# ------------------------------------------------------------------
# Power, start and shutdown
# ------------------------------------------------------------------
function Invoke-WrtpShutdown {
    Show-WrtpTitle 'Turn the PC off later'
    $t = Read-WrtpLine 'After how many minutes? (1 to 1440, 0 = cancel)'
    if ($t -eq '' -or $t -eq '0') { return (Stop-WrtpTool) }
    $m = 0
    if (-not [int]::TryParse($t, [ref]$m) -or $m -lt 1 -or $m -gt 1440) { Show-WrtpBad 'That is not a number from 1 to 1440. Nothing was planned.'; return $WrtpCancelled }
    $r = Invoke-WrtpNative 'shutdown.exe' @('/s', '/t', [string]($m * 60))
    if ($r.Code -eq 1190) { Show-WrtpWarn 'A shutdown is planned already. Use "Cancel Auto Shutdown" first.'; return $WrtpFailed }
    if ($r.Code -ne 0) { Show-WrtpBad $r.Output; return $WrtpFailed }
    Show-WrtpOk ('The PC turns off at ' + (Get-Date).AddMinutes($m).ToString('HH:mm') + '. Save your work before that.')
    Show-WrtpInfo 'To stop it, use "Cancel Auto Shutdown".'
    return $WrtpDone
}
function Invoke-WrtpCancelShutdown {
    Show-WrtpTitle 'Cancel the planned shutdown'
    $r = Invoke-WrtpNative 'shutdown.exe' @('/a')
    if ($r.Code -notin 0, 1116) { Show-WrtpBad $r.Output; return $WrtpFailed }
    if ($r.Code -eq 0) { Show-WrtpOk 'The shutdown was cancelled.' } else { Show-WrtpOk 'No shutdown was planned.' }
    # It may have been the restart of "Safe Mode". Without this the next start would still go there.
    if ((Get-WrtpReg $WrtpRunOnce '*WinRTP_NormalBoot').HasValue) {
        if ((Invoke-WrtpNative 'bcdedit.exe' @('/deletevalue', '{current}', 'safeboot')).Code -ne 0 -and (Test-WrtpSafeBoot)) {
            Show-WrtpBad 'The next start is still in Safe Mode. Use "Back to Normal Boot".'; return $WrtpPartly
        }
        Remove-WrtpReg $WrtpRunOnce '*WinRTP_NormalBoot'
        Show-WrtpOk 'The next start is a normal one, not Safe Mode.'; return $WrtpDone
    }
    if ($r.Code -eq 1116) { return $WrtpSeen }
    return $WrtpDone
}
function Start-WrtpRestart([string[]]$more = @()) {
    $r = Invoke-WrtpNative 'shutdown.exe' (@('/r') + $more + @('/t', '20'))
    if ($r.Code -eq 0) { Show-WrtpOk 'The PC restarts in 20 seconds. Save your work now.'; return $true }
    Show-WrtpBad ('The restart was refused: ' + $r.Output); return $false
}
function Invoke-WrtpBios {
    Show-WrtpTitle 'Restart into BIOS / UEFI'
    if (-not (Confirm-Wrtp 'Restart now? Save your work first.')) { return (Stop-WrtpTool) }
    if (Start-WrtpRestart @('/fw')) { return $WrtpDone }
    Show-WrtpInfo 'This PC cannot open its BIOS from Windows. Restart and press DEL, F2 or F12 at the first picture.'
    return $WrtpFailed
}
$WrtpRunOnce = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce'
function Test-WrtpSafeBoot { return ((Invoke-WrtpNative 'bcdedit.exe' @('/enum', '{current}')).Output -match '(?m)^safeboot\s') }
function Invoke-WrtpSafeMode {
    Show-WrtpTitle 'Restart into Safe Mode'
    Show-WrtpInfo 'Sign in with your password: PIN and fingerprint may not work in Safe Mode.'
    Show-WrtpInfo 'After you sign in once as an administrator, the next restart is a normal one again.'
    if (-not (Confirm-Wrtp 'Restart into Safe Mode now? Save your work first.')) { return (Stop-WrtpTool) }
    # The way back is written first. "*" makes Windows run it in Safe Mode too.
    $back = '"' + (Join-Path ([Environment]::SystemDirectory) 'bcdedit.exe') + '" /deletevalue {current} safeboot'
    Set-WrtpReg $WrtpRunOnce '*WinRTP_NormalBoot' 'String' $back
    $r = Invoke-WrtpNative 'bcdedit.exe' @('/set', '{current}', 'safeboot', 'minimal')
    if ($r.Code -ne 0 -or -not (Start-WrtpRestart)) {
        [void](Invoke-WrtpNative 'bcdedit.exe' @('/deletevalue', '{current}', 'safeboot'))
        Remove-WrtpReg $WrtpRunOnce '*WinRTP_NormalBoot'
        Show-WrtpBad 'Safe Mode could not be prepared. Windows starts normally.'; return $WrtpFailed
    }
    return $WrtpDone
}
function Invoke-WrtpNormalMode {
    Show-WrtpTitle 'Leave Safe Mode'
    if (-not (Test-WrtpSafeBoot)) { Show-WrtpOk 'Windows already starts normally.'; return $WrtpSeen }
    $r = Invoke-WrtpNative 'bcdedit.exe' @('/deletevalue', '{current}', 'safeboot')
    if ($r.Code -ne 0) { Show-WrtpBad $r.Output; return $WrtpFailed }
    Remove-WrtpReg $WrtpRunOnce '*WinRTP_NormalBoot'
    Show-WrtpOk 'Windows starts normally the next time.'
    if (Confirm-Wrtp 'Restart now? Save your work first.' -Always) { [void](Start-WrtpRestart); return $WrtpDone }
    return $WrtpRestart
}

# ------------------------------------------------------------------
# Windows Update
# ------------------------------------------------------------------
function Invoke-WrtpEnableUpdates {
    Show-WrtpTitle 'Turn Windows Update on'
    $r = Undo-WrtpTweak 'disable_updates'
    foreach ($m in $r.Messages) { Show-WrtpInfo $m }
    # Versions up to 2.2 also turned these services off
    $still = @()
    foreach ($s in @(@('wuauserv', 'demand'), @('bits', 'demand'), @('dosvc', 'delayed-auto'), @('WaaSMedicSvc', 'demand'))) {
        if ((Get-WrtpServiceStart $s[0]) -ne 'disabled') { continue }
        try { Set-WrtpServiceStart $s[0] $s[1] }
        catch {
            # Windows does not let the service tools change its repair service. Version 2.2 went through the registry too.
            try { Set-WrtpReg ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $s[0]) 'Start' 'DWord' '3' } catch { Show-WrtpInfo $_.Exception.Message }
        }
        if ((Get-WrtpServiceStart $s[0]) -eq 'disabled') { $still += $s[0]; Show-WrtpBad ('The service ' + $s[0] + ' is still off.') } else { Show-WrtpOk ($s[0] + ' is on again.') }
    }
    if ((Get-WrtpServiceStart 'wuauserv') -eq 'disabled') { Show-WrtpBad 'Windows Update is still off.'; return $WrtpFailed }
    Show-WrtpOk 'Windows Update is on.'
    Show-WrtpInfo 'To look for updates now: Settings > Windows Update > Check for updates.'
    if ($still.Count -gt 0) { return $WrtpPartly }
    return $WrtpDone
}
# The way that Microsoft describes: the folders are renamed first, so a problem leaves them in place
function Invoke-WrtpWinUpdate {
    Show-WrtpTitle 'Repair Windows Update'
    Show-WrtpInfo 'Clears the update cache. Downloaded updates are downloaded again, and the list of past updates becomes empty.'
    Show-WrtpInfo 'Updates that are installed stay installed.'
    if (-not (Confirm-Wrtp 'Start?')) { return (Stop-WrtpTool) }
    $win = [Environment]::GetFolderPath('Windows')
    $names = 'wuauserv', 'bits', 'cryptsvc', 'msiserver'
    $was = @($names | Where-Object { Test-WrtpServiceRunning $_ })
    $moved = @(); $bad = 0
    try {
        foreach ($n in $names) { Stop-Service -Name $n -Force -ErrorAction SilentlyContinue -WarningAction SilentlyContinue }
        $on = @($names | Where-Object { Test-WrtpServiceRunning $_ })
        if ($on.Count -gt 0) { Show-WrtpBad ('These services did not stop: ' + ($on -join ', ') + '. Restart the PC and try again.'); return $WrtpFailed }
        foreach ($d in (Join-Path $win 'SoftwareDistribution'), (Join-Path $win 'System32\catroot2')) {
            if (-not (Test-Path -LiteralPath $d)) { continue }
            $new = $d + '.winrtp-' + (Get-WrtpStamp)
            try { Rename-Item -LiteralPath $d -NewName (Split-Path -Leaf $new) -ErrorAction Stop; $moved += $new; Show-WrtpOk ((Split-Path -Leaf $d) + ' was cleared.') }
            catch { $bad++; Show-WrtpBad ((Split-Path -Leaf $d) + ': ' + $_.Exception.Message) }
        }
    } finally { foreach ($n in $was) { Start-Service -Name $n -ErrorAction SilentlyContinue } }
    foreach ($n in $was) { if (-not (Test-WrtpServiceRunning $n) -and (Get-WrtpServiceStart $n) -eq 'auto') { $bad++; Show-WrtpBad ('The service ' + $n + ' did not start again.') } }
    foreach ($m in $moved) { Remove-Item -LiteralPath $m -Recurse -Force -ErrorAction SilentlyContinue }
    if ($moved.Count -eq 0) { Show-WrtpBad 'Nothing could be cleared.'; return $WrtpFailed }
    Show-WrtpInfo 'Now open Settings > Windows Update and check for updates.'
    return (Get-WrtpOutcome $moved.Count $bad)
}

# ------------------------------------------------------------------
# Repair
# ------------------------------------------------------------------
function Register-WrtpApps($packages) {
    $good = 0; $bad = 0
    foreach ($p in $packages) {
        if (-not $p.InstallLocation) { continue }
        $m = Join-Path ([string]$p.InstallLocation) 'AppXManifest.xml'
        if (-not (Test-Path -LiteralPath $m)) { continue }
        try { Add-AppxPackage -DisableDevelopmentMode -Register $m -ErrorAction Stop; $good++ } catch { $bad++ }
    }
    return [pscustomobject]@{ Good = $good; Bad = $bad }
}
function Invoke-WrtpStoreApps {
    Show-WrtpTitle 'Repair the Microsoft Store and built-in apps'
    if (-not (Confirm-Wrtp 'Start? It takes a few minutes, and open Store apps may close.')) { return (Stop-WrtpTool) }
    Show-WrtpStep 'Clearing the Store cache...'
    $w = (Invoke-WrtpNative 'wsreset.exe').Code
    Show-WrtpStep 'Registering the built-in apps again...'
    $r = Register-WrtpApps (Get-AppxPackage -ErrorAction SilentlyContinue | Where-Object { -not $_.IsFramework -and $_.SignatureKind -in 'System', 'Store' })
    if ($r.Good -eq 0) { Show-WrtpBad 'No app could be registered.'; return $WrtpFailed }
    Show-WrtpOk ([string]$r.Good + ' apps were registered again.')
    if ($r.Bad -gt 0) { Show-WrtpInfo ([string]$r.Bad + ' apps are in use or newer already, and were left.') }
    if ($w -ne 0) { Show-WrtpInfo 'The Store cache was not cleared.' }
    return $WrtpDone
}
function Invoke-WrtpIcons {
    Show-WrtpTitle 'Rebuild icons and thumbnails'
    if (-not (Confirm-Wrtp 'The taskbar disappears for a moment and open folders close. Go on?')) { return (Stop-WrtpTool) }
    $script:WrtpIconFiles = 0
    $up = Restart-WrtpExplorer {
        $local = Join-Path (Get-WrtpUserFolder) 'AppData\Local'
        $f = @(Get-ChildItem -LiteralPath (Join-Path $local 'Microsoft\Windows\Explorer') -Force -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^(iconcache|thumbcache)_.*\.db$' })
        $f += @(Get-Item -LiteralPath (Join-Path $local 'IconCache.db') -Force -ErrorAction SilentlyContinue)
        foreach ($x in $f) {
            Remove-Item -LiteralPath $x.FullName -Force -ErrorAction SilentlyContinue
            if (-not (Test-Path -LiteralPath $x.FullName)) { $script:WrtpIconFiles++ }
        }
    }
    if (-not $up) { Show-WrtpBad 'The taskbar did not come back. Press Ctrl+Shift+Esc > Run new task > explorer'; return $WrtpFailed }
    if ($script:WrtpIconFiles -eq 0) { Show-WrtpWarn 'The cache files are in use. Restart the PC and try again.'; return $WrtpPartly }
    Show-WrtpOk 'The cache was cleared. Windows draws the icons again by itself.'; return $WrtpDone
}
function Invoke-WrtpTaskbar {
    Show-WrtpTitle 'Repair the taskbar, search and Explorer'
    if (-not (Confirm-Wrtp 'The taskbar disappears for a moment and open folders close. Go on?')) { return (Stop-WrtpTool) }
    Get-Process -Name SearchApp, SearchHost, SearchUI, StartMenuExperienceHost, ShellExperienceHost -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    $up = Restart-WrtpExplorer
    $r = Register-WrtpApps (Get-AppxPackage -ErrorAction SilentlyContinue | Where-Object { $_.Name -in 'Microsoft.Windows.ShellExperienceHost', 'Microsoft.Windows.StartMenuExperienceHost', 'Microsoft.Windows.Search', 'MicrosoftWindows.Client.CBS' })
    if (-not $up) { Show-WrtpBad 'The taskbar did not come back. Press Ctrl+Shift+Esc > Run new task > explorer'; return $WrtpFailed }
    Show-WrtpOk 'The taskbar and Explorer were restarted.'
    if ($r.Bad -gt 0) { Show-WrtpInfo 'Some parts are in use and were not registered again. If search still fails, restart the PC.' }
    return $WrtpDone
}
function Invoke-WrtpAudio {
    Show-WrtpTitle 'Restart the sound services'
    $c = Restart-WrtpServiceList @('AudioEndpointBuilder', 'Audiosrv')
    if ($c -ne $WrtpDone) { Show-WrtpInfo 'Restart the PC. If there is still no sound, use "Smart Driver Install".' }
    return $c
}
function Invoke-WrtpBluetooth {
    Show-WrtpTitle 'Restart the Bluetooth service'
    $c = Restart-WrtpServiceList @('bthserv')
    Show-WrtpInfo 'If a device still does not work, remove it in Settings > Bluetooth and pair it again.'
    return $c
}
function Invoke-WrtpPrinter {
    Show-WrtpTitle 'Repair printing'
    Show-WrtpInfo 'Everything that is waiting to be printed is removed. Print it again afterwards.'
    if (-not (Confirm-Wrtp 'Go on?')) { return (Stop-WrtpTool) }
    Stop-Service -Name Spooler -Force -ErrorAction SilentlyContinue
    if (Test-WrtpServiceRunning 'Spooler') { Show-WrtpBad 'The print service did not stop. Restart the PC and try again.'; return $WrtpFailed }
    $n = 0; $bad = 0
    foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path ([Environment]::SystemDirectory) 'spool\PRINTERS') -Force -File -ErrorAction SilentlyContinue)) {
        try { Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop; $n++ } catch { $bad++ }
    }
    Start-Service -Name Spooler -ErrorAction SilentlyContinue
    if (-not (Test-WrtpServiceRunning 'Spooler')) { Show-WrtpBad 'The print service did not start again.'; return $WrtpFailed }
    Show-WrtpOk ('The print service was restarted, ' + $n + ' waiting files removed.')
    if ($bad -gt 0) { Show-WrtpWarn ([string]$bad + ' files could not be removed.'); return $WrtpPartly }
    return $WrtpDone
}
function Invoke-WrtpCoreServices {
    Show-WrtpTitle 'Restart important services'
    if (-not (Confirm-Wrtp 'Windows Update, downloads and certificates stop for a moment. Go on?')) { return (Stop-WrtpTool) }
    return (Restart-WrtpServiceList @('wuauserv', 'bits', 'CryptSvc', 'Winmgmt'))
}

# ------------------------------------------------------------------
# Microsoft Defender, firewall and hosts file
# ------------------------------------------------------------------
function Get-WrtpDefender {
    $dir = Join-Path ([Environment]::GetFolderPath('CommonApplicationData')) 'Microsoft\Windows Defender\Platform'
    $new = Get-ChildItem -LiteralPath $dir -Directory -ErrorAction SilentlyContinue | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'MpCmdRun.exe') } |
        Sort-Object { try { [version]($_.Name -replace '-.*$') } catch { [version]'0.0' } }, Name | Select-Object -Last 1
    if ($new) { return (Join-Path $new.FullName 'MpCmdRun.exe') }
    return (Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'Windows Defender\MpCmdRun.exe')
}
function Test-WrtpDefenderOn {
    try { return [bool](Get-MpComputerStatus -ErrorAction Stop).AntivirusEnabled } catch { return $false }
}
function Invoke-WrtpScan([string]$title, [string]$type) {
    Show-WrtpTitle $title
    if (-not (Test-WrtpDefenderOn)) { Show-WrtpBad 'Microsoft Defender is off, usually because another antivirus is installed. Scan with that one.'; return $WrtpFailed }
    $code = (Invoke-WrtpNative (Get-WrtpDefender) @('-Scan', '-ScanType', $type) -Show).Code
    if ($code -eq 0) { Show-WrtpOk 'The scan is finished. No threat is left.'; return $WrtpDone }
    if ($code -eq 2) { Show-WrtpWarn 'A threat needs your decision, or the scan had a problem. Open Windows Security > Protection history.'; return $WrtpPartly }
    Show-WrtpBad ('The scan stopped with code ' + $code + '.'); return $WrtpFailed
}
function Invoke-WrtpOfflineScan {
    Show-WrtpTitle 'Scan before Windows starts'
    if (-not (Test-WrtpDefenderOn)) { Show-WrtpBad 'Microsoft Defender is off, so this scan is not available.'; return $WrtpFailed }
    Show-WrtpWarn 'The PC restarts at once and scans for about 15 minutes. Save your work first.'
    if (-not (Confirm-Wrtp 'Restart and scan now?' -Always)) { return (Stop-WrtpTool) }
    try { Start-MpWDOScan -ErrorAction Stop } catch { Show-WrtpBad ('The scan could not start: ' + $_.Exception.Message); return $WrtpFailed }
    return $WrtpDone
}
function Invoke-WrtpDefenderHistory {
    Show-WrtpTitle 'Clear the protection history'
    Show-WrtpInfo 'Only the list is cleared. Files in quarantine stay there.'
    if (-not (Confirm-Wrtp 'Clear the list?')) { return (Stop-WrtpTool) }
    $dir = Join-Path ([Environment]::GetFolderPath('CommonApplicationData')) 'Microsoft\Windows Defender\Scans\History\Service'
    if (-not (Test-Path -LiteralPath $dir)) { Show-WrtpOk 'The list is empty.'; return $WrtpSeen }
    $f = Get-WrtpOldFiles $dir
    if ($f.Files.Count -eq 0) { Show-WrtpOk 'The list is empty, or Defender does not let other programs read it.'; return $WrtpSeen }
    $r = Remove-WrtpOldFiles $f
    if ($r.Files -eq 0) { Show-WrtpBad 'Defender protects its history while it runs. Try it in Safe Mode.'; return $WrtpFailed }
    Show-WrtpOk 'The list was cleared.'; return (Get-WrtpOutcome $r.Files $r.Skipped)
}
function Invoke-WrtpFixDefender {
    Show-WrtpTitle 'Repair Microsoft Defender'
    Show-WrtpInfo 'Removes rules (policies) that switch Defender off, then starts it and updates it.'
    Show-WrtpInfo 'On a company or school PC, ask the IT department first: the rules may be theirs.'
    if (-not (Confirm-Wrtp 'Go on?')) { return (Stop-WrtpTool) }
    $good = 0; $bad = 0
    $entry = New-WrtpEntry 'fix_defender' 'Defender rules' @()
    $entry.Items = @()
    foreach ($k in 'SOFTWARE\Policies\Microsoft\Windows Defender', 'SOFTWARE\Policies\Microsoft\Windows Advanced Threat Protection') {
        if (-not (Test-WrtpKey ('HKLM:\' + $k))) { continue }
        $file = Join-Path (Get-WrtpPrivateFolder 'Backups') ('defender-' + (Get-WrtpStamp) + '-' + ($entry.Items.Count + 1) + '.reg')
        if ((Invoke-WrtpNative 'reg.exe' @('export', ('HKLM\' + $k), $file, '/y')).Code -ne 0) { $bad++; Show-WrtpBad ('No copy could be made of ' + $k + ', so it was left.'); continue }
        $entry.Items = @($entry.Items) + [pscustomobject]@{ Type = 'regfile'; Path = $k; Backup = $file }
        Save-WrtpChange $entry
        if ((Invoke-WrtpNative 'reg.exe' @('delete', ('HKLM\' + $k), '/f')).Code -eq 0) { $good++; Show-WrtpOk 'Rules that limit Defender were removed.' } else { $bad++; Show-WrtpBad ('Could not be removed: ' + $k) }
    }
    foreach ($s in 'wscsvc', 'SecurityHealthService', 'WinDefend') {
        if (Test-WrtpServiceRunning $s) { continue }
        Start-Service -Name $s -ErrorAction SilentlyContinue
        if (Test-WrtpServiceRunning $s) { $good++; Show-WrtpOk ($s + ' was started.') } else { Show-WrtpInfo ($s + ' is not running. Windows starts it after a restart.') }
    }
    Show-WrtpStep 'Updating the virus definitions...'
    if ((Invoke-WrtpNative (Get-WrtpDefender) @('-SignatureUpdate')).Code -eq 0) { $good++; Show-WrtpOk 'The definitions are up to date.' } else { $bad++; Show-WrtpBad 'The definitions could not be updated. Check the internet connection.' }
    [void](Register-WrtpApps (Get-AppxPackage -Name 'Microsoft.SecHealthUI' -ErrorAction SilentlyContinue))
    if (Test-WrtpDefenderOn) { Show-WrtpOk 'Microsoft Defender is on.'; return (Get-WrtpOutcome $good $bad) }
    Show-WrtpWarn 'Defender is still off. Restart the PC. If another antivirus is installed, that is normal.'
    return $WrtpPartly
}
function Invoke-WrtpFirewallReset {
    Show-WrtpTitle 'Reset the Windows firewall'
    Show-WrtpInfo 'Your own rules are removed. They are saved first, so you can put them back from "Undo & activity".'
    if (-not (Confirm-Wrtp 'Reset the firewall?')) { return (Stop-WrtpTool) }
    $file = Join-Path (Get-WrtpPrivateFolder 'Backups') ('firewall-' + (Get-WrtpStamp) + '.wfw')
    $r = Invoke-WrtpNative 'netsh.exe' @('advfirewall', 'export', $file)
    if ($r.Code -ne 0 -or -not (Test-Path -LiteralPath $file)) { Show-WrtpBad 'The rules could not be saved, so nothing was reset.'; return $WrtpFailed }
    $entry = New-WrtpEntry 'firewall_reset' 'Firewall reset' ([pscustomobject]@{ Type = 'firewall'; Backup = $file })
    Save-WrtpChange $entry
    $r = Invoke-WrtpNative 'netsh.exe' @('advfirewall', 'reset')
    if ($r.Code -ne 0) { Remove-WrtpChange $entry.Id; Show-WrtpBad $r.Output; return $WrtpFailed }
    Show-WrtpOk 'The firewall has its default rules again.'; return $WrtpDone
}
$WrtpHostsText = @(
    '# Copyright (c) 1993-2009 Microsoft Corp.', '#', '# This is a sample HOSTS file used by Microsoft TCP/IP for Windows.', '#',
    '# This file contains the mappings of IP addresses to host names. Each', '# entry should be kept on an individual line. The IP address should',
    '# be placed in the first column followed by the corresponding host name.', '#',
    '# localhost name resolution is handled within DNS itself.', '#       127.0.0.1       localhost', '#       ::1             localhost', '') -join "`r`n"
function Get-WrtpHostsPath { return (Join-Path ([Environment]::SystemDirectory) 'drivers\etc\hosts') }
function Invoke-WrtpResetHosts {
    Show-WrtpTitle 'Reset the hosts file'
    $hosts = Get-WrtpHostsPath
    $there = Test-Path -LiteralPath $hosts
    $own = @()
    if ($there) { $own = @([IO.File]::ReadAllLines($hosts) | Where-Object { $_.Trim() -and -not $_.TrimStart().StartsWith('#') }) }
    if ($there -and $own.Count -eq 0) { Show-WrtpOk 'The hosts file has no entries. Nothing to reset.'; return $WrtpSeen }
    Show-WrtpInfo 'These entries are removed. The file is saved first, so you can put it back from "Undo & activity":'
    $own | Select-Object -First 15 | ForEach-Object { Show-WrtpInfo ('  ' + $_) }
    if ($own.Count -gt 15) { Show-WrtpInfo ('  ... and ' + ($own.Count - 15) + ' more') }
    if (-not (Confirm-Wrtp 'Reset the file?' -Always)) { return (Stop-WrtpTool) }
    $entry = $null
    if ($there) {
        $file = Join-Path (Get-WrtpPrivateFolder 'Backups') ('hosts-' + (Get-WrtpStamp) + '.txt')
        Copy-Item -LiteralPath $hosts -Destination $file -ErrorAction Stop
        $entry = New-WrtpEntry 'reset_hosts' 'Hosts file' ([pscustomobject]@{ Type = 'file'; Path = $hosts; Backup = $file; After = '' })
        Save-WrtpChange $entry
        if ([IO.File]::GetAttributes($hosts) -band [IO.FileAttributes]::ReadOnly) { [IO.File]::SetAttributes($hosts, 'Normal') }
    }
    try { [IO.File]::WriteAllText($hosts, $WrtpHostsText, [Text.Encoding]::ASCII) }
    catch { if ($entry) { Remove-WrtpChange $entry.Id }; Show-WrtpBad ('The file is locked, usually by an antivirus: ' + $_.Exception.Message); return $WrtpFailed }
    if ($entry) { $entry.Items[0].After = Get-WrtpFileHash $hosts; Save-WrtpChange $entry }
    [void](Invoke-WrtpNative 'ipconfig.exe' @('/flushdns'))
    Show-WrtpOk 'The hosts file was reset.'; return $WrtpDone
}

# ------------------------------------------------------------------
# Apps and drivers
# ------------------------------------------------------------------
$WrtpExtraApps = [ordered]@{
    'Microsoft.BingNews' = 'News'; 'Microsoft.BingWeather' = 'Weather'; 'Microsoft.BingFinance' = 'Money'; 'Microsoft.BingSports' = 'Sports'; 'Microsoft.BingSearch' = 'Bing search'
    'Microsoft.ZuneVideo' = 'Movies & TV'; 'Microsoft.ZuneMusic' = 'Media Player (Groove Music)'; 'Microsoft.XboxApp' = 'Xbox Console Companion'
    'Microsoft.MicrosoftSolitaireCollection' = 'Solitaire Collection'; 'Microsoft.SkypeApp' = 'Skype'
}
function Invoke-WrtpDebloat {
    Show-WrtpTitle 'Remove built-in apps'
    $sid = Get-WrtpUserSid
    $found = @(Get-AppxPackage -User $sid -ErrorAction Stop | Where-Object { $WrtpExtraApps.Contains([string]$_.Name) } | Sort-Object Name)
    if ($found.Count -eq 0) { Show-WrtpOk 'None of these apps is on this PC.'; return $WrtpSeen }
    for ($i = 0; $i -lt $found.Count; $i++) { Show-WrtpInfo ('[{0}] {1}' -f ($i + 1), $WrtpExtraApps[[string]$found[$i].Name]) }
    Show-WrtpInfo 'They are removed for your account only. You can get them back from the Microsoft Store.'
    $t = Read-WrtpLine 'Numbers to remove, for example 1,3 - or A for all (0 = cancel)'
    if ($t -eq '' -or $t -eq '0') { return (Stop-WrtpTool) }
    $pick = $found
    if ($t -notmatch '^a$') {
        $n = @($t -split '[,\s]+' | Where-Object { $_ })
        if (@($n | Where-Object { $_ -notmatch '^\d{1,3}$' -or [int]$_ -lt 1 -or [int]$_ -gt $found.Count }).Count -gt 0) { Show-WrtpBad 'One of these numbers is not in the list.'; return (Stop-WrtpTool) }
        $pick = @($n | Select-Object -Unique | ForEach-Object { $found[[int]$_ - 1] })
    }
    $items = @(); $bad = 0
    foreach ($p in $pick) {
        $title = $WrtpExtraApps[[string]$p.Name]
        try { Remove-AppxPackage -Package $p.PackageFullName -User $sid -ErrorAction Stop; $items += [pscustomobject]@{ Type = 'app'; Family = [string]$p.PackageFamilyName; Title = $title; Sid = $sid }; Show-WrtpOk ('Removed: ' + $title) }
        catch { $bad++; Show-WrtpBad ($title + ': ' + $_.Exception.Message) }
    }
    if ($items.Count -gt 0) { Save-WrtpChange (New-WrtpEntry 'debloat' 'Built-in apps' $items) }
    return (Get-WrtpOutcome $items.Count $bad)
}
function Invoke-WrtpBackupDrivers {
    Show-WrtpTitle 'Back up the drivers'
    $d = Select-WrtpDrive 'Letter of the drive for the copy'
    if (-not $d) { return (Stop-WrtpTool) }
    $dir = $d.Letter + ':\Drivers_Backup'
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -ErrorAction Stop | Out-Null }
    $code = (Invoke-WrtpNative 'dism.exe' @('/Online', '/Export-Driver', ('/Destination:' + $dir)) -Show).Code
    if ($code -ne 0) { Show-WrtpBad 'The drivers could not be copied. Check that the drive has free space and is not write-protected.'; return $WrtpFailed }
    Show-WrtpOk ('The drivers are in ' + $dir); return $WrtpDone
}
function Invoke-WrtpRestoreDrivers {
    Show-WrtpTitle 'Install drivers from a backup'
    $d = Select-WrtpDrive 'Letter of the drive with the backup' { Test-Path -LiteralPath ($_.Letter + ':\Drivers_Backup') }
    if (-not $d) { Show-WrtpInfo 'The backup is a folder named Drivers_Backup on a drive.'; return (Stop-WrtpTool) }
    if (-not (Confirm-Wrtp 'Install the drivers that fit this PC?')) { return (Stop-WrtpTool) }
    $code = (Invoke-WrtpNative 'pnputil.exe' @('/add-driver', ($d.Letter + ':\Drivers_Backup\*.inf'), '/subdirs', '/install') -Show).Code
    if ($code -in 0, 259) { Show-WrtpOk 'The drivers were installed.'; return $WrtpDone }
    if ($code -in 3010, 1641) { Show-WrtpOk 'The drivers were installed. Restart the PC to finish.'; return $WrtpRestart }
    Show-WrtpWarn 'Some drivers could not be installed. Read the text above.'; return $WrtpPartly
}
function Invoke-WrtpRemoveDriver {
    Show-WrtpTitle 'Remove a driver'
    Show-WrtpStep 'Reading the drivers that did not come with Windows...'
    $all = @(Get-WindowsDriver -Online -ErrorAction Stop | Sort-Object ClassName, ProviderName)
    if ($all.Count -eq 0) { Show-WrtpInfo 'There are none.'; return $WrtpSeen }
    foreach ($x in $all) { Show-WrtpInfo ('{0,-11} {1,-16} {2,-28} {3}' -f $x.Driver, $x.ClassName, $x.ProviderName, $x.Version) }
    Show-WrtpWarn 'Do not remove the driver of your disk, keyboard or network if you are not sure.'
    $name = Read-WrtpLine 'Name of the driver, for example oem12.inf (0 = cancel)'
    if ($name -eq '' -or $name -eq '0') { return (Stop-WrtpTool) }
    $hit = $all | Where-Object { $_.Driver -eq $name } | Select-Object -First 1
    if (-not $hit) { Show-WrtpBad 'That name is not in the list. Nothing was removed.'; return $WrtpCancelled }
    $title = ('{0} {1} ({2})' -f $hit.ProviderName, $hit.ClassName, $hit.Driver)
    $dir = Join-Path (Get-WrtpPrivateFolder 'Backups') ('driver-' + (Get-WrtpStamp))
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $saved = ((Invoke-WrtpNative 'pnputil.exe' @('/export-driver', $hit.Driver, $dir)).Code -eq 0)
    if ($saved) { Show-WrtpInfo 'A copy was saved, so you can put it back from "Undo & activity".' } else { Show-WrtpWarn 'No copy could be saved. You cannot undo this.' }
    if (-not (Confirm-Wrtp ('Remove ' + $title + '?') -Always)) { return (Stop-WrtpTool) }
    $code = (Invoke-WrtpNative 'pnputil.exe' @('/delete-driver', $hit.Driver, '/uninstall') -Show).Code
    if ($code -notin 0, 3010, 1641) { Show-WrtpBad 'Windows did not remove the driver. It may still be in use.'; return $WrtpFailed }
    if ($saved) { Save-WrtpChange (New-WrtpEntry 'drivers_uninstaller_wizard' ('Driver: ' + $title) ([pscustomobject]@{ Type = 'driver'; Name = $hit.Driver; Title = $title; Backup = $dir })) }
    Show-WrtpOk 'The driver was removed.'
    if ($code -ne 0) { return $WrtpRestart }
    return $WrtpDone
}

# ------------------------------------------------------------------
# User accounts
#   No tool may leave the PC without a usable administrator, or lock out the
#   person who is using it.
# ------------------------------------------------------------------
$WrtpAdmins = 'S-1-5-32-544'; $WrtpUsers = 'S-1-5-32-545'
$WrtpNameRule = 'A name has 1 to 20 characters, without " / \ [ ] : ; | = , + * ? < > @ %'
$WrtpHideKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon\SpecialAccounts\UserList'
function Get-WrtpAdminSids {
    # Read through ADSI: Get-LocalGroupMember stops when a deleted account is still in the group
    $g = [ADSI]('WinNT://./' + (Get-LocalGroup -SID $WrtpAdmins).Name + ',group')
    return @(@($g.Invoke('Members')) | ForEach-Object {
        $raw = $_.GetType().InvokeMember('objectSid', 'GetProperty', $null, $_, $null)
        (New-Object Security.Principal.SecurityIdentifier([byte[]]$raw, 0)).Value
    })
}
function Get-WrtpAccounts {
    $admins = @(Get-WrtpAdminSids); $me = Get-WrtpUserSid
    return @(Get-LocalUser -ErrorAction Stop | ForEach-Object {
        $sid = $_.SID.Value
        [pscustomobject]@{
            Name = [string]$_.Name; FullName = [string]$_.FullName; Sid = $sid; Enabled = [bool]$_.Enabled; Admin = ($admins -contains $sid); Me = ($sid -eq $me)
            BuiltIn = ($sid -match '-(500|501|503|504)$'); Online = ([string]$_.PrincipalSource -eq 'MicrosoftAccount')
            Hidden = ((Get-WrtpReg $WrtpHideKey ([string]$_.Name)).Text -eq '0')
        }
    })
}
function Select-WrtpAccount([string]$prompt, [scriptblock]$filter = { $true }) {
    $list = @(Get-WrtpAccounts | Where-Object $filter)
    if ($list.Count -eq 0) { Show-WrtpInfo 'There is no account for this.'; return $null }
    for ($i = 0; $i -lt $list.Count; $i++) {
        $a = $list[$i]; $n = @()
        if ($a.Me) { $n += 'you' }; if ($a.Admin) { $n += 'administrator' }; if (-not $a.Enabled) { $n += 'off' }; if ($a.Hidden) { $n += 'hidden' }; if ($a.Online) { $n += 'Microsoft account' }
        $t = $a.Name; if ($a.FullName -and $a.FullName -ne $a.Name) { $t += ' (' + $a.FullName + ')' }
        if ($n.Count -gt 0) { $t += '  -  ' + ($n -join ', ') }
        Show-WrtpInfo ('[{0}] {1}' -f ($i + 1), $t)
    }
    $c = Read-WrtpChoice $prompt @(1..$list.Count | ForEach-Object { [string]$_ })
    if (-not $c) { return $null }
    return $list[[int]$c - 1]
}
# Is there another administrator who can sign in?
function Test-WrtpOtherAdmin([string]$sid) {
    return (@(Get-WrtpAccounts | Where-Object { $_.Admin -and $_.Enabled -and $_.Sid -ne $sid }).Count -gt 0)
}
function Test-WrtpAccountName([string]$name) {
    if ($name.Length -lt 1 -or $name.Length -gt 20 -or $name -match '["/\\\[\]:;|=,+*?<>@%]' -or $name -match '^[. ]+$') { return $false }
    return ($name -ne $env:COMPUTERNAME)
}
function Read-WrtpPassword {
    $a = Read-Host 'New password (Enter = no password)' -AsSecureString
    if ($a.Length -eq 0) { return $null }
    $b = Read-Host 'The same password again' -AsSecureString
    $x = (New-Object Management.Automation.PSCredential 'x', $a).GetNetworkCredential().Password
    $y = ''; if ($b.Length -gt 0) { $y = (New-Object Management.Automation.PSCredential 'x', $b).GetNetworkCredential().Password }
    if ($x -cne $y) { throw 'The two passwords are not the same. Nothing was changed.' }
    return $a
}
function Invoke-WrtpAddUser {
    Show-WrtpTitle 'Add a user account'
    $name = Read-WrtpLine 'Name of the new account (0 = cancel)'
    if ($name -eq '' -or $name -eq '0') { return (Stop-WrtpTool) }
    if (-not (Test-WrtpAccountName $name)) { Show-WrtpBad $WrtpNameRule; return $WrtpCancelled }
    if (@(Get-WrtpAccounts | Where-Object { $_.Name -eq $name }).Count -gt 0) { Show-WrtpBad 'An account with this name exists already.'; return $WrtpCancelled }
    $pw = Read-WrtpPassword
    if ($pw) { $u = New-LocalUser -Name $name -Password $pw -ErrorAction Stop } else { $u = New-LocalUser -Name $name -NoPassword -ErrorAction Stop }
    try { Add-LocalGroupMember -SID $WrtpUsers -Member $u -ErrorAction Stop }
    catch { if ($_.FullyQualifiedErrorId -notlike 'MemberExists*') { Remove-LocalUser -SID $u.SID -ErrorAction SilentlyContinue; throw } }
    Show-WrtpOk ('The account ' + $name + ' was created as a standard user.'); return $WrtpDone
}
function Invoke-WrtpDeleteUser {
    Show-WrtpTitle 'Delete a user account'
    $a = Select-WrtpAccount 'Number of the account' { -not $_.BuiltIn -and -not $_.Me }
    if (-not $a) { return (Stop-WrtpTool) }
    if ($a.Admin -and -not (Test-WrtpOtherAdmin $a.Sid)) { Show-WrtpBad 'This is the last administrator. Make another account an administrator first.'; return $WrtpFailed }
    Show-WrtpWarn 'The account cannot be brought back. Its files stay in C:\Users, where only an administrator can open them.'
    if ((Read-WrtpLine ('Type the name ' + $a.Name + ' to delete it, or press Enter to cancel')) -cne $a.Name) { return (Stop-WrtpTool) }
    Remove-LocalUser -SID $a.Sid -ErrorAction Stop
    Show-WrtpOk ('The account ' + $a.Name + ' was deleted.'); return $WrtpDone
}
function Invoke-WrtpRenameUser {
    Show-WrtpTitle 'Rename a user account'
    Show-WrtpInfo 'Changes the name for signing in. The folder in C:\Users keeps its name.'
    $a = Select-WrtpAccount 'Number of the account'
    if (-not $a) { return (Stop-WrtpTool) }
    $name = Read-WrtpLine 'New name (0 = cancel)'
    if ($name -eq '' -or $name -eq '0') { return (Stop-WrtpTool) }
    if (-not (Test-WrtpAccountName $name)) { Show-WrtpBad $WrtpNameRule; return $WrtpCancelled }
    if (@(Get-WrtpAccounts | Where-Object { $_.Name -eq $name -and $_.Sid -ne $a.Sid }).Count -gt 0) { Show-WrtpBad 'Another account has this name already.'; return $WrtpCancelled }
    Rename-LocalUser -SID $a.Sid -NewName $name -ErrorAction Stop
    if ($a.Hidden) {
        Remove-WrtpReg $WrtpHideKey $a.Name; Set-WrtpReg $WrtpHideKey $name 'DWord' '0'
        # The undo entry has to follow the account
        foreach ($e in @(Get-WrtpChanges | Where-Object { $_.Tool -eq 'hide_account' -and @($_.Items)[0].Name -eq $a.Name })) {
            @($e.Items)[0].Name = $name; $e.Title = 'Hidden account: ' + $name; Save-WrtpChange $e
        }
    }
    Show-WrtpOk ($a.Name + ' is now ' + $name + '.'); return $WrtpDone
}
function Invoke-WrtpChangePassword {
    Show-WrtpTitle 'Change the password of an account'
    $a = Select-WrtpAccount 'Number of the account'
    if (-not $a) { return (Stop-WrtpTool) }
    if ($a.Online) { Show-WrtpBad 'This is a Microsoft account. Change its password at account.microsoft.com'; return $WrtpFailed }
    Show-WrtpWarn 'The account loses its encrypted files and the passwords saved in Windows. If you know the old password, use Ctrl+Alt+Del > Change a password.'
    if (-not (Confirm-Wrtp ('Change the password of ' + $a.Name + '?') -Always)) { return (Stop-WrtpTool) }
    $pw = Read-WrtpPassword
    if (-not $pw) {
        if (-not (Confirm-Wrtp ('No password was typed. Remove the password of ' + $a.Name + '? Then anyone at this PC can open the account.') -Always)) { return (Stop-WrtpTool) }
        $pw = New-Object Security.SecureString
    }
    Set-LocalUser -SID $a.Sid -Password $pw -ErrorAction Stop
    if ($pw.Length -eq 0) { Show-WrtpOk ('The password of ' + $a.Name + ' was removed.') } else { Show-WrtpOk ('The password of ' + $a.Name + ' was changed.') }
    return $WrtpDone
}
function Invoke-WrtpGrantAdmin {
    Show-WrtpTitle 'Make an account an administrator'
    $a = Select-WrtpAccount 'Number of the account' { -not $_.Admin -and -not $_.BuiltIn }
    if (-not $a) { return (Stop-WrtpTool) }
    if (-not (Confirm-Wrtp ($a.Name + ' will be able to change everything on this PC. Go on?') -Always)) { return (Stop-WrtpTool) }
    Add-LocalGroupMember -SID $WrtpAdmins -Member $a.Sid -ErrorAction Stop
    Show-WrtpOk ($a.Name + ' is an administrator after the next sign-in.'); return $WrtpDone
}
function Invoke-WrtpRevokeAdmin {
    Show-WrtpTitle 'Make an administrator a standard user'
    $a = Select-WrtpAccount 'Number of the account' { $_.Admin -and -not $_.BuiltIn }
    if (-not $a) { return (Stop-WrtpTool) }
    if (-not (Test-WrtpOtherAdmin $a.Sid)) { Show-WrtpBad 'This is the last administrator who can sign in. Make another account an administrator first.'; return $WrtpFailed }
    if (-not (Confirm-Wrtp ('Take the administrator rights from ' + $a.Name + '?') -Always)) { return (Stop-WrtpTool) }
    Remove-LocalGroupMember -SID $WrtpAdmins -Member $a.Sid -ErrorAction Stop
    Show-WrtpOk ($a.Name + ' is a standard user after the next sign-in.'); return $WrtpDone
}
function Invoke-WrtpHideUser {
    Show-WrtpTitle 'Hide an account on the sign-in screen'
    $a = Select-WrtpAccount 'Number of the account' { $_.Enabled -and -not $_.Hidden -and -not $_.Me }
    if (-not $a) { return (Stop-WrtpTool) }
    Show-WrtpInfo 'A hidden account cannot sign in from the list any more. It still works for "Run as administrator".'
    if (-not (Confirm-Wrtp ('Hide ' + $a.Name + '?') -Always)) { return (Stop-WrtpTool) }
    $i = New-WrtpChangeItem (New-WrtpWant $WrtpHideKey $a.Name 'DWord' '0' $null)
    Save-WrtpChange (New-WrtpEntry 'hide_account' ('Hidden account: ' + $a.Name) $i)
    Set-WrtpChangeItem $i
    Show-WrtpOk ($a.Name + ' is hidden.'); return $WrtpDone
}
function Invoke-WrtpUnhideUser {
    Show-WrtpTitle 'Show a hidden account again'
    $a = Select-WrtpAccount 'Number of the account' { $_.Hidden }
    if (-not $a) { return (Stop-WrtpTool) }
    Remove-WrtpReg $WrtpHideKey $a.Name
    foreach ($e in @(Get-WrtpChanges | Where-Object { $_.Tool -eq 'hide_account' -and @($_.Items)[0].Name -eq $a.Name })) { Remove-WrtpChange $e.Id }
    Show-WrtpOk ($a.Name + ' is on the sign-in screen again.'); return $WrtpDone
}
function Set-WrtpAccountState($a, [bool]$on) {
    if ($on) { Enable-LocalUser -SID $a.Sid -ErrorAction Stop; Show-WrtpOk ($a.Name + ' can sign in again.'); return $WrtpDone }
    if ($a.Me) { Show-WrtpBad 'You are signed in with this account. Nothing was changed.'; return $WrtpFailed }
    if ($a.Admin -and -not (Test-WrtpOtherAdmin $a.Sid)) { Show-WrtpBad 'This is the last administrator who can sign in. Nothing was changed.'; return $WrtpFailed }
    Disable-LocalUser -SID $a.Sid -ErrorAction Stop
    Show-WrtpOk ($a.Name + ' cannot sign in any more. The files of the account are not touched.'); return $WrtpDone
}
function Invoke-WrtpToggleUser {
    Show-WrtpTitle 'Turn an account off or on'
    $a = Select-WrtpAccount 'Number of the account' { -not $_.BuiltIn }
    if (-not $a) { return (Stop-WrtpTool) }
    $q = 'Turn ' + $a.Name + ' on?'; if ($a.Enabled) { $q = 'Turn ' + $a.Name + ' off? Nobody can sign in with it then.' }
    if (-not (Confirm-Wrtp $q -Always)) { return (Stop-WrtpTool) }
    return (Set-WrtpAccountState $a (-not $a.Enabled))
}
function Invoke-WrtpBuiltinAdmin {
    Show-WrtpTitle 'Built-in Administrator'
    $a = Get-WrtpAccounts | Where-Object { $_.Sid -match '-500$' } | Select-Object -First 1
    if (-not $a) { Show-WrtpBad 'The account was not found.'; return $WrtpFailed }
    if ($a.Enabled) {
        if (-not (Confirm-Wrtp ('The account ' + $a.Name + ' is on. Turn it off?') -Always)) { return (Stop-WrtpTool) }
        return (Set-WrtpAccountState $a $false)
    }
    Show-WrtpWarn ('The account ' + $a.Name + ' is off. It has no limits at all, and usually no password.')
    if (-not (Confirm-Wrtp 'Turn it on? Use it only for a repair and turn it off afterwards.' -Always)) { return (Stop-WrtpTool) }
    $r = Set-WrtpAccountState $a $true
    Show-WrtpInfo 'Set a password for it now with "Change Password".'
    return $r
}
function Invoke-WrtpUserInfo {
    Show-WrtpTitle 'Details of an account'
    $a = Select-WrtpAccount 'Number of the account'
    if (-not $a) { return $WrtpSeen }
    Write-WrtpLine
    Write-WrtpLine (Invoke-WrtpNative 'net.exe' @('user', $a.Name)).Output
    return $WrtpSeen
}

# ------------------------------------------------------------------
# Tweaks
# ------------------------------------------------------------------
$WrtpAfterText = @{ signout = 'Sign out and in again to see it.'; restart = 'Restart the PC to see it.' }
function Complete-WrtpTweak([string[]]$after) {
    if ($after -contains 'explorer') {
        Show-WrtpInfo 'Explorer has to start again to show it. Open folders close, and files that are being copied stop.'
        if (Confirm-Wrtp 'Restart Explorer now?' -Always) { [void](Restart-WrtpExplorer) } else { Show-WrtpInfo $WrtpAfterText.signout; return }
    }
    if ($after -contains 'restart') { Show-WrtpInfo $WrtpAfterText.restart } elseif ($after -contains 'signout') { Show-WrtpInfo $WrtpAfterText.signout }
}
function Show-WrtpTweakResult([string]$title, $r, [string]$done, [string]$already) {
    foreach ($m in $r.Messages) { Show-WrtpInfo $m }
    switch ($r.State) {
        'done'    { Show-WrtpOk ($title + ': ' + $done); return $WrtpDone }
        'already' { Show-WrtpOk ($title + ': ' + $already); return $WrtpSeen }
        'partly'  { Show-WrtpWarn ($title + ': only partly ' + $done); return $WrtpPartly }
    }
    Show-WrtpBad ($title + ': could not be changed.'); return $WrtpFailed
}
# Turns a tweak on, or offers to turn it off when it is on already
function Invoke-WrtpTweak([string]$name) {
    $t = $WrtpTweaks[$name]
    Show-WrtpTitle $t.Title
    if (Test-WrtpTweak $name) {
        Show-WrtpInfo 'This tweak is on.'
        if (-not (Confirm-Wrtp 'Turn it off and put the earlier setting back?' -Always)) { return (Stop-WrtpTool) }
        $r = Undo-WrtpTweak $name
        $c = Show-WrtpTweakResult $t.Title $r 'turned off.' 'is off.'
    } else {
        if (-not $t.Safe -and -not (Confirm-Wrtp 'Turn it on?')) { return (Stop-WrtpTool) }
        $r = Set-WrtpTweak $name
        $c = Show-WrtpTweakResult $t.Title $r 'turned on.' 'is on already.'
    }
    if ($r.After) { Complete-WrtpTweak @($r.After) }
    return $c
}
function Test-WrtpTweakTouched([string]$name) {
    if (@(Get-WrtpChanges | Where-Object { $_.Tool -eq $name }).Count -gt 0) { return $true }
    return (Test-WrtpTweak $name)
}
function Invoke-WrtpAllTweaks {
    Show-WrtpTitle 'Apply all Safe tweaks'
    $list = @($WrtpTweaks.Keys | Where-Object { $WrtpTweaks[$_].Safe })
    $list | ForEach-Object { Show-WrtpInfo ('- ' + $WrtpTweaks[$_].Title) }
    Show-WrtpInfo 'Memory integrity, hibernation, SysMain and Windows Update are not touched.'
    if (-not (Confirm-Wrtp 'Turn all of them on?')) { return (Stop-WrtpTool) }
    $good = 0; $bad = 0; $after = @()
    foreach ($n in $list) {
        $r = Set-WrtpTweak $n
        if ((Show-WrtpTweakResult $WrtpTweaks[$n].Title $r 'turned on.' 'is on already.') -in $WrtpDone, $WrtpSeen) { $good++ } else { $bad++ }
        if ($r.After) { $after += $r.After }
    }
    Complete-WrtpTweak $after
    return (Get-WrtpOutcome $good $bad)
}
function Invoke-WrtpUndoTweaks {
    Show-WrtpTitle 'Turn all tweaks off'
    $list = @($WrtpTweaks.Keys | Where-Object { $_ -like 'tweak_*' -and (Test-WrtpTweakTouched $_) })
    # "Apply all" of versions up to 2.2 turned Memory Integrity off without saying so. Turning it on is left to the
    # person, because Windows then checks first that no driver of this PC stands against it.
    if ($list -notcontains 'tweak_vbs' -and (Get-WrtpReg ($WrtpDeviceGuard + '\Scenarios\HypervisorEnforcedCodeIntegrity') 'Enabled').Text -eq '0') {
        Show-WrtpWarn 'Memory Integrity is off. To turn it on: Windows Security > Device security > Core isolation.'
    }
    if ($list.Count -eq 0) { Show-WrtpOk 'No tweak is on.'; return $WrtpSeen }
    $list | ForEach-Object { Show-WrtpInfo ('- ' + $WrtpTweaks[$_].Title) }
    Show-WrtpInfo 'Each one gets its earlier setting back. If that is not known, it gets the setting of a new Windows.'
    if (-not (Confirm-Wrtp 'Turn all of them off?')) { return (Stop-WrtpTool) }
    $good = 0; $bad = 0; $after = @()
    foreach ($n in $list) {
        $r = Undo-WrtpTweak $n
        if ((Show-WrtpTweakResult $WrtpTweaks[$n].Title $r 'turned off.' 'is off.') -in $WrtpDone, $WrtpSeen) { $good++ } else { $bad++ }
        if ($r.After) { $after += $r.After }
    }
    Complete-WrtpTweak $after
    return (Get-WrtpOutcome $good $bad)
}
function Invoke-WrtpBalanced {
    Show-WrtpTitle 'Balanced power plan'
    Reset-WrtpPowerPlan
    Show-WrtpOk 'The Balanced plan is on, and plans that WinRTP added were removed.'; return $WrtpDone
}
function Invoke-WrtpTelemetryBack {
    Show-WrtpTitle 'Put the telemetry settings back'
    return (Show-WrtpTweakResult 'Telemetry' (Undo-WrtpTweak 'disable_telemetry') 'the earlier settings are back.' 'was not changed by WinRTP.')
}
function Invoke-WrtpOwnership([bool]$on) {
    Show-WrtpTitle 'Take Ownership in the right-click menu'
    if ($on) {
        if (-not (Confirm-Wrtp 'Add it? Use it only on your own files: on Windows folders it can break Windows.')) { return (Stop-WrtpTool) }
        return (Show-WrtpTweakResult 'Take Ownership' (Set-WrtpTweak 'take_ownership') 'added.' 'is there already.')
    }
    return (Show-WrtpTweakResult 'Take Ownership' (Undo-WrtpTweak 'take_ownership') 'removed.' 'is not there.')
}

# ------------------------------------------------------------------
# Undo list for the classic menu
# ------------------------------------------------------------------
function Show-WrtpUndoResult($r) {
    foreach ($m in $r.Messages) { Show-WrtpInfo $m }
    if ($r.Failed -gt 0) { Show-WrtpBad 'Some settings could not be put back. They stay in the list.'; return (Get-WrtpOutcome $r.Restored $r.Failed) }
    if ($r.Restored -eq 0) { Show-WrtpWarn 'Nothing was put back.'; return $WrtpSeen }
    Show-WrtpOk 'The earlier settings are back.'; return $WrtpDone
}
function Invoke-WrtpUndoMenu {
    Show-WrtpTitle 'Undo a change'
    $all = @(Get-WrtpChanges); [array]::Reverse($all)
    foreach ($f in Get-WrtpDamagedLists) { Show-WrtpWarn ('An earlier list could not be read and was put aside: ' + $f) }
    if ($all.Count -eq 0) { Show-WrtpInfo 'WinRTP has made no change that can be undone.'; return $WrtpSeen }
    for ($i = 0; $i -lt $all.Count; $i++) { Show-WrtpInfo ('[{0}] {1}   {2}' -f ($i + 1), ([string]$all[$i].Time).Replace('T', ' '), $all[$i].Title) }
    $c = Read-WrtpChoice 'Number of the change to undo' @(1..$all.Count | ForEach-Object { [string]$_ })
    if (-not $c) { return (Stop-WrtpTool) }
    return (Show-WrtpUndoResult (Undo-WrtpChange $all[[int]$c - 1]))
}

# ------------------------------------------------------------------
# Looking only: blue screens and the Windows key of this PC
# ------------------------------------------------------------------
$WrtpStopCodes = @{
    '0A' = 'IRQL_NOT_LESS_OR_EQUAL|a driver'; '1A' = 'MEMORY_MANAGEMENT|the memory (RAM)'; '1E' = 'KMODE_EXCEPTION_NOT_HANDLED|a driver'; '24' = 'NTFS_FILE_SYSTEM|the disk'
    '3B' = 'SYSTEM_SERVICE_EXCEPTION|a driver'; '50' = 'PAGE_FAULT_IN_NONPAGED_AREA|a driver or the memory (RAM)'; '7A' = 'KERNEL_DATA_INPAGE_ERROR|the disk'
    '7E' = 'SYSTEM_THREAD_EXCEPTION_NOT_HANDLED|a driver'; '9F' = 'DRIVER_POWER_STATE_FAILURE|a driver'; 'D1' = 'DRIVER_IRQL_NOT_LESS_OR_EQUAL|a driver, often network'
    'EF' = 'CRITICAL_PROCESS_DIED|Windows files or the disk'; 'F4' = 'CRITICAL_OBJECT_TERMINATION|the disk'; '116' = 'VIDEO_TDR_FAILURE|the graphics driver or card'
    '124' = 'WHEA_UNCORRECTABLE_ERROR|the hardware'; '133' = 'DPC_WATCHDOG_VIOLATION|a driver'; '139' = 'KERNEL_SECURITY_CHECK_FAILURE|a driver'
}
function Get-WrtpStopCode([string]$text) {
    if ($text -notmatch '0x([0-9a-fA-F]{8,16})') { return $null }
    $n = [Convert]::ToUInt64($Matches[1], 16)
    $r = [pscustomobject]@{ Code = ('0x' + $n.ToString('X8')); Name = ''; Look = '' }
    $hit = $WrtpStopCodes[$n.ToString('X2')]
    if ($hit) { $r.Name, $r.Look = $hit -split '\|' }
    return $r
}
function Get-WrtpCrash {
    try { return @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001 } -MaxEvents 5 -ErrorAction Stop) }
    catch { if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') { return @() }; throw }
}
function Invoke-WrtpBlueScreens {
    Show-WrtpTitle 'Blue screens of this PC'
    $all = @(Get-WrtpCrash)
    if ($all.Count -eq 0) { Show-WrtpOk 'No blue screen is in the event log. The log may have been cleared.'; return $WrtpSeen }
    foreach ($e in $all) {
        $c = Get-WrtpStopCode ([string]$e.Properties[0].Value)
        if (-not $c) { continue }
        Show-WrtpWarn ($e.TimeCreated.ToString('yyyy-MM-dd HH:mm', [Globalization.CultureInfo]::InvariantCulture) + '   ' + $c.Code + '   ' + $c.Name)
        if ($c.Look) { Show-WrtpInfo ('Usually caused by ' + $c.Look + '.') }
    }
    Write-WrtpLine
    Show-WrtpInfo 'For a driver: "Smart Driver Install". For the disk: "Check a drive for errors". For the memory: "Windows Memory Diagnostic".'
    return $WrtpSeen
}
function Invoke-WrtpOemKey {
    Show-WrtpTitle 'Windows key of this PC'
    $key = [string](Get-CimInstance SoftwareLicensingService -ErrorAction Stop).OA3xOriginalProductKey
    if (-not $key) { Show-WrtpInfo 'There is no key in the BIOS of this PC. Windows may use a digital licence or a key that was typed in.'; return $WrtpSeen }
    Show-WrtpOk $key
    Show-WrtpInfo 'Keep it private: whoever has it can use it.'
    if (-not (Confirm-Wrtp 'Save it to a text file on your Desktop?' -Always)) { return $WrtpSeen }
    $file = Join-Path (Get-WrtpDesktop) 'Windows_OEM_Key.txt'
    [IO.File]::WriteAllText($file, $key)
    Show-WrtpOk ('Saved: ' + $file); return $WrtpDone
}

# ------------------------------------------------------------------
# Winget, which installs and updates programs
# ------------------------------------------------------------------
function Test-WrtpWinget { return ((Get-WrtpWinget) -ne '') }
function Get-WrtpDownload([string]$url, [string]$file) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $old = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'
    try { Invoke-WebRequest -Uri $url -OutFile $file -UseBasicParsing -TimeoutSec 900 -ErrorAction Stop } finally { $ProgressPreference = $old }
}
function Invoke-WrtpGetWinget {
    if (Test-WrtpWinget) { return $WrtpDone }
    Show-WrtpTitle 'Winget (App Installer) is missing'
    Show-WrtpStep 'Looking for the copy that came with Windows...'
    try { Add-AppxPackage -RegisterByFamilyName -MainPackage 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe' -ErrorAction Stop } catch { Show-WrtpInfo 'Windows has no copy.' }
    if (Test-WrtpWinget) { Show-WrtpOk 'Winget is ready.'; return $WrtpDone }
    if (-not (Confirm-Wrtp 'Download it from Microsoft (about 300 MB)?' -Always)) { return (Stop-WrtpTool) }
    $dir = Join-Path (Get-WrtpPrivateFolder 'Private') ([guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    try {
        Show-WrtpStep 'Downloading. This can take several minutes...'
        Get-WrtpDownload 'https://github.com/microsoft/winget-cli/releases/latest/download/DesktopAppInstaller_Dependencies.zip' (Join-Path $dir 'needs.zip')
        Get-WrtpDownload 'https://aka.ms/getwinget' (Join-Path $dir 'winget.msixbundle')
        Expand-Archive -LiteralPath (Join-Path $dir 'needs.zip') -DestinationPath (Join-Path $dir 'needs')
        $cpu = @{ AMD64 = 'x64'; ARM64 = 'arm64'; x86 = 'x86' }[[string]$env:PROCESSOR_ARCHITECTURE]
        $needs = @(Get-ChildItem -LiteralPath (Join-Path $dir ('needs\' + $cpu)) -Filter '*.appx' | ForEach-Object { $_.FullName })
        # Windows checks the signature of a package itself and refuses one that was changed
        Add-AppxPackage -Path (Join-Path $dir 'winget.msixbundle') -DependencyPath $needs -ErrorAction Stop
    } catch { Show-WrtpBad ('It could not be installed: ' + $_.Exception.Message) }
    finally { Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue }
    if (Test-WrtpWinget) { Show-WrtpOk 'Winget is ready.'; return $WrtpDone }
    Show-WrtpInfo 'Open the Microsoft Store, install "App Installer", then try again.'
    return $WrtpFailed
}

# ------------------------------------------------------------------
# Which function belongs to which tool
# ------------------------------------------------------------------
$WrtpActions = @{
    create_restore_point = { Invoke-WrtpCreateRestorePoint }
    quick_optimize = { Invoke-WrtpQuickOptimize }; dism = { Invoke-WrtpDismTool }; sfc = { Invoke-WrtpSfcTool }
    clean = { Invoke-WrtpClean }; clean_dumps = { Invoke-WrtpCleanDumps }; clear_gpu_cache = { Invoke-WrtpCleanGpu }; clean_gamers_cache = { Invoke-WrtpCleanGames }
    comp_cleanup = { Invoke-WrtpCompCleanup }; clean_updates = { Invoke-WrtpRemoveWindowsOld }; clean_events = { Invoke-WrtpClearEvents }; clean_delivery = { Invoke-WrtpClearDelivery }
    rammap_optimizer = { Invoke-WrtpRam }; internet = { Invoke-WrtpInternet }; change_dns = { Invoke-WrtpDns }; wifi_pwd = { Invoke-WrtpWifi }
    fw_block = { Invoke-WrtpBlockApp }; fw_unblock = { Invoke-WrtpUnblockApp }
    chkdsk = { Invoke-WrtpChkdsk }; cancelchk = { Invoke-WrtpCancelCheck }; defrag = { Invoke-WrtpDefrag }; disk_speed = { Invoke-WrtpDiskSpeed }
    secure_wipe = { Invoke-WrtpWipe }; usb_rescue = { Invoke-WrtpUsbRescue }; write_protect_fix = { Invoke-WrtpWriteProtect }; full_system_backup = { Invoke-WrtpBackup }
    shutdown = { Invoke-WrtpShutdown }; cancelshutdown = { Invoke-WrtpCancelShutdown }; bios = { Invoke-WrtpBios }; safemode = { Invoke-WrtpSafeMode }; normalmode = { Invoke-WrtpNormalMode }
    enable_updates = { Invoke-WrtpEnableUpdates }; winupdate = { Invoke-WrtpWinUpdate }
    store_apps = { Invoke-WrtpStoreApps }; icons_thumbs = { Invoke-WrtpIcons }; taskbar_search = { Invoke-WrtpTaskbar }; fix_audio = { Invoke-WrtpAudio }
    fix_bluetooth = { Invoke-WrtpBluetooth }; fix_printer = { Invoke-WrtpPrinter }; restart_services = { Invoke-WrtpCoreServices }
    quickscan = { Invoke-WrtpScan 'Quick virus scan (Microsoft Defender)' '1' }; fullscan = { Invoke-WrtpScan 'Full virus scan (Microsoft Defender)' '2' }
    offlinescan = { Invoke-WrtpOfflineScan }; clear_defender_history = { Invoke-WrtpDefenderHistory }; fix_defender = { Invoke-WrtpFixDefender }
    firewall_reset = { Invoke-WrtpFirewallReset }; reset_hosts = { Invoke-WrtpResetHosts }
    debloat = { Invoke-WrtpDebloat }; backup_drivers = { Invoke-WrtpBackupDrivers }; restore_drivers = { Invoke-WrtpRestoreDrivers }; drivers_uninstaller_wizard = { Invoke-WrtpRemoveDriver }
    add_user = { Invoke-WrtpAddUser }; delete_user = { Invoke-WrtpDeleteUser }; rename_user = { Invoke-WrtpRenameUser }; change_password = { Invoke-WrtpChangePassword }
    grant_admin = { Invoke-WrtpGrantAdmin }; revoke_admin = { Invoke-WrtpRevokeAdmin }; hide_account = { Invoke-WrtpHideUser }; unhide_account = { Invoke-WrtpUnhideUser }
    toggle_user_status = { Invoke-WrtpToggleUser }; toggle_builtin_admin = { Invoke-WrtpBuiltinAdmin }; user_info = { Invoke-WrtpUserInfo }
    ultimate_perf = { Invoke-WrtpTweak 'tweak_power' }; restore_balanced = { Invoke-WrtpBalanced }
    disable_updates = { Invoke-WrtpTweak 'disable_updates' }; disable_telemetry = { Invoke-WrtpTweak 'disable_telemetry' }; enable_telemetry = { Invoke-WrtpTelemetryBack }
    tweak_all = { Invoke-WrtpAllTweaks }; tweak_restore = { Invoke-WrtpUndoTweaks }
    own_add = { Invoke-WrtpOwnership $true }; own_remove = { Invoke-WrtpOwnership $false }; undo = { Invoke-WrtpUndoMenu }
    bsod_analyzer = { Invoke-WrtpBlueScreens }; extract_oem_key = { Invoke-WrtpOemKey }; get_winget = { Invoke-WrtpGetWinget }
}
foreach ($n in @($WrtpTweaks.Keys | Where-Object { $_ -like 'tweak_*' })) { $WrtpActions[$n] = [scriptblock]::Create("Invoke-WrtpTweak '$n'") }

function Test-WrtpAdmin {
    return (New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Start-WrtpTool([string]$name) {
    if (-not $WrtpActions.ContainsKey($name)) { Show-WrtpBad ('Unknown tool: ' + $name); return $WrtpFailed }
    if (-not (Test-WrtpAdmin)) { Show-WrtpBad 'This tool needs administrator rights.'; return $WrtpFailed }
    # Asked now, because some tools close Explorer, and without it nobody can tell who is signed in
    [void](Get-WrtpUserSid)
    try { return [int](& $WrtpActions[$name] | Select-Object -Last 1) }
    catch { Show-WrtpBad ('Stopped: ' + $_.Exception.Message); return $WrtpFailed }
}

# Tests load this file with a dot and call the functions themselves
if ($MyInvocation.InvocationName -ne '.') { exit (Start-WrtpTool $Action) }
