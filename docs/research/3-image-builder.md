# Build-LexISO.ps1: findings for Windows 11 24H2/25H2 (research date 2026-11-29)

Scope: `/home/user/Lex-os/builder/Build-LexISO.ps1` (read only, not edited). This file lists corrections and additions, with sources and a confidence level for each.
Confidence: **H** = official doc or verified in source code; **M** = several community sources agree; **L** = one source or inference.

---

## 0. TL;DR: the changes that matter most

| # | Problem in the current script | Fix | Conf |
|---|---|---|---|
| 1 | `dism /Cleanup-Image /StartComponentCleanup /ResetBase` fails with **0x800F0806** when an offline capability or feature removal is still *pending*. `Invoke-Native` then throws and the **whole build fails**. | Treat 0x800F0806 as "skipped, warn" (code in §5). | H |
| 2 | Local account: `HideOnlineAccountScreens` + offline `BypassNRO` is "best effort". Microsoft announced it is removing local-account mechanisms in OOBE (Insider 26220.6772 / 26120.6772, Oct 2025). | Add an optional **`<UserAccounts><LocalAccounts>`** account in oobeSystem, plus a one-time AutoLogon. This is the documented answer-file path that Rufus and Schneegans use, and it skips the MSA screen even when online. Keep HideOnlineAccountScreens + BypassNRO as a fallback (§3). | H/M |
| 3 | The default `-FirstBootPreset Extreme` turns off VBS/HVCI and the hypervisor. **FACEIT now requires VBS + IOMMU, plus TPM 2.0 + Secure Boot.** Riot Vanguard can require VBS/Memory Integrity (VAN:RESTRICTION). That contradicts "anti-cheat working". | Default to `Performance`, or have Extreme keep VBS on. Warn in the banner (§7). | M |
| 4 | The `MicrosoftWindows.Client.` keep prefix also **keeps Widgets** (`MicrosoftWindows.Client.WebExperience`), while its runtime `Microsoft.WidgetsPlatformRuntime` gets removed. The result is a half-broken Widgets. | Remove WebExperience + WidgetsPlatformRuntime + StartExperiencesApp, and set the `Dsh\AllowNewsAndInterests=0` policy (§1). | M |
| 5 | Edition is chosen by `ImageName -eq 'Windows 11 Pro'`. Localized ISOs use other names (e.g. "Windows 11 Professionnel"). | Match on `EditionId` (`Professional`, `Core`, ...), the way tiny11 WinUI does (§6). | M |
| 6 | Host DISM: on a Windows 10 host the inbox DISM (10.0.19041) is older than the 26100 servicing base, and Microsoft supports Win11 targets from Win10 only "using the Windows 11 version of DISM". | Refuse to run, or switch to ADK DISM, when the host build is below 22000 (§6). | H |
| 7 | The script does not set `PreventDeviceEncryption`. In 24H2 Microsoft dropped the HSTI/Modern Standby/DMA prerequisites, so more PCs auto-encrypt. With a local-only account the key is a "clear key": encrypted but **unprotected**, and it still costs performance. | Set `HKLM\SYSTEM\ControlSet001\Control\BitLocker PreventDeviceEncryption=1` (optional switch, default on for a gaming build) (§4). | H |
| 8 | The `ConfigureChatAutoInstall` write uses `Invoke-Native`, so any ACL denial fails the whole build. It only matters for 23H2 Chat anyway. | Make it non-fatal. Use the Teams/Mail policies instead (§4). | L |

---

## 1. Appx (provisioned packages)

### 1a. Keep-list (gaming, Store, shell)
Keep these exact DisplayNames (prefix match for frameworks):

```powershell
$keep = @(
  # Store + installer
  'Microsoft.WindowsStore','Microsoft.StorePurchaseApp','Microsoft.DesktopAppInstaller',
  # Xbox / gaming (GamingServices is NOT in the ISO; the Xbox app installs it from the Store on demand. Keep the name anyway, it costs nothing)
  'Microsoft.GamingApp','Microsoft.XboxIdentityProvider','Microsoft.Xbox.TCUI','Microsoft.XboxGamingOverlay',
  'Microsoft.XboxGameOverlay','Microsoft.XboxSpeechToTextOverlay','Microsoft.GamingServices',
  # Shell-adjacent / security / basics
  'Microsoft.SecHealthUI','Microsoft.WindowsNotepad','Microsoft.WindowsCalculator','Microsoft.WindowsTerminal',
  'Microsoft.Windows.Photos','Microsoft.Paint','Microsoft.ScreenSketch','Microsoft.ZuneMusic',
  'Microsoft.MicrosoftEdge.Stable','Microsoft.ApplicationCompatibilityEnhancements',
  'Microsoft.GetHelp',            # NEW: Win11Debloat rates removal "unsafe": needed by some troubleshooters/support flows
  # codecs
  'Microsoft.HEIFImageExtension','Microsoft.HEVCVideoExtension','Microsoft.VP9VideoExtensions','Microsoft.WebMediaExtensions',
  'Microsoft.WebpImageExtension','Microsoft.RawImageExtension','Microsoft.AV1VideoExtension',
  'Microsoft.AVCEncoderVideoExtension','Microsoft.MPEG2VideoExtension','Microsoft.DolbyAudioExtensions'
)
$keepPrefixes = @('Microsoft.VCLibs','Microsoft.UI.Xaml','Microsoft.NET.Native','Microsoft.WindowsAppRuntime',
                  'Microsoft.Services.Store','Microsoft.Winget')
# DROP 'MicrosoftWindows.Client.' as a blanket keep. Start/Search/Explorer (MicrosoftWindows.Client.CBS/Core/FileExp,
# ShellExperienceHost, StartMenuExperienceHost, AAD.BrokerPlugin, AccountsControl) are *system* apps under C:\Windows\SystemApps.
# They never appear in Get-AppxProvisionedPackage, so a provisioned-package loop cannot remove them anyway.
```
Sources: Win11Debloat Apps.json rates `Microsoft.Xbox.TCUI` and `Microsoft.XboxIdentityProvider` "unsafe" ("Xbox sign-in framework, required for some games and Xbox services") and `Microsoft.GetHelp` "unsafe" (https://github.com/Raphire/Win11Debloat). tiny11's own "xbox" option warns "Gaming sign-in and recording may be unavailable" (CleanupCatalog.cs). The Microsoft Learn apps overview separates provisioned apps (installed at first sign-in) from system apps in `C:\Windows` (https://learn.microsoft.com/en-us/windows/application-management/overview-windows-apps). Conf H for the Xbox items, M for GetHelp.

### 1b. Remove (add these explicitly; they are present in 24H2/25H2 or later builds)
`MicrosoftWindows.Client.WebExperience` (Widgets), `Microsoft.WidgetsPlatformRuntime`, `Microsoft.StartExperiencesApp` (powers the Widgets feed), `Microsoft.Copilot`, `Microsoft.Windows.AIHub` (Copilot+ AI hub), `Microsoft.M365Companions`, `Microsoft.BingSearch`, `Microsoft.OutlookForWindows`, `MSTeams`, `Microsoft.Windows.DevHome`, `MicrosoftWindows.CrossDevice`, `Microsoft.YourPhone`, `Microsoft.PowerAutomateDesktop`, `Clipchamp.Clipchamp`, `MicrosoftCorporationII.QuickAssist`, `MicrosoftCorporationII.MicrosoftFamily`, `Microsoft.Todos`, `Microsoft.MicrosoftOfficeHub`, `Microsoft.BingNews`, `Microsoft.BingWeather`, `Microsoft.Getstarted`, `Microsoft.WindowsFeedbackHub`, `Microsoft.MicrosoftSolitaireCollection`, `Microsoft.MicrosoftStickyNotes`, `Microsoft.WindowsAlarms`, `Microsoft.WindowsSoundRecorder`, `Microsoft.WindowsMaps`, `Microsoft.ZuneVideo`, `Microsoft.549981C3F5F10`, `Microsoft.Edge.GameAssist` (Canary 27902+).
The current "remove everything not kept" logic already removes all of these once the `MicrosoftWindows.Client.` prefix is dropped. Listing them only matters for logging and tests.
Sources: tiny11maker.ps1 `$packagePrefixes`. Schneegans Bloatware.json: `Microsoft.Copilot` (25H2), `Microsoft.BingSearch`/`MSTeams`/`Microsoft.OutlookForWindows`/`Microsoft.Windows.DevHome` (24H2), `Microsoft.Edge.GameAssist` (27902). Win11Debloat Apps.json for AIHub, M365Companions, WebExperience, WidgetsPlatformRuntime, StartExperiencesApp. Conf H.

Microsoft's own 25H2 "Remove default Microsoft Store packages" policy (Enterprise/Education only) lists 25 inbox apps. It **pre-selects GamingApp, XboxIdentityProvider, XboxSpeechToTextOverlay and XboxTCUI** for removal, so do not copy its defaults (https://support.microsoft.com/en-us/servicing/os/windows/docs/2025/08/policy-based-removal-of-pre-installed-microsoft-store-apps). The policy lives at `HKLM\SOFTWARE\Policies\Microsoft\Windows\Appx\RemoveDefaultMicrosoftStorePackages\<PFN>\RemovedPackage=1` (patchmypc). It does not work on Pro/Home, so it is not an option for Lex. Conf H.

Note: `Remove-AppxProvisionedPackage` only stops the app from being installed for *new* users. "Packages will not be removed from existing user accounts" (MS Learn). Offline that is exactly what Lex needs. Conf H.

Also delete the Copilot per-user provider at first logon (Schneegans): `Get-AppxPackage -Name 'Microsoft.Windows.Ai.Copilot.Provider' | Remove-AppxPackage`. Conf M.

---

## 2. Capabilities and optional features

### 2a. Capability prefixes (Get-WindowsCapability base names; compare `($_.Name -split '~')[0]`)
Keep the current list and add:
```powershell
$capPrefixes = @('Browser.InternetExplorer','MathRecognizer','Microsoft.Windows.WordPad','App.StepsRecorder',
  'Media.WindowsMediaPlayer','Microsoft.Windows.PowerShell.ISE','App.Support.QuickAssist','Print.Fax.Scan',
  'Language.Handwriting','Language.OCR','Hello.Face',
  'Language.Speech','Language.TextToSpeech',      # optional: Narrator voices / voice typing (tiny11 "language-extras", Schneegans "Speech")
  'Microsoft.Wallpapers.Extended')                 # tiny11 "legacy-capabilities"
# NEVER remove: DirectX.Configuration.Database (multi-GPU / eGPU game config DB), OneCoreUAP.OneSync,
# Microsoft.Windows.Notepad.System, Microsoft.Windows.Ethernet.Client.* / Microsoft.Windows.Wifi.Client.* (inbox NIC drivers: customer hardware is unknown),
# WMIC (already gone in 24H2), Microsoft.Windows.Sense.Client.
```
Exact names, from MS Learn "Available features on demand": `DirectX.Configuration.Database~~~~0.0.1.0`, `Microsoft.Wallpapers.Extended~~~~`, `Browser.InternetExplorer~~~~0.0.11.0`, `MathRecognizer~~~~0.0.1.0`, `Microsoft.Windows.Notepad.System~~~~0.0.1.0`, `OneCoreUAP.OneSync~~~~0.0.1.0`, `OpenSSH.Client~~~~0.0.1.0`, `Microsoft.Windows.PowerShell.ISE~~~~0.0.1.0`, `Print.Management.Console~~~~0.0.1.0`, `App.StepsRecorder~~~~0.0.1.0`, `Print.Fax.Scan~~~~0.0.1.0` (not preinstalled after 22H2), `Microsoft.Windows.WordPad~~~~0.0.1.0`, `WMIC~~~~` (not preinstalled from 24H2). Windows Hello face is `Hello.Face.20134` on Windows 11 (Schneegans). https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/features-on-demand-non-language-fod . Conf H.
Microsoft says not to remove the preinstalled FODs (OEM guidance). tiny11 and Schneegans remove IE, MathRecognizer, StepsRecorder, ISE and WMP without known breakage, so the risk is low (L). DirectX DB and OneSync are the ones to keep.

### 2b. Optional features
- Recall: feature name **`Recall`**, confirmed by MS Learn (`Disable-WindowsOptionalFeature -Online -FeatureName "Recall" -Remove`). The current code only disables it when `State -eq 'Enabled'`. Also disable it when the state is `Disabled` but the payload is present, and add the policy (§4). https://learn.microsoft.com/en-us/windows/client-management/manage-recall . Conf H.
- `MicrosoftWindowsPowerShellV2Root`/`MicrosoftWindowsPowerShellV2`: removed from 24H2 images from August 2025 on (MS Learn removed-features). The current code already skips it when absent. Conf H.
- `-Remove` on `Disable-WindowsOptionalFeature` does nothing on client images: "the payload is not removed from Windows 10 devices in order to support Push-Button Reset" (MS Learn). Do not count on it to save space. Conf H.
- **Do not touch:** `Microsoft-Hyper-V*`, `HypervisorPlatform`, `VirtualMachinePlatform`, `Containers*`, DeviceGuard-related items. FACEIT and Vanguard rely on VBS and the hypervisor. On NTLite, removing Hyper-V/Device Guard/Containers was the suspected cause when anti-cheat games stopped launching on 24H2 (ntlite.com thread 5643; digital-razor FACEIT guide). Conf M.
- `MediaPlayback` (Media Features): do NOT disable. Schneegans offers it, but games and Store apps use Media Foundation. Conf M.

---

## 3. Local account on 24H2/25H2: an approach that holds up

### Status (late 2026)
- `oobe\bypassnro` (the script) was removed from Insider 26200.5516 in March 2025. Reports say the **registry value** `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE\BypassNRO=1` still worked on retail builds afterwards (techcommunity thread 4398756; neowin/pcgamer summaries via search). On retail 25H2, people report `oobe\bypassnro` (the command) no longer works (techcommunity thread 4465864). Conf M.
- `start ms-cxh:localonly` was blocked in Insider 26220.6772 (Dev) and 26120.6772 (Beta), together with "known mechanisms for creating a local account in OOBE" (Windows Insider blog, Oct 6 2025: https://blogs.windows.com/windows-insider/?p=178291). Expect this to reach retail. Conf H that it was announced, M on whether it has reached retail.
- **Answer-file local accounts still work.** THectic-NL/BypassNRO reports Sysprep plus an unattend.xml that creates accounts in oobeSystem working on **26200.9457 (tested 19 Sep 2026)** and **26300.9457 (5 Oct 2026)** (https://github.com/THectic-NL/BypassNRO). StarWind (25H2) recommends the Schneegans "create local accounts" answer file. Rufus code comment: "If we create a local account in unattend.xml, then we can get Windows 11 22H2 to skip MSA even if the network is connected" (rufus src/wue.c). Schneegans: "If you just want to create local ('offline') user accounts in Windows 11, you do not need [the no-internet] option." Conf M-H.
- `HideOnlineAccountScreens=true` on its own is documented as "Hides the sign-in page during OOBE" (MS Learn). Schneegans uses it for "interactive local account" and tiny11 relies on it. Reports on 25H2+ conflict. Conf M.

### Recommended implementation
Add parameters `-LocalUser <string>` and an optional `-LocalPassword <SecureString>`. If `-LocalUser` is given, write the account into oobeSystem. Otherwise keep the current interactive fallback.

```powershell
# Obscured password = Base64(UTF-16LE(password + 'Password')); empty password => 'UABhAHMAcwB3AG8AcgBkAA=='
function Get-UnattendPassword([string]$Plain, [string]$Element = 'Password') {
    [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($Plain + $Element))
}
# Validate the name: not administrator/guest/defaultaccount/system/wdagutilityaccount/none, no  " / \ [ ] : ; | = , + * ? < >
$pw   = Get-UnattendPassword $plainPw            # same element name the XML uses
$alPw = Get-UnattendPassword $plainPw 'Password' # AutoLogon <Password> uses the same element name
```
oobeSystem / Microsoft-Windows-Shell-Setup (one `FirstLogonCommands` block only; Rufus notes that multiple blocks break):
```xml
<UserAccounts>
  <LocalAccounts>
    <LocalAccount wcm:action="add">
      <Name>{USER}</Name><DisplayName>{USER}</DisplayName><Group>Administrators</Group>
      <Password><Value>{PW_B64}</Value><PlainText>false</PlainText></Password>
    </LocalAccount>
  </LocalAccounts>
</UserAccounts>
<AutoLogon>
  <Username>{USER}</Username><Enabled>true</Enabled><LogonCount>1</LogonCount>
  <Password><Value>{PW_B64}</Value><PlainText>false</PlainText></Password>
</AutoLogon>
<OOBE>
  <HideEULAPage>true</HideEULAPage>
  <HideOnlineAccountScreens>true</HideOnlineAccountScreens>
  <HideWirelessSetupInOOBE>true</HideWirelessSetupInOOBE>
  <ProtectYourPC>3</ProtectYourPC>
</OOBE>
```
Then the first commands of `LexOS-FirstLogon.cmd`, all in **one** script, because "all commands using these unattend settings are now started at the same time, and no longer wait for the previous command to finish" (MS Learn FirstLogonCommands):
```bat
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v AutoLogonCount /t REG_DWORD /d 0 /f
:: blank password only:
net user "{USER}" /logonpasswordchg:yes
net accounts /maxpwage:unlimited
```
(Schneegans Users.cs resets AutoLogonCount. Rufus wue.c does the logonpasswordchg + maxpwage pair.)
FirstLogonCommands run elevated only for an admin account. With UAC on, a non-admin gets a prompt (MS Learn), so the account must be in `Administrators`. Conf H.

Keep the offline `BypassNRO=1` in SOFTWARE. It is harmless and covers the interactive path on builds that still honour it. Conf M.
Security: the answer file is cached in `%WINDIR%\Panther\unattend.xml` with the obscured, not encrypted, password. Delete it at first logon: `del /f /q %WINDIR%\Panther\unattend.xml %WINDIR%\Panther\unattend-original.xml` (MS Learn "Windows Setup Automation Overview": "you must delete the cached answer file in the %WINDIR%\panther directory"). Conf H.

### Other answer-file corrections
- `processorArchitecture="amd64"` is hard-coded. Derive it from `(Get-WindowsImage -ImagePath $src -Index $idx).Architecture` (9 = amd64, 12 = arm64), or refuse ARM64 images. tiny11 UnattendBuilder switches between amd64 and arm64. Conf H.
- windowsPE pass: 24H2's new SetupHost/SetupPrep is "picky" and has been reported to ignore windowsPE settings (ntlite thread 5166; fix: boot.wim `HKLM\SYSTEM\Setup CmdLine="X:\sources\setup.exe"` forces the legacy setup). Lex only sets AcceptEula there, so if it is ignored nothing breaks. **Do not** start using windowsPE features such as disk config without testing. Conf M.
- Product-key page: optionally add `<UserData><ProductKey><Key>VK7JG-NPHTM-C97JM-9MPGT-3V66T</Key><WillShowUI>OnError</WillShowUI></ProductKey>` (generic Pro install key, Schneegans WindowsEdition.json; Home = `YTMG3-N6DKC-DKB77-7M9GH-8HVX7`). Risk: if the PC's firmware holds a **Home** OEM key and Lex installs Pro, activation fails. Schneegans' "firmware" mode omits `<Key>` and uses `WillShowUI=Never`. Default to Home when the user does not know. Conf H for the keys, M for the advice.
- tiny11 copies `autounattend.xml` into `Windows\System32\Sysprep\`. MS Learn says only `Unattend.xml` is searched there for non-PE passes, so do not copy that pattern. ISO/USB root `Autounattend.xml` (search order 4/5) is correct, and that is what Lex does. Conf H.

---

## 4. Offline registry: corrections and additions

Keep the current values. Add these (paths relative to the loaded hives; `LEX_SOFTWARE`=SOFTWARE, `LEX_SYSTEM`=SYSTEM, `LEX_DEFAULT`=Default\NTUSER.DAT):

```powershell
$sw='HKLM\LEX_SOFTWARE'; $sy='HKLM\LEX_SYSTEM'; $du='HKLM\LEX_DEFAULT'
# Copilot / Recall
Set-OfflineReg "$sw\Policies\Microsoft\Windows\WindowsCopilot" 'TurnOffWindowsCopilot' REG_DWORD 1
Set-OfflineReg "$du\Software\Policies\Microsoft\Windows\WindowsCopilot" 'TurnOffWindowsCopilot' REG_DWORD 1
Set-OfflineReg "$du\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" 'ShowCopilotButton' REG_DWORD 0
Set-OfflineReg "$sw\Policies\Microsoft\Windows\WindowsAI" 'AllowRecallEnablement' REG_DWORD 0   # disabled => "component disabled and bits removed" (MS Learn)
Set-OfflineReg "$sw\Policies\Microsoft\Windows\WindowsAI" 'DisableAIDataAnalysis' REG_DWORD 1
Set-OfflineReg "$du\Software\Policies\Microsoft\Windows\WindowsAI" 'DisableAIDataAnalysis' REG_DWORD 1
# Widgets (since WebExperience is removed)
Set-OfflineReg "$sw\Policies\Microsoft\Dsh" 'AllowNewsAndInterests' REG_DWORD 0
# Stop re-installs / promos
Set-OfflineReg "$sw\Policies\Microsoft\PushToInstall" 'DisablePushToInstall' REG_DWORD 1
Set-OfflineReg "$sw\Policies\Microsoft\Teams" 'DisableInstallation' REG_DWORD 1
Set-OfflineReg "$sw\Policies\Microsoft\Windows\Windows Mail" 'PreventRun' REG_DWORD 1
Set-OfflineReg "$sw\Policies\Microsoft\Windows\CloudContent" 'DisableConsumerAccountStateContent' REG_DWORD 1
Set-OfflineReg "$sw\Policies\Microsoft\Windows\CloudContent" 'DisableCloudOptimizedContent' REG_DWORD 1
Set-OfflineReg "$du\Software\Policies\Microsoft\Windows\CloudContent" 'DisableWindowsSpotlightFeatures' REG_DWORD 1
Set-OfflineReg "$du\Software\Policies\Microsoft\Windows\CloudContent" 'DisableTailoredExperiencesWithDiagnosticData' REG_DWORD 1
Set-OfflineReg "$du\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" 'SubscribedContent-310093Enabled' REG_DWORD 0
Set-OfflineReg "$du\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" 'SubscribedContent-338393Enabled' REG_DWORD 0
Remove-OfflineRegKey "$du\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\Subscriptions"
Remove-OfflineRegKey "$du\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\SuggestedApps"
Set-OfflineReg "$sw\Microsoft\PolicyManager\current\device\Start" 'ConfigureStartPins' REG_SZ '{"pinnedList": [{}]}'  # Win11 keeps pins of removed apps (Schneegans)
# Search: local only
Set-OfflineReg "$du\Software\Policies\Microsoft\Windows\Explorer" 'DisableSearchBoxSuggestions' REG_DWORD 1
Set-OfflineReg "$sw\Policies\Microsoft\Windows\Windows Search" 'AllowCloudSearch' REG_DWORD 0
Set-OfflineReg "$sw\Policies\Microsoft\Windows\Windows Search" 'EnableDynamicContentInWSB' REG_DWORD 0
# OOBE / post-setup nags
Set-OfflineReg "$sw\Policies\Microsoft\Windows\OOBE" 'DisablePrivacyExperience' REG_DWORD 1
Set-OfflineReg "$du\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement" 'ScoobeSystemSettingEnabled' REG_DWORD 0
# Edge first run (Edge + WebView2 stay installed)
Set-OfflineReg "$sw\Policies\Microsoft\Edge" 'HideFirstRunExperience' REG_DWORD 1
# OneDrive: binaries already deleted; also block sync client re-provisioning
Set-OfflineReg "$sw\Policies\Microsoft\Windows\OneDrive" 'DisableFileSyncNGSC' REG_DWORD 1
# Device encryption (24H2 widened eligibility; local-account devices end up encrypted-but-unprotected)
Set-OfflineReg "$sy\ControlSet001\Control\BitLocker" 'PreventDeviceEncryption' REG_DWORD 1
```
Sources: tiny11 PolicyCatalog.cs and tiny11maker.ps1; Win11Debloat Disable_AI_Recall.reg (`AllowRecallEnablement=0`, `DisableAIDataAnalysis=1`, `TurnOffSavingSnapshots=1`); MS Learn Manage Recall; MS Learn BitLocker overview ("Starting in Windows 11, version 24H2, the prerequisites of DMA and HSTI/Modern Standby are removed ... If a device uses only local accounts, then it remains unprotected even though the data is encrypted", with registry `HKLM\SYSTEM\CurrentControlSet\Control\BitLocker PreventDeviceEncryption=1`). Schneegans Optimizations.cs. Conf H for the paths, M that every policy is honoured on Home/Pro (tiny11 docs: "Policies are build/edition dependent").

Corrections:
- `AllowTelemetry=0` is only honoured on Enterprise/Education. Pro/Home treat it as 1 (Required). tiny11 WinUI now writes `1`. It is harmless, but do not claim telemetry is "off". Conf M.
- `ConfigureChatAutoInstall` (HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Communications) only matters for 23H2 Chat. Schneegans writes it from specialize as SYSTEM. Offline, wrap it in try/catch so an ACL denial cannot abort the build. Conf L.
- UScheduler deletions: the current paths (`HKLM\SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\{OutlookUpdate,DevHomeUpdate}`) match Schneegans. tiny11 additionally sets `workCompleted=1` under `...\Microsoft\Windows\CurrentVersion\WindowsUpdate\Orchestrator\UScheduler\{OutlookUpdate,DevHomeUpdate}` and `UScheduler_Oobe\OutlookUpdate`. Adding those too costs nothing. Conf M.
- Optional `DisableWpbtExecution=1` (`HKLM\SYSTEM\ControlSet001\Control\Session Manager`) blocks OEM firmware-injected installers (Armoury Crate, etc.) (Schneegans). Make it opt-in, because some users want the vendor tools. Conf M.

Scheduled-task files tiny11 deletes offline (telemetry only, safe for Update and the Store): `Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser`, `...\ProgramDataUpdater`, `Microsoft\Windows\Customer Experience Improvement Program\*`, `Microsoft\Windows\Chkdsk\Proxy`, `Microsoft\Windows\Windows Error Reporting\QueueReporting` under `Windows\System32\Tasks`. Caveat: the TaskCache registry entries stay. tiny11 accepts that. Conf M.

---

## 5. DISM correctness

### 5a. /ResetBase pending-operation failure (most likely build break)
Offline `Remove-WindowsCapability` and feature removals can stay **Uninstall Pending** until first boot. With pending operations, StartComponentCleanup returns `0x800F0806`. tiny11 WinUI documents this and treats it as "Skipped" with a warning, and also skips WebView/Edge file deletion. The current `Invoke-Native` throws on any negative exit code.
```powershell
Step 'Cleaning the component store (this is the slow part)'
$ErrorActionPreference = 'Continue'
& dism.exe "/Image:$MountDir" /Cleanup-Image /StartComponentCleanup /ResetBase | Out-Null
$rc = $LASTEXITCODE
$ErrorActionPreference = 'Stop'
if ($rc -eq -2146498554) {            # 0x800F0806 CBS_E_PENDING
    Warn 'Component cleanup skipped: some removals finish on first boot (image will be larger).'
} elseif ($rc -ne 0 -and $rc -ne 3010) { throw "DISM cleanup failed (exit $rc)" }
```
Also log removal states: after `Remove-WindowsCapability`, re-query and report `UninstallPending` as "deferred", not "removed". Sources: tiny11 docs/usage.md ("If cleanup returns 0x800F0806 (pending operations), a serviceable Tiny11/Custom build keeps that work and reports cleanup as Skipped"); MS Learn DISM servicing (`/ResetBase`: "Installed Windows updates can't be uninstalled after running /StartComponentCleanup with the /ResetBase option"). Conf H.
Note: tiny11 WinUI now deliberately **omits /ResetBase** in its serviceable mode to keep update uninstall possible. For Lex, /ResetBase is fine, because the ISO has no LCU history the user cares about. Keep it, but make it non-fatal. Conf M.

### 5b. Host tooling
- MS Learn DISM supported platforms: Windows 10 host -> Windows 11 target is "Supported, using the Windows 11 version of DISM". tiny11 docs: 25H2 (26200) and 26H2 (26300) share the 26100 servicing base, and a Win10 inbox DISM 10.0.19041 must be replaced by the ADK 26100 Deployment Tools. Add a check:
```powershell
$hostBuild = [Environment]::OSVersion.Version.Build
$adkDism = "${env:ProgramFiles(x86)}\Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\$($env:PROCESSOR_ARCHITECTURE)\DISM"
if ($hostBuild -lt 22000) {
    if (-not (Test-Path "$adkDism\dism.exe")) { throw 'Windows 10 host: install the Windows ADK (Deployment Tools) 10.1.26100.x or build on Windows 11.' }
    # use "$adkDism\dism.exe" for every dism.exe call, and Import-Module "$adkDism\Dism" (ADK PowerShell module) before the *-Windows* cmdlets
}
```
Current ADK: **10.1.26100.9457 (September 2026)** supports 26H2/25H2/24H2 (MS Learn ADK install page). Conf H for the requirement, M for the exact ADK module import path.
- The ADK path uses `amd64` hard-coded. On ARM64 hosts the folder is `arm64`. Use `$env:PROCESSOR_ARCHITECTURE` (tiny11maker does: `...\Deployment Tools\$hostarchitecture\Oscdimg`). Conf H.

### 5c. Export/compression
- `Export-WindowsImage -CompressionType Maximum` is valid ("max" or "maximum"). The cmdlet **does not support "recovery"** (use `dism.exe /Export-Image /Compress:recovery`) (MS Learn). tiny11 exports `/Compress:recovery` and keeps the name `install.wim`. That is smaller (fits FAT32), but slower to service and to export. Conf H.
- FAT32 4 GB limit: a stripped 24H2 Pro install.wim at Maximum is often still over 4 GB. Rufus copes (NTFS / UEFI:NTFS or splitting), but plain copy-to-FAT32 USB does not. Option: after the final export, if `(Get-Item $final).Length -gt 4GB` then `Split-WindowsImage -ImagePath $final -SplitImagePath "$sources\install.swm" -FileSize 3800 -CheckIntegrity` and delete install.wim (Setup accepts install.swm). Conf M (the .swm Setup support is well known; I did not open a doc page for it in this session).
- `Export-WindowsImage` from `install.esd` to a new `.wim` with Maximum works (tiny11maker does exactly that with `-CheckIntegrity`). Add `-CheckIntegrity` to both exports. Conf H.

---

## 6. Other code-level corrections

1. **Edition selection** (tiny11 ImageDefaults.cs matches `Edition -eq 'Professional'` OR name):
```powershell
$pick = $images | ForEach-Object { Get-WindowsImage -ImagePath $src -Index $_.ImageIndex } |
        Where-Object { $_.EditionId -eq $EditionId -or $_.ImageName -eq $Edition } | Select-Object -First 1
# param: [ValidateSet('Professional','Core','ProfessionalWorkstation','Education')][string]$EditionId = 'Professional'
```
Conf M.
2. **oscdimg auto-acquire** (optional, so users do not need the 1+ GB ADK): tiny11 WinUI downloads `https://msdl.microsoft.com/download/symbols/oscdimg.exe/688CABB065000/oscdimg.exe` and **requires SHA-256 `2000160B2C5044691B2F9A0AC308E5207F273D4880A572457AF16D05886BA861`** (v2.56). It allows redirects only to `msdl.microsoft.com` / `vsblobprodscussu5shard61.blob.core.windows.net`, and caps the size at 1 MB. The symbol-server copy has no embedded Authenticode signature, so verify the hash and nothing else. The legacy tiny11maker.ps1 used an older URL `.../3D44737265000/oscdimg.exe` without a hash check: do not copy that. Conf H.
```powershell
$url='https://msdl.microsoft.com/download/symbols/oscdimg.exe/688CABB065000/oscdimg.exe'
$want='2000160B2C5044691B2F9A0AC308E5207F273D4880A572457AF16D05886BA861'
$dst=Join-Path $PSScriptRoot 'tools\oscdimg.exe'
Invoke-WebRequest $url -OutFile "$dst.tmp" -UseBasicParsing
if ((Get-FileHash "$dst.tmp" -Algorithm SHA256).Hash -ne $want) { Remove-Item "$dst.tmp"; throw 'oscdimg hash mismatch' }
Move-Item "$dst.tmp" $dst
```
3. **oscdimg command**: the current line is correct and identical to tiny11 and the MS KB947024 example: `-m -o -u2 -udfver102 -bootdata:2#p0,e,b<etfsboot.com>#pEF,e,b<efisys.bin>`. Per the docs, `-b` paths must not contain spaces ("Do not use spaces"). Lex's space check on WorkDir is right. Improvements: (a) if `boot\etfsboot.com` is missing (ARM64 media), use `-bootdata:1#pEF,e,b<efi>` (tiny11 BuildEngine.Tail.cs); (b) look for `efi\microsoft\boot\efisys.bin` first, then `efisys_noprompt.bin`; (c) add `-l<LABEL>` (no spaces, e.g. `-lLEXOS_X64`). **Keep `efisys.bin` (with the "Press any key" prompt) rather than `efisys_noprompt.bin`.** Otherwise a VM or PC with the ISO still attached reboots straight back into Setup and loops. Conf H (syntax), M (noprompt advice).
4. **Secure Boot 2023 CA (important in late 2026):** Windows Production PCA 2011 expired **Oct 19 2026**. Microsoft media will move to booting `bootmgfw_EX.efi` (Windows UEFI CA 2023) as `\EFI\Boot\bootx64.efi`, keeping the 2011 binaries for older firmware. 2023-default media fails with a Secure Boot violation on firmware whose DB lacks the 2023 CA (KB5132953). Make2023BootableMedia.ps1 (KB5053484) converts media and needs the latest ADK. For Lex: **always reuse the boot files from the customer's own ISO** (as the script does now) and never mix in boot binaries from the host or the ADK. Optionally detect `efi\microsoft\boot\efisys_ex.bin` in the media and print which CA the ISO boots with. Rufus has a "Use 'Windows CA 2023' signed bootloaders" option. Conf H (facts), M (advice).
5. **ProtectYourPC=3** (current) is correct: 3 = Express settings off. Without it the "Get going fast" page shows (MS Learn). Conf H.
6. **SetupComplete.cmd vs FirstLogonCommands:** do not move Lex's first-boot work into SetupComplete.cmd. It is "disabled when using OEM product keys" and must not reboot ("You should not reboot the system by adding a command such as shutdown -r") (MS Learn). The current FirstLogon approach with `shutdown /r /t 20` is correct. Conf H.
7. `Remove-ProtectedFile` for OneDriveSetup.exe: also remove `Users\Default\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\OneDrive.lnk` (Schneegans). Conf H.

---

## 7. Anti-cheat and gaming risk register

| Item | Requirement | Impact on Lex | Conf |
|---|---|---|---|
| Battlefield 6 / EA Javelin | "Secure Boot is a requirement to play Battlefield 6 on PC". TPM is used "alongside" it (ea.com) | The builder keeps TPM/Secure Boot. Never add LabConfig bypasses by default (tiny11 makes them opt-in). | H |
| Riot Vanguard | TPM 2.0 + Secure Boot on Win11 (VAN 9001/9003). Some systems are kicked unless VBS/Memory Integrity runs (Riot "Enabling Memory Integrity" + VAN:RESTRICTION) | The Extreme preset (HVCI/VBS/hypervisor off) can trigger VAN:RESTRICTION. | M |
| FACEIT | TPM 2.0 + Secure Boot required since Nov 25 2025. **VBS + IOMMU** required (enforced for everyone from Season 9, Aug 5 2026). Windows 11 required from Oct 14 2026. Do not disable Hyper-V/VMP (digital-razor summary of FACEIT FAQ; support.faceit.com returned 403 but appears in search snippets) | Extreme preset **breaks FACEIT**. The builder must not remove Hyper-V/VMP/DeviceGuard. | M |
| NTLite 24H2 gaming builds | Games closed instantly; moderator blamed removed Containers/Device Guard/Hyper-V (ntlite 5643) | Same conclusion. | M |
| Xbox / Store | Store, DesktopAppInstaller, XboxIdentityProvider, Xbox.TCUI, GamingApp, frameworks (VCLibs/UI.Xaml/NET.Native/WindowsAppRuntime), Edge WebView2 | Keep. Gaming Services installs from the Store on first Xbox app launch, so Store + Windows Update + `InstallService` must work. | H |
| DirectX.Configuration.Database FOD | Multi-GPU/eGPU game config | Never remove. | H |

Recommendation: change the default to `-FirstBootPreset Performance`. In the Extreme banner, say: "Breaks FACEIT and may break Valorant (they require VBS/Memory Integrity)".

---

## 8. What NOT to do (tiny11 Core / aggressive items)
- tiny11 Core removes WinSxS, WinRE and Defender and disables `wuauserv`. Its docs say "Core cannot be updated or serviced ... Use only for test VMs". Nothing from Core belongs in Lex. Conf H.
- Deleting Edge/WebView2 (tiny11 "edge-files") breaks WebView2 apps, and updates may reinstall Edge (tiny11 CleanupCatalog). Keep it. Conf H.
- The `/Remove-Package` CBS removals in tiny11 Core (`Microsoft-Windows-Kernel-LA57-FoD-Package`, `Windows-Defender-Client-Package`, ...) are out of scope. MS Learn: "/Remove-Package ... from an offline image will not reduce the image size". Conf H.
- Do not set `HideOnlineAccountScreens` and also `SkipMachineOOBE`/`SkipUserOOBE`: those are deprecated and break OOBE (ntlite moderator, thread 5166). Conf M.

---

## 9. Validation checklist for a test VM (Hyper-V Gen2, vTPM + Secure Boot on)
1. Build from the retail 24H2 (26100.x) and 25H2 (26200.x) ISOs, and also from a 26H2 ISO if available.
2. Setup reaches the desktop with **no network** and **with network**. Check that no MSA page appears with `-LocalUser`.
3. `Get-AppxPackage *Store*,*Xbox*,*GamingApp*`. Install the Xbox app's Gaming Services prompt. Run Windows Update and install the LCU.
4. `Confirm-SecureBootUEFI`, `Get-Tpm`, `msinfo32` (VBS running if preset != Extreme).
5. Check that `Get-WindowsCapability -Online | ? State -eq 'UninstallPending'` is empty after the second reboot.
6. `%WINDIR%\Panther\unattend*.xml` should be deleted.
