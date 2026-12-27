<#
    WinRTP Apps Bundle - install many programs in one go.
    Created By Eng / Khaled Shahien

    Every program comes from its official source through Winget
    (winget community repository or Microsoft Store). The list lives in
    WinRTP-Apps.csv next to this file.

    -Action menu     : pick programs from a numbered list, then install them
    -Action install  : install the ids listed in -ListFile (one per line)
#>
param(
    [ValidateSet('menu', 'install')]
    [string]$Action = 'menu',
    [string]$ListFile = ''
)

# Modules of the Documents folder can be changed by every program, and this file runs as administrator
$env:PSModulePath = $PSHOME + '\Modules'
$ErrorActionPreference = 'Continue'
. (Join-Path (Split-Path -Parent $PSCommandPath) 'WinRTP-Core.ps1')
# 0 done, 1 failed, 2 cancelled, 3 restart needed, 4 partly done
$script:ExitCode = 2
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }

function Write-Line([string]$t = '', [string]$c = 'Gray') { Write-Host $t -ForegroundColor $c }
function Write-Rule { Write-Line ('=' * 60) 'DarkCyan' }
function Write-Title([string]$t) { Write-Rule; Write-Line ('  ' + $t) 'Green'; Write-Rule }

$Here = Split-Path -Parent $PSCommandPath
$CsvPath = Join-Path $Here 'WinRTP-Apps.csv'
if (-not (Test-Path -LiteralPath $CsvPath)) {
    Write-Line '[X] WinRTP-Apps.csv was not found next to this file.' 'Red'
    exit 1
}
$Catalog = @(Import-Csv -LiteralPath $CsvPath)
$i = 0
foreach ($a in $Catalog) { $i++; $a | Add-Member -NotePropertyName No -NotePropertyValue $i -Force }

$LogFile = Join-Path (Get-WrtpPath 'Logs') ('apps-' + (Get-WrtpStamp) + '.log')
function Write-Log([string]$t) { try { [void](Get-WrtpFolder 'Logs'); Add-Content -LiteralPath $LogFile -Value ((Format-WrtpDate (Get-Date) 'HH:mm:ss') + '  ' + $t) } catch { } }

# Winget exit codes that mean "nothing to do" or "done, restart to finish"
# https://github.com/microsoft/winget-cli/blob/master/doc/windows/package-manager/winget/returnCodes.md
$AlreadyCodes = @(-1978335189, -1978335135, -1978334963)
$RebootCodes = @(3010, 1641, -1978334967, -1978334965)
$FailText = @{
    -1978335215 = 'the file is not the one that its maker published'
    -1978334966 = 'restart the PC first, then try again'
    -1978335212 = 'not found in Winget'
}

function Test-Winget {
    if (Get-WrtpWinget) { return $true }
    Write-Line '[X] Winget (App Installer) is not available on this PC.' 'Red'
    Write-Line '    Install "App Installer" from the Microsoft Store first.' 'Yellow'
    return $false
}

function Test-Installed($app) {
    $winget = Get-WrtpWinget
    $null = & $winget list --id $app.Id --exact --source $app.Source --accept-source-agreements --disable-interactivity 2>$null
    return ($LASTEXITCODE -eq 0)
}

function Install-App($app) {
    $winget = Get-WrtpWinget
    $wa = @('install', '--id', $app.Id, '--exact', '--source', $app.Source, '--silent',
        '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity')
    # Out-Host: winget's own text must not become part of the answer of this function
    & $winget @wa | Out-Host
    return $LASTEXITCODE
}

function Install-Apps($apps) {
    $apps = @($apps)
    if ($apps.Count -eq 0) { Write-Line 'Nothing selected.' 'Yellow'; return }
    if (-not (Test-Winget)) { $script:ExitCode = 1; return }
    Write-Title ('Installing ' + $apps.Count + ' program(s)')
    Write-Line 'Every program is downloaded from its official source. Do not close this window.' 'White'
    Write-Line ('Log: ' + $LogFile) 'DarkGray'
    $res = @()
    $n = 0
    foreach ($a in $apps) {
        $n++
        Write-Line ''
        Write-Line ('[' + $n + '/' + $apps.Count + '] ' + $a.Name) 'Cyan'
        if (Test-Installed $a) {
            Write-Line '    Already installed - skipped.' 'DarkGreen'
            Write-Log ($a.Id + ' already installed')
            $res += [pscustomobject]@{ Name = $a.Name; State = 'Already installed' }
            continue
        }
        $code = Install-App $a
        Write-Log ($a.Id + ' exit ' + $code)
        if ($code -eq 0) { $st = 'Installed'; $col = 'Green' }
        elseif ($AlreadyCodes -contains $code) { $st = 'Already installed'; $col = 'DarkGreen' }
        elseif ($RebootCodes -contains $code) { $st = 'Installed (restart needed)'; $col = 'Yellow' }
        else {
            $why = $FailText[[int]$code]
            if (-not $why) { $why = 'code ' + $code }
            $st = 'Failed (' + $why + ')'; $col = 'Red'
        }
        Write-Line ('    ' + $st) $col
        $res += [pscustomobject]@{ Name = $a.Name; State = $st }
    }

    Write-Line ''
    Write-Title 'Result'
    foreach ($r in $res) {
        $col = 'Green'
        if ($r.State -like 'Failed*') { $col = 'Red' } elseif ($r.State -like '*restart needed*') { $col = 'Yellow' } elseif ($r.State -like 'Already*') { $col = 'DarkGreen' }
        Write-Line (('  {0,-36} {1}' -f $r.Name, $r.State)) $col
    }
    $ok = @($res | Where-Object { $_.State -notlike 'Failed*' }).Count
    $bad = $res.Count - $ok
    $script:ExitCode = 0
    if (@($res | Where-Object { $_.State -like '*restart needed*' }).Count -gt 0) { $script:ExitCode = 3 }
    if ($bad -gt 0) { $script:ExitCode = 4; if ($ok -eq 0) { $script:ExitCode = 1 } }
    Write-Line ''
    Write-Line ('Done: ' + $ok + ' ready, ' + $bad + ' failed.') 'White'
    if ($bad -gt 0) { Write-Line 'For failed programs: check the internet connection and run the bundle again.' 'Yellow' }
    $trial = @($apps | Where-Object { $_.Note -eq 'Trial' })
    if ($trial.Count -gt 0) {
        Write-Line ('Note: ' + (($trial | ForEach-Object { $_.Name }) -join ', ') + ' start as a trial; activate them with your own license.') 'DarkYellow'
    }
}

function ConvertTo-Selection([string]$text) {
    $sel = New-Object System.Collections.Generic.List[int]
    foreach ($part in ($text -split '[,\s]+')) {
        if (-not $part) { continue }
        if ($part -match '^(\d+)-(\d+)$') {
            $a = [int]$Matches[1]; $b = [int]$Matches[2]
            if ($a -gt $b) { $t = $a; $a = $b; $b = $t }
            for ($k = $a; $k -le $b; $k++) { if (-not $sel.Contains($k)) { $sel.Add($k) } }
        } elseif ($part -match '^\d+$') {
            $k = [int]$part
            if (-not $sel.Contains($k)) { $sel.Add($k) }
        }
    }
    return @($Catalog | Where-Object { $sel.Contains([int]$_.No) })
}

function Show-Menu {
    Write-Title 'Apps Bundle - pick the programs to install'
    $group = ''
    $col = 0
    $line = ''
    foreach ($a in $Catalog) {
        if ($a.Group -ne $group) {
            if ($line) { Write-Line $line 'Gray'; $line = '' }
            $group = $a.Group
            $col = 0
            Write-Line ''
            Write-Line ('  ' + $group) 'Yellow'
        }
        $mark = ' '
        if ($a.Pick -eq '1') { $mark = '*' }
        $cell = ('  [{0,2}]{1}{2}' -f $a.No, $mark, $a.Name)
        $line += $cell.PadRight(40)
        $col++
        if ($col -eq 2) { Write-Line $line 'Gray'; $line = ''; $col = 0 }
    }
    if ($line) { Write-Line $line 'Gray' }
    Write-Line ''
    Write-Line '  * = in the Essentials set' 'DarkGray'
    Write-Rule
    Write-Line '  Type numbers like 1,5,9 or ranges like 1-4' 'White'
    Write-Line '  E = Essentials set     A = everything     0 = cancel' 'White'
    Write-Rule
    $in = Read-Host 'Your choice'
    if ($null -eq $in) { return @() }
    $in = $in.Trim()
    if ($in -eq '0' -or -not $in) { return @() }
    if ($in -ieq 'E') { return @($Catalog | Where-Object { $_.Pick -eq '1' }) }
    if ($in -ieq 'A') { return $Catalog }
    return (ConvertTo-Selection $in)
}

# Loaded by the tests: nothing runs
if ($MyInvocation.InvocationName -eq '.') { return }
$Host.UI.RawUI.WindowTitle = 'WinRTP - Apps Bundle | Created By Eng / Khaled Shahien'
switch ($Action) {
    'menu' {
        $apps = @(Show-Menu)
        if ($apps.Count -eq 0) { Write-Line 'Cancelled.' 'Yellow'; break }
        Write-Line ''
        Write-Line 'Selected:' 'White'
        foreach ($a in $apps) { Write-Line ('  - ' + $a.Name) 'Cyan' }
        $ok = Read-Host ('Install these ' + $apps.Count + ' program(s)? [Y/N]')
        if ($ok -notmatch '^[Yy]') { Write-Line 'Cancelled.' 'Yellow'; break }
        Install-Apps $apps
    }
    'install' {
        if (-not $ListFile -or -not (Test-Path -LiteralPath $ListFile)) {
            Write-Line '[X] The selection list was not found.' 'Red'
            $script:ExitCode = 1
            break
        }
        $ids = @(Get-Content -LiteralPath $ListFile | ForEach-Object { $_.Trim() } | Where-Object { $_ })
        $apps = @(foreach ($id in $ids) { $Catalog | Where-Object { $_.Id -eq $id } | Select-Object -First 1 })
        Install-Apps $apps
    }
}
exit $script:ExitCode
