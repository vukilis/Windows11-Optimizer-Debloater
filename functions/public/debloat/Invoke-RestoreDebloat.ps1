function Invoke-RestoreDebloat {
    <#
    .SYNOPSIS
        Restore apps... button of the DEBLOAT tab: finds the removed apps in a background task, then opens the
        Restore apps flyout with them.

    .DESCRIPTION
        Get-RemovedAppx lists the msAppxDebloat.json apps the current user does not have. OnComplete builds one row
        per app in AppxRestoreList (Update-RestoreDebloatView) and opens AppxRestorePopup.

    .EXAMPLE
        Invoke-RestoreDebloat
    #>

    Start-BackgroundTask -Name "Find removed apps" -ScriptBlock {
        Write-TaskProgress "Reading the installed apps"
        [PSCustomObject]@{ Apps = @(Get-RemovedAppx) }
    } -OnComplete {
        param($Task)
        if ($Task.Status -ne "Completed" -or -not $Task.Result) { return }
        Update-RestoreDebloatView -Apps @($Task.Result.Apps)
        $wpf_AppxRestorePopup.IsOpen = $true
    } | Out-Null
}
