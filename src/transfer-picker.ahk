; Capture the source before opening Everything and keep it fixed until the picker closes.
TransferRequest := 0
TransferBusy := false

TransferSourceActive(*) {
    window := WinExist("A")
    return window && (WinActive("ahk_exe FreeCommander.exe")
        || WinActive("ahk_class CabinetWClass ahk_exe explorer.exe"))
}

StartTransfer(operation, *) {
    global TransferRequest, TransferBusy
    if TransferBusy || !TransferSourceActive()
        return
    TransferBusy := true
    window := WinExist("A")
    request := {operation: operation, window: window, control: 0}
    try {
        try request.control := ControlGetFocus("ahk_id " window)
        request.paths := CaptureTransferSources(window)
        if request.paths.Length && OpenPicker("transfer", window) {
            request.picker := Picker
            TransferRequest := request
            SetTimer(WatchTransferPicker, 150)
        }
    } catch as failure {
        Notify(failure.Message)
    } finally {
        TransferBusy := false
    }
}

WatchTransferPicker() {
    if !TransferBusy && TransferRequest && !WinExist("ahk_id " TransferRequest.picker)
        CancelTransferPicker()
}

CancelTransferPicker() {
    if TransferBusy
        return
    request := TransferRequest
    ClosePicker()
    if request
        FocusTransferSource(request)
}

ConfirmTransferDestination() {
    global TransferBusy
    if TransferBusy || !TransferRequest
        return
    TransferBusy := true
    request := TransferRequest
    pickerClosed := false
    try {
        selected := GetSelection()
        if (selected = "" || Picker != request.picker || !WinActive("ahk_id " request.picker))
            return
        if (StrSplit(RTrim(selected, "`r`n"), "`n", "`r").Length != 1) {
            Notify("Select one destination.")
            return
        }
        path := Trim(selected, '"`r`n')
        destination := path
        if !DirExist(destination) && !Config.transferFoldersOnly && FileExist(path)
            SplitPath(path, , &destination)
        if !DirExist(destination) {
            Notify("The destination folder is unavailable.")
            return
        }

        ClosePicker()
        pickerClosed := true
        FocusTransferSource(request)
        verb := request.operation = "copy" ? "Copy" : "Move"
        confirm := request.operation = "copy" ? Config.confirmCopy : Config.confirmMove
        count := request.paths.Length
        items := count = 1 ? " item" : " items"
        if confirm {
            KeyWait("Enter")
            KeyWait("NumpadEnter")
            if MsgBox(verb " " count items " to:`n" destination, AppName, "OKCancel Icon?") != "OK"
                return
        }

        owner := WinExist("ahk_id " request.window)
        result := TransferFiles(request.paths, destination, request.operation, owner)
        if (result.status = "success")
            Notify((request.operation = "copy" ? "Copied " : "Moved ") count items " to " destination)
        else if (result.message != "")
            MsgBox(result.message, AppName, "Icon!")
    } catch as failure {
        MsgBox(failure.Message, AppName, "Icon!")
    } finally {
        if pickerClosed
            FocusTransferSource(request)
        TransferBusy := false
    }
}

FocusTransferSource(request) {
    if !WinExist("ahk_id " request.window)
        return
    try WinActivate("ahk_id " request.window)
    if request.control && DllCall("IsWindowVisible", "ptr", request.control, "int")
        try ControlFocus(request.control)
}
