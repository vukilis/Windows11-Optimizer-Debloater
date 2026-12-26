function Invoke-TweakSwitchChanges {
    <#
    .SYNOPSIS
        Applies the switches and dropdowns listed by Get-TweakSwitchChanges, one after the other.

    .DESCRIPTION
        Meant to run in a background task: it reports progress and stops between two of them when the user cancels.
        It touches no controls; Update-TweakSwitches shows the new state. The caller saves the tweak snapshot first.

    .PARAMETER Changes
        Objects with Name, Type (Toggle or ComboBox) and Value.

    .EXAMPLE
        Invoke-TweakSwitchChanges -Changes (Get-TweakSwitchChanges -Config $config)
    #>
    param(
        [object[]]$Changes = @()
    )

    for ($i = 0; $i -lt $Changes.Count; $i++) {
        Assert-TaskNotCancelled
        $change = $Changes[$i]
        Write-TaskProgress "Setting $($sync.configs.tweaks.($change.Name).Content)" -Step ($i + 1) -Total $Changes.Count
        if ($change.Type -eq "Toggle") { Set-TweakToggle -Name $change.Name -IsOn $change.Value }
        else { Set-TweakDropdown -Name $change.Name -Option $change.Value }
    }
}
