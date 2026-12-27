<#
    Loaded by every Pester file. The tests must be safe on any PC, so:
      - the registry functions work on a scratch key under HKCU that is removed afterwards
      - WinRTP keeps its own files in the temporary folder of the test
      - every command in the engine that changes Windows is replaced by one that fails,
        so a test that forgets to replace a command stops instead of running it
#>
$src = Join-Path (Split-Path -Parent $PSScriptRoot) 'src'
. (Join-Path $src 'WinRTP-System.ps1')

# Commands with these verbs change something. The list is read from the engine itself, so a new command is covered too.
function Get-GuardedCommand {
    $verbs = 'Add', 'Checkpoint', 'Clear', 'Delete', 'Disable', 'Enable', 'Export', 'Import', 'Invoke', 'New', 'Register', 'Remove', 'Rename', 'Repair', 'Restart', 'Restore', 'Set', 'Start', 'Stop', 'Unregister'
    $harmless = 'New-Object', 'Add-Type', 'New-TimeSpan', 'New-ScheduledTaskAction', 'New-ScheduledTaskTrigger', 'New-ScheduledTaskPrincipal'
    $files = 'New-Item', 'Remove-Item', 'Set-Acl'
    $names = foreach ($f in 'WinRTP-Core.ps1', 'WinRTP-System.ps1') {
        $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $src $f), [ref]$null, [ref]$null)
        $ast.FindAll({ $args[0] -is [Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() }
    }
    $names | Where-Object { $_ -match '^([A-Z][a-z]+)-[A-Z]' -and $verbs -contains $Matches[1] -and $_ -notmatch '-Wrtp' -and $harmless -notcontains $_ -and $files -notcontains $_ } | Sort-Object -Unique
}
# Removing and moving files stays possible, but only in the folder of the test
$GuardedFileCommand = 'Remove-Item', 'Move-Item', 'Rename-Item'
function Assert-TestPath($paths) {
    foreach ($p in @($paths | Where-Object { $_ })) {
        if (-not [IO.Path]::GetFullPath([string]$p).StartsWith([string]$TestDrive, [StringComparison]::OrdinalIgnoreCase)) { throw ('A test touched a real file: ' + $p) }
    }
}
# Not a closure: that could not see the function above
function Get-FileGuard([string]$command) {
    return [scriptblock]::Create('foreach ($n in "Path", "LiteralPath", "Destination") { Assert-TestPath $PesterBoundParameters[$n] }; Microsoft.PowerShell.Management\' + $command + ' @PesterBoundParameters')
}
# The registry is a scratch key, and the files are in the temporary folder of the test
function Use-Scratch {
    $script:Scratch = 'Software\WinRTP-Tests-' + [guid]::NewGuid().ToString('N')
    Set-WrtpRegRoot $script:Scratch
    Set-WrtpHome (Join-Path ([string]$TestDrive) ('home-' + [guid]::NewGuid().ToString('N')))
    Set-WrtpOldHome (Join-Path ([string]$TestDrive) ('old-' + [guid]::NewGuid().ToString('N')))
    $script:WrtpAsked = $false
}
function Remove-Scratch { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($script:Scratch, $false) }
function Get-Said { return ($script:Said -join "`n") }
# Runs a tool as an administrator would, without being one
function Start-WrtpToolForTest([string]$name) { return [int](& $WrtpActions[$name] | Select-Object -Last 1) }
