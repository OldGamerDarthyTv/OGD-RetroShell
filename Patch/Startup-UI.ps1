# OGD RetroShell - start-up windows (1.3.8): splash, mandatory disclaimer, credits.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
# Dot-sourced by OGD-RetroShell-Launcher.ps1 (needs System.Windows.Forms / System.Drawing loaded).

$script:DisclaimerVersion = '1'        # raise it when LEGGIMI-PRIMA.txt / README-FIRST.txt change: users accept again
$script:DisclaimerKey = 'HKCU:\Software\OGD\RetroShell\Disclaimer'
$script:OgdSite = 'https://oldgamerdarthytv.github.io'
$script:Accent = [Drawing.Color]::FromArgb(0, 120, 215)   # Windows 10 blue #0078D7
$script:OgdDark = $false   # 1.4.3.5: app windows light or dark (the launcher sets it from its saved choice)

# ---------------------------------------------------------------------------
# 1.4.3.5: light / dark colours for every window of the app. Controls tagged 'accent' keep their colour.
# ---------------------------------------------------------------------------
if (-not ('OGDUi.Dwm' -as [type])) {
Add-Type -Namespace OGDUi -Name Dwm -MemberDefinition @'
[DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(System.IntPtr h, int a, ref int v, int s);
'@
}
function Get-OgdColors([bool]$dark) {
    if ($dark) {
        @{ Back = [Drawing.Color]::FromArgb(32, 32, 32); Fore = [Drawing.Color]::FromArgb(235, 235, 235); Box = [Drawing.Color]::FromArgb(43, 43, 43); Button = [Drawing.Color]::FromArgb(51, 51, 51); Border = [Drawing.Color]::FromArgb(85, 85, 85); Dim = [Drawing.Color]::FromArgb(150, 150, 150) }
    } else {
        @{ Back = [Drawing.SystemColors]::Control; Fore = [Drawing.SystemColors]::ControlText; Box = [Drawing.Color]::White; Button = [Drawing.Color]::FromArgb(253, 253, 253); Border = [Drawing.Color]::FromArgb(173, 173, 173); Dim = [Drawing.SystemColors]::GrayText }
    }
}
function Set-OgdTitleBar($form, [bool]$dark) {
    # Windows 10 2004+ / 11: DWMWA_USE_IMMERSIVE_DARK_MODE (20). Harmless where unsupported.
    try { $v = [int]$dark; [void][OGDUi.Dwm]::DwmSetWindowAttribute($form.Handle, 20, [ref]$v, 4) } catch { }
}
function Set-OgdTheme($root, [bool]$dark) {
    $c = Get-OgdColors $dark
    $walk = {
        param($ctl)
        if ($ctl.Tag -ne 'accent' -and $ctl.Tag -ne 'keep') {
            switch -Regex ($ctl.GetType().Name) {
                '^(Form|GroupBox|Panel|Label|CheckBox|RadioButton)$' { $ctl.BackColor = $c.Back; $ctl.ForeColor = $c.Fore }
                '^(TextBox|RichTextBox|ListBox)$' { $ctl.BackColor = $c.Box; $ctl.ForeColor = $c.Fore }
                '^ComboBox$' { $ctl.FlatStyle = $(if ($dark) { 'Flat' } else { 'Standard' }); $ctl.BackColor = $c.Box; $ctl.ForeColor = $c.Fore }
                '^Button$' { $ctl.FlatStyle = 'Flat'; $ctl.BackColor = $c.Button; $ctl.ForeColor = $c.Fore; $ctl.FlatAppearance.BorderColor = $c.Border }
            }
            if ($ctl -is [Windows.Forms.CheckBox] -or $ctl -is [Windows.Forms.RadioButton]) { $ctl.FlatStyle = $(if ($dark) { 'Flat' } else { 'Standard' }) }
        }
        foreach ($child in $ctl.Controls) { & $walk $child }
    }
    & $walk $root
    if ($root -is [Windows.Forms.Form]) { if ($root.IsHandleCreated) { Set-OgdTitleBar $root $dark } else { $root.Add_HandleCreated({ param($f) Set-OgdTitleBar $f $script:OgdDark }) } }
}

# ---------------------------------------------------------------------------
# Splash: one of the original #OGD wallpapers, darkened, with title and a thin progress line.
# ---------------------------------------------------------------------------
function Show-OgdSplash([string]$version, [string]$folder, [int]$milliseconds = 1800) {
    $w = 600; $h = 340
    $bmp = New-Object Drawing.Bitmap $w, $h
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'ClearTypeGridFit'; $g.InterpolationMode = 'HighQualityBicubic'
    $g.Clear([Drawing.Color]::FromArgb(18, 22, 30))
    $wall = Join-Path $folder 'Assets\OGD-Wallpapers\OGD-Onde-scuro.jpg'
    if (Test-Path -LiteralPath $wall) {
        try {
            $img = [Drawing.Image]::FromFile($wall)
            # "cover": fill the splash keeping proportions, centred
            $scale = [Math]::Max($w / $img.Width, $h / $img.Height)
            $iw = [int]($img.Width * $scale); $ih = [int]($img.Height * $scale)
            $g.DrawImage($img, [int](($w - $iw) / 2), [int](($h - $ih) / 2), $iw, $ih)
            $img.Dispose()
        } catch { }
    }
    # darken towards the bottom-left, where the text is
    $rect = New-Object Drawing.Rectangle 0, 0, $w, $h
    $shade = New-Object Drawing.Drawing2D.LinearGradientBrush $rect, ([Drawing.Color]::FromArgb(150, 8, 10, 16)), ([Drawing.Color]::FromArgb(225, 8, 10, 16)), 90
    $g.FillRectangle($shade, $rect); $shade.Dispose()
    $white = [Drawing.Brushes]::White
    $soft = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(205, 225, 232, 240))
    $accentBrush = New-Object Drawing.SolidBrush $script:Accent
    $g.FillRectangle($accentBrush, 40, 112, 6, 64)                                  # flat accent mark
    $g.DrawString('OGD RetroShell', (New-Object Drawing.Font('Segoe UI Light', 34)), $white, 54, 104)
    $g.DrawString($version, (New-Object Drawing.Font('Segoe UI Semibold', 11)), $accentBrush, 60, 168)
    $g.DrawString('Windows 11 piatto e veloce come Windows 10', (New-Object Drawing.Font('Segoe UI', 11)), $soft, 42, 206)
    $g.DrawString('#OGD Productions', (New-Object Drawing.Font('Segoe UI Semibold', 10)), $white, 42, 288)
    $g.DrawString('Luigi Sestili Spurio  -  GPL-3.0', (New-Object Drawing.Font('Segoe UI', 9)), $soft, 42, 308)
    $g.Dispose(); $soft.Dispose(); $accentBrush.Dispose()

    $s = New-Object Windows.Forms.Form
    $s.FormBorderStyle = 'None'; $s.StartPosition = 'CenterScreen'; $s.ShowInTaskbar = $false; $s.TopMost = $true
    $s.ClientSize = New-Object Drawing.Size $w, $h; $s.BackgroundImage = $bmp; $s.Opacity = 0
    $bar = New-Object Windows.Forms.Panel; $bar.BackColor = $script:Accent; $bar.Location = New-Object Drawing.Point 0, ($h - 4); $bar.Size = New-Object Drawing.Size 0, 4
    $s.Controls.Add($bar)
    $s.Show(); $s.Refresh()
    $t0 = Get-Date
    while ($true) {
        $ms = ((Get-Date) - $t0).TotalMilliseconds
        if ($ms -ge $milliseconds) { break }
        $s.Opacity = [Math]::Min(1, $ms / 250)                                       # fade in
        if ($ms -gt $milliseconds - 250) { $s.Opacity = [Math]::Max(0, ($milliseconds - $ms) / 250) }   # fade out
        $bar.Width = [int]($w * $ms / $milliseconds)
        [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 15
    }
    $s.Close(); $s.Dispose(); $bmp.Dispose()
}

# ---------------------------------------------------------------------------
# Disclaimer: must be accepted once per user (and again when its version changes).
# ---------------------------------------------------------------------------
function Test-OgdDisclaimerAccepted {
    $k = Get-ItemProperty -LiteralPath $script:DisclaimerKey -ErrorAction SilentlyContinue
    return [bool]($k -and $k.Accepted -eq 1 -and [string]$k.DisclaimerVersion -eq $script:DisclaimerVersion)
}
function Save-OgdDisclaimerAcceptance([string]$version, [string]$lang) {
    New-Item -Path $script:DisclaimerKey -Force | Out-Null
    $now = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    New-ItemProperty -LiteralPath $script:DisclaimerKey -Name Accepted -Value 1 -PropertyType DWord -Force | Out-Null
    New-ItemProperty -LiteralPath $script:DisclaimerKey -Name DisclaimerVersion -Value $script:DisclaimerVersion -PropertyType String -Force | Out-Null
    New-ItemProperty -LiteralPath $script:DisclaimerKey -Name AcceptedOn -Value $now -PropertyType String -Force | Out-Null
    New-ItemProperty -LiteralPath $script:DisclaimerKey -Name AppVersion -Value $version -PropertyType String -Force | Out-Null
    New-ItemProperty -LiteralPath $script:DisclaimerKey -Name Language -Value $lang -PropertyType String -Force | Out-Null
    # Readable copy next to the other RetroShell data.
    try {
        $dir = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell'; New-Item -ItemType Directory -Path $dir -Force | Out-Null
        $j = [ordered]@{ Accepted = $true; DisclaimerVersion = $script:DisclaimerVersion; AcceptedOn = $now; AppVersion = $version; Language = $lang; User = $env:USERNAME; Computer = $env:COMPUTERNAME } | ConvertTo-Json
        [IO.File]::WriteAllText((Join-Path $dir 'liberatoria-accettata.json'), $j, (New-Object Text.UTF8Encoding($false)))
    } catch { }
}
function Get-OgdDisclaimerText([string]$folder, [string]$lang) {
    $file = Join-Path $folder $(if ($lang -eq 'en') { 'README-FIRST.txt' } else { 'LEGGIMI-PRIMA.txt' })
    if (Test-Path -LiteralPath $file) { return [IO.File]::ReadAllText($file) }
    return $null
}
# Returns $true only if the user accepts. $readOnly = $true just shows the text (from the Credits window).
function Show-OgdDisclaimer([string]$version, [string]$folder, [string]$lang, [bool]$readOnly = $false) {
    $L = @{
        it = @{ Title = 'OGD RetroShell - Leggimi e liberatoria'; Head = 'Leggi con attenzione prima di continuare'; Check = 'Ho letto e accetto le condizioni e la limitazione di responsabilita'; Accept = 'Accetto'; Decline = 'Non accetto'; Close = 'Chiudi'; Other = 'English'; Missing = 'Testo della liberatoria mancante (LEGGIMI-PRIMA.txt): copia completa del pacchetto necessaria. Il programma si chiude.' }
        en = @{ Title = 'OGD RetroShell - Read me and disclaimer'; Head = 'Please read carefully before continuing'; Check = 'I have read and accept the terms and the limitation of liability'; Accept = 'I accept'; Decline = 'I do not accept'; Close = 'Close'; Other = 'Italiano'; Missing = 'Disclaimer text missing (README-FIRST.txt): the full package is needed. The program will close.' }
    }
    $state = @{ Lang = $lang; Result = $false }
    if (-not (Get-OgdDisclaimerText $folder $lang)) {
        [void][Windows.Forms.MessageBox]::Show($L[$lang].Missing, 'OGD RetroShell', 'OK', 'Error'); return $false
    }
    $d = New-Object Windows.Forms.Form
    $d.StartPosition = 'CenterScreen'; $d.FormBorderStyle = 'FixedDialog'; $d.MaximizeBox = $false; $d.MinimizeBox = $false
    $d.ClientSize = New-Object Drawing.Size 680, 560; $d.Font = New-Object Drawing.Font('Segoe UI', 9.5); $d.TopMost = $true
    $band = New-Object Windows.Forms.Panel; $band.BackColor = $script:Accent; $band.Location = '0,0'; $band.Size = '680,6'; $band.Tag = 'accent'
    $head = New-Object Windows.Forms.Label; $head.Location = '18,16'; $head.Size = '520,26'; $head.Font = New-Object Drawing.Font('Segoe UI Semibold', 12)
    $btnLang = New-Object Windows.Forms.Button; $btnLang.Location = '566,14'; $btnLang.Size = '96,28'; $btnLang.FlatStyle = 'Flat'
    $txt = New-Object Windows.Forms.TextBox; $txt.Location = '18,50'; $txt.Size = '644,410'; $txt.Multiline = $true; $txt.ReadOnly = $true
    $txt.ScrollBars = 'Vertical'; $txt.Font = New-Object Drawing.Font('Consolas', 9.5); $txt.BackColor = [Drawing.Color]::White
    $chk = New-Object Windows.Forms.CheckBox; $chk.Location = '18,472'; $chk.Size = '644,24'
    $btnOk = New-Object Windows.Forms.Button; $btnOk.Location = '412,512'; $btnOk.Size = '120,32'; $btnOk.FlatStyle = 'Flat'; $btnOk.Enabled = $false
    $btnNo = New-Object Windows.Forms.Button; $btnNo.Location = '542,512'; $btnNo.Size = '120,32'; $btnNo.FlatStyle = 'Flat'
    if ($readOnly) { $chk.Visible = $false; $btnOk.Visible = $false }
    $apply = {
        $l = $L[$state.Lang]
        $d.Text = $l.Title; $head.Text = $l.Head; $chk.Text = $l.Check; $btnOk.Text = $l.Accept; $btnLang.Text = $l.Other
        $btnNo.Text = $(if ($readOnly) { $l.Close } else { $l.Decline })
        $t = Get-OgdDisclaimerText $folder $state.Lang
        $txt.Text = $(if ($t) { $t } else { $l.Missing }); $txt.SelectionStart = 0; $txt.ScrollToCaret()
    }
    & $apply
    $chk.Add_CheckedChanged({ $btnOk.Enabled = $chk.Checked; $tc = Get-OgdColors $script:OgdDark; if ($chk.Checked) { $btnOk.BackColor = $script:Accent; $btnOk.ForeColor = [Drawing.Color]::White } else { $btnOk.BackColor = $tc.Button; $btnOk.ForeColor = $tc.Fore } })
    $btnLang.Add_Click({ $state.Lang = $(if ($state.Lang -eq 'en') { 'it' } else { 'en' }); & $apply })
    $btnOk.Add_Click({ $state.Result = $true; $d.Close() })
    $btnNo.Add_Click({ $state.Result = $false; $d.Close() })
    $d.Controls.AddRange(@($band, $head, $btnLang, $txt, $chk, $btnOk, $btnNo))
    $d.AcceptButton = $null; $d.CancelButton = $btnNo
    Set-OgdTheme $d $script:OgdDark
    [void]$d.ShowDialog()
    $d.Dispose()
    if ($readOnly) { return $true }
    if ($state.Result) { Save-OgdDisclaimerAcceptance $version $state.Lang }
    return $state.Result
}

# ---------------------------------------------------------------------------
# Credits
# ---------------------------------------------------------------------------
function Show-OgdCredits([string]$version, [string]$folder, [string]$lang) {
    $it = @"
OGD RetroShell $version
Windows 11 piatto e veloce come Windows 10, senza spostare niente.

IDEATO, DIRETTO E PUBBLICATO DA
  Luigi Sestili Spurio  -  #OGD Productions (OldGamerDarthy)
  $script:OgdSite

SVILUPPO
  Progettazione, prove in macchina virtuale e sul PC, decisioni: #OGD Productions
  Scrittura del codice con l'assistenza dell'IA Claude (Anthropic)

GRAFICA
  Sfondi Onde, Aurora, Orizzonte: originali #OGD Productions
  Icone "Windows 10 modernizzato": generate con ChatGPT (OpenAI) per #OGD Productions
  Sfondi dell'OGD Themes Pack: generati con ChatGPT (OpenAI) per #OGD Productions
  Splash e interfaccia: #OGD Productions

RIFERIMENTI E RINGRAZIAMENTI
  ExplorerPatcher di valinet (GPL-2.0): studiato come riferimento, nessun codice copiato
  Documentazione ufficiale Microsoft (Windows, DWM, Smart App Control)
  A chi prova le versioni PRE-ALPHA e segnala i problemi

LICENZA
  GPL-3.0-or-later. Fornito "cosi com'e", senza garanzie (vedi Leggimi).
  Windows e un marchio di Microsoft Corporation. Progetto indipendente, non affiliato a Microsoft.
"@
    $en = @"
OGD RetroShell $version
Windows 11 flat and fast like Windows 10, without moving anything.

CREATED, DIRECTED AND PUBLISHED BY
  Luigi Sestili Spurio  -  #OGD Productions (OldGamerDarthy)
  $script:OgdSite

DEVELOPMENT
  Design, virtual machine and PC testing, decisions: #OGD Productions
  Code written with the assistance of the Claude AI (Anthropic)

GRAPHICS
  Onde, Aurora, Orizzonte wallpapers: #OGD Productions originals
  "Modernized Windows 10" icons: generated with ChatGPT (OpenAI) for #OGD Productions
  OGD Themes Pack wallpapers: generated with ChatGPT (OpenAI) for #OGD Productions
  Splash and interface: #OGD Productions

REFERENCES AND THANKS
  ExplorerPatcher by valinet (GPL-2.0): studied as a reference, no code copied
  Official Microsoft documentation (Windows, DWM, Smart App Control)
  Everyone testing the PRE-ALPHA versions and reporting problems

LICENSE
  GPL-3.0-or-later. Provided "as is", without warranty (see Read me).
  Windows is a trademark of Microsoft Corporation. Independent project, not affiliated with Microsoft.
"@
    $c = New-Object Windows.Forms.Form
    $c.Text = $(if ($lang -eq 'en') { 'OGD RetroShell - Credits' } else { 'OGD RetroShell - Crediti' })
    $c.StartPosition = 'CenterParent'; $c.FormBorderStyle = 'FixedDialog'; $c.MaximizeBox = $false; $c.MinimizeBox = $false
    $c.ClientSize = New-Object Drawing.Size 640, 540; $c.Font = New-Object Drawing.Font('Segoe UI', 9.5); $c.BackColor = [Drawing.Color]::White
    $band = New-Object Windows.Forms.Panel; $band.BackColor = $script:Accent; $band.Location = '0,0'; $band.Size = '640,6'; $band.Tag = 'accent'
    $title = New-Object Windows.Forms.Label; $title.Text = 'OGD RetroShell'; $title.Location = '20,16'; $title.Size = '400,44'; $title.Font = New-Object Drawing.Font('Segoe UI Light', 24)
    $by = New-Object Windows.Forms.Label; $by.Text = '#OGD Productions'; $by.Location = '24,62'; $by.Size = '400,22'; $by.ForeColor = $script:Accent; $by.Tag = 'accent'; $by.Font = New-Object Drawing.Font('Segoe UI Semibold', 10.5)
    $body = New-Object Windows.Forms.TextBox; $body.Location = '20,96'; $body.Size = '600,380'; $body.Multiline = $true; $body.ReadOnly = $true; $body.BorderStyle = 'None'
    $body.BackColor = [Drawing.Color]::White; $body.ScrollBars = 'Vertical'; $body.Font = New-Object Drawing.Font('Segoe UI', 9.5)
    $body.Text = ($(if ($lang -eq 'en') { $en } else { $it })) -replace "`r?`n", "`r`n"
    $btnSite = New-Object Windows.Forms.Button; $btnSite.Location = '20,492'; $btnSite.Size = '150,32'; $btnSite.FlatStyle = 'Flat'; $btnSite.Text = $(if ($lang -eq 'en') { 'Website' } else { 'Sito #OGD' })
    $btnRead = New-Object Windows.Forms.Button; $btnRead.Location = '180,492'; $btnRead.Size = '190,32'; $btnRead.FlatStyle = 'Flat'; $btnRead.Text = $(if ($lang -eq 'en') { 'Read me / disclaimer' } else { 'Leggimi / liberatoria' })
    $btnClose = New-Object Windows.Forms.Button; $btnClose.Location = '500,492'; $btnClose.Size = '120,32'; $btnClose.FlatStyle = 'Flat'; $btnClose.Text = $(if ($lang -eq 'en') { 'Close' } else { 'Chiudi' })
    $btnSite.Add_Click({ Start-Process $script:OgdSite })
    $btnRead.Add_Click({ [void](Show-OgdDisclaimer $version $folder $lang $true) })
    $btnClose.Add_Click({ $c.Close() })
    $c.CancelButton = $btnClose
    $c.Controls.AddRange(@($band, $title, $by, $body, $btnSite, $btnRead, $btnClose))
    Set-OgdTheme $c $script:OgdDark
    if ($script:OgdDark) { $by.BackColor = (Get-OgdColors $true).Back } else { foreach ($x in @($c, $title, $by, $body)) { $x.BackColor = [Drawing.Color]::White } }
    [void]$c.ShowDialog()
    $c.Dispose()
}
