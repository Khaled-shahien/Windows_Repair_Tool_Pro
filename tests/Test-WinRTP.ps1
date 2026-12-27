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
foreach ($f in @('WinRTP-GUI.ps1', 'WinRTP-Core.ps1', 'WinRTP-System.ps1', 'WinRTP-Drivers.ps1', 'WinRTP-Apps.ps1', 'WinRTP-Apps.csv', 'WinRTP-LaptopTest.ps1', 'WinRTP-Tools.ps1', 'WinRTP-GUI.bat', 'WindowsRepairToolPro.bat', 'Version.txt', 'assets\avatar.jpg')) {
    Check "src\$f exists" (Test-Path (Join-Path $src $f))
}
# Windows PowerShell 5.1 reads a file without BOM in the code page of the PC, which breaks Arabic text
$noBom = @(foreach ($f in Get-ChildItem $src, (Join-Path $repo 'tests') -Filter *.ps1) {
    $b = [IO.File]::ReadAllBytes($f.FullName)
    $hasBom = ($b.Length -gt 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF)
    if (-not $hasBom -and @($b | Where-Object { $_ -gt 127 } | Select-Object -First 1).Count -gt 0) { $f.Name }
})
Check 'Every PowerShell file with Arabic or other special text is UTF-8 with BOM' ($noBom.Count -eq 0) ($noBom -join ', ')
$bareLf = @(foreach ($f in Get-ChildItem $src, (Join-Path $repo 'tests') -File | Where-Object { $_.Extension -in '.ps1', '.bat', '.csv' }) {
    if ([regex]::IsMatch([IO.File]::ReadAllText($f.FullName), '(?<!\r)\n')) { $f.Name }
})
Check 'Every script uses CRLF line endings' ($bareLf.Count -eq 0) ($bareLf -join ', ')

Write-Host 'PowerShell syntax'
foreach ($f in Get-ChildItem $src, (Join-Path $repo 'scripts') -Filter *.ps1) {
    $errors = $null
    [void][Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errors)
    Check "$($f.Name) parses without errors" ($errors.Count -eq 0) (($errors | Select-Object -First 3 | ForEach-Object { "$($_.Message) @line $($_.Extent.StartLineNumber)" }) -join '; ')
}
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
$actions = @()
if ($drvText -match "ValidateSet\(([^)]*)\)") { $actions = @([regex]::Matches($Matches[1], "'([^']+)'") | ForEach-Object { $_.Groups[1].Value }) }
$used = @([regex]::Matches($batText, '(?m)^call :run_driver_engine ([a-z\-]+)') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
$badAct = @($used | Where-Object { $actions -notcontains $_ })
Check 'Every batch call uses a valid driver engine action' ($used.Count -gt 0 -and $badAct.Count -eq 0) ($badAct -join ', ')

Write-Host 'System engine'
# Loading the file with a dot only defines functions and tables
$sysActs = & { . (Join-Path $src 'WinRTP-System.ps1'); $WrtpActions.Keys }
$usedSys = @([regex]::Matches($batText, '(?m)(?:call :run_system|WinRTP-System\.ps1" -Action) ([a-z0-9_]+)') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
$badSys = @($usedSys | Where-Object { $sysActs -notcontains $_ })
$unusedSys = @($sysActs | Where-Object { $usedSys -notcontains $_ })
Check 'Every batch call uses a valid system action' ($usedSys.Count -gt 0 -and $badSys.Count -eq 0) ($badSys -join ', ')
Check 'Every system action is reachable from the batch engine' ($unusedSys.Count -eq 0) ($unusedSys -join ', ')

Write-Host 'Single exe and version'
$buildText = [IO.File]::ReadAllText((Join-Path $repo 'scripts\build-exe.ps1'))
$launchText = [IO.File]::ReadAllText((Join-Path $repo 'launcher\Launcher.cs'))
$notIn = @(Get-ChildItem $src -Recurse -File | Where-Object { $n = [regex]::Escape($_.Name); $buildText -notmatch $n -or $launchText -notmatch ('"' + $n + '"') } | ForEach-Object { $_.Name })
Check 'Every file in src is embedded in the exe and written by the launcher' ($notIn.Count -eq 0) ($notIn -join ', ')
$version = [IO.File]::ReadAllText((Join-Path $src 'Version.txt')).Trim()
$full = [regex]::Escape($version + '.0.0')
Check 'The exe has the version of Version.txt' ($launchText -match ('AssemblyVersion\("' + $full + '"\)') -and $launchText -match ('AssemblyFileVersion\("' + $full + '"\)')) $version
Check 'The manifest has the version of Version.txt' ([IO.File]::ReadAllText((Join-Path $repo 'launcher\app.manifest')) -match ('<assemblyIdentity version="' + $full + '"')) $version
Check 'The launcher writes the scripts to a folder that only administrators can change' ($launchText -match 'SpecialFolder\.ProgramFiles' -and $launchText -notmatch 'LocalApplicationData|GetTempPath')

Write-Host 'Apps bundle and Laptop Test'
$apps = @(Import-Csv (Join-Path $src 'WinRTP-Apps.csv'))
$dupIds = @($apps | Group-Object Id | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
$badSrc = @($apps | Where-Object { @('winget', 'msstore') -notcontains $_.Source -or -not $_.Id -or -not $_.Name -or -not $_.Group } | ForEach-Object { $_.Name })
Check 'Apps list has programs with unique ids' ($apps.Count -gt 0 -and $dupIds.Count -eq 0) ($dupIds -join ', ')
Check 'Every app has a name, group, id and a winget/msstore source' ($badSrc.Count -eq 0) ($badSrc -join ', ')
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
$installFn = $drvAst.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Install-CheckedMsi' }, $true)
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

# "set /p" keeps the earlier value when the person only presses Enter, so an old answer could start the wrong tool
$lines = $batText -split "`r?`n"
$kept = @(for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -notmatch '(?i)^\s*set /p "?([A-Za-z0-9_]+)=') { continue }
    $var = $Matches[1]
    $before = @($lines[[Math]::Max(0, $i - 12)..[Math]::Max(0, $i - 1)])
    if (-not ($before -match ('(?i)^\s*set "?' + $var + '="?\s*$'))) { "$var (line $($i + 1))" }
})
Check 'Every question in the batch engine forgets the earlier answer first' ($kept.Count -eq 0) ($kept -join ', ')
$inTemp = @(foreach ($f in Get-ChildItem $src -File | Where-Object { $_.Name -in 'WindowsRepairToolPro.bat', 'WinRTP-System.ps1', 'WinRTP-Drivers.ps1', 'WinRTP-Apps.ps1', 'WinRTP-Tools.ps1' }) {
    $n = 0
    foreach ($line in [IO.File]::ReadAllLines($f.FullName)) { $n++; if ($line -match '(?i)%temp%\\|%tmp%\\|\$env:te?mp\b|GetTempPath') { "$($f.Name):$n" } }
})
Check 'No engine keeps its files in the temporary folder, where other programs can change them' ($inTemp.Count -eq 0) ($inTemp -join ', ')

$noPath = @(foreach ($f in Get-ChildItem $src -Filter 'WinRTP-*.ps1') {
    # Before any command: PowerShell looks for the module of a command in the Documents folder first
    $ast = [Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$null)
    $first = $ast.EndBlock.Statements[0].Extent.Text
    if ($first -ne '$env:PSModulePath = $PSHOME + ''\Modules''') { $f.Name }
})
Check 'Every script takes modules from the folder of Windows only' ($noPath.Count -eq 0) ($noPath -join ', ')
$byName = @(foreach ($f in Get-ChildItem $src -Filter 'WinRTP-*.ps1') {
    $ast = [Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$null)
    foreach ($c in $ast.FindAll({ $args[0] -is [Management.Automation.Language.CommandAst] }, $true)) {
        if ($c.GetCommandName() -in 'winget', 'winget.exe' -or ($c.GetCommandName() -eq 'Start-Process' -and $c.Extent.Text -match '(https?|ms-[a-z-]+|shell):')) { '{0}:{1}' -f $f.Name, $c.Extent.StartLineNumber }
    }
    foreach ($v in $ast.FindAll({ $args[0] -is [Management.Automation.Language.VariableExpressionAst] }, $true)) {
        if ($v.VariablePath.UserPath -in 'env:ComSpec', 'env:ProgramFiles', 'env:ProgramFiles(x86)', 'env:ProgramData', 'env:windir') { '{0}:{1}' -f $f.Name, $v.Extent.StartLineNumber }
    }
})
Check 'No script starts Winget by its short name, a link as administrator, or a folder that a variable names' ($byName.Count -eq 0) ($byName -join ', ')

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

$noNote = @($Tools | Where-Object { $_.Level -ge 1 -and -not $ToolNotes.ContainsKey($_.Label) } | ForEach-Object { $_.Label })
Check 'Every Caution and Risky tool says what it will do before it starts' ($noNote.Count -eq 0) ($noNote -join ', ')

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

Write-Host 'Tests'
$machine = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Machine.Tests.ps1'))
$stop = "if (`$env:GITHUB_ACTIONS -ne 'true' -or `$env:RUNNER_ENVIRONMENT -ne 'github-hosted') { throw "
Check 'The tests that change Windows stop on any PC but a throw-away one' ([regex]::Matches($machine, '(?m)^Before(Discovery|All) \{\r?\n    ' + [regex]::Escape($stop)).Count -eq 2)
$runner = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Invoke-AllTests.ps1'))
Check 'The normal test run leaves them out' ($runner -notmatch 'Machine\.Tests' -and $runner -notmatch '\*\.Tests')

Write-Host ''
Write-Host ("{0} passed, {1} failed" -f $script:Passed, $script:Failed)
if ($script:Failed -gt 0) { exit 1 }
exit 0
