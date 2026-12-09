// OGD RetroShell - OGD Start: entry point.
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
//
//   OGD-Start.exe                 resident Start menu (one instance; a second start just opens the menu)
//   OGD-Start.exe --mostra        open the menu now (starts the resident instance if needed)
//   OGD-Start.exe --impostazioni  open the "Impostazioni OGD" panel
//   OGD-Start.exe --exit          close the resident instance (used by the patch's Rollback)
//   OGD-Start.exe --selftest <f>  headless check for CI: writes a JSON report to <f>
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Threading;
using System.Windows;

namespace OGD.Start
{
    internal static class Program
    {
        const string MutexName = @"Local\OGD.RetroShell.Start";
        const string ShowEvent = @"Local\OGD.RetroShell.Start.Show";
        const string ExitEvent = @"Local\OGD.RetroShell.Start.Exit";

        [STAThread]
        static int Main(string[] args)
        {
            L.Load();
            string a0 = args.Length > 0 ? args[0].ToLowerInvariant() : "";

            if (a0 == "--selftest") return SelfTest(args.Length > 1 ? args[1] : Path.Combine(Path.GetTempPath(), "ogd-start-selftest.json"));

            if (a0 == "--exit")
            {
                if (EventWaitHandle.TryOpenExisting(ExitEvent, out var ev)) { ev.Set(); ev.Dispose(); }
                return 0;
            }

            if (a0 == "--impostazioni" || a0 == "--settings")
            {
                var app = new Application { ShutdownMode = ShutdownMode.OnMainWindowClose };
                var w = new SettingsWindow();
                return app.Run(w);
            }

            // Resident Start menu: a single instance per user session.
            using var mutex = new Mutex(true, MutexName, out bool first);
            if (!first)
            {
                if (EventWaitHandle.TryOpenExisting(ShowEvent, out var ev)) { ev.Set(); ev.Dispose(); }
                return 0;
            }
            return RunResident(a0 == "--mostra" || a0 == "--show");
        }

        static int RunResident(bool showNow)
        {
            Log.Write("OGD Start avviato");
            var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
            StartWindow win = null;
            KeyboardHook hook = null;
            var show = new EventWaitHandle(false, EventResetMode.AutoReset, ShowEvent);
            var exit = new EventWaitHandle(false, EventResetMode.AutoReset, ExitEvent);

            void Toggle()
            {
                // A new window when the light/dark choice changed: simpler and safer than restyling in place.
                if (win != null && win.Dark != Theme.Current().Dark) { win.Close(); win = null; }
                if (win == null) { win = new StartWindow(); if (AppCatalog.Apps.Count > 0) win.AppsLoaded(); }
                win.Toggle();
            }

            app.Startup += (_, _) =>
            {
                win = new StartWindow();
                AppCatalog.Refresh(() => app.Dispatcher.BeginInvoke(new Action(() => win?.AppsLoaded())));
                hook = new KeyboardHook(app.Dispatcher, Toggle);
                if (showNow) Toggle();

                // Waits for "--mostra"/second start and "--exit" without polling.
                var waiter = new Thread(() =>
                {
                    var handles = new WaitHandle[] { show, exit };
                    while (true)
                    {
                        int i = WaitHandle.WaitAny(handles);
                        if (i == 0) app.Dispatcher.BeginInvoke(new Action(() => { if (win == null || !win.IsVisible) Toggle(); else win.Activate(); }));
                        else { app.Dispatcher.BeginInvoke(new Action(app.Shutdown)); return; }
                    }
                }) { IsBackground = true };
                waiter.Start();

                // New programs installed: refresh the list every time Windows changes the Start menu folders.
                WatchStartMenu(() => AppCatalog.Refresh(() => app.Dispatcher.BeginInvoke(new Action(() => win?.AppsLoaded()))));
            };
            app.Exit += (_, _) => { hook?.Dispose(); Log.Write("OGD Start chiuso"); };
            app.DispatcherUnhandledException += (_, e) => { Log.Write("errore: " + e.Exception); e.Handled = true; };
            return app.Run();
        }

        static readonly List<FileSystemWatcher> watchers = new();
        static Timer debounce;

        static void WatchStartMenu(Action changed)
        {
            foreach (var dir in new[]
            {
                Environment.GetFolderPath(Environment.SpecialFolder.StartMenu),
                Environment.GetFolderPath(Environment.SpecialFolder.CommonStartMenu),
            })
            {
                try
                {
                    if (!Directory.Exists(dir)) continue;
                    var w = new FileSystemWatcher(dir) { IncludeSubdirectories = true, EnableRaisingEvents = true };
                    FileSystemEventHandler h = (_, _) => { debounce?.Dispose(); debounce = new Timer(_ => changed(), null, 3000, Timeout.Infinite); };
                    w.Created += h; w.Deleted += h; w.Renamed += (s, e) => h(s, e);
                    watchers.Add(w);
                }
                catch (Exception ex) { Log.Write("cartella Start non osservata " + dir + ": " + ex.Message); }
            }
        }

        /// <summary>Headless check for CI: catalog, categories, settings links, windows build.</summary>
        static int SelfTest(string outFile)
        {
            var r = new Dictionary<string, object>();
            int fails = 0;
            void Check(string name, bool ok, object detail = null) { r[name] = new { ok, detail }; if (!ok) fails++; }

            // Categories: whole-word rules.
            Check("cat_word", Categories.Guess("Microsoft Word", "Microsoft.Office.WINWORD.EXE.15") == "Produttivita", Categories.Guess("Microsoft Word", ""));
            Check("cat_password_not_word", Categories.Guess("Password Manager", "x") != "Produttivita", Categories.Guess("Password Manager", "x"));
            Check("cat_steam", Categories.Guess("Steam", "Valve.Steam") == "Giochi", Categories.Guess("Steam", "Valve.Steam"));
            Check("cat_vscode", Categories.Guess("Visual Studio Code", "Microsoft.VisualStudioCode") == "Sviluppo", Categories.Guess("Visual Studio Code", ""));
            Check("hidden_uninstall", Categories.IsHidden("Uninstall Foo"));

            // Settings links: all present and well-formed.
            var pages = SettingsCatalog.Pages();
            var entries = pages.SelectMany(p => p.Items).ToList();
            Check("settings_pages", pages.Count >= 12, pages.Count);
            Check("settings_links", entries.All(e => !string.IsNullOrWhiteSpace(e.Target) && (e.Target.StartsWith("ms-settings:") || e.Target.Contains('.'))),
                  entries.Where(e => string.IsNullOrWhiteSpace(e.Target)).Select(e => e.Title).ToArray());

            // Apps from shell:AppsFolder (real Windows only).
            var done = new ManualResetEventSlim();
            AppCatalog.Refresh(() => done.Set(), 24);
            bool loaded = done.Wait(TimeSpan.FromSeconds(60));
            Check("apps_loaded", loaded && AppCatalog.Apps.Count > 0, AppCatalog.Apps.Count);
            r["apps_by_category"] = AppCatalog.Apps.GroupBy(a => a.Category).ToDictionary(g => g.Key, g => g.Count());
            r["apps_with_icon"] = AppCatalog.Apps.Count(a => a.Icon != null);

            // Windows can be built (no show), light and dark.
            try
            {
                var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
                var s = new StartWindow(); s.AppsLoaded();
                var p = new SettingsWindow();
                Check("windows_built", s.Content != null && p.Content != null);
                // 1.7.2.0: the themed menus (power, user, app) are built from XAML only when opened: build them here.
                var look = s.MenuLookForTest();
                var cm = new System.Windows.Controls.ContextMenu();
                cm.Resources.MergedDictionaries.Add(look);
                cm.Items.Add(new System.Windows.Controls.MenuItem { Header = "x" });
                Check("menu_look", look[typeof(System.Windows.Controls.ContextMenu)] is Style && look[typeof(System.Windows.Controls.MenuItem)] is Style
                    && look[System.Windows.Controls.MenuItem.SeparatorStyleKey] is Style);
                s.Close(); p.Close();
            }
            catch (Exception ex) { Check("windows_built", false, ex.Message); }

            r["fails"] = fails;
            r["version"] = typeof(Program).Assembly.GetName().Version?.ToString();
            try { File.WriteAllText(outFile, JsonSerializer.Serialize(r, new JsonSerializerOptions { WriteIndented = true })); } catch { }
            Console.WriteLine(JsonSerializer.Serialize(r));
            return fails == 0 ? 0 : 1;
        }
    }
}
