function Get-OneDriveSkipReason {
    <#
    .SYNOPSIS
        Returns the text that tells the user why OneDrive was not removed and what to do first, or nothing.

    .DESCRIPTION
        Reads the OneDrive folders of the current user from the environment and the Desktop, Documents, Pictures,
        Music and Videos folders from the registry, and checks them with Get-OneDriveBlocker. It only reads.

        It throws when something cannot be read. The caller must then leave OneDrive alone (see DblOneDrive in
        tweaks.json): no answer is not the same as "nothing in the way".

    .EXAMPLE
        Get-OneDriveSkipReason
    #>

    # The app hides errors by default. Here a skipped statement could look like "nothing in the way".
    $ErrorActionPreference = 'Stop'

    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
    $valueNames = [ordered]@{ Desktop = 'Desktop'; Documents = 'Personal'; Pictures = 'My Pictures'; Music = 'My Music'; Videos = 'My Video' }
    $folders = [ordered]@{}
    foreach ($name in $valueNames.Keys) {
        $value = Get-RegistryEntryValue -Path $key -Name $valueNames[$name]
        if ($null -eq $value) { throw "The location of the $name folder could not be read." }
        # The text can hold %USERPROFILE% or %OneDrive%. Without a value, Windows uses the default location.
        if ($value.Exists) { $folders[$name] = [Environment]::ExpandEnvironmentVariables([string]$value.Value) }
    }

    $blockers = @(Get-OneDriveBlocker -Root $Env:OneDrive, $Env:OneDriveConsumer, $Env:OneDriveCommercial -UserFolder $folders)
    if ($blockers.Count -eq 0) { return }

    $steps = foreach ($blocker in $blockers) {
        switch ($blocker.Kind) {
            "FolderBackup" { "It backs up $($blocker.Items -join ', '): turn off folder backup in the OneDrive settings first." }
            "CloudOnly" { "Some files are only in the cloud: choose 'Always keep on this device' on the OneDrive folder and wait for the download first." }
            default { "The folder $($blocker.Items -join ', ') could not be checked for files that are only in the cloud." }
        }
    }
    return "OneDrive was not removed. $($steps -join ' ')"
}
