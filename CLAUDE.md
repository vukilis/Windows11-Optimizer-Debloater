# CLAUDE.md

The project guide lives in AGENTS.md, so that every coding agent reads the same instructions. Claude Code reads it through the import below:

@AGENTS.md

## Claude Code specifics

- The shell is Git Bash on Windows. Call PowerShell as `pwsh -NoProfile -File ./script.ps1` or `pwsh -NoProfile -c "..."`, with forward slashes in paths.
- After editing anything under `scripts/`, `functions/`, `config/` or `xaml/`, run `./compile.ps1`, then `./win11deb.ps1 -SmokeTest`, then the Pester tests, before you report the work as done.
- Never run `win11deb.ps1` without `-SmokeTest`, and never with `-Config`. Both apply real system changes and trigger a UAC prompt. Ask the user to test GUI behaviour themselves.
- When you commit changes, also make fresh screenshots of every tab with the `screenshots` skill (`.claude/skills/screenshots/`): one image per tab, half dark and half light, named after the tab only (`screenshots/info.png`, `install.png`, ...). The script is safe to run (no `win11deb.ps1`, no elevation, no system changes). `screenshots/` is ignored by git, so the images are never committed.
- `xaml/MainWindow.xaml`, `config/tweaks.json` and `config/applications.json` are large files (2,000 to 3,000 lines each). Grep for the control name or JSON key first, then read only that range.
