$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$enginePath = Join-Path (Split-Path -Parent $PSScriptRoot) 'src\GameHub.Engine.ps1'
. $enginePath

$baseDir = $PSScriptRoot
$heroDir = Join-Path $baseDir "assets\hero"
$cardDir = Join-Path $baseDir "assets\card"
$logoDir = Join-Path $baseDir "assets\logo"
$musicDir = Join-Path $baseDir "assets\music"
$icoCacheDir = Join-Path $baseDir "assets\icons"
$metaPath = Join-Path $baseDir "assets\metadata.json"
New-Item -ItemType Directory -Path $heroDir, $cardDir, $logoDir, $musicDir, $icoCacheDir -Force | Out-Null

if (-not ([System.Management.Automation.PSTypeName]'ConceptArtGenerator').Type) {
$genCode = @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;public static class ConceptArtGenerator {
public static void GenerateConceptArt(string outPath, int width, int height, string skyTopHex, string skyBotHex, string sunHex, string silHex, int styleIndex, int seed) {
using (var bmp = new Bitmap(width, height, PixelFormat.Format32bppArgb))
using (var g = Graphics.FromImage(bmp)) {
g.SmoothingMode = SmoothingMode.AntiAlias;
g.PixelOffsetMode = PixelOffsetMode.HighQuality;        Color cTop = ColorTranslator.FromHtml(skyTopHex);
        Color cBot = ColorTranslator.FromHtml(skyBotHex);
        Color cSun = ColorTranslator.FromHtml(sunHex);
        Color cSil = ColorTranslator.FromHtml(silHex);

        using (var skyBrush = new LinearGradientBrush(new Rectangle(0, 0, width, height), cTop, cBot, LinearGradientMode.Vertical)) {
            g.FillRectangle(skyBrush, 0, 0, width, height);
        }

        var rng = new Random(seed);
        int stars = (width > 800) ? 140 : 45;
        for (int i = 0; i < stars; i++) {
            int sx = rng.Next(0, width);
            int sy = rng.Next(0, (int)(height * 0.62));
            int alpha = rng.Next(70, 230);
            float sz = (rng.NextDouble() > 0.82) ? 2.5f : 1.5f;
            using (var sb = new SolidBrush(Color.FromArgb(alpha, 255, 255, 255))) {
                g.FillEllipse(sb, sx, sy, sz, sz);
            }
        }

        float cx = width * 0.64f;
        float cy = height * 0.37f;
        float baseR = Math.Min(width, height) * 0.145f;

        int[] alphas = new int[] { 22, 42, 72, 245 };
        float[] mults = new float[] { 2.15f, 1.65f, 1.28f, 1.0f };
        for (int i = 0; i < 4; i++) {
            float r = baseR * mults[i];
            using (var ob = new SolidBrush(Color.FromArgb(alphas[i], cSun.R, cSun.G, cSun.B))) {
                g.FillEllipse(ob, cx - r, cy - r, r * 2, r * 2);
            }
        }

        if (styleIndex == 0 || styleIndex == 4) {
            Color backCity = Color.FromArgb(180,
                Math.Max(0, (int)(cBot.R * 0.55)),
                Math.Max(0, (int)(cBot.G * 0.55)),
                Math.Max(0, (int)(cBot.B * 0.55)));
            DrawCityLayer(g, width, height, 0.52f, 0.78f, backCity, cSun, rng, false);
            DrawCityLayer(g, width, height, 0.64f, 0.90f, cSil, cSun, rng, true);
        } else if (styleIndex == 1) {
            DrawMountainLayer(g, width, height, 0.54f, Color.FromArgb(165, cSil.R + 18, cSil.G + 22, cSil.B + 28), rng);
            DrawMountainLayer(g, width, height, 0.68f, cSil, rng);
        } else if (styleIndex == 2) {
            DrawDuneLayer(g, width, height, 0.62f, Color.FromArgb(170, cSil.R + 25, cSil.G + 18, cSil.B + 12), rng);
            DrawDuneLayer(g, width, height, 0.74f, cSil, rng);
        } else {
            DrawDuneLayer(g, width, height, 0.68f, Color.FromArgb(160, cSil.R + 15, cSil.G + 25, cSil.B + 35), rng);
            using (var sea = new SolidBrush(cSil)) {
                g.FillRectangle(sea, 0, height * 0.76f, width, height * 0.25f);
            }
        }

        string dir = Path.GetDirectoryName(outPath);
        if (!Directory.Exists(dir)) Directory.CreateDirectory(dir);
        bmp.Save(outPath, ImageFormat.Png);
    }
}

static void DrawCityLayer(Graphics g, int w, int h, float minTopRatio, float maxTopRatio, Color bldgColor, Color winColor, Random rng, bool front) {
    int x = -10;
    using (var bBrush = new SolidBrush(bldgColor))
    using (var wBrush = new SolidBrush(Color.FromArgb(front ? 130 : 80, winColor.R, winColor.G, winColor.B))) {
        while (x < w + 20) {
            int bw = rng.Next(w / 28, w / 13);
            int topY = rng.Next((int)(h * minTopRatio), (int)(h * maxTopRatio));
            int bh = h - topY + 10;
            g.FillRectangle(bBrush, x, topY, bw, bh);

            int stepX = Math.Max(6, bw / 5);
            int stepY = Math.Max(8, h / 45);
            for (int wx = x + 4; wx < x + bw - 5; wx += stepX) {
                for (int wy = topY + 6; wy < h - 18; wy += stepY) {
                    if (rng.NextDouble() > 0.62) {
                        g.FillRectangle(wBrush, wx, wy, Math.Max(2, stepX / 3), Math.Max(3, stepY / 3));
                    }
                }
            }
            x += bw - rng.Next(2, 10);
        }
    }
}

static void DrawMountainLayer(Graphics g, int w, int h, float baseRatio, Color col, Random rng) {
    int ptsCount = 14;
    PointF[] poly = new PointF[ptsCount + 3];
    poly[0] = new PointF(-10, h + 10);
    for (int i = 0; i <= ptsCount; i++) {
        float px = (w * i) / (float)ptsCount;
        float py = h * baseRatio + (float)(rng.NextDouble() - 0.5) * (h * 0.22f);
        poly[i + 1] = new PointF(px, py);
    }
    poly[ptsCount + 2] = new PointF(w + 10, h + 10);
    using (var b = new SolidBrush(col)) {
        g.FillPolygon(b, poly);
    }
}

static void DrawDuneLayer(Graphics g, int w, int h, float baseRatio, Color col, Random rng) {
    int ptsCount = 8;
    PointF[] poly = new PointF[ptsCount + 3];
    poly[0] = new PointF(-10, h + 10);
    for (int i = 0; i <= ptsCount; i++) {
        float px = (w * i) / (float)ptsCount;
        float py = h * baseRatio + (float)Math.Sin(i * 1.1 + rng.NextDouble()) * (h * 0.06f);
        poly[i + 1] = new PointF(px, py);
    }
    poly[ptsCount + 2] = new PointF(w + 10, h + 10);
    using (var b = new SolidBrush(col)) {
        g.FillPolygon(b, poly);
    }
}

public static void GenerateAmbientWav(string outPath, double rootFreq, int durationSec) {
    int sampleRate = 44100;
    int totalSamples = sampleRate * durationSec;
    double[] freqs = new double[] { rootFreq, rootFreq * 1.2, rootFreq * 1.498, rootFreq * 1.782, rootFreq * 2.0 };
    using (var fs = new FileStream(outPath, FileMode.Create, FileAccess.Write))
    using (var bw = new BinaryWriter(fs)) {
        int byteRate = sampleRate * 4;
        int dataSize = totalSamples * 4;
        bw.Write(System.Text.Encoding.ASCII.GetBytes("RIFF"));
        bw.Write(36 + dataSize);
        bw.Write(System.Text.Encoding.ASCII.GetBytes("WAVEfmt "));
        bw.Write(16);
        bw.Write((short)1);
        bw.Write((short)2);
        bw.Write(sampleRate);
        bw.Write(byteRate);
        bw.Write((short)4);
        bw.Write((short)16);
        bw.Write(System.Text.Encoding.ASCII.GetBytes("data"));
        bw.Write(dataSize);

        for (int n = 0; n < totalSamples; n++) {
            double t = n / (double)sampleRate;
            double env = 1.0;
            if (t < 1.2) env = t / 1.2;
            else if (t > durationSec - 1.2) env = (durationSec - t) / 1.2;

            double l = 0, r = 0;
            for (int k = 0; k < freqs.Length; k++) {
                double lfo = 1.0 + 0.003 * Math.Sin(2 * Math.PI * (0.25 + k * 0.07) * t);
                double s1 = Math.Sin(2 * Math.PI * freqs[k] * lfo * t);
                double s2 = 0.35 * Math.Sin(2 * Math.PI * (freqs[k] * 0.5) * t + k);
                double amp = 0.14 / (1.0 + k * 0.35);
                l += (s1 + s2) * amp;
                r += (Math.Sin(2 * Math.PI * freqs[k] * lfo * t + 0.4 * k) + s2) * amp;
            }
            short sl = (short)Math.Max(-30000, Math.Min(30000, l * env * 22000));
            short sr = (short)Math.Max(-30000, Math.Min(30000, r * env * 22000));
            bw.Write(sl);
            bw.Write(sr);
        }
    }
}
}
'@
Add-Type -TypeDefinition $genCode -ReferencedAssemblies @('System.Drawing')
}

$gameConfigs = @{
"Age of Empires IV"                      = @{ SteamId = 1466860; Accent = '#FBBF24'; MusicQuery = "Age of Empires IV Main Theme"; TrackLabel = "Age of Empires IV — Main Theme"; Style = 2; Sky1='#1A130B'; Sky2='#4F3518'; Sil='#140D06'; Freq=146.8 }
"Castlevania Belmont's Curse"            = @{ SteamId = 4231820; Accent = '#FB7185'; MusicQuery = "Castlevania Vampire Killer"; TrackLabel = "Vampire Killer — Castlevania"; Style = 0; Sky1='#1A0B14'; Sky2='#4A162B'; Sil='#12060B'; Freq=164.8 }
"Constance"                              = @{ SteamId = 2313700; Accent = '#C084FC'; LocalMp3 = "E:\Jeux\Constance\Constance_OST\Tiago Rodrigues - Constance (Original Soundtrack) - 01 - Inner Canvas Prelude.mp3"; TrackLabel = "Inner Canvas Prelude — Constance OST"; Style = 1; Sky1='#170E29'; Sky2='#3C216B'; Sil='#0E081A'; Freq=196.0 }
"Cult of the Lamb"                       = @{ SteamId = 1313140; Accent = '#F43F5E'; LocalMp3 = "E:\Jeux\Cult of the Lamb_OST\mp3\01 - Praise the Lamb.mp3"; TrackLabel = "Praise the Lamb — River Boy"; Style = 1; Sky1='#1F0910'; Sky2='#541325'; Sil='#120408'; Freq=130.8 }
"Dead Cells"                             = @{ SteamId = 588650;  Accent = '#38BDF8'; MusicQuery = "Dead Cells Yoann Laulan Prisoner"; TrackLabel = "The Prisoner's Awakening — Dead Cells"; Style = 0; Sky1='#0D1528'; Sky2='#1F3A68'; Sil='#080D1A'; Freq=155.6 }
"Expedition 33"                          = @{ SteamId = 1903340; Accent = '#F59E0B'; MusicQuery = "Clair Obscur Expedition 33 Lorien Testard"; TrackLabel = "Alicia — Clair Obscur: Expedition 33"; Style = 4; Sky1='#17131E'; Sky2='#42304B'; Sil='#0E0B14'; Freq=174.6 }
"Firewatch"                              = @{ SteamId = 383870;  Accent = '#FB923C'; MusicQuery = "Firewatch Chris Remo Prologue"; TrackLabel = "Prologue — Firewatch OST"; Style = 1; Sky1='#24110B'; Sky2='#6E2E1A'; Sil='#170A05'; Freq=196.0 }
"Fortnite"                               = @{ SteamId = 0;       Accent = '#F472B6'; MusicQuery = "Fortnite Battle Royale Soundtrack"; TrackLabel = "Battle Royale — Fortnite Theme"; Style = 0; Sky1='#140B24'; Sky2='#4E1F6B'; Sil='#0D071A'; Freq=220.0 }
"Funnel Runners"                         = @{ SteamId = 3712080; Accent = '#38BDF8'; MusicQuery = "Synthwave Outrun Electronic Theme"; TrackLabel = "Storm Escape — Funnel Runners"; Style = 3; Sky1='#0B1929'; Sky2='#1A446E'; Sil='#07101C'; Freq=185.0 }
"Genshin Impact"                         = @{ SteamId = 0;       Accent = '#60A5FA'; MusicQuery = "Genshin Impact Yu-Peng Chen Main Theme"; TrackLabel = "Genshin Impact Main Theme — HOYO-MiX"; Style = 1; Sky1='#0D1730'; Sky2='#264682'; Sil='#080F21'; Freq=261.6 }
"Hollow Knight"                          = @{ SteamId = 367520;  Accent = '#93C5FD'; MusicQuery = "Hollow Knight Christopher Larkin Enter Hallownest"; TrackLabel = "Enter Hallownest — Christopher Larkin"; Style = 1; Sky1='#0B101E'; Sky2='#203254'; Sil='#070A14'; Freq=146.8 }
"Hollow Knight Silksong"                 = @{ SteamId = 1030300; Accent = '#FB7185'; LocalMp3 = "E:\Jeux\Hollow Knight Silksong_OST\HK_SS_OST_MP3_V2\01 Enter Pharloom.mp3"; TrackLabel = "Enter Pharloom — Christopher Larkin"; Style = 1; Sky1='#210B14'; Sky2='#5C1D33'; Sil='#14060C'; Freq=164.8 }
"Hytale"                                 = @{ SteamId = 0;       Accent = '#34D399'; MusicQuery = "Fantasy RPG Adventure Orchestra Theme"; TrackLabel = "Orbis Overture — Hytale"; Style = 1; Sky1='#0B211D'; Sky2='#185245'; Sil='#061412'; Freq=196.0 }
"LEGO Batman - Legacy of the Dark Knight"= @{ SteamId = 2215200; Accent = '#FACC15'; MusicQuery = "Batman Danny Elfman Main Theme"; TrackLabel = "The Batman Theme — Gotham City"; Style = 0; Sky1='#12110A'; Sky2='#3D3512'; Sil='#0A0905'; Freq=130.8 }
"Mindustry"                              = @{ SteamId = 1127400; Accent = '#F59E0B'; MusicQuery = "Industrial Sci Fi Synth Soundtrack"; TrackLabel = "Sector Launch — Mindustry"; Style = 4; Sky1='#1C150D'; Sky2='#4D361C'; Sil='#120D08'; Freq=155.6 }
"Minecraft Dungeons"                     = @{ SteamId = 1672970; Accent = '#FB923C'; MusicQuery = "Minecraft Dungeons Peter Hont"; TrackLabel = "Dungeons Theme — Peter Hont"; Style = 1; Sky1='#1F130B'; Sky2='#593318'; Sil='#140B06'; Freq=174.6 }
"Nine Sols"                              = @{ SteamId = 1809540; Accent = '#F43F5E'; ZipMp3 = "E:\Jeux\Nine Sols\Bonus\Soundtrack\mp3.zip"; TrackLabel = "Nine Sols Main Theme — FFXX"; Style = 0; Sky1='#210B12'; Sky2='#5E1B2C'; Sil='#14060A'; Freq=146.8 }
"Ratchet & Clank - Rift Apart"           = @{ SteamId = 1895880; Accent = '#A78BFA'; MusicQuery = "Ratchet Clank Rift Apart Mark Mothersbaugh"; TrackLabel = "Rift Apart — Mark Mothersbaugh"; Style = 4; Sky1='#170E2B'; Sky2='#43247A'; Sil='#0E081C'; Freq=220.0 }
"RimWorld"                               = @{ SteamId = 294100;  Accent = '#FBBF24'; MusicQuery = "RimWorld Alistair Lindsay"; TrackLabel = "Ceta — Alistair Lindsay (RimWorld)"; Style = 2; Sky1='#21170C'; Sky2='#593C1A'; Sil='#140E07'; Freq=196.0 }
"ROB RUN"                                = @{ SteamId = 4262460; Accent = '#38BDF8'; MusicQuery = "Cyberpunk Runner Synthwave Music"; TrackLabel = "Neon Sprint — ROB RUN"; Style = 0; Sky1='#0D1829'; Sky2='#1E4273'; Sil='#080F1C'; Freq=233.1 }
"Schedule I"                             = @{ SteamId = 3164500; Accent = '#34D399'; MusicQuery = "Dark Trap Beats Instrumental"; TrackLabel = "Night Shift — Schedule I"; Style = 0; Sky1='#0C1F17'; Sky2='#1C4F3A'; Sil='#07140E'; Freq=138.6 }
"Slime Rancher 2"                        = @{ SteamId = 1657630; Accent = '#F472B6'; LocalMp3 = "E:\Jeux\Slime Rancher 2_Bonus\SlimeRancher2_Soundtrack\MP3\Slime Rancher 2 OST - 01 - All The Days Ahead.mp3"; TrackLabel = "All The Days Ahead — Slime Rancher 2 OST"; Style = 1; Sky1='#210E24'; Sky2='#5C2663'; Sil='#140817'; Freq=261.6 }
"Stardew Valley"                         = @{ SteamId = 413150;  Accent = '#34D399'; MusicQuery = "Stardew Valley ConcernedApe Overture"; TrackLabel = "Stardew Valley Overture — ConcernedApe"; Style = 1; Sky1='#0D2118'; Sky2='#20543B'; Sil='#07140F'; Freq=246.9 }
"Subnautica"                             = @{ SteamId = 264710;  Accent = '#38BDF8'; LocalMp3 = "E:\Jeux\Subnautica_OST\Abandon Ship.mp3"; TrackLabel = "Abandon Ship — Simon Chylinski"; Style = 3; Sky1='#081A29'; Sky2='#14486E'; Sil='#05101A'; Freq=146.8 }
"VALORANT"                               = @{ SteamId = 0;       Accent = '#FB7185'; MusicQuery = "VALORANT Die For You"; TrackLabel = "Die For You — VALORANT Champions"; Style = 0; Sky1='#210A12'; Sky2='#5E192D'; Sil='#12050A'; Freq=164.8 }
"Worms W.M.D"                            = @{ SteamId = 327030;  Accent = '#FBBF24'; MusicQuery = "Worms Armageddon Theme"; TrackLabel = "Worms W.M.D Battle Theme — Team17"; Style = 2; Sky1='#21160B'; Sky2='#5C3B19'; Sil='#140D06'; Freq=185.0 }
"You Are Empty"                          = @{ SteamId = 0;       Accent = '#F59E0B'; MusicQuery = "Dark Ambient Industrial Game Soundtrack"; TrackLabel = "Soviet Echoes — You Are Empty"; Style = 0; Sky1='#1F160E'; Sky2='#4F3721'; Sil='#120D08'; Freq=130.8 }
}
$metadata = [ordered]@{}
$wsh = New-Object -ComObject WScript.Shell
$shortcutsDir = "$env:USERPROFILE\OneDrive\Bureau\Raccourcis - Jeux"
$files = Get-ChildItem -LiteralPath $shortcutsDir -File | Where-Object { $_.Extension -in @('.lnk', '.url') }
foreach ($f in $files) {
    $name = [System.IO.Path]::GetFileNameWithoutExtension($f.Name)
    $key = Get-SafeAssetKey -Name $name
    $scMeta = Resolve-ShortcutMeta -FileInfo $f -WshShell $wsh
    $cfg = $gameConfigs[$name]
    if (-not $cfg) {
        $steamHits = @(Search-SteamOfficialAssets -Query $name)
        $autoSteamId = if ($steamHits.Count -gt 0) { $steamHits[0].SteamId } else { 0 }
        $cfg = @{ SteamId = $autoSteamId; Accent = '#EAB676'; MusicQuery = "$name Game Soundtrack"; TrackLabel = "$name — Original Theme"; Style = 0; Sky1='#140B24'; Sky2='#4E1F6B'; Sil='#0D071A'; Freq=196.0 }
    }

    $icoPng = Join-Path $icoCacheDir "$key.png"
    if (-not [string]::IsNullOrWhiteSpace($scMeta.IconPath) -and (Test-Path -LiteralPath $scMeta.IconPath) -and -not (Test-Path -LiteralPath $icoPng)) {
        [HiResIconLoaderV2]::SaveIconPng($scMeta.IconPath, $scMeta.IconIndex, $icoPng)
    }

    $heroPath = Join-Path $heroDir "$key.jpg"
    $cardPath = Join-Path $cardDir "$key.jpg"
    $heroPng  = Join-Path $heroDir "$key.png"
    $cardPng  = Join-Path $cardDir "$key.png"

    $hasHero = (Test-Path -LiteralPath $heroPath) -or (Test-Path -LiteralPath $heroPng)
    $hasCard = (Test-Path -LiteralPath $cardPath) -or (Test-Path -LiteralPath $cardPng)

    if (-not $hasHero -and $cfg.SteamId -gt 0) {
        $heroUrls = @(
            "https://cdn.cloudflare.steamstatic.com/steam/apps/$($cfg.SteamId)/library_hero_2x.jpg",
            "https://cdn.cloudflare.steamstatic.com/steam/apps/$($cfg.SteamId)/library_hero.jpg"
        )
        foreach ($hu in $heroUrls) {
            try {
                Invoke-WebRequest -Uri $hu -OutFile $heroPath -TimeoutSec 12 -UseBasicParsing
                if ((Test-Path -LiteralPath $heroPath) -and (Get-Item -LiteralPath $heroPath).Length -gt 4096) { break }
                if (Test-Path -LiteralPath $heroPath) { Remove-Item -LiteralPath $heroPath -Force }
            } catch {
                if (Test-Path -LiteralPath $heroPath) { Remove-Item -LiteralPath $heroPath -Force }
            }
        }
    }
    if (-not $hasCard -and $cfg.SteamId -gt 0) {
        $cardUrls = @(
            "https://cdn.cloudflare.steamstatic.com/steam/apps/$($cfg.SteamId)/library_600x900_2x.jpg",
            "https://cdn.cloudflare.steamstatic.com/steam/apps/$($cfg.SteamId)/library_600x900.jpg",
            "https://cdn.cloudflare.steamstatic.com/steam/apps/$($cfg.SteamId)/header.jpg"
        )
        foreach ($u in $cardUrls) {
            try {
                Invoke-WebRequest -Uri $u -OutFile $cardPath -TimeoutSec 12 -UseBasicParsing
                if ((Test-Path -LiteralPath $cardPath) -and (Get-Item -LiteralPath $cardPath).Length -gt 4096) { break }
                if (Test-Path -LiteralPath $cardPath) { Remove-Item -LiteralPath $cardPath -Force }
            } catch {
                if (Test-Path -LiteralPath $cardPath) { Remove-Item -LiteralPath $cardPath -Force }
            }
        }
    }

    $logoPath = Join-Path $logoDir "$key.png"
    if (-not (Test-Path -LiteralPath $logoPath) -and $cfg.SteamId -gt 0) {
        try {
            $logoUrl = "https://cdn.cloudflare.steamstatic.com/steam/apps/$($cfg.SteamId)/logo.png"
            Invoke-WebRequest -Uri $logoUrl -OutFile $logoPath -TimeoutSec 12 -UseBasicParsing
            if ((Test-Path -LiteralPath $logoPath) -and (Get-Item -LiteralPath $logoPath).Length -lt 1024) {
                Remove-Item -LiteralPath $logoPath -Force -ErrorAction SilentlyContinue
            }
        } catch {
            if (Test-Path -LiteralPath $logoPath) { Remove-Item -LiteralPath $logoPath -Force -ErrorAction SilentlyContinue }
        }
    }
    $finalLogo = if (Test-Path -LiteralPath $logoPath) { $logoPath } else { '' }

    $finalHero = if (Test-Path -LiteralPath $heroPath) { $heroPath } else { $heroPng }
    $seed = [math]::Abs($name.GetHashCode())
    if (-not (Test-Path -LiteralPath $finalHero)) {
        [ConceptArtGenerator]::GenerateConceptArt($heroPng, 3840, 2160, $cfg.Sky1, $cfg.Sky2, $cfg.Accent, $cfg.Sil, $cfg.Style, $seed)
        $finalHero = $heroPng
    }

    $autoAccent = [WallpaperColorExtractorV2]::ExtractThemeColor($finalHero, $cfg.Accent)

    $finalCard = if (Test-Path -LiteralPath $cardPath) { $cardPath } else { $cardPng }
    if (-not (Test-Path -LiteralPath $finalCard)) {
        [CardEmblemGeneratorV2]::GenerateDistinctCard($cardPng, $name, $autoAccent, $icoPng, $seed)
        $finalCard = $cardPng
    }

    $mp3Dest = Join-Path $musicDir "$key.mp3"
    $m4aDest = Join-Path $musicDir "$key.m4a"
    $wavDest = Join-Path $musicDir "$key.wav"
    $finalMusic = $null
    $trackLabel = $cfg.TrackLabel

    if (Test-Path -LiteralPath $mp3Dest) { $finalMusic = $mp3Dest }
    elseif (Test-Path -LiteralPath $m4aDest) { $finalMusic = $m4aDest }
    elseif (Test-Path -LiteralPath $wavDest) { $finalMusic = $wavDest }

    if (-not $finalMusic -and $cfg.LocalMp3 -and (Test-Path -LiteralPath $cfg.LocalMp3)) {
        Copy-Item -LiteralPath $cfg.LocalMp3 -Destination $mp3Dest -Force
        $finalMusic = $mp3Dest
    }

    if (-not $finalMusic -and $cfg.ZipMp3 -and (Test-Path -LiteralPath $cfg.ZipMp3)) {
        try {
            $tmpNine = Join-Path $musicDir "_tmp_nine"
            New-Item -ItemType Directory -Path $tmpNine -Force | Out-Null
            & tar.exe -xf $cfg.ZipMp3 -C $tmpNine 2>$null
            $firstMp3 = Get-ChildItem -LiteralPath $tmpNine -Recurse -File -Filter *.mp3 | Sort-Object Name | Select-Object -First 1
            if ($firstMp3) {
                Copy-Item -LiteralPath $firstMp3.FullName -Destination $mp3Dest -Force
                $finalMusic = $mp3Dest
            }
            Remove-Item -LiteralPath $tmpNine -Recurse -Force -ErrorAction SilentlyContinue
        } catch {}
    }

    if (-not $finalMusic -and $cfg.MusicQuery) {
        try {
            $q = [Uri]::EscapeDataString($cfg.MusicQuery)
            $ir = Invoke-RestMethod -Uri "https://itunes.apple.com/search?term=$q&media=music&entity=song&limit=2" -TimeoutSec 10
            if ($ir -and (Get-SafeProp $ir 'results') -and $ir.results.Count -gt 0 -and (Get-SafeProp $ir.results[0] 'previewUrl')) {
                Invoke-WebRequest -Uri $ir.results[0].previewUrl -OutFile $m4aDest -TimeoutSec 12 -UseBasicParsing
                if ((Test-Path -LiteralPath $m4aDest) -and (Get-Item -LiteralPath $m4aDest).Length -gt 10KB) {
                    $finalMusic = $m4aDest
                    $trackLabel = "$($ir.results[0].trackName) — $($ir.results[0].artistName)"
                }
            }
        } catch {}
    }

    if (-not $finalMusic) {
        [ConceptArtGenerator]::GenerateAmbientWav($wavDest, [double]$cfg.Freq, 8)
        $finalMusic = $wavDest
    }

    $metadata[$name] = [PSCustomObject]@{
        Name       = $name
        SteamId    = [int]$cfg.SteamId
        AccentHex  = $autoAccent
        TrackLabel = $trackLabel
        HeroPath   = $finalHero
        CardPath   = $finalCard
        LogoPath   = $finalLogo
        MusicPath  = $finalMusic
    }
    Write-Output ("READY: {0,-38} | Theme={1} | Hero={2} | Card={3}" -f $name, $autoAccent, (Split-Path -Leaf $finalHero), (Split-Path -Leaf $finalCard))
}
$jsonOut = ConvertTo-Json -InputObject $metadata -Depth 4
[IO.File]::WriteAllText($metaPath, $jsonOut, [Text.UTF8Encoding]::new($false))
Write-Output ("`nSaved metadata.json for {0} games." -f $metadata.Count)
