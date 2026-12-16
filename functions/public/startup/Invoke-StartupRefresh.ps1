function Invoke-StartupRefresh {
    <#
    .SYNOPSIS
        Reads the startup apps in the background and shows them on the STARTUP tab.

    .DESCRIPTION
        Runs Get-StartupEntries in a background task, then builds the rows with Update-StartupList on the UI thread.
        Runs when the tab is first opened (Initialize-StartupApps) and from the Refresh button.

    .EXAMPLE
        Invoke-StartupRefresh
    #>

    $started = Start-BackgroundTask -Name "Read startup apps" -ScriptBlock {
        Write-TaskProgress "Reading startup apps"
        # One object, so the whole list is the task's last output
        [PSCustomObject]@{ Entries = @(Get-StartupEntries) }
    } -OnComplete {
        param($Task)

        if ($Task.Status -ne "Completed" -or $null -eq $Task.Result) {
            $wpf_StartupCount.Content = "Not loaded"
            return
        }

        $script:StartupLoaded = $true
        Update-StartupList -Entries @($Task.Result.Entries)
    }

    if ($started) {
        $wpf_StartupCount.Content = "Loading..."
    } elseif (-not $script:StartupLoaded) {
        # The status bar shows the running task (and no notice while it runs): say it on the page
        $wpf_StartupList.Children.Clear()
        $wait = New-Object System.Windows.Controls.TextBlock
        $wait.Text = "Another task is running. Click Refresh when it has finished."
        $wait.Style = $psform.TryFindResource("BodyText")
        $wpf_StartupList.Children.Add($wait) | Out-Null
    }
}
