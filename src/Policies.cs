// Browsers stop asking to be the default: the per-user policies for Brave, Chrome, Edge and
// Firefox. Part of Switch Browser: set up by the setup (or What's new, or Settings) and removed
// on uninstall. The record file lists what was added, so only that is removed. Windows usually
// lets only administrators write policies, so the
// change runs elevated when needed (one Windows prompt). The user is named by SID, so an
// administrator's credentials still change the right user.
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Security.Principal;
using Microsoft.Win32;

static class QuietBrowsers
{
    static readonly string[][] Wanted = {
        new[] { @"Google\Chrome", "DefaultBrowserSettingEnabled", "0" },
        new[] { @"BraveSoftware\Brave", "DefaultBrowserSettingEnabled", "0" },
        new[] { @"Microsoft\Edge", "DefaultBrowserSettingEnabled", "0" },
        new[] { @"Mozilla\Firefox", "DontCheckDefaultBrowser", "1" } };

    public static string Record { get { return Path.Combine(Names.Data, "policies-set.txt"); } }
    public static bool On { get { return File.Exists(Record); } }

    static bool CanWrite()
    {
        try { using (var key = Hive.User.OpenSubKey(@"Software\Policies", true)) return key != null; }
        catch (System.Security.SecurityException) { return false; }
        catch (UnauthorizedAccessException) { return false; }
    }

    // Turns the policies on or off for this user. Returns false if Windows' permission was not given.
    public static bool Change(bool on)
    {
        string sid = WindowsIdentity.GetCurrent().User.Value;
        if (CanWrite()) return Apply(on, sid, Record) == 0;
        var start = new ProcessStartInfo(Names.Exe, "--quiet-browsers " + (on ? "on" : "off") + " " + sid + " \"" + Record + "\"");
        start.UseShellExecute = true;
        start.Verb = "runas";
        try
        {
            using (var p = Process.Start(start)) { p.WaitForExit(); return p.ExitCode == 0; }
        }
        catch (Win32Exception) { return false; }      // the prompt was declined
    }

    // Does the work, already with the rights it needs.
    public static int Apply(bool on, string sid, string record)
    {
        using (var users = RegistryKey.OpenBaseKey(RegistryHive.Users, RegistryView.Registry64))
        using (var root = users.OpenSubKey(sid + @"\Software\Policies", true))
        {
            if (root == null) return 2;
            if (on)
            {
                var written = new List<string>();
                try
                {
                    foreach (var p in Wanted)
                    {
                        string partial = "";
                        foreach (string part in p[0].Split('\\'))
                        {
                            partial = partial.Length == 0 ? part : partial + "\\" + part;
                            using (var existing = root.OpenSubKey(partial))
                                if (existing == null) { root.CreateSubKey(partial).Dispose(); written.Add("key|" + partial); }
                        }
                        using (var key = root.OpenSubKey(p[0], true))
                        {
                            if (key.GetValue(p[1]) != null) continue;          // already set by someone else: left alone
                            key.SetValue(p[1], int.Parse(p[2]), RegistryValueKind.DWord);
                            written.Add("value|" + p[0] + "|" + p[1]);
                        }
                    }
                }
                finally
                {
                    // Written even when empty (every value was already set by someone else),
                    // so that the setup knows this was done and does not ask again.
                    Directory.CreateDirectory(Path.GetDirectoryName(record));
                    File.AppendAllLines(record, written);
                }
                return 0;
            }

            if (!File.Exists(record)) return 0;
            string[] lines = File.ReadAllLines(record);
            foreach (string line in lines)
            {
                string[] parts = line.Split('|');
                if (parts.Length == 3 && parts[0] == "value")
                    using (var key = root.OpenSubKey(parts[1], true))
                        if (key != null) key.DeleteValue(parts[2], false);
            }
            // Keys it created, deepest first, and only while empty.
            for (int i = lines.Length - 1; i >= 0; i--)
            {
                string[] parts = lines[i].Split('|');
                if (parts.Length < 2 || parts[0] != "key") continue;
                bool empty;
                using (var key = root.OpenSubKey(parts[1]))
                    empty = key != null && key.SubKeyCount == 0 && key.ValueCount == 0;
                if (empty) root.DeleteSubKey(parts[1], false);
            }
            File.Delete(record);
            return 0;
        }
    }
}
