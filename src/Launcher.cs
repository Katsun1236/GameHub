using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;

internal static class Launcher
{
    [STAThread]
    private static void Main(string[] args)
    {
        string appDir = Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location);
        if (string.IsNullOrEmpty(appDir))
        {
            appDir = AppDomain.CurrentDomain.BaseDirectory.TrimEnd(Path.DirectorySeparatorChar);
        }

        bool isInstalledLayout = string.Equals(Path.GetFileName(appDir), "app", StringComparison.OrdinalIgnoreCase);
        string root = isInstalledLayout ? (Path.GetDirectoryName(appDir) ?? appDir) : appDir;
        string dataDir = Path.Combine(root, "data");
        Directory.CreateDirectory(dataDir);

        string powershell = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.System),
            @"WindowsPowerShell\v1.0\powershell.exe");
        string script = Path.Combine(appDir, "src", "GameHub.ps1");
        if (!File.Exists(script))
        {
            script = Path.Combine(appDir, "GameHub.ps1");
        }
        string extraArgs = (args != null && args.Length > 0) ? (" " + string.Join(" ", args)) : "";

        try
        {
            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = powershell;
            psi.Arguments = "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + script + "\"" + extraArgs;
            psi.WorkingDirectory = appDir;
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            psi.EnvironmentVariables["GAMEHUB_DATA"] = dataDir;
            Process.Start(psi);
        }
        catch (Exception ex)
        {
            try
            {
                File.WriteAllText(Path.Combine(root, "launcher-error.log"), ex.ToString());
            }
            catch { }
        }
    }
}
