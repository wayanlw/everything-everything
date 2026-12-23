# Everything Everything

**Website, with step-by-step setup: <https://wayanlw.github.io/everything-everything/>**

A small companion for **[Everything](https://www.voidtools.com/)**, the instant file search by **[voidtools](https://www.voidtools.com/)** (David Carpenter). All of the searching is Everything's work. Thank you, voidtools team.

This project is independent and is not made or endorsed by voidtools.

## What it does

| Shortcut | Where | Result |
|---|---|---|
| Jump to folder | Explorer, Open and Save dialogs, file managers | Goes to the folder of the item you pick |
| Paste path | Anywhere | Pastes the item's full path at the cursor |

Press the shortcut, search in Everything, then press Enter or double-click a result. Esc cancels.

Supported file managers: Total Commander, Directory Opus, Double Commander, FreeCommander, Q-Dir, XYplorer, xplorer² and Altap Salamander. For a Total Commander button, use the command `everything-everything.exe` with the parameter `-jump`.

## Install

Download `everything-everything.exe` from the latest release and run it. To build from source, run `build.ps1`.

## Settings

Double-click the tray icon.

- General: start with Windows (on by default, can be turned off), location of `Everything.exe`.
- Jump to folder: shortcut, right-click menu entry, folders only, sort order.
- Paste path: shortcut, quotes, keep on clipboard.

Settings are saved in `settings.ini` next to the program.

## Limits

- The Explorer address bar closes when it loses focus, so a path cannot be pasted there. Use "Keep the path on the clipboard", then Ctrl+V.
- It cannot type into apps running as administrator.
- On Windows 11 the right-click entry is under "Show more options".

## Requirements

- Windows 10 or 11, with Everything (tested with 1.5) running or installed.
- Microsoft Edge WebView2 Runtime for the settings window (included in Windows 11).
- [AutoHotkey v2](https://www.autohotkey.com/), only to run or build from source.

## Credits

- **[voidtools](https://www.voidtools.com/)**: Everything, which this app is built around.
- [JumpToFolder](https://github.com/gepruts/JumpToFolder) by NotNull: the inspiration and approach for jumping to a folder.
- [WebView2.ahk](https://github.com/thqby/ahk2_lib) by thqby: MIT licence, in [src/lib](src/lib/LICENSE).
- WebView2Loader.dll: Microsoft.
