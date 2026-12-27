<#
    Tests of the window (WinRTP-GUI.ps1). It is built off the screen in preview mode, where no
    tool can start. Tests that need a started tool replace Start-ToolProcess first.

    Set WINRTP_SHOTS to a folder to also save a picture of every page.
#>
BeforeAll {
    . (Join-Path $PSScriptRoot 'Guard.ps1')
    . (Join-Path $src 'WinRTP-GUI.ps1') -Preview -Load
    Use-Scratch
    function Save-Settings { }

    # Lets the window work for a moment, until $until is true
    function Wait-Window([int]$ms = 60, [scriptblock]$until = $null) {
        $end = (Get-Date).AddMilliseconds($ms)
        do {
            $frame = New-Object Windows.Threading.DispatcherFrame
            [void]$window.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [Action]{ $frame.Continue = $false })
            [Windows.Threading.Dispatcher]::PushFrame($frame)
            if ($until -and (& $until)) { return }
            Start-Sleep -Milliseconds 15
        } while ((Get-Date) -lt $end)
        if ($until) { throw 'The window did not get there in time.' }
    }
    function Find-Part($root, [scriptblock]$filter) {
        for ($i = 0; $i -lt [Windows.Media.VisualTreeHelper]::GetChildrenCount($root); $i++) {
            $c = [Windows.Media.VisualTreeHelper]::GetChild($root, $i)
            if (& $filter $c) { $c }
            Find-Part $c $filter
        }
    }
    function Get-Card([string]$label) {
        return (Find-Part $ui.Body { param($c) $c -is [Windows.Controls.Primitives.ButtonBase] -and $c.Tag -and $c.Tag.Label -eq $label } | Select-Object -First 1)
    }
    function Push-Button($button) { $button.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) }
    function Set-Language([string]$lang) { $script:Lang = $lang; Set-WindowLanguage; Wait-Window }
    function Save-Shot([string]$name) {
        if (-not $env:WINRTP_SHOTS) { return }
        Wait-Window 200
        $r = New-Object Windows.Media.Imaging.RenderTargetBitmap([int]$window.ActualWidth, [int]$window.ActualHeight, 96, 96, ([Windows.Media.PixelFormats]::Pbgra32))
        $r.Render($window)
        $e = New-Object Windows.Media.Imaging.PngBitmapEncoder
        $e.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($r))
        $file = [IO.File]::Create((Join-Path $env:WINRTP_SHOTS ($name + '.png')))
        try { $e.Save($file) } finally { $file.Close() }
    }

    # Tools that were started, and a stand-in for their console window
    $Started = New-Object System.Collections.ArrayList
    function Start-ToolProcess([string]$file, [string]$arguments, [string]$style = 'Normal') {
        $p = [pscustomobject]@{ HasExited = $false; ExitCode = 0; Handle = 0; Arguments = $arguments; Confirmed = $env:WINRTP_CONFIRMED }
        [void]$Started.Add($p)
        return $p
    }
    function Stop-Tool($process, [int]$code) { $process.ExitCode = $code; $process.HasExited = $true; Step-Work }

    # The slow scans of the real PC are not needed here
    $script:Specs = @(); $script:Drv = [pscustomobject]@{ Ok = $true; Maker = 'Dell Inc.'; Model = 'Latitude 7420'; Brand = 'Dell'; Laptop = $true; Folders = @()
        Problems = @([pscustomobject]@{ Name = 'Network Controller'; Code = 28; Hw = 'PCI\VEN_8086&DEV_2723'; Vendor = 'Intel' }) }
    function Start-SpecScan { }
    function Start-DriverScan { }
    function Start-OldTaskRepair { }

    $window.WindowStartupLocation = 'Manual'; $window.ShowInTaskbar = $false; $window.ShowActivated = $false
    $window.Left = -5000; $window.Top = 0
    $window.Show()
    Wait-Window 300
    $Pages = @('home', 'activity') + @($Categories | ForEach-Object { $_.Id }) + 'contact'
}
AfterAll {
    if ($window) { $script:Jobs.Clear(); $window.Close() }
    Remove-Scratch
}

Describe 'Window' {
    BeforeEach {
        $Preview = $false
        $Started.Clear(); $script:Runs.Clear(); $script:UndoBusy.Clear(); $script:TweakBusy.Clear()
        if ($ui.Overlay.Visibility -eq 'Visible') { Hide-Confirm }
        Set-WrtpHome (Join-Path ([string]$TestDrive) ('home-' + [guid]::NewGuid().ToString('N')))
        Set-Language 'en'
    }

    Context 'Texts' {
        It 'has every text in both languages, with the same places for values' {
            Compare-Object @($Str.en.Keys) @($Str.ar.Keys) | Should -BeNullOrEmpty
            foreach ($k in $Str.en.Keys) {
                $en = @([regex]::Matches($Str.en[$k], '\{\d') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join ' '
                $ar = @([regex]::Matches($Str.ar[$k], '\{\d') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join ' '
                $ar | Should -Be $en -Because $k
            }
        }
        It 'explains every Caution and Risky tool, and no other' {
            $asks = @($Tools | Where-Object { $_.Level -ge 1 } | ForEach-Object { $_.Label } | Sort-Object -Unique)
            Compare-Object $asks @($ToolNotes.Keys) | Should -BeNullOrEmpty
            foreach ($k in $ToolNotes.Keys) {
                $UndoLook.ContainsKey($ToolNotes[$k].Undo) | Should -BeTrue -Because $k
                $ToolNotes[$k].En | Should -Not -BeNullOrEmpty
                $ToolNotes[$k].Ar | Should -Match '[\u0600-\u06FF]' -Because $k
            }
        }
        It 'promises undo only for tools that write the earlier setting down' {
            $code = [IO.File]::ReadAllText((Join-Path $src 'WinRTP-System.ps1'))
            foreach ($k in @($ToolNotes.Keys | Where-Object { $ToolNotes[$_].Undo -eq 'undo' })) {
                if ($k -in 'context_menu_mgr', 'tweak_all') { continue }    # they turn tweaks on
                ($WrtpTweaks.Contains($k) -or $code.Contains("New-WrtpEntry '$k'")) | Should -BeTrue -Because $k
            }
        }
        It 'marks a tweak as safe exactly when the engine does' {
            foreach ($t in @($Tools | Where-Object { Test-Switch $_ })) { ($t.Level -eq 0) | Should -Be $WrtpTweaks[$t.Label].Safe -Because $t.Label }
        }
    }

    Context 'Pages' -Tag 'Pages' {
        It 'shows every page in <_>, with a name for each control' -ForEach 'en', 'ar' {
            Set-Language $_
            Save-WrtpChange ([pscustomobject]@{ Id = 'a'; Tool = 'change_dns'; Title = 'DNS: Cloudflare'; Time = (Get-Date).AddDays(-1).ToString('s'); Items = @([pscustomobject]@{ Type = 'dns'; Index = 4; Alias = 'Wi-Fi'; Old = @() }) })
            Save-WrtpChange ([pscustomobject]@{ Id = 'b'; Tool = 'tweak_mouse'; Title = 'Disable Mouse Acceleration'; Time = (Get-Date).ToString('s')
                Items = @([pscustomobject]@{ Type = 'reg'; Path = 'HKCU:\Control Panel\Mouse'; Name = 'MouseSpeed'; New = '0'; Old = '1' }, [pscustomobject]@{ Type = 'reg'; Path = 'HKCU:\Control Panel\Mouse'; Name = 'MouseThreshold1'; New = '0'; Old = '6' }) })
            $n = 0
            foreach ($r in 'done', 'failed', 'cancelled', 'restart', 'partly', 'seen', 'closed') {
                $t = $Tools[$n * 5]; $n++
                Add-WrtpHistory $t.Label $t.En $t.Ar $r ($n * 37)
            }
            foreach ($p in $Pages) {
                Select-Nav $p
                Wait-Window
                $ui.PageTitle.Text | Should -Not -BeNullOrEmpty
                foreach ($c in @(Find-Part $window { param($c) $c -is [Windows.Controls.Control] -and $c.IsVisible -and $c.Focusable -and $c.IsTabStop -and $c -isnot [Windows.Controls.ScrollViewer] -and $c -isnot [Windows.Window] })) {
                    $peer = [Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($c)
                    $peer.GetName() | Should -Not -BeNullOrEmpty -Because ("$p " + $c.GetType().Name + ' ' + $c.Name)
                }
                Save-Shot "$_-$p"
            }
        }
        It 'shows the empty Undo & activity page in <_>' -ForEach 'en', 'ar' {
            Set-Language $_
            Select-Nav 'activity'
            Wait-Window
            $all = @(Find-Part $ui.Body { param($c) $c -is [Windows.Controls.TextBlock] } | ForEach-Object { $_.Text })
            $all | Should -Contain (T 'ChangesEmpty')
            $all | Should -Contain (T 'HistoryEmpty')
            Save-Shot "$_-activity-empty"
        }
        It 'shows each tool name in full on its card in <_>' -ForEach 'en', 'ar' {
            Set-Language $_
            $cut = @()
            foreach ($p in @($Categories | ForEach-Object { $_.Id })) {
                Select-Nav $p
                Wait-Window
                foreach ($card in @(Find-Part $ui.Body { param($c) $c -is [Windows.Controls.Primitives.ButtonBase] -and $c.Tag -and $c.Tag.PSObject.Properties['EnD'] -and $c.Content -is [Windows.Controls.Grid] })) {
                    foreach ($t in @($card.Content.Children | Where-Object { $_ -is [Windows.Controls.TextBlock] })) {
                        $probe = New-Text -Text $t.Text -Size $t.FontSize -Weight $t.FontWeight.ToString() -Wrap:($t.TextWrapping -eq 'Wrap')
                        $probe.FontFamily = $window.FontFamily; $probe.FlowDirection = $window.FlowDirection
                        [Windows.Media.TextOptions]::SetTextFormattingMode($probe, 'Display')
                        $wide = [double]::PositiveInfinity; if ($t.TextWrapping -eq 'Wrap') { $wide = $card.Content.ActualWidth }
                        $probe.Measure((New-Object Windows.Size($wide, [double]::PositiveInfinity)))
                        if ($probe.DesiredSize.Width -gt $card.Content.ActualWidth + 1 -or $probe.DesiredSize.Height -gt 38) { $cut += $t.Text }
                    }
                }
            }
            $cut | Should -BeNullOrEmpty
        }
        It 'says so when a search finds nothing, and Escape clears it' {
            $ui.SearchBox.Text = 'zzzz'
            Wait-Window
            @(Find-Part $ui.Body { param($c) $c -is [Windows.Controls.TextBlock] } | ForEach-Object { $_.Text }) | Should -Contain (T 'NoResults')
            $ui.SearchBox.Text = 'dns'
            Wait-Window
            Get-Card 'change_dns' | Should -Not -BeNullOrEmpty
            $ui.SearchBox.Text = ''
        }
    }

    Context 'Question before a tool' {
        It 'starts a safe tool at once' {
            Invoke-Tool (Get-ToolByLabel 'sfc')
            $Started.Count | Should -Be 1
            $Started[0].Arguments | Should -Match '--run sfc"$'
            $Started[0].Confirmed | Should -BeNullOrEmpty
        }
        It 'asks before a <Label>, and starts nothing after Cancel' -ForEach @(@{ Label = 'chkdsk' }, @{ Label = 'firewall_reset' }) {
            Invoke-Tool (Get-ToolByLabel $Label)
            $ui.Overlay.Visibility | Should -Be 'Visible'
            $ui.DlgDesc.Text | Should -Be $ToolNotes[$Label].En
            Push-Button $ui.DlgNo
            $ui.Overlay.Visibility | Should -Be 'Collapsed'
            $Started.Count | Should -Be 0
        }
        It 'starts the tool after Continue, and tells it that the question was answered' {
            Invoke-Tool (Get-ToolByLabel 'firewall_reset')
            Push-Button $ui.DlgYes
            $Started.Count | Should -Be 1
            $Started[0].Arguments | Should -Match '--run firewall_reset"$'
            $Started[0].Confirmed | Should -Be '1'
            $env:WINRTP_CONFIRMED | Should -BeNullOrEmpty
        }
        It 'makes a restore point first, and then goes on by itself' {
            Invoke-Tool (Get-ToolByLabel 'driver_smart_install')
            Push-Button $ui.DlgRestore
            $Started.Count | Should -Be 1
            $Started[0].Arguments | Should -Match '--run create_restore_point"$'
            Stop-Tool $Started[0] 0
            $Started.Count | Should -Be 2
            $Started[1].Arguments | Should -Match '--run driver_smart_install"$'
            $Started[1].Confirmed | Should -Be '1'
        }
        It 'does not go on when the restore point was not made (code <_>)' -ForEach 1, 2, 5, -1073741510 {
            Invoke-Tool (Get-ToolByLabel 'driver_smart_install')
            Push-Button $ui.DlgRestore
            Stop-Tool $Started[0] $_
            $Started.Count | Should -Be 1
            $ui.StatusText.Text | Should -Be ((T 'PointFailed') -f (Get-ShownName (Get-ToolByLabel 'driver_smart_install')))
        }
        It 'offers a restore point only where it helps' {
            Show-Confirm (Get-ToolByLabel 'delete_user')
            $ui.DlgRestore.Visibility | Should -Be 'Collapsed'
            $ui.DlgMsg.Text | Should -Be (T 'UndoNo')
            Hide-Confirm
            Show-Confirm (Get-ToolByLabel 'fix_defender')
            $ui.DlgRestore.Visibility | Should -Be 'Visible'
            $ui.DlgMsg.Text | Should -Be (T 'UndoKept')
        }
        It 'fits every question in the smallest window in <_>' -ForEach 'en', 'ar' {
            Set-Language $_
            $w = $window.Width; $h = $window.Height
            try {
                $window.Width = $window.MinWidth; $window.Height = $window.MinHeight
                foreach ($k in $ToolNotes.Keys) {
                    Show-Confirm (Get-ToolByLabel $k)
                    $window.UpdateLayout()
                    $box = $ui.Overlay.Children[0]
                    ($box.ActualHeight + 16) | Should -BeLessOrEqual $window.MinHeight -Because $k
                    $row = $ui.DlgNo.Parent.ActualWidth
                    if ($ui.DlgRestore.Visibility -eq 'Visible') { $row += $ui.DlgRestore.ActualWidth + 8 }
                    $row | Should -BeLessOrEqual ($ui.DlgNo.Parent.Parent.ActualWidth) -Because $k
                }
                Save-Shot "$_-small"
                Hide-Confirm
                Select-Nav 'tweaks'; Save-Shot "$_-small-tweaks"
            } finally { $window.Width = $w; $window.Height = $h; Wait-Window }
            Show-Confirm (Get-ToolByLabel 'firewall_reset'); Save-Shot "$_-confirm-risky"; Hide-Confirm
            Show-Confirm (Get-ToolByLabel 'internet'); Save-Shot "$_-confirm-caution"; Hide-Confirm
        }
    }

    Context 'Results' {
        It 'shows and writes down how a tool ended: code <Code> is <Result>' -ForEach @(
            @{ Code = 0; Result = 'done' }, @{ Code = 1; Result = 'failed' }, @{ Code = 2; Result = 'cancelled' }, @{ Code = 3; Result = 'restart' }
            @{ Code = 4; Result = 'partly' }, @{ Code = 5; Result = 'seen' }, @{ Code = -1073741510; Result = 'closed' }
        ) {
            Start-Tool (Get-ToolByLabel 'sfc')
            Stop-Tool $Started[0] $Code
            $ui.StatusText.Text | Should -Be ((T 'ResultLine') -f (Get-ShownName (Get-ToolByLabel 'sfc')), (T $ResultLook[$Result].Key))
            $h = @(Get-WrtpHistory)
            $h.Count | Should -Be 1
            $h[0].Tool | Should -Be 'sfc'
            $h[0].Result | Should -Be $Result
            $h[0].Ar | Should -Be (Get-ToolByLabel 'sfc').Ar
        }
        It 'does not start the same tool twice at once' {
            Start-Tool (Get-ToolByLabel 'sfc')
            Start-Tool (Get-ToolByLabel 'sfc')
            $Started.Count | Should -Be 1
            Start-Tool (Get-ToolByLabel 'dism')
            $Started.Count | Should -Be 2
            Stop-Tool $Started[0] 0
            Start-Tool (Get-ToolByLabel 'sfc')
            $Started.Count | Should -Be 3
        }
        It 'starts nothing in preview' {
            $Preview = $true
            Invoke-Tool (Get-ToolByLabel 'sfc')
            Invoke-Tool (Get-ToolByLabel 'tweak_mouse')
            Start-AppBundle
            Push-Button $ui.BtnConsole
            Start-Undo ([pscustomobject]@{ Id = 'x'; Tool = 'tweak_mouse'; Title = ''; Items = @() })
            $Started.Count | Should -Be 0
            @($script:Jobs | Where-Object { $_.Changing }).Count | Should -Be 0
            $ui.StatusText.Text | Should -Be (T 'PreviewOnly')
        }
        It 'keeps the list of chosen programs out of the temporary folder' {
            Set-AppSelection 'ess'
            Start-AppBundle
            $file = Join-Path (Get-WrtpPath 'Data') 'apps-selection.txt'
            Test-Path -LiteralPath $file | Should -BeTrue
            $Started[0].Arguments | Should -BeLike ('*--run apps_bundle "' + $file + '""')
            @(Get-Content -LiteralPath $file).Count | Should -Be @($script:AppList | Where-Object { $_.Pick -eq '1' }).Count
        }
    }

    # These use the real engine in the background, on the scratch registry key
    Context 'Tweaks as switches' {
        BeforeEach {
            Set-WrtpReg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' 'String' '250'
            Select-Nav 'tweaks'
            Wait-Window 20000 { $script:Jobs.Count -eq 0 -and $script:TweakOn.ContainsKey('tweak_menu_delay') }
        }
        It 'turns a safe tweak on and off, and remembers the earlier value' {
            $card = Get-Card 'tweak_menu_delay'
            $card.IsChecked | Should -BeFalse
            Push-Button $card
            Wait-Window 20000 { $script:Jobs.Count -eq 0 }
            (Get-WrtpReg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay').Text | Should -Be '10'
            (Get-Card 'tweak_menu_delay').IsChecked | Should -BeTrue
            $ui.StatusText.Text | Should -BeLike '*turned on*Sign out*'
            @(Get-WrtpChanges).Count | Should -Be 1
            Push-Button (Get-Card 'tweak_menu_delay')
            Wait-Window 20000 { $script:Jobs.Count -eq 0 }
            (Get-WrtpReg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay').Text | Should -Be '250'
            (Get-Card 'tweak_menu_delay').IsChecked | Should -BeFalse
            @(Get-WrtpChanges).Count | Should -Be 0
            @(Get-WrtpHistory).Count | Should -Be 2
            $Started.Count | Should -Be 0
        }
        It 'asks before a tweak that lowers protection, and changes nothing after Cancel' {
            $script:TweakOn['tweak_vbs'] = $false
            Push-Button (Get-Card 'tweak_vbs')
            $ui.Overlay.Visibility | Should -Be 'Visible'
            Push-Button $ui.DlgNo
            @($script:Jobs | Where-Object { $_.Changing }).Count | Should -Be 0
            (Get-Card 'tweak_vbs').IsChecked | Should -BeFalse
        }
        It 'stays open while a change is being written' {
            Push-Button (Get-Card 'tweak_menu_delay')
            $window.Close()
            $window.IsVisible | Should -BeTrue
            $ui.StatusText.Text | Should -Be (T 'WaitBusy')
            Wait-Window 20000 { $script:Jobs.Count -eq 0 }
        }
        It 'puts a change back from the Undo & activity page' {
            [void](Set-WrtpTweak 'tweak_menu_delay')
            Select-Nav 'activity'
            Wait-Window
            $b = Find-Part $ui.Body { param($c) $c -is [Windows.Controls.Button] -and $c.Tag -and $c.Tag.Tool -eq 'tweak_menu_delay' } | Select-Object -First 1
            Push-Button $b
            Wait-Window 20000 { $script:Jobs.Count -eq 0 }
            (Get-WrtpReg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay').Text | Should -Be '250'
            @(Get-WrtpChanges).Count | Should -Be 0
            @(Get-WrtpHistory)[0].Result | Should -Be 'done'
        }
        It 'names the newer change that has to be put back first' {
            $w = New-WrtpWant 'HKLM:\SOFTWARE\T' 'v' 'DWord' '1' $null
            foreach ($n in 'internet', 'change_dns') {
                $i = New-WrtpChangeItem $w
                Save-WrtpChange ([pscustomobject]@{ Id = $n; Tool = $n; Title = $n; Time = ''; Items = @($i) })
            }
            Start-Undo (Get-WrtpChange 'internet')
            Wait-Window 20000 { $script:Jobs.Count -eq 0 }
            $ui.StatusText.Text | Should -Be ((T 'PutBackNewer') -f (Get-ShownName (Get-ToolByLabel 'change_dns')))
            @(Get-WrtpChanges).Count | Should -Be 2
        }
    }
}
