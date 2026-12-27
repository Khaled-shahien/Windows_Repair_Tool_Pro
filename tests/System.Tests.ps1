BeforeDiscovery {
    . (Join-Path $PSScriptRoot 'Guard.ps1')
    # These start at once: they only look, only add something, or can be repeated without harm
    $atOnce = 'create_restore_point', 'quick_optimize', 'dism', 'sfc', 'internet', 'quickscan', 'fullscan', 'fix_audio', 'fix_bluetooth',
        'enable_updates', 'cancelshutdown', 'restore_balanced', 'enable_telemetry', 'own_remove', 'ultimate_perf', 'wifi_pwd', 'get_winget'
    $safe = @($WrtpTweaks.Keys | Where-Object { $WrtpTweaks[$_].Safe })
    $asking = @($WrtpActions.Keys | Where-Object { $atOnce -notcontains $_ -and $safe -notcontains $_ } | Sort-Object)
}
BeforeAll {
    . (Join-Path $PSScriptRoot 'Guard.ps1')
    # What the person types, one answer for each question. A question without an answer stops the test.
    function Set-Answer { $script:Answers = New-Object System.Collections.Queue; foreach ($a in $args) { $script:Answers.Enqueue($a) } }
    function New-Drive([string]$letter, [bool]$system, [string]$fs = 'NTFS') {
        [pscustomobject]@{ Letter = $letter; Name = 'Disk'; System = $system; FileSystem = $fs; Size = 100GB; Free = 60GB; Removable = (-not $system) }
    }
    function New-Account([string]$name, [int]$rid, [hashtable]$more = @{}) {
        $a = @{ Name = $name; FullName = ''; Sid = ('S-1-5-21-1-2-3-' + $rid); Enabled = $true; Admin = $false; Me = $false; BuiltIn = $false; Online = $false; Hidden = $false }
        foreach ($k in $more.Keys) { $a[$k] = $more[$k] }
        [pscustomobject]$a
    }
    function New-Result([int]$code = 0, [string]$output = '') { [pscustomobject]@{ Code = $code; Output = $output } }
}

Describe 'WinRTP-System' {
    BeforeAll {
        # Everything that would have changed this PC is written down here, even when the tool catches the error
        $script:Real = New-Object System.Collections.ArrayList
        $log = $script:Real
        foreach ($c in Get-GuardedCommand) { Mock $c { [void]$log.Add($c); throw ('A test called a real command: ' + $c) }.GetNewClosure() }
        Mock Invoke-WrtpNative { [void]$script:Real.Add($file); throw ('A test started a real program: ' + $file) }
        foreach ($c in $GuardedFileCommand) { Mock $c (Get-FileGuard $c) }
        Mock Invoke-WrtpChkdskRepair { [void]$script:Real.Add('chkdsk'); throw 'A test started chkdsk' }
        Mock Protect-WrtpFolder { }
        Mock Write-Host { $script:Said += [string]$Object }
        Mock Read-Host { if ($script:Answers.Count -eq 0) { throw ('No answer for: ' + $Prompt) }; return $script:Answers.Dequeue() }
        Mock Start-Sleep { }
        Mock Get-WrtpDrives { @((New-Drive 'C' $true), (New-Drive 'D' $false), (New-Drive 'E' $false 'FAT32')) }
        Mock Get-WrtpSystemLetter { 'C' }
        # A PC that can hibernate, whether or not the one that runs the tests can
        Mock Test-WrtpHibernation { (Get-WrtpReg 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled').Text -ne '0' }
    }
    BeforeEach { Use-Scratch; $script:Said = @(); $script:Real.Clear(); Set-Answer }
    AfterEach { Remove-Scratch }

    Context 'Asking first' -Tag 'Asking' {
        It 'takes only Y or yes as yes' {
            foreach ($a in 'y', 'Y', 'yes', 'YES') { Set-Answer $a; Confirm-Wrtp 'x' | Should -BeTrue }
            foreach ($a in '', 'n', 'yess', '1', 'ok') { Set-Answer $a; Confirm-Wrtp 'x' | Should -BeFalse }
        }
        It 'uses the answer of the window once' {
            $script:WrtpAsked = $true
            Confirm-Wrtp 'first' | Should -BeTrue
            Set-Answer ''
            Confirm-Wrtp 'second' | Should -BeFalse
        }
        It 'asks questions that only the tool can ask, even after the window has asked' {
            $script:WrtpAsked = $true
            Set-Answer ''
            Confirm-Wrtp 'which files' -Always | Should -BeFalse
        }
        It '<_> changes nothing when every question is answered with Enter' -ForEach $asking {
            Mock Read-Host { if ($AsSecureString) { throw 'no password expected' }; return '' }
            Mock Get-WrtpAccounts { @((New-Account 'Me' 1001 @{ Admin = $true; Me = $true }), (New-Account 'Sara' 1002 @{ Hidden = $true }), (New-Account 'Ali' 1003), (New-Account 'Administrator' 500 @{ BuiltIn = $true; Admin = $true; Enabled = $false })) }
            Mock Get-WrtpOldFiles { [pscustomobject]@{ Path = $path; Bytes = [long]5; Files = @('x'); Folders = @() } }
            Mock Get-WrtpConnections { [pscustomobject]@{ Index = 3; Alias = 'Wi-Fi'; Manual = @(); HasV6 = $false } }
            Mock Get-WrtpBlockRules { [pscustomobject]@{ Program = 'C:\a.exe'; Rules = @('r') } }
            Mock Select-WrtpProgram { '' }
            Mock Test-WrtpDefenderOn { $true }
            Mock Test-Path { $true }
            Mock Get-WindowsDriver { [pscustomobject]@{ Driver = 'oem1.inf'; ClassName = 'Net'; ProviderName = 'x'; Version = '1' } }
            Mock Get-AppxPackage { [pscustomobject]@{ Name = 'Microsoft.SkypeApp'; PackageFullName = 'f'; PackageFamilyName = 'fam' } }
            Mock Get-ChildItem { }
            Mock Get-WrtpHostsPath { Join-Path $PSScriptRoot 'System.Tests.ps1' }
            Mock Test-WrtpSafeBoot { $false }
            Mock Test-WrtpWinget { $true }
            Mock Get-WrtpCrash { }
            Mock Get-CimInstance { [pscustomobject]@{ OA3xOriginalProductKey = 'SAMPL-E0000' } }
            Mock Get-WrtpPowerPlan { '' }
            Set-WrtpReg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' 'String' '0'
            Set-WrtpReg $WrtpSessionKey 'BootExecute' 'MultiString' "autocheck autochk /r \??\D:`nautocheck autochk *"
            Start-WrtpToolForTest $_ | Should -BeIn 2, 5
            $script:Real.Count | Should -Be 0
            @(Get-WrtpChanges).Count | Should -Be 0
        }
        It 'needs administrator rights' {
            Mock Test-WrtpAdmin { $false }
            Start-WrtpTool 'shutdown' | Should -Be 1
            $script:Real.Count | Should -Be 0
        }
        It 'reports an unknown tool and an unexpected error as failed' {
            Mock Test-WrtpAdmin { $true }
            Start-WrtpTool 'nothing' | Should -Be 1
            Mock Invoke-WrtpCancelShutdown { throw 'broken' }
            Start-WrtpTool 'cancelshutdown' | Should -Be 1
            Get-Said | Should -Match 'broken'
        }
    }

    Context 'Restore point' {
        BeforeEach {
            $script:points = 7
            Mock Get-WrtpLastRestorePoint { $script:points }
            Mock Enable-ComputerRestore { }
        }
        It 'lifts the 24 hour limit for this one call and puts it back' {
            Mock Checkpoint-Computer { $script:during = (Get-WrtpReg $WrtpRestoreKey 'SystemRestorePointCreationFrequency').Text; $script:points = 8 }
            New-WrtpRestorePoint | Should -Be ''
            $script:during | Should -Be '0'
            (Get-WrtpReg $WrtpRestoreKey 'SystemRestorePointCreationFrequency').HasValue | Should -BeFalse
        }
        It 'puts an own limit back when the restore point fails' {
            Set-WrtpReg $WrtpRestoreKey 'SystemRestorePointCreationFrequency' 'DWord' '720'
            Mock Checkpoint-Computer { throw 'no space' }
            Invoke-WrtpCreateRestorePoint | Should -Be 1
            (Get-WrtpReg $WrtpRestoreKey 'SystemRestorePointCreationFrequency').Text | Should -Be '720'
            Get-Said | Should -Match 'no space'
        }
        It 'does not say OK when Windows made no restore point' {
            Mock Checkpoint-Computer { }
            Invoke-WrtpCreateRestorePoint | Should -Be 1
            Get-Said | Should -Not -Match '\[OK\]'
        }
    }

    Context 'DISM and SFC' {
        It 'does not call an image healthy only because the scan ended without an error' {
            Mock Get-WrtpImageHealth { 'Repairable' }
            Mock Invoke-WrtpDism { $script:calls += $arguments[0]; 0 }
            $script:calls = @()
            Invoke-WrtpDismTool | Should -Be 1
            $script:calls | Should -Be '/ScanHealth', '/RestoreHealth'
        }
        It 'checks again after a repair' {
            $script:health = 'Repairable'
            Mock Get-WrtpImageHealth { $script:health }
            Mock Invoke-WrtpDism { if ($arguments[0] -eq '/RestoreHealth') { $script:health = 'Healthy' }; 0 }
            Invoke-WrtpDismTool | Should -Be 0
            Get-Said | Should -Match 'repaired'
        }
        It 'fails when the scan could not run' {
            Mock Invoke-WrtpDism { 87 }
            Invoke-WrtpDismTool | Should -Be 1
        }
        It 'reads <Want> from the log of SFC' -ForEach @(
            @{ Want = 'healthy'; Lines = @('x [SR] Verifying 100 components', 'x [SR] Verify complete', 'x [SR] Repairing 0 components') }
            @{ Want = 'repaired'; Lines = @('x [SR] Verifying 100 components', 'x [SR] Repairing 2 components', 'x [SR] Repair complete') }
            @{ Want = 'damaged'; Lines = @('x [SR] Verifying 100 components', 'x [SR] Cannot repair member file [l:9]"a.dll"', 'x [SR] Repairing 1 components') }
            @{ Want = 'unknown'; Lines = @('x other text') }
            @{ Want = 'unknown'; Lines = @() }
        ) { Get-WrtpSfcResult $Lines | Should -Be $Want }
        It 'goes through all steps and reports the worst one' {
            Mock Repair-WrtpImage { 'damaged' }
            Mock Repair-WrtpFiles { 'healthy' }
            Mock Invoke-WrtpCleanSet { 2 }
            Invoke-WrtpQuickOptimize | Should -Be 4
        }
    }

    Context 'Cleaning' {
        BeforeEach {
            $script:place = Join-Path ([string]$TestDrive) ('junk-' + [guid]::NewGuid().ToString('N'))
            [void](New-Item -ItemType Directory $script:place)
            [IO.File]::WriteAllText((Join-Path $script:place 'a.tmp'), 'data')
            Mock Get-WrtpCleanPlaces { [pscustomobject]@{ Title = 'Temporary files'; Path = $script:place; MinDays = 0; Filter = '*' } }
        }
        It 'shows the size and removes nothing without a yes, even when the window has asked' {
            $script:WrtpAsked = $true
            Set-Answer ''
            Invoke-WrtpClean | Should -Be 2
            Test-Path (Join-Path $script:place 'a.tmp') | Should -BeTrue
            Get-Said | Should -Match 'Total: 4 bytes'
        }
        It 'removes the files after a yes' {
            Set-Answer 'y'
            Invoke-WrtpClean | Should -Be 0
            Test-Path (Join-Path $script:place 'a.tmp') | Should -BeFalse
        }
        It 'removes Windows.old only after the word DELETE' {
            Mock Test-Path { $true }
            Mock Get-ChildItem { }
            Set-Answer 'delete'
            Invoke-WrtpRemoveWindowsOld | Should -Be 2
            $script:Real.Count | Should -Be 0
        }
        It 'keeps a copy of two logs and never clears the Security log' {
            $script:cmd = @()
            Mock Invoke-WrtpNative { $script:cmd += ($arguments -join ' '); if ($arguments[0] -eq 'el') { return (New-Result 0 "System`nSecurity`nApplication`nOther") }; New-Result }
            Set-Answer 'y'
            Invoke-WrtpClearEvents | Should -Be 0
            ($script:cmd -match 'Security').Count | Should -Be 0
            ($script:cmd -match '^cl (System|Application) /bu:').Count | Should -Be 2
        }
    }

    Context 'RAMMap' {
        It 'deletes a download that Microsoft did not sign' {
            Mock Invoke-WebRequest { [IO.File]::WriteAllText($OutFile, 'bad') }
            Mock Get-AuthenticodeSignature { [pscustomobject]@{ Status = 'NotSigned'; SignerCertificate = $null } }
            Get-WrtpRamMap | Should -Be ''
            @(Get-ChildItem (Get-WrtpPath 'Tools')).Count | Should -Be 0
        }
        It 'does not trust a valid signature of another company' {
            $f = Join-Path ([string]$TestDrive) 'x.exe'; [IO.File]::WriteAllText($f, 'x')
            Mock Get-AuthenticodeSignature { [pscustomobject]@{ Status = 'Valid'; SignerCertificate = [pscustomobject]@{ Subject = 'CN=Microsoft Corporation, O=Someone Else, C=US' } } }
            Test-WrtpMicrosoftFile $f | Should -BeFalse
            Mock Get-AuthenticodeSignature { [pscustomobject]@{ Status = 'Valid'; SignerCertificate = [pscustomobject]@{ Subject = 'CN=Microsoft Corporation, OU=MOPR, O=Microsoft Corporation, L=Redmond' } } }
            Test-WrtpMicrosoftFile $f | Should -BeTrue
        }
        It 'moves the hourly task of version 2.2 out of the folder that every user can change' {
            [void](New-Item -ItemType Directory $script:WrtpOldHome)
            Set-Content (Join-Path $script:WrtpOldHome 'rammap64.exe') 'x'
            Set-Content (Join-Path $script:WrtpOldHome 'AutoRAMClean.bat') 'x'
            Mock Get-ScheduledTask { [pscustomobject]@{ Actions = @([pscustomobject]@{ Execute = (Join-Path $script:WrtpOldHome 'AutoRAMClean.bat') }) } }
            Mock Test-WrtpMicrosoftFile { $true }
            Mock Set-WrtpRamTask { $script:task = $exe }
            Repair-WrtpOldRamTask | Should -Be 'moved'
            $script:task | Should -Be (Join-Path (Get-WrtpPath 'Tools') 'RAMMap64.exe')
            Test-Path (Join-Path $script:WrtpOldHome 'AutoRAMClean.bat') | Should -BeFalse
        }
        It 'removes that task when its program is not from Microsoft' {
            [void](New-Item -ItemType Directory $script:WrtpOldHome)
            Set-Content (Join-Path $script:WrtpOldHome 'rammap64.exe') 'changed'
            Mock Get-ScheduledTask { [pscustomobject]@{ Actions = @([pscustomobject]@{ Execute = ('"' + (Join-Path $script:WrtpOldHome 'AutoRAMClean.bat') + '"') }) } }
            Mock Test-WrtpMicrosoftFile { $false }
            Mock Unregister-ScheduledTask { $script:gone = $TaskName }
            Repair-WrtpOldRamTask | Should -Be 'removed'
            $script:gone | Should -Be 'WinRTP_AutoRAM'
            Test-Path (Join-Path (Get-WrtpPath 'Tools') 'RAMMap64.exe') | Should -BeFalse
        }
        It 'leaves a task that is already in the right place' {
            Mock Get-ScheduledTask { [pscustomobject]@{ Actions = @([pscustomobject]@{ Execute = 'C:\Program Files\WinRTP\Tools\RAMMap64.exe' }) } }
            Repair-WrtpOldRamTask | Should -Be ''
        }
    }

    Context 'Network' {
        Context 'DNS' {
            BeforeEach {
                # Two connections. What Windows keeps in the registry is written to the scratch key.
                function Get-DnsKey([string]$family, [string]$guid) { 'HKLM:\SYSTEM\CurrentControlSet\Services\' + $family + '\Parameters\Interfaces\' + $guid }
                $script:adapters = @([pscustomobject]@{ ifIndex = 3; InterfaceGuid = '{A}' }, [pscustomobject]@{ ifIndex = 4; InterfaceGuid = '{B}' })
                Mock Get-NetAdapter { $script:adapters }
                Mock Get-WrtpConnections {
                    @([pscustomobject]@{ Index = 3; Guid = '{A}'; Alias = 'Wi-Fi'; Manual = @(Get-WrtpManualDns '{A}'); HasV6 = $true }, [pscustomobject]@{ Index = 4; Guid = '{B}'; Alias = 'LAN'; Manual = @(Get-WrtpManualDns '{B}'); HasV6 = $false })
                }
                Mock Set-DnsClientServerAddress {
                    $g = @($script:adapters | Where-Object { $_.ifIndex -eq [int]($InterfaceIndex | Select-Object -First 1) })[0].InterfaceGuid
                    if ($ResetServerAddresses) { foreach ($p in 'Tcpip', 'Tcpip6') { Remove-WrtpReg (Get-DnsKey $p $g) 'NameServer' }; return }
                    $v4 = @($ServerAddresses | Where-Object { $_ -notmatch ':' }); $v6 = @($ServerAddresses | Where-Object { $_ -match ':' })
                    if ($v4.Count -gt 0) { Set-WrtpReg (Get-DnsKey 'Tcpip' $g) 'NameServer' 'String' ($v4 -join ',') }
                    if ($v6.Count -gt 0) { Set-WrtpReg (Get-DnsKey 'Tcpip6' $g) 'NameServer' 'String' ($v6 -join ',') }
                }
                Mock Invoke-WrtpNative { New-Result }
                Set-WrtpReg (Get-DnsKey 'Tcpip' '{A}') 'NameServer' 'String' '192.168.1.5'
                Set-Answer '3'
                $script:code = Invoke-WrtpDns
            }
            It 'changes the servers and can put the earlier ones back, also where only IPv4 was set by hand' {
                $script:code | Should -Be 0
                Get-WrtpManualDns '{A}' | Should -Be '9.9.9.9', '149.112.112.112', '2620:fe::fe', '2620:fe::9'
                Get-WrtpManualDns '{B}' | Should -Be '9.9.9.9', '149.112.112.112'
                (Undo-WrtpChange (Get-WrtpChanges)[0]).Restored | Should -Be 2
                Get-WrtpManualDns '{A}' | Should -Be '192.168.1.5'
                @(Get-WrtpManualDns '{B}').Count | Should -Be 0
                @(Get-WrtpChanges).Count | Should -Be 0
            }
            It 'finds the connection again when Windows gave it another number' {
                $script:adapters[0].ifIndex = 4; $script:adapters[1].ifIndex = 3
                [void](Undo-WrtpChange (Get-WrtpChanges)[0])
                Get-WrtpManualDns '{A}' | Should -Be '192.168.1.5'
                @(Get-WrtpManualDns '{B}').Count | Should -Be 0
            }
            It 'does not write over servers that were typed in later' {
                Set-WrtpReg (Get-DnsKey 'Tcpip' '{A}') 'NameServer' 'String' '10.9.9.9'
                $r = Undo-WrtpChange (Get-WrtpChanges)[0]
                $r.Kept | Should -Be 1
                $r.Messages | Should -Match 'Before WinRTP it was: 192\.168\.1\.5'
                Get-WrtpManualDns '{A}' | Should -Contain '10.9.9.9'
            }
            It 'keeps the earlier servers of an adapter that is unplugged' {
                $script:adapters = @($script:adapters[1])
                [void](Undo-WrtpChange (Get-WrtpChanges)[0])
                @(Get-WrtpChanges).Count | Should -Be 1
                @((Get-WrtpChanges)[0].Items)[0].Old | Should -Be '192.168.1.5'
            }
        }
        It 'keeps no undo entry when the DNS could not be changed' {
            Mock Get-WrtpConnections { [pscustomobject]@{ Index = 3; Guid = '{A}'; Alias = 'Wi-Fi'; Manual = @(); HasV6 = $false } }
            Mock Set-DnsClientServerAddress { throw 'refused' }
            Set-Answer '1'
            Invoke-WrtpDns | Should -Be 1
            @(Get-WrtpChanges).Count | Should -Be 0
        }
        It 'saves the DNS servers before the deep reset, because the text of netsh does not have them' {
            Mock Get-WrtpConnections { [pscustomobject]@{ Index = 3; Guid = '{A}'; Alias = 'Wi-Fi'; Manual = @('10.0.0.1'); HasV6 = $false } }
            Mock Invoke-WrtpNative { New-Result 0 'text' }
            Set-Answer 'y'
            Invoke-WrtpInternet | Should -Be 3
            $i = @((Get-WrtpChanges)[0].Items)
            $i[0].Old | Should -Be '10.0.0.1'
            $i[1].Type | Should -Be 'network'
        }
        It 'does not reset the network when the settings could not be saved' {
            $script:cmd = @()
            Mock Invoke-WrtpNative { $script:cmd += ($arguments -join ' '); if ($arguments -contains 'dump') { return (New-Result 1) }; New-Result }
            Set-Answer 'y'
            Invoke-WrtpInternet | Should -Be 1
            ($script:cmd -match 'reset').Count | Should -Be 0
        }
        It 'stops after the first step when the deep reset is refused' {
            $script:cmd = @()
            Mock Invoke-WrtpNative { $script:cmd += ($arguments -join ' '); New-Result }
            Set-Answer ''
            Invoke-WrtpInternet | Should -Be 0
            $script:cmd | Should -Be '/flushdns', '/renew'
        }
        It 'shows Wi-Fi keys and leaves no file behind' {
            Mock Invoke-WrtpNative {
                $to = ($arguments | Where-Object { $_ -like 'folder=*' }).Substring(7)
                [IO.File]::WriteAllText((Join-Path $to 'w.xml'), '<WLANProfile xmlns="http://www.microsoft.com/networking/WLAN/profile/v1"><name>بيت &amp; شغل</name><MSM><security><sharedKey><keyMaterial>sample-key</keyMaterial></sharedKey></security></MSM></WLANProfile>')
                New-Result
            }
            Invoke-WrtpWifi | Should -Be 5
            Get-Said | Should -Match 'بيت & شغل\s+sample-key'
            @(Get-ChildItem (Get-WrtpPath 'Private')).Count | Should -Be 0
        }
        It 'removes the first firewall rule when the second one fails' {
            Mock Select-WrtpProgram { 'C:\Apps\game [1].exe' }
            Mock Get-WrtpBlockRules { }
            Mock New-NetFirewallRule { if ($Direction -eq 'Inbound') { throw 'refused' }; $script:first = $Name }
            Mock Remove-NetFirewallRule { $script:removed = @($Name) }
            Invoke-WrtpBlockApp | Should -Be 1
            $script:removed | Should -Be @($script:first)
        }
        It 'lists two programs with the same file name separately' {
            Mock Get-NetFirewallRule { 1..4 | ForEach-Object { [pscustomobject]@{ Name = ('r' + $_); DisplayName = 'WinRTP_Block_app.exe' } } }
            Mock Get-NetFirewallApplicationFilter -RemoveParameterType AssociatedNetFirewallRule { $f = 'C:\a\app.exe'; if ($AssociatedNetFirewallRule.Name -in 'r3', 'r4') { $f = 'C:\b\app.exe' }; [pscustomobject]@{ Program = $f } }
            $r = @(Get-WrtpBlockRules)
            $r.Count | Should -Be 2
            $r[1].Rules | Should -Be 'r3', 'r4'
        }
    }

    Context 'Drives' {
        BeforeEach { Mock Test-WrtpEnglishWindows { $true } }
        It 'lets the person answer on FAT32, where a wrong answer throws lost data away' {
            Mock Invoke-WrtpChkdskRepair { $script:n = @($answers).Count; 1 }
            Set-Answer 'E' '2' 'y'
            Invoke-WrtpChkdsk | Should -Be 0
            $script:n | Should -Be 0
            Get-Said | Should -Match 'they can hold your data'
        }
        It 'lets the person answer where Windows does not speak English' {
            Mock Test-WrtpEnglishWindows { $false }
            Mock Invoke-WrtpChkdskRepair { $script:n = @($answers).Count; 1 }
            Set-Answer 'D' '2' 'y'
            Invoke-WrtpChkdsk | Should -Be 0
            $script:n | Should -Be 0
        }
        It 'plans the check of the Windows drive and says that a restart is needed' {
            $script:boot = "autocheck autochk *"
            Mock Invoke-WrtpChkdskRepair { $script:said2 = ($answers -join ''); Set-WrtpReg $WrtpSessionKey 'BootExecute' 'MultiString' "autocheck autochk /r \??\C:`nautocheck autochk *"; 3 }
            Set-Answer 'c:' '3' 'y'
            Invoke-WrtpChkdsk | Should -Be 3
            $script:said2 | Should -Be 'Y'
        }
        It 'does not say OK when Windows did not plan the check' {
            Mock Invoke-WrtpChkdskRepair { 3 }
            Set-Answer 'C' '2' 'y'
            Invoke-WrtpChkdsk | Should -Be 1
            Get-Said | Should -Not -Match '\[OK\]'
        }
        It 'never forces a drive in use off' {
            Mock Invoke-WrtpChkdskRepair { $script:said2 = ($answers -join ''); 1 }
            Set-Answer 'D' '2' 'y'
            Invoke-WrtpChkdsk | Should -Be 0
            $script:said2 | Should -Be 'NY'
        }
        It 'only looks when asked to only look' {
            $script:cmd = @()
            Mock Invoke-WrtpNative { $script:cmd += ($arguments -join ' '); New-Result }
            Set-Answer 'E' '1'
            Invoke-WrtpChkdsk | Should -Be 5
            $script:cmd | Should -Be 'E:'
        }
        It 'cancels a planned check but leaves the automatic check on' {
            Set-WrtpReg $WrtpSessionKey 'BootExecute' 'MultiString' "autocheck autochk /r \??\D:`nautocheck autochk /k:C *`nother program"
            Set-Answer 'y'
            Invoke-WrtpCancelCheck | Should -Be 0
            (Get-WrtpReg $WrtpSessionKey 'BootExecute').Text | Should -Be "autocheck autochk *`nother program"
            (Get-WrtpReg $WrtpSessionKey 'BootExecute').Kind | Should -Be 'MultiString'
        }
        It 'does not offer the Windows drive for <_>' -ForEach 'usb_rescue', 'write_protect_fix', 'full_system_backup' {
            Set-Answer 'C' ''
            Start-WrtpToolForTest $_ | Should -Be 2
            Get-Said | Should -Match 'Type one of the letters'
        }
        It 'can protect a drive again that it opened for writing' {
            $script:ro = $true
            Mock Get-Partition { [pscustomobject]@{ DiskNumber = 2 } }
            Mock Get-Disk { [pscustomobject]@{ Number = 2; UniqueId = 'U1'; IsSystem = $false; IsBoot = $false; FriendlyName = 'Stick'; Size = 1; IsReadOnly = $script:ro } } -RemoveParameterType Partition
            Mock Set-Disk { $script:ro = $IsReadOnly }
            Set-Answer 'D' 'y'
            Invoke-WrtpWriteProtect | Should -Be 0
            $script:ro | Should -BeFalse
            (Undo-WrtpChange (Get-WrtpChanges)[0]).Restored | Should -Be 1
            $script:ro | Should -BeTrue
        }
        It 'does not change the disk of Windows even when the letter belongs to another partition' {
            Mock Get-Partition { [pscustomobject]@{ DiskNumber = 0 } }
            Mock Get-Disk { [pscustomobject]@{ Number = 0; IsSystem = $true; IsBoot = $true; FriendlyName = 'x'; Size = 1; IsReadOnly = $false } } -RemoveParameterType Partition
            Set-Answer 'D'
            Invoke-WrtpWriteProtect | Should -Be 1
            $script:Real.Count | Should -Be 0
        }
        It 'shows hidden files again but leaves the folders of Windows hidden' {
            $r = Join-Path ([string]$TestDrive) ('usb-' + [guid]::NewGuid().ToString('N'))
            [void](New-Item -ItemType Directory (Join-Path $r 'photos')); [void](New-Item -ItemType Directory (Join-Path $r 'System Volume Information'))
            [IO.File]::WriteAllText((Join-Path $r 'photos\a.jpg'), 'x'); [IO.File]::WriteAllText((Join-Path $r 'photos.lnk'), 'x')
            foreach ($p in 'photos', 'photos\a.jpg', 'System Volume Information') { [IO.File]::SetAttributes((Join-Path $r $p), ([IO.File]::GetAttributes((Join-Path $r $p)) -bor [IO.FileAttributes]'Hidden, System')) }
            $x = Show-WrtpHiddenFiles $r
            $x.Shown | Should -Be 2
            $x.Shortcuts | Should -Be 1
            ([IO.File]::GetAttributes((Join-Path $r 'photos\a.jpg')) -band [IO.FileAttributes]::Hidden) | Should -Be 0
            ([IO.File]::GetAttributes((Join-Path $r 'System Volume Information')) -band [IO.FileAttributes]::Hidden) | Should -Not -Be 0
        }
    }

    Context 'Restart and shutdown' {
        It 'plans a shutdown only for a number from 1 to 1440 (<_>)' -ForEach '-5', '1441', 'ten', '1.5', '99999999999' {
            Set-Answer $_
            Invoke-WrtpShutdown | Should -Be 2
            $script:Real.Count | Should -Be 0
        }
        It 'turns minutes into seconds' {
            Mock Invoke-WrtpNative { $script:cmd = $arguments -join ' '; New-Result }
            Set-Answer '90'
            Invoke-WrtpShutdown | Should -Be 0
            $script:cmd | Should -Be '/s /t 5400'
        }
        It 'prepares the way out of Safe Mode before it goes in' {
            $script:cmd = @()
            Mock Invoke-WrtpNative { if ($arguments -contains 'safeboot' -and $arguments[0] -eq '/set') { $script:way = (Get-WrtpReg $WrtpRunOnce '*WinRTP_NormalBoot').Text }; $script:cmd += ($arguments -join ' '); New-Result }
            Set-Answer 'y'
            Invoke-WrtpSafeMode | Should -Be 0
            $script:way | Should -Match 'bcdedit\.exe" /deletevalue \{current\} safeboot'
            $script:cmd[-1] | Should -Match '^/r /t '
        }
        It 'also leaves out Safe Mode when its restart is cancelled' {
            $script:cmd = @()
            Mock Invoke-WrtpNative { $script:cmd += ($arguments -join ' '); New-Result }
            Set-Answer 'y'
            [void](Invoke-WrtpSafeMode)
            $script:cmd = @()
            Invoke-WrtpCancelShutdown | Should -Be 0
            $script:cmd | Should -Be '/a', '/deletevalue {current} safeboot'
            (Get-WrtpReg $WrtpRunOnce '*WinRTP_NormalBoot').HasValue | Should -BeFalse
            Get-Said | Should -Match 'not Safe Mode'
        }
        It 'does not touch the start settings when no Safe Mode was planned' {
            $script:cmd = @()
            Mock Invoke-WrtpNative { $script:cmd += ($arguments -join ' '); New-Result 1116 }
            Invoke-WrtpCancelShutdown | Should -Be 5
            $script:cmd | Should -Be '/a'
        }
        It 'does not leave the PC in Safe Mode when the restart is refused' {
            $script:cmd = @()
            Mock Invoke-WrtpNative { $script:cmd += ($arguments -join ' '); if ($arguments[0] -eq '/r') { return (New-Result 5 'Access denied') }; New-Result }
            Set-Answer 'y'
            Invoke-WrtpSafeMode | Should -Be 1
            $script:cmd | Should -Contain '/deletevalue {current} safeboot'
            (Get-WrtpReg $WrtpRunOnce '*WinRTP_NormalBoot').HasValue | Should -BeFalse
        }
    }

    Context 'Windows Update' {
        It 'turns the services on again that version 2.2 had turned off' {
            foreach ($s in 'wuauserv', 'bits', 'WaaSMedicSvc') { Set-WrtpReg ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $s) 'Start' 'DWord' '4' }
            $script:set = @()
            Mock Set-WrtpServiceStart { if ($name -eq 'WaaSMedicSvc') { throw 'protected' }; $script:set += ($name + '=' + $start); Set-WrtpReg ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $name) 'Start' 'DWord' '3' }
            Invoke-WrtpEnableUpdates | Should -Be 0
            $script:set | Should -Be 'wuauserv=demand', 'bits=demand'
            Get-WrtpServiceStart 'WaaSMedicSvc' | Should -Be 'demand'
        }
        It 'does not say that all is well while a service is still off' {
            Set-WrtpReg 'HKLM:\SYSTEM\CurrentControlSet\Services\WaaSMedicSvc' 'Start' 'DWord' '4'
            Mock Set-WrtpServiceStart { throw 'protected' }
            Mock Set-WrtpReg { throw 'no access' }
            Invoke-WrtpEnableUpdates | Should -Be 4
            Get-Said | Should -Match 'WaaSMedicSvc is still off'
        }
        It 'does not rename a folder while a service still runs, and starts the services again' {
            $script:started = @()
            Mock Test-WrtpServiceRunning { $true }
            Mock Stop-Service { }
            Mock Start-Service { $script:started += $Name }
            Mock Rename-Item { }
            Set-Answer 'y'
            Invoke-WrtpWinUpdate | Should -Be 1
            Should -Invoke Rename-Item -Times 0 -Exactly
            $script:started.Count | Should -Be 4
            $script:Real.Count | Should -Be 0
        }
    }

    Context 'Looking only' {
        It 'reads the stop code <Text>' -ForEach @(
            @{ Text = '0x000000d1 (0x0000000000000028, 0x0000000000000002)'; Code = '0x000000D1'; Name = 'DRIVER_IRQL_NOT_LESS_OR_EQUAL' }
            @{ Text = '0x0000000a (0x1)'; Code = '0x0000000A'; Name = 'IRQL_NOT_LESS_OR_EQUAL' }
            @{ Text = '0x00000124 (0x0)'; Code = '0x00000124'; Name = 'WHEA_UNCORRECTABLE_ERROR' }
            @{ Text = '0x12345678 (0x0)'; Code = '0x12345678'; Name = '' }
        ) { $c = Get-WrtpStopCode $Text; $c.Code | Should -Be $Code; $c.Name | Should -Be $Name }
        It 'does not say that there was no blue screen when the log could not be read' {
            Mock Get-WinEvent { throw 'no access' }
            { Invoke-WrtpBlueScreens } | Should -Throw '*no access*'
        }
        It 'asks before it writes the Windows key to a file' {
            Mock Get-CimInstance { [pscustomobject]@{ OA3xOriginalProductKey = 'SAMPL-E0000' } }
            Mock Get-WrtpDesktop { Join-Path ([string]$TestDrive) 'Desktop' }
            [void](New-Item -ItemType Directory -Force (Join-Path ([string]$TestDrive) 'Desktop'))
            Set-Answer ''
            Invoke-WrtpOemKey | Should -Be 5
            @(Get-ChildItem (Join-Path ([string]$TestDrive) 'Desktop')).Count | Should -Be 0
            Set-Answer 'y'
            Invoke-WrtpOemKey | Should -Be 0
            @(Get-ChildItem (Join-Path ([string]$TestDrive) 'Desktop')).Count | Should -Be 1
        }
        It 'uses the copy of Winget that came with Windows before it downloads one' {
            $script:have = $false
            Mock Test-WrtpWinget { $script:have }
            Mock Add-AppxPackage { $script:have = $true }
            Invoke-WrtpGetWinget | Should -Be 0
            $script:Real.Count | Should -Be 0
        }
    }

    Context 'Hosts file, firewall and Defender' {
        BeforeEach {
            $script:hosts = Join-Path ([string]$TestDrive) ('hosts-' + [guid]::NewGuid().ToString('N'))
            Mock Get-WrtpHostsPath { $script:hosts }
        }
        It 'saves the hosts file, resets it and can put it back' {
            [IO.File]::WriteAllText($script:hosts, "# note`r`n10.0.0.5 server`r`n")
            Mock Invoke-WrtpNative { New-Result }
            Set-Answer 'y'
            Invoke-WrtpResetHosts | Should -Be 0
            [IO.File]::ReadAllText($script:hosts) | Should -Not -Match '10\.0\.0\.5'
            [void](Undo-WrtpChange (Get-WrtpChanges)[0])
            [IO.File]::ReadAllText($script:hosts) | Should -Be "# note`r`n10.0.0.5 server`r`n"
        }
        It 'keeps lines that were added after the reset, when the reset is undone' {
            [IO.File]::WriteAllText($script:hosts, "10.0.0.5 server`r`n")
            Mock Invoke-WrtpNative { New-Result }
            Set-Answer 'y'
            [void](Invoke-WrtpResetHosts)
            [IO.File]::AppendAllText($script:hosts, "10.0.0.6 newer`r`n")
            $r = Undo-WrtpChange (Get-WrtpChanges)[0]
            $r.Restored | Should -Be 1
            $kept = @(Get-ChildItem (Get-WrtpPath 'Backups') -Filter '*before-undo*')
            $kept.Count | Should -Be 1
            [IO.File]::ReadAllText($kept[0].FullName) | Should -Match '10\.0\.0\.6 newer'
            $r.Messages | Should -Match 'before-undo'
        }
        It 'does not load the saved firewall rules when the present ones cannot be saved' {
            $b = Join-Path (Get-WrtpFolder 'Backups') 'x.wfw'; [IO.File]::WriteAllText($b, 'x')
            $script:cmd = @()
            Mock Invoke-WrtpNative { $script:cmd += $arguments[1]; if ($arguments[1] -eq 'export') { return (New-Result 1) }; New-Result }
            { Undo-WrtpChangeItem ([pscustomobject]@{ Type = 'firewall'; Backup = $b }) } | Should -Throw
            $script:cmd | Should -Not -Contain 'import'
        }
        It 'keeps no undo entry when the hosts file is locked' {
            [IO.File]::WriteAllText($script:hosts, "10.0.0.5 server")
            $s = [IO.File]::Open($script:hosts, 'Open', 'Read', 'Read')
            Set-Answer 'y'
            try { Invoke-WrtpResetHosts | Should -Be 1 } finally { $s.Close() }
            @(Get-WrtpChanges).Count | Should -Be 0
        }
        It 'does nothing to a hosts file without entries' {
            [IO.File]::WriteAllText($script:hosts, "# only notes`r`n")
            Invoke-WrtpResetHosts | Should -Be 5
        }
        It 'does not reset the firewall when the rules could not be saved' {
            $script:cmd = @()
            Mock Invoke-WrtpNative { $script:cmd += ($arguments -join ' '); New-Result 1 }
            Set-Answer 'y'
            Invoke-WrtpFirewallReset | Should -Be 1
            ($script:cmd -match 'reset').Count | Should -Be 0
        }
        It 'removes Defender rules only after a copy was made' {
            Set-WrtpReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender' 'DisableAntiSpyware' 'DWord' '1'
            $script:cmd = @()
            Mock Invoke-WrtpNative { $script:cmd += $arguments[0]; if ($arguments[0] -eq 'export') { return (New-Result 1) }; New-Result }
            Mock Test-WrtpServiceRunning { $true }
            Mock Get-AppxPackage { }
            Mock Test-WrtpDefenderOn { $true }
            Set-Answer 'y'
            Invoke-WrtpFixDefender | Should -Be 4
            $script:cmd | Should -Not -Contain 'delete'
        }
        It 'does not call a PC clean when Defender needs a decision' {
            Mock Test-WrtpDefenderOn { $true }
            Mock Get-WrtpDefender { 'C:\x\MpCmdRun.exe' }
            Mock Invoke-WrtpNative { New-Result 2 }
            Start-WrtpToolForTest 'quickscan' | Should -Be 4
            Get-Said | Should -Not -Match '\[OK\]'
        }
        It 'says so when Defender is off' {
            Mock Test-WrtpDefenderOn { $false }
            Start-WrtpToolForTest 'fullscan' | Should -Be 1
        }
    }

    Context 'Apps and drivers' {
        BeforeEach {
            Mock Get-AppxPackage { foreach ($n in 'Microsoft.BingWeather', 'Microsoft.SkypeApp', 'Microsoft.WindowsCalculator') { [pscustomobject]@{ Name = $n; PackageFullName = ($n + '_1'); PackageFamilyName = ($n + '_8wekyb3d8bbwe') } } }
            $script:gone = @()
            Mock Remove-AppxPackage { $script:gone += $Package }
        }
        It 'removes only the apps that were picked, and remembers them' {
            Set-Answer '2'
            Invoke-WrtpDebloat | Should -Be 0
            $script:gone | Should -Be 'Microsoft.SkypeApp_1'
            (Get-WrtpChanges)[0].Items[0].Family | Should -Be 'Microsoft.SkypeApp_8wekyb3d8bbwe'
        }
        It 'removes nothing when a number is not in the list (<_>)' -ForEach '3', '1,9', 'x', '-1', '1 2 3' {
            Set-Answer $_
            Invoke-WrtpDebloat | Should -Be 2
            $script:gone.Count | Should -Be 0
        }
        It 'never offers an app that Windows needs' {
            foreach ($n in 'WindowsStore', 'WindowsCalculator', 'Photos', 'DesktopAppInstaller', 'SecHealthUI', 'WindowsTerminal', 'Edge', 'GamingApp', 'XboxIdentityProvider', 'VCLibs', 'UI.Xaml') { (@($WrtpExtraApps.Keys) -match [regex]::Escape($n)).Count | Should -Be 0 }
        }
        It 'removes only a driver from the list' {
            Mock Get-WindowsDriver { [pscustomobject]@{ Driver = 'oem12.inf'; ClassName = 'Net'; ProviderName = 'x'; Version = '1' } }
            Set-Answer 'oem1.inf'
            Invoke-WrtpRemoveDriver | Should -Be 2
            $script:Real.Count | Should -Be 0
        }
        It 'does not restart the PC by itself after a driver restore' {
            Mock Get-WrtpDrives { New-Drive 'D' $false }
            Mock Test-Path { $true }
            Mock Invoke-WrtpNative { $script:cmd = $arguments; New-Result 3010 }
            Set-Answer 'D' 'y'
            Invoke-WrtpRestoreDrivers | Should -Be 3
            $script:cmd | Should -Not -Contain '/reboot'
        }
    }

    Context 'User accounts' {
        BeforeEach {
            $script:accounts = @((New-Account 'Me' 1001 @{ Admin = $true; Me = $true }), (New-Account 'Sara' 1002 @{ Admin = $true }), (New-Account 'Ali' 1003), (New-Account 'Administrator' 500 @{ Admin = $true; BuiltIn = $true; Enabled = $false }))
            Mock Get-WrtpAccounts { $script:accounts }
        }
        It 'accepts the name <Name>: <Ok>' -ForEach @(
            @{ Name = 'Sara'; Ok = $true }, @{ Name = 'سارة'; Ok = $true }, @{ Name = 'a b'; Ok = $true }, @{ Name = ''; Ok = $false }, @{ Name = '..'; Ok = $false }
            @{ Name = 'a/b'; Ok = $false }, @{ Name = 'a&b'; Ok = $true }, @{ Name = 'a|b'; Ok = $false }, @{ Name = '%x%'; Ok = $false }, @{ Name = ('x' * 21); Ok = $false }
        ) { Test-WrtpAccountName $Name | Should -Be $Ok }
        It 'does not delete the person who is signed in' {
            Set-Answer ''
            Invoke-WrtpDeleteUser | Should -Be 2
            Get-Said | Should -Not -Match '\] Me'
        }
        It 'deletes an account only after its name was typed' {
            Set-Answer '2' 'yes'
            Invoke-WrtpDeleteUser | Should -Be 2
            Mock Remove-LocalUser { $script:gone = [string]$SID }
            Set-Answer '2' 'Ali'
            Invoke-WrtpDeleteUser | Should -Be 0
            $script:gone | Should -Be 'S-1-5-21-1-2-3-1003'
        }
        It 'keeps the last administrator who can sign in' {
            $script:accounts = @((New-Account 'Me' 1001 @{ Me = $true }), (New-Account 'Sara' 1002 @{ Admin = $true }), (New-Account 'Administrator' 500 @{ Admin = $true; BuiltIn = $true; Enabled = $false }))
            Set-Answer '1'; Invoke-WrtpDeleteUser | Should -Be 1
            Set-Answer '1'; Invoke-WrtpRevokeAdmin | Should -Be 1
            Set-Answer '2' 'y'; Invoke-WrtpToggleUser | Should -Be 1
            $script:Real.Count | Should -Be 0
        }
        It 'does not turn off the account that is in use' {
            Set-Answer '1' 'y'
            Invoke-WrtpToggleUser | Should -Be 1
            $script:Real.Count | Should -Be 0
        }
        It 'does not change a password when the two are not the same' {
            $script:pw = @('first', 'second')
            Mock Read-Host { $v = $script:pw[0]; $script:pw = @($script:pw | Select-Object -Skip 1); $s = New-Object Security.SecureString; foreach ($c in $v.ToCharArray()) { $s.AppendChar($c) }; $s } -ParameterFilter { $AsSecureString }
            Set-Answer '3' 'y'
            { Invoke-WrtpChangePassword } | Should -Throw '*not the same*'
            $script:Real.Count | Should -Be 0
        }
        It 'does not remove a password only because Enter was pressed' {
            Mock Read-Host { New-Object Security.SecureString } -ParameterFilter { $AsSecureString }
            $script:WrtpAsked = $true
            Set-Answer '3' 'y' ''
            Invoke-WrtpChangePassword | Should -Be 2
            $script:Real.Count | Should -Be 0
            Get-Said | Should -Match 'Cancelled'
        }
        It '<Tool> names the account and waits for a yes, even after the window has asked' -ForEach @(
            @{ Tool = 'grant_admin'; Pick = '1' }, @{ Tool = 'revoke_admin'; Pick = '1' }, @{ Tool = 'hide_account'; Pick = '1' }, @{ Tool = 'change_password'; Pick = '1' }
        ) {
            $script:WrtpAsked = $true
            Set-Answer $Pick ''
            Start-WrtpToolForTest $Tool | Should -Be 2
            $script:Real.Count | Should -Be 0
            $script:Answers.Count | Should -Be 0
        }
        It 'can still undo hiding after the account got another name' {
            $script:accounts = @((New-Account 'Me' 1001 @{ Admin = $true; Me = $true }), (New-Account 'Ali' 1003))
            Set-Answer '1' 'y'
            [void](Invoke-WrtpHideUser)
            $script:accounts[1].Hidden = $true
            Mock Rename-LocalUser { }
            Set-Answer '2' 'Omar'
            Invoke-WrtpRenameUser | Should -Be 0
            (Get-WrtpReg $WrtpHideKey 'Omar').Text | Should -Be '0'
            [void](Undo-WrtpChange (Get-WrtpChanges)[0])
            (Get-WrtpReg $WrtpHideKey 'Omar').HasValue | Should -BeFalse
        }
        It 'never shows a password on the screen' {
            Mock Read-Host { $s = New-Object Security.SecureString; foreach ($c in 'sample'.ToCharArray()) { $s.AppendChar($c) }; $s } -ParameterFilter { $AsSecureString }
            Mock Set-LocalUser { }
            Set-Answer '3' 'y'
            Invoke-WrtpChangePassword | Should -Be 0
            Get-Said | Should -Not -Match 'sample'
        }
        It 'removes a new account again when it could not be set up' {
            Mock Read-Host { New-Object Security.SecureString } -ParameterFilter { $AsSecureString }
            Mock New-LocalUser { [pscustomobject]@{ SID = 'S-1-5-21-1-2-3-1009' } }
            Mock Add-LocalGroupMember { throw 'no group' } -RemoveParameterType Member
            Mock Remove-LocalUser { $script:gone = [string]$SID }
            Set-Answer 'Omar'
            { Invoke-WrtpAddUser } | Should -Throw
            $script:gone | Should -Be 'S-1-5-21-1-2-3-1009'
        }
        It 'hides an account and can undo it' {
            Set-Answer '1' 'y'
            Invoke-WrtpHideUser | Should -Be 0
            (Get-WrtpReg $WrtpHideKey 'Sara').Text | Should -Be '0'
            [void](Undo-WrtpChange (Get-WrtpChanges)[0])
            Test-WrtpKey $WrtpHideKey | Should -BeFalse
        }
    }

    Context 'Tweaks' {
        BeforeEach { Mock Restart-WrtpExplorer { $true }; Mock Get-WrtpPowerPlan { '381b4222-f694-41f0-9685-ff5bb260df2e' } }
        It 'turns a Safe tweak on at once and offers to turn it off the next time' {
            Invoke-WrtpTweak 'tweak_menu_delay' | Should -Be 0
            Set-Answer ''
            Invoke-WrtpTweak 'tweak_menu_delay' | Should -Be 2
            Test-WrtpTweak 'tweak_menu_delay' | Should -BeTrue
            Set-Answer 'y'
            Invoke-WrtpTweak 'tweak_menu_delay' | Should -Be 0
            Test-WrtpTweak 'tweak_menu_delay' | Should -BeFalse
        }
        It 'applies only Safe tweaks together, and puts all of them back' {
            # A PC that does not offer the Ultimate Performance plan
            Mock Invoke-WrtpNative { New-Result 1 }
            Set-Answer 'y' 'y'
            Invoke-WrtpAllTweaks | Should -Be 4
            foreach ($n in 'tweak_vbs', 'tweak_hibernation', 'tweak_sysmain') { @(Get-WrtpChanges | Where-Object { $_.Tool -eq $n }).Count | Should -Be 0 }
            Test-WrtpTweak 'tweak_gamedvr' | Should -BeTrue
            Mock Invoke-WrtpNative { New-Result }
            Set-Answer 'y' 'y'
            Invoke-WrtpUndoTweaks | Should -Be 0
            @(Get-WrtpChanges).Count | Should -Be 0
            Test-WrtpTweak 'tweak_gamedvr' | Should -BeFalse
        }
        It 'does not close Explorer, and the copies that run in it, without a yes' {
            Mock Restart-WrtpExplorer { $script:closed = $true }
            $script:closed = $false
            $script:WrtpAsked = $true
            Set-Answer ''
            Invoke-WrtpTweak 'tweak_win11_menu' | Should -Be 0
            $script:closed | Should -BeFalse
            Get-Said | Should -Match 'Sign out'
        }
        It 'says that Memory Integrity is off, also when no tweak is on' {
            Set-WrtpReg ($WrtpDeviceGuard + '\Scenarios\HypervisorEnforcedCodeIntegrity') 'Enabled' 'DWord' '0'
            Invoke-WrtpUndoTweaks | Should -Be 5
            Get-Said | Should -Match 'Memory Integrity is off'
        }
        It 'turns everything off without an error on a PC that cannot hibernate' {
            Mock Test-WrtpHibernation { $false }
            Mock Invoke-WrtpNative { New-Result 1 }
            Set-Answer 'y' 'y'
            Invoke-WrtpUndoTweaks | Should -Be 0
            Get-Said | Should -Match 'Hibernation is not available on this PC'
        }
        It 'undoes the change that was picked from the list' {
            [void](Set-WrtpTweak 'tweak_menu_delay'); [void](Set-WrtpTweak 'tweak_lock_screen')
            Set-Answer '2'
            Invoke-WrtpUndoMenu | Should -Be 0
            Test-WrtpTweak 'tweak_menu_delay' | Should -BeFalse
            Test-WrtpTweak 'tweak_lock_screen' | Should -BeTrue
        }
    }
}
