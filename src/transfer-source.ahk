; Capture the selection before Everything takes focus.
CaptureTransferSources(window) {
    if !window || !WinActive("ahk_id " window)
        throw Error("The source window is no longer active.")
    switch JumpKind(window) {
        case "explorer":
            view := ActiveExplorerTab(window)
            if !view
                throw Error("Could not read the active Explorer tab.")
            paths := []
            for item in view.Document.SelectedItems() {
                if !item.IsFileSystem
                    throw Error("Select files or folders with a filesystem path.")
                paths.Push(item.Path)
            }
        case "freecommander":
            paths := CaptureFreeCommanderSelection(window)
        default:
            throw Error("Copy-to and Move-to work in Windows Explorer and FreeCommander.")
    }
    if !paths.Length
        throw Error("Select at least one file or folder first.")
    for path in paths {
        if !RegExMatch(path, "i)^(?:[a-z]:\\|\\\\[^\\]+\\[^\\]+)")
            throw Error("Select files or folders with a filesystem path.")
    }
    return paths
}

; FreeCommander places the active pane's selection on the clipboard as CF_HDROP
; when copying files. File-drop data distinguishes it from copied editor text.
CaptureFreeCommanderSelection(window) {
    static CF_HDROP := 15
    static allFiles := 0xFFFFFFFF
    savedSequence := DllCall("GetClipboardSequenceNumber", "uint")
    saved := ClipboardAll()
    if (savedSequence != DllCall("GetClipboardSequenceNumber", "uint"))
        throw Error("The clipboard changed. Try the shortcut again.")
    if !WinActive("ahk_id " window)
        throw Error("The FreeCommander window is no longer active.")
    Send "^c"

    Loop 40 {
        Sleep 25
        if (savedSequence != DllCall("GetClipboardSequenceNumber", "uint"))
            break
    }
    copiedSequence := DllCall("GetClipboardSequenceNumber", "uint")
    if (copiedSequence = savedSequence)
        throw Error("FreeCommander did not copy a file selection from the active pane.")
    if !CopiedBy(window)
        throw Error("Another app changed the clipboard. Try the shortcut again.")

    paths := []
    try {
        if !DllCall("OpenClipboard", "ptr", A_ScriptHwnd)
            throw Error("Could not read the FreeCommander selection from the clipboard.")
        try {
            if (copiedSequence != DllCall("GetClipboardSequenceNumber", "uint") || !CopiedBy(window))
                throw Error("The clipboard changed. Try the shortcut again.")
            drop := DllCall("GetClipboardData", "uint", CF_HDROP, "ptr")
            if !drop
                throw Error("Select files or folders in FreeCommander's active file pane.")
            ; Rendering delayed data can advance the sequence while we hold the clipboard.
            copiedSequence := DllCall("GetClipboardSequenceNumber", "uint")
            count := DllCall("Shell32\DragQueryFileW", "ptr", drop, "uint", allFiles, "ptr", 0, "uint", 0, "uint")
            Loop count {
                index := A_Index - 1
                length := DllCall("Shell32\DragQueryFileW", "ptr", drop, "uint", index, "ptr", 0, "uint", 0, "uint")
                path := Buffer((length + 1) * 2, 0)
                if !DllCall("Shell32\DragQueryFileW", "ptr", drop, "uint", index, "ptr", path, "uint", length + 1, "uint")
                    throw Error("Could not read every selected FreeCommander item.")
                paths.Push(StrGet(path, "UTF-16"))
            }
        } finally {
            DllCall("CloseClipboard")
        }
    } finally {
        if (copiedSequence = DllCall("GetClipboardSequenceNumber", "uint") && CopiedBy(window))
            A_Clipboard := saved
    }
    return paths
}
