function Set-GroupPolicyValue {
    <#
    .SYNOPSIS
        Sets a number of a computer policy in the local Group Policy, as gpedit.msc does, and applies it.

    .DESCRIPTION
        For a policy value that Windows does not let an app write to the registry itself: the UCPD driver refuses
        AllowNewsAndInterests ("Allow widgets"). The value goes into the local Group Policy object, through the API
        that the Group Policy editor uses (IGroupPolicyObject), which keeps the other policies in it. Then gpupdate lets
        Windows write the registry. Windows Home has no local Group Policy: the function warns and changes nothing.

        The API needs an STA thread, which the background tasks have.

    .PARAMETER Path
        The policy's registry key, HKLM:\SOFTWARE\Policies\...

    .PARAMETER Name
        The name of the value.

    .PARAMETER Value
        The number (DWord), or "<RemoveEntry>" for Not configured.

    .EXAMPLE
        Set-GroupPolicyValue -Path "HKLM:\SOFTWARE\Policies\Microsoft\Dsh" -Name "AllowNewsAndInterests" -Value "0"
    #>
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Value
    )

    if ($Path -notlike "HKLM:\*") {
        Write-Warning "$Path is not a computer policy, it was not changed."
        return
    }
    if (-not (Test-Path (Join-Path $env:SystemRoot "System32\gpedit.dll"))) {
        Write-Warning "This edition of Windows has no local Group Policy, so $Name was not changed."
        return
    }

    $key = $Path.Substring("HKLM:\".Length)
    try {
        Invoke-LoadNativeMethods -Type GroupPolicy
        if ($Value -eq "<RemoveEntry>") {
            Write-Host "Group Policy: $key\$Name to Not configured"
            [LocalGroupPolicy]::RemoveValue($key, $Name)
        } else {
            Write-Host "Group Policy: $key\$Name to $Value"
            [LocalGroupPolicy]::SetNumber($key, $Name, [int]$Value)
        }
    } catch {
        Write-Warning "Could not change the local Group Policy ($Name): $($_.Exception.Message)"
        return
    }

    Write-Host "Applying the Group Policy..."
    & "$env:SystemRoot\System32\gpupdate.exe" /target:computer /wait:60 | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-Warning "gpupdate ended with code $LASTEXITCODE. Windows applies the policy at the next restart." }
}
