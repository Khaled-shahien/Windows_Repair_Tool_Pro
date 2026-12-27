// WinRTP - Windows Repair Tool Pro (GUI Edition) single-file launcher
// Created By Eng / Khaled Shahien
//
// All tool files are embedded in this exe. On start they are written to a folder under
// %ProgramFiles%\WinRTP\app and the GUI is started from there, so the exe can run directly
// from a USB stick. The scripts run as administrator, so they are kept in a folder that other
// programs cannot write to. Every build has a folder of its own: Windows reads a batch file
// while it runs, so a newer exe must never write over the files of one that is still open.
using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Security.Cryptography;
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
            Assembly asm = Assembly.GetExecutingAssembly();
            List<byte[]> contents = new List<byte[]>();
            foreach (string[] f in Files) contents.Add(ReadResource(asm, f[0]));

            string app = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"WinRTP\app");
            string root = Path.Combine(app, BuildId(contents));
            Directory.CreateDirectory(Path.Combine(root, "assets"));
            for (int i = 0; i < Files.Length; i++)
            {
                string target = Path.Combine(root, Files[i][1]);
                if (File.Exists(target) && SameBytes(File.ReadAllBytes(target), contents[i])) continue;
                File.WriteAllBytes(target, contents[i]);
            }
            Directory.SetLastWriteTimeUtc(root, DateTime.UtcNow);
            RemoveOldBuilds(app, root);
            CleanEnvironment();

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

    static byte[] ReadResource(Assembly asm, string name)
    {
        using (Stream s = asm.GetManifestResourceStream(name))
        {
            if (s == null) throw new FileNotFoundException("This exe is incomplete: " + name);
            byte[] data = new byte[s.Length];
            int read = 0;
            while (read < data.Length) read += s.Read(data, read, data.Length - read);
            return data;
        }
    }

    // The same files give the same name, on every PC
    static string BuildId(List<byte[]> contents)
    {
        using (SHA256 all = SHA256.Create())
        using (SHA256 one = SHA256.Create())
        {
            foreach (byte[] c in contents)
            {
                byte[] h = one.ComputeHash(c);
                all.TransformBlock(h, 0, h.Length, null, 0);
            }
            all.TransformFinalBlock(new byte[0], 0, 0);
            return BitConverter.ToString(all.Hash, 0, 6).Replace("-", "").ToLowerInvariant();
        }
    }

    // Folders of builds that nobody started for a month
    static void RemoveOldBuilds(string app, string current)
    {
        foreach (string dir in Directory.GetDirectories(app))
        {
            string name = Path.GetFileName(dir);
            if (name.Length != 12 || string.Equals(dir, current, StringComparison.OrdinalIgnoreCase)) continue;
            if (Directory.GetLastWriteTimeUtc(dir) > DateTime.UtcNow.AddDays(-30)) continue;
            try { Directory.Delete(dir, true); }
            catch (IOException) { }                  // still in use: next time
            catch (UnauthorizedAccessException) { }
        }
    }

    // Every program of the person can set variables for the next start. The ones that decide where Windows
    // looks for programs and modules get their real values before anything is started as administrator.
    static void CleanEnvironment()
    {
        string windows = Environment.GetFolderPath(Environment.SpecialFolder.Windows);
        Environment.SetEnvironmentVariable("SystemRoot", windows);
        Environment.SetEnvironmentVariable("windir", windows);
        Environment.SetEnvironmentVariable("ComSpec", Path.Combine(Environment.SystemDirectory, "cmd.exe"));
        Environment.SetEnvironmentVariable("PSModulePath", Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\Modules"));
        Environment.SetEnvironmentVariable("PATHEXT", ".COM;.EXE;.BAT;.CMD;.VBS;.VBE;.JS;.JSE;.WSF;.WSH;.MSC");
        Environment.SetEnvironmentVariable("ProgramFiles", Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles));
        Environment.SetEnvironmentVariable("ProgramData", Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData));
        foreach (DictionaryEntry v in Environment.GetEnvironmentVariables())
        {
            string name = (string)v.Key;
            // These load extra code into every .NET program, PowerShell included
            if (name.StartsWith("COR_", StringComparison.OrdinalIgnoreCase) || name.StartsWith("COMPLUS_", StringComparison.OrdinalIgnoreCase))
                Environment.SetEnvironmentVariable(name, null);
        }
    }

    static bool SameBytes(byte[] a, byte[] b)
    {
        if (a.Length != b.Length) return false;
        for (int i = 0; i < a.Length; i++) if (a[i] != b[i]) return false;
        return true;
    }
}
