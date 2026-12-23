; Opens an Everything window and handles the selection. Used by both features.

PickerClass := "ahk_class i)^EVERYTHING($|_\()"
Picker := 0
PickerMode := "paste"   ; paste | jump
Target := 0

FindEverything() {
    if FileExist(Config.everything)
        return Config.everything
    for process in ["Everything.exe", "Everything64.exe"] {
        for item in ComObjGet("winmgmts:").ExecQuery("SELECT ExecutablePath FROM Win32_Process WHERE Name='" process "'") {
            path := item.ExecutablePath
            if (path != "")
                return path
        }
    }
    return ""
}

OpenPaste(*) {
    OpenPicker("paste", WinExist("A"))
}

OpenPicker(mode, window) {
    global Picker, PickerMode, Target
    SetTitleMatchMode "RegEx"
    if (Picker && WinExist("ahk_id " Picker)) {
        if (mode = PickerMode) {
            ; Already open: retarget, unless the shortcut was pressed inside the picker.
            if (window != Picker)
                Target := window
            WinActivate("ahk_id " Picker)
            return
        }
        if (window = Picker)
            window := Target
        WinClose("ahk_id " Picker)
    }
    exe := FindEverything()
    if (exe = "") {
        MsgBox("Everything was not found. Start it, or set its location in Settings.", AppName)
        return
    }
    PickerMode := mode
    Target := window
    options := ""
    if (mode = "jump") {
        if (Config.jumpSort != "")
            options .= ' -sort "' Config.jumpSort '"' (Config.jumpSort = "Name" || Config.jumpSort = "Path" ? " -sort-ascending" : " -sort-descending")
        if Config.jumpFoldersOnly
            options .= ' -search "folder: "'
    }
    before := Map()
    for hwnd in WinGetList(PickerClass)
        before[hwnd] := true
    Run('"' exe '" -newwindow' options)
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
$NumpadEnter:: ConfirmSelection()
#HotIf

; A double-click on a result confirms it. Only the second click is kept from Everything,
; so selecting, dragging and resizing work as usual.
#HotIf IsResultDoubleClick()
$LButton:: {
    KeyWait "LButton"
    ConfirmSelection()
}
#HotIf

ConfirmSelection() {
    if (PickerMode = "jump")
        JumpToSelection()
    else
        PasteSelection()
}

IsResultDoubleClick() {
    static lastClick := 0, lastX := 0, lastY := 0, answer := false
    now := A_TickCount
    if (lastClick && now - lastClick < 30)   ; same press evaluated twice
        return answer
    if !(Picker && WinActive("ahk_id " Picker))
        return false
    MouseGetPos(&x, &y, &window, &control)
    if (window != Picker || !InStr(control, "LIST"))   ; SysListView32 or Everything's own list
        return false
    answer := now - lastClick <= DllCall("GetDoubleClickTime") && Abs(x - lastX) <= 4 && Abs(y - lastY) <= 4
    lastClick := now, lastX := x, lastY := y
    return answer
}

; Returns the selected full path(s), leaving the clipboard as it was. "" if nothing is selected.
GetSelection() {
    saved := ClipboardAll()
    A_Clipboard := ""
    Send "^+c"   ; Everything: copy full name
    if !ClipWait(0.3) {
        ; Cursor still in the search box: select the first result and try again.
        Send "{Down}"
        Send "^+c"
        ClipWait(0.5)
    }
    selected := A_Clipboard
    A_Clipboard := saved
    if (selected = "")
        Notify("Nothing selected.")
    return selected
}

ClosePicker() {
    global Picker
    WinClose("ahk_id " Picker)
    Picker := 0
}

PasteSelection() {
    selected := GetSelection()
    if (selected = "")
        return
    text := FormatPaths(selected)
    ClosePicker()
    saved := ClipboardAll()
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
    if Config.keepOnClipboard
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
        if (Config.quotes = "always" || (Config.quotes = "spaces" && InStr(path, " ")))
            path := '"' path '"'
        result .= (result = "" ? "" : "`r`n") path
    }
    return result
}

Notify(message) {
    ToolTip(message)
    SetTimer(() => ToolTip(), -2500)
}
