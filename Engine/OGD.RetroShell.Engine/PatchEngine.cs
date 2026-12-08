// OGD RetroShell - Engine: the patch (what the old PowerShell launcher did), driven from C#.
// The tested PowerShell modules still do the work, hidden; this class runs them in the same order as before,
// streams every line of their output (verbose) and tells the interface what happened.
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.Win32;

namespace OGD.RetroShell.Engine
{
    internal sealed class ModuleResult { public int Code; public string Out = "", Err = ""; }

    internal static class PatchEngine
    {
        public static readonly string[] Required =
        {
            "FlatLook.ps1", "Install-FlatTheme.ps1", "Win10Icons.ps1", "Remove-RecallWidgets.ps1", "UxTheme-Compat.ps1", "Explorer-Restart.ps1",
            "ClassicMenu.ps1", "OgdStart.ps1", "Performance-Patch.ps1", "ExplorerPatcherProfile.ps1", "Win10Style.ps1", "Shell-Patch.ps1",
            "New-RestorePoint.ps1", "Measure-Responsiveness.ps1", "Compare-Measurements.ps1", "Set-PowerShellPolicy.ps1", "Remove-All.ps1", "AeroLite.ps1",
        };
        static readonly string[] Only51 = { "New-RestorePoint.ps1", "Remove-RecallWidgets.ps1" };   // Appx / restore cmdlets: 5.1 only

        // ------------------------------------------------------------------ where things are
        static string modulesDir;
        /// <summary>The folder with the PowerShell modules: installed = the app folder, development = Patch\.</summary>
        public static string ModulesDir
        {
            get
            {
                if (modulesDir != null) return modulesDir;
                var env = Environment.GetEnvironmentVariable("OGD_RETROSHELL_MODULES");
                if (!string.IsNullOrEmpty(env) && File.Exists(Path.Combine(env, "Win10Icons.ps1"))) return modulesDir = env;
                var d = new DirectoryInfo(AppContext.BaseDirectory);
                for (int i = 0; d != null && i < 7; i++, d = d.Parent)
                {
                    if (File.Exists(Path.Combine(d.FullName, "Win10Icons.ps1"))) return modulesDir = d.FullName;
                    var p = Path.Combine(d.FullName, "Patch");
                    if (File.Exists(Path.Combine(p, "Win10Icons.ps1"))) return modulesDir = p;
                }
                return modulesDir = "";
            }
        }
        public static string Reports
        {
            get
            {
                var r = Environment.GetEnvironmentVariable("OGD_RETROSHELL_REPORTS");
                if (string.IsNullOrEmpty(r)) r = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), "OGD-RetroShell-reports");
                Directory.CreateDirectory(r);
                return r;
            }
        }
        static string OgdData => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "OGD", "RetroShell");
        static string Ps51 => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "System32", "WindowsPowerShell", "v1.0", "powershell.exe");
        static string pwsh;
        static string Pwsh
        {
            get
            {
                if (pwsh != null) return pwsh;
                if (Environment.GetEnvironmentVariable("OGD_RETROSHELL_PS") == "5") return pwsh = "";
                var c = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "PowerShell", "7", "pwsh.exe");
                if (File.Exists(c)) return pwsh = c;
                foreach (var dir in (Environment.GetEnvironmentVariable("PATH") ?? "").Split(';'))
                    try { var f = Path.Combine(dir.Trim(), "pwsh.exe"); if (dir.Length > 0 && File.Exists(f)) return pwsh = f; } catch { }
                return pwsh = "";
            }
        }
        public static IEnumerable<string> Missing() => Required.Where(m => ModulesDir.Length == 0 || !File.Exists(Path.Combine(ModulesDir, m)));

        // ------------------------------------------------------------------ events
        static string verboseFile;
        static readonly object vlock = new();
        public static void V(string line)
        {
            string l = DateTime.Now.ToString("HH:mm:ss.fff") + "  " + line;
            lock (vlock)
            {
                try
                {
                    verboseFile ??= Path.Combine(Reports, "verbose-" + DateTime.Now.ToString("yyyyMMdd-HHmmss") + ".log");
                    File.AppendAllText(verboseFile, l + Environment.NewLine, new UTF8Encoding(false));
                }
                catch { }
            }
            Program.Emit("v", new JsonObject { ["line"] = l });
        }
        /// <summary>Activity line: a text key the interface translates (same keys as the old launcher), plus arguments.</summary>
        static void Log(string key, params object[] args)
        {
            var a = new JsonArray(args.Select(x => (JsonNode)JsonValue.Create(x?.ToString() ?? "")).ToArray());
            Program.Emit("log", new JsonObject { ["k"] = key, ["a"] = a });
            V("== " + key + (args.Length > 0 ? " " + string.Join(" | ", args) : ""));
        }
        static void LogText(string text) { Program.Emit("log", new JsonObject { ["text"] = text }); V("== " + text); }

        // ------------------------------------------------------------------ run a module (hidden, streamed)
        public static ModuleResult Run(string script, params string[] args)
        {
            string file = Path.Combine(ModulesDir, script);
            string exe = Only51.Contains(script) || Pwsh.Length == 0 ? Ps51 : Pwsh;
            var psi = new ProcessStartInfo(exe)
            {
                UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true, RedirectStandardError = true,
                StandardOutputEncoding = Encoding.UTF8, StandardErrorEncoding = Encoding.UTF8, WorkingDirectory = ModulesDir,
            };
            foreach (var a in new[] { "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", file }.Concat(args)) psi.ArgumentList.Add(a);
            // Started from PowerShell 7 / other hosts, an inherited PSModulePath hides Windows PowerShell's own modules.
            psi.Environment.Remove("PSModulePath");
            V("> " + script + " " + string.Join(" ", args.Select(x => x.Contains(' ') ? "\"" + x + "\"" : x)) + "   [" + (exe == Ps51 ? "PowerShell 5.1" : "PowerShell 7") + "]");
            var r = new ModuleResult();
            if (!File.Exists(file)) { r.Code = 99; r.Err = "modulo mancante: " + script; V("ERR " + r.Err); return r; }
            var outB = new StringBuilder(); var errB = new StringBuilder();
            bool inJson = false;
            using var p = new Process { StartInfo = psi };
            // Modules print verbose lines, then their JSON report (a line that is just "{" or "["): only the verbose is shown.
            p.OutputDataReceived += (_, e) =>
            {
                if (e.Data == null) return;
                lock (outB) outB.AppendLine(e.Data);
                if (System.Text.RegularExpressions.Regex.IsMatch(e.Data, @"^[\{\[]\s*$")) inJson = true;
                if (!inJson && e.Data.Trim().Length > 0) V(e.Data);
            };
            p.ErrorDataReceived += (_, e) => { if (e.Data == null) return; lock (errB) errB.AppendLine(e.Data); if (e.Data.Trim().Length > 0) V("ERR " + e.Data); };
            p.Start(); p.BeginOutputReadLine(); p.BeginErrorReadLine();
            p.WaitForExit();
            r.Code = p.ExitCode; r.Out = outB.ToString(); r.Err = errB.ToString();
            V("< " + script + " exit " + r.Code);
            if (r.Code != 0 && !(script == "Performance-Patch.ps1" && r.Code == 2))
            {
                var first = string.Join(" / ", r.Err.Split('\n').Select(x => x.Trim()).Where(x => x.Length > 0).Take(3));
                LogText($"{script}: exit {r.Code} {Debloater.Clean(first)}".Trim());
            }
            return r;
        }
        static string RP(string name) => Path.Combine(Reports, name);
        static JsonNode Report(string name)
        {
            try { var f = RP(name); if (File.Exists(f)) return JsonNode.Parse(File.ReadAllText(f).TrimStart('﻿')); } catch { }
            return null;
        }
        static bool B(JsonNode n) => n is JsonValue v && v.TryGetValue<bool>(out var b) && b;
        static string S(JsonNode n) => n?.ToString() ?? "";

        // ------------------------------------------------------------------ state
        public static int State()
        {
            var sw = Stopwatch.StartNew();
            var data = new JsonObject { ["admin"] = Program.IsAdmin(), ["modules"] = ModulesDir, ["reports"] = Reports };
            var miss = Missing().ToList();
            data["missing"] = new JsonArray(miss.Select(m => (JsonNode)JsonValue.Create(m)).ToArray());
            if (miss.Count > 0) { Emit(data); return 2; }

            // Icons applied -> repair first (missing .ico copied back, values put back): it writes, so it goes alone.
            bool iconsOn = File.Exists(Path.Combine(OgdData, "Icons", "original-state.json"));
            if (iconsOn && File.Exists(Path.Combine(OgdData, "Icons", "guardiano.json")))
            {
                Run("Win10Icons.ps1", "-Action", "Repair", "-ReportPath", RP("icons-repair.json"));
                var rp = Report("icons-repair.json")?["Repaired"] as JsonArray;
                if (rp != null && rp.Count > 0) Log("IconsRepaired", rp.Count);
                var rf = Report("icons-repair.json")?["Refreshed"] as JsonArray;
                if (rf != null && rf.Count > 0) { Log("IconsRefreshed", rf.Count); RestartExplorer("-RebuildIconCache"); }
            }
            // Read-only checks in parallel: much faster than one after the other.
            var checks = new (string script, string[] args)[]
            {
                ("FlatLook.ps1", new[] { "-Action", "Inspect", "-ReportPath", RP("check-flat.json") }),
                ("ClassicMenu.ps1", new[] { "-Action", "Inspect", "-ReportPath", RP("check-menu.json") }),
                ("OgdStart.ps1", new[] { "-Action", "Inspect", "-ReportPath", RP("check-start.json") }),
                ("Performance-Patch.ps1", new[] { "-Action", "Inspect", "-ReportPath", RP("check-performance.json") }),
                ("Shell-Patch.ps1", new[] { "-Action", "Inspect", "-ReportPath", RP("check-shell.json") }),
                ("Win10Style.ps1", new[] { "-Action", "Inspect", "-ReportPath", RP("check-style.json") }),
                ("Remove-RecallWidgets.ps1", new[] { "-Action", "Inspect", "-ReportPath", RP("check-recallwidgets.json") }),
                ("UxTheme-Compat.ps1", new[] { "-ReportPath", RP("check-uxtheme.json") }),
                ("AeroLite.ps1", new[] { "-Action", "Inspect", "-ReportPath", RP("check-aero.json") }),
            };
            Parallel.ForEach(checks, new ParallelOptions { MaxDegreeOfParallelism = 4 }, c => Run(c.script, c.args));

            var fl = Report("check-flat.json");
            data["flat"] = new JsonObject { ["active"] = B(fl?["FlatActive"]), ["mode"] = S(fl?["ModeNow"]) };
            var m = Report("check-menu.json");
            data["menu"] = new JsonObject { ["active"] = B(m?["ClassicMenuActive"]), ["byEP"] = B(m?["ProvidedByExplorerPatcher"]), ["backup"] = B(m?["BackupPresent"]) };
            var st = Report("check-start.json");
            data["start"] = new JsonObject { ["installed"] = B(st?["Installed"]), ["running"] = B(st?["Running"]), ["runtime"] = S(st?["RuntimeVersion"]), ["built"] = B(st?["PackageBuilt"]) };
            var p = Report("check-performance.json");
            var items = (p?["Items"] as JsonArray)?.ToList() ?? new List<JsonNode>();
            int diff = items.Count(i => S(i?["Current"]) != S(i?["Target"]));
            data["perf"] = new JsonObject { ["match"] = items.Count - diff, ["total"] = items.Count, ["backup"] = B(p?["UserBackupPresent"]) };
            object sacV = null;
            try { using var k = Registry.LocalMachine.OpenSubKey(@"SYSTEM\CurrentControlSet\Control\CI\Policy"); sacV = k?.GetValue("VerifiedAndReputablePolicyState"); } catch { }
            data["sac"] = sacV is int sv ? (sv == 0 ? "Off" : sv == 1 ? "On" : sv == 2 ? "Evaluation" : "n/a") : "n/a";
            var sh = Report("check-shell.json");
            string dllPath = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "dxgi.dll");
            bool oldDll = File.Exists(dllPath) && FileVersionInfo.GetVersionInfo(dllPath).ProductName == "OGD RetroShell";
            data["dll"] = new JsonObject
            {
                ["state"] = S(sh?["InstalledState"]), ["canInstall"] = B(sh?["CanInstall"]), ["ours"] = oldDll,
                ["flatWindows"] = S(sh?["Settings"]?["FlatWindows"]) == "1",
                ["blockers"] = new JsonArray(((sh?["Blockers"] as JsonArray) ?? new JsonArray()).Select(x => (JsonNode)JsonValue.Create(S(x))).ToArray()),
                ["available"] = sh != null && (B(sh["CanInstall"]) || S(sh["InstalledState"]) == "Installed"),
            };
            var sty = Report("check-style.json");
            data["win10style"] = B(sty?["Win10StyleActive"]);
            string curTheme = "";
            try { using var k = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes"); curTheme = k?.GetValue("CurrentTheme") as string ?? ""; } catch { }
            string pcIcon = "";
            try { using var k = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Explorer\CLSID\{20D04FE0-3AEA-1069-A2D8-08002B30309D}\DefaultIcon"); pcIcon = k?.GetValue("") as string ?? ""; } catch { }
            var ir = Report("icons-apply.json");
            data["look"] = new JsonObject
            {
                ["theme"] = curTheme.Contains(@"\OGD RetroShell\", StringComparison.OrdinalIgnoreCase) ? Path.GetFileNameWithoutExtension(curTheme).Replace("OGD RetroShell - ", "") : "",
                ["icons"] = iconsOn, ["ogdIcons"] = pcIcon.Contains(@"OGD\RetroShell\Icons", StringComparison.OrdinalIgnoreCase),
                ["iconStyle"] = S(ir?["Style"]), ["systemWide"] = B(ir?["SystemWide"]),
                ["views"] = File.Exists(Path.Combine(OgdData, "FolderViews", "original-state.json")),
            };
            var aw = Report("check-recallwidgets.json");
            data["ai"] = aw == null ? null : new JsonObject { ["widgets"] = B(aw["WidgetsInstalled"]), ["recall"] = S(aw["Recall"]) };
            var ux = Report("check-uxtheme.json");
            data["ux"] = new JsonObject
            {
                ["installed"] = B(ux?["UltraUXThemePatcher"]?["Installed"]), ["version"] = S(ux?["UltraUXThemePatcher"]?["Version"]),
                ["thirdParty"] = B(ux?["Style"]?["ThirdParty"]), ["styleName"] = S(ux?["Style"]?["StyleName"]), ["notLoaded"] = B(ux?["Style"]?["NotLoaded"]),
            };
            if (B(ux?["Style"]?["NotLoaded"])) Log("StStyleNotLoaded");
            var ae = Report("check-aero.json");
            string dllVer = File.Exists(dllPath) ? FileVersionInfo.GetVersionInfo(dllPath).FileVersion ?? "" : "";
            data["aero"] = new JsonObject
            {
                ["active"] = B(ae?["Active"]), ["tint"] = S(ae?["Tint"]), ["strength"] = S(ae?["Strength"]), ["transparency"] = B(ae?["Transparency"]),
                ["dllVersion"] = dllVer, ["dllReady"] = oldDll && Version.TryParse(dllVer, out var dv) && dv >= new Version(1, 7, 1, 0),
            };
            data["applied"] = new[] { "FlatLook", "Icons", "Performance", "ClassicMenu" }.Any(x => File.Exists(Path.Combine(OgdData, x, "original-state.json")));
            V($"== Controllo completato in {sw.Elapsed.TotalSeconds:0.0} s");
            Emit(data);
            return 0;
        }
        static void Emit(JsonObject data) => Program.Emit("stato", new JsonObject { ["data"] = data });

        // ------------------------------------------------------------------ apply
        public static int Apply(JsonObject o)
        {
            bool O(string k) => o[k] is JsonValue v && v.TryGetValue<bool>(out var b) && b;
            string Sx(string k, string d) => o[k]?.ToString() ?? d;
            if (Missing().Any()) { Log("MissingFiles", string.Join(", ", Missing())); return 2; }
            string flatMode = Sx("flatMode", "Keep");
            Log("RestorePointStart");
            var r = Run("New-RestorePoint.ps1", "-ReportPath", RP("punto-ripristino.json"));
            var rp = Report("punto-ripristino.json");
            if (r.Code != 0 || rp == null || S(rp["Status"]) != "Verified") { Log("RestoreFail"); Done(false); return 3; }
            Log("RestoreOk", S(rp["SequenceNumber"]));
            bool dllToVerify = false; string dllSince = null;
            // Flat look first: the other modules save their own originals after it, so "Remove all" (reverse order) ends on the true original.
            if (O("flat")) { var fr = Run("FlatLook.ps1", "-Action", "Apply", "-Mode", flatMode, "-ReportPath", RP("flat-apply.json")); Log(fr.Code == 0 ? "FlatApplied" : "Failed", "FlatLook.ps1"); }
            if (O("theme"))
            {
                string themeMode = flatMode;
                if (themeMode == "Keep")
                {
                    object light = null;
                    try { using var k = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"); light = k?.GetValue("AppsUseLightTheme"); } catch { }
                    themeMode = light is int li && li == 0 ? "Dark" : "Light";
                }
                var targs = new List<string> { "-Action", "Apply", "-Mode", themeMode, "-Wallpaper", Sx("wall", "Onde").Replace(" ", "").Replace(":", ""), "-ReportPath", RP("theme-apply.json") };
                if (O("pack")) targs.Add("-ThemesPack");
                var tr = Run("Install-FlatTheme.ps1", targs.ToArray());
                if (O("pack") && tr.Code == 0) Log("PackInstalled");
                Log(tr.Code == 0 ? "ThemeApplied" : "Failed", "Install-FlatTheme.ps1");
            }
            if (O("icons"))
            {
                var ia = new List<string> { "-Action", "Apply", "-ReportPath", RP("icons-apply.json") };
                if (O("ogdIcons")) ia.Add("-IncludeOgdBranded");
                if (O("iconsAll")) ia.Add("-SystemWide");
                ia.AddRange(new[] { "-Style", Sx("iconStyle", "Modern") == "Light" ? "Light" : "Modern" });
                var icr = Run("Win10Icons.ps1", ia.ToArray());
                Log(icr.Code == 0 ? "IconsApplied" : "Failed", "Win10Icons.ps1");
            }
            if (O("menu")) { var mr = Run("ClassicMenu.ps1", "-Action", "Apply", "-ReportPath", RP("menu-apply.json")); Log(mr.Code == 0 ? "MenuApplied" : "Failed", "ClassicMenu.ps1"); }
            if (O("start"))
            {
                var sr = Run("OgdStart.ps1", "-Action", "Install", "-ReportPath", RP("start-install.json"));
                var sj = Report("start-install.json");
                if (S(sj?["Error"]) == "RuntimeMissing") Log("StartNoRuntime");
                else if (S(sj?["Error"]) == "PackageMissing") Log("StartNotBuilt");
                else Log(sr.Code == 0 ? "StartApplied" : "Failed", "OgdStart.ps1");
            }
            if (O("perf"))
            {
                var pr = Run("Performance-Patch.ps1", "-Action", "Apply", "-ReportPath", RP("performance-apply.json"));
                Log(pr.Code == 0 ? "PerfApplied" : pr.Code == 2 ? "PerfPartial" : "Failed", "Performance-Patch.ps1");
            }
            if (O("ai"))
            {
                var ar = Run("Remove-RecallWidgets.ps1", "-Action", "Apply", "-ReportPath", RP("recallwidgets-apply.json"));
                if (ar.Code == 0) { Log("AIApplied"); if (B(Report("recallwidgets-apply.json")?["RestartNeeded"])) Log("AIRestart"); } else Log("AIPartial");
            }
            if (O("dll"))
            {
                dllSince = DateTime.Now.ToString("o");
                var ir = Run("Shell-Patch.ps1", "-Action", "Install", "-ReportPath", RP("shell-install.json"));
                if (ir.Code == 0)
                {
                    var cfg = new List<string> { "-Action", "Configure", "-Profile", "Flat", "-ReportPath", RP("shell-configure.json") };
                    if (O("accent")) cfg.Add("-AccentBorder");
                    if (O("instant")) cfg.Add("-InstantWindows");
                    if (O("title")) cfg.Add("-AccentTitleBar");
                    if (O("everywhere")) cfg.Add("-FlatEverywhere");
                    var cr = Run("Shell-Patch.ps1", cfg.ToArray());
                    if (cr.Code == 0) { Log("DllApplied"); dllToVerify = true; } else Log("Failed", "Shell-Patch.ps1 Configure");
                }
                else Log("Failed", "Shell-Patch.ps1 Install");
            }
            // 1.7.1.0: Aero Lite after the flat look and the DLL layer: it turns the Windows transparency back on.
            if (O("aero"))
            {
                var ar2 = Run("AeroLite.ps1", "-Action", "Apply", "-Tint", Sx("aeroTint", "Aero"), "-Strength", Sx("aeroStrength", "Media"), "-ReportPath", RP("aero-apply.json"));
                Log(ar2.Code == 0 ? "AeroApplied" : "Failed", "AeroLite.ps1");
            }
            var rx = new List<string>();
            if (O("fast")) rx.Add("-ResetViews");
            if (O("icons")) rx.Add("-RebuildIconCache");
            RestartExplorer(rx.ToArray());
            if (dllToVerify)
            {
                // If Smart App Control / Code Integrity refused the DLL, take it away at once.
                Log("DllCheck");
                Thread.Sleep(6000);
                var vr = Run("Shell-Patch.ps1", "-Action", "Verify", "-Since", dllSince, "-ReportPath", RP("shell-verify.json"));
                if (vr.Code == 4)
                {
                    Log("DllBlocked");
                    Run("Shell-Patch.ps1", "-Action", "Configure", "-Profile", "Windows11");
                    Run("Shell-Patch.ps1", "-Action", "Uninstall", "-ReportPath", RP("shell-uninstall-blocked.json"));
                    RestartExplorer();
                }
                else Log(B(Report("shell-verify.json")?["Loaded"]) ? "DllOk" : "DllUnknown");
            }
            Log("AfterApply");
            Done(true);
            return 0;
        }

        // ------------------------------------------------------------------ remove all (same order as before)
        public static int RemoveAll()
        {
            if (Missing().Any()) { Log("MissingFiles", string.Join(", ", Missing())); return 2; }
            string dllPath = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "dxgi.dll");
            bool oldDll = File.Exists(dllPath) && FileVersionInfo.GetVersionInfo(dllPath).ProductName == "OGD RetroShell";
            if (Run("Win10Style.ps1", "-Action", "Rollback", "-ReportPath", RP("style-rollback.json")).Code == 0) Log("StyleRemoved");
            var er = Run("ExplorerPatcherProfile.ps1", "-Action", "Rollback", "-ReportPath", RP("explorerpatcher-rollback.json"));
            var epb = Report("explorerpatcher-rollback.json");
            if (er.Code == 0 && epb != null && !B(epb["BackupPresent"])) Log("EPRemoved");
            // Theme first: re-applying the old theme also resets mode/transparency, then Flat look restores the exact originals.
            if (Run("Install-FlatTheme.ps1", "-Action", "Remove", "-ReportPath", RP("theme-remove.json")).Code == 0) Log("ThemeRemoved");
            if (Run("Win10Icons.ps1", "-Action", "Rollback", "-ReportPath", RP("icons-rollback.json")).Code == 0) Log("IconsRemoved");
            if (File.Exists(Path.Combine(OgdData, "AeroLite", "original-state.json")) && Run("AeroLite.ps1", "-Action", "Rollback", "-ReportPath", RP("aero-rollback.json")).Code == 0) Log("AeroRemoved");
            Run("ClassicMenu.ps1", "-Action", "Rollback", "-ReportPath", RP("menu-rollback.json"));
            if (Directory.Exists(Path.Combine(OgdData, "Start", "bin")) && Run("OgdStart.ps1", "-Action", "Rollback", "-ReportPath", RP("start-rollback.json")).Code == 0) Log("StartRemoved");
            if (File.Exists(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), "OGD", "RetroShell", "RecallWidgets", "original-state.json")))
                Log(Run("Remove-RecallWidgets.ps1", "-Action", "Rollback", "-ReportPath", RP("recallwidgets-rollback.json")).Code == 0 ? "AIRemoved" : "AIPartial");
            if (Run("Performance-Patch.ps1", "-Action", "Rollback", "-ReportPath", RP("performance-rollback.json")).Code == 2) Log("PerfPartialRemove");
            if (Run("FlatLook.ps1", "-Action", "Rollback", "-ReportPath", RP("flat-rollback.json")).Code == 0) Log("FlatRemoved");
            if (oldDll)
            {
                Run("Shell-Patch.ps1", "-Action", "Configure", "-Profile", "Windows11");
                Run("Shell-Patch.ps1", "-Action", "Uninstall", "-ReportPath", RP("old-dll-removal.json"));
                Log("DllRemoved");
            }
            RestartExplorer("-RestoreViews", "-RebuildIconCache");
            Log("Removed");
            Done(true);
            return 0;
        }

        // ------------------------------------------------------------------ File Explorer
        public static void RestartExplorer(params string[] extra)
        {
            Log("Explorer");
            try { using var k = Registry.CurrentUser.OpenSubKey(@"Software\OGD\RetroShell\Shell", true); k?.SetValue("CrashCount", 0, RegistryValueKind.DWord); } catch { }
            var xr = Run("Explorer-Restart.ps1", new[] { "-Action", "Restart", "-ReportPath", RP("explorer-restart.json") }.Concat(extra).ToArray());
            // Safety net: never leave the user without a desktop (and never start File Explorer as administrator).
            int session = Process.GetCurrentProcess().SessionId;
            bool Running() => Process.GetProcessesByName("explorer").Any(x => { try { return x.SessionId == session; } catch { return false; } });
            var t0 = DateTime.Now;
            while (!Running() && (DateTime.Now - t0).TotalSeconds < 3) Thread.Sleep(100);
            if (!Running())
            {
                if (Program.IsAdmin())
                    Debloater.PowerShell("$t='OGD RetroShell - Esplora risorse';" +
                        "Register-ScheduledTask -TaskName $t -Action (New-ScheduledTaskAction -Execute (Join-Path $env:WINDIR 'explorer.exe')) " +
                        "-Principal (New-ScheduledTaskPrincipal -UserId ([Security.Principal.WindowsIdentity]::GetCurrent().Name) -LogonType Interactive -RunLevel Limited) -Force | Out-Null;" +
                        "Start-ScheduledTask -TaskName $t; Start-Sleep -Seconds 2; Unregister-ScheduledTask -TaskName $t -Confirm:$false -ErrorAction SilentlyContinue");
                else Process.Start(new ProcessStartInfo(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "explorer.exe")) { UseShellExecute = true });
                V("explorer.exe riavviato dal motore");
            }
            if (xr.Code != 0) Log("Failed", "Explorer-Restart.ps1");
        }
        public static int ExplorerOnly() { Log("ExplorerTip"); RestartExplorer("-RebuildIconCache"); Log("ExplorerRestarted"); Done(true); return 0; }

        // ------------------------------------------------------------------ measure
        public static int Measure(string label)
        {
            label = System.Text.RegularExpressions.Regex.Replace(label ?? "", @"[^\w-]", "");
            if (label.Length == 0) label = "misura-" + DateTime.Now.ToString("HHmm");
            Log("Measuring");
            var mr = Run("Measure-Responsiveness.ps1", "-Label", label, "-OutFolder", Reports);
            if (mr.Code != 0) { Log("Failed", "Measure-Responsiveness.ps1"); Done(false); return 1; }
            Log("MeasureDone", Reports);
            // After a "dopo" measurement, compare it at once with the latest "prima" one.
            if (label.StartsWith("dopo", StringComparison.OrdinalIgnoreCase) && Directory.GetFiles(Reports, "misura-prima*.json").Length > 0)
            {
                var cr = Run("Compare-Measurements.ps1", "-Folder", Reports, "-Before", "prima", "-After", "dopo");
                if (cr.Code == 0) foreach (var l in cr.Out.Split('\n').Select(x => x.TrimEnd()).Where(x => x.Trim().Length > 0)) LogText(l);
            }
            Done(true);
            return 0;
        }
        public static string SuggestedLabel(string version)
        {
            bool applied = new[] { "FlatLook", "Icons", "Performance", "ClassicMenu" }.Any(x => File.Exists(Path.Combine(OgdData, x, "original-state.json")));
            return (applied ? "dopo" : "prima") + "-" + version.Split(' ')[0] + "-" + DateTime.Now.ToString("HHmm");
        }

        // ------------------------------------------------------------------ PowerShell limits while the app is open
        /// <summary>Lifts the PowerShell limits and starts the guardian: a hidden Windows PowerShell that waits for the
        /// app (pid) to end in ANY way (closed, killed, crash) and then puts the original limits back.</summary>
        public static int PolicyApply(int pid)
        {
            V("== Limiti di PowerShell tolti finche l'app e aperta...");
            var r = Run("Set-PowerShellPolicy.ps1", "-Action", "Apply", "-ReportPath", RP("powershell-apply.json"));
            if (r.Code != 0) return r.Code;
            string script = Path.Combine(ModulesDir, "Set-PowerShellPolicy.ps1").Replace("'", "''");
            string guard = $"try {{ Wait-Process -Id {pid} -ErrorAction SilentlyContinue }} catch {{ }}; Start-Sleep -Seconds 2; & '{script}' -Action Rollback -Quiet";
            var psi = new ProcessStartInfo(Ps51) { UseShellExecute = false, CreateNoWindow = true };
            foreach (var a in new[] { "-NoProfile", "-WindowStyle", "Hidden", "-ExecutionPolicy", "Bypass", "-Command", guard }) psi.ArgumentList.Add(a);
            try { Process.Start(psi); V("== Guardiano attivo: i limiti di PowerShell tornano come prima anche se l'app viene chiusa a forza."); }
            catch (Exception ex) { V("guardiano non avviato: " + ex.Message); }
            return 0;
        }
        public static int PolicyRollback()
        {
            V("== Chiusura: ripristino dei limiti di PowerShell originali...");
            return Run("Set-PowerShellPolicy.ps1", "-Action", "Rollback", "-ReportPath", RP("powershell-rollback.json")).Code;
        }

        // ------------------------------------------------------------------ disclaimer (same registry key as before)
        const string DisclaimerVersion = "1";
        const string DisclaimerKey = @"Software\OGD\RetroShell\Disclaimer";
        public static int Disclaimer(string action, string lang, string version)
        {
            if (action == "stato")
            {
                bool ok = false;
                try { using var k = Registry.CurrentUser.OpenSubKey(DisclaimerKey); ok = k != null && Convert.ToInt32(k.GetValue("Accepted") ?? 0) == 1 && (k.GetValue("DisclaimerVersion") as string) == DisclaimerVersion; } catch { }
                string file = Path.Combine(ModulesDir, lang == "en" ? "README-FIRST.txt" : "LEGGIMI-PRIMA.txt");
                Program.Emit("liberatoria", new JsonObject { ["accepted"] = ok, ["text"] = File.Exists(file) ? File.ReadAllText(file) : null });
                return 0;
            }
            string now = DateTime.Now.ToString("o");
            using (var k = Registry.CurrentUser.CreateSubKey(DisclaimerKey))
            {
                k.SetValue("Accepted", 1, RegistryValueKind.DWord); k.SetValue("DisclaimerVersion", DisclaimerVersion);
                k.SetValue("AcceptedOn", now); k.SetValue("AppVersion", version ?? ""); k.SetValue("Language", lang ?? "it");
            }
            try
            {
                Directory.CreateDirectory(OgdData);
                var j = new JsonObject { ["Accepted"] = true, ["DisclaimerVersion"] = DisclaimerVersion, ["AcceptedOn"] = now, ["AppVersion"] = version, ["Language"] = lang, ["User"] = Environment.UserName, ["Computer"] = Environment.MachineName };
                File.WriteAllText(Path.Combine(OgdData, "liberatoria-accettata.json"), j.ToJsonString(new JsonSerializerOptions { WriteIndented = true }), new UTF8Encoding(false));
            }
            catch { }
            Program.Emit("liberatoria", new JsonObject { ["accepted"] = true });
            return 0;
        }

        static void Done(bool ok) => Program.Emit("done", new JsonObject { ["ok"] = ok });
    }
}
