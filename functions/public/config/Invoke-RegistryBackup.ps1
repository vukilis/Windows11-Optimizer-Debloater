function Invoke-RegistryBackup {
    <#

    .SYNOPSIS
        Creating a backup registry.

    .DESCRIPTION
        The save dialog is shown on the UI thread; the export runs in the background runspace.
    #>

    Art -artN "
============================================================
== Backup might take some time - approximation 30 seconds ==
============================================================
" -ch DarkGreen

    Add-Type -AssemblyName System.Windows.Forms
    $FileBrowser = New-Object System.Windows.Forms.SaveFileDialog
    $FileBrowser.Title = "Save Registry Backup"
    $FileBrowser.Filter = "Registry files (*.reg)|*.reg"
    $FileBrowser.DefaultExt = "reg"
    $FileBrowser.AddExtension = $true
    $FileBrowser.InitialDirectory = [Environment]::GetFolderPath("Desktop")

    $DialogResult = $FileBrowser.ShowDialog()

    if ($DialogResult -eq [System.Windows.Forms.DialogResult]::OK) {
        Start-BackgroundTask -Name "Registry backup" -ArgumentList @{ FilePath = $FileBrowser.FileName } -ScriptBlock {
            param($FilePath)

            $TempFilePath = [System.IO.Path]::GetTempFileName()
            $RegistryRoots = @("HKEY_CURRENT_USER", "HKEY_LOCAL_MACHINE", "HKEY_CURRENT_CONFIG")

            for ($i = 0; $i -lt $RegistryRoots.Count; $i++) {
                Assert-TaskNotCancelled
                $Root = $RegistryRoots[$i]
                Write-TaskProgress "Exporting $Root" -Step ($i + 1) -Total $RegistryRoots.Count
                reg export $Root $TempFilePath /y | Out-Null
                Get-Content -Path $TempFilePath | Out-File -Append -FilePath $FilePath
            }
            Remove-Item -Path $TempFilePath

            Art -artN "
==========================================
== Backup registry created successfully ==
== Location: $FilePath ==
==========================================
" -ch DarkGreen

            Invoke-MessageBox -msg "backup"
        }
    } else {
        Art -artN "
======================================
== Operation cancelled by the user. ==
======================================
" -ch DarkRed
    }
}
