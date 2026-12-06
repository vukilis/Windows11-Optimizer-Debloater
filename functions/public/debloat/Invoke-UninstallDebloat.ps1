function Invoke-UninstallDebloat {
    <#

    .SYNOPSIS
        This function uninstall all selected MS APPX.

    .DESCRIPTION
        The selection is read and checked on the UI thread; the APPX packages and Teams are
        removed in the background runspace.
    #>

    $DblSelectPanel = $psform.FindName("SetDebloat")
    $DblGetPanel = $psform.FindName("GetDebloat")

    $SelectPanelCount = $DblSelectPanel.Children.Count -gt 0
    $GetPanelCount = $DblGetPanel.Children.Count -gt 0

    # Check if the DoubleSelectPanel exists and has children
    if (-not (($DblSelectPanel -and $SelectPanelCount) -and ($DblGetPanel -and $GetPanelCount))) {
        Write-Host "Please select an APPX!" -ForegroundColor Magenta
        Show-TaskStatusNotice -Mode Warning -Text "Remove APPX packages: select an APPX package first"
        return
    }

    # Selected APPX names whose checkbox is still checked
    $appxNames = New-Object System.Collections.Generic.List[string]
    foreach ($childSelect in $DblSelectPanel.Children) {
        if ($childSelect -is [Windows.Controls.Label]) {
            $nameFromSelect = $childSelect.Content

            foreach ($childGet in $DblGetPanel.Children) {
                if ($childGet -is [Windows.Controls.CheckBox]) {
                    $nameFromGet = $childGet.Content
                    $isChecked = $childGet.IsChecked

                    if ($nameFromSelect -eq $nameFromGet -and $isChecked) {
                        $appxNames.Add([string]$nameFromSelect)
                        break
                    }
                }
            }
        }
    }

    if ($appxNames.Count -eq 0) {
        Write-Host "Application is unchecked and is not unselect from the list. Please unselect all unchecked APPXs!" -ForegroundColor Red
        Show-TaskStatusNotice -Mode Warning -Text "Remove APPX packages: unselect all unticked APPX packages first"
        return
    }

    Start-BackgroundTask -Name "Remove APPX packages" -ArgumentList @{ AppxNames = $appxNames.ToArray() } -ScriptBlock {
        param($AppxNames)

        for ($i = 0; $i -lt $AppxNames.Count; $i++) {
            Assert-TaskNotCancelled
            Write-TaskProgress "Removing $($AppxNames[$i])" -Step ($i + 1) -Total $AppxNames.Count
            Remove-WinDebloatAPPX -Name $AppxNames[$i]
        }

        Assert-TaskNotCancelled
        Write-TaskProgress "Removing Microsoft Teams"
        Invoke-UninstallTeams
    }
}
