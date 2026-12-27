<#
    WinRTP Laptop Test - check every part of a laptop.
    Created By Eng / Khaled Shahien

    Screen, brightness, keyboard, touchpad, touch screen, speakers,
    microphone, camera, battery, charger, ports, Wi-Fi / Bluetooth and
    storage, then a report you can save.

    -Lang en|ar   interface language
    -Page <id>    open a test directly (info, display, keyboard, ...)
#>
param(
    [ValidateSet('en', 'ar')][string]$Lang = 'en',
    [string]$Page = 'info'
)

# Modules of the Documents folder can be changed by every program, and this file runs as administrator
$env:PSModulePath = $PSHOME + '\Modules'
$ErrorActionPreference = 'Continue'
. (Join-Path (Split-Path -Parent $PSCommandPath) 'WinRTP-Core.ps1')
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

$script:Lang = $Lang
function L([string]$en, [string]$ar) { if ($script:Lang -eq 'ar') { return $ar } return $en }

# ------------------------------------------------------------------
# Tests
# ------------------------------------------------------------------
$Tests = @(
    @{ Id = 'info';       Glyph = 0xE7F8; En = 'Device summary';     Ar = 'ملخص الجهاز';             EnD = 'Model, serial number, processor, memory and the parts found in this laptop.'; ArD = 'الموديل والرقم التسلسلي والمعالج والرامات والقطع الموجودة في اللابتوب.' }
    @{ Id = 'display';    Glyph = 0xE7F4; En = 'Screen';             Ar = 'الشاشة';                  EnD = 'Full-screen colors to find dead or stuck pixels, lines and light bleed.'; ArD = 'ألوان بملء الشاشة لاكتشاف البكسلات الميتة والخطوط وتسريب الإضاءة.' }
    @{ Id = 'brightness'; Glyph = 0xE706; En = 'Brightness';         Ar = 'السطوع';                  EnD = 'Moves the screen brightness from low to high.'; ArD = 'يغير سطوع الشاشة من الأقل للأعلى.' }
    @{ Id = 'keyboard';   Glyph = 0xE765; En = 'Keyboard';           Ar = 'الكيبورد';                EnD = 'Press every key: each key turns green when it works.'; ArD = 'اضغط كل زر: كل زر سليم يتلون بالأخضر.' }
    @{ Id = 'touchpad';   Glyph = 0xEFA5; En = 'Touchpad';           Ar = 'التاتش باد';              EnD = 'Move, click, right-click, double-click and scroll inside the box.'; ArD = 'حرّك واضغط كليك يمين وشمال ودبل كليك واعمل Scroll داخل المربع.' }
    @{ Id = 'touch';      Glyph = 0xE815; En = 'Touch screen';       Ar = 'شاشة اللمس';              EnD = 'Touch every square of the screen until all of them are green.'; ArD = 'المس كل مربعات الشاشة حتى تتلون كلها بالأخضر.' }
    @{ Id = 'speakers';   Glyph = 0xE767; En = 'Speakers';           Ar = 'السماعات';                EnD = 'Plays a tone on the left, right and both speakers.'; ArD = 'يشغل نغمة على السماعة اليسرى واليمنى والاثنتين معًا.' }
    @{ Id = 'mic';        Glyph = 0xE720; En = 'Microphone';         Ar = 'المايك';                  EnD = 'Finds the microphone and opens the live level meter and the voice recorder.'; ArD = 'يكتشف المايك ويفتح مؤشر مستوى الصوت المباشر ومسجل الصوت.' }
    @{ Id = 'camera';     Glyph = 0xE722; En = 'Camera';             Ar = 'الكاميرا';                EnD = 'Finds the camera and opens it so you can see the picture.'; ArD = 'يكتشف الكاميرا ويفتحها لترى الصورة.' }
    @{ Id = 'battery';    Glyph = 0xE83F; En = 'Battery';            Ar = 'البطارية';                EnD = 'Battery health (wear), cycle count, charge and power draw.'; ArD = 'صحة البطارية (نسبة الاستهلاك) وعدد دورات الشحن والشحن الحالي والاستهلاك.' }
    @{ Id = 'charger';    Glyph = 0xEBB5; En = 'Charger';            Ar = 'الشاحن';                  EnD = 'Unplug and plug the charger to check the charger and the charging port.'; ArD = 'افصل الشاحن ثم وصّله لاختبار الشاحن ومدخل الشحن.' }
    @{ Id = 'ports';      Glyph = 0xE88E; En = 'Ports';              Ar = 'المداخل والمخارج';        EnD = 'Plug a device into each port: USB, USB-C, HDMI, SD card, network, audio jack.'; ArD = 'وصّل جهازًا في كل مدخل: USB و USB-C و HDMI وكارت SD والشبكة ومدخل السماعة.' }
    @{ Id = 'wireless';   Glyph = 0xE701; En = 'Wi-Fi & Bluetooth';  Ar = 'الواي فاي والبلوتوث';     EnD = 'Checks the wireless card, the networks it can see and Bluetooth.'; ArD = 'يفحص كارت الواي فاي والشبكات التي يراها والبلوتوث.' }
    @{ Id = 'storage';    Glyph = 0xEDA2; En = 'Storage';            Ar = 'الهارد / SSD';            EnD = 'Health, type, size and temperature of every drive.'; ArD = 'صحة ونوع وحجم ودرجة حرارة كل هارد.' }
)
$TestMap = @{}
foreach ($t in $Tests) { $TestMap[$t.Id] = $t }
$Res = @{}
$Notes = @{}
foreach ($t in $Tests) { $Res[$t.Id] = 'pending'; $Notes[$t.Id] = '' }

function TName($t) { if ($script:Lang -eq 'ar') { $t.Ar } else { $t.En } }
function TDesc($t) { if ($script:Lang -eq 'ar') { $t.ArD } else { $t.EnD } }

# ------------------------------------------------------------------
# Window
# ------------------------------------------------------------------
$Xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="WinRTP - Laptop Test" Width="1200" Height="780" MinWidth="980" MinHeight="640"
        WindowStartupLocation="CenterScreen" Background="#0E1120" FontFamily="Segoe UI" UseLayoutRounding="True">
  <Grid>
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="268"/>
      <ColumnDefinition Width="*"/>
    </Grid.ColumnDefinitions>
    <Border Grid.Column="0" Background="#12162A" BorderBrush="#1F2540" BorderThickness="0,0,1,0">
      <Grid>
        <Grid.RowDefinitions>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="*"/>
          <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>
        <StackPanel Margin="22,22,22,12">
          <TextBlock x:Name="AppTitle" FontSize="20" FontWeight="Bold" Foreground="#F2F4FB"/>
          <TextBlock x:Name="AppModel" FontSize="12.5" Foreground="#8790B0" Margin="0,4,0,0" TextTrimming="CharacterEllipsis"/>
          <Grid Margin="0,14,0,0" Height="6">
            <Border Background="#232A48" CornerRadius="3"/>
            <Border x:Name="ProgBar" Background="#34D399" CornerRadius="3" HorizontalAlignment="Left" Width="0"/>
          </Grid>
          <TextBlock x:Name="ProgText" FontSize="12" Foreground="#8790B0" Margin="0,6,0,0"/>
        </StackPanel>
        <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Hidden">
          <StackPanel x:Name="TestList" Margin="10,0,10,10"/>
        </ScrollViewer>
        <StackPanel Grid.Row="2" Margin="16,8,16,16">
          <Button x:Name="ReportBtn" Height="40" Cursor="Hand" BorderThickness="0" Foreground="White" FontSize="13.5" FontWeight="SemiBold">
            <Button.Background>
              <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                <GradientStop Color="#6D7CFF" Offset="0"/>
                <GradientStop Color="#A855F7" Offset="1"/>
              </LinearGradientBrush>
            </Button.Background>
          </Button>
          <TextBlock Text="Created By Eng / Khaled Shahien" FontSize="11" Foreground="#5D6688" Margin="0,10,0,0" HorizontalAlignment="Center"/>
        </StackPanel>
      </Grid>
    </Border>
    <Grid Grid.Column="1" Background="#0E1120">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>
      <StackPanel Margin="32,26,32,8">
        <TextBlock x:Name="PageTitle" FontSize="26" FontWeight="SemiBold" Foreground="#F2F4FB"/>
        <TextBlock x:Name="PageDesc" FontSize="13.5" Foreground="#8790B0" Margin="0,6,0,0" TextWrapping="Wrap"/>
      </StackPanel>
      <ScrollViewer x:Name="BodyScroll" Grid.Row="1" VerticalScrollBarVisibility="Auto" Margin="32,8,20,8" Padding="0,0,12,0">
        <ContentControl x:Name="Body" Focusable="False"/>
      </ScrollViewer>
      <Border Grid.Row="2" Background="#12162A" BorderBrush="#1F2540" BorderThickness="0,1,0,0" Padding="32,14">
        <DockPanel LastChildFill="True">
          <StackPanel x:Name="Footer" Orientation="Horizontal" DockPanel.Dock="Right"/>
          <TextBlock x:Name="PageState" VerticalAlignment="Center" FontSize="13.5" Foreground="#8790B0" TextWrapping="Wrap"/>
        </DockPanel>
      </Border>
    </Grid>
  </Grid>
</Window>
'@
$window = [Windows.Markup.XamlReader]::Parse($Xaml)
$ui = @{}
foreach ($n in 'AppTitle', 'AppModel', 'ProgBar', 'ProgText', 'TestList', 'ReportBtn', 'PageTitle', 'PageDesc', 'BodyScroll', 'Body', 'Footer', 'PageState') { $ui[$n] = $window.FindName($n) }
if ($script:Lang -eq 'ar') { $window.FlowDirection = 'RightToLeft' }
$window.Title = (L 'Laptop Test' 'اختبار اللابتوب') + ' - WinRTP | Created By Eng / Khaled Shahien'

$BrushConv = New-Object Windows.Media.BrushConverter
function Brush([string]$hex) { return $BrushConv.ConvertFromString($hex) }
function Thk($l, $t = $null, $r = $null, $b = $null) {
    if ($null -eq $t) { return New-Object Windows.Thickness $l }
    return New-Object Windows.Thickness $l, $t, $r, $b
}
function New-Text([string]$Text, [double]$Size = 13.5, [string]$Color = '#C9CFE6', [string]$Weight = 'Normal', [switch]$Wrap) {
    $tb = New-Object Windows.Controls.TextBlock
    $tb.Text = $Text
    $tb.FontSize = $Size
    $tb.Foreground = Brush $Color
    $tb.FontWeight = $Weight
    if ($Wrap) { $tb.TextWrapping = 'Wrap' }
    return $tb
}
function New-Glyph([int]$code, [double]$size, [string]$color) {
    $tb = New-Object Windows.Controls.TextBlock
    $tb.Text = [string][char]$code
    $tb.FontFamily = New-Object Windows.Media.FontFamily 'Segoe Fluent Icons, Segoe MDL2 Assets'
    $tb.FontSize = $size
    $tb.Foreground = Brush $color
    $tb.VerticalAlignment = 'Center'
    return $tb
}
function New-Card([double]$pad = 18) {
    $b = New-Object Windows.Controls.Border
    $b.Background = Brush '#151A30'
    $b.BorderBrush = Brush '#232A48'
    $b.BorderThickness = Thk 1
    $b.CornerRadius = New-Object Windows.CornerRadius 14
    $b.Padding = Thk $pad
    $b.Margin = Thk 0 0 0 12
    return $b
}
$BtnTemplate = @'
<ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" TargetType="Button">
  <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="10" Padding="{TemplateBinding Padding}">
    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
  </Border>
  <ControlTemplate.Triggers>
    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Opacity" Value="0.85"/></Trigger>
    <Trigger Property="IsEnabled" Value="False"><Setter TargetName="bd" Property="Opacity" Value="0.4"/></Trigger>
  </ControlTemplate.Triggers>
</ControlTemplate>
'@
function New-Btn([string]$text, [int]$glyph = 0, [string]$kind = 'normal') {
    $b = New-Object Windows.Controls.Button
    $b.Cursor = 'Hand'
    $b.Height = 38
    $b.Padding = Thk 16 0 16 0
    $b.Margin = Thk 0 0 10 0
    $b.BorderThickness = Thk 0
    $b.Focusable = $false
    switch ($kind) {
        'pass'    { $b.Background = Brush '#15803D' }
        'fail'    { $b.Background = Brush '#B91C1C' }
        'primary' { $b.Background = Brush '#5B5BD6' }
        default   { $b.Background = Brush '#232A48' }
    }
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Orientation = 'Horizontal'
    if ($glyph) { $g = New-Glyph $glyph 14 '#F2F4FB'; $g.Margin = Thk 0 0 8 0; [void]$sp.Children.Add($g) }
    $t = New-Text $text 13.5 '#F2F4FB' 'SemiBold'
    $t.VerticalAlignment = 'Center'
    [void]$sp.Children.Add($t)
    $b.Content = $sp
    $b.Template = [Windows.Markup.XamlReader]::Parse($BtnTemplate)
    return $b
}
function New-Row([string]$k, [string]$v, [string]$vc = '#E6E9F5') {
    $g = New-Object Windows.Controls.Grid
    $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = New-Object Windows.GridLength 210
    $c2 = New-Object Windows.Controls.ColumnDefinition
    $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2)
    $g.Margin = Thk 0 3 0 3
    $a = New-Text $k 13 '#8790B0'
    $b = New-Text $v 13 $vc 'SemiBold' -Wrap
    [Windows.Controls.Grid]::SetColumn($b, 1)
    [void]$g.Children.Add($a); [void]$g.Children.Add($b)
    return $g
}
function New-Stack { return (New-Object Windows.Controls.StackPanel) }
function New-HStack { $s = New-Object Windows.Controls.WrapPanel; $s.Orientation = 'Horizontal'; return $s }
function Set-Pill($b, [bool]$on) {
    $sp = $b.Child
    $b.BorderThickness = Thk 1
    if ($on) {
        $b.Background = Brush '#123526'; $b.BorderBrush = Brush '#22C55E'
        $sp.Children[0].Foreground = Brush '#34D399'; $sp.Children[1].Foreground = Brush '#D1FAE5'
    } else {
        $b.Background = Brush '#1A1F38'; $b.BorderBrush = Brush '#2A3152'
        $sp.Children[0].Foreground = Brush '#5D6688'; $sp.Children[1].Foreground = Brush '#C9CFE6'
    }
}
function New-Pill([string]$text, [bool]$on) {
    $b = New-Object Windows.Controls.Border
    $b.CornerRadius = New-Object Windows.CornerRadius 18
    $b.Padding = Thk 14 7 14 7
    $b.Margin = Thk 0 0 8 8
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Orientation = 'Horizontal'
    $g = New-Glyph 0xE73E 12 '#5D6688'
    $g.Margin = Thk 0 0 8 0
    [void]$sp.Children.Add($g)
    [void]$sp.Children.Add((New-Text $text 13 '#C9CFE6'))
    $b.Child = $sp
    Set-Pill $b $on
    return $b
}
function Format-GB([double]$b) { if ($b -le 0) { return '-' }; return ('{0:N0} GB' -f ($b / 1GB)) }

# ------------------------------------------------------------------
# Background work (keeps the window responsive)
# ------------------------------------------------------------------
$script:Jobs = New-Object System.Collections.Generic.List[object]
function Start-Bg([scriptblock]$work, [scriptblock]$done) {
    $ps = [PowerShell]::Create()
    [void]$ps.AddScript($work.ToString())
    $h = $ps.BeginInvoke()
    $script:Jobs.Add([pscustomobject]@{ Ps = $ps; H = $h; Done = $done })
}
$JobTimer = New-Object Windows.Threading.DispatcherTimer
$JobTimer.Interval = [TimeSpan]::FromMilliseconds(150)
$JobTimer.Add_Tick({
    for ($i = $script:Jobs.Count - 1; $i -ge 0; $i--) {
        $j = $script:Jobs[$i]
        if ($j.H.IsCompleted) {
            $script:Jobs.RemoveAt($i)
            $out = $null
            try { $out = $j.Ps.EndInvoke($j.H) } catch { }
            try { $j.Ps.Dispose() } catch { }
            $r = $null
            if ($out -and $out.Count -gt 0) { $r = $out[$out.Count - 1] }
            try { & $j.Done $r } catch { }
        }
    }
})
$JobTimer.Start()

# Everything the automatic pages need, collected once.
$script:Info = $null
$CollectWork = {
    $r = [ordered]@{}
    function Q($cls, $ns = 'root\cimv2') { try { return @(Get-CimInstance -ClassName $cls -Namespace $ns -ErrorAction Stop) } catch { return @() } }
    $cs = Q Win32_ComputerSystem | Select-Object -First 1
    $bios = Q Win32_BIOS | Select-Object -First 1
    $os = Q Win32_OperatingSystem | Select-Object -First 1
    $cpu = Q Win32_Processor | Select-Object -First 1
    $r.Maker = [string]$cs.Manufacturer
    $r.Model = [string]$cs.Model
    $r.Serial = [string]$bios.SerialNumber
    $r.Bios = [string]$bios.SMBIOSBIOSVersion
    $r.Cpu = ([string]$cpu.Name).Trim()
    $r.Cores = ([string]$cpu.NumberOfCores + ' / ' + [string]$cpu.NumberOfLogicalProcessors)
    $r.Ram = [double]$cs.TotalPhysicalMemory
    $r.Os = ([string]$os.Caption + ' (' + [string]$os.BuildNumber + ')')
    $vcs = Q Win32_VideoController
    $r.Gpus = @($vcs | ForEach-Object { [string]$_.Name })
    $vc = $vcs | Where-Object { $_.CurrentHorizontalResolution } | Select-Object -First 1
    $r.Res = ''
    if ($vc) { $r.Res = ([string]$vc.CurrentHorizontalResolution + ' x ' + [string]$vc.CurrentVerticalResolution + '  @ ' + [string]$vc.CurrentRefreshRate + ' Hz') }
    $pnp = Q Win32_PnPEntity
    $r.Cams = @($pnp | Where-Object { $_.PNPClass -eq 'Camera' -or $_.PNPClass -eq 'Image' } | ForEach-Object { [pscustomobject]@{ Name = [string]$_.Name; Ok = ($_.ConfigManagerErrorCode -eq 0) } })
    $r.Bt = @($pnp | Where-Object { $_.PNPClass -eq 'Bluetooth' -and $_.Name -notmatch 'Enumerator|RFCOMM|LE Generic|Device \(|Avrcp|Service' } | ForEach-Object { [pscustomobject]@{ Name = [string]$_.Name; Ok = ($_.ConfigManagerErrorCode -eq 0) } })
    $r.Bio = @($pnp | Where-Object { $_.PNPClass -eq 'Biometric' } | ForEach-Object { [string]$_.Name })
    $r.Reader = @($pnp | Where-Object { $_.Name -match 'Card Reader|SD Host|SD/MMC|Memory Card' } | ForEach-Object { [string]$_.Name })
    $r.Audio = @(Q Win32_SoundDevice | ForEach-Object { [string]$_.Name })
    # {0.0.0. is an output and {0.0.1. an input, in every language of Windows
    $r.Mics = @($pnp | Where-Object { $_.PNPClass -eq 'AudioEndpoint' -and [string]$_.PNPDeviceID -like '*{0.0.1.*' } | ForEach-Object { [string]$_.Name })
    $b = Q Win32_Battery | Select-Object -First 1
    $r.HasBattery = [bool]$b
    $r.BatName = ''
    $r.BatMaker = ''
    $r.Design = 0; $r.Full = 0; $r.Cycles = -1
    if ($b) {
        $r.BatName = [string]$b.Name
        $sd = Q BatteryStaticData 'root\wmi' | Select-Object -First 1
        $fc = Q BatteryFullChargedCapacity 'root\wmi' | Select-Object -First 1
        $cc = Q BatteryCycleCount 'root\wmi' | Select-Object -First 1
        if ($sd) { $r.Design = [double]$sd.DesignedCapacity; $r.BatMaker = [string]$sd.ManufactureName }
        if ($fc) { $r.Full = [double]$fc.FullChargedCapacity }
        if ($cc) { $r.Cycles = [int]$cc.CycleCount }
        if ($r.Design -le 0 -or $r.Full -le 0) {
            try {
                $x = Join-Path (Get-WrtpFolder 'Temp') ('battery-' + [guid]::NewGuid().ToString('N') + '.xml')
                & powercfg.exe /batteryreport /xml /output $x | Out-Null
                [xml]$doc = Get-Content -LiteralPath $x -Raw
                $bat = @($doc.BatteryReport.Batteries.Battery)[0]
                if ($bat) {
                    $r.Design = [double]$bat.DesignCapacity
                    $r.Full = [double]$bat.FullChargeCapacity
                    if ($r.Cycles -lt 0 -and $bat.CycleCount) { $r.Cycles = [int]$bat.CycleCount }
                    if (-not $r.BatMaker -and $bat.Manufacturer) { $r.BatMaker = [string]$bat.Manufacturer }
                }
                Remove-Item -LiteralPath $x -Force -ErrorAction SilentlyContinue
            } catch { }
        }
    }
    $r.Bright = -1
    $br = Q WmiMonitorBrightness 'root\wmi' | Select-Object -First 1
    if ($br) { $r.Bright = [int]$br.CurrentBrightness }
    $r.Wifi = @()
    $r.Eth = @()
    try {
        $na = @(Get-NetAdapter -Physical -ErrorAction Stop)
        $r.Wifi = @($na | Where-Object { $_.NdisPhysicalMedium -eq 9 -or $_.InterfaceDescription -match 'Wireless|Wi-?Fi|802\.11' } | ForEach-Object { [pscustomobject]@{ Name = [string]$_.InterfaceDescription; Status = [string]$_.Status } })
        $r.Eth = @($na | Where-Object { $_.NdisPhysicalMedium -eq 14 -and $_.InterfaceDescription -notmatch 'Wireless|Wi-?Fi|Bluetooth' } | ForEach-Object { [pscustomobject]@{ Name = [string]$_.InterfaceDescription; Status = [string]$_.Status } })
    } catch { }
    $r.Nets = @()
    try {
        $txt = (netsh wlan show networks) 2>$null
        $r.Nets = @($txt | Where-Object { $_ -match '^SSID \d+ : (.+)$' } | ForEach-Object { ($_ -replace '^SSID \d+ : ', '').Trim() } | Where-Object { $_ })
    } catch { }
    $r.Disks = @()
    try {
        foreach ($d in @(Get-PhysicalDisk -ErrorAction Stop)) {
            $t = $null; $w = $null
            try { $rc = $d | Get-StorageReliabilityCounter -ErrorAction Stop; $t = $rc.Temperature; $w = $rc.Wear } catch { }
            $r.Disks += [pscustomobject]@{ Name = [string]$d.FriendlyName; Media = [string]$d.MediaType; Bus = [string]$d.BusType; Size = [double]$d.Size; Health = [string]$d.HealthStatus; Temp = $t; Wear = $w }
        }
    } catch { }
    $r.Touch = $false
    try {
        Add-Type -AssemblyName PresentationCore
        foreach ($td in [Windows.Input.Tablet]::TabletDevices) { if ([string]$td.Type -eq 'Touch') { $r.Touch = $true } }
    } catch { }
    [pscustomobject]$r
}

# ------------------------------------------------------------------
# Side list and status
# ------------------------------------------------------------------
$script:Items = @{}
$script:Current = ''
$StateLook = @{
    pending = @(0xEA3A, '#5D6688')
    pass    = @(0xE73E, '#34D399')
    fail    = @(0xE711, '#F87171')
    skip    = @(0xE7BA, '#FBBF24')
    na      = @(0xE738, '#94A3B8')
    info    = @(0xE946, '#7C9CFF')
}
function Get-StateText([string]$s) {
    switch ($s) {
        'pass' { return (L 'Works' 'يعمل') }
        'fail' { return (L 'Problem' 'به مشكلة') }
        'skip' { return (L 'Skipped' 'تم التخطي') }
        'na'   { return (L 'Not present' 'غير موجود') }
        'info' { return (L 'Checked' 'تم الفحص') }
        default { return (L 'Not tested' 'لم يُختبر') }
    }
}
function Update-Progress {
    $done = @($Tests | Where-Object { $Res[$_.Id] -ne 'pending' }).Count
    $ui.ProgText.Text = (L '{0} of {1} tests done' 'تم {0} من {1} اختبار') -f $done, $Tests.Count
    $ui.ProgBar.Width = [math]::Round(224 * $done / $Tests.Count)
}
function Set-Result([string]$id, [string]$state, [string]$note = $null) {
    $Res[$id] = $state
    if ($null -ne $note -and $note -ne '') { $Notes[$id] = $note }
    $it = $script:Items[$id]
    if ($it) {
        $lk = $StateLook[$state]
        $it.Dot.Text = [string][char]$lk[0]
        $it.Dot.Foreground = Brush $lk[1]
    }
    if ($id -eq $script:Current) {
        $ui.PageState.Text = (L 'Result: ' 'النتيجة: ') + (Get-StateText $state)
        $ui.PageState.Foreground = Brush $StateLook[$state][1]
    }
    Update-Progress
}
$SideTemplate = @'
<ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" TargetType="Button">
  <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="10" Padding="12,0">
    <ContentPresenter VerticalAlignment="Center" HorizontalAlignment="Stretch"/>
  </Border>
  <ControlTemplate.Triggers>
    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Opacity" Value="0.85"/></Trigger>
  </ControlTemplate.Triggers>
</ControlTemplate>
'@
function Add-SideItem($t) {
    $b = New-Object Windows.Controls.Button
    $b.Tag = $t.Id
    $b.Cursor = 'Hand'
    $b.Height = 36
    $b.Margin = Thk 0 1 0 1
    $b.Focusable = $false
    $b.HorizontalContentAlignment = 'Stretch'
    $b.Background = Brush '#00000000'
    $b.BorderThickness = Thk 0
    $b.Template = [Windows.Markup.XamlReader]::Parse($SideTemplate)
    $dp = New-Object Windows.Controls.DockPanel
    $dot = New-Glyph 0xEA3A 14 '#5D6688'
    [Windows.Controls.DockPanel]::SetDock($dot, 'Right')
    [void]$dp.Children.Add($dot)
    $g = New-Glyph $t.Glyph 15 '#9DB0FF'
    $g.Margin = Thk 0 0 12 0
    [void]$dp.Children.Add($g)
    $lbl = New-Text (TName $t) 13.5 '#C9CFE6'
    $lbl.VerticalAlignment = 'Center'
    [void]$dp.Children.Add($lbl)
    $b.Content = $dp
    $b.Add_Click({ Show-Test $this.Tag })
    [void]$ui.TestList.Children.Add($b)
    $script:Items[$t.Id] = @{ Btn = $b; Dot = $dot; Label = $lbl }
}
foreach ($t in $Tests) { Add-SideItem $t }

function Set-Footer([bool]$manual) {
    $ui.Footer.Children.Clear()
    if ($manual) {
        $s = New-Btn (L 'Skip' 'تخطي') 0 'normal'
        $s.Add_Click({ if ($Res[$script:Current] -eq 'pending') { Set-Result $script:Current 'skip' }; Show-NextTest })
        $f = New-Btn (L 'Not working' 'لا يعمل') 0xE711 'fail'
        $f.Add_Click({ Set-Result $script:Current 'fail'; Show-NextTest })
        $p = New-Btn (L 'Works' 'يعمل') 0xE73E 'pass'
        $p.Add_Click({ Set-Result $script:Current 'pass'; Show-NextTest })
        [void]$ui.Footer.Children.Add($s); [void]$ui.Footer.Children.Add($f); [void]$ui.Footer.Children.Add($p)
    } else {
        $n = New-Btn (L 'Next' 'التالي') 0 'primary'
        $n.Add_Click({ Show-NextTest })
        [void]$ui.Footer.Children.Add($n)
    }
}
function Show-NextTest {
    $ids = @($Tests | ForEach-Object { $_.Id })
    $i = [array]::IndexOf($ids, $script:Current)
    if ($i -ge 0 -and $i -lt $ids.Count - 1) { Show-Test $ids[$i + 1] } else { Show-Report }
}

# ------------------------------------------------------------------
# Pages
# ------------------------------------------------------------------
$script:PageTimer = $null
function Stop-PageTimer { if ($script:PageTimer) { $script:PageTimer.Stop(); $script:PageTimer = $null } }
function Start-PageTimer([int]$ms, [scriptblock]$tick) {
    Stop-PageTimer
    $t = New-Object Windows.Threading.DispatcherTimer
    $t.Interval = [TimeSpan]::FromMilliseconds($ms)
    $t.Add_Tick($tick)
    $t.Start()
    $script:PageTimer = $t
}
function Show-Loading {
    $s = New-Stack
    [void]$s.Children.Add((New-Text (L 'Reading the hardware, one moment...' 'جاري قراءة مكونات الجهاز، لحظة واحدة...') 14 '#8790B0'))
    $ui.Body.Content = $s
}

function Show-Test([string]$id) {
    Stop-PageTimer
    $script:Current = $id
    $t = $TestMap[$id]
    foreach ($k in $script:Items.Keys) {
        $it = $script:Items[$k]
        if ($k -eq $id) { $it.Btn.Background = Brush '#232A4D'; $it.Label.Foreground = Brush '#FFFFFF' }
        else { $it.Btn.Background = Brush '#00000000'; $it.Label.Foreground = Brush '#C9CFE6' }
    }
    $ui.PageTitle.Text = TName $t
    $ui.PageDesc.Text = TDesc $t
    $ui.BodyScroll.ScrollToTop()
    $manual = @('display', 'brightness', 'keyboard', 'touchpad', 'touch', 'speakers', 'mic', 'camera', 'charger', 'ports') -contains $id
    Set-Footer $manual
    Set-Result $id $Res[$id]
    if (-not $script:Info -and @('info', 'brightness', 'touch', 'camera', 'mic', 'battery', 'wireless', 'storage', 'display') -contains $id) { Show-Loading; return }
    & ('Show-Page-' + $id)
    [void]$window.Focus()
}

# --- Device summary
function Show-Page-info {
    $i = $script:Info
    $s = New-Stack
    $c = New-Card
    $cs = New-Stack
    [void]$cs.Children.Add((New-Row (L 'Maker' 'الشركة') $i.Maker))
    [void]$cs.Children.Add((New-Row (L 'Model' 'الموديل') $i.Model))
    [void]$cs.Children.Add((New-Row (L 'Serial number' 'الرقم التسلسلي') $i.Serial))
    [void]$cs.Children.Add((New-Row 'BIOS' $i.Bios))
    [void]$cs.Children.Add((New-Row (L 'Processor' 'المعالج') $i.Cpu))
    [void]$cs.Children.Add((New-Row (L 'Cores / threads' 'الأنوية / المسارات') $i.Cores))
    [void]$cs.Children.Add((New-Row (L 'Memory (RAM)' 'الرامات') ('{0:N1} GB' -f ($i.Ram / 1GB))))
    [void]$cs.Children.Add((New-Row (L 'Graphics' 'كارت الشاشة') ($i.Gpus -join ' + ')))
    foreach ($d in $i.Disks) { [void]$cs.Children.Add((New-Row (L 'Drive' 'الهارد') ($d.Name + '   ' + (Format-GB $d.Size) + '   ' + $d.Media))) }
    [void]$cs.Children.Add((New-Row 'Windows' $i.Os))
    $c.Child = $cs
    [void]$s.Children.Add($c)

    $c2 = New-Card
    $p = New-Stack
    [void]$p.Children.Add((New-Text (L 'Parts found in this laptop' 'القطع الموجودة في اللابتوب') 15 '#F2F4FB' 'SemiBold'))
    $w = New-HStack
    $w.Margin = Thk 0 12 0 4
    $parts = @(
        @((L 'Camera' 'كاميرا'), ($i.Cams.Count -gt 0)),
        @((L 'Microphone' 'مايك'), ($i.Mics.Count -gt 0)),
        @((L 'Sound card' 'كارت صوت'), ($i.Audio.Count -gt 0)),
        @('Wi-Fi', ($i.Wifi.Count -gt 0)),
        @((L 'Bluetooth' 'بلوتوث'), ($i.Bt.Count -gt 0)),
        @((L 'Battery' 'بطارية'), $i.HasBattery),
        @((L 'Touch screen' 'شاشة لمس'), $i.Touch),
        @((L 'Fingerprint' 'بصمة'), ($i.Bio.Count -gt 0)),
        @((L 'SD card reader' 'قارئ كروت SD'), ($i.Reader.Count -gt 0)),
        @((L 'Network port' 'مدخل شبكة'), ($i.Eth.Count -gt 0))
    )
    foreach ($x in $parts) { [void]$w.Children.Add((New-Pill $x[0] ([bool]$x[1]))) }
    [void]$p.Children.Add($w)
    [void]$p.Children.Add((New-Text (L 'Green = found. A part that is not found is either not in this model or has no driver.' 'الأخضر = موجود. القطعة غير الموجودة إما غير موجودة في هذا الموديل أو ليس لها تعريف.') 12 '#6F7896' -Wrap))
    $c2.Child = $p
    [void]$s.Children.Add($c2)
    $ui.Body.Content = $s
    if ($Res['info'] -eq 'pending') { Set-Result 'info' 'info' ($ui.AppModel.Text + ', S/N ' + $i.Serial) }
}

# --- Screen
$script:DisplayColors = @('#000000', '#FFFFFF', '#FF0000', '#00FF00', '#0000FF', '#808080', 'grad')
function Step-Color($win) {
    $n = [int]$win.Tag + 1
    if ($n -ge $script:DisplayColors.Count) { $win.Close(); return }
    $win.Tag = $n
    $win.Content.Children.Clear()
    $col = $script:DisplayColors[$n]
    if ($col -eq 'grad') {
        $lg = New-Object Windows.Media.LinearGradientBrush
        $lg.StartPoint = New-Object Windows.Point 0, 0
        $lg.EndPoint = New-Object Windows.Point 1, 0
        $lg.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.Colors]::Black), 0))
        $lg.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.Colors]::White), 1))
        $win.Background = $lg
    } else { $win.Background = Brush $col }
}
function Start-ColorTest {
    $w = New-Object Windows.Window
    $w.WindowStyle = 'None'; $w.ResizeMode = 'NoResize'; $w.Topmost = $true
    $w.WindowState = 'Maximized'
    $w.Background = Brush '#000000'
    $hint = New-Text (L 'Click or press Space for the next color.  Look for dots, lines or bright edges.  Esc = exit' 'اضغط كليك أو Space للون التالي. ابحث عن نقاط أو خطوط أو إضاءة على الحواف. Esc = خروج') 20 '#9CA3AF'
    $hint.HorizontalAlignment = 'Center'; $hint.VerticalAlignment = 'Center'
    $grid = New-Object Windows.Controls.Grid
    [void]$grid.Children.Add($hint)
    $w.Content = $grid
    $w.Tag = 0
    $w.Add_MouseDown({ Step-Color $this })
    $w.Add_KeyDown({ if ($_.Key -eq 'Escape') { $this.Close() } else { Step-Color $this } })
    $w.Add_ContentRendered({ $this.Cursor = [Windows.Input.Cursors]::None })
    [void]$w.ShowDialog()
}
function Show-Page-display {
    $s = New-Stack
    $c = New-Card
    $cs = New-Stack
    [void]$cs.Children.Add((New-Row (L 'Resolution' 'الدقة') $script:Info.Res))
    [void]$cs.Children.Add((New-Row (L 'Screens connected' 'الشاشات المتصلة') ([string][System.Windows.Forms.Screen]::AllScreens.Count)))
    $c.Child = $cs
    [void]$s.Children.Add($c)
    $c2 = New-Card
    $p = New-Stack
    [void]$p.Children.Add((New-Text (L 'The screen fills with black, white, red, green, blue, gray and a gradient. On each color look for:' 'الشاشة هتتملي بالأسود والأبيض والأحمر والأخضر والأزرق والرمادي ثم تدرج. في كل لون ابحث عن:') 13.5 '#C9CFE6' -Wrap))
    foreach ($x in @((L '- Dots that stay black or stay colored (dead / stuck pixels)' '- نقاط ثابتة سوداء أو ملونة (بكسل ميت أو عالق)'), (L '- Lines, stains or uneven colors' '- خطوط أو بقع أو ألوان غير متساوية'), (L '- Light leaking from the edges on the black screen' '- إضاءة تتسرب من الحواف على الشاشة السوداء'))) {
        $tx = New-Text $x 13.5 '#8790B0' -Wrap; $tx.Margin = Thk 0 4 0 0; [void]$p.Children.Add($tx)
    }
    $b = New-Btn (L 'Start the color test' 'ابدأ اختبار الألوان') 0xE768 'primary'
    $b.Margin = Thk 0 16 0 0
    $b.HorizontalAlignment = 'Left'
    $b.Add_Click({ Start-ColorTest })
    [void]$p.Children.Add($b)
    $c2.Child = $p
    [void]$s.Children.Add($c2)
    $ui.Body.Content = $s
}

# --- Brightness
function Set-Brightness([int]$v) {
    try {
        $m = Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorBrightnessMethods -ErrorAction Stop | Select-Object -First 1
        [void](Invoke-CimMethod -InputObject $m -MethodName WmiSetBrightness -Arguments @{ Timeout = [uint32]0; Brightness = [byte]$v } -ErrorAction Stop)
    } catch { }
}
function Show-Page-brightness {
    $s = New-Stack
    $c = New-Card
    $p = New-Stack
    if ($script:Info.Bright -lt 0) {
        [void]$p.Children.Add((New-Text (L 'Windows cannot control the brightness of this screen. Use the brightness keys (Fn + F-keys) and check that the screen gets darker and brighter.' 'ويندوز لا يستطيع التحكم في سطوع هذه الشاشة. استخدم أزرار السطوع (Fn + أزرار F) وتأكد أن الشاشة تغمق وتنور.') 13.5 '#C9CFE6' -Wrap))
    } else {
        $script:BrightStart = $script:Info.Bright
        [void]$p.Children.Add((New-Text ((L 'Current brightness: {0}%' 'السطوع الحالي: {0}%') -f $script:Info.Bright) 14 '#F2F4FB' 'SemiBold'))
        $sl = New-Object Windows.Controls.Slider
        $sl.Minimum = 0; $sl.Maximum = 100; $sl.Value = $script:Info.Bright
        $sl.Margin = Thk 0 16 0 8
        $sl.Width = 420
        $sl.HorizontalAlignment = 'Left'
        $sl.FlowDirection = 'LeftToRight'
        $sl.IsMoveToPointEnabled = $true
        $sl.Add_ValueChanged({ Set-Brightness ([int]$this.Value) })
        [void]$p.Children.Add($sl)
        $auto = New-Btn (L 'Run low to high' 'تشغيل من الأقل للأعلى') 0xE768 'primary'
        $auto.HorizontalAlignment = 'Left'
        $auto.Add_Click({
            $script:BrightStep = 0
            Start-PageTimer 120 {
                $script:BrightStep += 5
                if ($script:BrightStep -gt 200) { Stop-PageTimer; Set-Brightness $script:BrightStart; return }
                $v = $script:BrightStep
                if ($v -gt 100) { $v = 200 - $v }
                Set-Brightness $v
            }
        })
        [void]$p.Children.Add($auto)
        $tx = New-Text (L 'Also try the brightness keys on the keyboard.' 'جرب أيضًا أزرار السطوع على الكيبورد.') 12.5 '#6F7896'
        $tx.Margin = Thk 0 12 0 0
        [void]$p.Children.Add($tx)
    }
    $c.Child = $p
    [void]$s.Children.Add($c)
    $ui.Body.Content = $s
}

# --- Keyboard
$KbRows = @(
    @(@('Esc', 'Escape', 1), @('F1', 'F1', 1), @('F2', 'F2', 1), @('F3', 'F3', 1), @('F4', 'F4', 1), @('F5', 'F5', 1), @('F6', 'F6', 1), @('F7', 'F7', 1), @('F8', 'F8', 1), @('F9', 'F9', 1), @('F10', 'F10', 1), @('F11', 'F11', 1), @('F12', 'F12', 1), @('PrtSc', 'Snapshot', 1), @('Del', 'Delete', 1)),
    @(@('`', 'Oem3', 1), @('1', 'D1', 1), @('2', 'D2', 1), @('3', 'D3', 1), @('4', 'D4', 1), @('5', 'D5', 1), @('6', 'D6', 1), @('7', 'D7', 1), @('8', 'D8', 1), @('9', 'D9', 1), @('0', 'D0', 1), @('-', 'OemMinus', 1), @('=', 'OemPlus', 1), @('Backspace', 'Back', 2)),
    @(@('Tab', 'Tab', 1.5), @('Q', 'Q', 1), @('W', 'W', 1), @('E', 'E', 1), @('R', 'R', 1), @('T', 'T', 1), @('Y', 'Y', 1), @('U', 'U', 1), @('I', 'I', 1), @('O', 'O', 1), @('P', 'P', 1), @('[', 'OemOpenBrackets', 1), @(']', 'Oem6', 1), @('\', 'Oem5', 1.5)),
    @(@('Caps', 'Capital', 1.75), @('A', 'A', 1), @('S', 'S', 1), @('D', 'D', 1), @('F', 'F', 1), @('G', 'G', 1), @('H', 'H', 1), @('J', 'J', 1), @('K', 'K', 1), @('L', 'L', 1), @(';', 'Oem1', 1), @("'", 'OemQuotes', 1), @('Enter', 'Return', 2.25)),
    @(@('Shift', 'LeftShift', 2.25), @('Z', 'Z', 1), @('X', 'X', 1), @('C', 'C', 1), @('V', 'V', 1), @('B', 'B', 1), @('N', 'N', 1), @('M', 'M', 1), @(',', 'OemComma', 1), @('.', 'OemPeriod', 1), @('/', 'OemQuestion', 1), @('Shift', 'RightShift', 2.75)),
    @(@('Ctrl', 'LeftCtrl', 1.5), @('Win', 'LWin', 1.25), @('Alt', 'LeftAlt', 1.25), @('Space', 'Space', 5.5), @('Alt', 'RightAlt', 1.25), @('Menu', 'Apps', 1), @('Ctrl', 'RightCtrl', 1.5), @([string][char]0x2190, 'Left', 1), @([string][char]0x2191, 'Up', 1), @([string][char]0x2193, 'Down', 1), @([string][char]0x2192, 'Right', 1)),
    @(@('Ins', 'Insert', 1.25), @('Home', 'Home', 1.25), @('End', 'End', 1.25), @('PgUp', 'PageUp', 1.25), @('PgDn', 'Next', 1.25), @('NumLk', 'NumLock', 1.25))
)
$script:KeyCells = @{}
$script:KeysSeen = @{}
$script:KbCount = $null
function Show-Page-keyboard {
    $script:KeyCells = @{}
    $s = New-Stack
    $c = New-Card 16
    $kb = New-Stack
    $kb.FlowDirection = 'LeftToRight'
    $kb.HorizontalAlignment = 'Left'
    $unit = 46
    foreach ($row in $KbRows) {
        $rp = New-Object Windows.Controls.StackPanel
        $rp.Orientation = 'Horizontal'
        $rp.Margin = Thk 0 0 0 5
        foreach ($k in $row) {
            $b = New-Object Windows.Controls.Border
            $b.Width = [math]::Round($unit * [double]$k[2]) - 5
            $b.Height = 42
            $b.Margin = Thk 0 0 5 0
            $b.CornerRadius = New-Object Windows.CornerRadius 7
            $b.BorderThickness = Thk 1
            $tx = New-Text $k[0] 12.5 '#C9CFE6' 'SemiBold'
            $tx.HorizontalAlignment = 'Center'; $tx.VerticalAlignment = 'Center'
            $b.Child = $tx
            $name = [string]$k[1]
            if (-not $script:KeyCells.ContainsKey($name)) { $script:KeyCells[$name] = New-Object System.Collections.ArrayList }
            [void]$script:KeyCells[$name].Add($b)
            if ($script:KeysSeen.ContainsKey($name)) { $b.Background = Brush '#15803D'; $b.BorderBrush = Brush '#22C55E' }
            else { $b.Background = Brush '#1A1F38'; $b.BorderBrush = Brush '#2A3152' }
            [void]$rp.Children.Add($b)
        }
        [void]$kb.Children.Add($rp)
    }
    $c.Child = $kb
    [void]$s.Children.Add($c)
    $script:KbCount = New-Text '' 14 '#F2F4FB' 'SemiBold'
    [void]$s.Children.Add($script:KbCount)
    $tip = New-Text (L 'The Fn key and media keys (volume, brightness) do their own job and are not shown here. Click "Reset" to start again.' 'زر Fn وأزرار الوسائط (الصوت والسطوع) تعمل وظيفتها ولا تظهر هنا. اضغط "إعادة" للبدء من جديد.') 12.5 '#6F7896' -Wrap
    $tip.Margin = Thk 0 8 0 10
    [void]$s.Children.Add($tip)
    $r = New-Btn (L 'Reset' 'إعادة') 0xE72C
    $r.HorizontalAlignment = 'Left'
    $r.Add_Click({ $script:KeysSeen = @{}; Show-Page-keyboard })
    [void]$s.Children.Add($r)
    $ui.Body.Content = $s
    Update-KbCount
}
function Update-KbCount {
    if (-not $script:KbCount) { return }
    $total = $script:KeyCells.Count
    $hit = @($script:KeyCells.Keys | Where-Object { $script:KeysSeen.ContainsKey($_) }).Count
    $script:KbCount.Text = (L 'Keys working: {0} of {1}' 'الأزرار السليمة: {0} من {1}') -f $hit, $total
    if ($total -gt 0 -and $hit -eq $total -and $Res['keyboard'] -eq 'pending') { Set-Result 'keyboard' 'pass' ((L 'All {0} keys work' 'كل الأزرار ({0}) تعمل') -f $total) }
}
function Register-Key([string]$name) {
    if (-not $name -or $name -eq 'None') { return }
    $script:KeysSeen[$name] = $true
    if ($script:KeyCells.ContainsKey($name)) {
        foreach ($b in $script:KeyCells[$name]) { $b.Background = Brush '#15803D'; $b.BorderBrush = Brush '#22C55E' }
    }
    Update-KbCount
}
$window.Add_PreviewKeyDown({
    if ($script:Current -ne 'keyboard') { return }
    $k = $_.Key
    if ($k -eq 'System') { $k = $_.SystemKey }
    if ($k -eq 'ImeProcessed') { $k = $_.ImeProcessedKey }
    Register-Key ([string]$k)
    $_.Handled = $true
})
$window.Add_PreviewKeyUp({
    if ($script:Current -ne 'keyboard') { return }
    $k = $_.Key
    if ($k -eq 'System') { $k = $_.SystemKey }
    if ([string]$k -eq 'Snapshot' -or [string]$k -eq 'RWin') { Register-Key ([string]$k) }
    $_.Handled = $true
})

# --- Touchpad
$script:TpDone = @{}
$script:TpPills = @{}
function Set-TpMark([string]$k) {
    if ($script:TpDone.ContainsKey($k)) { return }
    $script:TpDone[$k] = $true
    if ($script:TpPills[$k]) { Set-Pill $script:TpPills[$k] $true }
    $need = @('move', 'left', 'right', 'double', 'up', 'down')
    if (@($need | Where-Object { -not $script:TpDone.ContainsKey($_) }).Count -eq 0 -and $Res['touchpad'] -eq 'pending') { Set-Result 'touchpad' 'pass' (L 'Move, clicks and scroll work' 'التحريك والكليك والـ Scroll تعمل') }
}
function Show-Page-touchpad {
    $script:TpDone = @{}
    $script:TpPills = @{}
    $s = New-Stack
    $pills = New-HStack
    foreach ($x in @(@('move', (L 'Move' 'تحريك')), @('left', (L 'Left click' 'كليك شمال')), @('right', (L 'Right click' 'كليك يمين')), @('double', (L 'Double click' 'دبل كليك')), @('up', (L 'Scroll up' 'Scroll لأعلى')), @('down', (L 'Scroll down' 'Scroll لأسفل')), @('middle', (L 'Middle / 3-finger tap (optional)' 'الزر الأوسط / 3 أصابع (اختياري)')))) {
        $p = New-Pill $x[1] $false
        $script:TpPills[$x[0]] = $p
        [void]$pills.Children.Add($p)
    }
    [void]$s.Children.Add($pills)
    $bd = New-Object Windows.Controls.Border
    $bd.Height = 380
    $bd.CornerRadius = New-Object Windows.CornerRadius 14
    $bd.BorderBrush = Brush '#2A3152'; $bd.BorderThickness = Thk 2
    $bd.Background = Brush '#11152A'
    $bd.Margin = Thk 0 6 0 0
    $cv = New-Object Windows.Controls.Canvas
    $cv.Background = Brush '#11152A'
    $cv.ClipToBounds = $true
    $hint = New-Text (L 'Use the touchpad inside this box' 'استخدم التاتش باد داخل هذا المربع') 15 '#3D4670'
    [Windows.Controls.Canvas]::SetLeft($hint, 24); [Windows.Controls.Canvas]::SetTop($hint, 20)
    [void]$cv.Children.Add($hint)
    $pl = New-Object Windows.Shapes.Polyline
    $pl.Stroke = Brush '#7C9CFF'; $pl.StrokeThickness = 3
    [void]$cv.Children.Add($pl)
    $script:TpLine = $pl
    $bd.Child = $cv
    $cv.Add_MouseMove({
        $pts = $script:TpLine.Points
        if ($pts.Count -gt 1500) { $pts.RemoveAt(0) }
        $pts.Add($_.GetPosition($this))
        if ($pts.Count -gt 40) { Set-TpMark 'move' }
    })
    $cv.Add_MouseDown({
        switch ([string]$_.ChangedButton) {
            'Left'   { Set-TpMark 'left'; if ($_.ClickCount -ge 2) { Set-TpMark 'double' } }
            'Right'  { Set-TpMark 'right' }
            'Middle' { Set-TpMark 'middle' }
        }
        $_.Handled = $true
    })
    $cv.Add_MouseWheel({ if ($_.Delta -gt 0) { Set-TpMark 'up' } else { Set-TpMark 'down' }; $_.Handled = $true })
    [void]$s.Children.Add($bd)
    $ui.Body.Content = $s
}

# --- Touch screen
function Test-TouchCell($win, $pos) {
    $cw = $win.ActualWidth / $script:TouchCols
    $ch = $win.ActualHeight / $script:TouchRows
    $cx = [math]::Floor($pos.X / $cw); $cy = [math]::Floor($pos.Y / $ch)
    if ($cx -lt 0 -or $cy -lt 0 -or $cx -ge $script:TouchCols -or $cy -ge $script:TouchRows) { return }
    $cell = $script:TouchCells[[int]($cy * $script:TouchCols + $cx)]
    if (-not $cell.Tag) { $cell.Tag = $true; $cell.Background = Brush '#15803D' }
    $left = @($script:TouchCells | Where-Object { -not $_.Tag }).Count
    $script:TouchInfo.Text = (L '{0} squares left   -   fingers at once: {1}' 'متبقي {0} مربع   -   أقصى عدد أصابع معًا: {1}') -f $left, $script:TouchMax
}
function Start-TouchTest {
    $script:TouchCols = 10; $script:TouchRows = 6
    $script:TouchMax = 0; $script:TouchNow = 0
    $w = New-Object Windows.Window
    $w.WindowStyle = 'None'; $w.ResizeMode = 'NoResize'; $w.Topmost = $true; $w.WindowState = 'Maximized'
    $w.Background = Brush '#0B0E1A'
    $root = New-Object Windows.Controls.Grid
    $ug = New-Object Windows.Controls.Primitives.UniformGrid
    $ug.Rows = $script:TouchRows; $ug.Columns = $script:TouchCols
    $script:TouchCells = @()
    for ($i = 0; $i -lt $script:TouchRows * $script:TouchCols; $i++) {
        $b = New-Object Windows.Controls.Border
        $b.Background = Brush '#1A1F38'; $b.BorderBrush = Brush '#0B0E1A'; $b.BorderThickness = Thk 2
        $b.Tag = $false
        [void]$ug.Children.Add($b)
        $script:TouchCells += $b
    }
    [void]$root.Children.Add($ug)
    $info = New-Text (L 'Touch every square. Esc or the X button = finish' 'المس كل المربعات. Esc أو زر X = إنهاء') 18 '#C9CFE6' 'SemiBold'
    $info.HorizontalAlignment = 'Center'; $info.VerticalAlignment = 'Center'; $info.IsHitTestVisible = $false
    [void]$root.Children.Add($info)
    $script:TouchInfo = $info
    $x = New-Object Windows.Controls.Button
    $x.Content = 'X'; $x.Width = 64; $x.Height = 64; $x.FontSize = 24
    $x.HorizontalAlignment = 'Right'; $x.VerticalAlignment = 'Top'; $x.Margin = Thk 0 16 16 0
    $x.Background = Brush '#B91C1C'; $x.Foreground = Brush '#FFFFFF'
    $x.Add_Click({ [Windows.Window]::GetWindow($this).Close() })
    [void]$root.Children.Add($x)
    $w.Content = $root
    $w.Add_TouchDown({ $script:TouchNow++; if ($script:TouchNow -gt $script:TouchMax) { $script:TouchMax = $script:TouchNow }; Test-TouchCell $this ($_.GetTouchPoint($this).Position) })
    $w.Add_TouchMove({ Test-TouchCell $this ($_.GetTouchPoint($this).Position) })
    $w.Add_TouchUp({ if ($script:TouchNow -gt 0) { $script:TouchNow-- } })
    $w.Add_KeyDown({ if ($_.Key -eq 'Escape') { $this.Close() } })
    [void]$w.ShowDialog()
    $left = @($script:TouchCells | Where-Object { -not $_.Tag }).Count
    $total = $script:TouchCells.Count
    $note = (L '{0} of {1} squares responded, up to {2} fingers at once' 'استجاب {0} من {1} مربع، وحتى {2} أصابع معًا') -f ($total - $left), $total, $script:TouchMax
    if ($left -eq 0) { Set-Result 'touch' 'pass' $note } elseif ($left -lt $total) { Set-Result 'touch' 'fail' $note } else { $Notes['touch'] = $note }
    Show-Page-touch
}
function Show-Page-touch {
    $s = New-Stack
    $c = New-Card
    $p = New-Stack
    if (-not $script:Info.Touch) {
        [void]$p.Children.Add((New-Text (L 'No touch screen was found on this laptop.' 'لم يتم العثور على شاشة لمس في هذا اللابتوب.') 14 '#F2F4FB' 'SemiBold'))
        $t2 = New-Text (L 'If the laptop should have one, its touch driver may be missing: check the Driver Center.' 'لو اللابتوب المفروض فيه شاشة لمس، فقد يكون تعريفها ناقصًا: راجع مركز التعريفات.') 13 '#8790B0' -Wrap
        $t2.Margin = Thk 0 6 0 0
        [void]$p.Children.Add($t2)
        if ($Res['touch'] -eq 'pending') { Set-Result 'touch' 'na' }
    } else {
        [void]$p.Children.Add((New-Text (L 'Touch screen found. The test covers the screen with squares: touch them all, also near the edges, and try several fingers at once.' 'تم العثور على شاشة لمس. الاختبار يغطي الشاشة بمربعات: المسها كلها حتى عند الحواف، وجرب عدة أصابع معًا.') 13.5 '#C9CFE6' -Wrap))
        if ($Notes['touch']) { $n = New-Text $Notes['touch'] 13.5 '#F2F4FB' 'SemiBold'; $n.Margin = Thk 0 10 0 0; [void]$p.Children.Add($n) }
        $b = New-Btn (L 'Start the touch test' 'ابدأ اختبار اللمس') 0xE768 'primary'
        $b.Margin = Thk 0 16 0 0; $b.HorizontalAlignment = 'Left'
        $b.Add_Click({ Start-TouchTest })
        [void]$p.Children.Add($b)
    }
    $c.Child = $p
    [void]$s.Children.Add($c)
    $ui.Body.Content = $s
}

# --- Speakers (tones are generated here, nothing is downloaded)
function New-ToneWav([double[]]$freqs, [int]$ms, [double]$left, [double]$right, [switch]$Sweep) {
    $rate = 44100
    $n = [int]($rate * $ms / 1000)
    $mem = New-Object IO.MemoryStream
    $bw = New-Object IO.BinaryWriter $mem
    $data = $n * 4
    $bw.Write([Text.Encoding]::ASCII.GetBytes('RIFF')); $bw.Write([int](36 + $data)); $bw.Write([Text.Encoding]::ASCII.GetBytes('WAVE'))
    $bw.Write([Text.Encoding]::ASCII.GetBytes('fmt ')); $bw.Write([int]16); $bw.Write([int16]1); $bw.Write([int16]2)
    $bw.Write([int]$rate); $bw.Write([int]($rate * 4)); $bw.Write([int16]4); $bw.Write([int16]16)
    $bw.Write([Text.Encoding]::ASCII.GetBytes('data')); $bw.Write([int]$data)
    $fade = [int]($rate * 0.02)
    $phase = 0.0
    $two = 2 * [math]::PI
    for ($i = 0; $i -lt $n; $i++) {
        $env = 1.0
        if ($i -lt $fade) { $env = $i / $fade } elseif ($i -gt $n - $fade) { $env = ($n - $i) / $fade }
        if ($Sweep) {
            $f = 150 * [math]::Pow(8000 / 150, $i / $n)
            $phase += $two * $f / $rate
            $v = [math]::Sin($phase)
        } else {
            $v = 0.0
            foreach ($f in $freqs) { $v += [math]::Sin($two * $f * $i / $rate) }
            $v = $v / $freqs.Count
        }
        $v = $v * 0.6 * $env * 32767
        $bw.Write([int16]($v * $left)); $bw.Write([int16]($v * $right))
    }
    $bw.Flush()
    $mem.Position = 0
    return $mem
}
$script:Tones = @{}
function Start-Tone([string]$kind) {
    try {
        if ($script:Player) { $script:Player.Stop() }
        if (-not $script:Tones.ContainsKey($kind)) {
            switch ($kind) {
                'left'  { $script:Tones[$kind] = (New-ToneWav @(523.25, 659.25, 783.99) 1500 1 0).ToArray() }
                'right' { $script:Tones[$kind] = (New-ToneWav @(523.25, 659.25, 783.99) 1500 0 1).ToArray() }
                'both'  { $script:Tones[$kind] = (New-ToneWav @(440, 554.37, 659.25) 1500 1 1).ToArray() }
                'sweep' { $script:Tones[$kind] = (New-ToneWav @(0) 5000 1 1 -Sweep).ToArray() }
                'bass'  { $script:Tones[$kind] = (New-ToneWav @(60, 80) 2500 1 1).ToArray() }
            }
        }
        $script:Player = New-Object System.Media.SoundPlayer (New-Object IO.MemoryStream (, $script:Tones[$kind]))
        $script:Player.Play()
    } catch { }
}
function Show-Page-speakers {
    $s = New-Stack
    $c = New-Card
    $p = New-Stack
    [void]$p.Children.Add((New-Text (L 'Turn the volume up, then play each sound. The left sound must come only from the left speaker and the right sound only from the right one. Listen for crackling or buzzing.' 'ارفع الصوت ثم شغل كل نغمة. نغمة اليسار لازم تطلع من السماعة اليسرى فقط ونغمة اليمين من اليمنى فقط. انتبه لأي تقطيع أو خشخشة.') 13.5 '#C9CFE6' -Wrap))
    $hs = New-HStack
    $hs.Margin = Thk 0 16 0 0
    $hs.FlowDirection = 'LeftToRight'
    foreach ($x in @(@('left', (L 'Left speaker' 'السماعة اليسرى')), @('both', (L 'Both' 'الاثنتين')), @('right', (L 'Right speaker' 'السماعة اليمنى')), @('sweep', (L 'Low to high sweep' 'من الغليظ للحاد')), @('bass', (L 'Bass' 'صوت غليظ')))) {
        $b = New-Btn $x[1] 0xE767 'primary'
        $b.Tag = $x[0]
        $b.Margin = Thk 0 0 10 10
        $b.Add_Click({ Start-Tone $this.Tag })
        [void]$hs.Children.Add($b)
    }
    [void]$p.Children.Add($hs)
    $tx = New-Text (L 'Headphone jack: plug in headphones and play the sounds again.' 'مدخل السماعة: وصّل سماعة رأس وشغل النغمات مرة أخرى.') 12.5 '#6F7896'
    $tx.Margin = Thk 0 6 0 0
    [void]$p.Children.Add($tx)
    $c.Child = $p
    [void]$s.Children.Add($c)
    $ui.Body.Content = $s
}

# --- Microphone (uses the Windows level meter and the Windows voice recorder)
function Show-Page-mic {
    $s = New-Stack
    $c = New-Card
    $p = New-Stack
    $mics = @($script:Info.Mics)
    if ($mics.Count -eq 0) {
        [void]$p.Children.Add((New-Text (L 'No microphone was found. It may be disabled, muted by a key, or missing its driver.' 'لم يتم العثور على مايك. قد يكون معطلًا أو مكتومًا بزر أو بدون تعريف.') 13.5 '#FBBF24' -Wrap))
    } else {
        foreach ($m in $mics) { [void]$p.Children.Add((New-Row (L 'Microphone' 'المايك') $m '#34D399')) }
    }
    $steps = New-Text (L '1) Open the level meter: in "Input", talk and watch the bar move.   2) Open the voice recorder, record a few words and play them back to check the sound is clear.' '1) افتح مؤشر الصوت: في قسم "Input" اتكلم وشوف الشريط بيتحرك.   2) افتح مسجل الصوت وسجل كلمتين وشغلهم للتأكد أن الصوت واضح.') 13.5 '#C9CFE6' -Wrap
    $steps.Margin = Thk 0 12 0 0
    [void]$p.Children.Add($steps)
    $hs = New-HStack
    $hs.Margin = Thk 0 16 0 0
    $a = New-Btn (L 'Open the level meter' 'افتح مؤشر الصوت') 0xE720 'primary'
    $a.Add_Click({ Open-WrtpLink 'ms-settings:sound' })
    $b = New-Btn (L 'Open the voice recorder' 'افتح مسجل الصوت') 0xE7C8
    $b.Add_Click({ Open-WrtpLink 'shell:AppsFolder\Microsoft.WindowsSoundRecorder_8wekyb3d8bbwe!App' })
    [void]$hs.Children.Add($a); [void]$hs.Children.Add($b)
    [void]$p.Children.Add($hs)
    $tip = New-Text (L 'No sound? Check Settings > Privacy > Microphone and that the microphone is not muted.' 'لا يوجد صوت؟ راجع الإعدادات > الخصوصية > الميكروفون وتأكد أن المايك غير مكتوم.') 12.5 '#6F7896' -Wrap
    $tip.Margin = Thk 0 8 0 0
    [void]$p.Children.Add($tip)
    $c.Child = $p
    [void]$s.Children.Add($c)
    $ui.Body.Content = $s
}

# --- Camera
function Show-Page-camera {
    $s = New-Stack
    $c = New-Card
    $p = New-Stack
    $cams = @($script:Info.Cams)
    if ($cams.Count -eq 0) {
        [void]$p.Children.Add((New-Text (L 'No camera was found. It may be turned off with a key or a privacy switch, disabled in the BIOS, or missing its driver.' 'لم يتم العثور على كاميرا. قد تكون مقفولة بزر أو مفتاح خصوصية، أو معطلة من الـ BIOS، أو بدون تعريف.') 13.5 '#FBBF24' -Wrap))
    } else {
        foreach ($cam in $cams) {
            $st = L 'ready' 'جاهزة'
            $col = '#34D399'
            if (-not $cam.Ok) { $st = L 'driver problem' 'مشكلة في التعريف'; $col = '#F87171' }
            [void]$p.Children.Add((New-Row $cam.Name $st $col))
        }
    }
    $tx = New-Text (L 'Open the camera and check the picture is clear, the colors are right and the light next to the camera turns on.' 'افتح الكاميرا وتأكد أن الصورة واضحة والألوان صحيحة ولمبة الكاميرا تنور.') 13.5 '#C9CFE6' -Wrap
    $tx.Margin = Thk 0 12 0 0
    [void]$p.Children.Add($tx)
    $b = New-Btn (L 'Open the camera' 'افتح الكاميرا') 0xE722 'primary'
    $b.Margin = Thk 0 16 0 0; $b.HorizontalAlignment = 'Left'
    $b.Add_Click({ Open-WrtpLink 'microsoft.windows.camera:' })
    [void]$p.Children.Add($b)
    $c.Child = $p
    [void]$s.Children.Add($c)
    $ui.Body.Content = $s
}

# --- Battery
function Get-PowerNow {
    $r = @{ Online = $false; Charging = $false; Pct = -1; RateW = ''; Volt = ''; Remain = -1 }
    $ps = [System.Windows.Forms.SystemInformation]::PowerStatus
    $r.Online = ([string]$ps.PowerLineStatus -eq 'Online')
    $r.Pct = [math]::Round($ps.BatteryLifePercent * 100)
    $r.Charging = ([string]$ps.BatteryChargeStatus -match 'Charging')
    $r.Remain = $ps.BatteryLifeRemaining
    try {
        $bs = Get-CimInstance -Namespace root\wmi -ClassName BatteryStatus -ErrorAction Stop | Select-Object -First 1
        if ($bs) {
            if ($bs.ChargeRate -gt 0) { $r.RateW = '+' + ('{0:N1}' -f ($bs.ChargeRate / 1000)) + ' W' }
            elseif ($bs.DischargeRate -gt 0) { $r.RateW = '-' + ('{0:N1}' -f ($bs.DischargeRate / 1000)) + ' W' }
            if ($bs.Voltage -gt 0) { $r.Volt = ('{0:N2} V' -f ($bs.Voltage / 1000)) }
            if ($bs.Charging) { $r.Charging = $true }
        }
    } catch { }
    return $r
}
function Update-BatLive {
    if (-not $script:BatLive) { return }
    $n = Get-PowerNow
    $script:BatLive.Children.Clear()
    $st = L 'On battery' 'على البطارية'
    if ($n.Online -and $n.Charging) { $st = L 'Charger connected - charging' 'الشاحن موصل - يشحن' }
    elseif ($n.Online) { $st = L 'Charger connected - not charging' 'الشاحن موصل - لا يشحن' }
    [void]$script:BatLive.Children.Add((New-Row (L 'Charge' 'نسبة الشحن') ([string]$n.Pct + '%')))
    [void]$script:BatLive.Children.Add((New-Row (L 'Status' 'الحالة') $st))
    if ($n.RateW) { [void]$script:BatLive.Children.Add((New-Row (L 'Power' 'القدرة') $n.RateW)) }
    if ($n.Volt) { [void]$script:BatLive.Children.Add((New-Row (L 'Voltage' 'الجهد') $n.Volt)) }
    if (-not $n.Online -and $n.Remain -gt 0) { [void]$script:BatLive.Children.Add((New-Row (L 'Time left (estimate)' 'الوقت المتبقي (تقريبي)') ('{0}:{1:00}' -f [math]::Floor($n.Remain / 3600), [math]::Floor(($n.Remain % 3600) / 60)))) }
}
function Show-Page-battery {
    $i = $script:Info
    $s = New-Stack
    if (-not $i.HasBattery) {
        $c = New-Card
        $c.Child = (New-Text (L 'No battery was found. The battery may be missing, disconnected or dead.' 'لم يتم العثور على بطارية. قد تكون غير موجودة أو غير موصلة أو تالفة.') 14 '#F87171' 'SemiBold' -Wrap)
        [void]$s.Children.Add($c)
        $ui.Body.Content = $s
        if ($Res['battery'] -eq 'pending') { Set-Result 'battery' 'fail' (L 'No battery found' 'لا توجد بطارية') }
        return
    }
    $c = New-Card
    $p = New-Stack
    $health = -1
    if ($i.Design -gt 0 -and $i.Full -gt 0) { $health = [math]::Round(100 * $i.Full / $i.Design) }
    if ($health -gt 100) { $health = 100 }
    if ($health -ge 0) {
        $col = '#34D399'; $verdict = L 'Good' 'جيدة'
        if ($health -lt 80) { $col = '#FBBF24'; $verdict = L 'Worn - holds less charge' 'مستهلكة - تحتفظ بشحن أقل' }
        if ($health -lt 60) { $col = '#F87171'; $verdict = L 'Weak - consider replacing it' 'ضعيفة - يُنصح بتغييرها' }
        [void]$p.Children.Add((New-Text ((L 'Battery health: {0}%' 'صحة البطارية: {0}%') -f $health) 22 $col 'Bold'))
        [void]$p.Children.Add((New-Text $verdict 14 $col 'SemiBold'))
        $sep = New-Object Windows.Controls.Border; $sep.Height = 12; [void]$p.Children.Add($sep)
        [void]$p.Children.Add((New-Row (L 'Design capacity' 'السعة الأصلية') ('{0:N0} mWh' -f $i.Design)))
        [void]$p.Children.Add((New-Row (L 'Full charge capacity' 'السعة الحالية عند الشحن الكامل') ('{0:N0} mWh' -f $i.Full)))
        $wear = 100 - $health
        [void]$p.Children.Add((New-Row (L 'Wear' 'نسبة الاستهلاك') ([string]$wear + '%')))
        if ($Res['battery'] -eq 'pending') {
            $st = 'pass'
            if ($health -lt 60) { $st = 'fail' }
            Set-Result 'battery' $st ((L 'Health {0}%, wear {1}%' 'الصحة {0}%، الاستهلاك {1}%') -f $health, $wear)
        }
    } else {
        [void]$p.Children.Add((New-Text (L 'The battery capacity could not be read here. Open the full battery report below.' 'تعذر قراءة سعة البطارية هنا. افتح تقرير البطارية الكامل بالأسفل.') 13.5 '#FBBF24' -Wrap))
        if ($Res['battery'] -eq 'pending') { Set-Result 'battery' 'info' }
    }
    if ($i.Cycles -ge 0) { [void]$p.Children.Add((New-Row (L 'Charge cycles' 'عدد دورات الشحن') ([string]$i.Cycles))) }
    if ($i.BatMaker) { [void]$p.Children.Add((New-Row (L 'Battery maker' 'الشركة المصنعة للبطارية') $i.BatMaker)) }
    [void]$p.Children.Add((New-Row (L 'Battery' 'البطارية') $i.BatName))
    $c.Child = $p
    [void]$s.Children.Add($c)

    $c2 = New-Card
    $lp = New-Stack
    [void]$lp.Children.Add((New-Text (L 'Live' 'مباشر') 15 '#F2F4FB' 'SemiBold'))
    $script:BatLive = New-Stack
    [void]$lp.Children.Add($script:BatLive)
    $b = New-Btn (L 'Full battery report (Windows)' 'تقرير البطارية الكامل (ويندوز)') 0xE9F9
    $b.Margin = Thk 0 12 0 0; $b.HorizontalAlignment = 'Left'
    $b.Add_Click({
        $out = Join-Path (Get-WrtpDesktop) 'battery-report.html'
        & powercfg.exe /batteryreport /output $out | Out-Null
        if (Test-Path -LiteralPath $out) { Open-WrtpLink $out }
    })
    [void]$lp.Children.Add($b)
    $c2.Child = $lp
    [void]$s.Children.Add($c2)
    $ui.Body.Content = $s
    Update-BatLive
    Start-PageTimer 2000 { Update-BatLive }
}

# --- Charger
function Update-Charger {
    $n = Get-PowerNow
    $txt = L 'Now: on battery' 'الآن: على البطارية'
    if ($n.Online) { $txt = L 'Now: charger connected' 'الآن: الشاحن موصل' }
    if ($n.RateW) { $txt += '   (' + $n.RateW + ')' }
    $txt += '   ' + [string]$n.Pct + '%'
    $script:ChgNow.Text = $txt
    if (-not $n.Online) { $script:ChgSteps['off'] = $true }
    if ($script:ChgSteps['off'] -and $n.Online) { $script:ChgSteps['on'] = $true }
    if ($script:ChgSteps['on'] -and ($n.Charging -or $n.Pct -ge 99)) { $script:ChgSteps['charging'] = $true }
    foreach ($k in 'off', 'on', 'charging') { Set-Pill $script:ChgPills[$k] $script:ChgSteps[$k] }
    if ($script:ChgSteps['charging'] -and $Res['charger'] -eq 'pending') { Set-Result 'charger' 'pass' (L 'Unplug, plug and charging detected' 'تم اكتشاف الفصل والتوصيل والشحن') }
}
function Show-Page-charger {
    $script:ChgSteps = @{ off = $false; on = $false; charging = $false }
    $s = New-Stack
    $c = New-Card
    $p = New-Stack
    [void]$p.Children.Add((New-Text (L 'Follow the steps. Each one turns green by itself.' 'نفذ الخطوات. كل خطوة تتلون بالأخضر تلقائيًا.') 13.5 '#C9CFE6' -Wrap))
    $w = New-Stack
    $w.Margin = Thk 0 12 0 0
    $script:ChgPills = @{
        off      = (New-Pill (L '1. Unplug the charger' '1. افصل الشاحن') $false)
        on       = (New-Pill (L '2. Plug the charger back in' '2. وصّل الشاحن مرة أخرى') $false)
        charging = (New-Pill (L '3. The battery is charging (or already full)' '3. البطارية تشحن (أو مشحونة بالكامل)') $false)
    }
    foreach ($k in 'off', 'on', 'charging') { $script:ChgPills[$k].HorizontalAlignment = 'Left'; [void]$w.Children.Add($script:ChgPills[$k]) }
    [void]$p.Children.Add($w)
    $script:ChgNow = New-Text '' 14 '#F2F4FB' 'SemiBold'
    $script:ChgNow.Margin = Thk 0 8 0 0
    [void]$p.Children.Add($script:ChgNow)
    $tip = New-Text (L 'Also wiggle the plug gently: charging must not stop. If it stops, the charging port or the cable is loose.' 'حرك فيشة الشاحن بهدوء: الشحن لا يجب أن يتوقف. لو توقف فمدخل الشحن أو السلك به مشكلة.') 12.5 '#6F7896' -Wrap
    $tip.Margin = Thk 0 12 0 0
    [void]$p.Children.Add($tip)
    $c.Child = $p
    [void]$s.Children.Add($c)
    $ui.Body.Content = $s
    Update-Charger
    Start-PageTimer 1000 { Update-Charger }
}

# --- Ports
$PortsWork = {
    $o = @{ Usb = @{}; Drives = @{}; Screens = 0; Eth = @{} }
    try {
        foreach ($d in @(Get-CimInstance Win32_USBControllerDevice -ErrorAction Stop)) {
            $id = [string]$d.Dependent.DeviceID
            if ($id) { $o.Usb[$id] = '' }
        }
    } catch { }
    foreach ($dr in [IO.DriveInfo]::GetDrives()) {
        if ([string]$dr.DriveType -eq 'Removable' -and $dr.IsReady) { $o.Drives[$dr.Name] = ('{0} ({1:N0} GB)' -f $dr.Name.TrimEnd('\'), ($dr.TotalSize / 1GB)) }
    }
    try { Add-Type -AssemblyName System.Windows.Forms; $o.Screens = [System.Windows.Forms.Screen]::AllScreens.Count } catch { }
    try {
        foreach ($a in @(Get-CimInstance Win32_NetworkAdapter -Filter 'PhysicalAdapter=True AND AdapterTypeId=0' -ErrorAction Stop)) {
            if ([string]$a.Name -match 'Wireless|Wi-?Fi|802\.11|Bluetooth|Virtual') { continue }
            $st = 'Down'
            if ($a.NetConnectionStatus -eq 2) { $st = 'Up' }
            $o.Eth[[string]$a.Name] = $st
        }
    } catch { }
    [pscustomobject]$o
}
function Add-PortLog([string]$text, [string]$color = '#C9CFE6') {
    if (-not $script:PortLog) { return }
    if ($script:PortEvents -eq 0) { $script:PortLog.Children.Clear() }
    $t = New-Text ((Get-Date -Format 'HH:mm:ss') + '   ' + $text) 13 $color
    $t.Margin = Thk 0 2 0 2
    $script:PortLog.Children.Insert(0, $t)
    $script:PortEvents++
    $script:PortCount.Text = (L 'Events seen: {0}' 'الأحداث المكتشفة: {0}') -f $script:PortEvents
}
$script:UsbNames = @{}
function Get-UsbName([string]$id) {
    if ($script:UsbNames.ContainsKey($id)) { return $script:UsbNames[$id] }
    $n = ''
    try {
        $f = "DeviceID='" + ($id -replace '\\', '\\' -replace "'", "\'") + "'"
        $d = Get-CimInstance Win32_PnPEntity -Filter $f -ErrorAction Stop | Select-Object -First 1
        if ($d) { $n = [string]$d.Name }
    } catch { }
    if (-not $n) { $n = $id }
    $script:UsbNames[$id] = $n
    return $n
}
function Read-Ports($o) {
    $script:PortBusy = $false
    if (-not $o -or $script:Current -ne 'ports') { return }
    $b = $script:PortBase
    $script:PortBase = $o
    if (-not $b) {
        foreach ($k in $o.Usb.Keys) { [void](Get-UsbName $k) }
        return
    }
    foreach ($k in $o.Usb.Keys) { if (-not $b.Usb.ContainsKey($k)) { Add-PortLog ((L 'Connected: ' 'تم توصيل: ') + (Get-UsbName $k)) '#34D399' } }
    foreach ($k in $b.Usb.Keys) { if (-not $o.Usb.ContainsKey($k)) { Add-PortLog ((L 'Removed: ' 'تم فصل: ') + (Get-UsbName $k)) '#8790B0' } }
    foreach ($k in $o.Drives.Keys) { if (-not $b.Drives.ContainsKey($k)) { Add-PortLog ((L 'Storage ready: ' 'وحدة تخزين جاهزة: ') + $o.Drives[$k]) '#34D399' } }
    if ($o.Screens -gt $b.Screens) { Add-PortLog ((L 'External screen connected (screens: {0})' 'تم توصيل شاشة خارجية (عدد الشاشات: {0})') -f $o.Screens) '#34D399' }
    if ($o.Screens -lt $b.Screens) { Add-PortLog ((L 'Screen removed (screens: {0})' 'تم فصل شاشة (عدد الشاشات: {0})') -f $o.Screens) '#8790B0' }
    foreach ($k in $o.Eth.Keys) {
        if ($b.Eth.ContainsKey($k) -and $b.Eth[$k] -ne $o.Eth[$k]) {
            if ($o.Eth[$k] -eq 'Up') { Add-PortLog (L 'Network cable connected' 'تم توصيل كابل الشبكة') '#34D399' } else { Add-PortLog (L 'Network cable removed' 'تم فصل كابل الشبكة') '#8790B0' }
        }
    }
}
function Show-Page-ports {
    $script:PortBase = $null
    $script:PortEvents = 0
    $script:PortBusy = $false
    $s = New-Stack
    $c = New-Card
    $p = New-Stack
    [void]$p.Children.Add((New-Text (L 'Plug something into each port, one at a time. Every connected or removed device appears below:' 'وصّل شيئًا في كل مدخل، واحدًا تلو الآخر. كل جهاز يتم توصيله أو فصله يظهر بالأسفل:') 13.5 '#C9CFE6' -Wrap))
    foreach ($x in @(
            (L '- USB-A and USB-C ports: a USB stick, mouse or phone' '- مداخل USB و USB-C: فلاشة أو ماوس أو موبايل'),
            (L '- HDMI / DisplayPort / USB-C video: an external screen or TV' '- HDMI و DisplayPort وفيديو USB-C: شاشة خارجية أو تلفزيون'),
            (L '- SD card reader: a memory card' '- قارئ الكروت: كارت ميموري'),
            (L '- Network (RJ45): a network cable' '- مدخل الشبكة RJ45: كابل شبكة'),
            (L '- Audio jack: headphones, then play the sounds in the Speakers test' '- مدخل السماعة: سماعة رأس ثم شغل النغمات في اختبار السماعات'))) {
        $tx = New-Text $x 13 '#8790B0' -Wrap; $tx.Margin = Thk 0 3 0 0; [void]$p.Children.Add($tx)
    }
    $c.Child = $p
    [void]$s.Children.Add($c)
    $c2 = New-Card
    $lp = New-Stack
    $script:PortCount = New-Text ((L 'Events seen: {0}' 'الأحداث المكتشفة: {0}') -f 0) 15 '#F2F4FB' 'SemiBold'
    [void]$lp.Children.Add($script:PortCount)
    $script:PortLog = New-Stack
    $script:PortLog.Margin = Thk 0 10 0 0
    [void]$script:PortLog.Children.Add((New-Text (L 'Watching the ports...' 'جاري مراقبة المداخل...') 13 '#6F7896'))
    [void]$lp.Children.Add($script:PortLog)
    $c2.Child = $lp
    [void]$s.Children.Add($c2)
    $ui.Body.Content = $s
    $tick = {
        if ($script:PortBusy -or $script:Current -ne 'ports') { return }
        $script:PortBusy = $true
        Start-Bg $PortsWork { param($o) Read-Ports $o }
    }
    & $tick
    Start-PageTimer 1500 $tick
}

# --- Wireless
function Show-Page-wireless {
    $i = $script:Info
    $s = New-Stack
    $c = New-Card
    $p = New-Stack
    $ok = $true
    if ($i.Wifi.Count -eq 0) {
        [void]$p.Children.Add((New-Row 'Wi-Fi' (L 'No Wi-Fi card found (missing, turned off or no driver)' 'لا يوجد كارت واي فاي (غير موجود أو مقفول أو بدون تعريف)') '#F87171'))
        $ok = $false
    } else {
        foreach ($w in $i.Wifi) { [void]$p.Children.Add((New-Row 'Wi-Fi' ($w.Name + '  (' + $w.Status + ')'))) }
        if ($i.Nets.Count -gt 0) {
            [void]$p.Children.Add((New-Row (L 'Networks in range' 'الشبكات المتاحة') ([string]$i.Nets.Count) '#34D399'))
            [void]$p.Children.Add((New-Row '' (($i.Nets | Select-Object -First 8) -join ',  ')))
        } else {
            [void]$p.Children.Add((New-Row (L 'Networks in range' 'الشبكات المتاحة') (L 'Open the Wi-Fi list to see them (Windows may need location access to list them here)' 'افتح قائمة الواي فاي لرؤيتها (قد يحتاج ويندوز إذن الموقع لعرضها هنا)') '#FBBF24'))
        }
    }
    if ($i.Bt.Count -eq 0) {
        [void]$p.Children.Add((New-Row (L 'Bluetooth' 'البلوتوث') (L 'Not found' 'غير موجود') '#FBBF24'))
    } else {
        foreach ($b in $i.Bt) {
            $st = L 'ready' 'جاهز'; $col = '#34D399'
            if (-not $b.Ok) { $st = L 'driver problem' 'مشكلة في التعريف'; $col = '#F87171'; $ok = $false }
            [void]$p.Children.Add((New-Row (L 'Bluetooth' 'البلوتوث') ($b.Name + '  -  ' + $st) $col))
        }
    }
    foreach ($e in $i.Eth) { [void]$p.Children.Add((New-Row (L 'Network card' 'كارت الشبكة') ($e.Name + '  (' + $e.Status + ')'))) }
    $c.Child = $p
    [void]$s.Children.Add($c)
    $hs = New-HStack
    $a = New-Btn (L 'Open the Wi-Fi list' 'افتح قائمة الواي فاي') 0xE701 'primary'
    $a.Add_Click({ Open-WrtpLink 'ms-availablenetworks:' })
    $b2 = New-Btn (L 'Bluetooth settings' 'إعدادات البلوتوث') 0xE702
    $b2.Add_Click({ Open-WrtpLink 'ms-settings:bluetooth' })
    [void]$hs.Children.Add($a); [void]$hs.Children.Add($b2)
    [void]$s.Children.Add($hs)
    $tip = New-Text (L 'No networks at all with Wi-Fi on usually means a weak antenna or a disabled card (airplane mode).' 'عدم ظهور أي شبكات مع تشغيل الواي فاي غالبًا يعني ضعف الأنتينا أو أن الكارت مقفول (وضع الطيران).') 12.5 '#6F7896' -Wrap
    $tip.Margin = Thk 0 10 0 0
    [void]$s.Children.Add($tip)
    $ui.Body.Content = $s
    if ($Res['wireless'] -eq 'pending') {
        $st = 'pass'
        if (-not $ok) { $st = 'fail' }
        Set-Result 'wireless' $st ((L 'Wi-Fi {0}, networks {1}, Bluetooth {2}' 'واي فاي {0}، شبكات {1}، بلوتوث {2}') -f $i.Wifi.Count, $i.Nets.Count, $i.Bt.Count)
    }
}

# --- Storage
function Show-Page-storage {
    $i = $script:Info
    $s = New-Stack
    $all = $true
    if ($i.Disks.Count -eq 0) {
        $c = New-Card
        $c.Child = (New-Text (L 'The drives could not be read.' 'تعذر قراءة الهاردات.') 13.5 '#FBBF24')
        [void]$s.Children.Add($c)
    }
    foreach ($d in $i.Disks) {
        $c = New-Card
        $p = New-Stack
        [void]$p.Children.Add((New-Text $d.Name 15 '#F2F4FB' 'SemiBold'))
        $col = '#34D399'; $h = L 'Healthy' 'سليم'
        if ($d.Health -ne 'Healthy') { $col = '#F87171'; $h = $d.Health; $all = $false }
        [void]$p.Children.Add((New-Row (L 'Health' 'الحالة') $h $col))
        [void]$p.Children.Add((New-Row (L 'Type' 'النوع') ($d.Media + ' / ' + $d.Bus)))
        [void]$p.Children.Add((New-Row (L 'Size' 'الحجم') (Format-GB $d.Size)))
        if ($d.Temp) { [void]$p.Children.Add((New-Row (L 'Temperature' 'الحرارة') ([string]$d.Temp + ' C'))) }
        if ($null -ne $d.Wear) { [void]$p.Children.Add((New-Row (L 'Wear (SSD)' 'نسبة الاستهلاك (SSD)') ([string]$d.Wear + '%'))) }
        $c.Child = $p
        [void]$s.Children.Add($c)
    }
    $ui.Body.Content = $s
    if ($Res['storage'] -eq 'pending' -and $i.Disks.Count -gt 0) {
        $st = 'pass'
        if (-not $all) { $st = 'fail' }
        Set-Result 'storage' $st (($i.Disks | ForEach-Object { $_.Name + ' ' + $_.Health }) -join ', ')
    }
}

# ------------------------------------------------------------------
# Report
# ------------------------------------------------------------------
function HtmlEnc([string]$s) { return [Net.WebUtility]::HtmlEncode($s) }
function Get-ReportHtml {
    $i = $script:Info
    $rows = ''
    foreach ($t in $Tests) {
        $st = $Res[$t.Id]
        $col = $StateLook[$st][1]
        $rows += '<tr><td>' + (HtmlEnc (TName $t)) + '</td><td style="color:' + $col + ';font-weight:600">' + (HtmlEnc (Get-StateText $st)) + '</td><td>' + (HtmlEnc ([string]$Notes[$t.Id])) + '</td></tr>'
    }
    $dir = 'ltr'
    if ($script:Lang -eq 'ar') { $dir = 'rtl' }
    $head = ''
    if ($i) { $head = HtmlEnc ($ui.AppModel.Text + '  |  S/N ' + $i.Serial + '  |  ' + $i.Cpu + '  |  ' + ('{0:N0} GB RAM' -f ($i.Ram / 1GB))) }
    $title = HtmlEnc (L 'Laptop Test Report' 'تقرير اختبار اللابتوب')
    $c1 = HtmlEnc (L 'Test' 'الاختبار'); $c2 = HtmlEnc (L 'Result' 'النتيجة'); $c3 = HtmlEnc (L 'Details' 'التفاصيل')
    $when = Format-WrtpDate (Get-Date)
    return ('<!DOCTYPE html><html dir="' + $dir + '"><head><meta charset="utf-8"><title>' + $title + '</title>' +
        '<style>body{font-family:Segoe UI,Tahoma,sans-serif;background:#0e1120;color:#e6e9f5;margin:32px}h1{margin:0 0 6px}p{color:#8790b0}' +
        'table{border-collapse:collapse;width:100%;margin-top:18px}td,th{border-bottom:1px solid #232a48;padding:10px;text-align:start}th{color:#8790b0;font-weight:600}</style></head>' +
        '<body><h1>' + $title + '</h1><p>' + $head + '</p><p>' + $when + '</p><table><tr><th>' + $c1 + '</th><th>' + $c2 + '</th><th>' + $c3 + '</th></tr>' + $rows +
        '</table><p>WinRTP - Created By Eng / Khaled Shahien</p></body></html>')
}
function Save-Report {
    $m = 'Laptop'
    if ($script:Info -and $script:Info.Model) { $m = ($script:Info.Model -replace '[^\w\- ]', '').Trim() }
    $out = Join-Path (Get-WrtpDesktop) ('WinRTP-Laptop-Test-' + $m + '-' + (Format-WrtpDate (Get-Date) 'yyyyMMdd-HHmm') + '.html')
    [IO.File]::WriteAllText($out, (Get-ReportHtml), (New-Object Text.UTF8Encoding $true))
    $ui.PageState.Text = (L 'Saved to the Desktop: ' 'تم الحفظ على سطح المكتب: ') + [IO.Path]::GetFileName($out)
    $ui.PageState.Foreground = Brush '#34D399'
    Open-WrtpLink $out
}
function Show-Report {
    Stop-PageTimer
    $script:Current = 'report'
    foreach ($k in $script:Items.Keys) { $it = $script:Items[$k]; $it.Btn.Background = Brush '#00000000'; $it.Label.Foreground = Brush '#C9CFE6' }
    $ui.PageTitle.Text = L 'Test report' 'تقرير الاختبار'
    $ui.PageDesc.Text = L 'The result of every test. Save it to keep it or to share it with the buyer.' 'نتيجة كل اختبار. احفظ التقرير للاحتفاظ به أو لمشاركته مع المشتري.'
    $s = New-Stack
    $pass = @($Tests | Where-Object { $Res[$_.Id] -eq 'pass' }).Count
    $fail = @($Tests | Where-Object { $Res[$_.Id] -eq 'fail' }).Count
    $pend = @($Tests | Where-Object { $Res[$_.Id] -eq 'pending' }).Count
    $sum = New-Text ((L 'Works: {0}    Problems: {1}    Not tested: {2}' 'يعمل: {0}    به مشكلة: {1}    لم يُختبر: {2}') -f $pass, $fail, $pend) 16 '#F2F4FB' 'SemiBold'
    $sum.Margin = Thk 0 0 0 12
    [void]$s.Children.Add($sum)
    $c = New-Card
    $p = New-Stack
    foreach ($t in $Tests) {
        $st = $Res[$t.Id]
        $line = Get-StateText $st
        if ($Notes[$t.Id]) { $line += '  -  ' + $Notes[$t.Id] }
        [void]$p.Children.Add((New-Row (TName $t) $line $StateLook[$st][1]))
    }
    $c.Child = $p
    [void]$s.Children.Add($c)
    $ui.Body.Content = $s
    $ui.PageState.Text = ''
    $ui.Footer.Children.Clear()
    $save = New-Btn (L 'Save report' 'حفظ التقرير') 0xE74E 'primary'
    $save.Add_Click({ Save-Report })
    [void]$ui.Footer.Children.Add($save)
}

# ------------------------------------------------------------------
# Start
# ------------------------------------------------------------------
$ui.AppTitle.Text = L 'Laptop Test' 'اختبار اللابتوب'
$ui.AppModel.Text = L 'Reading the hardware...' 'جاري قراءة المكونات...'
$ui.ReportBtn.Content = L 'Show the report' 'عرض التقرير'
$ui.ReportBtn.Add_Click({ Show-Report })
Update-Progress
if (-not $TestMap.ContainsKey($Page)) { $Page = 'info' }

function Update-InfoPage($r) {
    $script:Info = $r
    $ui.AppModel.Text = ''
    if ($r) {
        $mk = ([string]$r.Maker -split '\s+')[0]
        $ui.AppModel.Text = [string]$r.Model
        if ($mk -and $r.Model -notmatch ('^' + [regex]::Escape($mk))) { $ui.AppModel.Text = ($r.Maker + ' ' + $r.Model).Trim() }
    }
    if ($script:Current -and $script:Current -ne 'report') { Show-Test $script:Current }
}
$window.Add_ContentRendered({
    Start-Bg $CollectWork { param($r) Update-InfoPage $r }
    Show-Test $Page
})
$window.Add_Closed({
    Stop-PageTimer
    $JobTimer.Stop()
    foreach ($j in $script:Jobs) { try { $j.Ps.Stop(); $j.Ps.Dispose() } catch { } }
})
if ($env:WINRTP_TEST_NOSHOW -ne '1') { [void]$window.ShowDialog() }
