function Set-TweakToggle {
    <#
    .SYNOPSIS
        Turns a switch tweak (Type "Toggle" in tweaks.json) on or off on the system.

    .DESCRIPTION
        On applies registry Value, InvokeScript, service StartupType and the firewall action; off applies OriginalValue,
        UndoScript, OriginalType and the inverted firewall action. Then it records a restart when the tweak needs one.
        It touches no controls, so it runs in a background task. The caller saves the tweak snapshot first.

    .PARAMETER Name
        The key in tweaks.json.

    .PARAMETER IsOn
        $true turns it on, $false off.

    .EXAMPLE
        Set-TweakToggle -Name ToggleNumLock -IsOn $true
    #>
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][bool]$IsOn
    )

    $entry = $sync.configs.tweaks.$Name
    $fields = @($entry.PSObject.Properties.Name)

    # Nothing to turn on: the app of this switch was removed
    if ($IsOn -and $fields -contains 'AppxPackage' -and -not (Test-AppxInstalled -Name $entry.AppxPackage)) {
        $hint = if ($fields -contains 'AppxHint') { " $($entry.AppxHint)" } else { "" }
        Write-TaskWarning "'$($entry.Content)' cannot be turned on, because its app is not installed.$hint"
        return
    }

    $messageName = if ($IsOn) { "EnableMessage" } else { "DisableMessage" }
    $message = if ($fields -contains $messageName) { "$($entry.$messageName)" } else { "$($entry.Content)" }
    Write-Host $message -ForegroundColor Green

    if ($fields -contains 'registry') {
        foreach ($regEntry in $entry.registry) {
            # "ReadOnly": Windows refuses writes to it, it only tells the state (Get-TweakToggleState)
            if ($regEntry.PSObject.Properties.Name -contains 'ReadOnly' -and $regEntry.ReadOnly) { continue }

            $value = if ($IsOn) { $regEntry.Value } else { $regEntry.OriginalValue }
            if ("$value" -eq "<RemoveEntry>") {
                $current = Get-RegistryEntryValue -Path $regEntry.Path -Name $regEntry.Name
                if ($current -and -not $current.Exists) { continue }   # already gone
            }
            if ($regEntry.PSObject.Properties.Name -contains 'GroupPolicy' -and $regEntry.GroupPolicy) {
                Set-GroupPolicyValue -Path $regEntry.Path -Name $regEntry.Name -Value $value
                continue
            }
            try { Set-RegistryValue -Path $regEntry.Path -Name $regEntry.Name -Type $regEntry.Type -Value $value } catch {
                Write-Warning "Failed to set registry value at $($regEntry.Path)\$($regEntry.Name): $_"
            }
        }
    }

    $scriptType = if ($IsOn) { "InvokeScript" } else { "UndoScript" }
    if ($fields -contains $scriptType) {
        foreach ($script in $entry.$scriptType) {
            Write-Host "Running $scriptType for '$Name'" -ForegroundColor Cyan
            Invoke-Scripts -Name $entry.Content -Script $script | Out-Null
        }
    }

    if ($fields -contains 'service') {
        foreach ($svc in $entry.service) {
            $startupType = if ($IsOn) { $svc.StartupType } else { $svc.OriginalType }
            try { Set-WinService -Name $svc.Name -StartupType $startupType } catch {
                Write-Warning "Service $($svc.Name) could not be modified: $_"
            }
        }
    }

    if ($fields -contains 'firewall') {
        foreach ($fw in $entry.firewall) {
            $action = $fw.Action
            if (-not $IsOn) { $action = if ($fw.Action -eq "Disable") { "Enable" } else { "Disable" } }
            Write-Host "Setting firewall group '$($fw.Group)' on profile '$($fw.Profile)' to $action" -ForegroundColor Cyan
            try { Set-FirewallRule -Group $fw.Group -Profile $fw.Profile -Action $action } catch {
                Write-Warning "Failed to modify firewall rule group '$($fw.Group)': $_"
            }
        }
    }

    # The switch goes back when Windows refused the change, so say why
    if ($fields -contains 'registry' -and (Get-TweakToggleState -Entry $entry) -ne $IsOn) {
        $wanted = if ($IsOn) { "on" } else { "off" }
        Write-TaskWarning "Windows did not let the app turn '$($entry.Content)' $wanted. Do it in the Settings app."
    }

    # A switch with "RequiresRestart": true shows the "Restart needed" notice
    Request-Restart -TweakNames @($Name)
}
