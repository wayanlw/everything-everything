# Path insert

Search in [Everything](https://www.voidtools.com/) and paste the selected item's full path where your cursor was.

## Install

Download `path-insert.exe` from the latest release and run it. To build from source, run `build.ps1`.

## Use

1. Press your shortcut. Everything opens.
2. Search, then press Enter. The full path is pasted at the cursor.
3. Press Esc to cancel.

## Settings

Double-click the tray icon.

- Shortcut.
- Quotes around the path: never, only if it has spaces, or always.
- Keep the path on the clipboard after pasting.
- Location of `Everything.exe` (blank uses the running one).

Settings are saved in `settings.ini` next to the program.

## Limits

- The Windows Explorer address bar closes when it loses focus, so nothing is pasted there. Turn on "Keep the path on the clipboard", click the address bar and press Ctrl+V.
- It cannot paste into apps running as administrator.

## Requirements

- Windows and Everything (tested with 1.5).
- [AutoHotkey v2](https://www.autohotkey.com/), only to run or build from source.

## Credit

Inspired by [JumpToFolder](https://github.com/gepruts/JumpToFolder).
