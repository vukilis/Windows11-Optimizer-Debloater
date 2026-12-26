<#
.NOTES
    Author         : Vuk1lis
    Website        : https://vukilis.com
    GitHub         : https://github.com/vukilis
    Name:          : Windows11 Optimizer&Debloater
    Version        : Release - 2026.12.26
#>

#requires -Version 5.1
Set-StrictMode -Version Latest

# Without administrator rights, say so and stop: most changes need the rights and would fail without an error on
# screen. The script does not ask for the rights itself (no UAC prompt); the user opens an administrator terminal.
# Stop with return, not exit: in a run from memory (iwr | iex), exit would close the user's console.
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "This tool needs administrator rights, so it has stopped. Nothing was changed." -ForegroundColor Red
    Write-Host "Right-click the Start button, choose Terminal (Admin) or PowerShell (Admin), and run the same command there." -ForegroundColor Yellow
    return
}

Add-Type -AssemblyName PresentationFramework

Start-Transcript $ENV:TEMP\win11deb.log -Append

$ScriptVersion = "Release 2026.12.26"