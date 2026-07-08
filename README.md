# Popup Blocker

This is a portable Windows helper for ordinary users who want to handle desktop
popup/ad components when they appear.

It is intentionally lightweight:

- It does not scan the whole disk.
- It does not install a service, scheduled task, or background monitor.
- The normal run checks active processes only.
- It changes files only when an active process matches a configured rule.
- Unknown suspicious processes are not changed. Diagnostic hints can be shown
  with `-ShowSuspects`.

## Use

1. Copy this whole folder to the target computer.
2. Double-click `Run-As-Admin.bat`.
3. Approve the Windows administrator prompt.
4. Wait for `Done.`

The default rule disables only Sogou Input `Components\biz_center` popup components.
It does not disable the main Sogou input method.

## How It Works

On a normal run, the tool scans currently running processes and compares them
with `rules.json`.

If a running process matches a known popup/ad rule and its path is inside the
configured narrow component folder, the tool stops that process and renames the
configured popup executables with `.disabled-by-codex`.

If no configured rule matches, the normal double-click run exits without making
changes. To print cautious diagnostic hints for unknown processes, run:

```powershell
.\PopupBlocker.ps1 -ShowSuspects
```

## When Popups Come Back

Run `Run-As-Admin.bat` again when a popup appears. The tool is designed for
"run when needed" use, not daily monitoring.

If a popup keeps coming back, the software may have changed its install path,
component directory, or executable names. Add a narrow rule only after checking
the source.

## Add A Rule

Edit `rules.json` and add a new item under `rules`.

Use a narrow component folder in `roots`, then list only the popup executables in
`targets` and `processNames`.

## Restore

Open an administrator PowerShell in this folder and run:

```powershell
.\PopupBlocker.ps1 -Restore
```

Restore is not usually recommended for ad components, but it is available if a
specific application update needs the file names back.

## List Only

To check which configured roots exist on a computer:

```powershell
.\PopupBlocker.ps1 -List
```

## Apply All Configured Rules

Normal use only acts on active processes. To re-apply all known rules inside
their configured component folders:

```powershell
.\PopupBlocker.ps1 -ApplyAllRules
```

## Show Diagnostic Hints

To show unknown active processes whose names or paths contain stronger popup/ad
hints:

```powershell
.\PopupBlocker.ps1 -ShowSuspects
```

These entries are only printed for review. They are not changed automatically.

## Project Files

- `PopupBlocker.ps1`: main script
- `Run-As-Admin.bat`: normal user entry point
- `rules.json`: conservative popup/ad component rules
- `使用说明.md`: Chinese user guide
- `CHANGELOG.md`: version history
- `RELEASE_NOTES.md`: release summary
- `LICENSE`: MIT license
