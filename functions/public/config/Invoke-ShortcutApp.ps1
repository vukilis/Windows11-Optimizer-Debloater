
function Invoke-ShortcutApp {
    <#

    .SYNOPSIS
        Creates a shortcut and prompts for a save location

    .DESCRIPTION
        The save dialog is shown on the UI thread; the icon download and the shortcut creation run
        in the background runspace.

    .PARAMETER ShortcutToAdd
        The name of the shortcut to add

    .PARAMETER IconType
        The icon type to use (Dark or Light).

    #>
    param(
        $ShortcutToAdd,
        [ValidateSet("Dark", "Light")]
        [string]$IconType = "Light"
    )

    $downloadUrl = $null
    $destinationPath = $null
    Switch ($ShortcutToAdd) {
        "Win11Deb" {
            $SourceExe = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
            $IRM = 'irm https://vukilis.com/win11deb | iex'
            $Powershell = '-NoProfile -ExecutionPolicy Bypass'
            $ArgumentsToSourceExe = "$powershell $IRM"
            $DestinationName = "Win11Deb.lnk"

            switch ($IconType) {
                "Dark" {
                    $downloadUrl = "https://raw.githubusercontent.com/vukilis/Windows11-Optimizer-Debloater/$branch/icon.ico"
                    $destinationPath = "$env:SystemRoot\win11deb-dark.ico"
                }
                "Light" {
                    $downloadUrl = "https://raw.githubusercontent.com/vukilis/Windows11-Optimizer-Debloater/$branch/icon-light.ico"
                    $destinationPath = "$env:SystemRoot\win11deb-light.ico"
                }
            }
        }
    }

    $FileBrowser = New-Object System.Windows.Forms.SaveFileDialog
    $FileBrowser.InitialDirectory = [Environment]::GetFolderPath('Desktop')
    $FileBrowser.Filter = "Shortcut Files (*.lnk)|*.lnk"
    $FileBrowser.FileName = $DestinationName
    $DialogResult = $FileBrowser.ShowDialog()

    if ($DialogResult -eq [System.Windows.Forms.DialogResult]::OK) {
        $shortcutArguments = @{
            ShortcutToAdd        = "$ShortcutToAdd"
            ShortcutPath         = $FileBrowser.FileName
            SourceExe            = $SourceExe
            ArgumentsToSourceExe = $ArgumentsToSourceExe
            DownloadUrl          = $downloadUrl
            IconPath             = $destinationPath
        }

        Start-BackgroundTask -Name "Create shortcut" -ArgumentList $shortcutArguments -ScriptBlock {
            param($ShortcutToAdd, $ShortcutPath, $SourceExe, $ArgumentsToSourceExe, $DownloadUrl, $IconPath)

            if ($null -ne $IconPath) {
                # Check if the file already exists
                if (-not (Test-Path -Path $IconPath)) {
                    # File does not exist, download it
                    Write-TaskProgress "Downloading the icon"
                    Invoke-WebRequest -Uri $DownloadUrl -OutFile $IconPath -UseBasicParsing
                    Write-Host "File downloaded to: $IconPath" -ForegroundColor Green
                } else {
                    Write-Host "File already exists at: $IconPath" -ForegroundColor Magenta
                }
            }

            Write-TaskProgress "Saving the shortcut"
            $WshShell = New-Object -comObject WScript.Shell
            $Shortcut = $WshShell.CreateShortcut($ShortcutPath)
            $Shortcut.TargetPath = $SourceExe
            $Shortcut.Arguments = $ArgumentsToSourceExe
            if ($null -ne $IconPath) {
                $shortcut.IconLocation = $IconPath
            }
            $Shortcut.Save()

            $bytes = [System.IO.File]::ReadAllBytes($ShortcutPath)
            $bytes[0x15] = $bytes[0x15] -bor 0x20 #set byte 21 (0x15) bit 6 (0x20) ON
            [System.IO.File]::WriteAllBytes($ShortcutPath, $bytes)

            Art -artN "
Shortcut for $ShortcutToAdd has been saved to $ShortcutPath
" -ch DarkGreen

            Invoke-MessageBox -msg "shortcut"
        }
    }else {
        Art -artN "
======================================
== Operation cancelled by the user. ==
======================================
" -ch DarkRed
    }
}
