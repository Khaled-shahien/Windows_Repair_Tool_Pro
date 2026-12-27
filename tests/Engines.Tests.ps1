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
        Mock Write-Host { }
        Mock Add-Content { }
        $script:one = [pscustomobject]@{ Name = 'One'; Id = 'A.One'; Source = 'winget'; Note = '' }
        $script:two = [pscustomobject]@{ Name = 'Two'; Id = 'B.Two'; Source = 'winget'; Note = '' }
        # Winget prints lines while it works. They must not be taken for its exit code.
        function winget { 'Found an app'; 'Downloading'; $global:LASTEXITCODE = $script:codes[$args[0] + ' ' + $args[2]] }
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
    ) {
        for ($i = 0; $i -lt $Good; $i++) { Add-Outcome $true }
        for ($i = 0; $i -lt $Bad; $i++) { Add-Outcome $false }
        $script:NeedsRestart = $Restart
        Get-ExitCode | Should -Be $Expected
    }
    It 'gives one answer for a winget package, true or false' {
        function winget.exe { 'Found'; 'Failed'; $global:LASTEXITCODE = -1978335212 }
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
