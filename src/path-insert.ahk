#Requires AutoHotkey v2.0
#SingleInstance Force
; Hotkey opens Everything. Enter pastes the selected item's full path back at the cursor. Esc cancels.
;@Ahk2Exe-SetMainIcon ..\assets\path-insert.ico
;@Ahk2Exe-SetName Path insert
;@Ahk2Exe-SetDescription Path insert
;@Ahk2Exe-SetVersion 1.0.0
if !A_IsCompiled
    TraySetIcon(A_ScriptDir "\..\assets\path-insert.ico")

IniFile := A_ScriptDir "\settings.ini"
PickerClass := "ahk_class ^EVERYTHING($|_\()"
SetTitleMatchMode "RegEx"

OpenKey := IniRead(IniFile, "settings", "hotkey", "")
QuoteMode := IniRead(IniFile, "settings", "quotes", "spaces")   ; never | spaces | always
EverythingExe := IniRead(IniFile, "settings", "everything", "")
KeepOnClipboard := Integer(IniRead(IniFile, "settings", "keep_on_clipboard", "0"))
Picker := 0
Target := 0
SettingsGui := 0

A_IconTip := "Path insert"
A_TrayMenu.Insert("1&", "Settings", (*) => ShowSettings())
A_TrayMenu.Default := "Settings"
Persistent

if (OpenKey = "" || !EnableOpenKey())
    ShowSettings()

EnableOpenKey() {
    try {
        Hotkey(OpenKey, OpenPicker, "On")
        return true
    }
    return false
}

FindEverything() {
    if FileExist(EverythingExe)
        return EverythingExe
    for process in ["Everything.exe", "Everything64.exe"] {
        for window in ComObjGet("winmgmts:").ExecQuery("SELECT ExecutablePath FROM Win32_Process WHERE Name='" process "'") {
            path := window.ExecutablePath
            if (path != "")
                return path
        }
    }
    return ""
}

OpenPicker(*) {
    global Picker, Target
    if (Picker && WinExist("ahk_id " Picker)) {
        ; Already open: retarget to where the cursor is now, unless that is the picker itself.
        if !WinActive("ahk_id " Picker)
            Target := WinExist("A")
        WinActivate("ahk_id " Picker)
        return
    }
    exe := FindEverything()
    if (exe = "") {
        MsgBox("Everything was not found. Start it, or set its path in Settings.", "Path insert")
        return
    }
    Target := WinExist("A")
    before := Map()
    for hwnd in WinGetList(PickerClass)
        before[hwnd] := true
    Run('"' exe '" -newwindow')
    Loop 100 {
        Sleep 50
        for hwnd in WinGetList(PickerClass) {
            if !before.Has(hwnd) {
                Picker := hwnd
                WinActivate("ahk_id " hwnd)
                return
            }
        }
    }
    Notify("Everything did not open a window.")
}

#HotIf Picker && WinActive("ahk_id " Picker)
$Enter::
$NumpadEnter:: InsertSelection()
#HotIf

InsertSelection() {
    global Picker
    saved := ClipboardAll()
    A_Clipboard := ""
    Send "^+c"   ; Everything: copy full name
    if !ClipWait(0.3) {
        ; Cursor still in the search box: select the first result and try again.
        Send "{Down}"
        Send "^+c"
        if !ClipWait(0.5) {
            A_Clipboard := saved
            Notify("Nothing selected.")
            return
        }
    }
    text := FormatPaths(A_Clipboard)
    WinClose("ahk_id " Picker)
    Picker := 0
    A_Clipboard := text
    if !WinExist("ahk_id " Target) {
        Notify("Original window is gone. Path is on the clipboard.")
        return
    }
    WinActivate("ahk_id " Target)
    if !WinWaitActive("ahk_id " Target, , 2) {
        Notify("Could not return to the window. Path is on the clipboard.")
        return
    }
    Send "^v"
    if KeepOnClipboard
        return
    Sleep 500   ; let the target read the clipboard before restoring it
    A_Clipboard := saved
}

FormatPaths(copied) {
    result := ""
    for line in StrSplit(copied, "`n", "`r") {
        path := Trim(line, '"')
        if (path = "")
            continue
        if (QuoteMode = "always" || (QuoteMode = "spaces" && InStr(path, " ")))
            path := '"' path '"'
        result .= (result = "" ? "" : "`r`n") path
    }
    return result
}

Notify(message) {
    ToolTip(message)
    SetTimer(() => ToolTip(), -2500)
}

ShowSettings() {
    global SettingsGui
    if SettingsGui {
        SettingsGui.Show()
        return
    }
    if (OpenKey != "")
        try Hotkey(OpenKey, "Off")   ; so the current combination can be typed into the box
    modes := ["never", "spaces", "always"]
    chosen := 2
    for index, mode in modes
        if (mode = QuoteMode)
            chosen := index

    dialog := Gui(, "Path insert settings")
    dialog.Add("Text", , "Shortcut (click the box, then press the keys)")
    keyBox := dialog.Add("Hotkey", "w300", StrReplace(OpenKey, "#"))
    winBox := dialog.Add("Checkbox", InStr(OpenKey, "#") ? "Checked" : "", "Also hold the Windows key")
    dialog.Add("Text", "y+15", "Quotes around the path")
    quoteBox := dialog.Add("DropDownList", "w300 Choose" chosen, ["Never", "Only if it has spaces", "Always"])
    keepBox := dialog.Add("Checkbox", "y+15" (KeepOnClipboard ? " Checked" : ""), "Keep the path on the clipboard after pasting")
    dialog.Add("Text", "y+15", "Everything.exe (blank = use the running one)")
    exeBox := dialog.Add("Edit", "w300", EverythingExe)
    dialog.Add("Button", "y+15 w90 Default", "Save").OnEvent("Click", Save)
    dialog.Add("Button", "x+10 w90", "Cancel").OnEvent("Click", Close)
    dialog.OnEvent("Close", Close)
    dialog.OnEvent("Escape", Close)
    SettingsGui := dialog
    dialog.Show()

    Save(*) {
        global OpenKey, QuoteMode, EverythingExe, KeepOnClipboard
        if (keyBox.Value = "") {
            MsgBox("Choose a shortcut first.", "Path insert")
            return
        }
        OpenKey := (winBox.Value ? "#" : "") keyBox.Value
        QuoteMode := modes[quoteBox.Value]
        EverythingExe := Trim(exeBox.Value, ' "')
        KeepOnClipboard := keepBox.Value
        IniWrite(KeepOnClipboard, IniFile, "settings", "keep_on_clipboard")
        IniWrite(OpenKey, IniFile, "settings", "hotkey")
        IniWrite(QuoteMode, IniFile, "settings", "quotes")
        IniWrite(EverythingExe, IniFile, "settings", "everything")
        Close()
    }

    Close(*) {
        global SettingsGui
        SettingsGui.Destroy()
        SettingsGui := 0
        if (OpenKey != "")
            EnableOpenKey()
    }
}
