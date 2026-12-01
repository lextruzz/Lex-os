@echo off
:: Lex OS one-click setup on your current Windows. Double-click; it asks for admin rights.
fltmc >nul 2>&1
if errorlevel 1 goto :elevate

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Setup-LexOS.ps1"
echo.
pause
exit /b

:elevate
echo Asking for administrator rights...
set "LEXOS_SELF=%~f0"
powershell -NoProfile -Command "Start-Process -FilePath $env:LEXOS_SELF -Verb RunAs"
exit /b
