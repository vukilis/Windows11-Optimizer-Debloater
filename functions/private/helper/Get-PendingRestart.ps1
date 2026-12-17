function Get-PendingRestart {
    <#
    .SYNOPSIS
        Reads the registry keys through which Windows says that it waits for a restart.

    .DESCRIPTION
        Returns a hashtable with one entry per pending restart: the name the status bar shows, and a
        signature that changes when the pending work changes. Update-RestartNotice compares it with
        the values read when the window opened, so a restart that was already pending before this
        app changed anything does not count as new.

          - Component Based Servicing\RebootPending: Windows features, DISM repairs, updates.
          - WindowsUpdate\Auto Update\RebootRequired: installed Windows updates.
          - Session Manager PendingFileRenameOperations(2): files that are replaced at restart.
            Its signature is the number of entries, which grows when an installer adds one.

        Reads the registry only, so it is quick enough for the UI thread.
    #>

    $pending = @{}

    if (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') {
        $pending["Windows component servicing"] = "1"
    }

    if (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') {
        $pending["Windows Update"] = "1"
    }

    $count = 0
    $sessionManager = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -ErrorAction SilentlyContinue
    if ($sessionManager) {
        foreach ($valueName in 'PendingFileRenameOperations', 'PendingFileRenameOperations2') {
            if ($sessionManager.PSObject.Properties.Name -contains $valueName) {
                $count += @($sessionManager.$valueName | Where-Object { $_ }).Count
            }
        }
    }
    if ($count -gt 0) {
        $pending["Files to replace at restart"] = [string]$count
    }

    return $pending
}
