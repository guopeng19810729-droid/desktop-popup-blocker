# Release Notes

## Desktop Popup Blocker 0.1.0

Release date: 2026-07-08

This is the first portable release of Desktop Popup Blocker.

### What It Does

- Helps ordinary Windows users handle known desktop popup/ad components.
- Runs only when the user starts it.
- Scans active processes in normal mode.
- Applies only configured rules from `rules.json`.
- Stops matched popup/ad processes and renames configured executable files with `.disabled-by-codex`.

### What It Does Not Do

- It does not scan the whole disk.
- It does not run in the background.
- It does not create scheduled tasks or services.
- It does not disable unknown processes automatically.
- It does not disable main application processes or input method core files.

### Built-In Rule

The first built-in rule targets Sogou Input popup/ad components under:

```text
SogouInput\Components\biz_center
```

Known popup/ad component files:

- `biz_helper.exe`
- `biz_render.exe`
- `biz_notify.exe`
- `biz_aurfx.exe`
- `ginkgo.exe`

### Recommended Download

Use `Desktop-Popup-Blocker.zip` for normal distribution.

After extracting it, run:

```text
Run-As-Admin.bat
```

### Notes

If a popup returns after a software update, run the tool again. If it still does not work, the vendor may have changed the component path or executable names, and a new conservative rule should be added.
