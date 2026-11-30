@echo off
:: Lex OS kit for the 9850X3D / B850M GAMING X WIFI6E / RTX 5080 PC. Double-click to build the installer.
fltmc >nul 2>&1
if errorlevel 1 goto :elevate

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Build-Kit.ps1"
echo.
pause
exit /b

:elevate
echo Asking for administrator rights...
set "LEXOS_SELF=%~f0"
powershell -NoProfile -Command "Start-Process -FilePath $env:LEXOS_SELF -Verb RunAs"
exit /b
