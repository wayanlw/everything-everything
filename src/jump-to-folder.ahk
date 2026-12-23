; Takes Explorer, an Open/Save dialog or a file manager to the item picked in Everything.
; Approach learned from JumpToFolder by NotNull (https://github.com/gepruts/JumpToFolder).

OpenJump(*) {
    StartJump(WinExist("A"))
}

StartJump(window) {
    SetTitleMatchMode "RegEx"
    if (window && window != Picker && JumpKind(window) = "") {
        Notify("Jump works in Explorer, Open/Save dialogs and supported file managers.")
        return
    }
    OpenPicker("jump", window)
}

; "explorer", "dialog", a file manager, or "" for windows that cannot be navigated.
JumpKind(window) {
    try {
        windowClass := WinGetClass("ahk_id " window)
        exe := WinGetProcessName("ahk_id " window)
        if (windowClass = "TTOTAL_CMD")
            return "totalcmd"
        if (windowClass = "ATL:ExplorerFrame")
            return "xplorer2"
        if (windowClass = "dopus.lister")
            return "dopus"
        if (windowClass = "DClass" || exe = "doublecmd.exe")
            return "doublecmd"
        if InStr(windowClass, "SalamanderMainWindow")
            return "salamander"
        if (exe = "Q-Dir.exe" || exe = "Q-Dir_x64.exe")
            return "qdir"
        if (exe = "XYplorer.exe")
            return "xyplorer"
        if (exe = "FreeCommander.exe")
            return "freecommander"
        if (windowClass = "CabinetWClass")
            return "explorer"
        if (windowClass != "#32770")
            return ""
        found := Map()
        for control in WinGetControls("ahk_id " window)
            found[control] := true
        if (found.Has("Edit1") && found.Has("ToolbarWindow321")
            && (found.Has("DirectUIHWND1") || found.Has("SysListView321")))
            return "dialog"
    }
    return ""
}

JumpToSelection() {
    selected := GetSelection()
    if (selected = "")
        return
    path := Trim(StrSplit(selected, "`n", "`r")[1], ' "')
    attributes := FileExist(path)
    if (attributes = "") {
        Notify("Path not found (offline drive?): " path)
        return
    }
    ClosePicker()
    name := ""
    folder := RTrim(path, "\")
    if !InStr(attributes, "D")
        SplitPath(path, &name, &folder)
    if (SubStr(folder, -1) = ":")
        folder .= "\"
    kind := JumpKind(Target)
    if (kind = "") {
        Notify("The original window is gone.")
        return
    }
    WinActivate("ahk_id " Target)
    if !WinWaitActive("ahk_id " Target, , 2) {
        Notify("Could not return to the window.")
        return
    }
    try {
        if (kind = "explorer")
            NavigateExplorer(Target, folder, name)
        else if (kind = "dialog")
            NavigateDialog(Target, folder)
        else
            NavigateManager(kind, Target, RTrim(folder, "\") "\" name)
    } catch as failure {
        Notify("Could not jump: " failure.Message)
    }
}

; path is "folder\" for a folder, or "folder\file" to have the file selected.
NavigateManager(kind, window, path) {
    manager := "ahk_id " window
    exe := '"' WinGetProcessPath(manager) '"'
    switch kind {
        case "totalcmd": Run(exe ' /O /A /S /L="' path '"')
        case "freecommander": Run(exe ' /C /Z /L="' path '"')
        case "doublecmd": Run(exe ' -C "' path '"')
        case "xyplorer": Run(exe ' "' path '"')
        case "salamander": Run(exe ' -O -A "' (SubStr(path, -2) = ":\" ? path : RTrim(path, "\")) '"')
        case "dopus":
            SplitPath(WinGetProcessPath(manager), , &programFolder)
            Run('"' programFolder '\dopusrt.exe" /CMD GO "' path '"')
        case "xplorer2":
            ControlFocus("Edit1", manager)
            ControlSetText(path, "Edit1", manager)
            ControlSend("{Enter}", "Edit1", manager)
        case "qdir":
            ; Q-Dir only reacts to slow, separate key presses. Alt+S focuses the active address bar.
            SetKeyDelay 15, 15
            SendEvent "{Alt down}s{Alt up}"
            Sleep 50
            ControlSetText(path, ControlGetFocus(manager), manager)
            Sleep 50
            SendEvent "{Enter}"
    }
}

NavigateExplorer(window, folder, name) {
    view := ActiveExplorerTab(window)
    if !view {
        Notify("Could not reach this Explorer window.")
        return
    }
    view.Navigate(folder)
    if (name = "")
        return
    Loop 40 {   ; wait for the folder to load, then select the file
        Sleep 50
        try {
            if (RTrim(view.Document.Folder.Self.Path, "\") != RTrim(folder, "\"))
                continue
            item := view.Document.Folder.ParseName(name)
            view.Document.SelectItem(item, 0x1D)   ; select, deselect others, scroll into view
            return
        }
    }
}

; Windows 11 Explorer tabs share one window handle, so match the active tab too.
ActiveExplorerTab(window) {
    static IID_IShellBrowser := "{000214E2-0000-0000-C000-000000000046}"
    activeTab := 0
    try activeTab := ControlGetHwnd("ShellTabWindowClass1", "ahk_id " window)
    for view in ComObject("Shell.Application").Windows {
        try {
            if (view.hwnd != window)
                continue
            if activeTab {
                browser := ComObjQuery(view, IID_IShellBrowser, IID_IShellBrowser)
                ComCall(3, browser, "uint*", &tab := 0)
                if (tab != activeTab)
                    continue
            }
            return view
        }
    }
    return 0
}

; Type the folder into the file name box and press Enter, then put the old text back.
NavigateDialog(window, folder) {
    dialog := "ahk_id " window
    previous := ControlGetText("Edit1", dialog)
    ControlFocus("Edit1", dialog)
    ControlSetText(RTrim(folder, "\") "\", "Edit1", dialog)
    ControlSend("{Enter}", "Edit1", dialog)
    Sleep 200
    ControlSetText(previous, "Edit1", dialog)
    ControlFocus("Edit1", dialog)
}
