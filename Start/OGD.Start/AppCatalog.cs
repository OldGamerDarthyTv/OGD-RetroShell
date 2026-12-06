// OGD RetroShell - OGD Start: installed programs and Store apps, sorted into categories.
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Threading;
using System.Windows.Media;

namespace OGD.Start
{
    internal sealed class AppEntry
    {
        public string Name;
        public string Id;          // parsing name inside shell:AppsFolder (AUMID for Store apps, path/KnownFolder path for programs)
        public string Category;
        public ImageSource Icon;
        public bool IsStoreApp => Id != null && Id.Contains('!');
        public override string ToString() => Name;
    }

    internal static class Categories
    {
        // Keys are stable (saved in categorie.json); titles are translated.
        public static readonly string[] Keys = { "Produttivita", "Social", "Creativita", "Utilita", "Intrattenimento", "Sviluppo", "Giochi", "Sistema", "Altro" };

        public static string Title(string key) => key switch
        {
            "Produttivita" => L.T("Produttività", "Productivity"),
            "Social" => "Social",
            "Creativita" => L.T("Creatività", "Creativity"),
            "Utilita" => L.T("Utilità e strumenti", "Utilities & Tools"),
            "Intrattenimento" => L.T("Intrattenimento", "Entertainment"),
            "Sviluppo" => L.T("Sviluppo", "Developer Tools"),
            "Giochi" => L.T("Giochi", "Games"),
            "Sistema" => L.T("Sistema", "System"),
            _ => L.T("Altro", "Other"),
        };

        // First match wins: more specific rules first.
        static readonly (string key, string[] words)[] Rules =
        {
            ("Sviluppo", new[] { "visual studio", "vs code", "code", "vscode", "github", "git", "git bash", "android studio", "intellij", "pycharm", "rider", "python", "node.js", "unity", "unreal", "godot", "postman", "docker", "wsl", "ubuntu", "notepad++", "sublime", "cmake", "dotnet", ".net", "sql server", "dbeaver", "hex", "x64dbg", "ghidra", "ilspy", "dnspy", "winmerge", "beyond compare", "putty", "winscp", "filezilla" }),
            ("Giochi", new[] { "steam", "epic games", "gog galaxy", "xbox", "battle.net", "ubisoft", "ea app", "ea desktop", "origin", "riot", "league of legends", "valorant", "minecraft", "roblox", "vortex", "mod organizer", "nexus", "rockstar", "skyrim", "fallout", "gta", "solitaire", "solitario", "playnite", "heroic", "retroarch", "dolphin", "pcsx2", "rpcs3", "yuzu", "ryujinx", "cemu", "game bar" }),
            ("Social", new[] { "whatsapp", "telegram", "discord", "facebook", "instagram", "messenger", "skype", "twitter", "tiktok", "signal", "slack", "teams", "zoom", "linkedin", "reddit", "threads", "snapchat", "viber", "wechat", "mastodon", "bluesky", "phone link", "collegamento al telefono" }),
            ("Creativita", new[] { "adobe", "photoshop", "illustrator", "premiere", "after effects", "lightroom", "acrobat", "indesign", "audition", "gimp", "blender", "krita", "inkscape", "paint", "clipchamp", "obs", "audacity", "fl studio", "ableton", "reaper", "cubase", "davinci", "resolve", "canva", "figma", "affinity", "capcut", "shotcut", "kdenlive", "handbrake", "meshy", "substance", "zbrush", "3ds max", "maya", "cinema 4d", "sketchup", "foto", "photos", "camera", "fotocamera", "voicemeeter", "streamlabs", "elgato" }),
            ("Intrattenimento", new[] { "netflix", "spotify", "youtube", "prime video", "disney", "vlc", "media player", "lettore multimediale", "film", "movies", "music", "musica", "twitch", "plex", "kodi", "itunes", "apple music", "apple tv", "deezer", "tidal", "crunchyroll", "dazn", "now tv", "raiplay", "mediaset" }),
            ("Produttivita", new[] { "word", "excel", "powerpoint", "outlook", "onenote", "office", "libreoffice", "writer", "calc", "impress", "notepad", "blocco note", "calendar", "calendario", "mail", "posta", "todo", "to do", "notion", "obsidian", "evernote", "pdf", "edge", "chrome", "firefox", "opera", "brave", "vivaldi", "thunderbird", "dropbox", "onedrive", "google drive", "translator", "traduttore", "sticky", "kurz", "claude", "chatgpt", "copilot", "gemini", "perplexity" }),
            ("Sistema", new[] { "impostazioni", "settings", "pannello di controllo", "control panel", "gestione attività", "task manager", "terminal", "terminale", "powershell", "prompt dei comandi", "command prompt", "esplora file", "file explorer", "sicurezza di windows", "windows security", "defender", "registro", "regedit", "gestione computer", "computer management", "gestione disco", "disk management", "monitoraggio", "monitor risorse", "resource monitor", "visualizzatore eventi", "event viewer", "servizi", "services", "configurazione di sistema", "msconfig", "informazioni di sistema", "system information", "pulizia disco", "disk cleanup", "deframmenta", "defragment", "ripristino", "recovery", "strumenti di windows", "windows tools", "windows update", "backup", "retroshell", "ogd" }),
            ("Utilita", new[] { "calcolatrice", "calculator", "orologio", "clock", "alarms", "sveglie", "strumento di cattura", "snipping", "cattura", "7-zip", "winrar", "peazip", "nanazip", "everything", "ccleaner", "iobit", "revo", "bulk", "powertoys", "autoruns", "process explorer", "hwinfo", "cpu-z", "gpu-z", "crystaldisk", "speccy", "rufus", "ventoy", "etcher", "keepass", "bitwarden", "1password", "anydesk", "teamviewer", "rustdesk", "virtualbox", "vmware", "hyper-v", "windirstat", "treesize", "meteo", "weather", "mappe", "maps", "registratore", "recorder", "lente", "magnifier", "tastiera", "keyboard", "assistente", "narrator", "quick assist", "assistenza rapida", "winget", "microsoft store", "utility", "tools" }),
        };

        // Not worth showing: uninstallers, readme, web links, help files.
        static readonly string[] Hidden = { "uninstall", "disinstalla", "readme", "leggimi", "license", "licenza", "release notes", "changelog", "help", "guida", "manual", "manuale", "website", "sito web", "documentation", "documentazione", "faq", "support", "supporto" };

        // Whole words only: "word" must not match "password", "line" not "online".
        static bool Has(string text, string word) =>
            System.Text.RegularExpressions.Regex.IsMatch(text, "(?<![\\p{L}\\p{N}])" + System.Text.RegularExpressions.Regex.Escape(word) + "(?![\\p{L}\\p{N}])");

        public static bool IsHidden(string name)
        {
            string n = name.ToLowerInvariant();
            return Hidden.Any(h => Has(n, h));
        }

        public static string Guess(string name, string id)
        {
            // Name first (what the user sees), then the program id (e.g. "Microsoft.WindowsCalculator_..!App").
            string n = (name ?? "").ToLowerInvariant(), i = (id ?? "").ToLowerInvariant().Replace('.', ' ').Replace('_', ' ').Replace('\\', ' ');
            foreach (var (key, words) in Rules)
                if (words.Any(w => Has(n, w))) return key;
            foreach (var (key, words) in Rules)
                if (words.Any(w => Has(i, w))) return key;
            return "Altro";
        }
    }

    internal static class AppCatalog
    {
        public static List<AppEntry> Apps = new();
        static Dictionary<string, string> overrides = new(StringComparer.OrdinalIgnoreCase);

        public static void LoadOverrides()
        {
            try
            {
                if (File.Exists(Paths.Categories))
                    overrides = JsonSerializer.Deserialize<Dictionary<string, string>>(File.ReadAllText(Paths.Categories)) ?? new();
                overrides = new Dictionary<string, string>(overrides, StringComparer.OrdinalIgnoreCase);
            }
            catch (Exception ex) { Log.Write("categorie.json non letto: " + ex.Message); }
        }

        public static void Move(AppEntry app, string key)
        {
            app.Category = key;
            overrides[app.Id] = key;
            try
            {
                Directory.CreateDirectory(Paths.StartData);
                File.WriteAllText(Paths.Categories, JsonSerializer.Serialize(overrides, new JsonSerializerOptions { WriteIndented = true }));
            }
            catch (Exception ex) { Log.Write("categorie.json non salvato: " + ex.Message); }
        }

        /// <summary>Enumerates shell:AppsFolder (the same list as "All apps" in Windows). Must run on an STA thread.</summary>
        static List<AppEntry> Enumerate()
        {
            var list = new List<AppEntry>();
            var t = Type.GetTypeFromProgID("Shell.Application");
            dynamic shell = Activator.CreateInstance(t);
            dynamic folder = shell.NameSpace("shell:::{4234d49b-0245-4df3-b780-3893943456e1}");
            if (folder == null) return list;
            foreach (dynamic item in folder.Items())
            {
                string name = null, id = null;
                try { name = (string)item.Name; id = (string)item.Path; } catch { }
                if (string.IsNullOrWhiteSpace(name) || string.IsNullOrWhiteSpace(id) || Categories.IsHidden(name)) continue;
                list.Add(new AppEntry { Name = name.Trim(), Id = id, IsStoreApp = id.Contains('!') });
            }
            return list;
        }

        /// <summary>Loads apps and icons on a background STA thread; calls back on completion.</summary>
        public static void Refresh(Action done, int iconPx = 32)
        {
            var th = new Thread(() =>
            {
                var sw = Stopwatch.StartNew();
                List<AppEntry> list;
                try { list = Enumerate(); }
                catch (Exception ex) { Log.Write("elenco app non letto: " + ex.Message); list = new(); }
                LoadOverrides();
                foreach (var a in list)
                {
                    a.Category = overrides.TryGetValue(a.Id, out var k) && Categories.Keys.Contains(k) ? k : Categories.Guess(a.Name, a.Id);
                    a.Icon = ShellIcons.Get("shell:AppsFolder\\" + a.Id, iconPx);
                }
                // Same name twice (e.g. a shortcut and the Store app): keep one.
                Apps = list.GroupBy(a => a.Name, StringComparer.OrdinalIgnoreCase).Select(g => g.First())
                           .OrderBy(a => a.Name, StringComparer.CurrentCultureIgnoreCase).ToList();
                Log.Write($"app caricate: {Apps.Count} in {sw.ElapsedMilliseconds} ms");
                done?.Invoke();
            });
            th.SetApartmentState(ApartmentState.STA);
            th.IsBackground = true;
            th.Start();
        }

        public static void Launch(AppEntry a, bool admin = false)
        {
            try
            {
                if (admin && !a.IsStoreApp)
                    Process.Start(new ProcessStartInfo("shell:AppsFolder\\" + a.Id) { UseShellExecute = true, Verb = "runas" });
                else
                    Process.Start(new ProcessStartInfo("explorer.exe", "\"shell:AppsFolder\\" + a.Id + "\"") { UseShellExecute = true });
            }
            catch (Exception ex) { Log.Write("avvio non riuscito " + a.Name + ": " + ex.Message); }
        }
    }
}
