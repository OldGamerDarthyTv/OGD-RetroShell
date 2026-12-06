// OGD RetroShell - Impostazioni OGD: a flat, square Settings panel that opens the real Windows pages.
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;

namespace OGD.Start
{
    internal sealed class SettingsEntry
    {
        public string Page, Title, Target, Icon, Glyph;
        public void Open()
        {
            try
            {
                if (Target.StartsWith("ms-settings:", StringComparison.OrdinalIgnoreCase) || !Target.Contains(' '))
                    Process.Start(new ProcessStartInfo(Target) { UseShellExecute = true });
                else
                {
                    int i = Target.IndexOf(' ');
                    Process.Start(new ProcessStartInfo(Target[..i], Target[(i + 1)..]) { UseShellExecute = true });
                }
            }
            catch (Exception ex) { Log.Write("impostazione non aperta " + Target + ": " + ex.Message); }
        }
    }

    internal sealed class SettingsPage
    {
        public string Key, Title, Icon, Glyph;
        public List<SettingsEntry> Items = new();
    }

    internal static class SettingsCatalog
    {
        static List<SettingsPage> pages;

        static SettingsPage P(string key, string it, string en, string icon, string glyph, params (string it, string en, string target, string icon, string glyph)[] items)
        {
            var p = new SettingsPage { Key = key, Title = L.T(it, en), Icon = icon, Glyph = glyph };
            foreach (var x in items) p.Items.Add(new SettingsEntry { Page = p.Title, Title = L.T(x.it, x.en), Target = x.target, Icon = x.icon, Glyph = x.glyph });
            return p;
        }

        public static List<SettingsPage> Pages()
        {
            if (pages != null) return pages;
            pages = new List<SettingsPage>
            {
                P("home", "Home", "Home", "Esplora-file\\Home.ico", "",
                    ("Schermo", "Display", "ms-settings:display", "Dispositivi\\Schermo.ico", ""),
                    ("Wi-Fi", "Wi-Fi", "ms-settings:network-wifi", "Dispositivi\\Wi-Fi.ico", ""),
                    ("Bluetooth e dispositivi", "Bluetooth & devices", "ms-settings:bluetooth", "Dispositivi\\Bluetooth.ico", ""),
                    ("Personalizzazione", "Personalization", "ms-settings:personalization", "Dispositivi\\Schermo.ico", ""),
                    ("App installate", "Installed apps", "ms-settings:appsfeatures", "Pannello\\Programmi-predefiniti.ico", ""),
                    ("Windows Update", "Windows Update", "ms-settings:windowsupdate", "Pannello\\Ripristino.ico", "")),
                P("sistema", "Sistema", "System", "Pannello\\Sistema.ico", "",
                    ("Schermo", "Display", "ms-settings:display", "Dispositivi\\Schermo.ico", ""),
                    ("Audio", "Sound", "ms-settings:sound", "Stati\\Audio-alto.ico", ""),
                    ("Notifiche", "Notifications", "ms-settings:notifications", "Comandi\\Notifiche.ico", ""),
                    ("Alimentazione e batteria", "Power & battery", "ms-settings:powersleep", "Comandi\\Alimentazione.ico", ""),
                    ("Archiviazione", "Storage", "ms-settings:storagesense", "Dispositivi\\Disco-locale.ico", ""),
                    ("Multitasking", "Multitasking", "ms-settings:multitasking", "Comandi\\Visualizzazione-attivita.ico", ""),
                    ("Appunti", "Clipboard", "ms-settings:clipboard", null, ""),
                    ("Risoluzione dei problemi", "Troubleshoot", "ms-settings:troubleshoot", null, ""),
                    ("Ripristino", "Recovery", "ms-settings:recovery", "Pannello\\Ripristino.ico", ""),
                    ("Attivazione", "Activation", "ms-settings:activation", null, ""),
                    ("Informazioni", "About", "ms-settings:about", "Pannello\\Sistema.ico", "")),
                P("dispositivi", "Bluetooth e dispositivi", "Bluetooth & devices", "Dispositivi\\Bluetooth.ico", "",
                    ("Dispositivi", "Devices", "ms-settings:bluetooth", "Dispositivi\\Bluetooth.ico", ""),
                    ("Stampanti e scanner", "Printers & scanners", "ms-settings:printers", "Dispositivi\\Stampante.ico", ""),
                    ("Mouse", "Mouse", "ms-settings:mousetouchpad", "Dispositivi\\Mouse.ico", ""),
                    ("Touchpad", "Touchpad", "ms-settings:devices-touchpad", null, ""),
                    ("Digitazione e tastiera", "Typing & keyboard", "ms-settings:typing", "Dispositivi\\Tastiera.ico", ""),
                    ("Penna e Windows Ink", "Pen & Windows Ink", "ms-settings:pen", null, ""),
                    ("Riproduzione automatica", "AutoPlay", "ms-settings:autoplay", "Dispositivi\\Chiavetta-USB.ico", ""),
                    ("USB", "USB", "ms-settings:usb", "Dispositivi\\Chiavetta-USB.ico", ""),
                    ("Fotocamere", "Cameras", "ms-settings:camera", null, "")),
                P("rete", "Rete e Internet", "Network & internet", "Dispositivi\\Rete.ico", "",
                    ("Wi-Fi", "Wi-Fi", "ms-settings:network-wifi", "Dispositivi\\Wi-Fi.ico", ""),
                    ("Ethernet", "Ethernet", "ms-settings:network-ethernet", "Dispositivi\\Ethernet.ico", ""),
                    ("VPN", "VPN", "ms-settings:network-vpn", null, ""),
                    ("Hotspot mobile", "Mobile hotspot", "ms-settings:network-mobilehotspot", null, ""),
                    ("Modalità aereo", "Airplane mode", "ms-settings:network-airplanemode", "Stati\\Modalita-aereo.ico", ""),
                    ("Proxy", "Proxy", "ms-settings:network-proxy", null, ""),
                    ("Impostazioni di rete avanzate", "Advanced network settings", "ms-settings:network-advancedsettings", "Dispositivi\\Rete.ico", "")),
                P("personalizzazione", "Personalizzazione", "Personalization", "Dispositivi\\Schermo.ico", "",
                    ("Sfondo", "Background", "ms-settings:personalization-background", "Tipi-di-file\\Immagine.ico", ""),
                    ("Colori", "Colors", "ms-settings:colors", null, ""),
                    ("Temi", "Themes", "ms-settings:themes", null, ""),
                    ("Schermata di blocco", "Lock screen", "ms-settings:lockscreen", null, ""),
                    ("Start", "Start", "ms-settings:personalization-start", null, ""),
                    ("Barra delle applicazioni", "Taskbar", "ms-settings:taskbar", null, ""),
                    ("Tipi di carattere", "Fonts", "ms-settings:fonts", "Pannello\\Caratteri.ico", "")),
                P("app", "App", "Apps", "Pannello\\Programmi-predefiniti.ico", "",
                    ("App installate", "Installed apps", "ms-settings:appsfeatures", "Pannello\\Programmi-predefiniti.ico", ""),
                    ("App predefinite", "Default apps", "ms-settings:defaultapps", "Pannello\\Programmi-predefiniti.ico", ""),
                    ("Avvio", "Startup", "ms-settings:startupapps", null, ""),
                    ("Funzionalità facoltative", "Optional features", "ms-settings:optionalfeatures", null, ""),
                    ("Programmi e funzionalità (classico)", "Programs and Features (classic)", "appwiz.cpl", "Cartelle\\Applicazione.ico", "")),
                P("account", "Account", "Accounts", "Cartelle\\Profilo-utente.ico", "",
                    ("Le tue info", "Your info", "ms-settings:yourinfo", "Cartelle\\Profilo-utente.ico", ""),
                    ("Opzioni di accesso", "Sign-in options", "ms-settings:signinoptions", "Pannello\\Gestione-credenziali.ico", ""),
                    ("Account e-mail", "Email & accounts", "ms-settings:emailandaccounts", null, ""),
                    ("Famiglia", "Family", "ms-settings:family-group", null, ""),
                    ("Altri utenti", "Other users", "ms-settings:otherusers", null, ""),
                    ("Backup di Windows", "Windows backup", "ms-settings:backup", "Pannello\\Cronologia-file.ico", "")),
                P("ora", "Data/ora e lingua", "Time & language", "Pannello\\Data-e-ora.ico", "",
                    ("Data e ora", "Date & time", "ms-settings:dateandtime", "Pannello\\Data-e-ora.ico", ""),
                    ("Lingua e area geografica", "Language & region", "ms-settings:regionlanguage", "Pannello\\Area-geografica.ico", ""),
                    ("Digitazione", "Typing", "ms-settings:typing", "Dispositivi\\Tastiera.ico", ""),
                    ("Riconoscimento vocale", "Speech", "ms-settings:speech", null, "")),
                P("giochi", "Giochi", "Gaming", null, "",
                    ("Game Bar", "Game Bar", "ms-settings:gaming-gamebar", null, ""),
                    ("Acquisizioni", "Captures", "ms-settings:gaming-gamedvr", null, ""),
                    ("Modalità gioco", "Game Mode", "ms-settings:gaming-gamemode", null, ""),
                    ("Grafica", "Graphics", "ms-settings:display-advancedgraphics", "Dispositivi\\Schermo.ico", "")),
                P("accessibilita", "Accessibilità", "Accessibility", "Pannello\\Accessibilita.ico", "",
                    ("Dimensioni del testo", "Text size", "ms-settings:easeofaccess-display", null, ""),
                    ("Effetti visivi", "Visual effects", "ms-settings:easeofaccess-visualeffects", null, ""),
                    ("Puntatore del mouse", "Mouse pointer", "ms-settings:easeofaccess-mousepointer", "Dispositivi\\Mouse.ico", ""),
                    ("Lente di ingrandimento", "Magnifier", "ms-settings:easeofaccess-magnifier", null, ""),
                    ("Contrasto", "Contrast themes", "ms-settings:easeofaccess-highcontrast", null, ""),
                    ("Assistente vocale", "Narrator", "ms-settings:easeofaccess-narrator", null, ""),
                    ("Tastiera", "Keyboard", "ms-settings:easeofaccess-keyboard", "Dispositivi\\Tastiera.ico", "")),
                P("privacy", "Privacy e sicurezza", "Privacy & security", "Pannello\\Gestione-credenziali.ico", "",
                    ("Sicurezza di Windows", "Windows Security", "ms-settings:windowsdefender", "Comandi\\Sicurezza-di-Windows.ico", ""),
                    ("Trova il mio dispositivo", "Find my device", "ms-settings:findmydevice", null, ""),
                    ("Per sviluppatori", "For developers", "ms-settings:developers", null, ""),
                    ("Generale", "General", "ms-settings:privacy-general", null, ""),
                    ("Posizione", "Location", "ms-settings:privacy-location", null, ""),
                    ("Fotocamera", "Camera", "ms-settings:privacy-webcam", null, ""),
                    ("Microfono", "Microphone", "ms-settings:privacy-microphone", null, ""),
                    ("Diagnostica e feedback", "Diagnostics & feedback", "ms-settings:privacy-feedback", null, "")),
                P("update", "Windows Update", "Windows Update", "Pannello\\Ripristino.ico", "",
                    ("Windows Update", "Windows Update", "ms-settings:windowsupdate", "Pannello\\Ripristino.ico", ""),
                    ("Cronologia aggiornamenti", "Update history", "ms-settings:windowsupdate-history", null, ""),
                    ("Opzioni avanzate", "Advanced options", "ms-settings:windowsupdate-options", null, ""),
                    ("Programma Windows Insider", "Windows Insider Program", "ms-settings:windowsinsider", null, "")),
                P("classico", "Pannello classico", "Classic panel", "Comandi\\Pannello-di-controllo.ico", "",
                    ("Pannello di controllo", "Control Panel", "control.exe", "Comandi\\Pannello-di-controllo.ico", ""),
                    ("Gestione dispositivi", "Device Manager", "devmgmt.msc", "Pannello\\Gestione-dispositivi.ico", ""),
                    ("Strumenti di Windows", "Windows Tools", "control.exe admintools", "Pannello\\Strumenti-di-Windows.ico", ""),
                    ("Connessioni di rete", "Network Connections", "ncpa.cpl", "Dispositivi\\Ethernet.ico", ""),
                    ("Opzioni risparmio energia", "Power Options", "powercfg.cpl", "Comandi\\Alimentazione.ico", ""),
                    ("Proprietà di sistema avanzate", "Advanced system settings", "SystemPropertiesAdvanced.exe", "Pannello\\Sistema.ico", ""),
                    ("Audio (classico)", "Sound (classic)", "mmsys.cpl", "Stati\\Audio-alto.ico", ""),
                    ("Gestione attività", "Task Manager", "taskmgr.exe", "Comandi\\Gestione-attivita.ico", "")),
            };
            return pages;
        }

        public static IEnumerable<SettingsEntry> All() => Pages().Skip(1).SelectMany(p => p.Items);
    }

    internal sealed class SettingsWindow : Window
    {
        readonly Theme th = Theme.Current();
        readonly ListBox nav = new();
        readonly TextBlock pageTitle = new();
        readonly StackPanel rows = new();
        readonly TextBox find = new();
        readonly TextBlock findHint = new();

        public SettingsWindow()
        {
            Title = L.T("Impostazioni", "Settings");
            Width = 980; Height = 680; MinWidth = 720; MinHeight = 480;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            FontFamily = new FontFamily("Segoe UI"); FontSize = 14;
            Background = th.Back; Foreground = th.Text;
            UseLayoutRounding = true;
            var ico = PackIcons.Get("Comandi\\Impostazioni.ico", 32); if (ico != null) Icon = ico;
            SourceInitialized += (_, _) => Dwm.Flat(this, th.Dark);
            Build();
            nav.SelectedIndex = 1;   // "Sistema", as in the reference picture
        }

        void Build()
        {
            var root = new Grid();
            root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(290) });
            root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

            // left column
            var left = new DockPanel { Margin = new Thickness(18, 18, 12, 18), LastChildFill = true };
            var user = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(4, 0, 0, 16) };
            var avatar = new Ellipse32(PackIcons.Get("Cartelle\\Profilo-utente.ico", 48), th).Element;
            ((FrameworkElement)avatar).Width = 52; ((FrameworkElement)avatar).Height = 52;
            user.Children.Add(avatar);
            user.Children.Add(new TextBlock { Text = Environment.UserName, FontSize = 16, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(14, 0, 0, 0), Foreground = th.Text });
            DockPanel.SetDock(user, Dock.Top); left.Children.Add(user);

            var findBox = new Border { BorderBrush = th.Border, BorderThickness = new Thickness(1), Background = th.Input, Height = 34, Margin = new Thickness(0, 0, 0, 14) };
            var fg = new Grid();
            fg.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(32) });
            fg.ColumnDefinitions.Add(new ColumnDefinition());
            fg.Children.Add(Glyph("", 13, HorizontalAlignment.Center));
            find.BorderThickness = new Thickness(0); find.Background = Brushes.Transparent; find.Foreground = th.Text; find.CaretBrush = th.Text; find.VerticalContentAlignment = VerticalAlignment.Center;
            findHint.Text = L.T("Trova un'impostazione", "Find a setting"); findHint.Foreground = th.SubText; findHint.VerticalAlignment = VerticalAlignment.Center; findHint.IsHitTestVisible = false; findHint.Margin = new Thickness(3, 0, 0, 0);
            Grid.SetColumn(find, 1); Grid.SetColumn(findHint, 1);
            fg.Children.Add(findHint); fg.Children.Add(find);
            findBox.Child = fg;
            find.TextChanged += (_, _) => { findHint.Visibility = find.Text.Length > 0 ? Visibility.Collapsed : Visibility.Visible; if (find.Text.Trim().Length > 0) ShowSearch(find.Text.Trim()); else ShowPage(nav.SelectedItem as SettingsPage); };
            DockPanel.SetDock(findBox, Dock.Top); left.Children.Add(findBox);

            nav.BorderBrush = th.Border; nav.BorderThickness = new Thickness(1); nav.Background = th.Panel; nav.Foreground = th.Text;
            ScrollViewer.SetHorizontalScrollBarVisibility(nav, System.Windows.Controls.ScrollBarVisibility.Disabled);
            nav.ItemContainerStyle = NavItemStyle();
            foreach (var p in SettingsCatalog.Pages()) nav.Items.Add(p);
            nav.ItemTemplate = NavTemplate();
            nav.SelectionChanged += (_, _) => { if (nav.SelectedItem is SettingsPage p) { find.Text = ""; ShowPage(p); } };
            left.Children.Add(nav);
            root.Children.Add(left);

            // right column
            var right = new DockPanel { Margin = new Thickness(18, 18, 24, 18) };
            pageTitle.FontSize = 30; pageTitle.FontWeight = FontWeights.SemiBold; pageTitle.Margin = new Thickness(0, 6, 0, 18); pageTitle.Foreground = th.Text;
            DockPanel.SetDock(pageTitle, Dock.Top); right.Children.Add(pageTitle);
            var sv = new ScrollViewer { VerticalScrollBarVisibility = System.Windows.Controls.ScrollBarVisibility.Auto, Content = rows };
            right.Children.Add(sv);
            Grid.SetColumn(right, 1); root.Children.Add(right);

            // a thin divider like the reference picture
            var div = new Border { Width = 1, Background = th.Border, HorizontalAlignment = HorizontalAlignment.Right };
            root.Children.Add(div);
            Content = root;
        }

        void ShowPage(SettingsPage p)
        {
            if (p == null) return;
            pageTitle.Text = p.Title;
            rows.Children.Clear();
            foreach (var e in p.Items) rows.Children.Add(Row(e, false));
        }

        void ShowSearch(string q)
        {
            pageTitle.Text = L.T("Risultati per", "Results for") + " “" + q + "”";
            rows.Children.Clear();
            var hits = SettingsCatalog.All().Where(e => e.Title.Contains(q, StringComparison.CurrentCultureIgnoreCase) || e.Page.Contains(q, StringComparison.CurrentCultureIgnoreCase))
                                            .GroupBy(e => e.Target).Select(g => g.First()).ToList();
            foreach (var e in hits) rows.Children.Add(Row(e, true));
            if (hits.Count == 0) rows.Children.Add(new TextBlock { Text = L.T("Nessuna impostazione trovata.", "No settings found."), Foreground = th.SubText });
        }

        FrameworkElement Row(SettingsEntry e, bool showPage)
        {
            var b = new Button { Height = 56, Margin = new Thickness(0, 0, 0, 10), Cursor = Cursors.Hand, HorizontalContentAlignment = HorizontalAlignment.Stretch };
            b.Template = FlatTemplate();
            b.Background = th.Panel; b.BorderBrush = th.Border; b.BorderThickness = new Thickness(1); b.Foreground = th.Text;
            var g = new Grid { Margin = new Thickness(18, 0, 18, 0) };
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(44) });
            g.ColumnDefinitions.Add(new ColumnDefinition());
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            var ic = PackIcons.Get(e.Icon, 28);
            FrameworkElement icon = ic != null ? new Image { Source = ic, Width = 26, Height = 26, HorizontalAlignment = HorizontalAlignment.Left } : Glyph(e.Glyph, 20, HorizontalAlignment.Left);
            RenderOptions.SetBitmapScalingMode(icon, BitmapScalingMode.HighQuality);
            g.Children.Add(icon);
            var text = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            text.Children.Add(new TextBlock { Text = e.Title, FontSize = 15, Foreground = th.Text });
            if (showPage) text.Children.Add(new TextBlock { Text = e.Page, FontSize = 12, Foreground = th.SubText });
            Grid.SetColumn(text, 1); g.Children.Add(text);
            var chev = Glyph("", 12, HorizontalAlignment.Right); Grid.SetColumn(chev, 2); g.Children.Add(chev);
            b.Content = g;
            b.Click += (_, _) => e.Open();
            return b;
        }

        DataTemplate NavTemplate()
        {
            var dt = new DataTemplate(typeof(SettingsPage));
            var sp = new FrameworkElementFactory(typeof(StackPanel));
            sp.SetValue(StackPanel.OrientationProperty, Orientation.Horizontal);
            sp.SetValue(FrameworkElement.MarginProperty, new Thickness(8, 7, 8, 7));
            var img = new FrameworkElementFactory(typeof(ContentPresenter));
            img.SetBinding(ContentPresenter.ContentProperty, new System.Windows.Data.Binding(".") { Converter = new NavIconConverter(th) });
            img.SetValue(FrameworkElement.WidthProperty, 22.0);
            img.SetValue(FrameworkElement.MarginProperty, new Thickness(0, 0, 14, 0));
            sp.AppendChild(img);
            var tb = new FrameworkElementFactory(typeof(TextBlock));
            tb.SetBinding(TextBlock.TextProperty, new System.Windows.Data.Binding("Title"));
            tb.SetValue(TextBlock.VerticalAlignmentProperty, VerticalAlignment.Center);
            sp.AppendChild(tb);
            dt.VisualTree = sp;
            return dt;
        }

        Style NavItemStyle()
        {
            var st = new Style(typeof(ListBoxItem));
            var t = new ControlTemplate(typeof(ListBoxItem));
            var bd = new FrameworkElementFactory(typeof(Border), "bd");
            bd.SetValue(Border.BackgroundProperty, Brushes.Transparent);
            bd.SetValue(Border.BorderThicknessProperty, new Thickness(3, 0, 0, 1));
            bd.SetValue(Border.BorderBrushProperty, th.Border);
            var cp = new FrameworkElementFactory(typeof(ContentPresenter));
            bd.AppendChild(cp);
            t.VisualTree = bd;
            var sel = new Trigger { Property = ListBoxItem.IsSelectedProperty, Value = true };
            sel.Setters.Add(new Setter(Border.BackgroundProperty, th.TileHover, "bd"));
            sel.Setters.Add(new Setter(Border.BorderBrushProperty, th.Accent, "bd"));
            t.Triggers.Add(sel);
            var hov = new Trigger { Property = UIElement.IsMouseOverProperty, Value = true };
            hov.Setters.Add(new Setter(Border.BackgroundProperty, th.Tile, "bd"));
            t.Triggers.Add(hov);
            st.Setters.Add(new Setter(Control.TemplateProperty, t));
            st.Setters.Add(new Setter(Control.ForegroundProperty, th.Text));
            st.Setters.Add(new Setter(FrameworkElement.CursorProperty, Cursors.Hand));
            return st;
        }

        ControlTemplate FlatTemplate()
        {
            var t = new ControlTemplate(typeof(Button));
            var bd = new FrameworkElementFactory(typeof(Border), "bd");
            bd.SetBinding(Border.BackgroundProperty, new System.Windows.Data.Binding("Background") { RelativeSource = System.Windows.Data.RelativeSource.TemplatedParent });
            bd.SetBinding(Border.BorderBrushProperty, new System.Windows.Data.Binding("BorderBrush") { RelativeSource = System.Windows.Data.RelativeSource.TemplatedParent });
            bd.SetBinding(Border.BorderThicknessProperty, new System.Windows.Data.Binding("BorderThickness") { RelativeSource = System.Windows.Data.RelativeSource.TemplatedParent });
            var cp = new FrameworkElementFactory(typeof(ContentPresenter));
            cp.SetValue(ContentPresenter.VerticalAlignmentProperty, VerticalAlignment.Center);
            cp.SetValue(ContentPresenter.HorizontalAlignmentProperty, HorizontalAlignment.Stretch);
            bd.AppendChild(cp);
            t.VisualTree = bd;
            var hov = new Trigger { Property = UIElement.IsMouseOverProperty, Value = true };
            hov.Setters.Add(new Setter(Border.BackgroundProperty, th.TileHover, "bd"));
            hov.Setters.Add(new Setter(Border.BorderBrushProperty, th.Accent, "bd"));
            t.Triggers.Add(hov);
            return t;
        }

        TextBlock Glyph(string g, double size, HorizontalAlignment ha) => new()
        {
            Text = g ?? "", FontFamily = new FontFamily("Segoe Fluent Icons, Segoe MDL2 Assets"), FontSize = size, Foreground = th.Text,
            VerticalAlignment = VerticalAlignment.Center, HorizontalAlignment = ha
        };
    }

    /// <summary>Nav icon: the pack icon when present, otherwise the Windows glyph.</summary>
    internal sealed class NavIconConverter : System.Windows.Data.IValueConverter
    {
        readonly Theme th;
        public NavIconConverter(Theme t) { th = t; }
        public object Convert(object value, Type targetType, object parameter, System.Globalization.CultureInfo culture)
        {
            if (value is not SettingsPage p) return null;
            var ic = PackIcons.Get(p.Icon, 22);
            if (ic != null) { var i = new Image { Source = ic, Width = 20, Height = 20 }; RenderOptions.SetBitmapScalingMode(i, BitmapScalingMode.HighQuality); return i; }
            return new TextBlock { Text = p.Glyph, FontFamily = new FontFamily("Segoe Fluent Icons, Segoe MDL2 Assets"), FontSize = 16, Foreground = th.Text, VerticalAlignment = VerticalAlignment.Center };
        }
        public object ConvertBack(object value, Type targetType, object parameter, System.Globalization.CultureInfo culture) => throw new NotSupportedException();
    }
}
