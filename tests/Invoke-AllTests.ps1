<#
    Runs every check of Windows Repair Tool Pro: static checks, PSScriptAnalyzer and the Pester
    tests. Nothing on this PC is repaired, cleaned or changed, and administrator rights are not needed.
    The groups run at the same time, each in its own PowerShell.

    Needs Windows PowerShell 5.1 and, once:
      Install-Module Pester -RequiredVersion 6.3.0 -Scope CurrentUser -Force -SkipPublisherCheck
      Install-Module PSScriptAnalyzer -RequiredVersion 1.25.0 -Scope CurrentUser -Force

    Usage:  powershell -ExecutionPolicy Bypass -File tests\Invoke-AllTests.ps1
    Exit code 0 = everything passed.
#>
param([string]$Group = '')
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$repo = Split-Path -Parent $here

# name -> what it runs. The slowest files are split into two groups by a tag.
$groups = [ordered]@{
    static   = { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $here 'Test-WinRTP.ps1'); $LASTEXITCODE }
    analyzer = { Invoke-Analyzer @(Get-ChildItem (Join-Path $repo 'src'), (Join-Path $repo 'scripts'), $here -Filter *.ps1 | Where-Object { $_.Name -ne 'WinRTP-System.ps1' }) }
    engine   = { Invoke-Analyzer @(Get-Item (Join-Path $repo 'src\WinRTP-System.ps1')) }    # takes as long as all the others together
    core     = { Invoke-TestFile 'Core.Tests.ps1' }
    batch    = { Invoke-TestFile 'Batch.Tests.ps1' }
    asking   = { Invoke-TestFile 'System.Tests.ps1' 'Asking' '' }
    system   = { Invoke-TestFile 'System.Tests.ps1' '' 'Asking' }
    engines  = { Invoke-TestFile 'Engines.Tests.ps1' }
    pages    = { Invoke-TestFile 'Window.Tests.ps1' 'Pages' '' }
    window   = { Invoke-TestFile 'Window.Tests.ps1' '' 'Pages' }
}
function Invoke-Analyzer($files) {
    Import-Module PSScriptAnalyzer -RequiredVersion 1.25.0
    $found = @(foreach ($f in $files) {
        $more = @()
        # Pester shares variables between blocks in a way that this rule cannot see
        if ($f.DirectoryName -eq $here) { $more = 'PSUseDeclaredVarsMoreThanAssignments' }
        Invoke-ScriptAnalyzer -Path $f.FullName -Settings (Join-Path $repo 'PSScriptAnalyzerSettings.psd1') -ExcludeRule $more
    })
    foreach ($f in $found) { '  {0}:{1}  {2}  {3}' -f $f.ScriptName, $f.Line, $f.RuleName, $f.Message }
    ('{0} finding(s) in {1} file(s)' -f $found.Count, $files.Count)
    return [Math]::Min(1, $found.Count)
}
function Invoke-TestFile([string]$file, [string]$tag = '', [string]$notTag = '') {
    Import-Module Pester -RequiredVersion 6.3.0
    $c = New-PesterConfiguration
    $c.Run.Path = Join-Path $here $file
    $c.Run.PassThru = $true
    if ($tag) { $c.Filter.Tag = $tag }
    if ($notTag) { $c.Filter.ExcludeTag = $notTag }
    $r = Invoke-Pester -Configuration $c
    # A file that could not be loaded has no failed test, but it did not pass either
    if ($r.Result -ne 'Passed' -or $r.TotalCount -eq 0) { return 1 }
    return 0
}

if ($Group) {
    $out = @(& $groups[$Group])
    $out | Select-Object -SkipLast 1
    exit ([int]$out[-1])
}

$logs = Join-Path ([IO.Path]::GetTempPath()) ('WinRTP-Tests-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $logs | Out-Null
$running = foreach ($name in $groups.Keys) {
    $log = Join-Path $logs ($name + '.txt')
    $p = Start-Process powershell.exe -ArgumentList ('-NoProfile -STA -ExecutionPolicy Bypass -File "{0}" -Group {1}' -f $PSCommandPath, $name) -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError ($log + '.err')
    [void]$p.Handle    # without this the exit code is lost
    [pscustomobject]@{ Name = $name; Process = $p; Log = $log }
}
$failed = @()
foreach ($r in $running) {
    $r.Process.WaitForExit()
    Write-Host ''
    Write-Host ('=== ' + $r.Name) -ForegroundColor Cyan
    Get-Content -LiteralPath $r.Log, ($r.Log + '.err') | Where-Object { $_ } | ForEach-Object { Write-Host $_ }
    if ($r.Process.ExitCode -ne 0) { $failed += $r.Name }
}
Remove-Item -LiteralPath $logs -Recurse -Force
Write-Host ''
if ($failed.Count -gt 0) { Write-Host ('FAILED: ' + ($failed -join ', ')) -ForegroundColor Red; exit 1 }
Write-Host 'Everything passed.' -ForegroundColor Green
exit 0
