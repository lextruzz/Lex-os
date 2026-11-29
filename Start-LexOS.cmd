@echo off
:: Lex OS launcher. Double-click this file.
:: Asks for administrator rights, then opens the Lex OS menu in Windows PowerShell.
:: (No parenthesised blocks here, so folder names like "Lex-OS (1)" work.)

:: fltmc only succeeds when elevated, and unlike "net session" it doesn't need the Server service.
fltmc >nul 2>&1
if errorlevel 1 goto :elevate

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0LexOS.ps1" %*
echo.
pause
exit /b

:elevate
echo Asking for administrator rights...
set "LEXOS_SELF=%~f0"
set "LEXOS_ARGS=%*"
powershell -NoProfile -Command "$a = $env:LEXOS_ARGS; if ($a) { Start-Process -FilePath $env:LEXOS_SELF -ArgumentList $a -Verb RunAs } else { Start-Process -FilePath $env:LEXOS_SELF -Verb RunAs }"
exit /b
