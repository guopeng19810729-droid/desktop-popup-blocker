# Project Notes

This project maintains a portable Windows popup/ad component disabling tool for general users.

## Scope

- Project root: `E:\codex-tools\04ad-clean`
- Main script: `PopupBlocker.ps1`
- User entry point: `Run-As-Admin.bat`
- Rules file: `rules.json`
- Chinese user guide: `使用说明.md`
- Normal mode: scan active processes, apply known safe rules only when matched, then exit

## Safety Rules

- Only disable files explicitly listed in `rules.json`.
- Only act inside the narrow component folders listed in each rule's `roots`.
- Do not perform whole-disk scans in normal mode.
- Do not add background monitoring, services, or scheduled tasks in normal mode.
- Unknown suspicious active processes may be reported, but must not be disabled automatically.
- Do not disable main application processes, input method core processes, cloud sync helpers, or unrelated vendor tools.
- For Sogou Input, only handle `Components\biz_center` popup/ad components.
- Do not target Sogou Input core files such as `SGTool.exe` or `SogouCloud.exe`.

## Current Built-In Rule

The default rule disables Sogou Input popup components under:

`D:\Program Files (x86)\SogouInput\Components\biz_center`

Known ad component names:

- `biz_helper.exe`
- `biz_render.exe`
- `biz_notify.exe`
- `biz_aurfx.exe`
- `ginkgo.exe`

## Maintenance Notes

- If a popup returns after an app update, rerun `Run-As-Admin.bat` first.
- If rerunning does not work, inspect whether the vendor changed the install path, component directory, or executable names.
- Add new software support by adding narrow, conservative rules to `rules.json`.
- Keep project files suitable for future GitHub/Gitee publishing; avoid personal machine paths except documented examples and do not package temporary local files.
- After editing PowerShell, validate syntax before packaging.
- Regenerate `Desktop-Popup-Blocker.zip` after meaningful changes.
