param(
    [switch]$ValidateOnly,
    [switch]$StartMinimized
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

$enginePath = Join-Path $PSScriptRoot 'GameHub.Engine.ps1'
. $enginePath

$script:AppRoot = if ((Split-Path -Leaf $PSScriptRoot) -eq 'src') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot }

$xamlPath = Join-Path $PSScriptRoot 'GameHub.xaml'
if (-not (Test-Path -LiteralPath $xamlPath)) {
    throw "Fichier XAML introuvable : $xamlPath"
}

[xml]$xaml = Get-Content -LiteralPath $xamlPath -Raw -Encoding UTF8
$xamlReader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($xamlReader)

$appIcoPath = Join-Path $script:AppRoot 'assets\app_icon.ico'
if (Test-Path -LiteralPath $appIcoPath) {
    try {
        $window.Icon = [System.Windows.Media.Imaging.BitmapFrame]::Create([System.Uri]::new($appIcoPath))
    } catch {}
}

if ($ValidateOnly) {
    $games = @(Get-GamesLibrary)
    $launchers = @(Get-LaunchersLibrary)
    Write-Output ("XAML_AND_HUB_VALIDATED_OK | GamesFound={0} | LaunchersFound={1}" -f $games.Count, $launchers.Count)
    exit 0
}

$script:CrashLogPath = Join-Path $script:DataDir 'crash.log'
function Write-HubCrashLog {
    param([string]$Message)
    try {
        $stamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
        [IO.File]::AppendAllText($script:CrashLogPath, "[$stamp] $Message`r`n`r`n", [Text.UTF8Encoding]::new($false))
    } catch {}
}

$window.Dispatcher.Add_UnhandledException({
    param($sender, $e)
    Write-HubCrashLog "WPF Dispatcher Exception: $($e.Exception.Message)`r`n$($e.Exception.StackTrace)"
    $e.Handled = $true
})

$sync = [hashtable]::Synchronized(@{
    Window                = $window
    EnginePath            = $enginePath
    OuterShell            = $window.FindName('OuterShell')
    AppLogoImg            = $window.FindName('AppLogoImg')
    LaunchOverlay         = $window.FindName('LaunchOverlay')
    ImgLaunchIcon         = $window.FindName('ImgLaunchIcon')
    TxtLaunchGameTitle    = $window.FindName('TxtLaunchGameTitle')
    TxtLaunchStatus       = $window.FindName('TxtLaunchStatus')
    BgHost                = $window.FindName('BgHost')
    BgImageBack           = $window.FindName('BgImageBack')
    BgImageFront          = $window.FindName('BgImageFront')
    HeroPanBack           = $window.FindName('HeroPanBack')
    HeroKenBurnsScale     = $window.FindName('HeroKenBurnsScale')
    BgVideoFront          = $window.FindName('BgVideoFront')
    BtnMenuBackupSave     = $window.FindName('BtnMenuBackupSave')
    BtnAddVideoPool       = $window.FindName('BtnAddVideoPool')
    TxtVideoPoolCount     = $window.FindName('TxtVideoPoolCount')
    IcVideoPool           = $window.FindName('IcVideoPool')
    TxtSaveLastBackup     = $window.FindName('TxtSaveLastBackup')
    TxtSaveFolderPath     = $window.FindName('TxtSaveFolderPath')
    BtnPickSaveFolder     = $window.FindName('BtnPickSaveFolder')
    BtnBackupSaveNow      = $window.FindName('BtnBackupSaveNow')
    BtnOpenBackupsDir     = $window.FindName('BtnOpenBackupsDir')
    ChkAutoBackupSave     = $window.FindName('ChkAutoBackupSave')
    LastRandomVideo       = @{}
    ActiveVideoPath       = ''
    HeroKenBurnsBack      = $window.FindName('HeroKenBurnsBack')
    HeroParallaxBack      = $window.FindName('HeroParallaxBack')
    HeroParallax          = $window.FindName('HeroParallax')
    VideoParallax         = $window.FindName('VideoParallax')
    BtnToggleShowcase     = $window.FindName('BtnToggleShowcase')
    ShowcaseOverlay       = $window.FindName('ShowcaseOverlay')
    TxtShowcaseClock      = $window.FindName('TxtShowcaseClock')
    TxtShowcaseDate       = $window.FindName('TxtShowcaseDate')
    TxtShowcasePlatform   = $window.FindName('TxtShowcasePlatform')
    TxtShowcaseTitle      = $window.FindName('TxtShowcaseTitle')
    TxtShowcaseMusic      = $window.FindName('TxtShowcaseMusic')
    IntroOverlay          = $window.FindName('IntroOverlay')
    IntroContentScale     = $window.FindName('IntroContentScale')
    ImgIntroLogo          = $window.FindName('ImgIntroLogo')
    IntroLineScale        = $window.FindName('IntroLineScale')
    AccentBrushes         = $null
    AudioFade             = @{ Mode = 'None'; TargetVol = 0.35; PendingPath = '' }
    ParallaxTargetX       = 0.0
    ParallaxTargetY       = 0.0
    ParallaxCurX          = 0.0
    ParallaxCurY          = 0.0
    LastMousePt           = $null
    LastActivityUtc       = [DateTime]::UtcNow
    IsShowcaseActive      = $false
    ShowcaseChrome        = $null
    BtnConsoleSettings    = $window.FindName('BtnConsoleSettings')
    ConsoleSettingsOverlay= $window.FindName('ConsoleSettingsOverlay')
    BtnCloseConsoleSettings=$window.FindName('BtnCloseConsoleSettings')
    BtnCancelConsoleSettings=$window.FindName('BtnCancelConsoleSettings')
    BtnSaveConsoleSettings= $window.FindName('BtnSaveConsoleSettings')
    ChkConsoleHotkey      = $window.FindName('ChkConsoleHotkey')
    ChkKeepInTray         = $window.FindName('ChkKeepInTray')
    ChkStartWithWindows   = $window.FindName('ChkStartWithWindows')
    TxtHotkeyStatus       = $window.FindName('TxtHotkeyStatus')
    BtnRescanDirectNow    = $window.FindName('BtnRescanDirectNow')
    ChkDirectSteam        = $window.FindName('ChkDirectSteam')
    ChkDirectEpic         = $window.FindName('ChkDirectEpic')
    ChkDirectDiskE        = $window.FindName('ChkDirectDiskE')
    ChkAutoHighPerf       = $window.FindName('ChkAutoHighPerf')
    TxtGlobalCloseApps    = $window.FindName('TxtGlobalCloseApps')
    ChkRelaunchClosed     = $window.FindName('ChkRelaunchClosed')
    TxtGamePreLaunchApp   = $window.FindName('TxtGamePreLaunchApp')
    BtnBrowsePreLaunchApp = $window.FindName('BtnBrowsePreLaunchApp')
    BtnClearPreLaunchApp  = $window.FindName('BtnClearPreLaunchApp')
    ChkClosePreAppPost    = $window.FindName('ChkClosePreAppPost')
    ChkRunAsAdmin         = $window.FindName('ChkRunAsAdmin')
    BtnMenuLaunchAdmin    = $window.FindName('BtnMenuLaunchAdmin')
    TxtGameCustomArgs     = $window.FindName('TxtGameCustomArgs')
    CmbGamePowerMode      = $window.FindName('CmbGamePowerMode')
    BtnSaveGameLaunchAction=$window.FindName('BtnSaveGameLaunchAction')
    HotkeyBridge          = $null
    ActivePreLaunchState  = $null
    PersistentTrayIcon    = $null
    BtnMenuNews           = $window.FindName('BtnMenuNews')
    NewsOverlay           = $window.FindName('NewsOverlay')
    TxtNewsTitle          = $window.FindName('TxtNewsTitle')
    TxtNewsSubtitle       = $window.FindName('TxtNewsSubtitle')
    TxtNewsStatus         = $window.FindName('TxtNewsStatus')
    IcNewsItems           = $window.FindName('IcNewsItems')
    BtnCloseNews          = $window.FindName('BtnCloseNews')
    BtnDoneNews           = $window.FindName('BtnDoneNews')
    ChkDiscordRpc         = $window.FindName('ChkDiscordRpc')
    TxtDiscordClientId    = $window.FindName('TxtDiscordClientId')
    CropRuleGrid          = $window.FindName('CropRuleGrid')
    SldHeroZoom           = $window.FindName('SldHeroZoom')
    TxtHeroZoomPct        = $window.FindName('TxtHeroZoomPct')
    BtnAlignTL            = $window.FindName('BtnAlignTL')
    BtnAlignTC            = $window.FindName('BtnAlignTC')
    BtnAlignTR            = $window.FindName('BtnAlignTR')
    BtnAlignCC            = $window.FindName('BtnAlignCC')
    BtnAlignBC            = $window.FindName('BtnAlignBC')
    ChkCropGrid           = $window.FindName('ChkCropGrid')
    CropZoom              = 1.0
    CropUpdating          = $false
    BtnEmulators          = $window.FindName('BtnEmulators')
    BtnCheckUpdate        = $window.FindName('BtnCheckUpdate')
    BtnPerfBoost          = $window.FindName('BtnPerfBoost')
    PerfOverlay           = $window.FindName('PerfOverlay')
    BtnClosePerf          = $window.FindName('BtnClosePerf')
    BtnDonePerf           = $window.FindName('BtnDonePerf')
    BtnRefreshPerfDiag    = $window.FindName('BtnRefreshPerfDiag')
    TxtPerfDisplay        = $window.FindName('TxtPerfDisplay')
    TxtPerfPower          = $window.FindName('TxtPerfPower')
    TxtPerfRam            = $window.FindName('TxtPerfRam')
    TxtPerfDiskE          = $window.FindName('TxtPerfDiskE')
    TxtPerfHeavy          = $window.FindName('TxtPerfHeavy')
    ChkPerfGameBoost      = $window.FindName('ChkPerfGameBoost')
    ChkPerfHighPower      = $window.FindName('ChkPerfHighPower')
    ChkPerfPauseBg        = $window.FindName('ChkPerfPauseBg')
    TxtPerfCloseProcs     = $window.FindName('TxtPerfCloseProcs')
    BtnPerfAddBrowsers    = $window.FindName('BtnPerfAddBrowsers')
    BtnSavePerfSettings   = $window.FindName('BtnSavePerfSettings')
    BtnOpenWinDisplay     = $window.FindName('BtnOpenWinDisplay')
    BtnOpenWinGameMode    = $window.FindName('BtnOpenWinGameMode')
    BtnOpenNvidiaPanel    = $window.FindName('BtnOpenNvidiaPanel')
    TxtUpdateManifestUrl  = $window.FindName('TxtUpdateManifestUrl')
    TxtRomCatalogUrl      = $window.FindName('TxtRomCatalogUrl')
    EmulatorsOverlay      = $window.FindName('EmulatorsOverlay')
    BtnCloseEmulators     = $window.FindName('BtnCloseEmulators')
    BtnDoneEmulators      = $window.FindName('BtnDoneEmulators')
    IcRecommendedEmus     = $window.FindName('IcRecommendedEmus')
    TxtEmuName            = $window.FindName('TxtEmuName')
    TxtEmuExts            = $window.FindName('TxtEmuExts')
    TxtEmuExe             = $window.FindName('TxtEmuExe')
    BtnBrowseEmuExe       = $window.FindName('BtnBrowseEmuExe')
    TxtEmuRomsDir         = $window.FindName('TxtEmuRomsDir')
    BtnBrowseEmuRoms      = $window.FindName('BtnBrowseEmuRoms')
    TxtEmuArgs            = $window.FindName('TxtEmuArgs')
    BtnSaveEmuProfile     = $window.FindName('BtnSaveEmuProfile')
    IcConfiguredEmus      = $window.FindName('IcConfiguredEmus')
    TxtCatalogSearch      = $window.FindName('TxtCatalogSearch')
    BtnLoadCatalog        = $window.FindName('BtnLoadCatalog')
    TxtCatalogStatus      = $window.FindName('TxtCatalogStatus')
    IcCatalogItems        = $window.FindName('IcCatalogItems')
    UpdateOverlay         = $window.FindName('UpdateOverlay')
    TxtUpdateHeader       = $window.FindName('TxtUpdateHeader')
    TxtUpdateVersionLine  = $window.FindName('TxtUpdateVersionLine')
    TxtUpdateStatus       = $window.FindName('TxtUpdateStatus')
    TxtUpdateNotes        = $window.FindName('TxtUpdateNotes')
    BtnCloseUpdate        = $window.FindName('BtnCloseUpdate')
    BtnLaterUpdate        = $window.FindName('BtnLaterUpdate')
    BtnInstallUpdate      = $window.FindName('BtnInstallUpdate')
    EditingEmuId          = ''
    EditingEmuConsole     = ''
    CatalogCache          = @()
    PendingUpdateInfo     = $null
    HeroPan               = $window.FindName('HeroPan')
    BtnNavHome            = $window.FindName('BtnNavHome')
    BtnNavLibrary         = $window.FindName('BtnNavLibrary')
    BtnNavExtractor       = $window.FindName('BtnNavExtractor')
    BtnNavApps            = $window.FindName('BtnNavApps')
    BtnAddGame            = $window.FindName('BtnAddGame')
    BtnAddGameLib         = $window.FindName('BtnAddGameLib')
    IcLaunchers           = $window.FindName('IcLaunchers')
    AudioVizPanel         = $window.FindName('AudioVizPanel')
    BtnMusicPrev          = $window.FindName('BtnMusicPrev')
    BtnPlayPause          = $window.FindName('BtnPlayPause')
    BtnMusicNext          = $window.FindName('BtnMusicNext')
    SldVolume             = $window.FindName('SldVolume')
    TxtVolumePct          = $window.FindName('TxtVolumePct')
    TxtNowPlaying         = $window.FindName('TxtNowPlaying')
    PbMusicLoading        = $window.FindName('PbMusicLoading')
    TxtTrackIndex         = $window.FindName('TxtTrackIndex')
    MusicSeekRow          = $window.FindName('MusicSeekRow')
    SldMusicSeek          = $window.FindName('SldMusicSeek')
    TxtTrackTime          = $window.FindName('TxtTrackTime')
    IsSeekingMusic        = $false
    TxtDiskC              = $window.FindName('TxtDiskC')
    TxtDiskE              = $window.FindName('TxtDiskE')
    PbDiskC               = $window.FindName('PbDiskC')
    PbDiskE               = $window.FindName('PbDiskE')
    TopDragBar            = $window.FindName('TopDragBar')
    TxtSearch             = $window.FindName('TxtSearch')
    TxtSearchPlaceholder  = $window.FindName('TxtSearchPlaceholder')
    GamepadBadge          = $window.FindName('GamepadBadge')
    BtnToggleSfx          = $window.FindName('BtnToggleSfx')
    BtnFilterAll          = $window.FindName('BtnFilterAll')
    BtnFilterFav          = $window.FindName('BtnFilterFav')
    BtnFilterSteam        = $window.FindName('BtnFilterSteam')
    BtnFilterEpic         = $window.FindName('BtnFilterEpic')
    BtnFilterDiskE        = $window.FindName('BtnFilterDiskE')
    BtnFilterManual       = $window.FindName('BtnFilterManual')
    BtnFilterHidden       = $window.FindName('BtnFilterHidden')
    BtnUnhideSelected     = $window.FindName('BtnUnhideSelected')
    BtnSortLibrary        = $window.FindName('BtnSortLibrary')
    BtnMin                = $window.FindName('BtnMin')
    BtnMax                = $window.FindName('BtnMax')
    BtnClose              = $window.FindName('BtnClose')
    PanelHome             = $window.FindName('PanelHome')
    HeroSlide             = $window.FindName('HeroSlide')
    HeroContentPanel      = $window.FindName('HeroContentPanel')
    HeroIcon              = $window.FindName('HeroIcon')
    HeroInitial           = $window.FindName('HeroInitial')
    HeroPlatform          = $window.FindName('HeroPlatform')
    HeroFavBadge          = $window.FindName('HeroFavBadge')
    HeroPlaytimeBadge     = $window.FindName('HeroPlaytimeBadge')
    TxtHeroPlaytime       = $window.FindName('TxtHeroPlaytime')
    HeroPresetToast       = $window.FindName('HeroPresetToast')
    TxtPresetToast        = $window.FindName('TxtPresetToast')
    HeroLogo              = $window.FindName('HeroLogo')
    HeroTitle             = $window.FindName('HeroTitle')
    HeroTagline           = $window.FindName('HeroTagline')
    HeroDashes            = @(
        $window.FindName('HeroDash0'),
        $window.FindName('HeroDash1'),
        $window.FindName('HeroDash2'),
        $window.FindName('HeroDash3'),
        $window.FindName('HeroDash4')
    )
    TxtGamesCount         = $window.FindName('TxtGamesCount')
    TxtLibCount           = $window.FindName('TxtLibCount')
    BtnSeeAllGames        = $window.FindName('BtnSeeAllGames')
    BtnSeeAllRecent       = $window.FindName('BtnSeeAllRecent')
    BtnScrollLeft         = $window.FindName('BtnScrollLeft')
    BtnScrollRight        = $window.FindName('BtnScrollRight')
    BtnRecentLeft         = $window.FindName('BtnRecentLeft')
    BtnRecentRight        = $window.FindName('BtnRecentRight')
    BtnPlay               = $window.FindName('BtnPlay')
    BtnQuickPreset        = $window.FindName('BtnQuickPreset')
    BtnFav                = $window.FindName('BtnFav')
    TxtMenuFav            = $window.FindName('TxtMenuFav')
    BtnOpenGameDir        = $window.FindName('BtnOpenGameDir')
    BtnMenuMusic          = $window.FindName('BtnMenuMusic')
    BtnMore               = $window.FindName('BtnMore')
    MoreActionsPopup      = $window.FindName('MoreActionsPopup')
    BtnMenuCustomize      = $window.FindName('BtnMenuCustomize')
    BtnRefreshGames       = $window.FindName('BtnRefreshGames')
    BtnToggleHideGame     = $window.FindName('BtnToggleHideGame')
    TxtMenuHide           = $window.FindName('TxtMenuHide')
    BtnRemoveGame         = $window.FindName('BtnRemoveGame')
    LstGames              = $window.FindName('LstGames')
    LstRecent             = $window.FindName('LstRecent')
    LstLibraryGrid        = $window.FindName('LstLibraryGrid')
    PanelLibrary          = $window.FindName('PanelLibrary')
    PanelExtractor        = $window.FindName('PanelExtractor')
    PanelApps             = $window.FindName('PanelApps')
    TxtAppsCount          = $window.FindName('TxtAppsCount')
    BtnOpenAppsDest       = $window.FindName('BtnOpenAppsDest')
    BtnRefreshApps        = $window.FindName('BtnRefreshApps')
    BtnLaunchSelectedApp  = $window.FindName('BtnLaunchSelectedApp')
    BtnAppsCatAll         = $window.FindName('BtnAppsCatAll')
    BtnAppsCatComm        = $window.FindName('BtnAppsCatComm')
    BtnAppsCatBrowser     = $window.FindName('BtnAppsCatBrowser')
    BtnAppsCatCreative    = $window.FindName('BtnAppsCatCreative')
    BtnAppsCatMedia       = $window.FindName('BtnAppsCatMedia')
    BtnAppsCatTools       = $window.FindName('BtnAppsCatTools')
    TxtAppsSearch         = $window.FindName('TxtAppsSearch')
    TxtAppsSearchPlaceholder = $window.FindName('TxtAppsSearchPlaceholder')
    LstAppsGrid           = $window.FindName('LstAppsGrid')
    AppsCategory          = 'Tous'
    AppsCatalog           = @()
    BtnScan               = $window.FindName('BtnScan')
    ChkMinSize            = $window.FindName('ChkMinSize')
    TxtDest               = $window.FindName('TxtDest')
    BtnChangeDest         = $window.FindName('BtnChangeDest')
    BtnOpenDest           = $window.FindName('BtnOpenDest')
    LstArchives           = $window.FindName('LstArchives')
    EmptyState            = $window.FindName('EmptyState')
    ChkDeleteSource       = $window.FindName('ChkDeleteSource')
    ChkCreateShortcut     = $window.FindName('ChkCreateShortcut')
    TxtStatus             = $window.FindName('TxtStatus')
    TxtCount              = $window.FindName('TxtCount')
    ProgressBar           = $window.FindName('ProgressBar')
    TxtLog                = $window.FindName('TxtLog')
    BtnAddFolder          = $window.FindName('BtnAddFolder')
    BtnCancel             = $window.FindName('BtnCancel')
    BtnExtract            = $window.FindName('BtnExtract')
    AddGameOverlay        = $window.FindName('AddGameOverlay')
    TxtAddGameName        = $window.FindName('TxtAddGameName')
    TxtAddGamePath        = $window.FindName('TxtAddGamePath')
    TxtAddGameError       = $window.FindName('TxtAddGameError')
    BtnAddBrowseExe       = $window.FindName('BtnAddBrowseExe')
    BtnAddBrowseFolder    = $window.FindName('BtnAddBrowseFolder')
    BtnAddGameConfirm     = $window.FindName('BtnAddGameConfirm')
    BtnAddGameCancel      = $window.FindName('BtnAddGameCancel')
    BtnMenuRename         = $window.FindName('BtnMenuRename')
    RenameOverlay         = $window.FindName('RenameOverlay')
    TxtRenameInput        = $window.FindName('TxtRenameInput')
    TxtRenameError        = $window.FindName('TxtRenameError')
    BtnRenameCancel       = $window.FindName('BtnRenameCancel')
    BtnRenameConfirm      = $window.FindName('BtnRenameConfirm')
    CustomizeOverlay      = $window.FindName('CustomizeOverlay')
    TxtCustTitle          = $window.FindName('TxtCustTitle')
    BtnCloseCustomize     = $window.FindName('BtnCloseCustomize')
    BtnDoneCustomize      = $window.FindName('BtnDoneCustomize')
    TxtPresetName         = $window.FindName('TxtPresetName')
    BtnSavePreset         = $window.FindName('BtnSavePreset')
    IcGamePresets         = $window.FindName('IcGamePresets')
    BtnAddHeroPool        = $window.FindName('BtnAddHeroPool')
    BtnAddCurrentHeroPool = $window.FindName('BtnAddCurrentHeroPool')
    TxtHeroPoolCount      = $window.FindName('TxtHeroPoolCount')
    IcHeroPool            = $window.FindName('IcHeroPool')
    BtnAddMusicPool       = $window.FindName('BtnAddMusicPool')
    BtnAddMusicFolder     = $window.FindName('BtnAddMusicFolder')
    BtnScanMusicPool      = $window.FindName('BtnScanMusicPool')
    TxtMusicPoolCount     = $window.FindName('TxtMusicPoolCount')
    IcMusicPool           = $window.FindName('IcMusicPool')
    ImgPreviewHero        = $window.FindName('ImgPreviewHero')
    ImgPreviewCard        = $window.FindName('ImgPreviewCard')
    BtnBrowseHero         = $window.FindName('BtnBrowseHero')
    BtnBrowseCard         = $window.FindName('BtnBrowseCard')
    BtnCenterHero         = $window.FindName('BtnCenterHero')
    CropCanvas            = $window.FindName('CropCanvas')
    CropPan               = $window.FindName('CropPan')
    TxtSgdbKey            = $window.FindName('TxtSgdbKey')
    BtnSaveSgdbKey        = $window.FindName('BtnSaveSgdbKey')
    BtnGetSgdbKey         = $window.FindName('BtnGetSgdbKey')
    TxtSgdbSearch         = $window.FindName('TxtSgdbSearch')
    BtnSearchSgdb         = $window.FindName('BtnSearchSgdb')
    TxtSgdbStatus         = $window.FindName('TxtSgdbStatus')
    IcSgdbGames           = $window.FindName('IcSgdbGames')
    ChkSgdbAddToPool      = $window.FindName('ChkSgdbAddToPool')
    LblSgdbHeroes         = $window.FindName('LblSgdbHeroes')
    IcSgdbHeroes          = $window.FindName('IcSgdbHeroes')
    LblSgdbCards          = $window.FindName('LblSgdbCards')
    IcSgdbCards           = $window.FindName('IcSgdbCards')
    TxtOfficialSearch     = $window.FindName('TxtOfficialSearch')
    BtnSearchOfficial     = $window.FindName('BtnSearchOfficial')
    BtnUseExeIcon         = $window.FindName('BtnUseExeIcon')
    IcOfficialProposals   = $window.FindName('IcOfficialProposals')
    BtnResetCustom        = $window.FindName('BtnResetCustom')
    Items                 = New-Object 'System.Collections.ObjectModel.ObservableCollection[object]'
    FilteredGames         = New-Object 'System.Collections.ObjectModel.ObservableCollection[object]'
    RecentGames           = New-Object 'System.Collections.ObjectModel.ObservableCollection[object]'
    AllGames              = @()
    OnlyFavorites         = $false
    PlatformFilter        = 'All'
    ShowHidden            = $false
    SortMode              = 'Name'
    CurrentView           = 'Home'
    ExtraFolders          = New-Object 'System.Collections.Generic.List[string]'
    CancelState           = [hashtable]::Synchronized(@{ Requested = $false })
    IsRunning             = $false
    IsMuted               = $false
    SfxDir                = (Join-Path $script:AppRoot 'assets\sfx')
    SfxEnabled            = $true
    InitialLoadDone       = $false
    CurrentMusicPath      = ''
    KnownShortcutSig      = ''
    CropDragging          = $false
    CropStartPoint        = $null
    CropStartOffset       = $null
    CropCurrentOffsetX    = 0.0
    CropCurrentOffsetY    = 0.0
    PlaytimeMap           = @{}
    HiddenSet             = $null
    TrayIcon              = $null
    SessionTimer          = $null
    ActiveSessionGame     = ''
    ActiveSessionStart    = $null
    ActiveSessionExe      = ''
    ActiveSessionSeen     = $false
    LastRandomHero        = @{}
    LastRandomMusic       = @{}
    CurrentHeroObj        = $null
    ActivePresetIdx       = @{}
    BypassPoolOnce        = $false
    PadPrevButtons        = [uint16]0
    PadLastNavUtc         = [DateTime]::MinValue
    ScrollAnim            = @{ Active = $false; SV = $null; Start = 0.0; Distance = 0.0; StartUtc = [DateTime]::UtcNow; Duration = 220 }
})

if ($sync.BgVideoFront) {
    $sync.BgVideoFront.Add_MediaOpened({
        try {
            $fadeV = New-Object System.Windows.Media.Animation.DoubleAnimation
            $fadeV.From = 0.0
            $fadeV.To = 1.0
            $fadeV.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(380))
            $fadeV.FillBehavior = [System.Windows.Media.Animation.FillBehavior]::HoldEnd
            $sync.BgVideoFront.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fadeV)
        } catch {}
    })
    $sync.BgVideoFront.Add_MediaEnded({
        try {
            $sync.BgVideoFront.Position = [TimeSpan]::Zero
            $sync.BgVideoFront.Play()
        } catch {}
    })
    $sync.BgVideoFront.Add_MediaFailed({
        Stop-HeroVideo
    })
}

$sync.LstArchives.ItemsSource = $sync.Items
$sync.LstGames.ItemsSource = $sync.FilteredGames
$sync.LstLibraryGrid.ItemsSource = $sync.FilteredGames
$sync.LstRecent.ItemsSource = $sync.RecentGames

$appPngPath = Join-Path $script:AppRoot 'assets\app_icon.png'
if ($sync.AppLogoImg -and (Test-Path -LiteralPath $appPngPath)) {
    $sync.AppLogoImg.Source = New-FrozenBitmapImage -Path $appPngPath -DecodePixelWidth 64
}

$player = New-Object System.Windows.Media.MediaPlayer
$player.Volume = 0.35
$player.Add_MediaEnded({
    $game = $sync.LstGames.SelectedItem
    if ($null -ne $game -and (Get-Command Get-GameMusicPool -ErrorAction SilentlyContinue)) {
        $pool = @(Get-GameMusicPool -GameItem $game)
        if ($pool.Count -gt 1) {
            Pick-AndPlayRandomGameMusic -GameItem $game -ForcePlay
            return
        }
    }
    $player.Position = [TimeSpan]::Zero
    $player.Play()
})

if (([System.Management.Automation.PSTypeName]'UiSfxEngine').Type) {
    try { [UiSfxEngine]::EnsureSfxFiles($sync.SfxDir) } catch {}
}
function Play-UiSfx {
    param([string]$Kind = 'nav')
    if (-not $sync.SfxEnabled -or -not $sync.InitialLoadDone) { return }
    if (([System.Management.Automation.PSTypeName]'UiSfxEngine').Type) {
        try { [UiSfxEngine]::Play((Join-Path $sync.SfxDir "$Kind.wav")) } catch {}
    }
}

function Get-SafeStringHashSet {
    param($Raw)
    if ($Raw -is [System.Collections.Generic.HashSet[string]]) { return ,$Raw }
    $set = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($x in @($Raw)) {
        if (-not [string]::IsNullOrWhiteSpace([string]$x)) { [void]$set.Add([string]$x) }
    }
    return ,$set
}

$script:ToastTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:ToastTimer.Interval = [TimeSpan]::FromSeconds(2.2)
$script:ToastTimer.Add_Tick({
    $script:ToastTimer.Stop()
    if ($sync.HeroPresetToast) { $sync.HeroPresetToast.Visibility = 'Collapsed' }
})
function Show-PresetToast {
    param([string]$Label)
    if ($null -eq $sync.HeroPresetToast -or $null -eq $sync.TxtPresetToast) { return }
    $sync.TxtPresetToast.Text = "◈ $Label"
    $sync.HeroPresetToast.Visibility = 'Visible'
    $script:ToastTimer.Stop()
    $script:ToastTimer.Start()
}

$script:VizWeights = @(0.25, 0.42, 0.60, 0.80, 0.92, 1.0, 0.86, 0.72, 0.86, 1.0, 0.92, 0.80, 0.60, 0.42, 0.25)
$script:VizPhase = 0.0
$script:VizRng = New-Object System.Random
$vizTimer = New-Object System.Windows.Threading.DispatcherTimer
$vizTimer.Interval = [TimeSpan]::FromMilliseconds(90)
$vizTimer.Add_Tick({
    if ($null -eq $sync.AudioVizPanel) { return }
    $active = (-not $sync.IsMuted) -and (-not [string]::IsNullOrWhiteSpace($sync.CurrentMusicPath)) -and ($sync.SldVolume.Value -gt 0.01)
    $script:VizPhase += 0.45
    $bars = $sync.AudioVizPanel.Children
    for ($i = 0; $i -lt $bars.Count; $i++) {
        $bar = $bars[$i]
        $w = $script:VizWeights[$i % $script:VizWeights.Count]
        if ($active) {
            $wave = 0.45 + 0.55 * [math]::Abs([math]::Sin($script:VizPhase + ($i * 0.55)))
            $jitter = 0.75 + ($script:VizRng.NextDouble() * 0.5)
            $bar.Height = [math]::Max(4.0, [math]::Min(30.0, 4.0 + (24.0 * $w * $wave * $jitter)))
        } else {
            $bar.Height = [math]::Max(4.0, $bar.Height * 0.78)
        }
    }
})
$vizTimer.Start()

function Append-Log {
    param([string]$Message)
    if ($null -eq $sync.TxtLog) { return }
    $timestamp = Get-Date -Format 'HH:mm:ss'
    $sync.TxtLog.AppendText("[$timestamp] $Message`r`n")
    $sync.TxtLog.ScrollToEnd()
}

function Refresh-DiskPills {
    $disks = Get-DiskFreeSummary
    $cFree = $disks['C'].FreeGB
    $cTotal = $disks['C'].TotalGB
    $cUsedPct = if ($cTotal -gt 0) { [math]::Round(100 * ($cTotal - $cFree) / $cTotal) } else { 0 }
    $cColor = if ($cUsedPct -ge 85) { '#EF4444' } elseif ($cUsedPct -ge 70) { '#F59E0B' } else { '#3B82F6' }
    $sync.TxtDiskC.Text = "C: $cFree Go libres / $cTotal Go"
    $sync.PbDiskC.Value = $cUsedPct
    $sync.PbDiskC.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($cColor)

    if ($disks['E'].Ready) {
        $eFree = $disks['E'].FreeGB
        $eTotal = $disks['E'].TotalGB
        $eUsedPct = if ($eTotal -gt 0) { [math]::Round(100 * ($eTotal - $eFree) / $eTotal) } else { 0 }
        $eColor = if ($eUsedPct -ge 85) { '#EF4444' } elseif ($eUsedPct -ge 70) { '#F59E0B' } else { '#22C55E' }
        $sync.TxtDiskE.Text = "E: $eFree Go libres / $eTotal Go"
        $sync.PbDiskE.Value = $eUsedPct
        $sync.PbDiskE.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($eColor)
    } else {
        $sync.TxtDiskE.Text = 'E: Non branché'
        $sync.PbDiskE.Value = 0
    }
}

function Get-ShortcutsSignature {
    $dir = Get-GameShortcutsDir
    if (-not (Test-Path -LiteralPath $dir)) { return '' }
    $names = @(Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -in @('.lnk', '.url') } |
        Sort-Object Name |
        Select-Object -ExpandProperty Name)
    return ($names -join '|')
}

function Refresh-RecentRow {
    $sync.RecentGames.Clear()
    $added = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($name in @(Get-RecentGames)) {
        $match = $sync.AllGames | Where-Object { $_.Name -eq $name } | Select-Object -First 1
        if ($match -and (-not $sync.HiddenSet -or -not $sync.HiddenSet.Contains($match.Name)) -and $added.Add($match.Name)) {
            $sync.RecentGames.Add($match)
        }
    }
    foreach ($game in $sync.AllGames) {
        if ($sync.RecentGames.Count -ge 10) { break }
        if ($game.IsFavorite -and (-not $sync.HiddenSet -or -not $sync.HiddenSet.Contains($game.Name)) -and $added.Add($game.Name)) {
            $sync.RecentGames.Add($game)
        }
    }
}

function Update-FilterButtonsHighlight {
    $accent = $window.Resources['DynamicAccentBrush']
    $defaultBorder = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#3D3226')
    $pairs = @(
        @{ Btn = $sync.BtnFilterAll;    Active = (-not $sync.OnlyFavorites -and -not $sync.ShowHidden -and $sync.PlatformFilter -eq 'All') },
        @{ Btn = $sync.BtnFilterFav;    Active = ($sync.OnlyFavorites -and -not $sync.ShowHidden) },
        @{ Btn = $sync.BtnFilterSteam;  Active = (-not $sync.ShowHidden -and $sync.PlatformFilter -eq 'Steam') },
        @{ Btn = $sync.BtnFilterEpic;   Active = (-not $sync.ShowHidden -and $sync.PlatformFilter -eq 'Epic Games') },
        @{ Btn = $sync.BtnFilterDiskE;  Active = (-not $sync.ShowHidden -and $sync.PlatformFilter -eq 'Disque E:') },
        @{ Btn = $sync.BtnFilterManual; Active = (-not $sync.ShowHidden -and $sync.PlatformFilter -eq 'Ajout manuel') },
        @{ Btn = $sync.BtnFilterHidden; Active = ([bool]$sync.ShowHidden) }
    )
    foreach ($p in $pairs) {
        if ($null -eq $p.Btn) { continue }
        $p.Btn.BorderBrush = if ($p.Active) { $accent } else { $defaultBorder }
    }
    if ($sync.BtnUnhideSelected) { $sync.BtnUnhideSelected.Visibility = if ($sync.ShowHidden -and $sync.FilteredGames.Count -gt 0) { 'Visible' } else { 'Collapsed' } }
    if ($sync.BtnSortLibrary) {
        $sync.BtnSortLibrary.Content = if ($sync.SortMode -eq 'Playtime') { 'Tri : ⏱ Plus joués' } else { 'Tri : A–Z' }
    }
}

function Apply-GamesFilter {
    param([string]$PreserveName = '')

    if ($null -eq $sync.HiddenSet) {
        $sync.HiddenSet = if (Get-Command Get-HiddenGames -ErrorAction SilentlyContinue) { Get-SafeStringHashSet (Get-HiddenGames) } else { Get-SafeStringHashSet @() }
    }
    $sync.FilteredGames.Clear()
    $query = $sync.TxtSearch.Text.Trim().ToLowerInvariant()
    $list = New-Object 'System.Collections.Generic.List[object]'

    foreach ($game in $sync.AllGames) {
        $isHidden = ($null -ne $sync.HiddenSet -and $sync.HiddenSet.Contains($game.Name))
        if ($sync.ShowHidden) {
            if (-not $isHidden) { continue }
        } else {
            if ($isHidden) { continue }
            if ($sync.OnlyFavorites -and -not $game.IsFavorite) { continue }
            if ($sync.PlatformFilter -ne 'All' -and $game.PlatformDisplay -ne $sync.PlatformFilter) { continue }
        }
        if ($query -and -not $game.Name.ToLowerInvariant().Contains($query)) { continue }
        $list.Add($game)
    }

        $arr = $list.ToArray()
    if ($sync.SortMode -eq 'Playtime' -and $arr.Count -gt 1) {
        $sorted = @($arr | Sort-Object @{
            Expression = {
                if ($sync.PlaytimeMap -and $sync.PlaytimeMap.ContainsKey($_.Name)) {
                    [double](Get-SafeProp $sync.PlaytimeMap[$_.Name] 'TotalSeconds')
                } else { 0.0 }
            }
            Descending = $true
        }, @{ Expression = { $_.Name }; Descending = $false })
    } else {
        $sorted = $arr
    }

    for ($i = 0; $i -lt $sorted.Count; $i++) {
        $sync.FilteredGames.Add($sorted[$i])
    }

    $count = $sync.FilteredGames.Count
    $label = if ($count -gt 1) { "($count jeux)" } else { "($count jeu)" }
    $sync.TxtGamesCount.Text = $label
    $sync.TxtLibCount.Text = $label
    Update-FilterButtonsHighlight

    if ($count -eq 0) {
        $sync.LstGames.SelectedItem = $null
        return
    }

    $match = $null
    if ($PreserveName) {
        $match = $sync.FilteredGames | Where-Object { $_.Name -eq $PreserveName } | Select-Object -First 1
    }
    $sync.LstGames.SelectedItem = if ($match) { $match } else { $sync.FilteredGames[0] }
}

function Refresh-GamesLibrary {
    param([string]$SelectName = '', [switch]$AutoSyncMissing)
    $sync.KnownShortcutSig = Get-ShortcutsSignature
            $sync.PlaytimeMap = if (Get-Command Get-PlaytimeMap -ErrorAction SilentlyContinue) { Get-PlaytimeMap } else { @{} }
        if ($savedName -and (Get-Command Get-GameSaveConfig -ErrorAction SilentlyContinue)) {
            $sCfg = Get-GameSaveConfig -GameName $savedName
            if ($sCfg -and $sCfg.AutoBackup -and $sCfg.SaveFolder) {
                $bRes = Invoke-GameSaveBackup -GameName $savedName
                if ($bRes.Success) { Show-PresetToast -Label 'Backup auto créé' }
            }
        }
    $sync.HiddenSet = if (Get-Command Get-HiddenGames -ErrorAction SilentlyContinue) { Get-SafeStringHashSet (Get-HiddenGames) } else { Get-SafeStringHashSet @() }
    $sync.AllGames = @(Get-GamesLibrary -AutoSyncMissing:$AutoSyncMissing)
    $sync.IcLaunchers.ItemsSource = @(Get-LaunchersLibrary)
    Refresh-RecentRow
    Apply-GamesFilter -PreserveName $SelectName
}

function Update-HeroDashes {
    $count = $sync.LstGames.Items.Count
    $idx = $sync.LstGames.SelectedIndex
    $activeSlot = if ($count -le 0 -or $idx -lt 0) { 0 } else { $idx % 5 }

    $inactiveBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#3CFFFFFF')
    for ($i = 0; $i -lt $sync.HeroDashes.Count; $i++) {
        $dash = $sync.HeroDashes[$i]
        if ($null -eq $dash) { continue }
        if ($i -eq $activeSlot) {
            $dash.Width = 28
            $dash.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, 'DynamicAccentBrush')
        } else {
            $dash.Width = 12
            $dash.Background = $inactiveBrush
        }
    }
}

function Show-GameHubTrayIcon {
    param([string]$GameName)
    if ($sync.TrayIcon) {
        try { $sync.TrayIcon.Visible = $false; $sync.TrayIcon.Dispose() } catch {}
    }
    $ni = New-Object System.Windows.Forms.NotifyIcon
    $icoFile = Join-Path $script:AppRoot 'assets\app_icon.ico'
    $ni.Icon = if (Test-Path -LiteralPath $icoFile) { [System.Drawing.Icon]::new($icoFile) } else { [System.Drawing.SystemIcons]::Application }
    $ni.Text = ("GameHub — En jeu : $GameName").Substring(0, [math]::Min(63, ("GameHub — En jeu : $GameName").Length))
    $menu = New-Object System.Windows.Forms.ContextMenuStrip
    $miOpen = $menu.Items.Add('Revenir sur GameHub')
    $miOpen.Add_Click({ $window.Dispatcher.Invoke([Action]{ Stop-SessionAndRestoreHub }) })
    $miQuit = $menu.Items.Add('Quitter GameHub')
    $miQuit.Add_Click({
        $window.Dispatcher.Invoke([Action]{
            if ($sync.ActiveSessionGame -and $sync.ActiveSessionStart -and (Get-Command Add-GamePlaytime -ErrorAction SilentlyContinue)) {
                Add-GamePlaytime -GameName $sync.ActiveSessionGame -Seconds (([DateTime]::UtcNow - $sync.ActiveSessionStart).TotalSeconds)
            }
            $window.Close()
        })
    })
    $ni.ContextMenuStrip = $menu
    $ni.Add_DoubleClick({ $window.Dispatcher.Invoke([Action]{ Stop-SessionAndRestoreHub }) })
    $ni.Visible = $true
    $sync.TrayIcon = $ni
}

function Switch-MainView {
    param([string]$TargetView)
    $sync.CurrentView = $TargetView
    $sync.PanelHome.Visibility = if ($TargetView -eq 'Home') { 'Visible' } else { 'Collapsed' }
    $sync.PanelLibrary.Visibility = if ($TargetView -eq 'Library') { 'Visible' } else { 'Collapsed' }
    $sync.PanelExtractor.Visibility = if ($TargetView -eq 'Extractor') { 'Visible' } else { 'Collapsed' }
    if ($sync.PanelApps) {
        $sync.PanelApps.Visibility = if ($TargetView -eq 'Apps') { 'Visible' } else { 'Collapsed' }
    }

    $sync.BtnNavHome.Style = $window.FindResource($(if ($TargetView -eq 'Home') { 'NavActive' } else { 'NavInactive' }))
    $sync.BtnNavLibrary.Style = $window.FindResource($(if ($TargetView -eq 'Library') { 'NavActive' } else { 'NavInactive' }))
    $sync.BtnNavExtractor.Style = $window.FindResource($(if ($TargetView -eq 'Extractor') { 'NavActive' } else { 'NavInactive' }))
    if ($sync.BtnNavApps) {
        $sync.BtnNavApps.Style = $window.FindResource($(if ($TargetView -eq 'Apps') { 'NavActive' } else { 'NavInactive' }))
    }
    if ($TargetView -eq 'Library' -and $sync.LstLibraryGrid.SelectedIndex -lt 0 -and $sync.LstLibraryGrid.Items.Count -gt 0) {
        $sync.LstLibraryGrid.SelectedIndex = [math]::Max(0, $sync.LstGames.SelectedIndex)
        $sync.LstLibraryGrid.ScrollIntoView($sync.LstLibraryGrid.SelectedItem)
    }
    if ($TargetView -eq 'Apps') {
        Refresh-AppsView
    }
    Refresh-DiskPills
}

function Apply-AppsFilter {
    if (-not $sync.LstAppsGrid) { return }
    $cat = if ([string]::IsNullOrWhiteSpace($sync.AppsCategory)) { 'Tous' } else { $sync.AppsCategory }
    $q = if ($sync.TxtAppsSearch) { ([string]$sync.TxtAppsSearch.Text).Trim() } else { '' }

    $catMap = @{
        'Tous'          = $sync.BtnAppsCatAll
        'Communication' = $sync.BtnAppsCatComm
        'Navigateurs'   = $sync.BtnAppsCatBrowser
        'Création'      = $sync.BtnAppsCatCreative
        'Média'         = $sync.BtnAppsCatMedia
        'Outils'        = $sync.BtnAppsCatTools
    }
    foreach ($k in $catMap.Keys) {
        $b = $catMap[$k]
        if ($b) {
            $b.Style = $window.FindResource($(if ($k -eq $cat) { 'PrimaryGreenButton' } else { 'DarkButton' }))
        }
    }

    $filtered = @($sync.AppsCatalog | Where-Object {
        ($cat -eq 'Tous' -or $_.Category -eq $cat) -and
        ([string]::IsNullOrWhiteSpace($q) -or $_.Name -like "*$q*" -or $_.Description -like "*$q*" -or $_.Category -like "*$q*")
    })
    $sync.LstAppsGrid.ItemsSource = $filtered
    if ($sync.TxtAppsCount) {
        $n = $filtered.Count
        $sync.TxtAppsCount.Text = if ($n -le 1) { "($n logiciel)" } else { "($n logiciels)" }
    }
}

function Refresh-AppsView {
    $sync.AppsCatalog = @(Get-SoftwareCatalog -AppsRoot (Get-DefaultAppsRoot) -InstalledOnly)
    Apply-AppsFilter
    if ($sync.LstAppsGrid -and $sync.LstAppsGrid.SelectedIndex -lt 0 -and $sync.LstAppsGrid.Items.Count -gt 0) {
        $sync.LstAppsGrid.SelectedIndex = 0
    }
}

function Launch-SoftwareItem {
    param($AppItem)
    if (-not $AppItem) { return }
    if (-not [string]::IsNullOrWhiteSpace($AppItem.InstalledExe) -and (Test-Path -LiteralPath $AppItem.InstalledExe)) {
        Play-UiSfx -Kind 'launch'
        if (-not [string]::IsNullOrWhiteSpace($AppItem.LaunchArgs)) {
            Start-Process -FilePath $AppItem.InstalledExe -ArgumentList $AppItem.LaunchArgs
        } else {
            Start-Process -FilePath $AppItem.InstalledExe
        }
    }
}

function Refresh-ArchiveList {
    Refresh-DiskPills
    $sync.Items.Clear()
    $roots = @(
        "$env:USERPROFILE\Downloads",
        ([Environment]::GetFolderPath('MyDocuments')),
        ([Environment]::GetFolderPath('Desktop')),
        (Get-DefaultGamesRoot),
        $sync.TxtDest.Text
    ) + $sync.ExtraFolders.ToArray()
    $roots = @($roots | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique)
    $minimum = if ($sync.ChkMinSize.IsChecked) { 100 } else { 1 }
    foreach ($archive in @(Get-DetectedArchives -SearchRoots $roots -MinSizeMB $minimum)) {
        $sync.Items.Add($archive)
    }
    $sync.TxtCount.Text = "$($sync.Items.Count) archive(s)"
    $sync.EmptyState.Visibility = if ($sync.Items.Count -eq 0) { 'Visible' } else { 'Collapsed' }
    $sync.TxtStatus.Text = if ($sync.Items.Count -eq 0) { 'Aucune archive détectée.' } else { 'Prêt.' }
}

function Refresh-CustomizePresetsList {
    $selected = $sync.LstGames.SelectedItem
    if ($null -eq $selected -or $null -eq $sync.IcGamePresets) { return }
    if (Get-Command Get-GamePresets -ErrorAction SilentlyContinue) {
        $sync.IcGamePresets.ItemsSource = @(Get-GamePresets -GameItem $selected)
    }
}

function Refresh-CustomizePoolsUi {
    $selected = $sync.LstGames.SelectedItem
    if ($null -eq $selected) { return }
    $heroes = if (Get-Command Get-GameHeroPool -ErrorAction SilentlyContinue) { @(Get-GameHeroPool -GameItem $selected) } else { @() }
    $tracks = if (Get-Command Get-GameMusicPool -ErrorAction SilentlyContinue) { @(Get-GameMusicPool -GameItem $selected) } else { @() }
    if ($sync.IcHeroPool) { $sync.IcHeroPool.ItemsSource = [System.Collections.Generic.List[object]]::new([object[]]$heroes) }
    if ($sync.IcMusicPool) { $sync.IcMusicPool.ItemsSource = [System.Collections.Generic.List[object]]::new([object[]]$tracks) }
    if ($sync.TxtHeroPoolCount) {
        $sync.TxtHeroPoolCount.Text = if ($heroes.Count -gt 1) { "$($heroes.Count) fonds en rotation aléatoire" } elseif ($heroes.Count -eq 1) { '1 fond dans la liste' } else { 'Aucun fond aléatoire (fond par défaut utilisé)' }
    }
    if ($sync.TxtMusicPoolCount) {
        $sync.TxtMusicPoolCount.Text = if ($tracks.Count -gt 1) { "$($tracks.Count) pistes en lecture aléatoire" } elseif ($tracks.Count -eq 1) { '1 piste' } else { 'Aucune musique' }
    }
    $videos = if (Get-Command Get-GameVideoPool -ErrorAction SilentlyContinue) { @(Get-GameVideoPool -GameItem $selected) } else { @() }
    if ($sync.IcVideoPool) { $sync.IcVideoPool.ItemsSource = [System.Collections.Generic.List[object]]::new([object[]]$videos) }
    if ($sync.TxtVideoPoolCount) {
        $sync.TxtVideoPoolCount.Text = if ($videos.Count -gt 1) { "$($videos.Count) vidéos en rotation aléatoire" } elseif ($videos.Count -eq 1) { '1 fond vidéo actif' } else { 'Aucune vidéo' }
    }
    if (Get-Command Get-GameSaveConfig -ErrorAction SilentlyContinue) {
        $sCfg = Get-GameSaveConfig -GameName $selected.Name
        if ($sync.TxtSaveFolderPath) {
            $sync.TxtSaveFolderPath.Text = if ($sCfg -and $sCfg.SaveFolder) { $sCfg.SaveFolder } else { 'Aucun dossier de sauvegarde associé.' }
        }
        if ($sync.TxtSaveLastBackup) {
            $sync.TxtSaveLastBackup.Text = if ($sCfg -and $sCfg.LastBackup) { "Dernier backup : $($sCfg.LastBackup)" } else { 'Jamais archivé' }
        }
        if ($sync.ChkAutoBackupSave) {
            $sync.ChkAutoBackupSave.IsChecked = if ($null -ne $sCfg) { [bool]$sCfg.AutoBackup } else { $true }
        }
    }
}

function Play-GameMusicTrack {
    param(
        $GameItem,
        [string]$TrackPath,
        [switch]$ForcePlay
    )
    if ([string]::IsNullOrWhiteSpace($TrackPath) -or -not (Test-Path -LiteralPath $TrackPath)) {
        try { $player.Stop() } catch {}
        $sync.CurrentMusicPath = ''
        if ($sync.TxtNowPlaying) { $sync.TxtNowPlaying.Text = 'Pas de musique' }
        if ($sync.BtnPlayPause) { $sync.BtnPlayPause.Content = '▶' }
        return
    }
    if (-not $ForcePlay -and $sync.CurrentMusicPath -eq $TrackPath) {
        return
    }
    try {
        $sync.CurrentMusicPath = $TrackPath
        if ($GameItem -and $GameItem.Name) {
            $sync.LastRandomMusic[$GameItem.Name] = $TrackPath
        }
        $player.Stop()
        $player.Open([System.Uri]::new($TrackPath))
        $targetVol = if ($sync.SldVolume) { [double]$sync.SldVolume.Value } elseif ($sync.AudioFade -and $null -ne $sync.AudioFade.TargetVol) { [double]$sync.AudioFade.TargetVol } else { 0.35 }
        $player.Volume = if ($sync.IsMuted) { 0.0 } else { $targetVol }
        $player.Play()
        $sync.IsAudioPaused = $false
        if ($sync.BtnPlayPause) { $sync.BtnPlayPause.Content = '⏸' }
        if ($sync.MusicSeekRow) { $sync.MusicSeekRow.Visibility = 'Visible' }
        if ($sync.TxtTrackIndex -and $GameItem) {
            try {
                $poolNow = @(Get-GameMusicPool -GameItem $GameItem)
                if ($poolNow.Count -gt 1) {
                    $idx = 0
                    for ($pi = 0; $pi -lt $poolNow.Count; $pi++) {
                        if ($poolNow[$pi].Path -ieq $TrackPath) { $idx = $pi + 1; break }
                    }
                    $sync.TxtTrackIndex.Text = "$idx/$($poolNow.Count)"
                    $sync.TxtTrackIndex.Visibility = 'Visible'
                } else {
                    $sync.TxtTrackIndex.Visibility = 'Collapsed'
                }
            } catch {}
        }
        if ($sync.TxtNowPlaying) {
            $label = if ($GameItem -and $GameItem.TrackLabel -and $GameItem.MusicPath -eq $TrackPath) {
                $GameItem.TrackLabel
            } else {
                [System.IO.Path]::GetFileNameWithoutExtension($TrackPath)
            }
            $sync.TxtNowPlaying.Text = $label
        }
    } catch {
        Append-Log "Impossible de lire la musique : $($_.Exception.Message)"
    }
}

function Apply-DynamicAccentHex {
    param([string]$HexColor)
    if ([string]::IsNullOrWhiteSpace($HexColor)) { $HexColor = '#EAB676' }
    try {
        $c = [System.Windows.Media.ColorConverter]::ConvertFromString($HexColor)
        $lightC = [System.Windows.Media.Color]::FromArgb(255,
            [byte][math]::Min(255, [int]($c.R + (255 - $c.R) * 0.65)),
            [byte][math]::Min(255, [int]($c.G + (255 - $c.G) * 0.65)),
            [byte][math]::Min(255, [int]($c.B + (255 - $c.B) * 0.65)))
        $darkC = [System.Windows.Media.Color]::FromArgb(255,
            [byte][math]::Max(0, [int]($c.R * 0.68)),
            [byte][math]::Max(0, [int]($c.G * 0.68)),
            [byte][math]::Max(0, [int]($c.B * 0.68)))

        $window.Resources['DynamicAccentBrush'] = [System.Windows.Media.SolidColorBrush]::new($c)
        $window.Resources['DynamicNavBorder'] = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]::FromArgb(102, $lightC.R, $lightC.G, $lightC.B))

        $navBg = [System.Windows.Media.LinearGradientBrush]::new()
        $navBg.StartPoint = [System.Windows.Point]::new(0, 0)
        $navBg.EndPoint = [System.Windows.Point]::new(1, 0)
        $navBg.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]::FromArgb(136, $c.R, $c.G, $c.B), 0.0))
        $navBg.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]::FromArgb(56, $c.R, $c.G, $c.B), 0.65))
        $navBg.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]::FromArgb(18, $c.R, $c.G, $c.B), 1.0))
        $window.Resources['DynamicNavBg'] = $navBg

        $playBrush = [System.Windows.Media.LinearGradientBrush]::new()
        $playBrush.StartPoint = [System.Windows.Point]::new(0, 0)
        $playBrush.EndPoint = [System.Windows.Point]::new(1, 0.2)
        $playBrush.GradientStops.Add([System.Windows.Media.GradientStop]::new($lightC, 0.0))
        $playBrush.GradientStops.Add([System.Windows.Media.GradientStop]::new($c, 0.55))
        $playBrush.GradientStops.Add([System.Windows.Media.GradientStop]::new($darkC, 1.0))
        $window.Resources['DynamicPlayBrush'] = $playBrush

        $heroTint = [System.Windows.Media.LinearGradientBrush]::new()
        $heroTint.StartPoint = [System.Windows.Point]::new(0, 0.4)
        $heroTint.EndPoint = [System.Windows.Point]::new(0.6, 0.4)
        $heroTint.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]::FromArgb(34, $c.R, $c.G, $c.B), 0.0))
        $heroTint.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]::FromArgb(0, $c.R, $c.G, $c.B), 1.0))
        $window.Resources['DynamicHeroTint'] = $heroTint

        $playShadow = $window.FindName('PlayShadow')
        if ($playShadow) { $playShadow.Color = $c }
    } catch {}
}

function Start-HeroKenBurns {
    if ($null -eq $sync.BgScale) { return }
    try {
        $ease = New-Object System.Windows.Media.Animation.SineEase
        $ease.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseInOut
        $animX = New-Object System.Windows.Media.Animation.DoubleAnimation(1.0, 1.06, [System.Windows.Duration]::new([TimeSpan]::FromSeconds(18)))
        $animX.AutoReverse = $true
        $animX.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $animX.EasingFunction = $ease
        $animY = $animX.Clone()
        $sync.BgScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $animX)
        $sync.BgScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $animY)
    } catch {}
}

function Set-HeroBackground {
    param($GameItem, $HeroBitmap)
    if ($null -eq $sync.BgImageFront) { return }
    if ($sync.BgImageBack) { $sync.BgImageBack.Source = $null }
    $sync.BgImageFront.Source = $HeroBitmap
    Update-HeroPanLayout -GameItem $GameItem -HeroBitmap $HeroBitmap
    try {
        $fade = New-Object System.Windows.Media.Animation.DoubleAnimation(0.0, 0.96, [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(320)))
        $sync.BgImageFront.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fade)
    } catch {
        $sync.BgImageFront.Opacity = 0.96
    }
    Start-HeroKenBurns
}

function Start-BackgroundMusicSearch {
    param(
        $GameItem,
        [switch]$Force,
        [int]$MaxTracks = 3,
        [switch]$OnNotFoundPrompt
    )
    if ($null -eq $GameItem) { return }
    $sync.TxtNowPlaying.Text = 'Recherche musique...'
    if ($sync.PbMusicLoading) { $sync.PbMusicLoading.Visibility = 'Visible' }
    try {
        $psBg = [powershell]::Create()
        $null = $psBg.AddScript({
            param($engPath, $gName, $gFolder, $gTarget, $dataDir, $isForce, $maxT)
            if ($dataDir) { [Environment]::SetEnvironmentVariable('GAMEHUB_DATA', $dataDir) }
            . $engPath
            @(Find-GameMusicTracks -Name $gName -FolderPath $gFolder -TargetPath $gTarget -Force:$isForce -AllowOnlineFallback -MaxTracks $maxT)
        }).AddArgument($sync.EnginePath).AddArgument($GameItem.Name).AddArgument($GameItem.FolderPath).AddArgument($GameItem.ShortcutPath).AddArgument($script:DataDir).AddArgument([bool]$Force).AddArgument($MaxTracks)
        $iar = $psBg.BeginInvoke()
        $pollTimer = New-Object System.Windows.Threading.DispatcherTimer
        $pollTimer.Interval = [TimeSpan]::FromMilliseconds(300)
        $ctx = @{ Ps = $psBg; Iar = $iar; Timer = $pollTimer; Game = $GameItem; Prompt = [bool]$OnNotFoundPrompt }
        $pollTimer.Tag = $ctx
        $pollTimer.Add_Tick({
            param($s, $ev)
            $c = $s.Tag
            if (-not $c.Iar.IsCompleted) { return }
            $s.Stop()
            $found = @()
            try { $found = @($c.Ps.EndInvoke($c.Iar)) } catch {}
            try { $c.Ps.Dispose() } catch {}
            $valid = @($found | Where-Object { $_ -and (Test-Path -LiteralPath $_) })
            if ($sync.PbMusicLoading -and $sync.LstGames.SelectedItem -and $sync.LstGames.SelectedItem.Name -eq $c.Game.Name) {
                $sync.PbMusicLoading.Visibility = 'Collapsed'
            }
            if ($valid.Count -gt 0) {
                try { [void](Add-GameMusicToPool -GameName $c.Game.Name -Paths $valid) } catch {}
                $c.Game.MusicPath = $valid[0]
                $c.Game.MusicPaths = [string[]]$valid
                $c.Game.HasMusic = $true
                if ($sync.CustomizeOverlay -and $sync.CustomizeOverlay.Visibility -eq 'Visible') {
                    try { Refresh-CustomizePoolsUi } catch {}
                }
                if ($sync.LstGames.SelectedItem -and $sync.LstGames.SelectedItem.Name -eq $c.Game.Name) {
                    Pick-AndPlayRandomGameMusic -GameItem $c.Game -ForcePlay
                }
                if ($c.Prompt) { Show-PresetToast -Label "$($valid.Count) musique(s) trouvée(s)" }
            } else {
                if ($sync.LstGames.SelectedItem -and $sync.LstGames.SelectedItem.Name -eq $c.Game.Name -and $sync.TxtNowPlaying.Text -eq 'Recherche musique...') {
                    $sync.TxtNowPlaying.Text = 'Pas de musique'
                }
                if ($c.Prompt) {
                    $choice = [System.Windows.MessageBox]::Show(
                        "Aucune musique trouvée pour « $($c.Game.Name) ».`n`nVeux-tu sélectionner tes propres fichiers audio (.mp3, .wav, .m4a, .flac...) ?",
                        'Ajouter des musiques', 'YesNo', 'Question')
                    if ($choice -eq [System.Windows.MessageBoxResult]::Yes) {
                        $dlg = New-Object System.Windows.Forms.OpenFileDialog
                        $dlg.Title = "Choisir une ou plusieurs musiques pour $($c.Game.Name)"
                        $dlg.Filter = 'Audio|*.mp3;*.wav;*.m4a;*.flac;*.wma;*.ogg|Tous (*.*)|*.*'
                        $dlg.Multiselect = $true
                        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
                            $added = Add-GameMusicToPool -GameName $c.Game.Name -Paths $dlg.FileNames
                            if ($sync.CustomizeOverlay -and $sync.CustomizeOverlay.Visibility -eq 'Visible') {
                                try { Refresh-CustomizePoolsUi } catch {}
                            }
                            Pick-AndPlayRandomGameMusic -GameItem $c.Game -ForcePlay
                            Show-PresetToast -Label "+$added musique(s) en rotation"
                        }
                    }
                }
            }
        })
        $pollTimer.Start()
    } catch {
        if ($sync.PbMusicLoading) { $sync.PbMusicLoading.Visibility = 'Collapsed' }
    }
}

function Pick-AndPlayRandomGameMusic {
    param($GameItem, [switch]$ForcePlay)
    if ($null -eq $GameItem) { return }
    $pool = if (Get-Command Get-GameMusicPool -ErrorAction SilentlyContinue) { @(Get-GameMusicPool -GameItem $GameItem) } else { @() }
    $hasAudio = ($pool.Count -gt 0)
    $sync.BtnPlayPause.IsEnabled = $hasAudio
    $sync.BtnMusicPrev.IsEnabled = ($pool.Count -gt 1)
    $sync.BtnMusicNext.IsEnabled = ($pool.Count -gt 1)
    if ($hasAudio -and $sync.PbMusicLoading) { $sync.PbMusicLoading.Visibility = 'Collapsed' }

    if (-not $hasAudio) {
        try { $player.Stop() } catch {}
        $sync.CurrentMusicPath = ''
        $sync.TxtNowPlaying.Text = 'Pas de musique'
        $sync.BtnPlayPause.Content = '▶'
        if ($sync.MusicSeekRow) { $sync.MusicSeekRow.Visibility = 'Collapsed' }
        if ($sync.TxtTrackIndex) { $sync.TxtTrackIndex.Visibility = 'Collapsed' }
        if (-not $sync.AutoMusicTried) { $sync.AutoMusicTried = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase) }
        if ($sync.InitialLoadDone -and $sync.AutoMusicTried.Add($GameItem.Name)) {
            Start-BackgroundMusicSearch -GameItem $GameItem -MaxTracks 3
        }
        return
    }

    $lastPath = if ($sync.LastRandomMusic.ContainsKey($GameItem.Name)) { [string]$sync.LastRandomMusic[$GameItem.Name] } else { '' }
    $candidates = if ($pool.Count -gt 1 -and $lastPath) { @($pool | Where-Object { $_.Path -ine $lastPath }) } else { $pool }
    if ($candidates.Count -eq 0) { $candidates = $pool }
    $chosen = $candidates[(Get-Random -Minimum 0 -Maximum $candidates.Count)]
    Play-GameMusicTrack -GameItem $GameItem -TrackPath $chosen.Path -ForcePlay:$ForcePlay
}

function Open-CustomizeModal {
    try {
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected) {
            [void][System.Windows.MessageBox]::Show('Sélectionne d''abord un jeu.', 'Presets & Visuels', 'OK', 'Information')
            return
        }
        if ($null -eq $sync.CustomizeOverlay) {
            [void][System.Windows.MessageBox]::Show('Panneau CustomizeOverlay introuvable dans GameHub.xaml.', 'Presets & Visuels', 'OK', 'Error')
            return
        }

        if ($sync.TxtCustTitle) { $sync.TxtCustTitle.Text = "Presets & Visuels : $($selected.Name)" }
        if ($sync.ImgPreviewCard) { $sync.ImgPreviewCard.Source = $selected.CardImage }
        if ($sync.TxtOfficialSearch) { $sync.TxtOfficialSearch.Text = $selected.Name }
        if ($sync.TxtSgdbSearch) { $sync.TxtSgdbSearch.Text = $selected.Name }
        if ($sync.TxtSgdbKey -and (Get-Command Get-SgdbApiKey -ErrorAction SilentlyContinue)) {
            try {
                $sgdbKey = Get-SgdbApiKey
                if ([string]::IsNullOrWhiteSpace($sgdbKey)) {
                    try {
                        $clip = [System.Windows.Clipboard]::GetText().Trim()
                        if ($clip -match '^[a-fA-F0-9]{32}$') {
                            $sgdbKey = $clip
                            Save-SgdbApiKey -ApiKey $sgdbKey
                            if ($sync.TxtSgdbStatus) { $sync.TxtSgdbStatus.Text = 'Clé API SteamGridDB détectée dans le presse-papiers et enregistrée !' }
                        } elseif ($sync.TxtSgdbStatus) {
                            $sync.TxtSgdbStatus.Text = 'Pas encore de clé ? 1) Clique « Obtenir une clé »  2) Connecte-toi avec Steam  3) Copie et colle ta clé ici (100 % gratuit).'
                        }
                    } catch {}
                }
                $sync.TxtSgdbKey.Text = $sgdbKey
            } catch {}
        }
        if ($sync.TxtPresetName) { $sync.TxtPresetName.Text = "Mon style $($selected.Name)" }

        $sync.CustomizeOverlay.Visibility = 'Visible'

        try {
            if (Get-Command Refresh-CustomizePresetsList -ErrorAction SilentlyContinue) { Refresh-CustomizePresetsList }
        } catch {
            if (Get-Command Write-HubCrashLog -ErrorAction SilentlyContinue) { Write-HubCrashLog "Refresh-CustomizePresetsList: $($_.Exception.Message)" }
        }
        try {
            if (Get-Command Refresh-CustomizePoolsUi -ErrorAction SilentlyContinue) { Refresh-CustomizePoolsUi }; if (Get-Command Load-SelectedGameLaunchActionsUi -ErrorAction SilentlyContinue) { Load-SelectedGameLaunchActionsUi }
        } catch {
            if (Get-Command Write-HubCrashLog -ErrorAction SilentlyContinue) { Write-HubCrashLog "Refresh-CustomizePoolsUi: $($_.Exception.Message)" }
        }

        try {
            $heroImg = New-FrozenBitmapImage -Path $selected.HeroPath
            if ($sync.ImgPreviewHero) { $sync.ImgPreviewHero.Source = $heroImg }
            if ($sync.CropCanvas) { $sync.CropCanvas.UpdateLayout() }

            $canvasW = if ($sync.CropCanvas -and $sync.CropCanvas.ActualWidth -gt 0) { $sync.CropCanvas.ActualWidth } else { 544 }
            $canvasH = if ($sync.CropCanvas -and $sync.CropCanvas.ActualHeight -gt 0) { $sync.CropCanvas.ActualHeight } else { 306 }

            if ($heroImg -and $heroImg.PixelWidth -gt 0 -and $heroImg.PixelHeight -gt 0) {
                $scale = [math]::Max($canvasW / $heroImg.PixelWidth, $canvasH / $heroImg.PixelHeight)
                $renderW = $heroImg.PixelWidth * $scale
                $renderH = $heroImg.PixelHeight * $scale
            } else {
                $renderW = $canvasW
                $renderH = $canvasH
            }
            if ($sync.ImgPreviewHero) {
                $sync.ImgPreviewHero.Width = $renderW
                $sync.ImgPreviewHero.Height = $renderH
            }
            $savedX = if ($null -ne $selected.HeroOffsetX) { [double]$selected.HeroOffsetX } else { 0.5 }
            $savedY = if ($null -ne $selected.HeroOffsetY) { [double]$selected.HeroOffsetY } else { 0.5 }
            $maxPanX = [math]::Max(0, $renderW - $canvasW)
            $maxPanY = [math]::Max(0, $renderH - $canvasH)
            if ($sync.CropPan) {
                $sync.CropPan.X = -($savedX * $maxPanX)
                $sync.CropPan.Y = -($savedY * $maxPanY)
                $sync.CropCurrentOffsetX = $sync.CropPan.X
                $sync.CropCurrentOffsetY = $sync.CropPan.Y
                $sync.CropZoom = Get-CustomGameHeroZoom -GameName $selected.Name
                Update-CropPreviewLayout -Zoom $sync.CropZoom -ForcePctX $savedX -ForcePctY $savedY
            }
        } catch {
            if (Get-Command Write-HubCrashLog -ErrorAction SilentlyContinue) { Write-HubCrashLog "Open-CustomizeModal Preview: $($_.Exception.Message)" }
        }
    } catch {
        if (Get-Command Write-HubCrashLog -ErrorAction SilentlyContinue) { Write-HubCrashLog "Open-CustomizeModal Fatal: $($_.Exception.Message)" }
        [void][System.Windows.MessageBox]::Show("Erreur ouverture Presets & Visuels : $($_.Exception.Message)", 'Presets & Visuels', 'OK', 'Warning')
    }
}

function Open-AddGameModal {
    $sync.TxtAddGameName.Text = ''
    $sync.TxtAddGamePath.Text = ''
    $sync.TxtAddGameError.Text = ''
    $sync.AddGameOverlay.Visibility = 'Visible'
    $sync.TxtAddGameName.Focus() | Out-Null
}

function Submit-AddGame {
    $name = $sync.TxtAddGameName.Text.Trim()
    $target = $sync.TxtAddGamePath.Text.Trim().Trim([char[]]@('"'))

    if ([string]::IsNullOrWhiteSpace($name)) {
        $sync.TxtAddGameError.Text = 'Donne un nom au jeu.'
        return
    }
    if ([string]::IsNullOrWhiteSpace($target) -or -not (Test-Path -LiteralPath $target)) {
        $sync.TxtAddGameError.Text = 'Choisis un exécutable (.exe) valide.'
        return
    }
    if (Test-Path -LiteralPath $target -PathType Container) {
        $foundExe = Find-BestGameExe -GameDir $target
        if (-not $foundExe) {
            $sync.TxtAddGameError.Text = 'Aucun exécutable trouvé dans ce dossier.'
            return
        }
        $target = $foundExe
    }

    $existing = $sync.AllGames | Where-Object { $_.Name -eq $name } | Select-Object -First 1
    if ($existing -and -not $existing.IsManual) {
        $sync.TxtAddGameError.Text = 'Ce nom existe déjà dans la bibliothèque.'
        return
    }

    $workingDir = if ($target -match '\.exe$') { Split-Path -Parent $target } else { '' }
    Save-ManualGame -Name $name -TargetPath $target -WorkingDirectory $workingDir
    [void](Save-GameIcon -Name $name -SourcePath $target)

    $sync.AddGameOverlay.Visibility = 'Collapsed'
    if ($sync.CurrentView -eq 'Extractor') { Switch-MainView 'Home' }
    Refresh-GamesLibrary -SelectName $name
}

function Stop-HeroVideo {
    if ($null -eq $sync.BgVideoFront) { return }
    try {
        $sync.BgVideoFront.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
        $sync.BgVideoFront.Stop()
        $sync.BgVideoFront.Source = $null
        $sync.BgVideoFront.Opacity = 0.0
        $sync.BgVideoFront.Visibility = 'Collapsed'
    } catch {}
    $sync.ActiveVideoPath = ''
}

function Start-HeroVideoFile {
    param([string]$VideoPath)
    if ($null -eq $sync.BgVideoFront -or [string]::IsNullOrWhiteSpace($VideoPath) -or -not (Test-Path -LiteralPath $VideoPath)) {
        Stop-HeroVideo
        return
    }
    try {
        $sync.BgVideoFront.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
        $sync.BgVideoFront.Stop()
        $sync.BgVideoFront.Opacity = 0.0
        $sync.BgVideoFront.Visibility = 'Visible'
        $sync.BgVideoFront.IsMuted = $true
        $sync.BgVideoFront.Volume = 0
        $sync.BgVideoFront.Source = [System.Uri]::new($VideoPath)
        $sync.BgVideoFront.Position = [TimeSpan]::Zero
        $sync.BgVideoFront.Play()
        $sync.ActiveVideoPath = $VideoPath
    } catch {
        Stop-HeroVideo
    }
}

function Update-HeroVideoForGame {
    param($GameItem)
    if ($null -eq $GameItem -or -not (Get-Command Get-GameVideoPool -ErrorAction SilentlyContinue)) {
        Stop-HeroVideo
        return
    }
    $videos = @(Get-GameVideoPool -GameItem $GameItem)
    if ($videos.Count -eq 0) {
        Stop-HeroVideo
        return
    }
    $lastV = if ($sync.LastRandomVideo.ContainsKey($GameItem.Name)) { [string]$sync.LastRandomVideo[$GameItem.Name] } else { '' }
    $cands = if ($videos.Count -gt 1 -and $lastV) { @($videos | Where-Object { $_.Path -ine $lastV }) } else { $videos }
    if ($cands.Count -eq 0) { $cands = $videos }
    $chosen = $cands[(Get-Random -Minimum 0 -Maximum $cands.Count)]
    $sync.LastRandomVideo[$GameItem.Name] = $chosen.Path
    Start-HeroVideoFile -VideoPath $chosen.Path
}

function Get-VisualScrollViewer {
    param([System.Windows.DependencyObject]$Root)
    if ($null -eq $Root) { return $null }
    if ($Root -is [System.Windows.Controls.ScrollViewer]) { return $Root }
    for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($Root); $i++) {
        $res = Get-VisualScrollViewer -Root ([System.Windows.Media.VisualTreeHelper]::GetChild($Root, $i))
        if ($null -ne $res) { return $res }
    }
    return $null
}

$script:CarouselTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:CarouselTimer.Interval = [TimeSpan]::FromMilliseconds(15)
$script:CarouselTimer.Add_Tick({
    param($sender, $e)
    $anim = $sync.ScrollAnim
    if (-not $anim.Active -or $null -eq $anim.SV) {
        $sender.Stop()
        return
    }
    $elapsed = ([DateTime]::UtcNow - $anim.StartUtc).TotalMilliseconds
    $t = [math]::Min(1.0, $elapsed / $anim.Duration)
    $eased = 1.0 - [math]::Pow(1.0 - $t, 3.0)
    $anim.SV.ScrollToHorizontalOffset($anim.Start + ($anim.Distance * $eased))
    if ($t -ge 1.0) {
        $anim.Active = $false
        $sender.Stop()
    }
})

function Smooth-ScrollToOffset {
    param($ScrollViewer, [double]$Target, [int]$DurationMs = 210)
    if ($null -eq $ScrollViewer) { return }
    $max = [math]::Max(0.0, $ScrollViewer.ScrollableWidth)
    $clampedTarget = [math]::Min([math]::Max(0.0, $Target), $max)
    $start = $ScrollViewer.HorizontalOffset
    $distance = $clampedTarget - $start
    if ([math]::Abs($distance) -lt 0.5) { return }

    $sync.ScrollAnim.SV = $ScrollViewer
    $sync.ScrollAnim.Start = $start
    $sync.ScrollAnim.Distance = $distance
    $sync.ScrollAnim.StartUtc = [DateTime]::UtcNow
    $sync.ScrollAnim.Duration = $DurationMs
    $sync.ScrollAnim.Active = $true
    $script:CarouselTimer.Start()
}

function Scroll-CarouselToIndex {
    param([int]$Index, [switch]$AlwaysCenter)
    $listBox = $sync.LstGames
    if ($null -eq $listBox -or $Index -lt 0 -or $Index -ge $listBox.Items.Count) { return }
    $sv = Get-VisualScrollViewer -Root $listBox
    $item = $listBox.Items[$Index]
    $container = $listBox.ItemContainerGenerator.ContainerFromItem($item)
    if ($null -eq $sv -or $null -eq $container) {
        $listBox.ScrollIntoView($item)
        return
    }
    try {
        $pos = $container.TransformToAncestor($sv).Transform([System.Windows.Point]::new(0, 0))
        $cardLeft = $pos.X
        $cardRight = $pos.X + $container.ActualWidth
        $vp = $sv.ViewportWidth
        if ($AlwaysCenter -or $cardLeft -lt 48 -or $cardRight -gt ($vp - 64)) {
            $cardCenter = $sv.HorizontalOffset + $pos.X + ($container.ActualWidth / 2.0)
            $target = $cardCenter - ($vp / 2.0)
            Smooth-ScrollToOffset -ScrollViewer $sv -Target $target -DurationMs 210
        }
    } catch {
        $listBox.ScrollIntoView($item)
    }
}

function Move-CarouselSelection {
    param([int]$Delta)
    $count = $sync.LstGames.Items.Count
    if ($count -eq 0) { return }
    $index = if ($sync.LstGames.SelectedIndex -lt 0) { 0 } else { [math]::Min($count - 1, [math]::Max(0, $sync.LstGames.SelectedIndex + $Delta)) }
    if ($sync.LstGames.SelectedIndex -ne $index) { $sync.LstGames.SelectedIndex = $index }
    Scroll-CarouselToIndex -Index $index -AlwaysCenter
}

function Get-LibraryColumns {
    $width = $sync.LstLibraryGrid.ActualWidth
    if ($width -le 0) { return 4 }
    return [math]::Max(1, [int][math]::Floor(($width + 18) / 178))
}

function Move-LibrarySelection {
    param([int]$Delta)
    $count = $sync.LstLibraryGrid.Items.Count
    if ($count -eq 0) { return }
    $index = if ($sync.LstLibraryGrid.SelectedIndex -lt 0) { 0 } else { [math]::Min($count - 1, [math]::Max(0, $sync.LstLibraryGrid.SelectedIndex + $Delta)) }
    $sync.LstLibraryGrid.SelectedIndex = $index
    $sync.LstLibraryGrid.ScrollIntoView($sync.LstLibraryGrid.Items[$index])
}

function Enable-HorizontalWheelScroll {
    param([System.Windows.Controls.ListBox]$ListBox)
    if ($null -eq $ListBox) { return }
    $ListBox.Add_PreviewMouseWheel({
        param($sender, $e)
        $sv = Get-VisualScrollViewer -Root $sender
        if ($null -ne $sv) {
            $sync.ScrollAnim.Active = $false
            $deltaPx = -($e.Delta * 0.42)
            $newOffset = [math]::Min([math]::Max(0.0, $sv.HorizontalOffset + $deltaPx), $sv.ScrollableWidth)
            $sv.ScrollToHorizontalOffset($newOffset)
            $e.Handled = $true
        }
    })
}

function Update-CarouselArrows {
    param($ListBox, $BtnLeft, $BtnRight)
    $sv = Get-VisualScrollViewer -Root $ListBox
    if ($null -eq $sv) {
        if ($BtnLeft) { $BtnLeft.Visibility = 'Collapsed' }
        if ($BtnRight) { $BtnRight.Visibility = 'Collapsed' }
        return
    }
    if ($BtnLeft) { $BtnLeft.Visibility = if ($sv.HorizontalOffset -gt 4) { 'Visible' } else { 'Collapsed' } }
    if ($BtnRight) { $BtnRight.Visibility = if (($sv.ScrollableWidth -gt 4) -and ($sv.HorizontalOffset -lt ($sv.ScrollableWidth - 4))) { 'Visible' } else { 'Collapsed' } }
}

$sync.BtnNavHome.Add_Click({ Switch-MainView 'Home' })
$sync.BtnNavLibrary.Add_Click({ Switch-MainView 'Library' })
$sync.BtnNavExtractor.Add_Click({ Switch-MainView 'Extractor' })
if ($sync.BtnNavApps) { $sync.BtnNavApps.Add_Click({ Switch-MainView 'Apps' }) }

if ($sync.BtnOpenAppsDest) {
    $sync.BtnOpenAppsDest.Add_Click({
        $dest = Get-DefaultAppsRoot
        if (-not (Test-Path -LiteralPath $dest)) {
            New-Item -ItemType Directory -Path $dest -Force | Out-Null
        }
        Start-Process -FilePath 'explorer.exe' -ArgumentList "`"$dest`""
    })
}
if ($sync.BtnRefreshApps) {
    $sync.BtnRefreshApps.Add_Click({
        Play-UiSfx -Kind 'select'
        Refresh-AppsView
    })
}
if ($sync.BtnLaunchSelectedApp) {
    $sync.BtnLaunchSelectedApp.Add_Click({
        Launch-SoftwareItem -AppItem $sync.LstAppsGrid.SelectedItem
    })
}
if ($sync.TxtAppsSearch) {
    $sync.TxtAppsSearch.Add_TextChanged({
        if ($sync.TxtAppsSearchPlaceholder) {
            $sync.TxtAppsSearchPlaceholder.Visibility = if ([string]::IsNullOrEmpty($sync.TxtAppsSearch.Text)) { 'Visible' } else { 'Collapsed' }
        }
        Apply-AppsFilter
    })
}
if ($sync.BtnAppsCatAll)      { $sync.BtnAppsCatAll.Add_Click({      $sync.AppsCategory = 'Tous';          Play-UiSfx -Kind 'select'; Apply-AppsFilter }) }
if ($sync.BtnAppsCatComm)     { $sync.BtnAppsCatComm.Add_Click({     $sync.AppsCategory = 'Communication'; Play-UiSfx -Kind 'select'; Apply-AppsFilter }) }
if ($sync.BtnAppsCatBrowser)  { $sync.BtnAppsCatBrowser.Add_Click({  $sync.AppsCategory = 'Navigateurs';   Play-UiSfx -Kind 'select'; Apply-AppsFilter }) }
if ($sync.BtnAppsCatCreative) { $sync.BtnAppsCatCreative.Add_Click({ $sync.AppsCategory = 'Création';      Play-UiSfx -Kind 'select'; Apply-AppsFilter }) }
if ($sync.BtnAppsCatMedia)    { $sync.BtnAppsCatMedia.Add_Click({    $sync.AppsCategory = 'Média';         Play-UiSfx -Kind 'select'; Apply-AppsFilter }) }
if ($sync.BtnAppsCatTools)    { $sync.BtnAppsCatTools.Add_Click({    $sync.AppsCategory = 'Outils';        Play-UiSfx -Kind 'select'; Apply-AppsFilter }) }

if ($sync.LstAppsGrid) {
    $sync.LstAppsGrid.Add_MouseDoubleClick({
        Launch-SoftwareItem -AppItem $sync.LstAppsGrid.SelectedItem
    })
}
if ($sync.BtnSeeAllGames) { $sync.BtnSeeAllGames.Add_Click({ $sync.OnlyFavorites = $false; $sync.ShowHidden = $false; $sync.PlatformFilter = 'All'; Apply-GamesFilter; Switch-MainView 'Library' }) }
if ($sync.BtnSeeAllRecent) { $sync.BtnSeeAllRecent.Add_Click({ $sync.OnlyFavorites = $false; $sync.ShowHidden = $false; $sync.PlatformFilter = 'All'; Apply-GamesFilter; Switch-MainView 'Library' }) }

$sync.TxtSearch.Add_TextChanged({
    $sync.TxtSearchPlaceholder.Visibility = if ([string]::IsNullOrEmpty($sync.TxtSearch.Text)) { 'Visible' } else { 'Collapsed' }
    Apply-GamesFilter
})

$sync.BtnFilterAll.Add_Click({ $sync.OnlyFavorites = $false; $sync.ShowHidden = $false; $sync.PlatformFilter = 'All'; Play-UiSfx -Kind 'select'; Apply-GamesFilter })
$sync.BtnFilterFav.Add_Click({ $sync.OnlyFavorites = $true;  $sync.ShowHidden = $false; $sync.PlatformFilter = 'All'; Play-UiSfx -Kind 'select'; Apply-GamesFilter })
if ($sync.BtnFilterSteam)  { $sync.BtnFilterSteam.Add_Click({  $sync.OnlyFavorites = $false; $sync.ShowHidden = $false; $sync.PlatformFilter = 'Steam';        Play-UiSfx -Kind 'select'; Apply-GamesFilter }) }
if ($sync.BtnFilterEpic)   { $sync.BtnFilterEpic.Add_Click({   $sync.OnlyFavorites = $false; $sync.ShowHidden = $false; $sync.PlatformFilter = 'Epic Games';   Play-UiSfx -Kind 'select'; Apply-GamesFilter }) }
if ($sync.BtnFilterDiskE)  { $sync.BtnFilterDiskE.Add_Click({  $sync.OnlyFavorites = $false; $sync.ShowHidden = $false; $sync.PlatformFilter = 'Disque E:';    Play-UiSfx -Kind 'select'; Apply-GamesFilter }) }
if ($sync.BtnFilterManual) { $sync.BtnFilterManual.Add_Click({ $sync.OnlyFavorites = $false; $sync.ShowHidden = $false; $sync.PlatformFilter = 'Ajout manuel'; Play-UiSfx -Kind 'select'; Apply-GamesFilter }) }
if ($sync.BtnFilterHidden) { $sync.BtnFilterHidden.Add_Click({ $sync.OnlyFavorites = $false; $sync.ShowHidden = $true;  $sync.PlatformFilter = 'All';          Play-UiSfx -Kind 'select'; Apply-GamesFilter }) }
if ($sync.BtnSortLibrary) {
    $sync.BtnSortLibrary.Add_Click({
        $sync.SortMode = if ($sync.SortMode -eq 'Name') { 'Playtime' } else { 'Name' }
        Play-UiSfx -Kind 'select'
        Apply-GamesFilter -PreserveName $(if ($sync.LstGames.SelectedItem) { $sync.LstGames.SelectedItem.Name } else { '' })
    })
}
if ($sync.BtnToggleSfx) {
    $sync.BtnToggleSfx.Add_Click({
        $sync.SfxEnabled = -not $sync.SfxEnabled
        $sync.BtnToggleSfx.Content = if ($sync.SfxEnabled) { '🔊 SFX' } else { '🔇 SFX' }
        if ($sync.SfxEnabled) { Play-UiSfx -Kind 'select' }
    })
}
if ($sync.BtnUnhideSelected) {
    $sync.BtnUnhideSelected.Add_Click({
        $target = if ($sync.LstLibraryGrid -and $sync.LstLibraryGrid.SelectedItem) { $sync.LstLibraryGrid.SelectedItem } else { $sync.LstGames.SelectedItem }
        if ($null -eq $target -or -not (Get-Command Toggle-GameHidden -ErrorAction SilentlyContinue)) { return }
        [void](Toggle-GameHidden -GameName $target.Name)
        Play-UiSfx -Kind 'select'
        Refresh-GamesLibrary
        if ($sync.ShowHidden -and $sync.FilteredGames.Count -eq 0) {
            $sync.ShowHidden = $false
            Apply-GamesFilter -PreserveName $target.Name
        }
        Show-PresetToast -Label "Réaffiché : $($target.Name)"
    })
}

if ($sync.BtnToggleHideGame) {
    $sync.BtnToggleHideGame.Add_Click({
        $sync.MoreActionsPopup.IsOpen = $false
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected -or -not (Get-Command Toggle-GameHidden -ErrorAction SilentlyContinue)) { return }
        $nowHid = Toggle-GameHidden -GameName $selected.Name
        Play-UiSfx -Kind 'back'
        Refresh-GamesLibrary
        Show-PresetToast -Label $(if ($nowHid) { "Masqué : $($selected.Name)" } else { "Réaffiché : $($selected.Name)" })
    })
}

$sync.IcLaunchers.AddHandler(
    [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,
    [System.Windows.RoutedEventHandler]{
        param($sender, $e)
        $cur = $e.OriginalSource -as [System.Windows.DependencyObject]
        while ($null -ne $cur -and -not ($cur -is [System.Windows.Controls.Button])) {
            $cur = [System.Windows.Media.VisualTreeHelper]::GetParent($cur)
        }
        $btn = $cur -as [System.Windows.Controls.Button]
        if ($btn -and $btn.Tag -and (Test-Path -LiteralPath ([string]$btn.Tag))) {
            Start-Process -FilePath ([string]$btn.Tag)
        }
    }
)

$window.Add_SizeChanged({
    if ($sync.OuterShell) {
        $sync.OuterShell.CornerRadius = if ($window.WindowState -eq 'Maximized') { [System.Windows.CornerRadius]::new(0) } else { [System.Windows.CornerRadius]::new(18) }
    }
    if ($sync.LstGames.SelectedItem) {
        Update-HeroPanLayout -GameItem $(if ($sync.CurrentHeroObj) { $sync.CurrentHeroObj } else { $sync.LstGames.SelectedItem }) -HeroBitmap $sync.BgImageFront.Source
    }
})

$sync.LstGames.Add_SelectionChanged({
    $game = $sync.LstGames.SelectedItem
    if ($null -eq $game) { return }

    $sync.HeroTitle.Text = $game.Name
    $sync.HeroPlatform.Text = $game.PlatformDisplay
    if ($sync.HeroTagline) { $sync.HeroTagline.Text = $game.Tagline }
    $sync.HeroFavBadge.Visibility = $game.StarVisibility
    $sync.BtnRemoveGame.Visibility = if ($game.IsManual) { 'Visible' } else { 'Collapsed' }
    $sync.TxtMenuFav.Text = if ($game.IsFavorite) { '★ Retirer des favoris' } else { '★ Ajouter aux favoris' }

    if ($game.HasIcon) {
        $sync.HeroIcon.Source = $game.IconImage
        $sync.HeroIcon.Visibility = 'Visible'
        $sync.HeroInitial.Visibility = 'Collapsed'
    } else {
        $sync.HeroIcon.Source = $null
        $sync.HeroIcon.Visibility = 'Collapsed'
        $sync.HeroInitial.Text = $game.FirstChar
        $sync.HeroInitial.Visibility = 'Visible'
    }

    if ($sync.HeroLogo) {
        $sync.HeroLogo.Source = $null
        $sync.HeroLogo.Visibility = 'Collapsed'
    }
    $sync.HeroTitle.Visibility = 'Visible'

    $heroPool = if (Get-Command Get-GameHeroPool -ErrorAction SilentlyContinue) { @(Get-GameHeroPool -GameItem $game) } else { @() }
    $activeHeroPath = $game.HeroPath
    $activeHeroObj = $game
    $activeAccent = $game.AccentColor

    if ($heroPool.Count -gt 0 -and -not $sync.BypassPoolOnce) {
        $lastHero = if ($sync.LastRandomHero.ContainsKey($game.Name)) { [string]$sync.LastRandomHero[$game.Name] } else { '' }
        $heroCandidates = if ($heroPool.Count -gt 1 -and $lastHero) { @($heroPool | Where-Object { $_.Path -ine $lastHero }) } else { $heroPool }
        if ($heroCandidates.Count -eq 0) { $heroCandidates = $heroPool }
        $pickedHero = $heroCandidates[(Get-Random -Minimum 0 -Maximum $heroCandidates.Count)]
        $sync.LastRandomHero[$game.Name] = $pickedHero.Path
        $activeHeroPath = $pickedHero.Path
        $activeHeroObj = [PSCustomObject]@{ HeroOffsetX = $pickedHero.OffsetX; HeroOffsetY = $pickedHero.OffsetY }
        try { $activeAccent = [WallpaperColorExtractorV2]::ExtractThemeColor($activeHeroPath, $game.AccentColor) } catch {}
    }

    $sync.CurrentHeroObj = $activeHeroObj
    $heroBmp = New-FrozenBitmapImage -Path $activeHeroPath
    Set-HeroBackground -GameItem $activeHeroObj -HeroBitmap $heroBmp
    Apply-DynamicAccentHex -HexColor $activeAccent
    if ($sync.BypassPoolOnce) { $sync.BypassPoolOnce = $false; if (Get-Command Stop-HeroVideo -ErrorAction SilentlyContinue) { Stop-HeroVideo } } else { Update-HeroVideoForGame -GameItem $game }

    $sync.BtnPlay.IsEnabled = $true
    Pick-AndPlayRandomGameMusic -GameItem $game

    if ($sync.HeroPlaytimeBadge -and $sync.TxtHeroPlaytime -and (Get-Command Format-PlaytimeBadge -ErrorAction SilentlyContinue)) {
        $ptEntry = if ($sync.PlaytimeMap.ContainsKey($game.Name)) { $sync.PlaytimeMap[$game.Name] } else { $null }
        $ptLabel = Format-PlaytimeBadge -Entry $ptEntry
        if ($ptLabel) {
            $sync.TxtHeroPlaytime.Text = $ptLabel
            $sync.HeroPlaytimeBadge.Visibility = 'Visible'
        } else {
            $sync.HeroPlaytimeBadge.Visibility = 'Collapsed'
        }
    }
    if ($sync.TxtMenuHide) {
        $isHid = ($null -ne $sync.HiddenSet -and $sync.HiddenSet.Contains($game.Name))
        $sync.TxtMenuHide.Text = if ($isHid) { '👁 Réafficher dans la bibliothèque' } else { '👁 Masquer de la bibliothèque' }
    }

    Play-UiSfx -Kind 'nav'
    Update-HeroDashes
    Scroll-CarouselToIndex -Index $sync.LstGames.SelectedIndex
})

Enable-HorizontalWheelScroll -ListBox $sync.LstGames
Enable-HorizontalWheelScroll -ListBox $sync.LstRecent

$sync.LstGames.AddHandler(
    [System.Windows.Controls.ScrollViewer]::ScrollChangedEvent,
    [System.Windows.Controls.ScrollChangedEventHandler]{
        param($s, $e)
        Update-CarouselArrows -ListBox $sync.LstGames -BtnLeft $sync.BtnScrollLeft -BtnRight $sync.BtnScrollRight
    }
)
$sync.LstRecent.AddHandler(
    [System.Windows.Controls.ScrollViewer]::ScrollChangedEvent,
    [System.Windows.Controls.ScrollChangedEventHandler]{
        param($s, $e)
        Update-CarouselArrows -ListBox $sync.LstRecent -BtnLeft $sync.BtnRecentLeft -BtnRight $sync.BtnRecentRight
    }
)

if ($sync.BtnScrollLeft) {
    $sync.BtnScrollLeft.Add_Click({
        $sv = Get-VisualScrollViewer -Root $sync.LstGames
        if ($null -ne $sv) { Smooth-ScrollToOffset -ScrollViewer $sv -Target ($sv.HorizontalOffset - 360) }
    })
}
if ($sync.BtnScrollRight) {
    $sync.BtnScrollRight.Add_Click({
        $sv = Get-VisualScrollViewer -Root $sync.LstGames
        if ($null -ne $sv) { Smooth-ScrollToOffset -ScrollViewer $sv -Target ($sv.HorizontalOffset + 360) }
    })
}
if ($sync.BtnRecentLeft) {
    $sync.BtnRecentLeft.Add_Click({
        $sv = Get-VisualScrollViewer -Root $sync.LstRecent
        if ($null -ne $sv) { Smooth-ScrollToOffset -ScrollViewer $sv -Target ($sv.HorizontalOffset - 380) }
    })
}
if ($sync.BtnRecentRight) {
    $sync.BtnRecentRight.Add_Click({
        $sv = Get-VisualScrollViewer -Root $sync.LstRecent
        if ($null -ne $sv) { Smooth-ScrollToOffset -ScrollViewer $sv -Target ($sv.HorizontalOffset + 380) }
    })
}

$sync.LstGames.Add_MouseDoubleClick({ Launch-GameItem -GameItem $sync.LstGames.SelectedItem })
$sync.LstRecent.Add_MouseDoubleClick({ Launch-GameItem -GameItem $sync.LstRecent.SelectedItem })
$sync.LstLibraryGrid.Add_MouseDoubleClick({ Launch-GameItem -GameItem $sync.LstLibraryGrid.SelectedItem })
$sync.LstRecent.Add_SelectionChanged({
    $game = $sync.LstRecent.SelectedItem
    if ($null -ne $game -and $sync.LstGames.SelectedItem -ne $game) {
        $sync.LstGames.SelectedItem = $game
        Scroll-CarouselToIndex -Index $sync.LstGames.SelectedIndex -AlwaysCenter
    }
})
$sync.LstLibraryGrid.Add_SelectionChanged({
    $game = $sync.LstLibraryGrid.SelectedItem
    if ($null -ne $game -and $sync.LstGames.SelectedItem -ne $game) { $sync.LstGames.SelectedItem = $game }
})
$sync.BtnPlay.Add_Click({ Launch-GameItem -GameItem $sync.LstGames.SelectedItem })

if ($sync.BtnQuickPreset) {
    $sync.BtnQuickPreset.Add_Click({
        try {
            $selected = $sync.LstGames.SelectedItem
            if ($null -eq $selected) { return }
            if (-not (Get-Command Get-GamePresets -ErrorAction SilentlyContinue)) {
                Open-CustomizeModal
                return
            }
            $presets = @(Get-GamePresets -GameItem $selected)
            if ($presets.Count -le 1) {
                Open-CustomizeModal
                return
            }
            $curIdx = if ($sync.ActivePresetIdx.ContainsKey($selected.Name)) { [int]$sync.ActivePresetIdx[$selected.Name] } else { -1 }
            $nextIdx = ($curIdx + 1) % $presets.Count
            $sync.ActivePresetIdx[$selected.Name] = $nextIdx
            $chosen = $presets[$nextIdx]
            $sync.BypassPoolOnce = $true
            Apply-GamePreset -GameItem $selected -Preset $chosen
            Refresh-GamesLibrary -SelectName $selected.Name
            Play-UiSfx -Kind 'select'
            Show-PresetToast -Label "Preset : $($chosen.Name)"
        } catch {
            Write-HubCrashLog "BtnQuickPreset Error: $($_.Exception.Message)"
            Open-CustomizeModal
        }
    })
}
if ($sync.BtnSavePreset) {
    $sync.BtnSavePreset.Add_Click({
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected -or -not (Get-Command Save-GamePreset -ErrorAction SilentlyContinue)) { return }
        $pName = $sync.TxtPresetName.Text.Trim()
        if ([string]::IsNullOrWhiteSpace($pName)) { $pName = "Preset $(Get-Date -Format 'HH:mm')" }
        Save-CropOffset
        $updated = $sync.LstGames.SelectedItem
        Save-GamePreset -GameName $updated.Name -PresetName $pName -HeroPath $updated.HeroPath -CardPath $updated.CardPath -LogoPath $updated.LogoPath -HeroOffsetX $updated.HeroOffsetX -HeroOffsetY $updated.HeroOffsetY
        Refresh-CustomizePresetsList
        Show-PresetToast -Label "Enregistré : $pName"
    })
}
if ($sync.IcGamePresets) {
    $sync.IcGamePresets.AddHandler(
        [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,
        [System.Windows.RoutedEventHandler]{
            param($sender, $e)
            $cur = $e.OriginalSource -as [System.Windows.DependencyObject]
            while ($null -ne $cur -and -not ($cur -is [System.Windows.Controls.Button])) {
                $cur = [System.Windows.Media.VisualTreeHelper]::GetParent($cur)
            }
            $btn = $cur -as [System.Windows.Controls.Button]
            $selected = $sync.LstGames.SelectedItem
            if ($null -eq $btn -or $null -eq $btn.Tag -or $null -eq $selected) { return }
            $preset = $btn.Tag
            if ($btn.Uid -eq 'delete') {
                Remove-GamePreset -GameName $selected.Name -PresetId $preset.Id
                Refresh-CustomizePresetsList
            } elseif ($btn.Uid -eq 'apply') {
                $sync.BypassPoolOnce = $true
                Apply-GamePreset -GameItem $selected -Preset $preset
                Refresh-GamesLibrary -SelectName $selected.Name
                Open-CustomizeModal
                Show-PresetToast -Label "Preset : $($preset.Name)"
            }
        }
    )
}

function Open-RenameModal {
    $selected = $sync.LstGames.SelectedItem
    if ($null -eq $selected) { return }
    $sync.MoreActionsPopup.IsOpen = $false
    $sync.TxtRenameInput.Text = $selected.Name
    $sync.TxtRenameError.Text = ''
    $sync.RenameOverlay.Visibility = 'Visible'
    $sync.TxtRenameInput.Focus()
    $sync.TxtRenameInput.SelectAll()
}

function Submit-RenameGame {
    $selected = $sync.LstGames.SelectedItem
    if ($null -eq $selected) { return }
    $newName = $sync.TxtRenameInput.Text.Trim()
    if ([string]::IsNullOrWhiteSpace($newName)) {
        $sync.TxtRenameError.Text = 'Entre un nom valide.'
        return
    }
    if (Save-GameRename -OldName $selected.Name -NewName $newName) {
        $sync.RenameOverlay.Visibility = 'Collapsed'
        Refresh-GamesLibrary -SelectName $newName
        Show-PresetToast -Label "Renommé : $newName"
    } else {
        $sync.TxtRenameError.Text = 'Impossible de renommer ce jeu.'
    }
}

if ($sync.BtnMenuRename) { $sync.BtnMenuRename.Add_Click({ Open-RenameModal }) }
if ($sync.BtnRenameCancel) { $sync.BtnRenameCancel.Add_Click({ $sync.RenameOverlay.Visibility = 'Collapsed' }) }
if ($sync.BtnRenameConfirm) { $sync.BtnRenameConfirm.Add_Click({ Submit-RenameGame }) }
if ($sync.TxtRenameInput) {
    $sync.TxtRenameInput.Add_KeyDown({
        param($s, $e)
        if ($e.Key -eq [System.Windows.Input.Key]::Enter) { Submit-RenameGame; $e.Handled = $true }
    })
}

$sync.BtnAddGame.Add_Click({ Open-AddGameModal })
$sync.BtnAddGameLib.Add_Click({ Open-AddGameModal })
$sync.BtnAddGameCancel.Add_Click({ $sync.AddGameOverlay.Visibility = 'Collapsed' })
$sync.BtnAddBrowseExe.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = 'Choisir l''exécutable du jeu'
    $dlg.Filter = 'Exécutables (*.exe)|*.exe|Raccourcis (*.lnk;*.url)|*.lnk;*.url|Tous (*.*)|*.*'
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $sync.TxtAddGamePath.Text = $dlg.FileName
        if ([string]::IsNullOrWhiteSpace($sync.TxtAddGameName.Text)) {
            $sync.TxtAddGameName.Text = [System.IO.Path]::GetFileNameWithoutExtension($dlg.FileName)
        }
        $sync.TxtAddGameError.Text = ''
    }
})
$sync.BtnAddBrowseFolder.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = 'Choisir le dossier du jeu'
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $exe = Find-BestGameExe -GameDir $dlg.SelectedPath
        if ($exe) {
            $sync.TxtAddGamePath.Text = $exe
            if ([string]::IsNullOrWhiteSpace($sync.TxtAddGameName.Text)) {
                $sync.TxtAddGameName.Text = Split-Path -Leaf $dlg.SelectedPath
            }
            $sync.TxtAddGameError.Text = ''
        } else {
            $sync.TxtAddGameError.Text = 'Aucun exécutable trouvé dans ce dossier.'
        }
    }
})
$sync.BtnAddGameConfirm.Add_Click({ Submit-AddGame })
$sync.BtnRemoveGame.Add_Click({
    $selected = $sync.LstGames.SelectedItem
    if ($null -eq $selected -or -not $selected.IsManual) { return }
    $answer = [System.Windows.MessageBox]::Show("Retirer « $($selected.Name) » de la bibliothèque ?", 'Retirer le jeu', 'YesNo', 'Question')
    if ($answer -eq [System.Windows.MessageBoxResult]::Yes) {
        Remove-ManualGame -Name $selected.Name
        Refresh-GamesLibrary
    }
})
$sync.BtnRefreshGames.Add_Click({ Refresh-GamesLibrary -AutoSyncMissing })

$sync.BtnPlayPause.Add_Click({
    $sync.IsMuted = -not $sync.IsMuted
    if ($sync.IsMuted) {
        $sync.BtnPlayPause.Content = '▶'
        Start-AudioFadeOutPause
    } else {
        $sync.BtnPlayPause.Content = '❚❚'
        if ($sync.CurrentMusicPath) {
            Start-AudioFadeInResume -TrackPath $sync.CurrentMusicPath
        }
    }
})
try {
    $initPerfCfg = Get-HubSettings
    if ($initPerfCfg -and $initPerfCfg.PSObject.Properties['MusicVolume'] -and $null -ne $initPerfCfg.MusicVolume) {
        $savedVol = [math]::Max(0.0, [math]::Min(1.0, [double]$initPerfCfg.MusicVolume))
        if ($sync.SldVolume) { $sync.SldVolume.Value = $savedVol }
        if ($sync.TxtVolumePct) { $sync.TxtVolumePct.Text = "$([math]::Round($savedVol * 100))%" }
        $sync.AudioFade.TargetVol = $savedVol
    }
} catch {}
$sync.SldVolume.Add_ValueChanged({
    param($sender, $e)
    if ($sync.TxtVolumePct) { $sync.TxtVolumePct.Text = "$([math]::Round($sender.Value * 100))%" }
    $sync.AudioFade.TargetVol = $sender.Value
    if (-not $sync.IsMuted -and $sync.AudioFade.Mode -eq 'None') {
        $player.Volume = $sender.Value
    }
    try {
        $cfgVol = Get-HubSettings
        $cfgVol | Add-Member -NotePropertyName MusicVolume -NotePropertyValue ([math]::Round([double]$sender.Value, 3)) -Force
        Save-HubSettings -Settings $cfgVol
    } catch {}
})
if ($sync.SldMusicSeek) {
    $sync.SldMusicSeek.Add_PreviewMouseLeftButtonDown({ $sync.IsSeekingMusic = $true })
    $sync.SldMusicSeek.Add_PreviewMouseLeftButtonUp({
        $sync.IsSeekingMusic = $false
        try {
            if ($player.NaturalDuration.HasTimeSpan) {
                $durSec = $player.NaturalDuration.TimeSpan.TotalSeconds
                $posSec = ($sync.SldMusicSeek.Value / 100.0) * $durSec
                $player.Position = [TimeSpan]::FromSeconds($posSec)
            }
        } catch {}
    })
}
$musicSeekTimer = New-Object System.Windows.Threading.DispatcherTimer
$musicSeekTimer.Interval = [TimeSpan]::FromMilliseconds(450)
$musicSeekTimer.Add_Tick({
    if ($sync.IsSeekingMusic -or -not $sync.CurrentMusicPath) { return }
    try {
        if ($player.NaturalDuration.HasTimeSpan) {
            $dur = $player.NaturalDuration.TimeSpan
            $pos = $player.Position
            if ($dur.TotalSeconds -gt 0) {
                if ($sync.SldMusicSeek) {
                    $sync.SldMusicSeek.Value = [math]::Min(100.0, [math]::Max(0.0, ($pos.TotalSeconds / $dur.TotalSeconds) * 100.0))
                }
                if ($sync.TxtTrackTime) {
                    $sync.TxtTrackTime.Text = "{0:mm\:ss} / {1:mm\:ss}" -f $pos, $dur
                }
            }
        }
    } catch {}
})
$musicSeekTimer.Start()
$switchTrackAction = {
    $game = $sync.LstGames.SelectedItem
    if ($null -ne $game) { Pick-AndPlayRandomGameMusic -GameItem $game -ForcePlay }
}
$sync.BtnMusicNext.Add_Click($switchTrackAction)
$sync.BtnMusicPrev.Add_Click($switchTrackAction)

$sync.BtnFav.Add_Click({
    $selected = $sync.LstGames.SelectedItem
    if ($null -eq $selected) { return }
    $favorites = Get-SafeStringHashSet (Get-GameFavorites)
    if ($favorites.Contains($selected.Name)) { [void]$favorites.Remove($selected.Name) }
    else { [void]$favorites.Add($selected.Name) }
    Save-GameFavorites -FavoritesSet $favorites
    Refresh-GamesLibrary -SelectName $selected.Name
})
$sync.BtnOpenGameDir.Add_Click({
    $selected = $sync.LstGames.SelectedItem
    if ($null -ne $selected -and $selected.FolderPath -and (Test-Path -LiteralPath $selected.FolderPath)) {
        Start-Process -FilePath explorer.exe -ArgumentList $selected.FolderPath
    }
})
$sync.BtnMenuMusic.Add_Click({
    $sync.MoreActionsPopup.IsOpen = $false
    $selected = $sync.LstGames.SelectedItem
    if ($null -eq $selected) { return }
    Start-BackgroundMusicSearch -GameItem $selected -Force -MaxTracks 5 -OnNotFoundPrompt
})
$sync.BtnMore.Add_Click({ $sync.MoreActionsPopup.IsOpen = -not $sync.MoreActionsPopup.IsOpen })
$sync.BtnMenuCustomize.Add_Click({
    try {
        if ($sync.MoreActionsPopup) { $sync.MoreActionsPopup.IsOpen = $false }
        if ($sync.IcOfficialProposals) { $sync.IcOfficialProposals.ItemsSource = $null }
        Open-CustomizeModal
    } catch {
        if (Get-Command Write-HubCrashLog -ErrorAction SilentlyContinue) { Write-HubCrashLog "BtnMenuCustomize Error: $($_.Exception.Message)" }
        [void][System.Windows.MessageBox]::Show("Erreur : $($_.Exception.Message)", 'Presets & Visuels', 'OK', 'Warning')
    }
})
$sync.BtnCloseCustomize.Add_Click({ $sync.CustomizeOverlay.Visibility = 'Collapsed' })
$sync.BtnDoneCustomize.Add_Click({
    Save-CropOffset
    $sync.CustomizeOverlay.Visibility = 'Collapsed'
})

$sync.CropCanvas.Add_MouseLeftButtonDown({
    param($s, $e)
    $sync.CropDragging = $true
    $sync.CropStartPoint = $e.GetPosition($sync.CropCanvas)
    $sync.CropStartOffset = [System.Windows.Point]::new($sync.CropPan.X, $sync.CropPan.Y)
    [void]$sync.CropCanvas.CaptureMouse()
})
$sync.CropCanvas.Add_MouseMove({
    param($s, $e)
    if (-not $sync.CropDragging) { return }
    $pos = $e.GetPosition($sync.CropCanvas)
    $maxPanX = [math]::Max(0, $sync.ImgPreviewHero.Width - $sync.CropCanvas.ActualWidth)
    $maxPanY = [math]::Max(0, $sync.ImgPreviewHero.Height - $sync.CropCanvas.ActualHeight)
    $newX = [math]::Max(-$maxPanX, [math]::Min(0, $sync.CropStartOffset.X + ($pos.X - $sync.CropStartPoint.X)))
    $newY = [math]::Max(-$maxPanY, [math]::Min(0, $sync.CropStartOffset.Y + ($pos.Y - $sync.CropStartPoint.Y)))
    $sync.CropPan.X = $newX
    $sync.CropPan.Y = $newY
    $sync.CropCurrentOffsetX = $newX
    $sync.CropCurrentOffsetY = $newY
})
$sync.CropCanvas.Add_MouseLeftButtonUp({
    if ($sync.CropDragging) {
        $sync.CropDragging = $false
        $sync.CropCanvas.ReleaseMouseCapture()
    }
})

function Set-CustomGameImageFile {
    param([string]$Kind, [string]$SourcePath)
    $selected = $sync.LstGames.SelectedItem
    if ($null -eq $selected -or [string]::IsNullOrWhiteSpace($SourcePath) -or -not (Test-Path -LiteralPath $SourcePath)) { return }
    New-Item -ItemType Directory -Path $script:CustomDir -Force | Out-Null
    $key = Get-SafeAssetKey -Name $selected.Name
    $ext = [System.IO.Path]::GetExtension($SourcePath)
    if ([string]::IsNullOrWhiteSpace($ext)) { $ext = '.png' }
    $destPath = Join-Path $script:CustomDir "${key}_${Kind}_${([DateTime]::UtcNow.Ticks)}$ext"
    Copy-Item -LiteralPath $SourcePath -Destination $destPath -Force

    if ($Kind -eq 'hero') {
        Save-CustomGameOverride -GameName $selected.Name -HeroPath $destPath -HeroOffsetX 0.5 -HeroOffsetY 0.5
        Refresh-GamesLibrary -SelectName $selected.Name
        Open-CustomizeModal
    } else {
        Save-CustomGameOverride -GameName $selected.Name -CardPath $destPath
        $sync.ImgPreviewCard.Source = New-FrozenBitmapImage -Path $destPath
        Refresh-GamesLibrary -SelectName $selected.Name
    }
}

$sync.BtnBrowseHero.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = 'Images|*.png;*.jpg;*.jpeg;*.bmp'
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { Set-CustomGameImageFile -Kind 'hero' -SourcePath $dlg.FileName }
})
$sync.BtnBrowseCard.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = 'Images|*.png;*.jpg;*.jpeg;*.bmp'
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { Set-CustomGameImageFile -Kind 'card' -SourcePath $dlg.FileName }
})
if ($sync.BtnCenterHero) {
    $sync.BtnCenterHero.Add_Click({
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected) { return }
        Save-CustomGameOverride -GameName $selected.Name -HeroOffsetX 0.5 -HeroOffsetY 0.5
        Refresh-GamesLibrary -SelectName $selected.Name
        Open-CustomizeModal
    })
}
$sync.BtnSearchOfficial.Add_Click({
    $q = $sync.TxtOfficialSearch.Text
    if ([string]::IsNullOrWhiteSpace($q)) { return }
    $sync.BtnSearchOfficial.IsEnabled = $false
    try { $sync.IcOfficialProposals.ItemsSource = @(Search-SteamOfficialAssets -Query $q) }
    finally { $sync.BtnSearchOfficial.IsEnabled = $true }
})
$sync.BtnUseExeIcon.Add_Click({
    $selected = $sync.LstGames.SelectedItem
    if ($null -eq $selected) { return }
    $iconSrc = $null
    $iconIdx = 0
    if ($selected.PSObject.Properties['ExePath'] -and $selected.ExePath -and (Test-Path -LiteralPath $selected.ExePath)) {
        $iconSrc = $selected.ExePath
    } elseif ($selected.ShortcutPath -and (Test-Path -LiteralPath $selected.ShortcutPath)) {
        if ($selected.ShortcutPath -match '\.exe$') {
            $iconSrc = $selected.ShortcutPath
        } else {
            $meta = Resolve-ShortcutMeta -FileInfo (Get-Item -LiteralPath $selected.ShortcutPath)
            $iconSrc = $meta.IconPath
            $iconIdx = $meta.IconIndex
        }
    }
    if ((-not $iconSrc -or -not (Test-Path -LiteralPath $iconSrc)) -and $selected.FolderPath) {
        $iconSrc = Find-BestGameExe -GameDir $selected.FolderPath
    }
    if (-not $iconSrc -or -not (Test-Path -LiteralPath $iconSrc)) {
        [void][System.Windows.MessageBox]::Show("Aucun exécutable ou icône trouvé pour ce jeu.", "Icône du jeu", "OK", "Information")
        return
    }
    New-Item -ItemType Directory -Path $script:CustomDir -Force | Out-Null
    $key = Get-SafeAssetKey -Name $selected.Name
    $icoTmp = Join-Path $script:CustomDir "${key}_exe_ico.png"
    $cardOut = Join-Path $script:CustomDir "${key}_exe_card_${([DateTime]::UtcNow.Ticks)}.png"
    if ([HiResIconLoaderV2]::SaveIconPng($iconSrc, $iconIdx, $icoTmp)) {
        [CardEmblemGeneratorV2]::GenerateDistinctCard($cardOut, $selected.Name, $selected.AccentColor, $icoTmp, [math]::Abs($selected.Name.GetHashCode()))
        Save-CustomGameOverride -GameName $selected.Name -CardPath $cardOut
        $sync.ImgPreviewCard.Source = New-FrozenBitmapImage -Path $cardOut
        Refresh-GamesLibrary -SelectName $selected.Name
    }
})

function Download-SteamAssetFile {
    param([string[]]$Urls, [string]$DestPath)
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    foreach ($u in $Urls) {
        if ([string]::IsNullOrWhiteSpace($u) -or $u -notmatch '^https?://') { continue }
        try {
            Invoke-WebRequest -Uri $u -OutFile $DestPath -TimeoutSec 12 -UseBasicParsing
            if ((Test-Path -LiteralPath $DestPath) -and (Get-Item -LiteralPath $DestPath).Length -gt 1024) { return $true }
            Remove-Item -LiteralPath $DestPath -Force -ErrorAction SilentlyContinue
        } catch {
            Remove-Item -LiteralPath $DestPath -Force -ErrorAction SilentlyContinue
        }
    }
    return $false
}

$sync.IcOfficialProposals.AddHandler(
    [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,
    [System.Windows.RoutedEventHandler]{
        param($sender, $e)
        $cur = $e.OriginalSource -as [System.Windows.DependencyObject]
        while ($null -ne $cur -and -not ($cur -is [System.Windows.Controls.Button])) {
            $cur = [System.Windows.Media.VisualTreeHelper]::GetParent($cur)
        }
        $btn = $cur -as [System.Windows.Controls.Button]
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $btn -or $null -eq $btn.Tag -or $null -eq $selected) { return }

        $hit = $btn.Tag
        $kind = [string]$btn.Uid
        if ([string]::IsNullOrWhiteSpace($kind)) {
            $lbl = [string]$btn.Content
            $kind = if ($lbl -match 'Combo') { 'combo' } elseif ($lbl -match 'Banni') { 'hero' } elseif ($lbl -match 'Logo') { 'logo' } else { 'card' }
        }

        $appId = Get-SafeProp $hit 'SteamId'
        $hitTitle = [string](Get-SafeProp $hit 'Title')
        if ([string]::IsNullOrWhiteSpace($hitTitle)) { $hitTitle = $selected.Name }

        $heroUrls = @(
            [string](Get-SafeProp $hit 'HeroUrl'),
            [string](Get-SafeProp $hit 'HeroFallbackUrl'),
            $(if ($appId) { "https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/$appId/library_hero_2x.jpg" } else { '' }),
            $(if ($appId) { "https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/$appId/library_hero.jpg" } else { '' }),
            $(if ($appId) { "https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/$appId/page_bg_raw.jpg" } else { '' })
        )
        $cardUrls = @(
            [string](Get-SafeProp $hit 'CardUrl'),
            $(if ($appId) { "https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/$appId/library_600x900_2x.jpg" } else { '' }),
            $(if ($appId) { "https://cdn.cloudflare.steamstatic.com/steam/apps/$appId/library_600x900.jpg" } else { '' })
        )
        $logoUrls = @(
            [string](Get-SafeProp $hit 'LogoUrl'),
            $(if ($appId) { "https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/$appId/logo.png" } else { '' })
        )

        New-Item -ItemType Directory -Path $script:CustomDir -Force | Out-Null
        $key = Get-SafeAssetKey -Name $selected.Name
        $ticks = [DateTime]::UtcNow.Ticks

        if ($kind -eq 'combo') {
            $heroDest = Join-Path $script:CustomDir "${key}_hero_${ticks}.jpg"
            $cardDest = Join-Path $script:CustomDir "${key}_card_${ticks}.jpg"
            $logoDest = Join-Path $script:CustomDir "${key}_logo_${ticks}.png"
            $okH = Download-SteamAssetFile -Urls $heroUrls -DestPath $heroDest
            $okC = Download-SteamAssetFile -Urls $cardUrls -DestPath $cardDest
            $okL = Download-SteamAssetFile -Urls $logoUrls -DestPath $logoDest
            if (-not $okH -and -not $okC -and -not $okL) {
                [void][System.Windows.MessageBox]::Show("Aucun visuel officiel disponible sur Steam pour « $hitTitle ».", 'Propositions officielles', 'OK', 'Information')
                return
            }
            $finalH = if ($okH) { $heroDest } else { $selected.HeroPath }
            $finalC = if ($okC) { $cardDest } else { $selected.CardPath }
            $finalL = if ($okL) { $logoDest } else { $selected.LogoPath }
            Save-CustomGameOverride -GameName $selected.Name -HeroPath $finalH -CardPath $finalC -LogoPath $finalL -HeroOffsetX 0.5 -HeroOffsetY 0.5
            if (Get-Command Save-GamePreset -ErrorAction SilentlyContinue) {
                Save-GamePreset -GameName $selected.Name -PresetName "Steam : $hitTitle" -HeroPath $finalH -CardPath $finalC -LogoPath $finalL -HeroOffsetX 0.5 -HeroOffsetY 0.5
            }
            Refresh-GamesLibrary -SelectName $selected.Name
            Open-CustomizeModal
            Show-PresetToast -Label 'Combo Steam enregistré'
            return
        }

        if ($kind -eq 'hero') {
            $dest = Join-Path $script:CustomDir "${key}_hero_${ticks}.jpg"
            if (Download-SteamAssetFile -Urls $heroUrls -DestPath $dest) {
                Save-CustomGameOverride -GameName $selected.Name -HeroPath $dest -HeroOffsetX 0.5 -HeroOffsetY 0.5
                Refresh-GamesLibrary -SelectName $selected.Name
                Open-CustomizeModal
            }
        } elseif ($kind -eq 'logo') {
            $dest = Join-Path $script:CustomDir "${key}_logo_${ticks}.png"
            if (Download-SteamAssetFile -Urls $logoUrls -DestPath $dest) {
                Save-CustomGameOverride -GameName $selected.Name -LogoPath $dest
                Refresh-GamesLibrary -SelectName $selected.Name
                Show-PresetToast -Label 'Logo enregistré'
            }
        } else {
            $dest = Join-Path $script:CustomDir "${key}_card_${ticks}.jpg"
            if (Download-SteamAssetFile -Urls $cardUrls -DestPath $dest) {
                Save-CustomGameOverride -GameName $selected.Name -CardPath $dest
                $sync.ImgPreviewCard.Source = New-FrozenBitmapImage -Path $dest
                Refresh-GamesLibrary -SelectName $selected.Name
            }
        }
    }
)

function Load-SgdbAssetsForGameId {
    param([int]$GameId, [string]$GameLabel)
    $key = if ($sync.TxtSgdbKey) { $sync.TxtSgdbKey.Text.Trim() } else { Get-SgdbApiKey }
    if ([string]::IsNullOrWhiteSpace($key)) { return }
    $sync.TxtSgdbStatus.Text = "Chargement des visuels HD pour « $GameLabel »..."
    $heroes = @(Get-SgdbAssetsForGame -GameId $GameId -Kind 'hero' -ApiKey $key)
    $cards  = @(Get-SgdbAssetsForGame -GameId $GameId -Kind 'card' -ApiKey $key)
    $sync.IcSgdbHeroes.ItemsSource = $heroes
    $sync.IcSgdbCards.ItemsSource = $cards
    $sync.LblSgdbHeroes.Visibility = if ($heroes.Count -gt 0) { 'Visible' } else { 'Collapsed' }
    $sync.LblSgdbCards.Visibility  = if ($cards.Count -gt 0) { 'Visible' } else { 'Collapsed' }
    $sync.TxtSgdbStatus.Text = "$($heroes.Count) bannière(s) HD et $($cards.Count) icône(s) trouvées pour « $GameLabel »."
}

if ($sync.BtnGetSgdbKey) {
    $sync.BtnGetSgdbKey.Add_Click({
        Start-Process 'https://www.steamgriddb.com/profile/preferences/api'
        if ($sync.TxtSgdbStatus) {
            $sync.TxtSgdbStatus.Text = 'Connecte-toi avec Steam sur la page ouverte, génère ta clé API, puis colle-la ici et clique Enregistrer.'
        }
        if ($sync.TxtSgdbKey) { $sync.TxtSgdbKey.Focus() | Out-Null }
    })
}
if ($sync.BtnSaveSgdbKey) {
    $sync.BtnSaveSgdbKey.Add_Click({
        $k = $sync.TxtSgdbKey.Text.Trim()
        Save-SgdbApiKey -ApiKey $k
        $sync.TxtSgdbStatus.Text = if ($k) { 'Clé API SteamGridDB enregistrée ! Tu peux lancer une recherche.' } else { 'Clé API effacée.' }
    })
}
if ($sync.BtnSearchSgdb) {
    $sync.BtnSearchSgdb.Add_Click({
        $k = $sync.TxtSgdbKey.Text.Trim()
        if ([string]::IsNullOrWhiteSpace($k)) {
            try {
                $clip = [System.Windows.Clipboard]::GetText().Trim()
                if ($clip -match '^[a-fA-F0-9]{32}$') {
                    $k = $clip
                    $sync.TxtSgdbKey.Text = $k
                }
            } catch {}
        }
        if ([string]::IsNullOrWhiteSpace($k)) {
            $sync.TxtSgdbStatus.Text = 'Clé API requise : clique sur « Obtenir une clé » (gratuit avec Steam) puis colle-la ici.'
            $ans = [System.Windows.MessageBox]::Show(
                "Tu n'as pas encore de clé API SteamGridDB (gratuite, 30 secondes avec un compte Steam).`n`nVeux-tu ouvrir la page pour obtenir ta clé maintenant ?",
                'Clé API SteamGridDB',
                'YesNo',
                'Information'
            )
            if ($ans -eq 'Yes') {
                Start-Process 'https://www.steamgriddb.com/profile/preferences/api'
                if ($sync.TxtSgdbKey) { $sync.TxtSgdbKey.Focus() | Out-Null }
            }
            return
        }
        Save-SgdbApiKey -ApiKey $k
        $q = $sync.TxtSgdbSearch.Text.Trim()
        if ([string]::IsNullOrWhiteSpace($q)) { return }
        $sync.BtnSearchSgdb.IsEnabled = $false
        try {
            $sync.TxtSgdbStatus.Text = "Recherche de « $q » sur SteamGridDB..."
            $gamesFound = @(Search-SgdbGames -Query $q -ApiKey $k)
            $sync.IcSgdbGames.ItemsSource = $gamesFound
            if ($gamesFound.Count -gt 0) {
                Load-SgdbAssetsForGameId -GameId $gamesFound[0].Id -GameLabel $gamesFound[0].Name
            } else {
                $sync.IcSgdbHeroes.ItemsSource = $null
                $sync.IcSgdbCards.ItemsSource = $null
                $sync.LblSgdbHeroes.Visibility = 'Collapsed'
                $sync.LblSgdbCards.Visibility = 'Collapsed'
                $sync.TxtSgdbStatus.Text = "Aucun jeu trouvé sur SteamGridDB pour « $q »."
            }
        } finally {
            $sync.BtnSearchSgdb.IsEnabled = $true
        }
    })
}
if ($sync.IcSgdbGames) {
    $sync.IcSgdbGames.AddHandler(
        [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,
        [System.Windows.RoutedEventHandler]{
            param($sender, $e)
            $cur = $e.OriginalSource -as [System.Windows.DependencyObject]
            while ($null -ne $cur -and -not ($cur -is [System.Windows.Controls.Button])) {
                $cur = [System.Windows.Media.VisualTreeHelper]::GetParent($cur)
            }
            $btn = $cur -as [System.Windows.Controls.Button]
            if ($btn -and $btn.Tag) { Load-SgdbAssetsForGameId -GameId $btn.Tag.Id -GameLabel $btn.Tag.Name }
        }
    )
}
$sgdbApplyAsset = [System.Windows.RoutedEventHandler]{
    param($sender, $e)
    $cur = $e.OriginalSource -as [System.Windows.DependencyObject]
    while ($null -ne $cur -and -not ($cur -is [System.Windows.Controls.Button])) {
        $cur = [System.Windows.Media.VisualTreeHelper]::GetParent($cur)
    }
    $btn = $cur -as [System.Windows.Controls.Button]
    $selected = $sync.LstGames.SelectedItem
    if ($null -eq $btn -or $null -eq $btn.Tag -or $null -eq $selected) { return }

    $asset = $btn.Tag
    $url = [string]$asset.Url
    $kind = [string]$asset.Kind
    New-Item -ItemType Directory -Path $script:CustomDir -Force | Out-Null
    $key = Get-SafeAssetKey -Name $selected.Name
    $ext = if ($url -match '\.png(\?|$)') { '.png' } else { '.jpg' }
    $destPath = Join-Path $script:CustomDir "${key}_sgdb_${kind}_${([DateTime]::UtcNow.Ticks)}$ext"

    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $url -OutFile $destPath -Headers @{ 'User-Agent' = 'GameHub/1.0' } -TimeoutSec 15 -UseBasicParsing
        if ((Test-Path -LiteralPath $destPath) -and (Get-Item -LiteralPath $destPath).Length -gt 2048) {
            if ($kind -eq 'hero') {
                if ($sync.ChkSgdbAddToPool -and $sync.ChkSgdbAddToPool.IsChecked) {
                    [void](Add-GameHeroToPool -GameName $selected.Name -SourcePath $destPath -OffsetX 0.5 -OffsetY 0.5)
                    Refresh-CustomizePoolsUi
                    Show-PresetToast -Label "Ajouté aux fonds aléatoires ($($asset.Resolution))"
                } else {
                    Save-CustomGameOverride -GameName $selected.Name -HeroPath $destPath -HeroOffsetX 0.5 -HeroOffsetY 0.5
                    Refresh-GamesLibrary -SelectName $selected.Name
                    Open-CustomizeModal
                    Show-PresetToast -Label "Bannière HD appliquée ($($asset.Resolution))"
                }
            } else {
                Save-CustomGameOverride -GameName $selected.Name -CardPath $destPath
                $sync.ImgPreviewCard.Source = New-FrozenBitmapImage -Path $destPath
                Refresh-GamesLibrary -SelectName $selected.Name
                Show-PresetToast -Label "Icône appliquée ($($asset.Resolution))"
            }
        }
    } catch {
        [void][System.Windows.MessageBox]::Show("Téléchargement SteamGridDB impossible : $($_.Exception.Message)", 'SteamGridDB', 'OK', 'Warning')
    }
}
if ($sync.IcSgdbHeroes) { $sync.IcSgdbHeroes.AddHandler([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent, $sgdbApplyAsset) }
if ($sync.IcSgdbCards)  { $sync.IcSgdbCards.AddHandler([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent, $sgdbApplyAsset) }

if ($sync.BtnAddHeroPool) {
    $sync.BtnAddHeroPool.Add_Click({
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected) { return }
        $dlg = New-Object System.Windows.Forms.OpenFileDialog
        $dlg.Title = "Choisir plusieurs fonds pour $($selected.Name)"
        $dlg.Filter = 'Images|*.png;*.jpg;*.jpeg;*.bmp'
        $dlg.Multiselect = $true
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            foreach ($f in $dlg.FileNames) {
                [void](Add-GameHeroToPool -GameName $selected.Name -SourcePath $f -OffsetX 0.5 -OffsetY 0.5 -CopyToCustom)
            }
            Refresh-CustomizePoolsUi
            Show-PresetToast -Label "+$($dlg.FileNames.Count) fond(s) en rotation"
        }
    })
}
if ($sync.BtnAddCurrentHeroPool) {
    $sync.BtnAddCurrentHeroPool.Add_Click({
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected) { return }
        Save-CropOffset
        $updated = $sync.LstGames.SelectedItem
        if ($updated.HeroPath) {
            [void](Add-GameHeroToPool -GameName $updated.Name -SourcePath $updated.HeroPath -OffsetX $updated.HeroOffsetX -OffsetY $updated.HeroOffsetY)
            Refresh-CustomizePoolsUi
            Show-PresetToast -Label 'Fond actuel ajouté à la rotation'
        }
    })
}
if ($sync.IcHeroPool) {
    $sync.IcHeroPool.AddHandler(
        [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,
        [System.Windows.RoutedEventHandler]{
            param($sender, $e)
            $cur = $e.OriginalSource -as [System.Windows.DependencyObject]
            while ($null -ne $cur -and -not ($cur -is [System.Windows.Controls.Button])) {
                $cur = [System.Windows.Media.VisualTreeHelper]::GetParent($cur)
            }
            $btn = $cur -as [System.Windows.Controls.Button]
            $selected = $sync.LstGames.SelectedItem
            if ($null -eq $btn -or $null -eq $btn.Tag -or $null -eq $selected) { return }
            $item = $btn.Tag
            if ($btn.Uid -eq 'delete') {
                Remove-GameHeroFromPool -GameName $selected.Name -HeroId $item.Id
                Refresh-CustomizePoolsUi
            } elseif ($btn.Uid -eq 'preview') {
                $heroObj = [PSCustomObject]@{ HeroOffsetX = $item.OffsetX; HeroOffsetY = $item.OffsetY }
                $sync.CurrentHeroObj = $heroObj
                $bmp = New-FrozenBitmapImage -Path $item.Path
                Set-HeroBackground -GameItem $heroObj -HeroBitmap $bmp
                try { Apply-DynamicAccentHex -HexColor ([WallpaperColorExtractorV2]::ExtractThemeColor($item.Path, $selected.AccentColor)) } catch {}
            }
        }
    )
}
if ($sync.BtnAddMusicPool) {
    $sync.BtnAddMusicPool.Add_Click({
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected) { return }
        $dlg = New-Object System.Windows.Forms.OpenFileDialog
        $dlg.Title = "Choisir plusieurs musiques pour $($selected.Name)"
        $dlg.Filter = 'Audio|*.mp3;*.wav;*.m4a;*.flac;*.wma;*.ogg|Tous (*.*)|*.*'
        $dlg.Multiselect = $true
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            $added = Add-GameMusicToPool -GameName $selected.Name -Paths $dlg.FileNames
            Refresh-CustomizePoolsUi
            Pick-AndPlayRandomGameMusic -GameItem $selected -ForcePlay
            Show-PresetToast -Label "+$added musique(s) ajoutée(s)"
        }
    })
}
if ($sync.BtnAddMusicFolder) {
    $sync.BtnAddMusicFolder.Add_Click({
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected) { return }
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = "Choisir un dossier contenant les musiques / OST de $($selected.Name)"
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            $extOk = @('.mp3', '.wav', '.m4a', '.flac', '.wma', '.ogg')
            $files = @(Get-ChildItem -LiteralPath $dlg.SelectedPath -Recurse -File -ErrorAction SilentlyContinue |
                Where-Object { $extOk -contains $_.Extension.ToLowerInvariant() } |
                Select-Object -ExpandProperty FullName)
            if ($files.Count -gt 0) {
                $added = Add-GameMusicToPool -GameName $selected.Name -Paths $files
                Refresh-CustomizePoolsUi
                Pick-AndPlayRandomGameMusic -GameItem $selected -ForcePlay
                Show-PresetToast -Label "+$added piste(s) importée(s)"
            } else {
                [void][System.Windows.MessageBox]::Show('Aucun fichier audio trouvé dans ce dossier.', 'Dossier OST', 'OK', 'Information')
            }
        }
    })
}
if ($sync.BtnScanMusicPool) {
    $sync.BtnScanMusicPool.Add_Click({
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected) { return }
        Start-BackgroundMusicSearch -GameItem $selected -Force -MaxTracks 5 -OnNotFoundPrompt
    })
}
if ($sync.IcMusicPool) {
    $sync.IcMusicPool.AddHandler(
        [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,
        [System.Windows.RoutedEventHandler]{
            param($sender, $e)
            $cur = $e.OriginalSource -as [System.Windows.DependencyObject]
            while ($null -ne $cur -and -not ($cur -is [System.Windows.Controls.Button])) {
                $cur = [System.Windows.Media.VisualTreeHelper]::GetParent($cur)
            }
            $btn = $cur -as [System.Windows.Controls.Button]
            $selected = $sync.LstGames.SelectedItem
            if ($null -eq $btn -or $null -eq $btn.Tag -or $null -eq $selected) { return }
            $track = $btn.Tag
            if ($btn.Uid -eq 'delete') {
                Remove-GameMusicFromPool -GameName $selected.Name -TrackPath $track.Path
                Refresh-CustomizePoolsUi
            } elseif ($btn.Uid -eq 'play') {
                Play-GameMusicTrack -GameItem $selected -TrackPath $track.Path -ForcePlay
            }
        }
    )
}

if ($sync.BtnAddVideoPool) {
    $sync.BtnAddVideoPool.Add_Click({
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected) { return }
        $dlg = New-Object System.Windows.Forms.OpenFileDialog
        $dlg.Title = "Choisir une ou plusieurs vidéos de fond pour $($selected.Name)"
        $dlg.Filter = 'Vidéos|*.mp4;*.wmv;*.mov;*.avi|Tous (*.*)|*.*'
        $dlg.Multiselect = $true
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            $added = Add-GameVideosToPool -GameName $selected.Name -Paths $dlg.FileNames
            Refresh-CustomizePoolsUi
            Start-HeroVideoFile -VideoPath $dlg.FileNames[0]
            Show-PresetToast -Label "+$added fond(s) vidéo ajouté(s)"
        }
    })
}
if ($sync.IcVideoPool) {
    $sync.IcVideoPool.AddHandler(
        [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,
        [System.Windows.RoutedEventHandler]{
            param($sender, $e)
            $cur = $e.OriginalSource -as [System.Windows.DependencyObject]
            while ($null -ne $cur -and -not ($cur -is [System.Windows.Controls.Button])) {
                $cur = [System.Windows.Media.VisualTreeHelper]::GetParent($cur)
            }
            $btn = $cur -as [System.Windows.Controls.Button]
            $selected = $sync.LstGames.SelectedItem
            if ($null -eq $btn -or $null -eq $btn.Tag -or $null -eq $selected) { return }
            $vid = $btn.Tag
            if ($btn.Uid -eq 'delete') {
                Remove-GameVideoFromPool -GameName $selected.Name -VideoPath $vid.Path
                Refresh-CustomizePoolsUi
                Update-HeroVideoForGame -GameItem $selected
            } elseif ($btn.Uid -eq 'play') {
                Start-HeroVideoFile -VideoPath $vid.Path
            }
        }
    )
}

function Invoke-SaveFolderPickerForSelected {
    param([switch]$RunBackupAfter)
    $selected = $sync.LstGames.SelectedItem
    if ($null -eq $selected) { return }
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = "Sélectionne le dossier contenant les sauvegardes de « $($selected.Name) »"
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $autoFlag = if ($sync.ChkAutoBackupSave) { [bool]$sync.ChkAutoBackupSave.IsChecked } else { $true }
        Set-GameSaveConfig -GameName $selected.Name -SaveFolder $dlg.SelectedPath -AutoBackup $autoFlag
        if ($RunBackupAfter) {
            $res = Invoke-GameSaveBackup -GameName $selected.Name
            Show-PresetToast -Label $(if ($res.Success) { 'Sauvegarde archivée (.zip)' } else { "Erreur : $($res.Message)" })
        }
        Refresh-CustomizePoolsUi
    }
}

if ($sync.BtnPickSaveFolder) { $sync.BtnPickSaveFolder.Add_Click({ Invoke-SaveFolderPickerForSelected }) }
if ($sync.ChkAutoBackupSave) {
    $sync.ChkAutoBackupSave.Add_Click({
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected) { return }
        Set-GameSaveConfig -GameName $selected.Name -AutoBackup ([bool]$sync.ChkAutoBackupSave.IsChecked)
    })
}
if ($sync.BtnBackupSaveNow) {
    $sync.BtnBackupSaveNow.Add_Click({
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected) { return }
        $cfg = Get-GameSaveConfig -GameName $selected.Name
        if ($null -eq $cfg -or [string]::IsNullOrWhiteSpace($cfg.SaveFolder)) {
            Invoke-SaveFolderPickerForSelected -RunBackupAfter
            return
        }
        $res = Invoke-GameSaveBackup -GameName $selected.Name
        Refresh-CustomizePoolsUi
        if ($res.Success) {
            Play-UiSfx -Kind 'select'
            Show-PresetToast -Label 'Backup .zip créé'
        } else {
            [void][System.Windows.MessageBox]::Show($res.Message, 'Backup sauvegarde', 'OK', 'Warning')
        }
    })
}
if ($sync.BtnOpenBackupsDir) {
    $sync.BtnOpenBackupsDir.Add_Click({
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected) { return }
        $dir = Get-GameBackupDir -GameName $selected.Name
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        Start-Process explorer.exe $dir
    })
}
if ($sync.BtnMenuBackupSave) {
    $sync.BtnMenuBackupSave.Add_Click({
        $sync.MoreActionsPopup.IsOpen = $false
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected) { return }
        $cfg = Get-GameSaveConfig -GameName $selected.Name
        if ($null -eq $cfg -or [string]::IsNullOrWhiteSpace($cfg.SaveFolder)) {
            Invoke-SaveFolderPickerForSelected -RunBackupAfter
            return
        }
        $res = Invoke-GameSaveBackup -GameName $selected.Name
        if ($res.Success) {
            Play-UiSfx -Kind 'select'
            Show-PresetToast -Label 'Sauvegarde archivée (.zip)'
        } else {
            [void][System.Windows.MessageBox]::Show($res.Message, 'Backup sauvegarde', 'OK', 'Warning')
        }
    })
}

$script:LiveWatcherTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:LiveWatcherTimer.Interval = [TimeSpan]::FromSeconds(3)
$script:LiveWatcherTimer.Add_Tick({
    try {
        if (-not $window.IsVisible -or $sync.IsRunning) { return }
        if ($sync.AddGameOverlay.Visibility -eq 'Visible' -or $sync.CustomizeOverlay.Visibility -eq 'Visible') { return }
        $sig = Get-ShortcutsSignature
        if ($sync.KnownShortcutSig -ne $sig) {
            $keepName = if ($sync.LstGames.SelectedItem) { $sync.LstGames.SelectedItem.Name } else { '' }
            Refresh-GamesLibrary -SelectName $keepName -AutoSyncMissing
            Play-UiSfx -Kind 'select'
            Show-PresetToast -Label 'Bibliothèque mise à jour'
        }
    } catch {}
})

$sync.BtnResetCustom.Add_Click({
    $selected = $sync.LstGames.SelectedItem
    if ($null -eq $selected) { return }
    Save-CustomGameOverride -GameName $selected.Name -Clear
    Refresh-GamesLibrary -SelectName $selected.Name
    Open-CustomizeModal
})

$sync.TopDragBar.Add_MouseLeftButtonDown({
    if ($_.ClickCount -eq 2) {
        $window.WindowState = if ($window.WindowState -eq 'Maximized') { 'Normal' } else { 'Maximized' }
    } elseif ($_.ButtonState -eq 'Pressed') {
        $window.DragMove()
    }
})
$sync.BtnMin.Add_Click({ $window.WindowState = 'Minimized' })
$sync.BtnMax.Add_Click({ $window.WindowState = if ($window.WindowState -eq 'Maximized') { 'Normal' } else { 'Maximized' } })
$sync.BtnClose.Add_Click({ $window.Close() })

$sync.BtnScan.Add_Click({ Refresh-ArchiveList; Append-Log 'Scan terminé.' })
$sync.ChkMinSize.Add_Click({ Refresh-ArchiveList })
$sync.BtnChangeDest.Add_Click({
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { $sync.TxtDest.Text = $dialog.SelectedPath }
})
$sync.BtnOpenDest.Add_Click({ if (Test-Path -LiteralPath $sync.TxtDest.Text) { Start-Process explorer.exe $sync.TxtDest.Text } })
$sync.BtnAddFolder.Add_Click({
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        if (-not $sync.ExtraFolders.Contains($dialog.SelectedPath)) { $sync.ExtraFolders.Add($dialog.SelectedPath) }
        Refresh-ArchiveList
    }
})
$sync.BtnCancel.Add_Click({ $sync.CancelState.Requested = $true; Append-Log 'Annulation demandée.' })

$sync.BtnExtract.Add_Click({
    if ($sync.IsRunning) { return }
    $selected = @($sync.Items | Where-Object { $_.Selected })
    if ($selected.Count -eq 0) {
        [void][System.Windows.MessageBox]::Show('Coche au moins une archive.', 'Extracteur', 'OK', 'Information')
        return
    }
    $destination = $sync.TxtDest.Text
    if (-not (Test-Path -LiteralPath ([System.IO.Path]::GetPathRoot($destination)))) {
        [void][System.Windows.MessageBox]::Show('Lecteur de destination inaccessible.', 'Extracteur', 'OK', 'Warning')
        return
    }

    $sync.IsRunning = $true
    $sync.CancelState.Requested = $false
    $sync.BtnExtract.IsEnabled = $false
    $sync.BtnCancel.IsEnabled = $true
    $sync.ProgressBar.IsIndeterminate = $false
    $sync.ProgressBar.Value = 0
    $sync.ExtractProgressPct = 0
    $sync.ExtractStatusText = "Préparation de l'extraction..."
    $sync.ExtractFinished = $false
    $sync.ExtractLogQueue = New-Object 'System.Collections.Concurrent.ConcurrentQueue[string]'

    $extractTimer = New-Object System.Windows.Threading.DispatcherTimer
    $extractTimer.Interval = [TimeSpan]::FromMilliseconds(150)
    $extractTimer.Add_Tick({
        param($sender, $e)
        $sync.ProgressBar.Value = [double]$sync.ExtractProgressPct
        $sync.TxtStatus.Text = [string]$sync.ExtractStatusText
        $msg = $null
        while ($sync.ExtractLogQueue.TryDequeue([ref]$msg)) {
            Append-Log $msg
        }
        if ($sync.ExtractFinished) {
            $sender.Stop()
            $sync.IsRunning = $false
            $sync.ProgressBar.IsIndeterminate = $false
            $sync.ProgressBar.Value = 100
            $sync.BtnExtract.IsEnabled = $true
            $sync.BtnCancel.IsEnabled = $false
            $sync.TxtStatus.Text = if ($sync.CancelState.Requested) { 'Annulé.' } else { 'Terminé !' }
            Refresh-ArchiveList
            Refresh-GamesLibrary
        }
    })
    $extractTimer.Start()

    $runspace = [runspacefactory]::CreateRunspace()
    $runspace.Open()
    $ps = [powershell]::Create()
    $ps.Runspace = $runspace
    [void]$ps.AddScript({
        param($State, $Archives, $Destination, $DeleteSource, $CreateShortcut)
        try {
            . $State.EnginePath
            $total = [math]::Max(1, $Archives.Count)
            $idx = 0
            foreach ($archive in $Archives) {
                if ($State.CancelState.Requested) { break }
                $idx++
                $State.ExtractStatusText = "Extraction $idx/$total : $($archive.Name) (0%)"
                $State.ExtractLogQueue.Enqueue("Début : $($archive.Name) ($($archive.SizeDisplay)) -> $Destination")
                $progressCb = {
                    param($pct, $detail)
                    $overall = [int](((($idx - 1) + ($pct / 100.0)) / $total) * 100)
                    $State.ExtractProgressPct = $overall
                    $State.ExtractStatusText = "Extraction $idx/$total : $($archive.Name) ($pct%)"
                }
                $res = Invoke-ArchiveExtractToDrive -ArchivePath $archive.FullPath -DestRoot $Destination -DeleteSource:$DeleteSource -CreateShortcut:$CreateShortcut -CancelState $State.CancelState -OnProgress $progressCb
                if ($res.Success) {
                    $State.ExtractLogQueue.Enqueue("Extrait : $($archive.Name) -> $($res.FinalPath)")
                    if ($res.RedistDir) {
                        $State.ExtractLogQueue.Enqueue("Dépendances détectées : $($res.RedistDir)")
                    }
                    if ($res.GameName) {
                        $State.ExtractStatusText = "Récupération des visuels : $($res.GameName)..."
                        $bestExe = Find-BestGameExe -GameDir $res.FinalPath
                        Sync-NewGameAssets -GameName $res.GameName -IconSourcePath $bestExe -GameFolder $res.FinalPath
                    }
                } else {
                    $State.ExtractLogQueue.Enqueue("Erreur : $($res.Message)")
                }
            }
        } catch {
            $State.ExtractLogQueue.Enqueue("Erreur fatale : $($_.Exception.Message)")
        } finally {
            $State.ExtractFinished = $true
        }
    }).AddArgument($sync).AddArgument($selected).AddArgument($destination).AddArgument([bool]$sync.ChkDeleteSource.IsChecked).AddArgument([bool]$sync.ChkCreateShortcut.IsChecked)
    [void]$ps.BeginInvoke()
})

function Refresh-PerfDiagnosticUi {
    $diag = Get-SystemPerfDiagnostic
    if ($sync.TxtPerfDisplay) {
        $sync.TxtPerfDisplay.Text = $diag.DisplayInfo
        $sync.TxtPerfDisplay.Foreground = if ($diag.DisplayAlert) {
            [System.Windows.Media.BrushConverter]::new().ConvertFromString('#FBBF24')
        } else {
            [System.Windows.Media.BrushConverter]::new().ConvertFromString('#4ADE80')
        }
    }
    if ($sync.TxtPerfPower) { $sync.TxtPerfPower.Text = $diag.PowerPlan }
    if ($sync.TxtPerfRam)   { $sync.TxtPerfRam.Text   = $diag.RamInfo }
    if ($sync.TxtPerfDiskE) { $sync.TxtPerfDiskE.Text = $diag.DiskEInfo }
    if ($sync.TxtPerfHeavy) { $sync.TxtPerfHeavy.Text = $diag.HeavyRunning }
}

function Open-PerfModal {
    if ($null -eq $sync.PerfOverlay) { return }
    $cfg = Get-HubSettings
    if ($sync.ChkPerfGameBoost)  { $sync.ChkPerfGameBoost.IsChecked  = [bool]$cfg.AutoGameBoost }
    if ($sync.ChkPerfHighPower)  { $sync.ChkPerfHighPower.IsChecked  = [bool]$cfg.AutoHighPerformance }
    if ($sync.ChkPerfPauseBg)    { $sync.ChkPerfPauseBg.IsChecked    = [bool]$cfg.PauseWallpaperEngine }
    if ($sync.TxtPerfCloseProcs) { $sync.TxtPerfCloseProcs.Text      = [string]$cfg.CloseProcessesText }
    Refresh-PerfDiagnosticUi
    $sync.PerfOverlay.Visibility = 'Visible'
}

if ($sync.BtnPerfBoost)       { $sync.BtnPerfBoost.Add_Click({ Open-PerfModal }) }
if ($sync.BtnClosePerf)       { $sync.BtnClosePerf.Add_Click({ $sync.PerfOverlay.Visibility = 'Collapsed' }) }
if ($sync.BtnDonePerf)        { $sync.BtnDonePerf.Add_Click({ $sync.PerfOverlay.Visibility = 'Collapsed' }) }
if ($sync.BtnRefreshPerfDiag) { $sync.BtnRefreshPerfDiag.Add_Click({ Refresh-PerfDiagnosticUi }) }
if ($sync.BtnPerfAddBrowsers) {
    $sync.BtnPerfAddBrowsers.Add_Click({
        $cur = $sync.TxtPerfCloseProcs.Text.Trim()
        $add = @('chrome', 'msedge', 'firefox', 'opera')
        $existing = New-Object 'System.Collections.Generic.List[string]'
        foreach ($item in ($cur -split '[,;\r\n]+' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })) {
            $existing.Add($item.Trim())
        }
        foreach ($b in $add) {
            if ($existing -notcontains $b) { $existing.Add($b) }
        }
        $sync.TxtPerfCloseProcs.Text = ($existing -join ', ')
    })
}
if ($sync.BtnSavePerfSettings) {
    $sync.BtnSavePerfSettings.Add_Click({
        $cfg = Get-HubSettings
        $cfg.AutoGameBoost        = [bool]$sync.ChkPerfGameBoost.IsChecked
        $cfg.AutoHighPerformance  = [bool]$sync.ChkPerfHighPower.IsChecked
        $cfg.PauseWallpaperEngine = [bool]$sync.ChkPerfPauseBg.IsChecked
        $cfg.CloseProcessesText   = [string]$sync.TxtPerfCloseProcs.Text.Trim()
        Save-HubSettings -Settings $cfg
        Play-UiSfx -Kind 'select'
        Show-PresetToast -Label 'Réglages Performances enregistrés'
    })
}
if ($sync.BtnOpenWinDisplay)  { $sync.BtnOpenWinDisplay.Add_Click({ Start-Process 'ms-settings:display-advanced' }) }
if ($sync.BtnOpenWinGameMode) { $sync.BtnOpenWinGameMode.Add_Click({ Start-Process 'ms-settings:gaming-gamemode' }) }
if ($sync.BtnOpenNvidiaPanel) {
    $sync.BtnOpenNvidiaPanel.Add_Click({
        $nvApp = "$env:ProgramFiles\NVIDIA Corporation\NVIDIA App\CEF\NVIDIA App.exe"
        if (Test-Path -LiteralPath $nvApp) { Start-Process -FilePath $nvApp }
        else { Start-Process 'nvcplui.exe' -ErrorAction SilentlyContinue }
    })
}

$window.Add_PreviewKeyDown({
    param($sender, $e)
    $key = $e.Key
    if ($key -eq [System.Windows.Input.Key]::Escape) {
        if ($sync.PerfOverlay -and $sync.PerfOverlay.Visibility -eq 'Visible') { $sync.PerfOverlay.Visibility = 'Collapsed'; $e.Handled = $true; return }
        if ($sync.ConsoleSettingsOverlay -and $sync.ConsoleSettingsOverlay.Visibility -eq 'Visible') { $sync.ConsoleSettingsOverlay.Visibility = 'Collapsed'; $e.Handled = $true; return }
        if ($sync.NewsOverlay -and $sync.NewsOverlay.Visibility -eq 'Visible') { $sync.NewsOverlay.Visibility = 'Collapsed'; $e.Handled = $true; return }
        if ($sync.UpdateOverlay -and $sync.UpdateOverlay.Visibility -eq 'Visible') { $sync.UpdateOverlay.Visibility = 'Collapsed'; $e.Handled = $true; return }
        if ($sync.EmulatorsOverlay -and $sync.EmulatorsOverlay.Visibility -eq 'Visible') { $sync.EmulatorsOverlay.Visibility = 'Collapsed'; $e.Handled = $true; return }
        if ($sync.RenameOverlay -and $sync.RenameOverlay.Visibility -eq 'Visible') { $sync.RenameOverlay.Visibility = 'Collapsed'; $e.Handled = $true; return }
        if ($sync.AddGameOverlay.Visibility -eq 'Visible') { $sync.AddGameOverlay.Visibility = 'Collapsed'; $e.Handled = $true; return }
        if ($sync.CustomizeOverlay.Visibility -eq 'Visible') { $sync.CustomizeOverlay.Visibility = 'Collapsed'; $e.Handled = $true; return }
        if ($sync.MoreActionsPopup.IsOpen) { $sync.MoreActionsPopup.IsOpen = $false; $e.Handled = $true; return }
        return
    }
    if ($e.OriginalSource -is [System.Windows.Controls.TextBox]) { return }
    if ($sync.AddGameOverlay.Visibility -eq 'Visible' -or $sync.CustomizeOverlay.Visibility -eq 'Visible') { return }

    if ($key -eq [System.Windows.Input.Key]::Enter) {
        $target = if ($sync.CurrentView -eq 'Library') { $sync.LstLibraryGrid.SelectedItem } else { $sync.LstGames.SelectedItem }
        Launch-GameItem -GameItem $target
        $e.Handled = $true
        return
    }
    if ($sync.CurrentView -eq 'Home') {
        if ($key -in @([System.Windows.Input.Key]::Left, [System.Windows.Input.Key]::Up)) { Move-CarouselSelection -Delta -1; $e.Handled = $true }
        elseif ($key -in @([System.Windows.Input.Key]::Right, [System.Windows.Input.Key]::Down)) { Move-CarouselSelection -Delta 1; $e.Handled = $true }
    } elseif ($sync.CurrentView -eq 'Library') {
        $cols = Get-LibraryColumns
        if ($key -eq [System.Windows.Input.Key]::Left) { Move-LibrarySelection -Delta -1; $e.Handled = $true }
        elseif ($key -eq [System.Windows.Input.Key]::Right) { Move-LibrarySelection -Delta 1; $e.Handled = $true }
        elseif ($key -eq [System.Windows.Input.Key]::Up) { Move-LibrarySelection -Delta (-$cols); $e.Handled = $true }
        elseif ($key -eq [System.Windows.Input.Key]::Down) { Move-LibrarySelection -Delta $cols; $e.Handled = $true }
    }
})

$script:GamepadTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:GamepadTimer.Interval = [TimeSpan]::FromMilliseconds(45)
$script:GamepadTimer.Add_Tick({
    try {
        if (-not $window.IsVisible -or -not $window.IsActive) { return }
        if (-not ([System.Management.Automation.PSTypeName]'GamepadXInput').Type) { return }
        $st = New-Object GamepadXInput+XINPUT_STATE
        $connected = [GamepadXInput]::TryGetState([ref]$st)
        if ($sync.GamepadBadge) {
            $sync.GamepadBadge.Visibility = if ($connected) { 'Visible' } else { 'Collapsed' }
        }
        if (-not $connected) {
            $sync.PadPrevButtons = [uint16]0
            return
        }

        $btns = [uint16]$st.Gamepad.wButtons
        $prev = [uint16]$sync.PadPrevButtons
        $pressed = $btns -band (-bnot $prev)
        $sync.PadPrevButtons = $btns

        if (($pressed -band 0x2000) -ne 0) {
            Play-UiSfx -Kind 'back'
            if ($sync.NewsOverlay -and $sync.NewsOverlay.Visibility -eq 'Visible') { $sync.NewsOverlay.Visibility = 'Collapsed'; $e.Handled = $true; return }
        if ($sync.UpdateOverlay -and $sync.UpdateOverlay.Visibility -eq 'Visible') { $sync.UpdateOverlay.Visibility = 'Collapsed'; $e.Handled = $true; return }
        if ($sync.EmulatorsOverlay -and $sync.EmulatorsOverlay.Visibility -eq 'Visible') { $sync.EmulatorsOverlay.Visibility = 'Collapsed'; $e.Handled = $true; return }
        if ($sync.AddGameOverlay.Visibility -eq 'Visible') { $sync.AddGameOverlay.Visibility = 'Collapsed'; return }
            if ($sync.CustomizeOverlay.Visibility -eq 'Visible') { $sync.CustomizeOverlay.Visibility = 'Collapsed'; return }
            if ($sync.MoreActionsPopup.IsOpen) { $sync.MoreActionsPopup.IsOpen = $false; return }
            if ($sync.CurrentView -ne 'Home') { Switch-MainView 'Home'; return }
        }

        if ($sync.AddGameOverlay.Visibility -eq 'Visible' -or $sync.CustomizeOverlay.Visibility -eq 'Visible') { return }

        if (($pressed -band 0x1000) -ne 0) {
            $target = if ($sync.CurrentView -eq 'Library') { $sync.LstLibraryGrid.SelectedItem } else { $sync.LstGames.SelectedItem }
            Launch-GameItem -GameItem $target
            return
        }
        if (($pressed -band 0x8000) -ne 0) {
            Play-UiSfx -Kind 'select'
            if ($sync.BtnQuickPreset) { $sync.BtnQuickPreset.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent)) }
            return
        }
        if (($pressed -band 0x4000) -ne 0) {
            Play-UiSfx -Kind 'select'
            $sync.BtnFav.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))
            return
        }

        $views = @('Home', 'Library', 'Extractor')
        if (($pressed -band 0x0100) -ne 0) {
            $i = [Array]::IndexOf($views, $sync.CurrentView)
            Play-UiSfx -Kind 'select'
            Switch-MainView $views[(($i + 2) % 3)]
            return
        }
        if (($pressed -band 0x0200) -ne 0) {
            $i = [Array]::IndexOf($views, $sync.CurrentView)
            Play-UiSfx -Kind 'select'
            Switch-MainView $views[(($i + 1) % 3)]
            return
        }

        $now = [DateTime]::UtcNow
        $dirLeft  = (($btns -band 0x0004) -ne 0) -or ($st.Gamepad.sThumbLX -lt -16000)
        $dirRight = (($btns -band 0x0008) -ne 0) -or ($st.Gamepad.sThumbLX -gt 16000)
        $dirUp    = (($btns -band 0x0001) -ne 0) -or ($st.Gamepad.sThumbLY -gt 16000)
        $dirDown  = (($btns -band 0x0002) -ne 0) -or ($st.Gamepad.sThumbLY -lt -16000)

        if (($dirLeft -or $dirRight -or $dirUp -or $dirDown) -and (($now - $sync.PadLastNavUtc).TotalMilliseconds -ge 165)) {
            $sync.PadLastNavUtc = $now
            if ($sync.CurrentView -eq 'Home') {
                if ($dirLeft -or $dirUp) { Move-CarouselSelection -Delta -1 }
                elseif ($dirRight -or $dirDown) { Move-CarouselSelection -Delta 1 }
            } elseif ($sync.CurrentView -eq 'Library') {
                $cols = Get-LibraryColumns
                if ($dirLeft) { Move-LibrarySelection -Delta -1 }
                elseif ($dirRight) { Move-LibrarySelection -Delta 1 }
                elseif ($dirUp) { Move-LibrarySelection -Delta (-$cols) }
                elseif ($dirDown) { Move-LibrarySelection -Delta $cols }
            }
        }
    } catch {
        $script:GamepadTimer.Stop()
        Write-HubCrashLog "GamepadTimer Error: $($_.Exception.Message)"
    }
})

$script:AudioFadeTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:AudioFadeTimer.Interval = [TimeSpan]::FromMilliseconds(25)
$script:AudioFadeTimer.Add_Tick({
    $st = $sync.AudioFade
    if ($null -eq $st -or $st.Mode -eq 'None') {
        $script:AudioFadeTimer.Stop()
        return
    }
    $target = [math]::Max(0.0, [math]::Min(1.0, [double]$sync.SldVolume.Value))
    $cur = $player.Volume

    if ($st.Mode -eq 'FadeOutSwitch') {
        $step = [math]::Max(0.028, $target / 6.0)
        $next = $cur - $step
        if ($next -le 0.005) {
            try {
                $player.Stop()
                if (-not [string]::IsNullOrWhiteSpace($st.PendingPath) -and (Test-Path -LiteralPath $st.PendingPath)) {
                    $player.Open([System.Uri]::new($st.PendingPath))
                    $player.Volume = 0.0
                    $player.Play()
                    $st.Mode = 'FadeIn'
                } else {
                    $st.Mode = 'None'
                    $script:AudioFadeTimer.Stop()
                }
            } catch {
                $st.Mode = 'None'
                $script:AudioFadeTimer.Stop()
            }
        } else {
            $player.Volume = $next
        }
    } elseif ($st.Mode -eq 'FadeIn') {
        $step = [math]::Max(0.015, $target / 16.0)
        $next = $cur + $step
        if ($next -ge $target) {
            $player.Volume = $target
            $st.Mode = 'None'
            $script:AudioFadeTimer.Stop()
        } else {
            $player.Volume = $next
        }
    } elseif ($st.Mode -eq 'FadeOutPause') {
        $step = [math]::Max(0.025, [math]::Max($cur, $target) / 6.0)
        $next = $cur - $step
        if ($next -le 0.005) {
            $player.Volume = 0.0
            try { $player.Pause() } catch {}
            $st.Mode = 'None'
            $script:AudioFadeTimer.Stop()
        } else {
            $player.Volume = $next
        }
    } elseif ($st.Mode -eq 'FadeOutStop') {
        $step = [math]::Max(0.02, [math]::Max($cur, $target) / 12.0)
        $next = $cur - $step
        if ($next -le 0.005) {
            $player.Volume = 0.0
            try { $player.Stop() } catch {}
            $st.Mode = 'None'
            $script:AudioFadeTimer.Stop()
        } else {
            $player.Volume = $next
        }
    }
})

function Start-AudioFadeOutPause {
    $sync.AudioFade.Mode = 'FadeOutPause'
    $script:AudioFadeTimer.Start()
}

function Start-AudioFadeOutStop {
    $sync.AudioFade.PendingPath = ''
    if ($player.Volume -le 0.005) {
        try { $player.Stop() } catch {}
        $sync.AudioFade.Mode = 'None'
        $script:AudioFadeTimer.Stop()
        return
    }
    $sync.AudioFade.Mode = 'FadeOutStop'
    $script:AudioFadeTimer.Start()
}

function Start-AudioFadeInResume {
    param([string]$TrackPath)
    if ([string]::IsNullOrWhiteSpace($TrackPath) -or -not (Test-Path -LiteralPath $TrackPath)) { return }
    try {
        if ($null -eq $player.Source -or $player.Source.LocalPath -ine $TrackPath) {
            $player.Open([System.Uri]::new($TrackPath))
        }
        $player.Volume = 0.0
        $player.Play()
        $sync.AudioFade.TargetVol = $sync.SldVolume.Value
        $sync.AudioFade.Mode = 'FadeIn'
        $script:AudioFadeTimer.Start()
    } catch {}
}

function Start-ColorMorph {
    param($AnimatableObj, $DepProp, [System.Windows.Media.Color]$ToColor, [int]$DurationMs = 300)
    if ($null -eq $AnimatableObj) { return }
    $anim = New-Object System.Windows.Media.Animation.ColorAnimation
    $anim.To = $ToColor
    $anim.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds($DurationMs))
    $ease = New-Object System.Windows.Media.Animation.CubicEase
    $ease.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseOut
    $anim.EasingFunction = $ease
    $AnimatableObj.BeginAnimation($DepProp, $anim)
}

function Start-ConsoleIntro {
    if ($null -eq $sync.IntroOverlay) { return }
    try {
        $logoPng = Join-Path $script:AppRoot 'assets\app_icon.png'
        if ($sync.ImgIntroLogo -and (Test-Path -LiteralPath $logoPng)) {
            $sync.ImgIntroLogo.Source = New-FrozenBitmapImage -Path $logoPng -DecodePixelWidth 128
        }
        if ($sync.SfxEnabled -and ([System.Management.Automation.PSTypeName]'ConsoleChimeSfxV1').Type) {
            $chimePath = Join-Path $sync.SfxDir 'startup.wav'
            [ConsoleChimeSfxV1]::EnsureStartupChime($chimePath)
            [ConsoleChimeSfxV1]::Play($chimePath)
        }

        $sync.IntroOverlay.Opacity = 1.0
        $sync.IntroOverlay.Visibility = 'Visible'

        $ease = New-Object System.Windows.Media.Animation.CubicEase
        $ease.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseOut

        if ($sync.IntroContentScale) {
            $sIn = New-Object System.Windows.Media.Animation.DoubleAnimation(0.86, 1.0, [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(460)))
            $sIn.EasingFunction = $ease
            $sync.IntroContentScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $sIn)
            $sync.IntroContentScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $sIn)
        }
        if ($sync.IntroLineScale) {
            $lIn = New-Object System.Windows.Media.Animation.DoubleAnimation(0.0, 1.0, [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(780)))
            $lIn.EasingFunction = $ease
            $sync.IntroLineScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $lIn)
        }

        $script:IntroPhaseTimer = New-Object System.Windows.Threading.DispatcherTimer
        $script:IntroPhaseTimer.Interval = [TimeSpan]::FromMilliseconds(1050)
        $script:IntroPhaseTimer.Add_Tick({
            $script:IntroPhaseTimer.Stop()
            $easeOut = New-Object System.Windows.Media.Animation.CubicEase
            $easeOut.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseInOut
            $fadeOut = New-Object System.Windows.Media.Animation.DoubleAnimation(1.0, 0.0, [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(420)))
            $fadeOut.EasingFunction = $easeOut
            $sync.IntroOverlay.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fadeOut)
            if ($sync.IntroContentScale) {
                $sOut = New-Object System.Windows.Media.Animation.DoubleAnimation(1.0, 1.07, [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(420)))
                $sOut.EasingFunction = $easeOut
                $sync.IntroContentScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $sOut)
                $sync.IntroContentScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $sOut)
            }
            $script:IntroHideTimer = New-Object System.Windows.Threading.DispatcherTimer
            $script:IntroHideTimer.Interval = [TimeSpan]::FromMilliseconds(440)
            $script:IntroHideTimer.Add_Tick({
                $script:IntroHideTimer.Stop()
                $sync.IntroOverlay.Visibility = 'Collapsed'
                $sync.IntroOverlay.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
            })
            $script:IntroHideTimer.Start()
        })
        $script:IntroPhaseTimer.Start()
    } catch {
        if ($sync.IntroOverlay) { $sync.IntroOverlay.Visibility = 'Collapsed' }
    }
}

function Test-VisualTreeContains {
    param([System.Windows.DependencyObject]$Root, [System.Windows.DependencyObject]$Target)
    if ($null -eq $Root -or $null -eq $Target) { return $false }
    if ([object]::ReferenceEquals($Root, $Target)) { return $true }
    $count = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($Root)
    for ($i = 0; $i -lt $count; $i++) {
        $child = [System.Windows.Media.VisualTreeHelper]::GetChild($Root, $i)
        if (Test-VisualTreeContains -Root $child -Target $Target) { return $true }
    }
    return $false
}

function Get-ShowcaseChromeElements {
    if ($null -ne $sync.ShowcaseChrome) { return $sync.ShowcaseChrome }
    $list = New-Object 'System.Collections.Generic.List[System.Windows.UIElement]'
    if ($null -eq $sync.LaunchOverlay) { return $list }
    $rootPanel = [System.Windows.Media.VisualTreeHelper]::GetParent($sync.LaunchOverlay)
    if ($null -eq $rootPanel -or -not ($rootPanel -is [System.Windows.Controls.Panel])) { return $list }

    $skipList = @($sync.BgHost, $sync.ShowcaseOverlay, $sync.IntroOverlay, $sync.LaunchOverlay, $sync.AddGameOverlay, $sync.CustomizeOverlay)
    foreach ($child in $rootPanel.Children) {
        $skip = $false
        foreach ($s in $skipList) {
            if ($null -ne $s -and [object]::ReferenceEquals($child, $s)) { $skip = $true; break }
        }
        if ($skip) { continue }
        if ($sync.BgImageFront -and (Test-VisualTreeContains -Root $child -Target $sync.BgImageFront)) { continue }
        $list.Add($child)
    }
    $sync.ShowcaseChrome = $list
    return $list
}

function Update-ShowcaseInfo {
    $now = Get-Date
    if ($sync.TxtShowcaseClock) { $sync.TxtShowcaseClock.Text = $now.ToString('HH:mm') }
    if ($sync.TxtShowcaseDate) {
        $fr = [System.Globalization.CultureInfo]::GetCultureInfo('fr-FR')
        $dateTxt = $now.ToString('dddd d MMMM', $fr)
        if ($dateTxt.Length -gt 1) { $dateTxt = $dateTxt.Substring(0, 1).ToUpper() + $dateTxt.Substring(1) }
        $sync.TxtShowcaseDate.Text = $dateTxt
    }
    $game = $sync.LstGames.SelectedItem
    if ($null -ne $game) {
        if ($sync.TxtShowcaseTitle) { $sync.TxtShowcaseTitle.Text = $game.Name }
        if ($sync.TxtShowcasePlatform) { $sync.TxtShowcasePlatform.Text = $game.PlatformDisplay }
    }
    if ($sync.TxtShowcaseMusic -and $sync.TxtNowPlaying) {
        $sync.TxtShowcaseMusic.Text = $sync.TxtNowPlaying.Text
    }
}

function Enter-ShowcaseMode {
    if ($sync.IsShowcaseActive -or $null -eq $sync.ShowcaseOverlay) { return }
    if ($sync.IntroOverlay -and $sync.IntroOverlay.Visibility -eq 'Visible') { return }
    if ($sync.LaunchOverlay -and $sync.LaunchOverlay.Visibility -eq 'Visible') { return }
    if ($sync.AddGameOverlay -and $sync.AddGameOverlay.Visibility -eq 'Visible') { return }
    if ($sync.CustomizeOverlay -and $sync.CustomizeOverlay.Visibility -eq 'Visible') { return }

    $sync.IsShowcaseActive = $true
    if ($sync.MoreActionsPopup) { $sync.MoreActionsPopup.IsOpen = $false }
    Update-ShowcaseInfo

    $fadeOutChrome = New-Object System.Windows.Media.Animation.DoubleAnimation(0.0, [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(550)))
    foreach ($el in @(Get-ShowcaseChromeElements)) {
        $el.IsHitTestVisible = $false
        $el.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fadeOutChrome)
    }

    $sync.ShowcaseOverlay.Visibility = 'Visible'
    $fadeInOverlay = New-Object System.Windows.Media.Animation.DoubleAnimation(0.0, 1.0, [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(650)))
    $sync.ShowcaseOverlay.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fadeInOverlay)
}

function Exit-ShowcaseMode {
    $sync.LastActivityUtc = [DateTime]::UtcNow
    if (-not $sync.IsShowcaseActive) { return }
    $sync.IsShowcaseActive = $false

    $fadeInChrome = New-Object System.Windows.Media.Animation.DoubleAnimation(1.0, [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(320)))
    foreach ($el in @(Get-ShowcaseChromeElements)) {
        $el.IsHitTestVisible = $true
        $el.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fadeInChrome)
    }

    if ($sync.ShowcaseOverlay) {
        $fadeOutOverlay = New-Object System.Windows.Media.Animation.DoubleAnimation(0.0, [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(260)))
        $sync.ShowcaseOverlay.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fadeOutOverlay)
        $script:ShowcaseHideTimer = New-Object System.Windows.Threading.DispatcherTimer
        $script:ShowcaseHideTimer.Interval = [TimeSpan]::FromMilliseconds(280)
        $script:ShowcaseHideTimer.Add_Tick({
            $script:ShowcaseHideTimer.Stop()
            if (-not $sync.IsShowcaseActive -and $sync.ShowcaseOverlay) {
                $sync.ShowcaseOverlay.Visibility = 'Collapsed'
            }
        })
        $script:ShowcaseHideTimer.Start()
    }
}

if ($sync.BtnToggleShowcase) {
    $sync.BtnToggleShowcase.Add_Click({
        Play-UiSfx -Kind 'select'
        Enter-ShowcaseMode
    })
}

$window.Add_PreviewMouseMove({
    param($sender, $e)
    $pt = $e.GetPosition($window)
    $movedEnough = $false
    if ($null -eq $sync.LastMousePt) {
        $sync.LastMousePt = $pt
    } else {
        $dx = [math]::Abs($pt.X - $sync.LastMousePt.X)
        $dy = [math]::Abs($pt.Y - $sync.LastMousePt.Y)
        if ($dx -gt 6 -or $dy -gt 6) {
            $sync.LastMousePt = $pt
            $movedEnough = $true
        }
    }
    if ($movedEnough) {
        if ($sync.IsShowcaseActive) { Exit-ShowcaseMode }
        else { $sync.LastActivityUtc = [DateTime]::UtcNow }
    }
    $w = if ($window.ActualWidth -gt 0) { $window.ActualWidth } else { 1360.0 }
    $h = if ($window.ActualHeight -gt 0) { $window.ActualHeight } else { 840.0 }
    $nx = [math]::Max(-1.0, [math]::Min(1.0, (($pt.X / $w) - 0.5) * 2.0))
    $ny = [math]::Max(-1.0, [math]::Min(1.0, (($pt.Y / $h) - 0.5) * 2.0))
    $sync.ParallaxTargetX = -($nx * 14.0)
    $sync.ParallaxTargetY = -($ny * 9.0)
})

$window.Add_PreviewMouseDown({
    if ($sync.IsShowcaseActive) { Exit-ShowcaseMode }
    else { $sync.LastActivityUtc = [DateTime]::UtcNow }
})

$window.Add_PreviewKeyDown({
    param($sender, $e)
    if ($sync.IsShowcaseActive) {
        Exit-ShowcaseMode
        $e.Handled = $true
        return
    }
    $sync.LastActivityUtc = [DateTime]::UtcNow
})

$script:ImmersionTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:ImmersionTimer.Interval = [TimeSpan]::FromMilliseconds(22)
$script:ImmersionTimer.Add_Tick({
    try {
        if (-not $window.IsVisible -or $window.WindowState -eq 'Minimized') { return }

        if (([System.Management.Automation.PSTypeName]'GamepadXInput').Type) {
            $st = New-Object GamepadXInput+XINPUT_STATE
            if ([GamepadXInput]::TryGetState([ref]$st)) {
                $rx = $st.Gamepad.sThumbRX
                $ry = $st.Gamepad.sThumbRY
                if ([math]::Abs($rx) -gt 4800 -or [math]::Abs($ry) -gt 4800) {
                    $sync.ParallaxTargetX = -([math]::Max(-1.0, [math]::Min(1.0, $rx / 32767.0)) * 16.0)
                    $sync.ParallaxTargetY =  ([math]::Max(-1.0, [math]::Min(1.0, $ry / 32767.0)) * 10.0)
                    $sync.LastActivityUtc = [DateTime]::UtcNow
                }
                if ($st.Gamepad.wButtons -ne 0 -or [math]::Abs($st.Gamepad.sThumbLX) -gt 12000 -or [math]::Abs($st.Gamepad.sThumbLY) -gt 12000) {
                    if ($sync.IsShowcaseActive) { Exit-ShowcaseMode }
                    else { $sync.LastActivityUtc = [DateTime]::UtcNow }
                }
            }
        }

        $sync.ParallaxCurX = $sync.ParallaxCurX + (($sync.ParallaxTargetX - $sync.ParallaxCurX) * 0.10)
        $sync.ParallaxCurY = $sync.ParallaxCurY + (($sync.ParallaxTargetY - $sync.ParallaxCurY) * 0.10)
        if ($sync.HeroParallax) {
            $sync.HeroParallax.X = $sync.ParallaxCurX
            $sync.HeroParallax.Y = $sync.ParallaxCurY
        }
        if ($sync.HeroParallaxBack) {
            $sync.HeroParallaxBack.X = $sync.ParallaxCurX
            $sync.HeroParallaxBack.Y = $sync.ParallaxCurY
        }
        if ($sync.VideoParallax) {
            $sync.VideoParallax.X = $sync.ParallaxCurX
            $sync.VideoParallax.Y = $sync.ParallaxCurY
        }
    } catch {}
})

$script:ShowcaseIdleTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:ShowcaseIdleTimer.Interval = [TimeSpan]::FromSeconds(1)
$script:ShowcaseIdleTimer.Add_Tick({
    try {
        if (-not $window.IsVisible -or $window.WindowState -eq 'Minimized') { return }
        if ($sync.IsShowcaseActive) {
            Update-ShowcaseInfo
            return
        }
        if ($sync.IsRunning) { return }
        $idleSec = ([DateTime]::UtcNow - $sync.LastActivityUtc).TotalSeconds
        if ($idleSec -ge 120) {
            Enter-ShowcaseMode
        }
    } catch {}
})

function Bring-GameHubToFront {
    try {
        if (-not $window.IsVisible) { $window.Show() }
        if ($window.WindowState -eq 'Minimized') { $window.WindowState = 'Normal' }
        $window.Topmost = $true
        $window.Activate() | Out-Null
        $window.Topmost = $false
        $helper = New-Object System.Windows.Interop.WindowInteropHelper($window)
        if ($helper.Handle -ne [IntPtr]::Zero -and ([System.Management.Automation.PSTypeName]'ConsoleHotkeyBridgeV1').Type) {
            [ConsoleHotkeyBridgeV1]::ForceForeground($helper.Handle)
        }
        $sync.LastActivityUtc = [DateTime]::UtcNow
        Play-UiSfx -Kind 'select'
    } catch {}
}

function Toggle-GameHubConsoleVisibility {
    if ($window.IsVisible -and $window.IsActive -and $window.WindowState -ne 'Minimized') {
        $cfg = Get-HubSettings
        if ($cfg.KeepInTray) {
            Ensure-PersistentConsoleTray
            $window.Hide()
        } else {
            $window.WindowState = 'Minimized'
        }
    } else {
        Bring-GameHubToFront
    }
}

function Ensure-PersistentConsoleTray {
    $cfg = Get-HubSettings
    if (-not $cfg.KeepInTray) {
        if ($sync.PersistentTrayIcon) {
            try { $sync.PersistentTrayIcon.Visible = $false; $sync.PersistentTrayIcon.Dispose() } catch {}
            $sync.PersistentTrayIcon = $null
        }
        return
    }
    if ($null -ne $sync.PersistentTrayIcon) { return }

    $ni = New-Object System.Windows.Forms.NotifyIcon
    $icoFile = Join-Path $script:AppRoot 'assets\app_icon.ico'
    $ni.Icon = if (Test-Path -LiteralPath $icoFile) { [System.Drawing.Icon]::new($icoFile) } else { [System.Drawing.SystemIcons]::Application }
    $ni.Text = 'GameHub — Mode Console (Ctrl+Alt+G)'
    $menu = New-Object System.Windows.Forms.ContextMenuStrip
    $miShow = $menu.Items.Add('Ouvrir GameHub (Ctrl+Alt+G)')
    $miShow.Add_Click({ $window.Dispatcher.Invoke([Action]{ Bring-GameHubToFront }) })
    $miQuit = $menu.Items.Add('Quitter GameHub')
    $miQuit.Add_Click({
        $window.Dispatcher.Invoke([Action]{
            if ($sync.ActivePreLaunchState) {
                Invoke-PostLaunchActions -PreState $sync.ActivePreLaunchState
                $sync.ActivePreLaunchState = $null
            }
            $window.Close()
        })
    })
    $ni.ContextMenuStrip = $menu
    $ni.Add_DoubleClick({ $window.Dispatcher.Invoke([Action]{ Bring-GameHubToFront }) })
    $ni.Visible = $true
    $sync.PersistentTrayIcon = $ni
}

function Apply-ConsoleHotkeySetting {
    $cfg = Get-HubSettings
    if ($sync.HotkeyBridge) {
        try { $sync.HotkeyBridge.Dispose() } catch {}
        $sync.HotkeyBridge = $null
    }
    if (-not $cfg.ConsoleHotkeyEnabled) {
        if ($sync.TxtHotkeyStatus) { $sync.TxtHotkeyStatus.Text = 'Raccourci global désactivé.' }
        return
    }
    try {
        $helper = New-Object System.Windows.Interop.WindowInteropHelper($window)
        if ($helper.Handle -eq [IntPtr]::Zero) { return }
        $bridge = New-Object ConsoleHotkeyBridgeV1
        $ok = $bridge.Attach($helper.Handle, $window.Dispatcher, [Action]{ Toggle-GameHubConsoleVisibility })
        $sync.HotkeyBridge = $bridge
        if ($sync.TxtHotkeyStatus) {
            $sync.TxtHotkeyStatus.Text = if ($ok) { '✓ Raccourci global Ctrl + Alt + G actif.' } else { '⚠ Ctrl+Alt+G déjà réservé par une autre application.' }
        }
    } catch {
        if ($sync.TxtHotkeyStatus) { $sync.TxtHotkeyStatus.Text = "Erreur hotkey : $($_.Exception.Message)" }
    }
}

function Open-ConsoleSettingsModal {
    if ($null -eq $sync.ConsoleSettingsOverlay) { return }
    $cfg = Get-HubSettings
    if ($sync.ChkConsoleHotkey)    { $sync.ChkConsoleHotkey.IsChecked    = [bool]$cfg.ConsoleHotkeyEnabled }
    if ($sync.ChkKeepInTray)       { $sync.ChkKeepInTray.IsChecked       = [bool]$cfg.KeepInTray }
    if ($sync.ChkStartWithWindows) { $sync.ChkStartWithWindows.IsChecked = [bool]$cfg.StartWithWindows }
    if ($sync.ChkDirectSteam)      { $sync.ChkDirectSteam.IsChecked      = [bool]$cfg.DirectScanSteam }
    if ($sync.ChkDirectEpic)       { $sync.ChkDirectEpic.IsChecked       = [bool]$cfg.DirectScanEpic }
    if ($sync.ChkDirectDiskE)      { $sync.ChkDirectDiskE.IsChecked      = [bool]$cfg.DirectScanDiskE }
    if ($sync.ChkAutoHighPerf)     { $sync.ChkAutoHighPerf.IsChecked     = [bool]$cfg.AutoHighPerformance }
    if ($sync.TxtGlobalCloseApps)  { $sync.TxtGlobalCloseApps.Text       = [string]$cfg.CloseProcessesText }
    if ($sync.ChkRelaunchClosed)   { $sync.ChkRelaunchClosed.IsChecked   = [bool]$cfg.RelaunchClosedProcesses }
    $sync.ConsoleSettingsOverlay.Visibility = 'Visible'
}

if ($sync.BtnConsoleSettings)       { $sync.BtnConsoleSettings.Add_Click({ Play-UiSfx -Kind 'select'; Open-ConsoleSettingsModal }) }
if ($sync.BtnCloseConsoleSettings)  { $sync.BtnCloseConsoleSettings.Add_Click({ $sync.ConsoleSettingsOverlay.Visibility = 'Collapsed' }) }
if ($sync.BtnCancelConsoleSettings) { $sync.BtnCancelConsoleSettings.Add_Click({ $sync.ConsoleSettingsOverlay.Visibility = 'Collapsed' }) }

if ($sync.BtnRescanDirectNow) {
    $sync.BtnRescanDirectNow.Add_Click({
        $cur = Get-HubSettings
        $cur.DirectScanSteam = [bool]$sync.ChkDirectSteam.IsChecked
        $cur.DirectScanEpic  = [bool]$sync.ChkDirectEpic.IsChecked
        $cur.DirectScanDiskE = [bool]$sync.ChkDirectDiskE.IsChecked
        Save-HubSettings -Settings $cur
        $keep = if ($sync.LstGames.SelectedItem) { $sync.LstGames.SelectedItem.Name } else { '' }
        Refresh-GamesLibrary -SelectName $keep
        Play-UiSfx -Kind 'select'
        Show-PresetToast -Label "Scan direct : $($sync.AllGames.Count) jeux"
    })
}

if ($sync.BtnSaveConsoleSettings) {
    $sync.BtnSaveConsoleSettings.Add_Click({
        $newCfg = [PSCustomObject]@{
            ConsoleHotkeyEnabled    = [bool]$sync.ChkConsoleHotkey.IsChecked
            KeepInTray              = [bool]$sync.ChkKeepInTray.IsChecked
            StartWithWindows        = [bool]$sync.ChkStartWithWindows.IsChecked
            DirectScanSteam         = [bool]$sync.ChkDirectSteam.IsChecked
            DirectScanEpic          = [bool]$sync.ChkDirectEpic.IsChecked
            DirectScanDiskE         = [bool]$sync.ChkDirectDiskE.IsChecked
            AutoHighPerformance     = [bool]$sync.ChkAutoHighPerf.IsChecked
            CloseProcessesText      = [string]$sync.TxtGlobalCloseApps.Text.Trim()
            RelaunchClosedProcesses = [bool]$sync.ChkRelaunchClosed.IsChecked
        }
        Save-HubSettings -Settings $newCfg
        [void](Set-WindowsStartupRegistration -Enabled $newCfg.StartWithWindows -AppRoot $script:AppRoot)
        Apply-ConsoleHotkeySetting
        Ensure-PersistentConsoleTray
        $sync.ConsoleSettingsOverlay.Visibility = 'Collapsed'
        $keep = if ($sync.LstGames.SelectedItem) { $sync.LstGames.SelectedItem.Name } else { '' }
        Refresh-GamesLibrary -SelectName $keep
        Play-UiSfx -Kind 'select'
        Show-PresetToast -Label 'Réglages Mode Console enregistrés'
    })
}

function Load-SelectedGameLaunchActionsUi {
    $selected = $sync.LstGames.SelectedItem
    if ($null -eq $selected -or -not (Get-Command Get-GameLaunchAction -ErrorAction SilentlyContinue)) { return }
    $act = Get-GameLaunchAction -GameName $selected.Name
    if ($sync.TxtGamePreLaunchApp) { $sync.TxtGamePreLaunchApp.Text = [string]$act.PreLaunchApp }
    if ($sync.ChkClosePreAppPost)  { $sync.ChkClosePreAppPost.IsChecked = [bool]$act.ClosePreAppPost }
    if ($sync.ChkRunAsAdmin)       { $sync.ChkRunAsAdmin.IsChecked = [bool](Get-SafeProp $act 'RunAsAdmin') }
    if ($sync.TxtGameCustomArgs)   { $sync.TxtGameCustomArgs.Text = [string]$act.CustomArgs }
    if ($sync.CmbGamePowerMode) {
        $pm = [string]$act.PowerMode
        $sync.CmbGamePowerMode.SelectedIndex = if ($pm -eq 'Always') { 1 } elseif ($pm -eq 'Never') { 2 } else { 0 }
    }
}

if ($sync.BtnBrowsePreLaunchApp) {
    $sync.BtnBrowsePreLaunchApp.Add_Click({
        $dlg = New-Object System.Windows.Forms.OpenFileDialog
        $dlg.Title = 'Choisir un programme compagnon (Mod Manager, outil...)'
        $dlg.Filter = 'Exécutables (*.exe;*.bat;*.cmd;*.lnk)|*.exe;*.bat;*.cmd;*.lnk|Tous (*.*)|*.*'
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            $sync.TxtGamePreLaunchApp.Text = $dlg.FileName
        }
    })
}
if ($sync.BtnClearPreLaunchApp) {
    $sync.BtnClearPreLaunchApp.Add_Click({
        if ($sync.TxtGamePreLaunchApp) { $sync.TxtGamePreLaunchApp.Text = '' }
    })
}
if ($sync.BtnSaveGameLaunchAction) {
    $sync.BtnSaveGameLaunchAction.Add_Click({
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected) { return }
        $pmTag = 'Global'
        if ($sync.CmbGamePowerMode -and $sync.CmbGamePowerMode.SelectedItem -and $sync.CmbGamePowerMode.SelectedItem.Tag) {
            $pmTag = [string]$sync.CmbGamePowerMode.SelectedItem.Tag
        }
        Set-GameLaunchAction -GameName $selected.Name `
            -PreLaunchApp ([string]$sync.TxtGamePreLaunchApp.Text.Trim()) `
            -ClosePreAppPost ([bool]$sync.ChkClosePreAppPost.IsChecked) `
            -PowerMode $pmTag `
            -CustomArgs ([string]$sync.TxtGameCustomArgs.Text.Trim()) `
            -RunAsAdmin ([bool]($sync.ChkRunAsAdmin -and $sync.ChkRunAsAdmin.IsChecked))
        Play-UiSfx -Kind 'select'
        Show-PresetToast -Label 'Actions Pre/Post-Launch enregistrées'
    })
}

function Stop-SessionAndRestoreHub {
    if ($sync.SessionTimer) {
        try { $sync.SessionTimer.Stop() } catch {}
    }
    if ($sync.ActiveSessionGame -and $sync.ActiveSessionStart) {
        $elapsedSec = ([DateTime]::UtcNow - $sync.ActiveSessionStart).TotalSeconds
        if (Get-Command Add-GamePlaytime -ErrorAction SilentlyContinue) {
            Add-GamePlaytime -GameName $sync.ActiveSessionGame -Seconds $elapsedSec
        }
        $savedName = $sync.ActiveSessionGame
        $sync.ActiveSessionGame = ''
        $sync.ActiveSessionStart = $null
        $sync.ActiveSessionExe = ''
        $sync.ActiveSessionSeen = $false
        $sync.PlaytimeMap = if (Get-Command Get-PlaytimeMap -ErrorAction SilentlyContinue) { Get-PlaytimeMap } else { @{} }
        if ($savedName -and (Get-Command Get-GameSaveConfig -ErrorAction SilentlyContinue)) {
            $sCfg = Get-GameSaveConfig -GameName $savedName
            if ($sCfg -and $sCfg.AutoBackup -and $sCfg.SaveFolder) {
                $bRes = Invoke-GameSaveBackup -GameName $savedName
                if ($bRes.Success) { Show-PresetToast -Label 'Backup auto créé' }
            }
        }
    } else {
        $savedName = if ($sync.LstGames.SelectedItem) { $sync.LstGames.SelectedItem.Name } else { '' }
    }

    if ($sync.ActivePreLaunchState) {
        Invoke-PostLaunchActions -PreState $sync.ActivePreLaunchState
        $sync.ActivePreLaunchState = $null
    }
    try { [GameBoostV1]::RestoreBackgroundApps() } catch {}
    try { [GameBoostV1]::EndSession() } catch {}

    if ($sync.TrayIcon) {
        try { $sync.TrayIcon.Visible = $false; $sync.TrayIcon.Dispose() } catch {}
        $sync.TrayIcon = $null
    }
    $sync.LaunchOverlay.Visibility = 'Collapsed'
    Bring-GameHubToFront
    Start-HeroKenBurns
    if ($savedName) { Refresh-GamesLibrary -SelectName $savedName }
}

if ($sync.BtnMenuLaunchAdmin) {
    $sync.BtnMenuLaunchAdmin.Add_Click({
        $sync.MoreActionsPopup.IsOpen = $false
        Launch-GameItem -GameItem $sync.LstGames.SelectedItem -AsAdmin
    })
}

function Launch-GameItem {
    param($GameItem, [switch]$AsAdmin)
    if ($null -eq $GameItem) { return }
    $launchTarget = [string]$GameItem.ShortcutPath
    if ([string]::IsNullOrWhiteSpace($launchTarget)) { return }
    $isUri = ($launchTarget -match '^[a-zA-Z][a-zA-Z0-9+.-]*://')
    if (-not $isUri -and -not (Test-Path -LiteralPath $launchTarget)) { return }

    if ($sync.IsShowcaseActive) { Exit-ShowcaseMode }
    Play-UiSfx -Kind 'launch'
    Start-AudioFadeOutStop
    if (Get-Command Stop-HeroVideo -ErrorAction SilentlyContinue) { Stop-HeroVideo }
    if ($sync.BgScale) {
        try {
            $sync.BgScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $null)
            $sync.BgScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $null)
        } catch {}
    }
    Add-RecentGame -GameName $GameItem.Name
    Refresh-RecentRow

    $sync.ActivePreLaunchState = Invoke-PreLaunchActions -GameName $GameItem.Name
    $hubPerfCfg = Get-HubSettings
    if ($hubPerfCfg.AutoGameBoost) {
        try { [GameBoostV1]::BeginSession() } catch {}
    }
    $actCfg = Get-GameLaunchAction -GameName $GameItem.Name

    $sync.TxtLaunchGameTitle.Text = $GameItem.Name
    $statusExtra = if ($sync.ActivePreLaunchState.SwitchedPower) { ' • Performances élevées actives' } else { '' }
    $sync.TxtLaunchStatus.Text = "Lancement en cours... (suivi du temps de jeu actif$statusExtra)"
    $sync.ImgLaunchIcon.Source = if ($GameItem.HasIcon) { $GameItem.IconImage } else { $GameItem.CardImage }

    $sync.LaunchOverlay.RenderTransformOrigin = [System.Windows.Point]::new(0.5, 0.5)
    $launchScale = New-Object System.Windows.Media.ScaleTransform(0.94, 0.94)
    $sync.LaunchOverlay.RenderTransform = $launchScale
    $sync.LaunchOverlay.Opacity = 0.0
    $sync.LaunchOverlay.Visibility = 'Visible'

    $easeOut = New-Object System.Windows.Media.Animation.CubicEase
    $easeOut.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseOut
    $fadeIn = New-Object System.Windows.Media.Animation.DoubleAnimation(0.0, 1.0, [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(320)))
    $fadeIn.EasingFunction = $easeOut
    $sync.LaunchOverlay.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fadeIn)
    $scaleAnim = New-Object System.Windows.Media.Animation.DoubleAnimation(0.94, 1.0, [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(380)))
    $scaleAnim.EasingFunction = $easeOut
    $launchScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $scaleAnim)
    $launchScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $scaleAnim)

    $targetExe = ''
    $exeProp = [string](Get-SafeProp $GameItem 'ExePath')
    if (-not [string]::IsNullOrWhiteSpace($exeProp) -and $exeProp -match '\.exe$') {
        $targetExe = [System.IO.Path]::GetFileNameWithoutExtension($exeProp)
    } elseif (-not $isUri) {
        $scMeta = Resolve-ShortcutMeta -FileInfo (Get-Item -LiteralPath $launchTarget)
        if (-not $scMeta.TargetPath -and $launchTarget -match '\.exe$') { $scMeta.TargetPath = $launchTarget }
        if ($scMeta.TargetPath -and $scMeta.TargetPath -match '\.exe$') {
            $targetExe = [System.IO.Path]::GetFileNameWithoutExtension($scMeta.TargetPath)
        }
    } elseif ($GameItem.FolderPath -and (Test-Path -LiteralPath $GameItem.FolderPath) -and (Get-Command Find-BestGameExe -ErrorAction SilentlyContinue)) {
        $fExe = Find-BestGameExe -GameDir $GameItem.FolderPath
        if ($fExe) { $targetExe = [System.IO.Path]::GetFileNameWithoutExtension($fExe) }
    }

    $sync.ActiveSessionGame = $GameItem.Name
    $sync.ActiveSessionStart = [DateTime]::UtcNow
    $sync.ActiveSessionExe = $targetExe
    $sync.ActiveSessionSeen = $false

    $combinedArgs = @([string]$GameItem.Arguments, [string](Get-SafeProp $actCfg 'CustomArgs')) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    $finalArgs = ($combinedArgs -join ' ').Trim()

    $spParams = @{ FilePath = $launchTarget }
    if (-not $isUri -and $launchTarget -match '\.exe$') {
        $spParams['WorkingDirectory'] = Split-Path -Parent $launchTarget
    } elseif (-not $isUri -and $GameItem.FolderPath -and (Test-Path -LiteralPath $GameItem.FolderPath)) {
        $spParams['WorkingDirectory'] = $GameItem.FolderPath
    }
    if (-not $isUri -and -not [string]::IsNullOrWhiteSpace($finalArgs)) {
        $spParams['ArgumentList'] = $finalArgs
    }
    $wantAdmin = $AsAdmin -or ($actCfg -and [bool](Get-SafeProp $actCfg 'RunAsAdmin'))
    if ($wantAdmin -and -not $isUri) {
        $spParams['Verb'] = 'RunAs'
    }
    try {
        Start-Process @spParams
    } catch {
        Stop-SessionAndRestoreHub
        return
    }

    if ($sync.SessionTimer) { try { $sync.SessionTimer.Stop() } catch {} }
    $sessionTimer = New-Object System.Windows.Threading.DispatcherTimer
    $sessionTimer.Interval = [TimeSpan]::FromMilliseconds(1000)
    $sessionTimer.Add_Tick({
        param($sender, $e)
        $elapsed = ([DateTime]::UtcNow - $sync.ActiveSessionStart).TotalSeconds
        $exeName = $sync.ActiveSessionExe
        $running = $false
        if ($exeName) {
            $procs = @(Get-Process -Name $exeName -ErrorAction SilentlyContinue)
            $running = ($procs.Count -gt 0)
        }
        if ($running) {
            if (-not $sync.ActiveSessionSeen) {

                $hubPerfCfg = Get-HubSettings
                if ($hubPerfCfg.AutoGameBoost) {
                    try {
                        $pids = [int[]]@($procs | ForEach-Object { $_.Id })
                        $hw = if (Get-Command Get-PcHardwareProfile -ErrorAction SilentlyContinue) { Get-PcHardwareProfile } else { $null }
                        $aggressiveTrim = if ($hw) { [bool]$hw.IsLowRam } else { $true }
                        [GameBoostV1]::ThrottleBackgroundApps($pids, $aggressiveTrim)
                        $fullOk = [GameBoostV1]::BoostGameProcesses($pids)
                        if (-not $fullOk -and -not $sync.BoostUacDeclined -and (Get-Command Invoke-ElevatedGameBoost -ErrorAction SilentlyContinue)) {
                            $elevOk = Invoke-ElevatedGameBoost -Pids $pids
                            if (-not $elevOk) { $sync.BoostUacDeclined = $true }
                        }
                    } catch {}
                }
                try { [System.GC]::Collect(); [System.GC]::WaitForPendingFinalizers() } catch {}
            }
            $sync.ActiveSessionSeen = $true
            if ($window.IsVisible) {
                Show-GameHubTrayIcon -GameName $sync.ActiveSessionGame
                $window.Hide()
            }
        } elseif ($sync.ActiveSessionSeen) {
            Stop-SessionAndRestoreHub
        } elseif ($elapsed -ge 4.0 -and $window.IsVisible) {
            Show-GameHubTrayIcon -GameName $sync.ActiveSessionGame
            $window.Hide()
        }
    })
    $sync.SessionTimer = $sessionTimer
    $sessionTimer.Start()
}

function Update-HeroPanLayout {
    param($GameItem, $HeroBitmap)
    if ($null -eq $GameItem -or $null -eq $sync.BgImageFront) { return }
    if ($null -eq $HeroBitmap) { $HeroBitmap = $sync.BgImageFront.Source }
    $offX = if ($null -ne $GameItem.HeroOffsetX) { [math]::Max(0.0, [math]::Min(1.0, [double]$GameItem.HeroOffsetX)) } else { 0.5 }
    $offY = if ($null -ne $GameItem.HeroOffsetY) { [math]::Max(0.0, [math]::Min(1.0, [double]$GameItem.HeroOffsetY)) } else { 0.5 }
    $zoom = 1.0
    if ($GameItem.PSObject.Properties['Name'] -and $GameItem.Name -and (Get-Command Get-CustomGameHeroZoom -ErrorAction SilentlyContinue)) {
        $zoom = Get-CustomGameHeroZoom -GameName ([string]$GameItem.Name)
    } elseif ($sync.LstGames.SelectedItem -and (Get-Command Get-CustomGameHeroZoom -ErrorAction SilentlyContinue)) {
        $zoom = Get-CustomGameHeroZoom -GameName ([string]$sync.LstGames.SelectedItem.Name)
    }
    $viewW = if ($sync.BgHost -and $sync.BgHost.ActualWidth -gt 0) { $sync.BgHost.ActualWidth } elseif ($window.ActualWidth -gt 0) { $window.ActualWidth } else { 1360.0 }
    $viewH = if ($sync.BgHost -and $sync.BgHost.ActualHeight -gt 0) { $sync.BgHost.ActualHeight } elseif ($window.ActualHeight -gt 0) { $window.ActualHeight } else { 840.0 }
    if ($HeroBitmap -and $HeroBitmap.PixelWidth -gt 0 -and $HeroBitmap.PixelHeight -gt 0) {
        $fillScale = [math]::Max($viewW / $HeroBitmap.PixelWidth, $viewH / $HeroBitmap.PixelHeight) * $zoom
        $renderedW = [math]::Ceiling($HeroBitmap.PixelWidth * $fillScale)
        $renderedH = [math]::Ceiling($HeroBitmap.PixelHeight * $fillScale)
        $sync.BgImageFront.Width = $renderedW
        $sync.BgImageFront.Height = $renderedH
        $overflowX = [math]::Max(0.0, $renderedW - $viewW)
        $overflowY = [math]::Max(0.0, $renderedH - $viewH)
        $sync.HeroPan.X = -($offX * $overflowX)
        $sync.HeroPan.Y = -($offY * $overflowY)
    } else {
        $sync.BgImageFront.Width = $viewW
        $sync.BgImageFront.Height = $viewH
        $sync.HeroPan.X = 0
        $sync.HeroPan.Y = 0
    }
}

function Update-CropPreviewLayout {
    param([double]$Zoom = -1.0, [Nullable[double]]$ForcePctX = $null, [Nullable[double]]$ForcePctY = $null)
    if ($null -eq $sync.ImgPreviewHero -or $null -eq $sync.CropCanvas) { return }
    $bmp = $sync.ImgPreviewHero.Source
    if ($null -eq $bmp -or $bmp.PixelWidth -le 0 -or $bmp.PixelHeight -le 0) { return }

    $canvasW = if ($sync.CropCanvas.ActualWidth -gt 0) { $sync.CropCanvas.ActualWidth } else { 544.0 }
    $canvasH = if ($sync.CropCanvas.ActualHeight -gt 0) { $sync.CropCanvas.ActualHeight } else { 306.0 }

    $oldMaxX = [math]::Max(1.0, $sync.ImgPreviewHero.Width - $canvasW)
    $oldMaxY = [math]::Max(1.0, $sync.ImgPreviewHero.Height - $canvasH)
    $pctX = if ($null -ne $ForcePctX) { [double]$ForcePctX } else { [math]::Max(0.0, [math]::Min(1.0, (-$sync.CropCurrentOffsetX) / $oldMaxX)) }
    $pctY = if ($null -ne $ForcePctY) { [double]$ForcePctY } else { [math]::Max(0.0, [math]::Min(1.0, (-$sync.CropCurrentOffsetY) / $oldMaxY)) }

    if ($Zoom -gt 0) { $sync.CropZoom = [math]::Max(1.0, [math]::Min(2.5, $Zoom)) }
    $z = [double]$sync.CropZoom

    $scale = [math]::Max($canvasW / $bmp.PixelWidth, $canvasH / $bmp.PixelHeight) * $z
    $renderW = $bmp.PixelWidth * $scale
    $renderH = $bmp.PixelHeight * $scale
    $sync.ImgPreviewHero.Width = $renderW
    $sync.ImgPreviewHero.Height = $renderH

    $maxPanX = [math]::Max(0.0, $renderW - $canvasW)
    $maxPanY = [math]::Max(0.0, $renderH - $canvasH)
    $sync.CropPan.X = -($pctX * $maxPanX)
    $sync.CropPan.Y = -($pctY * $maxPanY)
    $sync.CropCurrentOffsetX = $sync.CropPan.X
    $sync.CropCurrentOffsetY = $sync.CropPan.Y

    $sync.CropUpdating = $true
    if ($sync.SldHeroZoom) { $sync.SldHeroZoom.Value = $z }
    if ($sync.TxtHeroZoomPct) { $sync.TxtHeroZoomPct.Text = "$([math]::Round($z * 100))%" }
    $sync.CropUpdating = $false
}

function Save-CropOffset {
    $selected = $sync.LstGames.SelectedItem
    if ($null -eq $selected) { return }
    $canvasW = if ($sync.CropCanvas.ActualWidth -gt 0) { $sync.CropCanvas.ActualWidth } else { 544.0 }
    $canvasH = if ($sync.CropCanvas.ActualHeight -gt 0) { $sync.CropCanvas.ActualHeight } else { 306.0 }
    $maxPanX = [math]::Max(1.0, $sync.ImgPreviewHero.Width - $canvasW)
    $maxPanY = [math]::Max(1.0, $sync.ImgPreviewHero.Height - $canvasH)
    $pctX = [math]::Round([math]::Max(0.0, [math]::Min(1.0, (-$sync.CropCurrentOffsetX) / $maxPanX)), 4)
    $pctY = [math]::Round([math]::Max(0.0, [math]::Min(1.0, (-$sync.CropCurrentOffsetY) / $maxPanY)), 4)
    Save-CustomGameOverride -GameName $selected.Name -HeroOffsetX $pctX -HeroOffsetY $pctY
    Save-CustomGameHeroZoom -GameName $selected.Name -HeroZoom ([double]$sync.CropZoom)
    Refresh-GamesLibrary -SelectName $selected.Name
}

if ($sync.SldHeroZoom) {
    $sync.SldHeroZoom.Add_ValueChanged({
        param($sender, $e)
        if ($sync.CropUpdating) { return }
        Update-CropPreviewLayout -Zoom $sender.Value
    })
}
if ($sync.CropCanvas) {
    $sync.CropCanvas.Add_PreviewMouseWheel({
        param($sender, $e)
        $step = if ($e.Delta -gt 0) { 0.12 } else { -0.12 }
        Update-CropPreviewLayout -Zoom ($sync.CropZoom + $step)
        $e.Handled = $true
    })
}
if ($sync.ChkCropGrid) {
    $sync.ChkCropGrid.Add_Click({
        if ($sync.CropRuleGrid) {
            $sync.CropRuleGrid.Visibility = if ($sync.ChkCropGrid.IsChecked) { 'Visible' } else { 'Collapsed' }
        }
    })
}
if ($sync.BtnAlignTL) { $sync.BtnAlignTL.Add_Click({ Update-CropPreviewLayout -ForcePctX 0.0 -ForcePctY 0.0 }) }
if ($sync.BtnAlignTC) { $sync.BtnAlignTC.Add_Click({ Update-CropPreviewLayout -ForcePctX 0.5 -ForcePctY 0.0 }) }
if ($sync.BtnAlignTR) { $sync.BtnAlignTR.Add_Click({ Update-CropPreviewLayout -ForcePctX 1.0 -ForcePctY 0.0 }) }
if ($sync.BtnAlignCC) { $sync.BtnAlignCC.Add_Click({ Update-CropPreviewLayout -ForcePctX 0.5 -ForcePctY 0.5 }) }
if ($sync.BtnAlignBC) { $sync.BtnAlignBC.Add_Click({ Update-CropPreviewLayout -ForcePctX 0.5 -ForcePctY 1.0 }) }
if ($sync.BtnCenterHero) {
    $sync.BtnCenterHero.Add_Click({
        $selected = $sync.LstGames.SelectedItem
        if ($null -eq $selected) { return }
        $sync.CropZoom = 1.0
        Save-CustomGameHeroZoom -GameName $selected.Name -HeroZoom 1.0
        Update-CropPreviewLayout -Zoom 1.0 -ForcePctX 0.5 -ForcePctY 0.5
    })
}

function Open-GameNewsModal {
    $selected = $sync.LstGames.SelectedItem
    if ($null -eq $selected -or $null -eq $sync.NewsOverlay) { return }
    $sync.TxtNewsTitle.Text = "📰 Actus & Patch Notes — $($selected.Name)"
    $sync.TxtNewsSubtitle.Text = 'Flux officiel Steam News'
    $sync.TxtNewsStatus.Text = 'Recherche des dernières notes de mise à jour...'
    $sync.IcNewsItems.ItemsSource = $null
    $sync.NewsOverlay.Visibility = 'Visible'

    [void]$window.Dispatcher.BeginInvoke(
        [System.Windows.Threading.DispatcherPriority]::Background,
        [Action]{
            $res = Get-SteamGameNews -GameItem $selected -Count 3
            if ($res.Success) {
                $sync.TxtNewsStatus.Text = "$($res.Items.Count) dernière(s) actu(s) trouvée(s) (AppID $($res.AppId))"
                $sync.IcNewsItems.ItemsSource = $res.Items
            } else {
                $sync.TxtNewsStatus.Text = $res.Message
            }
        }
    )
}

if ($sync.BtnMenuNews) {
    $sync.BtnMenuNews.Add_Click({
        if ($sync.MoreActionsPopup) { $sync.MoreActionsPopup.IsOpen = $false }
        Play-UiSfx -Kind 'select'
        Open-GameNewsModal
    })
}
if ($sync.BtnCloseNews) { $sync.BtnCloseNews.Add_Click({ $sync.NewsOverlay.Visibility = 'Collapsed' }) }
if ($sync.BtnDoneNews)  { $sync.BtnDoneNews.Add_Click({ $sync.NewsOverlay.Visibility = 'Collapsed' }) }
if ($sync.IcNewsItems) {
    $sync.IcNewsItems.AddHandler(
        [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,
        [System.Windows.RoutedEventHandler]{
            param($sender, $e)
            $cur = $e.OriginalSource -as [System.Windows.DependencyObject]
            while ($null -ne $cur -and -not ($cur -is [System.Windows.Controls.Button])) {
                $cur = [System.Windows.Media.VisualTreeHelper]::GetParent($cur)
            }
            $btn = $cur -as [System.Windows.Controls.Button]
            if ($btn -and $btn.Tag -and ([string]$btn.Tag) -match '^https?://') {
                Start-Process ([string]$btn.Tag)
            }
        }
    )
}

if ($sync.BtnConsoleSettings) {
    $sync.BtnConsoleSettings.Add_Click({
        $cfg = Get-HubSettings
        if ($sync.ChkDiscordRpc)      { $sync.ChkDiscordRpc.IsChecked = [bool]$cfg.DiscordRpcEnabled }
        if ($sync.TxtDiscordClientId) { $sync.TxtDiscordClientId.Text = [string]$cfg.DiscordClientId }
    })
}
if ($sync.BtnSaveConsoleSettings) {
    $sync.BtnSaveConsoleSettings.Add_Click({
        $cfg = Get-HubSettings
        if ($sync.ChkDiscordRpc)      { Add-Member -InputObject $cfg -NotePropertyName DiscordRpcEnabled -NotePropertyValue ([bool]$sync.ChkDiscordRpc.IsChecked) -Force }
        if ($sync.TxtDiscordClientId) { Add-Member -InputObject $cfg -NotePropertyName DiscordClientId -NotePropertyValue ([string]$sync.TxtDiscordClientId.Text.Trim()) -Force }
        Save-HubSettings -Settings $cfg
        if ($cfg.DiscordRpcEnabled) {
            Update-DiscordPresence -Details 'Parcourt sa bibliothèque' -State 'GameHub Console'
                    try { Show-UpdateModal -SilentIfUpToDate } catch {}
        } else {
            Clear-DiscordPresence
        }
    })
}

function Open-EmulatorsModal {
    if ($null -eq $sync.EmulatorsOverlay) { return }
    if ($sync.IcRecommendedEmus) { $sync.IcRecommendedEmus.ItemsSource = @(Get-RecommendedEmulators) }
    if ($sync.IcConfiguredEmus)  { $sync.IcConfiguredEmus.ItemsSource  = @(Get-EmulatorsConfig) }
    $sync.EmulatorsOverlay.Visibility = 'Visible'
}

if ($sync.BtnEmulators)      { $sync.BtnEmulators.Add_Click({ Play-UiSfx -Kind 'select'; Open-EmulatorsModal }) }
if ($sync.BtnCloseEmulators) { $sync.BtnCloseEmulators.Add_Click({ $sync.EmulatorsOverlay.Visibility = 'Collapsed' }) }
if ($sync.BtnDoneEmulators)  { $sync.BtnDoneEmulators.Add_Click({ $sync.EmulatorsOverlay.Visibility = 'Collapsed' }) }

if ($sync.IcRecommendedEmus) {
    $sync.IcRecommendedEmus.AddHandler(
        [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,
        [System.Windows.RoutedEventHandler]{
            param($sender, $e)
            $cur = $e.OriginalSource -as [System.Windows.DependencyObject]
            while ($null -ne $cur -and -not ($cur -is [System.Windows.Controls.Button])) {
                $cur = [System.Windows.Media.VisualTreeHelper]::GetParent($cur)
            }
            $btn = $cur -as [System.Windows.Controls.Button]
            if ($null -eq $btn -or $null -eq $btn.Tag) { return }
            $emu = $btn.Tag
            if ($btn.Uid -eq 'download') {
                Start-Process ([string]$emu.DownloadUrl)
            } elseif ($btn.Uid -eq 'configure') {
                $sync.EditingEmuId = [string]$emu.Id
                $sync.EditingEmuConsole = [string]$emu.Console
                $sync.TxtEmuName.Text = [string]$emu.Name
                $sync.TxtEmuExts.Text = [string]$emu.Extensions
                $sync.TxtEmuArgs.Text = [string]$emu.DefaultArgs
                $existing = @(Get-EmulatorsConfig | Where-Object { $_.Id -eq $emu.Id }) | Select-Object -First 1
                $sync.TxtEmuExe.Text = if ($existing) { [string]$existing.ExePath } else { '' }
                $sync.TxtEmuRomsDir.Text = if ($existing) { [string]$existing.RomsDir } else { '' }
                Play-UiSfx -Kind 'select'
            }
        }
    )
}

if ($sync.BtnBrowseEmuExe) {
    $sync.BtnBrowseEmuExe.Add_Click({
        $dlg = New-Object System.Windows.Forms.OpenFileDialog
        $dlg.Title = 'Sélectionner l''exécutable de l''émulateur'
        $dlg.Filter = 'Exécutables (*.exe)|*.exe'
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { $sync.TxtEmuExe.Text = $dlg.FileName }
    })
}
if ($sync.BtnBrowseEmuRoms) {
    $sync.BtnBrowseEmuRoms.Add_Click({
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = 'Sélectionner le dossier contenant les ROMs'
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { $sync.TxtEmuRomsDir.Text = $dlg.SelectedPath }
    })
}
if ($sync.BtnSaveEmuProfile) {
    $sync.BtnSaveEmuProfile.Add_Click({
        $n = $sync.TxtEmuName.Text.Trim()
        $ePath = $sync.TxtEmuExe.Text.Trim()
        $rDir = $sync.TxtEmuRomsDir.Text.Trim()
        if ([string]::IsNullOrWhiteSpace($n) -or -not (Test-Path -LiteralPath $ePath) -or -not (Test-Path -LiteralPath $rDir)) {
            [void][System.Windows.MessageBox]::Show('Renseigne un nom, un .exe valide et un dossier de ROMs existant.', 'Émulateurs', 'OK', 'Warning')
            return
        }
        Upsert-EmulatorProfile -Id $sync.EditingEmuId -Name $n -Console $sync.EditingEmuConsole -ExePath $ePath -RomsDir $rDir -Extensions $sync.TxtEmuExts.Text.Trim() -ArgsTemplate $sync.TxtEmuArgs.Text.Trim()
        $sync.EditingEmuId = ''
        $sync.IcConfiguredEmus.ItemsSource = @(Get-EmulatorsConfig)
        $keep = if ($sync.LstGames.SelectedItem) { $sync.LstGames.SelectedItem.Name } else { '' }
        Refresh-GamesLibrary -SelectName $keep
        Play-UiSfx -Kind 'select'
        Show-PresetToast -Label "Émulateur $n enregistré"
    })
}
if ($sync.IcConfiguredEmus) {
    $sync.IcConfiguredEmus.AddHandler(
        [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,
        [System.Windows.RoutedEventHandler]{
            param($sender, $e)
            $cur = $e.OriginalSource -as [System.Windows.DependencyObject]
            while ($null -ne $cur -and -not ($cur -is [System.Windows.Controls.Button])) {
                $cur = [System.Windows.Media.VisualTreeHelper]::GetParent($cur)
            }
            $btn = $cur -as [System.Windows.Controls.Button]
            if ($btn -and $btn.Uid -eq 'delete' -and $btn.Tag) {
                Remove-EmulatorProfile -Id ([string]$btn.Tag.Id)
                $sync.IcConfiguredEmus.ItemsSource = @(Get-EmulatorsConfig)
                Refresh-GamesLibrary
            }
        }
    )
}

function Apply-CatalogFilter {
    $q = if ($sync.TxtCatalogSearch) { $sync.TxtCatalogSearch.Text.Trim().ToLowerInvariant() } else { '' }
    $src = @($sync.CatalogCache)
    if ($q) {
        $src = @($src | Where-Object { ([string]$_.title).ToLowerInvariant().Contains($q) -or ([string]$_.console).ToLowerInvariant().Contains($q) })
    }
    if ($sync.IcCatalogItems) { $sync.IcCatalogItems.ItemsSource = $src }
}
if ($sync.TxtCatalogSearch) { $sync.TxtCatalogSearch.Add_TextChanged({ Apply-CatalogFilter }) }
if ($sync.BtnLoadCatalog) {
    $sync.BtnLoadCatalog.Add_Click({
        $cfg = Get-HubSettings
        $sync.TxtCatalogStatus.Text = 'Chargement du catalogue...'
        $res = Get-RemoteRomCatalog -CatalogUrl ([string]$cfg.RomCatalogUrl)
        $sync.TxtCatalogStatus.Text = $res.Message
        $sync.CatalogCache = @($res.Items)
        Apply-CatalogFilter
    })
}
if ($sync.IcCatalogItems) {
    $sync.IcCatalogItems.AddHandler(
        [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,
        [System.Windows.RoutedEventHandler]{
            param($sender, $e)
            $cur = $e.OriginalSource -as [System.Windows.DependencyObject]
            while ($null -ne $cur -and -not ($cur -is [System.Windows.Controls.Button])) {
                $cur = [System.Windows.Media.VisualTreeHelper]::GetParent($cur)
            }
            $btn = $cur -as [System.Windows.Controls.Button]
            if ($null -eq $btn -or $null -eq $btn.Tag) { return }
            $item = $btn.Tag
            $url = [string]$item.url
            if ([string]::IsNullOrWhiteSpace($url)) { return }
            $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
            $dlg.Description = "Choisis le dossier de destination pour « $($item.title) »"
            if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
                $fileName = [IO.Path]::GetFileName(([System.Uri]$url).LocalPath)
                if ([string]::IsNullOrWhiteSpace($fileName)) { $fileName = (Get-SafeAssetKey -Name ([string]$item.title)) + '.zip' }
                $dest = Join-Path $dlg.SelectedPath $fileName
                $sync.TxtCatalogStatus.Text = "Téléchargement de $($item.title)..."
                try {
                    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                    Invoke-WebRequest -Uri $url -OutFile $dest -TimeoutSec 300 -UseBasicParsing
                    $sync.TxtCatalogStatus.Text = "✓ Téléchargé : $fileName"
                    Refresh-GamesLibrary
                    Show-PresetToast -Label "ROM téléchargée : $($item.title)"
                } catch {
                    $sync.TxtCatalogStatus.Text = "Erreur téléchargement : $($_.Exception.Message)"
                }
            }
        }
    )
}

function Show-UpdateModal {
    param([switch]$SilentIfUpToDate)
    if ($null -eq $sync.UpdateOverlay) { return }
    $info = Check-HubUpdate
    $sync.PendingUpdateInfo = $info

    if ($SilentIfUpToDate -and -not $info.HasUpdate) { return }

    if ($info.HasUpdate) {
        $sync.TxtUpdateHeader.Text = '✨ Nouvelle mise à jour disponible !'
        $sync.TxtUpdateVersionLine.Text = "v$($info.CurrentVersion)  →  v$($info.RemoteVersion)  $(if ($info.ReleaseDate) { "• $($info.ReleaseDate)" })"
        $sync.TxtUpdateStatus.Text = 'Tes jeux, favoris, presets et sauvegardes seront intégralement conservés.'
        $sync.TxtUpdateNotes.Text = $info.Notes
        $sync.BtnInstallUpdate.Visibility = 'Visible'
        if ($sync.BtnCheckUpdate) { $sync.BtnCheckUpdate.Content = "✨ MAJ v$($info.RemoteVersion)" }
    } else {
        $sync.TxtUpdateHeader.Text = 'Mises à jour GameHub'
        $sync.TxtUpdateVersionLine.Text = "Version installée : v$($info.CurrentVersion)"
        $sync.TxtUpdateStatus.Text = $info.Message
        $sync.TxtUpdateNotes.Text = if ($info.Checked) { 'Tu utilises déjà la toute dernière version.' } else { 'Pour activer les mises à jour automatiques chez tes potes, colle l''URL de ton manifest.json (GitHub Releases) dans ⚙ Console.' }
        $sync.BtnInstallUpdate.Visibility = 'Collapsed'
    }
    $sync.UpdateOverlay.Visibility = 'Visible'
}

if ($sync.BtnCheckUpdate) { $sync.BtnCheckUpdate.Add_Click({ Play-UiSfx -Kind 'select'; Show-UpdateModal }) }
if ($sync.BtnCloseUpdate) { $sync.BtnCloseUpdate.Add_Click({ $sync.UpdateOverlay.Visibility = 'Collapsed' }) }
if ($sync.BtnLaterUpdate) { $sync.BtnLaterUpdate.Add_Click({ $sync.UpdateOverlay.Visibility = 'Collapsed' }) }
if ($sync.BtnInstallUpdate) {
    $sync.BtnInstallUpdate.Add_Click({
        $info = $sync.PendingUpdateInfo
        if ($null -eq $info -or -not $info.HasUpdate) { return }
        $sync.BtnInstallUpdate.IsEnabled = $false
        $sync.TxtUpdateStatus.Text = 'Téléchargement de la mise à jour en cours...'
        $res = Invoke-HubSelfUpdate -DownloadUrl $info.DownloadUrl -AppRoot $script:AppRoot
        if ($res.Success) {
            $sync.TxtUpdateStatus.Text = $res.Message
            $window.Close()
        } else {
            $sync.TxtUpdateStatus.Text = $res.Message
            $sync.BtnInstallUpdate.IsEnabled = $true
        }
    })
}

if ($sync.BtnConsoleSettings) {
    $sync.BtnConsoleSettings.Add_Click({
        $cfg = Get-HubSettings
        if ($sync.TxtUpdateManifestUrl) { $sync.TxtUpdateManifestUrl.Text = [string]$cfg.UpdateManifestUrl }
        if ($sync.TxtRomCatalogUrl)     { $sync.TxtRomCatalogUrl.Text     = [string]$cfg.RomCatalogUrl }
    })
}
if ($sync.BtnSaveConsoleSettings) {
    $sync.BtnSaveConsoleSettings.Add_Click({
        $cfg = Get-HubSettings
        if ($sync.TxtUpdateManifestUrl) { Add-Member -InputObject $cfg -NotePropertyName UpdateManifestUrl -NotePropertyValue ([string]$sync.TxtUpdateManifestUrl.Text.Trim()) -Force }
        if ($sync.TxtRomCatalogUrl)     { Add-Member -InputObject $cfg -NotePropertyName RomCatalogUrl     -NotePropertyValue ([string]$sync.TxtRomCatalogUrl.Text.Trim()) -Force }
        Save-HubSettings -Settings $cfg
    })
}

$window.Add_Loaded({
    try {
        Apply-ConsoleHotkeySetting
        Ensure-PersistentConsoleTray
        if ($StartMinimized) {
            if ($sync.IntroOverlay) { $sync.IntroOverlay.Visibility = 'Collapsed' }
            $window.Hide()
        } else {
            if ($sync.IntroOverlay) { $sync.IntroOverlay.Opacity = 1.0; $sync.IntroOverlay.Visibility = 'Visible' }
            Start-ConsoleIntro
        }

        [void]$window.Dispatcher.BeginInvoke(
            [System.Windows.Threading.DispatcherPriority]::Background,
            [Action]{
                try {
                    Refresh-DiskPills
                    Refresh-GamesLibrary -AutoSyncMissing
                    Refresh-ArchiveList
                    Append-Log 'Prêt.'
                    $sync.InitialLoadDone = $true
                    $script:GamepadTimer.Start()
                    if ($script:LiveWatcherTimer) { $script:LiveWatcherTimer.Start() }
                    if ($script:ImmersionTimer)   { $script:ImmersionTimer.Start() }
                    if ($script:ShowcaseIdleTimer){ $script:ShowcaseIdleTimer.Start() }
                } catch {
                    Write-HubCrashLog "Loaded Async Error: $($_.Exception.Message)`r`n$($_.ScriptStackTrace)"
                }
            }
        )
    } catch {
        Write-HubCrashLog "Loaded Error: $($_.Exception.Message)`r`n$($_.ScriptStackTrace)"
    }
})

$window.Add_Closed({
    try { $script:GamepadTimer.Stop() } catch {}
    try { if ($script:LiveWatcherTimer) { $script:LiveWatcherTimer.Stop() } } catch {}
    try { if ($script:AudioFadeTimer)   { $script:AudioFadeTimer.Stop() } } catch {}
    try { if ($script:ImmersionTimer)   { $script:ImmersionTimer.Stop() } } catch {}
    try { if ($script:ShowcaseIdleTimer){ $script:ShowcaseIdleTimer.Stop() } } catch {}
    try { $vizTimer.Stop() } catch {}
    try { if ($sync.SessionTimer) { $sync.SessionTimer.Stop() } } catch {}
    try { if (Get-Command Stop-HeroVideo -ErrorAction SilentlyContinue) { Stop-HeroVideo } } catch {}
    try { $player.Stop(); $player.Close() } catch {}
    if ($sync.ActivePreLaunchState) {
        try { Invoke-PostLaunchActions -PreState $sync.ActivePreLaunchState } catch {}
        $sync.ActivePreLaunchState = $null
    }
    if ($sync.HotkeyBridge) {
        try { $sync.HotkeyBridge.Dispose() } catch {}
        $sync.HotkeyBridge = $null
    }
    if ($sync.PersistentTrayIcon) {
        try { $sync.PersistentTrayIcon.Visible = $false; $sync.PersistentTrayIcon.Dispose() } catch {}
        $sync.PersistentTrayIcon = $null
    }
    if ($sync.TrayIcon) {
        try { $sync.TrayIcon.Visible = $false; $sync.TrayIcon.Dispose() } catch {}
        $sync.TrayIcon = $null
    }
})

try {
    [void]$window.ShowDialog()
} catch {
    $message = "Erreur au lancement : $($_.Exception.Message)`r`n$($_.InvocationInfo.PositionMessage)`r`n$($_.ScriptStackTrace)"
    Write-HubCrashLog $message
    [void][System.Windows.MessageBox]::Show($message, 'Erreur de démarrage', 'OK', 'Error')
}
