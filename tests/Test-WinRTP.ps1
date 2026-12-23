<#
    Static checks for Windows Repair Tool Pro. They never run a repair command
    and do not need Administrator rights, so they are safe on any machine and in CI.

    Usage:  powershell -ExecutionPolicy Bypass -File tests\Test-WinRTP.ps1
    Exit code 0 = all checks passed.
#>
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $PSCommandPath)
$src  = Join-Path $repo 'src'
$gui  = Join-Path $src 'WinRTP-GUI.ps1'
$bat  = Join-Path $src 'WindowsRepairToolPro.bat'
$drv  = Join-Path $src 'WinRTP-Drivers.ps1'

$script:Failed = 0
$script:Passed = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
    if ($ok) { $script:Passed++; Write-Host "  [PASS] $name" -ForegroundColor Green }
    else { $script:Failed++; Write-Host "  [FAIL] $name  $detail" -ForegroundColor Red }
}

$guiBytes = [IO.File]::ReadAllBytes($gui)
$guiText  = [IO.File]::ReadAllText($gui)
$batText  = [IO.File]::ReadAllText($bat)

Write-Host 'Files and encoding'
foreach ($f in @('WinRTP-GUI.ps1', 'WinRTP-Drivers.ps1', 'WinRTP-Apps.ps1', 'WinRTP-Apps.csv', 'WinRTP-LaptopTest.ps1', 'WinRTP-Tools.ps1', 'WinRTP-GUI.bat', 'WindowsRepairToolPro.bat', 'Version.txt', 'assets\avatar.jpg')) {
    Check "src\$f exists" (Test-Path (Join-Path $src $f))
}
Check 'WinRTP-GUI.ps1 is UTF-8 with BOM (needed for Arabic on PowerShell 5.1)' ($guiBytes.Length -gt 3 -and $guiBytes[0] -eq 0xEF -and $guiBytes[1] -eq 0xBB -and $guiBytes[2] -eq 0xBF)
$ltBytes = [IO.File]::ReadAllBytes((Join-Path $src 'WinRTP-LaptopTest.ps1'))
Check 'WinRTP-LaptopTest.ps1 is UTF-8 with BOM' ($ltBytes.Length -gt 3 -and $ltBytes[0] -eq 0xEF -and $ltBytes[1] -eq 0xBB -and $ltBytes[2] -eq 0xBF)
foreach ($f in @($gui, $drv, $bat, (Join-Path $src 'WinRTP-GUI.bat'), (Join-Path $src 'WinRTP-Apps.ps1'), (Join-Path $src 'WinRTP-LaptopTest.ps1'), (Join-Path $src 'WinRTP-Tools.ps1'))) {
    $t = [IO.File]::ReadAllText($f)
    $lf = ([regex]::Matches($t, '(?<!\r)\n')).Count
    Check "$(Split-Path -Leaf $f) uses CRLF line endings" ($lf -eq 0) "($lf bare LF)"
}

Write-Host 'PowerShell syntax'
$tokens = $null; $errors = $null
[void][Management.Automation.Language.Parser]::ParseInput($guiText, [ref]$tokens, [ref]$errors)
Check 'WinRTP-GUI.ps1 parses without errors' ($errors.Count -eq 0) (($errors | Select-Object -First 3 | ForEach-Object { "$($_.Message) @line $($_.Extent.StartLineNumber)" }) -join '; ')
$scanStart = $guiText.IndexOf("`$SpecScriptText = @'")
$scanEnd   = $guiText.IndexOf("`n'@", $scanStart)
Check 'Device-specs scanner block is present' ($scanStart -ge 0 -and $scanEnd -gt $scanStart)
if ($scanStart -ge 0 -and $scanEnd -gt $scanStart) {
    $scanText = $guiText.Substring($scanStart, $scanEnd - $scanStart)
    $scanText = $scanText.Substring($scanText.IndexOf("`n") + 1)
    $e2 = $null
    [void][Management.Automation.Language.Parser]::ParseInput($scanText, [ref]$null, [ref]$e2)
    Check 'Device-specs scanner parses without errors' ($e2.Count -eq 0)
}

$drvScan = $guiText.IndexOf("`$DriverScanText = @'")
$drvEnd  = $guiText.IndexOf("`n'@", $drvScan)
Check 'Driver Center scan block is present' ($drvScan -ge 0 -and $drvEnd -gt $drvScan)
if ($drvScan -ge 0 -and $drvEnd -gt $drvScan) {
    $t = $guiText.Substring($drvScan, $drvEnd - $drvScan)
    $t = $t.Substring($t.IndexOf("`n") + 1)
    $e3 = $null
    [void][Management.Automation.Language.Parser]::ParseInput($t, [ref]$null, [ref]$e3)
    Check 'Driver Center scan parses without errors' ($e3.Count -eq 0)
}

Write-Host 'Driver engine'
$drvText = [IO.File]::ReadAllText($drv)
$e4 = $null
[void][Management.Automation.Language.Parser]::ParseInput($drvText, [ref]$null, [ref]$e4)
Check 'WinRTP-Drivers.ps1 parses without errors' ($e4.Count -eq 0) (($e4 | Select-Object -First 3 | ForEach-Object { "$($_.Message) @line $($_.Extent.StartLineNumber)" }) -join '; ')
$actions = @()
if ($drvText -match "ValidateSet\(([^)]*)\)") { $actions = @([regex]::Matches($Matches[1], "'([^']+)'") | ForEach-Object { $_.Groups[1].Value }) }
$used = @([regex]::Matches($batText, '(?m)^call :run_driver_engine ([a-z\-]+)') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
$badAct = @($used | Where-Object { $actions -notcontains $_ })
Check 'Every batch call uses a valid driver engine action' ($used.Count -gt 0 -and $badAct.Count -eq 0) ($badAct -join ', ')
Check 'Driver engine is embedded in the exe build' ([IO.File]::ReadAllText((Join-Path $repo 'scripts\build-exe.ps1')) -match 'WinRTP-Drivers\.ps1')
Check 'Launcher extracts the driver engine' ([IO.File]::ReadAllText((Join-Path $repo 'launcher\Launcher.cs')) -match '"WinRTP-Drivers\.ps1"')

Write-Host 'Apps bundle and Laptop Test'
foreach ($f in 'WinRTP-Apps.ps1', 'WinRTP-LaptopTest.ps1', 'WinRTP-Tools.ps1') {
    $e5 = $null
    [void][Management.Automation.Language.Parser]::ParseInput([IO.File]::ReadAllText((Join-Path $src $f)), [ref]$null, [ref]$e5)
    Check "$f parses without errors" ($e5.Count -eq 0) (($e5 | Select-Object -First 3 | ForEach-Object { "$($_.Message) @line $($_.Extent.StartLineNumber)" }) -join '; ')
}
$apps = @(Import-Csv (Join-Path $src 'WinRTP-Apps.csv'))
$dupIds = @($apps | Group-Object Id | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
$badSrc = @($apps | Where-Object { @('winget', 'msstore') -notcontains $_.Source -or -not $_.Id -or -not $_.Name -or -not $_.Group } | ForEach-Object { $_.Name })
Check 'Apps list has programs with unique ids' ($apps.Count -gt 0 -and $dupIds.Count -eq 0) ($dupIds -join ', ')
Check 'Every app has a name, group, id and a winget/msstore source' ($badSrc.Count -eq 0) ($badSrc -join ', ')
$buildText = [IO.File]::ReadAllText((Join-Path $repo 'scripts\build-exe.ps1'))
$launchText = [IO.File]::ReadAllText((Join-Path $repo 'launcher\Launcher.cs'))
$missRes = @('WinRTP-Apps.ps1', 'WinRTP-Apps.csv', 'WinRTP-LaptopTest.ps1', 'WinRTP-Tools.ps1' | Where-Object { $buildText -notmatch [regex]::Escape($_) -or $launchText -notmatch ('"' + [regex]::Escape($_) + '"') })
Check 'Apps engine, apps list, Laptop Test and technician tools are embedded in the exe' ($missRes.Count -eq 0) ($missRes -join ', ')
$ltText = [IO.File]::ReadAllText((Join-Path $src 'WinRTP-LaptopTest.ps1'))
$pageIds = @([regex]::Matches($ltText, "(?m)^function Show-Page-([a-z]+)") | ForEach-Object { $_.Groups[1].Value })
$testIds = @([regex]::Matches($ltText, "@\{ Id = '([a-z]+)'") | ForEach-Object { $_.Groups[1].Value })
$noPage = @($testIds | Where-Object { $pageIds -notcontains $_ })
Check 'Every Laptop Test has a page' ($testIds.Count -gt 0 -and $noPage.Count -eq 0) ($noPage -join ', ')
$toolsText = [IO.File]::ReadAllText((Join-Path $src 'WinRTP-Tools.ps1'))
$toolActs = @()
if ($toolsText -match "ValidateSet\(([^)]*)\)") { $toolActs = @([regex]::Matches($Matches[1], "'([^']+)'") | ForEach-Object { $_.Groups[1].Value }) }
$usedTools = @([regex]::Matches($batText, '(?m)^call :run_tools_engine ([a-z\-]+)') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
$badTools = @($usedTools | Where-Object { $toolActs -notcontains $_ })
$unusedTools = @($toolActs | Where-Object { $usedTools -notcontains $_ })
Check 'Every batch call uses a valid technician tools action' ($usedTools.Count -gt 0 -and $badTools.Count -eq 0) ($badTools -join ', ')
Check 'Every technician tools action is reachable from the batch engine' ($unusedTools.Count -eq 0) ($unusedTools -join ', ')

Write-Host 'Driver pack signature'
# Loads only the function under test; nothing is installed.
$drvAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $src 'WinRTP-Drivers.ps1'), [ref]$null, [ref]$null)
$trustFn = $drvAst.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-PackTrust' }, $true)
. ([scriptblock]::Create($trustFn.Extent.Text))
$signed = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
Check 'A file signed by Microsoft is trusted' ((Get-PackTrust $signed) -eq 'Microsoft') (Get-PackTrust $signed)
$fake = Join-Path ([IO.Path]::GetTempPath()) ('SurfaceTest_' + [guid]::NewGuid().ToString('N') + '.msi')
try {
    [IO.File]::WriteAllText($fake, 'not an installer')
    Check 'An unsigned file with a pack name is not trusted' ((Get-PackTrust $fake) -ne 'Microsoft') (Get-PackTrust $fake)
} finally { Remove-Item -LiteralPath $fake -Force -ErrorAction SilentlyContinue }
Check 'A missing file is not trusted' ((Get-PackTrust $fake) -eq 'Unknown')
$installFn = $drvAst.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Install-SurfaceMsi' }, $true)
$code = $installFn.Extent.Text
Check 'The signature is checked before msiexec runs' ($code.IndexOf('Confirm-SurfaceMsi') -ge 0 -and $code.IndexOf('Confirm-SurfaceMsi') -lt $code.IndexOf('msiexec'))

Write-Host 'Batch engine labels'
$labelSet = @{}
$dupLabels = @()
foreach ($m in [regex]::Matches($batText, '(?m)^\s*:([A-Za-z0-9_\-]+)\s*$')) {
    $k = $m.Groups[1].Value.ToLower()
    if ($labelSet.ContainsKey($k)) { $dupLabels += $k } else { $labelSet[$k] = $true }
}
Check 'Batch engine has no duplicate labels' ($dupLabels.Count -eq 0) ($dupLabels -join ', ')
$badJump = @()
$ln = 0
foreach ($line in ($batText -split "`r?`n")) {
    $ln++
    if ($line -match '^\s*(::|rem\s)') { continue }
    foreach ($m in [regex]::Matches($line, '(?i)\b(goto|call)\s+(:?)([A-Za-z0-9_\-]+)')) {
        $kind = $m.Groups[1].Value.ToLower(); $t = $m.Groups[3].Value.ToLower()
        if ($kind -eq 'call' -and -not $m.Groups[2].Value) { continue }
        if ($t -eq 'eof') { continue }
        if (-not $labelSet.ContainsKey($t)) { $badJump += "$kind $t (line $ln)" }
    }
}
Check 'Every goto and call in the batch engine has a target label' ($badJump.Count -eq 0) ($badJump -join ', ')

Write-Host 'Tool catalog'
# Load only the data part of the GUI script (categories + Add-Tool calls); no UI is created.
$catStart = $guiText.IndexOf('$Categories = @(')
$catEnd   = $guiText.IndexOf('$FeaturedLabels')
$catEnd   = $guiText.IndexOf("`n", $catEnd)
$catalog  = $guiText.Substring($catStart, $catEnd - $catStart)
. ([scriptblock]::Create($catalog))
Check 'Catalog has categories' ($Categories.Count -gt 0)
Check 'Catalog has tools' ($Tools.Count -gt 0)
$catIds = @($Categories | ForEach-Object { $_.Id })
$batLabels = @{}
foreach ($m in [regex]::Matches($batText, '(?m)^:([A-Za-z0-9_\-]+)')) { $batLabels[$m.Groups[1].Value.ToLower()] = $true }
$badCat = @($Tools | Where-Object { $catIds -notcontains $_.Cat })
Check 'Every tool belongs to a known category' ($badCat.Count -eq 0) (($badCat | ForEach-Object { $_.Label }) -join ', ')
$emptyCats = @($catIds | Where-Object { $id = $_; -not ($Tools | Where-Object { $_.Cat -eq $id }) })
Check 'Every category has at least one tool' ($emptyCats.Count -eq 0) ($emptyCats -join ', ')
$missing = @($Tools | Where-Object { $_.Kind -eq 'bat' -and -not $batLabels.ContainsKey($_.Label.ToLower()) } | ForEach-Object { $_.Label })
Check 'Every GUI tool has a matching :label in WindowsRepairToolPro.bat' ($missing.Count -eq 0) ($missing -join ', ')
Check 'Restore-point tool label exists in the batch engine' ($batLabels.ContainsKey($RestoreTool.Label.ToLower()))
$badFeatured = @($FeaturedLabels | Where-Object { $l = $_; -not ($Tools | Where-Object { $_.Label -eq $l }) })
Check 'Every Home quick action points to a real tool' ($badFeatured.Count -eq 0) ($badFeatured -join ', ')
$badTest = @($Tools | Where-Object { $_.Kind -eq 'test' -and $testIds -notcontains $_.Cmd } | ForEach-Object { $_.Label })
Check 'Every Laptop Test tool opens a real test page' ($badTest.Count -eq 0) ($badTest -join ', ')
$noText = @($Tools | Where-Object { -not $_.En -or -not $_.Ar })
Check 'Every tool has English and Arabic names' ($noText.Count -eq 0) (($noText | ForEach-Object { $_.Label }) -join ', ')

Write-Host 'Translations'
$strStart = $guiText.IndexOf('$Str = @{')
$strEnd   = $guiText.IndexOf('$Categories = @(')
. ([scriptblock]::Create($guiText.Substring($strStart, $strEnd - $strStart)))
$onlyEn = @($Str.en.Keys | Where-Object { -not $Str.ar.ContainsKey($_) })
$onlyAr = @($Str.ar.Keys | Where-Object { -not $Str.en.ContainsKey($_) })
Check 'English and Arabic UI strings have the same keys' ($onlyEn.Count -eq 0 -and $onlyAr.Count -eq 0) ("en-only: $($onlyEn -join ',')  ar-only: $($onlyAr -join ',')")

Write-Host 'Batch engine'
Check 'Batch engine supports the GUI --run dispatch' ($batText -match '"%~1"=="--run"')
Check 'Batch engine shows the Created By credit' ($batText -match 'Created By Eng / Khaled Shahien')

Write-Host ''
Write-Host ("{0} passed, {1} failed" -f $script:Passed, $script:Failed)
if ($script:Failed -gt 0) { exit 1 }
exit 0
