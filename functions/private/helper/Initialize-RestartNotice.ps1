function Initialize-RestartNotice {
    <#
    .SYNOPSIS
        Reads the restarts that Windows already waits for when the window opens. UI thread only.

    .DESCRIPTION
        Update-RestartNotice only reports a pending restart that is new or changed since this call,
        so a restart that was pending before the app changed anything (an update that Windows
        installed earlier, for example) does not show the notice. Call it once from closure.ps1.
    #>

    $script:PendingRestartBaseline = Get-PendingRestart
}
