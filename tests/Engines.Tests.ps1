<#
    Driver, apps and technician engines. Only their functions are loaded: nothing is
    installed, and the registry and files are scratch ones (see Guard.ps1).
#>
BeforeAll {
    . (Join-Path $PSScriptRoot 'Guard.ps1')
    $script:src = Join-Path (Split-Path -Parent $PSScriptRoot) 'src'
}

Describe 'Apps engine' {
    BeforeAll {
        . (Join-Path $script:src 'WinRTP-Apps.ps1')
        Set-WrtpHome (Join-Path ([string]$TestDrive) 'home')
        Mock Write-Host { }
        Mock Add-Content { }
        $script:one = [pscustomobject]@{ Name = 'One'; Id = 'A.One'; Source = 'winget'; Note = '' }
        $script:two = [pscustomobject]@{ Name = 'Two'; Id = 'B.Two'; Source = 'winget'; Note = '' }
        # Winget prints lines while it works. They must not be taken for its exit code.
        function Start-FakeWinget { 'Found an app'; 'Downloading'; $global:LASTEXITCODE = $script:codes[$args[0] + ' ' + $args[2]] }
        Mock Get-WrtpWinget { 'Start-FakeWinget' }
    }
    AfterAll { $global:LASTEXITCODE = 0 }

    It 'reads the exit code and not the text of winget' {
        $script:codes = @{ 'install A.One' = 0 }
        Mock Out-Host { }
        Install-App $script:one | Should -Be 0
    }
    It 'ends with <Expected> when winget answers <First> and <Second>' -ForEach @(
        @{ First = 0; Second = 0; Expected = 0 }
        @{ First = 0; Second = -1978335212; Expected = 4 }
        @{ First = -1978335212; Second = -1978335212; Expected = 1 }
        @{ First = 0; Second = 3010; Expected = 3 }
        @{ First = -1978335189; Second = 0; Expected = 0 }
        @{ First = 0; Second = -1978334967; Expected = 3 }    # restart to finish
        @{ First = 0; Second = -1978335215; Expected = 4 }    # the file was changed on the way
        @{ First = -1978334966; Second = -1978334966; Expected = 1 }    # wants a restart before it installs
    ) {
        $script:codes = @{ 'list A.One' = 1; 'list B.Two' = 1; 'install A.One' = $First; 'install B.Two' = $Second }
        $script:ExitCode = 2
        Mock Out-Host { }
        Mock Test-Winget { $true }
        Install-Apps @($script:one, $script:two)
        $script:ExitCode | Should -Be $Expected
    }
    It 'says cancelled when nothing was picked' {
        $script:ExitCode = 2
        Install-Apps @()
        $script:ExitCode | Should -Be 2
    }
    It 'reads numbers and ranges' {
        @(ConvertTo-Selection '1,3-4').No | Should -Be @(1, 3, 4)
        @(ConvertTo-Selection '4-3').No | Should -Be @(3, 4)
        @(ConvertTo-Selection 'abc').Count | Should -Be 0
    }
}

Describe 'Driver engine' {
    BeforeAll {
        . (Join-Path $script:src 'WinRTP-Drivers.ps1')
        Mock Write-Host { }
        Mock Out-Host { }
    }
    BeforeEach { Use-Scratch; $script:Worked = 0; $script:NotWorked = 0; $script:NeedsRestart = $false }
    AfterEach { Remove-Scratch }
    AfterAll { $global:LASTEXITCODE = 0 }

    It 'ends with <Expected> after <Good> that worked, <Bad> that did not, restart <Restart>' -ForEach @(
        @{ Good = 0; Bad = 0; Restart = $false; Expected = 5 }
        @{ Good = 2; Bad = 0; Restart = $false; Expected = 0 }
        @{ Good = 1; Bad = 1; Restart = $false; Expected = 4 }
        @{ Good = 0; Bad = 1; Restart = $false; Expected = 1 }
        @{ Good = 1; Bad = 0; Restart = $true; Expected = 3 }
        @{ Good = 0; Bad = 0; Restart = $true; Expected = 3 }
        @{ Good = 1; Bad = 1; Restart = $true; Expected = 4 }
        @{ Good = 0; Bad = 1; Restart = $true; Expected = 4 }
    ) {
        for ($i = 0; $i -lt $Good; $i++) { Add-Outcome $true }
        for ($i = 0; $i -lt $Bad; $i++) { Add-Outcome $false }
        $script:NeedsRestart = $Restart
        Get-ExitCode | Should -Be $Expected
    }
    It 'gives one answer for a winget package, true or false' {
        Mock Get-WrtpWinget { 'Start-FakeWinget' }
        function Start-FakeWinget { 'Found'; 'Failed'; $global:LASTEXITCODE = -1978335212 }
        $a = @(Install-WingetPackage 'Some.Tool')
        $a.Count | Should -Be 1
        $a[0] | Should -BeFalse
        Get-ExitCode | Should -Be 1
    }
    It 'knows who signed a file' {
        $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        Test-Signer $ps 'Microsoft Corporation' | Should -BeTrue
        Test-Signer $ps 'HP Inc.' | Should -BeFalse
        Test-Signer (Join-Path $TestDrive 'none.exe') 'HP Inc.' | Should -BeFalse
    }
    It 'does not start an HP tool that HP did not sign' {
        $fake = Join-Path $TestDrive 'HPImageAssistant.exe'
        [IO.File]::WriteAllText($fake, 'not HP')
        Mock Get-HpiaExe { $fake }
        Mock Start-Process { throw 'started' }
        Invoke-HPOfficial $false $null | Should -BeFalse
        Should -Invoke Start-Process -Times 0 -Exactly
        Get-ExitCode | Should -Be 1
    }
    It 'checks and installs a copy that other programs cannot change, and removes it afterwards' {
        $pack = Join-Path $TestDrive 'SurfaceLaptop4_Intel_Win11.msi'
        [IO.File]::WriteAllText($pack, 'pack')
        $script:seen = New-Object Collections.ArrayList
        Mock Get-PackTrust { [void]$script:seen.Add($path); 'Microsoft' }
        Mock Start-Process { [void]$script:seen.Add($ArgumentList[1].Trim('"')); [pscustomobject]@{ ExitCode = 0 } }
        Install-SurfaceMsi $pack | Should -BeTrue
        $script:seen.Count | Should -Be 2
        $script:seen[0] | Should -Be $script:seen[1]
        $script:seen[0] | Should -BeLike ((Get-WrtpPath 'Downloads') + '\*')
        Test-Path -LiteralPath $script:seen[0] | Should -BeFalse
        Test-Path -LiteralPath $pack | Should -BeTrue
    }
    It 'does not install a pack that was changed' {
        $pack = Join-Path $TestDrive 'SurfaceLaptop4_Bad.msi'
        [IO.File]::WriteAllText($pack, 'pack')
        Mock Get-PackTrust { 'Damaged' }
        Mock Start-Process { throw 'started' }
        Install-SurfaceMsi $pack | Should -BeFalse
        Should -Invoke Start-Process -Times 0 -Exactly
        Get-ExitCode | Should -Be 1
        Test-Path -LiteralPath $pack | Should -BeTrue
    }
    It 'counts the winget code <Code> as worked <Ok>, restart <Restart>' -ForEach @(
        @{ Code = 0; Ok = $true; Restart = $false }
        @{ Code = -1978335189; Ok = $true; Restart = $false }
        @{ Code = -1978334967; Ok = $true; Restart = $true }
        @{ Code = -1978335215; Ok = $false; Restart = $false }
        @{ Code = 1; Ok = $false; Restart = $false }
    ) {
        Add-WingetOutcome $Code | Should -Be $Ok
        $script:NeedsRestart | Should -Be $Restart
    }
    It 'does not say that all is fine when Windows cannot list the devices' {
        $script:lines = New-Object Collections.ArrayList
        Mock Write-Host { [void]$script:lines.Add([string]$Object) }
        Mock Get-CimInstance { throw 'broken' }
        $found = @(Get-ProblemDevices)
        $found.Count | Should -Be 0
        Show-Problems $found
        Show-DriverResult @() $true $found
        ($script:lines -join ' ') | Should -Not -Match '\[OK\]'
        ($script:lines -join ' ') | Should -Match 'not known which devices'
    }
    It 'asks before it uses a folder that any program could have made' {
        Test-FolderToAskAbout ([Environment]::SystemDirectory.Substring(0, 3) + 'Drivers') | Should -BeTrue
        Test-FolderToAskAbout (Join-Path $script:src 'Drivers') | Should -BeFalse
        $env:WINRTP_HOME = [string]$TestDrive
        try { Test-FolderToAskAbout (Join-Path ([string]$TestDrive) 'Drivers') | Should -BeFalse } finally { $env:WINRTP_HOME = $null }
    }
    It 'installs no driver of Windows Update on Enter, and only the picked ones otherwise' {
        $script:picked = New-Object Collections.ArrayList
        $u = 1..3 | ForEach-Object { [pscustomobject]@{ Title = "Driver $_"; MaxDownloadSize = 1MB; EulaAccepted = $true } }
        $list = [pscustomobject]@{ Count = 3 } | Add-Member ScriptMethod Item { param($i) $u[$i] } -PassThru
        $searcher = [pscustomobject]@{ ServerSelection = 0; Online = $false } | Add-Member ScriptMethod Search { [pscustomobject]@{ Updates = $list } }.GetNewClosure() -PassThru
        $done = [pscustomobject]@{ RebootRequired = $false } | Add-Member ScriptMethod GetUpdateResult { [pscustomobject]@{ ResultCode = 2 } } -PassThru
        $installer = [pscustomobject]@{ Updates = $null } | Add-Member ScriptMethod Install { $done }.GetNewClosure() -PassThru
        $loader = [pscustomobject]@{ Updates = $null } | Add-Member ScriptMethod Download { } -PassThru
        $session = [pscustomobject]@{ ClientApplicationID = '' }
        $session | Add-Member ScriptMethod CreateUpdateSearcher { $searcher }.GetNewClosure()
        $session | Add-Member ScriptMethod CreateUpdateDownloader { $loader }.GetNewClosure()
        $session | Add-Member ScriptMethod CreateUpdateInstaller { $installer }.GetNewClosure()
        Mock New-Object { $session } -ParameterFilter { $ComObject -eq 'Microsoft.Update.Session' }
        Mock New-Object {
            $c = [pscustomobject]@{ List = $script:picked } | Add-Member ScriptMethod Add { param($x) $this.List.Add($x) } -PassThru
            $c | Add-Member ScriptMethod Item { param($i) $this.List[$i] }
            $c | Add-Member ScriptProperty Count { $this.List.Count } -PassThru
        } -ParameterFilter { $ComObject -eq 'Microsoft.Update.UpdateColl' }
        Mock Read-Host { '' }
        Install-WindowsUpdateDrivers | Should -Be 0
        $script:picked.Count | Should -Be 0
        Mock Read-Host { '1,3' }
        Install-WindowsUpdateDrivers | Should -Be 2
        @($script:picked.Title) | Should -Be @('Driver 1', 'Driver 3')
    }

    Context 'Surface' {
        BeforeAll {
            function Get-Rows([string]$file) { Get-Content -LiteralPath (Join-Path $PSScriptRoot ('data\' + $file)) | Where-Object { $_ -and $_ -notlike '#*' } }
        }
        It 'finds the pack for every model that Microsoft lists' {
            $wrong = foreach ($row in Get-Rows 'surface-models.txt') {
                $model, $sku, $cpu, $id = $row -split '\|'
                Mock Get-CpuKind { $cpu }
                $got = [string](Get-SurfaceModel $model $sku).Id
                if ($got -ne $id) { '{0} ({1}): {2} instead of {3}' -f $model, $sku, $got, $id }
            }
            $wrong | Should -BeNullOrEmpty
        }
        It 'never takes the pack of another model or of a newer Windows from a page of Microsoft' {
            $pages = Get-Rows 'surface-packs.txt' | ForEach-Object { $p = $_ -split '\|'; [pscustomobject]@{ Id = $p[0]; File = $p[1] } } | Group-Object Id
            $picked = 0
            foreach ($e in $SurfaceCatalog) {
                $files = @(($pages | Where-Object { $_.Name -eq $e.Id }).Group.File | Where-Object { $_ })    # two old pages are empty
                foreach ($build in 17134, 19045, 22000, 22631, 26100, 28000) {
                    $best = Select-SurfaceMsi $files $build $e
                    if (-not $best) { continue }
                    $picked++
                    $best.Build | Should -BeLessOrEqual $build
                    $best.File | Should -BeLike ($e.File + '_Win1*')
                }
            }
            $picked | Should -BeGreaterThan 150
        }
        It 'picks <Expected> for build <Build>' -ForEach @(
            @{ Id = '102924'; Build = 26100; Expected = 'SurfaceLaptop4_Intel_Win11_22631_26.091.11858.0.msi' }
            @{ Id = '102924'; Build = 19045; Expected = 'SurfaceLaptop4_Intel_Win10_19045_25.091.8148.0.msi' }
            @{ Id = '105608'; Build = 26100; Expected = 'SurfaceLaptopGo3_Win11_26100_26.112.25265.0.msi' }
            @{ Id = '57601'; Build = 19045; Expected = 'SurfaceGo_Win10_19042_22.104.24060_LTE_0.msi' }
            @{ Id = '49497'; Build = 22631; Expected = 'SurfaceBook_Win10_18362_21.062.17202.0.msi' }
            @{ Id = '108705'; Build = 26100; Expected = $null }
        ) {
            $files = @(Get-Rows 'surface-packs.txt' | Where-Object { $_ -like ($Id + '|*') } | ForEach-Object { ($_ -split '\|')[1] })
            (Select-SurfaceMsi $files $Build ($SurfaceCatalog | Where-Object { $_.Id -eq $Id })).File | Should -Be $Expected
        }
        It 'offers a saved pack only when its name fits this model alone' {
            $dir = Join-Path ([string]$TestDrive) 'usb'
            New-Item -ItemType Directory -Force (Join-Path $dir 'Surface\102923') | Out-Null
            foreach ($n in 'SurfaceLaptop4_Intel_Win11_22631_1.0.0.0.msi', 'SurfaceLaptop4_AMD_Win11_22631_1.0.0.0.msi', 'SurfaceLaptop4_Win10_18363_1.0.0.0.msi', 'SurfacePro_Win10_19044_1.0.0.0.msi') { [IO.File]::WriteAllText((Join-Path $dir $n), 'x') }
            Mock Get-DriverFolders { $dir }
            Mock Get-SystemFolder { [string]$TestDrive + '\nobody' }
            $amd = $SurfaceCatalog | Where-Object { $_.Id -eq '102923' }
            @(Find-LocalSurfaceMsi $amd | Split-Path -Leaf) | Should -Be @('SurfaceLaptop4_AMD_Win11_22631_1.0.0.0.msi')
            $pro = $SurfaceCatalog | Where-Object { $_.Id -eq '55484' }
            @(Find-LocalSurfaceMsi $pro).Count | Should -Be 0
        }
        It 'asks before a pack with firmware goes in' {
            Mock Read-Host { '' }
            Mock Get-SurfaceMsiLinks { throw 'went on' }
            Invoke-SurfacePack ($SurfaceCatalog[0]) $true $true
            Should -Invoke Read-Host -Times 1 -Exactly
        }
        It 'tells another version apart from an installation' {
            $pack = Join-Path $TestDrive 'SurfaceLaptop5_Win11_22631_1.0.0.0.msi'
            [IO.File]::WriteAllText($pack, 'pack')
            Mock Get-PackTrust { 'Microsoft' }
            Mock Start-Process { [pscustomobject]@{ ExitCode = 1638 } }
            [void](Install-SurfaceMsi $pack)
            Get-ExitCode | Should -Be 5
        }
        It 'keeps nothing of a download that stopped half way' {
            $target = Join-Path $TestDrive 'pack.msi'
            Mock Import-Module { throw 'no BITS' }
            Mock Invoke-WebRequest { [IO.File]::WriteAllText($OutFile, 'half'); throw 'connection lost' }
            Save-File 'https://example.invalid/pack.msi' $target | Should -BeFalse
            Test-Path -LiteralPath $target | Should -BeFalse
            Test-Path -LiteralPath ($target + '.part') | Should -BeFalse
            Mock Invoke-WebRequest { [IO.File]::WriteAllText($OutFile, 'all of it') }
            Save-File 'https://example.invalid/pack.msi' $target | Should -BeTrue
            [IO.File]::ReadAllText($target) | Should -Be 'all of it'
        }
    }

    Context 'Tools of the makers' {
        It 'keeps its own copy of the HP tool where other programs cannot change it' {
            Mock Get-WrtpWinget { 'Start-FakeWinget' }
            function Start-FakeWinget { [IO.File]::WriteAllText((Join-Path $args[([array]::IndexOf($args, '--download-directory') + 1)] 'setup.exe'), 'x') }
            Mock Test-Signer { $true }
            Mock Start-Process { [IO.File]::WriteAllText((Join-Path (Get-WrtpPath 'Tools\HPIA') 'HPImageAssistant.exe'), 'x') }
            Get-HpiaExe | Should -BeNullOrEmpty
            Install-Hpia
            Get-HpiaExe | Should -Be (Join-Path (Get-WrtpPath 'Tools\HPIA') 'HPImageAssistant.exe')
            @(Get-ChildItem (Get-WrtpPath 'Downloads') -Directory).Count | Should -Be 0
        }
        It 'does not start a setup that HP did not sign' {
            Mock Get-WrtpWinget { 'Start-FakeWinget' }
            function Start-FakeWinget { [IO.File]::WriteAllText((Join-Path $args[([array]::IndexOf($args, '--download-directory') + 1)] 'setup.exe'), 'x') }
            Mock Start-Process { throw 'started' }
            Install-Hpia
            Should -Invoke Start-Process -Times 0 -Exactly
        }
        It 'uses the Lenovo policy for one run and leaves the other values alone (code <Code>)' -ForEach @(
            @{ Code = 0; Expected = 0 }
            @{ Code = 1; Expected = 1 }
        ) {
            $key = 'HKLM:\SOFTWARE\Policies\Lenovo\System Update\UserSettings\General'
            Mock Get-LenovoTvsu { 'tvsu.exe' }
            Mock Start-Process { $script:during = (Get-WrtpReg $key 'AdminCommandLine').Text; [pscustomobject]@{ ExitCode = $Code } }
            Invoke-LenovoOfficial $false ([pscustomobject]@{ Model = 'ThinkPad' }) | Should -Be ($Code -eq 0)
            $script:during | Should -BeLike '/CM *'
            Test-WrtpKey 'HKLM:\SOFTWARE\Policies\Lenovo' | Should -BeFalse
            Get-ExitCode | Should -Be $Expected
            Set-WrtpReg $key 'RepositoryLocation1' 'String' '\\server\updates'
            Set-WrtpReg $key 'AdminCommandLine' 'String' '/CM -search R'
            [void](Invoke-LenovoOfficial $false ([pscustomobject]@{ Model = 'ThinkPad' }))
            (Get-WrtpReg $key 'RepositoryLocation1').Text | Should -Be '\\server\updates'
            (Get-WrtpReg $key 'AdminCommandLine').Text | Should -Be '/CM -search R'
        }
    }
    It 'installs only the drivers that match a device' {
        $folder = Join-Path $TestDrive 'Drivers'
        New-Item -ItemType Directory -Force $folder | Out-Null
        [IO.File]::WriteAllText((Join-Path $folder 'wifi.inf'), '%x% = Install, PCI\VEN_8086&DEV_24FD')
        [IO.File]::WriteAllText((Join-Path $folder 'other.inf'), '%x% = Install, PCI\VEN_10EC&DEV_8168')
        $script:added = New-Object Collections.ArrayList
        function pnputil.exe { [void]$script:added.Add((Split-Path -Leaf $args[1])); $global:LASTEXITCODE = 0 }
        $device = [pscustomobject]@{ AllIDs = @('PCI\VEN_8086&DEV_24FD') }
        Install-FromFolder $folder @($device) $false | Should -Be 1
        $script:added | Should -Be @('wifi.inf')
        Get-ExitCode | Should -Be 0
    }
}

Describe 'Technician tools' {
    BeforeAll {
        . (Join-Path $script:src 'WinRTP-Tools.ps1')
        Mock Write-Host { }
        Mock Clear-Host { }
        Mock Start-Sleep { }
        Mock Stop-Process { throw 'a program was closed' }
    }
    BeforeEach {
        Use-Scratch
        $script:ExitCode = 5
        $script:User = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        $script:Cache = Join-Path $script:User 'AppData\Local\Google\Chrome\User Data\Default\Cache'
        New-Item -ItemType Directory -Force $script:Cache | Out-Null
        [IO.File]::WriteAllText((Join-Path $script:Cache 'f_0001'), ('x' * 5000))
        [IO.File]::WriteAllText((Join-Path (Split-Path -Parent $script:Cache) 'Cookies'), 'keep')
        Mock Get-WrtpUserFolder { $script:User }
        Mock Get-Process { }
    }
    AfterEach { Remove-Scratch }

    It 'knows from the state <State> that another antivirus is on: <On>' -ForEach @(
        @{ State = 266240; On = $true }     # 0x041000, on and up to date
        @{ State = 397584; On = $true }     # 0x061110, on and out of date
        @{ State = 393472; On = $false }    # 0x060100, off
        @{ State = 401664; On = $false }    # 0x062100, paused
        @{ State = 0; On = $false }
    ) { Test-AntivirusOn $State | Should -Be $On }

    Context 'Health report' {
        BeforeAll {
            Mock Get-WrtpDesktop { [string]$TestDrive }
            Mock Open-WrtpLink { }
            Mock Get-WinEvent { throw 'none' }
            Mock Get-HotFix { throw 'none' }
            # These come from modules whose own types a mock cannot copy
            Mock Get-PhysicalDisk { } -RemoveParameterType Usage, HealthStatus
            Mock Get-NetFirewallProfile { throw 'none' }
            Mock Get-StartupItems { @() }
            Mock Get-BatteryHealth { }
            function Get-Report {
                Get-ChildItem -LiteralPath $TestDrive -Filter 'WinRTP-Health-Report-*' | Remove-Item
                New-HealthReport
                return [IO.File]::ReadAllText((Get-ChildItem -LiteralPath $TestDrive -Filter 'WinRTP-Health-Report-*').FullName)
            }
        }
        It 'says "could not be checked" when Windows does not answer, not that all is well or that the PC is unprotected' {
            Mock Get-CimInstance { throw 'broken' }
            Mock Get-MpComputerStatus { throw 'broken' }
            $html = Get-Report
            $html | Should -Not -Match 'Every device has a working driver'
            $html | Should -Not -Match 'No antivirus is protecting'
            [regex]::Matches($html, 'Could not be checked').Count | Should -BeGreaterOrEqual 2
        }
        It 'does not count an antivirus that is turned off' {
            Mock Get-CimInstance { if ($ClassName -eq 'AntiVirusProduct') { [pscustomobject]@{ displayName = 'Other AV'; productState = 393472 } } }
            Mock Get-MpComputerStatus { [pscustomobject]@{ RealTimeProtectionEnabled = $false; AntivirusSignatureAge = 1 } }
            $html = Get-Report
            $html | Should -Match 'Other AV \(installed, but turned off\)'
            $html | Should -Match 'No antivirus is protecting this PC'
        }
        It 'writes dates of the normal calendar on a Windows with the Hijri one' {
            $culture = [Threading.Thread]::CurrentThread.CurrentCulture
            try {
                $hijri = [Globalization.CultureInfo]::new('ar-SA')
                $hijri.DateTimeFormat.Calendar = [Globalization.UmAlQuraCalendar]::new()
                [Threading.Thread]::CurrentThread.CurrentCulture = $hijri
                Format-WrtpDate ([datetime]'2026-12-27 15:04') | Should -Be '2026-12-27 15:04'
                Get-WrtpStamp | Should -Match '^20\d{6}-\d{6}$'
            } finally { [Threading.Thread]::CurrentThread.CurrentCulture = $culture }
        }
    }
    It 'keeps the browser cache when the answer is Enter' {
        Mock Read-Host { '' }
        Clear-BrowserCache
        Join-Path $script:Cache 'f_0001' | Should -Exist
        $script:ExitCode | Should -Be 2
    }
    It 'clears the cache and nothing else' {
        Mock Read-Host { 'y' }
        Clear-BrowserCache
        Join-Path $script:Cache 'f_0001' | Should -Not -Exist
        Join-Path (Split-Path -Parent $script:Cache) 'Cookies' | Should -Exist
        $script:ExitCode | Should -Be 0
    }
    It 'does not follow a link out of the cache' {
        $other = Join-Path $script:User 'Documents'
        New-Item -ItemType Directory -Force $other | Out-Null
        [IO.File]::WriteAllText((Join-Path $other 'letter.txt'), 'mine')
        New-Item -ItemType Junction -Path (Join-Path $script:Cache 'link') -Target $other | Out-Null
        Mock Read-Host { 'y' }
        Clear-BrowserCache
        Join-Path $other 'letter.txt' | Should -Exist
    }
    It 'leaves an open browser alone when the answer is Enter' {
        $script:answers = New-Object Collections.Queue
        $script:answers.Enqueue('y'); $script:answers.Enqueue('')
        Mock Read-Host { $script:answers.Dequeue() }
        Mock Get-Process { [pscustomobject]@{ Name = 'chrome' } }
        Clear-BrowserCache
        Join-Path $script:Cache 'f_0001' | Should -Exist
        $script:ExitCode | Should -Be 2
    }
    It 'turns a startup program off and on again' {
        Set-WrtpReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' 'Player' 'String' 'player.exe'
        $item = @(Get-StartupItems | Where-Object { $_.Name -eq 'Player' })
        $item.Count | Should -Be 1
        $item[0].Enabled | Should -BeTrue
        Set-StartupState $item[0] $false
        (Get-StartupItems | Where-Object { $_.Name -eq 'Player' }).Enabled | Should -BeFalse
        Set-StartupState $item[0] $true
        (Get-StartupItems | Where-Object { $_.Name -eq 'Player' }).Enabled | Should -BeTrue
    }
    It 'pauses updates for the weeks that were asked and resumes them' {
        $key = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
        Mock Read-Host { '2' }
        Show-PauseUpdates
        $script:ExitCode | Should -Be 0
        $until = [datetime]::Parse((Get-WrtpReg $key 'PauseUpdatesExpiryTime').Text).ToUniversalTime()
        [math]::Round(($until - (Get-Date).ToUniversalTime()).TotalDays) | Should -Be 14
        Mock Read-Host { 'r' }
        Show-PauseUpdates
        (Get-WrtpReg $key 'PauseUpdatesExpiryTime').HasValue | Should -BeFalse
    }
    It 'changes nothing when the pause menu is left with Enter' {
        Mock Read-Host { '' }
        Show-PauseUpdates
        $script:ExitCode | Should -Be 2
        Test-WrtpKey 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' | Should -BeFalse
    }
}
