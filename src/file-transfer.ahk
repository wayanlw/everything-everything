; Queue the whole selection before asking Windows to copy or move it.
TransferFiles(paths, destination, operation, owner := 0) {
    if (operation != "copy" && operation != "move")
        return {status: "failed", message: "Unknown file operation."}
    if !paths.Length
        return {status: "failed", message: "No files or folders selected."}
    if !DirExist(TransferAttributePath(destination))
        return {status: "failed", message: "Destination folder is unavailable:`n" destination}
    for path in paths {
        if !FileExist(TransferAttributePath(path))
            return {status: "failed", message: "A selected item is unavailable:`n" path}
    }

    action := operation = "copy" ? "Copy" : "Move"
    pending := []
    try {
        fileOperation := ComObject("{3AD05575-8857-4850-9277-11B85BDB8E09}", "{947AAB5F-0A5C-4C13-B4D6-4BF7836FC9F8}")
        if owner && WinExist("ahk_id " owner)
            ComCall(9, fileOperation, "ptr", owner)  ; SetOwnerWindow
        destinationItem := TransferShellItem(destination)
        method := operation = "copy" ? 16 : 14  ; CopyItem or MoveItem
        for path in paths {
            try {
                sourceItem := TransferShellItem(path)
                progress := CreateTransferProgress(sourceItem)
                pending.Push(progress)
                ComCall(method, fileOperation, "ptr", sourceItem, "ptr", destinationItem, "ptr", 0, "ptr", progress)
            } catch {
                return {status: "failed", message: "Could not prepare a selected item:`n" path}
            }
        }
    } catch as error {
        return {status: "failed", message: "Could not prepare the " operation ".`n" error.Message}
    }

    ; Keep the native progress, conflict, and error UI. An aborted or failed
    ; operation can leave completed items in the destination.
    try {
        result := ComCall(21, fileOperation, "int")  ; PerformOperations
        aborted := 0
        ComCall(22, fileOperation, "int*", &aborted)  ; GetAnyOperationsAborted
    } catch as error {
        return {status: "partial", message: action " could not be verified. Some items may have transferred.`n" error.Message}
    }
    code := result & 0xFFFFFFFF
    cancelled := code = 0x800704C7 || code = 0x80270000 || code = 0x80270001
    if (result < 0 && !cancelled)
        return {status: "partial", message: action " failed (" Format("0x{:08X}", result & 0xFFFFFFFF) "). Some items may have transferred."}
    if aborted || cancelled
        return {status: "cancelled", message: action " did not finish. Some items may have transferred."}
    for progress in pending {
        if (NumGet(progress.Ptr, 2 * A_PtrSize + 4, "uint") != 1
            || NumGet(progress.Ptr, 2 * A_PtrSize + 8, "uint"))
            return {status: "partial", message: action " finished with skipped or unverified items. Check the destination:`n" destination}
    }
    return {status: "success", message: (operation = "copy" ? "Copied to " : "Moved to ") destination}
}

; GetFileAttributes cannot query a bare UNC share name. Query its root directory.
TransferAttributePath(path) {
    if RegExMatch(path, "i)^\\\\(?:\?\\UNC\\)?[^\\]+\\[^\\]+\\?$")
        return RTrim(path, "\") "\."
    return path
}

TransferShellItem(path) {
    static iid := TransferInterfaceId("{43826D1E-E718-42EE-BC55-A1E261C37BFE}")
    item := ComValue(13, 0)
    DllCall("shell32\SHCreateItemFromParsingName", "wstr", path, "ptr", 0, "ptr", iid, "ptr*", item, "hresult")
    return item
}

; IFileOperationProgressSink reports which queued items actually reached the destination.
; The interface stores its source IShellItem, reference count, and completion flags.
CreateTransferProgress(source) {
    static vtable := TransferProgressVtable()
    ptr := DllCall("GlobalAlloc", "uint", 0x40, "uptr", 2 * A_PtrSize + 12, "ptr")
    if !ptr
        throw Error("Could not allocate transfer progress tracking.")
    ObjAddRef(source.Ptr)
    NumPut("ptr", vtable.Ptr, "ptr", source.Ptr, "uint", 1, ptr)
    return ComValue(13, ptr)
}

TransferProgressVtable() {
    counts := [3, 1, 1, 1, 2, 4, 6, 5, 7, 5, 7, 3, 5, 4, 8, 3, 1, 1, 1]
    methods := Map(1, TransferProgressQuery, 2, TransferProgressAddRef, 3, TransferProgressRelease,
        9, TransferProgressPostItem, 11, TransferProgressPostItem)
    table := Buffer(counts.Length * A_PtrSize)
    for index, count in counts {
        method := methods.Has(index) ? methods[index] : TransferProgressIgnore
        NumPut("ptr", CallbackCreate(method, , count), table, (index - 1) * A_PtrSize)
    }
    return table
}

TransferProgressQuery(self, iid, output) {
    static unknown := TransferInterfaceId("{00000000-0000-0000-C000-000000000046}")
    static sink := TransferInterfaceId("{04B0F1A7-9490-44BC-96E1-4296A31252E2}")
    for supported in [unknown, sink] {
        if (NumGet(iid, 0, "uint64") = NumGet(supported, 0, "uint64")
            && NumGet(iid, 8, "uint64") = NumGet(supported, 8, "uint64")) {
            NumPut("ptr", self, output)
            TransferProgressAddRef(self)
            return 0
        }
    }
    NumPut("ptr", 0, output)
    return 0x80004002  ; E_NOINTERFACE
}

TransferInterfaceId(text) {
    iid := Buffer(16)
    DllCall("ole32\CLSIDFromString", "wstr", text, "ptr", iid, "hresult")
    return iid
}

TransferProgressAddRef(self) {
    refs := NumGet(self, 2 * A_PtrSize, "uint") + 1
    NumPut("uint", refs, self, 2 * A_PtrSize)
    return refs
}

TransferProgressRelease(self) {
    refs := NumGet(self, 2 * A_PtrSize, "uint") - 1
    NumPut("uint", refs, self, 2 * A_PtrSize)
    if !refs {
        ObjRelease(NumGet(self, A_PtrSize, "ptr"))
        DllCall("GlobalFree", "ptr", self, "ptr")
    }
    return refs
}

TransferProgressPostItem(self, flags, source, destination, newName, result, newItem) {
    ; Windows can move an item directly and skip enumerating its children.
    static directMove := 0x00270008  ; COPYENGINE_S_DONT_PROCESS_CHILDREN
    code := result & 0xFFFFFFFF
    if (code != 0 && code != directMove) {
        NumPut("uint", 1, self, 2 * A_PtrSize + 8)
        return 0
    }
    ; Folder operations can also report children. Only count the queued root.
    try {
        original := NumGet(self, A_PtrSize, "ptr")
        if newItem {
            ComCall(7, original, "ptr", source, "uint", 0, "int*", &order := 0)
            if (order = 0)
                NumPut("uint", 1, self, 2 * A_PtrSize + 4)
        }
    }
    return 0
}

TransferProgressIgnore(*) {
    return 0
}
