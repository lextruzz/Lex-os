# What the image removes (and keeps)

Reference for this kit. `builder\Build-LexISO.ps1` does all of this automatically; the DISM commands are the
manual equivalent (for NTLite users or a manual build), run against a mounted image at `C:\mount`.

## Apps: allow-list (everything else provisioned is removed)

**Kept:** Microsoft Store, Store Purchase App, App Installer (winget), Xbox app (GamingApp), Game Bar
(XboxGamingOverlay, XboxGameOverlay), Xbox Identity Provider, Xbox TCUI, Xbox speech-to-text overlay, Gaming
Services, Windows Security, Notepad, Calculator, Terminal, Photos, Edge, Application Compatibility
Enhancements, Get Help, Dolby audio extensions, media codecs (HEIF, HEVC, VP9, Web Media, WebP, Raw, AV1, AVC
encoder, MPEG-2), Paint, Snipping Tool, Media Player, and every framework the Store/Xbox/games use
(VCLibs, UI.Xaml, .NET Native, Windows App Runtime, Store services, winget, MicrosoftWindows.Client.*).

**Removed:** everything else provisioned, which on 24H2/25H2 means News, Weather, Solitaire, Clipchamp,
Copilot, Teams (consumer), Outlook (new), To Do, Feedback Hub, Maps, Alarms, Movies & TV, People, Power
Automate, Office hub, Dev Home, Sticky Notes, Phone Link, Family, Quick Assist (store app), Widgets
(MicrosoftWindows.Client.WebExperience) and similar. All can be reinstalled from the Microsoft Store.

```
dism /Image:C:\mount /Get-ProvisionedAppxPackages
dism /Image:C:\mount /Remove-ProvisionedAppxPackage /PackageName:<full package name>
```

## Optional components (capabilities)

**Removed:** Internet Explorer mode, Math Recognizer, WordPad, Steps Recorder, legacy Windows Media Player,
PowerShell ISE, Quick Assist, Fax and Scan, handwriting. Experimental build also: speech and text-to-speech
voices, OpenSSH client, Print Management console.
**Kept on purpose:** DirectX configuration database (game GPU settings), OCR (text extraction), Windows Hello
face, Notepad, Wi-Fi/Ethernet drivers.

```
dism /Image:C:\mount /Get-Capabilities /Format:Table
dism /Image:C:\mount /Remove-Capability /CapabilityName:<name~~~~version>
```

## Optional features

**Disabled:** Recall, PowerShell 2.0, Work Folders, XPS printing. Experimental build also: SMB Direct, Remote
Differential Compression.
**Never disabled:** Hyper-V platform, Virtual Machine Platform, Windows Hypervisor Platform, Containers
(Vanguard and FACEIT need VBS), Print to PDF.

```
dism /Image:C:\mount /Disable-Feature /FeatureName:Recall
dism /Image:C:\mount /Disable-Feature /FeatureName:MicrosoftWindowsPowerShellV2Root
dism /Image:C:\mount /Disable-Feature /FeatureName:WorkFolders-Client
dism /Image:C:\mount /Disable-Feature /FeatureName:Printing-XPSServices-Features
```

## Files and setup tasks

The OneDrive auto-install (default-user Run key) and its Start-menu shortcut (the OneDriveSetup.exe files stay, so Windows system files are unmodified); the Outlook and Dev Home setup-time auto-installs
(`WindowsUpdate\Orchestrator\UScheduler(_Oobe)\OutlookUpdate|DevHomeUpdate`); reserved storage off. Then
`dism /Image:C:\mount /Cleanup-Image /StartComponentCleanup /ResetBase` and a re-export at maximum compression.

## Never removed

Microsoft Store, Xbox app and its services, Gaming Services, Edge WebView2, Windows Update, Windows
Security/Defender (unless the experimental `-DisableDefender` build switch is used), Secure Boot/TPM/VBS
components, .NET Framework, Visual C++ runtimes, the DirectX configuration database.
