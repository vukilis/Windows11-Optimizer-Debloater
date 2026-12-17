# TODO

Planned features for Windows 11 Optimizer & Debloater. Agents: read the "Task list" section of `AGENTS.md` before you pick up or change a task here.

Each task has a status box: `[ ]` open, `[~]` in progress, `[x]` done. Tasks are grouped by priority; within a group, take them in order.

## High priority

### [x] 1. True rollback (snapshot before applying) (Release 2026.12.16 [DEV])

Done as a Restore... flyout in the OPTIMIZATION command bar. See "Tweak snapshots" in `AGENTS.md`. Undo tweaks, Run tweaks, `-Config` and every restore save a snapshot too. Scripts (`InvokeScript`) and firewall rules are not saved.

Undo restores each tweak's `OriginalValue`, the Windows default, not the value the user had before the run.

- Before Run Tweaks applies anything, save the current values of everything the ticked tweaks will change (registry values, service startup types, scheduled task states) to `%LOCALAPPDATA%\win11deb\history\<yyyy-MM-dd_HHmmss>.json`.
- Record a missing registry value as missing, so the rollback deletes it (`<RemoveEntry>`).
- Add a "Restore from..." action on the OPTIMIZATION tab that lists the saved snapshots and restores the chosen one in a background task.
- Do the same for dropdown and toggle tweaks, which apply at once.
- Files: `Invoke-optimizationButton.ps1`, `Invoke-OptimizationUndo.ps1`, a new `functions/private/optimization/Save-TweakSnapshot.ps1` and `Restore-TweakSnapshot.ps1`.

### [x] 2. Repair Windows (DISM + SFC) (Release 2026.12.16 [DEV])

Done as a "Repair Windows (DISM + SFC)" button under "Fixes and backups" on the CONFIG tab (`Invoke-RepairWindows`). The "Also scan the drive (chkdsk)" checkbox next to it adds `chkdsk <system drive> /scan`.

- Add a "Repair Windows" button on the CONFIG tab, under Fixes.
- In one background task: `DISM /Online /Cleanup-Image /RestoreHealth`, then `sfc /scannow`, then optionally `chkdsk C: /scan`.
- Call `Write-TaskProgress` per step and `Assert-TaskNotCancelled` between steps.
- Follow the recipes "Add a config-panel button" and "Run a slow handler in the background" in `AGENTS.md`.

### [x] 3. Startup apps manager (Release 2026.12.16 [DEV])

Done as a STARTUP tab between UPDATES and CONFIG (`functions/*/startup`). See "STARTUP tab" in `AGENTS.md`.

- List startup entries from `HKCU` and `HKLM` `...\CurrentVersion\Run`, the user and common Startup folders, and scheduled tasks with a logon trigger.
- Give each entry a switch. Disable entries through the `...\Explorer\StartupApproved\Run` (and `StartupFolder`) keys, as Task Manager does, so the change can be undone. Do not delete entries.
- Read the list in a background task; build the rows in `OnComplete`.

### [x] 4. "Restart needed" indicator (Release 2026.12.16 [DEV])

Done as a notice in the status bar with Restart (press twice) and Later buttons, plus a small restart icon after the label of each tweak with `RequiresRestart`. See "Restart needed" in `AGENTS.md`. A pending restart that already existed when the window opened does not count, so the notice only follows changes made by the app.

- After a task that needs a restart, keep a "Restart needed" notice with a Restart button in the status bar.
- Detect it from the pending reboot keys (`...\Component Based Servicing\RebootPending`, `...\WindowsUpdate\Auto Update\RebootRequired`, `PendingFileRenameOperations`), and from an optional `RequiresRestart: true` field in `tweaks.json`.
- `RequiresRestart` is optional: guard it with `PSObject.Properties.Name -contains`.

## Medium priority

### [x] 5. New dropdown tweaks (Release 2026.12.17 [DEV])

Done as three dropdowns: "Windows feature update version" (No limit, 24H2, 25H2, 26H2) and "Diagnostic data level" (Windows default, Security, Required, Optional) in the Essential tweaks card, and "DNS over HTTPS" (Default, Off, Allow, Require) in the DNS card. DoH also writes the policy key `HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient`. `DblTelemetry` now also sets the `AllowTelemetry` policy to 0, so the dropdown shows Security after it.

Use the recipe "Add a dropdown tweak" in `AGENTS.md`.

- `ComboFeatureUpdateVersion`: `TargetReleaseVersion` and `TargetReleaseVersionInfo` under `HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate`. Options: No limit, 24H2, 25H2 (check which versions are current when you implement it).
- `ComboDnsOverHttps`: `DoHPolicy` under `HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters`. Options: Off, Allow, Require.
- `ComboTelemetryLevel`: `AllowTelemetry` under `HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection`. Options: Security (0), Required (1), Optional (3). Check that it does not conflict with `DblTelemetry`.

### [x] 6. Preview before applying (dry run) (Release 2026.12.17 [DEV])

Done as a Preview button and flyout (`TweakPreviewPopup`) in the OPTIMIZATION command bar. `Get-TweakPreview` builds the list from `tweaks.json` only; `Get-SelectedTweakNames` is shared with Run tweaks.

- Add a "Preview" button next to Run Tweaks.
- It lists what the ticked tweaks will change: registry paths and values, services, scheduled tasks, firewall rules, and the names of the scripts they run.
- All the data is in `tweaks.json`; this is mostly UI. Show it inside the window (no message box).

### [x] 7. Headless preset from the command line (Release 2026.12.17 [DEV])

Done. `-Config` and `-Preset` share `Invoke-ApplyConfig`; giving both is refused. `preset.json` is now embedded as `$tweakPresets`, because `$preset` collided with the parameter. Self-elevation now passes `-Config` and `-Preset` on.

- Add `-Preset Fast|Mega|Ultra` next to `-Config`, so one command can apply a preset without a JSON file.
- Reuse `Invoke-ApplyConfigFile` and the lists in `config/preset.json`.
- Add the parameter to the header that `compile.ps1` writes, and document it in `README.md`.

### [x] 8. Battery and energy report (Release 2026.12.17 [DEV])

Done as a Power reports card on the INFO tab. The energy report runs for 60 seconds with a countdown, and Cancel also stops its ETW trace.

- On the INFO tab, add buttons for `powercfg /batteryreport` and `powercfg /energy`. Write the report to `%TEMP%` and open it in the browser.
- Show the battery button only when the machine has a battery.

### [ ] 12. Re-apply tweaks after a feature update

Windows feature updates (24H2 -> 25H2 and so on) reset many policies and registry values, so users run the tool again by hand.

- On the OPTIMIZATION tab, add a "Re-apply after Windows updates" switch. When it is on, save the current tweak selection as a config file in `%LOCALAPPDATA%\win11deb\autoapply.json` and register a scheduled task (`\win11deb\ReapplyTweaks`, at logon, highest privileges).
- The task compares the Windows build (`CurrentBuild` + `UBR` under `HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion`) with the one saved last time. Only when the build changed does it run the script with `-Config autoapply.json`, then save the new build.
- The task must run a local copy of `win11deb.ps1` (save it next to the config), not `iwr | iex`, so it never runs code that changed since the user chose it.
- Turning the switch off removes the task and the files. Log each run to `%LOCALAPPDATA%\win11deb\autoapply.log`.

### [x] 13. New tweaks (toggles) (Release 2026.12.17 [DEV])

Done as four switches on the OPTIMIZATION tab: "Seconds in Taskbar Clock" (restarts Explorer) in Start menu and taskbar, "Hide OneDrive and Microsoft 365 Ads" in File Explorer, and "No Automatic Restart for Updates" and "Stop Edge Running in the Background" in System. No other tweak wrote these values. `ToggleNoAutoReboot` stayed on the OPTIMIZATION tab, with the other switches, so the search box finds it.

Use the recipe "Add a toggle tweak" in `AGENTS.md`. Check first that no existing tweak writes the same value (grep `tweaks.json`).

- `ToggleClockSeconds`: show seconds in the taskbar clock (`ShowSecondsInSystemClock` under `HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`).
- `ToggleExplorerAds`: hide sync provider notifications (OneDrive/M365 ads) in File Explorer (`ShowSyncProviderNotifications`, same key).
- `ToggleNoAutoReboot`: do not restart automatically for updates while a user is signed in (`NoAutoRebootWithLoggedOnUsers` under `HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU`). It may fit better on the UPDATES tab.
- `ToggleEdgeBackground`: stop Edge from running in the background and preloading at sign-in (`StartupBoostEnabled` and `BackgroundModeEnabled` under `HKLM:\SOFTWARE\Policies\Microsoft\Edge`). Check that `DblDebloatEdge` does not already set them.

### [ ] 14. Driver backup

- Add a "Back up drivers" button under "Fixes and backups" on the CONFIG tab, next to Registry backup.
- In a background task, run `pnputil /export-driver * <folder>` (or `Export-WindowsDriver -Online`) into `%USERPROFILE%\Documents\win11deb\drivers\<yyyy-MM-dd>`, then open the folder.
- Show the driver count in the status bar. Useful before a clean install, because the drivers can be restored with `pnputil /add-driver <folder>\*.inf /subdirs /install`.

### [x] 15. Disk space cleanup view (Release 2026.12.17 [DEV])

Done as a Disk cleanup card on the OPTIMIZATION tab (right column) with Measure and Clean selected buttons. Windows.old and the thumbnail cache are cleaned through the Disk Cleanup handlers (`cleanmgr /sagerun`), because Remove-Item cannot delete them. Nothing is measured until Measure is pressed. At the maintainer's request the component store (DISM) was left out, and the Essential tweaks `DblDeleteTempFiles`, `DblRecycleBin` and `DblDiskCleanup` were removed (also from the presets): the card replaces them, and its "Run Disk Cleanup" row runs the cleanmgr handlers that no other row covers.

`DblDeleteTempFiles`, `DblDiskCleanup` and `DblRecycleBin` clean blindly; the user does not see how much space they free.

- A card (CONFIG tab or a new section on OPTIMIZATION) that measures, in a background task, the size of: user and Windows temp folders, Windows Update cache (`SoftwareDistribution\Download`), Delivery Optimization cache, Recycle Bin, `Windows.old`, thumbnail cache, crash dumps, and the component store (`DISM /Online /Cleanup-Image /AnalyzeComponentStore`).
- Each row shows its size and a checkbox; a "Clean selected" button cleans them in one task with progress and cancel, then measures again.
- Reuse the commands of the existing cleanup tweaks where they fit.

## Low priority

### [ ] 9. Health check

- A view that shows which tweaks of the Fast preset are not applied yet, with an "Apply missing" button.
- Reuse the detection in `Invoke-GetInstalledTweaks`.

### [ ] 10. Context menu manager

- List the Explorer shell extensions and context menu entries, with a switch for each.
- Disable them through the `Shell Extensions\Blocked` key so they can be turned back on.

### [ ] 11. CI on GitHub Actions

- A workflow on `windows-latest` that runs `compile.ps1`, `win11deb.ps1 -SmokeTest` and the Pester tests.
- Fail when the committed `win11deb.ps1` differs from a fresh compile (someone forgot to recompile).

### [ ] 16. Installed programs (Win32 uninstall)

The INSTALL tab only uninstalls apps it knows from `applications.json`, and DEBLOAT only handles AppX.

- List every installed program from the Uninstall keys (`HKLM` and `HKCU`, plus `WOW6432Node`): name, publisher, version, size, install date. Skip `SystemComponent = 1` and entries with a `ParentKeyName`.
- Tick programs and uninstall them one by one in a background task, with `QuietUninstallString` when it exists, otherwise `UninstallString` (MSI: `msiexec /x {GUID} /qn`).
- Use the search box pattern (`Tag="SearchGroup"`) so the list can be filtered.

### [ ] 17. App permissions overview (privacy)

- On the INFO tab (or a Privacy card), list which apps have used the camera, microphone and location, and when last, from `HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\<capability>` (`LastUsedTimeStart`, `LastUsedTimeStop`; the `NonPackaged` subkey holds desktop apps).
- Each app gets a switch that sets its `Value` to `Allow` or `Deny`.
- Read-only first; the switches can come in a second step.

### [x] 18. Reliability and crash history (Release 2026.12.17 [DEV])

Done as a Reliability history card on the INFO tab with Load history and Open Reliability Monitor buttons. It loads on demand, not at startup, so the slow WMI query does not take the one task slot when the window opens. When Win32_ReliabilityRecords is empty (RacTask off), the same events are read from the Application and System logs. App hangs are a group of their own.

- On the INFO tab, show the last 30 days of app crashes, BSODs and failed updates from `Win32_ReliabilityRecords` (and `BugCheck` events in the System log), grouped by source.
- A "Open Reliability Monitor" link runs `perfmon /rel`.
- Load it in a background task, because the WMI query is slow.

### [ ] 19. More Pester tests

- Test `Get-TweakComboSelection` with fake registry readings (each option matches, none matches, `DefaultValue` vs `<RemoveEntry>`).
- Test `Save-TweakSnapshot` and `Restore-TweakSnapshot` as a round trip on a throwaway key under `HKCU:\Software\win11deb-test`, and remove the key in `AfterAll`.
- Test that every `Toggle` tweak has `DefaultState` in its first `registry` entry, and that every XAML control named after a `tweaks.json` key exists (and the reverse).
- Run the tests with `Set-StrictMode -Version Latest` and `$ErrorActionPreference = 'SilentlyContinue'`, like the compiled script.

## Not planned

Do not start these without asking the maintainer first.

- **Localization.** `compile.ps1` writes ASCII, so every non-ASCII letter in the embedded JSON turns into `?`, and the UI strings are spread across the XAML. It needs a change to the build first.
- **Default apps and file associations.** Windows 11 protects them with the UserChoice hash, so setting them is unreliable.
