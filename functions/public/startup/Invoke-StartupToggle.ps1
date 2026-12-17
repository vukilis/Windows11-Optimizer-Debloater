function Invoke-StartupToggle {
    <#
    .SYNOPSIS
        Turns a startup app on or off when its switch on the STARTUP tab is clicked.

    .DESCRIPTION
        Applies the change with Set-StartupEntryState in a background task. When the change fails, or another task is
        still running, the switch goes back to the state the entry still has.
        UI thread only: runs from the Click handler that Update-StartupList connects.

    .PARAMETER Toggle
        The switch that was clicked. Its Tag holds the entry from Get-StartupEntries.

    .EXAMPLE
        Invoke-StartupToggle -Toggle $switch
    #>
    param(
        [Parameter(Mandatory)]$Toggle
    )

    $entry = $Toggle.Tag
    if ($null -eq $entry) { return }

    $enable = [bool]$Toggle.IsChecked
    $stateText = if ($enable) { "on" } else { "off" }

    $arguments = @{
        Kind         = $entry.Kind
        Name         = $entry.Name
        ApprovedPath = $entry.ApprovedPath
        ApprovedName = $entry.ApprovedName
        TaskPath     = $entry.TaskPath
        TaskName     = $entry.TaskName
        Enable       = $enable
    }

    $started = Start-BackgroundTask -Name "Turn $stateText $($entry.Name) at startup" -ArgumentList $arguments -ScriptBlock {
        param($Kind, $Name, $ApprovedPath, $ApprovedName, $TaskPath, $TaskName, $Enable)

        $done = Set-StartupEntryState -Kind $Kind -Name $Name -ApprovedPath $ApprovedPath -ApprovedName $ApprovedName -TaskPath $TaskPath -TaskName $TaskName -Enable $Enable
        [PSCustomObject]@{ Success = [bool]$done }
    } -State @{ Toggle = $Toggle; Entry = $entry; Enable = $enable } -OnComplete {
        param($Task)

        $state = $Task.State
        $done = ($Task.Status -eq "Completed" -and $null -ne $Task.Result -and $Task.Result.Success)
        if ($done) {
            $state.Entry.Enabled = $state.Enable
            Update-StartupCount
        } else {
            $state.Toggle.IsChecked = -not $state.Enable
        }
    }

    if (-not $started) {
        # Another task is still running: show the state the entry still has
        $Toggle.IsChecked = -not $enable
    }
}
