; Settings storage and the settings window (HTML in WebView2).

SettingsWindow := 0
SettingsView := 0
MenuKeys := [
    "HKCU\Software\Classes\Directory\Background\shell\EverythingEverything",
    "HKCU\Software\Classes\Folder\Background\shell\EverythingEverything"
]

ReadSetting(key, fallback := "") {
    return IniRead(IniFile, "settings", key, fallback)
}

LoadConfig() {
    return {
        pasteHotkey: ReadSetting("paste_hotkey", ReadSetting("hotkey")),   ; "hotkey" is the 1.x name
        jumpHotkey: ReadSetting("jump_hotkey"),
        copyHotkey: ReadSetting("copy_hotkey"),
        moveHotkey: ReadSetting("move_hotkey"),
        confirmCopy: ReadSetting("confirm_copy", "1") = "1",
        confirmMove: ReadSetting("confirm_move", "1") = "1",
        transferFoldersOnly: ReadSetting("transfer_folders_only", "1") = "1",
        quotes: ReadSetting("quotes", "spaces"),   ; never | spaces | always
        keepOnClipboard: ReadSetting("keep_on_clipboard", "0") = "1",
        everything: ReadSetting("everything"),
        jumpFoldersOnly: ReadSetting("jump_folders_only", "0") = "1",
        jumpSort: ReadSetting("jump_sort", "Run Count"),
        firstRun: ReadSetting("jump_hotkey", "unset") = "unset"
    }
}

; Returns false if nothing is set or a shortcut could not be registered.
EnableHotkeys() {
    registered := true
    anyRegistered := false
    for pair in [[Config.pasteHotkey, OpenPaste, false], [Config.jumpHotkey, OpenJump, false],
        [Config.copyHotkey, StartTransfer.Bind("copy"), true], [Config.moveHotkey, StartTransfer.Bind("move"), true]] {
        if (pair[1] = "")
            continue
        try {
            if pair[3]
                HotIf(TransferSourceActive)
            Hotkey(pair[1], pair[2], "On")
            anyRegistered := true
        } catch
            registered := false
        finally
            HotIf()
    }
    return registered && anyRegistered
}

DisableHotkeys() {
    for key in [Config.pasteHotkey, Config.jumpHotkey]
        if (key != "")
            try Hotkey(key, "Off")
    HotIf(TransferSourceActive)
    try {
        for key in [Config.copyHotkey, Config.moveHotkey]
            if (key != "")
                try Hotkey(key, "Off")
    } finally {
        HotIf()
    }
}

StartupLink() {
    return A_Startup "\Everything Everything.lnk"
}

MenuEnabled() {
    return RegRead(MenuKeys[1] "\command", , "") != ""
}

SetStartup(enabled) {
    if !enabled {
        if FileExist(StartupLink())
            FileDelete(StartupLink())
        return
    }
    if A_IsCompiled
        FileCreateShortcut(A_ScriptFullPath, StartupLink(), A_ScriptDir)
    else
        FileCreateShortcut(A_AhkPath, StartupLink(), A_ScriptDir, '"' A_ScriptFullPath '"')
}

; Re-point the startup shortcut if the app was moved. A shortcut whose files still exist is left alone.
RepairStartup() {
    if !FileExist(StartupLink())
        return
    try {
        FileGetShortcut(StartupLink(), &target, , &arguments)
        ; In script mode the target is AutoHotkey and the script is the argument.
        if !FileExist(target) || (arguments != "" && !FileExist(Trim(arguments, '"')))
            SetStartup(true)
    }
}

; The same for the right-click menu entry.
RepairMenu() {
    try {
        command := RegRead(MenuKeys[1] "\command")
        if RegExMatch(command, '^"([^"]+)"(?: "([^"]+)")?', &part)
            && (!FileExist(part[1]) || (part[2] != "" && !FileExist(part[2])))
            SetMenu(true)
    }
}

SetMenu(enabled) {
    command := A_IsCompiled ? '"' A_ScriptFullPath '" -jump' : '"' A_AhkPath '" "' A_ScriptFullPath '" -jump'
    icon := A_IsCompiled ? A_ScriptFullPath : A_ScriptDir "\..\assets\everything-everything.ico"
    for key in MenuKeys {
        if enabled {
            RegWrite("Jump to folder...", "REG_SZ", key, "MUIVerb")
            RegWrite(icon, "REG_SZ", key, "Icon")
            RegWrite(command, "REG_SZ", key "\command")
        } else {
            try RegDeleteKey(key)
        }
    }
}

Json(value) {
    value := StrReplace(value, "\", "\\")
    value := StrReplace(value, '"', '\"')
    value := StrReplace(value, "`r")
    value := StrReplace(value, "`n", "\n")
    value := StrReplace(value, "<", "\u003c")
    return '"' value '"'
}

ShowSettings() {
    global SettingsWindow, SettingsView
    if SettingsWindow {
        SettingsWindow.Show()
        return
    }
    DirCreate(DataDir)
    ; Embedded in the exe, unpacked on demand. A locked file means it is already there.
    ; Keep each FileInstall on its own line: Ahk2Exe skips "try FileInstall(...)" and packs nothing.
    try {
        FileInstall("ui\settings.html", DataDir "\settings.html", 1)
    }
    try {
        FileInstall("lib\WebView2\WebView2Loader.dll", DataDir "\WebView2Loader.dll", 1)
    }

    state := "{"
        . '"pasteHotkey":' Json(Config.pasteHotkey)
        . ',"jumpHotkey":' Json(Config.jumpHotkey)
        . ',"copyHotkey":' Json(Config.copyHotkey)
        . ',"moveHotkey":' Json(Config.moveHotkey)
        . ',"confirmCopy":' (Config.confirmCopy ? "true" : "false")
        . ',"confirmMove":' (Config.confirmMove ? "true" : "false")
        . ',"transferFoldersOnly":' (Config.transferFoldersOnly ? "true" : "false")
        . ',"quotes":' Json(Config.quotes)
        . ',"keepOnClipboard":' (Config.keepOnClipboard ? "true" : "false")
        . ',"everything":' Json(Config.everything)
        . ',"jumpFoldersOnly":' (Config.jumpFoldersOnly ? "true" : "false")
        . ',"jumpSort":' Json(Config.jumpSort)
        . ',"startup":' (Config.firstRun || FileExist(StartupLink()) ? "true" : "false")   ; on by default
        . ',"menu":' (MenuEnabled() ? "true" : "false")
        . "}"

    DisableHotkeys()   ; so the current shortcuts can be typed into the window
    window := Gui("+MinSize560x420 +Resize", AppName " settings")
    window.OnEvent("Close", (*) => CloseSettings())
    window.OnEvent("Size", (*) => SettingsView && SettingsView.Fill())
    SettingsWindow := window
    window.Show("w660 h470")
    try {
        SettingsView := WebView2.create(window.Hwnd, , 0, DataDir "\webview", "", 0, DataDir "\WebView2Loader.dll")
        view := SettingsView.CoreWebView2
        view.add_WebMessageReceived(OnSettingsMessage)
        view.NavigateToString(StrReplace(FileRead(DataDir "\settings.html", "UTF-8"), "__STATE__", state))
    } catch as failure {
        CloseSettings()
        MsgBox("The settings window needs the Microsoft Edge WebView2 Runtime.`n`n" failure.Message
            . "`n`nYou can still edit " IniFile, AppName)
    }
}

CloseSettings() {
    global SettingsWindow, SettingsView
    SettingsView := 0
    if SettingsWindow
        SettingsWindow.Destroy()
    SettingsWindow := 0
    EnableHotkeys()
}

; Messages from the page: "close", "browse", or "save" followed by key=value lines.
OnSettingsMessage(sender, args) {
    message := args.TryGetWebMessageAsString()
    ; Leave the WebView2 callback before closing the window or opening a dialog.
    SetTimer(() => HandleSettingsMessage(message), -10)
}

HandleSettingsMessage(message) {
    global Config
    if !SettingsWindow
        return
    if (message = "close") {
        CloseSettings()
        return
    }
    if (message = "browse") {
        SettingsWindow.Opt("+OwnDialogs")
        chosen := FileSelect(3, , "Select Everything.exe", "Programs (*.exe)")
        if (chosen != "")
            SettingsView.CoreWebView2.ExecuteScriptAsync("setEverything(" Json(chosen) ")")
        return
    }
    lines := StrSplit(message, "`n")
    if (lines[1] != "save")
        return
    values := Map()
    for line in lines {
        split := InStr(line, "=")
        if split
            values[SubStr(line, 1, split - 1)] := SubStr(line, split + 1)
    }
    try {
        for key in ["paste_hotkey", "jump_hotkey", "quotes", "keep_on_clipboard", "everything", "jump_folders_only", "jump_sort",
            "copy_hotkey", "move_hotkey", "confirm_copy", "confirm_move", "transfer_folders_only"]
            IniWrite(values[key], IniFile, "settings", key)
        SetStartup(values["startup"] = "1")
        SetMenu(values["menu"] = "1")
    } catch as failure {
        MsgBox("Could not save: " failure.Message, AppName)
        return
    }
    Config := LoadConfig()   ; CloseSettings turns the new shortcuts on
    CloseSettings()
    if !EnableHotkeys()
        Notify("A shortcut could not be registered. Open Settings and pick another.")
}
