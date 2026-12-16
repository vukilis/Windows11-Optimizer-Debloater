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

### [ ] 5. New dropdown tweaks

Use the recipe "Add a dropdown tweak" in `AGENTS.md`.

- `ComboFeatureUpdateVersion`: `TargetReleaseVersion` and `TargetReleaseVersionInfo` under `HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate`. Options: No limit, 24H2, 25H2 (check which versions are current when you implement it).
- `ComboDnsOverHttps`: `DoHPolicy` under `HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters`. Options: Off, Allow, Require.
- `ComboTelemetryLevel`: `AllowTelemetry` under `HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection`. Options: Security (0), Required (1), Optional (3). Check that it does not conflict with `DblTelemetry`.

### [ ] 6. Preview before applying (dry run)

- Add a "Preview" button next to Run Tweaks.
- It lists what the ticked tweaks will change: registry paths and values, services, scheduled tasks, firewall rules, and the names of the scripts they run.
- All the data is in `tweaks.json`; this is mostly UI. Show it inside the window (no message box).

### [ ] 7. Headless preset from the command line

- Add `-Preset Fast|Mega|Ultra` next to `-Config`, so one command can apply a preset without a JSON file.
- Reuse `Invoke-ApplyConfigFile` and the lists in `config/preset.json`.
- Add the parameter to the header that `compile.ps1` writes, and document it in `README.md`.

### [ ] 8. Battery and energy report

- On the INFO tab, add buttons for `powercfg /batteryreport` and `powercfg /energy`. Write the report to `%TEMP%` and open it in the browser.
- Show the battery button only when the machine has a battery.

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

## Not planned

Do not start these without asking the maintainer first.

- **Localization.** `compile.ps1` writes ASCII, so every non-ASCII letter in the embedded JSON turns into `?`, and the UI strings are spread across the XAML. It needs a change to the build first.
- **Default apps and file associations.** Windows 11 protects them with the UserChoice hash, so setting them is unreliable.
