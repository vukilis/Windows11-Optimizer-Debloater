<#
.NOTES
    Author         : Vuk1lis
    Website        : https://vukilis.com
    GitHub         : https://github.com/vukilis
    Name:          : Windows11 Optimizer&Debloater
    Version        : Release - 2026.12.17
#>

#requires -Version 5.1
Set-StrictMode -Version Latest

# Self-elevate if not running as administrator
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    if ($PSCommandPath) {
        # Start the same PowerShell (5.1 or 7) elevated, with the script's own parameters. $args holds only the
        # arguments the param block did not bind, so -Config and -Preset come from $PSBoundParameters.
        $elevatedArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass')
        if ($PSBoundParameters.ContainsKey('Config') -or $PSBoundParameters.ContainsKey('Preset')) {
            # Headless mode: keep the elevated console open so its output can be read
            $elevatedArgs += '-NoExit'
        }
        $elevatedArgs += @('-File', ('"{0}"' -f $PSCommandPath))
        foreach ($boundName in @($PSBoundParameters.Keys)) {
            $boundValue = $PSBoundParameters[$boundName]
            if ($boundValue -is [System.Management.Automation.SwitchParameter]) {
                if ($boundValue.IsPresent) { $elevatedArgs += "-$boundName" }
            } else {
                $boundText = [string]$boundValue
                # The elevated process starts in another folder, so a relative config path is made absolute
                if ($boundName -eq 'Config') {
                    try { $boundText = (Resolve-Path -LiteralPath $boundText -ErrorAction Stop).ProviderPath } catch { Write-Warning "Config file not found: $boundText" }
                }
                $elevatedArgs += @("-$boundName", ('"{0}"' -f $boundText))
            }
        }
        $elevatedArgs += @($args)
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = (Get-Process -Id $PID).Path
        $psi.Arguments = $elevatedArgs -join ' '
        $psi.Verb = 'runas'
        $psi.UseShellExecute = $true
        try {
            [System.Diagnostics.Process]::Start($psi) | Out-Null
        } catch {
            Write-Warning "Administrator elevation was cancelled or failed. The application may not work correctly."
        }
        exit
    } else {
        Write-Warning "Script was invoked from memory (e.g., via iex). Cannot self-elevate. Please restart as administrator."
    }
}

Add-Type -AssemblyName PresentationFramework

Start-Transcript $ENV:TEMP\win11deb.log -Append

$ScriptVersion = "Release 2026.12.17"