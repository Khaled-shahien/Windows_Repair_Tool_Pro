<#
    WinRTP Technician Tools
    Created By Eng / Khaled Shahien

    -Action health-report   one-page PC health report (HTML on the Desktop)
    -Action startup         list startup programs and turn them on or off
    -Action speedtest       ping, packet loss, DNS time and download speed
    -Action bigfiles        the biggest files on a drive and the biggest folders
    -Action activation      Windows and Office license status (read only)
    -Action pause-updates   pause Windows Update for 1-5 weeks, or resume it
    -Action browser-cache   clear the cache of Chrome, Edge, Brave, Opera, Firefox
    -Action netinfo         IP, router, DNS, MAC, Wi-Fi details and public IP
#>
param(
    [ValidateSet('health-report', 'startup', 'speedtest', 'bigfiles', 'activation', 'pause-updates', 'browser-cache', 'netinfo')]
    [string]$Action = 'health-report'
)

# Modules of the Documents folder can be changed by every program, and this file runs as administrator
$env:PSModulePath = $PSHOME + '\Modules'
$ErrorActionPreference = 'Continue'
. (Join-Path (Split-Path -Parent $PSCommandPath) 'WinRTP-Core.ps1')
# 0 done, 1 failed, 2 cancelled, 4 partly done, 5 looked only, nothing was changed
$script:ExitCode = 5

function Write-Line([string]$t = '', [string]$c = 'Gray') { Write-Host $t -ForegroundColor $c }
function Write-Rule { Write-Line ('=' * 64) 'DarkCyan' }
function Write-Title([string]$t) { Write-Rule; Write-Line ('  ' + $t) 'Green'; Write-Rule }
function Read-Choice([string]$q) { Write-Host $q -ForegroundColor Yellow -NoNewline; Write-Host ' ' -NoNewline; return (Read-Host) }
function Format-Size([double]$b) {
    if ($b -ge 1TB) { return ('{0:N2} TB' -f ($b / 1TB)) }
    if ($b -ge 1GB) { return ('{0:N2} GB' -f ($b / 1GB)) }
    if ($b -ge 1MB) { return ('{0:N1} MB' -f ($b / 1MB)) }
    if ($b -ge 1KB) { return ('{0:N0} KB' -f ($b / 1KB)) }
    return ('{0:N0} B' -f $b)
}
# Gives an empty list on an error too, and remembers it: "nothing found" and "could not look" are not the same
$script:QFailed = $false
function Q($cls, $ns = 'root\cimv2', $filter = $null) {
    $script:QFailed = $false
    try {
        if ($filter) { return @(Get-CimInstance -ClassName $cls -Namespace $ns -Filter $filter -ErrorAction Stop) }
        return @(Get-CimInstance -ClassName $cls -Namespace $ns -ErrorAction Stop)
    } catch { $script:QFailed = $true; return @() }
}

# ==================================================================
# Windows / Office license status
# ==================================================================
$LicenseStatusText = @{ 0 = 'Not activated'; 1 = 'Activated'; 2 = 'Grace period (OOB)'; 3 = 'Grace period (OOT)'; 4 = 'Non-genuine grace'; 5 = 'Notification mode'; 6 = 'Extended grace' }
# The state that a program reports to Windows Security: the second byte is 0x10 or 0x11 while it is on
function Test-AntivirusOn($state) { return ((([int64]$state -shr 8) -band 0xF0) -eq 0x10) }
function Get-LicenseInfo {
    $out = @()
    $prods = Q SoftwareLicensingProduct 'root\cimv2' "PartialProductKey IS NOT NULL"
    foreach ($p in $prods) {
        $app = 'Other'
        if ($p.ApplicationID -eq '55c92734-d682-4d71-983e-d6ec3f16059f') { $app = 'Windows' }
        elseif ($p.ApplicationID -eq '0ff1ce15-a989-479d-af46-f275c6370663') { $app = 'Office' }
        $chan = ''
        if ([string]$p.Description -match 'RETAIL') { $chan = 'Retail' }
        elseif ([string]$p.Description -match 'OEM') { $chan = 'OEM' }
        elseif ([string]$p.Description -match 'VOLUME_KMSCLIENT') { $chan = 'Volume (KMS client)' }
        elseif ([string]$p.Description -match 'VOLUME_MAK') { $chan = 'Volume (MAK)' }
        elseif ([string]$p.Description -match 'TIMEBASED|SUBSCRIPTION') { $chan = 'Subscription' }
        $st = [int]$p.LicenseStatus
        $out += [pscustomobject]@{
            App = $app; Name = [string]$p.Name; Channel = $chan; Status = $st
            StatusText = $LicenseStatusText[$st]; Key5 = [string]$p.PartialProductKey
            GraceMin = [int]$p.GracePeriodRemaining; KmsHost = [string]$p.KeyManagementServiceMachine
        }
    }
    # Microsoft 365 / Click-to-Run Office often reports through ospp; also list installed Office
    return $out
}
function Show-Activation {
    Write-Title 'Windows & Office License Status'
    $lic = @(Get-LicenseInfo)
    if ($lic.Count -eq 0) { Write-Line 'No license information was found.' 'Yellow'; return }
    foreach ($l in ($lic | Sort-Object App)) {
        Write-Line ''
        Write-Line ($l.App + ':  ' + $l.Name) 'White'
        $col = 'Green'
        if ($l.Status -ne 1) { $col = 'Yellow' }
        if ($l.Status -eq 0 -or $l.Status -eq 4 -or $l.Status -eq 5) { $col = 'Red' }
        Write-Line ('  Status      : ' + $l.StatusText) $col
        if ($l.Channel) { Write-Line ('  License type: ' + $l.Channel) 'Gray' }
        Write-Line ('  Key ends in : ' + $l.Key5) 'Gray'
        if ($l.GraceMin -gt 0) {
            $days = [math]::Floor($l.GraceMin / 1440)
            if ($l.Channel -like 'Volume (KMS*') { Write-Line ('  Renews in   : ' + $days + ' day(s) (KMS activation lasts 180 days)') 'Gray' }
            else { Write-Line ('  Time left   : ' + $days + ' day(s)') 'Gray' }
        }
        if ($l.KmsHost) {
            Write-Line ('  KMS server  : ' + $l.KmsHost) 'Yellow'
            if ($l.KmsHost -notmatch '\.(local|lan|corp|internal)$' -and $l.KmsHost -notmatch '^(10|172|192)\.') {
                Write-Line '  Note: a public KMS server is not a genuine license unless it belongs to your organization.' 'DarkYellow'
            }
        }
    }
    $oa3 = (Q SoftwareLicensingService | Select-Object -First 1).OA3xOriginalProductKey
    Write-Line ''
    if ($oa3) { Write-Line ('A Windows key is stored in the BIOS of this PC (ends in ' + $oa3.Substring($oa3.Length - 5) + ').') 'Cyan' }
    else { Write-Line 'No Windows key is stored in the BIOS of this PC.' 'DarkGray' }
}

# ==================================================================
# Health report
# ==================================================================
function HtmlEnc([string]$s) { return [Net.WebUtility]::HtmlEncode($s) }
function Get-BatteryHealth {
    $r = $null
    try {
        $x = Join-Path (Get-WrtpFolder 'Temp') 'battery.xml'
        & powercfg.exe /batteryreport /xml /output $x | Out-Null
        [xml]$doc = Get-Content -LiteralPath $x -Raw
        $b = @($doc.BatteryReport.Batteries.Battery)[0]
        if ($b -and [double]$b.DesignCapacity -gt 0) {
            $h = [math]::Min(100, [math]::Round(100 * [double]$b.FullChargeCapacity / [double]$b.DesignCapacity))
            $r = [pscustomobject]@{ Health = $h; Design = [double]$b.DesignCapacity; Full = [double]$b.FullChargeCapacity; Cycles = [string]$b.CycleCount; Maker = [string]$b.Manufacturer }
        }
        Remove-Item -LiteralPath $x -Force -ErrorAction SilentlyContinue
    } catch { }
    return $r
}
# Personal settings are the ones of the person who is signed in, also when WinRTP runs with another administrator's password
function Get-RegItemPath([string]$path) {
    $r = Resolve-WrtpKey $path
    return ('Registry::' + $r.Root.Name + '\' + $r.Sub)
}
function Get-StartupItems {
    $items = @()
    $runKeys = @(
        @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run', 'Current user'),
        @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run', 'All users'),
        @('HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32', 'All users (32-bit)')
    )
    foreach ($rk in $runKeys) {
        $run = Get-RegItemPath $rk[0]
        if (-not (Test-Path -LiteralPath $run)) { continue }
        $k = Get-Item -LiteralPath $run
        foreach ($n in $k.GetValueNames()) {
            if (-not $n) { continue }
            $items += [pscustomobject]@{ Name = $n; Command = [string]$k.GetValue($n); Where = $rk[2]; ApprovedKey = (Get-RegItemPath $rk[1]); ValueName = $n }
        }
    }
    $folders = @(
        @((Join-Path (Get-WrtpUserFolder) 'AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Startup'), 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder', 'Startup folder (user)'),
        @([Environment]::GetFolderPath('CommonStartup'), 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder', 'Startup folder (all users)')
    )
    foreach ($f in $folders) {
        if (-not $f[0] -or -not (Test-Path -LiteralPath $f[0])) { continue }
        foreach ($file in Get-ChildItem -LiteralPath $f[0] -File -ErrorAction SilentlyContinue) {
            if ($file.Name -ieq 'desktop.ini') { continue }
            $items += [pscustomobject]@{ Name = $file.BaseName; Command = $file.FullName; Where = $f[2]; ApprovedKey = (Get-RegItemPath $f[1]); ValueName = $file.Name }
        }
    }
    foreach ($it in $items) {
        $on = $true
        try {
            if (Test-Path -LiteralPath $it.ApprovedKey) {
                $v = (Get-ItemProperty -LiteralPath $it.ApprovedKey -Name $it.ValueName -ErrorAction Stop).($it.ValueName)
                if ($v -is [byte[]] -and $v.Length -gt 0 -and ($v[0] -band 1)) { $on = $false }
            }
        } catch { }
        $it | Add-Member -NotePropertyName Enabled -NotePropertyValue $on -Force
    }
    return $items
}
function New-Item-Row([string]$k, [string]$v, [string]$state = '') {
    $cls = ''
    if ($state) { $cls = ' class="' + $state + '"' }
    return '<tr><td>' + (HtmlEnc $k) + '</td><td' + $cls + '>' + (HtmlEnc $v) + '</td></tr>'
}
function New-HealthReport {
    Write-Title 'PC Health Report'
    Write-Line 'Collecting information, this takes about a minute...' 'White'
    $warn = New-Object System.Collections.Generic.List[string]
    $bad = New-Object System.Collections.Generic.List[string]

    $cs = Q Win32_ComputerSystem | Select-Object -First 1
    $bios = Q Win32_BIOS | Select-Object -First 1
    $os = Q Win32_OperatingSystem | Select-Object -First 1
    $cpu = Q Win32_Processor | Select-Object -First 1
    $model = ([string]$cs.Model).Trim()
    $maker = ([string]$cs.Manufacturer).Trim()
    Write-Line '  [1/8] System' 'DarkGray'
    $sys = ''
    $sys += New-Item-Row 'Computer' (($maker + ' ' + $model).Trim())
    $sys += New-Item-Row 'Serial number' ([string]$bios.SerialNumber)
    $bd = ''
    try { $bd = Format-WrtpDate $bios.ReleaseDate 'yyyy-MM-dd' } catch { }
    $sys += New-Item-Row 'BIOS' (([string]$bios.SMBIOSBIOSVersion + '  ' + $bd).Trim())
    $sys += New-Item-Row 'Processor' (([string]$cpu.Name).Trim() + '  (' + $cpu.NumberOfCores + ' cores / ' + $cpu.NumberOfLogicalProcessors + ' threads)')
    $mods = Q Win32_PhysicalMemory
    $ramTxt = (Format-Size ([double]$cs.TotalPhysicalMemory))
    if ($mods.Count -gt 0) { $ramTxt += '  (' + (($mods | ForEach-Object { Format-Size ([double]$_.Capacity) }) -join ' + ') + ')' }
    $sys += New-Item-Row 'Memory' $ramTxt
    $sys += New-Item-Row 'Graphics' ((Q Win32_VideoController | ForEach-Object { [string]$_.Name }) -join ' + ')
    $inst = ''
    try { $inst = Format-WrtpDate $os.InstallDate 'yyyy-MM-dd' } catch { }
    $sys += New-Item-Row 'Windows' (([string]$os.Caption).Trim() + '  ' + [string]$os.Version + '  (installed ' + $inst + ')')
    try {
        $up = (Get-Date) - [datetime]$os.LastBootUpTime
        $sys += New-Item-Row 'Up time' ('{0} day(s) {1} hour(s)' -f $up.Days, $up.Hours)
        if ($up.TotalDays -gt 14) { $warn.Add('The PC has not been restarted for ' + $up.Days + ' days.') }
    } catch { }

    Write-Line '  [2/8] License' 'DarkGray'
    $lic = ''
    $allLic = @(Get-LicenseInfo | Where-Object { $_.App -ne 'Other' })
    foreach ($app in @($allLic | ForEach-Object { $_.App } | Select-Object -Unique)) {
        if (-not @($allLic | Where-Object { $_.App -eq $app -and $_.Status -eq 1 }).Count) { $bad.Add($app + ' is not activated.') }
    }
    foreach ($l in $allLic) {
        $st = 'ok'
        if ($l.Status -ne 1) { $st = 'warn' }
        if ($l.Status -eq 0 -or $l.Status -eq 4 -or $l.Status -eq 5) { $st = 'bad' }
        $txt = $l.StatusText
        if ($l.Channel) { $txt += '  -  ' + $l.Channel }
        $lic += New-Item-Row ($l.App + ': ' + $l.Name) $txt $st
    }
    if (-not $lic) { $lic = New-Item-Row 'License' 'No information' 'warn' }

    Write-Line '  [3/8] Storage' 'DarkGray'
    $sto = ''
    try {
        foreach ($d in @(Get-PhysicalDisk -ErrorAction Stop)) {
            $st = 'ok'
            if ([string]$d.HealthStatus -ne 'Healthy') { $st = 'bad'; $bad.Add('Drive ' + $d.FriendlyName + ' health: ' + $d.HealthStatus) }
            $extra = ''
            try {
                $rc = $d | Get-StorageReliabilityCounter -ErrorAction Stop
                if ($rc.Temperature) { $extra += '  ' + $rc.Temperature + ' C' }
                if ($null -ne $rc.Wear) { $extra += '  wear ' + $rc.Wear + '%'; if ($rc.Wear -ge 80) { $warn.Add('SSD ' + $d.FriendlyName + ' is ' + $rc.Wear + '% worn.') } }
            } catch { }
            $sto += New-Item-Row ([string]$d.FriendlyName) (([string]$d.MediaType + ' ' + [string]$d.BusType + '  ' + (Format-Size ([double]$d.Size)) + '  ' + [string]$d.HealthStatus + $extra)) $st
        }
    } catch { }
    foreach ($v in Q Win32_LogicalDisk 'root\cimv2' 'DriveType=3') {
        if (-not $v.Size) { continue }
        $pct = [math]::Round(100 * [double]$v.FreeSpace / [double]$v.Size)
        $st = 'ok'
        if ($pct -lt 15) { $st = 'warn'; $warn.Add('Drive ' + $v.DeviceID + ' has only ' + $pct + '% free space.') }
        if ($pct -lt 5) { $st = 'bad' }
        $sto += New-Item-Row ('Drive ' + $v.DeviceID + ' ' + [string]$v.VolumeName) ((Format-Size ([double]$v.FreeSpace)) + ' free of ' + (Format-Size ([double]$v.Size)) + '  (' + $pct + '%)') $st
    }

    Write-Line '  [4/8] Battery' 'DarkGray'
    $bat = ''
    if (Q Win32_Battery) {
        $bh = Get-BatteryHealth
        if ($bh) {
            $st = 'ok'
            if ($bh.Health -lt 80) { $st = 'warn'; $warn.Add('Battery health is ' + $bh.Health + '%.') }
            if ($bh.Health -lt 60) { $st = 'bad' }
            $bat += New-Item-Row 'Battery health' ([string]$bh.Health + '%  (' + ('{0:N0}' -f $bh.Full) + ' of ' + ('{0:N0}' -f $bh.Design) + ' mWh)') $st
            if ($bh.Cycles) { $bat += New-Item-Row 'Charge cycles' $bh.Cycles }
        } else { $bat += New-Item-Row 'Battery' 'Present (health could not be read)' 'warn' }
    } else { $bat += New-Item-Row 'Battery' 'No battery (desktop PC or battery missing)' }

    Write-Line '  [5/8] Security' 'DarkGray'
    $sec = ''
    $other = @(Q AntiVirusProduct 'root\SecurityCenter2' | Where-Object { [string]$_.displayName -notmatch 'Windows Defender|Microsoft Defender' })
    $otherOn = @($other | Where-Object { Test-AntivirusOn $_.productState } | ForEach-Object { [string]$_.displayName } | Select-Object -Unique)
    $otherOff = @($other | ForEach-Object { [string]$_.displayName } | Where-Object { $otherOn -notcontains $_ } | Select-Object -Unique)
    foreach ($n in $otherOn) { $sec += New-Item-Row 'Antivirus' $n 'ok' }
    foreach ($n in $otherOff) { $sec += New-Item-Row 'Antivirus' ($n + ' (installed, but turned off)') 'warn' }
    try {
        $mp = Get-MpComputerStatus -ErrorAction Stop
        if ($mp.RealTimeProtectionEnabled -and $mp.AntivirusSignatureAge -lt 65535) {
            $st = 'ok'
            if ($mp.AntivirusSignatureAge -gt 7) { $st = 'warn'; $warn.Add('Defender signatures are ' + $mp.AntivirusSignatureAge + ' days old.') }
            $sec += New-Item-Row 'Microsoft Defender' ('Real-time protection on,  signatures ' + $mp.AntivirusSignatureAge + ' day(s) old') $st
        } elseif ($otherOn.Count -gt 0) {
            $sec += New-Item-Row 'Microsoft Defender' ('Off (' + ($otherOn -join ', ') + ' is protecting this PC)') 'ok'
        } else {
            $sec += New-Item-Row 'Microsoft Defender' 'Real-time protection is off and no other antivirus is on' 'bad'
            $bad.Add('No antivirus is protecting this PC.')
        }
    } catch {
        if ($otherOn.Count -eq 0) { $sec += New-Item-Row 'Microsoft Defender' 'Could not be checked' 'warn' }
    }
    try {
        foreach ($fw in @(Get-NetFirewallProfile -ErrorAction Stop)) {
            $st = 'ok'
            if (-not $fw.Enabled) { $st = 'warn'; $warn.Add('Firewall is off for the ' + $fw.Name + ' profile.') }
            $sec += New-Item-Row ('Firewall (' + $fw.Name + ')') $(if ($fw.Enabled) { 'On' } else { 'Off' }) $st
        }
    } catch { }

    Write-Line '  [6/8] Drivers' 'DarkGray'
    $drv = ''
    $prob = @(Q Win32_PnPEntity 'root\cimv2' 'ConfigManagerErrorCode <> 0' | Where-Object { $_.ConfigManagerErrorCode -ne 22 -and $_.ConfigManagerErrorCode -ne 45 })
    if ($script:QFailed) { $drv += New-Item-Row 'Devices' 'Could not be checked' 'warn' }
    elseif ($prob.Count -eq 0) { $drv += New-Item-Row 'Devices' 'Every device has a working driver' 'ok' }
    else {
        $warn.Add($prob.Count.ToString() + ' device(s) need a driver (use the Driver Center).')
        foreach ($p in $prob) { $n = [string]$p.Name; if (-not $n) { $n = [string]$p.PNPDeviceID }; $drv += New-Item-Row $n ('Problem code ' + $p.ConfigManagerErrorCode) 'warn' }
    }

    Write-Line '  [7/8] Stability (last 30 days)' 'DarkGray'
    $stb = ''
    $since = (Get-Date).AddDays(-30)
    $bsod = 0; $power = 0; $appc = 0
    try { $bsod = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 1001; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; StartTime = $since } -ErrorAction Stop).Count } catch { }
    try { $power = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 41; ProviderName = 'Microsoft-Windows-Kernel-Power'; StartTime = $since } -ErrorAction Stop).Count } catch { }
    try { $appc = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000; ProviderName = 'Application Error'; StartTime = $since } -MaxEvents 500 -ErrorAction Stop).Count } catch { }
    $st = 'ok'; if ($bsod -gt 0) { $st = 'bad'; $bad.Add($bsod.ToString() + ' blue screen(s) in the last 30 days.') }
    $stb += New-Item-Row 'Blue screens (BSOD)' ([string]$bsod) $st
    $st = 'ok'; if ($power -gt 0) { $st = 'warn'; $warn.Add($power.ToString() + ' unexpected shutdown(s) in the last 30 days.') }
    $stb += New-Item-Row 'Unexpected shutdowns' ([string]$power) $st
    $st = 'ok'; if ($appc -gt 20) { $st = 'warn' }
    $stb += New-Item-Row 'Program crashes' ([string]$appc) $st

    Write-Line '  [8/8] Startup and updates' 'DarkGray'
    $oth = ''
    $su = @(Get-StartupItems)
    $on = @($su | Where-Object { $_.Enabled }).Count
    $st = 'ok'; if ($on -gt 12) { $st = 'warn'; $warn.Add($on.ToString() + ' programs start with Windows (use the Startup Manager).') }
    $oth += New-Item-Row 'Startup programs' ($on.ToString() + ' on, ' + ($su.Count - $on) + ' off') $st
    try {
        $hf = Get-HotFix -ErrorAction Stop | Where-Object { $_.InstalledOn } | Sort-Object InstalledOn -Descending | Select-Object -First 1
        if ($hf) {
            $age = [math]::Floor(((Get-Date) - [datetime]$hf.InstalledOn).TotalDays)
            $st = 'ok'; if ($age -gt 60) { $st = 'warn'; $warn.Add('The last Windows update was installed ' + $age + ' days ago.') }
            $oth += New-Item-Row 'Last Windows update' (Format-WrtpDate $hf.InstalledOn 'yyyy-MM-dd' + '  (' + $hf.HotFixID + ', ' + $age + ' days ago)') $st
        }
    } catch { }

    $score = 100 - (15 * $bad.Count) - (5 * $warn.Count)
    if ($score -lt 0) { $score = 0 }
    $scoreCls = 'ok'; if ($score -lt 85) { $scoreCls = 'warn' }; if ($score -lt 60) { $scoreCls = 'bad' }
    $sum = ''
    foreach ($x in $bad) { $sum += '<li class="bad">' + (HtmlEnc $x) + '</li>' }
    foreach ($x in $warn) { $sum += '<li class="warn">' + (HtmlEnc $x) + '</li>' }
    if (-not $sum) { $sum = '<li class="ok">No problems found.</li>' }

    $sections = @(@('System', $sys), @('Windows & Office license', $lic), @('Storage', $sto), @('Battery', $bat), @('Security', $sec), @('Drivers', $drv), @('Stability (last 30 days)', $stb), @('Startup & updates', $oth))
    $body = ''
    foreach ($s in $sections) { $body += '<h2>' + (HtmlEnc $s[0]) + '</h2><table>' + $s[1] + '</table>' }
    $when = Format-WrtpDate (Get-Date)
    $html = '<!DOCTYPE html><html><head><meta charset="utf-8"><title>PC Health Report - ' + (HtmlEnc $model) + '</title><style>' +
    'body{font-family:Segoe UI,Tahoma,sans-serif;background:#0e1120;color:#e6e9f5;margin:0;padding:32px;max-width:1000px}' +
    'h1{margin:0}h2{margin:28px 0 8px;font-size:17px;color:#9db0ff}p{color:#8790b0;margin:4px 0}' +
    'table{border-collapse:collapse;width:100%}td{border-bottom:1px solid #232a48;padding:8px 10px;vertical-align:top}td:first-child{color:#8790b0;width:34%}' +
    '.ok{color:#34d399}.warn{color:#fbbf24}.bad{color:#f87171}.score{font-size:44px;font-weight:700}ul{margin:8px 0 0 0;padding-left:20px}li{margin:3px 0}' +
    '.card{background:#151a30;border:1px solid #232a48;border-radius:14px;padding:18px 22px;margin-top:18px}</style></head><body>' +
    '<h1>PC Health Report</h1><p>' + (HtmlEnc (($maker + ' ' + $model).Trim())) + '  |  S/N ' + (HtmlEnc ([string]$bios.SerialNumber)) + '  |  ' + $when + '</p>' +
    '<div class="card"><div class="score ' + $scoreCls + '">' + $score + ' / 100</div><ul>' + $sum + '</ul></div>' + $body +
    '<p style="margin-top:28px">WinRTP - Windows Repair Tool Pro - Created By Eng / Khaled Shahien</p></body></html>'
    $safe = ($model -replace '[^\w\- ]', '').Trim()
    if (-not $safe) { $safe = 'PC' }
    $out = Join-Path (Get-WrtpDesktop) ('WinRTP-Health-Report-' + $safe + '-' + (Format-WrtpDate (Get-Date) 'yyyyMMdd-HHmm') + '.html')
    [IO.File]::WriteAllText($out, $html, (New-Object Text.UTF8Encoding $true))
    Write-Line ''
    $col = 'Green'; if ($scoreCls -eq 'warn') { $col = 'Yellow' }; if ($scoreCls -eq 'bad') { $col = 'Red' }
    Write-Line ('Health score: ' + $score + ' / 100') $col
    foreach ($x in $bad) { Write-Line ('  [X] ' + $x) 'Red' }
    foreach ($x in $warn) { Write-Line ('  [!] ' + $x) 'Yellow' }
    Write-Line ''
    $script:ExitCode = 0
    Write-Line ('[OK] Report saved to the Desktop: ' + (Split-Path -Leaf $out)) 'Green'
    Open-WrtpLink $out
}

# ==================================================================
# Startup manager (same switches as Task Manager > Startup apps)
# ==================================================================
function Set-StartupState($it, [bool]$enable) {
    if (-not (Test-Path -LiteralPath $it.ApprovedKey)) { New-Item -Path $it.ApprovedKey -Force | Out-Null }
    $bytes = New-Object byte[] 12
    if ($enable) { $bytes[0] = 2 } else {
        $bytes[0] = 3
        $ft = [BitConverter]::GetBytes((Get-Date).ToFileTimeUtc())
        [Array]::Copy($ft, 0, $bytes, 4, 8)
    }
    Set-ItemProperty -LiteralPath $it.ApprovedKey -Name $it.ValueName -Value $bytes -Type Binary
}
function Show-Startup {
    while ($true) {
        Clear-Host
        Write-Title 'Startup Manager - programs that start with Windows'
        $items = @(Get-StartupItems | Sort-Object Where, Name)
        if ($items.Count -eq 0) { Write-Line 'No startup programs were found.' 'Green'; return }
        $i = 0
        foreach ($it in $items) {
            $i++
            $st = 'ON '; $col = 'Green'
            if (-not $it.Enabled) { $st = 'OFF'; $col = 'DarkGray' }
            $cmd = $it.Command
            if ($cmd.Length -gt 60) { $cmd = $cmd.Substring(0, 57) + '...' }
            Write-Host ('  [{0,2}] ' -f $i) -NoNewline -ForegroundColor White
            Write-Host ($st + '  ') -NoNewline -ForegroundColor $col
            Write-Host ($it.Name) -ForegroundColor White
            Write-Line ('         ' + $it.Where + '  |  ' + $cmd) 'DarkGray'
        }
        Write-Rule
        Write-Line '  Type a number to turn that program on or off (it is not deleted).' 'White'
        Write-Line '  Turning off things like antivirus, touchpad or audio tools is not recommended.' 'DarkYellow'
        $a = Read-Choice '  Number (0 = exit):'
        if (-not $a -or $a -eq '0') { return }
        $n = 0
        if (-not [int]::TryParse($a, [ref]$n) -or $n -lt 1 -or $n -gt $items.Count) { continue }
        $it = $items[$n - 1]
        try {
            Set-StartupState $it (-not $it.Enabled)
            $script:ExitCode = 0
            if ($it.Enabled) { Write-Line ('[OK] ' + $it.Name + ' will not start with Windows.') 'Green' } else { Write-Line ('[OK] ' + $it.Name + ' will start with Windows.') 'Green' }
        } catch { Write-Line ('[X] ' + $_.Exception.Message) 'Red' }
        Start-Sleep -Milliseconds 900
    }
}

# ==================================================================
# Internet speed test
# ==================================================================
function Test-Ping([string]$hostName, [int]$count = 10) {
    $ok = 0; $times = @()
    $p = New-Object Net.NetworkInformation.Ping
    for ($i = 0; $i -lt $count; $i++) {
        try {
            $r = $p.Send($hostName, 2000)
            if ($r.Status -eq 'Success') { $ok++; $times += [int]$r.RoundtripTime }
        } catch { }
        Start-Sleep -Milliseconds 150
    }
    $avg = $null; $jit = $null
    if ($times.Count -gt 0) {
        $avg = [math]::Round(($times | Measure-Object -Average).Average)
        if ($times.Count -gt 1) {
            $d = 0; for ($i = 1; $i -lt $times.Count; $i++) { $d += [math]::Abs($times[$i] - $times[$i - 1]) }
            $jit = [math]::Round($d / ($times.Count - 1))
        }
    }
    return [pscustomobject]@{ Host = $hostName; Avg = $avg; Jitter = $jit; Loss = [math]::Round(100 * ($count - $ok) / $count) }
}
function Test-Download([string]$url, [int]$seconds = 10) {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $req = [Net.HttpWebRequest]::Create($url)
        $req.UserAgent = 'WinRTP'
        $req.Timeout = 15000
        $resp = $req.GetResponse()
        $st = $resp.GetResponseStream()
        $buf = New-Object byte[] 65536
        $total = 0
        $sw = [Diagnostics.Stopwatch]::StartNew()
        while ($sw.Elapsed.TotalSeconds -lt $seconds) {
            $n = $st.Read($buf, 0, $buf.Length)
            if ($n -le 0) { break }
            $total += $n
        }
        $sw.Stop()
        $st.Close(); $resp.Close()
        if ($sw.Elapsed.TotalSeconds -le 0) { return $null }
        return [math]::Round(($total * 8 / 1e6) / $sw.Elapsed.TotalSeconds, 1)
    } catch { return $null }
}
function Show-SpeedTest {
    Write-Title 'Internet Speed & Connection Test'
    $gw = $null
    try { $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop | Sort-Object RouteMetric | Select-Object -First 1).NextHop } catch { }
    $targets = New-Object System.Collections.Generic.List[object]
    if ($gw -and $gw -ne '0.0.0.0') { $targets.Add([pscustomobject]@{ Name = 'Router (' + $gw + ')'; Ip = $gw; Router = $true }) }
    $targets.Add([pscustomobject]@{ Name = 'Cloudflare DNS (1.1.1.1)'; Ip = '1.1.1.1'; Router = $false })
    $targets.Add([pscustomobject]@{ Name = 'Google DNS (8.8.8.8)'; Ip = '8.8.8.8'; Router = $false })
    Write-Line ''
    Write-Line 'Ping (10 times each):' 'White'
    foreach ($t in $targets) {
        $r = Test-Ping $t.Ip 10
        $col = 'Green'
        if ($r.Loss -gt 0 -or ($r.Avg -and $r.Avg -gt 100)) { $col = 'Yellow' }
        if ($r.Loss -ge 50 -or $null -eq $r.Avg) { $col = 'Red' }
        if ($t.Router -and $null -eq $r.Avg) {
            Write-Line (('  {0,-30} no reply (many routers ignore ping; this is normal if the internet works)' -f $t.Name)) 'DarkGray'
            continue
        }
        $a = 'no reply'; if ($null -ne $r.Avg) { $a = [string]$r.Avg + ' ms' }
        $j = ''; if ($null -ne $r.Jitter) { $j = '   jitter ' + $r.Jitter + ' ms' }
        Write-Line (('  {0,-30} {1,-10} loss {2}%{3}' -f $t.Name, $a, $r.Loss, $j)) $col
    }
    Write-Line ''
    try {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        [void][Net.Dns]::GetHostAddresses('www.microsoft.com')
        Write-Line ('DNS lookup time: ' + $sw.ElapsedMilliseconds + ' ms') 'Green'
    } catch { Write-Line 'DNS lookup failed: websites cannot be found by name. Try "Fix the Internet Connection".' 'Red' }
    Write-Line ''
    Write-Line 'Download speed (about 10 seconds)...' 'White'
    $mbps = Test-Download 'https://speed.cloudflare.com/__down?bytes=200000000' 10
    if ($null -eq $mbps) { $mbps = Test-Download 'https://proof.ovh.net/files/100Mb.dat' 10 }
    if ($null -eq $mbps) { Write-Line '  The download test could not run (no internet or the test server is blocked).' 'Red' }
    else {
        $col = 'Green'; if ($mbps -lt 10) { $col = 'Yellow' }; if ($mbps -lt 2) { $col = 'Red' }
        Write-Line ('  Download: ' + $mbps + ' Mbps  (about ' + [math]::Round($mbps / 8, 1) + ' MB per second)') $col
    }
    try {
        $wifi = (netsh wlan show interfaces) 2>$null | Where-Object { $_ -match '^\s+Signal\s+:\s+(\d+)%' } | Select-Object -First 1
        if ($wifi -match '(\d+)%') { Write-Line ('  Wi-Fi signal: ' + $Matches[1] + '%') 'Gray' }
    } catch { }
    Write-Line ''
    Write-Line 'Tip: test near the router with a cable too. If the cable is fast and Wi-Fi is slow, the problem is the Wi-Fi signal or card.' 'DarkGray'
}

# ==================================================================
# Biggest files and folders
# ==================================================================
function Find-BigFiles([string]$root, [int]$top = 25) {
    $list = New-Object 'System.Collections.Generic.List[object]'
    $min = [long]50MB
    $stack = New-Object System.Collections.Generic.Stack[string]
    $stack.Push($root)
    $scanned = 0
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        try {
            $di = New-Object IO.DirectoryInfo $dir
            foreach ($f in $di.EnumerateFiles()) {
                $scanned++
                if ($f.Length -ge $min) { $list.Add([pscustomobject]@{ Path = $f.FullName; Size = $f.Length; Date = $f.LastWriteTime }) }
            }
            foreach ($d in $di.EnumerateDirectories()) {
                if ($d.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
                $stack.Push($d.FullName)
            }
        } catch { }
        if (($scanned % 20000) -eq 0 -and $scanned -gt 0) { Write-Host ("`r  scanned {0:N0} files..." -f $scanned) -NoNewline -ForegroundColor DarkGray }
    }
    Write-Host ''
    return @($list | Sort-Object Size -Descending | Select-Object -First $top)
}
function Get-FolderSize([string]$path) {
    $total = [long]0
    $stack = New-Object System.Collections.Generic.Stack[string]
    $stack.Push($path)
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        try {
            $di = New-Object IO.DirectoryInfo $dir
            foreach ($f in $di.EnumerateFiles()) { $total += $f.Length }
            foreach ($d in $di.EnumerateDirectories()) { if (-not ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $stack.Push($d.FullName) } }
        } catch { }
    }
    return $total
}
function Show-BigFiles {
    Write-Title 'Biggest Files & Folders'
    $drives = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object { $_.DeviceID })
    Write-Line ('Drives: ' + ($drives -join '  ')) 'White'
    $d = Read-Choice ('Drive to scan (Enter = ' + $env:SystemDrive + '):')
    if (-not $d) { $d = $env:SystemDrive }
    $d = $d.Trim().TrimEnd('\').TrimEnd(':') + ':\'
    if (-not (Test-Path -LiteralPath $d)) { Write-Line 'That drive was not found.' 'Red'; return }
    Write-Line ''
    Write-Line ('Scanning ' + $d + ' (this can take a few minutes)...') 'White'
    $files = Find-BigFiles $d 25
    Write-Line ''
    Write-Line 'Biggest files:' 'Yellow'
    $i = 0
    foreach ($f in $files) {
        $i++
        Write-Line (('  [{0,2}] {1,10}  {2}' -f $i, (Format-Size $f.Size), $f.Path)) 'Gray'
    }
    $prof = Get-WrtpUserFolder
    if ($d -eq [IO.Path]::GetPathRoot([Environment]::SystemDirectory) -and (Test-Path -LiteralPath $prof)) {
        Write-Line ''
        Write-Line 'Biggest folders in your user profile:' 'Yellow'
        $sizes = @()
        foreach ($sub in Get-ChildItem -LiteralPath $prof -Directory -Force -ErrorAction SilentlyContinue) {
            if ($sub.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            $sizes += [pscustomobject]@{ Path = $sub.FullName; Size = (Get-FolderSize $sub.FullName) }
        }
        foreach ($s in ($sizes | Sort-Object Size -Descending | Select-Object -First 10)) { Write-Line (('  {0,10}  {1}' -f (Format-Size $s.Size), $s.Path)) 'Gray' }
    }
    Write-Line ''
    Write-Line 'Nothing is deleted here. Type a file number to show it in File Explorer.' 'DarkGray'
    while ($true) {
        $a = Read-Choice 'File number (0 = exit):'
        if (-not $a -or $a -eq '0') { break }
        $n = 0
        if ([int]::TryParse($a, [ref]$n) -and $n -ge 1 -and $n -le $files.Count) { Start-Process ([Environment]::GetFolderPath('Windows') + '\explorer.exe') ('/select,"' + $files[$n - 1].Path + '"') }
    }
}

# ==================================================================
# Pause / resume Windows Update (the same setting as Settings > Windows Update)
# ==================================================================
function Show-PauseUpdates {
    Write-Title 'Pause Windows Update'
    $k = Get-RegItemPath 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
    $cur = $null
    try { $cur = (Get-ItemProperty -LiteralPath $k -Name PauseUpdatesExpiryTime -ErrorAction Stop).PauseUpdatesExpiryTime } catch { }
    if ($cur) {
        try { Write-Line ('Updates are paused until ' + (Format-WrtpDate ([datetime]::Parse($cur, [Globalization.CultureInfo]::InvariantCulture).ToLocalTime()) 'yyyy-MM-dd') + '.') 'Yellow' } catch { Write-Line 'Updates are paused.' 'Yellow' }
    } else { Write-Line 'Updates are not paused.' 'Green' }
    Write-Line ''
    Write-Line '  [1] Pause for 1 week     [2] 2 weeks     [3] 3 weeks     [4] 4 weeks     [5] 5 weeks' 'White'
    Write-Line '  [R] Resume updates now' 'White'
    Write-Line '  [0] Back' 'White'
    $a = Read-Choice 'Choice:'
    $script:ExitCode = 2
    if ($a -match '^[1-5]$') {
        $now = (Get-Date).ToUniversalTime()
        $end = $now.AddDays(7 * [int]$a)
        $fmt = 'yyyy-MM-ddTHH:mm:ssZ'
        $inv = [Globalization.CultureInfo]::InvariantCulture
        try {
            if (-not (Test-Path -LiteralPath $k)) { New-Item -Path $k -Force -ErrorAction Stop | Out-Null }
            foreach ($n in 'PauseFeatureUpdatesStartTime', 'PauseQualityUpdatesStartTime', 'PauseUpdatesStartTime') { Set-ItemProperty -LiteralPath $k -Name $n -Value $now.ToString($fmt, $inv) -ErrorAction Stop }
            foreach ($n in 'PauseFeatureUpdatesEndTime', 'PauseQualityUpdatesEndTime', 'PauseUpdatesExpiryTime') { Set-ItemProperty -LiteralPath $k -Name $n -Value $end.ToString($fmt, $inv) -ErrorAction Stop }
        } catch { $script:ExitCode = 1; Write-Line ('[X] ' + $_.Exception.Message) 'Red'; return }
        $script:ExitCode = 0
        Write-Line ('[OK] Windows Update is paused until ' + (Format-WrtpDate $end.ToLocalTime() 'yyyy-MM-dd') + '. It resumes by itself after that.') 'Green'
    } elseif ($a -match '^[Rr]$') {
        foreach ($n in 'PauseFeatureUpdatesStartTime', 'PauseQualityUpdatesStartTime', 'PauseUpdatesStartTime', 'PauseFeatureUpdatesEndTime', 'PauseQualityUpdatesEndTime', 'PauseUpdatesExpiryTime') {
            Remove-ItemProperty -LiteralPath $k -Name $n -ErrorAction SilentlyContinue
        }
        $script:ExitCode = 0
        Write-Line '[OK] Windows Update is running again.' 'Green'
    }
}

# ==================================================================
# Browser cache
# ==================================================================
function Get-BrowserCacheDirs {
    $la = Join-Path (Get-WrtpUserFolder) 'AppData\Local'; $ra = Join-Path (Get-WrtpUserFolder) 'AppData\Roaming'
    $out = @()
    $chromium = @(
        @('Google Chrome', 'chrome', (Join-Path $la 'Google\Chrome\User Data')),
        @('Microsoft Edge', 'msedge', (Join-Path $la 'Microsoft\Edge\User Data')),
        @('Brave', 'brave', (Join-Path $la 'BraveSoftware\Brave-Browser\User Data')),
        @('Opera', 'opera', (Join-Path $ra 'Opera Software\Opera Stable')),
        @('Opera GX', 'opera', (Join-Path $ra 'Opera Software\Opera GX Stable'))
    )
    foreach ($b in $chromium) {
        if (-not (Test-Path -LiteralPath $b[2])) { continue }
        $profiles = @(Get-ChildItem -LiteralPath $b[2] -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' } | ForEach-Object { $_.FullName })
        if ($b[0] -like 'Opera*') { $profiles = @($b[2]) }
        $dirs = @()
        foreach ($p in $profiles) { foreach ($c in 'Cache', 'Code Cache', 'GPUCache') { $x = Join-Path $p $c; if (Test-Path -LiteralPath $x) { $dirs += $x } } }
        if ($b[0] -like 'Opera*') { $oc = Join-Path ($la) ('Opera Software\' + (Split-Path -Leaf $b[2]) + '\Cache'); if (Test-Path -LiteralPath $oc) { $dirs += $oc } }
        if ($dirs.Count -gt 0) { $out += [pscustomobject]@{ Name = $b[0]; Proc = $b[1]; Dirs = $dirs } }
    }
    $ff = Join-Path $la 'Mozilla\Firefox\Profiles'
    if (Test-Path -LiteralPath $ff) {
        $dirs = @(Get-ChildItem -LiteralPath $ff -Directory -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName 'cache2' } | Where-Object { Test-Path -LiteralPath $_ })
        if ($dirs.Count -gt 0) { $out += [pscustomobject]@{ Name = 'Mozilla Firefox'; Proc = 'firefox'; Dirs = $dirs } }
    }
    return $out
}
function Clear-BrowserCache {
    Write-Title 'Clear Browser Cache'
    Write-Line 'Only copies of pages and pictures are removed. Passwords, history, cookies and bookmarks are kept.' 'White'
    Write-Line 'Pages open a little slower the first time after this.' 'DarkGray'
    $list = @(Get-BrowserCacheDirs)
    if ($list.Count -eq 0) { Write-Line 'No supported browser was found for this user.' 'Yellow'; return }
    Write-Line ''
    foreach ($b in $list) {
        $size = [long]0
        foreach ($d in $b.Dirs) { $size += (Get-WrtpOldFiles $d).Bytes }
        $b | Add-Member -NotePropertyName Size -NotePropertyValue $size -Force
        Write-Line (('  {0,-18} {1,10}' -f $b.Name, (Format-Size $size))) 'Cyan'
    }
    $list = @($list | Where-Object { $_.Size -gt 0 })
    if ($list.Count -eq 0) { Write-Line 'The cache is already empty.' 'Green'; return }
    Write-Line ''
    $script:ExitCode = 2
    if ((Read-Choice 'Clear the cache of these browsers? [y/N]:') -notmatch '^(y|yes)$') { Write-Line 'Nothing was removed.' 'DarkGray'; return }
    $total = [long]0; $left = 0; $cleared = 0
    foreach ($b in $list) {
        Write-Line ''
        if (Get-Process -Name $b.Proc -ErrorAction SilentlyContinue) {
            $a = Read-Choice ($b.Name + ' is open. Save your work in it. Close it now? [y/N]:')
            if ($a -notmatch '^(y|yes)$') { Write-Line ('  Skipped ' + $b.Name + '.') 'DarkGray'; continue }
            Get-Process -Name $b.Proc -ErrorAction SilentlyContinue | ForEach-Object { try { [void]$_.CloseMainWindow() } catch { Write-Line $_.Exception.Message 'DarkGray' } }
            Start-Sleep -Seconds 3
            Get-Process -Name $b.Proc -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 1
        }
        $freed = [long]0
        # Links are not followed, and files in use are left alone
        foreach ($d in $b.Dirs) { $r = Remove-WrtpOldFiles (Get-WrtpOldFiles $d); $freed += $r.Bytes; $left += $r.Skipped }
        $total += $freed; $cleared++
        Write-Line ('  [OK] ' + $b.Name + ': ' + (Format-Size $freed) + ' freed') 'Green'
    }
    Write-Line ''
    Write-Line ('Total freed: ' + (Format-Size $total)) 'Cyan'
    if ($left -gt 0) { Write-Line ([string]$left + ' files were in use and stay.') 'DarkGray' }
    if ($cleared -gt 0) { $script:ExitCode = 0 }
}

# ==================================================================
# Network information
# ==================================================================
function Show-NetInfo {
    Write-Title 'Network Information'
    $cfgs = @(Q Win32_NetworkAdapterConfiguration 'root\cimv2' 'IPEnabled=True')
    $ads = @{}
    foreach ($a in Q Win32_NetworkAdapter 'root\cimv2' 'PhysicalAdapter=True') { $ads[[int]$a.Index] = $a }
    foreach ($c in $cfgs) {
        $a = $ads[[int]$c.Index]
        $name = [string]$c.Description
        if ($a -and $a.NetConnectionID) { $name = [string]$a.NetConnectionID + '  (' + $c.Description + ')' }
        Write-Line ''
        Write-Line $name 'White'
        $ip4 = @($c.IPAddress | Where-Object { $_ -match '^\d+\.' })
        Write-Line ('  IP address : ' + ($ip4 -join ', ')) 'Gray'
        if ($c.DefaultIPGateway) { Write-Line ('  Router     : ' + (@($c.DefaultIPGateway) -join ', ')) 'Gray' }
        if ($c.DNSServerSearchOrder) { Write-Line ('  DNS        : ' + (@($c.DNSServerSearchOrder) -join ', ')) 'Gray' }
        Write-Line ('  MAC        : ' + [string]$c.MACAddress) 'Gray'
        $dh = 'manual (static)'; if ($c.DHCPEnabled) { $dh = 'automatic (DHCP)' }
        Write-Line ('  Address    : ' + $dh) 'Gray'
        if ($a -and $a.Speed) { Write-Line ('  Link speed : ' + [math]::Round([double]$a.Speed / 1e6) + ' Mbps') 'Gray' }
    }
    try {
        $w = (netsh wlan show interfaces) 2>$null
        $ssid = $w | Where-Object { $_ -match '^\s+SSID\s+:' } | Select-Object -First 1
        if ($ssid) {
            Write-Line ''
            Write-Line 'Wi-Fi' 'White'
            foreach ($k in 'SSID', 'Radio type', 'Band', 'Channel', 'Receive rate', 'Transmit rate', 'Signal', 'Authentication') {
                $l = $w | Where-Object { $_ -match ('^\s+' + [regex]::Escape($k) + '\s+:') } | Select-Object -First 1
                if ($l) { Write-Line ('  ' + $l.Trim()) 'Gray' }
            }
        }
    } catch { }
    Write-Line ''
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $pub = (Invoke-RestMethod -Uri 'https://api.ipify.org' -TimeoutSec 8 -UseBasicParsing)
        Write-Line ('Public IP (seen by the internet): ' + $pub) 'Cyan'
    } catch { Write-Line 'Public IP: no internet connection.' 'Yellow' }
}

# Loaded by the tests: nothing runs
if ($MyInvocation.InvocationName -eq '.') { return }
$Host.UI.RawUI.WindowTitle = 'WinRTP - Technician Tools | Created By Eng / Khaled Shahien'
switch ($Action) {
    'health-report' { New-HealthReport }
    'startup'       { Show-Startup }
    'speedtest'     { Show-SpeedTest }
    'bigfiles'      { Show-BigFiles }
    'activation'    { Show-Activation }
    'pause-updates' { Show-PauseUpdates }
    'browser-cache' { Clear-BrowserCache }
    'netinfo'       { Show-NetInfo }
}
exit $script:ExitCode
