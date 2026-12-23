# Builds dist\everything-everything.exe. Needs AutoHotkey v2 and Ahk2Exe (both in the Scoop "autohotkey" package).
$ahk = scoop prefix autohotkey
New-Item -ItemType Directory -Force "$PSScriptRoot\dist" | Out-Null
$arguments = "/in `"$PSScriptRoot\src\everything-everything.ahk`" /out `"$PSScriptRoot\dist\everything-everything.exe`" /base `"$ahk\v2\AutoHotkey64.exe`" /silent verbose"
$build = Start-Process "$ahk\Compiler\Ahk2Exe.exe" $arguments -Wait -PassThru
if ($build.ExitCode) { throw "Ahk2Exe failed with exit code $($build.ExitCode)" }
