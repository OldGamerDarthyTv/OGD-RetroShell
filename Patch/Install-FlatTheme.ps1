#requires -Version 5.1
# OGD RetroShell - helper .theme files "OGD RetroShell - Piatto" (Light and Dark).
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Official Windows theme files, current user only, no UAC:
#   - visual style: the ORIGINAL Windows 11 aero.msstyles (the Windows 10 one breaks File Explorer on 26300);
#     1.4.4.0: if a third-party style is active (UltraUXThemePatcher) it is KEPT (-VisualStyle Auto, default):
#     only wallpaper, accent and light/dark change. -VisualStyle Windows forces aero.msstyles.
#   - wallpaper: original #OGD Productions designs (Assets\OGD-Wallpapers: Onde, Aurora, Orizzonte, light/dark)
#     or the Windows 10 one (Assets\Win10\Wallpaper\img0.jpg); Windows 10 blue accent #0078D7
#   - transparency off, accent not taken from the wallpaper, Light or Dark
#   - no [Sounds] and no screensaver section: the user's sounds and screensaver are left alone
# The themes go to %LOCALAPPDATA%\Microsoft\Windows\Themes\OGD RetroShell, so they are also listed in
# Settings > Personalization > Themes.
#   -Action Install   writes the two .theme files and the wallpaper
#   -Action Apply     saves the current theme once, then applies "Piatto" (-Mode Light | Dark)
#   -Action Remove    re-applies the saved theme and deletes the OGD files
#   -Action Inspect   read only
[CmdletBinding()]
param(
    [ValidateSet('Inspect', 'Install', 'Apply', 'Remove')][string]$Action = 'Inspect',
    [ValidateSet('Light', 'Dark')][string]$Mode = 'Light',
    [ValidateSet('Onde', 'Aurora', 'Orizzonte', 'Windows10', 'PackOnde', 'PackAurora', 'PackOrizzonte', 'PackPrisma')][string]$Wallpaper = 'Onde',
    [switch]$ThemesPack,  # 1.4.5.2: also install the "OGD Themes Pack" themes (Assets\OGD-Themes-Pack)
    [ValidateSet('Auto', 'Windows')][string]$VisualStyle = 'Auto',
    [string]$StylePath,   # tests: use this .msstyles as the "current" third-party style
    [string]$ReportPath
)
$ErrorActionPreference = 'Stop'
$version = '1.5.0.0 PRE-ALPHA'
$themeDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Themes\OGD RetroShell'
$stateFile = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\FlatTheme\original-theme.json'
$wallSource = Join-Path $PSScriptRoot 'Assets\Win10\Wallpaper\img0.jpg'
$ogdWallDir = Join-Path $PSScriptRoot 'Assets\OGD-Wallpapers'
$designs = @('Onde', 'Aurora', 'Orizzonte', 'Windows10')
# 1.4.5.2: OGD Themes Pack - extra themes (ChatGPT wallpapers for #OGD Productions), installed with -ThemesPack or
# when one of them is chosen as wallpaper. They show up in Settings > Personalization > Themes too.
$packDir = Join-Path $PSScriptRoot 'Assets\OGD-Themes-Pack'
$packDesigns = @('PackOnde', 'PackAurora', 'PackOrizzonte', 'PackPrisma')
if ($ThemesPack -or $Wallpaper -like 'Pack*') { $designs += $packDesigns }
$themesKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes'
function V([string]$m) { [Console]::Out.WriteLine('[Tema] ' + $m) }
$tmKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ThemeManager'
$windowsStyle = @{ Path = '%SystemRoot%\resources\themes\Aero\Aero.msstyles'; Color = 'NormalColor'; Size = 'NormalSize'; ThirdParty = $false }
function Test-WindowsStyle([string]$path) {
    $full = [Environment]::ExpandEnvironmentVariables($path)
    $full.StartsWith((Join-Path $env:WINDIR 'Resources\Themes\Aero\'), [StringComparison]::OrdinalIgnoreCase) -or $full.StartsWith((Join-Path $env:WINDIR 'Resources\Ease of Access Themes\'), [StringComparison]::OrdinalIgnoreCase)
}
# 1.4.4.0: the visual style written into the .theme files. A third-party .msstyles that is selected and exists
# (UltraUXThemePatcher) is kept with its own colour scheme and size; otherwise Windows 11's aero.msstyles.
function Get-ThemeStyle {
    if ($VisualStyle -eq 'Windows') { return $windowsStyle }
    $tm = Get-ItemProperty -LiteralPath $tmKey -ErrorAction SilentlyContinue
    $path = if ($StylePath) { $StylePath } elseif ($tm) { [string]$tm.DllName } else { '' }
    if (-not $path -or (Test-WindowsStyle $path) -or -not (Test-Path -LiteralPath ([Environment]::ExpandEnvironmentVariables($path)))) { return $windowsStyle }
    $color = if ($tm -and $tm.ColorName -and -not $StylePath) { [string]$tm.ColorName } else { 'NormalColor' }
    $size = if ($tm -and $tm.SizeName -and -not $StylePath) { [string]$tm.SizeName } else { 'NormalSize' }
    @{ Path = [Environment]::ExpandEnvironmentVariables($path); Color = $color; Size = $size; ThirdParty = $true }
}
$script:style = $null
function ThemeName([string]$m, [string]$w) {
    $tone = $(if ($m -eq 'Light') { 'chiaro' } else { 'scuro' })
    if ($w -like 'Pack*') { return 'OGD Themes Pack - ' + $w.Substring(4) + ' ' + $tone }
    'OGD RetroShell - ' + $(if ($w -eq 'Windows10') { 'Piatto' } else { $w }) + ' ' + $tone
}
function ThemePath([string]$m, [string]$w = $Wallpaper) { Join-Path $themeDir ((ThemeName $m $w) + '.theme') }
# Stable GUID per theme name: re-installing replaces the same theme instead of adding a copy.
function ThemeGuid([string]$name) {
    $md5 = [Security.Cryptography.MD5]::Create()
    $bytes = $md5.ComputeHash([Text.Encoding]::UTF8.GetBytes('OGD RetroShell theme ' + $name))
    return '{' + ([Guid]::new($bytes)).ToString().ToUpperInvariant() + '}'
}

function New-ThemeText([string]$m, [string]$wallpaper, [string]$w) {
    $name = ThemeName $m $w
    $id = ThemeGuid $name
    $sys = if ($m -eq 'Light') { 'Light' } else { 'Dark' }
    $cursor = '%SystemRoot%\cursors\'
    return @"
; OGD RetroShell $version - tema di aiuto "Piatto" ($sys)
; Stile: $(if ($script:style.ThirdParty) { 'di terze parti mantenuto (' + $script:style.Path + ')' } else { 'originale di Windows 11' }), sfondo $w, blu di Windows 10, trasparenze spente.
; Suoni e salvaschermo non sono nel file: restano quelli dell'utente.
; Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio) - GPL-3.0-or-later

[Theme]
DisplayName=$name
ThemeId=$id

[Control Panel\Desktop]
Wallpaper=$wallpaper
TileWallpaper=0
WallpaperStyle=10
Pattern=

[VisualStyles]
Path=$($script:style.Path)
ColorStyle=$($script:style.Color)
Size=$($script:style.Size)
ColorizationColor=0XC40078D7
Transparency=0
AutoColorization=0
SystemMode=$sys
AppMode=$sys
VisualStyleVersion=10

[Control Panel\Cursors]
AppStarting=${cursor}aero_working.ani
Arrow=${cursor}aero_arrow.cur
Crosshair=
Hand=${cursor}aero_link.cur
Help=${cursor}aero_helpsel.cur
IBeam=
No=${cursor}aero_unavail.cur
NWPen=${cursor}aero_pen.cur
Person=${cursor}aero_person.cur
Pin=${cursor}aero_pin.cur
SizeAll=${cursor}aero_move.cur
SizeNESW=${cursor}aero_nesw.cur
SizeNS=${cursor}aero_ns.cur
SizeNWSE=${cursor}aero_nwse.cur
SizeWE=${cursor}aero_ew.cur
UpArrow=${cursor}aero_up.cur
Wait=${cursor}aero_busy.ani
DefaultValue=Windows Default

[MasterThemeSelector]
MTSM=RJSPBS
"@
}
function Test-Installed { (Test-Path -LiteralPath (ThemePath 'Light' 'Onde')) -and (Test-Path -LiteralPath (ThemePath 'Dark' 'Onde')) }
function Get-CurrentTheme { (Get-ItemProperty -LiteralPath $themesKey -Name CurrentTheme -ErrorAction SilentlyContinue).CurrentTheme }
function Install-Themes {
    New-Item -ItemType Directory -Path $themeDir -Force | Out-Null
    $script:style = Get-ThemeStyle
    if ($script:style.ThirdParty) { V ("stile di terze parti attivo (UltraUXThemePatcher): mantenuto nei temi -> {0} ({1}, {2})" -f $script:style.Path, $script:style.Color, $script:style.Size) }
    else { V 'stile: originale di Windows 11 (aero.msstyles)' }
    $win10 = Join-Path $themeDir 'img0-windows10.jpg'
    if (Test-Path -LiteralPath $wallSource) { Copy-Item -LiteralPath $wallSource -Destination $win10 -Force; V "sfondo di Windows 10 copiato: $win10" }
    else { $win10 = '%SystemRoot%\Web\Wallpaper\Windows\img0.jpg'; V "sfondo di Windows 10 non trovato negli Assets: uso quello di Windows ($win10)" }
    foreach ($w in $designs) {
        foreach ($m in 'Light', 'Dark') {
            $wall = $win10
            if ($w -ne 'Windows10') {
                $isPack = $w -like 'Pack*'
                $file = 'OGD-' + $(if ($isPack) { $w.Substring(4) } else { $w }) + '-' + $(if ($m -eq 'Light') { 'chiaro' } else { 'scuro' }) + '.jpg'
                $src = Join-Path $(if ($isPack) { $packDir } else { $ogdWallDir }) $file
                if (-not (Test-Path -LiteralPath $src)) { V "wallpaper mancante negli Assets: $file (tema $w saltato)"; continue }
                $wall = Join-Path $themeDir $(if ($isPack) { 'Pack-' + $file } else { $file })
                Copy-Item -LiteralPath $src -Destination $wall -Force
                V "wallpaper copiato: $wall"
            }
            # Theme files are read as UTF-16 LE (with BOM), like the ones Windows writes.
            [IO.File]::WriteAllText((ThemePath $m $w), (New-ThemeText $m $wall $w), [Text.Encoding]::Unicode)
            V ("tema scritto: {0}" -f (ThemePath $m $w))
        }
    }
}
function Invoke-Theme([string]$path) {
    # Applying a .theme opens Settings > Personalization: close it again once the theme is set.
    $before = Get-CurrentTheme
    Start-Process -FilePath $path
    $deadline = (Get-Date).AddSeconds(15)
    do { Start-Sleep -Milliseconds 500 } while ((Get-CurrentTheme) -eq $before -and (Get-Date) -lt $deadline -and $before -ne $path)
    Start-Sleep -Seconds 2
    Get-Process -Name SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    V ("tema attivo ora: {0}" -f (Get-CurrentTheme))
}

$report = [ordered]@{ Version = $version; Action = $Action; Mode = $Mode; Wallpaper = $Wallpaper; Messages = @() }
switch ($Action) {
    'Inspect' { }
    'Install' { Install-Themes; $report.Messages += "Temi installati in $themeDir (anche in Impostazioni > Personalizzazione > Temi)" }
    'Apply' {
        Install-Themes   # always rewritten: picks up new wallpapers/themes of this version
        if (-not (Test-Path -LiteralPath $stateFile)) {
            New-Item -ItemType Directory -Path (Split-Path $stateFile) -Force | Out-Null
            $cur = Get-CurrentTheme
            # 1.4.4.0: also the visual style and wallpaper, so a third-party style comes back even if its .theme file is gone.
            $tm = Get-ItemProperty -LiteralPath $tmKey -ErrorAction SilentlyContinue
            $wp = (Get-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop' -Name WallPaper -ErrorAction SilentlyContinue).WallPaper
            [IO.File]::WriteAllText($stateFile, ([ordered]@{ SavedUtc = [DateTime]::UtcNow.ToString('o'); CurrentTheme = $cur; StyleDll = $(if ($tm) { [string]$tm.DllName } else { '' }); StyleColor = $(if ($tm) { [string]$tm.ColorName } else { '' }); StyleSize = $(if ($tm) { [string]$tm.SizeName } else { '' }); WallPaper = [string]$wp } | ConvertTo-Json), (New-Object Text.UTF8Encoding($false)))
            V "tema attuale salvato per il ripristino: $cur"
        }
        Invoke-Theme (ThemePath $Mode)
        $report.Messages += "Tema '$(ThemeName $Mode $Wallpaper)' applicato"
    }
    'Remove' {
        if (Test-Path -LiteralPath $stateFile) {
            $st = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
            $saved = $st.CurrentTheme
            $expanded = if ($saved) { [Environment]::ExpandEnvironmentVariables($saved) } else { $null }
            $styleDll = if ($st.StyleDll) { [Environment]::ExpandEnvironmentVariables([string]$st.StyleDll) } else { '' }
            if ($expanded -and (Test-Path -LiteralPath $expanded) -and $expanded -notlike "$themeDir*") { Invoke-Theme $expanded }
            elseif ($styleDll -and -not (Test-WindowsStyle $styleDll) -and (Test-Path -LiteralPath $styleDll)) {
                # 1.4.4.0: the old .theme file is gone but the third-party style is still there: rebuild a theme with it.
                $restore = Join-Path (Split-Path $stateFile) 'ripristino-stile.theme'
                $wp = if ($st.WallPaper -and (Test-Path -LiteralPath ([Environment]::ExpandEnvironmentVariables([string]$st.WallPaper))) -and ([string]$st.WallPaper -notlike "$themeDir*")) { [string]$st.WallPaper } else { '%SystemRoot%\Web\Wallpaper\Windows\img0.jpg' }
                $txt = "; OGD RetroShell - ripristino dello stile precedente`r`n[Theme]`r`nDisplayName=Stile precedente (ripristinato da OGD RetroShell)`r`n`r`n[Control Panel\Desktop]`r`nWallpaper=$wp`r`n`r`n[VisualStyles]`r`nPath=$styleDll`r`nColorStyle=$(if ($st.StyleColor) { $st.StyleColor } else { 'NormalColor' })`r`nSize=$(if ($st.StyleSize) { $st.StyleSize } else { 'NormalSize' })`r`nVisualStyleVersion=10`r`n`r`n[MasterThemeSelector]`r`nMTSM=RJSPBS`r`n"
                [IO.File]::WriteAllText($restore, $txt, [Text.Encoding]::Unicode)
                V "file del tema precedente non trovato ($saved): ricostruito con lo stile di terze parti $styleDll"
                Invoke-Theme $restore
            }
            else { V "tema precedente non piu disponibile ($saved): applico il tema predefinito di Windows"; Invoke-Theme (Join-Path $env:WINDIR 'Resources\Themes\aero.theme') }
            Rename-Item -LiteralPath $stateFile -NewName ('original-theme.restored-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.json')
        } else { V 'nessun tema salvato: il tema attuale resta' }
        if ((Get-CurrentTheme) -like "$themeDir*") { V 'il tema Piatto e ancora attivo: i file non vengono cancellati' }
        elseif (Test-Path -LiteralPath $themeDir) { Remove-Item -LiteralPath $themeDir -Recurse -Force; V "temi OGD rimossi: $themeDir" }
        $report.Messages += 'Tema precedente ripristinato'
    }
}
$report.ThirdPartyStyleKept = [bool]($script:style -and $script:style.ThirdParty)
if ($script:style) { $report.VisualStyle = $script:style.Path }
$report.Installed = Test-Installed
$report.ThemesPackInstalled = (Test-Path -LiteralPath (ThemePath 'Light' 'PackOnde')) -and (Test-Path -LiteralPath (ThemePath 'Dark' 'PackOnde'))
$report.CurrentTheme = Get-CurrentTheme
$report.Active = [bool]("$($report.CurrentTheme)" -like "$themeDir*")
$report.BackupPresent = Test-Path -LiteralPath $stateFile
$json = $report | ConvertTo-Json -Depth 4
if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $json, (New-Object Text.UTF8Encoding($false))) }
$json
