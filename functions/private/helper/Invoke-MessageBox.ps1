function Invoke-MessageBox {
    <#

    .SYNOPSIS
        Handler function for [System.Windows.MessageBox]
        Invoke-MessageBox -msg "install"

    .DESCRIPTION
        Inside a background task the dialog is queued and shown on the UI thread when the task has
        finished (see Complete-BackgroundTask). In headless mode no dialog is shown.

    .PARAMETER msg
        The message type, which selects the dialog title.

    .PARAMETER Text
        The dialog text. Defaults to "Done".
    #>

    param (
        [string]$msg,
        [string]$Text = "Done"
    )

    $taskContext = Get-BackgroundTaskContext
    if ($taskContext) {
        $taskContext.Dialogs.Enqueue(@{ msg = $msg; Text = $Text })
        return
    }

    if ($script:HeadlessMode) {
        Write-Host "[Headless] Skipped MessageBox: $msg" -ForegroundColor DarkGray
        return
    }

    $MessageboxTitle = switch ($msg) {
        "install"  { "Installs are finished" }
        "uninstall" { "Uninstalls are finished" }
        "upgrade"   { "Upgrading are finished" }
        "tweak"   { "Tweaking are finished" }
        "undotweak"   { "Undo tweaking are finished" }
        "debloat"   { "Debloating are finished" }
        "debloatError"   { "Please unselect all unchecked APPXs!" }
        "debloatInfo"   { "Please select an APPX!" }
        "updateDefault"   { "Set Updates To Default" }
        "updateSecurity"   { "Set Security Updates" }
        "updateDisabled"   { "Updates Are Disabled" }
        "updateFix"   { "Reset Windows Update" }
        "updatePause"   { "Pause Windows Update" }
        "feature"   { "All features are now installed" }
        "networkReset"   { "Stock settings loaded. Please reboot your computer" }
        "soundReset"   { "Audio Service restarted" }
        "backup"   { "Backup are finished" }
        "shortcut"   { "Shortcut is created" }
        "taskBusy"   { "Another task is still running" }
        default     {
            Write-Warning "Unknown message type: $msg"
            return
        }
    }

    $icon = [System.Windows.MessageBoxImage]::Information
    if ($msg -eq "taskBusy") { $icon = [System.Windows.MessageBoxImage]::Warning }

    $null = [System.Windows.MessageBox]::Show($Text, $MessageboxTitle, [System.Windows.MessageBoxButton]::OK, $icon)
}
