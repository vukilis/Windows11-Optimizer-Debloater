function Initialize-UpdatePauseNotice {
    <#
    .SYNOPSIS
        Tells the user when an ended pause of an earlier version still keeps automatic updates off, and which button
        of the UPDATES tab repairs it. It changes nothing. UI thread only.

    .DESCRIPTION
        closure.ps1 runs it once the window has shown (ContentRendered), so the notice in the status bar is seen for
        its whole time.
    #>

    if (-not (Test-UpdatePauseLeftover)) { return }

    $button = Get-UpdatePauseButton
    Write-Warning "The Windows Update pause has ended, but automatic updates are still off: an earlier version of this tool also set a policy that does not expire (NoAutoUpdate). Press '$button' on the Updates page to turn them on again."
    Show-TaskStatusNotice -Mode Warning -Seconds 30 -Text "Automatic updates are still off after a pause that has ended. Press '$button' on the Updates page."
}
