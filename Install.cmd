@echo off
if not exist "%~dp0Install.ps1" goto :noextract
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install.ps1" %*
if errorlevel 1 pause
exit /b %errorlevel%
:noextract
echo Extract the whole ZIP first (right-click it, Extract All), then run Install.cmd.
pause
exit /b 1
