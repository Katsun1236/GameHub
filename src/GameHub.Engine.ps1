Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Xaml

$script:EngineBaseDir = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($script:EngineBaseDir)) {
    $script:EngineBaseDir = Split-Path -Parent $MyInvocation.MyCommand.Path
}
if ((Split-Path -Leaf $script:EngineBaseDir) -eq 'src') {
    $script:EngineBaseDir = Split-Path -Parent $script:EngineBaseDir
}

$script:DataDir = [Environment]::GetEnvironmentVariable('GAMEHUB_DATA')
if ([string]::IsNullOrWhiteSpace($script:DataDir)) { $script:DataDir = Join-Path $script:EngineBaseDir 'data' }
if (-not (Test-Path -LiteralPath $script:DataDir)) {
    New-Item -ItemType Directory -Path $script:DataDir -Force | Out-Null
}

function Get-DefaultGamesRoot {
    if (Test-Path -LiteralPath 'E:\') { return 'E:\Jeux' }
    if (Test-Path -LiteralPath 'D:\') {
        try {
            $drv = [IO.DriveInfo]::new('D')
            if ($drv.IsReady -and ($drv.DriveType -eq [IO.DriveType]::Fixed -or $drv.DriveType -eq [IO.DriveType]::Removable)) {
                return 'D:\Jeux'
            }
        } catch {}
    }
    return (Join-Path $env:USERPROFILE 'Games')
}

function Get-DefaultAppsRoot {
    if (Test-Path -LiteralPath 'E:\') { return 'E:\Logiciel' }
    if (Test-Path -LiteralPath 'D:\') {
        try {
            $drv = [IO.DriveInfo]::new('D')
            if ($drv.IsReady -and ($drv.DriveType -eq [IO.DriveType]::Fixed -or $drv.DriveType -eq [IO.DriveType]::Removable)) {
                return 'D:\Logiciel'
            }
        } catch {}
    }
    return (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Programs')
}

function Get-GameShortcutsDir {
    $desktop = [Environment]::GetFolderPath('Desktop')
    if (-not [string]::IsNullOrWhiteSpace($desktop)) {
        return (Join-Path $desktop 'Raccourcis - Jeux')
    }
    return "$env:USERPROFILE\Desktop\Raccourcis - Jeux"
}

$script:CustomDir = if ($script:DataDir -eq $script:EngineBaseDir) {
    Join-Path $script:EngineBaseDir 'assets\custom'
} else {
    Join-Path $script:DataDir 'custom'
}

$script:IconDir = if ($script:DataDir -eq $script:EngineBaseDir) {
    Join-Path $script:EngineBaseDir 'assets\icons'
} else {
    Join-Path $script:DataDir 'icons'
}

$script:LogoDir = if ($script:DataDir -eq $script:EngineBaseDir) {
    Join-Path $script:EngineBaseDir 'assets\logo'
} else {
    Join-Path $script:DataDir 'logo'
}

$script:CoreDllPath = Join-Path $script:DataDir 'GameHub.Core.dll'
if (-not (Test-Path -LiteralPath $script:CoreDllPath)) {
    $bundledCoreDll = Join-Path $script:EngineBaseDir 'assets\GameHub.Core.dll'
    if (Test-Path -LiteralPath $bundledCoreDll) { $script:CoreDllPath = $bundledCoreDll }
}
if ((Test-Path -LiteralPath $script:CoreDllPath) -and -not ([System.Management.Automation.PSTypeName]'GameItemVM').Type) {
    $engFile = Join-Path $script:EngineBaseDir 'GameHub.Engine.ps1'
    $dllTicks = ([IO.FileInfo]$script:CoreDllPath).LastWriteTimeUtc.Ticks
    $engTicks = if (Test-Path -LiteralPath $engFile) { ([IO.FileInfo]$engFile).LastWriteTimeUtc.Ticks } else { 0L }
    if ($dllTicks -ge $engTicks) {
        try { Add-Type -Path $script:CoreDllPath -ErrorAction Stop } catch {}
    }
}

if (-not ([System.Management.Automation.PSTypeName]'GameItemVM').Type) {
    $wpfRefs = @(
        [System.Drawing.Bitmap].Assembly.Location,
        [System.Windows.Media.ImageSource].Assembly.Location,
        [System.Windows.FrameworkElement].Assembly.Location,
        [System.Windows.DependencyObject].Assembly.Location,
        [System.Xaml.XamlReader].Assembly.Location
    ) | Select-Object -Unique

    $helperCode = @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Media;

public class LauncherItemVM {
    public string Name { get; set; }
    public string ShortcutPath { get; set; }
    public string AccentColor { get; set; }
    public System.Windows.Media.Brush AccentBrush { get; set; }
    public ImageSource IconImage { get; set; }
    public bool HasIconImage { get; set; }
    public Visibility IconImageVisibility { get; set; }
    public Visibility VectorVisibility { get; set; }
    public Geometry IconGeometry { get; set; }
}

public class GameItemVM {
    public string Name { get; set; }
    public string Platform { get; set; }
    public string PlatformDisplay { get; set; }
    public string Tagline { get; set; }
    public string ShortcutPath { get; set; }
    public string FolderPath { get; set; }
    public string Arguments { get; set; }
    public bool IsManual { get; set; }
    public string AccentColor { get; set; }
    public System.Windows.Media.Brush AccentBrush { get; set; }
    public string TrackLabel { get; set; }
    public string HeroPath { get; set; }
    public ImageSource HeroImage { get; set; }
    public string CardPath { get; set; }
    public ImageSource CardImage { get; set; }
    public string LogoPath { get; set; }
    public string IconPath { get; set; }
    public ImageSource IconImage { get; set; }
    public bool HasIcon { get; set; }
    public Visibility IconVisibility { get; set; }
    public bool HasCardImage { get; set; }
    public Visibility HasCardImageInverse { get; set; }
    public bool HasHeroImage { get; set; }
    public Visibility HasHeroImageInverse { get; set; }
    public string FirstChar { get; set; }
    public string MusicPath { get; set; }
    public string[] MusicPaths { get; set; }
    public bool HasMusic { get; set; }
    public bool IsFavorite { get; set; }
    public Visibility StarVisibility { get; set; }
    public double HeroOffsetX { get; set; }
    public double HeroOffsetY { get; set; }
}

public static class HiResIconLoaderV2 {
    [DllImport("shell32.dll", CharSet = CharSet.Auto)]
    private static extern uint ExtractIconEx(string szFileName, int nIconIndex, IntPtr[] phiconLarge, IntPtr[] phiconSmall, uint nIcons);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool DestroyIcon(IntPtr hIcon);

    public static bool SaveIconPng(string sourcePath, int iconIndex, string outPngPath) {
        if (string.IsNullOrWhiteSpace(sourcePath) || !File.Exists(sourcePath)) return false;
        try {
            string ext = Path.GetExtension(sourcePath).ToLowerInvariant();
            string dir = Path.GetDirectoryName(outPngPath);
            if (!string.IsNullOrEmpty(dir)) Directory.CreateDirectory(dir);

            if (ext == ".png" || ext == ".jpg" || ext == ".jpeg" || ext == ".bmp") {
                using (var img = System.Drawing.Image.FromFile(sourcePath)) {
                    img.Save(outPngPath, ImageFormat.Png);
                    return true;
                }
            }

            IntPtr[] large = new IntPtr[1];
            uint count = ExtractIconEx(sourcePath, iconIndex, large, null, 1);
            if (count > 0 && large[0] != IntPtr.Zero) {
                try {
                    using (Icon ico = Icon.FromHandle(large[0]))
                    using (Bitmap bmp = ico.ToBitmap()) {
                        bmp.Save(outPngPath, ImageFormat.Png);
                        return true;
                    }
                } finally {
                    DestroyIcon(large[0]);
                }
            }

            using (Icon assoc = Icon.ExtractAssociatedIcon(sourcePath)) {
                if (assoc != null) {
                    using (Bitmap bmp = assoc.ToBitmap()) {
                        bmp.Save(outPngPath, ImageFormat.Png);
                        return true;
                    }
                }
            }
        } catch {
            return false;
        }
        return false;
    }
}

public static class WallpaperColorExtractorV2 {
    public static string ExtractThemeColor(string imagePath, string fallbackHex) {
        if (string.IsNullOrWhiteSpace(fallbackHex)) fallbackHex = "#EAB676";
        if (string.IsNullOrWhiteSpace(imagePath) || !File.Exists(imagePath)) return fallbackHex;

        try {
            using (var src = new Bitmap(imagePath))
            using (var bmp = new Bitmap(src, new System.Drawing.Size(48, 27))) {
                double bestScore = -1.0;
                int bestR = 234, bestG = 182, bestB = 118;

                for (int y = 0; y < bmp.Height; y++) {
                    for (int x = 0; x < bmp.Width; x++) {
                        System.Drawing.Color c = bmp.GetPixel(x, y);
                        float max = Math.Max(c.R, Math.Max(c.G, c.B)) / 255f;
                        float min = Math.Min(c.R, Math.Min(c.G, c.B)) / 255f;
                        float lum = (max + min) * 0.5f;
                        float sat = (max == min) ? 0f : (max - min) / (lum > 0.5f ? (2f - max - min) : (max + min));

                        if (lum < 0.22f || lum > 0.85f || sat < 0.28f) continue;

                        double score = sat * 2.0 + (1.0 - Math.Abs(lum - 0.56)) * 1.2;
                        if (score > bestScore) {
                            bestScore = score;
                            bestR = c.R;
                            bestG = c.G;
                            bestB = c.B;
                        }
                    }
                }

                if (bestScore < 0) return fallbackHex;
                return string.Format("#{0:X2}{1:X2}{2:X2}", bestR, bestG, bestB);
            }
        } catch {
            return fallbackHex;
        }
    }
}

public static class CardEmblemGeneratorV2 {
    public static void GenerateDistinctCard(string outPath, string title, string accentHex, string iconPngPath, int seed) {
        string dir = Path.GetDirectoryName(outPath);
        if (!string.IsNullOrEmpty(dir)) Directory.CreateDirectory(dir);

        int width = 400;
        int height = 600;
        System.Drawing.Color accent = ColorTranslator.FromHtml(string.IsNullOrWhiteSpace(accentHex) ? "#EAB676" : accentHex);
        System.Drawing.Color darkBg = System.Drawing.Color.FromArgb(18, 16, 15);
        System.Drawing.Color midBg = System.Drawing.Color.FromArgb(
            Math.Max(20, (int)(accent.R * 0.24)),
            Math.Max(18, (int)(accent.G * 0.24)),
            Math.Max(16, (int)(accent.B * 0.24))
        );

        using (var bmp = new Bitmap(width, height, System.Drawing.Imaging.PixelFormat.Format32bppArgb))
        using (var g = Graphics.FromImage(bmp)) {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;

            using (var bgBrush = new System.Drawing.Drawing2D.LinearGradientBrush(new Rectangle(0, 0, width, height), midBg, darkBg, 135f)) {
                g.FillRectangle(bgBrush, 0, 0, width, height);
            }

            var rng = new Random(seed);
            for (int i = 0; i < 3; i++) {
                int r = rng.Next(140, 260);
                int cx = rng.Next(0, width) - r / 2;
                int cy = rng.Next(0, height / 2) - r / 2;
                using (var glow = new SolidBrush(System.Drawing.Color.FromArgb(24, accent.R, accent.G, accent.B))) {
                    g.FillEllipse(glow, cx, cy, r, r);
                }
            }

            if (!string.IsNullOrWhiteSpace(iconPngPath) && File.Exists(iconPngPath)) {
                try {
                    using (var ico = System.Drawing.Image.FromFile(iconPngPath)) {
                        int sz = 136;
                        g.DrawImage(ico, (width - sz) / 2, 165, sz, sz);
                    }
                } catch {}
            } else {
                string letter = string.IsNullOrWhiteSpace(title) ? "G" : title.Substring(0, 1).ToUpperInvariant();
                using (var fnt = new Font("Segoe UI", 76, System.Drawing.FontStyle.Bold))
                using (var br = new SolidBrush(System.Drawing.Color.FromArgb(225, accent.R, accent.G, accent.B)))
                using (var sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                    g.DrawString(letter, fnt, br, new RectangleF(0, 145, width, 180), sf);
                }
            }

            using (var linePen = new System.Drawing.Pen(System.Drawing.Color.FromArgb(140, accent.R, accent.G, accent.B), 2f)) {
                g.DrawLine(linePen, 56, 420, width - 56, 420);
            }

            using (var titleFont = new Font("Segoe UI", 21, System.Drawing.FontStyle.Bold))
            using (var titleBrush = new SolidBrush(System.Drawing.Color.FromArgb(245, 248, 244, 238)))
            using (var sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Near }) {
                g.DrawString(title ?? "Jeu", titleFont, titleBrush, new RectangleF(24, 444, width - 48, 128), sf);
            }

            bmp.Save(outPath, ImageFormat.Png);
        }
    }
}
'@
    Add-Type -TypeDefinition $helperCode -ReferencedAssemblies $wpfRefs
}

function Get-SafeProp {
    param(
        $Object,
        [string]$PropName
    )
    if ($null -eq $Object -or [string]::IsNullOrWhiteSpace($PropName)) { return $null }
    if ($Object -is [System.Collections.IDictionary]) {
        if ($Object.Contains($PropName)) { return $Object[$PropName] }
        return $null
    }
    $prop = $Object.PSObject.Properties[$PropName]
    if ($null -ne $prop) { return $prop.Value }
    return $null
}

function Get-SafeAssetKey {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name)) { return 'game' }
    return ($Name -replace '[^a-zA-Z0-9\-]', '_')
}

function Initialize-DataDir {
    if ($script:DataDir -ne $script:EngineBaseDir) {
        New-Item -ItemType Directory -Path $script:DataDir -Force | Out-Null
        foreach ($fileName in @('favorites.json', 'recent.json', 'custom_assets.json', 'manual_games.json', 'presets.json', 'pools.json', 'playtime.json', 'hidden.json', 'saves.json', 'settings.json')) {
            $src = Join-Path $script:EngineBaseDir $fileName
            $dst = Join-Path $script:DataDir $fileName
            if ((Test-Path -LiteralPath $src) -and -not (Test-Path -LiteralPath $dst)) {
                Copy-Item -LiteralPath $src -Destination $dst -Force
            }
        }
    }
    New-Item -ItemType Directory -Path $script:CustomDir, $script:IconDir, $script:LogoDir -Force | Out-Null
    foreach ($subDir in @('hero', 'card', 'logo', 'music', 'icons', 'custom')) {
        New-Item -ItemType Directory -Path (Join-Path $script:EngineBaseDir "assets\$subDir") -Force | Out-Null
    }
}

function Resolve-ExistingAssetPath {
    param(
        [string]$Path,
        [string[]]$FallbackDirs,
        [string]$SubDir
    )
    if ([string]::IsNullOrWhiteSpace($Path)) { return '' }
    $leaf = Split-Path -Leaf $Path
    if (-not [string]::IsNullOrWhiteSpace($leaf)) {
        foreach ($dir in $FallbackDirs) {
            if ([string]::IsNullOrWhiteSpace($dir)) { continue }
            $candidate = Join-Path $dir $leaf
            if (Test-Path -LiteralPath $candidate) { return $candidate }
        }
        if ($SubDir) {
            $bundledDir = Join-Path $script:EngineBaseDir "assets\$SubDir"
            $candidate = Join-Path $bundledDir $leaf
            if (Test-Path -LiteralPath $candidate) { return $candidate }
        }
    }
    if (Test-Path -LiteralPath $Path) { return $Path }
    return ''
}

function Get-GameIconPath {
    param([string]$Key)
    if ([string]::IsNullOrWhiteSpace($Key)) { return '' }
    $dirs = @($script:IconDir, (Join-Path $script:EngineBaseDir 'assets\icons')) | Select-Object -Unique
    foreach ($dir in $dirs) {
        if ([string]::IsNullOrWhiteSpace($dir)) { continue }
        $candidate = Join-Path $dir "$Key.png"
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    return ''
}

function Save-GameIcon {
    param(
        [string]$Name,
        [string]$SourcePath,
        [int]$IconIndex = 0
    )
    if ([string]::IsNullOrWhiteSpace($Name) -or [string]::IsNullOrWhiteSpace($SourcePath)) { return '' }
    if (-not (Test-Path -LiteralPath $SourcePath)) { return '' }
    $key = Get-SafeAssetKey -Name $Name
    $existing = Get-GameIconPath -Key $key
    if ($existing) { return $existing }
    try {
        New-Item -ItemType Directory -Path $script:IconDir -Force | Out-Null
        $out = Join-Path $script:IconDir "$key.png"
        if ([HiResIconLoaderV2]::SaveIconPng($SourcePath, $IconIndex, $out) -and (Test-Path -LiteralPath $out)) {
            return $out
        }
    } catch {}
    return ''
}

function New-FrozenBitmapImage {
    param(
        [string]$Path,
        [int]$DecodePixelWidth = 0
    )
    if ([string]::IsNullOrWhiteSpace($Path) -or -not (Test-Path -LiteralPath $Path)) { return $null }
    try {
        $resolved = (Resolve-Path -LiteralPath $Path).Path
        $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
        $bmp.BeginInit()
        $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $bmp.CreateOptions = [System.Windows.Media.Imaging.BitmapCreateOptions]::IgnoreImageCache
        if ($DecodePixelWidth -gt 0) { $bmp.DecodePixelWidth = $DecodePixelWidth }
        $bmp.UriSource = [System.Uri]::new($resolved)
        $bmp.EndInit()
        $bmp.Freeze()
        return $bmp
    } catch {
        return $null
    }
}

$script:MusicCacheMem = $null
$script:MusicCacheTicks = -1L

function Get-MusicCacheMap {
    $cachePath = Join-Path $script:DataDir 'music_cache.json'
    if (-not (Test-Path -LiteralPath $cachePath)) {
        $script:MusicCacheMem = @{}
        $script:MusicCacheTicks = -1L
        return @{}
    }
    try {
        $ticks = ([IO.FileInfo]$cachePath).LastWriteTimeUtc.Ticks
        if ($null -ne $script:MusicCacheMem -and $script:MusicCacheTicks -eq $ticks) {
            return $script:MusicCacheMem
        }
        $map = @{}
        $obj = Get-Content -LiteralPath $cachePath -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($p in $obj.PSObject.Properties) { $map[$p.Name] = $p.Value }
        $script:MusicCacheMem = $map
        $script:MusicCacheTicks = $ticks
        return $map
    } catch {
        return @{}
    }
}

function Save-MusicCacheEntry {
    param(
        [string]$Name,
        [string]$Folder,
        [string[]]$Paths
    )
    if ([string]::IsNullOrWhiteSpace($Name)) { return }
    try {
        $map = Get-MusicCacheMap
        $map[$Name] = [PSCustomObject]@{
            Folder = $Folder
            Paths  = if ($Paths) { @($Paths) } else { @() }
            Stamp  = (Get-Date).ToString('o')
        }
        New-Item -ItemType Directory -Path $script:DataDir -Force | Out-Null
        $json = ConvertTo-Json -InputObject $map -Depth 4
        $cacheFile = Join-Path $script:DataDir 'music_cache.json'
        [IO.File]::WriteAllText($cacheFile, $json, [Text.UTF8Encoding]::new($false))
        $script:MusicCacheMem = $map
        $script:MusicCacheTicks = ([IO.FileInfo]$cacheFile).LastWriteTimeUtc.Ticks
    } catch {}
}

function Get-MusicCandidateScore {
    param(
        [System.IO.FileInfo]$File,
        [string[]]$RootDirs
    )
    $score = 0.0
    switch ($File.Extension.ToLowerInvariant()) {
        '.mp3'  { $score += 12 }
        '.m4a'  { $score += 12 }
        '.ogg'  { $score += 10 }
        '.opus' { $score += 9 }
        '.flac' { $score += 8 }
        '.wma'  { $score += 6 }
        '.wav'  { $score += 3 }
        default { $score += 0 }
    }

    $nameLower = $File.Name.ToLowerInvariant()
    $relative = $File.FullName.ToLowerInvariant()
    foreach ($root in $RootDirs) {
        if ([string]::IsNullOrWhiteSpace($root)) { continue }
        $rootLower = $root.ToLowerInvariant().TrimEnd('\')
        if ($relative.StartsWith($rootLower)) {
            $relative = $relative.Substring($rootLower.Length)
            break
        }
    }

    if ($relative -match 'soundtrack|\bost\b|music|musique|\baudio\b|\bsound\b|\bbgm\b|tracks|themes') { $score += 34 }
    if ($nameLower -match 'main.?theme|main.?title|title.?theme|menu.?theme|main.?menu|theme|title|soundtrack|\bost\b|overture|opening|prologue|^0?1[\s_\-\.]') { $score += 22 }
    if ($nameLower -match 'loop|ambien|sfx|effect|footstep|click|ui_|\bui\b|voice|dialog|narration|jingle|stinger|trailer|button|hover|wind|rain') { $score -= 36 }
    if ($nameLower -match 'credit|epilogue|outro') { $score -= 12 }

    $sizeMb = $File.Length / 1MB
    if ($sizeMb -ge 0.6) { $score += [math]::Min(16.0, $sizeMb * 1.8) }
    elseif ($sizeMb -lt 0.25) { $score -= 14 }

    $depth = ($relative.Trim('\').Split([char]'\')).Count - 1
    $score -= [math]::Min(12, $depth * 2)
    return $score
}

function Test-MusicScanRoot {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
    try { $full = [IO.Path]::GetFullPath($Path).TrimEnd('\') } catch { return $false }
    if ($full -match '^[A-Za-z]:$') { return $false }
    $blocked = @(
        $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramData, $env:WINDIR,
        $env:USERPROFILE, $env:LOCALAPPDATA, $env:APPDATA,
        "$env:USERPROFILE\Desktop", "$env:USERPROFILE\Downloads", "$env:USERPROFILE\Documents"
    )
    foreach ($candidate in $blocked) {
        if ([string]::IsNullOrWhiteSpace($candidate)) { continue }
        try { $normalized = [IO.Path]::GetFullPath($candidate).TrimEnd('\') } catch { continue }
        if ($full -eq $normalized) { return $false }
    }
    if ($full -match '\\(Steam|SteamLibrary|Epic Games|Riot Games|Battle\.net|GOG Galaxy|Ubisoft Game Launcher)$') { return $false }
    return $true
}

function Get-CleanGameSearchName {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name)) { return '' }
    $clean = $Name -replace '(?i)[-_.]?(SteamRIP(\.com)?|FitGirl|DODI|ElAmigos|RUNE|CODEX|TENOKE|PLAZA|GOG|Repack)\b', ''
    $clean = $clean -replace '(?i)\b(RE|GOTY|Game of the Year|Deluxe|Ultimate|Complete|Definitive|Anniversary|Enhanced|Remastered)(\s+Edition)?\b', ''
    $clean = $clean -replace '[™®©]', ''
    $clean = $clean -replace '[_]+', ' '
    $clean = [regex]::Replace($clean, '\s+', ' ').Trim(' ', '-', '.')
    if ([string]::IsNullOrWhiteSpace($clean)) { return $Name.Trim() }
    return $clean
}

if (-not ([System.Management.Automation.PSTypeName]'FastDownloaderV1').Type) {
    $dlCs = @'
using System;
using System.IO;
using System.Net;
using System.Threading.Tasks;

public static class FastDownloaderV1 {
    static FastDownloaderV1() {
        ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12 | (SecurityProtocolType)3072;
        ServicePointManager.DefaultConnectionLimit = 64;
        ServicePointManager.Expect100Continue = false;
    }

    public static bool DownloadFile(string url, string destPath, int connections = 8, int timeoutMs = 30000) {
        if (string.IsNullOrWhiteSpace(url) || string.IsNullOrWhiteSpace(destPath)) return false;
        string dir = Path.GetDirectoryName(destPath);
        if (!string.IsNullOrEmpty(dir)) Directory.CreateDirectory(dir);
        string tmp = destPath + ".part";
        if (File.Exists(tmp)) File.Delete(tmp);

        long totalLen = -1;
        bool acceptRanges = false;
        try {
            var head = (HttpWebRequest)WebRequest.Create(url);
            head.Method = "HEAD";
            head.Timeout = 10000;
            head.UserAgent = "GameHub/1.0";
            using (var resp = (HttpWebResponse)head.GetResponse()) {
                totalLen = resp.ContentLength;
                string ar = resp.Headers["Accept-Ranges"];
                acceptRanges = string.Equals(ar, "bytes", StringComparison.OrdinalIgnoreCase);
            }
        } catch {}

        if (acceptRanges && totalLen > 1048576 && connections > 1) {
            try {
                int parts = Math.Min(connections, 12);
                long chunk = totalLen / parts;
                string[] partFiles = new string[parts];
                Task[] tasks = new Task[parts];
                for (int i = 0; i < parts; i++) {
                    int idx = i;
                    long start = idx * chunk;
                    long end = (idx == parts - 1) ? (totalLen - 1) : (start + chunk - 1);
                    string pf = destPath + ".p" + idx;
                    partFiles[idx] = pf;
                    tasks[idx] = Task.Run(() => {
                        var req = (HttpWebRequest)WebRequest.Create(url);
                        req.Method = "GET";
                        req.Timeout = timeoutMs;
                        req.ReadWriteTimeout = timeoutMs;
                        req.UserAgent = "GameHub/1.0";
                        req.AddRange(start, end);
                        using (var resp = (HttpWebResponse)req.GetResponse())
                        using (var rs = resp.GetResponseStream())
                        using (var fs = new FileStream(pf, FileMode.Create, FileAccess.Write, FileShare.None, 65536)) {
                            byte[] buf = new byte[65536];
                            int r;
                            while ((r = rs.Read(buf, 0, buf.Length)) > 0) fs.Write(buf, 0, r);
                        }
                    });
                }
                Task.WaitAll(tasks);
                using (var outFs = new FileStream(tmp, FileMode.Create, FileAccess.Write, FileShare.None, 65536)) {
                    foreach (string pf in partFiles) {
                        using (var inFs = new FileStream(pf, FileMode.Open, FileAccess.Read, FileShare.Read, 65536)) {
                            inFs.CopyTo(outFs, 65536);
                        }
                        try { File.Delete(pf); } catch {}
                    }
                }
                if (File.Exists(destPath)) File.Delete(destPath);
                File.Move(tmp, destPath);
                return true;
            } catch {
                for (int i = 0; i < connections; i++) {
                    try { File.Delete(destPath + ".p" + i); } catch {}
                }
                try { File.Delete(tmp); } catch {}
            }
        }

        try {
            var req = (HttpWebRequest)WebRequest.Create(url);
            req.Method = "GET";
            req.Timeout = timeoutMs;
            req.ReadWriteTimeout = timeoutMs;
            req.UserAgent = "GameHub/1.0";
            using (var resp = (HttpWebResponse)req.GetResponse())
            using (var rs = resp.GetResponseStream())
            using (var fs = new FileStream(tmp, FileMode.Create, FileAccess.Write, FileShare.None, 65536)) {
                byte[] buf = new byte[65536];
                int r;
                while ((r = rs.Read(buf, 0, buf.Length)) > 0) fs.Write(buf, 0, r);
            }
            if (File.Exists(destPath)) File.Delete(destPath);
            File.Move(tmp, destPath);
            return true;
        } catch {
            try { File.Delete(tmp); } catch {}
            return false;
        }
    }
}
'@
    try { Add-Type -TypeDefinition $dlCs -ErrorAction Stop } catch {}
}

function Invoke-FastDownload {
    param(
        [Parameter(Mandatory)][string]$Url,
        [Parameter(Mandatory)][string]$OutFile,
        [int]$Connections = 8,
        [int]$TimeoutSec = 45
    )
    if (([System.Management.Automation.PSTypeName]'FastDownloaderV1').Type) {
        if ([FastDownloaderV1]::DownloadFile($Url, $OutFile, $Connections, $TimeoutSec * 1000)) {
            return $true
        }
    }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $Url -OutFile $OutFile -UseBasicParsing -TimeoutSec $TimeoutSec
        return (Test-Path -LiteralPath $OutFile)
    } catch {
        return $false
    }
}

function Get-YtDlpPath {
    $bundled = Join-Path $script:EngineBaseDir 'assets\tools\yt-dlp.exe'
    if (Test-Path -LiteralPath $bundled) { return $bundled }
    $cmd = Get-Command 'yt-dlp.exe' -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) { return $cmd.Source }
    try {
        $toolsDir = Split-Path -Parent $bundled
        if (-not (Test-Path -LiteralPath $toolsDir)) {
            New-Item -ItemType Directory -Path $toolsDir -Force | Out-Null
        }
        if (Invoke-FastDownload -Url 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp.exe' -OutFile $bundled -Connections 8 -TimeoutSec 45) {
            return $bundled
        }
    } catch {}
    return ''
}

function Find-GameMusicTracks {
    param(
        [string]$Name,
        [string]$FolderPath,
        [string]$TargetPath,
        [switch]$Force,
        [switch]$AllowOnlineFallback,
        [int]$MaxTracks = 5
    )
    if ([string]::IsNullOrWhiteSpace($Name)) { return @() }

    $musicAssetDir = Join-Path $script:EngineBaseDir 'assets\music'
    if (-not $Force -and (Test-Path -LiteralPath $musicAssetDir -PathType Container)) {
        $safeKey = Get-SafeAssetKey -Name $Name
        $cleanKey = Get-SafeAssetKey -Name (Get-CleanGameSearchName -Name $Name)
        $localMatches = New-Object 'System.Collections.Generic.List[string]'
        $seenLocal = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($k in @($safeKey, $cleanKey) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique) {
            foreach ($f in @(Get-ChildItem -LiteralPath $musicAssetDir -File -ErrorAction SilentlyContinue | Where-Object {
                ($_.Extension -in @('.mp3', '.m4a', '.ogg', '.flac')) -and
                ($_.BaseName -ieq $k -or $_.BaseName -like "${k}_*")
            } | Select-Object -First $MaxTracks)) {
                if ($seenLocal.Add($f.FullName)) { $localMatches.Add($f.FullName) }
            }
        }
        if ($localMatches.Count -gt 0) {
            return $localMatches.ToArray()
        }
    }

    $roots = New-Object System.Collections.Generic.List[string]
    if ($FolderPath -and (Test-Path -LiteralPath $FolderPath -PathType Container) -and (Test-MusicScanRoot -Path $FolderPath)) {
        $roots.Add((Resolve-Path -LiteralPath $FolderPath).Path)
    }
    if ($TargetPath -and (Test-Path -LiteralPath $TargetPath -PathType Leaf)) {
        $targetDir = Split-Path -Parent $TargetPath
        if ($targetDir -and (Test-Path -LiteralPath $targetDir) -and (Test-MusicScanRoot -Path $targetDir) -and -not $roots.Contains($targetDir)) {
            $roots.Add($targetDir)
        }
    }

    if ($roots.Count -gt 0) {
        $parentDir = Split-Path -Parent $roots[0]
        if ($parentDir -and (Test-Path -LiteralPath $parentDir -PathType Container)) {
            foreach ($suffix in @('_OST', '_Bonus', ' OST', ' Soundtrack')) {
                $sibling = Join-Path $parentDir "$Name$suffix"
                if ((Test-Path -LiteralPath $sibling -PathType Container) -and -not $roots.Contains($sibling)) {
                    $roots.Add($sibling)
                }
            }
        }
    }
    if ($roots.Count -eq 0 -and -not $AllowOnlineFallback) { return @() }

    $rootKey = ($roots -join '|')
    $cache = Get-MusicCacheMap
    $cached = if ($cache.ContainsKey($Name)) { $cache[$Name] } else { $null }
    if (-not $Force -and $cached) {
        $cachedPaths = @(Get-SafeProp $cached 'Paths')
        if ($cachedPaths.Count -eq 0) {
            $singlePath = [string](Get-SafeProp $cached 'Path')
            if (-not [string]::IsNullOrWhiteSpace($singlePath)) { $cachedPaths = @($singlePath) }
        }
        $cachedFolder = [string](Get-SafeProp $cached 'Folder')
        $cachedStamp = [string](Get-SafeProp $cached 'Stamp')
        if ($cachedFolder -eq $rootKey) {
            $validPaths = @($cachedPaths | ForEach-Object { Resolve-PortableAssetPath -Path ([string]$_) } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) -and (Test-Path -LiteralPath $_) })
            if ($validPaths.Count -gt 0) { return $validPaths }
            $stamp = [datetime]::MinValue
            if ($cachedStamp -and [datetime]::TryParse($cachedStamp, [ref]$stamp)) {
                if (((Get-Date) - $stamp).TotalDays -lt 3) { return @() }
            }
        }
    }

    $audioExt = @('.mp3', '.m4a', '.ogg', '.flac', '.opus', '.wma', '.wav')
    $preferredDirs = @('music', 'musique', 'soundtrack', 'ost', 'audio', 'sound', 'sounds', 'bgm', 'tracks', 'themes', 'Bonus\Soundtrack')
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $candidates = New-Object System.Collections.Generic.List[System.IO.FileInfo]

    foreach ($root in $roots) {
        $musicRoots = @()
        foreach ($dirName in $preferredDirs) {
            $candidateDir = Join-Path $root $dirName
            if (Test-Path -LiteralPath $candidateDir -PathType Container) { $musicRoots += $candidateDir }
        }
        $scanRoots = if ($musicRoots.Count -gt 0) { $musicRoots } else { @($root) }
        $depth = if ($musicRoots.Count -gt 0) { 2 } else { 3 }
        $foundBeforeRootFallback = $candidates.Count
        foreach ($scanRoot in $scanRoots) {
            $files = Get-ChildItem -LiteralPath $scanRoot -Recurse -Depth $depth -File -ErrorAction SilentlyContinue |
                Where-Object {
                    $audioExt -contains $_.Extension.ToLowerInvariant() -and
                    $_.FullName -notmatch '\\(_CommonRedist|DirectX|redist|vcredist|dotnet|Support|Docs?|Manual|SDK|Tools?)\\'
                } |
                Select-Object -First 500
            foreach ($file in $files) {
                if ($seen.Add($file.FullName)) { $candidates.Add($file) }
            }
        }
        if ($musicRoots.Count -gt 0 -and $candidates.Count -eq $foundBeforeRootFallback) {
            $files = Get-ChildItem -LiteralPath $root -Recurse -Depth 3 -File -ErrorAction SilentlyContinue |
                Where-Object {
                    $audioExt -contains $_.Extension.ToLowerInvariant() -and
                    $_.FullName -notmatch '\\(_CommonRedist|DirectX|redist|vcredist|dotnet|Support|Docs?|Manual|SDK|Tools?)\\'
                } |
                Select-Object -First 500
            foreach ($file in $files) {
                if ($seen.Add($file.FullName)) { $candidates.Add($file) }
            }
        }
    }

    if ($candidates.Count -eq 0) {
        if (-not $AllowOnlineFallback) {
            Save-MusicCacheEntry -Name $Name -Folder $rootKey -Paths @()
            return @()
        }
    }

    $scored = @()
    foreach ($file in $candidates) {
        $score = Get-MusicCandidateScore -File $file -RootDirs $roots.ToArray()
        if ($score -ge 8) {
            $scored += [PSCustomObject]@{ File = $file; Score = $score }
        }
    }

    if ($scored.Count -eq 0) {
        if ($AllowOnlineFallback) {
            try {
                [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                $cleanName = Get-CleanGameSearchName -Name $Name
                $musicDir = Join-Path $script:EngineBaseDir 'assets\music'
                New-Item -ItemType Directory -Path $musicDir -Force | Out-Null
                $key = Get-SafeAssetKey -Name $Name

                $ytDlp = Get-YtDlpPath
                if ($ytDlp -and (Test-Path -LiteralPath $ytDlp)) {
                    $ytLimit = [math]::Min(5, [math]::Max(1, $MaxTracks))
                    $outTpl = Join-Path $musicDir "${key}_%(autonumber)s.%(ext)s"
                    $ytArgs = @(
                        '--no-playlist',
                        '--ignore-errors',
                        '--quiet',
                        '--no-warnings',
                        '-N', '4',
                        '--match-filter', 'duration > 30 & duration < 600',
                        '-f', 'bestaudio[ext=m4a]/bestaudio[ext=mp3]',
                        '-o', $outTpl,
                        "ytsearch${ytLimit}:$cleanName OST soundtrack"
                    )
                    $pInfo = New-Object System.Diagnostics.ProcessStartInfo
                    $pInfo.FileName = $ytDlp
                    $pInfo.Arguments = ($ytArgs | ForEach-Object { if ($_ -match '[\s"&|<>]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ } }) -join ' '
                    $pInfo.UseShellExecute = $false
                    $pInfo.CreateNoWindow = $true
                    $proc = [System.Diagnostics.Process]::Start($pInfo)
                    if ($proc -and $proc.WaitForExit(45000)) {
                        $ytFiles = @(Get-ChildItem -LiteralPath $musicDir -File -ErrorAction SilentlyContinue | Where-Object {
                            ($_.Extension -in @('.m4a', '.mp3')) -and
                            ($_.BaseName -like "${key}_*" -or $_.BaseName -ieq $key) -and
                            $_.Length -gt 32KB
                        } | Sort-Object Name | Select-Object -First $MaxTracks)
                        if ($ytFiles.Count -gt 0) {
                            $absPaths = @($ytFiles | ForEach-Object { $_.FullName })
                            $relPaths = @($absPaths | ForEach-Object { ConvertTo-PortableAssetPath -Path $_ })
                            Save-MusicCacheEntry -Name $Name -Folder $rootKey -Paths $relPaths
                            return $absPaths
                        }
                    } elseif ($proc -and -not $proc.HasExited) {
                        try { $proc.Kill() } catch {}
                    }
                }

                $previewUrl = $null
                $previewExt = '.m4a'
                foreach ($suffix in @('soundtrack', 'OST', 'theme')) {
                    $q = [Uri]::EscapeDataString("$cleanName $suffix")
                    try {
                        $ir = Invoke-RestMethod -Uri "https://itunes.apple.com/search?term=$q&media=music&entity=song&limit=3" -TimeoutSec 7
                        if ($ir -and $ir.results) {
                            $hit = $ir.results | Where-Object { $_.previewUrl } | Select-Object -First 1
                            if ($hit) { $previewUrl = $hit.previewUrl; $previewExt = '.m4a'; break }
                        }
                    } catch {}
                }
                if (-not $previewUrl) {
                    foreach ($suffix in @('soundtrack', 'OST', 'game')) {
                        $q = [Uri]::EscapeDataString("$cleanName $suffix")
                        try {
                            $dz = Invoke-RestMethod -Uri "https://api.deezer.com/search?q=$q&limit=5" -TimeoutSec 7
                            if ($dz -and $dz.data) {
                                $hit = $dz.data | Where-Object { $_.preview } | Select-Object -First 1
                                if ($hit) { $previewUrl = $hit.preview; $previewExt = '.mp3'; break }
                            }
                        } catch {}
                    }
                }
                if ($previewUrl) {
                    $destFile = Join-Path $musicDir "$key$previewExt"
                    [void](Invoke-FastDownload -Url $previewUrl -OutFile $destFile -Connections 4 -TimeoutSec 15)
                    if ((Test-Path -LiteralPath $destFile) -and (Get-Item -LiteralPath $destFile).Length -gt 8KB) {
                        $portablePath = ConvertTo-PortableAssetPath -Path $destFile
                        Save-MusicCacheEntry -Name $Name -Folder $rootKey -Paths @($portablePath)
                        return @($destFile)
                    }
                }
            } catch {}
        }
        Save-MusicCacheEntry -Name $Name -Folder $rootKey -Paths @()
        return @()
    }

    $topTracks = $scored | Sort-Object Score -Descending | Select-Object -First $MaxTracks -ExpandProperty File
    $trackPaths = @($topTracks | ForEach-Object { $_.FullName })
    Save-MusicCacheEntry -Name $Name -Folder $rootKey -Paths $trackPaths
    return $trackPaths
}

function Find-GameMainMusic {
    param(
        [string]$Name,
        [string]$FolderPath,
        [string]$TargetPath,
        [switch]$Force
    )
    $tracks = Find-GameMusicTracks -Name $Name -FolderPath $FolderPath -TargetPath $TargetPath -Force:$Force -MaxTracks 1
    if ($tracks.Count -gt 0) { return $tracks[0] }
    return ''
}

Initialize-DataDir

function Resolve-ShortcutMeta {
    param(
        [System.IO.FileInfo]$FileInfo,
        $WshShell
    )
    $meta = [ordered]@{
        TargetPath       = ''
        WorkingDirectory = ''
        Arguments        = ''
        IconPath         = ''
        IconIndex        = 0
        Platform         = 'PC'
        FolderPath       = ''
    }
    if ($null -eq $FileInfo) { return [PSCustomObject]$meta }

    $ext = $FileInfo.Extension.ToLowerInvariant()
    if ($ext -eq '.lnk') {
        try {
            if ($null -eq $WshShell) { $WshShell = New-Object -ComObject WScript.Shell }
            $sc = $WshShell.CreateShortcut($FileInfo.FullName)
            $meta.TargetPath = [string]$sc.TargetPath
            $meta.WorkingDirectory = [string]$sc.WorkingDirectory
            $meta.Arguments = [string]$sc.Arguments

            $iconLoc = [string]$sc.IconLocation
            if (-not [string]::IsNullOrWhiteSpace($iconLoc)) {
                $parts = $iconLoc -split ','
                $rawIcon = $parts[0].Trim()
                if ($rawIcon) { $meta.IconPath = $rawIcon }
                if ($parts.Count -gt 1) {
                    $idx = 0
                    if ([int]::TryParse($parts[1].Trim(), [ref]$idx)) { $meta.IconIndex = $idx }
                }
            }
            if ([string]::IsNullOrWhiteSpace($meta.IconPath) -and $meta.TargetPath) {
                $meta.IconPath = $meta.TargetPath
            }
            if ($meta.WorkingDirectory -and (Test-Path -LiteralPath $meta.WorkingDirectory)) {
                $meta.FolderPath = $meta.WorkingDirectory
            } elseif ($meta.TargetPath -and (Test-Path -LiteralPath $meta.TargetPath)) {
                $meta.FolderPath = Split-Path -Parent $meta.TargetPath
            }
            if ($meta.TargetPath -match 'steam') { $meta.Platform = 'Steam' }
            elseif ($meta.TargetPath -match 'Epic') { $meta.Platform = 'Epic Games' }
            elseif ($meta.TargetPath -match 'Riot') { $meta.Platform = 'Riot Client' }
            elseif ($meta.TargetPath -match '^E:\\') { $meta.Platform = 'Disque E:' }
        } catch {}
    } elseif ($ext -eq '.url') {
        try {
            $lines = Get-Content -LiteralPath $FileInfo.FullName -ErrorAction SilentlyContinue
            foreach ($line in $lines) {
                if ($line -match '^URL=(.+)$') { $meta.TargetPath = $Matches[1].Trim() }
                elseif ($line -match '^IconFile=(.+)$') { $meta.IconPath = $Matches[1].Trim() }
                elseif ($line -match '^IconIndex=(\d+)$') { $meta.IconIndex = [int]$Matches[1] }
            }
            if ($meta.TargetPath -match '^steam://') { $meta.Platform = 'Steam' }
            elseif ($meta.TargetPath -match '^com\.epicgames') { $meta.Platform = 'Epic Games' }
            elseif ($meta.TargetPath -match '^uplay://') { $meta.Platform = 'Ubisoft Connect' }
        } catch {}
    }
    return [PSCustomObject]$meta
}

function Search-SteamOfficialAssets {
    param([string]$Query)
    if ([string]::IsNullOrWhiteSpace($Query)) { return @() }
    try {
        $q = [Uri]::EscapeDataString($Query.Trim())
        $url = "https://store.steampowered.com/api/storesearch/?term=$q&l=french&cc=FR"
        $resp = Invoke-RestMethod -Uri $url -TimeoutSec 8
        $items = Get-SafeProp $resp 'items'
        if (-not $items) { return @() }
        $filtered = @($items | Where-Object {
            $n = [string](Get-SafeProp $_ 'name')
            $n -notmatch 'Soundtrack|Deluxe Edition Upgrade|Bonus Edition|Artbook|Season Pass|OST$'
        })
        if ($filtered.Count -eq 0) { $filtered = @($items) }
        $results = @()
        foreach ($it in ($filtered | Select-Object -First 6)) {
            $appId = Get-SafeProp $it 'id'
            if (-not $appId) { continue }
            $results += [PSCustomObject]@{
                SteamId         = [int]$appId
                Title           = [string](Get-SafeProp $it 'name')
                HeroUrl         = "https://cdn.cloudflare.steamstatic.com/steam/apps/$appId/library_hero_2x.jpg"
                HeroFallbackUrl = "https://cdn.cloudflare.steamstatic.com/steam/apps/$appId/library_hero.jpg"
                CardUrl         = "https://cdn.cloudflare.steamstatic.com/steam/apps/$appId/library_600x900_2x.jpg"
                LogoUrl         = "https://cdn.cloudflare.steamstatic.com/steam/apps/$appId/logo.png"
            }
        }
        return $results
    } catch {
        return @()
    }
}

function Get-DiskFreeSummary {
    $summary = @{}
    foreach ($letter in @('C', 'E')) {
        try {
            $drv = [System.IO.DriveInfo]::new("$letter`:")
            if ($drv.IsReady) {
                $summary[$letter] = @{
                    Ready   = $true
                    FreeGB  = [math]::Round($drv.AvailableFreeSpace / 1GB, 1)
                    TotalGB = [math]::Round($drv.TotalSize / 1GB, 1)
                }
            } else {
                $summary[$letter] = @{ Ready = $false; FreeGB = 0; TotalGB = 0 }
            }
        } catch {
            $summary[$letter] = @{ Ready = $false; FreeGB = 0; TotalGB = 0 }
        }
    }
    return $summary
}

function Get-JsonArrayFile {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return @() }
    try {
        $raw = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
        if ([string]::IsNullOrWhiteSpace($raw)) { return @() }
        $parsed = ConvertFrom-Json -InputObject $raw
        return @($parsed | ForEach-Object { [string]$_ } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    } catch {
        return @()
    }
}

function Get-GameFavorites {
    $favPath = Join-Path $script:DataDir 'favorites.json'
    $set = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($item in @(Get-JsonArrayFile -Path $favPath)) { [void]$set.Add($item) }
    return ,$set
}

function Save-GameFavorites {
    param($FavoritesSet)
    $favPath = Join-Path $script:DataDir 'favorites.json'
    $arr = if ($null -ne $FavoritesSet) { @($FavoritesSet | Sort-Object) } else { @() }
    $json = ConvertTo-Json -InputObject $arr -Depth 2
    if ($arr.Count -eq 1 -and $json -notmatch '^\s*\[') { $json = "[`r`n    $json`r`n]" }
    [IO.File]::WriteAllText($favPath, $json, [Text.UTF8Encoding]::new($false))
}

function Get-RecentGames {
    return @(Get-JsonArrayFile -Path (Join-Path $script:DataDir 'recent.json'))
}

function Add-RecentGame {
    param([string]$GameName)
    if ([string]::IsNullOrWhiteSpace($GameName)) { return }
    $recPath = Join-Path $script:DataDir 'recent.json'
    $list = New-Object 'System.Collections.Generic.List[string]'
    $list.Add($GameName)
    foreach ($existing in @(Get-RecentGames)) {
        if (-not $list.Contains($existing)) { $list.Add($existing) }
        if ($list.Count -ge 12) { break }
    }
    $arr = $list.ToArray()
    $json = ConvertTo-Json -InputObject $arr -Depth 2
    if ($arr.Count -eq 1 -and $json -notmatch '^\s*\[') { $json = "[`r`n    $json`r`n]" }
    [IO.File]::WriteAllText($recPath, $json, [Text.UTF8Encoding]::new($false))
}

function Get-ManualGamesMap {
    $path = Join-Path $script:DataDir 'manual_games.json'
    $map = @{}
    if (-not (Test-Path -LiteralPath $path)) { return $map }
    try {
        $obj = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($null -eq $obj) { return $map }
        if ($obj -is [array]) {
            foreach ($item in @($obj)) {
                $n = [string](Get-SafeProp $item 'Name')
                if (-not [string]::IsNullOrWhiteSpace($n)) { $map[$n] = $item }
            }
        } else {
            foreach ($p in $obj.PSObject.Properties) { $map[$p.Name] = $p.Value }
        }
    } catch {}
    return $map
}

function Save-ManualGamesMap {
    param($Map)
    $path = Join-Path $script:DataDir 'manual_games.json'
    $json = ConvertTo-Json -InputObject $Map -Depth 6
    if ([string]::IsNullOrWhiteSpace($json)) { $json = '{}' }
    [IO.File]::WriteAllText($path, $json, [Text.UTF8Encoding]::new($false))
}

function Get-ManualGames {
    $map = Get-ManualGamesMap
    $list = @()
    foreach ($name in ($map.Keys | Sort-Object)) {
        $item = $map[$name]
        $target = [string](Get-SafeProp $item 'TargetPath')
        if ([string]::IsNullOrWhiteSpace($target)) { continue }
        $workingDir = [string](Get-SafeProp $item 'WorkingDirectory')
        if ([string]::IsNullOrWhiteSpace($workingDir) -and (Test-Path -LiteralPath $target)) {
            $workingDir = Split-Path -Parent $target
        }
        $platform = [string](Get-SafeProp $item 'Platform')
        if ([string]::IsNullOrWhiteSpace($platform)) { $platform = 'Ajout manuel' }
        $list += [PSCustomObject]@{
            Name             = $name
            TargetPath       = $target
            Arguments        = [string](Get-SafeProp $item 'Arguments')
            WorkingDirectory = $workingDir
            Platform         = $platform
        }
    }
    return $list
}

function Save-ManualGame {
    param(
        [string]$Name,
        [string]$TargetPath,
        [string]$Arguments = '',
        [string]$WorkingDirectory = '',
        [string]$Platform = 'Ajout manuel'
    )
    if ([string]::IsNullOrWhiteSpace($Name) -or [string]::IsNullOrWhiteSpace($TargetPath)) { return }
    $map = Get-ManualGamesMap
    $map[$Name] = [PSCustomObject]@{
        Name             = $Name
        TargetPath       = $TargetPath
        Arguments        = $Arguments
        WorkingDirectory = $WorkingDirectory
        Platform         = $Platform
        AddedAt          = (Get-Date).ToString('o')
    }
    Save-ManualGamesMap -Map $map
}

function Remove-ManualGame {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name)) { return }
    $map = Get-ManualGamesMap
    if ($map.ContainsKey($Name)) {
        $map.Remove($Name)
        Save-ManualGamesMap -Map $map
    }
}

function Save-CustomGameOverride {
    param(
        [string]$GameName,
        [string]$HeroPath,
        [string]$CardPath,
        [string]$IconPath,
        [string]$LogoPath,
        [string]$MusicPath,
        [double]$HeroOffsetX = -1,
        [double]$HeroOffsetY = -1,
        [switch]$Clear
    )
    if ([string]::IsNullOrWhiteSpace($GameName)) { return }
    $customPath = Join-Path $script:DataDir 'custom_assets.json'
    $map = @{}
    if (Test-Path -LiteralPath $customPath) {
        try {
            $obj = Get-Content -LiteralPath $customPath -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($p in $obj.PSObject.Properties) { $map[$p.Name] = $p.Value }
        } catch {}
    }

    if ($Clear) {
        $map.Remove($GameName)
    } else {
        $entry = if ($map.ContainsKey($GameName)) { $map[$GameName] } else { [PSCustomObject]@{} }
        if ($HeroPath) { $entry | Add-Member -NotePropertyName HeroPath -NotePropertyValue (ConvertTo-PortableAssetPath -Path $HeroPath) -Force }
        if ($CardPath) { $entry | Add-Member -NotePropertyName CardPath -NotePropertyValue (ConvertTo-PortableAssetPath -Path $CardPath) -Force }
        if ($IconPath) { $entry | Add-Member -NotePropertyName IconPath -NotePropertyValue (ConvertTo-PortableAssetPath -Path $IconPath) -Force }
        if ($LogoPath) { $entry | Add-Member -NotePropertyName LogoPath -NotePropertyValue (ConvertTo-PortableAssetPath -Path $LogoPath) -Force }
        if ($MusicPath) { $entry | Add-Member -NotePropertyName MusicPath -NotePropertyValue (ConvertTo-PortableAssetPath -Path $MusicPath) -Force }
        if ($HeroOffsetX -ge 0) { $entry | Add-Member -NotePropertyName HeroOffsetX -NotePropertyValue $HeroOffsetX -Force }
        if ($HeroOffsetY -ge 0) { $entry | Add-Member -NotePropertyName HeroOffsetY -NotePropertyValue $HeroOffsetY -Force }
        $map[$GameName] = $entry
    }
    $json = ConvertTo-Json -InputObject $map -Depth 4
    [IO.File]::WriteAllText($customPath, $json, [Text.UTF8Encoding]::new($false))
}

$script:RenamesCacheMem = $null
$script:RenamesCacheTicks = -1L

function Get-GameRenamesMap {
    $renPath = Join-Path $script:DataDir 'renames.json'
    if (-not (Test-Path -LiteralPath $renPath)) { return @{} }
    try {
        $ticks = ([IO.FileInfo]$renPath).LastWriteTimeUtc.Ticks
        if ($null -ne $script:RenamesCacheMem -and $script:RenamesCacheTicks -eq $ticks) {
            return $script:RenamesCacheMem
        }
        $map = @{}
        $obj = Get-Content -LiteralPath $renPath -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($p in $obj.PSObject.Properties) { $map[$p.Name] = [string]$p.Value }
        $script:RenamesCacheMem = $map
        $script:RenamesCacheTicks = $ticks
        return $map
    } catch {
        return @{}
    }
}

function Rename-JsonMapKey {
    param([string]$FilePath, [string]$OldKey, [string]$NewKey)
    if (-not (Test-Path -LiteralPath $FilePath) -or $OldKey -eq $NewKey) { return }
    try {
        $obj = Get-Content -LiteralPath $FilePath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($null -eq $obj) { return }
        $map = [ordered]@{}
        foreach ($p in $obj.PSObject.Properties) {
            if ($p.Name -eq $OldKey) { $map[$NewKey] = $p.Value }
            elseif (-not $map.Contains($p.Name)) { $map[$p.Name] = $p.Value }
        }
        [IO.File]::WriteAllText($FilePath, (ConvertTo-Json -InputObject $map -Depth 6), [Text.UTF8Encoding]::new($false))
    } catch {}
}

function Rename-JsonArrayItem {
    param([string]$FilePath, [string]$OldVal, [string]$NewVal)
    if (-not (Test-Path -LiteralPath $FilePath) -or $OldVal -eq $NewVal) { return }
    try {
        $arr = @(Get-JsonArrayFile -Path $FilePath)
        $updated = @($arr | ForEach-Object { if ($_ -eq $OldVal) { $NewVal } else { $_ } } | Select-Object -Unique)
        $json = ConvertTo-Json -InputObject $updated -Depth 2
        if ($updated.Count -eq 1 -and $json -notmatch '^\s*\[') { $json = "[`r`n    $json`r`n]" }
        [IO.File]::WriteAllText($FilePath, $json, [Text.UTF8Encoding]::new($false))
    } catch {}
}

function Save-GameRename {
    param(
        [string]$OldName,
        [string]$NewName
    )
    if ([string]::IsNullOrWhiteSpace($OldName) -or [string]::IsNullOrWhiteSpace($NewName)) { return $false }
    $NewName = $NewName.Trim()
    if ($OldName -eq $NewName) { return $true }

    New-Item -ItemType Directory -Path $script:DataDir -Force | Out-Null
    $renPath = Join-Path $script:DataDir 'renames.json'
    $renMap = Get-GameRenamesMap
    $newMap = [ordered]@{}
    $origKey = $OldName
    foreach ($k in $renMap.Keys) {
        if ($renMap[$k] -eq $OldName) { $origKey = $k }
        $newMap[$k] = $renMap[$k]
    }
    $newMap[$origKey] = $NewName
    [IO.File]::WriteAllText($renPath, (ConvertTo-Json -InputObject $newMap -Depth 2), [Text.UTF8Encoding]::new($false))
    $script:RenamesCacheMem = $null

    Rename-JsonArrayItem -FilePath (Join-Path $script:DataDir 'favorites.json') -OldVal $OldName -NewVal $NewName
    Rename-JsonArrayItem -FilePath (Join-Path $script:DataDir 'recent.json') -OldVal $OldName -NewVal $NewName
    Rename-JsonArrayItem -FilePath (Join-Path $script:DataDir 'hidden.json') -OldVal $OldName -NewVal $NewName
    foreach ($f in @('custom_assets.json', 'pools.json', 'presets.json', 'music_cache.json', 'playtime.json', 'saves.json', 'launch_actions.json')) {
        Rename-JsonMapKey -FilePath (Join-Path $script:DataDir $f) -OldKey $OldName -NewKey $NewName
    }
    $script:CustomAssetsCacheMem = $null
    $script:MusicCacheMem = $null
    return $true
}

$script:CustomAssetsCacheMem = $null
$script:CustomAssetsCacheTicks = -1L
$script:MetadataCacheMem = $null
$script:MetadataCacheTicks = -1L
$script:ThemeColorCache = @{}

function Get-ThemeColorCached {
    param(
        [string]$ImagePath,
        [string]$FallbackHex = '#EAB676'
    )
    if ([string]::IsNullOrWhiteSpace($ImagePath) -or -not (Test-Path -LiteralPath $ImagePath)) { return $FallbackHex }
    try {
        $ticks = ([IO.FileInfo]$ImagePath).LastWriteTimeUtc.Ticks
        $cacheKey = "$ImagePath|$ticks"
        if ($script:ThemeColorCache.ContainsKey($cacheKey)) {
            return $script:ThemeColorCache[$cacheKey]
        }
        $color = [WallpaperColorExtractorV2]::ExtractThemeColor($ImagePath, $FallbackHex)
        $script:ThemeColorCache[$cacheKey] = $color
        return $color
    } catch {
        return $FallbackHex
    }
}

function Get-CustomAssetsMap {
    $customPath = Join-Path $script:DataDir 'custom_assets.json'
    if (-not (Test-Path -LiteralPath $customPath)) { return @{} }
    try {
        $ticks = ([IO.FileInfo]$customPath).LastWriteTimeUtc.Ticks
        if ($null -ne $script:CustomAssetsCacheMem -and $script:CustomAssetsCacheTicks -eq $ticks) {
            return $script:CustomAssetsCacheMem
        }
        $map = @{}
        $obj = Get-Content -LiteralPath $customPath -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($p in $obj.PSObject.Properties) {
            $val = $p.Value
            if ($null -ne $val) {
                foreach ($prop in @('HeroPath', 'CardPath', 'IconPath', 'LogoPath', 'MusicPath')) {
                    if ($val.PSObject.Properties[$prop] -and -not [string]::IsNullOrWhiteSpace([string]$val.$prop)) {
                        $resolved = Resolve-PortableAssetPath -Path ([string]$val.$prop)
                        if ($resolved) { $val.$prop = $resolved }
                    }
                }
            }
            $map[$p.Name] = $val
        }
        $script:CustomAssetsCacheMem = $map
        $script:CustomAssetsCacheTicks = $ticks
        return $map
    } catch {
        return @{}
    }
}

function Resolve-BundledAssetPath {
    param(
        [string]$Path,
        [string]$SubDir
    )
    if ([string]::IsNullOrWhiteSpace($Path)) { return '' }
    $leaf = Split-Path -Leaf $Path
    if ([string]::IsNullOrWhiteSpace($leaf)) { return '' }
    $localDir = Join-Path $script:EngineBaseDir "assets\$SubDir"
    $candidate = Join-Path $localDir $leaf
    if (Test-Path -LiteralPath $candidate) { return $candidate }
    if (Test-Path -LiteralPath $Path) { return $Path }
    return ''
}

function Resolve-PortableAssetPath {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return '' }
    if (-not [IO.Path]::IsPathRooted($Path)) {
        foreach ($base in @($script:DataDir, $script:EngineBaseDir)) {
            if ([string]::IsNullOrWhiteSpace($base)) { continue }
            $cand = Join-Path $base $Path
            if (Test-Path -LiteralPath $cand) { return $cand }
        }
        return $Path
    }
    if (Test-Path -LiteralPath $Path) { return $Path }
    $leaf = Split-Path -Leaf $Path
    if (-not [string]::IsNullOrWhiteSpace($leaf)) {
        foreach ($dir in @($script:CustomDir, (Join-Path $script:EngineBaseDir 'assets\custom'), $script:IconDir, $script:LogoDir, (Join-Path $script:EngineBaseDir 'assets\icons'), (Join-Path $script:EngineBaseDir 'assets\logo'))) {
            if ([string]::IsNullOrWhiteSpace($dir)) { continue }
            $cand = Join-Path $dir $leaf
            if (Test-Path -LiteralPath $cand) { return $cand }
        }
    }
    return ''
}

function ConvertTo-PortableAssetPath {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return '' }
    if (-not [IO.Path]::IsPathRooted($Path)) { return $Path }
    $full = $Path
    try { $full = [IO.Path]::GetFullPath($Path) } catch {}
    foreach ($base in @($script:EngineBaseDir, $script:DataDir)) {
        if ([string]::IsNullOrWhiteSpace($base)) { continue }
        $baseFull = $base
        try { $baseFull = [IO.Path]::GetFullPath($base).TrimEnd('\') + '\' } catch {}
        if ($full.StartsWith($baseFull, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $full.Substring($baseFull.Length)
        }
    }
    return $Path
}

function Get-MetadataMap {
    $metaPath = Join-Path $script:EngineBaseDir 'assets\metadata.json'
    if (-not (Test-Path -LiteralPath $metaPath)) { return @{} }
    try {
        $ticks = ([IO.FileInfo]$metaPath).LastWriteTimeUtc.Ticks
        if ($null -ne $script:MetadataCacheMem -and $script:MetadataCacheTicks -eq $ticks) {
            return $script:MetadataCacheMem
        }
        $map = @{}
        $obj = Get-Content -LiteralPath $metaPath -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($p in $obj.PSObject.Properties) {
            $value = $p.Value
            if ($value -and $value.PSObject.Properties['HeroPath']) {
                $value.HeroPath = Resolve-BundledAssetPath -Path ([string]$value.HeroPath) -SubDir 'hero'
            }
            if ($value -and $value.PSObject.Properties['CardPath']) {
                $value.CardPath = Resolve-BundledAssetPath -Path ([string]$value.CardPath) -SubDir 'card'
            }
            if ($value -and $value.PSObject.Properties['LogoPath']) {
                $value.LogoPath = Resolve-BundledAssetPath -Path ([string]$value.LogoPath) -SubDir 'logo'
            }
            if ($value -and $value.PSObject.Properties['MusicPath']) {
                $value.MusicPath = Resolve-BundledAssetPath -Path ([string]$value.MusicPath) -SubDir 'music'
            }
            $map[$p.Name] = $value
        }
        $script:MetadataCacheMem = $map
        $script:MetadataCacheTicks = $ticks
        return $map
    } catch {
        return @{}
    }
}

function Get-LaunchersLibrary {
    $candidates = @(
        @{ Name = 'Steam'; Path = "${env:ProgramFiles(x86)}\Steam\steam.exe"; Color = '#60A5FA'; IconPath = 'M12,2A10,10 0 0,1 22,12A10,10 0 0,1 12,22A10,10 0 0,1 2,12A10,10 0 0,1 12,2M12,4A8,8 0 0,0 4,12A8,8 0 0,0 12,20A8,8 0 0,0 20,12A8,8 0 0,0 12,4M9,10H15V14H9V10Z' },
        @{ Name = 'Epic Games'; Path = "${env:ProgramFiles(x86)}\Epic Games\Launcher\Portal\Binaries\Win32\EpicGamesLauncher.exe"; Color = '#E5E7EB'; IconPath = 'M12,2L2,7V17L12,22L22,17V7L12,2M12,4L19.5,9.5L12,15L4.5,9.5L12,4Z' },
        @{ Name = 'Ubisoft'; Path = "${env:ProgramFiles(x86)}\Ubisoft\Ubisoft Game Launcher\UbisoftConnect.exe"; Color = '#38BDF8'; IconPath = 'M12,2A10,10 0 0,1 22,12A10,10 0 0,1 12,22A10,10 0 0,1 2,12A10,10 0 0,1 12,2Z' },
        @{ Name = 'GOG Galaxy'; Path = "${env:ProgramFiles(x86)}\GOG Galaxy\GalaxyClient.exe"; Color = '#C084FC'; IconPath = 'M12,2L20,12L12,22L4,12Z' },
        @{ Name = 'Battle.net'; Path = "${env:ProgramFiles(x86)}\Battle.net\Battle.net Launcher.exe"; Color = '#38BDF8'; IconPath = 'M12,2C6.48,2 2,6.48 2,12C2,17.52 6.48,22 12,22C17.52,22 22,17.52 22,12C22,6.48 17.52,2 12,2Z' },
        @{ Name = 'Riot Client'; Path = "C:\Riot Games\Riot Client\RiotClientServices.exe"; Color = '#FB7185'; IconPath = 'M12,2L21,7V17L12,22L3,17V7L12,2Z' }
    )
    $list = New-Object 'System.Collections.Generic.List[LauncherItemVM]'
    $icoDir = $script:IconDir
    New-Item -ItemType Directory -Path $icoDir -Force | Out-Null

    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath $c.Path) {
            $key = Get-SafeAssetKey -Name "launcher_$($c.Name)"
            $icoPng = Join-Path $icoDir "$key.png"
            if (-not (Test-Path -LiteralPath $icoPng)) {
                [void][HiResIconLoaderV2]::SaveIconPng($c.Path, 0, $icoPng)
            }
            $iconBmp = if (Test-Path -LiteralPath $icoPng) { New-FrozenBitmapImage -Path $icoPng -DecodePixelWidth 48 } else { $null }
            $brush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($c.Color)
            $brush.Freeze()
            $geom = [System.Windows.Media.Geometry]::Parse($c.IconPath)
            $geom.Freeze()

            $vm = New-Object LauncherItemVM
            $vm.Name = $c.Name
            $vm.ShortcutPath = $c.Path
            $vm.AccentColor = $c.Color
            $vm.AccentBrush = $brush
            $vm.IconImage = $iconBmp
            $vm.HasIconImage = ($null -ne $iconBmp)
            $vm.IconImageVisibility = if ($null -ne $iconBmp) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
            $vm.VectorVisibility = if ($null -ne $iconBmp) { [System.Windows.Visibility]::Collapsed } else { [System.Windows.Visibility]::Visible }
            $vm.IconGeometry = $geom
            $list.Add($vm)
        }
    }
    return $list.ToArray()
}

function Get-GamesLibraryCore {
    param([switch]$AutoSyncMissing)

    $shortcutDirs = @(
        "$env:USERPROFILE\OneDrive\Bureau\Raccourcis - Jeux",
        (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Raccourcis - Jeux')
    ) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) -and (Test-Path -LiteralPath $_) } | Select-Object -Unique

    $metaMap = Get-MetadataMap
    $customMap = Get-CustomAssetsMap
    $renamesMap = Get-GameRenamesMap
    $favorites = Get-GameFavorites
    $heroDir = Join-Path $script:EngineBaseDir 'assets\hero'
    $cardDir = Join-Path $script:EngineBaseDir 'assets\card'
    $logoDir = Join-Path $script:EngineBaseDir 'assets\logo'
    $musicDir = Join-Path $script:EngineBaseDir 'assets\music'
    $customDirs = @($script:CustomDir, (Join-Path $script:EngineBaseDir 'assets\custom'))

    $gameEntries = @()
    $seenNames = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $wsh = New-Object -ComObject WScript.Shell

    foreach ($manual in @(Get-ManualGames)) {
        if (-not $seenNames.Add($manual.Name)) { continue }
        $manualTarget = [string]$manual.TargetPath
        $manualIcon = $manualTarget
        if ($manualTarget -and (Test-Path -LiteralPath $manualTarget -PathType Container)) {
            $manualIcon = Find-BestGameExe -GameDir $manualTarget
        }
        $gameEntries += [PSCustomObject]@{
            Name         = $manual.Name
            ShortcutPath = $manualTarget
            FolderPath   = $manual.WorkingDirectory
            Platform     = $manual.Platform
            IconSource   = $manualIcon
            IconIndex    = 0
            Arguments    = $manual.Arguments
            IsManual     = $true
        }
    }

    foreach ($shortcutsDir in $shortcutDirs) {
        $files = Get-ChildItem -LiteralPath $shortcutsDir -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Extension -in @('.lnk', '.url') } |
            Sort-Object Name
        foreach ($f in $files) {
            $name = [System.IO.Path]::GetFileNameWithoutExtension($f.Name)
            if (-not $seenNames.Add($name)) { continue }
            $scMeta = Resolve-ShortcutMeta -FileInfo $f -WshShell $wsh
            $gameEntries += [PSCustomObject]@{
                Name         = $name
                ShortcutPath = $f.FullName
                FolderPath   = $scMeta.FolderPath
                Platform     = $scMeta.Platform
                IconSource   = $scMeta.IconPath
                IconIndex    = $scMeta.IconIndex
                Arguments    = $scMeta.Arguments
                IsManual     = $false
            }
        }
    }

    if ($gameEntries.Count -eq 0 -and $metaMap.Count -gt 0) {
        foreach ($name in ($metaMap.Keys | Sort-Object)) {
            $gameEntries += [PSCustomObject]@{
                Name         = $name
                ShortcutPath = ''
                FolderPath   = ''
                Platform     = 'Windows'
                IconSource   = ''
                IconIndex    = 0
                Arguments    = ''
                IsManual     = $false
            }
        }
    }

    $games = New-Object 'System.Collections.Generic.List[GameItemVM]'
    $brushConv = [System.Windows.Media.BrushConverter]::new()

    foreach ($entry in $gameEntries) {
        $rawName = $entry.Name
        $name = if ($renamesMap.ContainsKey($rawName)) { $renamesMap[$rawName] } else { $rawName }
        $key = Get-SafeAssetKey -Name $name
        $rawKey = Get-SafeAssetKey -Name $rawName
        $meta = if ($metaMap.ContainsKey($name)) { $metaMap[$name] } elseif ($metaMap.ContainsKey($rawName)) { $metaMap[$rawName] } else { $null }
        $custom = if ($customMap.ContainsKey($name)) { $customMap[$name] } elseif ($customMap.ContainsKey($rawName)) { $customMap[$rawName] } else { $null }

        $customHero = Resolve-ExistingAssetPath -Path ([string](Get-SafeProp $custom 'HeroPath')) -FallbackDirs $customDirs -SubDir 'hero'
        $heroPath = if ($customHero) { $customHero } else { [string](Get-SafeProp $meta 'HeroPath') }
        if (-not $heroPath -or -not (Test-Path -LiteralPath $heroPath)) {
            foreach ($k in @($key, $rawKey)) {
                foreach ($ext in @('.jpg', '.png')) {
                    $cand = Join-Path $heroDir "$k$ext"
                    if (Test-Path -LiteralPath $cand) { $heroPath = $cand; break }
                }
                if ($heroPath -and (Test-Path -LiteralPath $heroPath)) { break }
            }
        }

        $customCard = Resolve-ExistingAssetPath -Path ([string](Get-SafeProp $custom 'CardPath')) -FallbackDirs $customDirs -SubDir 'card'
        $cardPath = if ($customCard) { $customCard } else { [string](Get-SafeProp $meta 'CardPath') }
        if (-not $cardPath -or -not (Test-Path -LiteralPath $cardPath)) {
            foreach ($k in @($key, $rawKey)) {
                foreach ($ext in @('.jpg', '.png')) {
                    $cand = Join-Path $cardDir "$k$ext"
                    if (Test-Path -LiteralPath $cand) { $cardPath = $cand; break }
                }
                if ($cardPath -and (Test-Path -LiteralPath $cardPath)) { break }
            }
        }

        $customLogo = Resolve-ExistingAssetPath -Path ([string](Get-SafeProp $custom 'LogoPath')) -FallbackDirs $customDirs -SubDir 'logo'
        $logoPath = if ($customLogo) { $customLogo } else { [string](Get-SafeProp $meta 'LogoPath') }
        if (-not $logoPath -or -not (Test-Path -LiteralPath $logoPath)) {
            foreach ($dir in @($script:LogoDir, $logoDir)) {
                foreach ($ext in @('.png', '.jpg')) {
                    $cand = Join-Path $dir "$key$ext"
                    if (Test-Path -LiteralPath $cand) { $logoPath = $cand; break }
                }
                if ($logoPath -and (Test-Path -LiteralPath $logoPath)) { break }
            }
        }

        $customMusic = Resolve-ExistingAssetPath -Path ([string](Get-SafeProp $custom 'MusicPath')) -FallbackDirs $customDirs -SubDir 'music'
        $musicPath = if ($customMusic) { $customMusic } else { [string](Get-SafeProp $meta 'MusicPath') }
        if (-not $musicPath -or -not (Test-Path -LiteralPath $musicPath)) {
            foreach ($k in @($key, $rawKey)) {
                foreach ($ext in @('.mp3', '.m4a', '.wav')) {
                    $cand = Join-Path $musicDir "$k$ext"
                    if (Test-Path -LiteralPath $cand) { $musicPath = $cand; break }
                }
                if ($musicPath -and (Test-Path -LiteralPath $musicPath)) { break }
            }
        }
        $musicPaths = @()
        $musicScanned = $false
        if (-not $musicPath -or -not (Test-Path -LiteralPath $musicPath)) {
            $musicPaths = Find-GameMusicTracks -Name $name -FolderPath $entry.FolderPath -TargetPath $entry.ShortcutPath
            $musicScanned = $musicPaths.Count -gt 0
            if ($musicScanned) { $musicPath = $musicPaths[0] }
        } else {
            $musicPaths = @($musicPath)
        }

        $customIcon = Resolve-ExistingAssetPath -Path ([string](Get-SafeProp $custom 'IconPath')) -FallbackDirs $customDirs -SubDir 'icons'
        $icoPng = if ($customIcon) { $customIcon } else { Get-GameIconPath -Key $key }
        if ($AutoSyncMissing -and -not $icoPng) {
            $iconSource = [string]$entry.IconSource
            if (-not $iconSource -and $entry.ShortcutPath -match '\.exe$') { $iconSource = $entry.ShortcutPath }
            if ($iconSource) {
                $icoPng = Save-GameIcon -Name $name -SourcePath $iconSource -IconIndex $entry.IconIndex
            }
        }
        if (-not $icoPng -and $entry.ShortcutPath -and (Test-Path -LiteralPath $entry.ShortcutPath)) {
            $icoPng = Save-GameIcon -Name $name -SourcePath $entry.ShortcutPath -IconIndex $entry.IconIndex
        }

        $accentHex = if ($customHero -and (Test-Path -LiteralPath $customHero)) {
            Get-ThemeColorCached -ImagePath $customHero -FallbackHex '#EAB676'
        } else {
            [string](Get-SafeProp $meta 'AccentHex')
        }
        if ([string]::IsNullOrWhiteSpace($accentHex)) {
            $accentHex = if ($heroPath) { Get-ThemeColorCached -ImagePath $heroPath -FallbackHex '#EAB676' } else { '#EAB676' }
        }
        $accentBrush = $brushConv.ConvertFromString($accentHex)
        $accentBrush.Freeze()

        $trackLabel = [string](Get-SafeProp $meta 'TrackLabel')
        if ([string]::IsNullOrWhiteSpace($trackLabel)) {
            $trackLabel = if ($musicScanned -and $musicPaths.Count -gt 0) {
                "$name — $([IO.Path]::GetFileNameWithoutExtension($musicPaths[0]))"
            } else {
                "$name — Original Theme"
            }
        }

        $isFav = $favorites.Contains($name)

        $iconBmp = if ($icoPng) { New-FrozenBitmapImage -Path $icoPng -DecodePixelWidth 64 } else { $null }
        $cardBmp = if ($cardPath) { New-FrozenBitmapImage -Path $cardPath -DecodePixelWidth 420 } else { $null }
        $heroBmpThumb = if ($heroPath) { New-FrozenBitmapImage -Path $heroPath -DecodePixelWidth 540 } else { $null }

        $hasIcon = ($null -ne $iconBmp)
        $hasCard = ($null -ne $cardBmp)
        $hasHero = ($null -ne $heroBmpThumb)

        if (-not $hasHero -and $hasCard) { $heroPath = $cardPath; $heroBmpThumb = $cardBmp; $hasHero = $true }
        if (-not $hasCard -and $hasHero) { $cardPath = $heroPath; $cardBmp = $heroBmpThumb; $hasCard = $true }

        if (-not $hasCard) {
            New-Item -ItemType Directory -Path $script:CustomDir -Force | Out-Null
            $autoCard = Join-Path $script:CustomDir "${key}_auto_card.png"
            if (-not (Test-Path -LiteralPath $autoCard)) {
                [CardEmblemGeneratorV2]::GenerateDistinctCard($autoCard, $name, $accentHex, $(if ($hasIcon) { $icoPng } else { '' }), [math]::Abs($name.GetHashCode()))
            }
            $cardBmp = New-FrozenBitmapImage -Path $autoCard -DecodePixelWidth 420
            if ($null -ne $cardBmp) {
                $cardPath = $autoCard
                $hasCard = $true
                if (-not $hasHero) { $heroPath = $autoCard; $heroBmpThumb = $cardBmp; $hasHero = $true }
            }
        }

        $platformDisplay = [string]$entry.Platform
        if ($platformDisplay -match 'E:\\Jeux|Disque E') { $platformDisplay = 'Disque E:' }
        elseif ($platformDisplay -match 'Steam') { $platformDisplay = 'Steam' }
        elseif ($platformDisplay -match 'Epic') { $platformDisplay = 'Epic Games' }
        elseif ($platformDisplay -match 'Ubisoft') { $platformDisplay = 'Ubisoft Connect' }
        elseif ($platformDisplay -match 'GOG') { $platformDisplay = 'GOG Galaxy' }
        elseif ($platformDisplay -match 'Battle\.net') { $platformDisplay = 'Battle.net' }
        elseif ($platformDisplay -match 'Riot') { $platformDisplay = 'Riot Client' }
        elseif ($platformDisplay -match 'Manuel') { $platformDisplay = 'Ajout manuel' }
        elseif ([string]::IsNullOrWhiteSpace($platformDisplay) -or $platformDisplay -eq 'PC') { $platformDisplay = 'Windows' }

        $tagline = if ($musicPaths.Count -gt 0) { 'Prêt à jouer • Thème audio disponible' } else { 'Prêt à jouer • Lancement instantané' }

        $vm = New-Object GameItemVM
        $vm.Name = $name
        $vm.Platform = $entry.Platform
        $vm.PlatformDisplay = $platformDisplay
        $vm.Tagline = $tagline
        $vm.ShortcutPath = $entry.ShortcutPath
        $vm.FolderPath = $entry.FolderPath
        $vm.Arguments = $entry.Arguments
        $vm.IsManual = [bool]$entry.IsManual
        $vm.AccentColor = $accentHex
        $vm.AccentBrush = $accentBrush
        $vm.TrackLabel = $trackLabel
        $vm.HeroPath = if ($hasHero) { $heroPath } else { $null }
        $vm.HeroImage = $heroBmpThumb
        $vm.CardPath = if ($hasCard) { $cardPath } else { $null }
        $vm.CardImage = $cardBmp
        $vm.LogoPath = if ($logoPath -and (Test-Path -LiteralPath $logoPath)) { $logoPath } else { $null }
        $vm.IconPath = if ($hasIcon) { $icoPng } else { $null }
        $vm.IconImage = $iconBmp
        $vm.HasIcon = $hasIcon
        $vm.IconVisibility = if ($hasIcon) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        $vm.HasCardImage = $hasCard
        $vm.HasCardImageInverse = if ($hasCard) { [System.Windows.Visibility]::Collapsed } else { [System.Windows.Visibility]::Visible }
        $vm.HasHeroImage = $hasHero
        $vm.HasHeroImageInverse = if ($hasHero) { [System.Windows.Visibility]::Collapsed } else { [System.Windows.Visibility]::Visible }
        $vm.FirstChar = if ($name.Length -gt 0) { $name.Substring(0, 1).ToUpperInvariant() } else { 'G' }
        $vm.MusicPath = $musicPath
        $vm.MusicPaths = [string[]]$musicPaths
        $vm.HasMusic = ($musicPaths.Count -gt 0)
        $vm.IsFavorite = $isFav
        $vm.StarVisibility = if ($isFav) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        $vm.HeroOffsetX = $(if ($custom) { $v = Get-SafeProp $custom 'HeroOffsetX'; if ($null -ne $v) { [double]$v } else { 0.5 } } else { 0.5 })
        $vm.HeroOffsetY = $(if ($custom) { $v = Get-SafeProp $custom 'HeroOffsetY'; if ($null -ne $v) { [double]$v } else { 0.5 } } else { 0.5 })

        $games.Add($vm)
    }
    return $games.ToArray()
}

function Format-ByteSize {
    param([long]$Bytes)
    if ($Bytes -ge 1GB) { return ('{0:N2} Go' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N1} Mo' -f ($Bytes / 1MB)) }
    if ($Bytes -ge 1KB) { return ('{0:N0} Ko' -f ($Bytes / 1KB)) }
    return "$Bytes o"
}

function Get-DetectedArchives {
    param(
        [string[]]$SearchRoots,
        [int]$MinSizeMB = 1
    )
    $minBytes = [long]$MinSizeMB * 1MB
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $results = @()

    foreach ($root in $SearchRoots) {
        if ([string]::IsNullOrWhiteSpace($root) -or -not (Test-Path -LiteralPath $root)) { continue }
        $files = Get-ChildItem -LiteralPath $root -Recurse -Depth 1 -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Extension -in @('.zip', '.rar', '.7z') -and $_.Length -ge $minBytes }
        foreach ($f in $files) {
            if ($f.Name -match '\.part(\d+)\.rar$' -and [int]$Matches[1] -gt 1) { continue }
            if (-not $seen.Add($f.FullName)) { continue }
            $results += [PSCustomObject]@{
                Name        = $f.Name
                FullPath    = $f.FullName
                Folder      = $f.DirectoryName
                SizeBytes   = $f.Length
                SizeDisplay = (Format-ByteSize -Bytes $f.Length)
                Selected    = $true
            }
        }
    }
    return @($results | Sort-Object SizeBytes -Descending)
}

function Find-BestGameExe {
    param([string]$GameDir)
    if ([string]::IsNullOrWhiteSpace($GameDir) -or -not (Test-Path -LiteralPath $GameDir)) { return '' }
    $exes = Get-ChildItem -LiteralPath $GameDir -Recurse -File -Filter '*.exe' -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notmatch '^(unins|crash|unitycrashhandler|vcredist|dxsetup|redist|setup|install)' }
    if (-not $exes) { return '' }
    $best = $exes | Sort-Object @{ Expression = { $_.DirectoryName -eq $GameDir }; Descending = $true }, @{ Expression = { $_.Length }; Descending = $true } | Select-Object -First 1
    return $best.FullName
}

function Sync-NewGameAssets {
    param(
        [string]$GameName,
        [string]$IconSourcePath,
        [string]$GameFolder
    )
    if ([string]::IsNullOrWhiteSpace($GameName)) { return }
    $key = Get-SafeAssetKey -Name $GameName
    $icoDir = $script:IconDir
    $heroDir = Join-Path $script:EngineBaseDir 'assets\hero'
    $cardDir = Join-Path $script:EngineBaseDir 'assets\card'
    $logoDir = $script:LogoDir
    New-Item -ItemType Directory -Path $icoDir, $heroDir, $cardDir, $logoDir -Force | Out-Null

    $icoPng = Join-Path $icoDir "$key.png"
    if ($IconSourcePath -and (Test-Path -LiteralPath $IconSourcePath) -and -not (Test-Path -LiteralPath $icoPng)) {
        [void][HiResIconLoaderV2]::SaveIconPng($IconSourcePath, 0, $icoPng)
    }

    $heroJpg = Join-Path $heroDir "$key.jpg"
    $cardJpg = Join-Path $cardDir "$key.jpg"
    $cardPng = Join-Path $cardDir "$key.png"
    $logoPng = Join-Path $logoDir "$key.png"

    $hits = @(Search-SteamOfficialAssets -Query $GameName)
    if ($hits.Count -gt 0) {
        $hit = $hits[0]
        if (-not (Test-Path -LiteralPath $heroJpg)) {
            foreach ($hUrl in @($hit.HeroUrl, $hit.HeroFallbackUrl)) {
                if ([string]::IsNullOrWhiteSpace($hUrl)) { continue }
                try {
                    Invoke-WebRequest -Uri $hUrl -OutFile $heroJpg -TimeoutSec 10 -UseBasicParsing
                    if ((Test-Path -LiteralPath $heroJpg) -and (Get-Item -LiteralPath $heroJpg).Length -gt 4096) { break }
                    Remove-Item -LiteralPath $heroJpg -Force -ErrorAction SilentlyContinue
                } catch {
                    Remove-Item -LiteralPath $heroJpg -Force -ErrorAction SilentlyContinue
                }
            }
        }
        if (-not (Test-Path -LiteralPath $cardJpg)) {
            try { Invoke-WebRequest -Uri $hit.CardUrl -OutFile $cardJpg -TimeoutSec 10 -UseBasicParsing } catch {}
        }
        if (-not (Test-Path -LiteralPath $logoPng)) {
            try {
                Invoke-WebRequest -Uri $hit.LogoUrl -OutFile $logoPng -TimeoutSec 10 -UseBasicParsing
                if ((Test-Path -LiteralPath $logoPng) -and (Get-Item -LiteralPath $logoPng).Length -lt 1024) {
                    Remove-Item -LiteralPath $logoPng -Force -ErrorAction SilentlyContinue
                }
            } catch {
                Remove-Item -LiteralPath $logoPng -Force -ErrorAction SilentlyContinue
            }
        }
    }

    if (-not (Test-Path -LiteralPath $cardJpg) -and -not (Test-Path -LiteralPath $cardPng)) {
        $accent = if (Test-Path -LiteralPath $heroJpg) { [WallpaperColorExtractorV2]::ExtractThemeColor($heroJpg, '#EAB676') } else { '#EAB676' }
        [CardEmblemGeneratorV2]::GenerateDistinctCard($cardPng, $GameName, $accent, $icoPng, [math]::Abs($GameName.GetHashCode()))
    }
}

function Invoke-ArchiveExtractToDrive {
    param(
        [string]$ArchivePath,
        [string]$DestRoot = 'E:\Jeux',
        [switch]$DeleteSource,
        [switch]$CreateShortcut,
        $CancelState,
        [scriptblock]$OnProgress
    )
    $result = [ordered]@{
        Success       = $false
        Message       = ''
        GameName      = ''
        FinalPath     = ''
        ShortcutPath  = ''
        DeletedSource = $false
        RedistDir     = ''
    }

    if ([string]::IsNullOrWhiteSpace($ArchivePath) -or -not (Test-Path -LiteralPath $ArchivePath)) {
        $result.Message = "Archive introuvable : $ArchivePath"
        return [PSCustomObject]$result
    }

    $baseName = [System.IO.Path]::GetFileNameWithoutExtension($ArchivePath) -replace '\.part\d+$', ''
    $result.GameName = $baseName
    $targetDir = Join-Path $DestRoot $baseName

    try {
        $driveLetter = ([IO.Path]::GetPathRoot($targetDir)).TrimEnd('\', ':')
        $drv = [System.IO.DriveInfo]::new($driveLetter)
        $archBytes = ([IO.FileInfo]$ArchivePath).Length
        if ($drv.IsReady -and $drv.AvailableFreeSpace -lt ($archBytes * 1.05)) {
            $freeGB = [math]::Round($drv.AvailableFreeSpace / 1GB, 1)
            $needGB = [math]::Round(($archBytes * 1.05) / 1GB, 1)
            $result.Message = "Espace insuffisant sur $driveLetter`: ($freeGB Go libres, au moins $needGB Go requis)."
            return [PSCustomObject]$result
        }
    } catch {}

    New-Item -ItemType Directory -Path $targetDir -Force | Out-Null

    try {
        $sevenZip = @(
            'C:\Program Files\7-Zip\7z.exe',
            'C:\Program Files (x86)\7-Zip\7z.exe'
        ) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1

        $unrar = @(
            'C:\Program Files\WinRAR\UnRAR.exe',
            'C:\Program Files (x86)\WinRAR\UnRAR.exe'
        ) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1

        if ($unrar -and $ArchivePath -match '\.rar$') {
            $driveLetter = ([IO.Path]::GetPathRoot($targetDir)).TrimEnd('\', ':')
            $archiveBytes = [math]::Max(1L, ([IO.FileInfo]$ArchivePath).Length)
            $startFree = try { [System.IO.DriveInfo]::new($driveLetter).AvailableFreeSpace } catch { 0L }

            $psi = New-Object System.Diagnostics.ProcessStartInfo
            $psi.FileName = $unrar
            $psi.Arguments = "x -o+ -y `"$ArchivePath`" `"$targetDir\`""
            $psi.UseShellExecute = $false
            $psi.CreateNoWindow = $true
            $psi.RedirectStandardOutput = $true
            $psi.RedirectStandardError = $true

            $proc = [System.Diagnostics.Process]::Start($psi)
            $proc.BeginOutputReadLine()
            $proc.BeginErrorReadLine()
            $lastPct = -1
            while (-not $proc.HasExited) {
                if ($CancelState -and $CancelState.Requested) {
                    try { $proc.Kill() } catch {}
                    break
                }
                if ($startFree -gt 0) {
                    try {
                        $curFree = [System.IO.DriveInfo]::new($driveLetter).AvailableFreeSpace
                        $written = [math]::Max(0L, $startFree - $curFree)
                        $pct = [math]::Min(99, [math]::Max(1, [int](($written * 100.0) / $archiveBytes)))
                        if ($pct -ne $lastPct) {
                            $lastPct = $pct
                            if ($OnProgress) { & $OnProgress $pct '' }
                        }
                    } catch {}
                }
                Start-Sleep -Milliseconds 250
            }
            $proc.WaitForExit()
            if ($CancelState -and $CancelState.Requested) {
                $result.Message = 'Extraction annulée.'
                return [PSCustomObject]$result
            }
            if ($proc.ExitCode -ne 0) { throw "UnRAR a retourné le code $($proc.ExitCode)." }
            if ($OnProgress) { & $OnProgress 100 'Finalisation...' }
        } elseif ($sevenZip) {
            $psi = New-Object System.Diagnostics.ProcessStartInfo
            $psi.FileName = $sevenZip
            $psi.Arguments = "x `"$ArchivePath`" -o`"$targetDir`" -y -bsp1"
            $psi.UseShellExecute = $false
            $psi.CreateNoWindow = $true
            $psi.RedirectStandardOutput = $true
            $psi.RedirectStandardError = $true

            $proc = [System.Diagnostics.Process]::Start($psi)
            $lastPct = -1
            while (-not $proc.HasExited) {
                if ($CancelState -and $CancelState.Requested) {
                    try { $proc.Kill() } catch {}
                    break
                }
                $line = $proc.StandardOutput.ReadLine()
                if ($null -ne $line -and $line -match '(\d{1,3})%') {
                    $pct = [math]::Min(100, [int]$Matches[1])
                    if ($pct -ne $lastPct) {
                        $lastPct = $pct
                        if ($OnProgress) { & $OnProgress $pct $line.Trim() }
                    }
                }
            }
            $proc.WaitForExit()
            if ($CancelState -and $CancelState.Requested) {
                $result.Message = 'Extraction annulée.'
                return [PSCustomObject]$result
            }
            if ($proc.ExitCode -ne 0) { throw "7-Zip a retourné le code $($proc.ExitCode)." }
            if ($OnProgress) { & $OnProgress 100 'Finalisation...' }
        } elseif ($ArchivePath -match '\.zip$') {
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            $zip = [System.IO.Compression.ZipFile]::OpenRead($ArchivePath)
            try {
                $totalEntries = [math]::Max(1, $zip.Entries.Count)
                $doneEntries = 0
                $lastPct = -1
                foreach ($entry in $zip.Entries) {
                    if ($CancelState -and $CancelState.Requested) { break }
                    $doneEntries++
                    $relPath = $entry.FullName -replace '/', '\'
                    $destEntryPath = [IO.Path]::GetFullPath((Join-Path $targetDir $relPath))
                    if (-not $destEntryPath.StartsWith([IO.Path]::GetFullPath($targetDir), [System.StringComparison]::OrdinalIgnoreCase)) { continue }
                    if ([string]::IsNullOrEmpty($entry.Name)) {
                        New-Item -ItemType Directory -Path $destEntryPath -Force | Out-Null
                    } else {
                        $parent = Split-Path -Parent $destEntryPath
                        if ($parent -and -not (Test-Path -LiteralPath $parent)) {
                            New-Item -ItemType Directory -Path $parent -Force | Out-Null
                        }
                        [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $destEntryPath, $true)
                    }
                    $pct = [int](($doneEntries * 100) / $totalEntries)
                    if ($pct -ne $lastPct) {
                        $lastPct = $pct
                        if ($OnProgress) { & $OnProgress $pct $entry.Name }
                    }
                }
            } finally {
                $zip.Dispose()
            }
        } else {
            if ($OnProgress) { & $OnProgress 15 'Extraction tar.exe...' }
            & tar.exe -xf $ArchivePath -C $targetDir 2>$null
            if ($LASTEXITCODE -ne 0) { throw "tar.exe a échoué (code $LASTEXITCODE)." }
            if ($OnProgress) { & $OnProgress 100 'Finalisation...' }
        }

        if ($CancelState -and $CancelState.Requested) {
            Remove-Item -LiteralPath $targetDir -Recurse -Force -ErrorAction SilentlyContinue
            $result.Message = 'Extraction annulée (dossier partiel nettoyé).'
            return [PSCustomObject]$result
        }

        $redistCand = Join-Path $targetDir '_CommonRedist'
        if (Test-Path -LiteralPath $redistCand -PathType Container) {
            $result.RedistDir = $redistCand
        }

        $macJunk = Join-Path $targetDir '__MACOSX'
        if (Test-Path -LiteralPath $macJunk) { Remove-Item -LiteralPath $macJunk -Recurse -Force -ErrorAction SilentlyContinue }

        $unwrapGuard = 0
        while ($unwrapGuard -lt 5) {
            $unwrapGuard++
            $children = @(Get-ChildItem -LiteralPath $targetDir -Force)
            $dirs = @($children | Where-Object { $_.PSIsContainer })
            $files = @($children | Where-Object { -not $_.PSIsContainer })

            $nonJunkFiles = @($files | Where-Object { $_.Extension -notin @('.txt', '.nfo', '.url', '.html', '.htm') })
            if ($dirs.Count -eq 1 -and $nonJunkFiles.Count -eq 0) {
                foreach ($jf in $files) { Remove-Item -LiteralPath $jf.FullName -Force -ErrorAction SilentlyContinue }
                $innerDir = $dirs[0].FullName
                foreach ($sub in @(Get-ChildItem -LiteralPath $innerDir -Force)) {
                    Move-Item -LiteralPath $sub.FullName -Destination $targetDir -Force
                }
                Remove-Item -LiteralPath $innerDir -Force -ErrorAction SilentlyContinue
                continue
            }

            $rootHasExe = @($files | Where-Object { $_.Extension -eq '.exe' }).Count -gt 0
            if (-not $rootHasExe -and $dirs.Count -gt 1) {
                $bestExe = Find-BestGameExe -GameDir $targetDir
                if ($bestExe) {
                    $gameCandidateDir = $null
                    foreach ($d in $dirs) {
                        if ($bestExe.StartsWith($d.FullName + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
                            $gameCandidateDir = $d
                            break
                        }
                    }
                    if ($gameCandidateDir) {
                        foreach ($other in $children) {
                            if ($other.FullName -ne $gameCandidateDir.FullName) {
                                Remove-Item -LiteralPath $other.FullName -Recurse -Force -ErrorAction SilentlyContinue
                            }
                        }
                        foreach ($sub in @(Get-ChildItem -LiteralPath $gameCandidateDir.FullName -Force)) {
                            Move-Item -LiteralPath $sub.FullName -Destination $targetDir -Force
                        }
                        Remove-Item -LiteralPath $gameCandidateDir.FullName -Force -ErrorAction SilentlyContinue
                        continue
                    }
                }
            }
            break
        }

        $result.FinalPath = $targetDir
        if ($CreateShortcut) {
            $exe = Find-BestGameExe -GameDir $targetDir
            if ($exe) {
                $shortcutsDir = Get-GameShortcutsDir
                New-Item -ItemType Directory -Path $shortcutsDir -Force | Out-Null
                $lnkPath = Join-Path $shortcutsDir "$baseName.lnk"
                $wsh = New-Object -ComObject WScript.Shell
                $sc = $wsh.CreateShortcut($lnkPath)
                $sc.TargetPath = $exe
                $sc.WorkingDirectory = Split-Path -Parent $exe
                $sc.Save()
                $result.ShortcutPath = $lnkPath
            }
        }

        if ($DeleteSource) {
            if ($ArchivePath -match '^(.*)\.part\d+\.rar$') {
                $prefix = $Matches[1]
                $parent = Split-Path -Parent $ArchivePath
                Get-ChildItem -LiteralPath $parent -File -ErrorAction SilentlyContinue |
                    Where-Object { $_.Name -match "^$([regex]::Escape((Split-Path -Leaf $prefix)))\.part\d+\.rar$" } |
                    Remove-Item -Force -ErrorAction SilentlyContinue
            } else {
                Remove-Item -LiteralPath $ArchivePath -Force
            }
            $result.DeletedSource = $true
        }

        $result.Success = $true
        $result.Message = "Extrait vers $targetDir"
    } catch {
        $result.Message = $_.Exception.Message
    }

    return [PSCustomObject]$result
}

if (-not ([System.Management.Automation.PSTypeName]'PresetItemVM').Type) {
    $presetRefs = @(
        [System.Windows.Media.ImageSource].Assembly.Location,
        [System.Windows.FrameworkElement].Assembly.Location,
        [System.Windows.DependencyObject].Assembly.Location,
        [System.Xaml.XamlReader].Assembly.Location
    ) | Select-Object -Unique

    $presetCs = @(
        'using System;',
        'using System.Windows;',
        'using System.Windows.Media;',
        'public class PresetItemVM {',
        '    public string Id { get; set; }',
        '    public string Name { get; set; }',
        '    public string HeroPath { get; set; }',
        '    public string CardPath { get; set; }',
        '    public string LogoPath { get; set; }',
        '    public double HeroOffsetX { get; set; }',
        '    public double HeroOffsetY { get; set; }',
        '    public bool IsBuiltIn { get; set; }',
        '    public string BuiltInMode { get; set; }',
        '    public ImageSource HeroThumb { get; set; }',
        '    public ImageSource CardThumb { get; set; }',
        '    public Visibility DeleteVisibility { get; set; }',
        '}'
    ) -join "`r`n"

    Add-Type -TypeDefinition $presetCs -ReferencedAssemblies $presetRefs
}

function Get-GamePresetsMap {
    $path = Join-Path $script:DataDir 'presets.json'
    $map = @{}
    if (-not (Test-Path -LiteralPath $path)) { return $map }
    try {
        $obj = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($null -eq $obj) { return $map }
        foreach ($p in $obj.PSObject.Properties) {
            $arr = @($p.Value)
            foreach ($item in $arr) {
                if ($null -eq $item) { continue }
                foreach ($prop in @('HeroPath', 'CardPath', 'LogoPath')) {
                    if ($item.PSObject.Properties[$prop] -and -not [string]::IsNullOrWhiteSpace([string]$item.$prop)) {
                        $res = Resolve-PortableAssetPath -Path ([string]$item.$prop)
                        if ($res) { $item.$prop = $res }
                    }
                }
            }
            $map[$p.Name] = $arr
        }
    } catch {}
    return $map
}

function Save-GamePresetsMap {
    param($Map)
    $path = Join-Path $script:DataDir 'presets.json'
    if ($null -ne $Map) {
        foreach ($k in @($Map.Keys)) {
            foreach ($item in @($Map[$k])) {
                if ($null -eq $item) { continue }
                foreach ($prop in @('HeroPath', 'CardPath', 'LogoPath')) {
                    if ($item.PSObject.Properties[$prop] -and -not [string]::IsNullOrWhiteSpace([string]$item.$prop)) {
                        $item.$prop = ConvertTo-PortableAssetPath -Path ([string]$item.$prop)
                    }
                }
            }
        }
    }
    $json = ConvertTo-Json -InputObject $Map -Depth 6
    if ([string]::IsNullOrWhiteSpace($json)) { $json = '{}' }
    [IO.File]::WriteAllText($path, $json, [Text.UTF8Encoding]::new($false))
}

function Get-GamePresets {
    param($GameItem)
    $list = New-Object 'System.Collections.Generic.List[PresetItemVM]'
    if ($null -eq $GameItem) { return $list.ToArray() }

    $gameName = [string]$GameItem.Name
    $key = Get-SafeAssetKey -Name $gameName
    $customDirs = @($script:CustomDir, (Join-Path $script:EngineBaseDir 'assets\custom'))
    $metaMap = Get-MetadataMap
    $meta = if ($metaMap.ContainsKey($gameName)) { $metaMap[$gameName] } else { $null }

    $map = Get-GamePresetsMap
    if ($map.ContainsKey($gameName)) {
        foreach ($raw in @($map[$gameName])) {
            $hPath = Resolve-ExistingAssetPath -Path ([string](Get-SafeProp $raw 'HeroPath')) -FallbackDirs $customDirs -SubDir 'hero'
            $cPath = Resolve-ExistingAssetPath -Path ([string](Get-SafeProp $raw 'CardPath')) -FallbackDirs $customDirs -SubDir 'card'
            $lPath = Resolve-ExistingAssetPath -Path ([string](Get-SafeProp $raw 'LogoPath')) -FallbackDirs $customDirs -SubDir 'logo'
            $ox = Get-SafeProp $raw 'HeroOffsetX'
            $oy = Get-SafeProp $raw 'HeroOffsetY'

            $vm = New-Object PresetItemVM
            $vm.Id = [string](Get-SafeProp $raw 'Id')
            $vm.Name = [string](Get-SafeProp $raw 'Name')
            $vm.HeroPath = $hPath
            $vm.CardPath = $cPath
            $vm.LogoPath = $lPath
            $vm.HeroOffsetX = if ($null -ne $ox) { [double]$ox } else { 0.5 }
            $vm.HeroOffsetY = if ($null -ne $oy) { [double]$oy } else { 0.5 }
            $vm.IsBuiltIn = $false
            $vm.BuiltInMode = ''
            $vm.HeroThumb = if ($hPath) { New-FrozenBitmapImage -Path $hPath -DecodePixelWidth 320 } else { $GameItem.HeroImage }
            $vm.CardThumb = if ($cPath) { New-FrozenBitmapImage -Path $cPath -DecodePixelWidth 160 } else { $GameItem.CardImage }
            $vm.DeleteVisibility = [System.Windows.Visibility]::Visible
            $list.Add($vm)
        }
    }

    $defHero = [string](Get-SafeProp $meta 'HeroPath')
    if (-not $defHero -or -not (Test-Path -LiteralPath $defHero)) {
        foreach ($ext in @('.jpg', '.png')) {
            $cand = Join-Path (Join-Path $script:EngineBaseDir 'assets\hero') "$key$ext"
            if (Test-Path -LiteralPath $cand) { $defHero = $cand; break }
        }
    }
    $defCard = [string](Get-SafeProp $meta 'CardPath')
    if (-not $defCard -or -not (Test-Path -LiteralPath $defCard)) {
        foreach ($ext in @('.jpg', '.png')) {
            $cand = Join-Path (Join-Path $script:EngineBaseDir 'assets\card') "$key$ext"
            if (Test-Path -LiteralPath $cand) { $defCard = $cand; break }
        }
    }
    $defLogo = [string](Get-SafeProp $meta 'LogoPath')

    $vmDef = New-Object PresetItemVM
    $vmDef.Id = 'builtin_default'
    $vmDef.Name = 'Officiel / Défaut'
    $vmDef.HeroPath = $defHero
    $vmDef.CardPath = $defCard
    $vmDef.LogoPath = $defLogo
    $vmDef.HeroOffsetX = 0.5
    $vmDef.HeroOffsetY = 0.5
    $vmDef.IsBuiltIn = $true
    $vmDef.BuiltInMode = 'default'
    $vmDef.HeroThumb = if ($defHero) { New-FrozenBitmapImage -Path $defHero -DecodePixelWidth 320 } else { $GameItem.HeroImage }
    $vmDef.CardThumb = if ($defCard) { New-FrozenBitmapImage -Path $defCard -DecodePixelWidth 160 } else { $GameItem.CardImage }
    $vmDef.DeleteVisibility = [System.Windows.Visibility]::Collapsed
    $list.Add($vmDef)

    $exeCard = Join-Path $script:CustomDir "${key}_preset_exe.png"
    $vmExe = New-Object PresetItemVM
    $vmExe.Id = 'builtin_exe'
    $vmExe.Name = 'Fond + Icône .exe'
    $vmExe.HeroPath = if ($GameItem.HeroPath) { $GameItem.HeroPath } else { $defHero }
    $vmExe.CardPath = if (Test-Path -LiteralPath $exeCard) { $exeCard } else { $GameItem.IconPath }
    $vmExe.LogoPath = $defLogo
    $vmExe.HeroOffsetX = 0.5
    $vmExe.HeroOffsetY = 0.5
    $vmExe.IsBuiltIn = $true
    $vmExe.BuiltInMode = 'exe_icon'
    $vmExe.HeroThumb = if ($vmExe.HeroPath) { New-FrozenBitmapImage -Path $vmExe.HeroPath -DecodePixelWidth 320 } else { $GameItem.HeroImage }
    $vmExe.CardThumb = if ($vmExe.CardPath -and (Test-Path -LiteralPath $vmExe.CardPath)) { New-FrozenBitmapImage -Path $vmExe.CardPath -DecodePixelWidth 160 } else { $GameItem.IconImage }
    $vmExe.DeleteVisibility = [System.Windows.Visibility]::Collapsed
    $list.Add($vmExe)

    return $list.ToArray()
}

function Save-GamePreset {
    param(
        [string]$GameName,
        [string]$PresetName,
        [string]$HeroPath,
        [string]$CardPath,
        [string]$LogoPath = '',
        [double]$HeroOffsetX = 0.5,
        [double]$HeroOffsetY = 0.5
    )
    if ([string]::IsNullOrWhiteSpace($GameName) -or [string]::IsNullOrWhiteSpace($PresetName)) { return }
    $map = Get-GamePresetsMap
    $existing = if ($map.ContainsKey($GameName)) { @($map[$GameName]) } else { @() }
    $cleanName = $PresetName.Trim()
    $kept = @($existing | Where-Object { ([string](Get-SafeProp $_ 'Name')) -ne $cleanName })
    $newEntry = [PSCustomObject]@{
        Id          = [guid]::NewGuid().ToString('N').Substring(0, 8)
        Name        = $cleanName
        HeroPath    = $HeroPath
        CardPath    = $CardPath
        LogoPath    = $LogoPath
        HeroOffsetX = $HeroOffsetX
        HeroOffsetY = $HeroOffsetY
    }
    $map[$GameName] = @($newEntry) + $kept
    Save-GamePresetsMap -Map $map
}

function Remove-GamePreset {
    param(
        [string]$GameName,
        [string]$PresetId
    )
    if ([string]::IsNullOrWhiteSpace($GameName) -or [string]::IsNullOrWhiteSpace($PresetId)) { return }
    $map = Get-GamePresetsMap
    if (-not $map.ContainsKey($GameName)) { return }
    $kept = @($map[$GameName] | Where-Object { ([string](Get-SafeProp $_ 'Id')) -ne $PresetId })
    if ($kept.Count -gt 0) { $map[$GameName] = $kept } else { $map.Remove($GameName) }
    Save-GamePresetsMap -Map $map
}

function Apply-GamePreset {
    param(
        $GameItem,
        $Preset
    )
    if ($null -eq $GameItem -or $null -eq $Preset) { return }
    $name = [string]$GameItem.Name

    if ($Preset.BuiltInMode -eq 'default') {
        Save-CustomGameOverride -GameName $name -Clear
        return
    }

    if ($Preset.BuiltInMode -eq 'exe_icon') {
        New-Item -ItemType Directory -Path $script:CustomDir -Force | Out-Null
        $key = Get-SafeAssetKey -Name $name
        $exeCard = Join-Path $script:CustomDir "${key}_preset_exe.png"
        if (-not (Test-Path -LiteralPath $exeCard)) {
            $icoPath = if ($GameItem.IconPath -and (Test-Path -LiteralPath $GameItem.IconPath)) { $GameItem.IconPath } else { '' }
            if (-not $icoPath -and $GameItem.ShortcutPath -and (Test-Path -LiteralPath $GameItem.ShortcutPath)) {
                $icoPath = Save-GameIcon -Name $name -SourcePath $GameItem.ShortcutPath
            }
            [CardEmblemGeneratorV2]::GenerateDistinctCard($exeCard, $name, $GameItem.AccentColor, $icoPath, [math]::Abs($name.GetHashCode()))
        }
        Save-CustomGameOverride -GameName $name -HeroPath $Preset.HeroPath -CardPath $exeCard -HeroOffsetX 0.5 -HeroOffsetY 0.5
        return
    }

    Save-CustomGameOverride `
        -GameName $name `
        -HeroPath $Preset.HeroPath `
        -CardPath $Preset.CardPath `
        -LogoPath $Preset.LogoPath `
        -HeroOffsetX $Preset.HeroOffsetX `
        -HeroOffsetY $Preset.HeroOffsetY
}

if (-not ([System.Management.Automation.PSTypeName]'SgdbAssetVM').Type) {
    $sgdbRefs = @(
        [System.Windows.Media.ImageSource].Assembly.Location,
        [System.Windows.FrameworkElement].Assembly.Location,
        [System.Windows.DependencyObject].Assembly.Location,
        [System.Xaml.XamlReader].Assembly.Location
    ) | Select-Object -Unique

    $sgdbCs = @(
        'using System;',
        'public class SgdbGameVM {',
        '    public int Id { get; set; }',
        '    public string Name { get; set; }',
        '}',
        'public class SgdbAssetVM {',
        '    public int Id { get; set; }',
        '    public string Kind { get; set; }',
        '    public string Url { get; set; }',
        '    public Uri ThumbUri { get; set; }',
        '    public string Resolution { get; set; }',
        '    public string Style { get; set; }',
        '}'
    ) -join "`r`n"

    Add-Type -TypeDefinition $sgdbCs -ReferencedAssemblies $sgdbRefs
}

function Get-SgdbApiKey {
    $path = Join-Path $script:DataDir 'sgdb_key.txt'
    if (-not (Test-Path -LiteralPath $path)) { return '' }
    try { return (Get-Content -LiteralPath $path -Raw -Encoding UTF8).Trim() } catch { return '' }
}

function Save-SgdbApiKey {
    param([string]$ApiKey)
    $path = Join-Path $script:DataDir 'sgdb_key.txt'
    New-Item -ItemType Directory -Path $script:DataDir -Force | Out-Null
    [IO.File]::WriteAllText($path, ($ApiKey.Trim()), [Text.UTF8Encoding]::new($false))
}

function Invoke-SgdbApi {
    param([string]$Endpoint, [string]$ApiKey)
    if ([string]::IsNullOrWhiteSpace($ApiKey)) { return $null }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $headers = @{
            'Authorization' = "Bearer $($ApiKey.Trim())"
            'User-Agent'    = 'GameHub/1.0'
        }
        return Invoke-RestMethod -Uri "https://www.steamgriddb.com/api/v2/$Endpoint" -Headers $headers -TimeoutSec 10
    } catch {
        return $null
    }
}

function Search-SgdbGames {
    param([string]$Query, [string]$ApiKey)
    $list = New-Object 'System.Collections.Generic.List[SgdbGameVM]'
    if ([string]::IsNullOrWhiteSpace($Query) -or [string]::IsNullOrWhiteSpace($ApiKey)) { return $list.ToArray() }
    $encoded = [Uri]::EscapeDataString($Query.Trim())
    $resp = Invoke-SgdbApi -Endpoint "search/autocomplete/$encoded" -ApiKey $ApiKey
    $data = Get-SafeProp $resp 'data'
    if (-not $data) { return $list.ToArray() }
    foreach ($it in @($data | Select-Object -First 6)) {
        $vm = New-Object SgdbGameVM
        $vm.Id = [int](Get-SafeProp $it 'id')
        $vm.Name = [string](Get-SafeProp $it 'name')
        $list.Add($vm)
    }
    return $list.ToArray()
}

function Get-SgdbAssetsForGame {
    param(
        [int]$GameId,
        [string]$Kind,
        [string]$ApiKey
    )
    $list = New-Object 'System.Collections.Generic.List[SgdbAssetVM]'
    if ($GameId -le 0 -or [string]::IsNullOrWhiteSpace($ApiKey)) { return $list.ToArray() }

    $endpoints = if ($Kind -eq 'hero') {
        @("heroes/game/$($GameId)?mimes=image/png,image/jpeg&types=static&limit=12")
    } else {
        @(
            "grids/game/$($GameId)?dimensions=512x512,1024x1024&mimes=image/png,image/jpeg&types=static&limit=12",
            "icons/game/$($GameId)?mimes=image/png&types=static&limit=12",
            "grids/game/$($GameId)?mimes=image/png,image/jpeg&types=static&limit=12"
        )
    }

    $seen = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($ep in $endpoints) {
        $resp = Invoke-SgdbApi -Endpoint $ep -ApiKey $ApiKey
        $data = Get-SafeProp $resp 'data'
        if (-not $data) { continue }
        foreach ($it in @($data)) {
            $url = [string](Get-SafeProp $it 'url')
            $thumb = [string](Get-SafeProp $it 'thumb')
            if ([string]::IsNullOrWhiteSpace($url) -or $url -notmatch '\.(png|jpe?g)(\?|$)') { continue }
            if (-not $seen.Add($url)) { continue }
            $w = [int](Get-SafeProp $it 'width')
            $h = [int](Get-SafeProp $it 'height')
            if ($Kind -eq 'hero' -and $w -gt 0 -and $w -lt 1280) { continue }

            $vm = New-Object SgdbAssetVM
            $vm.Id = [int](Get-SafeProp $it 'id')
            $vm.Kind = $Kind
            $vm.Url = $url
            $thumbTarget = if ($thumb -and $thumb -match '\.(png|jpe?g)(\?|$)') { $thumb } else { $url }
            try { $vm.ThumbUri = [System.Uri]::new($thumbTarget) } catch { $vm.ThumbUri = $null }
            $vm.Resolution = if ($w -gt 0 -and $h -gt 0) { "${w}×${h}" } else { 'HD' }
            $vm.Style = [string](Get-SafeProp $it 'style')
            $list.Add($vm)
            if ($list.Count -ge 12) { break }
        }
        if ($list.Count -ge 6) { break }
    }
    return $list.ToArray()
}

if (-not ([System.Management.Automation.PSTypeName]'HeroPoolItemVM').Type) {
    $poolRefs = @(
        [System.Windows.Media.ImageSource].Assembly.Location,
        [System.Windows.FrameworkElement].Assembly.Location,
        [System.Windows.DependencyObject].Assembly.Location,
        [System.Xaml.XamlReader].Assembly.Location
    ) | Select-Object -Unique

    $poolCs = @(
        'using System;',
        'using System.Windows;',
        'using System.Windows.Media;',
        'public class HeroPoolItemVM {',
        '    public string Id { get; set; }',
        '    public string Path { get; set; }',
        '    public double OffsetX { get; set; }',
        '    public double OffsetY { get; set; }',
        '    public ImageSource Thumb { get; set; }',
        '    public string Label { get; set; }',
        '}',
        'public class MusicPoolItemVM {',
        '    public string Path { get; set; }',
        '    public string Title { get; set; }',
        '    public bool CanRemove { get; set; }',
        '    public Visibility RemoveVisibility { get; set; }',
        '}'
    ) -join "`r`n"

    Add-Type -TypeDefinition $poolCs -ReferencedAssemblies $poolRefs
}

function Get-GamePoolsMap {
    $path = Join-Path $script:DataDir 'pools.json'
    $map = @{}
    if (-not (Test-Path -LiteralPath $path)) { return $map }
    try {
        $obj = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($null -eq $obj) { return $map }
        foreach ($p in $obj.PSObject.Properties) {
            $map[$p.Name] = $p.Value
        }
    } catch {}
    return $map
}

function Save-GamePoolsMap {
    param($Map)
    $path = Join-Path $script:DataDir 'pools.json'
    New-Item -ItemType Directory -Path $script:DataDir -Force | Out-Null
    $json = ConvertTo-Json -InputObject $Map -Depth 6
    if ([string]::IsNullOrWhiteSpace($json)) { $json = '{}' }
    [IO.File]::WriteAllText($path, $json, [Text.UTF8Encoding]::new($false))
}

function Get-GameHeroPool {
    param($GameItem)
    $list = New-Object 'System.Collections.Generic.List[HeroPoolItemVM]'
    if ($null -eq $GameItem) { return $list.ToArray() }

    $gameName = [string]$GameItem.Name
    $map = Get-GamePoolsMap
    if (-not $map.ContainsKey($gameName)) { return $list.ToArray() }

    $customDirs = @($script:CustomDir, (Join-Path $script:EngineBaseDir 'assets\custom'))
    $rawList = @(Get-SafeProp $map[$gameName] 'HeroPaths')
    foreach ($raw in $rawList) {
        if ($null -eq $raw) { continue }
        $rawPath = if ($raw -is [string]) { $raw } else { [string](Get-SafeProp $raw 'Path') }
        $resolved = Resolve-ExistingAssetPath -Path $rawPath -FallbackDirs $customDirs -SubDir 'hero'
        if ([string]::IsNullOrWhiteSpace($resolved) -or -not (Test-Path -LiteralPath $resolved)) { continue }

        $id = if ($raw -is [string]) { [math]::Abs($resolved.GetHashCode()).ToString() } else { [string](Get-SafeProp $raw 'Id') }
        if ([string]::IsNullOrWhiteSpace($id)) { $id = [guid]::NewGuid().ToString('N').Substring(0, 8) }
        $ox = if ($raw -is [string]) { 0.5 } else { $v = Get-SafeProp $raw 'OffsetX'; if ($null -ne $v) { [double]$v } else { 0.5 } }
        $oy = if ($raw -is [string]) { 0.5 } else { $v = Get-SafeProp $raw 'OffsetY'; if ($null -ne $v) { [double]$v } else { 0.5 } }

        $vm = New-Object HeroPoolItemVM
        $vm.Id = $id
        $vm.Path = $resolved
        $vm.OffsetX = $ox
        $vm.OffsetY = $oy
        $vm.Thumb = New-FrozenBitmapImage -Path $resolved -DecodePixelWidth 260
        $vm.Label = [IO.Path]::GetFileNameWithoutExtension($resolved)
        $list.Add($vm)
    }
    return $list.ToArray()
}

function Add-GameHeroToPool {
    param(
        [string]$GameName,
        [string]$SourcePath,
        [double]$OffsetX = 0.5,
        [double]$OffsetY = 0.5,
        [switch]$CopyToCustom
    )
    if ([string]::IsNullOrWhiteSpace($GameName) -or [string]::IsNullOrWhiteSpace($SourcePath)) { return '' }
    if (-not (Test-Path -LiteralPath $SourcePath)) { return '' }

    $finalPath = $SourcePath
    if ($CopyToCustom) {
        New-Item -ItemType Directory -Path $script:CustomDir -Force | Out-Null
        $key = Get-SafeAssetKey -Name $GameName
        $ext = [IO.Path]::GetExtension($SourcePath)
        if ([string]::IsNullOrWhiteSpace($ext)) { $ext = '.jpg' }
        $finalPath = Join-Path $script:CustomDir "${key}_pool_${([DateTime]::UtcNow.Ticks)}$ext"
        Copy-Item -LiteralPath $SourcePath -Destination $finalPath -Force
    }

    $map = Get-GamePoolsMap
    $entry = if ($map.ContainsKey($GameName)) { $map[$GameName] } else { [PSCustomObject]@{ HeroPaths = @(); MusicPaths = @() } }
    $existing = @(Get-SafeProp $entry 'HeroPaths')
    $already = $existing | Where-Object {
        $p = if ($_ -is [string]) { $_ } else { [string](Get-SafeProp $_ 'Path') }
        $p -ieq $finalPath
    } | Select-Object -First 1

    if (-not $already) {
        $newObj = [PSCustomObject]@{
            Id      = [guid]::NewGuid().ToString('N').Substring(0, 8)
            Path    = $finalPath
            OffsetX = $OffsetX
            OffsetY = $OffsetY
        }
        $updated = @($existing) + @($newObj)
        $entry | Add-Member -NotePropertyName HeroPaths -NotePropertyValue $updated -Force
        if (-not $entry.PSObject.Properties['MusicPaths']) {
            $entry | Add-Member -NotePropertyName MusicPaths -NotePropertyValue @() -Force
        }
        $map[$GameName] = $entry
        Save-GamePoolsMap -Map $map
    }
    return $finalPath
}

function Remove-GameHeroFromPool {
    param([string]$GameName, [string]$HeroId)
    if ([string]::IsNullOrWhiteSpace($GameName) -or [string]::IsNullOrWhiteSpace($HeroId)) { return }
    $map = Get-GamePoolsMap
    if (-not $map.ContainsKey($GameName)) { return }
    $entry = $map[$GameName]
    $existing = @(Get-SafeProp $entry 'HeroPaths')
    $kept = @($existing | Where-Object { ([string](Get-SafeProp $_ 'Id')) -ne $HeroId })
    $entry | Add-Member -NotePropertyName HeroPaths -NotePropertyValue $kept -Force
    $map[$GameName] = $entry
    Save-GamePoolsMap -Map $map
}

function Get-GameMusicPool {
    param($GameItem)
    $list = New-Object 'System.Collections.Generic.List[MusicPoolItemVM]'
    if ($null -eq $GameItem) { return $list.ToArray() }

    $gameName = [string]$GameItem.Name
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $map = Get-GamePoolsMap

    if ($map.ContainsKey($gameName)) {
        foreach ($rawPath in @(Get-SafeProp $map[$gameName] 'MusicPaths')) {
            $p = [string]$rawPath
            if ([string]::IsNullOrWhiteSpace($p) -or -not (Test-Path -LiteralPath $p)) { continue }
            if (-not $seen.Add($p)) { continue }
            $vm = New-Object MusicPoolItemVM
            $vm.Path = $p
            $vm.Title = [IO.Path]::GetFileNameWithoutExtension($p)
            $vm.CanRemove = $true
            $vm.RemoveVisibility = [System.Windows.Visibility]::Visible
            $list.Add($vm)
        }
    }

    foreach ($autoPath in @($GameItem.MusicPaths)) {
        $p = [string]$autoPath
        if ([string]::IsNullOrWhiteSpace($p) -or -not (Test-Path -LiteralPath $p)) { continue }
        if (-not $seen.Add($p)) { continue }
        $vm = New-Object MusicPoolItemVM
        $vm.Path = $p
        $vm.Title = [IO.Path]::GetFileNameWithoutExtension($p)
        $vm.CanRemove = $false
        $vm.RemoveVisibility = [System.Windows.Visibility]::Collapsed
        $list.Add($vm)
    }

    return $list.ToArray()
}

function Add-GameMusicToPool {
    param([string]$GameName, [string[]]$Paths)
    if ([string]::IsNullOrWhiteSpace($GameName) -or -not $Paths -or $Paths.Count -eq 0) { return 0 }

    $map = Get-GamePoolsMap
    $entry = if ($map.ContainsKey($GameName)) { $map[$GameName] } else { [PSCustomObject]@{ HeroPaths = @(); MusicPaths = @() } }
    $existing = @(Get-SafeProp $entry 'MusicPaths' | ForEach-Object { [string]$_ } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($e in $existing) { [void]$seen.Add($e) }

    $addedCount = 0
    $list = New-Object 'System.Collections.Generic.List[string]'
    foreach ($e in $existing) { $list.Add($e) }
    foreach ($p in $Paths) {
        if ([string]::IsNullOrWhiteSpace($p) -or -not (Test-Path -LiteralPath $p)) { continue }
        if ($seen.Add($p)) {
            $list.Add($p)
            $addedCount++
        }
    }

    $entry | Add-Member -NotePropertyName MusicPaths -NotePropertyValue $list.ToArray() -Force
    if (-not $entry.PSObject.Properties['HeroPaths']) {
        $entry | Add-Member -NotePropertyName HeroPaths -NotePropertyValue @() -Force
    }
    $map[$GameName] = $entry
    Save-GamePoolsMap -Map $map
    return $addedCount
}

function Remove-GameMusicFromPool {
    param([string]$GameName, [string]$TrackPath)
    if ([string]::IsNullOrWhiteSpace($GameName) -or [string]::IsNullOrWhiteSpace($TrackPath)) { return }
    $map = Get-GamePoolsMap
    if (-not $map.ContainsKey($GameName)) { return }
    $entry = $map[$GameName]
    $existing = @(Get-SafeProp $entry 'MusicPaths')
    $kept = @($existing | Where-Object { ([string]$_) -ine $TrackPath })
    $entry | Add-Member -NotePropertyName MusicPaths -NotePropertyValue $kept -Force
    $map[$GameName] = $entry
    Save-GamePoolsMap -Map $map
}

if (-not ([System.Management.Automation.PSTypeName]'GamepadXInput').Type) {
    $proCs = @(
        'using System;',
        'using System.Collections.Generic;',
        'using System.IO;',
        'using System.Media;',
        'using System.Runtime.InteropServices;',
        '',
        'public static class GamepadXInput {',
        '    [StructLayout(LayoutKind.Sequential)]',
        '    public struct XINPUT_GAMEPAD {',
        '        public ushort wButtons;',
        '        public byte bLeftTrigger;',
        '        public byte bRightTrigger;',
        '        public short sThumbLX;',
        '        public short sThumbLY;',
        '        public short sThumbRX;',
        '        public short sThumbRY;',
        '    }',
        '    [StructLayout(LayoutKind.Sequential)]',
        '    public struct XINPUT_STATE {',
        '        public uint dwPacketNumber;',
        '        public XINPUT_GAMEPAD Gamepad;',
        '    }',
        '    [DllImport("xinput1_4.dll", EntryPoint = "XInputGetState")]',
        '    private static extern uint XInputGetState14(uint dwUserIndex, ref XINPUT_STATE pState);',
        '    [DllImport("xinput9_1_0.dll", EntryPoint = "XInputGetState")]',
        '    private static extern uint XInputGetState91(uint dwUserIndex, ref XINPUT_STATE pState);',
        '    private static bool _use91 = false;',
        '    public static bool TryGetState(out XINPUT_STATE state) {',
        '        state = new XINPUT_STATE();',
        '        for (uint i = 0; i < 4; i++) {',
        '            uint res = 1;',
        '            try {',
        '                res = _use91 ? XInputGetState91(i, ref state) : XInputGetState14(i, ref state);',
        '            } catch (DllNotFoundException) {',
        '                if (!_use91) {',
        '                    _use91 = true;',
        '                    try { res = XInputGetState91(i, ref state); } catch { return false; }',
        '                } else { return false; }',
        '            } catch { return false; }',
        '            if (res == 0) return true;',
        '        }',
        '        return false;',
        '    }',
        '}',
        '',
        'public static class UiSfxEngine {',
        '    private static readonly Dictionary<string, SoundPlayer> _cache = new Dictionary<string, SoundPlayer>(StringComparer.OrdinalIgnoreCase);',
        '    public static void EnsureSfxFiles(string dir) {',
        '        if (string.IsNullOrWhiteSpace(dir)) return;',
        '        Directory.CreateDirectory(dir);',
        '        WriteTone(Path.Combine(dir, "nav.wav"), 520.0, 640.0, 0.048, 0.10, false);',
        '        WriteTone(Path.Combine(dir, "select.wav"), 587.3, 880.0, 0.085, 0.13, false);',
        '        WriteTone(Path.Combine(dir, "back.wav"), 420.0, 290.0, 0.065, 0.10, false);',
        '        WriteTone(Path.Combine(dir, "launch.wav"), 523.25, 783.99, 0.240, 0.15, true);',
        '    }',
        '    private static void WriteTone(string path, double fStart, double fEnd, double sec, double gain, bool chord) {',
        '        if (File.Exists(path)) return;',
        '        int sr = 44100;',
        '        int count = (int)(sr * sec);',
        '        using (var fs = new FileStream(path, FileMode.Create, FileAccess.Write))',
        '        using (var bw = new BinaryWriter(fs)) {',
        '            int dataSize = count * 2;',
        '            bw.Write(System.Text.Encoding.ASCII.GetBytes("RIFF"));',
        '            bw.Write(36 + dataSize);',
        '            bw.Write(System.Text.Encoding.ASCII.GetBytes("WAVEfmt "));',
        '            bw.Write(16);',
        '            bw.Write((short)1);',
        '            bw.Write((short)1);',
        '            bw.Write(sr);',
        '            bw.Write(sr * 2);',
        '            bw.Write((short)2);',
        '            bw.Write((short)16);',
        '            bw.Write(System.Text.Encoding.ASCII.GetBytes("data"));',
        '            bw.Write(dataSize);',
        '            double p1 = 0.0, p2 = 0.0, p3 = 0.0;',
        '            for (int i = 0; i < count; i++) {',
        '                double u = i / (double)count;',
        '                double env = (u < 0.08 ? u / 0.08 : 1.0) * Math.Pow(1.0 - u, 2.1);',
        '                double freq = fStart + (fEnd - fStart) * u;',
        '                p1 += 2.0 * Math.PI * freq / sr;',
        '                double s = Math.Sin(p1);',
        '                if (chord) {',
        '                    p2 += 2.0 * Math.PI * (freq * 1.25) / sr;',
        '                    p3 += 2.0 * Math.PI * (freq * 1.5) / sr;',
        '                    s = (s * 0.50) + (Math.Sin(p2) * 0.30) + (Math.Sin(p3) * 0.20);',
        '                }',
        '                short sample = (short)Math.Max(-30000, Math.Min(30000, s * env * gain * 32767.0));',
        '                bw.Write(sample);',
        '            }',
        '        }',
        '    }',
        '    public static void Play(string wavPath) {',
        '        if (string.IsNullOrWhiteSpace(wavPath) || !File.Exists(wavPath)) return;',
        '        try {',
        '            SoundPlayer sp;',
        '            if (!_cache.TryGetValue(wavPath, out sp)) {',
        '                sp = new SoundPlayer(wavPath);',
        '                sp.Load();',
        '                _cache[wavPath] = sp;',
        '            }',
        '            sp.Play();',
        '        } catch {}',
        '    }',
        '}'
    ) -join "`r`n"

    Add-Type -TypeDefinition $proCs
}

function Get-HiddenGames {
    $path = Join-Path $script:DataDir 'hidden.json'
    $set = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($item in @(Get-JsonArrayFile -Path $path)) { [void]$set.Add($item) }
    return ,$set
}

function Save-HiddenGames {
    param($HiddenSet)
    $path = Join-Path $script:DataDir 'hidden.json'
    $arr = if ($null -ne $HiddenSet) { @($HiddenSet | Sort-Object) } else { @() }
    $json = ConvertTo-Json -InputObject $arr -Depth 2
    if ($arr.Count -eq 1 -and $json -notmatch '^\s*\[') { $json = "[`r`n    $json`r`n]" }
    [IO.File]::WriteAllText($path, $json, [Text.UTF8Encoding]::new($false))
}

function Toggle-GameHidden {
    param([string]$GameName)
    if ([string]::IsNullOrWhiteSpace($GameName)) { return $false }
    $set = Get-HiddenGames
    $nowHidden = $false
    if ($set.Contains($GameName)) {
        [void]$set.Remove($GameName)
        $nowHidden = $false
    } else {
        [void]$set.Add($GameName)
        $nowHidden = $true
    }
    Save-HiddenGames -HiddenSet $set
    return $nowHidden
}

function Get-PlaytimeMap {
    $path = Join-Path $script:DataDir 'playtime.json'
    $map = @{}
    if (-not (Test-Path -LiteralPath $path)) { return $map }
    try {
        $obj = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($null -eq $obj) { return $map }
        foreach ($p in $obj.PSObject.Properties) { $map[$p.Name] = $p.Value }
    } catch {}
    return $map
}

function Save-PlaytimeMap {
    param($Map)
    $path = Join-Path $script:DataDir 'playtime.json'
    New-Item -ItemType Directory -Path $script:DataDir -Force | Out-Null
    $json = ConvertTo-Json -InputObject $Map -Depth 4
    if ([string]::IsNullOrWhiteSpace($json)) { $json = '{}' }
    [IO.File]::WriteAllText($path, $json, [Text.UTF8Encoding]::new($false))
}

function Add-GamePlaytime {
    param(
        [string]$GameName,
        [double]$Seconds = 0
    )
    if ([string]::IsNullOrWhiteSpace($GameName)) { return }
    $map = Get-PlaytimeMap
    $prevSec = 0.0
    if ($map.ContainsKey($GameName)) {
        $v = Get-SafeProp $map[$GameName] 'TotalSeconds'
        if ($null -ne $v) { $prevSec = [double]$v }
    }
    $add = [math]::Max(0.0, $Seconds)
    $map[$GameName] = [PSCustomObject]@{
        TotalSeconds = [math]::Round($prevSec + $add, 1)
        LastPlayed   = (Get-Date).ToString('o')
    }
    Save-PlaytimeMap -Map $map
}

function Format-PlaytimeBadge {
    param($Entry)
    if ($null -eq $Entry) { return '' }
    $sec = [double](Get-SafeProp $Entry 'TotalSeconds')
    $lastRaw = [string](Get-SafeProp $Entry 'LastPlayed')

    $durStr = ''
    if ($sec -ge 3600) {
        $hours = [math]::Round($sec / 3600.0, 1)
        $durStr = ("{0:N1} h" -f $hours)
    } elseif ($sec -ge 60) {
        $mins = [math]::Round($sec / 60.0)
        $durStr = "$mins min"
    } elseif ($sec -gt 0) {
        $durStr = '< 1 min'
    }

    $lastStr = ''
    $dt = [datetime]::MinValue
    if ($lastRaw -and [datetime]::TryParse($lastRaw, [ref]$dt)) {
        $days = [int]((Get-Date).Date - $dt.Date).TotalDays
        if ($days -le 0) { $lastStr = "Aujourd'hui" }
        elseif ($days -eq 1) { $lastStr = 'Hier' }
        elseif ($days -lt 30) { $lastStr = "Il y a $days j" }
        else { $lastStr = $dt.ToString('dd/MM/yyyy') }
    }

    if ($durStr -and $lastStr) { return "⏱ $durStr • $lastStr" }
    if ($durStr) { return "⏱ $durStr" }
    if ($lastStr) { return "⏱ $lastStr" }
    return ''
}

Add-Type -AssemblyName System.IO.Compression.FileSystem

if (-not ([System.Management.Automation.PSTypeName]'VideoPoolItemVM').Type) {
    $vidCs = @(
        'using System;',
        'public class VideoPoolItemVM {',
        '    public string Path { get; set; }',
        '    public string Title { get; set; }',
        '}'
    ) -join "`r`n"
    Add-Type -TypeDefinition $vidCs
}

function Get-GameVideoPool {
    param($GameItem)
    $list = New-Object 'System.Collections.Generic.List[VideoPoolItemVM]'
    if ($null -eq $GameItem) { return $list.ToArray() }
    $gameName = [string]$GameItem.Name
    $map = Get-GamePoolsMap
    if (-not $map.ContainsKey($gameName)) { return $list.ToArray() }

    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($rawPath in @(Get-SafeProp $map[$gameName] 'VideoPaths')) {
        $p = [string]$rawPath
        if ([string]::IsNullOrWhiteSpace($p) -or -not (Test-Path -LiteralPath $p)) { continue }
        if (-not $seen.Add($p)) { continue }
        $vm = New-Object VideoPoolItemVM
        $vm.Path = $p
        $vm.Title = [IO.Path]::GetFileNameWithoutExtension($p)
        $list.Add($vm)
    }
    return $list.ToArray()
}

function Add-GameVideosToPool {
    param([string]$GameName, [string[]]$Paths)
    if ([string]::IsNullOrWhiteSpace($GameName) -or -not $Paths -or $Paths.Count -eq 0) { return 0 }

    $map = Get-GamePoolsMap
    $entry = if ($map.ContainsKey($GameName)) {
        $map[$GameName]
    } else {
        [PSCustomObject]@{ HeroPaths = @(); MusicPaths = @(); VideoPaths = @() }
    }

    $existing = @(Get-SafeProp $entry 'VideoPaths')
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $list = New-Object 'System.Collections.Generic.List[string]'
    foreach ($e in $existing) {
        $es = [string]$e
        if (-not [string]::IsNullOrWhiteSpace($es) -and $seen.Add($es)) {
            $list.Add($es)
        }
    }

    $added = 0
    foreach ($p in $Paths) {
        if ([string]::IsNullOrWhiteSpace($p) -or -not (Test-Path -LiteralPath $p)) { continue }
        if ($seen.Add($p)) {
            $list.Add($p)
            $added++
        }
    }

    $vidArr = $list.ToArray()
    Add-Member -InputObject $entry -NotePropertyName VideoPaths -NotePropertyValue $vidArr -Force
    if (-not $entry.PSObject.Properties['HeroPaths']) {
        Add-Member -InputObject $entry -NotePropertyName HeroPaths -NotePropertyValue @() -Force
    }
    if (-not $entry.PSObject.Properties['MusicPaths']) {
        Add-Member -InputObject $entry -NotePropertyName MusicPaths -NotePropertyValue @() -Force
    }
    $map[$GameName] = $entry
    Save-GamePoolsMap -Map $map
    return $added
}

function Remove-GameVideoFromPool {
    param([string]$GameName, [string]$VideoPath)
    if ([string]::IsNullOrWhiteSpace($GameName) -or [string]::IsNullOrWhiteSpace($VideoPath)) { return }
    $map = Get-GamePoolsMap
    if (-not $map.ContainsKey($GameName)) { return }
    $entry = $map[$GameName]
    $kept = New-Object 'System.Collections.Generic.List[string]'
    foreach ($item in @(Get-SafeProp $entry 'VideoPaths')) {
        $s = [string]$item
        if ($s -ine $VideoPath) { $kept.Add($s) }
    }
    Add-Member -InputObject $entry -NotePropertyName VideoPaths -NotePropertyValue $kept.ToArray() -Force
    $map[$GameName] = $entry
    Save-GamePoolsMap -Map $map
}

function Get-SaveConfigMap {
    $path = Join-Path $script:DataDir 'saves.json'
    $map = @{}
    if (-not (Test-Path -LiteralPath $path)) { return $map }
    try {
        $obj = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($null -eq $obj) { return $map }
        foreach ($p in $obj.PSObject.Properties) { $map[$p.Name] = $p.Value }
    } catch {}
    return $map
}

function Save-SaveConfigMap {
    param($Map)
    $path = Join-Path $script:DataDir 'saves.json'
    New-Item -ItemType Directory -Path $script:DataDir -Force | Out-Null
    $json = ConvertTo-Json -InputObject $Map -Depth 4
    if ([string]::IsNullOrWhiteSpace($json)) { $json = '{}' }
    [IO.File]::WriteAllText($path, $json, [Text.UTF8Encoding]::new($false))
}

function Get-GameSaveConfig {
    param([string]$GameName)
    if ([string]::IsNullOrWhiteSpace($GameName)) { return $null }
    $map = Get-SaveConfigMap
    if ($map.ContainsKey($GameName)) { return $map[$GameName] }
    return $null
}

function Set-GameSaveConfig {
    param(
        [string]$GameName,
        [string]$SaveFolder,
        [Nullable[bool]]$AutoBackup = $null
    )
    if ([string]::IsNullOrWhiteSpace($GameName)) { return }
    $map = Get-SaveConfigMap
    $existing = if ($map.ContainsKey($GameName)) { $map[$GameName] } else { $null }
    $curFolder = if (-not [string]::IsNullOrWhiteSpace($SaveFolder)) { $SaveFolder } else { [string](Get-SafeProp $existing 'SaveFolder') }
    $curAuto = if ($null -ne $AutoBackup) { [bool]$AutoBackup } elseif ($null -ne $existing -and $existing.PSObject.Properties['AutoBackup']) { [bool]$existing.AutoBackup } else { $true }
    $curLast = [string](Get-SafeProp $existing 'LastBackup')

    $map[$GameName] = [PSCustomObject]@{
        SaveFolder = $curFolder
        AutoBackup = $curAuto
        LastBackup = $curLast
    }
    Save-SaveConfigMap -Map $map
}

function Get-GameBackupDir {
    param([string]$GameName)
    $root = if (Test-Path -LiteralPath 'E:\') { 'E:\Backups\GameHub' } else { Join-Path $env:USERPROFILE 'Documents\GameHub_Backups' }
    $safe = Get-SafeAssetKey -Name $GameName
    return (Join-Path $root $safe)
}

function Invoke-GameSaveBackup {
    param([string]$GameName, [int]$MaxKeep = 10)
    $cfg = Get-GameSaveConfig -GameName $GameName
    if ($null -eq $cfg) { return [PSCustomObject]@{ Success = $false; Message = 'Aucun dossier de sauvegarde configuré.' } }
    $src = [string](Get-SafeProp $cfg 'SaveFolder')
    if ([string]::IsNullOrWhiteSpace($src) -or -not (Test-Path -LiteralPath $src)) {
        return [PSCustomObject]@{ Success = $false; Message = "Dossier de sauvegarde introuvable : $src" }
    }

    try {
        $destDir = Get-GameBackupDir -GameName $GameName
        New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        $safe = Get-SafeAssetKey -Name $GameName
        $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
        $zipPath = Join-Path $destDir "${safe}_${stamp}.zip"
        if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }
        [System.IO.Compression.ZipFile]::CreateFromDirectory($src, $zipPath, [System.IO.Compression.CompressionLevel]::Optimal, $false)

        $allZips = @(Get-ChildItem -LiteralPath $destDir -Filter '*.zip' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
        if ($allZips.Count -gt $MaxKeep) {
            foreach ($old in ($allZips | Select-Object -Skip $MaxKeep)) {
                Remove-Item -LiteralPath $old.FullName -Force -ErrorAction SilentlyContinue
            }
        }

        $map = Get-SaveConfigMap
        $map[$GameName] = [PSCustomObject]@{
            SaveFolder = $src
            AutoBackup = [bool](Get-SafeProp $cfg 'AutoBackup')
            LastBackup = (Get-Date).ToString('dd/MM/yyyy HH:mm')
        }
        Save-SaveConfigMap -Map $map
        return [PSCustomObject]@{ Success = $true; ZipPath = $zipPath; BackupDir = $destDir; Message = 'Sauvegarde archivée.' }
    } catch {
        return [PSCustomObject]@{ Success = $false; Message = $_.Exception.Message }
    }
}

if (-not ([System.Management.Automation.PSTypeName]'ConsoleChimeSfxV1').Type) {
    $chimeCs = @(
        'using System;',
        'using System.IO;',
        'using System.Media;',
        'public static class ConsoleChimeSfxV1 {',
        '    public static void EnsureStartupChime(string wavPath) {',
        '        if (string.IsNullOrWhiteSpace(wavPath) || File.Exists(wavPath)) return;',
        '        string dir = Path.GetDirectoryName(wavPath);',
        '        if (!string.IsNullOrWhiteSpace(dir)) Directory.CreateDirectory(dir);',
        '        int sr = 44100;',
        '        double sec = 1.35;',
        '        int count = (int)(sr * sec);',
        '        double[] notes = new double[] { 261.63, 329.63, 392.00, 493.88, 587.33 };',
        '        double[] offsets = new double[] { 0.00, 0.07, 0.14, 0.22, 0.30 };',
        '        double[] gains = new double[] { 0.24, 0.21, 0.20, 0.17, 0.14 };',
        '        using (var fs = new FileStream(wavPath, FileMode.Create, FileAccess.Write))',
        '        using (var bw = new BinaryWriter(fs)) {',
        '            int dataSize = count * 2;',
        '            bw.Write(System.Text.Encoding.ASCII.GetBytes("RIFF"));',
        '            bw.Write(36 + dataSize);',
        '            bw.Write(System.Text.Encoding.ASCII.GetBytes("WAVEfmt "));',
        '            bw.Write(16);',
        '            bw.Write((short)1);',
        '            bw.Write((short)1);',
        '            bw.Write(sr);',
        '            bw.Write(sr * 2);',
        '            bw.Write((short)2);',
        '            bw.Write((short)16);',
        '            bw.Write(System.Text.Encoding.ASCII.GetBytes("data"));',
        '            bw.Write(dataSize);',
        '            for (int i = 0; i < count; i++) {',
        '                double t = i / (double)sr;',
        '                double mix = 0.0;',
        '                for (int n = 0; n < notes.Length; n++) {',
        '                    double lt = t - offsets[n];',
        '                    if (lt <= 0.0) continue;',
        '                    double attack = lt < 0.045 ? (lt / 0.045) : 1.0;',
        '                    double decay = Math.Exp(-lt * 2.55);',
        '                    double body = Math.Sin(2.0 * Math.PI * notes[n] * lt) * 0.78',
        '                                + Math.Sin(2.0 * Math.PI * (notes[n] * 2.0) * lt) * 0.16',
        '                                + Math.Sin(2.0 * Math.PI * (notes[n] * 0.5) * lt) * 0.06;',
        '                    mix += body * attack * decay * gains[n];',
        '                }',
        '                double masterTail = t > 1.15 ? Math.Max(0.0, (sec - t) / 0.20) : 1.0;',
        '                short sample = (short)Math.Max(-30000, Math.Min(30000, mix * masterTail * 0.72 * 32767.0));',
        '                bw.Write(sample);',
        '            }',
        '        }',
        '    }',
        '    public static void Play(string wavPath) {',
        '        if (string.IsNullOrWhiteSpace(wavPath) || !File.Exists(wavPath)) return;',
        '        try {',
        '            var sp = new SoundPlayer(wavPath);',
        '            sp.Play();',
        '        } catch {}',
        '    }',
        '}'
    ) -join "`r`n"
    Add-Type -TypeDefinition $chimeCs
}

if (-not ([System.Management.Automation.PSTypeName]'ConsoleHotkeyBridgeV1').Type) {
    $hkCs = @(
        'using System;',
        'using System.Runtime.InteropServices;',
        'using System.Windows.Interop;',
        'using System.Windows.Threading;',
        'public class ConsoleHotkeyBridgeV1 : IDisposable {',
        '    private const int WM_HOTKEY = 0x0312;',
        '    private const uint MOD_ALT = 0x0001;',
        '    private const uint MOD_CONTROL = 0x0002;',
        '    private const uint MOD_NOREPEAT = 0x4000;',
        '    private const uint VK_G = 0x47;',
        '    private const int HOTKEY_ID = 0x4748;',
        '    private IntPtr _hwnd = IntPtr.Zero;',
        '    private HwndSource _source;',
        '    private Dispatcher _dispatcher;',
        '    private Action _callback;',
        '    private bool _registered = false;',
        '    [DllImport("user32.dll")] private static extern bool RegisterHotKey(IntPtr hWnd, int id, uint fsModifiers, uint vk);',
        '    [DllImport("user32.dll")] private static extern bool UnregisterHotKey(IntPtr hWnd, int id);',
        '    [DllImport("user32.dll")] private static extern bool SetForegroundWindow(IntPtr hWnd);',
        '    [DllImport("user32.dll")] private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);',
        '    [DllImport("user32.dll")] private static extern IntPtr GetForegroundWindow();',
        '    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);',
        '    [DllImport("kernel32.dll")] private static extern uint GetCurrentThreadId();',
        '    [DllImport("user32.dll")] private static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);',
        '    public bool Attach(IntPtr hwnd, Dispatcher dispatcher, Action callback) {',
        '        Dispose();',
        '        _hwnd = hwnd;',
        '        _dispatcher = dispatcher;',
        '        _callback = callback;',
        '        _source = HwndSource.FromHwnd(hwnd);',
        '        if (_source == null) return false;',
        '        _source.AddHook(WndProc);',
        '        _registered = RegisterHotKey(_hwnd, HOTKEY_ID, MOD_CONTROL | MOD_ALT | MOD_NOREPEAT, VK_G);',
        '        return _registered;',
        '    }',
        '    private IntPtr WndProc(IntPtr hwnd, int msg, IntPtr wParam, IntPtr lParam, ref bool handled) {',
        '        if (msg == WM_HOTKEY && wParam.ToInt32() == HOTKEY_ID) {',
        '            handled = true;',
        '            if (_dispatcher != null && _callback != null) {',
        '                _dispatcher.BeginInvoke(_callback);',
        '            }',
        '        }',
        '        return IntPtr.Zero;',
        '    }',
        '    public static void ForceForeground(IntPtr hwnd) {',
        '        if (hwnd == IntPtr.Zero) return;',
        '        try {',
        '            ShowWindow(hwnd, 9);',
        '            IntPtr fg = GetForegroundWindow();',
        '            uint fgPid; uint fgThread = GetWindowThreadProcessId(fg, out fgPid);',
        '            uint curThread = GetCurrentThreadId();',
        '            if (fgThread != curThread && fgThread != 0) {',
        '                AttachThreadInput(fgThread, curThread, true);',
        '                SetForegroundWindow(hwnd);',
        '                AttachThreadInput(fgThread, curThread, false);',
        '            } else {',
        '                SetForegroundWindow(hwnd);',
        '            }',
        '        } catch {}',
        '    }',
        '    public void Dispose() {',
        '        if (_registered && _hwnd != IntPtr.Zero) {',
        '            try { UnregisterHotKey(_hwnd, HOTKEY_ID); } catch {}',
        '            _registered = false;',
        '        }',
        '        if (_source != null) {',
        '            try { _source.RemoveHook(WndProc); } catch {}',
        '            _source = null;',
        '        }',
        '    }',
        '}'
    ) -join "`r`n"
    Add-Type -TypeDefinition $hkCs -ReferencedAssemblies @('PresentationCore', 'WindowsBase')
}

function Get-HubSettings {
    $path = Join-Path $script:DataDir 'settings.json'
    $defaults = [ordered]@{
        ConsoleHotkeyEnabled    = $true
        KeepInTray              = $true
        StartWithWindows        = $false
        DirectScanSteam         = $true
        DirectScanEpic          = $true
        DirectScanDiskE         = $true
        AutoHighPerformance     = $true
        AutoGameBoost           = $true
        PauseWallpaperEngine    = $true
        CloseProcessesText      = ''
        RelaunchClosedProcesses = $true
        DiscordRpcEnabled       = $true
        DiscordClientId         = '1209561032404156446'
        UpdateManifestUrl       = ''
        RomCatalogUrl           = ''
    }
    if (Test-Path -LiteralPath $path) {
        try {
            $obj = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($null -ne $obj) {
                foreach ($k in @($defaults.Keys)) {
                    if ($obj.PSObject.Properties[$k]) {
                        $defaults[$k] = $obj.$k
                    }
                }
            }
        } catch {}
    }
    return [PSCustomObject]$defaults
}

function Save-HubSettings {
    param($Settings)
    $path = Join-Path $script:DataDir 'settings.json'
    New-Item -ItemType Directory -Path $script:DataDir -Force | Out-Null
    $json = ConvertTo-Json -InputObject $Settings -Depth 4
    [IO.File]::WriteAllText($path, $json, [Text.UTF8Encoding]::new($false))
}

function Set-WindowsStartupRegistration {
    param([bool]$Enabled, [string]$AppRoot)
    $regPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
    $valName = 'GameHub'
    try {
        if (-not $Enabled) {
            Remove-ItemProperty -Path $regPath -Name $valName -ErrorAction SilentlyContinue
            return $true
        }
        $exeGameHub = Join-Path $AppRoot 'GameHub.exe'
        $exeDist = Join-Path $AppRoot 'dist\GameHub.exe'
        $exeHere = Join-Path $AppRoot 'GameHub.exe'
        $cmd = if (Test-Path -LiteralPath $exeGameHub) {
            "`"$exeGameHub`" -StartMinimized"
        } elseif (Test-Path -LiteralPath $exeHere) {
            "`"$exeHere`" -StartMinimized"
        } elseif (Test-Path -LiteralPath $exeDist) {
            "`"$exeDist`" -StartMinimized"
        } else {
            $ps1 = Join-Path $AppRoot 'src\GameHub.ps1'
            if (-not (Test-Path -LiteralPath $ps1)) { $ps1 = Join-Path $AppRoot 'GameHub.ps1' }
            "powershell.exe -NoProfile -WindowStyle Hidden -STA -ExecutionPolicy Bypass -File `"$ps1`" -StartMinimized"
        }
        Set-ItemProperty -Path $regPath -Name $valName -Value $cmd -Force
        return $true
    } catch {
        return $false
    }
}

function Get-LaunchActionsMap {
    $path = Join-Path $script:DataDir 'launch_actions.json'
    $map = @{}
    if (-not (Test-Path -LiteralPath $path)) { return $map }
    try {
        $obj = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($null -eq $obj) { return $map }
        foreach ($p in $obj.PSObject.Properties) { $map[$p.Name] = $p.Value }
    } catch {}
    return $map
}

function Save-LaunchActionsMap {
    param($Map)
    $path = Join-Path $script:DataDir 'launch_actions.json'
    New-Item -ItemType Directory -Path $script:DataDir -Force | Out-Null
    $json = ConvertTo-Json -InputObject $Map -Depth 4
    if ([string]::IsNullOrWhiteSpace($json)) { $json = '{}' }
    [IO.File]::WriteAllText($path, $json, [Text.UTF8Encoding]::new($false))
}

function Get-GameLaunchAction {
    param([string]$GameName)
    if ([string]::IsNullOrWhiteSpace($GameName)) { return $null }
    $map = Get-LaunchActionsMap
    if ($map.ContainsKey($GameName)) { return $map[$GameName] }
    return [PSCustomObject]@{
        PreLaunchApp    = ''
        ClosePreAppPost = $false
        PowerMode       = 'Global'
        CustomArgs      = ''
        CloseAppsExtra  = ''
        RunAsAdmin      = $false
    }
}

function Set-GameLaunchAction {
    param(
        [string]$GameName,
        [string]$PreLaunchApp = '',
        [bool]$ClosePreAppPost = $false,
        [string]$PowerMode = 'Global',
        [string]$CustomArgs = '',
        [string]$CloseAppsExtra = '',
        [bool]$RunAsAdmin = $false
    )
    if ([string]::IsNullOrWhiteSpace($GameName)) { return }
    $map = Get-LaunchActionsMap
    $map[$GameName] = [PSCustomObject]@{
        PreLaunchApp    = $PreLaunchApp
        ClosePreAppPost = $ClosePreAppPost
        PowerMode       = $PowerMode
        CustomArgs      = $CustomArgs
        CloseAppsExtra  = $CloseAppsExtra
        RunAsAdmin      = $RunAsAdmin
    }
    Save-LaunchActionsMap -Map $map
}

function Get-ActivePowerSchemeGuid {
    try {
        $out = (& powercfg /getactivescheme 2>$null) -join ' '
        $m = [regex]::Match($out, '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
        if ($m.Success) { return $m.Value }
    } catch {}
    return ''
}

function Get-SystemPerfDiagnostic {
    $displayInfo = 'Inconnu'
    $displayAlert = $false
    try {
        $vc = Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue |
            Where-Object { $_.CurrentHorizontalResolution -gt 0 } | Select-Object -First 1
        if ($vc) {
            $w = [int]$vc.CurrentHorizontalResolution
            $h = [int]$vc.CurrentVerticalResolution
            $hz = [int]$vc.CurrentRefreshRate
            if ($hz -gt 0 -and $hz -lt 60) {
                $displayInfo = "⚠ ${w}×${h} @ ${hz} Hz — Passe à 60 Hz !"
                $displayAlert = $true
            } else {
                $displayInfo = "✓ ${w}×${h} @ ${hz} Hz ($($vc.Name))"
            }
        }
    } catch {}

    $powerInfo = 'Équilibré'
    try {
        $out = (& powercfg /getactivescheme 2>$null) -join ' '
        if ($out -match '\(([^)]+)\)') { $powerInfo = $Matches[1] }
    } catch {}

    $ramInfo = '--'
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction SilentlyContinue
        if ($os) {
            $freeGB = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
            $totGB  = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
            $ramInfo = "$freeGB Go libres / $totGB Go"
        }
    } catch {}

    $heavyRunning = @()
    foreach ($pname in @('wallpaper32', 'wallpaper64', 'chrome', 'msedge', 'firefox', 'opera')) {
        if (Get-Process -Name $pname -ErrorAction SilentlyContinue) { $heavyRunning += $pname }
    }
    $heavyText = if ($heavyRunning.Count -gt 0) { ($heavyRunning -join ', ') } else { 'Aucun processus lourd détecté ✓' }

    $disks = Get-DiskFreeSummary
    $diskE = if ($disks['E'].Ready) { "$($disks['E'].FreeGB) Go libres / $($disks['E'].TotalGB) Go" } else { 'Non branché' }

    return [PSCustomObject]@{
        DisplayInfo   = $displayInfo
        DisplayAlert  = $displayAlert
        PowerPlan     = $powerInfo
        RamInfo       = $ramInfo
        HeavyRunning  = $heavyText
        DiskEInfo     = $diskE
    }
}

function Set-HighPerformancePowerPlan {
    try {
        $listOut = (& powercfg /list 2>$null) -join "`n"
        $targets = @(
            'e9a42b02-d5df-448d-aa00-03f14749eb61',
            '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
        )
        foreach ($guid in $targets) {
            if ($listOut -match $guid) {
                & powercfg /setactive $guid 2>$null | Out-Null
                return $guid
            }
        }
        $dupOut = (& powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>$null) -join ' '
        if ($dupOut -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') {
            $newGuid = $Matches[1]
            & powercfg /setactive $newGuid 2>$null | Out-Null
            return $newGuid
        }
    } catch {}
    return ''
}

function Test-IsHubAdmin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $p = [Security.Principal.WindowsPrincipal]::new($id)
        return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $false }
}

function Get-PcHardwareProfile {
    $cores = 4; $threads = 4; $totRam = 8.0; $freeRam = 4.0; $vram = 4.0; $hasHdd = $false; $isLaptop = $false
    try {
        $cpu = Get-CimInstance -ClassName Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cpu) {
            $cores = [int]$cpu.NumberOfCores
            $threads = [int]$cpu.NumberOfLogicalProcessors
        }
    } catch {}
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction SilentlyContinue
        if ($os) {
            $totRam = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
            $freeRam = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
        }
    } catch {}
    try {
        $vc = Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.AdapterRAM -gt 0 } | Select-Object -First 1
        if ($vc) { $vram = [math]::Round($vc.AdapterRAM / 1GB, 1) }
    } catch {}
    try {
        $disks = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
        if ($disks | Where-Object { $_.MediaType -ne 'SSD' }) { $hasHdd = $true }
    } catch {}
    try {
        if (Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue) { $isLaptop = $true }
    } catch {}

    $isLowRam = ($totRam -le 8.5) -or ($freeRam -lt 4.0)
    $isLowCores = ($cores -le 4)
    $isLowVram = ($vram -gt 0 -and $vram -le 4.5)
    return [PSCustomObject]@{
        Cores      = $cores
        Threads    = $threads
        TotalRamGB = $totRam
        FreeRamGB  = $freeRam
        VramGB     = $vram
        HasHdd     = $hasHdd
        IsLaptop   = $isLaptop
        IsLowRam   = $isLowRam
        IsLowCores = $isLowCores
        IsLowVram  = $isLowVram
        IsLowEnd   = ($isLowRam -or $isLowCores -or $isLowVram)
    }
}

function Invoke-ElevatedGameBoost {
    param([int[]]$Pids)
    if (-not $Pids -or $Pids.Count -eq 0) { return $false }
    if (Test-IsHubAdmin) { return $true }
    $pidList = ($Pids | ForEach-Object { [string]$_ }) -join ','
    $cmd = @"
`$ErrorActionPreference = 'SilentlyContinue'
powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 | Out-Null
powercfg /setactive e9a42b02-d5df-448d-aa00-03f14749eb61 | Out-Null
`$mmRoot = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
if (Test-Path `$mmRoot) {
    Set-ItemProperty -Path `$mmRoot -Name 'NetworkThrottlingIndex' -Value 0xffffffff -Type DWord -Force
    Set-ItemProperty -Path `$mmRoot -Name 'SystemResponsiveness' -Value 0 -Type DWord -Force
}
`$mmPath = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'
if (Test-Path `$mmPath) {
    Set-ItemProperty -Path `$mmPath -Name 'GPU Priority' -Value 8 -Type DWord -Force
    Set-ItemProperty -Path `$mmPath -Name 'Priority' -Value 6 -Type DWord -Force
    Set-ItemProperty -Path `$mmPath -Name 'Scheduling Category' -Value 'High' -Type String -Force
    Set-ItemProperty -Path `$mmPath -Name 'SFIO Priority' -Value 'High' -Type String -Force
}
`$gbPath = 'HKCU:\Software\Microsoft\GameBar'
if (-not (Test-Path `$gbPath)) { New-Item -Path `$gbPath -Force | Out-Null }
Set-ItemProperty -Path `$gbPath -Name 'AutoGameModeEnabled' -Value 1 -Type DWord -Force
`$dvr1 = 'HKCU:\System\GameConfigStore'
if (Test-Path `$dvr1) { Set-ItemProperty -Path `$dvr1 -Name 'GameDVR_Enabled' -Value 0 -Type DWord -Force }
`$dvr2 = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'
if (-not (Test-Path `$dvr2)) { New-Item -Path `$dvr2 -Force | Out-Null }
Set-ItemProperty -Path `$dvr2 -Name 'AppCaptureEnabled' -Value 0 -Type DWord -Force
Add-Type -TypeDefinition @'
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
public static class ElevBoost {
    [DllImport("ntdll.dll")] private static extern int NtSetInformationProcess(IntPtr h, int c, ref int v, int l);
    [StructLayout(LayoutKind.Sequential)] private struct PPTS { public uint V; public uint C; public uint S; }
    [DllImport("kernel32.dll")] private static extern bool SetProcessInformation(IntPtr h, int c, ref PPTS p, int s);
    public static void Apply(int[] pids) {
        foreach (int id in pids) {
            try {
                using (var p = Process.GetProcessById(id)) {
                    p.PriorityBoostEnabled = true;
                    p.PriorityClass = ProcessPriorityClass.High;
                    var pts = new PPTS { V = 1, C = 1, S = 0 };
                    SetProcessInformation(p.Handle, 4, ref pts, Marshal.SizeOf(pts));
                    int ioHigh = 3;
                    NtSetInformationProcess(p.Handle, 33, ref ioHigh, 4);
                }
            } catch {}
        }
    }
}
'@
[ElevBoost]::Apply(@($pidList))
"@
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
    try {
        $proc = Start-Process -FilePath 'powershell.exe' -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -EncodedCommand $encoded" -Verb RunAs -PassThru -Wait -ErrorAction Stop
        return ($proc.ExitCode -eq 0)
    } catch {
        return $false
    }
}

function Invoke-PreLaunchActions {
    param([string]$GameName)
    $state = @{
        PreviousPowerGuid = ''
        StartedCompanion  = $null
        CloseCompanion    = $false
        ClosedApps        = @()
        RelaunchClosed    = $false
        SwitchedPower     = $false
    }
    try {
        $cfg = Get-HubSettings
        $act = Get-GameLaunchAction -GameName $GameName

        $wantHighPerf = if ($act.PowerMode -eq 'Always') { $true }
                        elseif ($act.PowerMode -eq 'Never') { $false }
                        else { [bool]$cfg.AutoHighPerformance }

        if ($wantHighPerf) {
            $prev = Get-ActivePowerSchemeGuid
            $newG = Set-HighPerformancePowerPlan
            if ($prev -and $newG -and ($prev -ine $newG)) {
                $state.PreviousPowerGuid = $prev
                $state.SwitchedPower = $true
            }
        }

        $namesRaw = @()
        if (-not [string]::IsNullOrWhiteSpace($cfg.CloseProcessesText)) { $namesRaw += ($cfg.CloseProcessesText -split '[,;\r\n]+') }
        if ($act -and -not [string]::IsNullOrWhiteSpace($act.CloseAppsExtra)) { $namesRaw += ($act.CloseAppsExtra -split '[,;\r\n]+') }
        if ($wantHighPerf -and $cfg.PauseWallpaperEngine -and $GameName -notmatch '(?i)Wallpaper\s*Engine') {
            $namesRaw += @('wallpaper32', 'wallpaper64')
        }

        $closedPaths = New-Object 'System.Collections.Generic.List[string]'
        $seenExe = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($raw in $namesRaw) {
            $procName = $raw.Trim() -replace '\.exe$', ''
            if ([string]::IsNullOrWhiteSpace($procName)) { continue }
            $procs = @(Get-Process -Name $procName -ErrorAction SilentlyContinue)
            foreach ($p in $procs) {
                try {
                    $pPath = $p.MainModule.FileName
                    if ($pPath -and $seenExe.Add($pPath)) { $closedPaths.Add($pPath) }
                } catch {}
                try {
                    if ($p.MainWindowHandle -ne [IntPtr]::Zero) { [void]$p.CloseMainWindow() }
                    else { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
                } catch {}
            }
        }
        $state.ClosedApps = $closedPaths.ToArray()
        $state.RelaunchClosed = [bool]$cfg.RelaunchClosedProcesses -or ($closedPaths.Count -gt 0 -and $wantHighPerf -and $GameName -notmatch '(?i)Wallpaper\s*Engine')

        if ($act -and -not [string]::IsNullOrWhiteSpace($act.PreLaunchApp) -and (Test-Path -LiteralPath $act.PreLaunchApp)) {
            $pComp = Start-Process -FilePath $act.PreLaunchApp -PassThru -ErrorAction SilentlyContinue
            if ($pComp) {
                $state.StartedCompanion = $pComp.Id
                $state.CloseCompanion = [bool]$act.ClosePreAppPost
            }
        }
    } catch {}
    return $state
}

if (-not ([System.Management.Automation.PSTypeName]'GameBoostV1').Type) {
    $boostCs = @'
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;

public static class GameBoostV1 {
    [DllImport("winmm.dll")]
    private static extern uint timeBeginPeriod(uint uPeriod);

    [DllImport("winmm.dll")]
    private static extern uint timeEndPeriod(uint uPeriod);

    [DllImport("kernel32.dll")]
    private static extern bool SetProcessWorkingSetSize(IntPtr hProcess, IntPtr dwMinimumWorkingSetSize, IntPtr dwMaximumWorkingSetSize);

    [DllImport("kernel32.dll")]
    private static extern uint SetThreadExecutionState(uint esFlags);

    [DllImport("ntdll.dll")]
    private static extern int NtSetInformationProcess(IntPtr processHandle, int processInformationClass, ref int processInformation, int processInformationLength);

    [StructLayout(LayoutKind.Sequential)]
    private struct PROCESS_POWER_THROTTLING_STATE {
        public uint Version;
        public uint ControlMask;
        public uint StateMask;
    }

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool SetProcessInformation(IntPtr hProcess, int ProcessInformationClass, ref PROCESS_POWER_THROTTLING_STATE ProcessInformation, int ProcessInformationSize);

    private const uint ES_CONTINUOUS = 0x80000000;
    private const uint ES_SYSTEM_REQUIRED = 0x00000001;
    private const uint ES_DISPLAY_REQUIRED = 0x00000002;
    private const int ProcessIoPriority = 33;
    private const int ProcessPowerThrottling = 4;
    private const uint PROCESS_POWER_THROTTLING_EXECUTION_SPEED = 0x1;

    private static bool _timerActive = false;

    public static void BeginSession() {
        try {
            if (!_timerActive) {
                timeBeginPeriod(1);
                _timerActive = true;
            }
        } catch {}
        try {
            SetThreadExecutionState(ES_CONTINUOUS | ES_SYSTEM_REQUIRED | ES_DISPLAY_REQUIRED);
        } catch {}
        try {
            Process cur = Process.GetCurrentProcess();
            cur.PriorityClass = ProcessPriorityClass.BelowNormal;
            SetProcessWorkingSetSize(cur.Handle, new IntPtr(-1), new IntPtr(-1));
        } catch {}
    }

    public static bool BoostGameProcesses(int[] pids) {
        if (pids == null || pids.Length == 0) return true;
        bool allFullBoost = true;
        foreach (int pid in pids) {
            try {
                using (Process p = Process.GetProcessById(pid)) {
                    p.PriorityBoostEnabled = true;
                    p.PriorityClass = ProcessPriorityClass.High;

                    try {
                        var pts = new PROCESS_POWER_THROTTLING_STATE {
                            Version = 1,
                            ControlMask = PROCESS_POWER_THROTTLING_EXECUTION_SPEED,
                            StateMask = 0
                        };
                        SetProcessInformation(p.Handle, ProcessPowerThrottling, ref pts, Marshal.SizeOf(pts));
                    } catch {}

                    try {
                        int ioHigh = 3;
                        if (NtSetInformationProcess(p.Handle, ProcessIoPriority, ref ioHigh, 4) != 0) {
                            allFullBoost = false;
                            int ioNormal = 2;
                            NtSetInformationProcess(p.Handle, ProcessIoPriority, ref ioNormal, 4);
                        }
                    } catch { allFullBoost = false; }
                }
            } catch { allFullBoost = false; }
        }
        return allFullBoost;
    }

    private static readonly System.Collections.Generic.Dictionary<int, ProcessPriorityClass> _throttledProcs = new System.Collections.Generic.Dictionary<int, ProcessPriorityClass>();

    public static void ThrottleBackgroundApps(int[] excludePids, bool aggressiveTrim) {
        string[] targets = new[] { "chrome", "msedge", "opera", "firefox", "discord", "steamwebhelper", "epicwebhelper", "onedrive", "teams", "spotify", "searchindexer" };
        var excl = new System.Collections.Generic.HashSet<int>(excludePids ?? new int[0]);
        excl.Add(Process.GetCurrentProcess().Id);
        foreach (string name in targets) {
            try {
                foreach (Process p in Process.GetProcessesByName(name)) {
                    try {
                        if (excl.Contains(p.Id)) continue;
                        if (!_throttledProcs.ContainsKey(p.Id)) {
                            _throttledProcs[p.Id] = p.PriorityClass;
                        }
                        p.PriorityClass = aggressiveTrim ? ProcessPriorityClass.Idle : ProcessPriorityClass.BelowNormal;
                        try {
                            var pts = new PROCESS_POWER_THROTTLING_STATE {
                                Version = 1,
                                ControlMask = PROCESS_POWER_THROTTLING_EXECUTION_SPEED,
                                StateMask = PROCESS_POWER_THROTTLING_EXECUTION_SPEED
                            };
                            SetProcessInformation(p.Handle, ProcessPowerThrottling, ref pts, Marshal.SizeOf(pts));
                        } catch {}
                        try {
                            int ioVeryLow = 0;
                            NtSetInformationProcess(p.Handle, ProcessIoPriority, ref ioVeryLow, 4);
                        } catch {}
                        if (aggressiveTrim) {
                            try { SetProcessWorkingSetSize(p.Handle, new IntPtr(-1), new IntPtr(-1)); } catch {}
                        }
                    } catch {}
                    finally { p.Dispose(); }
                }
            } catch {}
        }
    }

    public static void RestoreBackgroundApps() {
        foreach (var kv in _throttledProcs) {
            try {
                using (Process p = Process.GetProcessById(kv.Key)) {
                    p.PriorityClass = kv.Value;
                    try {
                        var pts = new PROCESS_POWER_THROTTLING_STATE {
                            Version = 1,
                            ControlMask = PROCESS_POWER_THROTTLING_EXECUTION_SPEED,
                            StateMask = 0
                        };
                        SetProcessInformation(p.Handle, ProcessPowerThrottling, ref pts, Marshal.SizeOf(pts));
                    } catch {}
                    try {
                        int ioNormal = 2;
                        NtSetInformationProcess(p.Handle, ProcessIoPriority, ref ioNormal, 4);
                    } catch {}
                }
            } catch {}
        }
        _throttledProcs.Clear();
    }

    public static void EndSession() {
        try {
            if (_timerActive) {
                timeEndPeriod(1);
                _timerActive = false;
            }
        } catch {}
        try {
            SetThreadExecutionState(ES_CONTINUOUS);
        } catch {}
        try {
            Process cur = Process.GetCurrentProcess();
            cur.PriorityClass = ProcessPriorityClass.Normal;
        } catch {}
    }
}
'@
    Add-Type -TypeDefinition $boostCs
}

function Invoke-PostLaunchActions {
    param($PreState)
    if ($null -eq $PreState) { return }
    try {
        if ($PreState.SwitchedPower -and -not [string]::IsNullOrWhiteSpace($PreState.PreviousPowerGuid)) {
            & powercfg /setactive $PreState.PreviousPowerGuid 2>$null | Out-Null
        }
        if ($PreState.CloseCompanion -and $PreState.StartedCompanion) {
            try {
                $p = Get-Process -Id ([int]$PreState.StartedCompanion) -ErrorAction SilentlyContinue
                if ($p) {
                    if (-not $p.CloseMainWindow()) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
                }
            } catch {}
        }
        if ($PreState.RelaunchClosed -and $PreState.ClosedApps) {
            foreach ($exePath in @($PreState.ClosedApps)) {
                if (-not [string]::IsNullOrWhiteSpace($exePath) -and (Test-Path -LiteralPath $exePath)) {
                    try { Start-Process -FilePath $exePath -ErrorAction SilentlyContinue } catch {}
                }
            }
        }
    } catch {}
}

function Get-NormalizedGameKey {
    param([string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return '' }
    $clean = $Text.ToLowerInvariant()
    $clean = [regex]::Replace($clean, '[™®©]', '')
    $clean = [regex]::Replace($clean, '[^a-z0-9]+', '')
    return $clean
}

function Find-QuickGameExe {
    param([string]$GameDir)
    if ([string]::IsNullOrWhiteSpace($GameDir) -or -not (Test-Path -LiteralPath $GameDir)) { return '' }

    $badExePattern = '(?i)^(unins|setup|install|vcredist|dxsetup|redist|crash|unitycrash|ue4prereq|ueprereq|easyanticheat|battleye|vc_redist|dotnet|helper|updater|report|cef|subprocess|webhelper)'
    $skipSubDirs   = '(?i)^(engine|_commonredist|redist|directx|vcredist|support|docs|logs|crash|soundtrack|artbook|sdk|mods|saves|save|cache|temp|dlc|easyanticheat|battleye|__pycache__)'

    $candidates = New-Object 'System.Collections.Generic.List[System.IO.FileInfo]'

    foreach ($f in @(Get-ChildItem -LiteralPath $GameDir -Filter '*.exe' -File -ErrorAction SilentlyContinue)) {
        if ($f.Name -notmatch $badExePattern) { $candidates.Add($f) }
    }

    if ($candidates.Count -eq 0) {
        foreach ($sub in @(Get-ChildItem -LiteralPath $GameDir -Directory -ErrorAction SilentlyContinue)) {
            if ($sub.Name -match $skipSubDirs) { continue }
            foreach ($f in @(Get-ChildItem -LiteralPath $sub.FullName -Filter '*.exe' -File -ErrorAction SilentlyContinue)) {
                if ($f.Name -notmatch $badExePattern) { $candidates.Add($f) }
            }
            if ($sub.Name -match '(?i)^(bin|binaries|x64|win64|game|client)$' -or (Test-Path -LiteralPath (Join-Path $sub.FullName 'Binaries\Win64'))) {
                $ueWin64 = Join-Path $sub.FullName 'Binaries\Win64'
                if (Test-Path -LiteralPath $ueWin64) {
                    foreach ($f in @(Get-ChildItem -LiteralPath $ueWin64 -Filter '*.exe' -File -ErrorAction SilentlyContinue)) {
                        if ($f.Name -notmatch $badExePattern) { $candidates.Add($f) }
                    }
                } else {
                    foreach ($sub2 in @(Get-ChildItem -LiteralPath $sub.FullName -Directory -ErrorAction SilentlyContinue | Select-Object -First 6)) {
                        foreach ($f in @(Get-ChildItem -LiteralPath $sub2.FullName -Filter '*.exe' -File -ErrorAction SilentlyContinue)) {
                            if ($f.Name -notmatch $badExePattern) { $candidates.Add($f) }
                        }
                    }
                }
            }
        }
    }

    if ($candidates.Count -eq 0) { return '' }
    $best = $candidates | Sort-Object Length -Descending | Select-Object -First 1
    return $best.FullName
}

function Get-SteamLibraryFolders {
    $roots = New-Object 'System.Collections.Generic.List[string]'
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)

    $steamDir = ''
    foreach ($rp in @('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'HKLM:\SOFTWARE\Valve\Steam')) {
        try {
            $props = Get-ItemProperty -Path $rp -ErrorAction SilentlyContinue
            if ($props -and $props.SteamPath) { $steamDir = [string]$props.SteamPath; break }
            if ($props -and $props.InstallPath) { $steamDir = [string]$props.InstallPath; break }
        } catch {}
    }
    if ([string]::IsNullOrWhiteSpace($steamDir) -and (Test-Path -LiteralPath 'C:\Program Files (x86)\Steam')) {
        $steamDir = 'C:\Program Files (x86)\Steam'
    }
    if ([string]::IsNullOrWhiteSpace($steamDir)) { return [PSCustomObject]@{ SteamDir = ''; Libraries = @() } }
    $steamDir = $steamDir.Replace('/', '\').TrimEnd('\')

    if ((Test-Path -LiteralPath $steamDir) -and $seen.Add($steamDir)) { $roots.Add($steamDir) }
    $vdfPath = Join-Path $steamDir 'steamapps\libraryfolders.vdf'
    if (Test-Path -LiteralPath $vdfPath) {
        try {
            $raw = Get-Content -LiteralPath $vdfPath -Raw -Encoding UTF8
            foreach ($m in [regex]::Matches($raw, '"path"\s+"([^"]+)"')) {
                $lib = $m.Groups[1].Value.Replace('\\', '\').TrimEnd('\')
                if ((Test-Path -LiteralPath $lib) -and $seen.Add($lib)) { $roots.Add($lib) }
            }
        } catch {}
    }
    return [PSCustomObject]@{ SteamDir = $steamDir; Libraries = $roots.ToArray() }
}

function Find-LocalSteamCacheImage {
    param([string]$SteamDir, [string]$AppId, [string[]]$Patterns)
    if ([string]::IsNullOrWhiteSpace($SteamDir) -or [string]::IsNullOrWhiteSpace($AppId)) { return '' }
    $cache = Join-Path $SteamDir 'appcache\librarycache'
    if (-not (Test-Path -LiteralPath $cache)) { return '' }
    foreach ($pat in $Patterns) {
        $p1 = Join-Path $cache ($pat -f $AppId)
        if (Test-Path -LiteralPath $p1) { return $p1 }
        $subDir = Join-Path $cache $AppId
        if (Test-Path -LiteralPath $subDir) {
            $leaf = ($pat -f $AppId) -replace "^${AppId}_", ''
            $p2 = Join-Path $subDir $leaf
            if (Test-Path -LiteralPath $p2) { return $p2 }
        }
    }
    return ''
}

function Get-DirectScannedRawEntries {
    param($Settings, $SeenNames, $SeenFolders)
    $results = New-Object 'System.Collections.Generic.List[object]'
    if ($null -eq $Settings) { $Settings = Get-HubSettings }

    if ($Settings.DirectScanSteam) {
        $steamInfo = Get-SteamLibraryFolders
        $skipIds = @('228980', '1070560', '1391110', '1628350', '1493710', '1887720', '2348590')
        foreach ($lib in @($steamInfo.Libraries)) {
            $appsDir = Join-Path $lib 'steamapps'
            if (-not (Test-Path -LiteralPath $appsDir)) { continue }
            foreach ($acf in @(Get-ChildItem -LiteralPath $appsDir -Filter 'appmanifest_*.acf' -File -ErrorAction SilentlyContinue)) {
                try {
                    $txt = Get-Content -LiteralPath $acf.FullName -Raw -Encoding UTF8
                    $mId   = [regex]::Match($txt, '"appid"\s+"(\d+)"')
                    $mName = [regex]::Match($txt, '"name"\s+"([^"]+)"')
                    $mDir  = [regex]::Match($txt, '"installdir"\s+"([^"]+)"')
                    if (-not $mId.Success -or -not $mName.Success) { continue }
                    $appId = $mId.Groups[1].Value
                    $name  = $mName.Groups[1].Value.Trim()
                    if ($skipIds -contains $appId) { continue }
                    if ($name -match '(?i)Redistributable|Proton\s+\d|Proton Experimental|Steam Linux Runtime|Dedicated Server|Soundtrack|SDK\b') { continue }

                    $nk = Get-NormalizedGameKey -Text $name
                    $folder = if ($mDir.Success) { Join-Path (Join-Path $appsDir 'common') $mDir.Groups[1].Value } else { '' }
                    if ($nk -and $SeenNames -and $SeenNames.Contains($nk)) { continue }
                    if ($folder -and $SeenFolders -and $SeenFolders.Contains($folder.TrimEnd('\'))) { continue }
                    if ($folder -and -not (Test-Path -LiteralPath $folder)) { $folder = '' }

                    $exe = if ($folder) { Find-QuickGameExe -GameDir $folder } else { '' }
                    $heroCache = Find-LocalSteamCacheImage -SteamDir $steamInfo.SteamDir -AppId $appId -Patterns @('{0}_library_hero.jpg', '{0}_page_bg_raw.jpg', '{0}_header.jpg')
                    $cardCache = Find-LocalSteamCacheImage -SteamDir $steamInfo.SteamDir -AppId $appId -Patterns @('{0}_library_600x900.jpg', '{0}_library_capsule.jpg', '{0}_header.jpg')
                    $logoCache = Find-LocalSteamCacheImage -SteamDir $steamInfo.SteamDir -AppId $appId -Patterns @('{0}_logo.png')

                    $results.Add([PSCustomObject]@{
                        Name            = $name
                        PlatformDisplay = 'Steam'
                        ShortcutPath    = "steam://rungameid/$appId"
                        FolderPath      = $folder
                        ExePath         = $exe
                        SteamAppId      = $appId
                        HeroHint        = $heroCache
                        CardHint        = $cardCache
                        LogoHint        = $logoCache
                    })
                } catch {}
            }
        }
    }

    if ($Settings.DirectScanEpic) {
        $epicDir = 'C:\ProgramData\Epic\EpicGamesLauncher\Data\Manifests'
        if (Test-Path -LiteralPath $epicDir) {
            foreach ($itemFile in @(Get-ChildItem -LiteralPath $epicDir -Filter '*.item' -File -ErrorAction SilentlyContinue)) {
                try {
                    $m = Get-Content -LiteralPath $itemFile.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
                    if ($null -eq $m -or $m.bIsIncompleteInstall -eq $true) { continue }
                    if ([string]::IsNullOrWhiteSpace($m.DisplayName) -or [string]::IsNullOrWhiteSpace($m.InstallLocation)) { continue }
                    if ($m.MainGameAppName -and $m.AppName -and ($m.MainGameAppName -ne $m.AppName)) { continue }
                    if ($m.DisplayName -match '(?i)^Unreal Engine|Quixel|Fab\b|MetaHuman') { continue }

                    $name = $m.DisplayName.Trim()
                    $nk = Get-NormalizedGameKey -Text $name
                    if ($nk -and $SeenNames -and $SeenNames.Contains($nk)) { continue }
                    if ($SeenFolders -and $SeenFolders.Contains($m.InstallLocation.TrimEnd('\'))) { continue }
                    if (-not (Test-Path -LiteralPath $m.InstallLocation)) { continue }

                    $exe = ''
                    if (-not [string]::IsNullOrWhiteSpace($m.LaunchExecutable)) {
                        $candExe = Join-Path $m.InstallLocation $m.LaunchExecutable
                        if (Test-Path -LiteralPath $candExe) { $exe = $candExe }
                    }
                    if (-not $exe) { $exe = Find-QuickGameExe -GameDir $m.InstallLocation }
                    $uri = "com.epicgames.launcher://apps/$($m.CatalogNamespace)%3A$($m.CatalogItemId)%3A$($m.AppName)?action=launch&silent=true"

                    $results.Add([PSCustomObject]@{
                        Name            = $name
                        PlatformDisplay = 'Epic Games'
                        ShortcutPath    = $uri
                        FolderPath      = $m.InstallLocation
                        ExePath         = $exe
                        SteamAppId      = ''
                        HeroHint        = ''
                        CardHint        = ''
                        LogoHint        = ''
                    })
                } catch {}
            }
        }
    }

    if ($Settings.DirectScanDiskE) {
        $skipDirs = @('Backups', 'Backup', 'Temp', '_CommonRedist', 'SteamLibrary', 'Epic Games', 'System Volume Information', '$RECYCLE.BIN')
        $scanRoots = @((Get-DefaultGamesRoot), 'E:\Jeux', 'E:\Games', 'D:\Jeux', 'D:\Games', 'C:\Jeux', 'C:\Games', (Join-Path $env:USERPROFILE 'Games')) | Select-Object -Unique
        foreach ($scanRoot in $scanRoots) {
            if (-not (Test-Path -LiteralPath $scanRoot)) { continue }
            $platLabel = if ($scanRoot -match '^([A-Z]):\\') { "Disque $($Matches[1]):" } else { 'Jeux locaux' }
            foreach ($dir in @(Get-ChildItem -LiteralPath $scanRoot -Directory -ErrorAction SilentlyContinue)) {
                if ($skipDirs -contains $dir.Name) { continue }
                if ($dir.Name.StartsWith('.') -or $dir.Name.StartsWith('_')) { continue }

                $name = $dir.Name.Trim()
                $nk = Get-NormalizedGameKey -Text $name
                if ($nk -and $SeenNames -and $SeenNames.Contains($nk)) { continue }
                if ($SeenFolders -and $SeenFolders.Contains($dir.FullName.TrimEnd('\'))) { continue }

                $exe = Find-QuickGameExe -GameDir $dir.FullName
                if ([string]::IsNullOrWhiteSpace($exe) -or -not (Test-Path -LiteralPath $exe)) { continue }

                $results.Add([PSCustomObject]@{
                    Name            = $name
                    PlatformDisplay = $platLabel
                    ShortcutPath    = $exe
                    FolderPath      = $dir.FullName
                    ExePath         = $exe
                    SteamAppId      = ''
                    HeroHint        = ''
                    CardHint        = ''
                    LogoHint        = ''
                })
            }
        }
    }

    return $results.ToArray()
}

function Build-DirectScannedGameVM {
    param($RawEntry, $FavoritesSet, $CustomMap)
    $rawName = [string]$RawEntry.Name
    $renamesMap = Get-GameRenamesMap
    $name = if ($renamesMap.ContainsKey($rawName)) { $renamesMap[$rawName] } else { $rawName }
    $key = Get-SafeAssetKey -Name $name
    $rawKey = Get-SafeAssetKey -Name $rawName
    $cust = if ($CustomMap -and $CustomMap.ContainsKey($name)) { $CustomMap[$name] } elseif ($CustomMap -and $CustomMap.ContainsKey($rawName)) { $CustomMap[$rawName] } else { $null }

    $heroPath = [string](Get-SafeProp $cust 'HeroPath')
    $cardPath = [string](Get-SafeProp $cust 'CardPath')
    $logoPath = [string](Get-SafeProp $cust 'LogoPath')
    $offX = if ($null -ne (Get-SafeProp $cust 'HeroOffsetX')) { [double](Get-SafeProp $cust 'HeroOffsetX') } else { 0.5 }
    $offY = if ($null -ne (Get-SafeProp $cust 'HeroOffsetY')) { [double](Get-SafeProp $cust 'HeroOffsetY') } else { 0.5 }

    if ([string]::IsNullOrWhiteSpace($heroPath) -or -not (Test-Path -LiteralPath $heroPath)) {
        if ($RawEntry.HeroHint -and (Test-Path -LiteralPath $RawEntry.HeroHint)) {
            $heroPath = $RawEntry.HeroHint
        } else {
            foreach ($cand in @((Join-Path $script:EngineBaseDir "assets\hero\$key.jpg"), (Join-Path $script:EngineBaseDir "assets\hero\$key.png"))) {
                if (Test-Path -LiteralPath $cand) { $heroPath = $cand; break }
            }
        }
    }
    if ([string]::IsNullOrWhiteSpace($cardPath) -or -not (Test-Path -LiteralPath $cardPath)) {
        if ($RawEntry.CardHint -and (Test-Path -LiteralPath $RawEntry.CardHint)) {
            $cardPath = $RawEntry.CardHint
        } else {
            foreach ($cand in @((Join-Path $script:EngineBaseDir "assets\card\$key.jpg"), (Join-Path $script:EngineBaseDir "assets\card\$key.png"), $heroPath)) {
                if ($cand -and (Test-Path -LiteralPath $cand)) { $cardPath = $cand; break }
            }
        }
    }
    if ([string]::IsNullOrWhiteSpace($logoPath) -or -not (Test-Path -LiteralPath $logoPath)) {
        if ($RawEntry.LogoHint -and (Test-Path -LiteralPath $RawEntry.LogoHint)) { $logoPath = $RawEntry.LogoHint }
    }

    $iconPath = [string](Get-SafeProp $cust 'IconPath')
    if ([string]::IsNullOrWhiteSpace($iconPath) -or -not (Test-Path -LiteralPath $iconPath)) {
        $iconPath = ''
        foreach ($candIco in @((Join-Path $script:DataDir "assets\icons\$key.png"), (Join-Path $script:EngineBaseDir "assets\icons\$key.png"))) {
            if (Test-Path -LiteralPath $candIco) { $iconPath = $candIco; break }
        }
    }
    if (-not $iconPath -and $RawEntry.ExePath -and (Test-Path -LiteralPath $RawEntry.ExePath) -and ([System.Management.Automation.PSTypeName]'HiResIconLoaderV2').Type) {
        try {
            $icoDir = Join-Path $script:DataDir 'assets\icons'
            New-Item -ItemType Directory -Path $icoDir -Force | Out-Null
            $icoOut = Join-Path $icoDir "$key.png"
            if ([HiResIconLoaderV2]::SaveIconPng($RawEntry.ExePath, 0, $icoOut)) { $iconPath = $icoOut }
        } catch {}
    }

    $accent = '#D99152'
    if ($heroPath -and (Test-Path -LiteralPath $heroPath) -and ([System.Management.Automation.PSTypeName]'WallpaperColorExtractorV2').Type) {
        try { $accent = [WallpaperColorExtractorV2]::ExtractThemeColor($heroPath, '#D99152') } catch {}
    }

    if ((-not $cardPath -or -not (Test-Path -LiteralPath $cardPath)) -and ([System.Management.Automation.PSTypeName]'CardEmblemGeneratorV2').Type) {
        try {
            $genDir = Join-Path $script:DataDir 'assets\generated'
            New-Item -ItemType Directory -Path $genDir -Force | Out-Null
            $genCard = Join-Path $genDir "${key}_card.png"
            if (-not (Test-Path -LiteralPath $genCard)) {
                [CardEmblemGeneratorV2]::GenerateDistinctCard($genCard, $name, $accent, $(if ($iconPath) { $iconPath } else { '' }), [math]::Abs($name.GetHashCode()))
            }
            if (Test-Path -LiteralPath $genCard) { $cardPath = $genCard }
        } catch {}
    }
    if (-not $heroPath -and $cardPath) { $heroPath = $cardPath }

    $cardImg = if ($cardPath -and (Test-Path -LiteralPath $cardPath)) { New-FrozenBitmapImage -Path $cardPath -DecodePixelWidth 420 } else { $null }
    $heroImg = if ($heroPath -and (Test-Path -LiteralPath $heroPath)) { New-FrozenBitmapImage -Path $heroPath -DecodePixelWidth 640 } else { $cardImg }
    $iconImg = if ($iconPath -and (Test-Path -LiteralPath $iconPath)) { New-FrozenBitmapImage -Path $iconPath -DecodePixelWidth 96 } else { $null }
    $isFav = ($null -ne $FavoritesSet -and $FavoritesSet.Contains($name))

    $musicPath = ''
    $trackLabel = "$name — Original Theme"
    $musicDir = Join-Path $script:EngineBaseDir 'assets\music'
    foreach ($k in @($key, $rawKey)) {
        foreach ($mext in @('.mp3', '.m4a', '.wav')) {
            $cand = Join-Path $musicDir "$k$mext"
            if (Test-Path -LiteralPath $cand) { $musicPath = $cand; break }
        }
        if ($musicPath) { break }
    }
    $metaMap = Get-MetadataMap
    $mKey = if ($metaMap.ContainsKey($name)) { $name } elseif ($metaMap.ContainsKey($rawName)) { $rawName } else { '' }
    if ($mKey) {
        $mEntry = $metaMap[$mKey]
        $mp = [string](Get-SafeProp $mEntry 'MusicPath')
        if (-not $musicPath -and $mp -and (Test-Path -LiteralPath $mp)) { $musicPath = $mp }
        $tl = [string](Get-SafeProp $mEntry 'TrackLabel')
        if (-not [string]::IsNullOrWhiteSpace($tl)) { $trackLabel = $tl }
    }
    $musicPaths = if ($musicPath) { @($musicPath) } else { @() }

    return [PSCustomObject]@{
        Name            = $name
        PlatformDisplay = $RawEntry.PlatformDisplay
        Tagline         = ''
        ShortcutPath    = $RawEntry.ShortcutPath
        Arguments       = ''
        FolderPath      = $RawEntry.FolderPath
        ExePath         = $RawEntry.ExePath
        SteamAppId      = $RawEntry.SteamAppId
        HeroPath        = $heroPath
        CardPath        = $cardPath
        LogoPath        = $logoPath
        HeroOffsetX     = $offX
        HeroOffsetY     = $offY
        AccentColor     = $accent
        TrackLabel      = $trackLabel
        MusicPath       = $musicPath
        MusicPaths      = [string[]]$musicPaths
        HasMusic        = ($musicPaths.Count -gt 0)
        IsFavorite      = $isFav
        StarVisibility  = if ($isFav) { 'Visible' } else { 'Collapsed' }
        IsManual        = $false
        IsDirectScan    = $true
        HasIcon         = ($null -ne $iconImg)
        IconImage       = $iconImg
        CardImage       = $cardImg
        HeroImage       = $heroImg
        BannerImage     = $heroImg
        FirstChar       = if ($name.Length -gt 0) { $name.Substring(0, 1).ToUpperInvariant() } else { 'G' }
    }
}

function Get-GamesLibrary {
    param([switch]$AutoSyncMissing)
    $baseList = @(Get-GamesLibraryCore -AutoSyncMissing:$AutoSyncMissing)
    $settings = Get-HubSettings
    if (-not ($settings.DirectScanSteam -or $settings.DirectScanEpic -or $settings.DirectScanDiskE)) {
        return $baseList
    }

    $seenNames   = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $seenFolders = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $seenExes    = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $merged      = New-Object 'System.Collections.Generic.List[object]'

    foreach ($g in $baseList) {
        $merged.Add($g)
        $nk = Get-NormalizedGameKey -Text ([string]$g.Name)
        if ($nk) { [void]$seenNames.Add($nk) }
        if ($g.FolderPath) { [void]$seenFolders.Add(([string]$g.FolderPath).TrimEnd('\')) }
        if ($g.ShortcutPath -and ([string]$g.ShortcutPath) -match '\.exe$') { [void]$seenExes.Add([string]$g.ShortcutPath) }
    }

    $favSet = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($f in @(Get-GameFavorites)) { if ($f) { [void]$favSet.Add([string]$f) } }

    $customMap = Get-CustomAssetsMap

    $rawDirect = @(Get-DirectScannedRawEntries -Settings $settings -SeenNames $seenNames -SeenFolders $seenFolders)
    foreach ($entry in $rawDirect) {
        if ([string]$entry.Name -match '(?i)(4K\s*HDR\s*Video\s*Pack|Dedicated\s*Server|Original\s*Soundtrack|\bArtbook\b)') { continue }
        $nk = Get-NormalizedGameKey -Text ([string]$entry.Name)
        $nf = if ($entry.FolderPath) { ([string]$entry.FolderPath).TrimEnd('\') } else { '' }
        $ne = if ($entry.ExePath) { [string]$entry.ExePath } else { '' }

        if ($nk -and $seenNames.Contains($nk)) { continue }
        if ($nf -and $seenFolders.Contains($nf)) { continue }
        if ($ne -and $seenExes.Contains($ne)) { continue }

        if ($nk) { [void]$seenNames.Add($nk) }
        if ($nf) { [void]$seenFolders.Add($nf) }
        if ($ne) { [void]$seenExes.Add($ne) }

        $vm = Build-DirectScannedGameVM -RawEntry $entry -FavoritesSet $favSet -CustomMap $customMap
        $merged.Add($vm)
    }

    $sorted = @($merged.ToArray() | Sort-Object Name)
    return $sorted
}

if (-not ([System.Management.Automation.PSTypeName]'DiscordRpcIpcV1').Type) {
    $rpcCs = @(
        'using System;',
        'using System.IO;',
        'using System.IO.Pipes;',
        'using System.Text;',
        'using System.Threading;',
        'using System.Diagnostics;',
        'public static class DiscordRpcIpcV1 {',
        '    private static readonly object _lock = new object();',
        '    private static NamedPipeClientStream _pipe = null;',
        '    private static string _connectedClientId = "";',
        '    private static string EscapeJson(string s) {',
        '        if (string.IsNullOrEmpty(s)) return "";',
        '        return s.Replace("\\", "\\\\").Replace("\"", "\\\"").Replace("\r", " ").Replace("\n", " ");',
        '    }',
        '    private static void SendFrame(NamedPipeClientStream pipe, int opcode, string json) {',
        '        byte[] payload = Encoding.UTF8.GetBytes(json);',
        '        byte[] header = new byte[8];',
        '        Buffer.BlockCopy(BitConverter.GetBytes(opcode), 0, header, 0, 4);',
        '        Buffer.BlockCopy(BitConverter.GetBytes(payload.Length), 0, header, 4, 4);',
        '        pipe.Write(header, 0, 8);',
        '        pipe.Write(payload, 0, payload.Length);',
        '        pipe.Flush();',
        '    }',
        '    private static bool EnsureConnected(string clientId) {',
        '        if (string.IsNullOrWhiteSpace(clientId)) return false;',
        '        if (_pipe != null && _pipe.IsConnected && _connectedClientId == clientId) return true;',
        '        DisconnectInternal();',
        '        for (int i = 0; i < 10; i++) {',
        '            NamedPipeClientStream p = null;',
        '            try {',
        '                p = new NamedPipeClientStream(".", "discord-ipc-" + i, PipeDirection.InOut);',
        '                p.Connect(120);',
        '                string hs = "{\"v\":1,\"client_id\":\"" + EscapeJson(clientId) + "\"}";',
        '                SendFrame(p, 0, hs);',
        '                _pipe = p;',
        '                _connectedClientId = clientId;',
        '                return true;',
        '            } catch {',
        '                if (p != null) { try { p.Dispose(); } catch {} }',
        '            }',
        '        }',
        '        return false;',
        '    }',
        '    private static void DisconnectInternal() {',
        '        if (_pipe != null) {',
        '            try { _pipe.Dispose(); } catch {}',
        '            _pipe = null;',
        '            _connectedClientId = "";',
        '        }',
        '    }',
        '    public static void SetActivityAsync(string clientId, string details, string state, long startUnix) {',
        '        ThreadPool.QueueUserWorkItem(_ => {',
        '            lock (_lock) {',
        '                try {',
        '                    if (!EnsureConnected(clientId)) return;',
        '                    int pid = Process.GetCurrentProcess().Id;',
        '                    string nonce = Guid.NewGuid().ToString();',
        '                    string ts = startUnix > 0 ? ",\"timestamps\":{\"start\":" + startUnix + "}" : "";',
        '                    string json = "{\"cmd\":\"SET_ACTIVITY\",\"args\":{\"pid\":" + pid + ",\"activity\":{\"details\":\"" + EscapeJson(details) + "\",\"state\":\"" + EscapeJson(state) + "\"" + ts + "}},\"nonce\":\"" + nonce + "\"}";',
        '                    SendFrame(_pipe, 1, json);',
        '                } catch { DisconnectInternal(); }',
        '            }',
        '        });',
        '    }',
        '    public static void ClearAsync() {',
        '        ThreadPool.QueueUserWorkItem(_ => {',
        '            lock (_lock) {',
        '                try {',
        '                    if (_pipe != null && _pipe.IsConnected) {',
        '                        int pid = Process.GetCurrentProcess().Id;',
        '                        string json = "{\"cmd\":\"SET_ACTIVITY\",\"args\":{\"pid\":" + pid + ",\"activity\":null},\"nonce\":\"" + Guid.NewGuid().ToString() + "\"}";',
        '                        SendFrame(_pipe, 1, json);',
        '                    }',
        '                } catch {}',
        '                DisconnectInternal();',
        '            }',
        '        });',
        '    }',
        '}'
    ) -join "`r`n"
    Add-Type -TypeDefinition $rpcCs
}

function Update-DiscordPresence {
    param(
        [string]$Details,
        [string]$State = 'Via GameHub',
        [switch]$WithTimestamp
    )
    try {
        $cfg = Get-HubSettings
        if (-not $cfg.DiscordRpcEnabled) { return }
        $cid = [string]$cfg.DiscordClientId
        if ([string]::IsNullOrWhiteSpace($cid)) { return }
        $unix = if ($WithTimestamp) { [long][DateTimeOffset]::UtcNow.ToUnixTimeSeconds() } else { 0 }
        [DiscordRpcIpcV1]::SetActivityAsync($cid, $Details, $State, $unix)
    } catch {}
}

function Clear-DiscordPresence {
    try { [DiscordRpcIpcV1]::ClearAsync() } catch {}
}

function Convert-SteamNewsMarkup {
    param([string]$RawText)
    if ([string]::IsNullOrWhiteSpace($RawText)) { return '' }
    $t = $RawText
    $t = [regex]::Replace($t, '\{STEAM_CLAN_IMAGE\}[^\s\]\)]+', '')
    $t = [regex]::Replace($t, '\[img\].*?\[/img\]', '', 'IgnoreCase,Singleline')
    $t = [regex]::Replace($t, '\[url=([^\]]+)\](.*?)\[/url\]', '$2', 'IgnoreCase,Singleline')
    $t = [regex]::Replace($t, '\[/?[a-z0-9\*]+(?:=[^\]]*)?\]', '', 'IgnoreCase')
    $t = [regex]::Replace($t, '<[^>]+>', ' ')
    $t = [System.Net.WebUtility]::HtmlDecode($t)
    $t = [regex]::Replace($t, '[ \t]+', ' ')
    $t = [regex]::Replace($t, '(\r?\n\s*){3,}', "`r`n`r`n")
    return $t.Trim()
}

function Resolve-SteamAppIdForGame {
    param($GameItem)
    if ($null -eq $GameItem) { return '' }
    $directId = [string](Get-SafeProp $GameItem 'SteamAppId')
    if ($directId -match '^\d+$') { return $directId }

    $sc = [string](Get-SafeProp $GameItem 'ShortcutPath')
    if ($sc -match 'steam://rungameid/(\d+)') { return $Matches[1] }

    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $q = [System.Uri]::EscapeDataString([string]$GameItem.Name)
        $url = "https://store.steampowered.com/api/storesearch/?term=$q&l=french&cc=FR"
        $resp = Invoke-RestMethod -Uri $url -TimeoutSec 8 -Headers @{ 'User-Agent' = 'GameHub/1.0' }
        if ($resp -and $resp.items -and $resp.items.Count -gt 0) {
            return ([string]$resp.items[0].id)
        }
    } catch {}
    return ''
}

function Get-SteamGameNews {
    param($GameItem, [int]$Count = 3)
    $appId = Resolve-SteamAppIdForGame -GameItem $GameItem
    if ([string]::IsNullOrWhiteSpace($appId)) {
        return [PSCustomObject]@{ Success = $false; AppId = ''; Items = @(); Message = "Aucun identifiant Steam trouvé pour « $($GameItem.Name) »." }
    }

    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $url = "https://api.steampowered.com/ISteamNews/GetNewsForApp/v2/?appid=$appId&count=$($Count + 2)&maxlength=420&format=json"
        $resp = Invoke-RestMethod -Uri $url -TimeoutSec 10 -Headers @{ 'User-Agent' = 'GameHub/1.0' }
        $rawItems = @($resp.appnews.newsitems)
        if ($rawItems.Count -eq 0) {
            return [PSCustomObject]@{ Success = $false; AppId = $appId; Items = @(); Message = 'Aucune actualité récente trouvée sur Steam.' }
        }

        $out = New-Object 'System.Collections.Generic.List[object]'
        foreach ($ni in ($rawItems | Select-Object -First $Count)) {
            $dt = [DateTimeOffset]::FromUnixTimeSeconds([long]$ni.date).ToLocalTime().ToString('dd/MM/yyyy')
            $cleanBody = Convert-SteamNewsMarkup -RawText ([string]$ni.contents)
            if ($cleanBody.Length -gt 380) { $cleanBody = $cleanBody.Substring(0, 380).TrimEnd() + '…' }
            $out.Add([PSCustomObject]@{
                Title   = [string]$ni.title
                Date    = $dt
                Feed    = [string]$ni.feedlabel
                Summary = if ($cleanBody) { $cleanBody } else { 'Ouvre l''article complet pour voir le détail du patch.' }
                Url     = [string]$ni.url
            })
        }
        return [PSCustomObject]@{ Success = $true; AppId = $appId; Items = $out.ToArray(); Message = '' }
    } catch {
        return [PSCustomObject]@{ Success = $false; AppId = $appId; Items = @(); Message = "Erreur Steam News : $($_.Exception.Message)" }
    }
}

function Get-CustomGameHeroZoom {
    param([string]$GameName)
    if ([string]::IsNullOrWhiteSpace($GameName)) { return 1.0 }
    $path = Join-Path $script:DataDir 'custom_assets.json'
    if (-not (Test-Path -LiteralPath $path)) { return 1.0 }
    try {
        $obj = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($null -ne $obj -and $obj.PSObject.Properties[$GameName]) {
            $entry = $obj.$GameName
            if ($entry -and $entry.PSObject.Properties['HeroZoom'] -and $null -ne $entry.HeroZoom) {
                return [math]::Max(1.0, [math]::Min(2.5, [double]$entry.HeroZoom))
            }
        }
    } catch {}
    return 1.0
}

function Save-CustomGameHeroZoom {
    param([string]$GameName, [double]$HeroZoom = 1.0)
    if ([string]::IsNullOrWhiteSpace($GameName)) { return }
    $clamped = [math]::Round([math]::Max(1.0, [math]::Min(2.5, $HeroZoom)), 3)
    $path = Join-Path $script:DataDir 'custom_assets.json'
    New-Item -ItemType Directory -Path $script:DataDir -Force | Out-Null
    $map = @{}
    if (Test-Path -LiteralPath $path) {
        try {
            $obj = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($null -ne $obj) {
                foreach ($p in $obj.PSObject.Properties) { $map[$p.Name] = $p.Value }
            }
        } catch {}
    }
    if (-not $map.ContainsKey($GameName) -or $null -eq $map[$GameName]) {
        $map[$GameName] = [PSCustomObject]@{ HeroZoom = $clamped }
    } else {
        Add-Member -InputObject $map[$GameName] -NotePropertyName HeroZoom -NotePropertyValue $clamped -Force
    }
    $json = ConvertTo-Json -InputObject $map -Depth 5
    [IO.File]::WriteAllText($path, $json, [Text.UTF8Encoding]::new($false))
}

$script:HubVersion = '1.0.0'

function Get-RecommendedEmulators {
    return @(
        [PSCustomObject]@{ Id = 'retroarch'; Name = 'RetroArch'; Console = 'Multi-consoles (GBA, SNES, PS1, N64...)'; Extensions = '.gba,.gbc,.gb,.sfc,.smc,.nes,.n64,.z64,.chd,.cue,.bin,.nds'; DefaultArgs = '-f "{ROM}"'; DownloadUrl = 'https://www.retroarch.com/?page=platforms'; Desc = 'Tout-en-un pour tout le rétro 8/16/32 bits' },
        [PSCustomObject]@{ Id = 'ppsspp';    Name = 'PPSSPP';    Console = 'PlayStation Portable (PSP)';              Extensions = '.iso,.cso,.pbp';                                                 DefaultArgs = '--fullscreen "{ROM}"'; DownloadUrl = 'https://www.ppsspp.org/download/'; Desc = 'Ultra simple, plug-and-play en HD' },
        [PSCustomObject]@{ Id = 'dolphin';   Name = 'Dolphin';   Console = 'GameCube / Wii';                          Extensions = '.rvz,.iso,.gcm,.wbfs,.ciso';                                     DefaultArgs = '-b -e "{ROM}"'; DownloadUrl = 'https://dolphin-emu.org/download/'; Desc = 'Référence GameCube & Wii en 4K' },
        [PSCustomObject]@{ Id = 'pcsx2';     Name = 'PCSX2';     Console = 'PlayStation 2 (PS2)';                     Extensions = '.chd,.iso,.gz,.cso';                                             DefaultArgs = '-batch -fullscreen "{ROM}"'; DownloadUrl = 'https://pcsx2.net/downloads/'; Desc = 'Émulateur PS2 moderne (Qt)' },
        [PSCustomObject]@{ Id = 'ryujinx';   Name = 'Ryujinx';   Console = 'Nintendo Switch';                         Extensions = '.nsp,.xci';                                                      DefaultArgs = '-f "{ROM}"'; DownloadUrl = 'https://github.com/Ryubing/Ryujinx/releases'; Desc = 'Émulateur Switch stable et rapide' }
    )
}

function Get-EmulatorsConfig {
    $path = Join-Path $script:DataDir 'emulators.json'
    if (-not (Test-Path -LiteralPath $path)) { return @() }
    try {
        $obj = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($null -eq $obj) { return @() }
        return @($obj)
    } catch { return @() }
}

function Save-EmulatorsConfig {
    param([object[]]$Profiles)
    $path = Join-Path $script:DataDir 'emulators.json'
    New-Item -ItemType Directory -Path $script:DataDir -Force | Out-Null
    $arr = if ($null -eq $Profiles) { @() } else { @($Profiles) }
    $json = ConvertTo-Json -InputObject $arr -Depth 4
    if ([string]::IsNullOrWhiteSpace($json)) { $json = '[]' }
    if ($arr.Count -eq 1 -and -not $json.TrimStart().StartsWith('[')) { $json = "[$json]" }
    [IO.File]::WriteAllText($path, $json, [Text.UTF8Encoding]::new($false))
}

function Upsert-EmulatorProfile {
    param(
        [string]$Id,
        [string]$Name,
        [string]$Console,
        [string]$ExePath,
        [string]$RomsDir,
        [string]$Extensions,
        [string]$ArgsTemplate
    )
    $list = New-Object 'System.Collections.Generic.List[object]'
    $updated = $false
    $existingList = @(Get-EmulatorsConfig)
    for ($i = 0; $i -lt $existingList.Count; $i++) {
        $p = $existingList[$i]
        if ($p.Id -eq $Id) {
            $list.Add([PSCustomObject]@{
                Id           = $Id
                Name         = $Name
                Console      = $Console
                ExePath      = $ExePath
                RomsDir      = $RomsDir
                Extensions   = $Extensions
                ArgsTemplate = $ArgsTemplate
            })
            $updated = $true
        } else {
            $list.Add($p)
        }
    }
    if (-not $updated) {
        $list.Add([PSCustomObject]@{
            Id           = if ([string]::IsNullOrWhiteSpace($Id)) { [Guid]::NewGuid().ToString('N').Substring(0, 8) } else { $Id }
            Name         = $Name
            Console      = $Console
            ExePath      = $ExePath
            RomsDir      = $RomsDir
            Extensions   = $Extensions
            ArgsTemplate = $ArgsTemplate
        })
    }
    Save-EmulatorsConfig -Profiles $list.ToArray()
}

function Remove-EmulatorProfile {
    param([string]$Id)
    $kept = New-Object 'System.Collections.Generic.List[object]'
    $all = @(Get-EmulatorsConfig)
    for ($i = 0; $i -lt $all.Count; $i++) {
        if ($all[$i].Id -ne $Id) { $kept.Add($all[$i]) }
    }
    Save-EmulatorsConfig -Profiles $kept.ToArray()
}

function Clean-RomTitle {
    param([string]$FileNameWithoutExt)
    if ([string]::IsNullOrWhiteSpace($FileNameWithoutExt)) { return '' }
    $t = $FileNameWithoutExt
    $t = [regex]::Replace($t, '\s*[\(\[][^\)\]]*[\)\]]', '')
    $t = $t.Replace('_', ' ').Replace('.', ' ')
    $t = [regex]::Replace($t, '\s{2,}', ' ')
    return $t.Trim()
}

function Get-EmulatedRomRawEntries {
    $results = New-Object 'System.Collections.Generic.List[object]'
    $emus = @(Get-EmulatorsConfig)
    for ($ei = 0; $ei -lt $emus.Count; $ei++) {
        $emu = $emus[$ei]
        if ([string]::IsNullOrWhiteSpace($emu.ExePath) -or -not (Test-Path -LiteralPath $emu.ExePath)) { continue }
        if ([string]::IsNullOrWhiteSpace($emu.RomsDir) -or -not (Test-Path -LiteralPath $emu.RomsDir)) { continue }

        $rawExts = ([string]$emu.Extensions) -split '[,;\s]+'
        $exts = New-Object 'System.Collections.Generic.List[string]'
        for ($xi = 0; $xi -lt $rawExts.Count; $xi++) {
            $ex = $rawExts[$xi].Trim().ToLowerInvariant()
            if ($ex -ne '') { $exts.Add($ex) }
        }
        if ($exts.Count -eq 0) { continue }

        $files = @(Get-ChildItem -LiteralPath $emu.RomsDir -File -ErrorAction SilentlyContinue)
        for ($fi = 0; $fi -lt $files.Count; $fi++) {
            $f = $files[$fi]
            if (-not $exts.Contains($f.Extension.ToLowerInvariant())) { continue }
            $cleanTitle = Clean-RomTitle -FileNameWithoutExt ([IO.Path]::GetFileNameWithoutExtension($f.Name))
            if ([string]::IsNullOrWhiteSpace($cleanTitle)) { continue }

            $tpl = if ([string]::IsNullOrWhiteSpace($emu.ArgsTemplate)) { '"{ROM}"' } else { [string]$emu.ArgsTemplate }
            $finalArgs = $tpl.Replace('{ROM}', $f.FullName)

            $results.Add([PSCustomObject]@{
                Name            = $cleanTitle
                PlatformDisplay = "Ému • $($emu.Name)"
                ShortcutPath    = $emu.ExePath
                Arguments       = $finalArgs
                FolderPath      = $emu.RomsDir
                ExePath         = $emu.ExePath
                SteamAppId      = ''
                HeroHint        = ''
                CardHint        = ''
                LogoHint        = ''
            })
        }
    }
    return $results.ToArray()
}

if ((Test-Path Function:\Get-GamesLibrary) -and (-not ((Get-Item Function:\Get-GamesLibrary).ScriptBlock.ToString().Contains('Get-GamesLibraryPreEmu')))) {
    Copy-Item Function:\Get-GamesLibrary Function:\Get-GamesLibraryPreEmu -Force
}

function Get-GamesLibrary {
    param([switch]$AutoSyncMissing)
    $baseList = @(Get-GamesLibraryPreEmu -AutoSyncMissing:$AutoSyncMissing)
    $roms = @(Get-EmulatedRomRawEntries)
    if ($roms.Count -eq 0) { return $baseList }

    $merged = New-Object 'System.Collections.Generic.List[object]'
    $seenNames = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    for ($bi = 0; $bi -lt $baseList.Count; $bi++) {
        $g = $baseList[$bi]
        $merged.Add($g)
        $nk = Get-NormalizedGameKey -Text ([string]$g.Name)
        if ($nk) { [void]$seenNames.Add($nk) }
    }

    $favSet = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $favs = @(Get-GameFavorites)
    for ($fi = 0; $fi -lt $favs.Count; $fi++) {
        if ($favs[$fi]) { [void]$favSet.Add([string]$favs[$fi]) }
    }

    $customMap = Get-CustomAssetsMap

    for ($ri = 0; $ri -lt $roms.Count; $ri++) {
        $rom = $roms[$ri]
        $nk = Get-NormalizedGameKey -Text ([string]$rom.Name)
        if ($nk -and $seenNames.Contains($nk)) { continue }
        if ($nk) { [void]$seenNames.Add($nk) }

        $vm = Build-DirectScannedGameVM -RawEntry $rom -FavoritesSet $favSet -CustomMap $customMap
        $vm.Arguments = [string]$rom.Arguments
        $merged.Add($vm)
    }

    return @($merged.ToArray() | Sort-Object Name)
}

function Get-RemoteRomCatalog {
    param([string]$CatalogUrl)
    if ([string]::IsNullOrWhiteSpace($CatalogUrl)) {
        return [PSCustomObject]@{ Success = $false; Items = @(); Message = 'Configure l''URL de ton fichier catalog.json ci-dessus.' }
    }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $resp = Invoke-RestMethod -Uri $CatalogUrl -TimeoutSec 12 -Headers @{ 'User-Agent' = 'GameHub/1.0' }
        $items = if ($resp -is [System.Array]) { $resp } elseif ($resp.items) { @($resp.items) } else { @($resp) }
        return [PSCustomObject]@{ Success = $true; Items = $items; Message = "$($items.Count) jeu(x) disponible(s) dans le catalogue." }
    } catch {
        return [PSCustomObject]@{ Success = $false; Items = @(); Message = "Impossible de charger le catalogue : $($_.Exception.Message)" }
    }
}

function Compare-SemVer {
    param([string]$Current, [string]$Remote)
    try {
        $v1 = [Version](($Current -replace '[^0-9\.]', '').Trim('.'))
        $v2 = [Version](($Remote  -replace '[^0-9\.]', '').Trim('.'))
        return $v2.CompareTo($v1)
    } catch {
        return [string]::Compare($Remote, $Current, $true)
    }
}

function Check-HubUpdate {
    param([string]$ManifestUrl = '')
    if ([string]::IsNullOrWhiteSpace($ManifestUrl)) {
        $cfg = Get-HubSettings
        $ManifestUrl = [string]$cfg.UpdateManifestUrl
    }
    if ([string]::IsNullOrWhiteSpace($ManifestUrl)) {
        $ManifestUrl = 'https://github.com/Katsun1236/GameHub/releases/latest/download/manifest.json'
    }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $m = Invoke-RestMethod -Uri $ManifestUrl -TimeoutSec 10 -Headers @{ 'User-Agent' = 'GameHub/1.0' }
        $remVer = [string]$m.version
        $isNewer = (Compare-SemVer -Current $script:HubVersion -Remote $remVer) -gt 0
        $notes = if ($m.notes -is [System.Array]) {
            $nLines = New-Object 'System.Collections.Generic.List[string]'
            for ($ni = 0; $ni -lt $m.notes.Count; $ni++) { $nLines.Add("• $($m.notes[$ni])") }
            $nLines -join "`r`n"
        } else { [string]$m.notes }
        return [PSCustomObject]@{
            HasUpdate      = $isNewer
            Checked        = $true
            CurrentVersion = $script:HubVersion
            RemoteVersion  = $remVer
            ReleaseDate    = [string]$m.date
            DownloadUrl    = [string]$m.downloadUrl
            Notes          = if ($notes) { $notes } else { 'Améliorations et correctifs.' }
            Message        = if ($isNewer) { "Nouvelle version v$remVer disponible !" } else { "GameHub est à jour (v$($script:HubVersion))." }
        }
    } catch {
        return [PSCustomObject]@{ HasUpdate = $false; Checked = $false; CurrentVersion = $script:HubVersion; Message = "Vérification impossible : $($_.Exception.Message)" }
    }
}

function Invoke-HubSelfUpdate {
    param([string]$DownloadUrl, [string]$AppRoot)
    if ([string]::IsNullOrWhiteSpace($DownloadUrl)) {
        return [PSCustomObject]@{ Success = $false; Message = 'Lien de téléchargement manquant dans manifest.json.' }
    }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $tmpDir = Join-Path $env:TEMP ("GameHub_Update_" + [DateTime]::UtcNow.Ticks)
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null

        $isZip = ($DownloadUrl -match '\.zip(\?|$)')
        $isSetup = ($DownloadUrl -match 'Setup\.exe(\?|$)')
        $dlFile = Join-Path $tmpDir $(if ($isZip) { 'update.zip' } elseif ($isSetup) { 'GameHub-Setup.exe' } else { 'GameHub.exe' })
        [void](Invoke-FastDownload -Url $DownloadUrl -OutFile $dlFile -Connections 8 -TimeoutSec 120)

        $targetExe = Join-Path $AppRoot 'GameHub.exe'
        if (-not (Test-Path -LiteralPath $targetExe)) {
            $distExe = Join-Path $AppRoot 'dist\GameHub.exe'
            if (Test-Path -LiteralPath $distExe) { $targetExe = $distExe }
        }
        $targetDir = Split-Path -Parent $targetExe

        if ($isSetup) {
            Start-Process -FilePath $dlFile
            return [PSCustomObject]@{ Success = $true; Message = 'Installateur de mise à jour lancé...' }
        }

        $batPath = Join-Path $tmpDir 'apply_update.bat'
        if ($isZip) {
            $extDir = Join-Path $tmpDir 'extracted'
            [System.IO.Compression.ZipFile]::ExtractToDirectory($dlFile, $extDir)
            $srcRoot = if (Test-Path -LiteralPath (Join-Path $extDir 'GameHub')) { Join-Path $extDir 'GameHub' } else { $extDir }
            $bat = @(
                '@echo off',
                'timeout /t 2 /nobreak >nul',
                "robocopy `"$srcRoot`" `"$targetDir`" /E /XD data /NFL /NDL /NJH /NJS >nul",
                "start `"`" `"$targetExe`"",
                "rmdir /s /q `"$tmpDir`""
            ) -join "`r`n"
        } else {
            $bat = @(
                '@echo off',
                'timeout /t 2 /nobreak >nul',
                "copy /y `"$dlFile`" `"$targetExe`" >nul",
                "start `"`" `"$targetExe`"",
                "rmdir /s /q `"$tmpDir`""
            ) -join "`r`n"
        }
        [IO.File]::WriteAllText($batPath, $bat, [Text.Encoding]::Default)
        Start-Process -FilePath 'cmd.exe' -ArgumentList "/c `"$batPath`"" -WindowStyle Hidden
        return [PSCustomObject]@{ Success = $true; Message = 'Mise à jour téléchargée. Redémarrage de GameHub...' }
    } catch {
        return [PSCustomObject]@{ Success = $false; Message = "Erreur de mise à jour : $($_.Exception.Message)" }
    }
}

function Find-InstalledSoftwareExe {
    param(
        [string]$AppsRoot = 'E:\Logiciel',
        [string]$FolderName = '',
        [string[]]$CandidateExes = @(),
        [string[]]$DisplayPatterns = @()
    )

    if (-not [string]::IsNullOrWhiteSpace($AppsRoot) -and -not [string]::IsNullOrWhiteSpace($FolderName)) {
        $customDir = Join-Path $AppsRoot $FolderName
        if (Test-Path -LiteralPath $customDir) {
            foreach ($cand in $CandidateExes) {
                if ([string]::IsNullOrWhiteSpace($cand)) { continue }
                $leaf = Split-Path -Leaf $cand
                $direct = Join-Path $customDir $leaf
                if (Test-Path -LiteralPath $direct) { return $direct }
            }
            $foundInCustom = Get-ChildItem -LiteralPath $customDir -Filter '*.exe' -Recurse -Depth 2 -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -notmatch 'unins|update|setup|helper|crash' } |
                Select-Object -First 1
            if ($foundInCustom) { return $foundInCustom.FullName }
        }
    }

    foreach ($cand in $CandidateExes) {
        if ([string]::IsNullOrWhiteSpace($cand)) { continue }
        $expanded = [Environment]::ExpandEnvironmentVariables($cand)
        if ($expanded -match '\*') {
            $hit = Get-Item -Path $expanded -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($hit) { return $hit.FullName }
        } elseif (Test-Path -LiteralPath $expanded) {
            return $expanded
        }
    }

    if ($DisplayPatterns -and $DisplayPatterns.Count -gt 0) {
        $regRoots = @(
            'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
        )
        $entries = Get-ItemProperty -Path $regRoots -ErrorAction SilentlyContinue
        foreach ($entry in $entries) {
            $disp = [string]$entry.DisplayName
            if ([string]::IsNullOrWhiteSpace($disp)) { continue }
            $matched = $false
            foreach ($pat in $DisplayPatterns) {
                if ($disp -like "*$pat*") { $matched = $true; break }
            }
            if (-not $matched) { continue }

            $icon = ([string]$entry.DisplayIcon) -replace ',\d+$', '' -replace '"', ''
            if (-not [string]::IsNullOrWhiteSpace($icon) -and $icon.EndsWith('.exe', [System.StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $icon)) {
                return $icon
            }
            $loc = ([string]$entry.InstallLocation) -replace '"', ''
            if (-not [string]::IsNullOrWhiteSpace($loc) -and (Test-Path -LiteralPath $loc)) {
                $exe = Get-ChildItem -LiteralPath $loc -Filter '*.exe' -Depth 1 -ErrorAction SilentlyContinue |
                    Where-Object { $_.Name -notmatch 'unins|update|setup|helper|crash' } |
                    Select-Object -First 1
                if ($exe) { return $exe.FullName }
            }
            return '__REGISTERED__'
        }
    }
    return ''
}

function Get-SoftwareCatalog {
    param(
        [string]$AppsRoot = 'E:\Logiciel',
        [switch]$InstalledOnly
    )

    $defs = @(
        @{ Name = 'Discord'; Category = 'Communication'; Description = 'Chat vocal, vidéo et serveurs de communauté pour le gaming.'; WingetId = 'Discord.Discord'; FolderName = 'Discord'; IconGlyph = '💬'; AccentColor = '#5865F2'; CandidateExes = @('%LOCALAPPDATA%\Discord\app-*\Discord.exe', '%LOCALAPPDATA%\Discord\Update.exe'); LaunchArgs = ''; DisplayPatterns = @('Discord') },
        @{ Name = 'Telegram'; Category = 'Communication'; Description = 'Messagerie rapide, légère et synchronisée sur tous vos appareils.'; WingetId = 'Telegram.TelegramDesktop'; FolderName = 'Telegram'; IconGlyph = '✈'; AccentColor = '#26A5E4'; CandidateExes = @('%APPDATA%\Telegram Desktop\Telegram.exe', '%ProgramFiles%\Telegram Desktop\Telegram.exe'); LaunchArgs = ''; DisplayPatterns = @('Telegram Desktop') },
        @{ Name = 'WhatsApp'; Category = 'Communication'; Description = 'Application bureau officielle pour messages et appels WhatsApp.'; WingetId = '9NKSQGP7F2NH'; FolderName = 'WhatsApp'; IconGlyph = '📱'; AccentColor = '#25D366'; CandidateExes = @(); LaunchArgs = ''; DisplayPatterns = @('WhatsApp') },

        @{ Name = 'Opera'; Category = 'Navigateurs'; Description = 'Navigateur rapide avec VPN gratuit intégré et bloqueur de pub.'; WingetId = 'Opera.Opera'; FolderName = 'Opera'; IconGlyph = '🌐'; AccentColor = '#FF1B2D'; CandidateExes = @('%LOCALAPPDATA%\Programs\Opera\opera.exe', '%ProgramFiles%\Opera\opera.exe'); LaunchArgs = ''; DisplayPatterns = @('Opera Stable', 'Opera Browser') },
        @{ Name = 'Opera GX'; Category = 'Navigateurs'; Description = 'Navigateur conçu pour les joueurs avec limiteur CPU/RAM.'; WingetId = 'Opera.OperaGX'; FolderName = 'Opera GX'; IconGlyph = '🎮'; AccentColor = '#FA1E4E'; CandidateExes = @('%LOCALAPPDATA%\Programs\Opera GX\opera.exe', '%ProgramFiles%\Opera GX\opera.exe'); LaunchArgs = ''; DisplayPatterns = @('Opera GX') },
        @{ Name = 'Google Chrome'; Category = 'Navigateurs'; Description = 'Navigateur web rapide et écosystème complet d''extensions.'; WingetId = 'Google.Chrome'; FolderName = 'Google Chrome'; IconGlyph = '🌍'; AccentColor = '#4285F4'; CandidateExes = @('%ProgramFiles%\Google\Chrome\Application\chrome.exe', '%ProgramFiles(x86)%\Google\Chrome\Application\chrome.exe', '%LOCALAPPDATA%\Google\Chrome\Application\chrome.exe'); LaunchArgs = ''; DisplayPatterns = @('Google Chrome') },
        @{ Name = 'Mozilla Firefox'; Category = 'Navigateurs'; Description = 'Navigateur libre axé sur la vie privée et la personnalisation.'; WingetId = 'Mozilla.Firefox'; FolderName = 'Firefox'; IconGlyph = '🦊'; AccentColor = '#FF7139'; CandidateExes = @('%ProgramFiles%\Mozilla Firefox\firefox.exe', '%ProgramFiles(x86)%\Mozilla Firefox\firefox.exe'); LaunchArgs = ''; DisplayPatterns = @('Mozilla Firefox') },
        @{ Name = 'Brave'; Category = 'Navigateurs'; Description = 'Navigateur rapide bloquant traqueurs et publicités par défaut.'; WingetId = 'Brave.Brave'; FolderName = 'Brave'; IconGlyph = '🦁'; AccentColor = '#FB542B'; CandidateExes = @('%ProgramFiles%\BraveSoftware\Brave-Browser\Application\brave.exe', '%LOCALAPPDATA%\BraveSoftware\Brave-Browser\Application\brave.exe'); LaunchArgs = ''; DisplayPatterns = @('Brave') },

        @{ Name = 'Adobe Premiere Pro'; Category = 'Création'; Description = 'Montage vidéo professionnel Adobe.'; WingetId = 'Adobe.CreativeCloud'; FolderName = 'Adobe\Adobe Premiere Pro'; IconGlyph = '🎞'; AccentColor = '#9999FF'; CandidateExes = @('E:\Logiciel\Adobe\Adobe Premiere Pro*\Adobe Premiere Pro.exe', '%ProgramFiles%\Adobe\Adobe Premiere Pro*\Adobe Premiere Pro.exe'); LaunchArgs = ''; DisplayPatterns = @('Adobe Premiere Pro') },
        @{ Name = 'Adobe Creative Cloud'; Category = 'Création'; Description = 'Hub Adobe pour installer Premiere Pro, Photoshop, After Effects...'; WingetId = 'Adobe.CreativeCloud'; FolderName = 'Adobe'; IconGlyph = '🎬'; AccentColor = '#DA1F26'; CandidateExes = @('%ProgramFiles%\Adobe\Adobe Creative Cloud\ACC\Creative Cloud.exe', '%ProgramFiles(x86)%\Adobe\Adobe Creative Cloud\ACC\Creative Cloud.exe', 'E:\Logiciel\Adobe\Creative Cloud.exe'); LaunchArgs = ''; DisplayPatterns = @('Adobe Creative Cloud') },
        @{ Name = 'OBS Studio'; Category = 'Création'; Description = 'Capture vidéo haute performance et streaming en direct.'; WingetId = 'OBSProject.OBSStudio'; FolderName = 'OBS Studio'; IconGlyph = '🎥'; AccentColor = '#302E31'; CandidateExes = @('%ProgramFiles%\obs-studio\bin\64bit\obs64.exe'); LaunchArgs = ''; DisplayPatterns = @('OBS Studio') },
        @{ Name = 'Blender'; Category = 'Création'; Description = 'Suite complète de modélisation 3D, animation et rendu.'; WingetId = 'BlenderFoundation.Blender'; FolderName = 'Blender'; IconGlyph = '🧊'; AccentColor = '#EA7600'; CandidateExes = @('%ProgramFiles%\Blender Foundation\Blender*\blender.exe'); LaunchArgs = ''; DisplayPatterns = @('Blender') },
        @{ Name = 'Audacity'; Category = 'Création'; Description = 'Éditeur et enregistreur audio multipiste gratuit.'; WingetId = 'Audacity.Audacity'; FolderName = 'Audacity'; IconGlyph = '🎙'; AccentColor = '#0055A4'; CandidateExes = @('%ProgramFiles%\Audacity\Audacity.exe', '%ProgramFiles(x86)%\Audacity\Audacity.exe'); LaunchArgs = ''; DisplayPatterns = @('Audacity') },
        @{ Name = 'GIMP'; Category = 'Création'; Description = 'Retouche photo et création graphique libre et puissante.'; WingetId = 'GIMP.GIMP.3'; FolderName = 'GIMP'; IconGlyph = '🎨'; AccentColor = '#735C44'; CandidateExes = @('%ProgramFiles%\GIMP 3\bin\gimp-3*.exe', '%ProgramFiles%\GIMP 2\bin\gimp-2*.exe', '%LOCALAPPDATA%\Programs\GIMP 3\bin\gimp-3*.exe'); LaunchArgs = ''; DisplayPatterns = @('GIMP') },

        @{ Name = 'Spotify'; Category = 'Média'; Description = 'Streaming musical, podcasts et playlists gaming.'; WingetId = 'Spotify.Spotify'; FolderName = 'Spotify'; IconGlyph = '🎵'; AccentColor = '#1DB954'; CandidateExes = @('%APPDATA%\Spotify\Spotify.exe'); LaunchArgs = ''; DisplayPatterns = @('Spotify') },
        @{ Name = 'VLC Media Player'; Category = 'Média'; Description = 'Lecteur multimédia universel lisant tous les formats vidéo/audio.'; WingetId = 'VideoLAN.VLC'; FolderName = 'VLC'; IconGlyph = '🎞'; AccentColor = '#FF8800'; CandidateExes = @('%ProgramFiles%\VideoLAN\VLC\vlc.exe', '%ProgramFiles(x86)%\VideoLAN\VLC\vlc.exe'); LaunchArgs = ''; DisplayPatterns = @('VLC media player') },

        @{ Name = 'Visual Studio Code'; Category = 'Outils'; Description = 'Éditeur de code moderne avec extensions et terminal intégré.'; WingetId = 'Microsoft.VisualStudioCode'; FolderName = 'VS Code'; IconGlyph = '💻'; AccentColor = '#007ACC'; CandidateExes = @('%LOCALAPPDATA%\Programs\Microsoft VS Code\Code.exe', '%ProgramFiles%\Microsoft VS Code\Code.exe'); LaunchArgs = ''; DisplayPatterns = @('Microsoft Visual Studio Code') },
        @{ Name = '7-Zip'; Category = 'Outils'; Description = 'Archiveur ultra-rapide pour .7z, .zip, .rar et .iso.'; WingetId = '7zip.7zip'; FolderName = '7-Zip'; IconGlyph = '📦'; AccentColor = '#4B5563'; CandidateExes = @('%ProgramFiles%\7-Zip\7zFM.exe', '%ProgramFiles(x86)%\7-Zip\7zFM.exe'); LaunchArgs = ''; DisplayPatterns = @('7-Zip') },
        @{ Name = 'Git'; Category = 'Outils'; Description = 'Système de contrôle de version distribué pour vos projets.'; WingetId = 'Git.Git'; FolderName = 'Git'; IconGlyph = '🔀'; AccentColor = '#F05032'; CandidateExes = @('%ProgramFiles%\Git\git-bash.exe'); LaunchArgs = ''; DisplayPatterns = @('Git') }
    )

    $results = New-Object System.Collections.Generic.List[object]
    foreach ($d in $defs) {
        $exe = Find-InstalledSoftwareExe -AppsRoot $AppsRoot -FolderName $d.FolderName -CandidateExes $d.CandidateExes -DisplayPatterns $d.DisplayPatterns
        $isInstalled = -not [string]::IsNullOrWhiteSpace($exe)
        $launchable = ($isInstalled -and $exe -ne '__REGISTERED__' -and (Test-Path -LiteralPath $exe))
        if ($InstalledOnly -and -not $launchable) { continue }

        $iconBmp = $null
        if ($launchable) {
            $iconPath = Save-GameIcon -Name "app_$($d.Name)" -SourcePath $exe
            if ($iconPath) {
                $iconBmp = New-FrozenBitmapImage -Path $iconPath -DecodePixelWidth 160
            }
        }
        $hasIcon = ($null -ne $iconBmp)
        $launchArgs = $d.LaunchArgs
        if ($d.Name -eq 'Discord' -and $exe -like '*\Update.exe') {
            $launchArgs = '--processStart Discord.exe'
        }

        $results.Add([PSCustomObject]@{
            Name                = $d.Name
            Category            = $d.Category
            Description         = $d.Description
            WingetId            = $d.WingetId
            FolderName          = $d.FolderName
            IconGlyph           = $d.IconGlyph
            AccentColor         = $d.AccentColor
            IconImage           = $iconBmp
            IconImageVisibility = if ($hasIcon) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
            GlyphVisibility     = if ($hasIcon) { [System.Windows.Visibility]::Collapsed } else { [System.Windows.Visibility]::Visible }
            IsInstalled         = $isInstalled
            InstalledExe        = if ($launchable) { $exe } else { '' }
            LaunchArgs          = $launchArgs
            StatusText          = if ($isInstalled) { '✓ Installé' } else { 'Non installé' }
            StatusBg            = if ($isInstalled) { '#2822C55E' } else { '#1EFFFFFF' }
            StatusFg            = if ($isInstalled) { '#4ADE80' } else { '#B8AFA8' }
            ActionLabel         = if ($launchable) { '▶ Ouvrir' } elseif ($isInstalled) { '✓ Installé' } else { '⬇ Installer' }
            ActionEnabled       = (-not $isInstalled) -or $launchable
        })
    }
    return @($results.ToArray())
}

function Start-SoftwareInstall {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$WingetId,
        [string]$AppsRoot = 'E:\Logiciel',
        [string]$FolderName = ''
    )

    if ([string]::IsNullOrWhiteSpace($AppsRoot)) { $AppsRoot = Get-DefaultAppsRoot }
    if (-not (Test-Path -LiteralPath $AppsRoot)) {
        New-Item -ItemType Directory -Path $AppsRoot -Force | Out-Null
    }
    $targetDir = if ([string]::IsNullOrWhiteSpace($FolderName)) { $AppsRoot } else { Join-Path $AppsRoot $FolderName }
    if (-not (Test-Path -LiteralPath $targetDir)) {
        New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
    }

    $safeName = $Name -replace "'", "''"
    $safeId = $WingetId -replace "'", "''"
    $safeDir = $targetDir -replace "'", "''"

    $psScript = @"
`$Host.UI.RawUI.WindowTitle = 'Installation : $safeName'
Write-Host '=== Installation de $safeName ===' -ForegroundColor Cyan
Write-Host 'Dossier cible : $safeDir' -ForegroundColor Gray
Write-Host ''
winget install --id '$safeId' --location '$safeDir' --accept-package-agreements --accept-source-agreements
if (`$LASTEXITCODE -ne 0) {
    Write-Host ''
    Write-Host 'L''installeur ne supporte pas --location ou a renvoye un code non nul. Nouvelle tentative avec l''emplacement par defaut...' -ForegroundColor Yellow
    winget install --id '$safeId' --accept-package-agreements --accept-source-agreements
}
Write-Host ''
if (`$LASTEXITCODE -eq 0) {
    Write-Host 'Installation terminee avec succes ! Vous pouvez fermer cette fenetre et cliquer sur Rafraichir dans GameHub.' -ForegroundColor Green
} else {
    Write-Host "Code de sortie winget : `$LASTEXITCODE" -ForegroundColor Red
}
Read-Host 'Appuyez sur Entree pour fermer'
"@
    $bytes = [System.Text.Encoding]::Unicode.GetBytes($psScript)
    $encoded = [Convert]::ToBase64String($bytes)
    Start-Process -FilePath 'powershell.exe' -ArgumentList "-NoProfile -ExecutionPolicy Bypass -EncodedCommand $encoded"
    return $targetDir
}
