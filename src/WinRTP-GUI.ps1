<#
    Windows Repair Tool Pro (WinRTP) - GUI & Arabic Edition
    Created By Eng / Khaled Shahien

    A modern WPF front-end for WindowsRepairToolPro.bat. Every tool card runs the
    matching function of the batch engine (WindowsRepairToolPro.bat --run <label>)
    in its own console window, and the window shows how it ended. Tweaks are switches that
    work without a console. Requires Windows PowerShell 5.1 (built into Windows 10/11).

    To look at the window without administrator rights:
      powershell -STA -ExecutionPolicy Bypass -File WinRTP-GUI.ps1 -Preview
#>

param(
    # Opens the window without administrator rights, only to look at it. No tool can be started.
    [switch]$Preview,
    # Used by the tests: builds the window and returns before it is shown
    [switch]$Load
)
# Modules of the Documents folder can be changed by every program, and this file runs as administrator
$env:PSModulePath = $PSHOME + '\Modules'
$ErrorActionPreference = 'Stop'

# ------------------------------------------------------------------
# Elevation + STA
# ------------------------------------------------------------------
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
$isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$needSta = [Threading.Thread]::CurrentThread.ApartmentState -ne 'STA'
if (-not $Preview -and (-not $isAdmin -or $needSta)) {
    $argList = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`""
    # When the person answers No to Windows, there is nothing more to do
    if (-not $isAdmin) { try { Start-Process ($PSHOME + '\powershell.exe') -Verb RunAs -ArgumentList $argList } catch { exit } }
    else { Start-Process ($PSHOME + '\powershell.exe') -ArgumentList $argList }
    exit
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml

# ------------------------------------------------------------------
# Constants
# ------------------------------------------------------------------
$AppRoot   = Split-Path -Parent $PSCommandPath
$BatPath   = Join-Path $AppRoot 'WindowsRepairToolPro.bat'
$AvatarPath = Join-Path $AppRoot 'assets\avatar.jpg'
$Version   = ''
try { $Version = ([IO.File]::ReadAllText((Join-Path $AppRoot 'Version.txt'))).Trim() } catch { $Version = '?' }
$CreatedBy = 'Created By Eng / Khaled Shahien'

# ==================================================================
#  CONTACT LINKS  -  edit the Url values below (empty = hidden)
#  WhatsApp: https://wa.me/<country code + number>   Email: mailto:<address>
# ==================================================================
$Contacts = @(
    @{ Id='whatsapp';  Name='WhatsApp';  Url='https://wa.me/201001439704'; Display='+20 100 143 9704'; Color='#25D366'; Glyph=0xE717; Letter='' }
    @{ Id='facebook';  Name='Facebook';  Url='https://www.facebook.com/khaled.shahien.2025'; Color='#1877F2'; Glyph=0;      Letter='f' }
    @{ Id='instagram'; Name='Instagram'; Url='https://www.instagram.com/5aled_shahien'; Color='#E1306C'; Glyph=0xE722; Letter='' }
    @{ Id='linkedin';  Name='LinkedIn';  Url='https://www.linkedin.com/in/khaled-shahien'; Color='#0A66C2'; Glyph=0;      Letter='in' }
    @{ Id='github';    Name='GitHub';    Url='https://github.com/Khaled-shahien'; Color='#E6EDF3'; Glyph=0xE943; Letter='' }
    @{ Id='upwork';    Name='Upwork';    Url='https://www.upwork.com/freelancers/~01cd6a34a0fb62ad73'; Color='#14A800'; Glyph=0;      Letter='Up' }
    @{ Id='email';     Name='Gmail';     Url='mailto:shahienk856@gmail.com'; Display='shahienk856@gmail.com'; Color='#EA4335'; Glyph=0xE715; Letter='' }
    @{ Id='youtube';   Name='YouTube';   Url='https://www.youtube.com/@Khaled-Shahien'; Color='#FF0033'; Glyph=0xE768; Letter='' }
)

# Settings, undo list, history and tweaks are shared with the console engine
$CorePath = Join-Path $AppRoot 'WinRTP-Core.ps1'
if (-not (Test-Path -LiteralPath $CorePath)) {
    [void][Windows.MessageBox]::Show('WinRTP-Core.ps1 was not found next to WinRTP-GUI.ps1. Copy the whole folder and try again.', 'WinRTP', 'OK', 'Error')
    exit 1
}
. $CorePath

$SettingsDir  = Join-Path $env:APPDATA 'WinRTP-GUI'
$SettingsFile = Join-Path $SettingsDir 'settings.json'

# ------------------------------------------------------------------
# UI strings (English / Arabic)
# ------------------------------------------------------------------
$Str = @{
    en = @{
        AppSub        = 'GUI Edition'
        Home          = 'Home'
        HomeTitle     = 'Hello, {0}'
        HomeSub       = 'Repair, clean and tune Windows from one place.'
        HeroTag       = 'Windows Repair Tool Pro'
        SearchHint    = 'Search all tools...  (Ctrl+F)'
        QuickActions  = 'Quick actions'
        Categories    = 'All categories'
        ThisPC        = 'This PC'
        OS            = 'Windows'
        CPU           = 'Processor'
        RAM           = 'Memory'
        Disk          = 'System drive'
        Uptime        = 'Uptime'
        GPU           = 'Graphics'
        Loading       = 'Loading...'
        NotAvailable  = 'Not available'
        UsedOf        = '{0} used of {1}'
        FreeOf        = '{0} free of {1}'
        UptimeFmt     = '{0}d {1}h {2}m'
        CoresFmt      = '{0} cores  ·  {1} threads'
        Safe          = 'Safe'
        Caution       = 'Caution'
        Risky         = 'Risky'
        OpenBadge     = 'Opens'
        ConfirmTitle  = 'Are you sure?'
        UndoKept      = 'The earlier settings are written down. You can put them back from "Undo & activity".'
        UndoPoint     = 'WinRTP cannot put this back by itself, but a restore point can.'
        UndoNo        = 'This cannot be undone.'
        UndoNone      = 'It does not change any setting for good.'
        UndoSelf      = 'You can take it back with a tool in the same section.'
        UndoApp       = 'You can remove what it installs in Settings > Apps.'
        Yes           = 'Continue'
        No            = 'Cancel'
        RestoreFirst  = 'Restore point first'
        RestorePoint  = 'Create Restore Point'
        Console       = 'Classic'
        Language      = 'العربية'
        Started       = 'Started: {0}  -  follow the steps in the console window.'
        Opened        = 'Opened: {0}'
        Ready         = 'Ready  -  running as Administrator'
        Preview       = 'Preview  -  tools are turned off'
        PreviewOnly   = 'This is a preview. Start WinRTP normally to use its tools.'
        AlreadyRuns   = '{0} is already running. Look for its console window.'
        PointWaits    = 'A restore point is being made already. {0} starts after it.'
        NotInWindows  = '{0} is not part of this edition of Windows.'
        ResDone       = 'Done'
        ResFailed     = 'Did not work'
        ResCancelled  = 'Cancelled'
        ResRestart    = 'Restart needed'
        ResPartly     = 'Partly done'
        ResSeen       = 'Nothing changed'
        ResClosed     = 'Closed early'
        ResFinished   = 'Finished, see its messages'
        ResultLine    = '{0}: {1}'
        PointFailed   = 'The restore point was not made, so "{0}" was not started.'
        SwitchOn      = 'On'
        SwitchOff     = 'Off'
        SwitchUnknown = 'Not known'
        TweakUnknown  = 'The state of {0} could not be read. Checking again...'
        AlreadyOn     = '{0} was on already.'
        AlreadyOff    = '{0} was off already.'
        TurnedOn      = '{0}: turned on'
        TurnedOff     = '{0}: turned off'
        TweakFailed   = '{0} could not be changed: {1}'
        AfterRestart  = 'Restart the PC to see the change.'
        AfterSignout  = 'Sign out and in again to see the change.'
        AfterExplorer = 'Sign out and in again, or run "Fix Taskbar, Search & Explorer", to see the change.'
        WaitBusy      = 'A change is being written. Close the window in a moment.'
        CloseTitle    = 'Close WinRTP?'
        CloseRunning  = 'These tools are still running in their own windows. They go on without WinRTP, but it will not write down how they end.'
        CloseStuck    = 'A change is taking much longer than usual. If you close now, it may stay half done.'
        CloseHint     = 'Better: wait until they end, then close WinRTP.'
        CloseYes      = 'Close anyway'
        ListDamaged   = 'The list of changes was damaged. It was set aside, so changes from before that cannot be put back from here. The file: {0}'
        ActivityNav   = 'Undo & activity'
        ActivitySub   = 'Put back what WinRTP changed, and see how each tool ended.'
        ChangesTitle  = 'Changes you can put back'
        ChangesEmpty  = 'Nothing to put back'
        ChangesEmptySub = 'When a tool changes a Windows setting, it appears here with its earlier value.'
        HistoryTitle  = 'Recent activity'
        HistoryEmpty  = 'No tool has run yet'
        HistoryEmptySub = 'Every tool you run from this window is listed here with its result.'
        PutBack       = 'Put back'
        PuttingBack   = 'Putting it back...'
        PutBackName   = 'Put back: {0}'
        PutBackPartly = '{0}: {1} put back, {2} left as they are now, {3} did not work'
        PutBackNewer  = 'Put back the newer change first: {0}'
        ItemsOne      = '1 setting'
        ItemsMany     = '{0} settings'
        Today         = 'Today'
        Yesterday     = 'Yesterday'
        Seconds       = '{0} s'
        Minutes       = '{0} min'
        Minimize      = 'Minimize'
        Maximize      = 'Maximize'
        Close         = 'Close'
        NoResults     = 'No tools match your search.'
        Results       = 'Search results'
        ResultsSub    = '{0} tools found for "{1}"'
        ToolCount     = '{0} tools'
        Missing       = 'A file of WinRTP is missing. Copy the whole folder again, or use WinRTP.exe.'
        ContactNav    = 'Contact me'
        ContactTitle  = 'Contact the developer'
        ContactSub    = 'Questions, suggestions or work requests - reach me on any platform.'
        ContactEmpty  = 'Contact links have not been added yet.'
        ContactHint   = 'Click a card to open the link'
        SideContact   = 'Contact me  >'
        Developer     = 'Developer & designer of this tool'
        CreatedLabel  = 'Created By'
        SpecTitle     = 'Device specifications'
        SpecLoading   = 'Scanning your hardware and software...'
        SpecLoadingSub= 'This takes a few seconds - you can keep using the tool.'
        SpecFailed    = 'Could not read the device specifications.'
        Refresh       = 'Refresh'
        Copy          = 'Copy'
        Save          = 'Save report'
        Copied        = 'Device specifications copied to the clipboard.'
        Saved         = 'Report saved: {0}'
        DrvTitle      = 'Driver Center'
        DrvScanning   = 'Checking every device for a driver...'
        DrvScanningSub= 'Looking for parts with a missing or faulty driver.'
        DrvFailed     = 'Could not read the device list.'
        DrvAllGood    = 'Every device has a working driver'
        DrvAllGoodSub = 'Nothing is missing. You can still look for newer drivers with Smart install or the maker tools.'
        DrvNeed       = 'Devices that need a driver: {0}'
        DrvNeedSub    = 'Click Smart install: it finds and installs the right driver for each part automatically.'
        DrvLaptop     = 'Laptop'
        DrvDesktop    = 'Desktop'
        DrvSmart      = 'Smart install'
        DrvMaker      = '{0} tools'
        DrvMakerAny   = 'Maker tools'
        DrvFolder     = 'From USB folder'
        DrvWU         = 'Windows Update'
        DrvSurface    = 'Surface driver pack'
        DrvOfficial   = 'Official {0} drivers'
        DrvOfficialAny= 'Official laptop drivers'
        DrvMore       = 'More driver tools'
        AppsTitle     = 'App Store'
        AppsSub       = 'Pick the programs you want and install them all in one go, silently, from their official sources.'
        AppsEss       = 'Essentials'
        AppsAll       = 'Select all'
        AppsClear     = 'Clear'
        AppsInstall   = 'Install selected ({0})'
        AppsPickFirst = 'Pick at least one program first.'
        AppsTrial     = 'Trial'
        AppsMissing   = 'The apps list (WinRTP-Apps.csv) was not found next to the program.'
        DrvCode       = 'Problem code {0}'
        DrvSources    = 'Sources, in order: drivers already on this PC, a Drivers folder on the USB stick, the maker''s official tool (Dell Command Update, HP Image Assistant, Lenovo System Update, Surface packs), then Microsoft Windows Update.'
        DrvFolderFound= 'Drivers folder found: {0}'
        DrvFolderTip  = 'Tip: put a folder named Drivers next to WinRTP.exe on the USB stick to install drivers without internet.'
        CreatedName   = 'Eng / Khaled Shahien'
    }
    ar = @{
        AppSub        = 'الواجهة الرسومية'
        Home          = 'الرئيسية'
        HomeTitle     = 'أهلًا {0}'
        HomeSub       = 'إصلاح وتنظيف وتحسين ويندوز من مكان واحد.'
        HeroTag       = 'Windows Repair Tool Pro'
        SearchHint    = 'ابحث في كل الأدوات...  (Ctrl+F)'
        QuickActions  = 'إجراءات سريعة'
        Categories    = 'كل الأقسام'
        ThisPC        = 'هذا الجهاز'
        OS            = 'ويندوز'
        CPU           = 'المعالج'
        RAM           = 'الذاكرة'
        Disk          = 'قرص النظام'
        Uptime        = 'مدة التشغيل'
        GPU           = 'كارت الشاشة'
        Loading       = 'جارِ التحميل...'
        NotAvailable  = 'غير متاح'
        UsedOf        = 'مستخدم {0} من {1}'
        FreeOf        = 'متاح {0} من {1}'
        UptimeFmt     = '{0} يوم {1} ساعة {2} دقيقة'
        CoresFmt      = '{0} نواة  ·  {1} مسار'
        Safe          = 'آمن'
        Caution       = 'بحذر'
        Risky         = 'حساس'
        OpenBadge     = 'فتح'
        ConfirmTitle  = 'هل أنت متأكد؟'
        UndoKept      = 'تُحفظ الإعدادات السابقة، ويمكنك إرجاعها من صفحة «التراجع والنشاط».'
        UndoPoint     = 'لا يستطيع WinRTP إرجاع هذا بنفسه، لكن نقطة الاستعادة تستطيع.'
        UndoNo        = 'لا يمكن التراجع عن هذا الإجراء.'
        UndoNone      = 'لا يغيّر أي إعداد بشكل دائم.'
        UndoSelf      = 'يمكنك التراجع عنه بأداة من نفس القسم.'
        UndoApp       = 'يمكنك إزالة ما يثبّته من الإعدادات ثم التطبيقات.'
        Yes           = 'متابعة'
        No            = 'إلغاء'
        RestoreFirst  = 'نقطة استعادة أولًا'
        RestorePoint  = 'إنشاء نقطة استعادة'
        Console       = 'الكلاسيكية'
        Language      = 'English'
        Started       = 'تم التشغيل: {0}  -  تابع الخطوات في نافذة الأوامر.'
        Opened        = 'تم الفتح: {0}'
        Ready         = 'جاهز  -  يعمل بصلاحيات المسؤول'
        Preview       = 'معاينة  -  الأدوات متوقفة'
        PreviewOnly   = 'هذه معاينة فقط. شغّل WinRTP بالطريقة العادية لاستخدام أدواته.'
        AlreadyRuns   = 'الأداة «{0}» تعمل بالفعل. ابحث عن نافذة الأوامر الخاصة بها.'
        PointWaits    = 'يجري إنشاء نقطة استعادة بالفعل، وستبدأ «{0}» بعدها.'
        NotInWindows  = '«{0}» غير موجود في هذا الإصدار من ويندوز.'
        ResDone       = 'تم'
        ResFailed     = 'لم ينجح'
        ResCancelled  = 'أُلغي'
        ResRestart    = 'يحتاج إعادة تشغيل'
        ResPartly     = 'تم جزئيًا'
        ResSeen       = 'لم يتغير شيء'
        ResClosed     = 'أُغلق مبكرًا'
        ResFinished   = 'انتهى، راجع رسائله'
        ResultLine    = '{0}: {1}'
        PointFailed   = 'لم تُنشأ نقطة الاستعادة، لذلك لم يبدأ «{0}».'
        SwitchOn      = 'مفعّل'
        SwitchOff     = 'متوقف'
        SwitchUnknown = 'غير معروف'
        TweakUnknown  = 'تعذّرت قراءة حالة «{0}». يجري الفحص من جديد...'
        AlreadyOn     = '«{0}» مفعّل من قبل.'
        AlreadyOff    = '«{0}» متوقف من قبل.'
        TurnedOn      = '{0}: تم التفعيل'
        TurnedOff     = '{0}: تم الإيقاف'
        TweakFailed   = 'تعذّر تغيير {0}: {1}'
        AfterRestart  = 'أعد تشغيل الجهاز ليظهر التغيير.'
        AfterSignout  = 'سجّل الخروج ثم الدخول ليظهر التغيير.'
        AfterExplorer = 'سجّل الخروج ثم الدخول، أو شغّل «إصلاح شريط المهام والبحث»، ليظهر التغيير.'
        WaitBusy      = 'يجري حفظ تغيير الآن. أغلق النافذة بعد لحظات.'
        CloseTitle    = 'هل تريد إغلاق WinRTP؟'
        CloseRunning  = 'ما زالت هذه الأدوات تعمل في نوافذها. ستكمل عملها دون WinRTP، لكنه لن يسجل نتيجتها.'
        CloseStuck    = 'يستغرق أحد التغييرات وقتًا أطول من المعتاد. إن أغلقت الآن فقد يبقى ناقصًا.'
        CloseHint     = 'الأفضل أن تنتظر حتى تنتهي ثم تغلق WinRTP.'
        CloseYes      = 'إغلاق على أي حال'
        ListDamaged   = 'كانت قائمة التغييرات تالفة فوُضعت جانبًا، لذلك لا يمكن إرجاع التغييرات الأقدم من هنا. الملف: {0}'
        ActivityNav   = 'التراجع والنشاط'
        ActivitySub   = 'أرجِع ما غيّره WinRTP، وشاهد نتيجة كل أداة.'
        ChangesTitle  = 'تغييرات يمكنك إرجاعها'
        ChangesEmpty  = 'لا يوجد ما يمكن إرجاعه'
        ChangesEmptySub = 'عندما تغيّر أداة إعدادًا في ويندوز، يظهر هنا مع قيمته السابقة.'
        HistoryTitle  = 'آخر النشاط'
        HistoryEmpty  = 'لم تعمل أي أداة بعد'
        HistoryEmptySub = 'كل أداة تشغّلها من هذه النافذة تظهر هنا مع نتيجتها.'
        PutBack       = 'إرجاع'
        PuttingBack   = 'جارِ الإرجاع...'
        PutBackName   = 'إرجاع: {0}'
        PutBackPartly = '{0}: أُرجع {1}، وبقي {2} كما هو الآن، ولم ينجح {3}'
        PutBackNewer  = 'أرجِع التغيير الأحدث أولًا: {0}'
        ItemsOne      = 'إعداد واحد'
        ItemsMany     = 'عدد الإعدادات: {0}'
        Today         = 'اليوم'
        Yesterday     = 'أمس'
        Seconds       = '{0} ث'
        Minutes       = '{0} د'
        Minimize      = 'تصغير'
        Maximize      = 'تكبير'
        Close         = 'إغلاق'
        NoResults     = 'لا توجد أدوات مطابقة للبحث.'
        Results       = 'نتائج البحث'
        ResultsSub    = 'تم العثور على {0} أداة لـ "{1}"'
        ToolCount     = 'عدد الأدوات: {0}'
        Missing       = 'أحد ملفات WinRTP غير موجود. انسخ المجلد كاملًا مرة أخرى، أو استخدم WinRTP.exe.'
        ContactNav    = 'تواصل معي'
        ContactTitle  = 'تواصل مع المطور'
        ContactSub    = 'لأي استفسار أو اقتراح أو طلب عمل - تواصل معي على أي منصة.'
        ContactEmpty  = 'لم تتم إضافة روابط التواصل بعد.'
        ContactHint   = 'اضغط على أي بطاقة لفتح الرابط'
        SideContact   = 'تواصل معي  <'
        Developer     = 'مطور ومصمم الأداة'
        CreatedLabel  = 'Created By'
        SpecTitle     = 'مواصفات الجهاز بالتفصيل'
        SpecLoading   = 'جارِ فحص مكونات الجهاز والبرامج...'
        SpecLoadingSub= 'يستغرق ذلك بضع ثوانٍ - يمكنك متابعة استخدام الأداة.'
        SpecFailed    = 'تعذّرت قراءة مواصفات الجهاز.'
        Refresh       = 'تحديث'
        Copy          = 'نسخ'
        Save          = 'حفظ تقرير'
        Copied        = 'تم نسخ مواصفات الجهاز إلى الحافظة.'
        Saved         = 'تم حفظ التقرير: {0}'
        DrvTitle      = 'مركز التعريفات'
        DrvScanning   = 'جارِ فحص تعريفات كل قطع الجهاز...'
        DrvScanningSub= 'البحث عن القطع التي ينقصها تعريف أو بها تعريف تالف.'
        DrvFailed     = 'تعذّرت قراءة قائمة الأجهزة.'
        DrvAllGood    = 'كل القطع لها تعريفات تعمل'
        DrvAllGoodSub = 'لا يوجد تعريف ناقص. ويمكنك البحث عن تعريفات أحدث عبر التثبيت الذكي أو أدوات الشركة المصنعة.'
        DrvNeed       = 'قطع تحتاج إلى تعريف: {0}'
        DrvNeedSub    = 'اضغط التثبيت الذكي: يبحث عن التعريف المناسب لكل قطعة ويثبته تلقائيًا.'
        DrvLaptop     = 'لابتوب'
        DrvDesktop    = 'كمبيوتر مكتبي'
        DrvSmart      = 'التثبيت الذكي'
        DrvMaker      = 'أدوات {0}'
        DrvMakerAny   = 'أدوات الشركة المصنعة'
        DrvFolder     = 'من مجلد الفلاشة'
        DrvWU         = 'Windows Update'
        DrvSurface    = 'حزمة تعريفات Surface'
        DrvOfficial   = 'تعريفات {0} الرسمية'
        DrvOfficialAny= 'التعريفات الرسمية للابتوب'
        DrvMore       = 'أدوات تعريفات أخرى'
        AppsTitle     = 'متجر البرامج'
        AppsSub       = 'اختر البرامج التي تريدها وثبتها كلها دفعة واحدة وبصمت، من مصادرها الرسمية.'
        AppsEss       = 'الأساسيات'
        AppsAll       = 'تحديد الكل'
        AppsClear     = 'إلغاء التحديد'
        AppsInstall   = 'تثبيت المحدد ({0})'
        AppsPickFirst = 'اختر برنامجًا واحدًا على الأقل.'
        AppsTrial     = 'تجريبي'
        AppsMissing   = 'لم يتم العثور على قائمة البرامج (WinRTP-Apps.csv) بجوار البرنامج.'
        DrvCode       = 'كود المشكلة {0}'
        DrvSources    = 'مصادر التعريفات بالترتيب: التعريفات الموجودة على الجهاز، ثم مجلد Drivers على الفلاشة، ثم الأداة الرسمية للشركة المصنعة (Dell Command Update و HP Image Assistant و Lenovo System Update وحزم Surface)، ثم Windows Update من مايكروسوفت.'
        DrvFolderFound= 'تم العثور على مجلد تعريفات: {0}'
        DrvFolderTip  = 'نصيحة: ضع مجلدًا اسمه Drivers بجوار WinRTP.exe على الفلاشة لتثبيت التعريفات بدون إنترنت.'
        CreatedName   = 'Eng / Khaled Shahien'
    }
}

# ------------------------------------------------------------------
# Catalog: categories and tools
#   Level: 0 = safe, 1 = caution, 2 = risky (asks for confirmation)
#   Kind : bat  = runs WindowsRepairToolPro.bat --run <Label> [Arg]
#          open = opens a Windows tool directly (Cmd)
# ------------------------------------------------------------------
$Categories = @(
    @{ Id='optimize';    Glyph=0xE945; Color='#7C9CFF'; en='Optimize OS';           ar='تحسين النظام';            enSub='Repair system files, clean junk and speed Windows up.';            arSub='إصلاح ملفات النظام وتنظيف المخلفات وتسريع ويندوز.' }
    @{ Id='disk';        Glyph=0xEDA2; Color='#38BDF8'; en='Disk Tools';            ar='أدوات الأقراص';           enSub='Check, optimize and rescue your drives and USB sticks.';            arSub='فحص وتحسين وإنقاذ الأقراص والفلاشات.' }
    @{ Id='advanced';    Glyph=0xE713; Color='#A78BFA'; en='Advanced Tools';        ar='أدوات متقدمة';            enSub='Power plans, boot options, DNS, updates and more.';                 arSub='خطط الطاقة وخيارات الإقلاع و DNS والتحديثات والمزيد.' }
    @{ Id='repair';      Glyph=0xE90F; Color='#F472B6'; en='Repair OS';             ar='إصلاح النظام';            enSub='Fix Windows Update, Store, audio, printers and services.';          arSub='إصلاح التحديثات والمتجر والصوت والطابعات والخدمات.' }
    @{ Id='security';    Glyph=0xEA18; Color='#34D399'; en='Security & Privacy';    ar='الحماية والخصوصية';       enSub='Defender scans, firewall, hosts file and telemetry.';               arSub='فحص Defender والجدار الناري وملف Hosts والتتبع.' }
    @{ Id='drivers';     Glyph=0xE950; Color='#FBBF24'; en='Drivers Manager';       ar='إدارة التعريفات';         enSub='Detect parts, install missing drivers, update, back up and restore.'; arSub='اكتشاف القطع وتثبيت التعريفات الناقصة وتحديثها ونسخها واستعادتها.' }
    @{ Id='hwtest';      Glyph=0xE7F8; Color='#2DD4BF'; en='Laptop Test';           ar='اختبار اللابتوب';         enSub='Test the screen, keyboard, touchpad, speakers, mic, camera, battery, charger and ports.'; arSub='اختبار الشاشة والكيبورد والتاتش باد والسماعات والمايك والكاميرا والبطارية والشاحن والمداخل.' }
    @{ Id='techtools';   Glyph=0xE9D9; Color='#A3E635'; en='Technician Tools';      ar='أدوات الفني';             enSub='Health report, startup programs, internet speed, big files, browser cache and license status.'; arSub='تقرير صحة الجهاز وبدء التشغيل وسرعة الإنترنت والملفات الكبيرة والترخيص.' }
    @{ Id='apps';        Glyph=0xE71D; Color='#22D3EE'; en='Apps Manager';          ar='إدارة البرامج';           enSub='Install, update and remove programs silently with Winget.';         arSub='تثبيت وتحديث وحذف البرامج بصمت عبر Winget.' }
    @{ Id='maintenance'; Glyph=0xE912; Color='#94A3B8'; en='Maintenance Tools';     ar='أدوات الصيانة';           enSub='Open built-in Windows admin and diagnostic tools instantly.';       arSub='فتح أدوات ويندوز الإدارية والتشخيصية مباشرة.' }
    @{ Id='users';       Glyph=0xE716; Color='#FB923C'; en='User Accounts';         ar='حسابات المستخدمين';       enSub='Create and manage local Windows accounts.';                         arSub='إنشاء وإدارة حسابات ويندوز المحلية.' }
    @{ Id='tweaks';      Glyph=0xE9E9; Color='#E879F9'; en='Windows Tweaks';        ar='تعديلات ويندوز';          enSub='Optional performance, gaming and interface tweaks.';                arSub='تعديلات اختيارية للأداء والألعاب والواجهة.' }
    @{ Id='licensing';   Glyph=0xE8D7; Color='#F87171'; en='Windows & Office';      ar='ويندوز وأوفيس';           enSub='Activate with your own keys, change editions, remove Office.';      arSub='التفعيل بمفاتيحك الخاصة وتغيير الإصدار وإزالة أوفيس.' }
)
$CatMap = @{}
foreach ($c in $Categories) { $CatMap[$c.Id] = $c }

$Sections = @{
    manage = @{ en='Manage programs';           ar='إدارة البرامج' }
    quick  = @{ en='Quick install (one click)'; ar='تثبيت سريع بضغطة واحدة' }
}

$Tools = New-Object System.Collections.Generic.List[object]
function Add-Tool {
    param($Cat, $Label, $Level, $En, $Ar, $EnD, $ArD, $Arg = '', $Kind = 'bat', $Cmd = '', $Sec = '')
    $Tools.Add([pscustomobject]@{
        Cat = $Cat; Label = $Label; Level = $Level; En = $En; Ar = $Ar; EnD = $EnD; ArD = $ArD
        Arg = $Arg; Kind = $Kind; Cmd = $Cmd; Sec = $Sec
    })
}

# --- Optimize OS ---
Add-Tool optimize quick_optimize 0 'Smart Quick Repair & Cleanup' 'الإصلاح والتنظيف السريع' 'Checks and repairs Windows files, then lists junk files and asks before it removes them.' 'يفحص ملفات ويندوز ويصلحها، ثم يعرض المخلفات ويسألك قبل حذفها.'
Add-Tool optimize dism               0 'DISM Health Check & Repair'        'فحص وإصلاح صورة ويندوز (DISM)'      'Scans the Windows image and repairs it only if needed.'            'يفحص صورة النظام ويصلحها فقط عند الحاجة.'
Add-Tool optimize sfc                0 'SFC Check & Repair'                'فحص وإصلاح ملفات النظام (SFC)'      'Verifies protected system files and restores damaged ones.'        'يتحقق من ملفات النظام المحمية ويستبدل التالف منها.'
Add-Tool optimize clean 0 'Clean Temp & Junk Files' 'تنظيف الملفات المؤقتة والمخلفات' 'Shows how much each place holds and removes it only after you agree.' 'يعرض حجم كل مكان أولًا، ولا يحذف شيئًا إلا بعد موافقتك.'
Add-Tool optimize comp_cleanup 1 'Clean Component Store (WinSxS)' 'تنظيف مخزن المكونات WinSxS' 'Removes old copies of Windows parts to free disk space.' 'يحذف النسخ القديمة من مكونات ويندوز لتوفير مساحة.'
Add-Tool optimize clean_updates      2 'Remove Windows.old'                'حذف مجلد Windows.old'               'Deletes the previous Windows install. Rolling back will no longer be possible.' 'يحذف نسخة ويندوز السابقة، ولن يمكنك الرجوع إليها بعد ذلك.'
Add-Tool optimize clean_dumps 0 'Clean Crash Dump Files' 'تنظيف ملفات الأعطال (Crash Dumps)' 'Lists the memory files left by crashes and asks before it removes them.' 'يعرض ملفات الذاكرة التي تركتها الأعطال ويسألك قبل حذفها.'
Add-Tool optimize internet 1 'Fix the Internet Connection' 'إصلاح الاتصال بالإنترنت' 'Clears the DNS cache and renews the address. A deep reset is optional.' 'يمسح كاش DNS ويجدد العنوان، وإعادة الضبط العميقة اختيارية.'
Add-Tool optimize clean_events 1 'Clear Event Viewer Logs' 'مسح سجلات Event Viewer' 'Empties the event logs. A copy of the main ones is kept.' 'يفرّغ سجلات الأحداث مع حفظ نسخة من السجلات الأساسية.'
Add-Tool optimize clean_delivery 0 'Clear Delivery Optimization Cache' 'مسح كاش مشاركة التحديثات' 'Removes copies of updates that Windows keeps to share with other PCs.' 'يحذف نسخ التحديثات التي يحتفظ بها ويندوز لمشاركتها مع أجهزة أخرى.'
Add-Tool optimize clear_gpu_cache 0 'Clear GPU Cache (NVIDIA & AMD)' 'مسح كاش كارت الشاشة' 'Can fix flicker or stutter after a driver update. Games build it again.' 'قد يحل الوميض أو التقطيع بعد تحديث التعريف، وتبنيه الألعاب من جديد.'
Add-Tool optimize rammap_optimizer 1 'Free Memory (RAMMap)' 'تحرير الذاكرة (RAMMap)' 'Empties cached memory with Microsoft RAMMap when a heavy program runs out of it.' 'يفرّغ الذاكرة المخزنة بأداة RAMMap من مايكروسوفت عندما لا تكفي لبرنامج ثقيل.'

# --- Disk Tools ---
Add-Tool disk defrag                 0 'Smart Disk Optimization'           'تحسين الأقراص الذكي'                'Runs Defrag on HDDs and TRIM on SSDs automatically.'               'يشغّل Defrag للهارد و TRIM للـ SSD تلقائيًا.'
Add-Tool disk smart_check            0 'Disk Health (S.M.A.R.T)'           'فحص صحة الأقراص S.M.A.R.T'          'Shows the health status reported by your drives.'                  'يعرض الحالة الصحية التي تبلغ عنها الأقراص.'
Add-Tool disk disk_info              0 'Disk Storage Information'          'معلومات وحدات التخزين'              'Detailed information about connected storage devices.'             'معلومات تفصيلية عن وحدات التخزين المتصلة.'
Add-Tool disk disk_speed             0 'Disk Speed Test'                   'اختبار سرعة القرص'                  'Benchmarks read and write speed of a drive.'                       'يقيس سرعة القراءة والكتابة للقرص.'
Add-Tool disk chkdsk 1 'Check a Drive for Errors (CHKDSK)' 'فحص القرص من الأخطاء (CHKDSK)' 'Looks for file system errors, and repairs them if you choose to.' 'يبحث عن أخطاء نظام الملفات، ويصلحها إذا اخترت ذلك.'
Add-Tool disk cancelchk 0 'Cancel a Planned Drive Check' 'إلغاء فحص القرص المجدول' 'Cancels a check that waits for the next start.' 'يلغي الفحص الذي ينتظر الإقلاع التالي.'
Add-Tool disk usb_rescue             1 'USB Virus Rescue'                  'إنقاذ الفلاشة من الفيروسات'         'Shows files again that a USB virus has hidden.'                     'يُظهر الملفات التي أخفتها فيروسات الفلاشات.'
Add-Tool disk write_protect_fix 2 'USB Write Protection Fixer' 'إزالة حماية الكتابة من الفلاشة' 'Lets you copy to a USB drive that says it is write-protected.' 'تتيح لك النسخ إلى فلاشة تقول إنها محمية ضد الكتابة.'
Add-Tool disk secure_wipe 2 'Overwrite Free Space' 'المسح الآمن للمساحة الفارغة' 'Overwrites free space so deleted files cannot be recovered. Slow.' 'يكتب فوق المساحة الفارغة لمنع استرجاع الملفات المحذوفة. يستغرق وقتًا.'

# --- Advanced Tools ---
Add-Tool advanced ultimate_perf 0 'Ultimate Performance Plan' 'خطة الأداء الفائق' 'Turns the Ultimate Performance power plan on or off. It uses more battery.' 'يشغّل خطة الطاقة Ultimate Performance أو يوقفها. تستهلك البطارية أكثر.'
Add-Tool advanced restore_balanced       0 'Restore Balanced Power Plan'   'استعادة خطة الطاقة المتوازنة'       'Switches back to the default Balanced plan.'                       'يعيد خطة الطاقة الافتراضية Balanced.'
Add-Tool advanced shutdown 1 'Schedule Auto Shutdown' 'جدولة إيقاف التشغيل' 'Turns the PC off after the number of minutes you type.' 'يطفئ الجهاز بعد عدد الدقائق الذي تكتبه.'
Add-Tool advanced cancelshutdown         0 'Cancel Auto Shutdown'          'إلغاء إيقاف التشغيل المجدول'        'Cancels a scheduled shutdown.'                                     'يلغي إيقاف التشغيل المجدول.'
Add-Tool advanced change_dns             1 'Change DNS'                    'تغيير DNS'                          'Cloudflare, Google, Quad9, AdGuard or back to automatic.'          'Cloudflare أو Google أو Quad9 أو AdGuard أو الوضع التلقائي.'
Add-Tool advanced wifi_pwd               0 'Show Wi-Fi Passwords'          'عرض كلمات مرور الواي فاي'           'Lists saved Wi-Fi networks and their passwords.'                   'يعرض شبكات الواي فاي المحفوظة وكلمات مرورها.'
Add-Tool advanced clean_gamers_cache     0 'Clean Gamers Cache'            'تنظيف كاش منصات الألعاب'            'Clears caches of Steam, EA and other launchers.'                   'يمسح كاش Steam و EA ومنصات الألعاب الأخرى.'
Add-Tool advanced extract_oem_key 0 'Windows Key in the BIOS' 'مفتاح ويندوز المخزن في BIOS' 'Reads the Windows key that the maker stored in the BIOS.' 'يقرأ مفتاح ويندوز الذي خزّنته الشركة المصنعة في BIOS.'
Add-Tool advanced bsod_analyzer 0 'Blue Screen History' 'سجل الشاشة الزرقاء' 'Lists the last blue screens with their code and usual cause.' 'يعرض آخر الشاشات الزرقاء مع رمز كل منها وسببها المعتاد.'
Add-Tool advanced context_menu_mgr 1 'Take Ownership in Right-Click Menu' 'أمر Take Ownership للزر الأيمن' 'Adds or removes the Take Ownership command.' 'يضيف أمر Take Ownership أو يزيله.'
Add-Tool advanced menu_firewall_manager  1 'Block App Internet Access'     'منع برنامج من الإنترنت'             'Block or unblock a program with Windows Firewall.'                 'حظر أو إلغاء حظر برنامج عبر الجدار الناري.'
Add-Tool advanced full_system_backup 1 'Full Windows Backup' 'نسخة احتياطية كاملة لويندوز' 'Copies Windows, programs and drivers to a second drive.' 'ينسخ ويندوز والبرامج والتعريفات إلى قرص ثانٍ.'
Add-Tool advanced enable_updates         0 'Enable Windows Update'         'تشغيل تحديثات ويندوز'               'Turns Windows Update services back on.'                            'يعيد تشغيل خدمات تحديث ويندوز.'
Add-Tool advanced disable_updates        2 'Disable Windows Update'        'إيقاف تحديثات ويندوز'               'Stops Windows Update. Your PC will miss security fixes.'           'يوقف تحديثات ويندوز، ولن تصلك تحديثات الأمان.'
Add-Tool advanced debloat 2 'Remove Built-in Apps' 'إزالة التطبيقات المدمجة' 'Lists the extra apps that came with Windows and removes the ones you pick.' 'يعرض التطبيقات الإضافية التي جاءت مع ويندوز ويزيل ما تختاره منها.'
Add-Tool advanced bios                   2 'Restart to BIOS/UEFI'          'إعادة التشغيل إلى BIOS'             'Restarts the PC straight into firmware settings.'                  'يعيد تشغيل الجهاز مباشرة إلى إعدادات BIOS/UEFI.'
Add-Tool advanced safemode 2 'Restart to Safe Mode' 'إعادة التشغيل في الوضع الآمن' 'Restarts into Safe Mode once. The restart after that is a normal one.' 'يعيد التشغيل في الوضع الآمن مرة واحدة، وما بعدها إقلاع عادي.'
Add-Tool advanced normalmode 1 'Back to Normal Boot' 'العودة للإقلاع الطبيعي' 'Turns Safe Mode off if the PC keeps starting in it.' 'يلغي الوضع الآمن إذا ظل الجهاز يُقلع فيه.'

# --- Repair OS ---
Add-Tool repair winupdate 1 'Repair Windows Update' 'إصلاح تحديثات ويندوز' 'Clears the update cache and starts its services again.' 'يمسح كاش التحديثات ويعيد تشغيل خدماتها.'
Add-Tool repair store_apps            1 'Repair Store & Default Apps'       'إصلاح المتجر والتطبيقات الافتراضية' 'Resets the Microsoft Store and re-registers built-in apps.'       'يعيد ضبط المتجر وتسجيل التطبيقات المدمجة.'
Add-Tool repair icons_thumbs 1 'Rebuild Icons & Thumbnails' 'إعادة بناء الأيقونات والصور المصغرة' 'Fixes broken or blank icons and thumbnails.' 'يصلح الأيقونات والصور المصغرة التالفة أو الفارغة.'
Add-Tool repair taskbar_search 1 'Fix Taskbar, Search & Explorer' 'إصلاح شريط المهام والبحث' 'Restarts Explorer and registers its parts again.' 'يعيد تشغيل المستكشف ويسجل مكوناته من جديد.'
Add-Tool repair fix_audio             0 'Fix Audio Services'                'إصلاح خدمات الصوت'                  'Restarts the Windows audio services.'                              'يعيد تشغيل خدمات الصوت في ويندوز.'
Add-Tool repair fix_bluetooth         0 'Fix Bluetooth Services'            'إصلاح خدمات البلوتوث'               'Restarts the Bluetooth support services.'                          'يعيد تشغيل خدمات البلوتوث.'
Add-Tool repair fix_printer 1 'Fix Printer & Spooler' 'إصلاح الطابعة وخدمة الطباعة' 'Clears stuck print jobs and restarts the print service.' 'يمسح أوامر الطباعة العالقة ويعيد تشغيل خدمة الطباعة.'
Add-Tool repair restart_services 1 'Restart Core Services' 'إعادة تشغيل الخدمات الأساسية' 'Restarts the update, download and certificate services.' 'يعيد تشغيل خدمات التحديث والتنزيل والشهادات.'
Add-Tool repair services_diagnostic   0 'Windows Services Diagnostic'       'تشخيص خدمات ويندوز'                 'Checks the state of important services.'                           'يفحص حالة الخدمات المهمة.'

# --- Security & Privacy ---
Add-Tool security quickscan              0 'Quick Virus Scan'               'فحص سريع للفيروسات'                 'Microsoft Defender quick scan.'                                    'فحص سريع باستخدام Microsoft Defender.'
Add-Tool security fullscan               0 'Full Virus Scan'                'فحص كامل للفيروسات'                 'Scans every file on the PC. Takes a while.'                        'يفحص كل الملفات على الجهاز. يستغرق وقتًا.'
Add-Tool security offlinescan 2 'Offline Scan (restart)' 'فحص قبل بدء ويندوز (إعادة تشغيل)' 'Scans before Windows starts, where hidden malware cannot protect itself.' 'يفحص قبل بدء ويندوز، حيث لا تستطيع البرامج الضارة المخفية حماية نفسها.'
Add-Tool security fix_defender 1 'Repair Windows Defender' 'إصلاح Windows Defender' 'Removes rules that switch Defender off, then starts and updates it.' 'يزيل القواعد التي توقف Defender ثم يشغّله ويحدّثه.'
Add-Tool security clear_defender_history 1 'Clear Defender History'         'مسح سجل Defender'                   'Clears the protection history list.'                               'يمسح سجل الحماية.'
Add-Tool security reset_hosts 1 'Reset Hosts File' 'إعادة ضبط ملف Hosts' 'Removes entries that block or redirect websites. The file is saved first.' 'يزيل الإدخالات التي تحجب المواقع أو تحوّلها، مع حفظ الملف أولًا.'
Add-Tool security firewall_reset 2 'Reset Windows Firewall' 'إعادة ضبط الجدار الناري' 'Puts the Windows rules back. Your own rules are saved first.' 'يعيد قواعد ويندوز الأصلية، وتُحفظ قواعدك أولًا.'
Add-Tool security disable_telemetry      1 'Disable Telemetry'              'إيقاف التتبع (Telemetry)'           'Reduces data sent to Microsoft.'                                   'يقلل البيانات المرسلة إلى Microsoft.'
Add-Tool security enable_telemetry 0 'Put Telemetry Settings Back' 'إرجاع إعدادات التتبع' 'Gives diagnostic data its earlier settings back.' 'يعيد إعدادات بيانات التشخيص كما كانت.'

# --- Drivers ---
Add-Tool drivers driver_smart_install 1 'Smart Driver Install' 'التثبيت الذكي للتعريفات' 'Finds parts without a driver and looks for the right one in official sources.' 'يكتشف القطع التي ليس لها تعريف ويبحث عن المناسب لها في المصادر الرسمية.'
Add-Tool drivers driver_oem_full 1 'Official Drivers for This Laptop' 'التعريفات الرسمية للابتوب' 'Uses the official tool of Dell, HP, Lenovo or Surface. For other makers it opens their page.' 'يستخدم الأداة الرسمية من Dell أو HP أو Lenovo أو Surface، ويفتح الصفحة الرسمية للشركات الأخرى.'
Add-Tool drivers driver_scan                 0 'Scan for Missing Drivers'       'فحص القطع الناقصة تعريف'      'Lists devices with a missing or faulty driver and their Hardware IDs.'      'يعرض القطع التي ينقصها تعريف أو بها مشكلة مع الـ Hardware ID.'
Add-Tool drivers driver_vendor_tools 1 'Manufacturer Driver Tools' 'أدوات الشركة المصنعة' 'Finds the maker of this PC and offers its official update tool.' 'يتعرف على الشركة المصنعة ويعرض أداة التحديث الرسمية الخاصة بها.'
Add-Tool drivers driver_from_folder          1 'Install Drivers from USB Folder' 'تثبيت التعريفات من الفلاشة'  'Offline: installs only the drivers that match your devices from a folder.' 'بدون إنترنت: يثبت من المجلد التعريفات المطابقة لقطع جهازك فقط.'
Add-Tool drivers driver_surface              1 'Surface Driver & Firmware Pack' 'حزمة تعريفات Surface'      'Detects the Surface model and installs Microsoft''s official .msi made for it and your Windows build.' 'يتعرف على موديل Surface ويثبت ملف التعريفات الرسمي (.msi) الخاص به وبإصدار ويندوز.'
Add-Tool drivers driver_updater              1 'Windows Update Drivers'         'تعريفات Windows Update'       'Finds and installs drivers from Microsoft Windows Update.'   'يبحث عن التعريفات في Windows Update من مايكروسوفت ويثبتها.'
Add-Tool drivers backup_drivers              0 'Backup All Drivers'             'نسخ احتياطي لكل التعريفات'    'Exports every installed driver to a folder.'                 'يصدّر كل التعريفات المثبتة إلى مجلد.'
Add-Tool drivers restore_drivers             1 'Restore Drivers from Backup'    'استعادة التعريفات'            'Installs drivers from a previous backup.'                    'يثبت التعريفات من نسخة احتياطية سابقة.'
Add-Tool drivers drivers_uninstaller_wizard 2 'Uninstall a Driver' 'إزالة تعريف معين' 'Removes the third-party driver you pick. A copy is saved first.' 'يزيل التعريف الذي تختاره بعد حفظ نسخة منه.'

# --- Laptop Test (opens the WinRTP-LaptopTest.ps1 window) ---
$hwTests = @(
    @('info',       'Full Laptop Test',        'اختبار اللابتوب بالكامل',   'Runs every test one after another and saves a report.',               'يشغل كل الاختبارات واحدًا تلو الآخر ويحفظ تقريرًا بالنتيجة.'),
    @('display',    'Screen Test',             'اختبار الشاشة',              'Full-screen colors to find dead pixels, lines and light bleed.',      'ألوان بملء الشاشة لاكتشاف البكسلات الميتة والخطوط وتسريب الإضاءة.'),
    @('brightness', 'Brightness Test',         'اختبار السطوع',              'Moves the screen brightness from low to high.',                       'يغير سطوع الشاشة من الأقل للأعلى.'),
    @('keyboard',   'Keyboard Test',           'اختبار الكيبورد',            'Press every key: each working key turns green.',                      'اضغط كل زر: كل زر سليم يتلون بالأخضر.'),
    @('touchpad',   'Touchpad Test',           'اختبار التاتش باد',          'Move, click, right-click, double-click and scroll.',                  'تحريك وكليك يمين وشمال ودبل كليك و Scroll.'),
    @('touch',      'Touch Screen Test',       'اختبار شاشة اللمس',          'Touch every square of the screen; also counts fingers at once.',      'المس كل مربعات الشاشة، ويعد الأصابع في نفس الوقت.'),
    @('speakers',   'Speakers Test',           'اختبار السماعات',            'Left, right, both, a sweep and bass tones.',                          'نغمات على السماعة اليسرى واليمنى والاثنتين ونغمة متدرجة وصوت غليظ.'),
    @('mic',        'Microphone Test',         'اختبار المايك',              'Finds the mic and opens the live level meter and voice recorder.',    'يكتشف المايك ويفتح مؤشر الصوت المباشر ومسجل الصوت.'),
    @('camera',     'Camera Test',             'اختبار الكاميرا',            'Finds the camera and opens it.',                                      'يكتشف الكاميرا ويفتحها.'),
    @('battery',    'Battery Health',          'صحة البطارية',               'Health, wear, cycle count and live power draw.',                      'الصحة ونسبة الاستهلاك وعدد دورات الشحن والاستهلاك المباشر.'),
    @('charger',    'Charger Test',            'اختبار الشاحن',              'Unplug and plug the charger to test it and the charging port.',       'افصل الشاحن ووصله لاختباره واختبار مدخل الشحن.'),
    @('ports',      'Ports Test',              'اختبار المداخل والمخارج',    'USB, USB-C, HDMI, SD card and network: shows every device you plug.', 'USB و USB-C و HDMI وكارت SD والشبكة: يعرض كل جهاز توصله.'),
    @('wireless',   'Wi-Fi & Bluetooth Test',  'اختبار الواي فاي والبلوتوث', 'Checks the wireless card, the networks around and Bluetooth.',       'يفحص كارت الواي فاي والشبكات المتاحة والبلوتوث.'),
    @('storage',    'Storage Health',          'صحة الهارد / SSD',           'Health, type, size and temperature of every drive.',                  'صحة ونوع وحجم وحرارة كل هارد.')
)
foreach ($h in $hwTests) {
    Add-Tool hwtest ('test:' + $h[0]) 0 $h[1] $h[2] $h[3] $h[4] -Kind test -Cmd $h[0]
}

# --- Technician Tools (WinRTP-Tools.ps1) ---
Add-Tool techtools health_report   0 'PC Health Report'                'تقرير صحة الجهاز'                  'Scores drives, battery, antivirus, drivers, crashes and updates. Saved to the Desktop.' 'يقيّم الأقراص والبطارية والحماية والتعريفات والأعطال، ويحفظ التقرير على سطح المكتب.'
Add-Tool techtools startup_manager 0 'Startup Manager'                 'إدارة برامج بدء التشغيل'           'Lists programs that start with Windows and turns them on or off.' 'يعرض البرامج التي تعمل مع بدء ويندوز ويوقفها أو يشغلها.'
Add-Tool techtools speed_test      0 'Internet Speed & Connection Test' 'اختبار سرعة واتصال الإنترنت'       'Ping, packet loss, jitter, DNS time and download speed.' 'زمن الاستجابة وفقد البيانات وسرعة DNS وسرعة التحميل.'
Add-Tool techtools network_info    0 'Network Information'             'معلومات الشبكة'                    'IP, router, DNS, MAC address, Wi-Fi details and public IP.' 'عنوان IP والراوتر و DNS وعنوان MAC وتفاصيل الواي فاي و IP الخارجي.'
Add-Tool techtools big_files       0 'Biggest Files & Folders'         'أكبر الملفات والمجلدات'            'Finds what is filling a drive. Nothing is deleted.' 'يعرض ما يملأ القرص دون حذف أي شيء.'
Add-Tool techtools browser_cache   1 'Clear Browser Cache'             'مسح كاش المتصفحات'                 'Chrome, Edge, Brave, Opera and Firefox. Passwords, history and cookies are kept.' 'كروم وإيدج وبريف وأوبرا وفايرفوكس، مع الاحتفاظ بكلمات المرور والسجل وملفات تعريف الارتباط.'
Add-Tool techtools pause_updates   1 'Pause / Resume Windows Update'   'إيقاف / استئناف تحديثات ويندوز مؤقتًا' 'Pauses updates for 1 to 5 weeks, the same as Settings. Resumes by itself.' 'يوقف التحديثات من أسبوع إلى 5 أسابيع مثل الإعدادات، وتعود تلقائيًا.'
Add-Tool techtools license_status  0 'Windows & Office License Status' 'حالة ترخيص ويندوز وأوفيس'          'Shows if Windows and Office are activated, the license type and days left.' 'يعرض هل ويندوز وأوفيس مفعّلان ونوع الترخيص والمدة المتبقية.'

# --- Apps ---
Add-Tool apps apps_updater_wizard     0 'Update Installed Programs'  'تحديث البرامج المثبتة'          'Shows available updates and installs the ones you pick.'  'يعرض التحديثات المتاحة ويثبت ما تختاره.'           -Sec manage
Add-Tool apps search_install_app      0 'Search & Install Any App'   'ابحث وثبّت أي برنامج'           'Type an app name, pick it and install it silently.'       'اكتب اسم البرنامج واختره وثبته بصمت.'              -Sec manage
Add-Tool apps install_core_runtimes   1 'Install Core Runtimes'      'تثبيت المكتبات الأساسية'        'C++ Redistributables, DirectX, .NET, WebView2 and more.'  'مكتبات C++ و DirectX و .NET و WebView2 وغيرها.'    -Sec manage
Add-Tool apps install_all_apps        0 'Apps Bundle (pick from a list)' 'حزمة البرامج (اختر من قائمة)' 'Pick from 44 popular programs and install them in one go.' 'اختر من 44 برنامجًا شهيرًا وثبتها دفعة واحدة.'  -Sec manage
Add-Tool apps backup_apps_list        0 'Backup Apps List'           'نسخ قائمة البرامج احتياطيًا'    'Exports your installed apps list with Winget.'            'يصدّر قائمة البرامج المثبتة عبر Winget.'           -Sec manage
Add-Tool apps restore_apps_list       1 'Restore Apps from Backup'   'استعادة البرامج من النسخة'      'Reinstalls apps from a Winget export file.'               'يعيد تثبيت البرامج من ملف Winget المصدّر.'         -Sec manage
Add-Tool apps apps_uninstaller_wizard 2 'Uninstall Programs' 'إزالة البرامج' 'Lists the installed programs and removes the one you type.' 'يعرض البرامج المثبتة ويزيل البرنامج الذي تكتبه.' -Sec manage
$quickApps = @(
    @('Google Chrome','Google.Chrome'), @('Mozilla Firefox','Mozilla.Firefox'), @('Brave Browser','Brave.Brave'),
    @('Internet Download Manager','Tonec.InternetDownloadManager'), @('Discord','Discord.Discord'), @('Zoom','Zoom.Zoom'),
    @('WhatsApp Desktop','WhatsApp.WhatsApp'), @('WinRAR','RARLab.WinRAR'), @('7-Zip','7zip.7zip'), @('Steam','Valve.Steam'),
    @('Epic Games Launcher','EpicGames.EpicGamesLauncher'), @('OBS Studio','OBSProject.OBSStudio'), @('VLC Media Player','VideoLAN.VLC')
)
foreach ($a in $quickApps) {
    Add-Tool apps install_silent 0 $a[0] $a[0] ("Installs $($a[0]) silently with Winget.") ("تثبيت $($a[0]) بصمت عبر Winget.") -Arg $a[1] -Sec quick
}

# --- Maintenance (opened directly) ---
$mt = @(
    @('Task Manager','إدارة المهام','taskmgr'),                 @('Services','الخدمات','services.msc'),
    @('Device Manager','إدارة الأجهزة','devmgmt.msc'),          @('Disk Cleanup','تنظيف القرص','cleanmgr'),
    @('System Configuration','إعدادات النظام (MSConfig)','msconfig'), @('Registry Editor','محرر الريجستري','regedit'),
    @('Startup Apps Folder','مجلد برامج بدء التشغيل','shell:startup'), @('Resource Monitor','مراقب الموارد','resmon'),
    @('Event Viewer','عارض الأحداث','eventvwr.msc'),             @('Reliability Monitor','مراقب الموثوقية','perfmon /rel'),
    @('Windows Tools','أدوات ويندوز','control admintools'),      @('Programs and Features','البرامج والميزات','appwiz.cpl'),
    @('Network Status & Reset','حالة الشبكة وإعادة ضبطها','ms-settings:network-status'), @('DirectX Diagnostic','تشخيص DirectX','dxdiag'),
    @('System Information','معلومات النظام','msinfo32'),        @('Temp Folder','مجلد الملفات المؤقتة','%temp%'),
    @('Advanced System Settings','إعدادات النظام المتقدمة','sysdm.cpl'), @('Memory Diagnostic','تشخيص الذاكرة','mdsched.exe'),
    @('Disk Management','إدارة الأقراص','diskmgmt.msc'),        @('Computer Management','إدارة الكمبيوتر','compmgmt.msc'),
    @('Group Policy Editor','محرر نهج المجموعة','gpedit.msc'),  @('Power Options','خيارات الطاقة','powercfg.cpl'),
    @('Sound Control Panel','لوحة تحكم الصوت','mmsys.cpl'),     @('Network Connections','اتصالات الشبكة','ncpa.cpl'),
    @('Task Scheduler','جدولة المهام','taskschd.msc'),          @('Advanced Firewall','الجدار الناري المتقدم','wf.msc'),
    @('Local Users & Groups','المستخدمون والمجموعات','lusrmgr.msc'), @('User Accounts (netplwiz)','حسابات المستخدمين (netplwiz)','netplwiz'),
    @('Performance Monitor','مراقب الأداء','perfmon.msc'),      @('Windows Update Settings','إعدادات تحديث ويندوز','ms-settings:windowsupdate')
)
foreach ($m in $mt) {
    Add-Tool maintenance ('open:' + $m[2]) 0 $m[0] $m[1] ("Opens: " + $m[2]) ("يفتح: " + $m[2]) -Kind open -Cmd $m[2]
}

# --- Users ---
Add-Tool users user_info             0 'View User Details'               'عرض تفاصيل المستخدمين'         'Shows all local accounts and their details.'      'يعرض كل الحسابات المحلية وتفاصيلها.'
Add-Tool users add_user 1 'Add New User' 'إضافة مستخدم جديد' 'Creates a new local account.' 'ينشئ حسابًا محليًا جديدًا.'
Add-Tool users change_password       1 'Change Password'                 'تغيير كلمة المرور'             'Sets a new password for an account.'              'يضبط كلمة مرور جديدة لحساب.'
Add-Tool users rename_user           1 'Rename User'                     'تغيير اسم مستخدم'              'Changes the username of an account.'              'يغيّر اسم المستخدم لحساب.'
Add-Tool users grant_admin           1 'Grant Administrator'             'منح صلاحيات المسؤول'           'Promotes an account to administrator.'            'يرقّي الحساب إلى مسؤول.'
Add-Tool users revoke_admin          1 'Revoke Administrator'            'سحب صلاحيات المسؤول'           'Demotes an account to standard user.'             'يحوّل الحساب إلى مستخدم عادي.'
Add-Tool users hide_account          1 'Hide Account from Login'         'إخفاء حساب من شاشة الدخول'     'Hides an account from the sign-in screen.'        'يخفي الحساب من شاشة تسجيل الدخول.'
Add-Tool users unhide_account        0 'Show Hidden Account'             'إظهار حساب مخفي'               'Shows a hidden account on the sign-in screen.'    'يُظهر الحساب المخفي على شاشة الدخول.'
Add-Tool users toggle_user_status 1 'Turn an Account Off / On' 'إيقاف حساب أو تشغيله' 'Nobody can sign in with an account that is off.' 'لا يستطيع أحد الدخول بحساب متوقف.'
Add-Tool users toggle_builtin_admin  1 'Built-in Administrator'          'حساب المسؤول المدمج'           'Enables or disables the hidden Administrator.'    'يفعّل أو يعطّل حساب Administrator المخفي.'
Add-Tool users delete_user           2 'Delete User'                     'حذف مستخدم'                    'Permanently removes a local account.'             'يحذف الحساب المحلي نهائيًا.'

# --- Tweaks ---
Add-Tool tweaks tweak_menu_delay 0 'Reduce Menu Delay' 'تسريع ظهور القوائم' 'Menus open with almost no wait.' 'تفتح القوائم دون انتظار تقريبًا.'
Add-Tool tweaks tweak_win11_menu   0 'Classic Right-Click Menu'       'قائمة الزر الأيمن الكلاسيكية'     'Restores the full context menu on Windows 11.'       'يعيد قائمة الزر الأيمن الكاملة في ويندوز 11.'
Add-Tool tweaks tweak_lock_screen 0 'Skip the Lock Screen' 'تخطي شاشة القفل' 'Goes straight to the password. The PC still locks.' 'ينتقل مباشرة إلى كلمة المرور، ويظل الجهاز يُقفل كالمعتاد.'
Add-Tool tweaks tweak_visuals 0 'Fewer Visual Effects' 'تقليل المؤثرات المرئية' 'Turns off animations and shadows. Useful on a slow PC.' 'يوقف الحركات والظلال. مفيد للأجهزة البطيئة.'
Add-Tool tweaks tweak_stickykeys 0 'Disable Sticky Keys Shortcut' 'إيقاف اختصار Sticky Keys' 'Pressing Shift five times no longer opens a question.' 'لن يظهر سؤال عند الضغط على Shift خمس مرات.'
Add-Tool tweaks tweak_network 0 'Disable Network Throttling' 'إيقاف تقييد الشبكة' 'Lifts the limit Windows sets on network traffic while media plays.' 'يرفع الحد الذي يضعه ويندوز على الشبكة أثناء تشغيل الوسائط.'
Add-Tool tweaks tweak_bing 0 'No Web Results in Start' 'إيقاف نتائج الويب في قائمة ابدأ' 'Start searches this PC only.' 'تبحث قائمة ابدأ في هذا الجهاز فقط.'
Add-Tool tweaks tweak_gamedvr 0 'Disable Game DVR / Game Bar' 'إيقاف Game DVR و Game Bar' 'Stops game recording in the background.' 'يوقف تسجيل الألعاب في الخلفية.'
Add-Tool tweaks tweak_mouse 0 'Disable Mouse Acceleration' 'إيقاف تسارع الماوس' 'The pointer moves the same distance at any speed.' 'يتحرك المؤشر المسافة نفسها مهما كانت السرعة.'
Add-Tool tweaks tweak_power 0 'Ultimate Performance Plan' 'خطة الطاقة القصوى' 'Turns on the maximum performance power plan. It uses more battery.' 'يشغّل خطة الطاقة للأداء الأقصى. تستهلك البطارية أكثر.'
Add-Tool tweaks tweak_p2p 0 'Do Not Share Updates' 'إيقاف مشاركة التحديثات' 'Windows no longer sends updates to other PCs over your connection.' 'لن يرسل ويندوز التحديثات إلى أجهزة أخرى عبر اتصالك.'
Add-Tool tweaks tweak_sysmain 1 'Disable SysMain' 'إيقاف SysMain' 'Can help when an old hard disk is always at 100%.' 'قد يفيد عندما يظل الهارد القديم مشغولًا بنسبة 100%.'
Add-Tool tweaks tweak_hibernation  1 'Disable Hibernation'            'إيقاف الإسبات'                    'Frees space on C: and disables Fast Startup.'         'يوفر مساحة على C: ويوقف التشغيل السريع.'
Add-Tool tweaks tweak_vbs 2 'Disable VBS / Memory Integrity' 'إيقاف VBS / Memory Integrity' 'Some games may run faster, but Windows is less protected.' 'قد تعمل بعض الألعاب أسرع، لكن حماية ويندوز تقل.'
Add-Tool tweaks tweak_all 1 'Apply All Safe Tweaks' 'تطبيق كل التعديلات الآمنة' 'Turns on every tweak marked Safe. Protection is never lowered.' 'يفعّل كل التعديلات المعلّمة «آمن»، ولا يقلل الحماية أبدًا.'
Add-Tool tweaks tweak_restore 1 'Turn All Tweaks Off' 'إيقاف كل التعديلات' 'Gives every tweak its earlier setting back.' 'يعيد لكل تعديل إعداده السابق.'

# --- Windows & Office licensing ---
Add-Tool licensing wo_win_activate      1 'Activate Windows (Product Key)' 'تفعيل ويندوز بمفتاح منتج'    'Activates Windows with your own valid key.'           'يفعّل ويندوز بمفتاحك الصالح.'
Add-Tool licensing wo_win_convert       2 'Change Windows Edition'         'تغيير إصدار ويندوز'          'Switch edition (e.g. Home to Pro) with a key.'        'تغيير الإصدار (مثل Home إلى Pro) بمفتاح.'
Add-Tool licensing wo_win_remove_key    2 'Remove Windows Product Key'     'إزالة مفتاح ويندوز'          'Uninstalls the current Windows key.'                  'يزيل مفتاح ويندوز الحالي.'
Add-Tool licensing wo_office_activate   1 'Activate Office (Volume Key)'   'تفعيل أوفيس بمفتاح Volume'   'Activates Office with your own volume key.'           'يفعّل أوفيس بمفتاح Volume خاص بك.'
Add-Tool licensing wo_office_convert    2 'Change Office License Type'     'تغيير نوع ترخيص أوفيس'       'Convert Office between Retail and Volume.'            'تحويل أوفيس بين Retail و Volume.'
Add-Tool licensing wo_office_remove_key 2 'Remove Office Product Keys'     'إزالة مفاتيح أوفيس'          'Removes detected Office keys.'                        'يزيل مفاتيح أوفيس المكتشفة.'
Add-Tool licensing wo_office_uninstall 2 'Uninstall Office Completely' 'إزالة أوفيس بالكامل' 'Removes the Office products installed by Click-to-Run. Documents stay.' 'يزيل منتجات أوفيس المثبتة بتقنية Click-to-Run، وتبقى مستنداتك.'

# ------------------------------------------------------------------
# What each Caution and Risky tool will do. The window shows it before the tool starts.
#   Undo: undo  = in the undo list of WinRTP     point = a restore point can bring it back
#         self  = a tool of the same section     app   = remove it in Settings > Apps
#         none  = nothing stays changed          no    = it cannot be undone
# ------------------------------------------------------------------
$ToolNotes = @{}
function Add-Note($Label, $Undo, $En, $Ar) { $ToolNotes[$Label] = @{ Undo = $Undo; En = $En; Ar = $Ar } }
Add-Note comp_cleanup no 'Removes old copies of Windows parts that updates have replaced. It can take a while.' 'يحذف النسخ القديمة من مكونات ويندوز التي حلّت التحديثات محلها. قد يستغرق بعض الوقت.'
Add-Note clean_updates no 'Deletes the Windows.old folder. You can no longer go back to the previous Windows, and files that are only in that folder are lost.' 'يحذف مجلد Windows.old. لن تستطيع الرجوع إلى نسخة ويندوز السابقة، وأي ملفات موجودة فيه فقط ستضيع.'
Add-Note internet undo 'Clears the DNS cache and renews the address, so the connection drops for a moment. The deep reset is a separate question.' 'يمسح كاش DNS ويجدد العنوان، فينقطع الاتصال للحظات. إعادة الضبط العميقة لها سؤال منفصل.'
Add-Note clean_events no 'Empties the Windows event logs. A copy of the System and Application logs is kept, and the Security log is not touched.' 'يفرّغ سجلات أحداث ويندوز. تُحفظ نسخة من سجلي System و Application، ولا يُمس سجل Security.'
Add-Note rammap_optimizer self 'Empties cached memory now with Microsoft RAMMap, after checking its signature. It can also do so every hour with a scheduled task, which the same tool removes. Programs may be slow for a moment.' 'يفرّغ الذاكرة المخزنة الآن بأداة RAMMap من مايكروسوفت بعد التأكد من توقيعها. ويمكنه تكرار ذلك كل ساعة بمهمة مجدولة تزيلها الأداة نفسها. قد تبطؤ البرامج للحظات.'
Add-Note chkdsk no 'You choose between looking only and repairing. A repair of the Windows drive runs at the next restart.' 'تختار بين الفحص فقط والإصلاح. إصلاح قرص ويندوز يعمل عند إعادة التشغيل التالية.'
Add-Note usb_rescue no 'Shows every hidden file on the drive you pick. No file is deleted.' 'يُظهر كل الملفات المخفية على القرص الذي تختاره. لا يُحذف أي ملف.'
Add-Note write_protect_fix undo 'Turns off the write protection of the USB drive you pick. No file is deleted.' 'يلغي حماية الكتابة من الفلاشة التي تختارها. لا يُحذف أي ملف.'
Add-Note secure_wipe no 'Fills the free space of a drive so that deleted files cannot be recovered. It can take hours, and it adds wear to an SSD.' 'يملأ المساحة الفارغة حتى لا يمكن استرجاع الملفات المحذوفة. قد يستغرق ساعات، ويستهلك من عمر الـ SSD.'
Add-Note shutdown self 'Turns the PC off after the time you type. "Cancel Auto Shutdown" stops it.' 'يطفئ الجهاز بعد المدة التي تكتبها، ويمكنك إيقافه من «إلغاء إيقاف التشغيل المجدول».'
Add-Note change_dns undo 'Sets the DNS server of the connected networks. Some company or school networks need their own DNS.' 'يضبط خادم DNS للشبكات المتصلة. بعض شبكات الشركات والمدارس تحتاج إلى DNS الخاص بها.'
Add-Note context_menu_mgr undo 'Adds "Take Ownership" to the right-click menu, or removes it. Use it only on your own files: on Windows folders it can break Windows.' 'يضيف «Take Ownership» إلى قائمة الزر الأيمن أو يزيله. استخدمه على ملفاتك فقط، لأن استخدامه على مجلدات ويندوز قد يعطّله.'
Add-Note menu_firewall_manager self 'Adds a firewall rule that blocks the program you pick, or removes a rule that WinRTP added.' 'يضيف قاعدة تمنع البرنامج الذي تختاره من الإنترنت، أو يزيل قاعدة أضافها WinRTP.'
Add-Note full_system_backup none 'Copies Windows and its programs to a second drive. It can take hours and needs a lot of free space.' 'ينسخ ويندوز وبرامجه إلى قرص ثانٍ. قد يستغرق ساعات ويحتاج مساحة كبيرة.'
Add-Note disable_updates undo 'Turns automatic updates off. This PC gets no security fixes until you turn them on again.' 'يوقف التحديثات التلقائية. لن تصل إصلاحات الأمان إلى هذا الجهاز حتى تشغّلها من جديد.'
Add-Note debloat undo 'You pick the built-in apps to remove, for your account only. The Microsoft Store can install them again.' 'تختار التطبيقات المدمجة التي تريد إزالتها من حسابك فقط، ويمكن للمتجر تثبيتها من جديد.'
Add-Note bios none 'Restarts the PC into its BIOS settings. Save your work first.' 'يعيد تشغيل الجهاز إلى إعدادات BIOS. احفظ عملك أولًا.'
Add-Note safemode none 'Restarts the PC into Safe Mode. Save your work first. Sign in with your password, because a PIN may not work there.' 'يعيد تشغيل الجهاز في الوضع الآمن. احفظ عملك أولًا، وادخل بكلمة المرور لأن رمز PIN قد لا يعمل هناك.'
Add-Note normalmode none 'Turns Safe Mode off and asks before it restarts the PC.' 'يلغي الوضع الآمن ويسألك قبل إعادة تشغيل الجهاز.'
Add-Note winupdate no 'Clears the cache of Windows Update. Installed updates stay, but the list of past updates becomes empty.' 'يمسح كاش تحديثات ويندوز. تبقى التحديثات المثبتة، لكن قائمة التحديثات السابقة تصبح فارغة.'
Add-Note store_apps none 'Clears the Store cache and registers the built-in apps again. Open Store apps may close.' 'يمسح كاش المتجر ويسجل التطبيقات المدمجة من جديد. قد تُغلق تطبيقات المتجر المفتوحة.'
Add-Note icons_thumbs none 'Restarts Explorer. The taskbar disappears for a moment and open folders close.' 'يعيد تشغيل المستكشف. يختفي شريط المهام للحظات وتُغلق المجلدات المفتوحة.'
Add-Note taskbar_search none 'Restarts Explorer. The taskbar disappears for a moment and open folders close.' 'يعيد تشغيل المستكشف. يختفي شريط المهام للحظات وتُغلق المجلدات المفتوحة.'
Add-Note fix_printer no 'Removes everything that is waiting to be printed. Print it again afterwards.' 'يحذف كل ما ينتظر الطباعة. اطبعه مرة أخرى بعد ذلك.'
Add-Note restart_services none 'Windows Update, downloads and certificates stop for a moment and start again.' 'تتوقف خدمات التحديث والتنزيل والشهادات للحظات ثم تعود.'
Add-Note offlinescan none 'The PC restarts at once and scans for about 15 minutes. Save your work first.' 'يُعاد تشغيل الجهاز فورًا ويستمر الفحص نحو 15 دقيقة. احفظ عملك أولًا.'
Add-Note fix_defender undo 'Removes the rules that switch Defender off, then starts and updates it. On a company or school PC those rules may belong to the IT department.' 'يزيل القواعد التي توقف Defender ثم يشغّله ويحدّثه. في جهاز شركة أو مدرسة قد تكون هذه القواعد من قسم الدعم الفني.'
Add-Note clear_defender_history no 'Clears the list in Windows Security. Files in quarantine stay there.' 'يمسح القائمة في «أمان ويندوز»، وتبقى الملفات المعزولة كما هي.'
Add-Note reset_hosts undo 'Shows your own entries, saves the file and then puts the original content back.' 'يعرض الإدخالات المضافة ويحفظ الملف، ثم يعيد محتواه الأصلي.'
Add-Note firewall_reset undo 'Removes your own firewall rules and puts the Windows ones back. Some programs ask for permission again.' 'يحذف قواعدك الخاصة ويعيد قواعد ويندوز. ستطلب بعض البرامج الإذن من جديد.'
Add-Note disable_telemetry undo 'Sets the lowest level of diagnostic data and turns its service off.' 'يضبط أقل مستوى من بيانات التشخيص ويوقف خدمتها.'
Add-Note driver_smart_install point 'Looks for missing drivers on this PC, in a Drivers folder, at the maker and in Windows Update, and installs them. The screen may flicker. New firmware stays even after a restore point.' 'يبحث عن التعريفات الناقصة في هذا الجهاز وفي مجلد Drivers ولدى الشركة المصنعة وفي Windows Update ثم يثبتها. قد تومض الشاشة. أما تحديث البرنامج الثابت (Firmware) فلا ترجعه نقطة الاستعادة.'
Add-Note driver_oem_full point 'Installs the official update tool of the maker and lets it install its drivers. BIOS updates are a separate question, and a restore point does not undo them.' 'يثبت أداة التحديث الرسمية من الشركة المصنعة لتثبت تعريفاتها. تحديثات BIOS لها سؤال منفصل، ولا ترجعها نقطة الاستعادة.'
Add-Note driver_vendor_tools app 'Shows the official tools for this PC and installs the one you pick. What that tool installs later, such as a BIOS update, may stay for good.' 'يعرض الأدوات الرسمية المناسبة لهذا الجهاز ويثبت ما تختاره منها. ما تثبته تلك الأداة بعد ذلك، مثل تحديث BIOS، قد لا يمكن الرجوع عنه.'
Add-Note driver_from_folder point 'Installs the drivers from the folder you pick that match this PC. Use a folder you trust.' 'يثبت من المجلد الذي تختاره التعريفات المطابقة لهذا الجهاز. استخدم مجلدًا تثق به.'
Add-Note driver_surface point 'Downloads the official Microsoft pack for this Surface and installs drivers and firmware. Keep the charger connected. A restore point brings back the drivers, not the firmware.' 'يحمّل الحزمة الرسمية من مايكروسوفت لجهاز Surface ويثبت التعريفات والبرامج الثابتة (Firmware). أبقِ الشاحن موصولًا. نقطة الاستعادة ترجع التعريفات فقط.'
Add-Note driver_updater point 'Shows the drivers that Windows Update has for this PC and installs the ones you pick. A restore point does not undo firmware.' 'يعرض التعريفات المتاحة لهذا الجهاز في Windows Update ويثبت ما تختاره. نقطة الاستعادة لا ترجع البرامج الثابتة (Firmware).'
Add-Note restore_drivers point 'Installs the drivers of an earlier backup that fit this PC.' 'يثبت من نسخة احتياطية سابقة التعريفات المناسبة لهذا الجهاز.'
Add-Note drivers_uninstaller_wizard undo 'Removes the driver you pick. A copy is saved first. The part may stop working until it has a driver again.' 'يزيل التعريف الذي تختاره بعد حفظ نسخة منه. قد تتوقف القطعة عن العمل حتى يُثبت لها تعريف.'
Add-Note browser_cache no 'Shows how big the cache of each browser is and asks before it is removed. An open browser has to be closed.' 'يعرض حجم كاش كل متصفح ويسألك قبل حذفه. يلزم إغلاق المتصفح المفتوح.'
Add-Note pause_updates self 'Pauses Windows Update for 1 to 5 weeks, or resumes it.' 'يوقف تحديثات ويندوز من أسبوع إلى 5 أسابيع، أو يستأنفها.'
Add-Note install_core_runtimes app 'Installs 13 free packages with Winget: the C++ runtimes, DirectX, .NET, WebView2 and Oracle Java, which has its own licence terms. It asks once more and shows the list.' 'يثبت 13 حزمة مجانية عبر Winget: مكتبات C++ و DirectX و .NET و WebView2 و Oracle Java التي لها شروط ترخيص خاصة. يعرض القائمة ويسألك مرة أخيرة.'
Add-Note restore_apps_list app 'Installs every app of the backup list with Winget. It can take a while.' 'يثبت كل برامج القائمة المحفوظة عبر Winget. قد يستغرق بعض الوقت.'
Add-Note apps_uninstaller_wizard no 'Removes the program you type. Its own settings may be removed too.' 'يزيل البرنامج الذي تكتبه، وقد تُحذف إعداداته معه.'
Add-Note add_user self 'Creates a local account on this PC with the name and password you type.' 'ينشئ حسابًا محليًا على هذا الجهاز بالاسم وكلمة المرور اللذين تكتبهما.'
Add-Note change_password no 'Sets a new password without the old one. For another account, this loses its encrypted files and the passwords that Windows saved for it. If you know the old password, change it in Settings instead.' 'يضبط كلمة مرور جديدة دون القديمة. يفقد الحساب بذلك ملفاته المشفّرة وكلمات المرور التي حفظها ويندوز له. إن كنت تعرف القديمة فغيّرها من الإعدادات.'
Add-Note rename_user self 'Changes the name used to sign in. The folder in C:\Users keeps its name.' 'يغيّر الاسم المستخدم للدخول، ويبقى اسم المجلد في C:\Users كما هو.'
Add-Note grant_admin self 'The account will be able to change everything on this PC.' 'سيتمكن الحساب من تغيير كل شيء في هذا الجهاز.'
Add-Note revoke_admin self 'The account becomes a standard user. The last administrator is protected.' 'يصبح الحساب مستخدمًا عاديًا. لا يمكن تغيير آخر مسؤول في الجهاز.'
Add-Note hide_account undo 'The account disappears from the sign-in screen, but it still exists.' 'يختفي الحساب من شاشة الدخول لكنه يظل موجودًا.'
Add-Note toggle_user_status self 'Turns an account off so that nobody can sign in with it, or turns it on again.' 'يوقف الحساب فلا يستطيع أحد الدخول به، أو يعيد تشغيله.'
Add-Note toggle_builtin_admin self 'Turns the built-in Administrator on or off. It has no limits, so use it only for a repair.' 'يشغّل حساب Administrator المدمج أو يوقفه. لا حدود لصلاحياته، فاستخدمه للإصلاح فقط.'
Add-Note delete_user no 'Deletes the account you pick. Its files stay in C:\Users, where only an administrator can open them.' 'يحذف الحساب الذي تختاره. تبقى ملفاته في C:\Users ولا يفتحها إلا مسؤول.'
Add-Note tweak_sysmain undo 'Turns off the service that loads programs into memory ahead of time. On an SSD it rarely helps.' 'يوقف الخدمة التي تحمّل البرامج في الذاكرة مسبقًا. نادرًا ما يفيد مع الـ SSD.'
Add-Note tweak_hibernation undo 'Turns off hibernation and Fast Startup and frees their space on the Windows drive.' 'يوقف الإسبات والتشغيل السريع ويوفر مساحتهما على قرص ويندوز.'
Add-Note tweak_vbs undo 'Turns off a protection against harmful drivers. Do this only if a game or program needs it. A restart is needed.' 'يوقف حماية من التعريفات الضارة. لا تفعل ذلك إلا إذا احتاجته لعبة أو برنامج. يلزم إعادة التشغيل.'
Add-Note tweak_all undo 'Turns on every tweak marked Safe. Memory integrity, hibernation, SysMain and Windows Update are not touched. It asks before it restarts Explorer.' 'يفعّل كل التعديلات المعلّمة «آمن». لا يمس Memory Integrity ولا الإسبات ولا SysMain ولا تحديثات ويندوز، ويسألك قبل إعادة تشغيل المستكشف.'
Add-Note tweak_restore self 'Every tweak gets its earlier setting back. If that is not known, it gets the setting of a new Windows. You can turn each tweak on again here.' 'يعود لكل تعديل إعداده السابق. إن لم يكن معروفًا يأخذ إعداد ويندوز الجديد. يمكنك تفعيل أي تعديل من جديد من هنا.'
Add-Note wo_win_activate no 'Installs the key you type and activates Windows online.' 'يثبت المفتاح الذي تكتبه ويفعّل ويندوز عبر الإنترنت.'
Add-Note wo_win_convert no 'Changes the edition of Windows with your key, or with a public setup key from Microsoft. A setup key does not activate Windows: you still need a licence. Going back can need a new installation.' 'يغيّر إصدار ويندوز بمفتاحك أو بمفتاح تثبيت عام من مايكروسوفت. مفتاح التثبيت لا يفعّل ويندوز، فستظل بحاجة إلى ترخيص. وقد يحتاج الرجوع إلى تثبيت ويندوز من جديد.'
Add-Note wo_win_remove_key no 'Removes the Windows key from this PC. Windows is not activated until you enter a key again, so write yours down first.' 'يزيل مفتاح ويندوز من هذا الجهاز. لن يكون ويندوز مفعّلًا حتى تُدخل مفتاحًا، فاكتب مفتاحك أولًا.'
Add-Note wo_office_activate no 'Installs your Office volume key and activates Office.' 'يثبت مفتاح Volume الخاص بك ويفعّل أوفيس.'
Add-Note wo_office_convert no 'Changes the licence type of Office with the official Microsoft tool. Office needs a matching key afterwards.' 'يغيّر نوع ترخيص أوفيس بأداة مايكروسوفت الرسمية. يحتاج أوفيس بعدها إلى مفتاح مناسب.'
Add-Note wo_office_remove_key no 'Removes the Office keys that are found. Office asks for a key again.' 'يزيل مفاتيح أوفيس المكتشفة، وسيطلب أوفيس مفتاحًا من جديد.'
Add-Note wo_office_uninstall no 'Removes Office with the official Microsoft tool. Your documents stay.' 'يزيل أوفيس بأداة مايكروسوفت الرسمية. تبقى مستنداتك.'

$RestoreTool = [pscustomobject]@{ Cat='optimize'; Label='create_restore_point'; Level=0; En='Create Restore Point'; Ar='إنشاء نقطة استعادة'; EnD=''; ArD=''; Arg=''; Kind='bat'; Cmd=''; Sec='' }
$FeaturedLabels = @('quick_optimize','clean','sfc','dism','defrag','quickscan','internet','apps_updater_wizard')

# ------------------------------------------------------------------
# Settings
# ------------------------------------------------------------------
$script:Lang = 'en'
if ((Get-Culture).TwoLetterISOLanguageName -eq 'ar') { $script:Lang = 'ar' }
try {
    if (Test-Path $SettingsFile) {
        $saved = Get-Content $SettingsFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($saved.Lang -in @('en','ar')) { $script:Lang = $saved.Lang }
    }
} catch { }

function Save-Settings {
    try {
        if (-not (Test-Path $SettingsDir)) { New-Item -ItemType Directory -Path $SettingsDir -Force | Out-Null }
        @{ Lang = $script:Lang } | ConvertTo-Json | Set-Content -Path $SettingsFile -Encoding UTF8
    } catch { }
}

function T([string]$key) { return $Str[$script:Lang][$key] }
function Join-Sub([string]$a, [string]$b) {
    # Right-to-left marks keep mixed Arabic/English parts in the right order
    if ($script:Lang -eq 'ar') { $m = [string][char]0x200F; return ($a + $m + '   ·   ' + $m + $b) }
    return ($a + '   ·   ' + $b)
}
function Get-ShownName($obj) { if ($script:Lang -eq 'ar') { $obj.Ar } else { $obj.En } }
function Desc($obj) { if ($script:Lang -eq 'ar') { $obj.ArD } else { $obj.EnD } }
function CatName($c) { if ($script:Lang -eq 'ar') { $c.ar } else { $c.en } }
function CatSub($c)  { if ($script:Lang -eq 'ar') { $c.arSub } else { $c.enSub } }

# ------------------------------------------------------------------
# XAML
# ------------------------------------------------------------------
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="WinRTP - Windows Repair Tool Pro | Created By Eng / Khaled Shahien"
        Width="1260" Height="800" MinWidth="900" MinHeight="520"
        WindowStartupLocation="CenterScreen" WindowStyle="None" ResizeMode="CanResize"
        Background="#0E1220" FontFamily="Segoe UI" UseLayoutRounding="True"
        TextOptions.TextFormattingMode="Display" SnapsToDevicePixels="True">
  <WindowChrome.WindowChrome>
    <WindowChrome CaptionHeight="40" ResizeBorderThickness="6" GlassFrameThickness="0" CornerRadius="0" UseAeroCaptionButtons="False"/>
  </WindowChrome.WindowChrome>

  <Window.Resources>
    <FontFamily x:Key="Icons">Segoe Fluent Icons, Segoe MDL2 Assets</FontFamily>
    <LinearGradientBrush x:Key="AccentGrad" StartPoint="0,0" EndPoint="1,1">
      <GradientStop Color="#6D8BFF" Offset="0"/>
      <GradientStop Color="#A855F7" Offset="1"/>
    </LinearGradientBrush>
    <!-- darker, so that white text on it is easy to read -->
    <LinearGradientBrush x:Key="AccentStrong" StartPoint="0,0" EndPoint="1,1">
      <GradientStop Color="#4F6BE8" Offset="0"/>
      <GradientStop Color="#9333EA" Offset="1"/>
    </LinearGradientBrush>

    <!-- shown only when the keyboard is used -->
    <Style x:Key="FocusRing">
      <Setter Property="Control.Template">
        <Setter.Value>
          <ControlTemplate>
            <Rectangle Stroke="#C7D0FF" StrokeThickness="2" RadiusX="12" RadiusY="12" Margin="-2" SnapsToDevicePixels="True"/>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style TargetType="ToolTip">
      <Setter Property="Background" Value="#1E2642"/>
      <Setter Property="Foreground" Value="#E6E9F5"/>
      <Setter Property="BorderBrush" Value="#3C4A85"/>
      <Setter Property="Padding" Value="10,6"/>
      <Setter Property="MaxWidth" Value="420"/>
    </Style>

    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="10"/>
      <Setter Property="MinWidth" Value="10"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Track x:Name="PART_Track" IsDirectionReversed="True">
              <Track.Thumb>
                <Thumb>
                  <Thumb.Template>
                    <ControlTemplate TargetType="Thumb">
                      <Border CornerRadius="4" Background="#2A3252" Margin="2"/>
                    </ControlTemplate>
                  </Thumb.Template>
                </Thumb>
              </Track.Thumb>
            </Track>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="NavItem" TargetType="RadioButton">
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRing}"/>
      <Setter Property="Foreground" Value="#A9B1CC"/>
      <Setter Property="Height" Value="38"/>
      <Setter Property="Margin" Value="12,1"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontSize" Value="13.5"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="bd" CornerRadius="10" Background="Transparent" Padding="14,0">
              <Grid>
                <Border x:Name="bar" Width="3" Height="18" CornerRadius="2" Background="{StaticResource AccentGrad}"
                        HorizontalAlignment="Left" Margin="-14,0,0,0" Visibility="Collapsed"/>
                <ContentPresenter VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#161C30"/>
                <Setter Property="Foreground" Value="#FFFFFF"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#1E2642"/>
                <Setter Property="Foreground" Value="#FFFFFF"/>
                <Setter TargetName="bar" Property="Visibility" Value="Visible"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Card" TargetType="ButtonBase">
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRing}"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="#E6E9F5"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ButtonBase">
            <Border x:Name="bd" Background="#141A2C" BorderBrush="#20273F" BorderThickness="1" CornerRadius="14"
                    Padding="{TemplateBinding Padding}" RenderTransformOrigin="0.5,0.5">
              <Border.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Border.RenderTransform>
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#192039"/>
                <Setter TargetName="bd" Property="BorderBrush" Value="#3C4A85"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="RenderTransform">
                  <Setter.Value><ScaleTransform ScaleX="0.97" ScaleY="0.97"/></Setter.Value>
                </Setter>
              </Trigger>
              <Trigger Property="IsKeyboardFocused" Value="True">
                <Setter TargetName="bd" Property="BorderBrush" Value="#6D8BFF"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="AppChip" TargetType="ToggleButton">
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRing}"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Foreground" Value="#DDE2F2"/>
      <Setter Property="Margin" Value="0,0,8,8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ToggleButton">
            <Border x:Name="bd" Background="#1C2338" BorderBrush="#2A3152" BorderThickness="1" CornerRadius="10" Padding="12,8,14,8">
              <StackPanel Orientation="Horizontal">
                <TextBlock x:Name="mark" Text="&#xE739;" FontFamily="{StaticResource Icons}" FontSize="14" Foreground="#8790B0" Margin="0,0,9,0" VerticalAlignment="Center" FlowDirection="LeftToRight"/>
                <ContentPresenter VerticalAlignment="Center"/>
              </StackPanel>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="BorderBrush" Value="#5B6BB0"/></Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#2222D3EE"/>
                <Setter TargetName="bd" Property="BorderBrush" Value="#22D3EE"/>
                <Setter TargetName="mark" Property="Text" Value="&#xE73A;"/>
                <Setter TargetName="mark" Property="Foreground" Value="#22D3EE"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Pill" TargetType="Button">
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRing}"/>
      <Setter Property="Foreground" Value="#DDE2F2"/>
      <Setter Property="Background" Value="#171D31"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontSize" Value="12.5"/>
      <Setter Property="Height" Value="38"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="10" Padding="12,0">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Opacity" Value="0.85"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="bd" Property="Opacity" Value="0.7"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="bd" Property="Opacity" Value="0.45"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="WinBtn" TargetType="Button">
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRing}"/>
      <Setter Property="Width" Value="46"/>
      <Setter Property="Height" Value="40"/>
      <Setter Property="Foreground" Value="#C9CFE3"/>
      <Setter Property="FontFamily" Value="{StaticResource Icons}"/>
      <Setter Property="FontSize" Value="10"/>
      <Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="Transparent">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Background" Value="#1D2440"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="CloseBtn" TargetType="Button" BasedOn="{StaticResource WinBtn}">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="Transparent">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#E81123"/>
                <Setter Property="Foreground" Value="White"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="SearchBox" TargetType="TextBox">
      <Setter Property="Foreground" Value="#E6E9F5"/>
      <Setter Property="CaretBrush" Value="#9DB0FF"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="VerticalContentAlignment" Value="Center"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <Border x:Name="bd" Background="#141A2C" BorderBrush="#232A44" BorderThickness="1" CornerRadius="12">
              <ScrollViewer x:Name="PART_ContentHost" Margin="38,0,12,0" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="bd" Property="BorderBrush" Value="#6D8BFF"/></Trigger>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Background" Value="#171E33"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Border x:Name="RootBorder" Background="#0E1220">
    <Grid>
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="256"/>
        <ColumnDefinition Width="*"/>
      </Grid.ColumnDefinitions>

      <!-- ============ Sidebar ============ -->
      <Border Grid.Column="0" Background="#0A0E19" BorderBrush="#171D30" BorderThickness="0,0,1,0">
        <Grid>
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
          </Grid.RowDefinitions>

          <StackPanel Grid.Row="0" Orientation="Horizontal" Margin="22,20,16,14">
            <Border Width="42" Height="42" CornerRadius="12" Background="{StaticResource AccentGrad}">
              <TextBlock Text="&#xE90F;" FontFamily="{StaticResource Icons}" FontSize="20" Foreground="White"
                         HorizontalAlignment="Center" VerticalAlignment="Center" FlowDirection="LeftToRight"/>
            </Border>
            <StackPanel Margin="12,0,0,0" VerticalAlignment="Center">
              <TextBlock Text="WinRTP" FontSize="19" FontWeight="Bold" Foreground="White"/>
              <TextBlock x:Name="LogoSub" Text="GUI Edition" FontSize="11.5" Foreground="#8790B0"/>
            </StackPanel>
          </StackPanel>

          <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
            <StackPanel x:Name="SideNav" Margin="0,4,0,8"/>
          </ScrollViewer>

          <StackPanel Grid.Row="2" Margin="14,6,14,14">
            <Button x:Name="BtnRestore" Style="{StaticResource Pill}" Background="{StaticResource AccentStrong}" Foreground="White" Margin="0,0,0,8" Height="40">
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="&#xE777;" FontFamily="{StaticResource Icons}" FontSize="14" VerticalAlignment="Center" Margin="0,0,8,0" FlowDirection="LeftToRight"/>
                <TextBlock x:Name="BtnRestoreText" Text="Create Restore Point" FontWeight="SemiBold" VerticalAlignment="Center"/>
              </StackPanel>
            </Button>
            <UniformGrid Columns="2" Margin="0,0,0,12">
              <Button x:Name="BtnLang" Style="{StaticResource Pill}" Margin="0,0,4,0">
                <StackPanel Orientation="Horizontal">
                  <TextBlock Text="&#xE774;" FontFamily="{StaticResource Icons}" FontSize="13" VerticalAlignment="Center" Margin="0,0,7,0" FlowDirection="LeftToRight"/>
                  <TextBlock x:Name="BtnLangText" Text="العربية" VerticalAlignment="Center"/>
                </StackPanel>
              </Button>
              <Button x:Name="BtnConsole" Style="{StaticResource Pill}" Margin="4,0,0,0">
                <StackPanel Orientation="Horizontal">
                  <TextBlock Text="&#xE756;" FontFamily="{StaticResource Icons}" FontSize="13" VerticalAlignment="Center" Margin="0,0,7,0" FlowDirection="LeftToRight"/>
                  <TextBlock x:Name="BtnConsoleText" Text="Classic" VerticalAlignment="Center"/>
                </StackPanel>
              </Button>
            </UniformGrid>

            <Border x:Name="CreditCard" CornerRadius="12" Background="#111628" BorderBrush="#1C2340" BorderThickness="1" Padding="12,11" Cursor="Hand">
              <DockPanel>
              <Border x:Name="SideAvatar" DockPanel.Dock="Left" Width="40" Height="40" CornerRadius="20" Margin="0,0,10,0"
                      Background="#2A3252" BorderBrush="#8EA6FF" BorderThickness="2" VerticalAlignment="Center" FlowDirection="LeftToRight">
                <TextBlock x:Name="SideAvatarText" Text="KS" FontSize="15" FontWeight="Bold" Foreground="White"
                           HorizontalAlignment="Center" VerticalAlignment="Center"/>
              </Border>
              <StackPanel VerticalAlignment="Center">
                <TextBlock x:Name="CreditLabel" Text="Created By" FontSize="11" Foreground="#8790B0"/>
                <TextBlock x:Name="CreditName" Text="Eng / Khaled Shahien" FontSize="12.5" FontWeight="Bold" Margin="0,1,0,3" TextTrimming="CharacterEllipsis">
                  <TextBlock.Foreground>
                    <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                      <GradientStop Color="#8EA6FF" Offset="0"/>
                      <GradientStop Color="#D08CFF" Offset="1"/>
                    </LinearGradientBrush>
                  </TextBlock.Foreground>
                </TextBlock>
                <TextBlock x:Name="ContactLink" Text="Contact me" FontSize="11.5" FontWeight="SemiBold" Foreground="#8EA6FF"/>
              </StackPanel>
              </DockPanel>
            </Border>
          </StackPanel>
        </Grid>
      </Border>

      <!-- ============ Content ============ -->
      <Grid Grid.Column="1">
        <Grid.RowDefinitions>
          <RowDefinition Height="40"/>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="*"/>
          <RowDefinition Height="34"/>
        </Grid.RowDefinitions>

        <Grid Grid.Row="0">
          <TextBlock x:Name="TitleBarText" Text="Windows Repair Tool Pro" Foreground="#8790B0" FontSize="11.5"
                     VerticalAlignment="Center" Margin="32,0,0,0"/>
          <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" FlowDirection="LeftToRight">
            <Button x:Name="BtnMin" Style="{StaticResource WinBtn}" Content="&#xE921;"/>
            <Button x:Name="BtnMax" Style="{StaticResource WinBtn}" Content="&#xE922;"/>
            <Button x:Name="BtnClose" Style="{StaticResource CloseBtn}" Content="&#xE8BB;"/>
          </StackPanel>
        </Grid>

        <Grid Grid.Row="1" Margin="32,6,32,18">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>
          <StackPanel VerticalAlignment="Center">
            <TextBlock x:Name="PageTitle" Text="Home" FontSize="26" FontWeight="SemiBold" Foreground="White"/>
            <TextBlock x:Name="PageSub" Text="" FontSize="13" Foreground="#8790B0" Margin="0,4,0,0" TextWrapping="Wrap"/>
          </StackPanel>
          <Grid Grid.Column="1" Width="320" Height="42" VerticalAlignment="Center" Margin="16,0,0,0">
            <TextBox x:Name="SearchBox" Style="{StaticResource SearchBox}"/>
            <TextBlock Text="&#xE721;" FontFamily="{StaticResource Icons}" FontSize="14" Foreground="#8790B0"
                       VerticalAlignment="Center" HorizontalAlignment="Left" Margin="14,0,0,0" IsHitTestVisible="False" FlowDirection="LeftToRight"/>
            <TextBlock x:Name="SearchHint" Text="Search all tools..." FontSize="13" Foreground="#8790B0"
                       VerticalAlignment="Center" HorizontalAlignment="Left" Margin="40,0,0,0" IsHitTestVisible="False"/>
          </Grid>
        </Grid>

        <ScrollViewer x:Name="Body" Grid.Row="2" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="24,0,20,20"/>

        <Border Grid.Row="3" Background="#0B0F1B" BorderBrush="#171D30" BorderThickness="0,1,0,0">
          <DockPanel Margin="24,0">
            <TextBlock x:Name="StatusRight" DockPanel.Dock="Right" Foreground="#8790B0" FontSize="11.5" VerticalAlignment="Center"/>
            <DockPanel VerticalAlignment="Center" Margin="0,0,16,0">
              <Ellipse x:Name="StatusDot" DockPanel.Dock="Left" Width="8" Height="8" Fill="#34D399" Margin="0,0,10,0"/>
              <TextBlock x:Name="StatusText" Foreground="#C9CFE3" FontSize="12" TextTrimming="CharacterEllipsis" AutomationProperties.LiveSetting="Polite"/>
            </DockPanel>
          </DockPanel>
        </Border>
      </Grid>

      <!-- ============ Confirm dialog ============ -->
      <Grid x:Name="Overlay" Grid.ColumnSpan="2" Background="#CC050810" Visibility="Collapsed"
            KeyboardNavigation.TabNavigation="Cycle" KeyboardNavigation.ControlTabNavigation="Cycle" KeyboardNavigation.DirectionalNavigation="Cycle">
        <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Focusable="False">
        <Border Width="520" CornerRadius="18" Background="#151A2C" BorderBrush="#2A3150" BorderThickness="1" Padding="26"
                HorizontalAlignment="Center" VerticalAlignment="Center">
          <StackPanel>
            <StackPanel Orientation="Horizontal">
              <Border x:Name="DlgChip" Width="44" Height="44" CornerRadius="12" Background="#33F87171">
                <TextBlock x:Name="DlgGlyph" Text="&#xE7BA;" FontFamily="{StaticResource Icons}" FontSize="20" Foreground="#F87171"
                           HorizontalAlignment="Center" VerticalAlignment="Center" FlowDirection="LeftToRight"/>
              </Border>
              <StackPanel Margin="14,0,0,0" VerticalAlignment="Center">
                <TextBlock x:Name="DlgTitle" Text="Are you sure?" FontSize="18" FontWeight="SemiBold" Foreground="White"/>
                <TextBlock x:Name="DlgTool" Text="" FontSize="13" Foreground="#9DB0FF" Margin="0,2,0,0"/>
              </StackPanel>
            </StackPanel>
            <TextBlock x:Name="DlgDesc" Text="" FontSize="13.5" LineHeight="20" Foreground="#E6E9F5" TextWrapping="Wrap" Margin="0,18,0,0"/>
            <DockPanel Margin="0,14,0,0">
              <TextBlock x:Name="DlgMsgGlyph" DockPanel.Dock="Left" Text="&#xE7A7;" FontFamily="{StaticResource Icons}" FontSize="14" Foreground="#34D399" Margin="0,2,10,0" VerticalAlignment="Top" FlowDirection="LeftToRight"/>
              <TextBlock x:Name="DlgMsg" Text="" FontSize="12.5" LineHeight="19" Foreground="#A9B1CC" TextWrapping="Wrap"/>
            </DockPanel>
            <Grid Margin="0,22,0,0">
              <Button x:Name="DlgRestore" Style="{StaticResource Pill}" Background="#1E2642" HorizontalAlignment="Left">
                <StackPanel Orientation="Horizontal">
                  <TextBlock Text="&#xE777;" FontFamily="{StaticResource Icons}" FontSize="13" VerticalAlignment="Center" Margin="0,0,7,0" FlowDirection="LeftToRight"/>
                  <TextBlock x:Name="DlgRestoreText" Text="Restore point first" VerticalAlignment="Center"/>
                </StackPanel>
              </Button>
              <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                <Button x:Name="DlgNo" Style="{StaticResource Pill}" Background="#262E4A" MinWidth="90" Margin="0,0,8,0">
                  <TextBlock x:Name="DlgNoText" Text="Cancel"/>
                </Button>
                <Button x:Name="DlgYes" Style="{StaticResource Pill}" Background="#C93B3B" Foreground="White" MinWidth="100">
                  <TextBlock x:Name="DlgYesText" Text="Continue" FontWeight="SemiBold"/>
                </Button>
              </StackPanel>
            </Grid>
          </StackPanel>
        </Border>
        </ScrollViewer>
      </Grid>
    </Grid>
  </Border>
</Window>
'@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($reader)

$ui = @{}
foreach ($n in $xaml.SelectNodes('//*[@*[local-name()="Name"]]')) {
    $nm = $n.Attributes | Where-Object { $_.LocalName -eq 'Name' } | Select-Object -First 1
    if ($nm) { $ui[$nm.Value] = $window.FindName($nm.Value) }
}

# ------------------------------------------------------------------
# UI helpers
# ------------------------------------------------------------------
$BrushConv = New-Object Windows.Media.BrushConverter
$IconFont  = New-Object Windows.Media.FontFamily 'Segoe Fluent Icons, Segoe MDL2 Assets'
$LevelColors = @('#34D399', '#FBBF24', '#F87171')

function Brush([string]$hex) { return $BrushConv.ConvertFromString($hex) }
function Alpha([string]$hex, [string]$aa) { return ('#' + $aa + $hex.TrimStart('#')) }
function Thk($l, $t = $null, $r = $null, $b = $null) {
    if ($null -eq $t) { return New-Object Windows.Thickness($l) }
    return New-Object Windows.Thickness($l, $t, $r, $b)
}

function New-Text {
    param([string]$Text, [double]$Size = 13, [string]$Color = '#E6E9F5', [string]$Weight = 'Normal', [switch]$Wrap, [switch]$Trim)
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = $Text
    $t.FontSize = $Size
    $t.Foreground = Brush $Color
    $t.FontWeight = [Windows.FontWeights]::$Weight
    if ($Wrap) { $t.TextWrapping = 'Wrap' }
    if ($Trim) { $t.TextTrimming = 'CharacterEllipsis' }
    return $t
}

function New-Glyph([int]$code, [double]$size, [string]$color) {
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = [string][char]$code
    $t.FontFamily = $IconFont
    $t.FontSize = $size
    $t.Foreground = Brush $color
    $t.FlowDirection = 'LeftToRight'
    $t.HorizontalAlignment = 'Center'
    $t.VerticalAlignment = 'Center'
    return $t
}

function New-Chip([int]$glyph, [string]$color, [double]$size = 40) {
    $b = New-Object Windows.Controls.Border
    $b.Width = $size; $b.Height = $size
    $b.CornerRadius = New-Object Windows.CornerRadius(11)
    $b.Background = Brush (Alpha $color '26')
    $b.Child = New-Glyph $glyph ($size * 0.45) $color
    return $b
}

function New-Badge([string]$text, [string]$color) {
    $b = New-Object Windows.Controls.Border
    $b.CornerRadius = New-Object Windows.CornerRadius(7)
    $b.Background = Brush (Alpha $color '22')
    $b.Padding = Thk 9 3 9 3
    $b.VerticalAlignment = 'Top'
    $b.Child = New-Text -Text $text -Size 11 -Color $color -Weight SemiBold
    return $b
}

function New-SectionHeader([string]$text) {
    $t = New-Text -Text $text -Size 15 -Color '#DDE2F2' -Weight SemiBold
    $t.Margin = Thk 8 18 8 6
    return $t
}

function New-ToolCard($tool) {
    $cat = $CatMap[$tool.Cat]
    $isSwitch = Test-Switch $tool
    if ($isSwitch) { $btn = New-Object Windows.Controls.Primitives.ToggleButton } else { $btn = New-Object Windows.Controls.Button }
    $btn.Style = $window.FindResource('Card')
    $btn.Height = 142
    $btn.Margin = Thk 8
    $btn.Padding = Thk 18 16 18 14
    $btn.Tag = $tool
    $btn.HorizontalContentAlignment = 'Stretch'
    $btn.ToolTip = (Desc $tool)

    $g = New-Object Windows.Controls.Grid
    foreach ($h in @('Auto','Auto','*')) {
        $rd = New-Object Windows.Controls.RowDefinition
        $rd.Height = (New-Object Windows.GridLengthConverter).ConvertFromString($h)
        $g.RowDefinitions.Add($rd)
    }

    $head = New-Object Windows.Controls.DockPanel
    $head.LastChildFill = $false
    $chip = New-Chip $cat.Glyph $cat.Color 38
    [Windows.Controls.DockPanel]::SetDock($chip, 'Left')
    [void]$head.Children.Add($chip)
    if ($tool.Kind -eq 'open') {
        $badge = New-Badge (T 'OpenBadge') '#9DB0FF'
    } else {
        $lvlKey = @('Safe','Caution','Risky')[$tool.Level]
        $badge = New-Badge (T $lvlKey) $LevelColors[$tool.Level]
    }
    $about = (Desc $tool)
    if ($tool.Kind -ne 'open') { $about = (T $lvlKey) + '. ' + $about }
    [Windows.Automation.AutomationProperties]::SetName($btn, (Get-ShownName $tool))
    [Windows.Automation.AutomationProperties]::SetHelpText($btn, $about)
    if ($isSwitch) {
        $sw = New-Switch $tool.Label
        [Windows.Controls.DockPanel]::SetDock($sw, 'Right')
        [void]$head.Children.Add($sw)
        $badge.VerticalAlignment = 'Center'
        $badge.Margin = Thk 0 0 12 0
    }
    [Windows.Controls.DockPanel]::SetDock($badge, 'Right')
    [void]$head.Children.Add($badge)
    [Windows.Controls.Grid]::SetRow($head, 0)
    [void]$g.Children.Add($head)

    $title = New-Text -Text (Get-ShownName $tool) -Size 14.5 -Color '#F2F4FB' -Weight SemiBold -Trim
    $title.Margin = Thk 0 12 0 4
    [Windows.Controls.Grid]::SetRow($title, 1)
    [void]$g.Children.Add($title)

    $desc = New-Text -Text (Desc $tool) -Size 12.3 -Color '#8790B0' -Wrap -Trim
    $desc.MaxHeight = 36
    [Windows.Controls.Grid]::SetRow($desc, 2)
    [void]$g.Children.Add($desc)

    $btn.Content = $g
    if ($isSwitch) {
        # Not "Click": a screen reader turns a switch without one
        $btn.Add_Checked({ if (-not $script:ShowingState) { Invoke-Tool $this.Tag } })
        $btn.Add_Unchecked({ if (-not $script:ShowingState) { Invoke-Tool $this.Tag } })
    } else { $btn.Add_Click({ Invoke-Tool $this.Tag }) }
    if ($isSwitch) { $script:Switches[[string]$tool.Label].Card = $btn; Set-SwitchLook $tool.Label }
    return $btn
}

$script:Wraps = New-Object System.Collections.Generic.List[object]
$script:ItemW = 308
function Update-ItemWidth {
    $avail = $ui.Body.ActualWidth - 44 - 12
    if ($avail -lt 300) { return }
    $cols = [Math]::Max(1, [Math]::Floor($avail / 300))
    $script:ItemW = [Math]::Floor($avail / $cols)
    foreach ($w in $script:Wraps) { $w.ItemWidth = $script:ItemW }
}
function New-Wrap {
    $w = New-Object Windows.Controls.WrapPanel
    $w.Orientation = 'Horizontal'
    $w.ItemWidth = $script:ItemW
    $script:Wraps.Add($w)
    return $w
}
# A page is built again when new results arrive. The keyboard stays on the same control: found by its name,
# or by its place when the name has changed.
function Get-BodyControls {
    $list = New-Object System.Collections.Generic.List[object]
    $todo = New-Object System.Collections.Generic.Stack[object]
    if ($ui.Body.Content) { $todo.Push($ui.Body.Content) }
    while ($todo.Count -gt 0) {
        $e = $todo.Pop()
        if ($e -is [Windows.Controls.Primitives.ButtonBase]) { $list.Add($e); continue }
        for ($i = [Windows.Media.VisualTreeHelper]::GetChildrenCount($e) - 1; $i -ge 0; $i--) { $todo.Push([Windows.Media.VisualTreeHelper]::GetChild($e, $i)) }
    }
    return $list.ToArray()
}
function Get-BodyFocus {
    $e = [Windows.Input.FocusManager]::GetFocusedElement($window)
    if ($e -isnot [Windows.Controls.Primitives.ButtonBase]) { return $null }
    $at = [array]::IndexOf(@(Get-BodyControls), $e)
    if ($at -lt 0) { return $null }
    return [pscustomobject]@{ Name = [Windows.Automation.AutomationProperties]::GetName($e); At = $at }
}
function Restore-BodyFocus($focus) {
    if (-not $focus) { return }
    $all = @(Get-BodyControls | Where-Object { $_.IsEnabled })
    if ($all.Count -eq 0) { return }
    $hit = $all | Where-Object { $focus.Name -and [Windows.Automation.AutomationProperties]::GetName($_) -eq $focus.Name } | Select-Object -First 1
    if (-not $hit) { $hit = $all[[Math]::Min($focus.At, $all.Count - 1)] }
    [void]$hit.Focus()
}
function Reset-Body { $script:Wraps.Clear(); $script:Switches.Clear() }

# ------------------------------------------------------------------
# Work in the background
#   Jobs are scripts that run in their own runspace, runs are tools in a console
#   window. One timer looks after both, so the window never waits for them.
# ------------------------------------------------------------------
$script:Jobs = New-Object System.Collections.Generic.List[object]
$script:Runs = New-Object System.Collections.Generic.List[object]
$WorkTimer = New-Object Windows.Threading.DispatcherTimer
$WorkTimer.Interval = [TimeSpan]::FromMilliseconds(250)
$WorkTimer.Add_Tick({ Step-Work })

# $then gets what the script returned, $state, and why it failed. $Changing keeps the window open until the change is written.
function Start-Work([string]$code, [object[]]$arguments, [scriptblock]$then, $state = $null, [switch]$Changing) {
    $ps = [PowerShell]::Create()
    [void]$ps.AddScript($code)
    foreach ($a in $arguments) { [void]$ps.AddArgument($a) }
    $script:Jobs.Add([pscustomobject]@{ PS = $ps; Async = $ps.BeginInvoke(); Then = $then; State = $state; Changing = [bool]$Changing; Start = (Get-Date) })
    $WorkTimer.Start()
}
function Step-Work {
    foreach ($j in $script:Jobs.ToArray()) {
        if (-not $j.Async.IsCompleted) { continue }
        [void]$script:Jobs.Remove($j)
        $out = @(); $why = ''
        try { $out = @($j.PS.EndInvoke($j.Async)) } catch { $why = $_.Exception.GetBaseException().Message }
        $j.PS.Dispose()
        # One answer that cannot be shown must not stop the others
        try { & $j.Then $out $j.State $why } catch { Set-Status $_.Exception.Message 'error' }
    }
    foreach ($r in $script:Runs.ToArray()) {
        if (-not $r.Process.HasExited) { continue }
        [void]$script:Runs.Remove($r)
        try { Complete-Run $r } catch { Set-Status $_.Exception.Message 'error' }
    }
    if ($script:Jobs.Count -eq 0 -and $script:Runs.Count -eq 0) { $WorkTimer.Stop() }
}

# ------------------------------------------------------------------
# Running tools
# ------------------------------------------------------------------
$ResultLook = @{
    done      = @{ Key = 'ResDone';      Color = '#34D399' }
    failed    = @{ Key = 'ResFailed';    Color = '#F87171' }
    cancelled = @{ Key = 'ResCancelled'; Color = '#A9B1CC' }
    restart   = @{ Key = 'ResRestart';   Color = '#FBBF24' }
    partly    = @{ Key = 'ResPartly';    Color = '#FBBF24' }
    seen      = @{ Key = 'ResSeen';      Color = '#7C9CFF' }
    closed    = @{ Key = 'ResClosed';    Color = '#A9B1CC' }
    finished  = @{ Key = 'ResFinished';  Color = '#7C9CFF' }
}
function Set-Status([string]$text, [string]$kind = 'ok') {
    $ui.StatusText.Text = $text
    $ui.StatusText.ToolTip = $text
    $color = $kind
    if ($kind -notlike '#*') { $color = @{ ok = '#34D399'; info = '#7C9CFF'; warn = '#FBBF24'; error = '#F87171' }[$kind] }
    $ui.StatusDot.Fill = Brush $color
    # WPF does not tell a screen reader by itself. There is only a peer when one is listening.
    $peer = [Windows.Automation.Peers.UIElementAutomationPeer]::FromElement($ui.StatusText)
    if ($peer) { $peer.RaiseAutomationEvent([Windows.Automation.Peers.AutomationEvents]::LiveRegionChanged) }
}

# Runs a program of Windows by its full path. "Task Manager" and the like are typed in the catalog the way
# people know them; settings pages and folders go to Explorer.
$SystemDir = [Environment]::SystemDirectory
$CmdPath = Join-Path $SystemDir 'cmd.exe'
function Get-WindowsProgram([string]$command) {
    if ($command -match '^(ms-[a-z-]+|shell):') { return [pscustomobject]@{ Link = $command } }
    if ($command -eq '%temp%') { return [pscustomobject]@{ Link = [IO.Path]::GetTempPath() } }
    $name, $rest = $command -split ' ', 2
    foreach ($dir in $SystemDir, [Environment]::GetFolderPath('Windows')) {
        foreach ($file in (Join-Path $dir $name), (Join-Path $dir ($name + '.exe'))) {
            if (-not [IO.File]::Exists($file)) { continue }
            if ($name -like '*.msc') { return [pscustomobject]@{ Link = ''; File = (Join-Path $SystemDir 'mmc.exe'); Arguments = '"' + $file + '"' } }
            if ($name -like '*.cpl') { return [pscustomobject]@{ Link = ''; File = (Join-Path $SystemDir 'control.exe'); Arguments = '"' + $file + '"' } }
            return [pscustomobject]@{ Link = ''; File = $file; Arguments = [string]$rest }
        }
    }
    return $null
}

# The tests replace this function, so that no tool can start
function Start-ToolProcess([string]$file, [string]$arguments, [string]$style = 'Normal') {
    $with = @{ FilePath = $file; WorkingDirectory = $AppRoot; WindowStyle = $style; PassThru = $true }
    if ($arguments) { $with.ArgumentList = $arguments }
    return (Start-Process @with)
}
# $next is started when this tool ended well: "Restore point first" uses it
function Start-Tool($tool, [switch]$Confirmed, $Next = $null) {
    if ($Preview) { Set-Status (T 'PreviewOnly') 'info'; return }
    try {
        if ($tool.Kind -eq 'open') {
            $program = Get-WindowsProgram $tool.Cmd
            if (-not $program) { Set-Status ((T 'NotInWindows') -f (Get-ShownName $tool)) 'warn'; return }
            if ($program.Link) { Open-WrtpLink $program.Link } else { [void](Start-ToolProcess $program.File $program.Arguments) }
            Set-Status ((T 'Opened') -f (Get-ShownName $tool)) 'info'
            return
        }
        if ($tool.Kind -eq 'test') {
            $page = Join-Path $AppRoot 'WinRTP-LaptopTest.ps1'
            if (-not (Test-Path -LiteralPath $page)) { Set-Status (T 'Missing') 'error'; return }
            [void](Start-ToolProcess ($PSHOME + '\powershell.exe') ('-NoProfile -STA -ExecutionPolicy Bypass -File "' + $page + '" -Lang ' + $script:Lang + ' -Page ' + $tool.Cmd) 'Hidden')
            Set-Status ((T 'Opened') -f (Get-ShownName $tool)) 'info'
            return
        }
        if (-not (Test-Path -LiteralPath $BatPath)) { Set-Status (T 'Missing') 'error'; return }
        # The same repair twice at once would get in its own way
        $same = $script:Runs | Where-Object { $_.Tool.Label -eq $tool.Label -and $_.Tool.Arg -eq $tool.Arg } | Select-Object -First 1
        if ($same) {
            if ($Next) { $same.Next += @($Next); Set-Status ((T 'PointWaits') -f (Get-ShownName $Next)) 'info'; return }
            Set-Status ((T 'AlreadyRuns') -f (Get-ShownName $tool)) 'warn'
            return
        }
        $line = '/c ""' + $BatPath + '" --run ' + $tool.Label
        if ($tool.Arg) { $line += ' ' + $tool.Arg }
        # The person has answered here already, so the console does not ask the same question again
        if ($Confirmed) { $env:WINRTP_CONFIRMED = '1' }
        # The tool writes its result to a file before "Press any key", so it is known even when the console is closed there
        $id = [guid]::NewGuid().ToString('N')
        $env:WINRTP_RESULT = $id
        try { $p = Start-ToolProcess $CmdPath ($line + '"') } finally { $env:WINRTP_CONFIRMED = $null; $env:WINRTP_RESULT = $null }
        [void]$p.Handle    # without this Windows forgets the exit code
        $script:Runs.Add([pscustomobject]@{ Tool = $tool; Process = $p; Start = (Get-Date); Result = (Join-Path (Get-WrtpPath 'Temp') ('result_' + $id + '.txt')); Next = @($Next | Where-Object { $_ }) })
        $WorkTimer.Start()
        Set-Status ((T 'Started') -f (Get-ShownName $tool)) 'info'
    } catch {
        Set-Status $_.Exception.Message 'error'
    }
}
function Add-Activity([string]$label, [string]$en, [string]$ar, [string]$result, [int]$seconds) {
    try { Add-WrtpHistory $label $en $ar $result $seconds } catch { Set-Status $_.Exception.Message 'error' }
}
function Get-RunCode($run) {
    $code = $run.Process.ExitCode
    if ([IO.File]::Exists($run.Result)) {
        $n = 0
        if ([int]::TryParse([IO.File]::ReadAllText($run.Result).Trim(), [ref]$n)) { $code = $n }
        try { [IO.File]::Delete($run.Result) } catch { }    # the next cleanup takes it
    }
    return $code
}
function Complete-Run($run) {
    $result = Get-WrtpResult (Get-RunCode $run)
    Add-Activity $run.Tool.Label $run.Tool.En $run.Tool.Ar $result ([int]((Get-Date) - $run.Start).TotalSeconds)
    $look = $ResultLook[$result]
    Set-Status ((T 'ResultLine') -f (Get-ShownName $run.Tool), (T $look.Key)) $look.Color
    foreach ($next in $run.Next) {
        if ($result -ne 'done') { Set-Status ((T 'PointFailed') -f (Get-ShownName $next)) 'error' }
        elseif (Test-Switch $next) { Start-Change 'on' $next }
        else { Start-Tool $next -Confirmed }
    }
    if ($run.Tool.Label -like 'tweak_*' -or $run.Tool.Label -eq 'ultimate_perf' -or $run.Tool.Label -eq 'restore_balanced') { Update-TweakState }
    Update-ActivityPage
}

# ------------------------------------------------------------------
# Question before a Caution or Risky tool
# ------------------------------------------------------------------
$script:PendingTool = $null
$script:PendingAction = $null
$script:FocusBack = $null
$UndoLook = @{
    undo  = @{ Key = 'UndoKept';  Glyph = 0xE7A7; Color = '#34D399'; Point = $true }
    point = @{ Key = 'UndoPoint'; Glyph = 0xE777; Color = '#FBBF24'; Point = $true }
    self  = @{ Key = 'UndoSelf';  Glyph = 0xE7A7; Color = '#34D399'; Point = $false }
    app   = @{ Key = 'UndoApp';   Glyph = 0xE7A7; Color = '#34D399'; Point = $false }
    none  = @{ Key = 'UndoNone';  Glyph = 0xE73E; Color = '#34D399'; Point = $false }
    no    = @{ Key = 'UndoNo';    Glyph = 0xE7BA; Color = '#F87171'; Point = $false }
}
function Show-Confirm($tool) {
    $note = $ToolNotes[$tool.Label]
    $undo = $UndoLook[$note.Undo]
    $script:PendingTool = $tool
    $script:PendingAction = $null
    $text = $note.En; if ($script:Lang -eq 'ar') { $text = $note.Ar }
    # A restore point holds settings and drivers. For the other tools it would be a false comfort.
    Show-Question (T 'ConfirmTitle') (Get-ShownName $tool) $text (T $undo.Key) $undo.Glyph $undo.Color $tool.Level (T 'Yes') $undo.Point
}
function Show-Question([string]$title, [string]$about, [string]$text, [string]$hint, [int]$glyph, [string]$hintColor, [int]$level, [string]$yes, [bool]$point) {
    if ($ui.Overlay.Visibility -ne 'Visible') { $script:FocusBack = [Windows.Input.Keyboard]::FocusedElement }
    $ui.DlgTitle.Text = $title
    $ui.DlgTool.Text = $about
    $ui.DlgDesc.Text = $text
    $ui.DlgMsg.Text = $hint
    $ui.DlgMsgGlyph.Text = [string][char]$glyph
    $ui.DlgMsgGlyph.Foreground = Brush $hintColor
    $color = $LevelColors[$level]
    $ui.DlgChip.Background = Brush (Alpha $color '33')
    $ui.DlgGlyph.Foreground = Brush $color
    $ui.DlgYes.Background = Brush @('#4F6BE8', '#A84E0B', '#C93B3B')[$level]
    $ui.DlgRestoreText.Text = T 'RestoreFirst'
    $ui.DlgNoText.Text = T 'No'
    $ui.DlgYesText.Text = $yes
    if ($point) { $ui.DlgRestore.Visibility = 'Visible' } else { $ui.DlgRestore.Visibility = 'Collapsed' }
    [Windows.Automation.AutomationProperties]::SetName($ui.DlgNo, (T 'No'))
    [Windows.Automation.AutomationProperties]::SetName($ui.DlgYes, $yes)
    [Windows.Automation.AutomationProperties]::SetName($ui.DlgRestore, (T 'RestoreFirst'))
    [Windows.Automation.AutomationProperties]::SetHelpText($ui.DlgNo, ($ui.DlgTool.Text + '. ' + $ui.DlgDesc.Text + ' ' + $ui.DlgMsg.Text))
    $ui.Overlay.Visibility = 'Visible'
    [void]$ui.DlgNo.Focus()
}
function Hide-Confirm {
    $ui.Overlay.Visibility = 'Collapsed'
    if ($script:FocusBack -is [Windows.IInputElement]) { [void]$script:FocusBack.Focus() }
}
function Invoke-Tool($tool) {
    if (Test-Switch $tool) { Switch-Tweak $tool; return }
    if ($tool.Level -ge 1) { Show-Confirm $tool } else { Start-Tool $tool }
}
# The answer to the question
function Resolve-Confirm([switch]$PointFirst) {
    $tool = $script:PendingTool; $action = $script:PendingAction
    $script:PendingTool = $null; $script:PendingAction = $null
    Hide-Confirm
    if ($action) { & $action; return }
    if (-not $tool) { return }
    if ($PointFirst) { Start-Tool $RestoreTool -Next $tool; return }
    if (Test-Switch $tool) { Start-Change 'on' $tool; return }
    Start-Tool $tool -Confirmed
}

# ------------------------------------------------------------------
# Tweaks as switches, and putting changes back
# ------------------------------------------------------------------
# Everything here is done by WinRTP-Core.ps1 in a background runspace
$CoreCall = @'
param($core, $homeFolder, $regRoot, $what, $id)
$ErrorActionPreference = 'Stop'
. $core
Set-WrtpHome $homeFolder; Set-WrtpRegRoot $regRoot
switch ($what) {
    'read' { $s = @{}; foreach ($k in $WrtpTweaks.Keys) { try { $s[$k] = [bool](Test-WrtpTweak $k) } catch { $s[$k] = $null } }; $s }
    'on'   { Set-WrtpTweak $id }
    'off'  { Undo-WrtpTweak $id }
    'undo' { $e = Get-WrtpChange $id; if ($e) { Undo-WrtpChange $e } }
}
'@
$script:TweakOn = @{}      # label -> $true, $false, or $null when it could not be read. Missing while it is being read.
$script:TweakBusy = @{}
$script:ShowingState = $false
$script:Switches = @{}     # label -> the parts of its card on this page

function Start-CoreWork([string]$what, [string]$id, [scriptblock]$then, $state = $null, [switch]$Changing) {
    Start-Work $CoreCall @($CorePath, $script:WrtpHome, $script:WrtpRegRoot, $what, $id) $then $state -Changing:$Changing
}
function Test-Switch($tool) { return ($tool.Cat -eq 'tweaks' -and $WrtpTweaks.Contains([string]$tool.Label)) }
$script:TweakRead = 0
$script:TweakDone = @{}    # changed, and busy until the new state is read
function Update-TweakState {
    $script:TweakRead++
    Start-CoreWork 'read' '' {
        param($out, $number, $why)
        # An answer that was asked for before a later change would show the old state
        if ($number -ne $script:TweakRead) { return }
        foreach ($k in $WrtpTweaks.Keys) { if ($out.Count -gt 0) { $script:TweakOn[$k] = $out[0][$k] } else { $script:TweakOn[$k] = $null } }
        foreach ($k in @($script:TweakDone.Keys)) { $script:TweakBusy.Remove($k) }
        $script:TweakDone.Clear()
        foreach ($k in @($script:Switches.Keys)) { Set-SwitchLook $k }
        if ($why) { Set-Status $why 'error' }
    } $script:TweakRead
}
function New-Switch([string]$label) {
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Orientation = 'Horizontal'
    $text = New-Text -Text '' -Size 12 -Color '#A9B1CC' -Weight SemiBold
    $text.VerticalAlignment = 'Center'
    $text.Margin = Thk 0 0 9 0
    [void]$sp.Children.Add($text)
    $track = New-Object Windows.Controls.Border
    $track.Width = 40; $track.Height = 22
    $track.CornerRadius = New-Object Windows.CornerRadius(11)
    $track.BorderThickness = Thk 1.5
    $knob = New-Object Windows.Shapes.Ellipse
    $knob.Width = 12; $knob.Height = 12
    $knob.Margin = Thk 3 0 3 0
    $track.Child = $knob
    [void]$sp.Children.Add($track)
    $script:Switches[$label] = @{ Text = $text; Track = $track; Knob = $knob; Card = $null }
    return $sp
}
function Set-SwitchLook([string]$label) {
    $s = $script:Switches[$label]
    if (-not $s -or -not $s.Card) { return }
    $on = $script:TweakOn[$label]
    if ($on) {
        $s.Track.Background = Brush '#4F6BE8'; $s.Track.BorderBrush = Brush '#7C9CFF'
        $s.Knob.Fill = Brush '#FFFFFF'; $s.Knob.HorizontalAlignment = 'Right'
        $s.Text.Text = T 'SwitchOn'; $s.Text.Foreground = Brush '#C7D0FF'
    } else {
        $s.Track.Background = Brush '#1C2338'; $s.Track.BorderBrush = Brush '#8790B0'
        $s.Knob.Fill = Brush '#A9B1CC'; $s.Knob.HorizontalAlignment = 'Left'
        $s.Text.Text = T 'SwitchOff'; $s.Text.Foreground = Brush '#A9B1CC'
    }
    if ($script:TweakBusy[$label] -or -not $script:TweakOn.ContainsKey($label)) { $s.Text.Text = '...' }
    elseif ($null -eq $on) { $s.Text.Text = T 'SwitchUnknown' }
    $script:ShowingState = $true
    try { $s.Card.IsChecked = [bool]$on } finally { $script:ShowingState = $false }
}
function Switch-Tweak($tool) {
    $label = [string]$tool.Label
    Set-SwitchLook $label    # a click moves the check mark of the control by itself: show the real state until it changed
    if ($script:TweakBusy[$label]) { return }
    if ($Preview) { Set-Status (T 'PreviewOnly') 'info'; return }
    # On or off is not known, so neither is what a click would do
    if ($null -eq $script:TweakOn[$label]) {
        if ($script:TweakOn.ContainsKey($label)) { Set-Status ((T 'TweakUnknown') -f (Get-ShownName $tool)) 'warn'; $script:TweakOn.Remove($label); Set-SwitchLook $label; Update-TweakState }
        return
    }
    if ($script:TweakOn[$label]) { Start-Change 'off' $tool }
    elseif ($tool.Level -ge 1) { Show-Confirm $tool }
    else { Start-Change 'on' $tool }
}
function Get-AfterText([string]$after) {
    switch ($after) {
        'restart'  { return (T 'AfterRestart') }
        'signout'  { return (T 'AfterSignout') }
        'explorer' { return (T 'AfterExplorer') }
    }
    return ''
}
function Start-Change([string]$way, $tool) {
    $label = [string]$tool.Label
    $script:TweakBusy[$label] = $true
    Set-SwitchLook $label
    Start-CoreWork $way $label {
        param($out, $s, $why)
        $label = [string]$s.Tool.Label
        $script:TweakDone[$label] = $true
        $r = $out | Select-Object -Last 1
        if ($r -and $r.State -eq 'already') {
            $key = 'AlreadyOff'; if ($s.Way -eq 'on') { $key = 'AlreadyOn' }
            $text = (T $key) -f (Get-ShownName $s.Tool)
            if (@($r.Messages).Count -gt 0) { $text = @($r.Messages) -join ' ' }
            Set-Status $text 'info'
            Update-TweakState
            return
        }
        $key = 'TurnedOff'; if ($s.Way -eq 'on') { $key = 'TurnedOn' }
        $result = 'done'; $kind = 'ok'
        if (-not $r -or $r.State -eq 'failed') { $result = 'failed'; $kind = 'error' } elseif ($r.State -eq 'partly') { $result = 'partly'; $kind = 'warn' }
        if ($result -eq 'failed') {
            if ($r) { $why = @($r.Messages) -join ' ' }
            Set-Status ((T 'TweakFailed') -f (Get-ShownName $s.Tool), $why) $kind
        } else { Set-Status (((T $key) -f (Get-ShownName $s.Tool)) + '.  ' + (Get-AfterText $r.After)).Trim() $kind }
        Add-Activity $label ($Str.en[$key] -f $s.Tool.En) ($Str.ar[$key] -f $s.Tool.Ar) $result 0
        Update-TweakState
        Update-ActivityPage
    } @{ Way = $way; Tool = $tool } -Changing
}
function Update-ActivityPage {
    if ($script:CurrentPage -eq 'activity' -and $ui.SearchBox.Text.Length -eq 0) { Show-Activity -KeepScroll }
}

# Puts one entry of the undo list back
$script:UndoBusy = @{}
function Get-ToolByLabel([string]$label) { return ($Tools | Where-Object { $_.Label -eq $label } | Select-Object -First 1) }
function Get-ChangeName($entry, [string]$lang = $script:Lang) {
    # The take-ownership entry comes from a menu of two tools
    $label = [string]$entry.Tool
    if ($label -eq 'take_ownership') { $label = 'context_menu_mgr' }
    $tool = Get-ToolByLabel $label
    if (-not $tool) { return [string]$entry.Title }
    if ($lang -eq 'ar') { return $tool.Ar }
    return $tool.En
}
function Start-Undo($entry) {
    if ($Preview) { Set-Status (T 'PreviewOnly') 'info'; return }
    if ($script:UndoBusy.Count -gt 0) { return }    # one at a time: two changes may touch the same setting
    $script:UndoBusy[[string]$entry.Id] = $true
    Set-Status ((T 'PutBackName') -f (Get-ChangeName $entry)) 'info'
    Update-ActivityPage
    Start-CoreWork 'undo' ([string]$entry.Id) {
        param($out, $entry, $why)
        $script:UndoBusy.Clear()
        $r = $out | Select-Object -Last 1
        $name = Get-ChangeName $entry
        $result = 'done'
        if (-not $r) { $result = 'failed'; Set-Status ((T 'TweakFailed') -f $name, $why) 'error' }
        elseif ($r.Blocked) {
            $newer = $r.Blocked
            Set-Status ((T 'PutBackNewer') -f (Get-ChangeName $newer)) 'warn'
            Update-ActivityPage
            return
        }
        elseif ($r.Failed -gt 0 -and $r.Restored -eq 0) { $result = 'failed'; Set-Status ((T 'TweakFailed') -f $name, (@($r.Messages) -join ' ')) 'error' }
        elseif ($r.Failed -gt 0 -or $r.Kept -gt 0) {
            $result = 'partly'
            Set-Status ((T 'PutBackPartly') -f $name, $r.Restored, $r.Kept, $r.Failed) 'warn'
            $ui.StatusText.ToolTip = @($r.Messages) -join "`n"
        }
        else {
            $after = ''
            if ($WrtpTweaks.Contains([string]$entry.Tool)) { $after = Get-AfterText $WrtpTweaks[[string]$entry.Tool].After }
            Set-Status (((T 'PutBackName') -f $name) + '  -  ' + (T 'ResDone') + '.  ' + $after).Trim() 'ok'
        }
        Add-Activity ([string]$entry.Tool) ($Str.en.PutBackName -f (Get-ChangeName $entry 'en')) ($Str.ar.PutBackName -f (Get-ChangeName $entry 'ar')) $result 0
        Update-TweakState
        Update-ActivityPage
    } $entry -Changing
}

# RAMMap used to run every hour from a folder that every program could write to. Move it once, if it is still there.
function Start-OldTaskRepair {
    if ($Preview) { return }
    $code = 'param($file) $ErrorActionPreference = "Stop"; . $file; Repair-WrtpOldRamTask'
    Start-Work $code @((Join-Path $AppRoot 'WinRTP-System.ps1')) { param($out, $state, $why) if ($why) { Set-Status $why 'warn' } }
}

# ------------------------------------------------------------------
# System info (read in the background, and again when Home is shown a minute later)
# ------------------------------------------------------------------
$script:SysTime = [datetime]::MinValue
$script:SysBusy = $false
$script:Sys = $null
function Format-Size([double]$bytes) {
    if ($bytes -ge 1TB) { return ('{0:N1} TB' -f ($bytes / 1TB)) }
    if ($bytes -ge 1GB) { return ('{0:N1} GB' -f ($bytes / 1GB)) }
    return ('{0:N0} MB' -f ($bytes / 1MB))
}
$SysInfoText = @'
$ErrorActionPreference = 'Stop'
$info = @{}
# Each part by itself: one that Windows cannot answer must not hide the others
function Read-Part([scriptblock]$read) { try { . $read } catch { } }
Read-Part {
    $os = Get-CimInstance Win32_OperatingSystem
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $info.OS = ($os.Caption -replace '^Microsoft\s+', '')
    $info.OSSub = (('{0}  ·  Build {1}' -f [string]$cv.DisplayVersion, $os.BuildNumber).Trim(' ', '·'))
    $info.Boot = $os.LastBootUpTime
    $total = [double]$os.TotalVisibleMemorySize * 1KB
    if ($total -gt 0) { $info.RAMTotal = $total; $info.RAMUsed = $total - [double]$os.FreePhysicalMemory * 1KB }
}
Read-Part {
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $info.CPU = (($cpu.Name -replace '\(R\)|\(TM\)|CPU|\s+@.*$', '') -replace '\s+', ' ').Trim()
    $info.Cores = $cpu.NumberOfCores; $info.Threads = $cpu.NumberOfLogicalProcessors
}
Read-Part { $info.GPU = (Get-CimInstance Win32_VideoController | Where-Object { $_.Name -notmatch 'Basic Display|Remote' } | Select-Object -First 1).Name }
Read-Part {
    $disk = Get-CimInstance Win32_LogicalDisk -Filter ("DeviceID='" + [Environment]::SystemDirectory.Substring(0, 2) + "'")
    if ($disk.Size -gt 0) { $info.DiskTotal = [double]$disk.Size; $info.DiskFree = [double]$disk.FreeSpace }
}
$info.Host = [Environment]::MachineName
$info
'@
function Start-SysScan {
    if ($script:SysBusy) { return }
    $script:SysBusy = $true
    Start-Work $SysInfoText @() {
        param($out)
        $script:SysBusy = $false
        $script:SysTime = Get-Date
        $script:Sys = @{}
        if ($out.Count -gt 0) { $script:Sys = $out[0] }
        if ($script:CurrentPage -eq 'home' -and $ui.SearchBox.Text.Length -eq 0) { Show-Home -KeepScroll }
    }
}

function New-StatTile([int]$glyph, [string]$color, [string]$label, [string]$value, [string]$sub, $percent = $null) {
    $b = New-Object Windows.Controls.Border
    $b.CornerRadius = New-Object Windows.CornerRadius(14)
    $b.Background = Brush '#141A2C'
    $b.BorderBrush = Brush '#20273F'
    $b.BorderThickness = Thk 1
    $b.Padding = Thk 18 16 18 16
    $b.Margin = Thk 8

    $dock = New-Object Windows.Controls.DockPanel
    $chip = New-Chip $glyph $color 40
    $chip.VerticalAlignment = 'Top'
    $chip.Margin = Thk 0 0 14 0
    [Windows.Controls.DockPanel]::SetDock($chip, 'Left')
    [void]$dock.Children.Add($chip)

    $sp = New-Object Windows.Controls.StackPanel
    [void]$sp.Children.Add((New-Text -Text $label -Size 11.5 -Color '#8790B0'))
    $v = New-Text -Text $value -Size 14.5 -Color '#F2F4FB' -Weight SemiBold -Trim
    $v.Margin = Thk 0 3 0 3
    $v.ToolTip = $value
    [void]$sp.Children.Add($v)
    [void]$sp.Children.Add((New-Text -Text $sub -Size 11.5 -Color '#8790B0' -Trim))

    if ($null -ne $percent) {
        $p = [Math]::Max(0, [Math]::Min(100, [double]$percent))
        $barColor = '#34D399'
        if ($p -ge 70) { $barColor = '#FBBF24' }
        if ($p -ge 90) { $barColor = '#F87171' }
        $track = New-Object Windows.Controls.Grid
        $track.Height = 6
        $track.Margin = Thk 0 10 0 0
        $c1 = New-Object Windows.Controls.ColumnDefinition
        $c1.Width = New-Object Windows.GridLength($p, 'Star')
        $c2 = New-Object Windows.Controls.ColumnDefinition
        $c2.Width = New-Object Windows.GridLength((100 - $p), 'Star')
        $track.ColumnDefinitions.Add($c1); $track.ColumnDefinitions.Add($c2)
        $bg = New-Object Windows.Controls.Border
        $bg.CornerRadius = New-Object Windows.CornerRadius(3)
        $bg.Background = Brush '#232A44'
        [Windows.Controls.Grid]::SetColumnSpan($bg, 2)
        [void]$track.Children.Add($bg)
        $fill = New-Object Windows.Controls.Border
        $fill.CornerRadius = New-Object Windows.CornerRadius(3)
        $fill.Background = Brush $barColor
        [void]$track.Children.Add($fill)
        [void]$sp.Children.Add($track)
    }
    [void]$dock.Children.Add($sp)
    $b.Child = $dock
    return $b
}

# ------------------------------------------------------------------
# Detailed device specifications (scanned in the background)
#   The collector runs in its own runspace so the window never freezes.
#   It returns sections -> groups -> items (key, value).
#   Keys starting with '=' are shown as-is; values/titles starting with
#   '@' are tokens translated below ('@token|arg1|arg2').
# ------------------------------------------------------------------
$SpecScriptText = @'
$ErrorActionPreference = 'SilentlyContinue'
$secs = New-Object System.Collections.Generic.List[object]

function Sz([double]$b) {
    if ($b -ge 1TB) { return ('{0:N2} TB' -f ($b / 1TB)) }
    if ($b -ge 1GB) { return ('{0:N1} GB' -f ($b / 1GB)) }
    if ($b -ge 1MB) { return ('{0:N0} MB' -f ($b / 1MB)) }
    return ('{0:N0} KB' -f ($b / 1KB))
}
function Cl($s) { if ($null -eq $s) { return '' }; return ((([string]$s) -replace '\s+', ' ').Trim()) }
function Dt($d) { if ($d -is [datetime]) { return $d.ToString('yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture) }; return '' }
function New-Sec([string]$id) {
    $s = [pscustomobject]@{ Id = $id; Groups = (New-Object System.Collections.Generic.List[object]) }
    $secs.Add($s); return $s
}
function New-Grp($sec, [string]$title) {
    $g = [pscustomobject]@{ Title = $title; Items = (New-Object System.Collections.Generic.List[object]) }
    $sec.Groups.Add($g); return $g
}
function Add-It($g, [string]$k, $v) { $v = Cl $v; if ($v) { $g.Items.Add(@($k, $v)) } }
function ED($b) { if ($b) { return '@enabled' }; return '@disabled' }

$pnpAll = @(Get-CimInstance Win32_PnPEntity -Filter "PNPClass='AudioEndpoint' OR PNPClass='Bluetooth' OR PNPClass='Camera' OR PNPClass='Image' OR PNPClass='Keyboard' OR PNPClass='Mouse' OR PNPClass='Biometric'" | Where-Object { $_.Status -eq 'OK' })
$cs   = Get-CimInstance Win32_ComputerSystem
$os   = Get-CimInstance Win32_OperatingSystem
$cpus = @(Get-CimInstance Win32_Processor)
$bios = Get-CimInstance Win32_BIOS
$bb   = Get-CimInstance Win32_BaseBoard
$sbKey = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -ErrorAction SilentlyContinue

# ---------------- System
$s = New-Sec 'system'; $g = New-Grp $s ''
Add-It $g 'Manufacturer' $cs.Manufacturer
Add-It $g 'Model' $cs.Model
Add-It $g 'Family' $cs.SystemFamily
if ([int]$cs.PCSystemType -eq 2) { Add-It $g 'DeviceType' '@laptop' } else { Add-It $g 'DeviceType' '@desktop' }
Add-It $g 'Motherboard' ("$($bb.Manufacturer) $($bb.Product)")
Add-It $g 'BIOS' ("$($bios.Manufacturer) $($bios.SMBIOSBIOSVersion)")
Add-It $g 'BIOSDate' (Dt $bios.ReleaseDate)
if ($sbKey) { Add-It $g 'BootMode' 'UEFI' } else { Add-It $g 'BootMode' 'Legacy BIOS' }
if ($cpus.Count) { Add-It $g 'Virtualization' (ED ($cpus[0].VirtualizationFirmwareEnabled -or $cs.HypervisorPresent)) }

# ---------------- Processor
$s = New-Sec 'cpu'
foreach ($c in $cpus) {
    $g = New-Grp $s (Cl $c.Name)
    Add-It $g 'Manufacturer' $c.Manufacturer
    Add-It $g 'Cores' $c.NumberOfCores
    Add-It $g 'Threads' $c.NumberOfLogicalProcessors
    if ($c.MaxClockSpeed) { Add-It $g 'BaseClock' ('{0:N2} GHz' -f ($c.MaxClockSpeed / 1000)) }
    if ($c.CurrentClockSpeed) { Add-It $g 'CurrentClock' ('{0:N2} GHz' -f ($c.CurrentClockSpeed / 1000)) }
    if ($c.L2CacheSize) { Add-It $g 'L2' (Sz ($c.L2CacheSize * 1KB)) }
    if ($c.L3CacheSize) { Add-It $g 'L3' (Sz ($c.L3CacheSize * 1KB)) }
    Add-It $g 'Socket' $c.SocketDesignation
    if ($c.AddressWidth) { Add-It $g 'Arch' ("$($c.AddressWidth)-bit") }
    if ($null -ne $c.LoadPercentage) { Add-It $g 'Load' ("$($c.LoadPercentage)%") }
}

# ---------------- Memory
$s = New-Sec 'memory'; $g = New-Grp $s ''
$tot = [double]$cs.TotalPhysicalMemory
$free = [double]$os.FreePhysicalMemory * 1KB
Add-It $g 'Total' (Sz $tot)
if ($tot -gt 0) { Add-It $g 'InUse' ('{0}  ({1:N0}%)' -f (Sz ($tot - $free)), (100 * ($tot - $free) / $tot)) }
Add-It $g 'Available' (Sz $free)
$mods = @(Get-CimInstance Win32_PhysicalMemory)
$slots = 0
foreach ($a in @(Get-CimInstance Win32_PhysicalMemoryArray)) { $slots += [int]$a.MemoryDevices }
if ($slots -gt 0) { Add-It $g 'Slots' ('@slots|' + $mods.Count + '|' + $slots) }
$memTypes = @{ 20 = 'DDR'; 21 = 'DDR2'; 24 = 'DDR3'; 26 = 'DDR4'; 27 = 'LPDDR'; 28 = 'LPDDR2'; 29 = 'LPDDR3'; 30 = 'LPDDR4'; 34 = 'DDR5'; 35 = 'LPDDR5' }
if ($mods.Count) {
    Add-It $g 'Type' $memTypes[[int]$mods[0].SMBIOSMemoryType]
    $sp = $mods[0].ConfiguredClockSpeed; if (-not $sp) { $sp = $mods[0].Speed }
    if ($sp) { Add-It $g 'Speed' ("$sp MT/s") }
}
$formFactors = @{ 8 = 'DIMM'; 12 = 'SO-DIMM' }
foreach ($m in $mods) {
    $title = Cl $m.DeviceLocator
    if (-not $title) { $title = Cl $m.BankLabel }
    $g2 = New-Grp $s $title
    Add-It $g2 'Capacity' (Sz ([double]$m.Capacity))
    Add-It $g2 'Manufacturer' $m.Manufacturer
    Add-It $g2 'PartNumber' $m.PartNumber
    $sp = $m.ConfiguredClockSpeed; if (-not $sp) { $sp = $m.Speed }
    if ($sp) { Add-It $g2 'Speed' ("$sp MT/s") }
    Add-It $g2 'FormFactor' $formFactors[[int]$m.FormFactor]
}

# ---------------- Storage
$s = New-Sec 'storage'
$mediaTypes = @{ 3 = 'HDD'; 4 = 'SSD'; 5 = 'SCM' }
$busTypes = @{ 1 = 'SCSI'; 2 = 'ATAPI'; 3 = 'ATA'; 6 = 'Fibre Channel'; 7 = 'USB'; 8 = 'RAID'; 9 = 'iSCSI'; 10 = 'SAS'; 11 = 'SATA'; 12 = 'SD'; 13 = 'MMC'; 16 = 'Storage Spaces'; 17 = 'NVMe' }
$healthTypes = @{ 0 = '@healthy'; 1 = '@warning'; 2 = '@unhealthy' }
$relMap = @{}
foreach ($r in @(Get-CimInstance -Namespace root\Microsoft\Windows\Storage -ClassName MSFT_StorageReliabilityCounter)) { $relMap[[string]$r.DeviceId] = $r }
foreach ($d in (@(Get-CimInstance -Namespace root\Microsoft\Windows\Storage -ClassName MSFT_PhysicalDisk) | Sort-Object { [int]$_.DeviceId })) {
    $g = New-Grp $s (Cl $d.FriendlyName)
    $mt = $mediaTypes[[int]$d.MediaType]
    if (-not $mt -and [int]$d.BusType -eq 17) { $mt = 'SSD' }
    Add-It $g 'Media' $mt
    Add-It $g 'Bus' $busTypes[[int]$d.BusType]
    Add-It $g 'Size' (Sz ([double]$d.Size))
    Add-It $g 'Health' $healthTypes[[int]$d.HealthStatus]
    $r = $relMap[[string]$d.DeviceId]
    if ($r) {
        if ($r.Temperature) { Add-It $g 'Temperature' ("$($r.Temperature) °C") }
        if ($null -ne $r.Wear) { Add-It $g 'Wear' ("$($r.Wear)%") }
        if ($r.PowerOnHours) { Add-It $g 'PowerOnHours' ('{0:N0}' -f $r.PowerOnHours) }
    }
    Add-It $g 'Firmware' $d.FirmwareVersion
}
$vols = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3 OR DriveType=2' | Where-Object { $_.Size })
if ($vols.Count) {
    $g = New-Grp $s '@volumes'
    foreach ($v in $vols) {
        $lbl = [string]$v.DeviceID
        if ($v.VolumeName) { $lbl += ' ' + $v.VolumeName }
        if ($v.FileSystem) { $lbl += ' (' + $v.FileSystem + ')' }
        $g.Items.Add(@(('=' + $lbl), ('@free|' + (Sz ([double]$v.FreeSpace)) + '|' + (Sz ([double]$v.Size)))))
    }
}

# ---------------- Graphics
$s = New-Sec 'gpu'
$gpuRegs = @(Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}' -ErrorAction SilentlyContinue |
    Where-Object { $_.PSChildName -match '^\d{4}$' } | ForEach-Object { Get-ItemProperty $_.PSPath })
foreach ($v in @(Get-CimInstance Win32_VideoController)) {
    $g = New-Grp $s (Cl $v.Name)
    Add-It $g 'Manufacturer' $v.AdapterCompatibility
    $mem = 0
    $r = $gpuRegs | Where-Object { $_.DriverDesc -eq $v.Name } | Select-Object -First 1
    if ($r) {
        $q = $r.'HardwareInformation.qwMemorySize'
        if ($q) { $mem = [double]$q }
        elseif ($r.'HardwareInformation.MemorySize') {
            $m2 = $r.'HardwareInformation.MemorySize'
            if ($m2 -is [byte[]]) { $mem = [double][BitConverter]::ToUInt32($m2, 0) } else { $mem = [double]$m2 }
        }
    }
    if ($mem -le 0 -and $v.AdapterRAM) { $mem = [double]$v.AdapterRAM }
    if ($mem -gt 0) { Add-It $g 'VRAM' (Sz $mem) }
    Add-It $g 'VideoProcessor' $v.VideoProcessor
    Add-It $g 'Driver' $v.DriverVersion
    Add-It $g 'DriverDate' (Dt $v.DriverDate)
    if ($v.CurrentHorizontalResolution) {
        Add-It $g 'Resolution' ('{0} x {1}  @ {2} Hz' -f $v.CurrentHorizontalResolution, $v.CurrentVerticalResolution, $v.CurrentRefreshRate)
    }
}

# ---------------- Displays
$monIds = @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorID)
if ($monIds.Count) {
    $s = New-Sec 'display'
    $monParams = @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorBasicDisplayParams)
    $monConn = @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorConnectionParams)
    $ports = @{ 0 = 'VGA'; 4 = 'DVI'; 5 = 'HDMI'; 10 = 'DisplayPort'; 11 = 'DisplayPort'; 16 = 'Miracast' }
    $i = 0
    foreach ($m in $monIds) {
        $i++
        $name = Cl ((-join (@($m.UserFriendlyName) | Where-Object { $_ } | ForEach-Object { [char]$_ })) -replace '[^ -~]', '')
        if (-not $name) { $name = '@display|' + $i }
        $g = New-Grp $s $name
        Add-It $g 'Manufacturer' ((-join (@($m.ManufacturerName) | Where-Object { $_ } | ForEach-Object { [char]$_ })) -replace '[^ -~]', '')
        $p = $monParams | Where-Object { $_.InstanceName -eq $m.InstanceName } | Select-Object -First 1
        if ($p -and $p.MaxHorizontalImageSize) {
            $diag = [Math]::Sqrt([Math]::Pow($p.MaxHorizontalImageSize, 2) + [Math]::Pow($p.MaxVerticalImageSize, 2)) / 2.54
            Add-It $g 'Diagonal' ('{0:N1} inch' -f $diag)
        }
        $cn = $monConn | Where-Object { $_.InstanceName -eq $m.InstanceName } | Select-Object -First 1
        if ($cn) {
            $tech = [int64]$cn.VideoOutputTechnology
            if ($tech -eq 2147483648 -or $tech -eq -2147483648) { Add-It $g 'Port' '@internal' } else { Add-It $g 'Port' $ports[[int]$tech] }
        }
        if ($m.YearOfManufacture) { Add-It $g 'Year' $m.YearOfManufacture }
    }
}

# ---------------- Audio
$s = New-Sec 'audio'
foreach ($a in @(Get-CimInstance Win32_SoundDevice)) {
    $g = New-Grp $s (Cl $a.Name)
    Add-It $g 'Manufacturer' $a.Manufacturer
    if ($a.Status -eq 'OK') { Add-It $g 'Status' '@ok' } else { Add-It $g 'Status' $a.Status }
}
$eps = @($pnpAll | Where-Object { $_.PNPClass -eq 'AudioEndpoint' } | Sort-Object Name -Unique)
if ($eps.Count) {
    $g = New-Grp $s '@endpoints'
    foreach ($e in $eps) { $g.Items.Add(@(('=' + (Cl $e.Name)), '@ok')) }
}

# ---------------- Network
$s = New-Sec 'network'
$wlan = @{}
try {
    foreach ($line in @(netsh wlan show interfaces)) {
        if ($line -match '^\s*([^:]+?)\s*:\s*(.+)$') { $wlan[$matches[1].Trim()] = $matches[2].Trim() }
    }
} catch { }
$ips = @(Get-CimInstance -Namespace root\StandardCimv2 -ClassName MSFT_NetIPAddress -Filter 'AddressFamily=2')
$adapters = @(Get-CimInstance -Namespace root\StandardCimv2 -ClassName MSFT_NetAdapter | Where-Object { $_.HardwareInterface } |
    Sort-Object @{ Expression = { [int]$_.MediaConnectState -ne 1 } }, Name)
$seenNics = @{}
foreach ($a in $adapters) {
    $nicKey = [string]$a.InterfaceDescription
    if ($seenNics.ContainsKey($nicKey)) { continue }
    $seenNics[$nicKey] = $true
    $g = New-Grp $s (Cl $a.InterfaceDescription)
    $kind = ''
    switch ([int]$a.NdisPhysicalMedium) { 9 { $kind = 'Wi-Fi' } 14 { $kind = 'Ethernet' } 10 { $kind = 'Bluetooth' } 8 { $kind = '@mobile' } 0 { $kind = 'Ethernet' } }
    Add-It $g 'AdapterType' $kind
    Add-It $g 'ConnName' $a.Name
    $up = ([int]$a.MediaConnectState -eq 1)
    if ($up) { Add-It $g 'Connection' '@connected' } else { Add-It $g 'Connection' '@disconnected' }
    if ($up -and $a.Speed) {
        $spd = [double]$a.Speed
        if ($spd -ge 1e9) { Add-It $g 'LinkSpeed' ('{0:N1} Gbps' -f ($spd / 1e9)) } else { Add-It $g 'LinkSpeed' ('{0:N0} Mbps' -f ($spd / 1e6)) }
    }
    $mac = [string]$a.PermanentAddress
    if ($mac.Length -eq 12) { $mac = (($mac -split '(..)') | Where-Object { $_ }) -join ':' }
    Add-It $g 'MAC' $mac
    $ip = $ips | Where-Object { $_.InterfaceIndex -eq $a.InterfaceIndex -and $_.IPAddress -notlike '169.254*' } | Select-Object -First 1
    if ($ip) { Add-It $g 'IPv4' $ip.IPAddress }
    if ($kind -eq 'Wi-Fi' -and $up) {
        Add-It $g 'SSID' $wlan['SSID']
        Add-It $g 'Radio' $wlan['Radio type']
        Add-It $g 'Band' $wlan['Band']
        Add-It $g 'Signal' $wlan['Signal']
    }
}

# ---------------- Battery
$bats = @(Get-CimInstance Win32_Battery)
if ($bats.Count) {
    $s = New-Sec 'battery'
    $bStatic = @(Get-CimInstance -Namespace root\wmi -ClassName BatteryStaticData)
    $bFull = @(Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity)
    $bCycle = @(Get-CimInstance -Namespace root\wmi -ClassName BatteryCycleCount)
    $i = 0
    foreach ($b in $bats) {
        $g = New-Grp $s (Cl $b.Name)
        Add-It $g 'Charge' ("$($b.EstimatedChargeRemaining)%")
        switch ([int]$b.BatteryStatus) {
            1 { Add-It $g 'Power' '@onbattery' }
            2 { Add-It $g 'Power' '@ac' }
            { $_ -ge 6 -and $_ -le 9 } { Add-It $g 'Power' '@charging' }
        }
        if ($bStatic.Count -gt $i -and $bFull.Count -gt $i -and $bStatic[$i].DesignedCapacity) {
            $dc = [double]$bStatic[$i].DesignedCapacity
            $fc = [double]$bFull[$i].FullChargedCapacity
            Add-It $g 'DesignCap' ('{0:N0} mWh' -f $dc)
            Add-It $g 'FullCap' ('{0:N0} mWh' -f $fc)
            Add-It $g 'BatteryHealth' ('{0:N0}%' -f [Math]::Min(100, (100 * $fc / $dc)))
        }
        if ($bCycle.Count -gt $i -and $bCycle[$i].CycleCount) { Add-It $g 'Cycles' $bCycle[$i].CycleCount }
        $i++
    }
}

# ---------------- Windows & software
$s = New-Sec 'os'; $g = New-Grp $s ''
$cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
Add-It $g 'Edition' ($os.Caption -replace '^Microsoft\s+', '')
Add-It $g 'Version' $cv.DisplayVersion
$build = [string]$os.BuildNumber
if ($null -ne $cv.UBR) { $build += '.' + $cv.UBR }
Add-It $g 'Build' $build
Add-It $g 'Arch' $os.OSArchitecture
Add-It $g 'InstallDate' (Dt $os.InstallDate)
if ($os.LastBootUpTime) { Add-It $g 'LastBoot' ($os.LastBootUpTime.ToString('yyyy-MM-dd HH:mm', [Globalization.CultureInfo]::InvariantCulture)) }
$lic = Get-CimInstance SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" | Select-Object -First 1
if ($lic) { if ([int]$lic.LicenseStatus -eq 1) { Add-It $g 'Activation' '@activated' } else { Add-It $g 'Activation' '@notactivated' } }
Add-It $g 'ComputerName' $env:COMPUTERNAME
Add-It $g 'UserName' $env:USERNAME
Add-It $g 'Language' ([Globalization.CultureInfo]::InstalledUICulture.DisplayName)
Add-It $g 'TimeZone' ([TimeZoneInfo]::Local.DisplayName)
Add-It $g 'PowerShell' ($PSVersionTable.PSVersion.ToString())
$ndp = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full' -ErrorAction SilentlyContinue).Release
$net = ''
if ($ndp -ge 533320) { $net = '4.8.1' } elseif ($ndp -ge 528040) { $net = '4.8' } elseif ($ndp -ge 461808) { $net = '4.7.2' } elseif ($ndp) { $net = '4.x' }
Add-It $g 'DotNet' $net

# ---------------- Security
$s = New-Sec 'security'; $g = New-Grp $s ''
$av = @(Get-CimInstance -Namespace root\SecurityCenter2 -ClassName AntiVirusProduct | ForEach-Object { $_.displayName } | Select-Object -Unique)
if ($av.Count) { Add-It $g 'Antivirus' ($av -join ', ') }
$mp = Get-MpComputerStatus
if ($mp) { Add-It $g 'RealTime' (ED $mp.RealTimeProtectionEnabled) }
$fw = @(Get-CimInstance -Namespace root\StandardCimv2 -ClassName MSFT_NetFirewallProfile)
if ($fw.Count) { Add-It $g 'Firewall' ('@fw|' + @($fw | Where-Object { [int]$_.Enabled -eq 1 }).Count + '|' + $fw.Count) }
if ($sbKey) { Add-It $g 'SecureBoot' (ED ([int]$sbKey.UEFISecureBootEnabled -eq 1)) } else { Add-It $g 'SecureBoot' '@notsupported' }
$tpm = Get-CimInstance -Namespace root\cimv2\security\microsofttpm -ClassName Win32_Tpm
if ($tpm) {
    $tv = ([string]$tpm.SpecVersion -split ',')[0].Trim()
    if ($tpm.IsEnabled_InitialValue) { Add-It $g 'TPM' ('@tpmon|' + $tv) } else { Add-It $g 'TPM' ('@tpmoff|' + $tv) }
}
$bl = Get-CimInstance -Namespace root\cimv2\security\microsoftvolumeencryption -ClassName Win32_EncryptableVolume -Filter ("DriveLetter='" + $env:SystemDrive + "'")
if ($bl) { if ([int]$bl.ProtectionStatus -eq 1) { Add-It $g 'BitLocker' '@on' } else { Add-It $g 'BitLocker' '@off' } }

# ---------------- Other devices
$s = New-Sec 'devices'
$pnp = $pnpAll
$devGroups = @(
    @('@bt',    { $_.PNPClass -eq 'Bluetooth' -and ($_.DeviceID -like 'USB\*' -or $_.DeviceID -like 'PCI\*') }),
    @('@cam',   { $_.PNPClass -eq 'Camera' -or $_.PNPClass -eq 'Image' }),
    @('@bio',   { $_.PNPClass -eq 'Biometric' }),
    @('@kbd',   { $_.PNPClass -eq 'Keyboard' }),
    @('@mouse', { $_.PNPClass -eq 'Mouse' })
)
foreach ($dg in $devGroups) {
    $names = @($pnp | Where-Object $dg[1] | ForEach-Object { Cl $_.Name } | Sort-Object -Unique)
    if ($names.Count) {
        $g = New-Grp $s $dg[0]
        foreach ($n in $names) { $g.Items.Add(@(('=' + $n), '@ok')) }
    }
}
$prn = @(Get-CimInstance Win32_Printer)
if ($prn.Count) {
    $g = New-Grp $s '@printers'
    foreach ($p in $prn) { if ($p.Default) { $g.Items.Add(@(('=' + (Cl $p.Name)), '@default')) } else { $g.Items.Add(@(('=' + (Cl $p.Name)), '@installed')) } }
}

# drop empty sections
foreach ($sec in $secs) {
    $keep = @($sec.Groups | Where-Object { $_.Items.Count -gt 0 })
    $sec.Groups.Clear()
    foreach ($k in $keep) { $sec.Groups.Add($k) }
}
$secs | Where-Object { $_.Groups.Count -gt 0 }
'@

$SpecOrder = @('system','cpu','memory','storage','gpu','display','audio','network','battery','os','security','devices')
$SpecMeta = @{
    system   = @{ Glyph=0xE7F8; Color='#7C9CFF'; en='System & motherboard';  ar='النظام واللوحة الأم' }
    cpu      = @{ Glyph=0xE950; Color='#A78BFA'; en='Processor (CPU)';       ar='المعالج (البروسيسور)' }
    memory   = @{ Glyph=0xE964; Color='#22D3EE'; en='Memory (RAM)';          ar='الذاكرة (الرامات)' }
    storage  = @{ Glyph=0xEDA2; Color='#38BDF8'; en='Storage drives';        ar='وحدات التخزين (الهاردات)' }
    gpu      = @{ Glyph=0xE790; Color='#F472B6'; en='Graphics card (GPU)';   ar='كارت الشاشة' }
    display  = @{ Glyph=0xE7F4; Color='#FB923C'; en='Displays';              ar='الشاشات' }
    audio    = @{ Glyph=0xE767; Color='#E879F9'; en='Sound card';            ar='كارت الصوت' }
    network  = @{ Glyph=0xE701; Color='#34D399'; en='Network & Wi-Fi';       ar='كروت الشبكة والواي فاي' }
    battery  = @{ Glyph=0xE83F; Color='#FBBF24'; en='Battery';               ar='البطارية' }
    os       = @{ Glyph=0xE770; Color='#60A5FA'; en='Windows & software';    ar='الويندوز والبرامج' }
    security = @{ Glyph=0xEA18; Color='#4ADE80'; en='Security';              ar='الحماية' }
    devices  = @{ Glyph=0xE772; Color='#94A3B8'; en='Other devices';         ar='أجهزة أخرى' }
}

$SpecLabels = @{
    Manufacturer   = @('Manufacturer',        'الشركة المصنعة')
    Model          = @('Model',               'الموديل')
    Family         = @('Product family',      'الفئة')
    DeviceType     = @('Device type',         'نوع الجهاز')
    Motherboard    = @('Motherboard',         'اللوحة الأم')
    BIOS           = @('BIOS',                'إصدار BIOS')
    BIOSDate       = @('BIOS date',           'تاريخ BIOS')
    BootMode       = @('Boot mode',           'وضع الإقلاع')
    Virtualization = @('Virtualization',      'المحاكاة الافتراضية')
    Cores          = @('Cores',               'عدد الأنوية')
    Threads        = @('Threads',             'عدد المسارات (Threads)')
    BaseClock      = @('Base speed',          'السرعة الأساسية')
    CurrentClock   = @('Current speed',       'السرعة الحالية')
    L2             = @('L2 cache',            'ذاكرة L2')
    L3             = @('L3 cache',            'ذاكرة L3')
    Socket         = @('Socket',              'المقبس (Socket)')
    Arch           = @('Architecture',        'المعمارية')
    Load           = @('Current load',        'نسبة الاستخدام الآن')
    Total          = @('Installed',           'الإجمالي المثبت')
    InUse          = @('In use',              'المستخدم حاليًا')
    Available      = @('Available',           'المتاح')
    Slots          = @('Memory slots',        'منافذ الرامات')
    Type           = @('Type',                'النوع')
    Speed          = @('Speed',               'السرعة')
    Capacity       = @('Capacity',            'السعة')
    PartNumber     = @('Part number',         'رقم القطعة')
    FormFactor     = @('Form factor',         'الشكل')
    Media          = @('Drive type',          'نوع القرص')
    Bus            = @('Interface',           'الواجهة')
    Size           = @('Size',                'الحجم')
    Health         = @('Health',              'الحالة الصحية')
    Temperature    = @('Temperature',         'درجة الحرارة')
    Wear           = @('Wear',                'نسبة الاستهلاك')
    PowerOnHours   = @('Power-on hours',      'ساعات التشغيل')
    Firmware       = @('Firmware',            'إصدار Firmware')
    VRAM           = @('Video memory',        'ذاكرة الفيديو (VRAM)')
    VideoProcessor = @('Graphics processor',  'معالج الرسوميات')
    Driver         = @('Driver version',      'إصدار التعريف')
    DriverDate     = @('Driver date',         'تاريخ التعريف')
    Resolution     = @('Resolution',          'الدقة')
    Diagonal       = @('Screen size',         'حجم الشاشة')
    Port           = @('Connection',          'طريقة التوصيل')
    Year           = @('Manufactured',        'سنة التصنيع')
    Status         = @('Status',              'الحالة')
    AdapterType    = @('Adapter type',        'نوع الكارت')
    ConnName       = @('Connection name',     'اسم الاتصال')
    Connection     = @('Status',              'الحالة')
    LinkSpeed      = @('Link speed',          'سرعة الاتصال')
    MAC            = @('MAC address',         'عنوان MAC')
    IPv4           = @('IPv4 address',        'عنوان IPv4')
    SSID           = @('Network (SSID)',      'اسم الشبكة')
    Radio          = @('Wi-Fi standard',      'معيار الواي فاي')
    Band           = @('Band',                'النطاق')
    Signal         = @('Signal',              'قوة الإشارة')
    Charge         = @('Charge',              'نسبة الشحن')
    Power          = @('Power source',        'مصدر الطاقة')
    DesignCap      = @('Design capacity',     'السعة الأصلية')
    FullCap        = @('Full charge capacity','السعة الفعلية الآن')
    BatteryHealth  = @('Battery health',      'صحة البطارية')
    Cycles         = @('Charge cycles',       'دورات الشحن')
    Edition        = @('Edition',             'الإصدار')
    Version        = @('Version',             'النسخة')
    Build          = @('OS build',            'رقم البناء (Build)')
    InstallDate    = @('Installed on',        'تاريخ التثبيت')
    LastBoot       = @('Last boot',           'آخر تشغيل')
    Activation     = @('Activation',          'التفعيل')
    ComputerName   = @('Computer name',       'اسم الجهاز')
    UserName       = @('User name',           'اسم المستخدم')
    Language       = @('Display language',    'لغة النظام')
    TimeZone       = @('Time zone',           'المنطقة الزمنية')
    PowerShell     = @('PowerShell',          'إصدار PowerShell')
    DotNet         = @('.NET Framework',      'إصدار ‎.NET Framework')
    Antivirus      = @('Antivirus',           'مضاد الفيروسات')
    RealTime       = @('Defender real-time',  'حماية Defender الفورية')
    Firewall       = @('Firewall',            'الجدار الناري')
    SecureBoot     = @('Secure Boot',         'الإقلاع الآمن (Secure Boot)')
    TPM            = @('TPM chip',            'شريحة TPM')
    BitLocker      = @('BitLocker (system)',  'تشفير BitLocker للنظام')
}

$SpecVals = @{
    enabled      = @('Enabled',                  'مفعّل')
    disabled     = @('Disabled',                 'غير مفعّل')
    laptop       = @('Laptop',                   'لابتوب')
    desktop      = @('Desktop',                  'كمبيوتر مكتبي')
    slots        = @('{0} of {1} used',          'مستخدم {0} من {1}')
    healthy      = @('Healthy',                  'سليم')
    warning      = @('Warning',                  'تحذير')
    unhealthy    = @('Unhealthy',                'غير سليم')
    volumes      = @('Partitions',               'الأقسام (البارتشن)')
    free         = @('{0} free of {1}',          'متاح {0} من {1}')
    display      = @('Display {0}',              'الشاشة {0}')
    internal     = @('Built-in',                 'مدمجة')
    ok           = @('Working',                  'يعمل')
    endpoints    = @('Inputs & outputs',         'المداخل والمخارج')
    connected    = @('Connected',                'متصل')
    disconnected = @('Not connected',            'غير متصل')
    mobile       = @('Mobile broadband (LTE)',   'إنترنت محمول (LTE)')
    onbattery    = @('On battery',               'على البطارية')
    ac           = @('Plugged in',               'موصّل بالكهرباء')
    charging     = @('Charging',                 'جارِ الشحن')
    activated    = @('Activated',                'مفعّل')
    notactivated = @('Not activated',            'غير مفعّل')
    fw           = @('{0} of {1} profiles on',   'مفعّل في {0} من {1} ملفات')
    notsupported = @('Not supported',            'غير مدعوم')
    tpmon        = @('Enabled  ·  v{0}',          'مفعّلة  ·  إصدار {0}')
    tpmoff       = @('Disabled  ·  v{0}',         'غير مفعّلة  ·  إصدار {0}')
    on           = @('On',                       'مفعّل')
    off          = @('Off',                      'غير مفعّل')
    bt           = @('Bluetooth',                'البلوتوث')
    cam          = @('Cameras',                  'الكاميرات')
    bio          = @('Biometrics',               'البصمة والتعرّف')
    kbd          = @('Keyboards',                'لوحات المفاتيح')
    mouse        = @('Mice & touchpads',         'الماوس ولوحة اللمس')
    printers     = @('Printers',                 'الطابعات')
    default      = @('Default',                  'الافتراضية')
    installed    = @('Installed',                'مثبتة')
}
$SpecTone = @{
    healthy='#34D399'; ok='#34D399'; connected='#34D399'; enabled='#34D399'; activated='#34D399'; on='#34D399'; tpmon='#34D399'; default='#34D399'
    warning='#FBBF24'; notactivated='#FBBF24'; off='#FBBF24'; tpmoff='#FBBF24'; disabled='#FBBF24'
    unhealthy='#F87171'; disconnected='#8790B0'; notsupported='#8790B0'
}

function Format-SpecValue([string]$v) {
    if (-not $v.StartsWith('@')) { return $v }
    $parts = $v.Substring(1) -split '\|'
    $e = $SpecVals[$parts[0]]
    if (-not $e) { return $v }
    if ($script:Lang -eq 'ar') { $fmt = $e[1] } else { $fmt = $e[0] }
    if ($parts.Count -gt 1) { return ($fmt -f [object[]]($parts[1..($parts.Count - 1)])) }
    return $fmt
}
function Format-SpecLabel([string]$k) {
    if ($k.StartsWith('=')) { return $k.Substring(1) }
    $e = $SpecLabels[$k]
    if (-not $e) { return $k }
    if ($script:Lang -eq 'ar') { return $e[1] } else { return $e[0] }
}
function Get-SpecTitle([string]$id) {
    $m = $SpecMeta[$id]
    if (-not $m) { return $id }
    if ($script:Lang -eq 'ar') { return $m.ar } else { return $m.en }
}

# Raw names (hardware models, paths...) are Latin text: keep them left-to-right
# but aligned to the reading start of the page.
function Set-RawFlow($tb) {
    $tb.FlowDirection = 'LeftToRight'
    $tb.HorizontalAlignment = 'Left'
}

$script:Specs = $null
$script:SpecBusy = $false
$script:SpecPS = $null
$script:SpecAsync = $null
$script:SpecTimer = $null
function Start-SpecScan {
    if ($script:SpecBusy) { return }
    $script:SpecBusy = $true
    try {
        $ps = [PowerShell]::Create()
        [void]$ps.AddScript($SpecScriptText)
        $script:SpecPS = $ps
        $script:SpecAsync = $ps.BeginInvoke()
    } catch {
        $script:SpecBusy = $false
        $script:Specs = @()
        return
    }
    if (-not $script:SpecTimer) {
        $script:SpecTimer = New-Object Windows.Threading.DispatcherTimer
        $script:SpecTimer.Interval = [TimeSpan]::FromMilliseconds(300)
        $script:SpecTimer.Add_Tick({
            if (-not $script:SpecAsync -or -not $script:SpecAsync.IsCompleted) { return }
            $script:SpecTimer.Stop()
            $res = @()
            try { $res = @($script:SpecPS.EndInvoke($script:SpecAsync)) } catch { }
            try { $script:SpecPS.Dispose() } catch { }
            $script:SpecPS = $null; $script:SpecAsync = $null
            $script:Specs = $res
            $script:SpecBusy = $false
            try { if ($script:CurrentPage -eq 'home' -and $ui.SearchBox.Text.Length -eq 0) { Show-Home -KeepScroll } } catch { Set-Status $_.Exception.Message 'error' }
        })
    }
    $script:SpecTimer.Start()
}

function Get-SpecReport {
    $nl = "`r`n"
    $sb = New-Object Text.StringBuilder
    [void]$sb.Append('Windows Repair Tool Pro  -  ' + (T 'SpecTitle') + $nl)
    [void]$sb.Append($env:COMPUTERNAME + '  -  ' + (Format-WrtpDate (Get-Date)) + $nl)
    [void]$sb.Append($CreatedBy + $nl)
    foreach ($sec in @($script:Specs)) {
        [void]$sb.Append($nl + '==== ' + (Get-SpecTitle $sec.Id) + ' ====' + $nl)
        foreach ($g in $sec.Groups) {
            if ($g.Title) { [void]$sb.Append($nl + '  [' + (Format-SpecValue $g.Title) + ']' + $nl) }
            foreach ($it in $g.Items) {
                [void]$sb.Append('    ' + (Format-SpecLabel $it[0]).PadRight(26) + ' : ' + (Format-SpecValue $it[1]) + $nl)
            }
        }
    }
    return $sb.ToString()
}
function Copy-SpecReport {
    if (-not $script:Specs) { return }
    try {
        [Windows.Clipboard]::SetText((Get-SpecReport))
        Set-Status (T 'Copied') 'ok'
    } catch { Set-Status $_.Exception.Message 'error' }
}
function Save-SpecReport {
    if (-not $script:Specs) { return }
    try {
        $dir = Get-WrtpDesktop
        $path = Join-Path $dir ('WinRTP-Specs-' + $env:COMPUTERNAME + '.txt')
        [IO.File]::WriteAllText($path, (Get-SpecReport), (New-Object Text.UTF8Encoding($true)))
        Start-Process -FilePath (Join-Path ([Environment]::GetFolderPath('Windows')) 'explorer.exe') -ArgumentList ('/select,"' + $path + '"')
        Set-Status ((T 'Saved') -f $path) 'ok'
    } catch { Set-Status $_.Exception.Message 'error' }
}

function New-PillButton([int]$glyph, [string]$text, [scriptblock]$onClick, [bool]$enabled = $true) {
    $b = New-Object Windows.Controls.Button
    $b.Style = $window.FindResource('Pill')
    $b.Height = 32
    $b.Margin = Thk 6 0 0 0
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Orientation = 'Horizontal'
    $g = New-Glyph $glyph 12 '#9DB0FF'
    $g.Margin = Thk 0 0 7 0
    [void]$sp.Children.Add($g)
    $t = New-Text -Text $text -Size 12.5 -Color '#DDE2F2'
    $t.VerticalAlignment = 'Center'
    [void]$sp.Children.Add($t)
    $b.Content = $sp
    $b.IsEnabled = $enabled
    [Windows.Automation.AutomationProperties]::SetName($b, $text)
    $b.Add_Click($onClick)
    return $b
}

function New-SpecRow([string]$key, [string]$value) {
    $row = New-Object Windows.Controls.Grid
    $row.Margin = Thk 0 3 0 3
    $raw = $key.StartsWith('=')
    $c1 = New-Object Windows.Controls.ColumnDefinition
    $c2 = New-Object Windows.Controls.ColumnDefinition
    if ($raw) {
        $c1.Width = New-Object Windows.GridLength(52, 'Star')
        $c2.Width = New-Object Windows.GridLength(48, 'Star')
    } else {
        $c1.Width = New-Object Windows.GridLength(42, 'Star')
        $c2.Width = New-Object Windows.GridLength(58, 'Star')
    }
    $row.ColumnDefinitions.Add($c1); $row.ColumnDefinitions.Add($c2)

    if ($raw) {
        $lbl = New-Text -Text $key.Substring(1) -Size 12.5 -Color '#C9CFE4' -Wrap
        Set-RawFlow $lbl
    } else {
        $lbl = New-Text -Text (Format-SpecLabel $key) -Size 12.3 -Color '#8790B0' -Wrap
    }
    $lbl.Margin = Thk 0 0 12 0
    [void]$row.Children.Add($lbl)

    $color = '#E6E9F5'
    $token = ''
    if ($value.StartsWith('@')) { $token = ($value.Substring(1) -split '\|')[0] }
    if ($token -and $SpecTone.ContainsKey($token)) { $color = $SpecTone[$token] }
    $val = New-Text -Text (Format-SpecValue $value) -Size 12.8 -Color $color -Weight SemiBold -Wrap
    if (-not $token) { Set-RawFlow $val }
    $val.ToolTip = $val.Text
    [Windows.Controls.Grid]::SetColumn($val, 1)
    [void]$row.Children.Add($val)
    return $row
}

function New-SpecCard($sec) {
    $meta = $SpecMeta[$sec.Id]
    $color = '#7C9CFF'; $glyph = 0xE950
    if ($meta) { $color = $meta.Color; $glyph = $meta.Glyph }

    $card = New-Object Windows.Controls.Border
    $card.CornerRadius = New-Object Windows.CornerRadius(14)
    $card.Background = Brush '#141A2C'
    $card.BorderBrush = Brush '#20273F'
    $card.BorderThickness = Thk 1
    $card.Padding = Thk 18 14 18 14
    $card.Margin = Thk 8

    $sp = New-Object Windows.Controls.StackPanel
    $head = New-Object Windows.Controls.DockPanel
    $head.Margin = Thk 0 0 0 6
    $chip = New-Chip $glyph $color 36
    $chip.Margin = Thk 0 0 12 0
    [Windows.Controls.DockPanel]::SetDock($chip, 'Left')
    [void]$head.Children.Add($chip)
    $ht = New-Text -Text (Get-SpecTitle $sec.Id) -Size 15 -Color '#F2F4FB' -Weight SemiBold -Trim
    $ht.VerticalAlignment = 'Center'
    [void]$head.Children.Add($ht)
    [void]$sp.Children.Add($head)

    $first = $true
    foreach ($g in $sec.Groups) {
        $box = New-Object Windows.Controls.StackPanel
        if (-not $first) {
            $sepr = New-Object Windows.Controls.Border
            $sepr.Height = 1
            $sepr.Background = Brush '#20273F'
            $sepr.Margin = Thk 0 8 0 6
            [void]$sp.Children.Add($sepr)
        }
        if ($g.Title) {
            $gt = New-Text -Text (Format-SpecValue $g.Title) -Size 13.2 -Color $color -Weight SemiBold -Wrap
            $gt.Margin = Thk 0 4 0 4
            if (-not $g.Title.StartsWith('@')) { Set-RawFlow $gt }
            [void]$box.Children.Add($gt)
        }
        foreach ($it in $g.Items) { [void]$box.Children.Add((New-SpecRow ([string]$it[0]) ([string]$it[1]))) }
        [void]$sp.Children.Add($box)
        $first = $false
    }
    $card.Child = $sp
    return $card
}

function New-SpecSection {
    $wrap = New-Object Windows.Controls.StackPanel

    # Header: title + Refresh / Copy / Save
    $hd = New-Object Windows.Controls.DockPanel
    $hd.Margin = Thk 0 18 8 4
    $ready = ($null -ne $script:Specs -and @($script:Specs).Count -gt 0)
    $btns = New-Object Windows.Controls.StackPanel
    $btns.Orientation = 'Horizontal'
    $btns.VerticalAlignment = 'Center'
    [void]$btns.Children.Add((New-PillButton 0xE72C (T 'Refresh') { $script:Specs = $null; Show-Home -KeepScroll; Start-SpecScan; Start-SysScan } (-not $script:SpecBusy)))
    [void]$btns.Children.Add((New-PillButton 0xE8C8 (T 'Copy') { Copy-SpecReport } $ready))
    [void]$btns.Children.Add((New-PillButton 0xE74E (T 'Save') { Save-SpecReport } $ready))
    [Windows.Controls.DockPanel]::SetDock($btns, 'Right')
    [void]$hd.Children.Add($btns)
    $title = New-SectionHeader (T 'SpecTitle')
    $title.Margin = Thk 8 0 8 0
    $title.VerticalAlignment = 'Center'
    [void]$hd.Children.Add($title)
    [void]$wrap.Children.Add($hd)

    if ($null -eq $script:Specs) {
        $lc = New-Object Windows.Controls.Border
        $lc.CornerRadius = New-Object Windows.CornerRadius(14)
        $lc.Background = Brush '#141A2C'
        $lc.BorderBrush = Brush '#20273F'
        $lc.BorderThickness = Thk 1
        $lc.Padding = Thk 20 18 20 18
        $lc.Margin = Thk 8
        $dp = New-Object Windows.Controls.DockPanel
        $ch = New-Chip 0xE9D9 '#7C9CFF' 40
        $ch.Margin = Thk 0 0 14 0
        [Windows.Controls.DockPanel]::SetDock($ch, 'Left')
        [void]$dp.Children.Add($ch)
        $st = New-Object Windows.Controls.StackPanel
        $st.VerticalAlignment = 'Center'
        [void]$st.Children.Add((New-Text -Text (T 'SpecLoading') -Size 14 -Color '#F2F4FB' -Weight SemiBold))
        [void]$st.Children.Add((New-Text -Text (T 'SpecLoadingSub') -Size 12 -Color '#8790B0'))
        [void]$dp.Children.Add($st)
        $lc.Child = $dp
        [void]$wrap.Children.Add($lc)
        return $wrap
    }
    if (-not $ready) {
        $err = New-Text -Text (T 'SpecFailed') -Size 13 -Color '#F87171'
        $err.Margin = Thk 8 6 8 6
        [void]$wrap.Children.Add($err)
        return $wrap
    }

    # Cards, in a fixed order, spread over two columns of similar height
    $secs = @($script:Specs | Sort-Object { $i = [array]::IndexOf($SpecOrder, [string]$_.Id); if ($i -lt 0) { 99 } else { $i } })
    $cols = 2
    if ($ui.Body.ActualWidth -gt 0 -and $ui.Body.ActualWidth -lt 860) { $cols = 1 }
    $grid = New-Object Windows.Controls.Grid
    $stacks = @(); $heights = @()
    for ($i = 0; $i -lt $cols; $i++) {
        $cd = New-Object Windows.Controls.ColumnDefinition
        $cd.Width = New-Object Windows.GridLength(1, 'Star')
        $grid.ColumnDefinitions.Add($cd)
        $col = New-Object Windows.Controls.StackPanel
        [Windows.Controls.Grid]::SetColumn($col, $i)
        [void]$grid.Children.Add($col)
        $stacks += $col; $heights += 0.0
    }
    foreach ($sec in $secs) {
        $weight = 3.0
        foreach ($g in $sec.Groups) {
            $weight += $g.Items.Count
            if ($g.Title) { $weight += 1.6 }
        }
        $target = 0
        for ($i = 1; $i -lt $cols; $i++) { if ($heights[$i] -lt $heights[$target]) { $target = $i } }
        [void]$stacks[$target].Children.Add((New-SpecCard $sec))
        $heights[$target] += $weight
    }
    [void]$wrap.Children.Add($grid)
    return $wrap
}

# ------------------------------------------------------------------
# Driver Center (Drivers page): background device scan + panel
# The install work itself is done by WinRTP-Drivers.ps1 through the batch engine.
# ------------------------------------------------------------------
$DriverScanText = @'
$r = [pscustomobject]@{ Ok = $true; Maker = ''; Model = ''; Brand = ''; Laptop = $false; Problems = @(); Folders = @() }
$ven = @{ '8086'='Intel'; '8087'='Intel'; '10DE'='NVIDIA'; '1002'='AMD'; '1022'='AMD'; '10EC'='Realtek'; '0BDA'='Realtek'; '14E4'='Broadcom';
          '168C'='Qualcomm Atheros'; '0CF3'='Qualcomm Atheros'; '17CB'='Qualcomm'; '14C3'='MediaTek'; '0E8D'='MediaTek'; '1B21'='ASMedia';
          '06CB'='Synaptics'; '04F3'='Elan'; '27C6'='Goodix'; '138A'='Synaptics'; '1217'='O2 Micro'; '1969'='Killer'; '13D3'='AzureWave' }
try {
    $cs = Get-CimInstance Win32_ComputerSystem
    $r.Maker = ([string]$cs.Manufacturer).Trim()
    $r.Model = ([string]$cs.Model).Trim()
    if ($r.Maker -match 'Lenovo') {
        $csp = Get-CimInstance Win32_ComputerSystemProduct -ErrorAction SilentlyContinue
        if ($csp -and $csp.Version) { $r.Model = ([string]$csp.Version).Trim() }
    }
    $mk = $r.Maker
    if ($mk -match 'To Be Filled|System manufacturer|Default string|^O\.?E\.?M') {
        $bb = Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue
        if ($bb) { $mk = [string]$bb.Manufacturer }
    }
    switch -Regex ($mk) {
        'Dell'             { $r.Brand = 'Dell'; break }
        'Hewlett|^HP'      { $r.Brand = 'HP'; break }
        'Lenovo'           { $r.Brand = 'Lenovo'; break }
        'ASUS'             { $r.Brand = 'ASUS'; break }
        'Acer'             { $r.Brand = 'Acer'; break }
        'Micro-Star|MSI'   { $r.Brand = 'MSI'; break }
        'Samsung'          { $r.Brand = 'Samsung'; break }
        'Huawei|HONOR'     { $r.Brand = 'Huawei'; break }
        'Toshiba|Dynabook' { $r.Brand = 'Dynabook'; break }
        'Microsoft'        { if ($r.Model -match '^Surface') { $r.Brand = 'Surface' }; break }
        'Gigabyte'         { $r.Brand = 'Gigabyte'; break }
    }
    $enc = Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue
    if ($enc) { foreach ($t in @($enc.ChassisTypes)) { if (@(8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32) -contains [int]$t) { $r.Laptop = $true } } }

    $list = @()
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -Filter 'ConfigManagerErrorCode <> 0' -ErrorAction Stop)) {
        $code = [int]$d.ConfigManagerErrorCode
        if ($code -eq 0 -or $code -eq 22 -or $code -eq 45) { continue }
        $hw = @($d.HardwareID | Where-Object { $_ })
        $first = ''
        if ($hw.Count -gt 0) { $first = [string]$hw[0] } elseif ($d.PNPDeviceID) { $first = [string]$d.PNPDeviceID }
        $v = ''
        if ($first -match '(?:VEN_|VID_)([0-9A-F]{4})') { $id = $Matches[1].ToUpper(); if ($ven.ContainsKey($id)) { $v = $ven[$id] } }
        $name = [string]$d.Name
        if (-not $name) { $name = '' }
        $list += [pscustomobject]@{ Name = $name; Code = $code; Hw = $first; Vendor = $v; Class = [string]$d.PNPClass }
    }
    $r.Problems = $list

    $cands = @()
    if ($env:WINRTP_HOME) { $cands += (Join-Path $env:WINRTP_HOME 'Drivers') }
    foreach ($ld in @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=2 OR DriveType=3' -ErrorAction SilentlyContinue)) {
        foreach ($n in @('Drivers', 'WinRTP\Drivers')) { $cands += (Join-Path ([string]$ld.DeviceID + '\') $n) }
    }
    $found = @()
    foreach ($c in $cands) { if ((Test-Path -LiteralPath $c -PathType Container) -and ($found -notcontains $c)) { $found += $c } }
    $r.Folders = $found
} catch { $r.Ok = $false }
$r
'@

$DrvProblemText = @{
    1  = @('Not configured correctly', 'غير مضبوط بشكل صحيح')
    3  = @('Driver may be corrupted', 'التعريف قد يكون تالفًا')
    10 = @('Device cannot start', 'القطعة لا تستطيع العمل')
    12 = @('Not enough free resources', 'لا توجد موارد كافية')
    14 = @('Needs a restart', 'يحتاج إعادة تشغيل')
    18 = @('Driver must be reinstalled', 'يجب إعادة تثبيت التعريف')
    24 = @('Device not present or not working', 'القطعة غير موجودة أو لا تعمل')
    28 = @('No driver installed', 'لا يوجد تعريف مثبت')
    31 = @('Driver could not load', 'تعذّر تحميل التعريف')
    32 = @('Driver service is disabled', 'خدمة التعريف معطلة')
    37 = @('Driver failed to start', 'فشل تشغيل التعريف')
    39 = @('Driver is corrupted or missing', 'التعريف تالف أو مفقود')
    43 = @('Device reported a problem and was stopped', 'القطعة أبلغت عن مشكلة وتم إيقافها')
    48 = @('Driver blocked (known issue)', 'التعريف محظور لمشكلة معروفة')
    52 = @('Driver is not digitally signed', 'التعريف غير موقّع رقميًا')
}
function Get-DrvProblemText([int]$code) {
    $e = $DrvProblemText[$code]
    if ($e) { if ($script:Lang -eq 'ar') { return $e[1] } else { return $e[0] } }
    return ((T 'DrvCode') -f $code)
}

$script:Drv = $null
$script:DrvBusy = $false
$script:DrvPS = $null
$script:DrvAsync = $null
$script:DrvTimer = $null
function Start-DriverScan {
    if ($script:DrvBusy) { return }
    $script:DrvBusy = $true
    try {
        $ps = [PowerShell]::Create()
        [void]$ps.AddScript($DriverScanText)
        $script:DrvPS = $ps
        $script:DrvAsync = $ps.BeginInvoke()
    } catch {
        $script:DrvBusy = $false
        $script:Drv = [pscustomobject]@{ Ok = $false }
        return
    }
    if (-not $script:DrvTimer) {
        $script:DrvTimer = New-Object Windows.Threading.DispatcherTimer
        $script:DrvTimer.Interval = [TimeSpan]::FromMilliseconds(300)
        $script:DrvTimer.Add_Tick({
            if (-not $script:DrvAsync -or -not $script:DrvAsync.IsCompleted) { return }
            $script:DrvTimer.Stop()
            $res = @()
            try { $res = @($script:DrvPS.EndInvoke($script:DrvAsync)) } catch { }
            try { $script:DrvPS.Dispose() } catch { }
            $script:DrvPS = $null; $script:DrvAsync = $null
            if ($res.Count -gt 0) { $script:Drv = $res[0] } else { $script:Drv = [pscustomobject]@{ Ok = $false } }
            $script:DrvBusy = $false
            try { if ($script:CurrentPage -eq 'drivers' -and $ui.SearchBox.Text.Length -eq 0) { Show-Category 'drivers' -KeepScroll } } catch { Set-Status $_.Exception.Message 'error' }
        })
    }
    $script:DrvTimer.Start()
}

function New-DrvButton([int]$glyph, [string]$text, [string]$label, [bool]$primary = $false) {
    $tool = $Tools | Where-Object { $_.Label -eq $label } | Select-Object -First 1
    $b = New-Object Windows.Controls.Button
    $b.Style = $window.FindResource('Pill')
    $b.Height = 38
    $b.Margin = Thk 0 0 10 10
    $b.Tag = $tool
    if ($tool) { $b.ToolTip = Desc $tool }
    [Windows.Automation.AutomationProperties]::SetName($b, $text)
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Orientation = 'Horizontal'
    $fg = '#DDE2F2'; $gc = '#FBBF24'
    if ($primary) {
        $b.Background = $window.FindResource('AccentStrong')
        $fg = '#FFFFFF'; $gc = '#FFFFFF'
        $b.Padding = Thk 8 0 8 0
    } else {
        $b.Background = Brush '#1C2338'
    }
    $g = New-Glyph $glyph 13 $gc
    $g.Margin = Thk 0 0 8 0
    [void]$sp.Children.Add($g)
    $t = New-Text -Text $text -Size 13 -Color $fg -Weight SemiBold
    $t.VerticalAlignment = 'Center'
    [void]$sp.Children.Add($t)
    $b.Content = $sp
    $b.Add_Click({ if ($this.Tag) { Invoke-Tool $this.Tag } })
    return $b
}

# ------------------------------------------------------------------
# App Store panel (Apps Manager): pick programs, install them in one go
# ------------------------------------------------------------------
$AppsCsv = Join-Path $AppRoot 'WinRTP-Apps.csv'
$script:AppList = @()
if (Test-Path -LiteralPath $AppsCsv) { try { $script:AppList = @(Import-Csv -LiteralPath $AppsCsv) } catch { } }
$script:AppSel = @{}
foreach ($a in $script:AppList) { if ($a.Pick -eq '1') { $script:AppSel[$a.Id] = $true } }
$AppGroupAr = @{
    Browsers = 'المتصفحات'; Downloads = 'التحميل'; Media = 'الصوت والفيديو'; Documents = 'المستندات و PDF'
    Compression = 'الضغط'; Security = 'الحماية'; Communication = 'التواصل'; Remote = 'التحكم عن بعد'
    Tools = 'أدوات الفحص'; Runtimes = 'المكتبات الأساسية'; Gaming = 'الألعاب'
}
$script:AppChips = @{}
$script:AppInstallText = $null
$script:AppInstallButton = $null

function Update-AppCount {
    if (-not $script:AppInstallText) { return }
    $script:AppInstallText.Text = (T 'AppsInstall') -f $script:AppSel.Count
    [Windows.Automation.AutomationProperties]::SetName($script:AppInstallButton, $script:AppInstallText.Text)
}
function Set-AppSelection([string]$mode) {
    $script:AppSel = @{}
    foreach ($a in $script:AppList) {
        if ($mode -eq 'all' -or ($mode -eq 'ess' -and $a.Pick -eq '1')) { $script:AppSel[$a.Id] = $true }
    }
    foreach ($k in $script:AppChips.Keys) { $script:AppChips[$k].IsChecked = $script:AppSel.ContainsKey($k) }
    Update-AppCount
}
function New-AppChip($a) {
    $chip = New-Object Windows.Controls.Primitives.ToggleButton
    $chip.Style = $window.FindResource('AppChip')
    $chip.Tag = $a.Id
    $chip.ToolTip = $a.Id
    $name = $a.Name
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Orientation = 'Horizontal'
    $label = New-Text -Text $a.Name -Size 13 -Color '#DDE2F2'
    $label.FlowDirection = 'LeftToRight'    # otherwise 7-Zip reads as Zip-7 in the Arabic window
    [void]$sp.Children.Add($label)
    if ($a.Note -eq 'Trial') {
        $n = New-Text -Text ('  ' + (T 'AppsTrial')) -Size 11.5 -Color '#FBBF24'
        $n.VerticalAlignment = 'Center'
        [void]$sp.Children.Add($n)
        $name += '  ' + (T 'AppsTrial')
    }
    $chip.Content = $sp
    [Windows.Automation.AutomationProperties]::SetName($chip, $name)
    $chip.IsChecked = $script:AppSel.ContainsKey($a.Id)
    # Not "Click": a screen reader picks a program without one
    $chip.Add_Checked({ $script:AppSel[[string]$this.Tag] = $true; Update-AppCount })
    $chip.Add_Unchecked({ $script:AppSel.Remove([string]$this.Tag); Update-AppCount })
    $script:AppChips[$a.Id] = $chip
    return $chip
}
function Start-AppBundle {
    if ($script:AppSel.Count -eq 0) { Set-Status (T 'AppsPickFirst') 'error'; return }
    if ($Preview) { Set-Status (T 'PreviewOnly') 'info'; return }
    # Not in the temp folder: the list is read with administrator rights, so other programs must not be able to change it
    try {
        $file = Join-Path (Get-WrtpFolder 'Data') 'apps-selection.txt'
        $ids = @($script:AppList | Where-Object { $script:AppSel.ContainsKey($_.Id) } | ForEach-Object { $_.Id })
        [IO.File]::WriteAllLines($file, [string[]]$ids)
    } catch { Set-Status $_.Exception.Message 'error'; return }
    $tool = [pscustomobject]@{ Cat = 'apps'; Label = 'apps_bundle'; Level = 0; En = 'Apps Bundle'; Ar = 'حزمة البرامج'; EnD = ''; ArD = ''; Arg = ('"' + $file + '"'); Kind = 'bat'; Cmd = ''; Sec = '' }
    Start-Tool $tool
}
function New-AppsPanel {
    $cyan = '#22D3EE'
    $script:AppChips = @{}
    $card = New-Object Windows.Controls.Border
    $card.CornerRadius = New-Object Windows.CornerRadius(16)
    $card.Background = Brush '#141A2C'
    $card.BorderBrush = Brush (Alpha $cyan '55')
    $card.BorderThickness = Thk 1
    $card.Padding = Thk 22 18 22 16
    $card.Margin = Thk 8 0 8 10
    $sp = New-Object Windows.Controls.StackPanel

    $hd = New-Object Windows.Controls.DockPanel
    $chip = New-Chip 0xE719 $cyan 46
    $chip.Margin = Thk 0 0 14 0
    [Windows.Controls.DockPanel]::SetDock($chip, 'Left')
    [void]$hd.Children.Add($chip)
    $ht = New-Object Windows.Controls.StackPanel
    $ht.VerticalAlignment = 'Center'
    [void]$ht.Children.Add((New-Text -Text (T 'AppsTitle') -Size 18 -Color '#F2F4FB' -Weight Bold))
    [void]$ht.Children.Add((New-Text -Text (T 'AppsSub') -Size 12.5 -Color '#AEB6D3' -Wrap))
    [void]$hd.Children.Add($ht)
    [void]$sp.Children.Add($hd)

    if ($script:AppList.Count -eq 0) {
        $m = New-Text -Text (T 'AppsMissing') -Size 13 -Color '#FBBF24' -Wrap
        $m.Margin = Thk 0 12 0 0
        [void]$sp.Children.Add($m)
        $card.Child = $sp
        return $card
    }

    $pre = New-Object Windows.Controls.WrapPanel
    $pre.Margin = Thk 0 14 0 4
    [void]$pre.Children.Add((New-PillButton 0xE734 (T 'AppsEss') { Set-AppSelection 'ess' }))
    [void]$pre.Children.Add((New-PillButton 0xE8B3 (T 'AppsAll') { Set-AppSelection 'all' }))
    [void]$pre.Children.Add((New-PillButton 0xE894 (T 'AppsClear') { Set-AppSelection 'none' }))
    foreach ($x in $pre.Children) { $x.Margin = Thk 0 0 8 0 }
    [void]$sp.Children.Add($pre)

    $group = ''
    $wrap = $null
    foreach ($a in $script:AppList) {
        if ($a.Group -ne $group) {
            $group = $a.Group
            $gn = $group
            if ($script:Lang -eq 'ar' -and $AppGroupAr.ContainsKey($group)) { $gn = $AppGroupAr[$group] }
            $gt = New-Text -Text $gn -Size 12.5 -Color '#8790B0' -Weight SemiBold
            $gt.Margin = Thk 0 12 0 6
            [void]$sp.Children.Add($gt)
            $wrap = New-Object Windows.Controls.WrapPanel
            [void]$sp.Children.Add($wrap)
        }
        [void]$wrap.Children.Add((New-AppChip $a))
    }

    $go = New-Object Windows.Controls.Button
    $go.Style = $window.FindResource('Pill')
    $go.Height = 40
    $go.Margin = Thk 0 14 0 0
    $go.HorizontalAlignment = 'Left'
    $go.Background = $window.FindResource('AccentStrong')
    $go.Padding = Thk 10 0 10 0
    $gsp = New-Object Windows.Controls.StackPanel
    $gsp.Orientation = 'Horizontal'
    $gg = New-Glyph 0xE896 13 '#FFFFFF'
    $gg.Margin = Thk 0 0 8 0
    [void]$gsp.Children.Add($gg)
    $script:AppInstallButton = $go
    $script:AppInstallText = New-Text -Text '' -Size 13.5 -Color '#FFFFFF' -Weight SemiBold
    $script:AppInstallText.VerticalAlignment = 'Center'
    [void]$gsp.Children.Add($script:AppInstallText)
    $go.Content = $gsp
    $go.Add_Click({ Start-AppBundle })
    [void]$sp.Children.Add($go)
    Update-AppCount

    $card.Child = $sp
    return $card
}

function New-DriverPanel {
    $d = $script:Drv
    $amber = '#FBBF24'
    $card = New-Object Windows.Controls.Border
    $card.CornerRadius = New-Object Windows.CornerRadius(16)
    $card.Background = Brush '#141A2C'
    $card.BorderBrush = Brush (Alpha $amber '55')
    $card.BorderThickness = Thk 1
    $card.Padding = Thk 22 18 22 16
    $card.Margin = Thk 8 0 8 10
    $sp = New-Object Windows.Controls.StackPanel

    # header: chip, title + device line, refresh
    $hd = New-Object Windows.Controls.DockPanel
    $chip = New-Chip 0xE950 $amber 46
    $chip.Margin = Thk 0 0 14 0
    [Windows.Controls.DockPanel]::SetDock($chip, 'Left')
    [void]$hd.Children.Add($chip)
    $rf = New-PillButton 0xE72C (T 'Refresh') { $script:Drv = $null; Show-Category 'drivers' -KeepScroll; Start-DriverScan } (-not $script:DrvBusy)
    $rf.VerticalAlignment = 'Center'
    [Windows.Controls.DockPanel]::SetDock($rf, 'Right')
    [void]$hd.Children.Add($rf)
    $ht = New-Object Windows.Controls.StackPanel
    $ht.VerticalAlignment = 'Center'
    [void]$ht.Children.Add((New-Text -Text (T 'DrvTitle') -Size 18 -Color '#F2F4FB' -Weight Bold))
    if ($d -and $d.Ok) {
        $kind = T 'DrvDesktop'
        if ($d.Laptop) { $kind = T 'DrvLaptop' }
        $line = New-Object Windows.Controls.StackPanel
        $line.Orientation = 'Horizontal'
        $dev = $d.Model
        if ($d.Maker -and $dev -notlike ($d.Maker + '*')) { $dev = $d.Maker + '  ' + $dev }
        $mm = New-Text -Text $dev.Trim() -Size 12.5 -Color '#AEB6D3'
        $mm.FlowDirection = 'LeftToRight'
        [void]$line.Children.Add($mm)
        [void]$line.Children.Add((New-Text -Text ('   ·   ' + $kind) -Size 12.5 -Color '#8790B0'))
        [void]$ht.Children.Add($line)
    } else {
        [void]$ht.Children.Add((New-Text -Text (T 'DrvScanningSub') -Size 12.5 -Color '#8790B0'))
    }
    [void]$hd.Children.Add($ht)
    [void]$sp.Children.Add($hd)

    # status
    $st = New-Object Windows.Controls.Border
    $st.CornerRadius = New-Object Windows.CornerRadius(12)
    $st.Padding = Thk 16 12 16 12
    $st.Margin = Thk 0 16 0 0
    $sd = New-Object Windows.Controls.DockPanel
    $probs = @()
    if ($null -eq $d) {
        $color = '#7C9CFF'; $glyph = 0xE9D9; $title = T 'DrvScanning'; $sub = T 'DrvScanningSub'
    } elseif (-not $d.Ok) {
        $color = '#F87171'; $glyph = 0xEA39; $title = T 'DrvFailed'; $sub = ''
    } else {
        $probs = @($d.Problems)
        if ($probs.Count -eq 0) { $color = '#34D399'; $glyph = 0xE73E; $title = T 'DrvAllGood'; $sub = T 'DrvAllGoodSub' }
        else { $color = $amber; $glyph = 0xE7BA; $title = (T 'DrvNeed') -f $probs.Count; $sub = T 'DrvNeedSub' }
    }
    $st.Background = Brush (Alpha $color '1A')
    $sg = New-Glyph $glyph 22 $color
    $sg.Margin = Thk 0 0 14 0
    [Windows.Controls.DockPanel]::SetDock($sg, 'Left')
    [void]$sd.Children.Add($sg)
    $stx = New-Object Windows.Controls.StackPanel
    $stx.VerticalAlignment = 'Center'
    [void]$stx.Children.Add((New-Text -Text $title -Size 15 -Color $color -Weight SemiBold))
    if ($sub) { [void]$stx.Children.Add((New-Text -Text $sub -Size 12.3 -Color '#AEB6D3' -Wrap)) }
    [void]$sd.Children.Add($stx)
    $st.Child = $sd
    [void]$sp.Children.Add($st)

    # devices that need a driver
    if ($probs.Count -gt 0) {
        $list = New-Object Windows.Controls.StackPanel
        $list.Margin = Thk 0 8 0 0
        $first = $true
        foreach ($p in $probs) {
            if (-not $first) {
                $sep = New-Object Windows.Controls.Border
                $sep.Height = 1
                $sep.Background = Brush '#20273F'
                [void]$list.Children.Add($sep)
            }
            $first = $false
            $row = New-Object Windows.Controls.DockPanel
            $row.Margin = Thk 4 10 4 10
            $ic = New-Chip 0xE964 $amber 34
            $ic.VerticalAlignment = 'Top'
            $ic.Margin = Thk 0 2 14 0
            [Windows.Controls.DockPanel]::SetDock($ic, 'Left')
            [void]$row.Children.Add($ic)
            $vb = $null
            if ($p.Vendor) {
                $vb = New-Badge $p.Vendor '#9DB0FF'
                [Windows.Controls.DockPanel]::SetDock($vb, 'Right')
                [void]$row.Children.Add($vb)
            }
            $tx = New-Object Windows.Controls.StackPanel
            $nm = $p.Name
            if (-not $nm) { $nm = '?' }
            [void]$tx.Children.Add((New-Text -Text $nm -Size 13.8 -Color '#F2F4FB' -Weight SemiBold -Wrap))
            [void]$tx.Children.Add((New-Text -Text (Get-DrvProblemText $p.Code) -Size 12.3 -Color $amber))
            if ($p.Hw) {
                $hw = New-Text -Text $p.Hw -Size 11.5 -Color '#8790B0' -Trim
                $hw.FontFamily = New-Object Windows.Media.FontFamily 'Cascadia Mono, Consolas'
                $hw.ToolTip = $p.Hw
                $hw.Margin = Thk 0 2 0 0
                $hw.FlowDirection = 'LeftToRight'
                $hw.HorizontalAlignment = 'Left'   # resolves to the reading side in both languages
                [void]$tx.Children.Add($hw)
            }
            [void]$row.Children.Add($tx)
            [void]$list.Children.Add($row)
        }
        [void]$sp.Children.Add($list)
    }

    # actions
    $acts = New-Object Windows.Controls.WrapPanel
    $acts.Margin = Thk 0 14 0 0
    [void]$acts.Children.Add((New-DrvButton 0xE945 (T 'DrvSmart') 'driver_smart_install' $true))
    $isSurface = ($d -and $d.Ok -and $d.Brand -eq 'Surface')
    if ($isSurface) { [void]$acts.Children.Add((New-DrvButton 0xE7F8 (T 'DrvSurface') 'driver_surface' $true)) }
    if (-not $isSurface) {
        $of = T 'DrvOfficialAny'
        if ($d -and $d.Ok -and $d.Brand) { $of = (T 'DrvOfficial') -f $d.Brand }
        $big = ($d -and $d.Ok -and @('Dell', 'HP', 'Lenovo') -contains $d.Brand)
        [void]$acts.Children.Add((New-DrvButton 0xE896 $of 'driver_oem_full' $big))
    }
    [void]$acts.Children.Add((New-DrvButton 0xE7F8 (T 'DrvMore') 'driver_vendor_tools'))
    [void]$acts.Children.Add((New-DrvButton 0xE88E (T 'DrvFolder') 'driver_from_folder'))
    [void]$acts.Children.Add((New-DrvButton 0xE895 (T 'DrvWU') 'driver_updater'))
    [void]$sp.Children.Add($acts)

    # where drivers come from
    $note = New-Text -Text (T 'DrvSources') -Size 12 -Color '#8790B0' -Wrap
    $note.Margin = Thk 0 4 0 0
    [void]$sp.Children.Add($note)
    if ($d -and $d.Ok) {
        $fs = @($d.Folders)
        if ($fs.Count -gt 0) { $ft = New-Text -Text ((T 'DrvFolderFound') -f ($fs -join '   |   ')) -Size 12 -Color '#34D399' -Wrap }
        else { $ft = New-Text -Text (T 'DrvFolderTip') -Size 12 -Color '#8790B0' -Wrap }
        $ft.Margin = Thk 0 4 0 0
        [void]$sp.Children.Add($ft)
    }

    $card.Child = $sp
    return $card
}

# ------------------------------------------------------------------
# Pages
# ------------------------------------------------------------------
$script:CurrentPage = 'home'
$NavButtons = @{}
$NavLabels = @{}

function Set-Header([string]$title, [string]$sub) {
    $ui.PageTitle.Text = $title
    $ui.PageSub.Text = $sub
}

function Show-Home([switch]$KeepScroll) {
    $offset = $ui.Body.VerticalOffset
    $focus = Get-BodyFocus
    Reset-Body
    $user = $env:USERNAME
    Set-Header ((T 'HomeTitle') -f $user) (T 'HomeSub')
    $root = New-Object Windows.Controls.StackPanel

    # Hero banner
    $hero = New-Object Windows.Controls.Border
    $hero.CornerRadius = New-Object Windows.CornerRadius(18)
    $hero.Margin = Thk 8 0 8 8
    $hero.Padding = Thk 28 24 28 24
    $grad = New-Object Windows.Media.LinearGradientBrush
    $grad.StartPoint = New-Object Windows.Point(0, 0)
    $grad.EndPoint = New-Object Windows.Point(1, 1)
    $grad.GradientStops.Add((New-Object Windows.Media.GradientStop(([Windows.Media.ColorConverter]::ConvertFromString('#2E3FA8')), 0)))
    $grad.GradientStops.Add((New-Object Windows.Media.GradientStop(([Windows.Media.ColorConverter]::ConvertFromString('#6B2FB8')), 0.6)))
    $grad.GradientStops.Add((New-Object Windows.Media.GradientStop(([Windows.Media.ColorConverter]::ConvertFromString('#0C6FA8')), 1)))
    $hero.Background = $grad
    $hg = New-Object Windows.Controls.DockPanel
    $heroPhoto = Get-AvatarBrush
    if ($heroPhoto) {
        $big = New-Object Windows.Controls.Border
        $big.Width = 88; $big.Height = 88
        $big.CornerRadius = New-Object Windows.CornerRadius(44)
        $big.Background = $heroPhoto
        $big.BorderBrush = Brush '#B3FFFFFF'
        $big.BorderThickness = Thk 3
        $big.VerticalAlignment = 'Center'
        $big.Margin = Thk 20 0 0 0
        $big.FlowDirection = 'LeftToRight'
        $big.Cursor = [Windows.Input.Cursors]::Hand
        $big.ToolTip = T 'ContactNav'
        $big.Add_MouseLeftButtonUp({ Select-Nav 'contact' })
    } else {
        $big = New-Glyph 0xE90F 64 '#33FFFFFF'
    }
    [Windows.Controls.DockPanel]::SetDock($big, 'Right')
    [void]$hg.Children.Add($big)
    $hs = New-Object Windows.Controls.StackPanel
    [void]$hs.Children.Add((New-Text -Text (T 'HeroTag') -Size 12 -Color '#C7D0FF' -Weight SemiBold))
    $ht = New-Text -Text $CreatedBy -Size 24 -Color '#FFFFFF' -Weight Bold
    $ht.Margin = Thk 0 6 0 6
    $ht.FlowDirection = 'LeftToRight'
    $ht.HorizontalAlignment = 'Left'
    [void]$hs.Children.Add($ht)
    [void]$hs.Children.Add((New-Text -Text (T 'HomeSub') -Size 13 -Color '#DCE2FF' -Wrap))
    [void]$hg.Children.Add($hs)
    $hero.Child = $hg
    [void]$root.Children.Add($hero)

    # System info
    [void]$root.Children.Add((New-SectionHeader (T 'ThisPC')))
    $grid = New-Object Windows.Controls.Primitives.UniformGrid
    $grid.Columns = 3
    $s = $script:Sys
    if (((Get-Date) - $script:SysTime).TotalSeconds -gt 60 -and $window.IsLoaded) { Start-SysScan }
    if ($null -eq $s) {
        $l = T 'Loading'
        foreach ($k in @(@(0xE7F8,'#7C9CFF','OS'), @(0xE950,'#A78BFA','CPU'), @(0xE964,'#22D3EE','RAM'), @(0xEDA2,'#38BDF8','Disk'), @(0xE7F4,'#F472B6','GPU'), @(0xE916,'#34D399','Uptime'))) {
            [void]$grid.Children.Add((New-StatTile $k[0] $k[1] (T $k[2]) $l ''))
        }
    } else {
        $no = T 'NotAvailable'
        [void]$grid.Children.Add((New-StatTile 0xE7F8 '#7C9CFF' (T 'OS') $(if ($s.OS) { $s.OS } else { $no }) $s.OSSub))
        [void]$grid.Children.Add((New-StatTile 0xE950 '#A78BFA' (T 'CPU') $(if ($s.CPU) { $s.CPU } else { $no }) $(if ($s.CPU) { (T 'CoresFmt') -f $s.Cores, $s.Threads })))
        if ($s.RAMTotal) {
            $ramPct = 100 * $s.RAMUsed / $s.RAMTotal
            [void]$grid.Children.Add((New-StatTile 0xE964 '#22D3EE' (T 'RAM') ('{0:N0}%' -f $ramPct) ((T 'UsedOf') -f (Format-Size $s.RAMUsed), (Format-Size $s.RAMTotal)) $ramPct))
        } else { [void]$grid.Children.Add((New-StatTile 0xE964 '#22D3EE' (T 'RAM') $no '')) }
        $drive = (T 'Disk') + ' ' + $SystemDir.Substring(0, 2)
        if ($s.DiskTotal) {
            $diskPct = 100 * ($s.DiskTotal - $s.DiskFree) / $s.DiskTotal
            [void]$grid.Children.Add((New-StatTile 0xEDA2 '#38BDF8' $drive ('{0:N0}%' -f $diskPct) ((T 'FreeOf') -f (Format-Size $s.DiskFree), (Format-Size $s.DiskTotal)) $diskPct))
        } else { [void]$grid.Children.Add((New-StatTile 0xEDA2 '#38BDF8' $drive $no '')) }
        [void]$grid.Children.Add((New-StatTile 0xE7F4 '#F472B6' (T 'GPU') $(if ($s.GPU) { $s.GPU } else { $no }) $s.Host))
        $upText = $no
        if ($s.Boot) { $up = (Get-Date) - $s.Boot; $upText = (T 'UptimeFmt') -f $up.Days, $up.Hours, $up.Minutes }
        [void]$grid.Children.Add((New-StatTile 0xE916 '#34D399' (T 'Uptime') $upText ''))
    }
    [void]$root.Children.Add($grid)

    # Quick actions
    [void]$root.Children.Add((New-SectionHeader (T 'QuickActions')))
    $wrap = New-Wrap
    foreach ($lbl in $FeaturedLabels) {
        $tool = $Tools | Where-Object { $_.Label -eq $lbl } | Select-Object -First 1
        if ($tool) { [void]$wrap.Children.Add((New-ToolCard $tool)) }
    }
    [void]$root.Children.Add($wrap)

    # Detailed device specifications
    [void]$root.Children.Add((New-SpecSection))

    # Categories overview
    [void]$root.Children.Add((New-SectionHeader (T 'Categories')))
    $cw = New-Wrap
    foreach ($c in $Categories) {
        $count = @($Tools | Where-Object { $_.Cat -eq $c.Id }).Count
        $btn = New-Object Windows.Controls.Button
        $btn.Style = $window.FindResource('Card')
        $btn.Height = 84
        $btn.Margin = Thk 8
        $btn.Padding = Thk 16 0 16 0
        $btn.Tag = $c.Id
        [Windows.Automation.AutomationProperties]::SetName($btn, (CatName $c))
        $dp = New-Object Windows.Controls.DockPanel
        $dp.VerticalAlignment = 'Center'
        $ch = New-Chip $c.Glyph $c.Color 42
        $ch.Margin = Thk 0 0 14 0
        [Windows.Controls.DockPanel]::SetDock($ch, 'Left')
        [void]$dp.Children.Add($ch)
        $arrow = New-Glyph 0xE76C 12 '#8790B0'
        if ($script:Lang -eq 'ar') { $arrow.Text = [string][char]0xE76B }
        [Windows.Controls.DockPanel]::SetDock($arrow, 'Right')
        [void]$dp.Children.Add($arrow)
        $st = New-Object Windows.Controls.StackPanel
        $st.VerticalAlignment = 'Center'
        [void]$st.Children.Add((New-Text -Text (CatName $c) -Size 14 -Color '#F2F4FB' -Weight SemiBold -Trim))
        [void]$st.Children.Add((New-Text -Text ((T 'ToolCount') -f $count) -Size 12 -Color '#8790B0'))
        [void]$dp.Children.Add($st)
        $btn.Content = $dp
        $btn.Add_Click({ Select-Nav $this.Tag })
        [void]$cw.Children.Add($btn)
    }
    [void]$root.Children.Add($cw)

    $ui.Body.Content = $root
    if ($KeepScroll) { $ui.Body.UpdateLayout(); $ui.Body.ScrollToVerticalOffset($offset); Restore-BodyFocus $focus } else { $ui.Body.ScrollToTop() }
}

function Show-Category([string]$id, [switch]$KeepScroll) {
    $offset = $ui.Body.VerticalOffset
    $focus = Get-BodyFocus
    Reset-Body
    $c = $CatMap[$id]
    $items = @($Tools | Where-Object { $_.Cat -eq $id })
    Set-Header (CatName $c) (Join-Sub (CatSub $c) ((T 'ToolCount') -f $items.Count))
    $root = New-Object Windows.Controls.StackPanel
    if ($id -eq 'drivers') {
        if ($null -eq $script:Drv -and -not $script:DrvBusy) { Start-DriverScan }
        [void]$root.Children.Add((New-DriverPanel))
    }
    if ($id -eq 'apps') { [void]$root.Children.Add((New-AppsPanel)) }
    $currentSec = $null
    $wrap = $null
    foreach ($t in $items) {
        if ($null -eq $wrap -or $t.Sec -ne $currentSec) {
            $currentSec = $t.Sec
            if ($currentSec -and $Sections.ContainsKey($currentSec)) {
                $hdr = New-SectionHeader ($Sections[$currentSec][$script:Lang])
                if ($root.Children.Count -eq 0) { $hdr.Margin = Thk 8 0 8 6 }
                [void]$root.Children.Add($hdr)
            }
            $wrap = New-Wrap
            [void]$root.Children.Add($wrap)
        }
        [void]$wrap.Children.Add((New-ToolCard $t))
    }
    if ($script:Switches.Count -gt 0) { Update-TweakState }
    $ui.Body.Content = $root
    if ($KeepScroll) { $ui.Body.UpdateLayout(); $ui.Body.ScrollToVerticalOffset($offset); Restore-BodyFocus $focus } else { $ui.Body.ScrollToTop() }
}

function Show-Search([string]$q) {
    Reset-Body
    $q = $q.Trim()
    $pat = '*' + [Management.Automation.WildcardPattern]::Escape($q) + '*'
    $hits = @($Tools | Where-Object {
        $_.En -like $pat -or $_.Ar -like $pat -or $_.EnD -like $pat -or $_.ArD -like $pat -or $_.Label -like $pat -or $_.Arg -like $pat
    })
    Set-Header (T 'Results') ((T 'ResultsSub') -f $hits.Count, $q)
    $root = New-Object Windows.Controls.StackPanel
    if ($hits.Count -eq 0) {
        $e = New-Object Windows.Controls.StackPanel
        $e.Margin = Thk 0 80 0 0
        $e.HorizontalAlignment = 'Center'
        [void]$e.Children.Add((New-Glyph 0xE721 42 '#3C4669'))
        $t = New-Text -Text (T 'NoResults') -Size 15 -Color '#8790B0'
        $t.Margin = Thk 0 16 0 0
        $t.HorizontalAlignment = 'Center'
        [void]$e.Children.Add($t)
        [void]$root.Children.Add($e)
    } else {
        $wrap = New-Wrap
        foreach ($t in $hits) { [void]$wrap.Children.Add((New-ToolCard $t)) }
        [void]$root.Children.Add($wrap)
        if ($script:Switches.Count -gt 0) { Update-TweakState }
    }
    $ui.Body.Content = $root
    $ui.Body.ScrollToTop()
}

# ------------------------------------------------------------------
# Undo & activity
# ------------------------------------------------------------------
function Format-When([string]$time) {
    $d = [datetime]::MinValue
    $inv = [Globalization.CultureInfo]::InvariantCulture
    if (-not [datetime]::TryParse($time, $inv, [Globalization.DateTimeStyles]::None, [ref]$d)) { return $time }
    $day = $d.ToString('yyyy-MM-dd', $inv)
    if ($d.Date -eq (Get-Date).Date) { $day = T 'Today' }
    if ($d.Date -eq (Get-Date).Date.AddDays(-1)) { $day = T 'Yesterday' }
    return ($day + '  ' + $d.ToString('HH:mm', $inv))
}
function Format-Duration([int]$seconds) {
    if ($seconds -le 0) { return '' }
    if ($seconds -lt 90) { return ((T 'Seconds') -f $seconds) }
    return ((T 'Minutes') -f [Math]::Round($seconds / 60))
}
function New-ActivityChip([string]$label) {
    if ($label -eq 'take_ownership') { $label = 'context_menu_mgr' }
    $tool = Get-ToolByLabel $label
    $glyph = 0xE90F; $color = '#7C9CFF'
    if ($tool -and $CatMap[$tool.Cat]) { $glyph = $CatMap[$tool.Cat].Glyph; $color = $CatMap[$tool.Cat].Color }
    $chip = New-Chip $glyph $color 36
    $chip.Margin = Thk 0 0 14 0
    $chip.VerticalAlignment = 'Center'
    [Windows.Controls.DockPanel]::SetDock($chip, 'Left')
    return $chip
}
# One card that holds a list of rows
function New-ListCard($rows) {
    $card = New-Object Windows.Controls.Border
    $card.CornerRadius = New-Object Windows.CornerRadius(14)
    $card.Background = Brush '#141A2C'
    $card.BorderBrush = Brush '#20273F'
    $card.BorderThickness = Thk 1
    $card.Padding = Thk 18 4 18 4
    $card.Margin = Thk 8 2 8 8
    $sp = New-Object Windows.Controls.StackPanel
    foreach ($row in $rows) {
        if ($sp.Children.Count -gt 0) {
            $line = New-Object Windows.Controls.Border
            $line.Height = 1
            $line.Background = Brush '#20273F'
            [void]$sp.Children.Add($line)
        }
        $row.Margin = Thk 0 12 0 12
        [void]$sp.Children.Add($row)
    }
    $card.Child = $sp
    return $card
}
function New-EmptyCard([int]$glyph, [string]$title, [string]$sub) {
    $row = New-Object Windows.Controls.DockPanel
    $chip = New-Chip $glyph '#7C9CFF' 40
    $chip.Margin = Thk 0 0 14 0
    [Windows.Controls.DockPanel]::SetDock($chip, 'Left')
    [void]$row.Children.Add($chip)
    $st = New-Object Windows.Controls.StackPanel
    $st.VerticalAlignment = 'Center'
    [void]$st.Children.Add((New-Text -Text $title -Size 14 -Color '#F2F4FB' -Weight SemiBold))
    [void]$st.Children.Add((New-Text -Text $sub -Size 12.5 -Color '#8790B0' -Wrap))
    [void]$row.Children.Add($st)
    return (New-ListCard @($row))
}
# Two entries of the same tool look alike without this: which DNS, which drive, which apps
function Get-ChangeDetail($entry) {
    $apps = @($entry.Items | Where-Object { $_.Type -eq 'app' } | ForEach-Object { [string]$_.Title })
    if ($apps.Count -gt 0) { return ($apps -join ', ') }
    if ([string]$entry.Title -match ':|^Write protection of ') { return [string]$entry.Title }
    return ''
}
function New-ChangeRow($entry) {
    $name = Get-ChangeName $entry
    $detail = Get-ChangeDetail $entry
    $row = New-Object Windows.Controls.DockPanel
    [void]$row.Children.Add((New-ActivityChip $entry.Tool))
    $text = T 'PutBack'
    if ($script:UndoBusy.ContainsKey([string]$entry.Id)) { $text = T 'PuttingBack' }
    $btn = New-PillButton 0xE7A7 $text { Start-Undo $this.Tag } ($script:UndoBusy.Count -eq 0)
    $btn.Tag = $entry
    $btn.Height = 36
    $btn.Background = Brush '#262E4A'
    $btn.VerticalAlignment = 'Center'
    $btn.Margin = Thk 14 0 0 0
    [Windows.Automation.AutomationProperties]::SetName($btn, (((T 'PutBackName') -f $name), $detail, (Format-When $entry.Time) | Where-Object { $_ }) -join ', ')
    [Windows.Controls.DockPanel]::SetDock($btn, 'Right')
    [void]$row.Children.Add($btn)
    $st = New-Object Windows.Controls.StackPanel
    $st.VerticalAlignment = 'Center'
    [void]$st.Children.Add((New-Text -Text $name -Size 14 -Color '#F2F4FB' -Weight SemiBold -Trim))
    if ($detail) {
        $what = New-Text -Text $detail -Size 12.3 -Color '#C9CFE3' -Trim
        $what.FlowDirection = 'LeftToRight'
        if ($script:Lang -eq 'ar') { $what.HorizontalAlignment = 'Left' }
        $what.Margin = Thk 0 2 0 0
        [void]$st.Children.Add($what)
    }
    $items = @($entry.Items)
    $count = T 'ItemsOne'
    if ($items.Count -ne 1) { $count = (T 'ItemsMany') -f $items.Count }
    $sub = New-Text -Text ((Format-When $entry.Time) + '   ' + [char]0x00B7 + '   ' + $count) -Size 12.3 -Color '#8790B0' -Trim
    $sub.Margin = Thk 0 2 0 0
    [void]$st.Children.Add($sub)
    [void]$row.Children.Add($st)
    $row.ToolTip = (@($items | ForEach-Object { Get-WrtpItemText $_ }) -join "`n")
    return $row
}
function New-HistoryRow($h) {
    $row = New-Object Windows.Controls.DockPanel
    [void]$row.Children.Add((New-ActivityChip $h.Tool))
    $look = $ResultLook[[string]$h.Result]
    if (-not $look) { $look = $ResultLook['closed'] }
    $badge = New-Badge (T $look.Key) $look.Color
    $badge.VerticalAlignment = 'Center'
    $badge.Margin = Thk 14 0 0 0
    [Windows.Controls.DockPanel]::SetDock($badge, 'Right')
    [void]$row.Children.Add($badge)
    $st = New-Object Windows.Controls.StackPanel
    $st.VerticalAlignment = 'Center'
    [void]$st.Children.Add((New-Text -Text (Get-ShownName $h) -Size 13.5 -Color '#E6E9F5' -Trim))
    $when = Format-When $h.Time
    $took = Format-Duration $h.Seconds
    if ($took) { $when += '   ' + [char]0x00B7 + '   ' + $took }
    $sub = New-Text -Text $when -Size 12 -Color '#8790B0' -Trim
    $sub.Margin = Thk 0 2 0 0
    [void]$st.Children.Add($sub)
    [void]$row.Children.Add($st)
    return $row
}
function Show-Activity([switch]$KeepScroll) {
    $offset = $ui.Body.VerticalOffset
    $focus = Get-BodyFocus
    Reset-Body
    Set-Header (T 'ActivityNav') (T 'ActivitySub')
    $root = New-Object Windows.Controls.StackPanel

    $h = New-SectionHeader (T 'ChangesTitle')
    $h.Margin = Thk 8 0 8 6
    [void]$root.Children.Add($h)
    $changes = @(Get-WrtpChanges)    # first: reading sets a damaged list aside
    [array]::Reverse($changes)
    $damaged = @(Get-WrtpDamagedLists | Where-Object { [IO.Path]::GetFileName($_) -like 'changes*' })
    if ($damaged.Count -gt 0) {
        $warn = New-Text -Text ((T 'ListDamaged') -f $damaged[-1]) -Size 12.5 -Color '#FBBF24' -Wrap
        $warn.Margin = Thk 8 0 8 10
        [void]$root.Children.Add($warn)
    }
    if ($changes.Count -eq 0) { [void]$root.Children.Add((New-EmptyCard 0xE7A7 (T 'ChangesEmpty') (T 'ChangesEmptySub'))) }
    else { [void]$root.Children.Add((New-ListCard @($changes | ForEach-Object { New-ChangeRow $_ }))) }

    [void]$root.Children.Add((New-SectionHeader (T 'HistoryTitle')))
    $runs = @(Get-WrtpHistory)
    [array]::Reverse($runs)
    if ($runs.Count -eq 0) { [void]$root.Children.Add((New-EmptyCard 0xE81C (T 'HistoryEmpty') (T 'HistoryEmptySub'))) }
    else { [void]$root.Children.Add((New-ListCard @($runs | ForEach-Object { New-HistoryRow $_ }))) }

    $ui.Body.Content = $root
    if ($KeepScroll) { $ui.Body.UpdateLayout(); $ui.Body.ScrollToVerticalOffset($offset); Restore-BodyFocus $focus } else { $ui.Body.ScrollToTop() }
}

function New-BrandChip($c, [double]$size) {
    $b = New-Object Windows.Controls.Border
    $b.Width = $size; $b.Height = $size
    $b.CornerRadius = New-Object Windows.CornerRadius(12)
    $b.Background = Brush (Alpha $c.Color '2E')
    if ($c.Letter) {
        $t = New-Text -Text $c.Letter -Size ($size * 0.42) -Color $c.Color -Weight Bold
        $t.FlowDirection = 'LeftToRight'
        $t.HorizontalAlignment = 'Center'; $t.VerticalAlignment = 'Center'
        $b.Child = $t
    } else {
        $b.Child = New-Glyph $c.Glyph ($size * 0.45) $c.Color
    }
    return $b
}

function Open-Link([string]$url) {
    if ($url -notmatch '^(https?://|mailto:|tel:)') { $url = 'https://' + $url }
    if ($Preview) { Set-Status (T 'PreviewOnly') 'info'; return }
    try { Open-WrtpLink $url; Set-Status ((T 'Opened') -f $url) 'info' } catch { Set-Status $_.Exception.Message 'error' }
}

# Loads assets\avatar.jpg once; returns $null when the file is missing or unreadable
$script:AvatarBrush = $null
function Get-AvatarBrush {
    if ($null -ne $script:AvatarBrush) { return $script:AvatarBrush }
    if (-not (Test-Path -LiteralPath $AvatarPath)) { return $null }
    try {
        $bmp = New-Object Windows.Media.Imaging.BitmapImage
        $bmp.BeginInit()
        $bmp.CacheOption = 'OnLoad'
        $bmp.DecodePixelWidth = 192
        $bmp.UriSource = New-Object Uri($AvatarPath)
        $bmp.EndInit()
        $brush = New-Object Windows.Media.ImageBrush($bmp)
        $brush.Stretch = 'UniformToFill'
        if ($brush.CanFreeze) { $brush.Freeze() }
        $script:AvatarBrush = $brush
        return $brush
    } catch { return $null }
}

function Show-Contact {
    Reset-Body
    Set-Header (T 'ContactTitle') (T 'ContactSub')
    $root = New-Object Windows.Controls.StackPanel

    # profile card
    $card = New-Object Windows.Controls.Border
    $card.CornerRadius = New-Object Windows.CornerRadius(18)
    $card.Margin = Thk 8 0 8 8
    $card.Padding = Thk 26 22 26 22
    $grad = New-Object Windows.Media.LinearGradientBrush
    $grad.StartPoint = New-Object Windows.Point(0, 0)
    $grad.EndPoint = New-Object Windows.Point(1, 1)
    $grad.GradientStops.Add((New-Object Windows.Media.GradientStop(([Windows.Media.ColorConverter]::ConvertFromString('#2E3FA8')), 0)))
    $grad.GradientStops.Add((New-Object Windows.Media.GradientStop(([Windows.Media.ColorConverter]::ConvertFromString('#6B2FB8')), 1)))
    $card.Background = $grad
    $dp = New-Object Windows.Controls.DockPanel
    $av = New-Object Windows.Controls.Border
    $av.Width = 96; $av.Height = 96
    $av.CornerRadius = New-Object Windows.CornerRadius(48)
    $av.Background = Brush '#33FFFFFF'
    $av.BorderBrush = Brush '#99FFFFFF'
    $av.BorderThickness = Thk 3
    $av.Margin = Thk 0 0 22 0
    $av.FlowDirection = 'LeftToRight'
    $photo = Get-AvatarBrush
    if ($photo) {
        $av.Background = $photo
    } else {
        $ini = New-Text -Text 'KS' -Size 30 -Color '#FFFFFF' -Weight Bold
        $ini.HorizontalAlignment = 'Center'; $ini.VerticalAlignment = 'Center'
        $av.Child = $ini
    }
    [Windows.Controls.DockPanel]::SetDock($av, 'Left')
    [void]$dp.Children.Add($av)
    $sp = New-Object Windows.Controls.StackPanel
    $sp.VerticalAlignment = 'Center'
    [void]$sp.Children.Add((New-Text -Text 'Created By' -Size 12 -Color '#C7D0FF' -Weight SemiBold))
    $nm = New-Text -Text 'Eng / Khaled Shahien' -Size 24 -Color '#FFFFFF' -Weight Bold
    $nm.FlowDirection = 'LeftToRight'
    $nm.HorizontalAlignment = 'Left'
    $nm.Margin = Thk 0 4 0 4
    [void]$sp.Children.Add($nm)
    [void]$sp.Children.Add((New-Text -Text (T 'Developer') -Size 13 -Color '#DCE2FF'))
    [void]$dp.Children.Add($sp)
    $card.Child = $dp
    [void]$root.Children.Add($card)

    $active = @($Contacts | Where-Object { $_.Url -and $_.Url.Trim().Length -gt 0 })
    if ($active.Count -eq 0) {
        $e = New-Text -Text (T 'ContactEmpty') -Size 14 -Color '#8790B0'
        $e.Margin = Thk 8 24 8 0
        [void]$root.Children.Add($e)
    } else {
        [void]$root.Children.Add((New-SectionHeader (T 'ContactHint')))
        $wrap = New-Wrap
        foreach ($c in $active) {
            $btn = New-Object Windows.Controls.Button
            $btn.Style = $window.FindResource('Card')
            $btn.Height = 84
            $btn.Margin = Thk 8
            $btn.Padding = Thk 16 0 16 0
            $btn.Tag = $c.Url
            $btn.ToolTip = $c.Url
            [Windows.Automation.AutomationProperties]::SetName($btn, $c.Name)
            $row = New-Object Windows.Controls.DockPanel
            $row.VerticalAlignment = 'Center'
            $chip = New-BrandChip $c 44
            $chip.Margin = Thk 0 0 14 0
            [Windows.Controls.DockPanel]::SetDock($chip, 'Left')
            [void]$row.Children.Add($chip)
            $arrow = New-Glyph 0xE8A7 13 '#8790B0'
            [Windows.Controls.DockPanel]::SetDock($arrow, 'Right')
            [void]$row.Children.Add($arrow)
            $st = New-Object Windows.Controls.StackPanel
            $st.VerticalAlignment = 'Center'
            [void]$st.Children.Add((New-Text -Text $c.Name -Size 14.5 -Color '#F2F4FB' -Weight SemiBold))
            if ($c.Display) { $shown = $c.Display } else { $shown = ($c.Url -replace '^(https?://(www\.)?|mailto:)', '').TrimEnd('/') }
            $u = New-Text -Text $shown -Size 12 -Color '#8790B0' -Trim
            $u.FlowDirection = 'LeftToRight'
            $u.HorizontalAlignment = 'Left'
            [void]$st.Children.Add($u)
            [void]$row.Children.Add($st)
            $btn.Content = $row
            $btn.Add_Click({ Open-Link $this.Tag })
            [void]$wrap.Children.Add($btn)
        }
        [void]$root.Children.Add($wrap)
    }
    $ui.Body.Content = $root
    $ui.Body.ScrollToTop()
}

function Show-Page([string]$id) {
    $script:CurrentPage = $id
    if ($ui.SearchBox.Text.Length -gt 0) { $script:SuppressSearch = $true; $ui.SearchBox.Text = ''; $script:SuppressSearch = $false }
    if ($id -eq 'home') { Show-Home } elseif ($id -eq 'contact') { Show-Contact } elseif ($id -eq 'activity') { Show-Activity } else { Show-Category $id }
}

$script:Navigating = $false
function Select-Nav([string]$id) {
    $script:Navigating = $true
    try { $NavButtons[$id].IsChecked = $true } finally { $script:Navigating = $false }
    $NavButtons[$id].BringIntoView()
    Show-Page $id
}

function Update-View {
    $q = $ui.SearchBox.Text
    if ($q -and $q.Trim().Length -gt 0) { Show-Search $q }
    elseif ($script:CurrentPage -eq 'home') { Show-Home }
    elseif ($script:CurrentPage -eq 'contact') { Show-Contact }
    elseif ($script:CurrentPage -eq 'activity') { Show-Activity }
    else { Show-Category $script:CurrentPage }
}

# ------------------------------------------------------------------
# Sidebar navigation
# ------------------------------------------------------------------
function Add-NavItem([string]$id, [int]$glyph, [string]$color) {
    $rb = New-Object Windows.Controls.RadioButton
    $rb.Style = $window.FindResource('NavItem')
    $rb.GroupName = 'nav'
    $rb.Tag = $id
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Orientation = 'Horizontal'
    $g = New-Glyph $glyph 15 $color
    $g.Margin = Thk 0 0 12 0
    [void]$sp.Children.Add($g)
    $lbl = New-Object Windows.Controls.TextBlock
    $lbl.VerticalAlignment = 'Center'
    [void]$sp.Children.Add($lbl)
    $rb.Content = $sp
    # "Checked" is there for a screen reader, which picks a page without a click
    $rb.Add_Checked({ if ($script:Navigating -or $script:CurrentPage -eq $this.Tag) { return }; Show-Page $this.Tag })
    $rb.Add_Click({ if ($ui.SearchBox.Text.Length -gt 0) { Show-Page $this.Tag } else { $ui.Body.ScrollToTop() } })
    [void]$ui.SideNav.Children.Add($rb)
    $NavButtons[$id] = $rb
    $NavLabels[$id] = $lbl
}

Add-NavItem 'home' 0xE80F '#C7D0FF'
Add-NavItem 'activity' 0xE7A7 '#34D399'
foreach ($c in $Categories) { Add-NavItem $c.Id $c.Glyph $c.Color }
Add-NavItem 'contact' 0xE77B '#8EA6FF'

# ------------------------------------------------------------------
# Language
# ------------------------------------------------------------------
function Set-WindowLanguage {
    if ($script:Lang -eq 'ar') {
        $window.FlowDirection = 'RightToLeft'
        $window.FontFamily = New-Object Windows.Media.FontFamily 'Segoe UI'
    } else {
        $window.FlowDirection = 'LeftToRight'
        $window.FontFamily = New-Object Windows.Media.FontFamily 'Segoe UI Variable Text, Segoe UI'
    }
    $ui.LogoSub.Text = T 'AppSub'
    $ui.BtnRestoreText.Text = T 'RestorePoint'
    $ui.BtnLangText.Text = T 'Language'
    $ui.BtnConsoleText.Text = T 'Console'
    $ui.CreditLabel.Text = T 'CreatedLabel'
    $ui.CreditName.Text = T 'CreatedName'
    $ui.ContactLink.Text = T 'SideContact'
    $NavLabels['contact'].Text = T 'ContactNav'
    $ui.SearchHint.Text = T 'SearchHint'
    $ui.StatusRight.Text = ('v' + $Version + ' GUI Edition  ·  ' + $CreatedBy)
    $NavLabels['home'].Text = T 'Home'
    $NavLabels['activity'].Text = T 'ActivityNav'
    foreach ($c in $Categories) { $NavLabels[$c.Id].Text = CatName $c }
    # What a screen reader says for the parts that show only an icon or a picture with text
    $names = @{
        BtnRestore = T 'RestorePoint'; BtnLang = T 'Language'; BtnConsole = T 'Console'; SearchBox = T 'SearchHint'
        BtnMin = T 'Minimize'; BtnMax = T 'Maximize'; BtnClose = T 'Close'
    }
    foreach ($n in $names.Keys) { [Windows.Automation.AutomationProperties]::SetName($ui[$n], $names[$n]) }
    foreach ($n in $NavButtons.Keys) { [Windows.Automation.AutomationProperties]::SetName($NavButtons[$n], $NavLabels[$n].Text) }
    foreach ($n in 'BtnMin', 'BtnMax', 'BtnClose') { $ui[$n].ToolTip = $names[$n] }
    if ($Preview) { Set-Status (T 'Preview') 'info' } else { Set-Status (T 'Ready') 'ok' }
    Update-View
}

# ------------------------------------------------------------------
# Events
# ------------------------------------------------------------------
$script:SuppressSearch = $false
$ui.SearchBox.Add_TextChanged({
    if ($ui.SearchBox.Text.Length -gt 0) { $ui.SearchHint.Visibility = 'Collapsed' } else { $ui.SearchHint.Visibility = 'Visible' }
    if ($script:SuppressSearch) { return }
    Update-View
})

$ui.BtnLang.Add_Click({
    if ($script:Lang -eq 'ar') { $script:Lang = 'en' } else { $script:Lang = 'ar' }
    Save-Settings
    Set-WindowLanguage
})
$ui.CreditCard.Add_MouseLeftButtonUp({ Select-Nav 'contact' })
$sideBrush = Get-AvatarBrush
if ($sideBrush) {
    $ui.SideAvatar.Background = $sideBrush
    $ui.SideAvatarText.Visibility = 'Collapsed'
}
$ui.BtnRestore.Add_Click({ Start-Tool $RestoreTool })
$ui.BtnConsole.Add_Click({
    if ($Preview) { Set-Status (T 'PreviewOnly') 'info'; return }
    if (Test-Path -LiteralPath $BatPath) { [void](Start-ToolProcess $CmdPath ('/c ""' + $BatPath + '""')) } else { Set-Status (T 'Missing') 'error' }
})

$ui.DlgYes.Add_Click({ Resolve-Confirm })
$ui.DlgNo.Add_Click({ Hide-Confirm })
$ui.DlgRestore.Add_Click({ Resolve-Confirm -PointFirst })

$ui.BtnMin.Add_Click({ $window.WindowState = 'Minimized' })
$ui.BtnMax.Add_Click({
    if ($window.WindowState -eq 'Maximized') { $window.WindowState = 'Normal' } else { $window.WindowState = 'Maximized' }
})
$ui.BtnClose.Add_Click({ $window.Close() })
$script:CloseNow = $false
function Show-CloseQuestion([string]$about, [string]$text) {
    $script:PendingTool = $null
    $script:PendingAction = { $script:CloseNow = $true; $window.Close() }
    Show-Question (T 'CloseTitle') $about $text (T 'CloseHint') 0xE946 '#7C9CFF' 1 (T 'CloseYes') $false
}
$window.Add_Closing({
    param($s, $e)
    if ($script:CloseNow) { return }
    $writing = @($script:Jobs | Where-Object { $_.Changing })
    if ($writing.Count -gt 0) {
        $e.Cancel = $true
        # A change takes seconds. One that hangs must not keep the window open for ever.
        if (((Get-Date) - ($writing | Sort-Object Start | Select-Object -First 1).Start).TotalSeconds -lt 60) { Set-Status (T 'WaitBusy') 'warn'; return }
        Show-CloseQuestion '' (T 'CloseStuck')
    } elseif ($script:Runs.Count -gt 0) {
        $e.Cancel = $true
        Show-CloseQuestion (@($script:Runs | ForEach-Object { Get-ShownName $_.Tool }) -join ', ') (T 'CloseRunning')
    }
})
$window.Dispatcher.Add_UnhandledException({
    param($s, $e)
    # Something small that goes wrong in one click must not close the window while tools are running
    $e.Handled = $true
    Set-Status $e.Exception.GetBaseException().Message 'error'
})
$window.Add_Closed({
    $WorkTimer.Stop()
    foreach ($j in $script:Jobs) { try { [void]$j.PS.BeginStop($null, $null) } catch { } }
    if ($script:SpecTimer) { $script:SpecTimer.Stop() }
    if ($script:SpecPS) { try { [void]$script:SpecPS.BeginStop($null, $null) } catch { } }
    if ($script:DrvTimer) { $script:DrvTimer.Stop() }
    if ($script:DrvPS) { try { [void]$script:DrvPS.BeginStop($null, $null) } catch { } }
})
$window.Add_StateChanged({
    if ($window.WindowState -eq 'Maximized') {
        $ui.RootBorder.Margin = Thk 7
        $ui.BtnMax.Content = [string][char]0xE923
    } else {
        $ui.RootBorder.Margin = Thk 0
        $ui.BtnMax.Content = [string][char]0xE922
    }
})

$window.Add_PreviewKeyDown({
    param($s, $e)
    $ctrl = ([Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Control) -ne 0
    if ($ctrl -and $e.Key -eq 'F' -and $ui.Overlay.Visibility -ne 'Visible') { $ui.SearchBox.Focus() | Out-Null; $ui.SearchBox.SelectAll(); $e.Handled = $true; return }
    if ($e.Key -eq 'Escape') {
        if ($ui.Overlay.Visibility -eq 'Visible') { Hide-Confirm; $e.Handled = $true }
        elseif ($ui.SearchBox.Text.Length -gt 0) { $ui.SearchBox.Text = ''; $e.Handled = $true }
    }
})

$ui.Body.Add_SizeChanged({ Update-ItemWidth })
# A window larger than the screen would hide its buttons
$area = [Windows.SystemParameters]::WorkArea
$window.MinWidth = [Math]::Min($window.MinWidth, $area.Width)
$window.MinHeight = [Math]::Min($window.MinHeight, $area.Height)
$window.Width = [Math]::Max($window.MinWidth, [Math]::Min($window.Width, $area.Width))
$window.Height = [Math]::Max($window.MinHeight, [Math]::Min($window.Height, $area.Height))

$window.Add_ContentRendered({
    Start-OldTaskRepair
    Start-SpecScan
    Start-DriverScan
    Start-SysScan
})

# ------------------------------------------------------------------
# Start
# ------------------------------------------------------------------
try {
    $script:CurrentPage = 'home'
    $NavButtons['home'].IsChecked = $true
    Set-WindowLanguage
    if ($Load) { return }
    [void]$window.ShowDialog()
} catch {
    [System.Windows.MessageBox]::Show("WinRTP GUI failed to start:`n`n" + $_.Exception.Message, 'WinRTP', 'OK', 'Error') | Out-Null
}
