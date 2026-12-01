@echo off
:: Builds LexOS.exe (the Lex OS app) on this PC from src\launcher\LexOS.cs with the C# compiler built into
:: Windows (.NET Framework 4). Built locally, so Windows shows no "unknown app" warning. Re-run after updating Lex OS.
set "CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" set "CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%CSC%" goto :nocsc
"%CSC%" /nologo /optimize+ /target:winexe /platform:anycpu "/out:%~dp0LexOS.exe" "/win32icon:%~dp0assets\branding\logo.ico" "/win32manifest:%~dp0src\launcher\app.manifest" /r:System.Windows.Forms.dll /r:System.Drawing.dll "%~dp0src\launcher\LexOS.cs"
if errorlevel 1 goto :fail
echo.
echo LexOS.exe is ready in %~dp0
echo Double-click it (or right-click ^> Send to ^> Desktop to make a shortcut).
pause
exit /b 0

:nocsc
echo The .NET Framework 4 C# compiler was not found (it ships with Windows 10/11).
pause
exit /b 1

:fail
echo Build failed; see the messages above.
pause
exit /b 1
