# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

Releases are named by their date, as `Release YYYY.MM.DD`. Releases up to 5.0 used version numbers.

Releases marked `[DEV]` are development releases from the `dev` branch (`vukilis.com/win11dev`) that were not published as a full release. A release that is merged into `main` is a full release and carries no `[DEV]` mark.

## Release 2026.12.26

### Added

- Optimization: Laptop preset, a fourth preset switch next to Fast, Mega and Ultra. It ticks the privacy and service tweaks of Fast plus Disable Background Apps, for battery life. It leaves out what costs battery or matters on a laptop: Disable Hibernation, Disable Power Throttling, the Ultimate Performance plan, Disable BitLocker and Disable Location Tracking (time zone and Find my device need location). It is a separate list (`laptopPresetButton` in `preset.json`), not part of the Fast, Mega, Ultra chain, and works from the command line too: `-Preset Laptop`.
- Install: Check for upgrades button. It lists every app on the PC that has a newer version, also apps that are not in the catalog, with the installed and the available version, at the top of the app list. It uses the package manager picked on the tab: winget (the `Microsoft.WinGet.Client` module when it is installed, otherwise `winget upgrade --include-unknown`) or Chocolatey (`choco outdated`). It replaces the old Upgrade button (see Removed). Upgrade selected and Upgrade all upgrade the apps one by one, with progress and Cancel, and take the upgraded apps off the list. The search box filters the list too. New files: `ConvertFrom-WingetUpgradeTable`, `Get-AvailableUpgrades` and `Invoke-PackageUpgrade` in `functions/private/installs`, and `Invoke-CheckUpgrades`, `Invoke-UpgradeAvailable` and `Update-UpgradesView` in `functions/public/installs`.
- Debloat: Restore apps... button. It lists the apps of the removal list that are not installed for your account, such as Calculator, Photos or Snipping Tool, and brings back the ticked ones: when the app's files are still on the PC it registers them again (`Add-AppxPackage -Register`), otherwise it installs the app from the Microsoft Store with winget. `msAppxDebloat.json` has a new optional `storeId` field for that, filled in for every app that the Store offers. New files: `Get-RemovedAppx`, `Restore-WinDebloatAPPX` and `Invoke-WindowsPowerShell` in `functions/private/debloat`, and `Invoke-RestoreDebloat`, `Invoke-RestoreDebloatRun` and `Update-RestoreDebloatView` in `functions/public/debloat`.
- Debloat: Recommended preset, above the Gaming preset. It ticks every app except the ones most people use (Calculator, Camera, Clock, Notepad, Paint, Photos, Snipping Tool, Terminal, Sound Recorder, Media Player, Sticky Notes, Outlook, Phone Link, Quick Assist, Family Safety, Microsoft Copilot, Movies & TV, and the Xbox app with its sign-in parts and Game Bar), so it removes Widgets, news and weather, Clipchamp, To Do and the apps Windows installed for you. Only one preset is on at a time, and Select all and Clear turn them off. The apps it keeps have the new `essential` field in `msAppxDebloat.json`. New file: `functions/public/debloat/Invoke-ToggleRecommendedPreset.ps1`.
- Debloat: search box, which finds an app by the name shown or by its package name. Each app now shows its everyday name (Calculator, Snipping Tool, Phone Link) above the package name, in the list, the removal list and the Restore apps flyout, and the list is sorted by that name. `msAppxDebloat.json` has a new `content` field for it.
- Debloat: 19 more apps that come with Windows 11 or that it installs or pins in Start for a new account: Tips, Movies & TV, Microsoft Family Safety, Edge Game Assist, Spotify, Disney+, Netflix, WhatsApp, TikTok, Instagram, Messenger, Prime Video, LinkedIn, Candy Crush Saga, Candy Crush Soda Saga, Roblox, Picsart, Adobe Express Photos and Duolingo. Their package names and Store ids come from the Microsoft Store catalog. The list now has 51 apps.

- Info: Boot time history card. Load boot times reads the last 20 full boots from the Windows boot log (event 100 of Diagnostics-Performance) and shows each as a bar: the time to desktop, then the time until Windows settled, with the date. The boots after your first tweak are marked, and the card compares the average time to desktop before and after it. A Hide button in the card header folds the list away (Show brings it back without loading it again); the Reliability history card has the same button. Save-TweakSnapshot now keeps the time of the first tweak in `%LOCALAPPDATA%\win11deb\first-tweak.txt`, because only the newest 10 snapshots are kept. New files: `Get-BootHistory` and `Measure-BootHistory` in `functions/private/helper`, `Get-FirstTweakTime` in `functions/private/optimization`, and `Invoke-BootHistory` and `Update-BootHistoryView` in `functions/public/info`.
- Info: Copy system info button, next to the up time. It copies a short plain-text summary for a bug report on GitHub: the app's release, the PowerShell version, the Windows edition, version and build (with the update revision), the display language, the CPU, each GPU with its driver version, the RAM and each disk with its free space per drive. It leaves out anything personal: no user or computer name, serial numbers, IP or MAC addresses. The status bar confirms the copy. New files: `Get-SystemInfo` and `Format-SystemInfo` in `functions/private/helper`, and `Invoke-CopySystemInfo` in `functions/public/info`, plus the `IconCopy` icon in `MainWindow.xaml`.
- Optimization: Test speed button on the DNS card. It measures how fast each DNS provider in the list, and the DNS server your network hands out (Default / DHCP), answers from your PC: the median of 16 lookups of common websites. The results are listed on the card, fastest first, with the fastest highlighted and "timeout" for a server that does not answer. It changes no setting; Apply DNS still does that. The provider addresses moved from `Invoke-ApplyDNS` to `Get-DnsProviders`, which both use. New files: `Get-DnsProviders`, `Get-DhcpDnsServer`, `Get-DnsResponseTime` and `Measure-DnsServer` in `functions/private/optimization`, and `Invoke-DnsBenchmark` and `Update-DnsBenchmarkView` in `functions/public/optimization`.
- Install and Debloat: a list of what failed. When an app could not be installed, uninstalled or removed, a panel above the status bar names it with the reason (the download failed, the app is running, no installer for this PC, ...), and Retry failed runs only those apps again. It stays until you close it. New files: `Get-PackageExitResult` and `Start-PackageTask` in `functions/private/installs`, `Invoke-RemoveAppxPackages` and `Start-AppxRemovalTask` in `functions/private/debloat`, and `Format-ResultSummary`, `Write-ResultSummary`, `Show-TaskResults`, `Update-TaskFailures` and `Invoke-RetryFailed` in `functions/private/helper`.
- Optimization: Detect applied marks a tweak that is only half applied, for example after a Windows feature update, with "Partly applied: 12 of 45", and the status bar sums up the result. Tweaks that only run a script (BitLocker, OneDrive, Classic Right-Click Menu, Ultimate Performance and 14 more) can be detected too, through the new optional `DetectScript` field in `tweaks.json`. New files: `Get-TweakState` and `Get-RegistryEntryValue` in `functions/private/optimization`, and `Set-TweakPartialMark` in `functions/public/optimization`.
- Config: the exported file also holds the switches and dropdowns of the OPTIMIZATION tab, as they are on the PC, under the new keys `toggles` and `dropdowns`, so a config file can carry a whole setup to another PC. `-Config` and Import set only the ones that differ from the system, after one tweak snapshot. When a ticked tweak sets the same value as a switch, the tweak wins. An unknown name or option gets a warning and is skipped, and files without these keys work as before. New files: `Set-TweakToggle`, `Set-TweakDropdown`, `Get-TweakToggleState`, `Get-TweakSwitchStates`, `Get-TweakSwitchChanges` and `Invoke-TweakSwitchChanges` in `functions/private/optimization`, and `Update-TweakSwitches` in `functions/public/optimization`.
- Command line: a Windows restore point before `-Preset` applies its tweaks, unless there is one from today. `-Config` follows the file, as before. When no restore point could be created, the work goes on, and the console says so. The System Restore Point tweak shows that in the status bar at the end. New files: `Write-TaskWarning` and `Test-Administrator` in `functions/private/helper`.
- Updates: when an ended pause of an earlier version still keeps automatic updates off, the app says so in the status bar at startup, with the button to press on the Updates page. It changes nothing by itself. New files: `Get-UpdatePauseExpiry`, `Test-UpdatePauseLeftover`, `Get-UpdatePauseButton` and `Initialize-UpdatePauseNotice` in `functions/private/config`.

### Changed

- Optimization: new layout for the presets and action buttons. The presets are now tiles with an icon, a short description and a check mark, in one row or in two when the window is narrow or the text is large. The action buttons have icons and move to a second row when they do not fit; Preview and Run tweaks stay on the right.
- Optimization: Disable Telemetry now changes only telemetry and privacy settings. It also turns off the advertising ID for your account and the collection of typed text. The `DiagTrack` and `WerSvc` services are now part of the tweak instead of a script, so snapshots, Restore and Detect applied cover them. What did not belong there has moved:
  - App suggestions and automatic app installs are now part of Disable ConsumerFeatures, which is in every preset.
  - New checkbox Disable Network Throttling for Multimedia (in Fast, Mega and Ultra, not in Laptop). It sets `SystemResponsiveness` to 10: Windows treats the old value 0 as its default, 20.
  - New checkbox Larger IRP Stack for Shared Folders, for the "Not enough server storage" error. It is in no preset.
  - New switches Remote Assistance, Reminders to Finish Setting Up the PC, and Detailed File Copy Dialog. Presets no longer change these three.
  - The menu delay stays in Visual Effects, and opening File Explorer on This PC stays in Remove Home from Explorer.
- Config: Import applies the switches and dropdowns of the file at once, like a click on them; apps, tweaks, features and the removal list are still only selected. It does not change Windows Update: when the file holds an update mode, the status bar names the button to press on the UPDATES tab.
- Optimization: Restart Computer no longer forces apps to close, so Windows first asks the ones with unsaved work.
- Install: Install / Upgrade and Uninstall ask you to tick an app first when none is ticked, instead of running an empty task.
- Debloat: the Actions card is laid out as the steps you take, numbered: 1 Pick apps (Select all and Clear side by side, and the Recommended and Gaming presets), 2 Check the list (Update removal list, with an arrow to the list), 3 Uninstall (a red button, "Uninstall apps on the list", with what it removes), then Undo with Restore apps.... The buttons have icons, and each step says what it does. The counter moved to the Removal list card, and the left card is now "Removable apps". New styles in `MainWindow.xaml`: `ButtonIcon`, `StepBadge`, `StepNumber` and `StepTitle`, and the icons `IconCheck`, `IconClear`, `IconArrowRight` and `IconRestore`.
- The script no longer runs without administrator rights, and it does not ask for them itself. It says how to open PowerShell as administrator and stops, before the window, `-Preset` or `-Config`. Before, `win11deb.ps1` run from a file showed a UAC prompt, and a run from memory (`iwr ... | iex`) went on without the rights, so many changes failed without an error.
- Optimization: Remove OneDrive first checks whether OneDrive is still in use. It is skipped while OneDrive backs up Desktop, Documents, Pictures, Music or Videos, or while some files are only in the cloud, and the status bar says what to do first. The check downloads nothing, and works with `-Preset` and `-Config` too. New files: `Get-OneDriveSkipReason`, `Get-OneDriveBlocker`, `Find-CloudOnlyItem` and `Test-PathInside` in `functions/private/optimization`.
- Optimization: new checkbox Remove Widgets, which uninstalls the Widgets apps; Undo installs them again from the Microsoft Store. The switch Widgets Button in Taskbar stays, and now sets the Group Policy "Allow widgets", because Windows refuses the old setting. It does not work on Windows Home, which has no Group Policy. The switch is off while Widgets are not installed. New files: `Set-GroupPolicyValue` and `Test-AppxInstalled` in `functions/private/optimization`.
- Optimization: when Windows refuses the change of a switch, the status bar says so.
- Optimization: Services - Set to Manual no longer changes the location service, nor the services that Windows ships disabled (Remote Registry, Routing and Remote Access, OpenSSH agent, Net.Tcp Port Sharing). Disable Location Tracking now turns the location service off.
- Optimization: smaller changes to what some tweaks set:
  - Disable Activity History no longer sets the policy `EnableActivityFeed` to 0, so clipboard history keeps working. Undo removes its policies instead of setting them to 1.
  - Disable BitLocker does nothing when the system drive is not encrypted.
  - Bing Search in Start Menu sets only `BingSearchEnabled`. It no longer changes the Cortana consent, search highlights and cloud search.
  - Sticky Keys sets the flags 506 instead of 510 when you turn it on.
- Optimization: clearer descriptions for Activity History, Location Tracking, Power Throttling, Personalization Settings, Bing Search, Sticky Keys, Snap Assist Flyout and Settings Home Page.
- The version shows `[DEV]` after it when the script comes from the `dev` branch: in the title bar, on the About page, in the console and in Copy system info.

### Removed

- Optimization: the tweak Set Hibernation as default (laptops). It did not make laptops hibernate, only sleep after 60 minutes. Disable Hibernation stays, for desktop PCs. Config files that still hold the old tweak get a warning, and it is skipped.
- Optimization: Disable Telemetry no longer sets the Windows 10 leftovers (People, News and interests, Meet Now), nor values that only repeated the Windows default (driver search, page file at shutdown, mouse hover time, network usage driver).
- Install: the Upgrade button, which upgraded only the ticked catalog apps. Check for upgrades lists every app that has a newer version, catalog apps included, and upgrades the ticked ones or all of them. Install / Upgrade still upgrades a ticked app that is already installed.
- Optimization: the six Mullvad DNS providers (`Mulvad...`) of the DNS card. Mullvad discontinued its public DNS service on November 2, 2026, and its servers only took encrypted DNS, so applying one could leave the PC without name resolution. If you applied one, pick another provider or Default and press Apply DNS. A config file that still names one gets a warning, and its DNS setting is skipped.
- The "Not running as administrator" bar in the window, which can no longer show.

### Fixed

- Optimization: the preset switches were cut off or disappeared when the window was made narrower.
- Optimization: the tooltip of the Fast preset still said that it empties the Recycle Bin, which it no longer does.
- Optimization: Undo of Disable Telemetry wrote wrong defaults for `NetworkThrottlingIndex`, `SystemResponsiveness`, `MenuShowDelay`, `IRPStackSize` and the network usage driver (`Ndu`). Undo now also repairs what an earlier release left on the PC. New file: `functions/private/optimization/Reset-OldTelemetryValues.ps1`.
- Optimization: the `AdGuard_Ads_Trackers_Malware_Adult` DNS provider had servers that do not answer. It now uses AdGuard's Family protection servers, `94.140.14.15` and `94.140.15.16`.
- Install: the status bar said "finished" even when winget or Chocolatey could not install or uninstall an app. It now checks each exit code and sums up the run, such as "8 installed, 2 failed". An app that is already up to date does not count as a failure, and one that needs a restart shows the "Restart needed" notice.
- Debloat: removing an app hid every error and did not wait for the removal for your account. It now waits, and checks that the app is really gone.
- Optimization: Detect applied ticked a tweak as soon as one of its registry values matched, also values that are the same on an untouched Windows, and a service tweak when none of its services exist. It now compares every value, service and scheduled task.
- Command line: `-Config` ended with "Configuration applied successfully!" also when apps failed. It now ends with the same summary and the list of failed apps, and names the apps it skips because they are not in the app list or have no package for the chosen package manager.
- Optimization: Restart Computer ran before the service tweaks, so with a preset the restart could start before the services were set. It now always runs last: after every other tweak, and with `-Config` after the features, apps and Windows Update settings too. New files: `Invoke-RestartWindows` in `functions/private/helper` and `Get-TweakRunOrder` in `functions/private/optimization`.
- Command line: `-Config` did not turn on .NET, Legacy media, WSL and Windows Sandbox, and set up Hyper-V and NFS only partly. It now does the same as the Install button of the CONFIG tab. New file: `functions/private/config/Invoke-FeatureEntry.ps1`.
- Command line: `-Config` ignored the Windows Update mode, and the export never wrote it. The export now reads the mode from the system (disabled, paused or recommended; the Windows default is left out), and `-Config` applies it. New files: `Get-UpdateMode` and `Invoke-UpdateMode` in `functions/private/config`.
- Command line: `-Config` runs the tweaks in their normal order, whatever their order in the file, and warns about unknown tweaks and features.
- Config: a Windows feature that this edition of Windows does not have now shows a warning, and the other features are still turned on.
- Optimization: the Ultimate Performance tweak could close the PowerShell window when `powercfg` returned no plan. It now shows a warning.
- Config: importing a config file with an unknown DNS provider now shows a warning in the console instead of skipping it silently.
- Updates: Pause for 5 weeks also set the policy `NoAutoUpdate`, which does not expire, so automatic updates stayed off after the 5 weeks. It now writes only the pause dates, and Windows ends the pause itself. Pausing again removes the policy that an earlier pause left.
- Updates: with some regional formats (Thai, Finnish), the pause dates were written in a form that Windows cannot read.
- Config: the export left out, without a word, that an ended pause still keeps updates off. It now says so and names the button to press.
- Optimization: System Restore Point reported success also when Windows had skipped the restore point. It now checks that a new one exists.
- Optimization: Services - Default did not restore the Windows defaults of nine services. It now does, and disables again the four services that Services - Set to Manual had set to Manual.
- Optimization: Undo of Disable Windows Sounds left the sounds silent. It now restores the sounds of the Windows default scheme.
- Optimization: Disable & Remove WindowsAI stopped at its first line on a PC without the CoreAI package, so Copilot and Recall stayed.
- Optimization: Disable Delivery Optimization wrote to an old place in the registry. It now sets the policy that Microsoft documents.
- Optimization: Power Throttling did not say that it also turns off Fast Startup, and Show File Extensions wrote the messages of another switch.
- Optimization: Verbose Logon Messages, Detailed BSoD and End Task showed as on when Windows had no value for them, which means off, and the config export wrote them as on. The switches also read the system again after every switch, Run tweaks and Undo.
- Optimization: Personalization Settings wrote an incomplete accent palette, and its Undo turned off the picture on the sign-in screen.
- Optimization: Services - Smart Startup had no Undo for the svchost.exe threshold, and its Undo set Internet Connection Sharing to Automatic instead of Manual.
- Optimization: Disable Razer Software Auto-Install did not block the folder on a Windows that is not in English.
- Optimization: Modern Cursor Dark and Light failed with "Cannot add type" when you applied one after an Undo in the same session.

## Release 2026.12.17

### Added

- Optimization: three new dropdowns. "Windows feature update version" (Essential tweaks) keeps Windows Update on 24H2, 25H2 or 26H2, or sets No limit. "Diagnostic data level" (Essential tweaks) sets Windows default, Security, Required or Optional; Security works only on Enterprise, Education and Server. "DNS over HTTPS" (DNS card) sets Default, Off, Allow or Require, and needs a restart.
- Optimization: Preview button next to Run tweaks. It lists what the ticked tweaks will change (registry values, services, scheduled tasks, firewall rules and the scripts they run) and which of them need a restart, without changing anything. The preview has its own Run tweaks button. New files: `functions/private/optimization/Get-TweakPreview.ps1`, `functions/public/optimization/Get-SelectedTweakNames.ps1` and `Invoke-TweakPreviewButton.ps1`.
- Command line: `-Preset Fast|Mega|Ultra` applies an OPTIMIZATION preset's tweaks with no GUI and no config file, for example `& ([ScriptBlock]::Create((irm https://vukilis.com/win11deb))) -Preset Fast`. Like `-Config`, it saves a tweak snapshot first and lists the changes that need a restart. Using `-Config` and `-Preset` together is refused. New files: `functions/public/config/Invoke-ApplyConfig.ps1` (shared by both) and `Invoke-ApplyPreset.ps1`.
- Optimization: four new switches. "Seconds in Taskbar Clock" (Start menu and taskbar; restarts Explorer), "Hide OneDrive and Microsoft 365 Ads" in File Explorer (sync provider notifications), and in System "No Automatic Restart for Updates" (no restart for updates while a user is signed in) and "Stop Edge Running in the Background" (Startup boost and background mode off).
- Optimization: Disk cleanup card. Measure shows how much space each item uses: temporary files, Windows Update cache, Delivery Optimization cache, Recycle Bin, Windows.old, thumbnail cache, crash dumps and error reports, and Run Disk Cleanup (every other Windows Disk Cleanup handler, such as Update Cleanup and old logs; never the Downloads folder, file versions or recovery files). Clean selected cleans the ticked items in one task, with progress and Cancel, then measures them again and shows how much space was freed. New files: `Get-DiskCleanupTargets`, `Get-DiskCleanupFolderSize`, `Measure-DiskCleanup`, `Clear-DiskCleanupFolder`, `Invoke-CleanMgrHandler`, `Invoke-DiskCleanupItem` and `Format-ByteSize` in `functions/private/optimization`, and `Invoke-DiskCleanupMeasure`, `Invoke-DiskCleanupRun` and `Update-DiskCleanupView` in `functions/public/optimization`.
- Info: Reliability history card. Load history lists the app crashes, apps that stopped responding, blue screens (by stop code) and failed updates of the last 30 days, grouped by app or update, with how often and when last. It reads Reliability Monitor's data (`Win32_ReliabilityRecords`), or the event logs when that is empty, and the BugCheck events. Open Reliability Monitor runs `perfmon /rel`. New files: `functions/private/helper/Get-ReliabilityHistory.ps1`, `functions/public/info/Invoke-ReliabilityHistory.ps1`, `Invoke-ReliabilityMonitor.ps1` and `Update-ReliabilityView.ps1`.
- Optimization: every card (Essential tweaks, Advanced tweaks, Misc tweaks, DNS, Services, Disk cleanup) and every section of switches (Appearance, Start menu and taskbar, File Explorer, Snap and windows, Input and sign-in, System) folds and unfolds when you click its title. A search opens the folded groups while the box holds text.
- Info: Power reports card with Battery report and Energy report buttons (`powercfg /batteryreport` and `powercfg /energy`). The report is written to `%TEMP%` and opens in the browser. The Battery report button shows only on PCs with a battery. The energy report watches the PC for 60 seconds with a countdown in the status bar, and Cancel stops it cleanly.

### Changed

- Optimization: Delete Temporary Files, Empty Recycle Bin and Run Disk Cleanup are no longer in Essential tweaks or in the Fast, Mega and Ultra presets; the new Disk cleanup card does this, and shows what it frees. A config file that still lists them skips them with a warning.
- Disable Telemetry also sets the diagnostic data policy (`AllowTelemetry`) to Security, so the new dropdown shows the level it leaves.
- Optimization: the Ultimate Performance Plan checkbox moved from its own Power plan card into Misc tweaks, under Multiplane Overlay, with a "Power plan" heading like the dropdowns. The search finds it by that heading too.
- `preset.json` is embedded as `$tweakPresets` (it was `$preset`, which PowerShell treats as the same variable as the new `-Preset` parameter).

### Fixed

- When the script elevated itself, it lost `-Config`; it now passes `-Config` and `-Preset` on to the elevated PowerShell.
- `iwr -useb vukilis.com/win11dev | iex` stopped at once with "The attribute cannot be added because variable Preset with value  would no longer be valid". Under `iex` the `param()` block runs as plain variable declarations, and the `[ValidateSet()]` on `-Preset` rejected its empty value. The header now checks the `-Preset` name itself.

## Release 2026.12.16 [DEV]

### Added

- Optimization: Appearance section with the Dark Theme for Windows switch. It changes the Windows theme (apps and system) and restarts Explorer, as the title bar button did before.
- Startup: new page after Updates that lists the apps that start with Windows, with a switch for each that applies at once. It shows the Run keys (this user and all users), the Startup folders and the scheduled tasks that run at sign-in or at startup (Windows tasks are left out), with a search box, a Refresh button and an "On: X of Y" count. Turning an app off works as in Task Manager (the `StartupApproved` keys) and deletes nothing; a scheduled task is disabled. The list loads when the page is first opened.
- Optimization: true rollback. Before Run tweaks, Undo tweaks, a switch, a dropdown or a `-Config` file changes anything, the current values are saved as a snapshot in `%LOCALAPPDATA%\win11deb\history\<yyyy-MM-dd_HHmmss>.json`: registry values with their type (a missing value is recorded as missing), service startup types and scheduled task states. The newest 10 are kept.
- Optimization: Restore... button in the command bar. It lists the snapshots, newest first, and puts the picked one back in the background: it sets the saved values, deletes the values that were missing, then updates the switches and dropdowns. A restore first saves a snapshot too, so it can be undone. Scripts that tweaks ran are not undone (the console names those tweaks). Open folder shows the snapshot files.
- New files for the rollback:
  - `functions/private/optimization/Save-TweakSnapshot.ps1`, `Restore-TweakSnapshot.ps1`, `Get-TweakSnapshots.ps1`: write, restore and list the snapshots.
  - `functions/public/optimization/Invoke-TweakHistoryButton.ps1`, `Invoke-TweakSnapshotRestore.ps1`, `Invoke-TweakHistoryFolder.ps1`: the Restore flyout and its buttons.
- Config: Repair Windows (DISM + SFC) button under Fixes and backups. In one background task it runs `DISM /Online /Cleanup-Image /RestoreHealth`, then `sfc /scannow`, and with "Also scan the drive (chkdsk)" ticked, `chkdsk /scan` on the system drive. The status bar shows each step, Cancel stops between steps, and the console shows the output and the exit code of each tool. New file: `functions/public/config/Invoke-RepairWindows.ps1`.
- Status bar: "Restart needed" notice. After a change that needs a restart, the status bar keeps "Restart needed to finish: ..." with the changes it names, and Restart and Later buttons. Restart asks for a second press, then restarts Windows; open apps are asked to close first. Later hides the notice until another change needs a restart. It counts tweaks marked `RequiresRestart`, Windows features, Repair Windows, the network and Windows Update resets, the Windows Update settings, and restarts that Windows itself starts waiting for (`RebootPending`, `RebootRequired`, `PendingFileRenameOperations`) while the app is open. A `-Config` run names them in the console.
- Tweaks: optional `RequiresRestart: true` field in `tweaks.json`, set on Disable Recall, Disable & Remove WindowsAI, Disable WPBT, Disable Teredo, Prefer IPv4 over IPv6, Disable IPv6, Time UTC, Disable svchost.exe Splitting, Disable Power Throttling, Disable UAC, Disable Core Isolation, Multiplane Overlay and S3 Sleep. A Pester test checks that it is a boolean.
- Optimization: each of those tweaks shows a small restart icon (a circular arrow in the accent colour) after its label (checkboxes, switches and dropdowns), and its tooltip ends with "Takes effect after Windows restarts.", so the user knows before applying it. The search box still matches the label as before.
- New files for the restart notice: `functions/private/helper/Request-Restart.ps1`, `Get-PendingRestart.ps1`, `Initialize-RestartNotice.ps1`, `Update-RestartNotice.ps1` and `Invoke-RestartNoticeButton.ps1`, and `functions/public/optimization/Initialize-RestartBadges.ps1` for the badges.
- New files: `functions/private/helper/Invoke-AppThemeButton.ps1` and `Update-AppThemeButton.ps1`.
- New files for the Startup page:
  - `functions/private/startup/Get-StartupEntries.ps1`: reads the startup apps.
  - `functions/private/startup/Set-StartupEntryState.ps1`: turns one on or off.
  - `functions/private/startup/Test-StartupApproved.ps1`: reads its `StartupApproved` state.
  - `functions/private/startup/Update-StartupList.ps1`, `Update-StartupCount.ps1`: build the rows and the count.
  - `functions/public/startup/Initialize-StartupApps.ps1`, `Invoke-StartupRefresh.ps1`, `Invoke-StartupToggle.ps1`: load the page, Refresh, and the switches.

### Changed

- Sidebar: the pages are now in this order: Info, Install, Optimization, Debloat, Updates, Startup, Config. Each button `Tab<N>BT` opens the page named `Tab<N>` (OPTIMIZATION is `Tab3`, STARTUP is `Tab6`).
- Search boxes: `Initialize-SearchFilter` can run again for a list that is rebuilt (the Startup page) without connecting the box twice.

- Title bar: the theme button now changes only the theme of this app, at once, and no longer changes Windows or restarts Explorer. It shows a moon in dark mode and a sun in light mode. Until it is pressed, the app follows the Windows app mode; after that it keeps the chosen theme until it is closed.

## Release 2026.12.06

### Added

- Info: up time next to the PC name, updated every second.
- Optimization: search box that filters tweaks by label, tweak name or card title.
- Optimization: Ultra preset (37 tweaks): Mega plus Edge and Brave debloat, Copilot, Search Indexer, Store recommendations, device companion apps, IPv6, Teredo, dual-boot UTC, RDP file warnings, tray notifications and Game Bar.
- Optimization: new tweaks:
  - Essential: Prevent Device Companion Apps, Disable Windows Platform Binary Table (WPBT).
  - Advanced: Disable Logitech Download Assistant Auto-Install, Debloat Brave Browser, Disable Reserved Storage, Disable svchost.exe Splitting.
  - Switches: Disable Lock Screen, Enable Long Paths.
- Optimization: a note at the bottom of the tab that recommends the Fast preset.
- Optimization and Install: each preset switch has a tooltip that says what it does.
- Install: app cards with an icon in front of the name. Icons are bundled in the script; an app without one shows its website's favicon, or the first letter of its name.
- Dropdown tweaks: `Type: "ComboBox"` in `tweaks.json`, with `ComboItems`, `ComboDescriptions` and a value per option in `registry[].Values`.
- Pester tests: dropdown values, preset contents (checkbox tweaks only, in the XAML, each preset holds the smaller one), INSTALL preset ids, app links, and icon size and names.
- New files:
  - `config/appPreset.json`: app ids of the Lite, Developer and Gaming presets.
  - `config/icons/<app id>.png`: 280 app icons (48x48, at most 8 KB), embedded by `compile.ps1` as `$appIcons`.
  - `functions/private/helper/Initialize-SearchFilter.ps1`: reads the search groups of both search boxes.
  - `functions/private/helper/Invoke-SearchFilter.ps1`: filters the groups on each keystroke.
  - `functions/private/helper/Set-SearchIcon.ps1`: switches a search box between the search and reset icons.
  - `functions/private/helper/Show-TaskStatusNotice.ps1`: short notice in the status bar.
  - `functions/private/installs/Get-AppIcon.ps1`: decodes a bundled icon.
  - `functions/private/installs/Initialize-AppCards.ps1`: gives the app cards their icons and tooltips after the window shows.
  - `functions/private/installs/New-AppIconElement.ps1`: builds the icon element of an app card.
  - `functions/private/installs/Set-AppCardIcon.ps1`: sets a card's icon (bundled, favicon or letter).
  - `functions/private/optimization/Get-TweakComboSelection.ps1`: finds the dropdown option that matches the registry.
  - `functions/public/info/Initialize-UpTime.ps1`, `functions/public/info/Update-UpTime.ps1`: the up time.
  - `functions/public/installs/Invoke-ToggleAppPreset.ps1`: all INSTALL presets.
  - `functions/public/optimization/Initialize-TweakComboBoxes.ps1`: fills the dropdown tweaks.
  - `functions/public/optimization/Invoke-TogglePreset.ps1`: all OPTIMIZATION presets.
  - `functions/public/optimization/Invoke-TweakComboBox.ps1`: applies a dropdown choice in a background task.

### Changed

- Presets (Optimization and Install): no longer lock each other. Turning one on turns the other off and swaps the ticked items; turning one off unticks only its own items.
- Optimization presets:
  - Fast (14 tweaks): adds Disable Recall, Run Disk Cleanup, Disable WPBT and Services - Set to Manual; drops Disable UAC, Disable Storage Sense and Modern Cursor Light.
  - Mega (25 tweaks): Fast plus PowerShell 7, Classic Right-Click Menu, Remove Home and Gallery from Explorer, Remove OneDrive and Disable Windows Sounds. Store recommendations, Edge debloat, Search Indexer and tray notifications moved to Ultra.
  - Disable Storage Sense and Disable Core Isolation are in no preset.
- Install: the Developer preset also ticks Git, and presets skip apps that have no Chocolatey package while Chocolatey is selected.
- Info: Disk health and Disk space are one Disks card, which opens on the Windows disk.
- Optimization: Essential and Advanced tweaks are separate cards.
- Optimization: Disable Multiplane Overlay is now a Multiplane Overlay dropdown: Enabled, Disabled (Compatibility), Fully Disabled.
- Optimization: Enable Game Mode is now a Game Mode switch, and also sets `AutoGameModeEnabled`.
- Optimization: renamed Set Display for Performance to Visual Effects - Set to Best Performance, and Disable Notifications & Calendar to Disable System Tray Notifications and Calendar.
- Optimization: Remove OneDrive keeps your files and user folders, deletes the OneDrive folder only if it is empty, disables `OneSyncSvc`, and falls back to the user's OneDrive uninstaller. Undo reinstalls it with winget.
- Optimization: Disable Telemetry no longer hides Task View, turns on long paths or sets `AutoEndTasks`.
- Install: the app search works like the Optimization one, and app columns are at least 240 px wide (220 before).
- Config: the MAS tooltip warns that antivirus may flag it (false positive).
- Debloat: the Xbox preset section is now Presets, and its switch is Gaming preset, with a tooltip, because it selects every app except the Xbox apps. It now also selects Weather (`Microsoft.BingWeather`) and Media Player (`Microsoft.ZuneMusic`), which it used to keep.
- About: the rows are Author, Website, GitHub and Version. GitHub links to the project repository, and Version shows the latest GitHub release and links to its release page.

### Removed

- Optimization: Disable WiFi Sense (Windows removed Wi-Fi Sense in 1803) and Disable GameDVR.
- All message boxes. The status bar reports the result; the only dialog left asks before closing the window while a task runs.
- Install: the message box before the credentials prompt.
- Deleted files:
  - `functions/private/helper/Invoke-MessageBox.ps1`
  - `functions/private/installs/Invoke-Filter.ps1` (replaced by `Invoke-SearchFilter`)
  - `functions/public/installs/Invoke-ToggleLitePreset.ps1`, `Invoke-ToggleDevPreset.ps1`, `Invoke-ToggleGamingPreset.ps1` (replaced by `Invoke-ToggleAppPreset`)
  - `functions/public/optimization/Invoke-ToggleFastPreset.ps1`, `Invoke-ToggleMegaPreset.ps1` (replaced by `Invoke-TogglePreset`)

### Fixed

- Disable Recall also turned off Smart App Control.
- Disable Telemetry disabled a nonexistent `wermgr` service instead of `WerSvc`.
- Undo now restores the Windows default for Disable UAC, Disable Windows Search Indexer, Disable Auto Adjust Volume, Disable Storage Sense and Classic Alt+Tab.
- Classic Alt+Tab description: it hides Edge tabs, not thumbnails.
- Services - Set to Manual undid Disable Telemetry and Disable Windows Search Indexer; it no longer touches `DiagTrack`, `WerSvc` or `WSearch`.
- Disable IPv6 with Disable Teredo or Prefer IPv4 left IPv6 half on; Disable IPv6 now runs last.
- Remove OneDrive restarted Explorer elevated and in every session; it now uses `Invoke-ExplorerUpdate`.
- Disable Microsoft Copilot stopped early without `WSAIFabricSvc` or winget, and could hang in Store PowerShell 7.
- Headless `-Config`: an unknown tweak or feature name re-applied the previous entry; it is now skipped with a warning.

## Release 2026.12.05

### Added

- Debloat: the list has the apps of Windows 11 26H2 (build 26300) that were missing: Bing Search (`Microsoft.BingSearch`), Copilot (`Microsoft.Copilot`), Photos, Calculator, Camera, Notepad, Paint, Windows Terminal, Widgets (`MicrosoftWindows.Client.WebExperience`) and Cross Device Experience Host (`MicrosoftWindows.CrossDevice`).

### Changed

- Debloat: the list now holds exactly the removable apps of Windows 11 26H2, sorted by package name (32 entries, 84 before). It leaves out what Windows or this tool needs: the Microsoft Store, App Installer (winget), Windows Security, Edge and the media codecs. Microsoft Teams is not in the list, because every debloat run already removes it.
- Debloat: the "Select all apps" tooltip names the everyday apps it now selects (Calculator, Notepad, Paint, Photos, Camera, Snipping Tool, Terminal) and the ones that are never in the list.

### Removed

- Debloat: 61 entries for apps that no longer ship with Windows 11, plus the duplicate entries:
  - Retired or no longer preinstalled Microsoft apps: Mail and Calendar, Maps, Movies & TV, Tips, People, Skype, Sway, OneNote for Windows 10, Office Lens, 3D Viewer, Print 3D, Mixed Reality Portal, Xbox Console Companion, Xbox Game Overlay, Dev Home, Whiteboard, Family Safety, Mobile Plans, Wallet, Messaging, the old MSN apps (Finance, Sports, Travel, Food & Drink, Health & Fitness, Translator), the old `Microsoft.News` package (Microsoft News is `Microsoft.BingNews`, which stays) and other Windows 10 apps.
  - The Windows 10 sponsored third-party apps (Candy Crush, Netflix, Facebook, Twitter, Hulu, ...). Windows 11 only pins placeholders for promoted apps and installs nothing until you click one.
  - `Microsoft.MinecraftUWP`, `Microsoft.GamingServices` and `Microsoft.Advertising.Xaml`, which are not part of Windows.
  - `Microsoft.XboxGameCallableUI`, a system component that Windows does not let you remove.

### Fixed

- Debloat: the Xbox preset selected the Xbox app (`Microsoft.GamingApp`) for removal. It kept the retired Xbox Console Companion (`Microsoft.XboxApp`) instead. It now keeps the Xbox app.
- Explorer did not come back after a tweak that restarts it, such as the Dark Theme toggle, on systems where Windows does not restart Explorer by itself (Windows 10 LTSC 21H2). The desktop was left without a taskbar. The new Explorer was started while the old one was still exiting, so it handed over to the old one and quit. `Invoke-ExplorerUpdate` now waits for the old Explorer to exit and gives Windows 5 seconds to restart it, before it starts Explorer itself.
- When the tool started Explorer itself, Explorer ran with administrator rights, so every app opened from the taskbar or Start ran elevated, and Store apps such as Settings would not open. The tool now starts Explorer as the signed-in user without elevation, through a one-time scheduled task that it deletes right away. If that fails, it starts Explorer as before.
- Restarting Explorer stopped Explorer in every session, including those of other signed-in users. It now stops only the current session's Explorer.
- The Enable and Disable Search Box Web Suggestions features and the Classic Right-Click Menu tweak (apply and undo) stopped Explorer without starting it again. They now restart it with `Invoke-ExplorerUpdate`.

## Release 2026.12.04 [DEV]

### Added

- The window follows the Windows app mode (Settings > Personalization > Colors > Choose your app mode).
  - Dark mode has a Windows 11 style dark palette and shows the gold logo (`logo-light.png`).
  - Light mode has a white and blue palette with dark navy text, and shows the blue logo (`logo.png`). The green of the logo highlights the selected page, switches that are on, bullets, badges and the progress bar. Buttons, checkboxes and links stay blue.
  - The theme also changes while the window is open, including when you flip the Dark Theme toggle in the title bar. When the mode changes outside the app, the toggle updates to match.
- Text size: a new button in the title bar, before the Dark Theme toggle, opens a slider that makes all the text in the window larger or smaller, from 80 to 150 % in steps of 5 %. The text changes while the slider moves, and the flyout shows the size in percent. Reset returns to 100 %.
- The window fits the screen it opens on. If the preferred size is larger than the work area (the screen minus the taskbar), the window shrinks to fit and is centered.
- Responsive layout: on narrow windows the sidebar collapses to its icons, and the page names move to tooltips. The INSTALL tab and the classic tools on the CONFIG tab show as many columns as fit the width.
- The sidebar shows the logo.
- Clicking the dimmed area around the About page closes it.
- New helpers in `functions/private/helper/`. `closure.ps1` calls the `Initialize-*` ones before the window opens:
  - `Get-WindowsAppTheme` reads the app mode.
  - `Set-AppTheme` swaps the palette and the logos.
  - `Initialize-AppTheme` applies the mode and checks for changes every 2 seconds.
  - `Set-FontScale` scales the text size tokens.
  - `Initialize-FontScale` connects the text size slider.
  - `Initialize-WindowSize` fits the window to the work area of its monitor, sets its minimum size, and scales the content down when the window is smaller than the minimum layout size.
  - `Initialize-ResponsiveLayout` collapses the sidebar on narrow windows and sets the number of app and tool columns from the available width.
- New contributor docs:
  - `AGENTS.md` is the project guide for AI coding agents. It covers the build order, runtime architecture, coding rules and recipes for common changes.
  - `CLAUDE.md` imports `AGENTS.md` for Claude Code and adds a few Claude Code specific rules.

### Changed

- Releases are named by their date (`Release - 2026.12.04`) instead of a version number. The About page, the title bar and the console banner show this name.
- The window has a Windows 11 style: a new colour palette and shared styles for cards, buttons, checkboxes, labels and sliders in `MainWindow.xaml`.
- `MainWindow.xaml` refers to every colour through a brush token with `DynamicResource`. The colours that templates used to hardcode are tokens now: tooltips, combo box popups, checkboxes, switches, scroll bars, the About page and the status bar. The light palette is the `LightPalette` dictionary.
- `MainWindow.xaml` refers to every text size through a token with `DynamicResource` (`FontSizeCaption`, `FontSizeBody`, `FontSizeBodyLarge`, `FontSizeSubtitle`, `FontSizeTitle`, `FontSizeDisplay` and `LineHeightBody`), instead of fixed numbers.
- Checkboxes and labels created in code (apps, AppX packages, Windows features) take their look from these styles. Before, each one hardcoded its colour and font and was scaled up 1.5x. The styling parameters of `AddCustomCheckBox` and `AddCustomLabel` are now optional and override the style only when you pass them.
- The minimum layout size is 1000x600. The content is scaled down only when the window is smaller than that, on very small screens, and never scaled up.
- The About page fades in and out instead of sliding open.
- The status bar uses colours that match the theme, and its text colour follows the dark or light mode.
- The On/Off label of the switches grows with the text instead of cutting it off.
- "Set Display for Performance" also turns off "Show window contents while dragging", "Enable Peek" and "Animate controls and elements inside windows". The last one is the "Animation effects" switch in Settings > Accessibility > Visual effects, which also drives the animations of the Start menu and of apps. Before, the tweak kept these three on, so windows still moved with their contents while dragged and most Windows 11 animations stayed. The tweak now matches "Adjust for best performance" in Performance Options, except that smooth screen fonts and thumbnails stay on. Its description no longer promises to turn off transparency effects, which the "Personalization Settings" tweak does.
- Undoing "Set Display for Performance" sets `UserPreferencesMask` to the Windows default (`9E 3E 07 80 12 00 00 00`, every visual effect on) instead of deleting it.

### Fixed

- Clicking the package manager (winget/Chocolatey) or shortcut icon (dark/light) radio buttons no longer shows a blank page. Only the sidebar page buttons switch tabs now.
- Category headers on the INSTALL tab expand and collapse again. Dragging the window swallowed the mouse release.
- Background tasks failed with "The term 'Invoke-BackgroundTaskRunner' is not recognized" when the tool had already run in the same PowerShell console through `iwr ... | iex`. `iex` leaves the functions in the console, and the next run took them for built-in functions and did not copy them into the background runspace. `main.ps1` now records the script block of each function that already exists (`$script:BaselineFunctions`), and `Initialize-BackgroundTasks` copies every function this run defines, including the ones it defines again.
- "Set Display for Performance": Performance Options (System Properties > Advanced > Performance) shows the new settings as soon as the tweak is applied or undone. Before, it kept showing the old settings until the next restart. The tweak only wrote the registry, which Windows reads at sign-in, while Performance Options shows the settings of the running session. The new `Update-VisualEffects` helper in `functions/private/optimization/` now also applies the visual effects to the running session with `SystemParametersInfo`.
- "Set Display for Performance" no longer writes `TaskbarDa` (the Widgets button). Windows protects that value with the User Choice Protection Driver (UCPD), so the write always failed with "Attempted to perform an unauthorized operation", both when the tweak was applied and when it was undone.
- When a tweak's registry changes are applied, the console shows `Registry:` before the tweak's message. Before, it showed `InvokeScript:`, so tweaks that also run scripts printed the same line twice.
- When a registry write is denied, the warning names the value: `Access denied, could not change <path>\<name>.`
- `compile.ps1` could build a `win11deb.ps1` with a missing file and still finish without an error. It appended each source file to `win11deb.ps1` separately, and when another program (an editor or a virus scanner) had the file open at that moment, the append failed. It now writes the build to a temporary file and copies it over `win11deb.ps1` once at the end, retrying for up to 5 seconds while the file is open. Any error ends the build with exit code 1 and leaves the previous `win11deb.ps1` in place.

## Release 2026.12.03 [DEV]

### Added

- A status bar at the bottom of the window shows the running task, its progress (for example "Installing Git (2 of 5)") and the elapsed time. When the task finishes, it shows whether it completed, was cancelled, failed or produced warnings.
- **Cancel** button in the status bar. The first press stops the task after its current step (between two apps, tweaks, features, ...). The second press, labelled **Stop now**, stops it right away.
- Closing the window while a task is running asks for confirmation. The task is then stopped, and the runspace is released.
- New background task helpers in `functions/private/helper/`:
  - `Start-BackgroundTask` runs slow work in the background runspace, so the window stays responsive.
  - `Write-TaskProgress` reports the progress of the current task in the status bar.
  - `Assert-TaskNotCancelled` ends the current task when the user presses **Cancel**.
  - `Stop-BackgroundTask` cancels the running task.
  - `Get-BackgroundTaskContext` returns the state of the task the caller runs in, or `$null` outside a task.
  - `Initialize-BackgroundTasks` and `Close-BackgroundTasks` create and release the runspace, the status bar timer and the window-closing guard.
  - `Invoke-BackgroundTaskRunner` is the entry point of a task inside the runspace.
  - `Update-BackgroundTaskStatus`, `Complete-BackgroundTask` and `Set-TaskStatusPanel` update the status bar and collect a task once it has ended.
- New install helpers in `functions/private/installs/`, shared by the install, uninstall and upgrade buttons:
  - `Get-SelectedPackages` reads the checked apps on the INSTALL tab and returns the package to run for each one.
  - `Invoke-ManagePackages` installs, uninstalls or upgrades a list of packages, one after the other.

### Changed

- Slow actions now run in a background runspace, so the window stays responsive. This covers app install/uninstall/upgrade and installed-app detection, Chocolatey/winget/Store fixes, APPX debloat, applying, undoing and detecting tweaks, toggle tweaks, DNS, all Windows Update actions, Windows features, network/sound fixes, registry backup, shortcut creation, the VS Code menu and Autologon. Only one task runs at a time; starting another one shows a "still running" message.
- Detecting installed apps now reads the app list once instead of once per installed package.
- The window opens 2.5 to 5 seconds sooner. The system info panel no longer calls `Get-ComputerInfo` and `Get-Disk`; it runs targeted CIM queries that ask only for the properties it shows. Selecting a disk no longer queries the disks again.
- The GPU list shows the adapter name (for example "Intel(R) UHD Graphics 770") instead of the more generic video processor name ("Intel(R) UHD Graphics Family").
- Drive letters in the DISK SIZE list are sorted alphabetically.

### Fixed

- `Invoke-ShortcutApp` saves the shortcut icon to `%SystemRoot%`. A typo (`$env:SystempRoot`) put it in the root of the current drive.
- `Invoke-getInstallButton` no longer passes `-ErrorAction Stop` to `choco export` as a command-line argument. It now checks the exit code instead.
- RAM no longer shows "0MT/s" on virtual machines whose model name does not contain "Virtual" (for example QEMU). The speed is now shown only when Windows reports one. Installed RAM is the sum of the memory modules.
- With two or more CPU sockets, the CPU label was given an array of names instead of a single name. It now shows the first processor's name.
- `$script:HeadlessMode` is now initialized in GUI mode. Before, `Invoke-MessageBox` only worked because PowerShell silently skipped the undefined-variable check.

## [4.3] - 2026-11-25

### Added

- Replace hardcoded branch strings with a `$branch` variable in asset URLs to improve maintainability and allow for easier branch switching.
- Shortcut creation: added `dark/light` icon radio buttons next to **Create Win11Deb Shortcut** button.

### Changed

- Redesigned (assets): add new icon and logo images - `dark` and `light` version.
- `Invoke-ShortcutApp` now accepts -IconType parameter (Dark saves as `win11deb-dark.ico`, Light saves as `win11deb-light.ico`).

## [4.2] - 2026-11-24

### Fixed

- `-Config` headless mode now disables the telemetry scheduled tasks. The internal helper was renamed from `Set-ScheduledTask` to `Set-ScheduledTaskState` because PowerShell replaced it with the `ScheduledTasks` module cmdlet as soon as the module was auto-loaded, making every call after the first one fail.
- `Set-ScheduledTaskState` now splits the task path into `-TaskPath` and `-TaskName`, which the `Disable-ScheduledTask`/`Enable-ScheduledTask` cmdlets require, and skips tasks that do not exist on the current Windows build instead of failing.
- `Set-RestorePoint` now creates the restore point when no restore point exists yet. Under `Set-StrictMode -Version Latest` the previous implementation threw while enumerating restore points and silently skipped `Checkpoint-Computer`.
- `Invoke-GetInstalledTweaks` now detects scheduled-task tweaks that use a folder path and no longer reports tweaks as applied when all of their tasks are missing.
- Fixed invalid `-ForegroundColor.Gray` syntax when `-Config` applies features.
- Added the `Microsoft Compatibility Appraiser Exp` task (Windows 11 24H2) to the telemetry tweak.

## [4.1] - 2026-09-08

### Added

- Category filtering system in the INSTALL tab with tab-style filter buttons for all app categories, plus automatic fallback to the All category when a filter is deselected.
- Selected apps counter in the INSTALL tab toolbar that updates in real time as apps are checked or unchecked.
- Sponsor/support buttons in the About panel for Buy Me a Coffee, Ko-fi, PayPal, and GitHub.
- Collapsible category headers with animated chevron indicators in the INSTALL tab app list.

### Changed

- Redesigned INFO tab with a modern two-card layout, larger typography, and cleaner spacing for hardware, OS, and disk information sections.
- Redesigned INSTALL tab layout: top toolbar now groups CHOCO, MS Store, and Winget fix actions with visual separators; left sidebar consolidates actions, package manager selection, and presets; app categories display in a scrollable right panel with a category filter bar.
- Increased font sizes across the INFO tab for improved readability.
- Replaced character-based category arrows with vector Path chevrons to eliminate font-dependent rendering issues.
- Tightened checkbox margins in category app grids for denser, more compact presentation.

## [4.0] - 2026-09-03

### Added

- Configuration import functionality with `Invoke-ImportConfig` to restore previous configurations from JSON.
- Configuration export and headless application support with `Invoke-ExportConfig`, `-Config` parameter, and headless mode.
- Dynamic application checkbox generation based on `applications.json` with real-time Winget and Chocolatey package manager switching.
- `Invoke-GetInstalledTweaks` function to check applied tweaks and update UI state.
- DNS settings functionality and Intel MM disable option.
- New checkboxes and toggle buttons for system settings: BitLocker, Delivery Optimization, Razer Software Auto-Install, RDP Unsigned File Warnings, WindowsAI, scrollbar visibility, logon screen acrylic blur, battery percentage in system tray, and S0 sleep network connectivity.
- Service preset tweaks for recommended, gaming, and default startup modes, integrated into the tweak-based configuration system.
- Major architectural overhaul: modular function organization, dictionary-based event routing, native method caching, Pester test suite, `-SmokeTest` flag, and comprehensive documentation.

### Changed

- Dropped support for Windows 10; the application now targets Windows 11 only.
- Raised minimum PowerShell requirement to 7.0; older PowerShell versions are no longer supported.
- Replaced standalone reset button with interactive search icon integrated in the filter input.
- Refactored application management to support dynamic package manager switching and removed pip from configuration export and application installation workflows.
- Migrated service presets to tweak-based system, unifying configuration logic and removing `services.json`.
- Overhauled Windows Update management functions with improved reliability, error handling, and user feedback.
- Renamed "NORMAL" button to "DEFAULT" for improved UI terminology consistency.
- Simplified and improved XAML loading and path resolution logic.
- Implemented robust XAML downloading and validation with error handling and content verification.
- Standardized JSON key casing across all config files (`registry`, `service`, `firewall`, etc.).
- Replaced deprecated `LoadWithPartialName` with `Add-Type -AssemblyName`.
- Replaced `Invoke-Expression` with call operator `&` for security.
- Standardized encoding to UTF-8 throughout build pipeline.
- Added `Set-StrictMode -Version Latest` and `#requires -Version 7.0` to all scripts.

### Fixed

- Reverted XAML download source to dev branch to ensure UI components match the current development state.
- Fixed compile-time `param()` placement to support `-SmokeTest` flag.
- Fixed property access errors on optional config fields (`choco`, `pip`, `service`, `firewall`, `ScheduledTask`, `Registry`).
- Fixed debloat tab unselect behavior and panel scope leakage.
- Fixed Teams uninstall registry lookup with safe property access.
- Fixed toggle initialization to silently handle missing registry values.
- Fixed `FeatureWsl` missing `Type` property in `feature.json`.
- Fixed duplicate `DefaultState` keys in `tweaks.json`.

## [3.4] - 2025-08-24

### Added

- New Control Panel shortcuts for **Time and Date** and **Computer Management**.
- New **Add VSCode Context Menu** and **Remove VSCode Context Menu** button to add and remove **Open with Code** from your Windows right-click context menu.
- New options to enable/disable **Search Box Web Suggestions**, schedule **Daily Registry Backup at 12:30 AM**, and enable/disable **Legacy F8 Boot Recovery**.
- Introduced `features.json` to dynamically generate feature content. 
- Introduced `configuration.json` to dynamically generate feature content (currently shows descriptions for each button only).

### Changed

- Adjusted **Fast Preset** and **Mega Preset**.
- Updated command used to run **Microsoft Activation Scripts (MAS)**.
- Implemented more reliable script version handling

## [3.3] - 2025-08-20

### Added

- New Tweaks: **Disable Explorer Auto Folder Discovery**,  **PowerShell 5 -> PowerShell 7**, **Disable Recall**, **Set Hibernation as default (laptops)**, **Adobe Network Block**, **Disable Background Apps**, **Disable Fullscreen Optimization**, **Remove Home from Explorer**, **Remove Gallery from Explorer**, **Recommendations in Start Menu**, **Settings Home Page**, **Disable Multiplane Overlay**, **New Outlook**, **Task View in Taskbar**, **S3 Sleep**, **Disable Background Apps**, **Cross-Device Resume**, **Disable Clipboard History**,
- Support for undoing previously applied tweaks via the **UNDO TWEAKS** button.
- Implemented the ability to read and adjust **Windows service** configurations from JSON, applying specified service names and startup types with error handling.
- Implemented the ability to read and adjust **firewall settings** from JSON, applying specified rules and configurations with error handling.
- New tweak **Ultimate Performance Plan** to the new **Performance Plans** section.
- New **UNDO TWEAKS** button to revert the last applied tweak.
- New **CLEAR TWEAKS** button to unselect all tweak checkboxes.


### Changed

- Replaced the **Dark Theme** toggle button with an icon.
- Renamed **RUN OPTIMIZATION** button to **RUN TWEAKS**.
- Updated the UI position of the **RUN TWEAKS**, **Fast Preset** and **Mega Preset** button for better layout and accessibility.
- Improved the code for setting the toggle button status on startup by reading and applying values from the registry.
- Enhanced terminal output for tweaks, providing clearer and more informative messages with color coding for better readability and debugging.

## [3.2] - 2025-08-16

### Added

- New config JSON files for managing tweaks and presets.
- New helper function to invoke a provided script block - **Invoke-SCripts**
- New optimization function **Set-ScheduledTask** to disable the specified scheduled task.
- New function **Get-ToggleStatus** to check whether toggle tweaks should be enabled or disabled.
- New function **Set-DynamicToolTip** to dynamically assign descriptions to tweak buttons.
- New function **Invoke-ExplorerUpdate** to restart Windows Explorer.
- New Tweaks: **Snap Window**,  **Snap Assist Suggestion**, **Snap Assist Bar**, **Widget Button in Taskbar**, **Prefer IPv4 over IPv6**, **Disable Microsoft Copilot**

### Changed

- Enhanced **Set-RegistryValue** function to better handle registry operations based on provided inputs.
- Optimization tweaks are now stored as JSON objects in external files.
- Enhanced all optimization tweaks and improved compatibility with the latest Windows build.
- Changed logic for handling **ToggleButton** components and improve consistency and maintainability.
- Modified XAML layout: replaced preset **ToggleButtons** (acting as checkboxes) with updated ToggleButton components for improved UI. control.
- Introduced new logic for the **Invoke-OptimizationButton**, **Invoke-ToggleFastPreset** and **Invoke-ToggleMegaPreset** function to handle checkbox tweaks from the JSON file.
- Replaced **Remove Microsoft Edge** option with **Debloat Microsoft Edge** for more control over Edge customization.
- Moved tweaks **Disable IPv6**, **Disable Teredo**, **Classic Right-Click Menu**, **Time UTC (Dual Boot)**, **Remove Cortana (deprecated)**, **Remove OneDrive** to the new **Advanced Tweaks** section.
- Removed all unnecessary legacy functions and files.

## [3.1] - 2025-08-03

### Added

- **Buy Me a Coffee** and **Ko-fi** donation buttons to the About page for user support.
- Toggle tweak to Enable/Disable Password Reveal Button, hide your password in a password entry text box in Windows 11  - **Password Reveal Button** 
- **Disable ConsumerFeatures** - Tweak that preventing unwanted apps, games, or links from auto-installing. Also, disabling features like Phone Link
- Disabling Powershell 7 Telemetry - **Disable PowerShell 7 Telemetry**

### Changed

- **Improved Window Management**: Added checks for IsVisible and IsLoaded to prevent opening the window multiple times.

## [3.0] - 2025-07-22

### Added

- Toggle tweak to Left/Center taskbar items - **Center Taskbar Items** 
- Toggle tweak to Enable/Disable more detailed BSoD - **Enable Detailed BSoD** 
- New essential tweak: **Disable Search Indexer** — disables Windows Search indexing service to improve system performance 
- **Get-RegistryValue** as a handler function to retrieve registry keys more efficiently and safely, with fallback handling for missing or inaccessible values.

### Changed

- Simplified `Get-CheckerTweaks` by replacing direct registry access with `Get-RegistryValue` wrapper function.
- Improved code maintainability and UI state sync.


## [2.9] - 2024-11-03

### Added

- Toggle tweak to disable/enable End Task in Taskbar by Right Click - **Enable End Task**  

## [2.8] - 2024-05-25

### Added

- **Create Registry Backup** button to backup your registry.
- **MessageBox** alert for registry backup.

### Changed

- Improved code for shortcut creation, now has better console output.

## [2.7] - 2024-05-06

### Added

- Toggle tweak to disable/enable Windows Copilot - **Copilot**.
- Toggle tweak to disable/enable Sticky Keys - **Sticky Keys**.

## [2.6] - 2024-01-27

### Added

- New apps in the install menu.
- Show red alert track if script is not run with administrator rights.

### Changed

- Descriptions for debloat functions.

### Fix

- **Remove Widgets** from stayed checked to unchecked after tweaking.

## [2.5] - 2024-01-19

### Added

- New tweak **Remove Widgets**.
- New app in the install menu. 
- Activator for Windows and Office - **Microsoft Activation Scripts (MAS)**.
- Custom code for maximizing the window when it is dragged to the edge of the screen.
 
### Changed

- Adjusted presets: 
**Lite Preset**
**Dev Preset**
**Gaming Preset**
**Fast Preset**
**Mega Preset**
- Recoded and redesigned **DEBLOAT TAB**, allowed user to choose what MSAppx want to uninstall and added **XBOX Preset**.

## [2.4] - 2024-01-14

### Added

- Button to show **About** window.
- Handler function for **ToggleButtons**.
- **Date release** next to version.

### Changed

- Buttons and UI color.
- Improved **double-click** to maximize window.

## [2.3] - 2024-01-11

### Added

- Displays the current version of the application.

### Changed

- From default to custom window controls: **minimize**, **maximize** and **close**.
- Improved shortcut creation, newly created shortcut has enabled by default **Run As Administrator** in Advanced Properties. This allowed to run script direct from first powershell window and show custom icon on taskbar.

### Fix

- When application is launched, it not showing active **tab**.

## [2.2] - 2024-01-09

### Added

- Bring back Thorium browser after the drama with Furries and Alex's Response. His Response: [link](https://alex313031.blogspot.com/2024/01/the-good-bad-and-ugly.html).
- New tweaks:  
**Disable Core Isolation**,  
**Disable Teredo**,  
**Disable Auto Adjust Volume**,  
**Disable Windows Sound**,  
**Classic alt+tab**,    
**Empty Recycle Bin**,  
**Verbose Logon Messages**,  
**Disable Snap Layout**,  
custom modern **Cursor** dark/light. 
- Added checkboxes for **System Restore Point** and **Restart Computer**.

### Changed

- **UI** Improved
- Now can be enabled/disabled the creation of system restore point when tweaking. Enabled by Default!
- Now can be enabled/disabled restart computer after tweaking. Disabled by default!
- Improved code for **services** tab.

## [2.1] - 2024-01-05

### Added

- New apps in the install menu.
- **Pause Windows Update** button up to 35 days or 5 weeks in the **updates** menu. 
- **Shortcut** for easier and faster access to script.
- Buttons to fix network and sound in the **config** menu.
- Buttons to configure **winget** settings and **Android Debug Bridge (adb)** environment.

### Changed

- **UI** Redesigned.
- Improved code for **Info** tab.

## [2.0] - 2023-12-30

### Changed

- Restructured project to help easier develop and debug code.
- Each function is separated to mini **.ps1** file.
- Code improved for **Fix Windows Update** function.
- Shortener provider from tinyurl to **maglit.me** 

## [1.9] - 2023-12-26

### Added

- Buttons to install, upgrade and uninstall **chocolatey**.
- Button to fix **winget**.
- Button to fix **Microsoft Store**.
- MessageBox when debloat, tweaking updates and services are finished.
- New apps in the install menu.

### Changed

- No more installing **Chocolatey** automatically. 
- Improved Code Quality

### Fix

- Code for **Debloat**, now it's working with **pwsh**.

## [1.8] - 2023-12-17

### Added

- **Search bar** to filter applications. It's hided if not selected **Install** tab.
- **Reset** button to reset search filter.

### Changed

- **UI** and improved. 
- Tab buttons to **radioButtons** and now have color effects. 
- The colors for the general **buttons**.
- Appearance for checkboxes and comboboxes.

### Fix

- Uninstall and upgrade with **choco** package manager.
- Color output for uninstall and upgrade packages. 

## [1.7] - 2023-12-14

### Added

- Possibility to install applications with **pip**.
- Legendary, heroic, spotify, and Figma to **Install** tab.

### Changed

- Improved Code Quality

## [1.6] - 2023-12-12

### Added

- **Install** tab to install winget applications.
- Presets for faster installation.
- **region** settings to **config** tab.
- Possibility to scrolling.

### Changed

- Background and text color in **optimization** tab are adjusted to new **Install** tab.

## [1.5] - 2023-12-05

### Added

- Create restore point before run optimization tweaking.

### Changed

- Improved Code Quality.
- removed garbage code.

### Fix

- No more output error for some services. 

## [1.4] - 2023-12-03

### Added

- Toggle tweak to show/hide hidden files  - **Show Hidden Files**.
- Toggle tweak to show/hide search box - **Hide Search Box**.

### Changed

- Tweak **Disable Telemetry** now disable widgets.

## [1.3] - 2023-12-02

### Added

- MessageBox when tweaks are finished.
- Toggle tweak to disable/enable bing in start menu  - **Bing Search In Start Menu**.
- Toggle tweak to disable/enable IPv6 - **IPv6**.
- New optimization tweak to remove Microsoft Edge - **Remove Microsoft Edge**.
- New optimization tweak to remove OneDrive - **Remove OneDrive**.

### Changed

- Optimization tweak **NumLock On Startup** is now toggle tweak.
- Optimization tweak **Show File Extensions** is now toggle tweak.
- Optimization tweak **Mouse Acceleration** is now toggle tweak.
- On hover cursor from **Arrow** to **Hand** on all buttons, checkboxes and select elements. 
- Some visual and functionality fixes.

## [1.2] - 2023-11-20

### Added

- Removes new unnecessary preinstalled app - **Dev Home**.

## [1.1] - 2023-11-10

### Added

- New optimization tweak - **Personalisation Settings**.
- README now contains version and release notes badges.
