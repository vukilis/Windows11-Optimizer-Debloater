function Invoke-CopySystemInfo {
    <#
    .SYNOPSIS
        Copies a short plain-text summary of this PC to the clipboard, for a bug report on GitHub.

    .DESCRIPTION
        The Copy system info button on the INFO tab. Get-SystemInfo reads Windows (edition, version, build),
        the CPU, the GPUs with their driver versions, the RAM, the disks with their free space, the display
        language, the PowerShell version and $ScriptVersion; Format-SystemInfo turns that into text. Nothing
        personal is included: no user or computer name, serial numbers, IP or MAC addresses.

        It runs on the UI thread, because the clipboard needs it and the queries take a fraction of a second.
        The status bar confirms the copy; while a task is running, only the console does.

    .EXAMPLE
        Invoke-CopySystemInfo
    #>

    $text = Format-SystemInfo -Info (Get-SystemInfo)
    try {
        # Clipboard.SetDataObject tries again for about a second when another app holds the clipboard
        [System.Windows.Clipboard]::SetDataObject($text, $true)
    } catch {
        Write-Warning "Cannot copy the system info: $($_.Exception.Message)"
        Show-TaskStatusNotice -Mode Failed -Text "The system info could not be copied. Another app may be holding the clipboard."
        return
    }
    Write-Host "System info copied to the clipboard:"
    Write-Host $text
    Show-TaskStatusNotice -Text "System info copied to the clipboard. Paste it into your bug report."
}
