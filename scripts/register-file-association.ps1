# Register StudyPlayer as a handler for .mp4 files (per-user, no admin required).
#
# Usage (from the repo root):
#   powershell -ExecutionPolicy Bypass -File scripts\register-file-association.ps1
#   powershell -ExecutionPolicy Bypass -File scripts\register-file-association.ps1 -ExePath "E:\study\build\StudyPlayer.exe"
#
# Notes:
#  * Windows 10/11 keeps a per-user "UserChoice" for common extensions such as .mp4.
#    If another player is already set as default, the first double-click may still open
#    that player. To switch, right-click the file -> Open with -> Choose another app
#    -> select StudyPlayer -> check "Always use this app".

param(
    [string]$ExePath = (Join-Path $PSScriptRoot "..\dist\StudyPlayer.exe"),
    [string]$Extension = ".mp4"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $ExePath)) {
    throw "Executable not found: $ExePath (build the project first, or pass -ExePath)"
}
$ExePath = (Resolve-Path $ExePath).Path
if (-not $Extension.StartsWith(".")) { $Extension = "." + $Extension }

$ProgId = "StudyPlayer.Video"
$Root   = "HKCU:\Software\Classes"

# 1) ProgID: friendly name, icon and open command ("%1" receives the clicked file)
New-Item -Path "$Root\$ProgId\DefaultIcon"       -Force | Out-Null
New-Item -Path "$Root\$ProgId\shell\open\command" -Force | Out-Null
Set-ItemProperty -Path "$Root\$ProgId"            -Name "(default)" -Value "StudyPlayer Video"
Set-ItemProperty -Path "$Root\$ProgId\DefaultIcon" -Name "(default)" -Value "`"$ExePath`",0"
Set-ItemProperty -Path "$Root\$ProgId\shell\open\command" -Name "(default)" -Value "`"$ExePath`" `"%1`""

# 2) Applications entry, so the app appears in "Open with" / Default apps lists
$AppKey = "$Root\Applications\StudyPlayer.exe"
New-Item -Path "$AppKey\DefaultIcon"       -Force | Out-Null
New-Item -Path "$AppKey\shell\open\command" -Force | Out-Null
Set-ItemProperty -Path "$AppKey"                  -Name "(default)" -Value "StudyPlayer"
Set-ItemProperty -Path "$AppKey\DefaultIcon"       -Name "(default)" -Value "`"$ExePath`",0"
Set-ItemProperty -Path "$AppKey\shell\open\command" -Name "(default)" -Value "`"$ExePath`" `"%1`""
Set-ItemProperty -Path "$AppKey" -Name "FriendlyAppName" -Value "StudyPlayer" -ErrorAction SilentlyContinue

# 3) Link the extension to our ProgID
New-Item -Path "$Root\$Extension\OpenWithProgids" -Force | Out-Null
New-ItemProperty -Path "$Root\$Extension\OpenWithProgids" -Name $ProgId -Value "" -PropertyType String -Force | Out-Null

# Try to set it as the default handler for users that have no UserChoice yet.
New-Item -Path "$Root\$Extension" -Force | Out-Null
Set-ItemProperty -Path "$Root\$Extension" -Name "(default)" -Value $ProgId

# 4) Ask Explorer to refresh association/icon caches
Add-Type -Namespace Native -Name Shell32 -MemberDefinition @'
[DllImport("shell32.dll")] public static extern void SHChangeNotify(int eventId, int flags, System.IntPtr item1, System.IntPtr item2);
'@
[Native.Shell32]::SHChangeNotify(0x08000000, 0x0000, [IntPtr]::Zero, [IntPtr]::Zero)

Write-Host ""
Write-Host "Done: $Extension -> $ProgId -> $ExePath" -ForegroundColor Green
Write-Host ""
Write-Host "If double-click still opens another player, do this once:"
Write-Host "  Right-click an .mp4 -> Open with -> Choose another app -> StudyPlayer"
Write-Host "  -> check 'Always use this app'."
