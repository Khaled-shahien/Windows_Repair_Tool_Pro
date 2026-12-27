@echo off

set "WRTP_VERSION="
:: Every program can write to the environment, the Documents folder and the folder with "winget" of the person.
:: Nothing from there may decide what runs here as administrator.
set "ComSpec=%SystemRoot%\System32\cmd.exe"
set "PSModulePath=%SystemRoot%\System32\WindowsPowerShell\v1.0\Modules"
set "NoDefaultCurrentDirectoryInExePath=1"
:: The name of the file where the window reads how a tool ended: letters a-f and digits only
for /f "delims=0123456789abcdef" %%R in ("%WINRTP_RESULT%") do set "WINRTP_RESULT="
set "WRTP_WINGET="
set "WRTP_DIR=%~dp0"
for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion" /v ProgramFilesDir 2^>nul ^| findstr REG_SZ') do set "ProgramFiles=%%B"
:: Files that run as administrator are never put where other programs can change them
set "WRTP_TMP=%ProgramFiles%\WinRTP\Temp"
if exist "%~dp0Version.txt" set /p WRTP_VERSION=<"%~dp0Version.txt"
title Windows Repair Tool Pro %WRTP_VERSION% ^| Created By Eng / Khaled Shahien

:: ====================================================
:: ANSI COLORS
:: ====================================================
for /F %%a in ('echo prompt $E ^| cmd') do set "ESC=%%a"

set RED=%ESC%[91m
set GREEN=%ESC%[92m
set YELLOW=%ESC%[93m
set BLUE=%ESC%[94m
set CYAN=%ESC%[96m
set WHITE=%ESC%[97m
set RESET=%ESC%[0m

:: ====================================================
:: CONTACT LINKS - Created By Eng / Khaled Shahien
:: Edit the values below. Leave a value empty to hide it.
:: (Avoid ^& and ? characters inside links.)
:: ====================================================
set "C_WHATSAPP=https://wa.me/201001439704"
set "C_FACEBOOK=https://www.facebook.com/khaled.shahien.2025"
set "C_INSTAGRAM=https://www.instagram.com/5aled_shahien"
set "C_LINKEDIN=https://www.linkedin.com/in/khaled-shahien"
set "C_GITHUB=https://github.com/Khaled-shahien"
set "C_UPWORK=https://www.upwork.com/freelancers/~01cd6a34a0fb62ad73"
set "C_EMAIL=shahienk856@gmail.com"
set "C_YOUTUBE=https://www.youtube.com/@Khaled-Shahien"

:: ====================================================
:: AUTO RUN AS ADMIN
:: ====================================================
set "WRTP_SELF=%~f0"
set "WRTP_ARGS=%*"
:: fltmc only answers an administrator. "net session" also fails when the Server service is off, and then
:: this file would start itself again without end.
fltmc >nul 2>&1
if %errorLevel% neq 0 (
    echo Requesting Administrator Access...
    powershell -NoProfile -Command "$a = @{ FilePath = $env:WRTP_SELF; Verb = 'RunAs' }; if ($env:WRTP_ARGS) { $a.ArgumentList = $env:WRTP_ARGS }; Start-Process @a"
    exit /b
)
:: Programs are looked up in the current folder first, so work from a folder that only Windows can change
cd /d "%SystemRoot%\System32"
if not exist "%WRTP_TMP%" mkdir "%WRTP_TMP%" >nul 2>&1

:: ====================================================
:: WINDOW TRANSPARENCY (optional)
:: ====================================================
set WRT_ALPHA=230
powershell -NoProfile -Command "$a=[int]$env:WRT_ALPHA; if($a -lt 76 -or $a -gt 255){$a=230}; Add-Type -Namespace Win -Name Api -MemberDefinition '[DllImport(\"kernel32.dll\")] public static extern IntPtr GetConsoleWindow(); [DllImport(\"user32.dll\")] public static extern int GetWindowLong(IntPtr h,int i); [DllImport(\"user32.dll\")] public static extern int SetWindowLong(IntPtr h,int i,int v); [DllImport(\"user32.dll\")] public static extern bool SetLayeredWindowAttributes(IntPtr h,uint k,byte a,uint f);'; $h=[Win.Api]::GetConsoleWindow(); if($h -ne [IntPtr]::Zero){$s=[Win.Api]::GetWindowLong($h,-20); [Win.Api]::SetWindowLong($h,-20,($s -bor 0x80000))|Out-Null; [Win.Api]::SetLayeredWindowAttributes($h,0,[byte]$a,2)|Out-Null}" >nul 2>&1

:: ====================================================
:: MAIN MENU
:: ====================================================
:: ====================================================
:: GUI EDITION - DIRECT RUN MODE
:: Usage: WindowsRepairToolPro.bat --run <function_label> [app_id]
:: Runs one function, then closes when it returns to any menu. The exit code tells
:: the window how it ended: 0 done, 1 failed, 2 cancelled, 3 restart needed,
:: 4 partly done, 5 nothing was changed, 9 not known.
:: ====================================================
if /i "%~1"=="--run" (
    set "WRTP_GUI=1"
    set "WRTP_RC=9"
    if not "%~3"=="" set "app_id=%~3"
    title WinRTP - %~2 ^| Created By Eng / Khaled Shahien
    findstr /x /i /l /c:":%~2" "%~f0" >nul || exit 1
    goto %~2
)

:menu
if defined WRTP_GUI exit %WRTP_RC%
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%            Windows Repair Tool Pro v%WRTP_VERSION%%RESET%
echo %YELLOW%        Created By Eng / Khaled Shahien%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %CYAN%[G]%RESET% %CYAN%Open Graphical Interface (GUI)%RESET%
echo %GREEN%[0]%RESET% %GREEN%Create Restore Point%RESET%
echo %WHITE%[1]%RESET% Optimize OS
echo %WHITE%[2]%RESET% Disk Tools
echo %WHITE%[3]%RESET% Advanced Tools
echo %WHITE%[4]%RESET% Repair OS
echo %WHITE%[5]%RESET% Security ^& Privacy
echo %WHITE%[6]%RESET% Drivers Manager (Updates ^& Backup)
echo %WHITE%[7]%RESET% Silent Apps Installer (Winget)
echo %WHITE%[8]%RESET% Windows Maintenance Tools
echo %WHITE%[9]%RESET% User Accounts Manager
echo %WHITE%[10]%RESET% Windows Tweaks (Performance ^& UI)
echo %WHITE%[11]%RESET% Windows ^& Office Licensing
echo %WHITE%[12]%RESET% Laptop Test (screen, keyboard, battery, ports...)
echo %WHITE%[13]%RESET% Technician Tools (health report, startup, speed test...) %YELLOW%[NEW]%RESET%
echo.
echo %CYAN%[U]%RESET% %CYAN%Undo a change%RESET%
echo %WHITE%[A]%RESET% About ^& Contact
echo %RED%[E]%RESET% Exit
echo.
echo %CYAN%----------------------------------------------------%RESET%
set "choice="
set /p choice=%YELLOW%Enter your choice: %RESET%

if "%choice%"=="0" goto create_restore_point
if "%choice%"=="1" goto menu_optimize
if "%choice%"=="2" goto menu_disk
if "%choice%"=="3" goto menu_advanced
if "%choice%"=="4" goto menu_repair
if "%choice%"=="5" goto menu_security
if "%choice%"=="6" goto menu_drivers
if "%choice%"=="7" goto menu_apps
if "%choice%"=="8" goto menu_maintenance
if "%choice%"=="9" goto menu_users
if "%choice%"=="10" goto menu_tweaks
if "%choice%"=="11" goto menu_windows_office
if "%choice%"=="12" goto laptop_test
if "%choice%"=="13" goto menu_techtools

if /i "%choice%"=="u" goto undo
if /i "%choice%"=="a" goto about
if /i "%choice%"=="g" goto open_gui
if /i "%choice%"=="e" exit
goto menu

:: ====================================================
:: SUB-MENUS
:: ====================================================
:menu_optimize
if defined WRTP_GUI exit %WRTP_RC%
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%                    Optimize OS%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %WHITE%[1]%RESET% DISM Health Check ^& Repair
echo %WHITE%[2]%RESET% Clean Component Store (WinSxS Deep Clean)
echo %WHITE%[3]%RESET% Clean Old Windows Updates (Windows.old)
echo %WHITE%[4]%RESET% Clean Crash Dumps Files
echo %WHITE%[5]%RESET% SFC Check ^& Repair
echo %WHITE%[6]%RESET% Clean Temporary ^& Junk Files
echo %WHITE%[7]%RESET% Fix the Internet Connection
echo %WHITE%[8]%RESET% Clear Event Viewer Logs
echo %WHITE%[9]%RESET% Clear Delivery Optimization Cache
echo %WHITE%[10]%RESET% Clear GPU Cache (NVIDIA ^& AMD)
echo %WHITE%[11]%RESET% Deep RAM Optimizer (via RAMMap)
echo.
echo %CYAN%----------------------------------------------------%RESET%
echo %GREEN%[12]%RESET% %GREEN%Smart Quick Repair ^& Cleanup (1, 5, 6)%RESET%
echo %RED%[0]%RESET% Back to Main Menu
echo.
set "opt_choice="
set /p opt_choice=%YELLOW%Enter your choice: %RESET%

if "%opt_choice%"=="1" goto dism
if "%opt_choice%"=="2" goto comp_cleanup
if "%opt_choice%"=="3" goto clean_updates
if "%opt_choice%"=="4" goto clean_dumps
if "%opt_choice%"=="5" goto sfc
if "%opt_choice%"=="6" goto clean
if "%opt_choice%"=="7" goto internet
if "%opt_choice%"=="8" goto clean_events
if "%opt_choice%"=="9" goto clean_delivery
if "%opt_choice%"=="10" goto clear_gpu_cache
if "%opt_choice%"=="11" goto rammap_optimizer
if "%opt_choice%"=="12" goto quick_optimize
if "%opt_choice%"=="0" goto menu
goto menu_optimize

:menu_disk
if defined WRTP_GUI exit %WRTP_RC%
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%                   Disk Tools%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %WHITE%[1]%RESET% Check a Drive for Errors (CHKDSK)
echo %WHITE%[2]%RESET% Cancel a Planned Drive Check
echo %WHITE%[3]%RESET% Smart Disk Optimization (Defrag / TRIM)
echo %WHITE%[4]%RESET% Check Disk Health (S.M.A.R.T Status)
echo %WHITE%[5]%RESET% View Disk Storage Information
echo %YELLOW%[6]%RESET% %YELLOW%Secure Wipe Free Space (Anti-Recovery)%RESET%
echo %WHITE%[7]%RESET% Disk Speed Test (Benchmark)
echo %WHITE%[8]%RESET% USB/Drive Virus Rescue (Unhide Files)
echo %WHITE%[9]%RESET% USB Write Protection Fixer (Deep Fix)
echo %RED%[0]%RESET% Back to Main Menu
echo.
set "disk_choice="
set /p disk_choice=%YELLOW%Enter your choice: %RESET%

if "%disk_choice%"=="1" goto chkdsk
if "%disk_choice%"=="2" goto cancelchk
if "%disk_choice%"=="3" goto defrag
if "%disk_choice%"=="4" goto smart_check
if "%disk_choice%"=="5" goto disk_info
if "%disk_choice%"=="6" goto secure_wipe
if "%disk_choice%"=="7" goto disk_speed
if "%disk_choice%"=="8" goto usb_rescue
if "%disk_choice%"=="9" goto write_protect_fix
if "%disk_choice%"=="0" goto menu
goto menu_disk

:menu_advanced
if defined WRTP_GUI exit %WRTP_RC%
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%                 Advanced Tools%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %GREEN%[1]%RESET% %GREEN%Enable Ultimate Performance%RESET%     
echo %RED%[2]%RESET% %RED%Restore Balanced Mode%RESET%           
echo %WHITE%[3]%RESET% Schedule Auto Shutdown           
echo %WHITE%[4]%RESET% Cancel Auto Shutdown             
echo %WHITE%[5]%RESET% Restart to BIOS/UEFI            
echo %RED%[6]%RESET% %RED%Restart to Safe Mode %RESET%
echo %GREEN%[7]%RESET% %GREEN%Back to Normal Windows %RESET%          
echo %WHITE%[8]%RESET% Debloat Windows (Remove Junk)
echo %WHITE%[9]%RESET% Show WI-FI Passwords
echo %RED%[10]%RESET% %RED%Disable Windows Update%RESET%
echo %GREEN%[11]%RESET% %GREEN%Enable Windows Update%RESET%
echo %WHITE%[12]%RESET% Change DNS Servers
echo %WHITE%[13]%RESET% Clean Gamers Cache (Steam, EA..)
echo %WHITE%[14]%RESET% Extract Original Windows Key (OEM)
echo %WHITE%[15]%RESET% Context Menu Manager (Right-Click Tools)
echo %WHITE%[16]%RESET% BSOD Log Analyzer (Blue Screen)
echo %YELLOW%[17]%RESET% %YELLOW%Full System Backup (OS, Apps ^& Drivers)%RESET%
echo %YELLOW%[18]%RESET% %YELLOW%Block App Internet Access%RESET%
echo.
echo %RED%[0]%RESET% Back to Main Menu
echo.
echo %CYAN%----------------------------------------------------%RESET%
set "adv_choice="
set /p adv_choice=%YELLOW%Enter your choice: %RESET%

if "%adv_choice%"=="1" goto ultimate_perf
if "%adv_choice%"=="2" goto restore_balanced
if "%adv_choice%"=="3" goto shutdown
if "%adv_choice%"=="4" goto cancelshutdown
if "%adv_choice%"=="5" goto bios
if "%adv_choice%"=="6" goto safemode
if "%adv_choice%"=="7" goto normalmode
if "%adv_choice%"=="8" goto debloat
if "%adv_choice%"=="9" goto wifi_pwd
if "%adv_choice%"=="10" goto disable_updates
if "%adv_choice%"=="11" goto enable_updates
if "%adv_choice%"=="12" goto change_dns
if "%adv_choice%"=="13" goto clean_gamers_cache
if "%adv_choice%"=="14" goto extract_oem_key
if "%adv_choice%"=="15" goto context_menu_mgr
if "%adv_choice%"=="16" goto bsod_analyzer
if "%adv_choice%"=="17" goto full_system_backup
if "%adv_choice%"=="18" goto menu_firewall_manager
if "%adv_choice%"=="0" goto menu
goto menu_advanced

:menu_repair
if defined WRTP_GUI exit %WRTP_RC%
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%                   Repair OS%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %WHITE%[1]%RESET% Deep Repair Windows Update
echo %WHITE%[2]%RESET% Repair Store ^& Default Apps
echo %WHITE%[3]%RESET% Rebuild Icons ^& Thumbnails
echo %WHITE%[4]%RESET% Fix Taskbar, Search ^& Explorer
echo %WHITE%[5]%RESET% Fix Audio Services
echo %WHITE%[6]%RESET% Fix Bluetooth Services
echo %WHITE%[7]%RESET% Fix Printer ^& Spooler
echo %WHITE%[8]%RESET% Restart Core Services
echo %WHITE%[9]%RESET% Windows Services Diagnostic
echo.
echo %RED%[0]%RESET% Back to Main Menu
echo.
echo %CYAN%----------------------------------------------------%RESET%
set "rep_choice="
set /p rep_choice=%YELLOW%Enter your choice: %RESET%

if "%rep_choice%"=="1" goto winupdate
if "%rep_choice%"=="2" goto store_apps
if "%rep_choice%"=="3" goto icons_thumbs
if "%rep_choice%"=="4" goto taskbar_search
if "%rep_choice%"=="5" goto fix_audio
if "%rep_choice%"=="6" goto fix_bluetooth
if "%rep_choice%"=="7" goto fix_printer
if "%rep_choice%"=="8" goto restart_services
if "%rep_choice%"=="9" goto services_diagnostic
if "%rep_choice%"=="0" goto menu
goto menu_repair

:menu_security
if defined WRTP_GUI exit %WRTP_RC%
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%               Security ^& Privacy%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %WHITE%[1]%RESET% Quick Virus Scan          
echo %WHITE%[2]%RESET% Full Virus Scan           
echo %YELLOW%[3]%RESET% %YELLOW%Offline Virus Scan (Rootkits, Trojan) (Restart require)%RESET%        
echo %WHITE%[4]%RESET% Clear Defender History    
echo %WHITE%[5]%RESET% Deep Repair Windows Defender
echo %WHITE%[6]%RESET% Reset Windows Firewall
echo %WHITE%[7]%RESET% Reset Hosts File (Fix Network)
echo %RED%[8]%RESET% %RED%Disable Windows Telemetry%RESET%
echo %GREEN%[9]%RESET% %GREEN%Put the Telemetry Settings Back%RESET%
echo.
echo %RED%[0]%RESET% Back to Main Menu
echo.
echo %CYAN%----------------------------------------------------%RESET%
set "sec_choice="
set /p sec_choice=%YELLOW%Enter your choice: %RESET%

if "%sec_choice%"=="1" goto quickscan
if "%sec_choice%"=="2" goto fullscan
if "%sec_choice%"=="3" goto offlinescan
if "%sec_choice%"=="4" goto clear_defender_history
if "%sec_choice%"=="5" goto fix_defender
if "%sec_choice%"=="6" goto firewall_reset
if "%sec_choice%"=="7" goto reset_hosts
if "%sec_choice%"=="8" goto disable_telemetry
if "%sec_choice%"=="9" goto enable_telemetry
if "%sec_choice%"=="0" goto menu
goto menu_security

:menu_drivers
if defined WRTP_GUI exit %WRTP_RC%
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%                 Drivers Manager%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %WHITE%[1]%RESET% Check ^& Install Driver Updates
echo %GREEN%[2]%RESET% %GREEN%Backup All Installed Drivers%RESET%
echo %YELLOW%[3]%RESET% %YELLOW%Restore Drivers From Backup%RESET%
echo %RED%[4]%RESET% %RED%Uninstall Specific Driver (Silent Uninstaller)%RESET%
echo %GREEN%[5]%RESET% %GREEN%Smart Driver Install (detect ^& install missing drivers)%RESET%
echo %WHITE%[6]%RESET% Scan Devices for Missing Drivers
echo %WHITE%[7]%RESET% Manufacturer Driver Tools (Dell, HP, Lenovo, ASUS...)
echo %WHITE%[8]%RESET% Install Drivers from a Folder / USB (offline)
echo %WHITE%[9]%RESET% Microsoft Surface Driver ^& Firmware Pack
echo %GREEN%[10]%RESET% %GREEN%Official Drivers for This Laptop (Dell, HP, Lenovo, Surface, Acer, Toshiba...)%RESET%
echo %RED%[0]%RESET% Back to Main Menu
echo.
set "drv_choice="
set /p drv_choice=%YELLOW%Enter your choice: %RESET%
if "%drv_choice%"=="1" goto driver_updater
if "%drv_choice%"=="2" goto backup_drivers
if "%drv_choice%"=="3" goto restore_drivers
if "%drv_choice%"=="4" goto drivers_uninstaller_wizard
if "%drv_choice%"=="5" goto driver_smart_install
if "%drv_choice%"=="6" goto driver_scan
if "%drv_choice%"=="7" goto driver_vendor_tools
if "%drv_choice%"=="8" goto driver_from_folder
if "%drv_choice%"=="9" goto driver_surface
if "%drv_choice%"=="10" goto driver_oem_full
if "%drv_choice%"=="0" goto menu
goto menu_drivers

:menu_maintenance
if defined WRTP_GUI exit %WRTP_RC%
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%             Windows Maintenance Tools%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %WHITE%[1]%RESET% Task Manager             %WHITE%[16]%RESET% Temp Folder
echo %WHITE%[2]%RESET% Services Manager         %WHITE%[17]%RESET% Advanced System Settings
echo %WHITE%[3]%RESET% Device Manager           %WHITE%[18]%RESET% Windows Memory Diagnostic
echo %WHITE%[4]%RESET% Disk Cleanup             %WHITE%[19]%RESET% Disk Management
echo %WHITE%[5]%RESET% MSCONFIG                 %WHITE%[20]%RESET% Computer Management
echo %WHITE%[6]%RESET% Registry Editor          %WHITE%[21]%RESET% Group Policy (gpedit)
echo %WHITE%[7]%RESET% Startup Apps Folder      %WHITE%[22]%RESET% Power Options
echo %WHITE%[8]%RESET% Resource Monitor         %WHITE%[23]%RESET% Sound Control Panel
echo %WHITE%[9]%RESET% Event Viewer             %WHITE%[24]%RESET% Network Connections
echo %WHITE%[10]%RESET% Reliability Monitor     %WHITE%[25]%RESET% Task Scheduler
echo %WHITE%[11]%RESET% Windows Tools           %WHITE%[26]%RESET% Advanced Firewall (wf.msc)
echo %WHITE%[12]%RESET% Programs and Features   %WHITE%[27]%RESET% Local Users ^& Groups
echo %WHITE%[13]%RESET% Network Reset           %WHITE%[28]%RESET% User Accounts (netplwiz)
echo %WHITE%[14]%RESET% DirectX Diagnostic      %WHITE%[29]%RESET% Performance Monitor
echo %WHITE%[15]%RESET% System Information      %WHITE%[30]%RESET% Windows Update Settings
echo.
echo %RED%[0]%RESET% Back to Main Menu
echo.
echo %CYAN%----------------------------------------------------%RESET%
set "maintenance_choice="
set /p maintenance_choice=%YELLOW%Enter your choice: %RESET%

if "%maintenance_choice%"=="1" goto open_taskmgr
if "%maintenance_choice%"=="2" goto open_services
if "%maintenance_choice%"=="3" goto open_devicemgr
if "%maintenance_choice%"=="4" goto open_diskcleanup
if "%maintenance_choice%"=="5" goto open_msconfig
if "%maintenance_choice%"=="6" goto open_regedit
if "%maintenance_choice%"=="7" goto open_startup
if "%maintenance_choice%"=="8" goto open_resmon
if "%maintenance_choice%"=="9" goto open_eventviewer
if "%maintenance_choice%"=="10" goto open_reliability
if "%maintenance_choice%"=="11" goto open_wintools
if "%maintenance_choice%"=="12" goto open_programs
if "%maintenance_choice%"=="13" goto open_networkreset
if "%maintenance_choice%"=="14" goto open_dxdiag
if "%maintenance_choice%"=="15" goto open_sysinfo
if "%maintenance_choice%"=="16" goto open_temp
if "%maintenance_choice%"=="17" goto open_advancedsys
if "%maintenance_choice%"=="18" goto open_memorydiag
if "%maintenance_choice%"=="19" goto open_diskmgmt
if "%maintenance_choice%"=="20" goto open_compmgmt
if "%maintenance_choice%"=="21" goto open_gpedit
if "%maintenance_choice%"=="22" goto open_powercfg
if "%maintenance_choice%"=="23" goto open_soundcpl
if "%maintenance_choice%"=="24" goto open_ncpa
if "%maintenance_choice%"=="25" goto open_taskschd
if "%maintenance_choice%"=="26" goto open_firewall
if "%maintenance_choice%"=="27" goto open_lusrmgr
if "%maintenance_choice%"=="28" goto open_netplwiz
if "%maintenance_choice%"=="29" goto open_perfmon
if "%maintenance_choice%"=="30" goto open_wusettings
if "%maintenance_choice%"=="0" goto menu
goto menu_maintenance

:menu_users
if defined WRTP_GUI exit %WRTP_RC%
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%               User Accounts Manager%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %WHITE%[1]%RESET% Add New User Account
echo %RED%[2]%RESET% %RED%Delete User Account%RESET%
echo %YELLOW%[3]%RESET% %YELLOW%Rename User Account (Change Username)%RESET%
echo %WHITE%[4]%RESET% Change Existing User Password
echo %WHITE%[5]%RESET% Grant Administrator Privileges
echo %WHITE%[6]%RESET% Revoke Administrator Privileges (Demote to Standard)
echo %WHITE%[7]%RESET% Hide Account from Login Screen
echo %WHITE%[8]%RESET% Show Hidden Account on Login Screen
echo %WHITE%[9]%RESET% Freeze / Unfreeze User Account (Disable/Enable)
echo %WHITE%[10]%RESET% Toggle Built-in Administrator (Enable/Disable)
echo %WHITE%[11]%RESET% View Detailed User Information
echo %RED%[0]%RESET% Back to Main Menu
echo.
echo %CYAN%----------------------------------------------------%RESET%
set "usr_choice="
set /p usr_choice=%YELLOW%Enter your choice: %RESET%

if "%usr_choice%"=="1" goto add_user
if "%usr_choice%"=="2" goto delete_user
if "%usr_choice%"=="3" goto rename_user
if "%usr_choice%"=="4" goto change_password
if "%usr_choice%"=="5" goto grant_admin
if "%usr_choice%"=="6" goto revoke_admin
if "%usr_choice%"=="7" goto hide_account
if "%usr_choice%"=="8" goto unhide_account
if "%usr_choice%"=="9" goto toggle_user_status
if "%usr_choice%"=="10" goto toggle_builtin_admin
if "%usr_choice%"=="11" goto user_info
if "%usr_choice%"=="0" goto menu
goto menu_users

:menu_tweaks
if defined WRTP_GUI exit %WRTP_RC%
cls
echo %CYAN%====================================================%RESET%
echo %YELLOW%          Windows Tweaks (Performance ^& UI)%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %WHITE%[1]%RESET% Reduce Menu Show Delay
echo %WHITE%[2]%RESET% Restore Classic Right-Click Menu (Windows 11)
echo %WHITE%[3]%RESET% Disable Lock Screen
echo %WHITE%[4]%RESET% Disable Visual Effects (Adjust for Best Performance)
echo %WHITE%[5]%RESET% Disable Sticky Keys (No Popups While Gaming)
echo %WHITE%[6]%RESET% Disable Network Throttling
echo %WHITE%[7]%RESET% Disable Bing Search in Start Menu
echo %WHITE%[8]%RESET% Disable SysMain/Superfetch
echo %WHITE%[9]%RESET% Disable Game DVR / Xbox Game Bar
echo %WHITE%[10]%RESET% Disable Mouse Acceleration
echo %WHITE%[11]%RESET% Disable Hibernation (Frees Drive Space)
echo %WHITE%[12]%RESET% Disable Memory Integrity (Lowers Protection)
echo %WHITE%[13]%RESET% Enable Ultimate Performance Power Plan
echo %WHITE%[14]%RESET% Disable P2P Windows Updates (Saves Bandwidth)
echo %CYAN%----------------------------------------------------%RESET%
echo %GREEN%[15]%RESET% %GREEN%Apply All Safe Tweaks%RESET%
echo %RED%[16]%RESET% %RED%Turn All Tweaks Off%RESET%
echo.
echo %RED%[0]%RESET% Back to Main Menu
echo.
set "tweak_choice="
set /p tweak_choice=%YELLOW%Enter your choice: %RESET%

if "%tweak_choice%"=="1" goto tweak_menu_delay
if "%tweak_choice%"=="2" goto tweak_win11_menu
if "%tweak_choice%"=="3" goto tweak_lock_screen
if "%tweak_choice%"=="4" goto tweak_visuals
if "%tweak_choice%"=="5" goto tweak_stickykeys
if "%tweak_choice%"=="6" goto tweak_network
if "%tweak_choice%"=="7" goto tweak_bing
if "%tweak_choice%"=="8" goto tweak_sysmain
if "%tweak_choice%"=="9" goto tweak_gamedvr
if "%tweak_choice%"=="10" goto tweak_mouse
if "%tweak_choice%"=="11" goto tweak_hibernation
if "%tweak_choice%"=="12" goto tweak_vbs
if "%tweak_choice%"=="13" goto tweak_power
if "%tweak_choice%"=="14" goto tweak_p2p
if "%tweak_choice%"=="15" goto tweak_all
if "%tweak_choice%"=="16" goto tweak_restore
if "%tweak_choice%"=="0" goto menu
goto menu_tweaks

:menu_windows_office
if defined WRTP_GUI exit %WRTP_RC%
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%              Windows ^& Office Licensing%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %CYAN%[ WINDOWS ]%RESET%
echo %WHITE%[1]%RESET% Activate Windows with a Product Key
echo %WHITE%[2]%RESET% Change Windows Edition
echo %RED%[3]%RESET% %RED%Remove Installed Windows Product Key%RESET%
echo.
echo %CYAN%[ OFFICE ]%RESET%
echo %WHITE%[4]%RESET% Activate Office with a Volume License Key
echo %WHITE%[5]%RESET% Change Office License Type / Edition
echo %RED%[6]%RESET% %RED%Remove Detected Office Product Key(s)%RESET%
echo %RED%[7]%RESET% %RED%Uninstall Microsoft Office Completely%RESET%
echo.
echo %RED%[0]%RESET% Back to Main Menu
echo.
echo %CYAN%----------------------------------------------------%RESET%
set "wo_choice="
set /p "wo_choice=%YELLOW%Enter your choice: %RESET%"

if "%wo_choice%"=="1" goto wo_win_activate
if "%wo_choice%"=="2" goto wo_win_convert
if "%wo_choice%"=="3" goto wo_win_remove_key
if "%wo_choice%"=="4" goto wo_office_activate
if "%wo_choice%"=="5" goto wo_office_convert
if "%wo_choice%"=="6" goto wo_office_remove_key
if "%wo_choice%"=="7" goto wo_office_uninstall
if "%wo_choice%"=="0" goto menu
goto menu_windows_office

:: --- FUNCTIONS ---

:: ----------------------------------------------------
:: Everything that changes Windows (engine: WinRTP-System.ps1 next to this file)
:: It asks first, checks the result and remembers how to undo it.
:: ----------------------------------------------------
:run_system
cls
if not exist "%~dp0WinRTP-System.ps1" (
    echo %RED%[X] WinRTP-System.ps1 was not found next to this file.%RESET%
    set "WRTP_RC=1"
    call :safe_pause
    goto :eof
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0WinRTP-System.ps1" -Action %~1
set "WRTP_RC=%errorlevel%"
call :safe_pause
goto :eof

:undo
call :run_system undo
goto menu

:dism
call :run_system dism
goto menu_optimize

:comp_cleanup
call :run_system comp_cleanup
goto menu_optimize

:clean_updates
call :run_system clean_updates
goto menu_optimize

:clean_dumps
call :run_system clean_dumps
goto menu_optimize

:sfc
call :run_system sfc
goto menu_optimize

:clean
call :run_system clean
goto menu_optimize

:internet
call :run_system internet
goto menu_optimize

:clean_events
call :run_system clean_events
goto menu_optimize

:clean_delivery
call :run_system clean_delivery
goto menu_optimize

:clear_gpu_cache
call :run_system clear_gpu_cache
goto menu_optimize

:rammap_optimizer
call :run_system rammap_optimizer
goto menu_optimize

:quick_optimize
call :run_system quick_optimize
goto menu_optimize

:chkdsk
call :run_system chkdsk
goto menu_disk

:cancelchk
call :run_system cancelchk
goto menu_disk

:defrag
call :run_system defrag
goto menu_disk

:smart_check
set "WRTP_RC=5"
cls
echo %CYAN%====================================================%RESET%
echo %YELLOW%         Check Disk Health (S.M.A.R.T Status)%RESET%
echo %CYAN%====================================================%RESET%
echo %WHITE%Checking the physical health of all connected drives...%RESET%
echo.

powershell -NoProfile -Command "Get-PhysicalDisk | Select-Object FriendlyName, HealthStatus | Format-Table -AutoSize"

echo.
echo %WHITE%If the status says %GREEN%Healthy%WHITE%, your disk is in good condition.%RESET%
echo %WHITE%If it says %RED%Warning%WHITE% or %RED%Unhealthy%WHITE%, backup your data immediately!%RESET%
echo.
call :safe_pause
goto menu_disk

:disk_info
set "WRTP_RC=5"
cls
echo %CYAN%====================================================%RESET%
echo %YELLOW%              Disk Storage Information%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %WHITE%Fetching storage details for all connected drives...%RESET%
echo %CYAN%----------------------------------------------------%RESET%

powershell -NoProfile -Command "Get-Volume | Where-Object { $_.DriveLetter } | Select-Object DriveLetter, FileSystemLabel, @{Name='Capacity(GB)';Expression={[math]::Round($_.Size/1GB, 2)}}, @{Name='FreeSpace(GB)';Expression={[math]::Round($_.SizeRemaining/1GB, 2)}} | Sort-Object DriveLetter | Format-Table -AutoSize"

echo.
call :safe_pause
goto menu_disk

:secure_wipe
call :run_system secure_wipe
goto menu_disk

:disk_speed
call :run_system disk_speed
goto menu_disk

:usb_rescue
call :run_system usb_rescue
goto menu_disk

:write_protect_fix
call :run_system write_protect_fix
goto menu_disk

:ultimate_perf
call :run_system ultimate_perf
goto menu_advanced

:restore_balanced
call :run_system restore_balanced
goto menu_advanced

:shutdown
call :run_system shutdown
goto menu_advanced

:cancelshutdown
call :run_system cancelshutdown
goto menu_advanced

:bios
call :run_system bios
goto menu_advanced

:safemode
call :run_system safemode
goto menu_advanced

:normalmode
call :run_system normalmode
goto menu_advanced

:debloat
call :run_system debloat
goto menu_advanced

:wifi_pwd
call :run_system wifi_pwd
goto menu_advanced

:disable_updates
call :run_system disable_updates
goto menu_advanced

:enable_updates
call :run_system enable_updates
goto menu_advanced

:clean_gamers_cache
call :run_system clean_gamers_cache
goto menu_advanced

:extract_oem_key
call :run_system extract_oem_key
goto menu_advanced

:context_menu_mgr
if defined WRTP_CTX if defined WRTP_GUI exit %WRTP_RC%
cls
echo %CYAN%====================================================%RESET%
echo %YELLOW%            Context Menu Manager (Right-Click)%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %WHITE%[1]%RESET% Add "Take Ownership" (full access to protected files and folders)
echo %WHITE%[2]%RESET% Remove "Take Ownership"
echo %RED%[0]%RESET% Back to Advanced Tools
echo.
set "WRTP_RC=2"
set "ctx_ch="
set /p "ctx_ch=%YELLOW%Your Choice: %RESET%"
if "%ctx_ch%"=="0" goto menu_advanced
set "WRTP_CTX=1"
if "%ctx_ch%"=="1" call :run_system own_add
if "%ctx_ch%"=="2" call :run_system own_remove
if not "%ctx_ch%"=="1" if not "%ctx_ch%"=="2" set "WRTP_CTX="
goto context_menu_mgr

:bsod_analyzer
call :run_system bsod_analyzer
goto menu_advanced

:full_system_backup
call :run_system full_system_backup
goto menu_advanced

:menu_firewall_manager
if defined WRTP_CTX if defined WRTP_GUI exit %WRTP_RC%
cls
echo %CYAN%====================================================%RESET%
echo %YELLOW%          Firewall App Blocker ^& Unblocker%RESET%
echo %CYAN%====================================================%RESET%
echo %WHITE%Choose an action:%RESET%
echo %CYAN%----------------------------------------------------%RESET%
echo %GREEN%[1]%RESET% Block an App from Internet
echo %GREEN%[2]%RESET% Unblock an App (Restore Internet Access)
echo %RED%[0]%RESET% Back to Advanced Tools
echo %CYAN%----------------------------------------------------%RESET%
set "WRTP_RC=2"
set "fw_choice="
set /p "fw_choice=%YELLOW%Enter your choice: %RESET%"

if "%fw_choice%"=="0" goto menu_advanced
if "%fw_choice%"=="1" goto fw_block
if "%fw_choice%"=="2" goto fw_unblock
goto menu_firewall_manager

:fw_block
set "WRTP_CTX=1"
call :run_system fw_block
goto menu_firewall_manager

:fw_unblock
set "WRTP_CTX=1"
call :run_system fw_unblock
goto menu_firewall_manager

:winupdate
call :run_system winupdate
goto menu_repair

:store_apps
call :run_system store_apps
goto menu_repair

:icons_thumbs
call :run_system icons_thumbs
goto menu_repair

:taskbar_search
call :run_system taskbar_search
goto menu_repair

:fix_audio
call :run_system fix_audio
goto menu_repair

:fix_bluetooth
call :run_system fix_bluetooth
goto menu_repair

:fix_printer
call :run_system fix_printer
goto menu_repair

:restart_services
call :run_system restart_services
goto menu_repair

:services_diagnostic
set "WRTP_RC=5"
cls
echo %CYAN%====================================================%RESET%
echo %YELLOW%          Windows Services Diagnostic%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %WHITE%Checking important Windows services...%RESET%
echo %WHITE%No changes will be made to your system.%RESET%
echo.
echo %CYAN%----------------------------------------------------%RESET%
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$names=@('RpcSs','DcomLaunch','RpcEptMapper','EventLog','PlugPlay','Power','Schedule','ProfSvc','Winmgmt','CryptSvc','Dhcp','Dnscache','BITS','wuauserv','TrustedInstaller','WinDefend','mpssvc','Spooler','WlanSvc','bthserv'); $ok=0;$warn=0;$idle=0;$missing=0; Write-Host ('{0,-24} {1,-12} {2,-10} {3}' -f 'SERVICE','STATUS','STARTUP','RESULT') -ForegroundColor Cyan; Write-Host ('-'*68) -ForegroundColor DarkGray; foreach($n in $names){ $s=Get-CimInstance Win32_Service -Filter ('Name='''+$n+'''') -ErrorAction SilentlyContinue; if(-not $s){Write-Host ('{0,-24} {1,-12} {2,-10} {3}' -f $n,'N/A','N/A','Not Installed') -ForegroundColor DarkGray; $missing++; continue}; if($s.State -eq 'Running'){Write-Host ('{0,-24} {1,-12} {2,-10} {3}' -f $n,$s.State,$s.StartMode,'OK') -ForegroundColor Green; $ok++} elseif($s.StartMode -eq 'Disabled'){Write-Host ('{0,-24} {1,-12} {2,-10} {3}' -f $n,$s.State,$s.StartMode,'ATTENTION') -ForegroundColor Red; $warn++} elseif($s.StartMode -eq 'Auto'){Write-Host ('{0,-24} {1,-12} {2,-10} {3}' -f $n,$s.State,$s.StartMode,'ATTENTION') -ForegroundColor Red; $warn++} else {Write-Host ('{0,-24} {1,-12} {2,-10} {3}' -f $n,$s.State,$s.StartMode,'IDLE') -ForegroundColor Yellow; $idle++}}; Write-Host ''; Write-Host '============================================================' -ForegroundColor Cyan; Write-Host ('Running / OK : '+$ok) -ForegroundColor Green; Write-Host ('Idle / Manual: '+$idle) -ForegroundColor Yellow; Write-Host ('Needs Attention: '+$warn) -ForegroundColor Red; Write-Host ('Not Available : '+$missing) -ForegroundColor DarkGray; Write-Host '============================================================' -ForegroundColor Cyan"

echo.
echo %WHITE%Status Guide:%RESET%
echo %GREEN%[OK]%RESET%      Service is currently running.
echo %YELLOW%[IDLE]%RESET%    Manual service is stopped and may start when needed.
echo %RED%[ATTENTION]%RESET% Automatic service is stopped or service is disabled.
echo %WHITE%[N/A]%RESET%     Service is not installed or not available on this PC.
echo.
echo %YELLOW%Note:%RESET% %WHITE%Some Manual services normally stay stopped until Windows needs them.%RESET%
echo.

call :safe_pause
goto menu_repair

:quickscan
call :run_system quickscan
goto menu_security

:fullscan
call :run_system fullscan
goto menu_security

:offlinescan
call :run_system offlinescan
goto menu_security

:clear_defender_history
call :run_system clear_defender_history
goto menu_security

:fix_defender
call :run_system fix_defender
goto menu_security

:firewall_reset
call :run_system firewall_reset
goto menu_security

:reset_hosts
call :run_system reset_hosts
goto menu_security

:disable_telemetry
call :run_system disable_telemetry
goto menu_security

:enable_telemetry
call :run_system enable_telemetry
goto menu_security

:driver_updater
cls
call :run_driver_engine windows-update
call :safe_pause
goto menu_drivers

:: ----------------------------------------------------
:: Driver Center (engine: WinRTP-Drivers.ps1 next to this file)
:: ----------------------------------------------------
:driver_smart_install
cls
call :run_driver_engine auto
call :safe_pause
goto menu_drivers

:driver_scan
cls
call :run_driver_engine scan
call :safe_pause
goto menu_drivers

:driver_vendor_tools
cls
call :ensure_winget || goto menu_drivers
call :run_driver_engine vendor
call :safe_pause
goto menu_drivers

:driver_from_folder
cls
call :run_driver_engine folder
call :safe_pause
goto menu_drivers

:driver_surface
cls
call :run_driver_engine surface
call :safe_pause
goto menu_drivers

:driver_oem_full
cls
call :ensure_winget || goto menu_drivers
call :run_driver_engine oem
call :safe_pause
goto menu_drivers

:run_driver_engine
if not exist "%~dp0WinRTP-Drivers.ps1" (
    echo %RED%[X] WinRTP-Drivers.ps1 was not found next to this file.%RESET%
    goto :eof
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0WinRTP-Drivers.ps1" -Action %~1
set "WRTP_RC=%errorlevel%"
goto :eof

:backup_drivers
call :run_system backup_drivers
goto menu_drivers

:restore_drivers
call :run_system restore_drivers
goto menu_drivers

:drivers_uninstaller_wizard
call :run_system drivers_uninstaller_wizard
goto menu_drivers

:create_restore_point
call :run_system create_restore_point
goto menu

:change_dns
call :run_system change_dns
goto menu_advanced

:menu_apps
if defined WRTP_GUI exit %WRTP_RC%
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%       Silent Applications Installer ^& Manager%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %GREEN%[1]%RESET% %GREEN%Update Installed Programs (Interactive Wizard)%RESET%
echo %GREEN%[2]%RESET% %RED%Uninstall Installed Programs (Silent Uninstaller)%RESET%
echo %GREEN%[3]%RESET% %YELLOW%Install ALL Core Runtimes (C++, DX, .NET, WebView2, etc..)%RESET%
echo %CYAN%----------------------------------------------------%RESET%
echo %GREEN%[4]%RESET% Google Chrome                  %GREEN%[11]%RESET% WinRAR
echo %GREEN%[5]%RESET% Mozilla Firefox                %GREEN%[12]%RESET% 7-Zip
echo %GREEN%[6]%RESET% Brave Browser                  %GREEN%[13]%RESET% Steam
echo %GREEN%[7]%RESET% Internet Download Manager      %GREEN%[14]%RESET% Epic Games Launcher
echo %GREEN%[8]%RESET% Discord                        %GREEN%[15]%RESET% OBS Studio
echo %GREEN%[9]%RESET% Zoom                           %GREEN%[16]%RESET% VLC Media Player
echo %GREEN%[10]%RESET% WhatsApp Desktop              
echo.
echo %CYAN%----------------------------------------------------%RESET%
echo %GREEN%[S]%RESET% %CYAN%Search ^& Install Custom App (Write App Name)%RESET%
echo %YELLOW%[A] Apps Bundle: pick from 44 programs and install them in one go%RESET%
echo %CYAN%[B] Backup Installed Apps List (Export)%RESET%
echo %CYAN%[R] Restore Apps From Backup (Import)%RESET%
echo %RED%[0] Back to Main Menu%RESET%
echo.
echo %CYAN%----------------------------------------------------%RESET%
set "app_ch="
set /p "app_ch=%YELLOW%Choose Option Number: %RESET%"

if "%app_ch%"=="0" goto menu
if /i "%app_ch%"=="a" goto install_all_apps
if /i "%app_ch%"=="s" goto search_install_app
if /i "%app_ch%"=="b" goto backup_apps_list
if /i "%app_ch%"=="r" goto restore_apps_list
if "%app_ch%"=="1" goto apps_updater_wizard
if "%app_ch%"=="2" goto apps_uninstaller_wizard
if "%app_ch%"=="3" goto install_core_runtimes

if "%app_ch%"=="4" set "app_id=Google.Chrome" & goto install_silent
if "%app_ch%"=="5" set "app_id=Mozilla.Firefox" & goto install_silent
if "%app_ch%"=="6" set "app_id=Brave.Brave" & goto install_silent
if "%app_ch%"=="7" set "app_id=Tonec.InternetDownloadManager" & goto install_silent
if "%app_ch%"=="8" set "app_id=Discord.Discord" & goto install_silent
if "%app_ch%"=="9" set "app_id=Zoom.Zoom" & goto install_silent
if "%app_ch%"=="10" set "app_id=WhatsApp.WhatsApp" & goto install_silent
if "%app_ch%"=="11" set "app_id=RARLab.WinRAR" & goto install_silent
if "%app_ch%"=="12" set "app_id=7zip.7zip" & goto install_silent
if "%app_ch%"=="13" set "app_id=Valve.Steam" & goto install_silent
if "%app_ch%"=="14" set "app_id=EpicGames.EpicGamesLauncher" & goto install_silent
if "%app_ch%"=="15" set "app_id=OBSProject.OBSStudio" & goto install_silent
if "%app_ch%"=="16" set "app_id=VideoLAN.VLC" & goto install_silent
goto menu_apps

:backup_apps_list
set "WRTP_RC=2"
call :ensure_winget || goto menu_apps
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%          Back Up the List of Installed Apps%RESET%
echo %CYAN%====================================================%RESET%
echo.
set "backup_path="
set "backup_default=%USERPROFILE%\Documents\WinRTP\apps_backup.json"
echo %WHITE%Folder or file for the backup. Example: %CYAN%D:\%RESET%
echo %WHITE%Press Enter for:%RESET% %backup_default%
echo.
set /p "backup_path=%YELLOW%Save to: %RESET%"
if not defined backup_path set "backup_path=%backup_default%"
call :json_path backup_path
for %%F in ("%backup_path%") do if not exist "%%~dpF" mkdir "%%~dpF" >nul 2>&1
echo.
echo %YELLOW%Saving the list, please wait...%RESET%
if exist "%backup_path%.new" del /q "%backup_path%.new" >nul 2>&1
"%WRTP_WINGET%" export -o "%backup_path%.new" --source winget --accept-source-agreements
set "WRTP_RC=1"
if exist "%backup_path%.new" move /y "%backup_path%.new" "%backup_path%" >nul 2>&1 && set "WRTP_RC=0"
echo.
if "%WRTP_RC%"=="0" (
    echo %GREEN%[OK] The list was saved:%RESET% "%backup_path%"
    echo %WHITE%It holds the names of the apps that Winget can install again, not their files or settings.%RESET%
) else (
    echo %RED%[X] The list was not saved. Check the folder and the internet connection.%RESET%
)
call :safe_pause
goto menu_apps

:restore_apps_list
set "WRTP_RC=2"
call :ensure_winget || goto menu_apps
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%          Install the Apps From a Backup%RESET%
echo %CYAN%====================================================%RESET%
echo.
set "restore_path="
set "restore_default=%USERPROFILE%\Documents\WinRTP\apps_backup.json"
:: Versions up to 2.2 saved the list here
if not exist "%restore_default%" if exist "C:\WinRTP\apps_backup.json" set "restore_default=C:\WinRTP\apps_backup.json"
echo %WHITE%File of the backup. Example: %CYAN%D:\Backups\apps_backup.json%RESET%
echo %WHITE%Press Enter for:%RESET% %restore_default%
echo.
set /p "restore_path=%YELLOW%File: %RESET%"
if not defined restore_path set "restore_path=%restore_default%"
call :json_path restore_path
echo.
if not exist "%restore_path%" (
    echo %RED%[X] There is no backup file here:%RESET% "%restore_path%"
    set "WRTP_RC=1"
    call :safe_pause
    goto menu_apps
)
echo %YELLOW%Installing the apps of this list. This can take a while...%RESET%
echo.
"%WRTP_WINGET%" import -i "%restore_path%" --accept-source-agreements --accept-package-agreements
set "winget_rc=%errorlevel%"
:: The errors of winget are negative numbers, so "if errorlevel 1" would not see them
set "WRTP_RC=4"
if "%winget_rc%"=="0" set "WRTP_RC=0"
echo.
if "%WRTP_RC%"=="0" (
    echo %GREEN%[OK] All apps of the list are installed.%RESET%
) else (
    echo %YELLOW%[!] Some apps were not installed. Read the text above.%RESET%
)
call :safe_pause
goto menu_apps

:json_path
:: Takes the quotes away and adds the file name when only a folder was given
call set "json_tmp=%%%~1%%"
set "json_tmp=%json_tmp:"=%"
if /i not "%json_tmp:~-5%"==".json" (
    if not "%json_tmp:~-1%"=="\" set "json_tmp=%json_tmp%\"
)
if /i not "%json_tmp:~-5%"==".json" set "json_tmp=%json_tmp%apps_backup.json"
set "%~1=%json_tmp%"
goto :eof

:install_core_runtimes
set "WRTP_RC=2"
call :ensure_winget || goto menu_apps
cls
echo %CYAN%====================================================%RESET%
echo %YELLOW%      Installing ALL Core ^& Legacy Runtimes%RESET%
echo %CYAN%====================================================%RESET%
echo %WHITE%This will install: Modern ^& Legacy Visual C++, DirectX,%RESET%
echo %WHITE%.NET 8, WebView2, XNA Framework, and Java from Oracle.%RESET%
echo %WHITE%Oracle Java is free for personal use. At work, check its licence first.%RESET%
echo.
choice /c YN /n /m "Install all 13? (Y/N): "
if errorlevel 2 goto menu_apps
echo.
echo %RED%[!] Please wait, this might take up to 10 minutes...%RESET%
echo.

set "fail_count=0"
set "pkg_restart="
for %%r in (Microsoft.VCRedist.2015+.x64 Microsoft.VCRedist.2015+.x86 Microsoft.VCRedist.2013.x64 Microsoft.VCRedist.2013.x86 Microsoft.VCRedist.2012.x64 Microsoft.VCRedist.2012.x86 Microsoft.VCRedist.2010.x64 Microsoft.VCRedist.2010.x86 Microsoft.DirectX Microsoft.DotNet.DesktopRuntime.8 Microsoft.EdgeWebView2Runtime Microsoft.XNARedist Oracle.JavaRuntimeEnvironment) do call :install_pkg %%r

echo.
if %fail_count% equ 0 (
    set "WRTP_RC=0"
    echo %GREEN%[OK] All runtimes are installed.%RESET%
    if defined pkg_restart set "WRTP_RC=3"
    if defined pkg_restart echo %YELLOW%Restart the PC to finish.%RESET%
) else (
    set "WRTP_RC=4"
    echo %YELLOW%[!] %fail_count% of 13 runtimes could not be installed.%RESET%
    echo %WHITE%Check your internet connection and try again.%RESET%
)
call :safe_pause
goto menu_apps

:install_silent
set "WRTP_RC=2"
call :ensure_winget || goto menu_apps
echo.
echo %YELLOW%Installing %app_id% Silently... Please wait...%RESET%
"%WRTP_WINGET%" install --id "%app_id%" --silent --accept-source-agreements --accept-package-agreements --source winget
call :winget_result %errorlevel%
call :safe_pause
goto menu_apps

:install_all_apps
set "WRTP_RC=2"
cls
call :ensure_winget || goto menu_apps
call :run_apps_engine menu
call :safe_pause
goto menu_apps

:apps_bundle
set "WRTP_RC=2"
cls
call :ensure_winget || goto menu_apps
if defined app_id (
    call :run_apps_engine install "%app_id%"
) else (
    call :run_apps_engine menu
)
call :safe_pause
goto menu_apps

:run_apps_engine
if not exist "%~dp0WinRTP-Apps.ps1" (
    echo %RED%[X] WinRTP-Apps.ps1 was not found next to this file.%RESET%
    goto :eof
)
if "%~1"=="install" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0WinRTP-Apps.ps1" -Action install -ListFile "%~2"
) else (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0WinRTP-Apps.ps1" -Action menu
)
set "WRTP_RC=%errorlevel%"
goto :eof

:open_gui
if not exist "%~dp0WinRTP-GUI.ps1" (
    echo %RED%[X] WinRTP-GUI.ps1 was not found next to this file.%RESET%
    call :safe_pause
    goto menu
)
echo %GREEN%Opening the graphical interface...%RESET%
start "" powershell -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0WinRTP-GUI.ps1"
exit

:menu_techtools
if defined WRTP_GUI exit %WRTP_RC%
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%                 Technician Tools%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %WHITE%[1]%RESET% PC Health Report (one page, saved to the Desktop)
echo %WHITE%[2]%RESET% Startup Manager (turn startup programs on or off)
echo %WHITE%[3]%RESET% Internet Speed ^& Connection Test
echo %WHITE%[4]%RESET% Network Information (IP, router, DNS, public IP)
echo %WHITE%[5]%RESET% Biggest Files ^& Folders
echo %WHITE%[6]%RESET% Clear Browser Cache (keeps passwords and history)
echo %WHITE%[7]%RESET% Pause / Resume Windows Update
echo %WHITE%[8]%RESET% Windows ^& Office License Status
echo.
echo %RED%[0]%RESET% Back to Main Menu
echo.
echo %CYAN%----------------------------------------------------%RESET%
set "tech_choice="
set /p tech_choice=%YELLOW%Enter your choice: %RESET%
if "%tech_choice%"=="1" goto health_report
if "%tech_choice%"=="2" goto startup_manager
if "%tech_choice%"=="3" goto speed_test
if "%tech_choice%"=="4" goto network_info
if "%tech_choice%"=="5" goto big_files
if "%tech_choice%"=="6" goto browser_cache
if "%tech_choice%"=="7" goto pause_updates
if "%tech_choice%"=="8" goto license_status
if "%tech_choice%"=="0" goto menu
goto menu_techtools

:health_report
cls
call :run_tools_engine health-report
call :safe_pause
goto menu_techtools

:startup_manager
cls
call :run_tools_engine startup
goto menu_techtools

:speed_test
cls
call :run_tools_engine speedtest
call :safe_pause
goto menu_techtools

:network_info
cls
call :run_tools_engine netinfo
call :safe_pause
goto menu_techtools

:big_files
cls
call :run_tools_engine bigfiles
goto menu_techtools

:browser_cache
cls
call :run_tools_engine browser-cache
call :safe_pause
goto menu_techtools

:pause_updates
cls
call :run_tools_engine pause-updates
call :safe_pause
goto menu_techtools

:license_status
cls
call :run_tools_engine activation
call :safe_pause
goto menu_techtools

:run_tools_engine
if not exist "%~dp0WinRTP-Tools.ps1" (
    echo %RED%[X] WinRTP-Tools.ps1 was not found next to this file.%RESET%
    goto :eof
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0WinRTP-Tools.ps1" -Action %~1
set "WRTP_RC=%errorlevel%"
goto :eof

:laptop_test
if not exist "%~dp0WinRTP-LaptopTest.ps1" (
    echo %RED%[X] WinRTP-LaptopTest.ps1 was not found next to this file.%RESET%
    call :safe_pause
    goto menu
)
echo %GREEN%Opening the Laptop Test window...%RESET%
start "" /min powershell -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0WinRTP-LaptopTest.ps1"
goto menu

:apps_uninstaller_wizard
set "WRTP_RC=2"
call :ensure_winget || goto menu_apps
cls
echo %CYAN%====================================================%RESET%
echo %RED%             Applications Silent Uninstaller%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %YELLOW%Loading installed applications list... Please wait...%RESET%
echo.
"%WRTP_WINGET%" list
echo.
echo %CYAN%====================================================%RESET%
echo %WHITE%Please copy and paste the %GREEN%ID%WHITE% or %GREEN%Name%WHITE% of the app you want to delete from the list above.%RESET%
echo %WHITE%Example: %CYAN%Google.Chrome%WHITE% or %CYAN%EpicGamesLauncher%RESET%
echo %RED%[0] Cancel and Back%RESET%
echo %CYAN%====================================================%RESET%
echo.
set "un_app_id="
set /p "un_app_id=%YELLOW%Enter App ID or Name App to UNINSTALL: %RESET%"
if "%un_app_id%"=="0" goto menu_apps
if not defined un_app_id goto menu_apps
echo.
choice /c YN /n /m "Uninstall %un_app_id%? Its settings can be removed too. (Y/N): "
if errorlevel 2 goto menu_apps
echo.
echo %YELLOW%Uninstalling %un_app_id%. Please wait...%RESET%
"%WRTP_WINGET%" uninstall --id "%un_app_id%" --exact --silent
if not "%errorlevel%"=="0" "%WRTP_WINGET%" uninstall "%un_app_id%" --silent
call :winget_result %errorlevel%
call :safe_pause
goto menu_apps

:apps_updater_wizard
set "WRTP_RC=2"
call :ensure_winget || goto menu_apps
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%             Applications Updater Wizard%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %YELLOW%Checking for available updates... Please wait...%RESET%
echo.

"%WRTP_WINGET%" upgrade --source winget
echo.
echo %CYAN%====================================================%RESET%
echo %GREEN%[1]%RESET% Update ALL Apps Automatically
echo %GREEN%[2]%RESET% Update a Specific App (By entering its ID)
echo %RED%[0]%RESET% Cancel and Back
echo %CYAN%====================================================%RESET%
echo.
set "up_choice="
set /p "up_choice=%YELLOW%Enter your choice: %RESET%"

if "%up_choice%"=="0" goto menu_apps
if "%up_choice%"=="" goto menu_apps

if "%up_choice%"=="1" (
    echo.
    echo %YELLOW%Updating ALL applications silently...%RESET%
    "%WRTP_WINGET%" upgrade --all --silent --accept-source-agreements --accept-package-agreements --source winget
    call :winget_updated
    call :safe_pause
    goto menu_apps
)

if "%up_choice%"=="2" goto apps_updater_single
goto apps_updater_wizard

:apps_updater_single
echo.
echo %WHITE%Please copy and paste the %GREEN%ID%WHITE% of the app you want to update from the list above.%RESET%
echo %WHITE%Example: %CYAN%Google.Chrome%RESET%
echo.
set "single_up_id="
set /p "single_up_id=%YELLOW%Enter App ID: %RESET%"

if "%single_up_id%"=="" goto apps_updater_wizard

echo.
echo %YELLOW%Updating %single_up_id% Silently...%RESET%
"%WRTP_WINGET%" upgrade --id "%single_up_id%" --silent --accept-source-agreements --accept-package-agreements --source winget
call :winget_result %errorlevel%
call :safe_pause
if defined WRTP_GUI goto menu_apps
goto apps_updater_wizard

:search_install_app
set "WRTP_RC=2"
call :ensure_winget || goto menu_apps
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%          Search ^& Install Custom Application%RESET%
echo %CYAN%====================================================%RESET%
echo.
set "custom_app="
set /p "custom_app=%YELLOW%Type the name of the app you want to search: %RESET%"

if "%custom_app%"=="" goto menu_apps

echo.
echo %YELLOW%Searching for "%custom_app%" in Microsoft Database...%RESET%
echo %CYAN%----------------------------------------------------%RESET%
echo.

"%WRTP_WINGET%" search "%custom_app%" --source winget
if %errorlevel% neq 0 (
    echo.
    echo %RED%[X] No applications found with the name "%custom_app%".%RESET%
    call :safe_pause
    goto menu_apps
)

echo.
echo %CYAN%----------------------------------------------------%RESET%
echo %WHITE%To install, please copy and paste the %GREEN%ID%WHITE% of the app from the list above.%RESET%
echo %WHITE%Example: %CYAN%Google.Chrome%WHITE% or %CYAN%Brave.Brave%RESET%
echo %RED%[0] Cancel and Back%RESET%
echo %CYAN%----------------------------------------------------%RESET%
echo.

set "app_id_choice="
set /p "app_id_choice=%YELLOW%Enter the App ID to Install: %RESET%"

if "%app_id_choice%"=="0" goto menu_apps
if "%app_id_choice%"=="" goto menu_apps

echo.
echo %YELLOW%Installing %app_id_choice% Silently... Please wait...%RESET%
"%WRTP_WINGET%" install --id "%app_id_choice%" --silent --accept-source-agreements --accept-package-agreements --source winget

call :winget_result %errorlevel%
call :safe_pause
goto menu_apps

:open_msc
:: Started with their program by full path. What belongs to ".msc" files can be changed by every program.
if exist "%SystemRoot%\System32\%~1" (
    start "" "%SystemRoot%\System32\mmc.exe" "%SystemRoot%\System32\%~1"
    exit /b 0
)
echo %RED%[X] %~1 is not part of this edition of Windows.%RESET%
set "WRTP_RC=1"
call :safe_pause
exit /b 1

:open_taskmgr
start taskmgr
goto menu_maintenance

:open_services
call :open_msc services.msc
goto menu_maintenance

:open_devicemgr
call :open_msc devmgmt.msc
goto menu_maintenance

:open_diskcleanup
start cleanmgr
goto menu_maintenance

:open_msconfig
start msconfig
goto menu_maintenance

:open_regedit
start regedit
goto menu_maintenance

:open_startup
"%SystemRoot%\explorer.exe" "shell:startup"
goto menu_maintenance

:open_resmon
start resmon
goto menu_maintenance

:open_eventviewer
call :open_msc eventvwr.msc
goto menu_maintenance

:open_reliability
start perfmon /rel
goto menu_maintenance

:open_wintools
start control admintools
goto menu_maintenance

:open_programs
start "" "%SystemRoot%\System32\control.exe" appwiz.cpl
goto menu_maintenance

:open_networkreset
"%SystemRoot%\explorer.exe" "ms-settings:network-status"
goto menu_maintenance

:open_dxdiag
start dxdiag
goto menu_maintenance

:open_sysinfo
start msinfo32
goto menu_maintenance

:open_temp
"%SystemRoot%\explorer.exe" "%temp%"
goto menu_maintenance

:open_advancedsys
start "" "%SystemRoot%\System32\control.exe" sysdm.cpl
goto menu_maintenance

:open_memorydiag
mdsched.exe
goto menu_maintenance

:open_diskmgmt
call :open_msc diskmgmt.msc
goto menu_maintenance

:open_compmgmt
call :open_msc compmgmt.msc
goto menu_maintenance

:open_gpedit
call :open_msc gpedit.msc
goto menu_maintenance

:open_powercfg
start "" "%SystemRoot%\System32\control.exe" powercfg.cpl
goto menu_maintenance

:open_soundcpl
start "" "%SystemRoot%\System32\control.exe" mmsys.cpl
goto menu_maintenance

:open_ncpa
start "" "%SystemRoot%\System32\control.exe" ncpa.cpl
goto menu_maintenance

:open_taskschd
call :open_msc taskschd.msc
goto menu_maintenance

:open_firewall
call :open_msc wf.msc
goto menu_maintenance

:open_lusrmgr
call :open_msc lusrmgr.msc
goto menu_maintenance

:open_netplwiz
start netplwiz
goto menu_maintenance

:open_perfmon
call :open_msc perfmon.msc
goto menu_maintenance

:open_wusettings
"%SystemRoot%\explorer.exe" "ms-settings:windowsupdate"
goto menu_maintenance

:add_user
call :run_system add_user
goto menu_users

:delete_user
call :run_system delete_user
goto menu_users

:rename_user
call :run_system rename_user
goto menu_users

:change_password
call :run_system change_password
goto menu_users

:grant_admin
call :run_system grant_admin
goto menu_users

:revoke_admin
call :run_system revoke_admin
goto menu_users

:hide_account
call :run_system hide_account
goto menu_users

:unhide_account
call :run_system unhide_account
goto menu_users

:toggle_user_status
call :run_system toggle_user_status
goto menu_users

:toggle_builtin_admin
call :run_system toggle_builtin_admin
goto menu_users

:user_info
call :run_system user_info
goto menu_users

:tweak_menu_delay
call :run_system tweak_menu_delay
goto menu_tweaks

:tweak_win11_menu
call :run_system tweak_win11_menu
goto menu_tweaks

:tweak_lock_screen
call :run_system tweak_lock_screen
goto menu_tweaks

:tweak_visuals
call :run_system tweak_visuals
goto menu_tweaks

:tweak_network
call :run_system tweak_network
goto menu_tweaks

:tweak_bing
call :run_system tweak_bing
goto menu_tweaks

:tweak_sysmain
call :run_system tweak_sysmain
goto menu_tweaks

:tweak_gamedvr
call :run_system tweak_gamedvr
goto menu_tweaks

:tweak_mouse
call :run_system tweak_mouse
goto menu_tweaks

:tweak_hibernation
call :run_system tweak_hibernation
goto menu_tweaks

:tweak_vbs
call :run_system tweak_vbs
goto menu_tweaks

:tweak_power
call :run_system tweak_power
goto menu_tweaks

:tweak_stickykeys
call :run_system tweak_stickykeys
goto menu_tweaks

:tweak_p2p
call :run_system tweak_p2p
goto menu_tweaks

:tweak_all
call :run_system tweak_all
goto menu_tweaks

:tweak_restore
call :run_system tweak_restore
goto menu_tweaks

:wo_win_activate
set "WRTP_RC=2"
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%                 Activate Windows%RESET%
echo %CYAN%====================================================%RESET%
echo.

call :wo_show_windows_summary

echo.
set "WO_WINKEY="
set /p "WO_WINKEY=%YELLOW%Enter your Windows product key (B=Back): %RESET%"

if /i "%WO_WINKEY%"=="B" goto menu_windows_office
if not defined WO_WINKEY goto menu_windows_office
call :wo_check_key WO_WINKEY || goto menu_windows_office

echo.
choice /c YN /n /m "Activate Windows now? (Y=Activate / N=Cancel): "

if errorlevel 2 goto wo_win_cancel_activation

echo.
echo %YELLOW%Installing Windows product key...%RESET%
echo.

<nul set /p "=%GREEN%"
cscript //nologo "%SystemRoot%\System32\slmgr.vbs" /ipk %WO_WINKEY%
set "WO_IPK_RESULT=%ERRORLEVEL%"
<nul set /p "=%RESET%"

if not "%WO_IPK_RESULT%"=="0" (
    echo.
    echo %RED%[X] Windows rejected the product key.%RESET%
    echo %YELLOW%The key may be invalid or not compatible with this Windows edition.%RESET%
    echo.
    set "WO_WINKEY="
    set "WRTP_RC=1"
    call :safe_pause
    goto menu_windows_office
)

echo %YELLOW%Activating Windows...%RESET%
echo.

cscript //nologo "%SystemRoot%\System32\slmgr.vbs" /ato
set "WO_ATO_RESULT=%ERRORLEVEL%"

set "WRTP_RC=0"
if not "%WO_ATO_RESULT%"=="0" (
    set "WRTP_RC=4"
    echo %RED%[X] Windows activation did not complete successfully.%RESET%
    echo %YELLOW%The product key is installed, but Windows could not activate it.%RESET%
    echo.
) else (
    echo %GREEN%[OK] Windows activation command completed.%RESET%
    echo.
)

echo %CYAN%----------------------------------------------------%RESET%
echo %WHITE%Updated Windows License Details:%RESET%
echo %CYAN%----------------------------------------------------%RESET%
echo.

call :wo_show_windows_summary

set "WO_WINKEY="
set "WO_IPK_RESULT="
set "WO_ATO_RESULT="

echo.
call :safe_pause
goto menu_windows_office

:wo_win_cancel_activation
echo.
echo %YELLOW%Activation cancelled.%RESET%
echo %WHITE%The existing Windows key/license was not changed.%RESET%

set "WO_WINKEY="

echo.
call :safe_pause
goto menu_windows_office

:wo_win_convert
set "WRTP_RC=2"
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%              Change Windows Edition%RESET%
echo %CYAN%====================================================%RESET%
echo.

call :wo_show_current_edition

set "WO_BEFORE_SKU=%WO_CURRENT_SKU%"
set "WO_BEFORE_NAME=%WO_CURRENT_NAME%"

echo.

set "WO_TARGETS_FILE=%WRTP_TMP%\windows_targets_%RANDOM%.txt"
set "WO_TARGET_COUNT=0"
set "WO_TARGET_ID="
set "WO_TARGET_NAME="
set "WO_WINKEY="

dism /English /online /Get-TargetEditions > "%WO_TARGETS_FILE%" 2>&1

echo %CYAN%Available Target Editions:%RESET%
echo.

for /f "tokens=4" %%E in ('findstr /i /c:"Target Edition :" "%WO_TARGETS_FILE%"') do call :wo_add_target %%E

del /q "%WO_TARGETS_FILE%" >nul 2>&1

if "%WO_TARGET_COUNT%"=="0" (
    echo %YELLOW%[!] No built-in target editions with official public keys were found.%RESET%
)

echo.
echo %YELLOW%[C]%RESET% Use Custom Product Key
echo %RED%[0]%RESET% Back
echo.

set "WO_TARGET_CHOICE="
set /p "WO_TARGET_CHOICE=%YELLOW%Choose target number or C: %RESET%"

if /i "%WO_TARGET_CHOICE%"=="C" goto wo_custom_edition_key
if "%WO_TARGET_CHOICE%"=="0" goto menu_windows_office

call set "WO_TARGET_ID=%%WO_OPTION_%WO_TARGET_CHOICE%_ID%%"
call set "WO_TARGET_NAME=%%WO_OPTION_%WO_TARGET_CHOICE%_NAME%%"
call set "WO_WINKEY=%%WO_OPTION_%WO_TARGET_CHOICE%_KEY%%"

if not defined WO_WINKEY goto wo_invalid_target

echo.
echo %WHITE%Selected Target:%RESET% %GREEN%%WO_TARGET_NAME%%RESET%
echo.
echo %YELLOW%This uses the public volume key (KMS client key) that Microsoft lists for this edition.%RESET%
echo %YELLOW%It changes the edition but it is not a licence. If this Windows is activated now, it is not%RESET%
echo %YELLOW%activated any more afterwards, unless you own a licence for the new edition or your company%RESET%
echo %YELLOW%has a KMS server. With a key of your own, choose C in the list instead.%RESET%
echo.

choice /c YN /n /m "Apply this edition change now? (Y/N): "

if errorlevel 2 goto wo_conversion_cancelled

echo.
echo %YELLOW%Starting Windows edition change...%RESET%
echo.

changepk.exe /ProductKey %WO_WINKEY%
set "WO_CHANGE_RESULT=%ERRORLEVEL%"
set "WRTP_RC=3"
if not "%WO_CHANGE_RESULT%"=="0" set "WRTP_RC=1"

echo.
echo %CYAN%----------------------------------------------------%RESET%
echo %WHITE%Edition after the attempt:%RESET%
echo %CYAN%----------------------------------------------------%RESET%

call :wo_show_current_edition

if /i "%WO_CURRENT_SKU%"=="%WO_TARGET_ID%" (
    set "WRTP_RC=0"
    echo %GREEN%[OK] Windows edition changed successfully.%RESET%
	echo.
    echo %WHITE%Previous Edition:%RESET% %WO_BEFORE_NAME%
    echo %WHITE%New Edition:%RESET% %GREEN%%WO_CURRENT_NAME%%RESET%
) else (
    if not "%WO_CHANGE_RESULT%"=="0" (
        echo.
        echo %RED%[X] The product key is not compatible with this edition change.%RESET%
        echo %WHITE%Windows remains on:%RESET% %GREEN%%WO_BEFORE_NAME%%RESET%
    ) else (
        echo.
        echo %YELLOW%[!] The Windows edition has not changed yet.%RESET%
        echo %YELLOW%A restart may be required to complete the edition change.%RESET%
        echo %WHITE%Current Edition:%RESET% %GREEN%%WO_CURRENT_NAME%%RESET%
    )
)

echo.
call :wo_show_windows_summary

set "WO_WINKEY="
set "WO_TARGET_ID="
set "WO_TARGET_NAME="
set "WO_TARGET_CHOICE="
set "WO_CHANGE_RESULT="
set "WO_BEFORE_SKU="
set "WO_BEFORE_NAME="

echo.
call :safe_pause
goto menu_windows_office

:wo_custom_edition_key
set "WRTP_RC=2"
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%             Custom Windows Product Key%RESET%
echo %CYAN%====================================================%RESET%
echo.
call :wo_show_current_edition
echo.
echo %WHITE%Enter your own Windows product key.%RESET%
echo %YELLOW%Windows will determine whether the key supports an edition change.%RESET%
echo.
set "WO_CUSTOM_KEY="
set /p "WO_CUSTOM_KEY=%YELLOW%Product Key (B=Back): %RESET%"
if not defined WO_CUSTOM_KEY goto wo_win_convert
if /i "%WO_CUSTOM_KEY%"=="B" goto wo_win_convert
call :wo_check_key WO_CUSTOM_KEY || goto wo_custom_edition_key
echo.
echo %WHITE%The product key format is correct.%RESET%
echo %YELLOW%Windows will decide whether the key is valid and compatible with this edition.%RESET%
echo.
choice /c YN /n /m "Apply this product key and attempt edition change? (Y/N): "
if errorlevel 2 (
    set "WO_CUSTOM_KEY="
    goto wo_win_convert
)
echo.
echo %YELLOW%Applying custom Windows product key...%RESET%
echo.
changepk.exe /ProductKey %WO_CUSTOM_KEY%
set "WO_CHANGE_RESULT=%ERRORLEVEL%"
set "WRTP_RC=3"
if not "%WO_CHANGE_RESULT%"=="0" set "WRTP_RC=1"
echo.
echo %CYAN%----------------------------------------------------%RESET%
echo %WHITE%Windows Edition After The Attempt:%RESET%
echo %CYAN%----------------------------------------------------%RESET%
echo.
call :wo_show_current_edition
if /i not "%WO_CURRENT_SKU%"=="%WO_BEFORE_SKU%" (
    set "WRTP_RC=0"
    echo %GREEN%[OK] Windows edition changed successfully.%RESET%
    echo.
    echo %WHITE%Previous Edition:%RESET% %WO_BEFORE_NAME%
    echo %WHITE%New Edition:%RESET% %GREEN%%WO_CURRENT_NAME%%RESET%
) else (
    if not "%WO_CHANGE_RESULT%"=="0" (
        echo %RED%[X] The product key is not compatible with the current Windows edition.%RESET%
		echo.
        echo %WHITE%No edition change was made.%RESET%
        echo %WHITE%Windows remains on:%RESET% %GREEN%%WO_BEFORE_NAME%%RESET%
    ) else (
        echo.
        echo %YELLOW%[!] The Windows edition has not changed yet.%RESET%
        echo %YELLOW%A restart may be required to complete the edition change.%RESET%
        echo %WHITE%Current Edition:%RESET% %GREEN%%WO_CURRENT_NAME%%RESET%
    )
)
echo.
call :wo_show_windows_summary
set "WO_CUSTOM_KEY="
set "WO_CHANGE_RESULT="
set "WO_BEFORE_SKU="
set "WO_BEFORE_NAME="
echo.
call :safe_pause
goto menu_windows_office

:wo_invalid_target
echo.
echo %RED%[X] Invalid choice. No key was applied.%RESET%

set "WO_TARGET_ID="
set "WO_WINKEY="
set "WO_TARGET_NAME="
set "WO_TARGET_CHOICE="

echo.
call :safe_pause
goto menu_windows_office

:wo_conversion_cancelled
echo.
echo %YELLOW%Edition change cancelled. No key was applied.%RESET%

set "WO_TARGET_ID="
set "WO_WINKEY="
set "WO_TARGET_NAME="
set "WO_TARGET_CHOICE="

echo.
call :safe_pause
goto menu_windows_office

:wo_add_target
set "WO_CANDIDATE_ID=%~1"

call :wo_map_target

if not defined WO_WINKEY exit /b

if /i "%WO_CURRENT_SKU:~0,4%"=="Core" if not "%WO_CANDIDATE_ID%"=="ProfessionalEducation" if not "%WO_CANDIDATE_ID%"=="ProfessionalEducationN" if not "%WO_CANDIDATE_ID%"=="Education" if not "%WO_CANDIDATE_ID%"=="EducationN" exit /b

set /a WO_TARGET_COUNT+=1

call set "WO_OPTION_%WO_TARGET_COUNT%_ID=%WO_CANDIDATE_ID%"
call set "WO_OPTION_%WO_TARGET_COUNT%_NAME=%WO_TARGET_NAME%"
call set "WO_OPTION_%WO_TARGET_COUNT%_KEY=%WO_WINKEY%"

echo %WHITE%[%WO_TARGET_COUNT%]%RESET% %WO_TARGET_NAME%

exit /b

:wo_map_target
set "WO_TARGET_NAME="
set "WO_WINKEY="

if /i "%WO_CANDIDATE_ID%"=="Professional" set "WO_TARGET_NAME=Windows Pro"
if /i "%WO_CANDIDATE_ID%"=="Professional" set "WO_WINKEY=W269N-WFGWX-YVC9B-4J6C9-T83GX"

if /i "%WO_CANDIDATE_ID%"=="ProfessionalN" set "WO_TARGET_NAME=Windows Pro N"
if /i "%WO_CANDIDATE_ID%"=="ProfessionalN" set "WO_WINKEY=MH37W-N47XK-V7XM9-C7227-GCQG9"

if /i "%WO_CANDIDATE_ID%"=="ProfessionalWorkstation" set "WO_TARGET_NAME=Windows Pro for Workstations"
if /i "%WO_CANDIDATE_ID%"=="ProfessionalWorkstation" set "WO_WINKEY=NRG8B-VKK3Q-CXVCJ-9G2XF-6Q84J"

if /i "%WO_CANDIDATE_ID%"=="ProfessionalWorkstationN" set "WO_TARGET_NAME=Windows Pro for Workstations N"
if /i "%WO_CANDIDATE_ID%"=="ProfessionalWorkstationN" set "WO_WINKEY=9FNHH-K3HBT-3W4TD-6383H-6XYWF"

if /i "%WO_CANDIDATE_ID%"=="ProfessionalEducation" set "WO_TARGET_NAME=Windows Pro Education"
if /i "%WO_CANDIDATE_ID%"=="ProfessionalEducation" set "WO_WINKEY=6TP4R-GNPTD-KYYHQ-7B7DP-J447Y"

if /i "%WO_CANDIDATE_ID%"=="ProfessionalEducationN" set "WO_TARGET_NAME=Windows Pro Education N"
if /i "%WO_CANDIDATE_ID%"=="ProfessionalEducationN" set "WO_WINKEY=YVWGF-BXNMC-HTQYQ-CPQ99-66QFC"

if /i "%WO_CANDIDATE_ID%"=="Education" set "WO_TARGET_NAME=Windows Education"
if /i "%WO_CANDIDATE_ID%"=="Education" set "WO_WINKEY=NW6C2-QMPVW-D7KKK-3GKT6-VCFB2"

if /i "%WO_CANDIDATE_ID%"=="EducationN" set "WO_TARGET_NAME=Windows Education N"
if /i "%WO_CANDIDATE_ID%"=="EducationN" set "WO_WINKEY=2WH4N-8QGBV-H22JP-CT43Q-MDWWJ"

if /i "%WO_CANDIDATE_ID%"=="Enterprise" set "WO_TARGET_NAME=Windows Enterprise"
if /i "%WO_CANDIDATE_ID%"=="Enterprise" set "WO_WINKEY=NPPR9-FWDCX-D2C8J-H872K-2YT43"

if /i "%WO_CANDIDATE_ID%"=="EnterpriseN" set "WO_TARGET_NAME=Windows Enterprise N"
if /i "%WO_CANDIDATE_ID%"=="EnterpriseN" set "WO_WINKEY=DPH2V-TTNVB-4X9Q3-TJR4H-KHJW4"

if /i "%WO_CANDIDATE_ID%"=="EnterpriseG" set "WO_TARGET_NAME=Windows Enterprise G"
if /i "%WO_CANDIDATE_ID%"=="EnterpriseG" set "WO_WINKEY=YYVX9-NTFWV-6MDM3-9PT4T-4M68B"

if /i "%WO_CANDIDATE_ID%"=="EnterpriseGN" set "WO_TARGET_NAME=Windows Enterprise G N"
if /i "%WO_CANDIDATE_ID%"=="EnterpriseGN" set "WO_WINKEY=44RPN-FTY23-9VTTB-MP9BX-T84FV"

if /i "%WO_CANDIDATE_ID%"=="EnterpriseS" set "WO_TARGET_NAME=Windows Enterprise LTSC"
if /i "%WO_CANDIDATE_ID%"=="EnterpriseS" set "WO_WINKEY=M7XTQ-FN8P6-TTKYV-9D4CC-J462D"

if /i "%WO_CANDIDATE_ID%"=="EnterpriseSN" set "WO_TARGET_NAME=Windows Enterprise N LTSC"
if /i "%WO_CANDIDATE_ID%"=="EnterpriseSN" set "WO_WINKEY=92NFX-8DJQP-P6BBQ-THF9C-7CG2H"

exit /b

:wo_office_convert
set "WRTP_RC=2"
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%        Change Office License Type / Edition%RESET%
echo %CYAN%====================================================%RESET%
echo.

set "WO_OFFICE_PRODUCT_IDS="

for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\Microsoft\Office\ClickToRun\Inventory\Office\16.0" /v OfficeProductReleaseIds 2^>nul ^| findstr /i "OfficeProductReleaseIds"') do (
    set "WO_OFFICE_PRODUCT_IDS=%%B"
)

if not defined WO_OFFICE_PRODUCT_IDS (
    for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\Microsoft\Office\ClickToRun\Configuration" /v ProductReleaseIds 2^>nul ^| findstr /i "ProductReleaseIds"') do (
        set "WO_OFFICE_PRODUCT_IDS=%%B"
    )
)

if not defined WO_OFFICE_PRODUCT_IDS (
    echo %RED%[X] Could not detect a supported Click-to-Run Office installation.%RESET%
    echo.
    echo %YELLOW%This feature currently supports Click-to-Run Office installations only.%RESET%
    echo.
    call :safe_pause
    goto menu_windows_office
)

echo %GREEN%[OK] Microsoft Office installation detected.%RESET%
echo.
echo %CYAN%----------------------------------------------------%RESET%
echo %WHITE%Detected Office Product ID(s):%RESET%
echo %CYAN%----------------------------------------------------%RESET%
echo.
echo %GREEN%%WO_OFFICE_PRODUCT_IDS%%RESET%
echo.

set "WO_OFFICE_LICENSE_TYPE=Unknown"
set "WO_OFFICE_HAS_VOLUME="
set "WO_OFFICE_HAS_RETAIL="

echo(%WO_OFFICE_PRODUCT_IDS%| findstr /i "Volume" >nul && set "WO_OFFICE_HAS_VOLUME=1"
echo(%WO_OFFICE_PRODUCT_IDS%| findstr /i "Retail" >nul && set "WO_OFFICE_HAS_RETAIL=1"

if defined WO_OFFICE_HAS_VOLUME set "WO_OFFICE_LICENSE_TYPE=Volume"
if defined WO_OFFICE_HAS_RETAIL set "WO_OFFICE_LICENSE_TYPE=Retail"

if defined WO_OFFICE_HAS_VOLUME if defined WO_OFFICE_HAS_RETAIL set "WO_OFFICE_LICENSE_TYPE=Mixed"

echo %WHITE%Detected License Type:%RESET% %GREEN%%WO_OFFICE_LICENSE_TYPE%%RESET%
echo.

call :wo_build_office_conversion_list

if "%WO_OFFICE_MATCH_COUNT%"=="0" (
    echo %YELLOW%[!] No direct Retail/Volume conversion is configured for the detected Office products.%RESET%
    echo.
    echo %WHITE%Detected Product IDs:%RESET%
    echo %GREEN%%WO_OFFICE_PRODUCT_IDS%%RESET%
    echo.
    echo %RED%[0]%RESET% Back
    echo.
    call :safe_pause
    goto menu_windows_office
)

echo %CYAN%Available Conversion(s):%RESET%
echo.

for /l %%N in (1,1,%WO_OFFICE_MATCH_COUNT%) do call :wo_print_office_conversion %%N

echo.
echo %RED%[0]%RESET% Back
echo.

set "WO_OFFICE_CONVERT_CHOICE="
set /p "WO_OFFICE_CONVERT_CHOICE=%YELLOW%Choose an option: %RESET%"

if "%WO_OFFICE_CONVERT_CHOICE%"=="0" goto menu_windows_office

set "WO_OFFICE_VALID_CHOICE="

for /l %%N in (1,1,%WO_OFFICE_MATCH_COUNT%) do (
    if "%WO_OFFICE_CONVERT_CHOICE%"=="%%N" set "WO_OFFICE_VALID_CHOICE=1"
)

if not defined WO_OFFICE_VALID_CHOICE goto wo_office_convert

call :wo_select_office_conversion "%WO_OFFICE_CONVERT_CHOICE%"

if not defined WO_OFFICE_TARGET_ID goto wo_office_convert

goto wo_office_convert_confirm

:wo_office_convert_confirm
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%           Office Conversion Confirmation%RESET%
echo %CYAN%====================================================%RESET%
echo.

echo %WHITE%Current Product:%RESET% %GREEN%%WO_OFFICE_SOURCE_ID%%RESET%
echo %WHITE%Target Product:%RESET% %GREEN%%WO_OFFICE_TARGET_ID%%RESET%
echo.

echo %YELLOW%No changes have been made yet.%RESET%
echo.

choice /c YN /n /m "Start Office conversion now? (Y/N): "

if errorlevel 2 goto wo_office_convert
if errorlevel 1 goto wo_office_convert_prepare

:wo_office_convert_prepare
set "WRTP_RC=1"
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%            Preparing Office Conversion%RESET%
echo %CYAN%====================================================%RESET%
echo.

echo %WHITE%Current Product:%RESET% %GREEN%%WO_OFFICE_SOURCE_ID%%RESET%
echo %WHITE%Target Product:%RESET% %GREEN%%WO_OFFICE_TARGET_ID%%RESET%
set "WO_OFFICE_PLATFORM="
set "WO_OFFICE_ARCH="

for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\Microsoft\Office\ClickToRun\Configuration" /v Platform 2^>nul ^| findstr /i "Platform"') do (
    set "WO_OFFICE_PLATFORM=%%B"
)

if /i "%WO_OFFICE_PLATFORM%"=="x64" set "WO_OFFICE_ARCH=64"
if /i "%WO_OFFICE_PLATFORM%"=="x86" set "WO_OFFICE_ARCH=32"

if not defined WO_OFFICE_ARCH (
    echo.
    echo %RED%[X] Could not detect the installed Office architecture.%RESET%
    echo.
    call :safe_pause
    goto menu_windows_office
)

echo %WHITE%Office Architecture:%RESET% %GREEN%%WO_OFFICE_ARCH%-bit%RESET%
echo.
set "WO_OFFICE_EXCLUDE_LIST="

echo(%WO_OFFICE_SOURCE_ID%| findstr /i /b "ProPlus" >nul
if errorlevel 1 goto wo_office_build_xml
set "WO_OFFICE_ROOT="

if "%WO_OFFICE_ARCH%"=="64" if exist "%ProgramFiles%\Microsoft Office\root\Office16" set "WO_OFFICE_ROOT=%ProgramFiles%\Microsoft Office\root\Office16"
if "%WO_OFFICE_ARCH%"=="32" if exist "%ProgramFiles(x86)%\Microsoft Office\root\Office16" set "WO_OFFICE_ROOT=%ProgramFiles(x86)%\Microsoft Office\root\Office16"
if not defined WO_OFFICE_ROOT if exist "%ProgramFiles%\Microsoft Office\root\Office16" set "WO_OFFICE_ROOT=%ProgramFiles%\Microsoft Office\root\Office16"

if not defined WO_OFFICE_ROOT (
    echo.
    echo %RED%[X] Could not locate the installed Office applications.%RESET%
    echo.
    call :safe_pause
    goto menu_windows_office
)

set "WO_HAS_WORD="
set "WO_HAS_EXCEL="
set "WO_HAS_POWERPOINT="
set "WO_HAS_OUTLOOK="
set "WO_HAS_ACCESS="
set "WO_HAS_ONENOTE="
set "WO_HAS_PUBLISHER="
set "WO_HAS_LYNC="

if exist "%WO_OFFICE_ROOT%\WINWORD.EXE" set "WO_HAS_WORD=1"
if exist "%WO_OFFICE_ROOT%\EXCEL.EXE" set "WO_HAS_EXCEL=1"
if exist "%WO_OFFICE_ROOT%\POWERPNT.EXE" set "WO_HAS_POWERPOINT=1"
if exist "%WO_OFFICE_ROOT%\OUTLOOK.EXE" set "WO_HAS_OUTLOOK=1"
if exist "%WO_OFFICE_ROOT%\MSACCESS.EXE" set "WO_HAS_ACCESS=1"
if exist "%WO_OFFICE_ROOT%\ONENOTE.EXE" set "WO_HAS_ONENOTE=1"
if exist "%WO_OFFICE_ROOT%\MSPUB.EXE" set "WO_HAS_PUBLISHER=1"
if exist "%WO_OFFICE_ROOT%\LYNC.EXE" set "WO_HAS_LYNC=1"

set "WO_OFFICE_EXCLUDE_LIST="

if not defined WO_HAS_WORD set "WO_OFFICE_EXCLUDE_LIST=%WO_OFFICE_EXCLUDE_LIST% Word"
if not defined WO_HAS_EXCEL set "WO_OFFICE_EXCLUDE_LIST=%WO_OFFICE_EXCLUDE_LIST% Excel"
if not defined WO_HAS_POWERPOINT set "WO_OFFICE_EXCLUDE_LIST=%WO_OFFICE_EXCLUDE_LIST% PowerPoint"
if not defined WO_HAS_OUTLOOK set "WO_OFFICE_EXCLUDE_LIST=%WO_OFFICE_EXCLUDE_LIST% Outlook"
if not defined WO_HAS_ACCESS set "WO_OFFICE_EXCLUDE_LIST=%WO_OFFICE_EXCLUDE_LIST% Access"
if not defined WO_HAS_ONENOTE set "WO_OFFICE_EXCLUDE_LIST=%WO_OFFICE_EXCLUDE_LIST% OneNote"
if not defined WO_HAS_PUBLISHER set "WO_OFFICE_EXCLUDE_LIST=%WO_OFFICE_EXCLUDE_LIST% Publisher"
if not defined WO_HAS_LYNC set "WO_OFFICE_EXCLUDE_LIST=%WO_OFFICE_EXCLUDE_LIST% Lync"

echo.
echo %CYAN%----------------------------------------------------%RESET%
echo %WHITE%Installed Office Apps Before Conversion:%RESET%
echo %CYAN%----------------------------------------------------%RESET%
echo.

if defined WO_HAS_WORD echo %GREEN%[OK]%RESET% Word
if defined WO_HAS_EXCEL echo %GREEN%[OK]%RESET% Excel
if defined WO_HAS_POWERPOINT echo %GREEN%[OK]%RESET% PowerPoint
if defined WO_HAS_OUTLOOK echo %GREEN%[OK]%RESET% Outlook
if defined WO_HAS_ACCESS echo %GREEN%[OK]%RESET% Access
if defined WO_HAS_ONENOTE echo %GREEN%[OK]%RESET% OneNote
if defined WO_HAS_PUBLISHER echo %GREEN%[OK]%RESET% Publisher
if defined WO_HAS_LYNC echo %GREEN%[OK]%RESET% Skype for Business

echo.
echo %CYAN%Apps that will NOT be installed:%RESET%
echo.

if defined WO_OFFICE_EXCLUDE_LIST (
    for %%A in (%WO_OFFICE_EXCLUDE_LIST%) do echo %YELLOW%[-]%RESET% %%A
) else (
    echo %YELLOW%None%RESET%
)

echo.
:wo_office_build_xml
set "WRTP_RC=1"
set "WO_OFFICE_XML=%WRTP_TMP%\Office_Convert_%RANDOM%.xml"

(
echo ^<Configuration^>
echo   ^<Add OfficeClientEdition="%WO_OFFICE_ARCH%" Channel="%WO_OFFICE_TARGET_CHANNEL%" AllowCdnFallback="TRUE"^>
echo     ^<Product ID="%WO_OFFICE_TARGET_ID%"^>
echo       ^<Language ID="MatchInstalled" TargetProduct="%WO_OFFICE_SOURCE_ID%" /^>
) > "%WO_OFFICE_XML%"

if defined WO_OFFICE_EXCLUDE_LIST (
    for %%A in (%WO_OFFICE_EXCLUDE_LIST%) do (
        >> "%WO_OFFICE_XML%" echo       ^<ExcludeApp ID="%%A" /^>
    )
)

(
echo     ^</Product^>
echo   ^</Add^>
echo   ^<Remove All="FALSE"^>
echo     ^<Product ID="%WO_OFFICE_SOURCE_ID%" /^>
echo   ^</Remove^>
echo   ^<Display Level="Full" AcceptEULA="TRUE" /^>
echo ^</Configuration^>
) >> "%WO_OFFICE_XML%"

echo %GREEN%[OK] Office conversion configuration created.%RESET%
echo.
echo %WHITE%Configuration File:%RESET%
echo %GREEN%%WO_OFFICE_XML%%RESET%
echo.
set "WO_ODT_DIR=%WRTP_TMP%\ODT_%RANDOM%"
set "WO_ODT_PACKAGE=%WO_ODT_DIR%\OfficeDeploymentTool.exe"
set "WO_ODT_SETUP=%WO_ODT_DIR%\setup.exe"

if not exist "%WO_ODT_DIR%" mkdir "%WO_ODT_DIR%"
call :find_winget

if errorlevel 1 (
    echo.
    echo %RED%[X] Windows Package Manager ^(winget^) was not found.%RESET%
    echo %YELLOW%Office Deployment Tool could not be downloaded automatically.%RESET%
    echo.
	
	call :wo_cleanup_office_temp
	
    call :safe_pause
    goto menu_windows_office
)

echo.
echo %YELLOW%Downloading the latest Office Deployment Tool from Microsoft...%RESET%
echo.

"%WRTP_WINGET%" download --id Microsoft.OfficeDeploymentTool --exact --download-directory "%WO_ODT_DIR%" --accept-package-agreements --accept-source-agreements --disable-interactivity

if not "%errorlevel%"=="0" (
    echo.
    echo %RED%[X] Failed to download Office Deployment Tool.%RESET%
    echo.

    call :wo_cleanup_office_temp

    call :safe_pause
    goto menu_windows_office
)

set "WO_ODT_PACKAGE="

for /f "delims=" %%F in ('dir /b /a-d "%WO_ODT_DIR%\Office Deployment Tool_*.exe" 2^>nul') do (
    set "WO_ODT_PACKAGE=%WO_ODT_DIR%\%%F"
)

if not defined WO_ODT_PACKAGE (
    echo.
    echo %RED%[X] Office Deployment Tool package was not found after download.%RESET%
    echo.

    call :wo_cleanup_office_temp

    call :safe_pause
    goto menu_windows_office
)

echo.
echo %GREEN%[OK] Office Deployment Tool downloaded successfully.%RESET%
echo.
echo %YELLOW%Extracting Office Deployment Tool...%RESET%
echo.

"%WO_ODT_PACKAGE%" /quiet /passive /extract:"%WO_ODT_DIR%"

if not exist "%WO_ODT_SETUP%" (
    echo.
    echo %RED%[X] Failed to extract Office Deployment Tool.%RESET%
    echo %YELLOW%setup.exe was not found after extraction.%RESET%
    echo.

    call :wo_cleanup_office_temp

    call :safe_pause
    goto menu_windows_office
)

echo %GREEN%[OK] Office Deployment Tool extracted successfully.%RESET%
echo.
echo %WHITE%Setup File:%RESET%
echo %GREEN%%WO_ODT_SETUP%%RESET%
echo.
echo.

echo %YELLOW%Starting Office conversion...%RESET%
echo.
echo %WHITE%Please keep this window open until the process finishes.%RESET%
echo.

"%WO_ODT_SETUP%" /configure "%WO_OFFICE_XML%"
set "WO_ODT_RESULT=%ERRORLEVEL%"
set "WRTP_RC=0"
if not "%WO_ODT_RESULT%"=="0" set "WRTP_RC=1"

echo.

if not "%WO_ODT_RESULT%"=="0" (
    echo %RED%[X] Office Deployment Tool returned an error.%RESET%
    echo %WHITE%Exit Code:%RESET% %WO_ODT_RESULT%
    echo.
) else (
    echo %GREEN%[OK] Office Deployment Tool finished the configuration process.%RESET%
    echo.
)
echo.

call :wo_cleanup_office_temp

call :safe_pause
goto menu_windows_office

:wo_office_uninstall
set "WRTP_RC=2"
cls
echo %CYAN%====================================================%RESET%
echo %RED%          Uninstall Microsoft Office Completely%RESET%
echo %CYAN%====================================================%RESET%
echo.

set "WO_UNINSTALL_PRODUCT_IDS="

for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\Microsoft\Office\ClickToRun\Inventory\Office\16.0" /v OfficeProductReleaseIds 2^>nul ^| findstr /i "OfficeProductReleaseIds"') do (
    set "WO_UNINSTALL_PRODUCT_IDS=%%B"
)

if not defined WO_UNINSTALL_PRODUCT_IDS (
    for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\Microsoft\Office\ClickToRun\Configuration" /v ProductReleaseIds 2^>nul ^| findstr /i "ProductReleaseIds"') do (
        set "WO_UNINSTALL_PRODUCT_IDS=%%B"
    )
)

if not defined WO_UNINSTALL_PRODUCT_IDS (
    echo %YELLOW%[!] No supported Click-to-Run Office installation was detected.%RESET%
    echo.
    call :safe_pause
    goto menu_windows_office
)

echo %GREEN%[OK] Microsoft Office installation detected.%RESET%
echo.
echo %CYAN%----------------------------------------------------%RESET%
echo %WHITE%Detected Office Product ID(s):%RESET%
echo %CYAN%----------------------------------------------------%RESET%
echo.
echo %GREEN%%WO_UNINSTALL_PRODUCT_IDS%%RESET%
echo.

echo %RED%WARNING:%RESET%
echo %WHITE%This option will completely remove Microsoft Office Click-to-Run products.%RESET%
echo %WHITE%This may also remove installed Project and Visio Click-to-Run products.%RESET%
echo.
echo %YELLOW%Your personal documents will not be intentionally deleted.%RESET%
echo.

choice /c YN /n /m "Continue with complete Office removal? (Y/N): "

if errorlevel 2 goto menu_windows_office
if errorlevel 1 goto wo_office_uninstall_prepare

:wo_office_uninstall_prepare
set "WRTP_RC=1"
cls
echo %CYAN%====================================================%RESET%
echo %RED%             Preparing Office Removal%RESET%
echo %CYAN%====================================================%RESET%
echo.

echo %WHITE%Detected Product(s):%RESET%
echo %GREEN%%WO_UNINSTALL_PRODUCT_IDS%%RESET%
echo.

set "WO_UNINSTALL_XML=%WRTP_TMP%\Office_Uninstall_%RANDOM%.xml"

(
echo ^<Configuration^>
echo   ^<Remove All="TRUE" /^>
echo ^</Configuration^>
) > "%WO_UNINSTALL_XML%"

echo %GREEN%[OK] Office removal configuration created.%RESET%
echo.
echo %WHITE%Configuration File:%RESET%
echo %GREEN%%WO_UNINSTALL_XML%%RESET%
echo.

set "WO_UNINSTALL_ODT_DIR=%WRTP_TMP%\ODT_Uninstall_%RANDOM%"
set "WO_UNINSTALL_ODT_PACKAGE="
set "WO_UNINSTALL_ODT_SETUP=%WO_UNINSTALL_ODT_DIR%\setup.exe"

if not exist "%WO_UNINSTALL_ODT_DIR%" mkdir "%WO_UNINSTALL_ODT_DIR%"

call :find_winget

if errorlevel 1 (
    echo.
    echo %RED%[X] Windows Package Manager ^(winget^) was not found.%RESET%
    echo %YELLOW%Office Deployment Tool could not be downloaded automatically.%RESET%
    echo.

    call :wo_cleanup_office_temp

    call :safe_pause
    goto menu_windows_office
)

echo %YELLOW%Downloading the latest Office Deployment Tool from Microsoft...%RESET%
echo.

"%WRTP_WINGET%" download --id Microsoft.OfficeDeploymentTool --exact --download-directory "%WO_UNINSTALL_ODT_DIR%" --accept-package-agreements --accept-source-agreements --disable-interactivity

if not "%errorlevel%"=="0" (
    echo.
    echo %RED%[X] Failed to download Office Deployment Tool.%RESET%
    echo.

    call :wo_cleanup_office_temp

    call :safe_pause
    goto menu_windows_office
)

for /f "delims=" %%F in ('dir /b /a-d "%WO_UNINSTALL_ODT_DIR%\Office Deployment Tool_*.exe" 2^>nul') do (
    set "WO_UNINSTALL_ODT_PACKAGE=%WO_UNINSTALL_ODT_DIR%\%%F"
)

if not defined WO_UNINSTALL_ODT_PACKAGE (
    echo.
    echo %RED%[X] Office Deployment Tool package was not found after download.%RESET%
    echo.

    call :wo_cleanup_office_temp

    call :safe_pause
    goto menu_windows_office
)

echo.
echo %GREEN%[OK] Office Deployment Tool downloaded successfully.%RESET%
echo.
echo %YELLOW%Extracting Office Deployment Tool...%RESET%
echo.

"%WO_UNINSTALL_ODT_PACKAGE%" /quiet /passive /extract:"%WO_UNINSTALL_ODT_DIR%"

if not exist "%WO_UNINSTALL_ODT_SETUP%" (
    echo.
    echo %RED%[X] Failed to extract Office Deployment Tool.%RESET%
    echo %YELLOW%setup.exe was not found after extraction.%RESET%
    echo.

    call :wo_cleanup_office_temp

    call :safe_pause
    goto menu_windows_office
)

echo %GREEN%[OK] Office Deployment Tool extracted successfully.%RESET%
echo.
echo %WHITE%Setup File:%RESET%
echo %GREEN%%WO_UNINSTALL_ODT_SETUP%%RESET%
echo.

echo.

echo.
echo %RED%Starting complete Microsoft Office removal...%RESET%
echo.
echo %WHITE%Please keep this window open until the process finishes.%RESET%
echo.

pushd "%WO_UNINSTALL_ODT_DIR%"
setup.exe /configure "%WO_UNINSTALL_XML%"
set "WO_UNINSTALL_RESULT=%ERRORLEVEL%"
set "WRTP_RC=0"
if not "%WO_UNINSTALL_RESULT%"=="0" set "WRTP_RC=1"
popd

echo.

if not "%WO_UNINSTALL_RESULT%"=="0" (
    echo %RED%[X] Office Deployment Tool returned an error during removal.%RESET%
    echo %WHITE%Exit Code:%RESET% %WO_UNINSTALL_RESULT%
    echo.
) else (
    echo %GREEN%[OK] Office Deployment Tool finished the removal process.%RESET%
    echo.
)

call :wo_cleanup_office_temp

call :safe_pause
goto menu_windows_office

:wo_cleanup_office_temp

if defined WO_OFFICE_XML if exist "%WO_OFFICE_XML%" (
    del /q "%WO_OFFICE_XML%" >nul 2>&1
)

if defined WO_ODT_DIR if exist "%WO_ODT_DIR%" (
    rd /s /q "%WO_ODT_DIR%" >nul 2>&1
)

if defined WO_UNINSTALL_XML if exist "%WO_UNINSTALL_XML%" (
    del /q "%WO_UNINSTALL_XML%" >nul 2>&1
)

if defined WO_UNINSTALL_ODT_DIR if exist "%WO_UNINSTALL_ODT_DIR%" (
    rd /s /q "%WO_UNINSTALL_ODT_DIR%" >nul 2>&1
)

set "WO_OFFICE_XML="
set "WO_ODT_DIR="
set "WO_ODT_PACKAGE="
set "WO_ODT_SETUP="

set "WO_UNINSTALL_XML="
set "WO_UNINSTALL_ODT_DIR="
set "WO_UNINSTALL_ODT_PACKAGE="
set "WO_UNINSTALL_ODT_SETUP="

exit /b

:wo_build_office_conversion_list

for /l %%N in (1,1,50) do (
    set "WO_MAP_SRC_%%N="
    set "WO_MAP_TGT_%%N="
    set "WO_MAP_NAME_%%N="
    set "WO_MAP_CHANNEL_%%N="
)

set /a WO_OFFICE_MATCH_COUNT=0

for %%I in (%WO_OFFICE_PRODUCT_IDS:,= %) do call :wo_register_office_conversion "%%~I"

exit /b

:wo_add_office_conversion

set /a WO_OFFICE_MATCH_COUNT+=1

set "WO_MAP_SRC_%WO_OFFICE_MATCH_COUNT%=%~1"
set "WO_MAP_TGT_%WO_OFFICE_MATCH_COUNT%=%~2"
set "WO_MAP_NAME_%WO_OFFICE_MATCH_COUNT%=%~3"
set "WO_MAP_CHANNEL_%WO_OFFICE_MATCH_COUNT%=%~4"

exit /b

:wo_register_office_conversion

set "WO_MAP_TEST_ID=%~1"

call :wo_match_office_pair "%WO_MAP_TEST_ID%" "ProPlus2019" "Office 2019 Professional Plus" "PerpetualVL2019"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "Access2019" "Access 2019" "PerpetualVL2019"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "Excel2019" "Excel 2019" "PerpetualVL2019"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "Outlook2019" "Outlook 2019" "PerpetualVL2019"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "PowerPoint2019" "PowerPoint 2019" "PerpetualVL2019"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "ProjectPro2019" "Project Professional 2019" "PerpetualVL2019"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "ProjectStd2019" "Project Standard 2019" "PerpetualVL2019"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "Publisher2019" "Publisher 2019" "PerpetualVL2019"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "VisioPro2019" "Visio Professional 2019" "PerpetualVL2019"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "VisioStd2019" "Visio Standard 2019" "PerpetualVL2019"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "Word2019" "Word 2019" "PerpetualVL2019"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "SkypeforBusiness2019" "Skype for Business 2019" "PerpetualVL2019"

call :wo_match_office_pair "%WO_MAP_TEST_ID%" "ProPlus2021" "Office 2021 Professional Plus" "PerpetualVL2021"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "Access2021" "Access 2021" "PerpetualVL2021"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "Excel2021" "Excel 2021" "PerpetualVL2021"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "Outlook2021" "Outlook 2021" "PerpetualVL2021"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "PowerPoint2021" "PowerPoint 2021" "PerpetualVL2021"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "ProjectPro2021" "Project Professional 2021" "PerpetualVL2021"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "ProjectStd2021" "Project Standard 2021" "PerpetualVL2021"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "Publisher2021" "Publisher 2021" "PerpetualVL2021"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "VisioPro2021" "Visio Professional 2021" "PerpetualVL2021"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "VisioStd2021" "Visio Standard 2021" "PerpetualVL2021"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "Word2021" "Word 2021" "PerpetualVL2021"

call :wo_match_office_pair "%WO_MAP_TEST_ID%" "ProPlus2024" "Office 2024 Professional Plus" "PerpetualVL2024"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "Access2024" "Access 2024" "PerpetualVL2024"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "Excel2024" "Excel 2024" "PerpetualVL2024"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "Outlook2024" "Outlook 2024" "PerpetualVL2024"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "PowerPoint2024" "PowerPoint 2024" "PerpetualVL2024"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "ProjectPro2024" "Project Professional 2024" "PerpetualVL2024"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "ProjectStd2024" "Project Standard 2024" "PerpetualVL2024"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "VisioPro2024" "Visio Professional 2024" "PerpetualVL2024"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "VisioStd2024" "Visio Standard 2024" "PerpetualVL2024"
call :wo_match_office_pair "%WO_MAP_TEST_ID%" "Word2024" "Word 2024" "PerpetualVL2024"

exit /b

:wo_match_office_pair

if /i "%~1"=="%~2Volume" (
    call :wo_add_office_conversion "%~1" "%~2Retail" "%~3 Retail" "Current"
)

if /i "%~1"=="%~2Retail" (
    call :wo_add_office_conversion "%~1" "%~2Volume" "%~3 Volume" "%~4"
)

exit /b

:wo_print_office_conversion

set "WO_MAP_PRINT_NAME="
call set "WO_MAP_PRINT_NAME=%%WO_MAP_NAME_%~1%%"

echo %WHITE%[%~1]%RESET% %WO_MAP_PRINT_NAME%

exit /b

:wo_select_office_conversion

set "WO_OFFICE_SOURCE_ID="
set "WO_OFFICE_TARGET_ID="
set "WO_OFFICE_TARGET_NAME="
set "WO_OFFICE_TARGET_CHANNEL="

call set "WO_OFFICE_SOURCE_ID=%%WO_MAP_SRC_%~1%%"
call set "WO_OFFICE_TARGET_ID=%%WO_MAP_TGT_%~1%%"
call set "WO_OFFICE_TARGET_NAME=%%WO_MAP_NAME_%~1%%"
call set "WO_OFFICE_TARGET_CHANNEL=%%WO_MAP_CHANNEL_%~1%%"

exit /b

:wo_office_activate
set "WRTP_RC=2"
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%             Activate Microsoft Office%RESET%
echo %CYAN%====================================================%RESET%
echo.

call :wo_find_ospp

if not defined WO_OSPP goto wo_no_ospp

echo %GREEN%[OK] Office licensing script found:%RESET%
echo %WHITE%"%WO_OSPP%"%RESET%
echo.

echo %CYAN%----------------------------------------------------%RESET%
echo %WHITE%Detected Installed Office License Details:%RESET%
echo %CYAN%----------------------------------------------------%RESET%
echo.

cscript //nologo "%WO_OSPP%" /dstatus

echo.
echo %WHITE%OSPP.VBS applies to supported volume-licensed Office versions.%RESET%
echo %YELLOW%Microsoft 365 Apps/subscription activation is not handled by OSPP.VBS.%RESET%
echo.

set "WO_OFFICEKEY="
set /p "WO_OFFICEKEY=%YELLOW%Enter your Office volume-license key (B=Back): %RESET%"

if /i "%WO_OFFICEKEY%"=="B" goto menu_windows_office
if not defined WO_OFFICEKEY goto menu_windows_office
call :wo_check_key WO_OFFICEKEY || goto menu_windows_office

echo.
:: Asked before the key goes in. Taking a key out again could remove the one that Office works with now.
choice /c YN /n /m "Install this key and activate Office now? (Y/N): "

if errorlevel 2 (
    set "WO_OFFICEKEY="
    goto menu_windows_office
)

echo.
echo %YELLOW%Installing Office product key...%RESET%
echo.

cscript //nologo "%WO_OSPP%" /inpkey:%WO_OFFICEKEY%

echo.
echo %YELLOW%Activating Microsoft Office...%RESET%
echo.

cscript //nologo "%WO_OSPP%" /act
set "WRTP_RC=9"

echo.
echo %CYAN%----------------------------------------------------%RESET%
echo %WHITE%Updated Office License Details:%RESET%
echo %CYAN%----------------------------------------------------%RESET%
echo.

cscript //nologo "%WO_OSPP%" /dstatus

set "WO_OFFICEKEY="

echo.
call :safe_pause
goto menu_windows_office

:wo_win_remove_key
set "WRTP_RC=2"
cls
echo %CYAN%====================================================%RESET%
echo %RED%         Remove Installed Windows Product Key%RESET%
echo %CYAN%====================================================%RESET%
echo.

call :wo_show_windows_summary

echo.
echo %YELLOW%WARNING:%RESET%
echo %WHITE%This removes the installed Windows product key locally.%RESET%
echo %WHITE%A digital license may still activate Windows automatically.%RESET%
echo.

choice /c YN /n /m "Remove the installed Windows key now? (Y/N): "

if errorlevel 2 goto menu_windows_office

echo.
echo %YELLOW%Removing Windows product key...%RESET%
echo.

cscript //nologo "%SystemRoot%\System32\slmgr.vbs" /upk
set "slmgr_rc=%errorlevel%"
set "WRTP_RC=0"
if not "%slmgr_rc%"=="0" set "WRTP_RC=1"

echo.
cscript //nologo "%SystemRoot%\System32\slmgr.vbs" /cpky

echo.
echo %CYAN%----------------------------------------------------%RESET%
echo %WHITE%Windows License Status After Removal:%RESET%
echo %CYAN%----------------------------------------------------%RESET%
echo.

call :wo_show_windows_summary

echo.
call :safe_pause
goto menu_windows_office

:wo_office_remove_key
set "WRTP_RC=2"
cls
echo %CYAN%====================================================%RESET%
echo %RED%         Remove Detected Office Product Keys%RESET%
echo %CYAN%====================================================%RESET%
echo.

call :wo_find_ospp

if not defined WO_OSPP goto wo_no_ospp

echo %WHITE%Current Office Licenses and Installed Key Suffixes:%RESET%
echo.

cscript //nologo "%WO_OSPP%" /dstatus

echo.
echo %RED%WARNING:%RESET%
echo %WHITE%This attempts to remove all detected Office volume-license keys locally.%RESET%
echo %WHITE%It does NOT revoke the license from Microsoft or your organization.%RESET%
echo.

choice /c YN /n /m "Remove detected Office key(s) now? (Y/N): "

if errorlevel 2 goto menu_windows_office

set "WO_FOUND_OFFICE_KEY="

for /f "tokens=8" %%K in ('cscript //nologo "%WO_OSPP%" /dstatus ^| findstr /i /c:"Last 5 characters of installed product key:"') do (
    set "WO_FOUND_OFFICE_KEY=1"
    echo.
    echo Removing detected Office key ending in %%K...
    cscript //nologo "%WO_OSPP%" /unpkey:%%K
    set "WRTP_RC=9"
)

if not defined WO_FOUND_OFFICE_KEY (
    echo.
    echo %YELLOW%No matching installed Office key suffix was detected by OSPP.VBS.%RESET%
)

echo.
echo %CYAN%----------------------------------------------------%RESET%
echo %WHITE%Office License Status After Removal Attempt:%RESET%
echo %CYAN%----------------------------------------------------%RESET%
echo.

cscript //nologo "%WO_OSPP%" /dstatus

echo.
call :safe_pause
goto menu_windows_office

:wo_check_key
:: A key has five groups of five letters and digits. Nothing else is passed on to Windows.
powershell.exe -NoProfile -Command "if ([Environment]::GetEnvironmentVariable('%~1').Trim() -match '^[A-Za-z0-9]{5}(-[A-Za-z0-9]{5}){4}$') { exit 0 }; exit 1" >nul 2>&1
if not errorlevel 1 exit /b 0
set "%~1="
echo.
echo %RED%[X] This is not a product key.%RESET% A key looks like this: XXXXX-XXXXX-XXXXX-XXXXX-XXXXX
set "WRTP_RC=2"
call :safe_pause
exit /b 1

:wo_no_ospp
set "WRTP_RC=1"
echo.
echo %RED%[X] Could not find OSPP.VBS in common Office installation folders.%RESET%
echo.
echo %WHITE%The OSPP route is for supported volume-licensed Office versions.%RESET%
echo %YELLOW%Microsoft 365 Apps/subscription activation is managed in the Office app.%RESET%
echo.

call :safe_pause
goto menu_windows_office

:wo_find_ospp
set "WO_OSPP="

if exist "%ProgramFiles%\Microsoft Office\root\Office16\OSPP.VBS" set "WO_OSPP=%ProgramFiles%\Microsoft Office\root\Office16\OSPP.VBS"

if not defined WO_OSPP if exist "%ProgramFiles(x86)%\Microsoft Office\root\Office16\OSPP.VBS" set "WO_OSPP=%ProgramFiles(x86)%\Microsoft Office\root\Office16\OSPP.VBS"

if not defined WO_OSPP if exist "%ProgramFiles%\Microsoft Office\Office16\OSPP.VBS" set "WO_OSPP=%ProgramFiles%\Microsoft Office\Office16\OSPP.VBS"

if not defined WO_OSPP if exist "%ProgramFiles(x86)%\Microsoft Office\Office16\OSPP.VBS" set "WO_OSPP=%ProgramFiles(x86)%\Microsoft Office\Office16\OSPP.VBS"

if not defined WO_OSPP if exist "%ProgramFiles%\Microsoft Office\Office15\OSPP.VBS" set "WO_OSPP=%ProgramFiles%\Microsoft Office\Office15\OSPP.VBS"

if not defined WO_OSPP if exist "%ProgramFiles(x86)%\Microsoft Office\Office15\OSPP.VBS" set "WO_OSPP=%ProgramFiles(x86)%\Microsoft Office\Office15\OSPP.VBS"

exit /b

:wo_show_current_edition
set "WO_CURRENT_SKU="
set "WO_CURRENT_NAME="

for /f "tokens=3" %%E in ('reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v EditionID ^| findstr /i "EditionID"') do set "WO_CURRENT_SKU=%%E"

set "WO_CURRENT_NAME=%WO_CURRENT_SKU%"

if /i "%WO_CURRENT_SKU%"=="Core" set "WO_CURRENT_NAME=Home"
if /i "%WO_CURRENT_SKU%"=="CoreSingleLanguage" set "WO_CURRENT_NAME=Home Single Language"
if /i "%WO_CURRENT_SKU%"=="CoreCountrySpecific" set "WO_CURRENT_NAME=Home China"

if /i "%WO_CURRENT_SKU%"=="Professional" set "WO_CURRENT_NAME=Pro"
if /i "%WO_CURRENT_SKU%"=="ProfessionalN" set "WO_CURRENT_NAME=Pro N"

if /i "%WO_CURRENT_SKU%"=="ProfessionalEducation" set "WO_CURRENT_NAME=Pro Education"
if /i "%WO_CURRENT_SKU%"=="ProfessionalEducationN" set "WO_CURRENT_NAME=Pro Education N"

if /i "%WO_CURRENT_SKU%"=="ProfessionalWorkstation" set "WO_CURRENT_NAME=Pro for Workstations"
if /i "%WO_CURRENT_SKU%"=="ProfessionalWorkstationN" set "WO_CURRENT_NAME=Pro for Workstations N"

if /i "%WO_CURRENT_SKU%"=="Enterprise" set "WO_CURRENT_NAME=Enterprise"
if /i "%WO_CURRENT_SKU%"=="EnterpriseN" set "WO_CURRENT_NAME=Enterprise N"

if /i "%WO_CURRENT_SKU%"=="EnterpriseS" set "WO_CURRENT_NAME=Enterprise LTSC"
if /i "%WO_CURRENT_SKU%"=="EnterpriseSN" set "WO_CURRENT_NAME=Enterprise N LTSC"

if /i "%WO_CURRENT_SKU%"=="Education" set "WO_CURRENT_NAME=Education"
if /i "%WO_CURRENT_SKU%"=="EducationN" set "WO_CURRENT_NAME=Education N"

if not defined WO_CURRENT_NAME set "WO_CURRENT_NAME=Unknown"

echo %WHITE%Current Edition:%RESET% %GREEN%%WO_CURRENT_NAME%%RESET%

exit /b

:wo_show_windows_summary
cscript //nologo "%SystemRoot%\System32\slmgr.vbs" /dlv | findstr /i /c:"Name:" /c:"Description:" /c:"Product Key Channel:" /c:"License Status:"

if errorlevel 1 (
    echo %YELLOW%Windows license summary unavailable.%RESET%
    echo %WHITE%Check Settings ^> System ^> Activation.%RESET%
)

exit /b

:safe_pause
:: The window reads the result here, in case the person closes this console instead of pressing a key
if defined WRTP_GUI if defined WINRTP_RESULT >"%WRTP_TMP%\result_%WINRTP_RESULT%.txt" echo %WRTP_RC%
echo.
echo %CYAN%----------------------------------------------------%RESET%
echo %YELLOW%Press any key to continue...%RESET%

powershell -NoProfile -Command "Start-Sleep -Milliseconds 100; try{$Host.UI.RawUI.FlushInputBuffer()}catch{}; [void]$Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')" >nul 2>&1

exit /b

:about
cls
echo %CYAN%====================================================%RESET%
echo %GREEN%                 About ^& Contact%RESET%
echo %CYAN%====================================================%RESET%
echo.
echo %YELLOW%        Created By Eng / Khaled Shahien%RESET%
echo %WHITE%Version:%RESET% %WRTP_VERSION% GUI Edition
echo.
set "about_any="
if defined C_WHATSAPP  set "about_any=1" & echo %GREEN%[1]%RESET% WhatsApp  : %C_WHATSAPP%
if defined C_FACEBOOK  set "about_any=1" & echo %GREEN%[2]%RESET% Facebook  : %C_FACEBOOK%
if defined C_INSTAGRAM set "about_any=1" & echo %GREEN%[3]%RESET% Instagram : %C_INSTAGRAM%
if defined C_LINKEDIN  set "about_any=1" & echo %GREEN%[4]%RESET% LinkedIn  : %C_LINKEDIN%
if defined C_GITHUB    set "about_any=1" & echo %GREEN%[5]%RESET% GitHub    : %C_GITHUB%
if defined C_UPWORK    set "about_any=1" & echo %GREEN%[6]%RESET% Upwork    : %C_UPWORK%
if defined C_YOUTUBE   set "about_any=1" & echo %GREEN%[7]%RESET% YouTube   : %C_YOUTUBE%
if defined C_EMAIL     set "about_any=1" & echo %GREEN%[8]%RESET% Gmail     : %C_EMAIL%
if not defined about_any echo %WHITE%Contact links will be added soon.%RESET%
echo.
echo %RED%[0]%RESET% Back to Main Menu
echo %CYAN%----------------------------------------------------%RESET%
set "about_ch="
set /p "about_ch=%YELLOW%Choose a link to open: %RESET%"
if "%about_ch%"=="1" if defined C_WHATSAPP  "%SystemRoot%\explorer.exe" "%C_WHATSAPP%"
if "%about_ch%"=="2" if defined C_FACEBOOK  "%SystemRoot%\explorer.exe" "%C_FACEBOOK%"
if "%about_ch%"=="3" if defined C_INSTAGRAM "%SystemRoot%\explorer.exe" "%C_INSTAGRAM%"
if "%about_ch%"=="4" if defined C_LINKEDIN  "%SystemRoot%\explorer.exe" "%C_LINKEDIN%"
if "%about_ch%"=="5" if defined C_GITHUB    "%SystemRoot%\explorer.exe" "%C_GITHUB%"
if "%about_ch%"=="6" if defined C_UPWORK    "%SystemRoot%\explorer.exe" "%C_UPWORK%"
if "%about_ch%"=="7" if defined C_YOUTUBE   "%SystemRoot%\explorer.exe" "%C_YOUTUBE%"
if "%about_ch%"=="8" if defined C_EMAIL     "%SystemRoot%\explorer.exe" "mailto:%C_EMAIL%"
if "%about_ch%"=="0" goto menu
goto about

:: --- CALL FUNCTIONS ---

:find_winget
:: Sets WRTP_WINGET to the full path of Winget in Program Files. The short name "winget" belongs to a folder
:: that every program of the person can write to.
if defined WRTP_WINGET exit /b 0
for /f "delims=" %%W in ('powershell -NoProfile -ExecutionPolicy Bypass -Command ". ($env:WRTP_DIR + 'WinRTP-Core.ps1'); Get-WrtpWinget"') do set "WRTP_WINGET=%%W"
if defined WRTP_WINGET exit /b 0
exit /b 1

:ensure_winget
:: Ends with 0 when Winget is ready. Callers go back to the menu when it is not.
call :find_winget && exit /b 0
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0WinRTP-System.ps1" -Action get_winget
set "WRTP_RC=%errorlevel%"
if not "%WRTP_RC%"=="0" goto ensure_winget_failed
:: It is ready now. The caller has not done anything yet, so the result stays "cancelled" until it does.
set "WRTP_RC=2"
call :find_winget && exit /b 0
set "WRTP_RC=1"
:ensure_winget_failed
call :safe_pause
exit /b 1

:winget_updated
:: winget ends with an error when a single program could not be updated. Its errors are negative numbers, so
:: "if errorlevel 1" would not see them.
set "winget_rc=%errorlevel%"
set "WRTP_RC=4"
if "%winget_rc%"=="0" set "WRTP_RC=0"
if "%winget_rc%"=="-1978335189" set "WRTP_RC=0"
if "%winget_rc%"=="-1978334967" set "WRTP_RC=3"
if "%winget_rc%"=="-1978334965" set "WRTP_RC=3"
echo.
if "%WRTP_RC%"=="0" echo %GREEN%[OK] All programs are up to date.%RESET%
if "%WRTP_RC%"=="3" echo %YELLOW%[OK] Updated. Restart the PC to finish.%RESET%
if "%WRTP_RC%"=="4" echo %YELLOW%[!] Some programs were not updated. Read the text above.%RESET%
goto :eof

:winget_result
:: The codes of winget: https://github.com/microsoft/winget-cli/blob/master/doc/windows/package-manager/winget/returnCodes.md
set "WRTP_RC=1"
if "%~1"=="0" set "WRTP_RC=0"
if "%~1"=="-1978335135" set "WRTP_RC=5"
if "%~1"=="-1978335189" set "WRTP_RC=5"
if "%~1"=="-1978334963" set "WRTP_RC=5"
if "%~1"=="-1978334967" set "WRTP_RC=3"
if "%~1"=="-1978334965" set "WRTP_RC=3"
echo.
if "%WRTP_RC%"=="0" echo %GREEN%[OK] Done.%RESET%
if "%WRTP_RC%"=="3" echo %YELLOW%[OK] Done. Restart the PC to finish.%RESET%
if "%WRTP_RC%"=="5" echo %GREEN%[OK] It is installed already and up to date.%RESET%
if "%~1"=="-1978335215" echo %RED%[X] The downloaded file is not the one that its maker published, so Winget did not run it. Try again later.%RESET%& goto :eof
if "%~1"=="-1978334966" echo %RED%[X] Restart the PC, then try again.%RESET%& goto :eof
if "%WRTP_RC%"=="1" echo %RED%[X] Winget could not do it (code %~1). Check the ID and the internet connection.%RESET%
goto :eof

:install_pkg
echo %YELLOW%Installing: %~1...%RESET%
"%WRTP_WINGET%" install --id "%~1" --silent --accept-source-agreements --accept-package-agreements --source winget >nul 2>&1
set "pkg_rc=%errorlevel%"
if "%pkg_rc%"=="0" goto :eof
if "%pkg_rc%"=="-1978335135" goto :eof
if "%pkg_rc%"=="-1978335189" goto :eof
if "%pkg_rc%"=="-1978334963" goto :eof
if "%pkg_rc%"=="-1978334967" set "pkg_restart=1" & goto :eof
if "%pkg_rc%"=="-1978334965" set "pkg_restart=1" & goto :eof
set /a fail_count+=1
echo %RED%    [X] Failed: %~1%RESET%
goto :eof
