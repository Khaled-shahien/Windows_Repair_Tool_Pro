<#
    WinRTP Core - Windows Repair Tool Pro
    Created By Eng / Khaled Shahien

    Shared by the window (WinRTP-GUI.ps1) and the system engine (WinRTP-System.ps1):
      - where WinRTP keeps its own files
      - reading and writing settings
      - the list of changes, so that every change can be undone
      - the tweaks table
      - removing files safely

    Loading this file changes nothing: it only defines functions and tables.
#>

# Only modules of Windows itself. Without this line PowerShell also looks in the Documents folder,
# where any program could leave a module that would then run with administrator rights.
# It has to stay the first statement: no command may run before it.
$env:PSModulePath = $PSHOME + '\Modules'

# ------------------------------------------------------------------
# Where WinRTP keeps its files
#   Program Files can only be written by administrators. Scripts, tools and undo
#   data are used with administrator rights, so other programs must not be able
#   to change them.
# ------------------------------------------------------------------
$script:WrtpHome = ''
$script:WrtpRegRoot = ''    # tests only: a scratch key that stands for the whole registry
$script:WrtpUserSid = ''
$script:WrtpWingetPath = ''
$script:WrtpOldHome = 'C:\WinRTP'    # versions up to 2.2

function Set-WrtpHome([string]$path) { $script:WrtpHome = $path }
function Set-WrtpOldHome([string]$path) { $script:WrtpOldHome = $path }
function Set-WrtpRegRoot([string]$path) { $script:WrtpRegRoot = $path }
function Get-WrtpHome {
    if ($script:WrtpHome) { return $script:WrtpHome }
    return (Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'WinRTP')
}
function Get-WrtpPath([string]$name) { return (Join-Path (Get-WrtpHome) $name) }
function Get-WrtpFolder([string]$name) {
    $p = Get-WrtpPath $name
    if (-not (Test-Path -LiteralPath $p)) { New-Item -ItemType Directory -Force -Path $p | Out-Null }
    return $p
}
# A folder that only administrators can read: saved settings, and Wi-Fi keys while they are being read
function Get-WrtpPrivateFolder([string]$name) {
    $p = Get-WrtpPath $name
    if (-not (Test-Path -LiteralPath $p)) {
        New-Item -ItemType Directory -Force -Path $p | Out-Null
        Protect-WrtpFolder $p
    }
    return $p
}
function Protect-WrtpFolder([string]$path) {
    $acl = New-Object Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in 'S-1-5-32-544', 'S-1-5-18') {
        $who = New-Object Security.Principal.SecurityIdentifier $sid
        $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule($who, 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow')))
    }
    Set-Acl -LiteralPath $path -AclObject $acl -ErrorAction Stop
}
# Dates for people. Arabic Windows can use the Hijri calendar, which would give files and reports the year 1448.
function Format-WrtpDate($when, [string]$format = 'yyyy-MM-dd HH:mm') { return ([datetime]$when).ToString($format, [Globalization.CultureInfo]::InvariantCulture) }
function Get-WrtpStamp { return (Get-Date).ToString('yyyyMMdd-HHmmss', [Globalization.CultureInfo]::InvariantCulture) }

# ------------------------------------------------------------------
# Windows programs
#   Always started from System32 by full path, never through PATH.
# ------------------------------------------------------------------
#   -Show lets the program write to this console by itself, with its progress.
function Invoke-WrtpNative([string]$file, [string[]]$arguments = @(), [switch]$Show) {
    $exe = $file
    if (-not [IO.Path]::IsPathRooted($exe)) { $exe = Join-Path ([Environment]::SystemDirectory) $file }
    if (-not (Test-Path -LiteralPath $exe)) { return [pscustomobject]@{ Code = -1; Output = ($file + ' was not found on this PC.') } }
    if ($Show) {
        $info = New-Object Diagnostics.ProcessStartInfo $exe
        $info.Arguments = (@($arguments) | ForEach-Object { if ($_ -match '[\s"]') { '"' + ($_ -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"' } else { $_ } }) -join ' '
        $info.UseShellExecute = $false
        $p = [Diagnostics.Process]::Start($info)
        $p.WaitForExit()
        return [pscustomobject]@{ Code = $p.ExitCode; Output = '' }
    }
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & $exe @arguments 2>&1 | ForEach-Object { [string]$_ }
        return [pscustomobject]@{ Code = $LASTEXITCODE; Output = ((@($out) -join "`n").Trim()) }
    } finally { $ErrorActionPreference = $old }
}

# Opens a page, a settings page or a report. Explorer hands it to the normal desktop, so a browser
# does not run with administrator rights, and it is opened for the person who is signed in.
function Open-WrtpLink([string]$what) {
    Start-Process -FilePath (Join-Path ([Environment]::GetFolderPath('Windows')) 'explorer.exe') -ArgumentList ('"' + $what + '"')
}
# Winget by its full path in Program Files. The short name "winget" belongs to a folder of the person
# that every program can write to, and WinRTP would start what is there with administrator rights.
function Get-WrtpWinget {
    if ($script:WrtpWingetPath -and [IO.File]::Exists($script:WrtpWingetPath)) { return $script:WrtpWingetPath }
    $root = Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'WindowsApps\'
    $all = @(Get-AppxPackage -Name 'Microsoft.DesktopAppInstaller' -ErrorAction SilentlyContinue)
    # An administrator who never signed in here has no copy of their own
    if ($all.Count -eq 0) { try { $all = @(Get-AppxPackage -AllUsers -Name 'Microsoft.DesktopAppInstaller' -ErrorAction Stop) } catch { $all = @() } }
    foreach ($p in @($all | Sort-Object { [version]$_.Version } -Descending)) {
        $exe = Join-Path ([string]$p.InstallLocation) 'winget.exe'
        if ($exe.StartsWith($root, [StringComparison]::OrdinalIgnoreCase) -and [IO.File]::Exists($exe)) { $script:WrtpWingetPath = $exe; return $exe }
    }
    return ''
}

# ------------------------------------------------------------------
# The person at the screen
#   When a standard user types another administrator's password, WinRTP runs as
#   that administrator. Personal settings and temporary files must still be the
#   ones of the person who is signed in.
# ------------------------------------------------------------------
function Get-WrtpUserSid {
    if ($script:WrtpUserSid) { return $script:WrtpUserSid }
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    try {
        $session = [Diagnostics.Process]::GetCurrentProcess().SessionId
        $shell = Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" -ErrorAction Stop | Where-Object { $_.SessionId -eq $session } | Select-Object -First 1
        if ($shell) {
            $owner = Invoke-CimMethod -InputObject $shell -MethodName GetOwnerSid -ErrorAction Stop
            if ($owner.ReturnValue -eq 0 -and $owner.Sid) { $sid = [string]$owner.Sid }
        }
    } catch { }
    $script:WrtpUserSid = $sid
    return $sid
}
# False when a standard user typed another administrator's password
function Test-WrtpOwnSession { return ((Get-WrtpUserSid) -eq [Security.Principal.WindowsIdentity]::GetCurrent().User.Value) }
function Get-WrtpUserFolder {
    $sid = Get-WrtpUserSid
    if (Test-WrtpOwnSession) { return [Environment]::GetFolderPath('UserProfile') }
    try {
        $k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\' + $sid)
        if ($k) { $p = [string]$k.GetValue('ProfileImagePath'); $k.Close(); if ($p) { return $p } }
    } catch { }
    return [Environment]::GetFolderPath('UserProfile')
}

# The Desktop of the person at the screen, also when it was moved to OneDrive
function Get-WrtpDesktop {
    if (Test-WrtpOwnSession) { return [Environment]::GetFolderPath('Desktop') }
    $p = [string](Get-WrtpReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' 'Desktop').Text
    if (-not $p) { $p = '%USERPROFILE%\Desktop' }
    $p = [Environment]::ExpandEnvironmentVariables(($p -replace '(?i)%USERPROFILE%', (Get-WrtpUserFolder).Replace('$', '$$')))
    if (Test-Path -LiteralPath $p) { return $p }
    return [Environment]::GetFolderPath('Desktop')
}

# ------------------------------------------------------------------
# Registry
#   Paths are written as HKLM:\... or HKCU:\...
# ------------------------------------------------------------------
function Resolve-WrtpKey([string]$path) {
    if ($path -notmatch '^(HKLM|HKCU):\\(.+)$') { throw ('Not a registry path: ' + $path) }
    $hive = $Matches[1]; $sub = $Matches[2]
    if ($script:WrtpRegRoot) { return [pscustomobject]@{ Root = [Microsoft.Win32.Registry]::CurrentUser; Sub = ($script:WrtpRegRoot + '\' + $hive + '\' + $sub) } }
    if ($hive -eq 'HKLM') { return [pscustomobject]@{ Root = [Microsoft.Win32.Registry]::LocalMachine; Sub = $sub } }
    $sid = Get-WrtpUserSid
    if ($sid -eq [Security.Principal.WindowsIdentity]::GetCurrent().User.Value) { return [pscustomobject]@{ Root = [Microsoft.Win32.Registry]::CurrentUser; Sub = $sub } }
    return [pscustomobject]@{ Root = [Microsoft.Win32.Registry]::Users; Sub = ($sid + '\' + $sub) }
}
function Test-WrtpKey([string]$path) {
    $r = Resolve-WrtpKey $path
    $k = $r.Root.OpenSubKey($r.Sub)
    if ($null -eq $k) { return $false }
    $k.Close(); return $true
}
# Values are kept as text, so that they can be compared and written to a file
function ConvertTo-WrtpText($value, [string]$kind) {
    if ($null -eq $value) { return $null }
    switch ($kind) {
        'DWord'       { return [string]([BitConverter]::ToUInt32([BitConverter]::GetBytes([int]$value), 0)) }
        'QWord'       { return [string]([BitConverter]::ToUInt64([BitConverter]::GetBytes([long]$value), 0)) }
        'Binary'      { return ((@($value) | ForEach-Object { ([byte]$_).ToString('X2') }) -join ' ') }
        'MultiString' { return (@($value) -join "`n") }
        default       { return [string]$value }
    }
}
function ConvertFrom-WrtpText([string]$text, [string]$kind) {
    switch ($kind) {
        'DWord'       { return [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]$text), 0) }
        'QWord'       { return [BitConverter]::ToInt64([BitConverter]::GetBytes([uint64]$text), 0) }
        'Binary'      { return , ([byte[]]@($text -split '\s+' | Where-Object { $_ } | ForEach-Object { [Convert]::ToByte($_, 16) })) }
        'MultiString' { return , ([string[]]@($text -split "`n")) }
        default       { return $text }
    }
}
function Get-WrtpReg([string]$path, [string]$name) {
    $res = [pscustomobject]@{ HasKey = $false; HasValue = $false; Kind = ''; Text = $null }
    $r = Resolve-WrtpKey $path
    $k = $r.Root.OpenSubKey($r.Sub)
    if ($null -eq $k) { return $res }
    try {
        $res.HasKey = $true
        if (@($k.GetValueNames()) -contains $name) {
            $res.HasValue = $true
            $res.Kind = $k.GetValueKind($name).ToString()
            $res.Text = ConvertTo-WrtpText ($k.GetValue($name, $null, 'DoNotExpandEnvironmentNames')) $res.Kind
        }
    } finally { $k.Close() }
    return $res
}
function Set-WrtpReg([string]$path, [string]$name, [string]$kind, [string]$text) {
    $r = Resolve-WrtpKey $path
    $k = $r.Root.CreateSubKey($r.Sub)
    try { $k.SetValue($name, (ConvertFrom-WrtpText $text $kind), [Microsoft.Win32.RegistryValueKind]$kind) } finally { $k.Close() }
}
function Remove-WrtpReg([string]$path, [string]$name) {
    $r = Resolve-WrtpKey $path
    $k = $r.Root.OpenSubKey($r.Sub, $true)
    if ($null -eq $k) { return }
    try { $k.DeleteValue($name, $false) } finally { $k.Close() }
}
# Removes a key only when nothing is left in it, then its parents down to $stopAt
function Remove-WrtpEmptyKey([string]$path, [string]$stopAt) {
    $p = $path
    while ($p -and $p.Length -ge $stopAt.Length) {
        $r = Resolve-WrtpKey $p
        $k = $r.Root.OpenSubKey($r.Sub)
        if ($null -ne $k) {
            $used = $k.ValueCount + $k.SubKeyCount
            $k.Close()
            if ($used -gt 0) { return }
            $r.Root.DeleteSubKey($r.Sub, $false)
        }
        $p = $p.Substring(0, $p.LastIndexOf('\'))
    }
}
# The highest key on the way to $path that does not exist yet ('' = the key exists)
function Get-WrtpFirstMissingKey([string]$path) {
    if (Test-WrtpKey $path) { return '' }
    $p = $path
    while ($true) {
        $up = $p.Substring(0, $p.LastIndexOf('\'))
        if ($up -match '^HK(LM|CU):$' -or (Test-WrtpKey $up)) { return $p }
        $p = $up
    }
}

# ------------------------------------------------------------------
# Services and power
# ------------------------------------------------------------------
$WrtpServiceStart = @{ '2' = 'auto'; '3' = 'demand'; '4' = 'disabled' }
function Get-WrtpServiceStart([string]$name) {
    $k = 'HKLM:\SYSTEM\CurrentControlSet\Services\' + $name
    $v = Get-WrtpReg $k 'Start'
    if (-not $v.HasValue) { return '' }
    if ($v.Text -eq '2' -and (Get-WrtpReg $k 'DelayedAutostart').Text -eq '1') { return 'delayed-auto' }
    return [string]$WrtpServiceStart[$v.Text]
}
function Set-WrtpServiceStart([string]$name, [string]$start) {
    $r = Invoke-WrtpNative 'sc.exe' @('config', $name, 'start=', $start)
    if ($r.Code -ne 0) { throw ('The start setting of the service ' + $name + ' could not be changed (code ' + $r.Code + ').') }
}
function Test-WrtpServiceRunning([string]$name) {
    $s = Get-Service -Name $name -ErrorAction SilentlyContinue
    return ($null -ne $s -and $s.Status -eq 'Running')
}
function Get-WrtpPowerPlan {
    $r = Invoke-WrtpNative 'powercfg.exe' @('/getactivescheme')
    if ($r.Output -match '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}') { return $Matches[0].ToLower() }
    return ''
}
function Test-WrtpPowerPlan([string]$guid) {
    return ((Invoke-WrtpNative 'powercfg.exe' @('/list')).Output -match [regex]::Escape($guid))
}
$WrtpBalancedPlan = '381b4222-f694-41f0-9685-ff5bb260df2e'
$WrtpUltimatePlan = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
# Plans that WinRTP made: from the list of changes, and from the file of versions up to 2.2
function Get-WrtpOwnPlans {
    $ids = @(Get-WrtpChanges | ForEach-Object { $_.Items } | Where-Object { $_.Type -eq 'power' } | ForEach-Object { $_.New })
    $old = Join-Path $script:WrtpOldHome 'UltimateGUIDs.txt'
    if (Test-Path -LiteralPath $old) {
        $ids += @(Get-Content -LiteralPath $old | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ -match '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' })
    }
    # The plans that come with Windows are never ours to delete
    return @($ids | Where-Object { $_ -and $_ -notmatch '^(381b4222|8c5e7fda|a1841308|e9a42b02)-' } | Select-Object -Unique)
}

# ------------------------------------------------------------------
# List of changes (undo)
#   One entry per tool run. The earlier value is written down before the change
#   is made, so a change can be undone even if WinRTP was closed half way.
# ------------------------------------------------------------------
function Use-WrtpLock([scriptblock]$action) {
    $m = New-Object Threading.Mutex($false, 'WinRTP-Data')
    $have = $false
    try {
        try { $have = $m.WaitOne(15000) } catch [Threading.AbandonedMutexException] { $have = $true }
        if (-not $have) { throw 'Another WinRTP window is saving. Try again.' }
        & $action
    } finally { if ($have) { $m.ReleaseMutex() }; $m.Dispose() }
}
# A file that another program holds for a moment is tried again. It is never taken for an empty or damaged
# list, because the next save would then write over everything that is in it.
function Read-WrtpText([string]$path) {
    for ($i = 1; ; $i++) {
        try { return [IO.File]::ReadAllText($path) }
        catch [IO.FileNotFoundException], [IO.DirectoryNotFoundException] { return '' }
        catch {
            if ($i -ge 20) { throw ('The list ' + (Split-Path -Leaf $path) + ' cannot be read at the moment. Close other programs and try again.') }
            Start-Sleep -Milliseconds 100
        }
    }
}
function Read-WrtpList([string]$file) {
    $p = Join-Path (Get-WrtpPath 'Data') $file
    if (-not (Test-Path -LiteralPath $p)) { return @() }
    $text = Read-WrtpText $p
    try {
        $data = $text | ConvertFrom-Json -ErrorAction Stop
        return @($data | ForEach-Object { $_ } | Where-Object { $_ })
    } catch {
        # A damaged list is put aside for a closer look, and a new one is started
        Move-Item -LiteralPath $p -Destination ($p + '.damaged-' + (Get-WrtpStamp)) -Force -ErrorAction Stop
        return @()
    }
}
function Get-WrtpDamagedLists { return @(Get-ChildItem -LiteralPath (Get-WrtpPath 'Data') -Filter '*.damaged-*' -File -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }) }
function Write-WrtpList([string]$file, $list) {
    $p = Join-Path (Get-WrtpFolder 'Data') $file
    $json = ConvertTo-Json -InputObject @($list) -Depth 6
    $tmp = $p + '.new'
    [IO.File]::WriteAllText($tmp, $json, (New-Object Text.UTF8Encoding $false))
    if (Test-Path -LiteralPath $p) { [IO.File]::Replace($tmp, $p, [NullString]::Value) } else { [IO.File]::Move($tmp, $p) }
}
function Get-WrtpChanges { return @(Read-WrtpList 'changes.json') }
function Get-WrtpChange([string]$id) { return (Get-WrtpChanges | Where-Object { $_.Id -eq $id } | Select-Object -First 1) }
function New-WrtpId { return ((Get-WrtpStamp) + '-' + [guid]::NewGuid().ToString('N').Substring(0, 6)) }
function Save-WrtpChange($entry) {
    Use-WrtpLock {
        $list = @(Get-WrtpChanges | Where-Object { $_.Id -ne $entry.Id })
        Write-WrtpList 'changes.json' (@($list) + $entry)
    }
}
function Remove-WrtpChange([string]$id) {
    Use-WrtpLock { Write-WrtpList 'changes.json' @(Get-WrtpChanges | Where-Object { $_.Id -ne $id }) }
}

# What a setting has to become. With ClearBit only one bit of the present number is turned off.
function Get-WrtpWantedText($want, $now) {
    if (-not $want.ClearBit) { return $want.Value }
    $n = 0
    if (-not $now.HasValue -or -not [int]::TryParse([string]$now.Text, [ref]$n)) { $n = [int]$want.Default }
    return [string]($n -band (-bnot $want.ClearBit))
}
# Reads what a wanted item looks like now. Returns a change item, or $null when it is already as wanted.
function New-WrtpChangeItem($want) {
    switch ($want.Type) {
        'reg' {
            $now = Get-WrtpReg $want.Path $want.Name
            $value = Get-WrtpWantedText $want $now
            if ($now.HasValue -and $now.Text -eq $value) { return $null }
            return [pscustomobject]@{
                Type = 'reg'; Path = $want.Path; Name = $want.Name; Kind = $want.Kind; New = $value
                HadValue = $now.HasValue; OldKind = $now.Kind; Old = $now.Text; MadeKey = (Get-WrtpFirstMissingKey $want.Path)
            }
        }
        'service' {
            $start = Get-WrtpServiceStart $want.Name
            if (-not $start -or $start -eq $want.Value) { return $null }
            return [pscustomobject]@{ Type = 'service'; Name = $want.Name; New = $want.Value; Old = $start; OldRunning = (Test-WrtpServiceRunning $want.Name) }
        }
        'hibernate' {
            $on = Test-WrtpHibernation
            if ($on -eq $want.Value) { return $null }
            return [pscustomobject]@{ Type = 'hibernate'; New = $want.Value; Old = $on }
        }
        'power' {
            $now = Get-WrtpPowerPlan
            if (@(Get-WrtpOwnPlans) -contains $now) { return $null }
            return [pscustomobject]@{ Type = 'power'; New = ''; Old = $now }
        }
    }
    throw ('Unknown kind of change: ' + $want.Type)
}
function Set-WrtpChangeItem($item) {
    switch ($item.Type) {
        'reg' { Set-WrtpReg $item.Path $item.Name $item.Kind $item.New }
        'service' {
            Set-WrtpServiceStart $item.Name $item.New
            if ($item.New -eq 'disabled' -and $item.OldRunning) { Stop-Service -Name $item.Name -Force -ErrorAction SilentlyContinue }
        }
        'hibernate' {
            $v = 'off'; if ($item.New) { $v = 'on' }
            $r = Invoke-WrtpNative 'powercfg.exe' @('/hibernate', $v)
            if ($r.Code -ne 0) { throw 'Windows refused to change hibernation on this PC.' }
        }
        'power' {
            $r = Invoke-WrtpNative 'powercfg.exe' @('-duplicatescheme', $WrtpUltimatePlan)
            if ($r.Code -ne 0 -or $r.Output -notmatch '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}') { throw 'This PC does not offer the Ultimate Performance plan.' }
            $item.New = $Matches[0].ToLower()
            $r = Invoke-WrtpNative 'powercfg.exe' @('/setactive', $item.New)
            if ($r.Code -ne 0) { throw 'The power plan could not be turned on.' }
        }
        default { throw ('Unknown kind of change: ' + $item.Type) }
    }
}

# Two lists of servers, whatever the way they are written
function Test-WrtpSameServers($a, $b) {
    $x = @(foreach ($list in $a, $b) { (@($list | Where-Object { $_ } | ForEach-Object { $ip = $null; if ([Net.IPAddress]::TryParse([string]$_, [ref]$ip)) { $ip.ToString() } else { [string]$_ } } | Sort-Object) -join ',') })
    return ($x[0] -eq $x[1])
}
# The DNS servers that were typed in by hand for one connection. None = automatic
function Get-WrtpManualDns([string]$guid) {
    return @(foreach ($p in 'Tcpip', 'Tcpip6') {
        $v = (Get-WrtpReg ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $p + '\Parameters\Interfaces\' + $guid) 'NameServer').Text
        if ($v) { $v -split '[,\s]+' | Where-Object { $_ } }
    })
}
# Back to automatic first: a list with only IPv4 servers would leave the IPv6 servers as they are
function Set-WrtpManualDns([int]$index, $servers) {
    Set-DnsClientServerAddress -InterfaceIndex $index -ResetServerAddresses -ErrorAction Stop
    if (@($servers).Count -gt 0) { Set-DnsClientServerAddress -InterfaceIndex $index -ServerAddresses @($servers) -ErrorAction Stop }
}
function Get-WrtpFileHash([string]$path) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes($path)))).Replace('-', '') } finally { $sha.Dispose() }
}

# Puts one item back. Returns restored, already (it was back before), kept (changed by someone else since),
# away (that drive or adapter is not connected) or gone (there is nothing left to put back).
$script:WrtpUndoNotes = @()
function Undo-WrtpChangeItem($item) {
    switch ($item.Type) {
        'reg' {
            $now = Get-WrtpReg $item.Path $item.Name
            if ($now.HasValue -eq $item.HadValue -and (-not $item.HadValue -or $now.Text -eq $item.Old)) { return 'already' }
            if (-not $now.HasValue -or $now.Text -ne $item.New) { return 'kept' }
            if ($item.HadValue) { Set-WrtpReg $item.Path $item.Name $item.OldKind $item.Old }
            else {
                Remove-WrtpReg $item.Path $item.Name
                if ($item.MadeKey) { Remove-WrtpEmptyKey $item.Path $item.MadeKey }
            }
            return 'restored'
        }
        'service' {
            $now = Get-WrtpServiceStart $item.Name
            if (-not $now) { return 'gone' }
            if ($now -eq $item.Old) { return 'already' }
            if ($now -ne $item.New) { return 'kept' }
            Set-WrtpServiceStart $item.Name $item.Old
            if ($item.OldRunning) { Start-Service -Name $item.Name -ErrorAction SilentlyContinue }
            return 'restored'
        }
        'hibernate' {
            $now = Test-WrtpHibernation
            if ($now -eq $item.Old) { return 'already' }
            $v = 'off'; if ($item.Old) { $v = 'on' }
            $r = Invoke-WrtpNative 'powercfg.exe' @('/hibernate', $v)
            if ($r.Code -ne 0) { throw 'Windows refused to change hibernation on this PC.' }
            return 'restored'
        }
        'power' {
            if (-not $item.New) { return 'already' }
            $state = 'kept'
            if ((Get-WrtpPowerPlan) -eq $item.New) {
                $back = $item.Old
                if (-not $back -or -not (Test-WrtpPowerPlan $back)) { $back = $WrtpBalancedPlan }
                $r = Invoke-WrtpNative 'powercfg.exe' @('/setactive', $back)
                if ($r.Code -ne 0) { throw 'The earlier power plan could not be turned on.' }
                $state = 'restored'
            }
            [void](Invoke-WrtpNative 'powercfg.exe' @('/delete', $item.New))
            return $state
        }
        'dns' {
            # By its GUID: the number of a connection can change, and may then belong to another one
            $a = @(Get-NetAdapter -IncludeHidden -ErrorAction SilentlyContinue | Where-Object { [string]$_.InterfaceGuid -eq $item.Guid }) | Select-Object -First 1
            if (-not $a) { return 'away' }
            $now = @(Get-WrtpManualDns $item.Guid)
            if (Test-WrtpSameServers $now $item.Old) { return 'already' }
            if (-not (Test-WrtpSameServers $now $item.New)) { return 'kept' }
            Set-WrtpManualDns $a.ifIndex $item.Old
            return 'restored'
        }
        'file' {
            if (-not (Test-Path -LiteralPath $item.Backup)) { return 'gone' }
            if ((Test-Path -LiteralPath $item.Path) -and (Get-WrtpFileHash $item.Path) -ne $item.After) {
                $keep = Join-Path (Get-WrtpPrivateFolder 'Backups') ((Split-Path -Leaf $item.Path) + '-before-undo-' + (Get-WrtpStamp) + '.txt')
                Copy-Item -LiteralPath $item.Path -Destination $keep -ErrorAction Stop
                $script:WrtpUndoNotes += ((Get-WrtpItemText $item) + ' was changed since then. That version is kept here: ' + $keep)
            }
            Copy-Item -LiteralPath $item.Backup -Destination $item.Path -Force -ErrorAction Stop
            return 'restored'
        }
        'firewall' {
            if (-not (Test-Path -LiteralPath $item.Backup)) { return 'gone' }
            # Loading the saved rules replaces all rules, also the ones that were added since
            $keep = Join-Path (Get-WrtpPrivateFolder 'Backups') ('firewall-before-undo-' + (Get-WrtpStamp) + '.wfw')
            $r = Invoke-WrtpNative 'netsh.exe' @('advfirewall', 'export', $keep)
            if ($r.Code -ne 0) { throw 'The present rules could not be saved, so nothing was changed.' }
            $r = Invoke-WrtpNative 'netsh.exe' @('advfirewall', 'import', $item.Backup)
            if ($r.Code -ne 0) { throw 'The saved firewall rules could not be loaded.' }
            $script:WrtpUndoNotes += ('The rules from before this undo are kept here: ' + $keep)
            return 'restored'
        }
        'disk' {
            $d = Get-Disk -UniqueId $item.Disk -ErrorAction SilentlyContinue
            if (-not $d) { return 'away' }
            if ($d.IsReadOnly) { return 'already' }
            Set-Disk -UniqueId $item.Disk -IsReadOnly $true -ErrorAction Stop
            return 'restored'
        }
        'network' {
            if (-not (Test-Path -LiteralPath $item.Backup)) { return 'gone' }
            $r = Invoke-WrtpNative 'netsh.exe' @('-f', $item.Backup)
            if ($r.Code -ne 0) { throw 'The saved network settings could not be loaded.' }
            return 'restored'
        }
        'regfile' {
            if (-not (Test-Path -LiteralPath $item.Backup)) { return 'gone' }
            $r = Invoke-WrtpNative 'reg.exe' @('import', $item.Backup)
            if ($r.Code -ne 0) { throw 'The saved registry keys could not be loaded.' }
            return 'restored'
        }
        'app' {
            # Windows adds an app only to the account that asks for it
            if ($item.Sid -and $item.Sid -ne [Security.Principal.WindowsIdentity]::GetCurrent().User.Value) { throw 'It belongs to another account. Sign in to that account and install the app from the Microsoft Store.' }
            try { Add-AppxPackage -RegisterByFamilyName -MainPackage $item.Family -ErrorAction Stop }
            catch { throw 'Windows kept no copy of this app. Install it again from the Microsoft Store.' }
            return 'restored'
        }
        'driver' {
            if (-not (Test-Path -LiteralPath $item.Backup)) { return 'gone' }
            $r = Invoke-WrtpNative 'pnputil.exe' @('/add-driver', (Join-Path $item.Backup '*.inf'), '/subdirs', '/install')
            # 259 = the driver is there but no device needs it, 3010 = a restart is needed
            if ($r.Code -notin 0, 259, 3010) { throw 'The driver could not be installed again.' }
            return 'restored'
        }
    }
    throw ('Unknown kind of change: ' + $item.Type)
}

# What an item changes, to find two changes of the same thing
function Get-WrtpItemKey($item) {
    switch ($item.Type) {
        'reg'     { return ('reg|' + $item.Path + '|' + $item.Name).ToLowerInvariant() }
        'service' { return ('service|' + $item.Name).ToLowerInvariant() }
        'dns'     { return ('dns|' + $item.Guid).ToLowerInvariant() }
        'disk'    { return ('disk|' + $item.Disk).ToLowerInvariant() }
        'file'    { return ('file|' + $item.Path).ToLowerInvariant() }
        'app'     { return ('app|' + $item.Family).ToLowerInvariant() }
        'driver'  { return ('driver|' + $item.Name).ToLowerInvariant() }
    }
    return [string]$item.Type
}
# A later change of the same thing has to be undone first, otherwise the earlier value would be lost
function Get-WrtpNewerChange($entry) {
    $all = @(Get-WrtpChanges)
    $at = -1
    for ($i = 0; $i -lt $all.Count; $i++) { if ($all[$i].Id -eq $entry.Id) { $at = $i } }
    if ($at -lt 0) { return $null }
    $keys = @($entry.Items | ForEach-Object { Get-WrtpItemKey $_ })
    for ($i = $all.Count - 1; $i -gt $at; $i--) {
        foreach ($it in $all[$i].Items) { if ($keys -contains (Get-WrtpItemKey $it)) { return $all[$i] } }
    }
    return $null
}

# Puts a whole entry back, newest item first. The entry stays in the list while something could not be put back.
function Undo-WrtpChange($entry) {
    $res = [pscustomobject]@{ Restored = 0; Kept = 0; Failed = 0; Messages = @(); Blocked = $null }
    $newer = Get-WrtpNewerChange $entry
    if ($newer) {
        $res.Blocked = $newer; $res.Failed = 1
        $res.Messages = @('Undo the newer change first: ' + $newer.Title)
        return $res
    }
    $left = @()
    $script:WrtpUndoNotes = @()
    $items = @($entry.Items)
    for ($i = $items.Count - 1; $i -ge 0; $i--) {
        $it = $items[$i]
        try {
            switch (Undo-WrtpChangeItem $it) {
                'restored' { $res.Restored++ }
                'already'  { $res.Restored++ }
                'kept'     { $res.Kept++; $res.Messages += ((Get-WrtpItemText $it) + ': changed since then, left as it is. ' + (Get-WrtpEarlierText $it)) }
                'away'     { $res.Kept++; $res.Messages += ((Get-WrtpItemText $it) + ': not connected at the moment. Connect it and undo again.'); $left = @($it) + $left }
                'gone'     { $res.Kept++; $res.Messages += ((Get-WrtpItemText $it) + ': the saved copy is no longer on this PC.') }
            }
        } catch {
            $res.Failed++
            $res.Messages += ((Get-WrtpItemText $it) + ': ' + $_.Exception.Message)
            $left = @($it) + $left
        }
    }
    if ($left.Count -eq 0) { Remove-WrtpChange $entry.Id }
    else { $entry.Items = $left; Save-WrtpChange $entry }
    $res.Messages += $script:WrtpUndoNotes
    return $res
}
# The earlier value in words. The entry leaves the list, so this is the last time that WinRTP can tell it.
function Get-WrtpEarlierText($item) {
    switch ($item.Type) {
        'reg'     { if ($item.HadValue) { return ('Before WinRTP it was: ' + ($item.Old -replace "`n", ', ')) }; return 'Before WinRTP it did not exist.' }
        'service' { return ('Before WinRTP it was: ' + $item.Old) }
        'dns'     { if (@($item.Old).Count -gt 0) { return ('Before WinRTP it was: ' + (@($item.Old) -join ', ')) }; return 'Before WinRTP it was automatic.' }
    }
    return ''
}
function Get-WrtpItemText($item) {
    switch ($item.Type) {
        'reg'       { if ($item.Name) { return $item.Name }; return (Split-Path -Leaf $item.Path) }
        'service'   { return ('Service ' + $item.Name) }
        'power'     { return 'Power plan' }
        'hibernate' { return 'Hibernation' }
        'dns'       { return ('DNS of ' + $item.Alias) }
        'disk'      { return ('Write protection of ' + $item.Title) }
        'file'      { return (Split-Path -Leaf $item.Path) }
        'firewall'  { return 'Firewall rules' }
        'network'   { return 'Network settings' }
        'regfile'   { return 'Registry keys' }
        'app'       { return $item.Title }
        'driver'    { return $item.Title }
    }
    return [string]$item.Type
}

# ------------------------------------------------------------------
# Tweaks
#   Value   = what the tweak sets
#   Default = what a new Windows has ($null = the value does not exist). It is only
#             used for tweaks made by versions up to 2.2, which kept no earlier value.
#   Before  = what versions up to 2.2 wrote, where that is another value
#   ClearBit = only this bit of the present number is turned off
#   Safe    = part of "Apply all Safe tweaks"; these never lower protection
#   After   = explorer | signout | restart : what is needed to see the change
# ------------------------------------------------------------------
function New-WrtpWant([string]$path, [string]$name, [string]$kind, [string]$value, $default, $before = $null) {
    return [pscustomobject]@{ Type = 'reg'; Path = $path; Name = $name; Kind = $kind; Value = $value; Default = $default; Before = $before; ClearBit = 0 }
}
# The shortcut of an accessibility feature is bit 4 of its flags. The feature itself (bit 1) stays as it is.
function New-WrtpHotkeyWant([string]$feature, [string]$default) {
    $w = New-WrtpWant ('HKCU:\Control Panel\Accessibility\' + $feature) 'Flags' 'String' '' $default
    $w.ClearBit = 4
    return $w
}
function New-WrtpServiceWant([string]$name, [string]$value, [string]$default) {
    return [pscustomobject]@{ Type = 'service'; Name = $name; Value = $value; Default = $default }
}
$WrtpDesktop = 'HKCU:\Control Panel\Desktop'
$WrtpExplorer = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'
$WrtpMedia = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
$WrtpDeviceGuard = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'

$WrtpTweaks = [ordered]@{
    tweak_menu_delay = @{ Title = 'Reduce Menu Delay'; Safe = $true; After = 'signout'; Items = @(
        (New-WrtpWant $WrtpDesktop 'MenuShowDelay' 'String' '10' '400')) }
    tweak_win11_menu = @{ Title = 'Classic Right-Click Menu'; Safe = $true; After = 'explorer'; Items = @(
        (New-WrtpWant 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32' '' 'String' '' $null)) }
    tweak_lock_screen = @{ Title = 'Disable Lock Screen'; Safe = $true; After = 'signout'; Items = @(
        (New-WrtpWant 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization' 'NoLockScreen' 'DWord' '1' $null)) }
    # VisualFXSetting alone only moves the choice in the Performance Options window. The other values do the work.
    tweak_visuals = @{ Title = 'Best Performance Visuals'; Safe = $true; After = 'signout'; Items = @(
        (New-WrtpWant ($WrtpExplorer + '\VisualEffects') 'VisualFXSetting' 'DWord' '3' '0'),
        (New-WrtpWant $WrtpDesktop 'UserPreferencesMask' 'Binary' '90 12 03 80 10 00 00 00' '9E 1E 07 80 12 00 00 00'),
        (New-WrtpWant ($WrtpDesktop + '\WindowMetrics') 'MinAnimate' 'String' '0' '1'),
        (New-WrtpWant ($WrtpExplorer + '\Advanced') 'TaskbarAnimations' 'DWord' '0' '1'),
        (New-WrtpWant ($WrtpExplorer + '\Advanced') 'ListviewAlphaSelect' 'DWord' '0' '1'),
        (New-WrtpWant ($WrtpExplorer + '\Advanced') 'ListviewShadow' 'DWord' '0' '1'),
        (New-WrtpWant 'HKCU:\Software\Microsoft\Windows\DWM' 'EnableAeroPeek' 'DWord' '0' '1')) }
    tweak_stickykeys = @{ Title = 'Disable Sticky Keys'; Safe = $true; After = 'signout'; Items = @(
        (New-WrtpHotkeyWant 'StickyKeys' '510'), (New-WrtpHotkeyWant 'Keyboard Response' '126'), (New-WrtpHotkeyWant 'ToggleKeys' '62')) }
    # Windows reads a SystemResponsiveness below 10 as 20, its default, so 10 is the lowest value that works
    tweak_network = @{ Title = 'Disable Network Throttling'; Safe = $true; After = 'restart'; Items = @(
        (New-WrtpWant $WrtpMedia 'NetworkThrottlingIndex' 'DWord' '4294967295' '10'),
        (New-WrtpWant $WrtpMedia 'SystemResponsiveness' 'DWord' '10' '20' '0')) }
    tweak_bing = @{ Title = 'Disable Bing in Start'; Safe = $true; After = 'explorer'; Items = @(
        (New-WrtpWant 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 'DWord' '1' $null),
        (New-WrtpWant 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'BingSearchEnabled' 'DWord' '0' $null)) }
    tweak_gamedvr = @{ Title = 'Disable Game DVR / Game Bar'; Safe = $true; After = 'signout'; Items = @(
        (New-WrtpWant 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 'DWord' '0' '1'),
        (New-WrtpWant 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 'DWord' '0' '1'),
        (New-WrtpWant 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR' 'DWord' '0' $null)) }
    tweak_mouse = @{ Title = 'Disable Mouse Acceleration'; Safe = $true; After = 'signout'; Items = @(
        (New-WrtpWant 'HKCU:\Control Panel\Mouse' 'MouseSpeed' 'String' '0' '1'),
        (New-WrtpWant 'HKCU:\Control Panel\Mouse' 'MouseThreshold1' 'String' '0' '6'),
        (New-WrtpWant 'HKCU:\Control Panel\Mouse' 'MouseThreshold2' 'String' '0' '10')) }
    tweak_power = @{ Title = 'Ultimate Performance Plan'; Safe = $true; After = ''; Items = @(
        [pscustomobject]@{ Type = 'power'; Value = $true; Default = $false }) }
    tweak_p2p = @{ Title = 'Disable P2P Updates'; Safe = $true; After = ''; Items = @(
        (New-WrtpWant 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config' 'DODownloadMode' 'DWord' '0' $null),
        (New-WrtpWant 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode' 'DWord' '0' $null)) }
    tweak_sysmain = @{ Title = 'Disable SysMain'; Safe = $false; After = ''; Items = @(
        (New-WrtpServiceWant 'SysMain' 'disabled' 'auto')) }
    tweak_hibernation = @{ Title = 'Disable Hibernation'; Safe = $false; After = ''; Items = @(
        [pscustomobject]@{ Type = 'hibernate'; Value = $false; Default = $true }) }
    # No default for Memory Integrity: it was not on everywhere, and turning it on can stop an old driver
    tweak_vbs = @{ Title = 'Disable VBS / Memory Integrity'; Safe = $false; After = 'restart'; Items = @(
        (New-WrtpWant ($WrtpDeviceGuard + '\Scenarios\HypervisorEnforcedCodeIntegrity') 'Enabled' 'DWord' '0' $null),
        (New-WrtpWant $WrtpDeviceGuard 'EnableVirtualizationBasedSecurity' 'DWord' '0' $null)) }
    disable_telemetry = @{ Title = 'Disable Telemetry'; Safe = $false; After = ''; Items = @(
        (New-WrtpWant 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 'DWord' '0' $null),
        (New-WrtpServiceWant 'DiagTrack' 'disabled' 'auto')) }
    # Only the update service is turned off. BITS stays on: the Store, Winget and driver downloads need it.
    disable_updates = @{ Title = 'Disable Windows Update'; Safe = $false; After = ''; Items = @(
        (New-WrtpWant 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoUpdate' 'DWord' '1' $null),
        (New-WrtpServiceWant 'wuauserv' 'disabled' 'demand')) }
    # "/d y" has to be the letter of the language of Windows. Where it is another one, takeown asks by itself.
    take_ownership = @{ Title = 'Take Ownership in the right-click menu'; Safe = $false; After = ''; Items = @(
        (New-WrtpWant 'HKLM:\SOFTWARE\Classes\*\shell\runas' '' 'String' 'Take Ownership' $null),
        (New-WrtpWant 'HKLM:\SOFTWARE\Classes\*\shell\runas' 'NoWorkingDirectory' 'String' '' $null),
        (New-WrtpWant 'HKLM:\SOFTWARE\Classes\*\shell\runas\command' '' 'String' 'cmd.exe /c takeown /f "%1" && icacls "%1" /grant *S-1-5-32-544:F /c /l & pause' $null 'cmd.exe /c takeown /f "%1" && icacls "%1" /grant administrators:F /c /l & pause'),
        (New-WrtpWant 'HKLM:\SOFTWARE\Classes\Directory\shell\runas' '' 'String' 'Take Ownership' $null),
        (New-WrtpWant 'HKLM:\SOFTWARE\Classes\Directory\shell\runas' 'NoWorkingDirectory' 'String' '' $null),
        (New-WrtpWant 'HKLM:\SOFTWARE\Classes\Directory\shell\runas\command' '' 'String' 'cmd.exe /c takeown /f "%1" /r /d y || takeown /f "%1" /r & icacls "%1" /grant *S-1-5-32-544:F /t /c /l /q & pause' $null 'cmd.exe /c takeown /f "%1" /r /d y && icacls "%1" /grant administrators:F /t /c /l /q & pause')) }
}

# $withOld: a value that a version up to 2.2 wrote counts as well
function Test-WrtpWant($want, [switch]$withOld) {
    switch ($want.Type) {
        'reg' {
            $v = Get-WrtpReg $want.Path $want.Name
            if (-not $v.HasValue) { return $false }
            if ($v.Text -eq (Get-WrtpWantedText $want $v)) { return $true }
            return ($withOld -and $null -ne $want.Before -and $v.Text -eq $want.Before)
        }
        'service'   { return ((Get-WrtpServiceStart $want.Name) -eq $want.Value) }
        'hibernate' { return ((Test-WrtpHibernation) -eq $want.Value) }
        'power'     { $p = Get-WrtpPowerPlan; return ($p -and (@(Get-WrtpOwnPlans) -contains $p)) }
    }
    return $false
}
# On: every setting has the value of the tweak, or the values are the ones of a version up to 2.2
$WrtpOldItems = @{ tweak_network = @('NetworkThrottlingIndex', 'SystemResponsiveness'); tweak_gamedvr = @('GameDVR_Enabled', 'AllowGameDVR'); take_ownership = @('', 'NoWorkingDirectory') }
function Test-WrtpTweak([string]$id) {
    $items = @($WrtpTweaks[$id].Items)
    if (@($items | Where-Object { -not (Test-WrtpWant $_) }).Count -eq 0) { return $true }
    if (-not $WrtpOldItems.ContainsKey($id)) { return $false }
    foreach ($w in $items) {
        if ($WrtpOldItems[$id] -notcontains $w.Name) { continue }
        $old = $w.Value; if ($null -ne $w.Before) { $old = $w.Before }
        $v = Get-WrtpReg $w.Path $w.Name
        if (-not $v.HasValue -or $v.Text -ne $old) { return $false }
    }
    return $true
}

# Applies a tweak and writes down the earlier values. State: done, already, partly or failed.
function Set-WrtpTweak([string]$id) {
    if (-not $WrtpTweaks.Contains($id)) { throw ('Unknown tweak: ' + $id) }
    $tweak = $WrtpTweaks[$id]
    $res = [pscustomobject]@{ State = 'already'; After = ''; Messages = @() }
    $items = @(foreach ($w in $tweak.Items) { $i = New-WrtpChangeItem $w; if ($i) { $i } })
    if ($items.Count -eq 0) { return $res }
    $entry = [pscustomobject]@{ Id = (New-WrtpId); Tool = $id; Title = $tweak.Title; Time = (Get-Date).ToString('s'); Items = $items }
    Save-WrtpChange $entry
    $done = @()
    foreach ($i in $items) {
        try { Set-WrtpChangeItem $i; $done += $i }
        catch { $res.Messages += ((Get-WrtpItemText $i) + ': ' + $_.Exception.Message) }
    }
    if ($done.Count -eq 0) { Remove-WrtpChange $entry.Id; $res.State = 'failed'; return $res }
    $entry.Items = $done
    Save-WrtpChange $entry
    $res.State = 'done'
    if ($done.Count -lt $items.Count) { $res.State = 'partly' }
    $res.After = $tweak.After
    return $res
}

# The setting alone is not enough: a PC that cannot hibernate has it too, but no hiberfil.sys
function Test-WrtpHibernation {
    if ((Get-WrtpReg 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled').Text -eq '0') { return $false }
    return ([IO.Directory]::GetFiles([IO.Path]::GetPathRoot([Environment]::SystemDirectory), 'hiberfil.sys').Count -gt 0)
}
# Turns a tweak off: the earlier values if they are known, otherwise what a new Windows has.
function Undo-WrtpTweak([string]$id) {
    if (-not $WrtpTweaks.Contains($id)) { throw ('Unknown tweak: ' + $id) }
    $tweak = $WrtpTweaks[$id]
    $res = [pscustomobject]@{ State = 'already'; After = ''; Messages = @() }
    $did = $false; $failed = $false
    $entries = @(Get-WrtpChanges | Where-Object { $_.Tool -eq $id })
    for ($n = $entries.Count - 1; $n -ge 0; $n--) {
        $r = Undo-WrtpChange $entries[$n]
        if ($r.Restored -gt 0) { $did = $true }
        if ($r.Failed -gt 0) { $failed = $true }
        $res.Messages += $r.Messages
    }
    # Without an entry, or when the earlier values were the ones of a version up to 2.2, Windows gets its own settings
    if ($entries.Count -eq 0 -or (-not $failed -and (Test-WrtpTweak $id))) {
        # From the last one to the first, so that a key is empty when its turn comes
        $all = @($tweak.Items)
        for ($n = $all.Count - 1; $n -ge 0; $n--) {
            $w = $all[$n]
            if (-not (Test-WrtpWant $w -withOld)) { continue }
            try {
                $why = @(Reset-WrtpWant $w | Where-Object { $_ -is [string] })
                if ($why.Count -gt 0) { $res.Messages += $why } else { $did = $true }
            } catch { $failed = $true; $res.Messages += $_.Exception.Message }
        }
    }
    if ($did) { $res.State = 'done'; $res.After = $tweak.After }
    if ($failed) { $res.State = 'failed'; if ($did) { $res.State = 'partly' } }
    return $res
}
# Says why when there is nothing to bring back
function Reset-WrtpWant($want) {
    switch ($want.Type) {
        'reg' {
            if ($want.ClearBit) { Set-WrtpReg $want.Path $want.Name $want.Kind ([string]([int](Get-WrtpReg $want.Path $want.Name).Text -bor $want.ClearBit)); return }
            if ($null -ne $want.Default) { Set-WrtpReg $want.Path $want.Name $want.Kind $want.Default; return }
            Remove-WrtpReg $want.Path $want.Name
            $stop = $want.Path
            # The empty key itself is what turns the classic menu on
            if ($stop -like '*\InprocServer32') { $stop = $stop.Substring(0, $stop.LastIndexOf('\')) }
            Remove-WrtpEmptyKey $want.Path $stop
        }
        'service' { Set-WrtpServiceStart $want.Name $want.Default; Start-Service -Name $want.Name -ErrorAction SilentlyContinue }
        'hibernate' {
            # Virtual machines and some PCs cannot hibernate. That is how they are, not something that went wrong.
            $r = Invoke-WrtpNative 'powercfg.exe' @('/hibernate', 'on')
            if ($r.Code -ne 0) { return 'Hibernation is not available on this PC, so it stays off.' }
        }
        'power' { Reset-WrtpPowerPlan }
    }
}
# Back to Balanced, and removes every plan that WinRTP added
function Reset-WrtpPowerPlan {
    $own = @(Get-WrtpOwnPlans)
    $r = Invoke-WrtpNative 'powercfg.exe' @('/setactive', $WrtpBalancedPlan)
    if ($r.Code -ne 0) { throw 'The Balanced plan could not be turned on.' }
    foreach ($g in $own) { [void](Invoke-WrtpNative 'powercfg.exe' @('/delete', $g)) }
    $old = Join-Path $script:WrtpOldHome 'UltimateGUIDs.txt'
    if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Force -ErrorAction SilentlyContinue }
    foreach ($e in @(Get-WrtpChanges | Where-Object { $_.Tool -eq 'tweak_power' })) { Remove-WrtpChange $e.Id }
}

# ------------------------------------------------------------------
# Removing files
#   Junctions and links are never followed: a link in a temporary folder must not
#   lead an administrator tool into another folder.
# ------------------------------------------------------------------
function Test-WrtpCleanFolder([string]$path) {
    if (-not $path -or $path -notmatch '^[A-Za-z]:\\[^\\]') { return $false }
    try { $di = New-Object IO.DirectoryInfo $path } catch { return $false }
    if (-not $di.Exists -or ($di.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $false }
    $full = $di.FullName.TrimEnd('\')
    $never = @([Environment]::GetFolderPath('Windows'), [Environment]::SystemDirectory, [Environment]::GetFolderPath('UserProfile'), (Get-WrtpUserFolder),
        [Environment]::GetFolderPath('ProgramFiles'), [Environment]::GetFolderPath('ProgramFilesX86'), [Environment]::GetFolderPath('CommonApplicationData'),
        [Environment]::GetFolderPath('LocalApplicationData'), [Environment]::GetFolderPath('ApplicationData'), [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('MyDocuments'))
    foreach ($n in $never) {
        if (-not $n) { continue }
        # neither one of these folders nor a folder that contains one of them
        if (($n.TrimEnd('\') + '\').StartsWith($full + '\', [StringComparison]::OrdinalIgnoreCase)) { return $false }
    }
    return $true
}
# The only single file that a cleaning tool removes
function Test-WrtpCleanFile([string]$path) {
    return (($path -eq (Join-Path ([Environment]::GetFolderPath('Windows')) 'MEMORY.DMP')) -and [IO.File]::Exists($path))
}
# Files that are older than $minDays, and the folders they are in
function Get-WrtpOldFiles([string]$path, [double]$minDays = 0, [string]$filter = '*') {
    $res = [pscustomobject]@{ Root = ''; Files = (New-Object System.Collections.Generic.List[IO.FileInfo]); Folders = (New-Object System.Collections.Generic.List[IO.DirectoryInfo]); Bytes = [long]0 }
    if (Test-WrtpCleanFile $path) { $f = New-Object IO.FileInfo $path; $res.Root = $f.FullName; $res.Files.Add($f); $res.Bytes = $f.Length; return $res }
    if (-not (Test-WrtpCleanFolder $path)) { return $res }
    $limit = (Get-Date).AddDays(-$minDays)
    $stack = New-Object System.Collections.Generic.Stack[IO.DirectoryInfo]
    $top = New-Object IO.DirectoryInfo $path
    $res.Root = $top.FullName
    $stack.Push($top)
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        try {
            foreach ($f in $dir.GetFiles($filter)) {
                if ($f.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
                if ($minDays -gt 0 -and ($f.LastWriteTime -gt $limit -or $f.CreationTime -gt $limit)) { continue }
                $res.Files.Add($f); $res.Bytes += $f.Length
            }
            foreach ($d in $dir.GetDirectories()) {
                if ($d.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
                if ($minDays -le 0 -or $d.CreationTime -le $limit) { $res.Folders.Add($d) }
                $stack.Push($d)
            }
        } catch { }
    }
    return $res
}
# Is every folder from $root down to $folder still a real folder? The files were listed before the question,
# and in the meantime a program could have put a link to another folder in its place.
function Test-WrtpSameTree([string]$folder, [string]$root) {
    $p = $folder.TrimEnd('\'); $stop = $root.TrimEnd('\')
    while ($p.Length -ge $stop.Length) {
        try { if ([IO.File]::GetAttributes($p) -band [IO.FileAttributes]::ReparsePoint) { return $false } } catch { return $false }
        if ($p.Length -eq $stop.Length) { return ($p -eq $stop) }
        $p = [IO.Path]::GetDirectoryName($p)
    }
    return $false
}
function Remove-WrtpOldFiles($found) {
    $res = [pscustomobject]@{ Bytes = [long]0; Files = 0; Skipped = 0 }
    $single = ($found.Files.Count -eq 1 -and $found.Files[0].FullName -eq $found.Root)
    foreach ($f in $found.Files) {
        $len = $f.Length
        try {
            if (-not $single -and -not (Test-WrtpSameTree $f.DirectoryName $found.Root)) { $res.Skipped++; continue }
            if ($f.Attributes -band [IO.FileAttributes]::ReadOnly) { $f.Attributes = 'Normal' }
            $f.Delete(); $res.Bytes += $len; $res.Files++
        } catch { $res.Skipped++ }
    }
    # The list goes from the top down, so the other way round every folder comes after what is in it
    for ($i = $found.Folders.Count - 1; $i -ge 0; $i--) {
        $d = $found.Folders[$i]
        try {
            if (Test-WrtpSameTree $d.FullName $found.Root) { $d.Delete($false) }
        } catch { }
    }
    return $res
}

# What each cleaning tool looks at. Windows.old, Prefetch, the Recycle Bin and the logs that
# SFC and DISM write are left out on purpose.
function Get-WrtpCleanPlaces([string]$set) {
    $user = Get-WrtpUserFolder
    $local = Join-Path $user 'AppData\Local'
    $roam = Join-Path $user 'AppData\Roaming'
    $win = [Environment]::GetFolderPath('Windows')
    $data = [Environment]::GetFolderPath('CommonApplicationData')
    $list = @()
    switch ($set) {
        'junk' {
            $list = @(
                @('Temporary files of your account', (Join-Path $local 'Temp'), 1, '*'),
                @('Temporary files of Windows', (Join-Path $win 'Temp'), 1, '*'),
                # Not the whole folder: Content.Outlook next to it can hold the only copy of an attachment that was edited
                @('Internet cache of Windows', (Join-Path $local 'Microsoft\Windows\INetCache\IE'), 0, '*'),
                @('Internet cache of protected pages', (Join-Path $local 'Microsoft\Windows\INetCache\Low'), 0, '*'),
                @('Error reports of your account', (Join-Path $local 'Microsoft\Windows\WER'), 0, '*'),
                @('Error reports of Windows', (Join-Path $data 'Microsoft\Windows\WER'), 0, '*'),
                @('Crash files of programs', (Join-Path $local 'CrashDumps'), 0, '*'),
                @('Installed update files', (Join-Path $win 'SoftwareDistribution\Download'), 10, '*'))
        }
        'dumps' {
            $list = @(
                @('Memory dump of the last crash', (Join-Path $win 'MEMORY.DMP'), 0, '*'),
                @('Small memory dumps', (Join-Path $win 'Minidump'), 0, '*.dmp'),
                @('Live kernel reports', (Join-Path $win 'LiveKernelReports'), 0, '*.dmp'),
                @('Crash files of programs', (Join-Path $local 'CrashDumps'), 0, '*.dmp'))
        }
        'gpu' {
            $list = @(
                @('NVIDIA DirectX cache', (Join-Path $local 'NVIDIA\DXCache'), 0, '*'),
                @('NVIDIA OpenGL cache', (Join-Path $local 'NVIDIA\GLCache'), 0, '*'),
                @('NVIDIA cache of your account', (Join-Path $local 'NVIDIA Corporation\NV_Cache'), 0, '*'),
                @('NVIDIA cache of all users', (Join-Path $data 'NVIDIA Corporation\NV_Cache'), 0, '*'),
                @('AMD DirectX cache', (Join-Path $local 'AMD\DxCache'), 0, '*'),
                @('AMD OpenGL cache', (Join-Path $local 'AMD\GLCache'), 0, '*'),
                @('Windows shader cache', (Join-Path $local 'D3DSCache'), 0, '*'))
        }
        'games' {
            $list = @(
                @('Discord', (Join-Path $roam 'Discord\Cache'), 0, '*'),
                @('Steam', (Join-Path $local 'Steam\htmlcache'), 0, '*'),
                @('Epic Games', (Join-Path $local 'EpicGamesLauncher\Saved\webcache'), 0, '*'),
                @('EA app', (Join-Path $local 'Electronic Arts\EA Desktop\Cache'), 0, '*'),
                @('Origin', (Join-Path $data 'Origin\DownloadCache'), 0, '*'),
                @('Windows shader cache', (Join-Path $local 'D3DSCache'), 0, '*'))
        }
    }
    return @(foreach ($p in $list) { [pscustomobject]@{ Title = $p[0]; Path = $p[1]; MinDays = $p[2]; Filter = $p[3] } })
}

# ------------------------------------------------------------------
# History: what ran and how it ended
# ------------------------------------------------------------------
function Add-WrtpHistory([string]$tool, [string]$titleEn, [string]$titleAr, [string]$result, [int]$seconds) {
    Use-WrtpLock {
        $list = @(Read-WrtpList 'history.json')
        $list += [pscustomobject]@{ Tool = $tool; En = $titleEn; Ar = $titleAr; Time = (Get-Date).ToString('s'); Result = $result; Seconds = $seconds }
        if ($list.Count -gt 100) { $list = @($list | Select-Object -Last 100) }
        Write-WrtpList 'history.json' $list
    }
}
function Get-WrtpHistory { return @(Read-WrtpList 'history.json') }
# Exit codes shared by the engines, the batch file and the window
$WrtpResults = @{ 0 = 'done'; 1 = 'failed'; 2 = 'cancelled'; 3 = 'restart'; 4 = 'partly'; 5 = 'seen'; 9 = 'finished' }
function Get-WrtpResult($code) {
    if ($null -ne $code -and $WrtpResults.ContainsKey([int]$code)) { return $WrtpResults[[int]$code] }
    return 'closed'
}
