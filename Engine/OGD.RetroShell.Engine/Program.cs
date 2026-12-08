// OGD RetroShell - Engine: command line used by the Electron interface.
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
//
//   OGD-RetroShell-Engine.exe stato                                 -> one JSON object: catalog + current state
//   OGD-RetroShell-Engine.exe applica --voci a,b,c [--senza-ripristino] [--prova]
//   OGD-RetroShell-Engine.exe ripristina --file <backup.json>
//   OGD-RetroShell-Engine.exe selftest                              -> checks the catalog (CI)
// "applica" and "ripristina" print one JSON object per line (events), so the interface shows live progress.
using System;
using System.IO;
using System.Linq;
using System.Security.Principal;
using System.Text;
using System.Text.Json.Nodes;

namespace OGD.RetroShell.Engine
{
    internal static class Program
    {
        static readonly object gate = new();
        public static string Version => (System.Reflection.Assembly.GetExecutingAssembly()
            .GetCustomAttributes(typeof(System.Reflection.AssemblyInformationalVersionAttribute), false)
            .FirstOrDefault() as System.Reflection.AssemblyInformationalVersionAttribute)?.InformationalVersion?.Split('+')[0] ?? "1.7.0.0 PRE-ALPHA";

        static int Main(string[] args)
        {
            Console.OutputEncoding = new UTF8Encoding(false);
            string cmd = args.Length > 0 ? args[0].ToLowerInvariant() : "";
            try
            {
                switch (cmd)
                {
                    case "stato":
                    case "state":
                        Console.WriteLine(Debloater.State().ToJsonString());
                        return 0;
                    case "applica":
                    case "apply":
                        string ids = Arg(args, "--voci") ?? Arg(args, "--items") ?? "";
                        return Debloater.Apply(ids.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries),
                                               !args.Contains("--senza-ripristino"), args.Contains("--prova"));
                    case "ripristina":
                    case "rollback":
                        string f = Arg(args, "--file");
                        if (f == null || !File.Exists(f)) { Emit("error", new JsonObject { ["msg"] = "backup non trovato: " + f }); return 2; }
                        return Debloater.Rollback(f);
                    case "selftest":
                        return SelfTest();
                    // ---- the patch (what the old PowerShell launcher did)
                    case "patch-stato":
                        return PatchEngine.State();
                    case "patch-applica":
                        string opt = Arg(args, "--opzioni") ?? "";
                        var o = JsonNode.Parse(Encoding.UTF8.GetString(Convert.FromBase64String(opt))).AsObject();
                        return PatchEngine.Apply(o);
                    case "patch-rimuovi":
                        return PatchEngine.RemoveAll();
                    case "explorer":
                        return PatchEngine.ExplorerOnly();
                    case "misura":
                        return PatchEngine.Measure(Arg(args, "--etichetta"));
                    case "misura-etichetta":
                        Emit("etichetta", new JsonObject { ["label"] = PatchEngine.SuggestedLabel(Version) });
                        return 0;
                    case "policy-applica":
                        return PatchEngine.PolicyApply(int.Parse(Arg(args, "--pid") ?? "0"));
                    case "policy-ripristina":
                        return PatchEngine.PolicyRollback();
                    case "liberatoria":
                        return PatchEngine.Disclaimer(args.Length > 1 ? args[1] : "stato", Arg(args, "--lingua") ?? "it", Version);
                    case "versione":
                        Emit("versione", new JsonObject { ["version"] = Version, ["modules"] = PatchEngine.ModulesDir });
                        return 0;
                    default:
                        Console.Error.WriteLine("uso: stato | applica --voci a,b [--senza-ripristino] [--prova] | ripristina --file x | selftest | patch-stato | patch-applica --opzioni <base64> | patch-rimuovi | explorer | misura --etichetta x | policy-applica --pid n | policy-ripristina | liberatoria stato|accetta");
                        return 2;
                }
            }
            catch (Exception ex)
            {
                Emit("error", new JsonObject { ["msg"] = ex.Message });
                Log("errore " + cmd + ": " + ex);
                return 1;
            }
        }

        static string Arg(string[] a, string name)
        {
            int i = Array.FindIndex(a, x => x.Equals(name, StringComparison.OrdinalIgnoreCase));
            return i >= 0 && i + 1 < a.Length ? a[i + 1] : null;
        }

        public static void Emit(string type, JsonObject data)
        {
            data["type"] = type;
            lock (gate) { Console.WriteLine(data.ToJsonString()); Console.Out.Flush(); }
            Log(type + " " + data.ToJsonString());
        }

        public static void Log(string msg)
        {
            try
            {
                Directory.CreateDirectory(Debloater.DataDir);
                File.AppendAllText(Path.Combine(Debloater.DataDir, "debloater.log"), DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + "  " + msg + Environment.NewLine);
            }
            catch { }
        }

        public static bool IsAdmin()
        {
            using var id = WindowsIdentity.GetCurrent();
            return new WindowsPrincipal(id).IsInRole(WindowsBuiltInRole.Administrator);
        }

        /// <summary>Catalog checks: valid actions, nothing protected, profiles and groups known.</summary>
        static int SelfTest()
        {
            var cat = Debloater.LoadCatalog();
            int fails = 0;
            void Bad(string m) { fails++; Console.WriteLine("ERRORE " + m); }
            var groups = cat["groups"].AsArray().Select(g => (string)g["id"]).ToHashSet();
            var profiles = cat["profiles"].AsArray().Select(p => (string)p["id"]).ToHashSet();
            var seen = new System.Collections.Generic.HashSet<string>();
            foreach (JsonObject it in cat["items"].AsArray())
            {
                string id = (string)it["id"];
                if (!seen.Add(id)) Bad("id doppio " + id);
                if (!groups.Contains((string)it["group"])) Bad(id + ": gruppo sconosciuto");
                foreach (var p in it["profiles"].AsArray()) if (!profiles.Contains((string)p)) Bad(id + ": profilo sconosciuto " + p);
                if (it["title"]?["it"] == null || it["title"]?["en"] == null) Bad(id + ": titolo mancante");
                foreach (JsonObject a in it["actions"].AsArray())
                {
                    switch ((string)a["type"])
                    {
                        case "reg":
                            string k = (string)a["key"];
                            if (!(k.StartsWith("HKCU\\") || k.StartsWith("HKLM\\"))) Bad(id + ": chiave " + k);
                            if (a["name"] == null || a["value"] == null || a["kind"] == null) Bad(id + ": valore incompleto");
                            break;
                        case "service": if (Protected.Service((string)a["name"])) Bad(id + ": servizio PROTETTO nel catalogo " + a["name"]); break;
                        case "appx": if (Protected.App((string)a["name"])) Bad(id + ": app PROTETTA nel catalogo " + a["name"]); break;
                        case "task": if (!((string)a["path"]).StartsWith("\\")) Bad(id + ": percorso attivita"); break;
                        case "powerplan": if (!Guid.TryParse((string)a["plan"], out _)) Bad(id + ": piano"); break;
                        default: Bad(id + ": tipo " + a["type"]); break;
                    }
                }
            }
            // The protection list must catch the sensitive ones.
            foreach (var s in new[] { "wlidsvc", "OneSyncSvc_1a2b3", "XblAuthManager", "InstallService", "GamingServices", "TokenBroker" }) if (!Protected.Service(s)) Bad("non protetto: " + s);
            foreach (var p in new[] { "Microsoft.WindowsStore", "Microsoft.XboxApp", "Microsoft.GamingApp", "SpotifyAB.SpotifyMusic", "Microsoft.DesktopAppInstaller" }) if (!Protected.App(p)) Bad("app non protetta: " + p);
            // PowerShell 5.1 error records (#< CLIXML) must become one readable sentence.
            string clix = "#< CLIXML\r\n<Objs Version=\"1.1.0.1\" xmlns=\"http://schemas.microsoft.com/powershell/2004/04\"><S S=\"Error\">Remove-AppxPackage : Accesso negato._x000D__x000A_</S><S S=\"Error\">In riga:1 car:193_x000D__x000A_</S></Objs>";
            string clean = Debloater.Clean(clix);
            if (clean != "Remove-AppxPackage : Accesso negato.") Bad("CLIXML non ripulito: " + clean);
            // The widget item must not touch TaskbarDa (protected by Windows UCPD: always refused).
            if (cat["items"].ToJsonString().Contains("TaskbarDa")) Bad("TaskbarDa nel catalogo: Windows lo blocca");
            // The patch modules must be found next to the engine (installed) or in Patch\ (development).
            var miss = PatchEngine.Missing().ToList();
            if (miss.Count > 0) Bad("moduli della patch non trovati (" + PatchEngine.ModulesDir + "): " + string.Join(", ", miss));
            Console.WriteLine($"voci: {cat["items"].AsArray().Count}, errori: {fails}");
            return fails == 0 ? 0 : 1;
        }
    }
}
