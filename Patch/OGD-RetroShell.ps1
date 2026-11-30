#requires -Version 5.1
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

$root = $PSScriptRoot
$backend = Join-Path $root 'Theme-Patch.ps1'
$stageScript = Join-Path $root 'Install-ThemeResources.ps1'
$restoreScript = Join-Path $root 'New-PrePatchRestorePoint.ps1'
$script:worker = $null
$script:result = $null
$script:reportPath = $null
$script:canApply = $false
$script:canRollback = $false
$script:uacRequired = $false
$script:activeAction = $null
$script:outputTask = $null
$script:errorTask = $null

$palette = @{
    Background = [Drawing.ColorTranslator]::FromHtml('#15191F')
    Panel      = [Drawing.ColorTranslator]::FromHtml('#202630')
    Inset      = [Drawing.ColorTranslator]::FromHtml('#191F28')
    Text       = [Drawing.ColorTranslator]::FromHtml('#F1F5FA')
    Muted      = [Drawing.ColorTranslator]::FromHtml('#ADB9C9')
    Blue       = [Drawing.ColorTranslator]::FromHtml('#0078D4')
    Line       = [Drawing.ColorTranslator]::FromHtml('#344152')
    Green      = [Drawing.ColorTranslator]::FromHtml('#8FD8B0')
    Warning    = [Drawing.ColorTranslator]::FromHtml('#F0C783')
}

function Label([string]$Text, [single]$Size = 10, [Drawing.FontStyle]$Style = [Drawing.FontStyle]::Regular) {
    $control = New-Object Windows.Forms.Label
    $control.Text = $Text
    $control.AutoSize = $true
    $control.ForeColor = $palette.Text
    $control.Font = New-Object Drawing.Font('Segoe UI', $Size, $Style)
    $control.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 6)
    return $control
}

function Button([string]$Text, [bool]$Primary = $false, [int]$Width = 152) {
    $control = New-Object Windows.Forms.Button
    $control.Text = $Text
    $control.AutoSize = $false
    $control.Size = New-Object Drawing.Size($Width, 42)
    $control.Margin = New-Object Windows.Forms.Padding(0, 0, 10, 0)
    $control.FlatStyle = 'Flat'
    $control.FlatAppearance.BorderSize = 1
    $control.FlatAppearance.BorderColor = $palette.Line
    $control.ForeColor = $palette.Text
    $control.BackColor = if ($Primary) { $palette.Blue } else { $palette.Panel }
    $control.Font = New-Object Drawing.Font('Segoe UI', 10, [Drawing.FontStyle]::Regular)
    $control.Cursor = [Windows.Forms.Cursors]::Hand
    $control.Add_Paint({
        param($sender, $eventArgs)
        if (-not $sender.Enabled) {
            $eventArgs.Graphics.Clear($palette.Inset)
            $pen = New-Object Drawing.Pen($palette.Line)
            try {
                $eventArgs.Graphics.DrawRectangle($pen, 0, 0, ($sender.ClientSize.Width - 1), ($sender.ClientSize.Height - 1))
            } finally {
                $pen.Dispose()
            }
            $flags = [Windows.Forms.TextFormatFlags]::HorizontalCenter -bor [Windows.Forms.TextFormatFlags]::VerticalCenter
            [Windows.Forms.TextRenderer]::DrawText($eventArgs.Graphics, $sender.Text, $sender.Font, $sender.ClientRectangle, $palette.Muted, $flags)
        }
    })
    return $control
}

$form = New-Object Windows.Forms.Form
$form.Text = 'OGD RetroShell Patch v1.0'
$form.ClientSize = New-Object Drawing.Size(1020, 750)
$form.MinimumSize = New-Object Drawing.Size(920, 700)
$form.StartPosition = 'CenterScreen'
$form.BackColor = $palette.Background
$form.ForeColor = $palette.Text
$form.Font = New-Object Drawing.Font('Segoe UI', 10)
$form.AutoScaleMode = [Windows.Forms.AutoScaleMode]::Dpi
$form.Icon = [Drawing.SystemIcons]::Application

$layout = New-Object Windows.Forms.TableLayoutPanel
$layout.Dock = 'Fill'
$layout.ColumnCount = 1
$layout.RowCount = 7
$layout.Padding = New-Object Windows.Forms.Padding(28, 24, 28, 18)
$layout.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle([Windows.Forms.SizeType]::Percent, 100))) | Out-Null
foreach ($height in @(88, 118, 56, 29, 30)) {
    $layout.RowStyles.Add((New-Object Windows.Forms.RowStyle([Windows.Forms.SizeType]::Absolute, $height))) | Out-Null
}
$layout.RowStyles.Add((New-Object Windows.Forms.RowStyle([Windows.Forms.SizeType]::Percent, 100))) | Out-Null
$layout.RowStyles.Add((New-Object Windows.Forms.RowStyle([Windows.Forms.SizeType]::Absolute, 38))) | Out-Null
$form.Controls.Add($layout)

$header = New-Object Windows.Forms.TableLayoutPanel
$header.Dock = 'Fill'
$header.ColumnCount = 2
$header.RowCount = 1
$header.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle([Windows.Forms.SizeType]::Absolute, 76))) | Out-Null
$header.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle([Windows.Forms.SizeType]::Percent, 100))) | Out-Null

$brand = New-Object Windows.Forms.Label
$brand.Text = 'OGD'
$brand.TextAlign = 'MiddleCenter'
$brand.BackColor = $palette.Blue
$brand.ForeColor = [Drawing.Color]::White
$brand.Font = New-Object Drawing.Font('Segoe UI', 17, [Drawing.FontStyle]::Bold)
$brand.Size = New-Object Drawing.Size(62, 62)
$brand.Margin = New-Object Windows.Forms.Padding(0, 0, 14, 0)
$header.Controls.Add($brand, 0, 0)

$headerText = New-Object Windows.Forms.FlowLayoutPanel
$headerText.Dock = 'Fill'
$headerText.FlowDirection = 'TopDown'
$headerText.WrapContents = $false
$headerText.Controls.Add((Label 'RetroShell Patch v1.0' 23 ([Drawing.FontStyle]::Bold)))
$headerText.Controls.Add((Label 'Tema Windows 10 su Windows 11. Start di Windows 11 e Microsoft Store.' 10))
$header.Controls.Add($headerText, 1, 0)
$layout.Controls.Add($header, 0, 0)

$card = New-Object Windows.Forms.TableLayoutPanel
$card.Dock = 'Fill'
$card.BackColor = $palette.Panel
$card.Padding = New-Object Windows.Forms.Padding(18, 14, 18, 12)
$card.ColumnCount = 1
$card.RowCount = 3
$card.RowStyles.Add((New-Object Windows.Forms.RowStyle([Windows.Forms.SizeType]::Absolute, 25))) | Out-Null
$card.RowStyles.Add((New-Object Windows.Forms.RowStyle([Windows.Forms.SizeType]::Absolute, 29))) | Out-Null
$card.RowStyles.Add((New-Object Windows.Forms.RowStyle([Windows.Forms.SizeType]::Percent, 100))) | Out-Null

$eyebrow = Label 'IL TUO SISTEMA' 9 ([Drawing.FontStyle]::Bold)
$eyebrow.ForeColor = $palette.Muted
$status = Label 'In attesa della verifica' 15 ([Drawing.FontStyle]::Bold)
$status.AutoSize = $false
$status.Dock = 'Fill'
$explanation = Label 'Premi Verifica PC. Se le risorse condivise non sono ancora preparate, usa Prepara risorse (UAC).' 10
$explanation.AutoSize = $false
$explanation.Dock = 'Fill'
$explanation.ForeColor = $palette.Muted
$card.Controls.Add($eyebrow, 0, 0)
$card.Controls.Add($status, 0, 1)
$card.Controls.Add($explanation, 0, 2)
$layout.Controls.Add($card, 0, 1)

$buttons = New-Object Windows.Forms.FlowLayoutPanel
$buttons.Dock = 'Fill'
$buttons.WrapContents = $false
$buttons.Padding = New-Object Windows.Forms.Padding(0, 12, 0, 0)
$inspectButton = Button 'Verifica PC' $false 130
$stageButton = Button 'Prepara risorse (UAC)' $false 178
$stageButton.Enabled = $false
$restorePointButton = Button 'Punto ripristino (UAC)' $false 178
$applyButton = Button 'Applica tema Windows 10' $true 210
$applyButton.Enabled = $false
$rollbackButton = Button 'Ripristina' $false 115
$rollbackButton.Enabled = $false
$reportButton = Button 'Apri rapporto' $false 125
$reportButton.Enabled = $false
foreach ($control in @($inspectButton, $stageButton, $restorePointButton, $applyButton, $rollbackButton, $reportButton)) {
    $buttons.Controls.Add($control)
}
$layout.Controls.Add($buttons, 0, 2)

$progress = New-Object Windows.Forms.ProgressBar
$progress.Dock = 'Fill'
$progress.Style = 'Blocks'
$progress.MarqueeAnimationSpeed = 35
$progress.Margin = New-Object Windows.Forms.Padding(0, 12, 0, 5)
$layout.Controls.Add($progress, 0, 3)

$operation = Label 'Nessuna modifica applicata da questa interfaccia.' 9
$operation.Dock = 'Fill'
$operation.ForeColor = $palette.Muted
$operation.Padding = New-Object Windows.Forms.Padding(0, 6, 0, 0)
$layout.Controls.Add($operation, 0, 4)

$tabs = New-Object Windows.Forms.TabControl
$tabs.Dock = 'Fill'
$tabs.Font = New-Object Drawing.Font('Segoe UI', 10)
$detailsTab = New-Object Windows.Forms.TabPage
$detailsTab.Text = 'Rapporto e copertura'
$detailsTab.BackColor = $palette.Inset
$detailsTab.Padding = New-Object Windows.Forms.Padding(12)
$logTab = New-Object Windows.Forms.TabPage
$logTab.Text = 'Registro operazione'
$logTab.BackColor = $palette.Inset
$logTab.Padding = New-Object Windows.Forms.Padding(12)

$details = New-Object Windows.Forms.RichTextBox
$details.Dock = 'Fill'
$details.ReadOnly = $true
$details.BorderStyle = 'None'
$details.BackColor = $palette.Inset
$details.ForeColor = $palette.Text
$details.Font = New-Object Drawing.Font('Segoe UI', 10)
$details.DetectUrls = $false
$details.Text = "OGD RetroShell Patch v1.0 applica il visual style classico originale Windows 10 (aero.msstyles, 329 classi Win32 condivise), lo sfondo 1920x1200, i 206 cursori e le 5 icone del desktop, conservando il menu Start di Windows 11 e Microsoft Store.`r`n`r`nPassi consigliati:`r`n1. Premi Verifica PC.`r`n2. Se richiesto, premi Prepara risorse (UAC) per copiare lo stile nella cartella standard Windows\Resources\Themes.`r`n3. Crea un Punto ripristino (UAC) prima di applicare il tema.`r`n4. Premi Applica tema Windows 10."
$detailsTab.Controls.Add($details)

$log = New-Object Windows.Forms.RichTextBox
$log.Dock = 'Fill'
$log.ReadOnly = $true
$log.BorderStyle = 'None'
$log.BackColor = $palette.Inset
$log.ForeColor = $palette.Muted
$log.Font = New-Object Drawing.Font('Consolas', 9)
$log.DetectUrls = $false
$log.Text = "Il registro mostrera stdout e stderr reali del backend.`r`n"
$logTab.Controls.Add($log)

$tabs.TabPages.Add($detailsTab)
$tabs.TabPages.Add($logTab)
$layout.Controls.Add($tabs, 0, 5)

$footer = Label 'OGD  |  Versione 1.0  |  Patch portatile  |  ABI verificata con REA  |  Il rapporto definisce copertura e limiti' 9
$footer.ForeColor = $palette.Muted
$footer.Dock = 'Fill'
$footer.Padding = New-Object Windows.Forms.Padding(0, 12, 0, 0)
$layout.Controls.Add($footer, 0, 6)

$timer = New-Object Windows.Forms.Timer
$timer.Interval = 200

function Refresh-Buttons {
    $busy = $null -ne $script:worker
    $inspectButton.Enabled = -not $busy
    $stageButton.Enabled = (-not $busy -and $script:uacRequired -and (Test-Path -LiteralPath $stageScript))
    $restorePointButton.Enabled = (-not $busy -and (Test-Path -LiteralPath $restoreScript))
    $applyButton.Enabled = (-not $busy -and $script:canApply)
    $rollbackButton.Enabled = (-not $busy -and $script:canRollback)
    $reportButton.Enabled = ($script:reportPath -and (Test-Path -LiteralPath $script:reportPath))
}

function Show-Report($Report) {
    $parts = New-Object 'System.Collections.Generic.List[string]'
    $parts.Add('Versione backend: ' + [string]$Report.Version + '  |  Stato: ' + [string]$Report.Status)
    if ($Report.PSObject.Properties.Name -contains 'Message') {
        $parts.Add([string]$Report.Message)
    }
    $parts.Add('Applicazione consentita dal backend: ' + [string]$script:canApply)
    $fields = @(
        'Build', 'WindowsBuild', 'ThemeName', 'ABIValidation', 'NativeResources',
        'SurfaceCoverage', 'Coverage', 'CoveredSurfaces', 'Limitations', 'PendingTests',
        'TestsPending', 'Warnings', 'Checks', 'Verification', 'BackupPath'
    )
    foreach ($name in $fields) {
        if ($Report.PSObject.Properties.Name -contains $name -and $null -ne $Report.$name) {
            $value = $Report.$name
            $parts.Add("`r`n" + $name + "`r`n" + ($value | ConvertTo-Json -Depth 10))
        }
    }
    $parts.Add("`r`nRapporto completo`r`n" + ($Report | ConvertTo-Json -Depth 14))
    $parts.Add("`r`nLa presenza di un tema o un exit code zero non dimostrano da soli resa grafica, stabilita, prestazioni o funzionamento dei download Store.")
    $details.Text = $parts -join "`r`n"
}

function Start-Backend([string]$Action) {
    if ($script:worker) { return }
    if ($Action -eq 'Apply' -and -not $script:canApply) { return }
    try {
        if (-not (Test-Path -LiteralPath $backend)) {
            throw 'Theme-Patch.ps1 non presente nella cartella della patch. Nessuna azione eseguita.'
        }
        $folder = Join-Path $root 'Reports'
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
        $script:reportPath = Join-Path $folder ($stamp + '-' + $Action + '.json')
        $script:stdoutPath = Join-Path $folder ($stamp + '-' + $Action + '-stdout.txt')
        $script:stderrPath = Join-Path $folder ($stamp + '-' + $Action + '-stderr.txt')
        $script:activeAction = $Action

        $executable = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $start = New-Object Diagnostics.ProcessStartInfo
        $start.FileName = $executable
        $start.Arguments = '-NoProfile -ExecutionPolicy Bypass -File "' + $backend + '" -Action ' + $Action + ' -ResultFile "' + $script:reportPath + '"'
        $start.WorkingDirectory = $root
        $start.UseShellExecute = $false
        $start.CreateNoWindow = $true
        $start.RedirectStandardOutput = $true
        $start.RedirectStandardError = $true

        $process = New-Object Diagnostics.Process
        $process.StartInfo = $start
        $null = $process.Start()
        $script:worker = $process
        $script:outputTask = $process.StandardOutput.ReadToEndAsync()
        $script:errorTask = $process.StandardError.ReadToEndAsync()
        $script:canApply = $false

        $status.Text = switch ($Action) {
            'Inspect'  { 'Verifica del PC in corso' }
            'Apply'    { 'Applicazione del tema in corso' }
            'Rollback' { 'Ripristino in corso' }
        }
        $status.ForeColor = $palette.Text
        $explanation.Text = 'Attendi il rapporto del backend. La finestra rimane disponibile e non interrompe il processo.'
        $operation.Text = 'Operazione: ' + $Action + '  |  Avvio ' + (Get-Date -Format 'HH:mm:ss')
        $progress.Style = 'Marquee'
        $log.AppendText("`r`n[" + (Get-Date -Format 'HH:mm:ss') + "] Avvio " + $Action + " nel profilo utente corrente.`r`n")
        Refresh-Buttons
        $timer.Start()
    } catch {
        $status.Text = 'Operazione non avviata'
        $status.ForeColor = $palette.Warning
        $explanation.Text = $_.Exception.Message
        $log.AppendText("`r`nERRORE AVVIO: " + $_.Exception.Message + "`r`n")
        $progress.Style = 'Blocks'
        Refresh-Buttons
    }
}

$timer.Add_Tick({
    if (-not $script:worker) { $timer.Stop(); return }
    if (-not $script:worker.HasExited) { return }
    if (-not $script:outputTask.IsCompleted -or -not $script:errorTask.IsCompleted) { return }
    try {
        $timer.Stop()
        $stdout = $script:outputTask.GetAwaiter().GetResult()
        $stderr = $script:errorTask.GetAwaiter().GetResult()
        $exitCode = $script:worker.ExitCode
        $stdout | Set-Content -LiteralPath $script:stdoutPath -Encoding UTF8
        $stderr | Set-Content -LiteralPath $script:stderrPath -Encoding UTF8
        $log.AppendText("STDOUT`r`n" + $stdout + "`r`nSTDERR`r`n" + $stderr + "`r`nExit code: " + $exitCode + "`r`n")

        $parsed = $null
        if (Test-Path -LiteralPath $script:reportPath) {
            $parsed = Get-Content -LiteralPath $script:reportPath -Raw | ConvertFrom-Json
        } elseif (-not [string]::IsNullOrWhiteSpace($stdout)) {
            $parsed = $stdout.Trim() | ConvertFrom-Json
            $parsed | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $script:reportPath -Encoding UTF8
        }
        if ($null -eq $parsed -or -not ($parsed.PSObject.Properties.Name -contains 'Status')) {
            throw 'Il backend non ha fornito un rapporto JSON con Status. Esito non confermato.'
        }
        $script:result = $parsed
        $known = @('Applied', 'Restored', 'Ready', 'Unsupported', 'Failed')
        if ([string]$parsed.Status -notin $known) {
            throw ('Stato backend non riconosciuto: ' + [string]$parsed.Status + '. Esito non confermato.')
        }
        $script:canApply = ($parsed.CanApply -is [bool] -and $parsed.CanApply -eq $true -and $parsed.Status -notin @('Unsupported', 'Failed') -and $exitCode -eq 0)
        if ($parsed.PSObject.Properties.Name -contains 'CanRollback') {
            $script:canRollback = ($parsed.CanRollback -is [bool] -and $parsed.CanRollback -eq $true)
        }
        if ($parsed.PSObject.Properties.Name -contains 'UACRequired') {
            $script:uacRequired = ($parsed.UACRequired -is [bool] -and $parsed.UACRequired -eq $true)
        }
        Show-Report $parsed
        $status.Text = switch ([string]$parsed.Status) {
            'Ready'       { 'Sistema pronto per applicare il tema' }
            'Applied'     { 'Tema applicato secondo il rapporto' }
            'Restored'    { 'Ripristino completato secondo il rapporto' }
            'Unsupported' { 'Azione preliminare richiesta o configurazione non supportata' }
            'Failed'      { 'Operazione non riuscita' }
        }
        $status.ForeColor = if ($parsed.Status -in @('Unsupported', 'Failed') -or $exitCode -ne 0) { $palette.Warning } else { $palette.Green }
        $explanation.Text = if ($parsed.PSObject.Properties.Name -contains 'Message') { [string]$parsed.Message } else { 'Apri il rapporto per superfici coperte, limiti e prove ancora necessarie.' }
        if ($exitCode -ne 0 -and -not ($parsed.Status -eq 'Unsupported' -and $exitCode -eq 2)) {
            $explanation.Text = 'Il processo ha restituito un errore (' + $exitCode + '). Stato JSON: ' + $parsed.Status + '. Consulta rapporto e registro.'
        }
        $operation.Text = 'Operazione terminata. Rapporto e registri salvati nella cartella Reports.'
    } catch {
        $script:canApply = $false
        $status.Text = 'Esito non confermato'
        $status.ForeColor = $palette.Warning
        $explanation.Text = $_.Exception.Message
        $log.AppendText("`r`nERRORE RAPPORTO: " + $_.Exception.Message + "`r`n")
    } finally {
        if ($script:worker -and $script:worker.HasExited) {
            $script:worker.Dispose()
            $script:worker = $null
        }
        $progress.Style = 'Blocks'
        $progress.Value = 0
        Refresh-Buttons
    }
})

$inspectButton.Add_Click({ Start-Backend 'Inspect' })
$stageButton.Add_Click({
    if ($script:worker) { return }
    try {
        $log.AppendText("`r`n[" + (Get-Date -Format 'HH:mm:ss') + "] Avvio preparazione risorse condivise (UAC)...`r`n")
        $executable = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $proc = Start-Process -FilePath $executable -ArgumentList ('-NoProfile -STA -ExecutionPolicy Bypass -File "' + $stageScript + '"') -Wait -PassThru
        $log.AppendText("Install-ThemeResources.ps1 exit code: " + $proc.ExitCode + "`r`n")
        Start-Backend 'Inspect'
    } catch {
        $status.Text = 'Preparazione risorse non completata'
        $status.ForeColor = $palette.Warning
        $explanation.Text = $_.Exception.Message
    }
})
$restorePointButton.Add_Click({
    if ($script:worker) { return }
    try {
        $log.AppendText("`r`n[" + (Get-Date -Format 'HH:mm:ss') + "] Avvio creazione punto di ripristino (UAC)...`r`n")
        $executable = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $proc = Start-Process -FilePath $executable -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "' + $restoreScript + '"') -Wait -PassThru
        $log.AppendText("New-PrePatchRestorePoint.ps1 avviato (exit code: " + $proc.ExitCode + "). Controlla Reports\pre-patch-restore-point.json.`r`n")
        $operation.Text = 'Richiesta punto di ripristino inviata. Consulta Reports\pre-patch-restore-point.json.'
    } catch {
        $status.Text = 'Punto di ripristino non avviato'
        $status.ForeColor = $palette.Warning
        $explanation.Text = $_.Exception.Message
    }
})
$applyButton.Add_Click({ Start-Backend 'Apply' })
$rollbackButton.Add_Click({ Start-Backend 'Rollback' })
$reportButton.Add_Click({
    try {
        if ($script:reportPath -and (Test-Path -LiteralPath $script:reportPath)) {
            Start-Process -FilePath 'notepad.exe' -ArgumentList ('"' + $script:reportPath + '"') | Out-Null
        }
    } catch {
        [Windows.Forms.MessageBox]::Show($form, $_.Exception.Message, 'Rapporto', 'OK', 'Warning') | Out-Null
    }
})

$form.Add_FormClosing({
    param($sender, $eventArgs)
    if ($script:worker -and -not $script:worker.HasExited) {
        $eventArgs.Cancel = $true
        [Windows.Forms.MessageBox]::Show($form, 'Attendi la conclusione dell''operazione. Chiudere ora nasconderebbe il risultato mentre il backend sta lavorando.', 'Operazione in corso', 'OK', 'Information') | Out-Null
    }
})
$form.Add_FormClosed({
    $timer.Stop()
    $timer.Dispose()
    if ($script:worker) { $script:worker.Dispose() }
})

[void]$form.ShowDialog()
$form.Dispose()
