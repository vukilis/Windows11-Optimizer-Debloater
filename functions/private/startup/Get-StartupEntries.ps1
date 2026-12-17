function Get-StartupEntries {
    <#
    .SYNOPSIS
        Lists the apps that start with Windows: Run keys, Startup folders and scheduled tasks that run at sign-in or at startup.

    .DESCRIPTION
        Returns one object per entry, with plain data only, so it can run in a background task:
        Id, Group, Kind (Registry, Folder or Task), Name, Command, Enabled, and what Set-StartupEntryState needs to
        turn the entry on or off (ApprovedPath and ApprovedName, or TaskPath and TaskName).

        Run keys and Startup folders are switched on and off in the StartupApproved keys, as Task Manager does:
        a value whose first byte is odd (03) means off, an even one (02) or no value means on.
        Scheduled tasks under \Microsoft\ belong to Windows and are left out.
        HKCU and the user's Startup folder are those of the account the script runs as.

    .EXAMPLE
        Get-StartupEntries | Where-Object Enabled
    #>

    $approvedRoot = "Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved"
    $entries = New-Object System.Collections.Generic.List[object]

    # --- Run keys ---
    $runKeys = @(
        @{ Group = "Registry: this user"; Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"; Approved = "HKCU:\$approvedRoot\Run" }
        @{ Group = "Registry: all users"; Path = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run"; Approved = "HKLM:\$approvedRoot\Run" }
        @{ Group = "Registry: all users"; Path = "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run"; Approved = "HKLM:\$approvedRoot\Run32" }
    )
    foreach ($runKey in $runKeys) {
        $key = Get-Item -Path $runKey.Path -ErrorAction SilentlyContinue
        if (-not $key) { continue }
        $approvedKey = Get-Item -Path $runKey.Approved -ErrorAction SilentlyContinue

        foreach ($valueName in $key.GetValueNames()) {
            if ([string]::IsNullOrEmpty($valueName)) { continue }   # the (Default) value
            $command = "$($key.GetValue($valueName, '', 'DoNotExpandEnvironmentNames'))"

            $entries.Add([PSCustomObject]@{
                Id           = "$($runKey.Path)|$valueName"
                Group        = $runKey.Group
                Kind         = "Registry"
                Name         = $valueName
                Command      = $command
                Enabled      = Test-StartupApproved -Key $approvedKey -Name $valueName
                ApprovedPath = $runKey.Approved
                ApprovedName = $valueName
                TaskPath     = ""
                TaskName     = ""
            })
        }
    }

    # --- Startup folders ---
    $folders = @(
        @{ Group = "Startup folder: this user"; Path = [Environment]::GetFolderPath("Startup"); Approved = "HKCU:\$approvedRoot\StartupFolder" }
        @{ Group = "Startup folder: all users"; Path = [Environment]::GetFolderPath("CommonStartup"); Approved = "HKLM:\$approvedRoot\StartupFolder" }
    )
    $shell = $null
    foreach ($folder in $folders) {
        if ([string]::IsNullOrEmpty($folder.Path) -or -not (Test-Path -LiteralPath $folder.Path)) { continue }
        $approvedKey = Get-Item -Path $folder.Approved -ErrorAction SilentlyContinue

        foreach ($file in @(Get-ChildItem -LiteralPath $folder.Path -File -Force -ErrorAction SilentlyContinue)) {
            if ($file.Name -eq "desktop.ini") { continue }

            $command = $file.FullName
            if ($file.Extension -eq ".lnk") {
                try {
                    if (-not $shell) { $shell = New-Object -ComObject WScript.Shell -ErrorAction Stop }
                    $link = $shell.CreateShortcut($file.FullName)
                    if ($link.TargetPath) { $command = ("$($link.TargetPath) $($link.Arguments)").Trim() }
                } catch {
                    Write-Verbose "Could not read the shortcut $($file.FullName): $($_.Exception.Message)"
                }
            }

            $entries.Add([PSCustomObject]@{
                Id           = $file.FullName
                Group        = $folder.Group
                Kind         = "Folder"
                Name         = $file.BaseName
                Command      = $command
                Enabled      = Test-StartupApproved -Key $approvedKey -Name $file.Name
                ApprovedPath = $folder.Approved
                ApprovedName = $file.Name
                TaskPath     = ""
                TaskName     = ""
            })
        }
    }

    # --- Scheduled tasks that run at sign-in or at startup ---
    $startTriggers = @("MSFT_TaskLogonTrigger", "MSFT_TaskBootTrigger")
    $tasks = @()
    try {
        $tasks = @(Get-ScheduledTask -ErrorAction Stop)
    } catch {
        Write-Warning "Could not read the scheduled tasks: $($_.Exception.Message)"
    }
    foreach ($task in $tasks) {
        if ($task.TaskPath -like "\Microsoft\*") { continue }
        if (-not $task.Triggers) { continue }

        $atStart = $false
        foreach ($trigger in @($task.Triggers)) {
            if ($null -ne $trigger -and $startTriggers -contains $trigger.CimClass.CimClassName) { $atStart = $true }
        }
        if (-not $atStart) { continue }

        $commands = @()
        foreach ($action in @($task.Actions)) {
            if ($null -eq $action) { continue }
            $execute = $action.CimInstanceProperties["Execute"]
            if ($execute -and $execute.Value) {
                $arguments = $action.CimInstanceProperties["Arguments"]
                $text = "$($execute.Value)"
                if ($arguments -and $arguments.Value) { $text = "$text $($arguments.Value)" }
                $commands += $text
            }
        }

        $entries.Add([PSCustomObject]@{
            Id           = "$($task.TaskPath)$($task.TaskName)"
            Group        = "Scheduled tasks"
            Kind         = "Task"
            Name         = $task.TaskName
            Command      = if ($commands.Count -gt 0) { $commands -join "; " } else { "$($task.TaskPath)$($task.TaskName)" }
            Enabled      = ("$($task.State)" -ne "Disabled")
            ApprovedPath = ""
            ApprovedName = ""
            TaskPath     = $task.TaskPath
            TaskName     = $task.TaskName
        })
    }

    $entries.ToArray()
}
