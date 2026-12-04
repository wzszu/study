@echo off
REM Convenience wrapper: double-click or run from cmd.
REM Extra arguments are forwarded, e.g.  package-win.bat -Clean -Version 0.2.0
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0package-win.ps1" %*
pause
