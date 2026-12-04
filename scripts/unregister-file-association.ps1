# Remove the per-user .mp4 association created by register-file-association.ps1.
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File scripts\unregister-file-association.ps1

param(
    [string]$Extension = ".mp4"
)

$ProgId = "StudyPlayer.Video"
$Root   = "HKCU:\Software\Classes"
if (-not $Extension.StartsWith(".")) { $Extension = "." + $Extension }

Remove-Item -Path "$Root\$ProgId" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -Path "$Root\Applications\StudyPlayer.exe" -Recurse -Force -ErrorAction SilentlyContinue
Remove-ItemProperty -Path "$Root\$Extension\OpenWithProgids" -Name $ProgId -ErrorAction SilentlyContinue

# Only clear the extension default if it still points at us.
$current = $null
try {
    $current = (Get-ItemProperty -Path "$Root\$Extension" -Name "(default)" -ErrorAction Stop)."(default)"
} catch { }
if ($current -eq $ProgId) {
    Remove-ItemProperty -Path "$Root\$Extension" -Name "(default)" -ErrorAction SilentlyContinue
}

Add-Type -Namespace Native -Name Shell32 -MemberDefinition @'
[DllImport("shell32.dll")] public static extern void SHChangeNotify(int eventId, int flags, System.IntPtr item1, System.IntPtr item2);
'@
[Native.Shell32]::SHChangeNotify(0x08000000, 0x0000, [IntPtr]::Zero, [IntPtr]::Zero)

Write-Host ""
Write-Host "Unregistered StudyPlayer for $Extension." -ForegroundColor Yellow
Write-Host "Tip: if it is still listed in the 'Open with' menu, log out and back in."
