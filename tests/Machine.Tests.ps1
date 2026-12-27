<#
    Real changes on a real Windows: tweaks, hosts file, firewall, accounts, cleaning and the exe.
    Only for the throw-away machines of GitHub Actions. Anywhere else this file stops before it
    does anything, so do not change the check below to run it on a PC that somebody uses.
#>
BeforeDiscovery {
    if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') { throw 'These tests change Windows. They run only on GitHub Actions.' }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'src\WinRTP-System.ps1')
    $tweaks = @($WrtpTweaks.Keys)
}
BeforeAll {
    if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') { throw 'These tests change Windows. They run only on GitHub Actions.' }
    $repo = Split-Path -Parent $PSScriptRoot
    . (Join-Path $repo 'src\WinRTP-System.ps1')

    # Everything that a tweak may touch, as text
    function Get-TweakState([string]$id) {
        $lines = foreach ($w in $WrtpTweaks[$id].Items) {
            switch ($w.Type) {
                'reg'       { $v = Get-WrtpReg $w.Path $w.Name; '{0}|{1} key={2} {3} {4} {5}' -f $w.Path, $w.Name, (Test-WrtpKey $w.Path), $v.HasValue, $v.Kind, $v.Text }
                'service'   { '{0} start={1} runs={2}' -f $w.Name, (Get-WrtpServiceStart $w.Name), (Test-WrtpServiceRunning $w.Name) }
                'hibernate' { 'hibernate ' + (Get-WrtpReg 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled').Text }
                'power'     { 'plan {0} own={1}' -f (Get-WrtpPowerPlan), @(Get-WrtpOwnPlans).Count }
            }
        }
        return ($lines -join "`n")
    }
    # Starts a tool the way the window does, with typed answers, and gives the result that the window reads.
    # The tool ends with "Press any key", and nobody is there to press one, so its console is closed then.
    function Invoke-Engine([string]$label, [string[]]$answers = @(), [switch]$Confirmed) {
        $id = [guid]::NewGuid().ToString('N')
        $typed = Join-Path ([string]$TestDrive) ($id + '.txt')
        $result = Join-Path (Get-WrtpFolder 'Temp') ('result_' + $id + '.txt')
        [IO.File]::WriteAllLines($typed, [string[]]($answers + @('') * 10))
        if ($Confirmed) { $env:WINRTP_CONFIRMED = '1' }
        $env:WINRTP_RESULT = $id
        try {
            $line = '/d /c ""' + (Join-Path $repo 'src\WindowsRepairToolPro.bat') + '" --run ' + $label + '"'
            $p = Start-Process ([Environment]::SystemDirectory + '\cmd.exe') -ArgumentList $line -RedirectStandardInput $typed -RedirectStandardOutput ($typed + '.out') -NoNewWindow -PassThru
            [void]$p.Handle    # without this the exit code is lost
            $end = (Get-Date).AddSeconds(150)
            while (-not $p.HasExited -and -not ([IO.File]::Exists($result) -and (Get-Item -LiteralPath $result).Length -gt 0) -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 300 }
            $code = $null
            if ([IO.File]::Exists($result)) { $code = [int]([IO.File]::ReadAllText($result).Trim()) } elseif ($p.HasExited) { $code = $p.ExitCode }
            if (-not $p.HasExited) { & taskkill.exe /PID $p.Id /T /F 2>&1 | Out-Null; [void]$p.WaitForExit(5000) }
            Write-Host ((Get-Content -LiteralPath ($typed + '.out')) -join "`n")
            if ($null -eq $code) { throw ($label + ' did not end') }
            return $code
        } finally { $env:WINRTP_CONFIRMED = $null; $env:WINRTP_RESULT = $null; Remove-Item -LiteralPath $result -Force -ErrorAction SilentlyContinue }
    }
    function Get-Change([string]$tool) { return (Get-WrtpChanges | Where-Object { $_.Tool -eq $tool } | Select-Object -Last 1) }
    # Who may write here, other than Windows itself and administrators
    function Get-OtherWriter([string]$path) {
        $write = [Security.AccessControl.FileSystemRights]'WriteData, AppendData, Delete, DeleteSubdirectoriesAndFiles, ChangePermissions, TakeOwnership'
        $trusted = 'S-1-5-18', 'S-1-5-32-544', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464', 'S-1-3-0'
        return @((Get-Acl -LiteralPath $path).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]) |
            Where-Object { $_.AccessControlType -eq 'Allow' -and ($_.FileSystemRights -band $write) -and $trusted -notcontains $_.IdentityReference.Value } | ForEach-Object { $_.IdentityReference.Value })
    }
}

Describe 'On a real Windows' {
    It 'turns <_> on, and gives the earlier settings back' -ForEach $tweaks {
        if (Test-WrtpTweak $_) { Set-ItResult -Skipped -Because 'this machine has it on already'; return }
        $before = Get-TweakState $_
        $r = Set-WrtpTweak $_
        if ($_ -eq 'tweak_hibernation' -and $r.State -eq 'failed') {
            # Virtual machines cannot hibernate. Then nothing may be left behind.
            Get-TweakState $_ | Should -Be $before
            Get-Change $_ | Should -BeNullOrEmpty
            Set-ItResult -Skipped -Because 'this machine cannot hibernate'; return
        }
        ($r.State + ' ' + ($r.Messages -join ' ')).Trim() | Should -Be 'done'
        Test-WrtpTweak $_ | Should -BeTrue
        $r = Undo-WrtpTweak $_
        ($r.State + ' ' + ($r.Messages -join ' ')).Trim() | Should -Be 'done'
        Get-TweakState $_ | Should -Be $before
        Get-Change $_ | Should -BeNullOrEmpty
    }
    It 'turns all safe tweaks on and off through the batch file' {
        $safe = @($WrtpTweaks.Keys | Where-Object { $WrtpTweaks[$_].Safe -and -not (Test-WrtpTweak $_) })
        $before = ($safe | ForEach-Object { Get-TweakState $_ }) -join "`n"
        Invoke-Engine 'tweak_all' -Confirmed | Should -Be 0
        foreach ($t in $safe) { Test-WrtpTweak $t | Should -BeTrue -Because $t }
        Invoke-Engine 'tweak_restore' -Confirmed | Should -Be 0
        ($safe | ForEach-Object { Get-TweakState $_ }) -join "`n" | Should -Be $before
    }
    It 'resets the hosts file and puts it back as it was' {
        $hosts = Get-WrtpHostsPath
        [IO.File]::AppendAllText($hosts, "`r`n10.1.2.3 winrtp.test`r`n")
        $mine = [Convert]::ToBase64String([IO.File]::ReadAllBytes($hosts))
        Invoke-Engine 'reset_hosts' | Should -Be 2 -Because 'Enter means no'
        [Convert]::ToBase64String([IO.File]::ReadAllBytes($hosts)) | Should -Be $mine
        Invoke-Engine 'reset_hosts' 'y' | Should -Be 0
        [IO.File]::ReadAllText($hosts) | Should -Not -Match 'winrtp.test'
        (Undo-WrtpChange (Get-Change 'reset_hosts')).Restored | Should -Be 1
        [Convert]::ToBase64String([IO.File]::ReadAllBytes($hosts)) | Should -Be $mine
    }
    It 'resets the firewall and puts the rules back' {
        New-NetFirewallRule -Name 'winrtp-test' -DisplayName 'WinRTP test' -Direction Outbound -Action Block -RemoteAddress '192.0.2.1' | Out-Null
        Invoke-Engine 'firewall_reset' -Confirmed | Should -Be 0
        Get-NetFirewallRule -Name 'winrtp-test' -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
        (Undo-WrtpChange (Get-Change 'firewall_reset')).Restored | Should -Be 1
        Get-NetFirewallRule -Name 'winrtp-test' | Should -Not -BeNullOrEmpty
    }
    It 'removes old junk only, and does not follow a link' {
        $temp = Join-Path (Get-WrtpUserFolder) 'AppData\Local\Temp'
        $outside = Join-Path ([string]$TestDrive) 'outside'
        New-Item -ItemType Directory -Path $outside, (Join-Path $temp 'winrtp-old') | Out-Null
        $old = (Get-Date).AddDays(-9)
        foreach ($f in (Join-Path $outside 'keep.txt'), (Join-Path $temp 'winrtp-old\junk.txt'), (Join-Path $temp 'winrtp-new.txt')) { [IO.File]::WriteAllText($f, 'x') }
        foreach ($f in (Join-Path $outside 'keep.txt'), (Join-Path $temp 'winrtp-old\junk.txt')) { [IO.File]::SetCreationTime($f, $old); [IO.File]::SetLastWriteTime($f, $old) }
        [IO.Directory]::SetCreationTime((Join-Path $temp 'winrtp-old'), $old)
        New-Item -ItemType Junction -Path (Join-Path $temp 'winrtp-link') -Target $outside | Out-Null
        Invoke-Engine 'clean' | Should -Be 2 -Because 'Enter means no'
        Join-Path $temp 'winrtp-old\junk.txt' | Should -Exist
        Invoke-Engine 'clean' 'y' | Should -Be 0
        Join-Path $temp 'winrtp-old' | Should -Not -Exist
        Join-Path $temp 'winrtp-new.txt' | Should -Exist
        Join-Path $outside 'keep.txt' | Should -Exist
    }
    It 'manages an account from the first to the last step' {
        Mock Read-Host {
            if (-not $AsSecureString) { if ($script:Typed.Count -eq 0) { throw ('No answer for: ' + $Prompt) }; return $script:Typed.Dequeue() }
            $s = New-Object Security.SecureString
            foreach ($c in ($script:Secret).ToCharArray()) { $s.AppendChar($c) }
            return $s
        }
        Mock Select-WrtpAccount { Get-WrtpAccounts | Where-Object { $_.Name -like 'winrtp-*' } | Where-Object $filter }
        function Set-Typed { $script:Typed = New-Object System.Collections.Queue; foreach ($a in $args) { $script:Typed.Enqueue($a) } }
        function Get-Mine { Get-WrtpAccounts | Where-Object { $_.Name -like 'winrtp-*' } }
        $script:Secret = 'Aa1!' + [guid]::NewGuid().ToString('N')
        Set-Typed 'winrtp-one'; Invoke-WrtpAddUser | Should -Be 0
        (Get-Mine).Admin | Should -BeFalse
        @(Get-LocalGroupMember -SID 'S-1-5-32-545').SID.Value | Should -Contain (Get-Mine).Sid
        Set-Typed 'y'; Invoke-WrtpGrantAdmin | Should -Be 0; (Get-Mine).Admin | Should -BeTrue
        Set-Typed 'y'; Invoke-WrtpRevokeAdmin | Should -Be 0; (Get-Mine).Admin | Should -BeFalse
        Set-Typed 'y'; Invoke-WrtpHideUser | Should -Be 0; (Get-Mine).Hidden | Should -BeTrue
        Set-Typed 'winrtp-two'; Invoke-WrtpRenameUser | Should -Be 0; (Get-Mine).Name | Should -Be 'winrtp-two'; (Get-Mine).Hidden | Should -BeTrue
        Set-Typed; Invoke-WrtpUnhideUser | Should -Be 0; (Get-Mine).Hidden | Should -BeFalse
        Set-Typed 'y'; Invoke-WrtpToggleUser | Should -Be 0; (Get-Mine).Enabled | Should -BeFalse
        Set-Typed 'y'; Invoke-WrtpToggleUser | Should -Be 0; (Get-Mine).Enabled | Should -BeTrue
        Set-Typed 'y'; Invoke-WrtpChangePassword | Should -Be 0
        Set-Typed 'winrtp-two'; Invoke-WrtpDeleteUser | Should -Be 0; Get-Mine | Should -BeNullOrEmpty
    }
    It 'says so when no restore point can be made' {
        # Windows Server has no System Restore, so the honest answer there is "failed"
        if ((Get-CimInstance Win32_OperatingSystem).ProductType -eq 1) { Set-ItResult -Skipped -Because 'this is not a server'; return }
        Invoke-Engine 'create_restore_point' | Should -Be 1
    }
    It 'keeps its own folders away from other accounts' {
        foreach ($n in '', 'Data', 'Backups') { Get-OtherWriter (Get-WrtpPath $n) | Should -BeNullOrEmpty -Because ('folder ' + $n) }
        (Get-Acl -LiteralPath (Get-WrtpPath 'Backups')).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]).IdentityReference.Value | Sort-Object -Unique | Should -Be 'S-1-5-18', 'S-1-5-32-544'
    }
    It 'opens the window from the single exe' {
        $exe = Join-Path $repo 'dist\WinRTP.exe'
        $exe | Should -Exist
        $p = Start-Process $exe -PassThru
        [void]$p.Handle
        $p.WaitForExit(60000) | Should -BeTrue
        $p.ExitCode | Should -Be 0
        $end = (Get-Date).AddSeconds(90); $w = $null
        while (-not $w -and (Get-Date) -lt $end) { Start-Sleep -Seconds 1; $w = Get-Process powershell -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like '*Windows Repair Tool Pro*' } | Select-Object -First 1 }
        $w | Should -Not -BeNullOrEmpty
        $app = @(Get-ChildItem -LiteralPath (Get-WrtpPath 'app') -Directory)
        $app.Count | Should -Be 1
        foreach ($f in Get-ChildItem (Join-Path $repo 'src') -File) { (Get-FileHash (Join-Path $app[0].FullName $f.Name)).Hash | Should -Be (Get-FileHash $f.FullName).Hash -Because $f.Name }
        Get-OtherWriter $app[0].FullName | Should -BeNullOrEmpty
        [void]$w.CloseMainWindow()
        $w.WaitForExit(30000) | Should -BeTrue
    }
}
