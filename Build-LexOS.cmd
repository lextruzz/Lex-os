@echo off
:: Lex OS builder. Double-click this file to turn your Windows 11 ISO into a Lex OS installer.
:: Asks for administrator rights, then starts the guided build.
:: (No parenthesised blocks here, so folder names like "Lex-OS (1)" work.)
fltmc >nul 2>&1
if errorlevel 1 goto :elevate

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0builder\Start-Build.ps1"
echo.
pause
exit /b

:elevate
echo Asking for administrator rights...
set "LEXOS_SELF=%~f0"
powershell -NoProfile -Command "Start-Process -FilePath $env:LEXOS_SELF -Verb RunAs"
exit /b
