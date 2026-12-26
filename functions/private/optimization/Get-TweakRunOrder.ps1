function Get-TweakRunOrder {
    <#
    .SYNOPSIS
        Puts tweak names in the order they must run in: the order of tweaks.json, with Restart Computer last.

    .DESCRIPTION
        A config file can list its tweaks in any order, while a later tweak can undo an earlier one, and nothing runs
        after a restart. Each name comes back once. Names that are not in tweaks.json get a warning and are left out.

    .PARAMETER Names
        Keys in tweaks.json.

    .PARAMETER Tweaks
        The tweaks object. Default: $sync.configs.tweaks.

    .EXAMPLE
        Get-TweakRunOrder -Names "DblRestartPC", "DblTelemetry"
    #>
    param(
        [string[]]$Names = @(),
        [object]$Tweaks
    )

    if (-not $Tweaks) { $Tweaks = $sync.configs.tweaks }
    $known = @($Tweaks.PSObject.Properties.Name)

    foreach ($name in $Names) {
        if ($known -notcontains $name) { Write-Warning "Unknown tweak '$name', skipped." }
    }
    foreach ($name in $known) {
        if ($Names -contains $name -and $name -ne "DblRestartPC") { $name }
    }
    if ($Names -contains "DblRestartPC" -and $known -contains "DblRestartPC") { "DblRestartPC" }
}
