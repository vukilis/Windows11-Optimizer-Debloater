function Test-StartupApproved {
    <#
    .SYNOPSIS
        Tells whether a Run key value or a Startup folder file is switched on in its StartupApproved key.

    .DESCRIPTION
        The StartupApproved value is 12 bytes. Its first byte is even (02, 06) when the entry is on and odd (03, 07)
        when it is off. An entry without a value is on.

    .PARAMETER Key
        The StartupApproved key (a RegistryKey from Get-Item), or $null when the key does not exist.

    .PARAMETER Name
        The value name: the Run key value name, or the file name in the Startup folder.

    .EXAMPLE
        Test-StartupApproved -Key (Get-Item "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run") -Name "OneDrive"
    #>
    param(
        $Key,
        [Parameter(Mandatory)][string]$Name
    )

    if ($null -eq $Key) { return $true }
    $bytes = $Key.GetValue($Name, $null)
    if (-not ($bytes -is [byte[]]) -or $bytes.Length -eq 0) { return $true }
    return (($bytes[0] -band 1) -eq 0)
}
