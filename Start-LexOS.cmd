@echo off
:: Lex OS launcher. Double-click this file.
:: Asks for administrator rights, then opens the Lex OS menu in Windows PowerShell.
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Asking for administrator rights...
    powershell -NoProfile -Command "Start-Process -FilePath \"%~f0\" -Verb RunAs"
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0LexOS.ps1" %*
echo.
pause
