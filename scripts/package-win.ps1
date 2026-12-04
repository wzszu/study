# Local Windows packaging for StudyPlayer (same result as the GitHub Actions job).
#
#   cmake configure + build  ->  windeployqt  ->  zip  ->  (optional) Inno Setup installer
#
# Usage (from the repo root):
#   powershell -ExecutionPolicy Bypass -File scripts\package-win.ps1
#   powershell -ExecutionPolicy Bypass -File scripts\package-win.ps1 -Version 0.2.0 -Clean
#   powershell -ExecutionPolicy Bypass -File scripts\package-win.ps1 -QtPath "C:\Qt\5.15.2\msvc2019_64"
#
# Parameters:
#   -QtPath         Qt install dir (default: $env:QTDIR, else newest C:\Qt\5.*\msvc*_64)
#   -Version        version string used by the installer (default 0.1.0)
#   -BuildDir       build directory (default build-package)
#   -SkipInstaller  skip Inno Setup even if it is installed
#   -Clean          delete build/dist dirs first
#
# Requires: CMake >= 3.16, a Visual Studio with C++ tools, Qt 5.15.x msvc2019_64.
# Inno Setup 6 is required only for the installer step.

param(
    [string]$QtPath = "",
    [string]$Version = "0.1.0",
    [string]$BuildDir = "build-package",
    [string]$DistDir = "dist",
    [switch]$SkipInstaller,
    [switch]$Clean
)

$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot
Push-Location $repo
try {
    function Step($msg) { Write-Host ""; Write-Host "==> $msg" -ForegroundColor Cyan }

    # ---------- 1. locate Qt ----------
    Step "Looking for Qt"
    if ($QtPath -and -not (Test-Path (Join-Path $QtPath "bin\qmake.exe"))) {
        throw "Qt not found at -QtPath: $QtPath"
    }
    if (-not $QtPath) {
        $candidates = @()
        if ($env:QTDIR) { $candidates += $env:QTDIR }
        $candidates += (Get-ChildItem "C:\Qt\5.*\msvc*_64" -Directory -ErrorAction SilentlyContinue |
                        Sort-Object FullName -Descending | ForEach-Object { $_.FullName })
        $QtPath = $candidates | Where-Object { Test-Path (Join-Path $_ "bin\qmake.exe") } | Select-Object -First 1
    }
    if (-not $QtPath) {
        throw "Qt (msvc2019_64) not found. Install it, or pass -QtPath 'C:\Qt\5.15.2\msvc2019_64'"
    }
    Write-Host "    Qt: $QtPath"

    # ---------- 2. clean ----------
    if ($Clean) {
        Step "Cleaning build/dist dirs"
        Remove-Item -Recurse -Force $BuildDir, $DistDir, "dist-installer" -ErrorAction SilentlyContinue
    }

    # ---------- 3. configure + build ----------
    Step "Configuring (CMake)"
    cmake -S $repo -B $BuildDir -DCMAKE_PREFIX_PATH="$QtPath"
    if ($LASTEXITCODE -ne 0) { throw "cmake configure failed (is Visual Studio C++ installed?)" }

    Step "Building (Release)"
    cmake --build $BuildDir --config Release
    if ($LASTEXITCODE -ne 0) { throw "build failed" }

    $exe = Get-ChildItem $BuildDir -Filter StudyPlayer.exe -Recurse |
           Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $exe) { throw "StudyPlayer.exe not found under $BuildDir" }
    Write-Host "    exe: $($exe.FullName)"

    # ---------- 4. deploy Qt dependencies ----------
    Step "Deploying Qt dependencies (windeployqt)"
    New-Item -ItemType Directory -Force -Path $DistDir | Out-Null
    Copy-Item $exe.FullName (Join-Path $DistDir "StudyPlayer.exe") -Force
    $windeployqt = Join-Path $QtPath "bin\windeployqt.exe"
    & $windeployqt --release --compiler-runtime --qmldir (Join-Path $repo "qml") (Join-Path $DistDir "StudyPlayer.exe")
    if ($LASTEXITCODE -ne 0) { throw "windeployqt failed" }

    # ---------- 5. zip ----------
    Step "Packing zip"
    $zip = Join-Path $repo "StudyPlayer-windows-x64.zip"
    Remove-Item -Force $zip -ErrorAction SilentlyContinue
    Compress-Archive -Path (Join-Path $DistDir "*") -DestinationPath $zip
    Write-Host "    zip: $zip"

    # ---------- 6. installer (optional) ----------
    if ($SkipInstaller) {
        Write-Host ""
        Write-Host "Installer skipped (-SkipInstaller)." -ForegroundColor Yellow
    } else {
        Step "Building installer (Inno Setup)"
        # Accept any installed version (6 or 7), prefer the newest
        $isccItems = @()
        foreach ($base in @("${env:ProgramFiles(x86)}", $env:ProgramFiles)) {
            if (-not $base) { continue }
            $isccItems += Get-ChildItem -Path (Join-Path $base "Inno Setup *\ISCC.exe") -ErrorAction SilentlyContinue
        }
        $iscc = $isccItems | Sort-Object {
            $folder = Split-Path $_.FullName -Parent | Split-Path -Leaf
            if ($folder -match '(\d+)') { [int]$matches[1] } else { 0 }
        } -Descending | Select-Object -First 1
        if ($iscc) { $iscc = $iscc.FullName }

        if (-not $iscc) {
            Write-Host ""
            Write-Host "Inno Setup 6 not found - installer skipped." -ForegroundColor Yellow
            Write-Host "Install it (one of):" -ForegroundColor Yellow
            Write-Host "    winget install -e --id JRSoftware.InnoSetup"
            Write-Host "    choco install innosetup"
            Write-Host "then re-run this script (zip is already built)."
        } else {
            & $iscc "/DAppVersion=$Version" (Join-Path $repo "packaging\StudyPlayer.iss")
            if ($LASTEXITCODE -ne 0) { throw "ISCC failed" }
            $setup = Get-ChildItem "dist-installer" -Filter *.exe | Select-Object -First 1
            if ($setup) { Write-Host "    installer: $($setup.FullName)" }
        }
    }

    Write-Host ""
    Write-Host "Done." -ForegroundColor Green
    Write-Host "  unzip-and-run : $zip"
    if (-not $SkipInstaller -and (Test-Path "dist-installer")) {
        Write-Host "  installer     : $repo\dist-installer"
    }
}
finally {
    Pop-Location
}
