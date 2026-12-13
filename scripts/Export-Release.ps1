param(
    [string]$OutputZip = (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist\GameHub-Portable.zip')
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tempRoot = Join-Path $env:TEMP ("GameHub_Release_" + [guid]::NewGuid().ToString('N').Substring(0, 8))
$stage = Join-Path $tempRoot 'GameHub'

try {
    New-Item -ItemType Directory -Path $stage -Force | Out-Null
    $outDir = Split-Path -Parent $OutputZip
    if ($outDir -and -not (Test-Path -LiteralPath $outDir)) {
        New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    }

    foreach ($f in @('GameHub.exe', 'README.md', '.gitignore')) {
        $src = Join-Path $root $f
        if (Test-Path -LiteralPath $src) {
            Copy-Item -LiteralPath $src -Destination (Join-Path $stage $f) -Force
        }
    }

    foreach ($dirName in @('src', 'scripts', 'assets')) {
        $srcDir = Join-Path $root $dirName
        if (Test-Path -LiteralPath $srcDir) {
            Copy-Item -LiteralPath $srcDir -Destination (Join-Path $stage $dirName) -Recurse -Force
        }
    }

    $stageData = Join-Path $stage 'data'
    New-Item -ItemType Directory -Path $stageData -Force | Out-Null
    foreach ($sharedJson in @('custom_assets.json', 'presets.json')) {
        $srcJson = Join-Path $root "data\$sharedJson"
        if (Test-Path -LiteralPath $srcJson) {
            Copy-Item -LiteralPath $srcJson -Destination (Join-Path $stageData $sharedJson) -Force
        }
    }

    $utf8NoBom = [Text.UTF8Encoding]::new($false)
    [IO.File]::WriteAllText((Join-Path $stageData 'favorites.json'), '[]', $utf8NoBom)
    [IO.File]::WriteAllText((Join-Path $stageData 'recent.json'), '[]', $utf8NoBom)
    [IO.File]::WriteAllText((Join-Path $stageData 'hidden.json'), '[]', $utf8NoBom)
    [IO.File]::WriteAllText((Join-Path $stageData 'manual_games.json'), '{}', $utf8NoBom)
    [IO.File]::WriteAllText((Join-Path $stageData 'music_cache.json'), '{}', $utf8NoBom)
    [IO.File]::WriteAllText((Join-Path $stageData 'pools.json'), '{}', $utf8NoBom)
    [IO.File]::WriteAllText((Join-Path $stageData 'renames.json'), '{}', $utf8NoBom)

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
    [IO.File]::WriteAllText((Join-Path $stageData 'settings.json'), (ConvertTo-Json -InputObject $defaultSettings -Depth 4), $utf8NoBom)

    if (Test-Path -LiteralPath $OutputZip) {
        Remove-Item -LiteralPath $OutputZip -Force
    }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::CreateFromDirectory($tempRoot, $OutputZip, [System.IO.Compression.CompressionLevel]::Optimal, $false)

    Write-Host "Release archive created: $OutputZip" -ForegroundColor Green
}
finally {
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
