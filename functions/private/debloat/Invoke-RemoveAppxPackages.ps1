function Invoke-RemoveAppxPackages {
    <#
    .SYNOPSIS
        Removes a list of AppX apps, one after the other, and returns one result per app.

    .DESCRIPTION
        Meant to run in a background task: it reports progress per app and stops between two apps when the user
        cancels. Each result has Name, Outcome (Done, Unchanged or Failed), Reason and Item (the package name, so that
        Retry failed can run it again). Write-ResultSummary sums them up.

    .PARAMETER Names
        AppX package names, as in msAppxDebloat.json.

    .EXAMPLE
        $results = @(Invoke-RemoveAppxPackages -Names "Microsoft.BingNews", "Microsoft.GetHelp")
    #>
    param(
        [string[]]$Names = @()
    )

    for ($i = 0; $i -lt $Names.Count; $i++) {
        Assert-TaskNotCancelled
        Write-TaskProgress "Removing $($Names[$i])" -Step ($i + 1) -Total $Names.Count
        $result = Remove-WinDebloatAPPX -Name $Names[$i]
        [PSCustomObject]@{ Name = $Names[$i]; Outcome = $result.Outcome; Reason = $result.Reason; Item = $Names[$i] }
    }
}
