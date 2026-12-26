function Test-Administrator {
    <#
    .SYNOPSIS
        Returns $true when this PowerShell runs with administrator rights.

    .EXAMPLE
        if (-not (Test-Administrator)) { return $false }
    #>
    $principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
