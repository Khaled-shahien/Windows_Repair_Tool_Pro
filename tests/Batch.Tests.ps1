# Runs single parts of WindowsRepairToolPro.bat that only print and count. No tool of the file is started:
# every part is copied into a file of its own, without the start that asks for administrator rights.
BeforeAll {
    . (Join-Path $PSScriptRoot 'Guard.ps1')
    $script:Bat = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\src\WindowsRepairToolPro.bat'))

    # The text from a label to the next empty line that is followed by another label
    function Get-Part([string]$label) {
        $m = [regex]::Match($script:Bat, '(?ms)^:' + $label + '\r\n.*?(?=^:\w+\r\n)')
        if (-not $m.Success) { throw ('No label ' + $label) }
        return $m.Value
    }

    # Runs a part with a given exit code of the command before it. Returns what it printed and WRTP_RC.
    function Invoke-Part([string]$label, [string]$argument, [int]$before, [string[]]$first) {
        $file = Join-Path ([string]$TestDrive) 'part.bat'
        $lines = @('@echo off') + $first + @(
            ('cmd /c exit {0}' -f $before)
            ('call :{0} {1}' -f $label, $argument)
            'echo RC=%WRTP_RC%'
            'exit /b'
            (Get-Part $label)
            ':end_of_part'
        )
        [IO.File]::WriteAllText($file, ($lines -join "`r`n") + "`r`n", (New-Object Text.ASCIIEncoding))
        $out = (& ([Environment]::SystemDirectory + '\cmd.exe') /d /c $file | Out-String)
        return [pscustomobject]@{ Text = $out; RC = [regex]::Match($out, 'RC=(\S*)').Groups[1].Value }
    }
}

Describe 'WindowsRepairToolPro.bat' {
    Context 'What Winget answered' {
        It 'tells <Code> as <RC>' -ForEach @(
            @{ Code = 0; RC = 0; Text = 'Done' }
            @{ Code = -1978335135; RC = 5; Text = 'installed already' }
            @{ Code = -1978335189; RC = 5; Text = 'installed already' }
            @{ Code = -1978334963; RC = 5; Text = 'installed already' }
            @{ Code = -1978334967; RC = 3; Text = 'Restart the PC to finish' }
            @{ Code = -1978334965; RC = 3; Text = 'Restart the PC to finish' }
            @{ Code = -1978335215; RC = 1; Text = 'did not run it' }
            @{ Code = -1978334966; RC = 1; Text = 'Restart the PC, then try again' }
            @{ Code = -1978335212; RC = 1; Text = 'could not do it (code -1978335212)' }
            @{ Code = 1; RC = 1; Text = 'could not do it (code 1)' }
        ) {
            $r = Invoke-Part 'winget_result' ([string]$Code) 0 @()
            $r.RC | Should -Be $RC
            $r.Text | Should -BeLike ('*' + $Text + '*')
            [regex]::Matches($r.Text, '\[(OK|X)\]').Count | Should -Be 1
        }

        # Its errors are negative numbers. "if errorlevel 1" is true for positive ones only.
        It 'tells an update of all programs that ended with <Code> as <RC>' -ForEach @(
            @{ Code = 0; RC = 0; Text = 'All programs are up to date' }
            @{ Code = -1978335189; RC = 0; Text = 'All programs are up to date' }
            @{ Code = -1978335188; RC = 4; Text = 'Some programs were not updated' }
            @{ Code = -1978334967; RC = 3; Text = 'Restart the PC to finish' }
            @{ Code = 1; RC = 4; Text = 'Some programs were not updated' }
        ) {
            $r = Invoke-Part 'winget_updated' '' $Code @()
            $r.RC | Should -Be $RC
            $r.Text | Should -BeLike ('*' + $Text + '*')
        }

        It 'never asks for an error of Winget with "if errorlevel 1"' {
            $lines = $script:Bat -split '\r\n'
            $bad = for ($i = 0; $i -lt $lines.Count; $i++) {
                if ($lines[$i] -match '^\s*"%WRTP_WINGET%"') {
                    $lines[($i + 1)..($i + 3)] | Where-Object { $_ -notmatch '^::' -and $_ -match '(?<!not )errorlevel \d' }
                }
            }
            @($lines | Where-Object { $_ -match '^\s*"%WRTP_WINGET%"' }).Count | Should -BeGreaterThan 10
            $bad | Should -BeNullOrEmpty
        }
    }

    Context 'Programs by full path' {
        It 'starts Winget from Program Files, never by its short name' {
            $lines = @($script:Bat -split '\r\n' | Where-Object { $_ -notmatch '^\s*::' } | ForEach-Object { $_ -replace '\becho .*' })
            @($lines | Where-Object { $_ -match '(^|[\s"(&|])winget(\.exe)?"? +\w' -or $_ -match 'where +winget' }) | Should -BeNullOrEmpty
        }

        It 'sets the folders for modules and programs before it starts anything' {
            foreach ($f in 'WindowsRepairToolPro.bat', 'WinRTP-GUI.bat') {
                $text = [IO.File]::ReadAllText((Join-Path $PSScriptRoot ('..\src\' + $f)))
                $set = $text.IndexOf('set "PSModulePath=%SystemRoot%\System32\WindowsPowerShell\v1.0\Modules"')
                $set | Should -BeGreaterThan 0
                $set | Should -BeLessThan $text.IndexOf('powershell -')
                $comspec = $text.IndexOf('set "ComSpec=%SystemRoot%\System32\cmd.exe"')
                $comspec | Should -BeGreaterThan 0
                $comspec | Should -BeLessThan $set    # "for /f" starts what ComSpec names
            }
        }
    }

    Context 'The result for the window' {
        It 'is written before the pause, so that closing the console does not lose it' {
            $first = @('set "WRTP_GUI=1"', 'set "WRTP_RC=4"', 'set "WINRTP_RESULT=12ab"', ('set "WRTP_TMP={0}"' -f [string]$TestDrive))
            $part = Get-Part 'safe_pause'
            $part.IndexOf('result_%WINRTP_RESULT%.txt') | Should -BeLessThan $part.IndexOf('powershell ')
            $script:Bat = $script:Bat -replace '(?m)^powershell -NoProfile -Command "Start-Sleep -Milliseconds 100.*$', 'rem no pause here'
            [void](Invoke-Part 'safe_pause' '' 0 $first)
            [IO.File]::ReadAllText((Join-Path ([string]$TestDrive) 'result_12ab.txt')).Trim() | Should -Be '4'
        }

        It 'takes a name of letters and digits only: <Name> becomes "<Kept>"' -ForEach @(
            @{ Name = '0a1b2c'; Kept = '0a1b2c' }
            @{ Name = '..\..\file'; Kept = '' }
            @{ Name = 'ab cd'; Kept = '' }
        ) {
            $check = [regex]::Match($script:Bat, '(?m)^for /f "delims=0123456789abcdef".*$').Value.Trim()
            $file = Join-Path ([string]$TestDrive) 'name.bat'
            [IO.File]::WriteAllText($file, "@echo off`r`nset `"WINRTP_RESULT=$Name`"`r`n$check`r`necho [%WINRTP_RESULT%]`r`n", (New-Object Text.ASCIIEncoding))
            (& ([Environment]::SystemDirectory + '\cmd.exe') /d /c $file | Out-String).Trim() | Should -Be ('[' + $Kept + ']')
        }
    }

    Context 'Licences' {
        It 'asks before a key of Office goes in, and never takes one out on "no"' {
            $part = Get-Part 'wo_office_activate'
            $part.IndexOf('choice /c YN') | Should -BeLessThan $part.IndexOf('/inpkey')
            $part | Should -Not -Match '/unpkey'
        }

        It 'says that a new edition is not a licence before it asks' {
            $part = Get-Part 'wo_win_convert'
            $part.IndexOf('it is not a licence') | Should -BeGreaterThan 0
            $part.IndexOf('it is not a licence') | Should -BeLessThan $part.IndexOf('choice /c YN')
            $part.IndexOf('choice /c YN') | Should -BeLessThan $part.IndexOf('changepk.exe')
        }

        It 'asks before it installs 13 runtimes, and names Java' {
            $part = Get-Part 'install_core_runtimes'
            $part.IndexOf('Oracle Java') | Should -BeLessThan $part.IndexOf('choice /c YN')
            $part.IndexOf('choice /c YN') | Should -BeLessThan $part.IndexOf('call :install_pkg')
        }

        It 'keeps the result of an Office conversion' {
            $start = $script:Bat.IndexOf("`r`n:wo_office_convert_prepare`r`n")
            $end = $script:Bat.IndexOf("`r`n:wo_office_uninstall`r`n")
            $script:Bat.Substring($start, $end - $start) | Should -Not -Match 'goto wo_office_convert\r\n'
        }
    }
}
