# TODO

Planned features for Windows 11 Optimizer & Debloater. Agents: read the "Task list" section of `AGENTS.md` before you pick up or change a task here.

Each task has a status box: `[ ]` open, `[~]` in progress, `[x]` done. Done tasks leave their group: "Shipped" sums them up in one line per release, newest last. Open tasks are grouped by priority; within a group, take them in order.

## Shipped

- **Release 2026.12.16 [DEV]** (tasks 1-4): tweak snapshots with a Restore... flyout (rollback to the values from before a change), Repair Windows (DISM + SFC, optional chkdsk) on the CONFIG tab, STARTUP tab with a switch per startup app, "Restart needed" notice in the status bar and a restart icon on tweaks that need one.
- **Release 2026.12.17** (tasks 5-8, 13, 15, 18): dropdowns for feature update version, diagnostic data level and DNS over HTTPS, Preview (dry run) of Run tweaks, `-Preset Fast|Mega|Ultra` from the command line, battery and energy reports, four new switches (clock seconds, Explorer ads, no auto restart for updates, Edge in the background), Disk cleanup card with sizes, reliability and crash history on the INFO tab.
- **Release 2026.12.26 [DEV]** (tasks 20-23, 26, 29-35, 37, 38): Available upgrades on the INSTALL tab (every app with a newer version, from winget or Chocolatey, upgrade selected or all; replaces the old Upgrade button), Restore apps on the DEBLOAT tab (register the package again, or install it from the Microsoft Store by `storeId`). Boot time history on the INFO tab (the last 20 full boots as bars, the boots after the first tweak marked, with the averages before and after; the first tweak time is kept in `first-tweak.txt`). Copy system info on the INFO tab (a plain-text summary for a bug report, nothing personal). DNS speed test on the DNS card (median response time per provider, fastest first, `timeout` for a server that does not answer). DNS providers that do not answer fixed (right AdGuard Family servers, Mullvad removed). Real results after install, uninstall and debloat ("8 installed, 2 failed", the failed apps with the reason, Retry failed). Detect applied compares everything a tweak sets, marks half-applied tweaks as "Partly applied", and checks script-only tweaks with `DetectScript`. Restart Computer always runs last and is not forced. `-Config` applies everything in the config file: Windows features, the update mode, and the switches and dropdowns, which the export now holds. Also: Laptop preset on the OPTIMIZATION tab (and `-Preset Laptop`); DEBLOAT redesign (numbered steps with icons, search box, everyday app names above the package names, 19 more apps including the ones Windows installs or pins in Start, 51 in all) and a Recommended preset that keeps the everyday apps (`essential` in `msAppxDebloat.json`). Safety: Pause updates ends after 5 weeks, and the app names the button that repairs a PC where an earlier pause left updates off; Remove OneDrive is skipped while OneDrive backs up user folders or holds cloud-only files; a restore point before `-Preset`; the script does not run without administrator rights: it says how to open an administrator terminal and stops (it shows no UAC prompt itself).

## High priority

No open tasks.

## Medium priority

### [ ] 12. Re-apply tweaks after a feature update

Windows feature updates (24H2 -> 25H2 and so on) reset many policies and registry values, so users run the tool again by hand.

- On the OPTIMIZATION tab, add a "Re-apply after Windows updates" switch. When it is on, save the current tweak selection as a config file in `%LOCALAPPDATA%\win11deb\autoapply.json` and register a scheduled task (`\win11deb\ReapplyTweaks`, at logon, highest privileges).
- The task compares the Windows build (`CurrentBuild` + `UBR` under `HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion`) with the one saved last time. Only when the build changed does it run the script with `-Config autoapply.json`, then save the new build.
- The task must run a local copy of `win11deb.ps1` (save it next to the config), not `iwr | iex`, so it never runs code that changed since the user chose it.
- Turning the switch off removes the task and the files. Log each run to `%LOCALAPPDATA%\win11deb\autoapply.log`.

### [ ] 14. Driver backup

- Add a "Back up drivers" button under "Fixes and backups" on the CONFIG tab, next to Registry backup.
- In a background task, run `pnputil /export-driver * <folder>` (or `Export-WindowsDriver -Online`) into `%USERPROFILE%\Documents\win11deb\drivers\<yyyy-MM-dd>`, then open the folder.
- Show the driver count in the status bar. Useful before a clean install, because the drivers can be restored with `pnputil /add-driver <folder>\*.inf /subdirs /install`.

### [ ] 24. Battery health on the INFO tab

The battery report needs a browser and the user has to find the numbers.

- In the Power reports card, show the battery wear directly: `FullChargedCapacity` (`BatteryFullChargedCapacity`) against `DesignedCapacity` (`BatteryStaticData`), both in the `root\wmi` namespace, as a percentage, plus the cycle count (`BatteryCycleCount`) when the driver reports it.
- Show it only when the machine has a battery, like the Battery report button. Some drivers return nothing: then hide the row instead of showing 0 %.

### [ ] 25. Third-party services view

- List the services that are not from Microsoft (Adobe, updaters, RGB and vendor tools): name, display name, startup type, status. Tell them apart by the publisher of the service binary (`Get-AuthenticodeSignature` or the file's `CompanyName`), not by name.
- Give each a switch (Automatic or Manual / Disabled) that applies at once through `Set-WinService`, and save a snapshot first, like the other places that change services.
- Read the list in a background task; build the rows in `OnComplete`, like the STARTUP tab.

### [ ] 36. Warn when the app runs under another account

When a standard user starts the app and signs in to the UAC prompt with a different administrator account, the app runs as that administrator. Everything per user (`HKCU` tweaks, AppX removal, startup apps, the OneDrive removal, snapshots in `%LOCALAPPDATA%`) then changes the administrator's account, and the app reports success while the user sees no change.

- At startup, compare the SID of the app's account with the owner of `explorer.exe` in the same session (`Win32_Process`, `GetOwnerSid`). When no `explorer.exe` runs in the session, skip the check.
- When they differ, show a warning that stays visible in the window and names both accounts: settings for the whole PC work, settings per user go to the administrator's account. In headless mode, write it to the console.
- Only warn in the first step. Applying the per-user part to the signed-in user (through `HKEY_USERS\<SID>`) can come later as its own task.

## Low priority

### [ ] 9. Health check

- A view that shows which tweaks of the Fast preset are not applied yet, with an "Apply missing" button.
- Reuse `Get-TweakState`, which Detect applied uses too. List `Partial` tweaks as missing.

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

### [ ] 19. More Pester tests

- Test `Get-TweakComboSelection` with fake registry readings (each option matches, none matches, `DefaultValue` vs `<RemoveEntry>`).
- Test `Save-TweakSnapshot` and `Restore-TweakSnapshot` as a round trip on a throwaway key under `HKCU:\Software\win11deb-test`, and remove the key in `AfterAll`.
- Test that every `Toggle` tweak has `DefaultState` in its first `registry` entry, and that every XAML control named after a `tweaks.json` key exists (and the reverse).
- Run the tests with `Set-StrictMode -Version Latest` and `$ErrorActionPreference = 'SilentlyContinue'`, like the compiled script.

### [ ] 27. Largest folders finder

- Extend the Disk cleanup card with a "Find large folders" action that lists, in a background task, the 20 largest folders under the user profile (and optionally the whole system drive), reusing `Get-DiskCleanupFolderSize`.
- Each row shows the size and opens the folder in Explorer. It never deletes anything.

### [ ] 28. New version notice

- The About page already reads the latest GitHub release (`Initialize-LatestRelease`). When `$ScriptVersion` is older than that release (compare the dates in `Release YYYY.MM.DD`), show a status bar notice once, with a link to the release.
- Only for a local copy: a run through `iwr | iex` is always current.

## Not planned

Do not start these without asking the maintainer first.

- **Localization.** `compile.ps1` writes ASCII, so every non-ASCII letter in the embedded JSON turns into `?`, and the UI strings are spread across the XAML. It needs a change to the build first.
- **Default apps and file associations.** Windows 11 protects them with the UserChoice hash, so setting them is unreliable.
