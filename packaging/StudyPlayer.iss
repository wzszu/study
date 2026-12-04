; Inno Setup script for StudyPlayer (Windows).
;
; This is the "installer" counterpart of scripts\register-file-association.ps1:
; the same registry keys are written here, but at install time, like
; Studio's installer does for .insv files.
;
; Build:
;   1. Build & deploy first so that ..\dist contains StudyPlayer.exe + Qt DLLs:
;        cmake --build build
;        windeployqt --release --compiler-runtime --qmldir qml dist\StudyPlayer.exe
;   2. Compile this script with Inno Setup 6 or 7 (ISCC.exe packaging\StudyPlayer.iss)
;
; Per-user install (no admin prompt) -> HKA means HKEY_CURRENT_USER.

#define AppName "StudyPlayer"
; 版本号可被命令行覆盖：ISCC.exe /DAppVersion=1.2.3 ...
#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif
#define AppExe "StudyPlayer.exe"
#define ProgId "StudyPlayer.Video"
#define VideoExt ".mp4"

[Setup]
AppId={{6C6A2F6E-8D3B-4B57-9E4F-2A7C1D9E5B31}
AppName={#AppName}
AppVersion={#AppVersion}
DefaultDirName={localappdata}\{#AppName}
DefaultGroupName={#AppName}
OutputDir=..\dist-installer
OutputBaseFilename={#AppName}-{#AppVersion}-setup
Compression=lzma2
SolidCompression=yes
PrivilegesRequired=lowest
UninstallDisplayIcon={app}\{#AppExe}
; Let Windows know associations changed, so Explorer refreshes icons / "Open with"
ChangesAssociations=yes

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Additional shortcuts:"

[Files]
Source: "..\dist\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Registry]
; --- ProgID: friendly name, icon, and the open command ("%1" = clicked file) ---
Root: HKA; Subkey: "Software\Classes\{#ProgId}"; ValueType: string; ValueName: ""; ValueData: "StudyPlayer Video"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\{#ProgId}\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#AppExe},0"
Root: HKA; Subkey: "Software\Classes\{#ProgId}\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" ""%1"""

; --- Show the app in "Open with" / Default apps ---
Root: HKA; Subkey: "Software\Classes\Applications\{#AppExe}"; ValueType: string; ValueName: ""; ValueData: "{#AppName}"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\Applications\{#AppExe}\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#AppExe},0"
Root: HKA; Subkey: "Software\Classes\Applications\{#AppExe}\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" ""%1"""

; --- Link the extension to our ProgID ---
Root: HKA; Subkey: "Software\Classes\{#VideoExt}\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\{#VideoExt}"; ValueType: string; ValueName: ""; ValueData: "{#ProgId}"; Flags: uninsdeletevalue
