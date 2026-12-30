#Requires AutoHotkey v2.0
#SingleInstance Off   ; handled below, so that "-jump" can talk to the running copy
; Everything Everything, for Everything by voidtools (https://www.voidtools.com).
; Jump to a folder in Explorer and file dialogs, or paste a full path at the cursor.
;@Ahk2Exe-SetMainIcon ..\assets\everything-everything.ico
;@Ahk2Exe-SetName Everything Everything
;@Ahk2Exe-SetDescription Everything Everything`, for Everything by voidtools
;@Ahk2Exe-SetVersion 2.1.0

#Include lib\WebView2\WebView2.ahk
#Include picker.ahk
#Include jump-to-folder.ahk
#Include settings.ahk
#Include transfer-source.ahk
#Include file-transfer.ahk
#Include transfer-picker.ahk

AppName := "Everything Everything"
IniFile := A_ScriptDir "\settings.ini"
DataDir := EnvGet("LOCALAPPDATA") "\EverythingEverything"
JumpMessage := 0x8001
QuitMessage := 0x8002

; Right-click menu entry: hand the window to the running copy and leave.
jumpRequest := A_Args.Length && A_Args[1] = "-jump"
requestWindow := jumpRequest ? WinExist("A") : 0

DetectHiddenWindows true
other := WinExist("everything-everything-ipc ahk_class AutoHotkeyGUI")
if other {
    if jumpRequest {
        PostMessage(JumpMessage, requestWindow, 0, , "ahk_id " other)
        ExitApp
    }
    PostMessage(QuitMessage, 0, 0, , "ahk_id " other)
    WinWaitClose("ahk_id " other, , 3)
}
DetectHiddenWindows false
IpcWindow := Gui(, "everything-everything-ipc")
OnMessage(JumpMessage, (window, *) => SetTimer(() => StartJump(window), -10))
OnMessage(QuitMessage, (*) => SetTimer(() => ExitApp(), -10))

Config := LoadConfig()
RepairStartup()
RepairMenu()

if !A_IsCompiled
    TraySetIcon(A_ScriptDir "\..\assets\everything-everything.ico")
A_IconTip := AppName " (for Everything by voidtools)"
A_TrayMenu.Insert("1&", "Settings", (*) => ShowSettings())
A_TrayMenu.Default := "Settings"
Persistent

if !EnableHotkeys() || Config.firstRun
    ShowSettings()
if jumpRequest
    StartJump(requestWindow)
