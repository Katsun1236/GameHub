using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Threading;
using System.Windows.Forms;

internal static class Setup
{
    private const string PayloadVersion = "__PAYLOAD_VERSION__";

    private static readonly string Root =
        Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "GameHub");
    private static readonly string AppDir = Path.Combine(Root, "app");
    private static readonly string DataDir = Path.Combine(Root, "data");
    private static readonly string Marker = Path.Combine(Root, "payload.version");

    [STAThread]
    private static void Main()
    {
        try
        {
            Directory.CreateDirectory(Root);
            Directory.CreateDirectory(DataDir);

            if (!IsInstalled())
            {
                InstallPayload();
            }

            EnsureInitialData();
            CreateShortcuts();
            LaunchApp();
        }
        catch (Exception ex)
        {
            try
            {
                Directory.CreateDirectory(Root);
                File.WriteAllText(Path.Combine(Root, "setup-error.log"), ex.ToString());
            }
            catch { }

            try
            {
                MessageBox.Show(
                    "Impossible d'installer GameHub.\r\n\r\n" + ex.Message +
                    "\r\n\r\nDétails : " + Path.Combine(Root, "setup-error.log"),
                    "GameHub", MessageBoxButtons.OK, MessageBoxIcon.Error);
            }
            catch { }
        }
    }

    private static bool IsInstalled()
    {
        try
        {
            if (!File.Exists(Marker)) { return false; }
            if (!File.Exists(Path.Combine(AppDir, "GameHub.ps1"))) { return false; }
            if (!File.Exists(Path.Combine(AppDir, "GameHub.exe"))) { return false; }
            return File.ReadAllText(Marker).Trim() == PayloadVersion;
        }
        catch
        {
            return false;
        }
    }

    private static void InstallPayload()
    {
        string tempDir = Path.Combine(Path.GetTempPath(), "GameHub-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(tempDir);

        try
        {
            string zipPath = Path.Combine(tempDir, "payload.zip");
            using (Stream resource = Assembly.GetExecutingAssembly().GetManifestResourceStream("payload.zip"))
            {
                if (resource == null) { throw new InvalidOperationException("Payload introuvable dans l'exécutable."); }
                using (FileStream output = File.Create(zipPath))
                {
                    resource.CopyTo(output);
                }
            }

            if (Directory.Exists(AppDir))
            {
                Directory.Delete(AppDir, true);
            }
            Directory.CreateDirectory(AppDir);
            ZipFile.ExtractToDirectory(zipPath, AppDir);
            File.WriteAllText(Marker, PayloadVersion);
        }
        finally
        {
            try { Directory.Delete(tempDir, true); } catch { }
        }
    }

    private static void EnsureInitialData()
    {
        Directory.CreateDirectory(DataDir);
        Directory.CreateDirectory(Path.Combine(DataDir, "custom"));

        string[] userFiles = { "favorites.json", "recent.json", "custom_assets.json", "manual_games.json" };
        foreach (string fileName in userFiles)
        {
            string source = Path.Combine(AppDir, fileName);
            string destination = Path.Combine(DataDir, fileName);
            if (File.Exists(source) && !File.Exists(destination))
            {
                File.Copy(source, destination);
            }
        }
    }

    private static void CreateShortcuts()
    {
        string target = Path.Combine(AppDir, "GameHub.exe");
        if (!File.Exists(target)) { return; }

        string desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
        string programs = Environment.GetFolderPath(Environment.SpecialFolder.Programs);

        CreateShortcut(Path.Combine(desktop, "GameHub.lnk"), target);
        CreateShortcut(Path.Combine(programs, "GameHub.lnk"), target);
    }

    private static void CreateShortcut(string lnkPath, string targetPath)
    {
        try
        {
            Type shellType = Type.GetTypeFromProgID("WScript.Shell");
            if (shellType == null) { return; }

            object shell = Activator.CreateInstance(shellType);
            object shortcut = shellType.InvokeMember(
                "CreateShortcut", BindingFlags.InvokeMethod, null, shell, new object[] { lnkPath });
            Type shortcutType = shortcut.GetType();

            shortcutType.InvokeMember("TargetPath", BindingFlags.SetProperty, null, shortcut, new object[] { targetPath });
            shortcutType.InvokeMember("WorkingDirectory", BindingFlags.SetProperty, null, shortcut, new object[] { AppDir });
            shortcutType.InvokeMember("IconLocation", BindingFlags.SetProperty, null, shortcut, new object[] { targetPath + ",0" });
            shortcutType.InvokeMember("Description", BindingFlags.SetProperty, null, shortcut, new object[] { "GameHub" });
            shortcutType.InvokeMember("Save", BindingFlags.InvokeMethod, null, shortcut, null);
        }
        catch { }
    }

    private static void LaunchApp()
    {
        string launcher = Path.Combine(AppDir, "GameHub.exe");
        if (!File.Exists(launcher)) { throw new FileNotFoundException("Lanceur introuvable.", launcher); }

        ProcessStartInfo psi = new ProcessStartInfo();
        psi.FileName = launcher;
        psi.WorkingDirectory = AppDir;
        psi.UseShellExecute = true;
        Process.Start(psi);
    }
}
