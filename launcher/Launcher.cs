// WinRTP - Windows Repair Tool Pro (GUI Edition) single-file launcher
// Created By Eng / Khaled Shahien
//
// All tool files are embedded in this exe. On start they are written to
// %ProgramFiles%\WinRTP\app (only when changed) and the GUI is started from there,
// so the exe can run directly from a USB stick. The scripts run as administrator, so
// they are kept in a folder that other programs cannot write to.
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Windows.Forms;

[assembly: AssemblyTitle("WinRTP - Windows Repair Tool Pro")]
[assembly: AssemblyDescription("Windows Repair Tool Pro - GUI Edition | Created By Eng / Khaled Shahien")]
[assembly: AssemblyCompany("Eng / Khaled Shahien")]
[assembly: AssemblyProduct("WinRTP - Windows Repair Tool Pro")]
[assembly: AssemblyCopyright("(c) 2026 Eng / Khaled Shahien")]
[assembly: AssemblyVersion("2.3.0.0")]
[assembly: AssemblyFileVersion("2.3.0.0")]

static class WinRtpLauncher
{
    // resource name -> relative path on disk
    static readonly string[][] Files = new string[][] {
        new[] { "WinRTP-GUI.ps1",            "WinRTP-GUI.ps1" },
        new[] { "WinRTP-Core.ps1",           "WinRTP-Core.ps1" },
        new[] { "WinRTP-System.ps1",         "WinRTP-System.ps1" },
        new[] { "WinRTP-Drivers.ps1",        "WinRTP-Drivers.ps1" },
        new[] { "WinRTP-Apps.ps1",           "WinRTP-Apps.ps1" },
        new[] { "WinRTP-Apps.csv",           "WinRTP-Apps.csv" },
        new[] { "WinRTP-LaptopTest.ps1",     "WinRTP-LaptopTest.ps1" },
        new[] { "WinRTP-Tools.ps1",          "WinRTP-Tools.ps1" },
        new[] { "WindowsRepairToolPro.bat",  "WindowsRepairToolPro.bat" },
        new[] { "WinRTP-GUI.bat",            "WinRTP-GUI.bat" },
        new[] { "Readme.md",                 "Readme.md" },
        new[] { "LICENSE.txt",               "LICENSE.txt" },
        new[] { "Version.txt",               "Version.txt" },
        new[] { "avatar.jpg",                @"assets\avatar.jpg" },
    };

    [STAThread]
    static int Main(string[] args)
    {
        try
        {
            string root = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"WinRTP\app");
            Directory.CreateDirectory(Path.Combine(root, "assets"));
            Assembly asm = Assembly.GetExecutingAssembly();
            foreach (string[] f in Files)
            {
                byte[] data;
                using (Stream s = asm.GetManifestResourceStream(f[0]))
                {
                    if (s == null) throw new FileNotFoundException("This exe is incomplete: " + f[0]);
                    data = new byte[s.Length];
                    int read = 0;
                    while (read < data.Length) read += s.Read(data, read, data.Length - read);
                }
                string target = Path.Combine(root, f[1]);
                if (File.Exists(target) && SameBytes(File.ReadAllBytes(target), data)) continue;
                try { File.WriteAllBytes(target, data); }
                catch (IOException)
                {
                    // Never start a file as Administrator that is not the one in this exe.
                    throw new IOException("\"" + f[1] + "\" is in use by another copy.\n\nClose every WinRTP window and start it again.");
                }
            }

            // Folder the exe was started from (e.g. the USB stick): the Driver Center
            // looks for a "Drivers" folder there. Child processes inherit this variable.
            string home = Path.GetDirectoryName(asm.Location);
            if (!string.IsNullOrEmpty(home)) Environment.SetEnvironmentVariable("WINRTP_HOME", home);

            bool classic = args.Length > 0 && (args[0] == "--classic" || args[0] == "/classic");
            ProcessStartInfo psi;
            if (classic)
            {
                psi = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "cmd.exe"),
                    "/c \"\"" + Path.Combine(root, "WindowsRepairToolPro.bat") + "\"\"");
            }
            else
            {
                string ps = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
                psi = new ProcessStartInfo(ps,
                    "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File \"" + Path.Combine(root, "WinRTP-GUI.ps1") + "\"");
                psi.WindowStyle = ProcessWindowStyle.Hidden;
            }
            psi.WorkingDirectory = root;
            psi.UseShellExecute = true;
            Process.Start(psi);
            return 0;
        }
        catch (Exception ex)
        {
            MessageBox.Show("WinRTP could not start:\n\n" + ex.Message, "WinRTP - Windows Repair Tool Pro",
                MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    static bool SameBytes(byte[] a, byte[] b)
    {
        if (a.Length != b.Length) return false;
        for (int i = 0; i < a.Length; i++) if (a[i] != b[i]) return false;
        return true;
    }
}
