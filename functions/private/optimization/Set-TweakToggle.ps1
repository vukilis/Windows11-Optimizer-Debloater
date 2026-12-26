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

    $messageName = if ($IsOn) { "EnableMessage" } else { "DisableMessage" }
    $message = if ($fields -contains $messageName) { "$($entry.$messageName)" } else { "$($entry.Content)" }
    Write-Host $message -ForegroundColor Green

    if ($fields -contains 'registry') {
        foreach ($regEntry in $entry.registry) {
            $value = if ($IsOn) { $regEntry.Value } else { $regEntry.OriginalValue }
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

    # A switch with "RequiresRestart": true shows the "Restart needed" notice
    Request-Restart -TweakNames @($Name)
}
