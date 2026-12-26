function Write-TaskWarning {
    <#
    .SYNOPSIS
        Writes a warning that the user must also see in the status bar when the task has ended.

    .DESCRIPTION
        For something the task skipped or could not do, such as a restore point that could not be created. The warning
        goes to the console at once. Inside a background task it is also kept in the task's Notices, which
        Complete-BackgroundTask adds to the status line. In headless mode only the console shows it.

    .PARAMETER Message
        One short sentence: what was not done, and what the user can do about it.

    .EXAMPLE
        Write-TaskWarning "No restore point was created."
    #>
    param (
        [Parameter(Mandatory, Position = 0)]
        [string]$Message
    )

    Write-Warning $Message

    $context = Get-BackgroundTaskContext
    if ($context -and -not $context.Notices.Contains($Message)) { $null = $context.Notices.Add($Message) }
}
