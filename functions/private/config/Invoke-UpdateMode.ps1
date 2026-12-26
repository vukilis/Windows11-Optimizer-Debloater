function Invoke-UpdateMode {
    <#
    .SYNOPSIS
        Applies the updates.mode of a config file with the handler of the matching button on the UPDATES tab.

    .PARAMETER Mode
        disable, pause, security, default or fixes. Anything else gets a warning and changes nothing.

    .EXAMPLE
        Invoke-UpdateMode -Mode security
    #>
    param(
        [Parameter(Mandatory)][string]$Mode
    )

    switch ($Mode) {
        "disable"  { Invoke-UpdatesDisable | Out-Null }
        "pause"    { Invoke-PauseUpdate | Out-Null }
        "security" { Invoke-UpdatesSecurity | Out-Null }
        "default"  { Invoke-UpdatesDefault | Out-Null }
        "fixes"    { Invoke-FixesUpdate | Out-Null }
        default    { Write-Warning "Unknown update mode '$Mode' in the configuration, skipped." }
    }
}
