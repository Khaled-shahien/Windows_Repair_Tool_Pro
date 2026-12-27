<#
    Builds dist\WinRTP.exe: a single-file launcher that embeds everything in src\
    and starts the GUI. Uses the C# compiler that ships with Windows (.NET Framework 4.x),
    so no SDK or internet connection is needed.

    Usage:  powershell -ExecutionPolicy Bypass -File scripts\build-exe.ps1
#>
$ErrorActionPreference = 'Stop'
$repo     = Split-Path -Parent (Split-Path -Parent $PSCommandPath)
$src      = Join-Path $repo 'src'
$launcher = Join-Path $repo 'launcher'
$dist     = Join-Path $repo 'dist'
$csc      = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
if (-not (Test-Path $csc)) { throw 'csc.exe (.NET Framework 4.x) was not found.' }

# resource name (as expected by Launcher.cs) -> file
$resources = [ordered]@{
    'WinRTP-GUI.ps1'           = Join-Path $src 'WinRTP-GUI.ps1'
    'WinRTP-Core.ps1'          = Join-Path $src 'WinRTP-Core.ps1'
    'WinRTP-System.ps1'        = Join-Path $src 'WinRTP-System.ps1'
    'WinRTP-Drivers.ps1'       = Join-Path $src 'WinRTP-Drivers.ps1'
    'WinRTP-Apps.ps1'          = Join-Path $src 'WinRTP-Apps.ps1'
    'WinRTP-Apps.csv'          = Join-Path $src 'WinRTP-Apps.csv'
    'WinRTP-LaptopTest.ps1'    = Join-Path $src 'WinRTP-LaptopTest.ps1'
    'WinRTP-Tools.ps1'         = Join-Path $src 'WinRTP-Tools.ps1'
    'WindowsRepairToolPro.bat' = Join-Path $src 'WindowsRepairToolPro.bat'
    'WinRTP-GUI.bat'           = Join-Path $src 'WinRTP-GUI.bat'
    'Version.txt'              = Join-Path $src 'Version.txt'
    'avatar.jpg'               = Join-Path $src 'assets\avatar.jpg'
    'Readme.md'                = Join-Path $repo 'docs\USER_GUIDE_AR.md'
    'LICENSE.txt'              = Join-Path $repo 'LICENSE'
}
$resArgs = foreach ($k in $resources.Keys) {
    if (-not (Test-Path $resources[$k])) { throw "Missing file: $($resources[$k])" }
    '/resource:"{0}",{1}' -f $resources[$k], $k
}

New-Item -ItemType Directory -Force $dist | Out-Null
$out = Join-Path $dist 'WinRTP.exe'
& $csc /nologo /target:winexe /optimize+ "/out:$out" "/win32icon:$launcher\winrtp.ico" "/win32manifest:$launcher\app.manifest" `
    /reference:System.Windows.Forms.dll @resArgs (Join-Path $launcher 'Launcher.cs')
if ($LASTEXITCODE -ne 0) { throw "Build failed (csc exit code $LASTEXITCODE)." }
"Built: $out  ($([Math]::Round((Get-Item $out).Length / 1KB)) KB)"
