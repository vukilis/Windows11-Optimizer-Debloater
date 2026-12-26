function Invoke-RestoreDebloatRun {
    <#
    .SYNOPSIS
        Restore button of the Restore apps flyout: brings back the ticked apps, one by one, in a background task.

    .DESCRIPTION
        Reads the ticked rows of AppxRestoreList on the UI thread, closes the flyout, then runs
        Restore-WinDebloatAPPX for each app. An app that could not be restored writes a warning, so the
        status bar reports the task as finished with warnings.

    .EXAMPLE
        Invoke-RestoreDebloatRun
    #>

    $apps = @(foreach ($row in $wpf_AppxRestoreList.Children) {
        foreach ($part in $row.Children) {
            if ($part -is [System.Windows.Controls.CheckBox] -and $part.IsChecked -eq $true -and $part.IsEnabled) {
                $script:RemovedAppx | Where-Object { $_.Name -eq [string]$part.Content } | Select-Object -First 1
            }
        }
    })

    if ($apps.Count -eq 0) {
        Write-Host "Restore apps: tick the apps to bring back first" -ForegroundColor Magenta
        Show-TaskStatusNotice -Mode Warning -Text "Restore apps: tick the apps to bring back first"
        return
    }

    $wpf_AppxRestorePopup.IsOpen = $false

    Start-BackgroundTask -Name "Restore apps" -ArgumentList @{ Apps = $apps } -ScriptBlock {
        param($Apps)
        $restored = 0
        for ($i = 0; $i -lt $Apps.Count; $i++) {
            Assert-TaskNotCancelled
            Write-TaskProgress "Restoring $($Apps[$i].Name)" -Step ($i + 1) -Total $Apps.Count
            if (Restore-WinDebloatAPPX -App $Apps[$i]) { $restored++ }
        }
        Write-Host "Restored $restored of $($Apps.Count) app(s)" -ForegroundColor DarkCyan
    } -OnComplete {
        param($Task)
        # The switch of a restored app shows its state again (Widgets)
        Update-TweakSwitches
    } | Out-Null
}
