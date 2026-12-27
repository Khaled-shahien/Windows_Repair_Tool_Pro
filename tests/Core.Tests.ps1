BeforeAll { . (Join-Path $PSScriptRoot 'Guard.ps1') }

Describe 'WinRTP-Core' {
    BeforeAll {
        foreach ($c in Get-GuardedCommand) { Mock $c { throw ('A test called a real command: ' + $c) }.GetNewClosure() }
        Mock Invoke-WrtpNative { throw ('A test started a real program: ' + $file) }
        foreach ($c in $GuardedFileCommand) { Mock $c (Get-FileGuard $c) }
        Mock Protect-WrtpFolder { }
    }
    BeforeEach { Use-Scratch }
    AfterEach { Remove-Scratch }

    Context 'The safety net of these tests' {
        It 'stops a test that would remove or move a real file' {
            $f = Join-Path ([Environment]::GetFolderPath('Windows')) 'winrtp-does-not-exist'
            { Remove-Item -LiteralPath $f } | Should -Throw '*real file*'
            { Move-Item -LiteralPath (Join-Path ([string]$TestDrive) 'x') -Destination $f } | Should -Throw '*real file*'
        }
    }

    Context 'Registry values' {
        It 'keeps a <Kind> value exactly as it was' -ForEach @(
            @{ Kind = 'DWord'; Text = '4294967295' }, @{ Kind = 'DWord'; Text = '0' }, @{ Kind = 'QWord'; Text = '18446744073709551615' },
            @{ Kind = 'String'; Text = '' }, @{ Kind = 'String'; Text = 'C:\a b' }, @{ Kind = 'ExpandString'; Text = '%SystemRoot%\x' },
            @{ Kind = 'Binary'; Text = '90 12 03 80 10 00 00 00' }, @{ Kind = 'MultiString'; Text = "one`ntwo three" }
        ) {
            Set-WrtpReg 'HKLM:\SOFTWARE\T' 'v' $Kind $Text
            $r = Get-WrtpReg 'HKLM:\SOFTWARE\T' 'v'
            $r.HasValue | Should -BeTrue
            $r.Kind | Should -Be $Kind
            $r.Text | Should -BeExactly $Text
        }
        It 'says that a missing key and a missing value are not there' {
            (Get-WrtpReg 'HKLM:\SOFTWARE\None' 'v').HasKey | Should -BeFalse
            Set-WrtpReg 'HKLM:\SOFTWARE\T' 'v' 'DWord' '1'
            $r = Get-WrtpReg 'HKLM:\SOFTWARE\T' 'other'
            $r.HasKey | Should -BeTrue
            $r.HasValue | Should -BeFalse
        }
        It 'refuses a path that is not a registry path' { { Resolve-WrtpKey 'C:\Windows' } | Should -Throw }
        It 'uses the settings of the person who is signed in, not of the administrator who typed the password' {
            Mock Get-WrtpUserSid { 'S-1-5-21-1-2-3-1001' }
            Set-WrtpRegRoot ''
            $r = Resolve-WrtpKey 'HKCU:\Control Panel\Desktop'
            Set-WrtpRegRoot $script:Scratch
            $r.Root.Name | Should -Be 'HKEY_USERS'
            $r.Sub | Should -Be 'S-1-5-21-1-2-3-1001\Control Panel\Desktop'
        }
    }

    Context 'Tweaks and undo' {
        It 'puts back the value that was there, not the Windows default' {
            Set-WrtpReg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' 'String' '250'
            (Set-WrtpTweak 'tweak_menu_delay').State | Should -Be 'done'
            Test-WrtpTweak 'tweak_menu_delay' | Should -BeTrue
            (Undo-WrtpTweak 'tweak_menu_delay').State | Should -Be 'done'
            (Get-WrtpReg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay').Text | Should -Be '250'
            @(Get-WrtpChanges).Count | Should -Be 0
        }
        It 'removes a value and the keys that the tweak made' {
            (Set-WrtpTweak 'tweak_win11_menu').State | Should -Be 'done'
            $key = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}'
            Test-WrtpKey ($key + '\InprocServer32') | Should -BeTrue
            [void](Undo-WrtpTweak 'tweak_win11_menu')
            Test-WrtpKey $key | Should -BeFalse
        }
        It 'leaves a key that something else uses by now' {
            [void](Set-WrtpTweak 'tweak_lock_screen')
            Set-WrtpReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization' 'Other' 'DWord' '7'
            [void](Undo-WrtpTweak 'tweak_lock_screen')
            (Get-WrtpReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization' 'Other').Text | Should -Be '7'
            (Get-WrtpReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization' 'NoLockScreen').HasValue | Should -BeFalse
        }
        It 'does not overwrite a setting that was changed after the tweak' {
            Set-WrtpReg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' 'String' '250'
            [void](Set-WrtpTweak 'tweak_menu_delay')
            Set-WrtpReg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' 'String' '80'
            $r = Undo-WrtpChange (Get-WrtpChanges)[0]
            $r.Kept | Should -Be 1
            (Get-WrtpReg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay').Text | Should -Be '80'
        }
        It 'keeps the earlier value when a tweak is turned on twice' {
            Set-WrtpReg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' 'String' '250'
            [void](Set-WrtpTweak 'tweak_menu_delay')
            (Set-WrtpTweak 'tweak_menu_delay').State | Should -Be 'already'
            @(Get-WrtpChanges).Count | Should -Be 1
            [void](Undo-WrtpTweak 'tweak_menu_delay')
            (Get-WrtpReg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay').Text | Should -Be '250'
        }
        It 'turns off a tweak of version 2.2, which kept no earlier value' {
            Set-WrtpReg 'HKCU:\Control Panel\Mouse' 'MouseSpeed' 'String' '0'
            Set-WrtpReg 'HKCU:\Control Panel\Mouse' 'MouseThreshold1' 'String' '0'
            Set-WrtpReg 'HKCU:\Control Panel\Mouse' 'MouseThreshold2' 'String' '0'
            (Undo-WrtpTweak 'tweak_mouse').State | Should -Be 'done'
            (Get-WrtpReg 'HKCU:\Control Panel\Mouse' 'MouseSpeed').Text | Should -Be '1'
            (Get-WrtpReg 'HKCU:\Control Panel\Mouse' 'MouseThreshold2').Text | Should -Be '10'
        }
        It 'recognises <Id> of version 2.2, turns it off and leaves nothing behind' -ForEach @(
            @{ Id = 'tweak_network'; Old = @(@('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile', 'NetworkThrottlingIndex', 'DWord', '4294967295', '10'), @('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile', 'SystemResponsiveness', 'DWord', '0', '20')) }
            @{ Id = 'tweak_gamedvr'; Old = @(@('HKCU:\System\GameConfigStore', 'GameDVR_Enabled', 'DWord', '0', '1'), @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR', 'AllowGameDVR', 'DWord', '0', $null)) }
            @{ Id = 'take_ownership'; Old = @(
                @('HKLM:\SOFTWARE\Classes\*\shell\runas', '', 'String', 'Take Ownership', $null), @('HKLM:\SOFTWARE\Classes\*\shell\runas', 'NoWorkingDirectory', 'String', '', $null),
                @('HKLM:\SOFTWARE\Classes\*\shell\runas\command', '', 'String', 'cmd.exe /c takeown /f "%1" && icacls "%1" /grant administrators:F /c /l & pause', $null),
                @('HKLM:\SOFTWARE\Classes\Directory\shell\runas', '', 'String', 'Take Ownership', $null), @('HKLM:\SOFTWARE\Classes\Directory\shell\runas', 'NoWorkingDirectory', 'String', '', $null),
                @('HKLM:\SOFTWARE\Classes\Directory\shell\runas\command', '', 'String', 'cmd.exe /c takeown /f "%1" /r /d y && icacls "%1" /grant administrators:F /t /c /l /q & pause', $null)) }
        ) {
            foreach ($again in $false, $true) {
                foreach ($o in $Old) { Set-WrtpReg $o[0] $o[1] $o[2] $o[3] }
                Test-WrtpTweak $Id | Should -BeTrue
                # Also when the person turned it on once more with this version first
                if ($again) { (Set-WrtpTweak $Id).State | Should -Be 'done' }
                (Undo-WrtpTweak $Id).State | Should -Be 'done'
                Test-WrtpTweak $Id | Should -BeFalse
                foreach ($o in $Old) {
                    if ($null -eq $o[4]) { (Get-WrtpReg $o[0] $o[1]).HasValue | Should -BeFalse } else { (Get-WrtpReg $o[0] $o[1]).Text | Should -Be $o[4] }
                }
                @(Get-WrtpChanges).Count | Should -Be 0
            }
            Test-WrtpKey 'HKLM:\SOFTWARE\Classes\*\shell\runas' | Should -BeFalse
            Test-WrtpKey 'HKLM:\SOFTWARE\Classes\Directory\shell\runas' | Should -BeFalse
        }
        It 'turns off only the shortcut of Sticky Keys, not the feature of a person who needs it' {
            $k = 'HKCU:\Control Panel\Accessibility\'
            Set-WrtpReg ($k + 'StickyKeys') 'Flags' 'String' '511'
            Set-WrtpReg ($k + 'ToggleKeys') 'Flags' 'String' '63'
            Test-WrtpTweak 'tweak_stickykeys' | Should -BeFalse
            (Set-WrtpTweak 'tweak_stickykeys').State | Should -Be 'done'
            (Get-WrtpReg ($k + 'StickyKeys') 'Flags').Text | Should -Be '507'
            (Get-WrtpReg ($k + 'ToggleKeys') 'Flags').Text | Should -Be '59'
            (Get-WrtpReg ($k + 'Keyboard Response') 'Flags').Text | Should -Be '122'
            Test-WrtpTweak 'tweak_stickykeys' | Should -BeTrue
            [void](Undo-WrtpTweak 'tweak_stickykeys')
            (Get-WrtpReg ($k + 'StickyKeys') 'Flags').Text | Should -Be '511'
            (Get-WrtpReg ($k + 'Keyboard Response') 'Flags').HasValue | Should -BeFalse
        }
        It 'gives the shortcut of Sticky Keys back after version 2.2' {
            foreach ($o in @('StickyKeys', '506', '510'), @('Keyboard Response', '122', '126'), @('ToggleKeys', '58', '62')) { Set-WrtpReg ('HKCU:\Control Panel\Accessibility\' + $o[0]) 'Flags' 'String' $o[1] }
            Test-WrtpTweak 'tweak_stickykeys' | Should -BeTrue
            [void](Undo-WrtpTweak 'tweak_stickykeys')
            (Get-WrtpReg 'HKCU:\Control Panel\Accessibility\StickyKeys' 'Flags').Text | Should -Be '510'
            (Get-WrtpReg 'HKCU:\Control Panel\Accessibility\ToggleKeys' 'Flags').Text | Should -Be '62'
        }
        It 'never turns Memory Integrity on by itself' {
            $k = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'
            Set-WrtpReg ($k + '\Scenarios\HypervisorEnforcedCodeIntegrity') 'Enabled' 'DWord' '0'
            Set-WrtpReg $k 'EnableVirtualizationBasedSecurity' 'DWord' '0'
            [void](Undo-WrtpTweak 'tweak_vbs')
            (Get-WrtpReg ($k + '\Scenarios\HypervisorEnforcedCodeIntegrity') 'Enabled').HasValue | Should -BeFalse
        }
        It 'tells the earlier value of a setting that it leaves alone' {
            Set-WrtpReg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' 'String' '250'
            [void](Set-WrtpTweak 'tweak_menu_delay')
            Set-WrtpReg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' 'String' '80'
            (Undo-WrtpChange (Get-WrtpChanges)[0]).Messages | Should -Match 'Before WinRTP it was: 250'
        }
        It 'keeps the undo of a <Type> that is not connected at the moment' -ForEach @(
            @{ Type = 'dns'; Item = @{ Type = 'dns'; Guid = '{A}'; Alias = 'USB Wi-Fi'; Old = @('10.0.0.1'); New = @('1.1.1.1') } }
            @{ Type = 'disk'; Item = @{ Type = 'disk'; Disk = 'U1'; Title = 'Stick' } }
        ) {
            Mock Get-NetAdapter { }
            Mock Get-Disk { }
            Save-WrtpChange ([pscustomobject]@{ Id = 'a'; Tool = 't'; Title = 'x'; Time = ''; Items = @([pscustomobject]$Item) })
            $r = Undo-WrtpChange (Get-WrtpChange 'a')
            $r.Restored | Should -Be 0
            $r.Messages | Should -Match 'not connected'
            @(Get-WrtpChanges).Count | Should -Be 1
        }
        It 'does not give an app back to the wrong account' {
            Mock Add-AppxPackage { }
            { Undo-WrtpChangeItem ([pscustomobject]@{ Type = 'app'; Family = 'f'; Title = 'x'; Sid = 'S-1-5-21-9-9-9-1001' }) } | Should -Throw '*another account*'
            Undo-WrtpChangeItem ([pscustomobject]@{ Type = 'app'; Family = 'f'; Title = 'x'; Sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value }) | Should -Be 'restored'
        }
        It 'writes the earlier value down before it changes anything' {
            Mock Set-WrtpChangeItem { $script:listed = @(Get-WrtpChanges).Count }
            [void](Set-WrtpTweak 'tweak_menu_delay')
            $script:listed | Should -Be 1
        }
        It 'reports a tweak that worked only in part, and lists only what was changed' {
            Mock Set-WrtpChangeItem { if ($item.Name -eq 'MouseThreshold1') { throw 'no access' } }
            $r = Set-WrtpTweak 'tweak_mouse'
            $r.State | Should -Be 'partly'
            @((Get-WrtpChanges)[0].Items).Count | Should -Be 2
        }
        It 'reports a tweak that failed, and lists nothing' {
            Mock Set-WrtpChangeItem { throw 'no access' }
            (Set-WrtpTweak 'tweak_mouse').State | Should -Be 'failed'
            @(Get-WrtpChanges).Count | Should -Be 0
        }
        It 'asks for the newer change of the same setting to be undone first' {
            $w = New-WrtpWant 'HKLM:\SOFTWARE\T' 'v' 'DWord' '1' $null
            Set-WrtpReg 'HKLM:\SOFTWARE\T' 'v' 'DWord' '5'
            foreach ($n in '1', '2') {
                $w.Value = $n
                $i = New-WrtpChangeItem $w
                Save-WrtpChange ([pscustomobject]@{ Id = $n; Tool = 't'; Title = ('change ' + $n); Time = ''; Items = @($i) })
                Set-WrtpChangeItem $i
            }
            (Undo-WrtpChange (Get-WrtpChange '1')).Blocked.Title | Should -Be 'change 2'
            (Get-WrtpReg 'HKLM:\SOFTWARE\T' 'v').Text | Should -Be '2'
            [void](Undo-WrtpChange (Get-WrtpChange '2'))
            [void](Undo-WrtpChange (Get-WrtpChange '1'))
            (Get-WrtpReg 'HKLM:\SOFTWARE\T' 'v').Text | Should -Be '5'
        }
        It 'keeps a change in the list when it could not be undone' {
            Mock Set-WrtpServiceStart { throw 'no access' }
            Set-WrtpReg 'HKLM:\SYSTEM\CurrentControlSet\Services\SysMain' 'Start' 'DWord' '4'
            Save-WrtpChange ([pscustomobject]@{ Id = 'a'; Tool = 'tweak_sysmain'; Title = 'x'; Time = ''; Items = @([pscustomobject]@{ Type = 'service'; Name = 'SysMain'; New = 'disabled'; Old = 'auto'; OldRunning = $false }) })
            (Undo-WrtpChange (Get-WrtpChange 'a')).Failed | Should -Be 1
            @(Get-WrtpChanges).Count | Should -Be 1
        }
        It 'puts a service back the way it was' {
            Set-WrtpReg 'HKLM:\SYSTEM\CurrentControlSet\Services\SysMain' 'Start' 'DWord' '3'
            Mock Set-WrtpServiceStart { $script:start = $start; $v = '4'; if ($start -eq 'demand') { $v = '3' }; Set-WrtpReg 'HKLM:\SYSTEM\CurrentControlSet\Services\SysMain' 'Start' 'DWord' $v }
            Mock Test-WrtpServiceRunning { $false }
            [void](Set-WrtpTweak 'tweak_sysmain')
            $script:start | Should -Be 'disabled'
            [void](Undo-WrtpTweak 'tweak_sysmain')
            $script:start | Should -Be 'demand'
        }
        It 'reads the delayed start of a service' {
            Set-WrtpReg 'HKLM:\SYSTEM\CurrentControlSet\Services\x' 'Start' 'DWord' '2'
            Get-WrtpServiceStart 'x' | Should -Be 'auto'
            Set-WrtpReg 'HKLM:\SYSTEM\CurrentControlSet\Services\x' 'DelayedAutostart' 'DWord' '1'
            Get-WrtpServiceStart 'x' | Should -Be 'delayed-auto'
            Get-WrtpServiceStart 'missing' | Should -Be ''
        }
        It 'never lowers protection with a Safe tweak' {
            $safe = @($WrtpTweaks.Keys | Where-Object { $WrtpTweaks[$_].Safe })
            foreach ($n in 'tweak_vbs', 'disable_updates', 'disable_telemetry', 'tweak_hibernation', 'tweak_sysmain', 'take_ownership') { $safe | Should -Not -Contain $n }
            $paths = @($safe | ForEach-Object { $WrtpTweaks[$_].Items } | Where-Object { $_.Type -eq 'reg' } | ForEach-Object { $_.Path })
            ($paths -match 'DeviceGuard|Defender|WindowsUpdate|\\Lsa').Count | Should -Be 0
        }
    }

    Context 'Hibernation' {
        BeforeEach {
            $script:calls = @()
            Set-WrtpReg 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled' 'DWord' '1'
        }
        It 'turns it off and on again' {
            Mock Test-WrtpHibernation { $script:calls[-1] -ne '/hibernate off' }
            Mock Invoke-WrtpNative { $script:calls += ($arguments -join ' '); [pscustomobject]@{ Code = 0; Output = '' } }
            (Set-WrtpTweak 'tweak_hibernation').State | Should -Be 'done'
            (Undo-WrtpTweak 'tweak_hibernation').State | Should -Be 'done'
            $script:calls | Should -Be '/hibernate off', '/hibernate on'
        }
        It 'does not call a PC that cannot hibernate a failure' {
            Mock Test-WrtpHibernation { $false }
            Mock Invoke-WrtpNative { $script:calls += ($arguments -join ' '); [pscustomobject]@{ Code = 1; Output = 'not supported' } }
            (Set-WrtpTweak 'tweak_hibernation').State | Should -Be 'already'
            $script:calls.Count | Should -Be 0
            $r = Undo-WrtpTweak 'tweak_hibernation'
            $r.State | Should -Be 'already'
            $r.Messages | Should -Be 'Hibernation is not available on this PC, so it stays off.'
        }
        It 'fails when an earlier setting cannot be brought back' {
            Save-WrtpChange ([pscustomobject]@{ Id = 'h'; Tool = 'tweak_hibernation'; Title = ''; Time = ''; Items = @([pscustomobject]@{ Type = 'hibernate'; New = $false; Old = $true }) })
            Mock Test-WrtpHibernation { $false }
            Mock Invoke-WrtpNative { [pscustomobject]@{ Code = 1; Output = '' } }
            (Undo-WrtpTweak 'tweak_hibernation').State | Should -Be 'failed'
            @(Get-WrtpChanges).Count | Should -Be 1
        }
        It 'is off when the setting says so' {
            Set-WrtpReg 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled' 'DWord' '0'
            Test-WrtpHibernation | Should -BeFalse
        }
        It 'is on only when Windows keeps its file for it' {
            Test-WrtpHibernation | Should -Be (@(Get-ChildItem -LiteralPath ($env:SystemDrive + '\') -Force -Filter 'hiberfil.sys').Count -eq 1)
        }
    }

    Context 'Power plans' {
        BeforeEach { $script:calls = @() }
        It 'goes back to the plan that was used before and deletes its own plan' {
            Mock Invoke-WrtpNative {
                $script:calls += ($arguments -join ' ')
                if ($arguments[0] -eq '/getactivescheme') { return [pscustomobject]@{ Code = 0; Output = 'Power Scheme GUID: 11111111-2222-3333-4444-555555555555 (WinRTP)' } }
                return [pscustomobject]@{ Code = 0; Output = 'GUID: 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c (High performance)' }
            }
            $r = Undo-WrtpChangeItem ([pscustomobject]@{ Type = 'power'; New = '11111111-2222-3333-4444-555555555555'; Old = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' })
            $r | Should -Be 'restored'
            $script:calls | Should -Contain '/setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
            $script:calls | Should -Contain '/delete 11111111-2222-3333-4444-555555555555'
        }
        It 'finds the plans of version 2.2 and never deletes a plan of Windows' {
            [void](New-Item -ItemType Directory -Force $script:WrtpOldHome)
            Set-Content (Join-Path $script:WrtpOldHome 'UltimateGUIDs.txt') @('AAAAAAAA-1111-2222-3333-444444444444 ', 'nonsense', '381b4222-f694-41f0-9685-ff5bb260df2e')
            @(Get-WrtpOwnPlans) | Should -Be @('aaaaaaaa-1111-2222-3333-444444444444')
        }
    }

    Context 'Lists on disk' {
        It 'keeps a damaged file for a closer look and starts a new list' {
            $f = Join-Path (Get-WrtpFolder 'Data') 'changes.json'
            Set-Content $f '{ broken'
            @(Get-WrtpChanges).Count | Should -Be 0
            @(Get-WrtpDamagedLists).Count | Should -Be 1
            @(Get-WrtpChanges).Count | Should -Be 0
            @(Get-WrtpDamagedLists).Count | Should -Be 1
        }
        It 'does not take a file that another program holds for an empty list' {
            Mock Start-Sleep { }
            Save-WrtpChange ([pscustomobject]@{ Id = 'a'; Tool = 't'; Title = 'x'; Time = ''; Items = @() })
            $f = Join-Path (Get-WrtpPath 'Data') 'changes.json'
            $before = [IO.File]::ReadAllText($f)
            $s = [IO.File]::Open($f, 'Open', 'ReadWrite', 'None')
            try { { Save-WrtpChange ([pscustomobject]@{ Id = 'b'; Tool = 't'; Title = 'y'; Time = ''; Items = @() }) } | Should -Throw '*cannot be read*' } finally { $s.Close() }
            [IO.File]::ReadAllText($f) | Should -Be $before
            @(Get-WrtpDamagedLists).Count | Should -Be 0
        }
        It 'waits for a file that is free again a moment later' {
            Save-WrtpChange ([pscustomobject]@{ Id = 'a'; Tool = 't'; Title = 'x'; Time = ''; Items = @() })
            $script:s = [IO.File]::Open((Join-Path (Get-WrtpPath 'Data') 'changes.json'), 'Open', 'ReadWrite', 'None')
            Mock Start-Sleep { $script:s.Close() }
            @(Get-WrtpChanges).Count | Should -Be 1
        }
        It 'remembers the last 100 tools' {
            Write-WrtpList 'history.json' @(1..100 | ForEach-Object { [pscustomobject]@{ Tool = [string]$_ } })
            Add-WrtpHistory 'clean' 'Clean' 'تنظيف' 'done' 3
            $h = @(Get-WrtpHistory)
            $h.Count | Should -Be 100
            $h[0].Tool | Should -Be '2'
            $h[99].Ar | Should -BeExactly 'تنظيف'
        }
        It 'keeps a list with one entry a list' {
            Save-WrtpChange ([pscustomobject]@{ Id = 'a'; Tool = 't'; Title = 'x'; Time = ''; Items = @([pscustomobject]@{ Type = 'dns'; Guid = '{A}'; Alias = 'Wi-Fi'; Old = @('1.1.1.1'); New = @() }) })
            $e = Get-WrtpChange 'a'
            @($e.Items).Count | Should -Be 1
            @(@($e.Items)[0].Old).Count | Should -Be 1
        }
        It 'reads the exit codes of the tools' {
            Get-WrtpResult 0 | Should -Be 'done'
            Get-WrtpResult 2 | Should -Be 'cancelled'
            Get-WrtpResult 3 | Should -Be 'restart'
            Get-WrtpResult (-1073741510) | Should -Be 'closed'
            Get-WrtpResult $null | Should -Be 'closed'
        }
    }

    Context 'Removing files' {
        BeforeEach {
            $script:dir = Join-Path ([string]$TestDrive) ('clean-' + [guid]::NewGuid().ToString('N'))
            [void](New-Item -ItemType Directory $script:dir)
            function New-OldFile([string]$rel, [double]$days = 5) {
                $p = Join-Path $script:dir $rel
                [void][IO.Directory]::CreateDirectory((Split-Path $p))
                [IO.File]::WriteAllText($p, 'data')
                [IO.File]::SetCreationTime($p, (Get-Date).AddDays(-$days)); [IO.File]::SetLastWriteTime($p, (Get-Date).AddDays(-$days))
                return $p
            }
        }
        It 'never cleans <Name>' -ForEach @(
            @{ Name = 'an empty path'; Path = '' }, @{ Name = 'a drive'; Path = 'C:\' }, @{ Name = 'a relative path'; Path = 'Temp' }, @{ Name = 'a network path'; Path = '\\server\share\x' },
            @{ Name = 'Windows'; Path = [Environment]::GetFolderPath('Windows') }, @{ Name = 'the folder of all users'; Path = (Split-Path ([Environment]::GetFolderPath('UserProfile'))) },
            @{ Name = 'your own folder'; Path = [Environment]::GetFolderPath('UserProfile') }, @{ Name = 'Documents'; Path = [Environment]::GetFolderPath('MyDocuments') },
            @{ Name = 'AppData\Local'; Path = [Environment]::GetFolderPath('LocalApplicationData') }, @{ Name = 'a path that climbs up'; Path = ([Environment]::GetFolderPath('Windows') + '\Temp\..') }
        ) { Test-WrtpCleanFolder $Path | Should -BeFalse }
        It 'does not follow a junction out of the folder' {
            $outside = Join-Path ([string]$TestDrive) ('outside-' + [guid]::NewGuid().ToString('N'))
            [void](New-Item -ItemType Directory $outside)
            [IO.File]::WriteAllText((Join-Path $outside 'photo.jpg'), 'mine')
            [void](New-Item -ItemType Junction -Path (Join-Path $script:dir 'link') -Target $outside)
            [void](New-OldFile 'a.tmp')
            $r = Remove-WrtpOldFiles (Get-WrtpOldFiles $script:dir)
            $r.Files | Should -Be 1
            Test-Path (Join-Path $outside 'photo.jpg') | Should -BeTrue
            Test-WrtpCleanFolder (Join-Path $script:dir 'link') | Should -BeFalse
            [IO.Directory]::Delete((Join-Path $script:dir 'link'))
        }
        It 'does not delete in another folder when a link took the place of a folder after the question' {
            $outside = Join-Path ([string]$TestDrive) ('outside-' + [guid]::NewGuid().ToString('N'))
            [void](New-Item -ItemType Directory $outside)
            [IO.File]::WriteAllText((Join-Path $outside 'a.tmp'), 'mine')
            $p = New-OldFile 'sub\a.tmp'
            $found = Get-WrtpOldFiles $script:dir
            [IO.Directory]::Delete((Split-Path $p), $true)
            [void](New-Item -ItemType Junction -Path (Split-Path $p) -Target $outside)
            $r = Remove-WrtpOldFiles $found
            $r.Files | Should -Be 0
            $r.Skipped | Should -Be 1
            Test-Path (Join-Path $outside 'a.tmp') | Should -BeTrue
            [IO.Directory]::Delete((Split-Path $p))
        }
        It 'leaves files that are newer than the limit, and the folders they are in' {
            $old = New-OldFile 'a\old.tmp' 5
            $new = New-OldFile 'a\new.tmp' 0
            $r = Remove-WrtpOldFiles (Get-WrtpOldFiles $script:dir 1)
            $r.Files | Should -Be 1
            Test-Path $old | Should -BeFalse
            Test-Path $new | Should -BeTrue
        }
        It 'removes empty folders but not the folder itself' {
            [void](New-OldFile 'a\b\c\x.tmp')
            [void](Remove-WrtpOldFiles (Get-WrtpOldFiles $script:dir))
            Test-Path (Join-Path $script:dir 'a') | Should -BeFalse
            Test-Path $script:dir | Should -BeTrue
        }
        It 'counts a file that is in use as skipped' {
            $p = New-OldFile 'busy.tmp'
            $s = [IO.File]::Open($p, 'Open', 'Read', 'None')
            try { $r = Remove-WrtpOldFiles (Get-WrtpOldFiles $script:dir) } finally { $s.Close() }
            $r.Skipped | Should -Be 1
            $r.Files | Should -Be 0
            Test-Path $p | Should -BeTrue
        }
        It 'removes read-only files' {
            $p = New-OldFile 'ro.tmp'
            [IO.File]::SetAttributes($p, 'ReadOnly')
            (Remove-WrtpOldFiles (Get-WrtpOldFiles $script:dir)).Files | Should -Be 1
        }
        It 'only takes the files that match' {
            [void](New-OldFile 'x.dmp'); $keep = New-OldFile 'x.txt'
            (Remove-WrtpOldFiles (Get-WrtpOldFiles $script:dir 0 '*.dmp')).Files | Should -Be 1
            Test-Path $keep | Should -BeTrue
        }
        It 'never lists Windows.old, Prefetch, the Recycle Bin or the repair logs' {
            foreach ($set in 'junk', 'dumps', 'gpu', 'games') {
                $p = @(Get-WrtpCleanPlaces $set)
                $p.Count | Should -BeGreaterThan 0
                (($p | ForEach-Object { $_.Path }) -match 'Windows\.old|Prefetch|RECYCLE|Logs\\CBS|Downloads|Documents').Count | Should -Be 0
            }
        }
        It 'does not touch attachments that were opened in Outlook' {
            (@(Get-WrtpCleanPlaces 'junk' | ForEach-Object { $_.Path }) -match 'INetCache$|Content\.').Count | Should -Be 0
        }
        It 'keeps temporary files of the last day' {
            @(Get-WrtpCleanPlaces 'junk' | Where-Object { $_.Path -like '*\Temp' -and $_.MinDays -lt 1 }).Count | Should -Be 0
        }
    }
}

Describe 'Starting Windows programs' {
    It 'returns the exit code and the text' {
        $r = Invoke-WrtpNative 'cmd.exe' @('/c', 'echo hello & exit 3')
        $r.Code | Should -Be 3
        $r.Output | Should -Be 'hello'
    }
    It 'reads the exit code when the program writes to the console itself' { (Invoke-WrtpNative 'cmd.exe' @('/c', 'exit 5') -Show).Code | Should -Be 5 }
    It 'does not search for a program in other folders' { (Invoke-WrtpNative 'git.exe').Code | Should -Be -1 }
}

Describe 'What runs with administrator rights' {
    BeforeEach { $script:WrtpWingetPath = '' }
    AfterAll { $script:WrtpWingetPath = '' }
    It 'loads only modules that belong to Windows' { $env:PSModulePath | Should -Be ($PSHOME + '\Modules') }
    It 'does not start a winget from a folder of the person' {
        Mock Get-AppxPackage { [pscustomobject]@{ Version = '1.0.0.0'; InstallLocation = [string]$TestDrive } }
        [IO.File]::WriteAllText((Join-Path ([string]$TestDrive) 'winget.exe'), 'x')
        Get-WrtpWinget | Should -Be ''
    }
    It 'takes the winget of the newest App Installer in Program Files' {
        $real = @(Get-AppxPackage -Name 'Microsoft.DesktopAppInstaller' | Sort-Object { [version]$_.Version } -Descending)
        if ($real.Count -eq 0) { Set-ItResult -Skipped -Because 'App Installer is not on this PC'; return }
        Get-WrtpWinget | Should -Be (Join-Path $real[0].InstallLocation 'winget.exe')
    }
    It 'opens a page through Explorer' {
        Mock Start-Process { $script:opened = @($FilePath, [string]$ArgumentList) }
        Open-WrtpLink 'ms-settings:windowsupdate'
        $script:opened[0] | Should -Be (Join-Path ([Environment]::GetFolderPath('Windows')) 'explorer.exe')
        $script:opened[1] | Should -Be '"ms-settings:windowsupdate"'
    }
}

Describe 'The Desktop of the person at the screen' {
    BeforeEach { Use-Scratch; Mock Test-WrtpOwnSession { $false }; Mock Get-WrtpUserFolder { [string]$TestDrive } }
    AfterEach { Remove-Scratch }
    It 'finds a Desktop that was moved to OneDrive' {
        $d = Join-Path ([string]$TestDrive) 'OneDrive\Desktop'
        [void](New-Item -ItemType Directory -Force $d)
        Set-WrtpReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' 'Desktop' 'ExpandString' '%USERPROFILE%\OneDrive\Desktop'
        Get-WrtpDesktop | Should -Be $d
    }
    It 'uses the normal place when nothing is set' {
        $d = Join-Path ([string]$TestDrive) 'Desktop'
        [void](New-Item -ItemType Directory -Force $d)
        Get-WrtpDesktop | Should -Be $d
    }
}
