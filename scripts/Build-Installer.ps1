param(
    [switch]$Lite
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $root 'dist'
$stage = Join-Path $dist 'stage'
$payload = Join-Path $dist 'payload.zip'
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$icon = Join-Path $root 'assets\app_icon.ico'

if (-not (Test-Path -LiteralPath $csc)) {
    throw "Compilateur C# introuvable : $csc"
}
if (-not (Test-Path -LiteralPath $icon)) {
    throw "Icône introuvable : $icon"
}

Write-Host '=== GameHub — construction de l''exécutable ===' -ForegroundColor Cyan
if (Test-Path -LiteralPath $dist) {
    Remove-Item -LiteralPath $dist -Recurse -Force
}
New-Item -ItemType Directory -Path $stage -Force | Out-Null

foreach ($fileName in @('GameHub.ps1', 'GameHub.Engine.ps1', 'GameHub.xaml')) {
    $source = Join-Path $root "src\$fileName"
    if (Test-Path -LiteralPath $source) {
        Copy-Item -LiteralPath $source -Destination $stage -Force
    }
}
if (Test-Path -LiteralPath (Join-Path $root 'README.md')) {
    Copy-Item -LiteralPath (Join-Path $root 'README.md') -Destination $stage -Force
}
$utf8NoBom = [Text.UTF8Encoding]::new($false)
[IO.File]::WriteAllText((Join-Path $stage 'favorites.json'), '[]', $utf8NoBom)
[IO.File]::WriteAllText((Join-Path $stage 'recent.json'), '[]', $utf8NoBom)
[IO.File]::WriteAllText((Join-Path $stage 'hidden.json'), '[]', $utf8NoBom)
[IO.File]::WriteAllText((Join-Path $stage 'manual_games.json'), '{}', $utf8NoBom)
[IO.File]::WriteAllText((Join-Path $stage 'music_cache.json'), '{}', $utf8NoBom)
[IO.File]::WriteAllText((Join-Path $stage 'pools.json'), '{}', $utf8NoBom)
[IO.File]::WriteAllText((Join-Path $stage 'renames.json'), '{}', $utf8NoBom)
foreach ($sharedJson in @('custom_assets.json', 'presets.json')) {
    $source = Join-Path $root "data\$sharedJson"
    if (Test-Path -LiteralPath $source) {
        Copy-Item -LiteralPath $source -Destination $stage -Force
    }
}
$defaultSettings = [ordered]@{
    ConsoleHotkeyEnabled    = $true
    KeepInTray              = $true
    StartWithWindows        = $false
    DirectScanSteam         = $true
    DirectScanEpic          = $true
    DirectScanDiskE         = $true
    AutoHighPerformance     = $true
    AutoGameBoost           = $true
    CloseProcessesText      = ''
    RelaunchClosedProcesses = $true
}
[IO.File]::WriteAllText((Join-Path $stage 'settings.json'), (ConvertTo-Json -InputObject $defaultSettings -Depth 4), $utf8NoBom)

Copy-Item -LiteralPath (Join-Path $root 'assets') -Destination $stage -Recurse -Force
if ($Lite) {
    $musicDir = Join-Path $stage 'assets\music'
    if (Test-Path -LiteralPath $musicDir) {
        Remove-Item -LiteralPath $musicDir -Recurse -Force
    }
    Write-Host '  Mode Lite : musiques exclues.' -ForegroundColor Yellow
}

Write-Host '  Compilation du lanceur...' -ForegroundColor DarkGray
$launcherOut = Join-Path $stage 'GameHub-Setup.exe'
& $csc /nologo /target:winexe /optimize+ "/out:$launcherOut" "/win32icon:$icon" (Join-Path $root 'src\Launcher.cs')
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $launcherOut)) {
    throw 'La compilation du lanceur a échoué.'
}

Write-Host '  Compression des ressources (peut prendre un moment)...' -ForegroundColor DarkGray
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory(
    $stage,
    $payload,
    [System.IO.Compression.CompressionLevel]::Optimal,
    $false
)

Write-Host '  Compilation de l''installateur/lanceur...' -ForegroundColor DarkGray
$setupCode = Get-Content -LiteralPath (Join-Path $root 'src\Setup.cs') -Raw
$version = Get-Date -Format 'yyyyMMddHHmmss'
$setupCode = $setupCode.Replace('__PAYLOAD_VERSION__', $version)
$setupSource = Join-Path $dist 'Setup.g.cs'
[IO.File]::WriteAllText($setupSource, $setupCode, [Text.UTF8Encoding]::new($false))

$outExe = Join-Path $dist 'GameHub-Setup.exe'

& $csc /nologo /target:winexe /optimize+ "/out:$outExe" "/win32icon:$icon" `
    "/resource:$payload,payload.zip" `
    /reference:System.IO.Compression.dll `
    /reference:System.IO.Compression.FileSystem.dll `
    /reference:System.Windows.Forms.dll `
    /reference:System.Drawing.dll `
    $setupSource
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $outExe)) {
    throw 'La compilation de l''installateur a échoué.'
}

$sizeMb = [math]::Round((Get-Item -LiteralPath $outExe).Length / 1MB, 1)
Write-Host ''
Write-Host "Terminé : $outExe" -ForegroundColor Green
Write-Host "Taille  : $sizeMb Mo" -ForegroundColor Green
Write-Host 'Double-clique sur ce fichier : il installe l''application dans %LOCALAPPDATA%\GameHub puis la lance.' -ForegroundColor Gray

Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $payload -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $setupSource -Force -ErrorAction SilentlyContinue

$manifestObj = [ordered]@{
    version     = '1.0.0'
    date        = (Get-Date -Format 'dd/MM/yyyy')
    downloadUrl = 'https://github.com/Katsun1236/GameHub/releases/latest/download/GameHub-Setup.exe'
    notes       = @(
        'Intro Console animée + Mode Vitrine (écran de veille actif)',
        'Fondu audio, transitions de couleur fluides et effet Parallax',
        'Mode Console (Ctrl+Alt+G), Scan direct Steam/Epic/Disques et Boost adaptatif',
        'Discord Rich Presence natif, Actus Steam News et Recadrage avancé',
        'Hub Émulateurs, Musiques multi-pistes (yt-dlp/iTunes/Deezer) et mises à jour'
    )
}
$manifestPath = Join-Path $dist 'manifest.json'
if (Test-Path -LiteralPath (Split-Path -Parent $manifestPath)) {
    [IO.File]::WriteAllText($manifestPath, (ConvertTo-Json -InputObject $manifestObj -Depth 4), [Text.UTF8Encoding]::new($false))
    Write-Host "Manifeste de mise à jour généré : $manifestPath" -ForegroundColor Cyan
}
