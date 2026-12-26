function Invoke-GetInstalledTweaks {
    <#
    .SYNOPSIS
        Detect applied button of the OPTIMIZATION tab: ticks the tweaks that are applied on this PC.

    .DESCRIPTION
        Get-TweakState reads the state of each checkbox tweak in the background runspace. Then, on the UI thread:
        - Applied: the checkbox is ticked;
        - Partial: it is not ticked, and gets a "Partly applied: 12 of 33" mark (Set-TweakPartialMark), so the user
          can tick it and run it again;
        - NotApplied and Unknown (nothing to compare, see DetectScript in tweaks.json): it is not ticked.
        The status bar and the console sum it up.
    #>

    # Only tweaks with a CheckBox on the OPTIMIZATION tab can be shown; find them on the UI thread
    $checkBoxes = @{}
    $tweakNames = New-Object System.Collections.Generic.List[string]
    foreach ($name in $sync.configs.tweaks.PSObject.Properties.Name) {
        $control = Get-Variable -Name "wpf_$name" -ValueOnly -ErrorAction SilentlyContinue
        if ($control -is [System.Windows.Controls.CheckBox]) {
            $checkBoxes[$name] = $control
            $tweakNames.Add($name)
        }
    }

    Start-BackgroundTask -Name "Detect applied tweaks" -ArgumentList @{ TweakNames = $tweakNames.ToArray() } -State $checkBoxes -ScriptBlock {
        param($TweakNames)

        $states = New-Object System.Collections.Generic.List[object]
        for ($i = 0; $i -lt $TweakNames.Count; $i++) {
            Assert-TaskNotCancelled
            Write-TaskProgress "Checking $($sync.configs.tweaks.($TweakNames[$i]).Content)" -Step ($i + 1) -Total $TweakNames.Count
            $states.Add((Get-TweakState -TweakName $TweakNames[$i]))
        }

        [PSCustomObject]@{ States = $states.ToArray() }
    } -OnComplete {
        param($Task)

        if ($Task.Status -ne "Completed" -or -not $Task.Result) { return }

        $counts = @{ Applied = 0; Partial = 0; NotApplied = 0; Unknown = 0 }
        foreach ($item in $Task.Result.States) {
            $counts[$item.State]++
            $Task.State[$item.Name].IsChecked = ($item.State -eq "Applied")

            $mark = ""
            if ($item.State -eq "Partial") {
                $mark = "Partly applied: $($item.Matched) of $($item.Total)"
                Write-Host "$($sync.configs.tweaks.($item.Name).Content): partly applied, $($item.Matched) of $($item.Total) settings" -ForegroundColor Yellow
            } elseif ($item.State -eq "Unknown") {
                Write-Host "$($sync.configs.tweaks.($item.Name).Content): cannot be checked" -ForegroundColor DarkGray
            }
            Set-TweakPartialMark -Names $item.Name -Text $mark
        }

        $summary = "$($counts.Applied) applied"
        if ($counts.Partial -gt 0) { $summary += ", $($counts.Partial) partly applied" }
        $summary += ", $($counts.NotApplied) not applied"
        if ($counts.Unknown -gt 0) { $summary += ", $($counts.Unknown) cannot be checked" }
        Write-Host "Tweaks: $summary" -ForegroundColor Cyan
        Show-TaskStatusNotice -Text "$($Task.Name): $summary"
    } | Out-Null
}
