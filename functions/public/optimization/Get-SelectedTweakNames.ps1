function Get-SelectedTweakNames {
    <#
    .SYNOPSIS
        Returns the tweaks.json keys that Run tweaks would apply now, in tweaks.json order. UI thread only.

    .DESCRIPTION
        A CheckBox tweak counts when its checkbox is ticked (or, with no checkbox, when its DefaultState is true).
        ScheduledTask and InvokeScript tweaks always count. Switches and dropdowns apply on their own and are left out.
        Run tweaks (Invoke-OptimizationButton) and Preview (Invoke-TweakPreviewButton) both use it.

    .EXAMPLE
        $names = Get-SelectedTweakNames
    #>

    $selectedTweaks = New-Object System.Collections.Generic.List[string]
    foreach ($toggleName in $sync.configs.tweaks.PSObject.Properties.Name) {
        $tweak = $sync.configs.tweaks.$toggleName

        $apply = $false

        switch ($tweak.Type) {
            "ScheduledTask" {
                $apply = $true
            }
            "CheckBox" {
                $controlVar = Get-Variable -Name "wpf_$toggleName" -ErrorAction SilentlyContinue
                if ($controlVar) {
                    $apply = [bool]$controlVar.Value.IsChecked
                } elseif ($tweak.PSObject.Properties.Name -contains 'DefaultState' -and $tweak.DefaultState) {
                    $apply = [bool]$tweak.DefaultState
                }
            }
            "InvokeScript" {
                $apply = $true
            }
        }

        if ($apply) {
            $selectedTweaks.Add($toggleName)
        }
    }

    return ,$selectedTweaks.ToArray()
}
