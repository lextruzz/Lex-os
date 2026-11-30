@echo off
:: Lex OS kit: runs as SYSTEM after Windows is installed, before the first sign-in.
:: Installs the runtimes and AMD chipset software from local files (installers\) early. Everything is
:: re-checked at first sign-in, so if Windows skips this file (it does on PCs activated with an OEM key),
:: nothing is lost. Never restarts the PC (Microsoft: a restart here breaks setup).
powershell -NoProfile -ExecutionPolicy Bypass -File "%WINDIR%\Setup\Scripts\LexOS\kit\FirstLogon.ps1" -Stage System
exit /b 0
