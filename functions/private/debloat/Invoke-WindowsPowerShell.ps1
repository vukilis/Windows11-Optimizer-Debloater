function Invoke-WindowsPowerShell {
    <#
    .SYNOPSIS
        Runs a script in Windows PowerShell 5.1 (powershell.exe) and returns what it writes to the output.

    .DESCRIPTION
        The Appx cmdlets (Get-AppxPackage, Add-AppxPackage) do not work in PowerShell 7 without the Windows
        PowerShell compatibility layer, so the DEBLOAT tab runs them in powershell.exe, as Remove-WinDebloatAPPX does.
        The script is passed with -EncodedCommand, so quotes in it need no escaping. Safe to call in a background task.

    .PARAMETER Script
        The script to run. Write the result to the output, for example as JSON (ConvertTo-Json -Compress).

    .EXAMPLE
        Invoke-WindowsPowerShell -Script "Get-AppxPackage | ForEach-Object { `$_.Name }"
    #>
    param(
        [Parameter(Mandatory)][string]$Script
    )

    $exe = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
    $encoded = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes("`$ProgressPreference = 'SilentlyContinue'`n" + $Script))
    $output = & $exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand $encoded
    return (@($output) | ForEach-Object { "$_" }) -join "`n"
}
