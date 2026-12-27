<#
    WinRTP Driver Center engine - Windows Repair Tool Pro
    Created By Eng / Khaled Shahien

    Finds devices that have no driver (or a faulty one) and installs the right
    drivers from official sources:
      - drivers already in the Windows driver store (pnputil /scan-devices)
      - a Drivers folder on the USB stick / next to WinRTP.exe (offline, matched by Hardware ID)
      - Microsoft Windows Update driver catalog
      - the laptop maker's official driver tool (Dell, HP, Lenovo, ASUS, Acer, MSI, Intel ...)
      - Microsoft Surface: the official driver & firmware .msi made for the exact model and Windows build
      - Official full install per maker: Dell Command | Update, HP Image Assistant, Lenovo System Update

    Usage (run as Administrator):
      powershell -ExecutionPolicy Bypass -File WinRTP-Drivers.ps1 -Action <scan|auto|windows-update|vendor|folder|surface|oem> [-Path <folder>]
#>
param(
    [ValidateSet('scan', 'auto', 'windows-update', 'vendor', 'folder', 'surface', 'oem')]
    [string]$Action = 'scan',
    [string]$Path = ''
)

# Modules of the Documents folder can be changed by every program, and this file runs as administrator
$env:PSModulePath = $PSHOME + '\Modules'
. (Join-Path (Split-Path -Parent $PSCommandPath) 'WinRTP-Core.ps1')
$ErrorActionPreference = 'Continue'
# How it ended: the exit code is built from these at the end of the file
$script:Worked = 0
$script:NotWorked = 0
$script:NeedsRestart = $false
$script:DevicesRead = $true
function Add-Outcome([bool]$ok) { if ($ok) { $script:Worked++ } else { $script:NotWorked++ } }
# 0 done, 1 failed, 3 restart needed, 4 partly done, 5 nothing was changed
# What did not work comes first: "restart to finish" must not hide it. The text asks for the restart in both cases.
function Get-ExitCode {
    if ($script:NotWorked -gt 0) { if ($script:Worked -gt 0 -or $script:NeedsRestart) { return 4 }; return 1 }
    if ($script:NeedsRestart) { return 3 }
    if ($script:Worked -gt 0) { return 0 }
    return 5
}
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }

# ------------------------------------------------------------------
# Output helpers
# ------------------------------------------------------------------
function Write-Line([string]$text = '', [string]$color = 'Gray') { Write-Host $text -ForegroundColor $color }
function Write-Rule { Write-Line ('-' * 60) 'DarkCyan' }
function Write-Title([string]$text) {
    Write-Line ''
    Write-Line ('=' * 60) 'Cyan'
    Write-Line ('  ' + $text) 'Green'
    Write-Line ('=' * 60) 'Cyan'
}
function Write-Step([string]$text) { Write-Line ''; Write-Line ('>> ' + $text) 'Yellow' }
function Read-Choice([string]$prompt) {
    Write-Host ''
    Write-Host ($prompt + ' ') -ForegroundColor Yellow -NoNewline
    $a = Read-Host
    if ($null -eq $a) { return '' }
    return $a.Trim()
}
function Test-Yes([string]$answer, [bool]$default = $true) {
    if ($answer -eq '') { return $default }
    return ($answer -match '^(y|yes|1)$')
}
function Get-SystemFolder([string]$name) { return [Environment]::GetFolderPath($name) }
# winget: https://github.com/microsoft/winget-cli/blob/master/doc/windows/package-manager/winget/returnCodes.md
# Worked, restart needed to finish, or not
function Add-WingetOutcome([int]$code) {
    $restart = (@(-1978334967, -1978334965, 3010, 1641) -contains $code)
    if ($restart) { $script:NeedsRestart = $true }
    $ok = ($restart -or @(0, -1978335189, -1978335135, -1978334963) -contains $code)
    Add-Outcome $ok
    return $ok
}

# ------------------------------------------------------------------
# Device detection
# ------------------------------------------------------------------
$ProblemText = @{
    1  = 'Not configured correctly'
    3  = 'Driver may be corrupted'
    10 = 'Device cannot start'
    12 = 'Not enough free resources'
    14 = 'Needs a restart'
    18 = 'Drivers must be reinstalled'
    19 = 'Registry information is damaged'
    21 = 'Windows is removing this device'
    24 = 'Device not present or not working'
    28 = 'No driver installed'
    31 = 'Not working properly (driver could not load)'
    32 = 'Driver service is disabled'
    37 = 'Driver failed to initialize'
    39 = 'Driver is corrupted or missing'
    40 = 'Driver registry entry is damaged'
    41 = 'Driver loaded but device was not found'
    43 = 'Device reported a problem and was stopped'
    48 = 'Driver blocked (known issue)'
    52 = 'Driver is not digitally signed'
}

$VendorNames = @{
    '8086' = 'Intel';  '8087' = 'Intel';   '10DE' = 'NVIDIA';  '1002' = 'AMD';      '1022' = 'AMD'
    '10EC' = 'Realtek';'0BDA' = 'Realtek'; '14E4' = 'Broadcom';'168C' = 'Qualcomm Atheros'; '0CF3' = 'Qualcomm Atheros'
    '17CB' = 'Qualcomm';'14C3' = 'MediaTek';'0E8D' = 'MediaTek';'1814' = 'MediaTek (Ralink)'; '1B21' = 'ASMedia'
    '13D3' = 'AzureWave';'1217' = 'O2 Micro';'144D' = 'Samsung';'1C5C' = 'SK hynix'; '15B7' = 'SanDisk / WD'
    '1179' = 'Toshiba';'04F2' = 'Chicony'; '5986' = 'Bison';   '0C45' = 'Microdia (Sonix)'; '06CB' = 'Synaptics'
    '04F3' = 'Elan';   '138A' = 'Validity / Synaptics';    '27C6' = 'Goodix';   '1E95' = 'Solid State Systems'
    '1912' = 'Renesas';'1033' = 'NEC / Renesas'; '104C' = 'Texas Instruments'; '1180' = 'Ricoh'
    '8384' = 'SigmaTel / IDT'; '111D' = 'IDT'; '14F1' = 'Conexant'; '1106' = 'VIA'; '1969' = 'Qualcomm Atheros (Killer)'
}

function Get-VendorName([string]$hwid) {
    if ($hwid -match '(?:VEN_|VID_)([0-9A-F]{4})') {
        $id = $Matches[1].ToUpper()
        if ($VendorNames.ContainsKey($id)) { return $VendorNames[$id] }
        return ('Vendor ' + $id)
    }
    if ($hwid -match '^ACPI\\([A-Z]{3,4})') { return ('ACPI ' + $Matches[1]) }
    return ''
}

function Get-ProblemDevices {
    $list = @()
    $script:DevicesRead = $true
    try {
        $all = Get-CimInstance Win32_PnPEntity -Filter 'ConfigManagerErrorCode <> 0' -ErrorAction Stop
    } catch {
        $script:DevicesRead = $false
        Write-Line ('[X] Could not read the device list: ' + $_.Exception.Message) 'Red'
        return $list
    }
    foreach ($d in $all) {
        $code = [int]$d.ConfigManagerErrorCode
        # 0 = OK, 22 = disabled by the user, 45 = not connected right now
        if ($code -eq 0 -or $code -eq 22 -or $code -eq 45) { continue }
        $hw = @($d.HardwareID | Where-Object { $_ })
        $first = ''
        if ($hw.Count -gt 0) { $first = [string]$hw[0] } elseif ($d.PNPDeviceID) { $first = [string]$d.PNPDeviceID }
        $name = [string]$d.Name
        if (-not $name) { $name = 'Unknown device' }
        $text = $ProblemText[$code]
        if (-not $text) { $text = 'Problem code ' + $code }
        $list += [pscustomobject]@{
            Name       = $name
            Code       = $code
            Problem    = $text
            HardwareID = $first
            AllIDs     = $hw
            Vendor     = (Get-VendorName $first)
            Class      = [string]$d.PNPClass
            DeviceID   = [string]$d.PNPDeviceID
        }
    }
    return $list
}

function Get-PCInfo($problems = @()) {
    $info = [ordered]@{ Maker = ''; Model = ''; Serial = ''; Brand = ''; IsLaptop = $false; Gpus = @(); CpuVendor = '' }
    try {
        $cs = Get-CimInstance Win32_ComputerSystem
        $info.Maker = ([string]$cs.Manufacturer).Trim()
        $info.Model = ([string]$cs.Model).Trim()
        if ($info.Maker -match 'Lenovo') {
            $csp = Get-CimInstance Win32_ComputerSystemProduct -ErrorAction SilentlyContinue
            if ($csp -and $csp.Version) { $info.Model = ([string]$csp.Version).Trim() + ' (' + $info.Model + ')' }
        }
        $bios = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue
        if ($bios) { $info.Serial = ([string]$bios.SerialNumber).Trim() }
        $enc = Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue
        if ($enc) { foreach ($t in @($enc.ChassisTypes)) { if (@(8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32) -contains [int]$t) { $info.IsLaptop = $true } } }
        $bb = Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue
        $makerText = $info.Maker
        if ($makerText -match 'To Be Filled|System manufacturer|Default string|^O\.?E\.?M' -and $bb) { $makerText = [string]$bb.Manufacturer }
        switch -Regex ($makerText) {
            'Dell'                      { $info.Brand = 'Dell'; break }
            'Hewlett|^HP'               { $info.Brand = 'HP'; break }
            'Lenovo'                    { $info.Brand = 'Lenovo'; break }
            'ASUS'                      { $info.Brand = 'ASUS'; break }
            'Acer'                      { $info.Brand = 'Acer'; break }
            'Micro-Star|MSI'            { $info.Brand = 'MSI'; break }
            'Samsung'                   { $info.Brand = 'Samsung'; break }
            'Huawei|HONOR'              { $info.Brand = 'Huawei'; break }
            'Toshiba|Dynabook'          { $info.Brand = 'Dynabook'; break }
            'Microsoft'                 { $info.Brand = 'Microsoft'; break }
            'Gigabyte'                  { $info.Brand = 'Gigabyte'; break }
        }
        foreach ($v in @(Get-CimInstance Win32_PnPEntity -Filter "PNPClass = 'Display'" -ErrorAction SilentlyContinue)) {
            $id = [string]$v.PNPDeviceID
            if ($id -match 'VEN_10DE') { $info.Gpus += 'NVIDIA' }
            elseif ($id -match 'VEN_1002') { $info.Gpus += 'AMD' }
            elseif ($id -match 'VEN_8086') { $info.Gpus += 'Intel' }
        }
        $cpuId = [string]$env:PROCESSOR_IDENTIFIER
        if ($cpuId -match 'GenuineIntel') { $info.CpuVendor = 'Intel' }
        elseif ($cpuId -match 'AuthenticAMD|AMD') { $info.CpuVendor = 'AMD' }
        # Graphics without a driver show up as problem devices, not as video controllers
        foreach ($p in @(Get-ProblemDevices)) {
            if ($p.HardwareID -match 'PCI\\VEN_10DE' -and $p.Class -match 'Display|^$') { $info.Gpus += 'NVIDIA' }
            if ($p.HardwareID -match 'PCI\\VEN_1002' -and $p.Class -match 'Display|^$') { $info.Gpus += 'AMD' }
        }
        $info.Gpus = @($info.Gpus | Select-Object -Unique)
    } catch { }
    return $info
}

function Show-PCHeader($pc) {
    $kind = 'Desktop'
    if ($pc.IsLaptop) { $kind = 'Laptop' }
    Write-Line ('  Device : ' + $pc.Maker + '  ' + $pc.Model + '   [' + $kind + ']') 'White'
    if ($pc.Serial -and $pc.Serial -notmatch 'To Be Filled|Default|^0+$|System Serial') { Write-Line ('  Serial : ' + $pc.Serial) 'Gray' }
}

function Show-Problems($problems) {
    if (-not $script:DevicesRead) {
        Write-Line '[X] Windows did not answer, so it is not known which devices need a driver.' 'Red'
        Write-Line '    Restart the PC and try again. "Repair WMI" in Repair OS can help.' 'Yellow'
        return
    }
    if (@($problems).Count -eq 0) {
        Write-Line '[OK] Every device has a working driver.' 'Green'
        return
    }
    Write-Line ('[!] ' + @($problems).Count + ' device(s) need a driver or have a driver problem:') 'Red'
    Write-Rule
    $i = 1
    foreach ($p in $problems) {
        $vendor = ''
        if ($p.Vendor) { $vendor = '  (' + $p.Vendor + ')' }
        Write-Line ('[' + $i + '] ' + $p.Name + $vendor) 'White'
        Write-Line ('     Problem     : ' + $p.Problem + '  (code ' + $p.Code + ')') 'Yellow'
        if ($p.HardwareID) { Write-Line ('     Hardware ID : ' + $p.HardwareID) 'DarkGray' }
        $i++
    }
    Write-Rule
}

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# ------------------------------------------------------------------
# Step: retry drivers already in the Windows driver store
# ------------------------------------------------------------------
function Invoke-DeviceRescan {
    Write-Step 'Asking Windows to re-detect hardware and use drivers it already has...'
    [void](& pnputil.exe /scan-devices 2>&1)
    if ($LASTEXITCODE -ne 0) {
        # Older Windows 10 builds do not have /scan-devices; it also needs Administrator rights
        Write-Line ('   (hardware re-scan skipped, pnputil code ' + $LASTEXITCODE + ')') 'DarkGray'
    } else {
        Write-Line '   Done.' 'Green'
    }
    Start-Sleep -Seconds 2
}

# ------------------------------------------------------------------
# Offline: install drivers from a folder (USB stick)
# ------------------------------------------------------------------
function Get-DriverFolders {
    $found = New-Object System.Collections.Generic.List[string]
    $cands = @()
    if ($env:WINRTP_HOME) { $cands += (Join-Path $env:WINRTP_HOME 'Drivers') }
    $here = Split-Path -Parent $PSCommandPath
    $cands += (Join-Path $here 'Drivers')
    $cands += (Join-Path (Split-Path -Parent $here) 'Drivers')
    try {
        foreach ($d in @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=2 OR DriveType=3' -ErrorAction SilentlyContinue)) {
            $root = [string]$d.DeviceID + '\'
            foreach ($n in @('Drivers', 'WinRTP\Drivers', 'Drivers_Backup')) { $cands += (Join-Path $root $n) }
        }
    } catch { }
    foreach ($c in $cands) {
        if (-not $c) { continue }
        try {
            if (Test-Path -LiteralPath $c -PathType Container) {
                $full = (Resolve-Path -LiteralPath $c).ProviderPath.TrimEnd('\')
                if (-not $found.Contains($full)) { $found.Add($full) }
            }
        } catch { }
    }
    return $found
}

# A folder like C:\Drivers can be made by every program on this PC. It is never used without a question.
function Test-FolderToAskAbout([string]$folder) {
    $own = @(Split-Path -Parent $PSCommandPath)
    if ($env:WINRTP_HOME) { $own += $env:WINRTP_HOME }
    foreach ($o in $own) { if ($folder -eq (Join-Path $o 'Drivers')) { return $false } }
    try { return ((New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($folder))).DriveType -ne 'Removable') } catch { return $true }
}

function Select-DriverFolder([string]$preset) {
    if ($preset) {
        if (Test-Path -LiteralPath $preset -PathType Container) { return $preset }
        Write-Line ('[X] Folder not found: ' + $preset) 'Red'
        return ''
    }
    $folders = @(Get-DriverFolders)
    Write-Line 'Where are the drivers?' 'White'
    $i = 1
    foreach ($f in $folders) { Write-Line ('[' + $i + '] ' + $f) 'Cyan'; $i++ }
    Write-Line '[B] Browse for a folder...' 'Cyan'
    Write-Line '[0] Cancel' 'Red'
    if ($folders.Count -eq 0) {
        Write-Line ''
        Write-Line 'Tip: put your drivers in a folder named "Drivers" next to WinRTP.exe on the USB stick' 'DarkGray'
        Write-Line '     (or at the root of any drive) and it will be found automatically.' 'DarkGray'
    }
    $c = Read-Choice 'Choose a number, B to browse, or paste a folder path:'
    if ($c -eq '0' -or $c -eq '') { return '' }
    if ($c -match '^\d+$') {
        $n = [int]$c
        if ($n -ge 1 -and $n -le $folders.Count) { return $folders[$n - 1] }
        return ''
    }
    if ($c -match '^[bB]$') {
        try {
            Add-Type -AssemblyName System.Windows.Forms
            $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
            $dlg.Description = 'Select the folder that contains the drivers (.inf files)'
            $dlg.ShowNewFolderButton = $false
            if ($dlg.ShowDialog() -eq 'OK') { return $dlg.SelectedPath }
        } catch { Write-Line ('[X] ' + $_.Exception.Message) 'Red' }
        return ''
    }
    $c = $c.Trim('"')
    if (Test-Path -LiteralPath $c -PathType Container) { return $c }
    Write-Line ('[X] Folder not found: ' + $c) 'Red'
    return ''
}

function Install-FromFolder([string]$folder, $problems, [bool]$askAll = $true) {
    Write-Step ('Searching ' + $folder + ' for drivers...')
    $infs = @()
    try { $infs = @(Get-ChildItem -LiteralPath $folder -Filter '*.inf' -Recurse -File -ErrorAction SilentlyContinue) } catch { }
    if ($infs.Count -eq 0) {
        Write-Line '[X] No .inf driver files were found in this folder.' 'Red'
        $packs = @(Get-ChildItem -LiteralPath $folder -Include '*.7z', '*.zip', '*.rar', '*.cab', '*.exe' -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1)
        if ($packs.Count -gt 0) { Write-Line '    Driver packs / installers were found: extract them first (or run the .exe installer).' 'Yellow' }
        return 0
    }
    Write-Line ('   ' + $infs.Count + ' driver file(s) found.') 'Gray'

    # Match the folder's drivers to the Hardware IDs of the devices that need one
    $ids = @()
    foreach ($p in @($problems)) { foreach ($h in @($p.AllIDs)) { if ($h -and $h.Length -gt 8) { $ids += $h.ToUpper() } } }
    $ids = @($ids | Select-Object -Unique | Sort-Object Length -Descending)
    $matched = @()
    if ($ids.Count -gt 0) {
        $pattern = '(' + (($ids | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')(?![A-Z0-9&_])'
        $rx = New-Object Text.RegularExpressions.Regex($pattern, ([Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [Text.RegularExpressions.RegexOptions]::Compiled))
        $n = 0
        foreach ($inf in $infs) {
            $n++
            if ($n % 200 -eq 0) { Write-Host ("`r   Checked $n of $($infs.Count)...") -NoNewline -ForegroundColor DarkGray }
            try {
                $text = [IO.File]::ReadAllText($inf.FullName)
                if ($rx.IsMatch($text)) { $matched += $inf }
            } catch { }
        }
        if ($n -ge 200) { Write-Host '' }
    }

    $toInstall = @()
    if ($matched.Count -gt 0) {
        Write-Line ('[OK] ' + $matched.Count + ' driver(s) match the devices that need one:') 'Green'
        foreach ($m in $matched) { Write-Line ('     ' + $m.FullName.Substring($folder.Length).TrimStart('\')) 'Cyan' }
        $toInstall = $matched
    } else {
        if (@($problems).Count -gt 0) { Write-Line '[!] None of these drivers matches the devices that need one.' 'Yellow' }
        if (-not $askAll) { return 0 }
        $a = Read-Choice ('Add ALL ' + $infs.Count + ' drivers to Windows anyway (Windows will use only the ones that fit)? [Y/N]:')
        if (-not (Test-Yes $a $false)) { return 0 }
        Write-Step 'Installing all drivers from the folder...'
        & pnputil.exe /add-driver (Join-Path $folder '*.inf') /subdirs /install | Out-Host
        # 259 = nothing newer for this PC, 3010 = restart needed
        if ($LASTEXITCODE -eq 3010) { $script:NeedsRestart = $true }
        if ($LASTEXITCODE -eq 259) { Write-Line '[OK] Windows already has these drivers or newer ones.' 'Green'; return 0 }
        Add-Outcome (@(0, 3010) -contains $LASTEXITCODE)
        return $infs.Count
    }

    Write-Step 'Installing matching drivers...'
    $ok = 0
    foreach ($m in $toInstall) {
        Write-Line ('   ' + $m.Name) 'White'
        [void](& pnputil.exe /add-driver $m.FullName /install 2>&1)
        if ($LASTEXITCODE -eq 3010) { $script:NeedsRestart = $true }
        if ($LASTEXITCODE -eq 0 -or $LASTEXITCODE -eq 3010) { $ok++; Add-Outcome $true; Write-Line '     installed' 'Green' }
        elseif ($LASTEXITCODE -eq 259) { Write-Line '     Windows already has this driver or a newer one' 'Gray' }
        else { Add-Outcome $false; Write-Line ('     not installed (pnputil code ' + $LASTEXITCODE + ')') 'DarkYellow' }
    }
    return $ok
}

# ------------------------------------------------------------------
# Online: Microsoft Windows Update driver catalog
# ------------------------------------------------------------------
function Install-WindowsUpdateDrivers {
    Write-Step 'Searching Microsoft Windows Update for drivers made for this PC...'
    Write-Line '   This needs an internet connection and can take a few minutes.' 'DarkGray'
    try {
        $session = New-Object -ComObject Microsoft.Update.Session
        $session.ClientApplicationID = 'WinRTP Driver Center'
        $searcher = $session.CreateUpdateSearcher()
        $searcher.ServerSelection = 2   # ssWindowsUpdate (not WSUS)
        $searcher.Online = $true
        $result = $searcher.Search("IsInstalled=0 and Type='Driver' and IsHidden=0")
    } catch {
        Add-Outcome $false
        Write-Line ('[X] Windows Update search failed: ' + $_.Exception.Message) 'Red'
        Write-Line '    Check the internet connection, or run "Deep Repair Windows Update" from Repair OS.' 'Yellow'
        return 0
    }
    $updates = @()
    for ($i = 0; $i -lt $result.Updates.Count; $i++) { $updates += $result.Updates.Item($i) }
    if ($updates.Count -eq 0) {
        Write-Line '[OK] Windows Update has no new drivers for this PC.' 'Green'
        return 0
    }
    Write-Line ('[!] ' + $updates.Count + ' driver(s) available:') 'White'
    Write-Rule
    $i = 1
    foreach ($u in $updates) {
        $extra = @()
        if ($u.DriverClass) { $extra += $u.DriverClass }
        if ($u.DriverVerDate) { try { $extra += ([datetime]$u.DriverVerDate).ToString('yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture) } catch { } }
        $mb = [Math]::Round(([double]$u.MaxDownloadSize) / 1MB, 1)
        if ($mb -gt 0) { $extra += ([string]$mb + ' MB') }
        Write-Line ('[' + $i + '] ' + $u.Title) 'Cyan'
        if ($extra.Count -gt 0) { Write-Line ('     ' + ($extra -join '  |  ')) 'DarkGray' }
        $i++
    }
    Write-Rule

    # Drivers and firmware cannot always be undone, so Enter installs nothing
    $pick = @()
    $c = Read-Choice 'Install: [A] all  /  numbers like 1,3  /  Enter = skip:'
    if ($c -match '^(a|all|y|yes)$') { $pick = $updates }
    else {
        foreach ($part in ($c -split '[,\s]+')) {
            if ($part -match '^\d+$') { $n = [int]$part; if ($n -ge 1 -and $n -le $updates.Count) { $pick += $updates[$n - 1] } }
        }
    }
    if ($pick.Count -eq 0) { Write-Line 'Nothing selected.' 'Gray'; return 0 }

    $coll = New-Object -ComObject Microsoft.Update.UpdateColl
    foreach ($u in $pick) {
        try { if (-not $u.EulaAccepted) { $u.AcceptEula() } } catch { }
        [void]$coll.Add($u)
    }
    try {
        Write-Step ('Downloading ' + $coll.Count + ' driver(s)...')
        $dl = $session.CreateUpdateDownloader()
        $dl.Updates = $coll
        [void]$dl.Download()
        Write-Step 'Installing... (the screen may flicker while display drivers install)'
        $inst = $session.CreateUpdateInstaller()
        $inst.Updates = $coll
        $res = $inst.Install()
    } catch {
        Add-Outcome $false
        Write-Line ('[X] Install failed: ' + $_.Exception.Message) 'Red'
        return 0
    }
    $ok = 0
    for ($i = 0; $i -lt $coll.Count; $i++) {
        $rc = $res.GetUpdateResult($i).ResultCode
        $t = $coll.Item($i).Title
        Add-Outcome ($rc -eq 2 -or $rc -eq 3)
        if ($rc -eq 2 -or $rc -eq 3) { $ok++; Write-Line ('   [OK] ' + $t) 'Green' }
        else { Write-Line ('   [X]  ' + $t + '  (result ' + $rc + ')') 'Red' }
    }
    if ($res.RebootRequired) { $script:NeedsRestart = $true }
    return $ok
}

# ------------------------------------------------------------------
# Microsoft Surface: official driver & firmware .msi for each model
# Source of the model list: learn.microsoft.com/surface/manage-surface-driver-and-firmware-updates
# Models and SKUs that Windows reports: learn.microsoft.com/surface/surface-system-sku-reference
# Each Id is the Microsoft Download Center page (microsoft.com/download/details.aspx?id=<Id>).
# Rx is matched against the normalized model name from Windows; Cpu narrows Intel / AMD / ARM variants,
# Sku the variants with a modem. File is the start of the file name, up to "_Win10_" or "_Win11_".
# Order matters: the first matching entry wins, so specific entries come first.
# ------------------------------------------------------------------
$SurfaceCatalog = @(
    # Surface Laptop Go / Studio before the generic Surface Laptop entries
    @{ Id = '105608'; Name = 'Surface Laptop Go 3';                               Rx = 'laptop go 3'; File = 'SurfaceLaptopGo3' }
    @{ Id = '104251'; Name = 'Surface Laptop Go 2';                               Rx = 'laptop go 2'; File = 'SurfaceLaptopGo2' }
    @{ Id = '102261'; Name = 'Surface Laptop Go';                                 Rx = 'laptop go$'; File = 'SurfaceLaptopGo' }
    @{ Id = '105610'; Name = 'Surface Laptop Studio 2';                           Rx = 'laptop studio 2'; File = 'SurfaceLaptopStudio2' }
    @{ Id = '103505'; Name = 'Surface Laptop Studio';                             Rx = 'laptop studio$'; File = 'SurfaceLaptopStudio' }
    # Surface Laptop
    @{ Id = '108884'; Name = 'Surface Laptop Ultra';                              Rx = 'laptop ultra'; File = 'SurfaceLaptopUltra' }
    @{ Id = '108876'; Name = 'Surface Laptop 13-inch 2nd Edition (Snapdragon)';   Rx = 'laptop.*13.?in.*2nd'; File = 'SurfaceLaptop13in2ndEditionwithSnapdragon' }
    @{ Id = '108705'; Name = 'Surface Laptop 8th Edition (Snapdragon)';           Rx = 'laptop.*8th'; Cpu = 'ARM'; File = 'SurfaceLaptop8withSnapdragon' }
    @{ Id = '108669'; Name = 'Surface Laptop for Business 8th Edition (Intel)';   Rx = 'laptop.*8th'; File = 'SurfaceLaptop8withIntel' }
    @{ Id = '108198'; Name = 'Surface Laptop 13-inch 1st Edition (Snapdragon)';   Rx = 'laptop.*13.?in'; Cpu = 'ARM'; File = 'SurfaceLaptop_13in_1st_Edition' }
    @{ Id = '108670'; Name = 'Surface Laptop 13-inch 1st Edition (Intel)';        Rx = 'laptop.*13.?in'; File = 'SurfaceLaptop13in1stEdIntel' }
    @{ Id = '108347'; Name = 'Surface Laptop 5G for Business 7th Edition (Intel)'; Rx = 'laptop.*(5g.*7th|7th.*5g)'; File = 'SurfaceLaptop7-5GforBusinesswithIntel' }
    @{ Id = '106120'; Name = 'Surface Laptop 7th Edition (Snapdragon)';           Rx = 'laptop.*7th'; Cpu = 'ARM'; File = 'SurfaceLaptop7_ARM' }
    @{ Id = '108014'; Name = 'Surface Laptop for Business 7th Edition (Intel)';   Rx = 'laptop.*7th'; File = 'SurfaceLaptop7withIntel' }
    @{ Id = '105946'; Name = 'Surface Laptop 6';                                  Rx = 'laptop 6'; File = 'SurfaceLaptop6forBusiness' }
    @{ Id = '104679'; Name = 'Surface Laptop 5';                                  Rx = 'laptop 5'; File = 'SurfaceLaptop5' }
    @{ Id = '102923'; Name = 'Surface Laptop 4 (AMD)';                            Rx = 'laptop 4'; Cpu = 'AMD'; File = 'SurfaceLaptop4_AMD' }
    @{ Id = '102924'; Name = 'Surface Laptop 4 (Intel)';                          Rx = 'laptop 4'; File = 'SurfaceLaptop4_Intel' }
    @{ Id = '100428'; Name = 'Surface Laptop 3 (AMD)';                            Rx = 'laptop 3'; Cpu = 'AMD'; File = 'SurfaceLaptop3_AMD' }
    @{ Id = '100429'; Name = 'Surface Laptop 3 (Intel)';                          Rx = 'laptop 3'; File = 'SurfaceLaptop3_Intel' }
    @{ Id = '57515';  Name = 'Surface Laptop 2';                                  Rx = 'laptop 2'; File = 'SurfaceLaptop2' }
    @{ Id = '55489';  Name = 'Surface Laptop';                                    Rx = 'laptop$'; File = 'SurfaceLaptop' }
    # Surface Pro
    @{ Id = '108877'; Name = 'Surface Pro 12-inch 2nd Edition (Snapdragon)';      Rx = 'pro.*12.?in.*2nd'; File = 'SurfacePro12in2ndEditionwithSnapdragon' }
    @{ Id = '108199'; Name = 'Surface Pro 12-inch 1st Edition';                   Rx = 'pro.*12.?in'; File = 'SurfacePro_12in_1st_Edition' }
    @{ Id = '108706'; Name = 'Surface Pro 12th Edition (Snapdragon)';             Rx = 'pro.*12th'; Cpu = 'ARM'; File = 'SurfacePro12withSnapdragon' }
    @{ Id = '108671'; Name = 'Surface Pro for Business 12th Edition (Intel)';     Rx = 'pro.*12th'; File = 'SurfacePro12withIntel' }
    @{ Id = '106119'; Name = 'Surface Pro 11th Edition (Snapdragon)';             Rx = 'pro.*11th'; Cpu = 'ARM'; File = 'SurfacePro11_ARM' }
    @{ Id = '108013'; Name = 'Surface Pro for Business 11th Edition (Intel)';     Rx = 'pro.*11th'; File = 'SurfacePro11withIntel' }
    @{ Id = '106292'; Name = 'Surface Pro 10 with 5G for Business';               Rx = 'pro 10.*5g'; File = 'SurfacePro10with5GforBusiness' }
    @{ Id = '105947'; Name = 'Surface Pro 10';                                    Rx = 'pro 10'; File = 'SurfacePro10forBusiness' }
    @{ Id = '105941'; Name = 'Surface Pro 9 with 5G (SQ3)';                       Rx = 'pro 9'; Cpu = 'ARM'; File = 'SurfacePro9-5G' }
    @{ Id = '104680'; Name = 'Surface Pro 9 (Intel)';                             Rx = 'pro 9'; File = 'SurfacePro9' }
    @{ Id = '103503'; Name = 'Surface Pro 8';                                     Rx = 'pro 8'; File = 'SurfacePro8' }
    @{ Id = '102633'; Name = 'Surface Pro 7+ and Surface Pro 7+ (LTE)';           Rx = 'pro 7(\+| ?plus)'; File = 'SurfacePro7+' }
    @{ Id = '100419'; Name = 'Surface Pro 7';                                     Rx = 'pro 7'; File = 'SurfacePro7' }
    @{ Id = '57514';  Name = 'Surface Pro 6';                                     Rx = 'pro 6'; File = 'SurfacePro6' }
    @{ Id = '56278';  Name = 'Surface Pro 5 (LTE)';                               Rx = 'pro$'; Sku = '1807'; File = 'SurfacePro' }
    @{ Id = '55484';  Name = 'Surface Pro 5 (Wi-Fi)';                             Rx = 'pro$'; Sku = '1796'; File = 'SurfacePro' }
    @{ Id = '49498';  Name = 'Surface Pro 4';                                     Rx = 'pro 4'; File = 'SurfacePro4' }
    @{ Id = '38826';  Name = 'Surface Pro 3';                                     Rx = 'pro 3'; File = 'SurfacePro3' }
    @{ Id = '49042';  Name = 'Surface Pro 2';                                     Rx = 'pro 2'; File = 'SurfacePro2' }
    @{ Id = '49038';  Name = 'Surface Pro';                                       Rx = 'pro$'; File = 'SurfacePro' }
    # Surface Book / Go / Studio / Surface 3
    @{ Id = '101315'; Name = 'Surface Book 3';                                    Rx = 'book 3'; File = 'SurfaceBook3' }
    @{ Id = '56261';  Name = 'Surface Book 2';                                    Rx = 'book 2'; File = 'SurfaceBook2' }
    @{ Id = '49497';  Name = 'Surface Book';                                      Rx = 'book$'; File = 'SurfaceBook' }
    @{ Id = '105609'; Name = 'Surface Go 4';                                      Rx = 'go 4'; File = 'SurfaceGo4' }
    @{ Id = '103504'; Name = 'Surface Go 3';                                      Rx = 'go 3'; File = 'SurfaceGo3' }
    @{ Id = '101304'; Name = 'Surface Go 2';                                      Rx = 'go 2'; File = 'SurfaceGo2' }
    @{ Id = '57601';  Name = 'Surface Go (LTE)';                                  Rx = 'surface go$'; Sku = '1825'; File = 'SurfaceGo' }
    @{ Id = '57439';  Name = 'Surface Go (Wi-Fi)';                                Rx = 'surface go$'; File = 'SurfaceGo' }
    @{ Id = '104681'; Name = 'Surface Studio 2+';                                 Rx = 'studio 2(\+| ?plus)'; File = 'SurfaceStudio2+' }
    @{ Id = '57593';  Name = 'Surface Studio 2';                                  Rx = 'studio 2'; File = 'SurfaceStudio2' }
    @{ Id = '54311';  Name = 'Surface Studio';                                    Rx = 'surface studio$'; File = 'SurfaceStudio' }
    @{ Id = '49039';  Name = 'Surface 3 (LTE, AT&T)';                             Rx = 'surface 3$'; Sku = '_US1'; File = 'Surface3_4GLTE-ATT' }
    @{ Id = '49920';  Name = 'Surface 3 (LTE, Verizon)';                          Rx = 'surface 3$'; Sku = '_US2'; File = 'Surface3_4GLTE-VZ' }
    @{ Id = '49041';  Name = 'Surface 3 (LTE, outside North America)';            Rx = 'surface 3$'; Sku = '_ROW'; File = 'Surface3_4GLTE-RestOfTheWorld' }
    # Microsoft has no pack for the North American LTE model (NAG)
    @{ Id = '49040';  Name = 'Surface 3 (Wi-Fi)';                                 Rx = 'surface 3$'; NotSku = '_NAG'; File = 'Surface3_WiFi' }
)

function Get-CpuKind {
    if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64' -or $env:PROCESSOR_ARCHITEW6432 -eq 'ARM64') { return 'ARM' }
    $id = [string]$env:PROCESSOR_IDENTIFIER
    if ($id -match 'AuthenticAMD|AMD') { return 'AMD' }
    if ($id -match 'ARMv8|Qualcomm|Snapdragon') { return 'ARM' }
    return 'Intel'
}

function Get-SurfaceModel([string]$model, [string]$sku) {
    $norm = ($model.ToLower() -replace '^microsoft ', '' -replace '[,()]', ' ' -replace '\bfor business\b', '' -replace '\s+', ' ').Trim()
    if ($norm -notmatch '^surface') { return $null }
    $cpu = Get-CpuKind
    foreach ($e in $SurfaceCatalog) {
        if ($norm -notmatch $e.Rx) { continue }
        if ($e.Cpu -and $e.Cpu -ne $cpu) { continue }
        if ($e.Sku -and ([string]$sku) -notmatch [regex]::Escape($e.Sku)) { continue }
        if ($e.NotSku -and ([string]$sku) -match [regex]::Escape($e.NotSku)) { continue }
        return $e
    }
    return $null
}

function Get-WinBuild {
    try { return [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop).CurrentBuildNumber } catch { return [Environment]::OSVersion.Version.Build }
}

# The models whose packs have this file name, for example SurfaceLaptop4_Intel_Win11_22631_26.091.11858.0.msi
function Get-SurfacePackOwner([string]$file) {
    if ((Split-Path -Leaf $file) -notmatch '^(.+?)_Win\d') { return }
    $start = $Matches[1]
    $SurfaceCatalog | Where-Object { $_.File -eq $start }
}

# Picks the .msi made for this Windows: the highest build that is not newer than this PC, first of the same
# Windows (10 or 11). A pack for a newer Windows is never picked, and neither is one of another model:
# the pages of Microsoft and the Downloads folder also hold those.
function Select-SurfaceMsi([string[]]$names, [int]$build, $entry = $null) {
    $win = 10
    if ($build -ge 22000) { $win = 11 }
    $items = @()
    foreach ($n in $names) {
        $file = Split-Path -Leaf $n
        if ($entry -and @(Get-SurfacePackOwner $file | ForEach-Object { $_.Id }) -notcontains $entry.Id) { continue }
        if ($file -match '_Win(10|11)_(\d{5})_([\d\.]+)(?:_[A-Za-z]+)?(?:_\d+)?\.msi$') {
            $items += [pscustomobject]@{ Path = $n; File = $file; Win = [int]$Matches[1]; Build = [int]$Matches[2]; Ver = $Matches[3] }
        }
    }
    $fit = @($items | Where-Object { $_.Build -le $build })
    if ($fit.Count -eq 0) { return $null }
    $sameWin = @($fit | Where-Object { $_.Win -eq $win })
    if ($sameWin.Count -gt 0) { $fit = $sameWin }
    $verKey = { $v = $_.Ver; if ($v -notmatch '\.') { $v += '.0' }; try { [version]$v } catch { [version]'0.0' } }
    return ($fit | Sort-Object Build, @{ Expression = $verKey } -Descending | Select-Object -First 1)
}

function Get-SurfaceMsiLinks([string]$id) {
    $url = 'https://www.microsoft.com/en-us/download/details.aspx?id=' + $id
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $r = Invoke-WebRequest -UseBasicParsing -Uri $url -TimeoutSec 60
        $links = @([regex]::Matches($r.Content, 'https://download\.microsoft\.com/download/[^"''\\\s<>]+\.msi') | ForEach-Object { $_.Value } | Select-Object -Unique)
        return $links
    } catch {
        Write-Line ('[X] Could not read the Microsoft download page: ' + $_.Exception.Message) 'Red'
        return @()
    }
}

function Get-SurfaceSaveFolder($entry) {
    foreach ($f in @(Get-DriverFolders)) {
        $t = Join-Path $f ('Surface\' + $entry.Id)
        try { New-Item -ItemType Directory -Force -Path $t -ErrorAction Stop | Out-Null; return $t } catch { }
    }
    return (Get-WrtpFolder ('Downloads\Surface\' + $entry.Id))
}

# Packs for this model that are on this PC or a USB stick already
function Find-LocalSurfaceMsi($entry) {
    $dirs = @(Get-DriverFolders)
    $dl = Join-Path (Get-SystemFolder 'UserProfile') 'Downloads'
    if (Test-Path -LiteralPath $dl) { $dirs += $dl }
    $dirs += (Get-WrtpPath 'Downloads')
    $found = @()
    foreach ($d in $dirs) {
        if (-not (Test-Path -LiteralPath $d)) { continue }
        # A name that belongs to two models, like SurfacePro_ or SurfaceGo_, does not tell which one it is for
        $found += @(Get-ChildItem -LiteralPath $d -Filter 'Surface*.msi' -Recurse -File -ErrorAction SilentlyContinue | Where-Object {
            $owner = @(Get-SurfacePackOwner $_.Name)
            $owner.Count -eq 1 -and $owner[0].Id -eq $entry.Id
        } | ForEach-Object { $_.FullName })
        # packs saved by WinRTP are kept in Surface\<download id>
        $own = Join-Path $d ('Surface\' + $entry.Id)
        if (Test-Path -LiteralPath $own) { $found += @(Get-ChildItem -LiteralPath $own -Filter '*.msi' -File -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }) }
    }
    return @($found | Select-Object -Unique)
}

# The file gets its real name only when all of it is there, so half a download is never taken for a pack
function Save-File([string]$url, [string]$target) {
    Write-Line ('   From: ' + $url) 'DarkGray'
    Write-Line ('   To  : ' + $target) 'DarkGray'
    $part = $target + '.part'
    if (Test-Path -LiteralPath $part) { Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue }
    try {
        Import-Module BitsTransfer -ErrorAction Stop
        Start-BitsTransfer -Source $url -Destination $part -DisplayName 'WinRTP Surface driver pack' -Description (Split-Path -Leaf $target) -ErrorAction Stop
        Move-Item -LiteralPath $part -Destination $target -Force -ErrorAction Stop
        return $true
    } catch {
        Write-Line ('   BITS download failed (' + $_.Exception.Message + '), trying a direct download...') 'DarkYellow'
    }
    try {
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $part -TimeoutSec 7200
        Move-Item -LiteralPath $part -Destination $target -Force -ErrorAction Stop
        return $true
    } catch {
        Add-Outcome $false
        Write-Line ('[X] Download failed: ' + $_.Exception.Message) 'Red'
        if (Test-Path -LiteralPath $part) { Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue }
        return $false
    }
}

# True when the file is intact and signed by this company
function Test-Signer([string]$path, [string]$company) {
    try { $sig = Get-AuthenticodeSignature -LiteralPath $path -ErrorAction Stop } catch { return $false }
    return ($sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -match ('(^|,\s*)O="?' + [regex]::Escape($company) + '"?(,|$)'))
}
# 'Microsoft' = intact and signed by Microsoft, 'Damaged' = changed or incomplete, 'Unknown' = anything else
function Get-PackTrust([string]$path) {
    try { $sig = Get-AuthenticodeSignature -LiteralPath $path -ErrorAction Stop } catch { return 'Unknown' }
    if ($sig.Status -eq 'HashMismatch') { return 'Damaged' }
    if ($sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -match '(^|,\s*)O=Microsoft Corporation(,|$)') { return 'Microsoft' }
    return 'Unknown'
}

# The pack may come from Downloads or a USB stick and is installed as Administrator,
# so a matching file name alone is not enough.
function Confirm-SurfaceMsi([string]$msi, [string]$source = $msi) {
    switch (Get-PackTrust $msi) {
        'Microsoft' { Write-Line '[OK] Signed by Microsoft.' 'Green'; return $true }
        'Damaged' {
            Add-Outcome $false
            Write-Line '[X] This file was changed or did not download completely, so it was not installed.' 'Red'
            Write-Line ('    Delete it and run this tool again: ' + $source) 'Yellow'
            return $false
        }
        default {
            Write-Line '[!] This file is not signed by Microsoft. Only continue if you downloaded it from microsoft.com yourself:' 'Yellow'
            Write-Line ('    ' + $source) 'Yellow'
            return (Test-Yes (Read-Choice 'Install it anyway? [y/N]:') $false)
        }
    }
}

# A pack in Downloads or on a USB stick can be changed by any program after it was checked. So the check and
# the installation both use a copy in a folder that only administrators can write to.
function Copy-ToSafeFolder([string]$file) {
    $safe = Get-WrtpFolder 'Downloads'
    if ([IO.Path]::GetFullPath($file).StartsWith([IO.Path]::GetFullPath($safe) + '\', [StringComparison]::OrdinalIgnoreCase)) { return $file }
    $dir = Get-WrtpFolder ('Downloads\Install-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $copy = Join-Path $dir (Split-Path -Leaf $file)
    Copy-Item -LiteralPath $file -Destination $copy -ErrorAction Stop
    return $copy
}
function Install-SurfaceMsi([string]$source) {
    Write-Step 'Preparing the driver pack...'
    try { $msi = Copy-ToSafeFolder $source }
    catch { Add-Outcome $false; Write-Line ('[X] The pack could not be copied: ' + $_.Exception.Message) 'Red'; return $false }
    try { return (Install-CheckedMsi $msi $source) }
    finally { if ($msi -ne $source) { Remove-Item -LiteralPath (Split-Path -Parent $msi) -Recurse -Force -ErrorAction SilentlyContinue } }
}
function Install-CheckedMsi([string]$msi, [string]$source) {
    if (-not (Confirm-SurfaceMsi $msi $source)) { return $false }
    Write-Step ('Installing ' + (Split-Path -Leaf $msi) + ' ...')
    Write-Line '   Keep the charger connected. The screen may flicker while drivers and firmware install.' 'Yellow'
    $log = Join-Path (Get-WrtpFolder 'Logs') ('Surface-' + (Get-WrtpStamp) + '.log')
    $p = Start-Process -FilePath (Join-Path (Get-SystemFolder 'System') 'msiexec.exe') -ArgumentList @('/i', ('"' + $msi + '"'), '/passive', '/norestart', '/l*v', ('"' + $log + '"')) -Wait -PassThru
    switch ($p.ExitCode) {
        0       { Write-Line '[OK] Surface drivers and firmware installed.' 'Green' }
        3010    { Write-Line '[OK] Installed. Restart the PC to finish (firmware updates run during the restart).' 'Green'; $script:NeedsRestart = $true }
        1602    { Write-Line '[!] Installation was cancelled.' 'Yellow' }
        1638    { Write-Line '[!] Another version of this pack is installed already. Nothing was changed.' 'Yellow' }
        default { Write-Line ('[X] msiexec finished with code ' + $p.ExitCode + '. Log: ' + $log) 'Red' }
    }
    if (@(1602, 1638) -notcontains $p.ExitCode) { Add-Outcome (@(0, 3010) -contains $p.ExitCode) }
    return (@(0, 1638, 3010) -contains $p.ExitCode)
}

# Downloads (or reuses) the right .msi for a model; installs it when $install is set
function Invoke-SurfacePack($entry, [bool]$install, [bool]$forThisPC) {
    $build = Get-WinBuild
    Write-Line ''
    Write-Line ('Model   : ' + $entry.Name) 'White'
    if ($forThisPC) { Write-Line ('Windows : build ' + $build) 'White' }
    if ($install) {
        Write-Line '[!] The pack also updates the firmware of this Surface. Firmware stays: a restore point does not bring the old one back.' 'Yellow'
        Write-Line '    Keep the charger connected and do not turn the device off.' 'Yellow'
        if (-not (Test-Yes (Read-Choice 'Continue? [y/N]:') $false)) { return }
    }

    $local = @(Find-LocalSurfaceMsi $entry)
    if ($local.Count -gt 0 -and $forThisPC) {
        $best = Select-SurfaceMsi $local $build $entry
        if ($best) {
            Write-Line ('[OK] Driver pack already on this PC / USB: ' + $best.Path) 'Green'
            $a = Read-Choice 'Use this file (no download needed)? [Y/N]:'
            if (Test-Yes $a $true) {
                if ($install) { [void](Install-SurfaceMsi $best.Path) }
                return
            }
        }
    }

    Write-Step 'Reading the official Microsoft download page...'
    $links = @(Get-SurfaceMsiLinks $entry.Id)
    if ($links.Count -eq 0) {
        Write-Line '[!] No .msi link was found (no internet, or the page is busy). Opening the page in the browser:' 'Yellow'
        Write-Line '    download the file whose name has your Windows build, then run this tool again.' 'Yellow'
        Open-WrtpLink ('https://www.microsoft.com/download/details.aspx?id=' + $entry.Id)
        return
    }
    Write-Line ('   ' + $links.Count + ' package(s) on the page:') 'Gray'
    foreach ($l in $links) { Write-Line ('     ' + (Split-Path -Leaf $l)) 'DarkGray' }

    if ($forThisPC) {
        $best = Select-SurfaceMsi $links $build $entry
    } else {
        # Preparing a USB stick for another device: ask which Windows it runs
        $w = Read-Choice 'Which Windows is on that device? [1] Windows 11 (default)  [2] Windows 10:'
        $b = 26100
        if ($w -eq '2') { $b = 19045 }
        $best = Select-SurfaceMsi $links $b $entry
        # Newer models only exist with a newer Windows than that
        if (-not $best -and $w -ne '2') { $best = Select-SurfaceMsi $links 99999 $entry }
    }
    if (-not $best) {
        Write-Line '[!] The page has no pack that is surely made for this model and this Windows. Opening it in the browser.' 'Yellow'
        Open-WrtpLink ('https://www.microsoft.com/download/details.aspx?id=' + $entry.Id)
        return
    }
    Write-Line ''
    Write-Line ('Best match: ' + $best.File) 'Cyan'
    $folder = Get-SurfaceSaveFolder $entry
    $target = Join-Path $folder $best.File
    if (Test-Path -LiteralPath $target) {
        Write-Line ('   Already downloaded: ' + $target) 'Green'
    } else {
        $a = Read-Choice 'Download it now? (Surface packs are usually 300 MB - 1.5 GB) [Y/N]:'
        if (-not (Test-Yes $a $true)) { return }
        Write-Step 'Downloading...'
        if (-not (Save-File $best.Path $target)) { return }
        Write-Line ('[OK] Saved: ' + $target) 'Green'
    }
    if ($install) { [void](Install-SurfaceMsi $target) }
    else { Write-Line 'The file is ready. On the Surface, open WinRTP > Drivers > Surface Driver Pack and it will be used without internet.' 'Green' }
}

function Select-SurfaceFromList {
    Write-Line ''
    $i = 1
    foreach ($e in $SurfaceCatalog) { Write-Line (('[' + $i + ']').PadRight(6) + $e.Name) 'Cyan'; $i++ }
    $c = Read-Choice 'Model number (0 = cancel):'
    if ($c -match '^\d+$') {
        $n = [int]$c
        if ($n -ge 1 -and $n -le $SurfaceCatalog.Count) { return $SurfaceCatalog[$n - 1] }
    }
    return $null
}

function Show-SurfaceMenu {
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    $model = ([string]$cs.Model).Trim()
    $sku = ([string]$cs.SystemSKUNumber).Trim()
    $entry = Get-SurfaceModel $model $sku
    while ($true) {
        Write-Line ''
        if ($entry) {
            Write-Line ('This device: ' + $model + '   ->   ' + $entry.Name + '  (' + (Get-CpuKind) + ')') 'White'
        } elseif (-not $model) {
            Write-Line 'Windows did not say which device this is. You can still prepare a USB stick for a Surface.' 'Yellow'
        } elseif ($model -match '^(Microsoft )?Surface') {
            Write-Line ('This device: ' + $model + ' (no dedicated driver pack in the list; use Windows Update)') 'Yellow'
        } else {
            Write-Line ('This device is not a Surface (' + $model + '). You can still prepare a USB stick for one.') 'Gray'
        }
        Write-Rule
        if ($entry) { Write-Line '[1] Install the official driver & firmware pack for THIS Surface (recommended)' 'Green' }
        Write-Line '[2] Download the pack for another Surface model (to the USB Drivers folder)' 'Cyan'
        Write-Line '[3] Install a Surface .msi file I already have' 'Cyan'
        Write-Line '[4] Open the official Microsoft download page' 'Cyan'
        Write-Line '[0] Done' 'Red'
        Write-Rule
        $c = Read-Choice 'Choose:'
        switch ($c) {
            '1' { if ($entry) { Invoke-SurfacePack $entry $true $true } }
            '2' { $e = Select-SurfaceFromList; if ($e) { Invoke-SurfacePack $e $false $false } }
            '3' {
                $msi = ''
                try {
                    Add-Type -AssemblyName System.Windows.Forms
                    $dlg = New-Object System.Windows.Forms.OpenFileDialog
                    $dlg.Filter = 'Surface driver pack (*.msi)|*.msi'
                    $dlg.Title = 'Select the Surface .msi file'
                    if ($dlg.ShowDialog() -eq 'OK') { $msi = $dlg.FileName }
                } catch { $msi = (Read-Choice 'Path of the .msi file:').Trim('"') }
                if ($msi -and (Test-Path -LiteralPath $msi)) {
                    $owner = @(Get-SurfacePackOwner $msi)
                    if ($owner.Count -gt 0 -and (-not $entry -or @($owner | ForEach-Object { $_.Id }) -notcontains $entry.Id)) {
                        Write-Line ('[X] This is the pack for ' + (@($owner | ForEach-Object { $_.Name }) -join ' / ') + ', not for this device. It was not installed.') 'Red'
                        continue
                    }
                    if ($owner.Count -ne 1) {
                        Write-Line '[!] The file name does not say for sure which device this pack is for.' 'Yellow'
                        if (-not (Test-Yes (Read-Choice 'Install it anyway? [y/N]:') $false)) { continue }
                    }
                    Write-Line '[!] The pack also updates the firmware. Firmware stays: a restore point does not bring the old one back.' 'Yellow'
                    if (-not (Test-Yes (Read-Choice ('Install ' + (Split-Path -Leaf $msi) + '? [y/N]:')) $false)) { continue }
                    [void](Install-SurfaceMsi $msi)
                }
            }
            '4' {
                if ($entry) { Open-WrtpLink ('https://www.microsoft.com/download/details.aspx?id=' + $entry.Id) }
                else { Open-WrtpLink 'https://learn.microsoft.com/surface/manage-surface-driver-and-firmware-updates' }
            }
            '0' { return }
            ''  { return }
        }
    }
}

# ------------------------------------------------------------------
# Official full driver install, per laptop maker
#   Dell   : Dell Command | Update CLI (dcu-cli.exe)            - fully automatic
#   HP     : HP Image Assistant (HPImageAssistant.exe)          - fully automatic (HP business models)
#   Lenovo : Lenovo System Update (tvsu.exe)                    - automatic (Think* models)
#   Surface: Microsoft driver & firmware .msi for the model    - fully automatic
#   Others : Windows Update (drivers published by the maker) + the maker's own app / support page
# Everything comes from the maker's own servers. Logs and downloads go to C:\Program Files\WinRTP, where only
# administrators can change them.
# ------------------------------------------------------------------
function Get-OemLog([string]$name) { return (Join-Path (Get-WrtpFolder 'Logs') ($name + '-' + (Get-WrtpStamp) + '.log')) }

function Find-FirstFile([string[]]$paths) {
    foreach ($p in $paths) { if ($p -and (Test-Path -LiteralPath $p -PathType Leaf)) { return $p } }
    return ''
}

function Install-WingetPackage([string]$id, [string]$source = 'winget') {
    $winget = Get-WrtpWinget
    if (-not $winget) {
        Write-Line '[X] Winget (App Installer) is not available on this PC.' 'Red'
        Add-Outcome $false
        return $false
    }
    Write-Step ('Installing ' + $id + ' from the official source (winget)...')
    # Out-Host: winget's own text must not become part of the answer of this function
    & $winget install --id $id --exact --source $source --silent --accept-source-agreements --accept-package-agreements | Out-Host
    return (Add-WingetOutcome $LASTEXITCODE)
}

# ---------------- Dell ----------------
$DellCodes = @{
    0 = 'Done.'; 1 = 'Done - restart the PC to finish.'; 2 = 'Unknown application error.'
    3 = 'This PC is not made by Dell.'; 4 = 'Not running as Administrator.'; 5 = 'A restart is pending from an earlier update - restart and run again.'
    6 = 'Dell Command | Update is already running.'; 7 = 'This Dell model is not supported by Dell Command | Update.'
    500 = 'No updates found - this Dell is up to date.'; 501 = 'Error while checking for updates.'; 503 = 'Download error while checking.'
    1002 = 'Download error while installing.'; 2001 = 'Driver restore failed.'; 2005 = 'Download error during driver restore.'
    2006 = 'Advanced Driver Restore is disabled.'; 3000 = 'Dell Client Management Service is not running.'
}
function Get-DellCli {
    return (Find-FirstFile @((Join-Path (Get-SystemFolder 'ProgramFiles') 'Dell\CommandUpdate\dcu-cli.exe'), (Join-Path (Get-SystemFolder 'ProgramFilesX86') 'Dell\CommandUpdate\dcu-cli.exe')))
}
function Invoke-DellOfficial([bool]$bios) {
    $cli = Get-DellCli
    if (-not $cli) {
        [void](Install-WingetPackage 'Dell.CommandUpdate.Universal')
        $cli = Get-DellCli
    }
    if (-not $cli) {
        Write-Line '[X] Dell Command | Update could not be installed. Opening the Dell drivers page.' 'Red'
        Open-WrtpLink 'https://www.dell.com/support/home/'
        return $false
    }
    Write-Line ''
    $what = 'drivers, apps'
    if ($bios) { $what = 'drivers, apps, BIOS, firmware' }
    Write-Line ('[1] Install all available Dell updates (' + $what + ')') 'Cyan'
    Write-Line '[2] Fresh Windows: install the complete base driver set for this model (Advanced Driver Restore)' 'Cyan'
    $c = Read-Choice 'Choose [1/2] (default 1):'
    $log = Get-OemLog 'Dell'
    if ($c -eq '2') {
        Write-Step 'Downloading and installing the Dell base drivers for this model...'
        & $cli /configure -advancedDriverRestore=enable -silent | Out-Null
        & $cli /driverInstall -reboot=disable ('-outputLog=' + $log) | Out-Host
    } else {
        $types = 'driver,application,others'
        if ($bios) { $types = 'bios,firmware,driver,application,others' }
        Write-Step 'Dell Command | Update is checking and installing official Dell updates...'
        $args2 = @('/applyUpdates', '-reboot=disable', ('-updateType=' + $types), ('-outputLog=' + $log))
        if ($bios) { $args2 += '-autoSuspendBitLocker=enable' }
        & $cli @args2 | Out-Host
    }
    $rc = $LASTEXITCODE
    $msg = $DellCodes[[int]$rc]
    if (-not $msg) { $msg = 'Finished with code ' + $rc + '.' }
    $color = 'Yellow'
    if (@(0, 1, 500) -contains $rc) { $color = 'Green' }
    Write-Line ('[Dell] ' + $msg) $color
    Write-Line ('       Log: ' + $log) 'DarkGray'
    if ($rc -eq 1) { $script:NeedsRestart = $true }
    $ok = (@(0, 1, 500) -contains $rc)
    Add-Outcome $ok
    return $ok
}

# ---------------- HP ----------------
$HpCodes = @{
    0 = 'Done.'; 256 = 'No updates found - this HP is up to date.'; 257 = 'No updates were selected.'
    3010 = 'Done - restart the PC to finish.'; 3011 = 'Done, but some packages need manual install (see the report).'
    3020 = 'Some packages failed to install (see the report).'; 4096 = 'This HP model is not supported by HP Image Assistant (usually a home model).'
    4097 = 'Invalid parameters.'; 4098 = 'No internet connection.'; 4102 = 'TLS 1.2 or higher is required.'
    4104 = 'No reference for this exact Windows version - a generic list was used.'; 8199 = 'A SoftPaq download failed.'; 8200 = 'A SoftPaq extraction failed.'
}
# HP puts it in C:\SWSetup, where every program can change it. WinRTP starts it as administrator, so it keeps
# a copy of its own in a folder that only administrators can write to.
function Get-HpiaExe { return (Find-FirstFile @((Join-Path (Get-WrtpPath 'Tools\HPIA') 'HPImageAssistant.exe'))) }
function Install-Hpia {
    $winget = Get-WrtpWinget
    if (-not $winget) { Write-Line '[X] Winget (App Installer) is not available on this PC.' 'Red'; return }
    Write-Step 'Downloading HP Image Assistant from HP (winget)...'
    $dl = Get-WrtpFolder ('Downloads\HPIA-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    try {
        & $winget download --id HP.ImageAssistant --exact --source winget --download-directory $dl --accept-source-agreements --accept-package-agreements | Out-Host
        $setup = Get-ChildItem -LiteralPath $dl -Filter '*.exe' -File | Select-Object -First 1
        if (-not $setup) { return }
        if (-not (Test-Signer $setup.FullName 'HP Inc.')) { Write-Line '[X] The download is not signed by HP, so it was not started.' 'Red'; return }
        # /s silent, /e extract only, /f folder
        Start-Process -FilePath $setup.FullName -ArgumentList ('/s /e /f "' + (Get-WrtpFolder 'Tools\HPIA') + '"') -Wait
    } finally { Remove-Item -LiteralPath $dl -Recurse -Force -ErrorAction SilentlyContinue }
}
function Invoke-HPOfficial([bool]$bios, $pc) {
    $exe = Get-HpiaExe
    if (-not $exe) { Install-Hpia; $exe = Get-HpiaExe }
    if (-not $exe) { Write-Line '[X] HP Image Assistant could not be installed.' 'Red'; Add-Outcome $false; return $false }
    if (-not (Test-Signer $exe 'HP Inc.')) {
        Write-Line ('[X] This copy is not signed by HP, so it was not started: ' + $exe) 'Red'
        Add-Outcome $false
        return $false
    }
    $cat = 'Drivers,Software'
    if ($bios) { $cat = 'Drivers,Software,BIOS,Firmware' }
    $report = Get-WrtpFolder 'HPIA\Report'
    $dl = Get-WrtpFolder 'HPIA\SoftPaqs'
    Write-Step 'HP Image Assistant is analyzing this HP and installing the official SoftPaqs...'
    Write-Line '   A progress window opens; this can take 10-40 minutes.' 'DarkGray'
    $p = Start-Process -FilePath $exe -ArgumentList @('/Operation:Analyze', '/Action:Install', ('/Category:' + $cat), '/Selection:All',
        '/Noninteractive', '/AutoCleanup', ('/ReportFolder:"' + $report + '"'), ('/SoftpaqDownloadFolder:"' + $dl + '"')) -Wait -PassThru
    $rc = $p.ExitCode
    $msg = $HpCodes[[int]$rc]
    if (-not $msg) { $msg = 'Finished with code ' + $rc + '.' }
    $ok = (@(0, 256, 257, 3010, 3011, 4104) -contains $rc)
    $color = 'Yellow'
    if ($ok) { $color = 'Green' }
    Write-Line ('[HP] ' + $msg) $color
    Write-Line ('     Report: ' + $report) 'DarkGray'
    if ($rc -eq 3010) { $script:NeedsRestart = $true }
    Add-Outcome $ok
    if ($rc -eq 4096) {
        Write-Line '     For HP home models (Pavilion, Envy, Omen, Victus) HP Support Assistant is the official tool.' 'Yellow'
        $a = Read-Choice 'Install HP Support Assistant now? [Y/N]:'
        if (Test-Yes $a $true) {
            if (Install-WingetPackage 'HP.SupportAssistant') { Write-Line '[OK] Open HP Support Assistant from Start > Updates > Check for updates.' 'Green' }
        }
        Open-WrtpLink 'https://support.hp.com/drivers'
    }
    return $ok
}

# ---------------- Lenovo ----------------
function Get-LenovoTvsu {
    return (Find-FirstFile @((Join-Path (Get-SystemFolder 'ProgramFilesX86') 'Lenovo\System Update\tvsu.exe'), (Join-Path (Get-SystemFolder 'ProgramFiles') 'Lenovo\System Update\tvsu.exe')))
}
function Invoke-LenovoOfficial([bool]$bios, $pc) {
    $think = ($pc.Model -match 'Think')
    if (-not $think) {
        Write-Line 'Lenovo home models (IdeaPad, Yoga, Legion, LOQ) get their drivers from Lenovo Vantage.' 'Yellow'
        Write-Line '[1] Install Lenovo Vantage (Microsoft Store) and check for updates there (recommended)' 'Cyan'
        Write-Line '[2] Try Lenovo System Update anyway (automatic)' 'Cyan'
        $c = Read-Choice 'Choose [1/2] (default 1):'
        if ($c -ne '2') {
            if (Install-WingetPackage '9WZDNCRFJ4MV' 'msstore') { Write-Line '[OK] Open Lenovo Vantage > Device > System Update > Check for updates.' 'Green' }
            Open-WrtpLink 'https://pcsupport.lenovo.com/'
            return $true
        }
    }
    $tvsu = Get-LenovoTvsu
    if (-not $tvsu) {
        Write-Line '   Note: Lenovo is replacing System Update with Commercial Vantage (System Update support ends March 2027).' 'DarkGray'
        [void](Install-WingetPackage 'Lenovo.SystemUpdate')
        $tvsu = Get-LenovoTvsu
    }
    if (-not $tvsu) { Write-Line '[X] Lenovo System Update could not be installed.' 'Red'; Add-Outcome $false; Open-WrtpLink 'https://pcsupport.lenovo.com/'; return $false }
    # System Update reads the command line from this policy value when started with /CM
    $key = 'HKLM:\SOFTWARE\Policies\Lenovo\System Update\UserSettings\General'
    $types = '1,2'
    $reboots = '3'
    if ($bios) { $types = '1,2,3,4'; $reboots = '1,3,4,5' }
    $cmd = '/CM -search A -action INSTALL -packagetypes ' + $types + ' -includerebootpackages ' + $reboots + ' -noreboot -noicon -nolicense'
    $old = Get-WrtpReg $key 'AdminCommandLine'
    $new = Get-WrtpFirstMissingKey $key
    Set-WrtpReg $key 'AdminCommandLine' 'String' $cmd
    Write-Step 'Lenovo System Update is checking and installing official Lenovo updates...'
    if ($bios) { Write-Line '   BIOS/firmware packages can ask to restart: keep the charger connected.' 'Yellow' }
    try { $p = Start-Process -FilePath $tvsu -ArgumentList '/CM' -Wait -PassThru }
    finally {
        # Put the policy back the way it was. The other values of this key are not touched.
        if ($old.HasValue) { Set-WrtpReg $key 'AdminCommandLine' $old.Kind $old.Text }
        else {
            Remove-WrtpReg $key 'AdminCommandLine'
            if ($new) { Remove-WrtpEmptyKey $key $new }
        }
    }
    $ok = ($p.ExitCode -eq 0)
    Add-Outcome $ok
    if ($ok) { Write-Line '[Lenovo] System Update finished. What it installed is in the history of the System Update app.' 'Green' }
    else { Write-Line ('[Lenovo] System Update ended with code ' + $p.ExitCode + '. Its log is in the System Update app.') 'Yellow' }
    return $ok
}

# ---------------- Other makers (no official command-line tool) ----------------
function Invoke-OtherOfficial($pc) {
    $page = @{
        'Acer'     = @('https://www.acer.com/us-en/support/drivers-and-manuals', '9P8BB54NQNQ4', 'Acer Care Center S')
        'Dynabook' = @('https://support.dynabook.com/', '', '')
        'ASUS'     = @('https://www.asus.com/support/download-center/', '9N7R5S6B0ZZH', 'MyASUS')
        'MSI'      = @('https://www.msi.com/support/download', '9NVMNJCR03XV', 'MSI Center')
        'Samsung'  = @('https://www.samsung.com/support/', '', '')
        'Huawei'   = @('https://consumer.huawei.com/en/support/', '', '')
        'Gigabyte' = @('https://www.gigabyte.com/Support', '', '')
    }
    $name = $pc.Brand
    if (-not $name) { $name = $pc.Maker }
    Write-Line ($name + ' has no official automatic command-line driver tool, so WinRTP uses:') 'White'
    Write-Line '  - Windows Update: makers publish their laptop drivers there (installed in the next step)' 'Gray'
    $info = $page[$pc.Brand]
    if ($info -and $info[1]) {
        Write-Line ('  - ' + $info[2] + ': the maker''s own driver app') 'Gray'
        $a = Read-Choice ('Install ' + $info[2] + ' (Microsoft Store)? [Y/N]:')
        if (Test-Yes $a $true) { if (Install-WingetPackage $info[1] 'msstore') { Write-Line ('[OK] Open ' + $info[2] + ' and run its driver / system update.') 'Green' } }
    }
    if ($info) {
        Write-Line ('  - The official drivers page: ' + $info[0]) 'Gray'
        if ($pc.Serial) { Write-Line ('    Serial number for the page: ' + $pc.Serial) 'Cyan' }
        $a = Read-Choice 'Open the official drivers page now? [Y/N]:'
        if (Test-Yes $a $true) { Open-WrtpLink $info[0] }
    }
    return $true
}

function Invoke-OfficialDrivers($pc) {
    $bios = $false
    if (@('Dell', 'HP', 'Lenovo') -contains $pc.Brand) {
        Write-Line ''
        Write-Line 'BIOS and firmware updates are included only if you agree: keep the charger connected and do not turn the PC off.' 'Yellow'
        $b = Read-Choice 'Also install BIOS / firmware updates? [Y/N] (default N):'
        $bios = Test-Yes $b $false
    }
    switch ($pc.Brand) {
        'Dell'      { return (Invoke-DellOfficial $bios) }
        'HP'        { return (Invoke-HPOfficial $bios $pc) }
        'Lenovo'    { return (Invoke-LenovoOfficial $bios $pc) }
        'Microsoft' {
            $csx = Get-CimInstance Win32_ComputerSystem
            $e = Get-SurfaceModel ([string]$csx.Model) ([string]$csx.SystemSKUNumber)
            if ($e) { Invoke-SurfacePack $e $true $true; return $true }
            Write-Line 'No dedicated Surface pack for this model; Windows Update has its drivers.' 'Yellow'
            return $true
        }
        default     { return (Invoke-OtherOfficial $pc) }
    }
}

# ------------------------------------------------------------------
# Laptop maker / chip maker official tools
# ------------------------------------------------------------------
function Get-VendorOptions($pc) {
    $o = @()
    $sn = ''
    if ($pc.Serial -and $pc.Serial -notmatch 'To Be Filled|Default|^0+$|System Serial|\s') { $sn = $pc.Serial }
    switch ($pc.Brand) {
        'Dell' {
            $o += @{ Name = 'Dell Command | Update (official Dell driver updater)'; Id = 'Dell.CommandUpdate.Universal'; Src = 'winget' }
            if ($sn) { $o += @{ Name = 'Open Dell drivers page for this PC (Service Tag ' + $sn + ')'; Url = 'https://www.dell.com/support/home/product-support/servicetag/' + $sn + '/drivers' } }
            else { $o += @{ Name = 'Open Dell drivers page'; Url = 'https://www.dell.com/support/home/' } }
        }
        'HP' {
            $o += @{ Name = 'HP Support Assistant (official HP driver updater)'; Id = 'HP.SupportAssistant'; Src = 'winget' }
            $o += @{ Name = 'HP Image Assistant (for HP business PCs)'; Id = 'HP.ImageAssistant'; Src = 'winget' }
            $o += @{ Name = 'Open HP drivers page'; Url = 'https://support.hp.com/drivers' }
        }
        'Lenovo' {
            if ($pc.Model -match 'Think') { $o += @{ Name = 'Lenovo System Update (ThinkPad / ThinkCentre)'; Id = 'Lenovo.SystemUpdate'; Src = 'winget' } }
            $o += @{ Name = 'Lenovo Vantage (Microsoft Store)'; Id = '9WZDNCRFJ4MV'; Src = 'msstore' }
            if (-not ($pc.Model -match 'Think')) { $o += @{ Name = 'Lenovo System Update'; Id = 'Lenovo.SystemUpdate'; Src = 'winget' } }
            $o += @{ Name = 'Open Lenovo drivers page'; Url = 'https://pcsupport.lenovo.com/' }
        }
        'ASUS' {
            $o += @{ Name = 'MyASUS (Microsoft Store)'; Id = '9N7R5S6B0ZZH'; Src = 'msstore' }
            $o += @{ Name = 'Armoury Crate (ASUS ROG / TUF)'; Id = 'Asus.ArmouryCrate'; Src = 'winget' }
            $o += @{ Name = 'Open ASUS download center'; Url = 'https://www.asus.com/support/download-center/' }
        }
        'Acer' {
            $o += @{ Name = 'Acer Care Center S (Microsoft Store)'; Id = '9P8BB54NQNQ4'; Src = 'msstore' }
            $o += @{ Name = 'Open Acer drivers page'; Url = 'https://www.acer.com/us-en/support/drivers-and-manuals' }
        }
        'MSI' {
            $o += @{ Name = 'MSI Center (Microsoft Store)'; Id = '9NVMNJCR03XV'; Src = 'msstore' }
            $o += @{ Name = 'Open MSI download page'; Url = 'https://www.msi.com/support/download' }
        }
        'Samsung'   { $o += @{ Name = 'Open Samsung PC support page'; Url = 'https://www.samsung.com/support/' } }
        'Huawei'    { $o += @{ Name = 'Open Huawei PC support page'; Url = 'https://consumer.huawei.com/en/support/' } }
        'Dynabook'  { $o += @{ Name = 'Open Dynabook (Toshiba) support page'; Url = 'https://support.dynabook.com/' } }
        'Microsoft' { $o += @{ Name = 'Surface driver & firmware pack (official .msi for this exact model)'; Action = 'surface' } }
        'Gigabyte'  { $o += @{ Name = 'Open Gigabyte support page'; Url = 'https://www.gigabyte.com/Support' } }
    }
    if ($pc.CpuVendor -eq 'Intel' -or $pc.Gpus -contains 'Intel') {
        $o += @{ Name = 'Intel Driver & Support Assistant (chipset, graphics, Wi-Fi, Bluetooth)'; Id = 'Intel.IntelDriverAndSupportAssistant'; Src = 'winget' }
    }
    if ($pc.Gpus -contains 'NVIDIA') { $o += @{ Name = 'Open NVIDIA App download page (GeForce drivers)'; Url = 'https://www.nvidia.com/en-us/software/nvidia-app/' } }
    if ($pc.Gpus -contains 'AMD' -or $pc.CpuVendor -eq 'AMD') { $o += @{ Name = 'Open AMD drivers page (auto-detect tool, chipset and Radeon)'; Url = 'https://www.amd.com/en/support/download/drivers.html' } }
    return $o
}

function Install-VendorTool($opt) {
    if ($opt.Action -eq 'surface') { Show-SurfaceMenu; return }
    if ($opt.Url) {
        Write-Line ('Opening ' + $opt.Url) 'Cyan'
        Open-WrtpLink $opt.Url
        return
    }
    $winget = Get-WrtpWinget
    if (-not $winget) {
        Write-Line '[X] Winget (App Installer) is not available. Install "App Installer" from the Microsoft Store first.' 'Red'
        Add-Outcome $false
        return
    }
    Write-Step ('Installing ' + $opt.Name + '...')
    & $winget install --id $opt.Id --exact --source $opt.Src --accept-source-agreements --accept-package-agreements | Out-Host
    $code = $LASTEXITCODE
    if (Add-WingetOutcome $code) {
        Write-Line '[OK] Installed. Open it from the Start menu and run its "Check for updates" / "Scan" option.' 'Green'
    } else {
        Write-Line ('[X] Winget could not install it (code ' + $code + ').') 'Red'
    }
}

function Show-VendorMenu($pc) {
    while ($true) {
        $opts = @(Get-VendorOptions $pc)
        Write-Line ''
        if ($pc.Brand) { Write-Line ('Detected maker: ' + $pc.Brand) 'White' }
        else { Write-Line ('Maker "' + $pc.Maker + '" has no dedicated tool here; chip makers are listed below.') 'White' }
        if ($opts.Count -eq 0) {
            Write-Line 'No official tool was found for this PC. Windows Update is the best source.' 'Yellow'
            return
        }
        Write-Rule
        $i = 1
        foreach ($op in $opts) {
            $how = '[page]'
            if ($op.Id) { $how = '[install]' }
            if ($op.Action) { $how = '[run]' }
            Write-Line ('[' + $i + '] ' + $how.PadRight(10) + $op.Name) 'Cyan'
            $i++
        }
        Write-Line '[0] Done' 'Red'
        Write-Rule
        $c = Read-Choice 'Choose:'
        if ($c -eq '0' -or $c -eq '') { return }
        if ($c -match '^\d+$') {
            $n = [int]$c
            if ($n -ge 1 -and $n -le $opts.Count) { Install-VendorTool $opts[$n - 1] }
        }
    }
}

# What changed. When Windows could not list the devices, no number is made up.
function Show-DriverResult($before, [bool]$beforeRead, $after) {
    if ($beforeRead -and $script:DevicesRead) {
        Write-Line ('Before: ' + @($before).Count + ' device(s) with problems   ->   Now: ' + @($after).Count) 'White'
    }
    Show-Problems $after
}

# ------------------------------------------------------------------
# Actions
# ------------------------------------------------------------------
# Loaded by the tests: nothing runs
if ($MyInvocation.InvocationName -eq '.') { return }
if (-not (Test-IsAdmin)) {
    Write-Line '[!] Not running as Administrator: installing drivers will fail. Start WinRTP as Administrator.' 'Red'
}

switch ($Action) {
    'scan' {
        Write-Title 'Driver Center - Device Scan'
        $probs = @(Get-ProblemDevices)
        $pc = Get-PCInfo $probs
        Show-PCHeader $pc
        Write-Line ''
        Show-Problems $probs
        if ($probs.Count -gt 0) {
            Write-Line 'Next step: run "Smart Driver Install" to fix them automatically.' 'Yellow'
            Write-Line 'You can also search a Hardware ID on the maker''s site or on catalog.update.microsoft.com' 'DarkGray'
        }
    }

    'windows-update' {
        Write-Title 'Driver Center - Windows Update Drivers'
        [void](Install-WindowsUpdateDrivers)
    }

    'vendor' {
        Write-Title 'Driver Center - Manufacturer Driver Tools'
        $pc = Get-PCInfo @(Get-ProblemDevices)
        Show-PCHeader $pc
        Show-VendorMenu $pc
    }

    'oem' {
        Write-Title 'Official Drivers for This Laptop'
        $before = @(Get-ProblemDevices)
        $beforeRead = $script:DevicesRead
        $pc = Get-PCInfo $before
        Show-PCHeader $pc
        Write-Line ''
        Show-Problems $before
        [void](Invoke-OfficialDrivers $pc)
        Write-Line ''
        Write-Line 'Last step - Windows Update drivers (fills in anything the maker tool did not cover)' 'Magenta'
        [void](Install-WindowsUpdateDrivers)
        Invoke-DeviceRescan
        $after = @(Get-ProblemDevices)
        Write-Title 'Result'
        Show-DriverResult $before $beforeRead $after
    }

    'surface' {
        Write-Title 'Driver Center - Microsoft Surface Driver & Firmware Pack'
        Show-SurfaceMenu
    }

    'folder' {
        Write-Title 'Driver Center - Install Drivers from a Folder / USB'
        $before = @(Get-ProblemDevices)
        $beforeRead = $script:DevicesRead
        Show-Problems $before
        $folder = Select-DriverFolder $Path
        if ($folder) {
            [void](Install-FromFolder $folder $before $true)
            Invoke-DeviceRescan
            $after = @(Get-ProblemDevices)
            Write-Line ''
            Show-DriverResult $before $beforeRead $after
        }
    }

    'auto' {
        Write-Title 'Smart Driver Install'
        $before = @(Get-ProblemDevices)
        $beforeRead = $script:DevicesRead
        $pc = Get-PCInfo $before
        Show-PCHeader $pc
        Write-Line ''
        Show-Problems $before

        $a = Read-Choice 'Create a restore point first (recommended)? [Y/N]:'
        if (Test-Yes $a $true) {
            # The system engine checks that Windows really made it: by itself Windows skips a second one on the same day
            & ($PSHOME + '\powershell.exe') -NoProfile -ExecutionPolicy Bypass -File (Join-Path (Split-Path -Parent $PSCommandPath) 'WinRTP-System.ps1') -Action create_restore_point | Out-Host
            if ($LASTEXITCODE -ne 0) {
                $a = Read-Choice 'There is no new restore point. Install drivers anyway? [y/N]:'
                if (-not (Test-Yes $a $false)) { exit 2 }
            }
        }

        # 1) drivers Windows already has
        Write-Line ''
        Write-Line 'Step 1 of 3 - Drivers already on this PC' 'Magenta'
        Invoke-DeviceRescan
        $now = @(Get-ProblemDevices)

        # 2) offline folder on the USB stick
        Write-Line ''
        Write-Line 'Step 2 of 3 - Drivers folder on the USB stick (offline)' 'Magenta'
        $folders = @(Get-DriverFolders)
        if ($now.Count -eq 0) {
            Write-Line '   No device is missing a driver, skipped.' 'DarkGray'
        } elseif ($folders.Count -eq 0) {
            Write-Line '   No "Drivers" folder found next to WinRTP.exe or on any drive, skipped.' 'DarkGray'
        } else {
            foreach ($f in $folders) {
                if ($now.Count -eq 0) { break }
                if (Test-FolderToAskAbout $f) {
                    $a = Read-Choice ('Use the drivers in ' + $f + '? Only if you put them there yourself. [y/N]:')
                    if (-not (Test-Yes $a $false)) { continue }
                }
                [void](Install-FromFolder $f $now $false)
                Invoke-DeviceRescan
                $now = @(Get-ProblemDevices)
            }
        }

        # 3) The maker's official tool (Dell / HP / Lenovo / Surface run automatically)
        if (@('Dell', 'HP', 'Lenovo', 'Microsoft') -contains $pc.Brand) {
            Write-Line ''
            $bn = $pc.Brand
            if ($bn -eq 'Microsoft') { $bn = 'Surface' }
            Write-Line ('Official ' + $bn + ' drivers - straight from ' + $bn + '''s own update tool') 'Magenta'
            $a = Read-Choice ('Install the official ' + $bn + ' drivers for this model (recommended)? [Y/N]:')
            if (Test-Yes $a $true) { [void](Invoke-OfficialDrivers $pc); Invoke-DeviceRescan }
        }

        # 4) Microsoft Windows Update
        Write-Line ''
        Write-Line 'Step 3 of 3 - Microsoft Windows Update driver catalog' 'Magenta'
        [void](Install-WindowsUpdateDrivers)
        Invoke-DeviceRescan
        $after = @(Get-ProblemDevices)

        Write-Title 'Result'
        Show-PCHeader $pc
        Write-Line ''
        Show-DriverResult $before $beforeRead $after
        if ($after.Count -gt 0) {
            Write-Line 'Some devices still need a driver. The laptop maker''s tool usually has them.' 'Yellow'
            $v = Read-Choice 'Open the manufacturer driver tools now? [Y/N]:'
            if (Test-Yes $v $true) { Show-VendorMenu $pc }
        }
    }
}
if (-not $script:DevicesRead) { Add-Outcome $false }
if ($script:NeedsRestart) { Write-Line ''; Write-Line '[!] Restart the PC to finish installing the drivers.' 'Yellow' }
exit (Get-ExitCode)
