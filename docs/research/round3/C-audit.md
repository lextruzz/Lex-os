# C. Registry and setting audit: Build-LexISO.ps1 + FirstBoot.ps1 (2026-11-30)

Scope: every offline value `builder/Build-LexISO.ps1` writes (SOFTWARE, SYSTEM and Default-user hives), its capability, feature and appx removals, the autounattend.xml it generates, and every value `src/FirstBoot.ps1` sets. Read only; nothing under /home/user/Lex-os was edited. Inventory: `regaudit/inventory.json` (keys `builder`, `firstboot`). Every URL opened is listed in `regaudit/C-sources.txt` (76 sources). Source keys used in the tables are defined at the end.

Verdicts: **KEEP** (works, low risk) / **CHANGE** (exact change given) / **REMOVE** (no effect, or risk > benefit). **NO-OP** flags a value that silently does nothing on the target build or edition.

Context that changes several verdicts:
- Windows 11 26H2 has been GA since 29 Sep 2026. 24H2, 25H2 and 26H2 share one servicing branch, and 26H2 ships as an enablement package (MS-26H2). 23H2-era settings (Chat, the Copilot sidebar) are dead on every image this builder can still build.
- Lex ships Pro by default. Many CloudContent/Spotlight policies are **Enterprise/Education only** (MS-EXP). On Home/Pro they are NO-OPs.
- A sold consumer product should avoid needless *policy* keys. Each one adds a "Some settings are managed by your organization" banner in Settings or Edge. Customers read this as malware, and it hides the toggle they would use to undo the change.

---

## Top findings (read first)

| # | Finding | Fix |
|---|---|---|
| 1 | **Activation risk:** the image keeps only one edition (default Pro), and the answer file has no `<ProductKey>`. A laptop whose firmware (MSDM) holds a **Home** licence gets Pro installed, and Pro does not activate. The answer file also overrides ei.cfg/PID.txt (MS-EICFG). | Detect the firmware licence on the build host (`(Get-CimInstance SoftwareLicensingService).OA3xOriginalProductKeyDescription`), default `-Edition` to match it and warn on a mismatch. Optionally write the generic install key for the chosen edition with `WillShowUI=OnError` (Schneegans WindowsEdition.json: Pro `VK7JG-NPHTM-C97JM-9MPGT-3V66T`, Home `YTMG3-N6DKC-DKB77-7M9GH-8HVX7`). |
| 2 | `DisablePushToInstall=1` blocks "buy on phone, push to my PC" installs. This is a Store/Xbox feature gamers use (WL-P2I, MS-P2I). | REMOVE. |
| 3 | Optional Defender block: `DisableAntiSpyware` is **removed/ignored** by Microsoft (platform 4.18.2108.4+), and `DisableRealtimeMonitoring`/Spynet are blocked by Tamper Protection, which is on by default for consumers (MS-DAS, MS-TP). Only the service `Start=4` edits actually work. | REMOVE the 4 policy values; keep `Start=4` only, opt-in, with a clear warning. |
| 4 | FirstBoot `ColorizationAfterglow` gets an **ABGR** value, but DWM colorization values are **ARGB** (MS-DWMCOLOR). #00E5FF is written as 0xFFFFE500, which DWM reads as amber. No `AccentPalette` is written, so the accent can revert or look inconsistent (NTL-ACCENT, SCH SetColorTheme.ps1). | Drop `ColorizationAfterglow` (or write ARGB `0xC400E5FF`). Write `AccentPalette`. |
| 5 | The FirstBoot lock screen uses `PersonalizationCSP`, which is documented for **Enterprise/Education** and also **locks the setting** (MS-PCSP). On Pro it often works *and* greys out the Lock-screen page (NTL-LOCK, MSQA-LOCK). The code comment "harmless where it isn't" is wrong. | Use the per-user WinRT `LockScreen.SetImageFileAsync` instead (all editions, not locked) (MS-LSAPI). |
| 6 | Removing the `Hello.Face` and `Language.OCR` capabilities breaks Windows Hello face sign-in on IR-camera laptops, and the Windows OCR API (PowerToys Text Extractor, OCR-based tools) (NTL-HELLO, MS-PT-TE). | CHANGE: stop removing both by default. |
| 7 | Dead values (Chat, Copilot button, Windows Mail, Teams `DisableInstallation`, `ConfigureChatAutoInstall`, `ShowCopilotButton`, `TaskbarMn`) do nothing on 24H2+. | REMOVE (list below). |
| 8 | OEMInformation: `Logo` is deprecated and never shown in Settings (MS-OEMLOGO). `Model` replaces the real hardware model at the top of Settings > About (MSQA-OEM), which hurts driver lookup and support. | Drop `Logo` and `Model`. Write `SupportURL` whenever `Manufacturer` is set. |
| 9 | A blank-password local admin (`-LocalUser` without `-LocalPassword`) never has to set a password. | Add `net user "<name>" /logonpasswordchg:yes` at first logon (as Rufus does), or require `-LocalPassword`. |
| 10 | `DisableFileSyncNGSC` and Edge `HideFirstRunExperience` are policies with lasting side effects: OneDrive is blocked even if the customer later wants it, and Edge shows a permanent "managed by your organization" banner. | REMOVE both. OneDriveSetup.exe is already deleted, and the Edge first-run screen appears only once. |

---

## A. Offline SOFTWARE / SYSTEM hive values (builder)

| Setting | What it does | What people say | Risk | Verdict | Sources |
|---|---|---|---|---|---|
| `SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE\BypassNRO=1` | Not documented by Microsoft. Offers "I don't have internet", which allows a local account in OOBE. | `oobe\bypassnro.cmd` is gone, but the registry value still worked in Oct 2025 Dev/25H2 tests (THR). NTLite users report 25H2 builds that still forced an MSA when BypassNRO was set from a UUP image, while the official 25H2 ISO worked (NTL-NRO). Microsoft announced it is removing local-account mechanisms (prior research, Insider 26220.6772). Rufus and Schneegans still set it. Schneegans: "If you just want to create local accounts ... you do not need this option" (SCH-SITE). | OOBE: none if ignored. A best-effort fallback only. | **KEEP** as a fallback. Make `-LocalUser` (answer-file LocalAccounts) the primary, documented path. | THR, NTL-NRO, RUFUS, SCH, SCH-SITE, T11 |
| `ReserveManager\ShippedWithReserves=0` | Stops Windows creating the ~7 GB update reserve on a clean install. Microsoft's supported switch is `DISM /Online /Set-ReservedStorageState`, "only supported for online images" (MS-DISM-RS). The reserve exists to raise the chance that updates install (MS-RS-BLOG). | tiny11 and the ReviOS playbook write this exact value offline. Winaero: the value takes effect on the next build install, and DISM is the supported method from 2004 on. | Windows Update can fail on very full disks. Gaming SSDs are usually large. The customer can re-enable it with DISM. | **KEEP** (document `DISM /Online /Set-ReservedStorageState /State:Enabled` as the undo). | MS-DISM-RS, MS-RS-BLOG, WINAERO-RS, T11, REVI |
| `Communications\ConfigureChatAutoInstall=0` (Safe write) | Blocks the 22H2/23H2 consumer Teams "Chat" auto-install. The key is TrustedInstaller-owned (OOF). | aaronparker/defaults: "no longer required on Windows 11 24H2 or above" (APARKER). Chat became a pinned "Microsoft Teams – Free" app in build 23481 (WIB-23481). | None. **NO-OP** on 24H2/25H2/26H2. | **REMOVE**. | OOF, APARKER, WIB-23481, SCH |
| `Policies\...\CloudContent\DisableWindowsConsumerFeatures=1` | "Turn off Microsoft consumer experiences" (Start suggestions, post-OOBE app installs). **Enterprise/Education only** (Pro not supported) (MS-EXP). | Used by tiny11, Schneegans and Atlas. Atlas's Phone Link toggle offers to remove it ("can also bring back suggested apps") (ATLAS). | **NO-OP on Home/Pro**. The real work on Pro is done by the Default-user CDM values (section B). | **KEEP** (harmless, works on `-Edition` Education). Flag as a NO-OP on Pro in the docs. | MS-EXP, T11, SCH, ATLAS |
| `Policies\...\DataCollection\AllowTelemetry=0` | 0 = "Diagnostic data off", "only supported on Enterprise, Education, and Server editions. Using this setting on other devices is equivalent to setting the value of 1" (MS-SYS, MS-DIAG). | tiny11 writes 0. Win11Debloat writes 0 under the non-policy `CurrentVersion\Policies\DataCollection` key and labels it "Send only Required" (W11D). | None for Store/Xbox/Update (Required is the Microsoft default). The policy adds a "managed by your organization" banner on the Diagnostics page. | **CHANGE** to `1` (same effect on Home/Pro, and the value now says what it does). Never market this as "telemetry off". | MS-SYS, MS-DIAG, T11, W11D |
| `Policies\...\Windows Chat\ChatIcon=3` | ConfigureChatIcon, **deprecated** (MS-EXP). Hid the 22H2 Chat icon. | Chat was replaced by a pinned Teams app in 23H2 (WIB-23481, MS-CHAT). | **NO-OP** on 24H2+. | **REMOVE**. | MS-EXP, MS-CHAT, WIB-23481, T11 |
| `Policies\...\WindowsCopilot\TurnOffWindowsCopilot=1` (HKLM) | **User-scope** policy (User Configuration) and **deprecated**. "Isn't for the new Copilot experience" (the Store app) (MS-AI). | Win11Debloat writes both HKCU and HKLM. Schneegans writes only the Default-user hive. | HKLM is the wrong scope, and the policy does not affect the Copilot app (which the appx loop removes anyway). **NO-OP**. | **REMOVE** the HKLM copy and keep the Default-user copy (B). | MS-AI, W11D, SCH |
| `WindowsAI\AllowRecallEnablement=0` | Device policy, Pro/Ent/Edu, 24H2 KB5055627+. Disabled = "Recall component ... disabled and the bits for Recall will be removed" (MS-AI, MS-RECALL). | Win11Debloat writes the same value. Recall only runs on Copilot+ PCs anyway (MS-RECALL). | In 2024, *removing* Recall with MicroWin broke the modern File Explorer (tabs) (NBC-RECALL, IFS-RECALL). This policy is Microsoft's own removal path. | **KEEP**. Test on a VM that Explorer keeps tabs and dark mode after the second reboot. | MS-AI, MS-RECALL, W11D, NBC-RECALL, IFS-RECALL |
| `WindowsAI\DisableAIDataAnalysis=1` (HKLM) | Device+User, Pro/Ent/Edu: no Recall snapshots (MS-AI). | Win11Debloat sets HKLM and HKCU. | None. | **KEEP**. | MS-AI, W11D |
| `Policies\Microsoft\Dsh\AllowNewsAndInterests=0` | "Allow widgets", Pro supported, applies "to the entire widgets experience, including content on the taskbar" (MS-NI). | Schneegans and Atlas use it. The taskbar toggle `TaskbarDa` is UCPD-protected (even offline writes from a host running UCPD fail), so the policy is the reliable route (NTL-UCPD). | None. Pairs with the WebExperience removal. | **KEEP**. | MS-NI, SCH, ATLAS, NTL-UCPD |
| `Policies\Microsoft\PushToInstall\DisablePushToInstall=1` | "users won't be able to push Apps to this device from the Microsoft Store running on other devices or the web" (MS-P2I). | Push-to-install means: "purchase a new game from their mobile phone, push it to both their Xbox console and home desktop PC" (WL-P2I). CIS sets it only for "high security managed" environments. tiny11 sets it. | **Store/Xbox feature loss** for Game Pass users who queue installs remotely. No benefit: pushes only come from the owner's own account. | **REMOVE**. | MS-P2I, WL-P2I, MS-PUSH-SUP, T11 |
| `Policies\Microsoft\Teams\DisableInstallation=1` | **Undocumented.** No Microsoft page mentions it. The documented Office block is `Policies\Microsoft\Office\16.0\common\officeupdate\preventteamsinstall` (MS-TEAMS-O365). New Teams (MSIX) is blocked only by AppModelUnlock/Appx policies (MS-TEAMS-TS). | Copied from tiny11 ("Prevents installation of Teams"). | **NO-OP** as far as anyone can show. The MSTeams appx is removed by the provisioning loop anyway. | **REMOVE**. | MS-TEAMS-O365, MS-TEAMS-TS, T11 |
| `Policies\...\Windows Mail\PreventRun=1` | "Turn off Windows Mail application": the Vista-era Windows Mail policy (MS-VISTA-MAIL, STIG-MAIL). | tiny11 labels it "Prevent installation of New Outlook". Microsoft says that on Windows 11 newer than 23H2 "there isn't a way to block the new Outlook from being installed": deprovision `Microsoft.OutlookForWindows` and delete `UScheduler_Oobe\OutlookUpdate` (MS-OUTLOOK). Lex already does both. | **NO-OP** (wrong product). | **REMOVE**. Keep the existing UScheduler deletions and appx removal. | MS-VISTA-MAIL, STIG-MAIL, MS-OUTLOOK, T11 |
| `CloudContent\DisableConsumerAccountStateContent=1` | Turns off "cloud consumer account state content" (M365/backup banners). CSP lists **Pro as not supported** (MS-EXP). | Win11Debloat uses it as "Disable MS 365 Ads in Settings Home" on consumer editions. tiny11 sets it. | Likely a NO-OP on Pro (unverified). Harmless. | **KEEP** (harmless). Flag "Ent/Edu per Microsoft". | MS-EXP, W11D, T11 |
| `CloudContent\DisableCloudOptimizedContent=1` | Fallback content instead of "cloud optimized content". CSP lists **Pro as not supported** (MS-EXP). | tiny11 sets it. | Likely a NO-OP on Pro. Harmless. | **KEEP** (harmless). Flag. | MS-EXP, T11 |
| `Windows Search\AllowCloudSearch=0` | No OneDrive/SharePoint results in Search. Pro supported (MS-SRCH). | Atlas and ReviOS toggle it (ReviOS uses 2 = user-selected). | None. Adds a "managed" note on the Search permissions page. | **KEEP**. | MS-SRCH, ATLAS, REVI |
| `Windows Search\EnableDynamicContentInWSB=0` | "Allow search highlights" = off. Pro supported (MS-SRCH). | Common in debloat tools. | None. | **KEEP**. | MS-SRCH, REVI |
| `Policies\...\OOBE\DisablePrivacyExperience=1` | Skips the privacy-settings screen for new accounts and after upgrades. Device+User, Pro supported (MS-PRIV). | ReviOS sets the policy and the non-policy copy. With `ProtectYourPC=3` the express options are off anyway (MS-PYP). | Customers never see the privacy choices. That is acceptable only because ProtectYourPC=3 already turns the optional data off. | **KEEP**. | MS-PRIV, MS-PYP, REVI |
| `Policies\Microsoft\Edge\HideFirstRunExperience=1` | Hides Edge first-run/splash. With it, the NTP uses MSN News (Inspirational layout) and MSA users are auto-signed in (MS-EDGE). Works without domain join (WOS-EDGE). | Any `Policies\Microsoft\Edge` value produces "Microsoft Edge is managed by your organization" (MSQA-EDGE). One admin saw `invalidurl` blank pages (search snippet). | Permanent "managed" banner on a consumer product, traded for hiding a one-time screen. | **REMOVE**. | MS-EDGE, WOS-EDGE, MSQA-EDGE |
| `Policies\...\OneDrive\DisableFileSyncNGSC=1` | "Prevent the usage of OneDrive for file storage": "Users can't access OneDrive from the OneDrive app and file picker" (CIS-OD). | Rufus "QoL" and tiny11 set it. | **Customer data:** a customer who later installs OneDrive for backup gets a silently blocked client. OneDriveSetup.exe and the Run key are already removed, so the policy adds nothing for gaming. | **REMOVE** (or make it opt-in, `-BlockOneDrive`). | CIS-OD, RUFUS, T11 |
| `SYSTEM\ControlSet001\Control\BitLocker\PreventDeviceEncryption=1` | Microsoft-documented switch for automatic device encryption. 24H2 dropped the DMA/HSTI prerequisites, so more PCs auto-encrypt. With only local accounts "it remains unprotected even though the data is encrypted" (MS-BL, MS-PDE). | tiny11, Win11Debloat, Rufus and Schneegans all offer it. | Data: a stolen laptop is unencrypted. The alternative (a clear key on local accounts) protects nothing either. No anti-cheat impact (TPM stays on). | **KEEP** (default on, `-AllowDeviceEncryption` opt-out). Tell buyers to turn on BitLocker themselves and save the key if they carry a laptop. | MS-BL, MS-PDE, T11, W11D, RUFUS, SCH |
| `UScheduler(_Oobe)\{DevHomeUpdate,OutlookUpdate}` (key deletes) | Stops the OOBE orchestrator from installing Outlook/Dev Home. Microsoft documents the Outlook deletion (MS-OUTLOOK). | Schneegans and tiny11 delete the same keys. | None. | **KEEP**. | MS-OUTLOOK, SCH, T11 |

## B. Default-user hive (NTUSER.DAT) values (builder)

| Setting | What it does | What people say | Risk | Verdict | Sources |
|---|---|---|---|---|---|
| CDM `ContentDeliveryAllowed, OemPreInstalledAppsEnabled, PreInstalledAppsEnabled, PreInstalledAppsEverEnabled, SilentInstalledAppsEnabled, SystemPaneSuggestionsEnabled, SoftLandingEnabled, FeatureManagementEnabled, SubscribedContentEnabled, SubscribedContent-338388/338389/353694/353696/310093/338393Enabled = 0` | Per-user Settings toggles: no silent sponsored-app installs, no Start/Settings suggestions, no tips, no "welcome experience" (W11D maps each ID to its toggle). Per-user values are honoured on Home/Pro, unlike the CloudContent policies. | Schneegans writes the same list into the Default-user hive (plus 338387 and 353698). Side effect: "this will also disable the Manage devices button in the Mobile devices section in Settings" (SCH-SITE). tiny11 writes the same list. | Phone Link "Mobile devices" is impaired (Lex removes Phone Link anyway). `ContentDeliveryAllowed=0` also stops Spotlight on the lock screen, which is fine since Lex sets its own image. | **KEEP**. Optionally add `SubscribedContent-338387Enabled=0` (lock-screen tips) and `SubscribedContent-353698Enabled=0` to match Schneegans. | SCH, SCH-SITE, W11D, T11 |
| Delete `CDM\Subscriptions`, `CDM\SuggestedApps`, Run `OneDriveSetup` | Removes queued suggestion data and the per-user OneDrive installer. | Schneegans and tiny11 do the same. | None. | **KEEP**. | SCH, T11 |
| `Policies\...\WindowsCopilot\TurnOffWindowsCopilot=1` (HKCU) | Correct (user) scope. Deprecated. Also "applies to upgrade scenarios to prevent installation of the Copilot app from an image that would have had the Copilot in Windows pane" (MS-AI). | Schneegans writes exactly this. | None. Mostly a NO-OP on 24H2+. | **KEEP** (harmless). | MS-AI, SCH, W11D |
| `Policies\...\WindowsAI\DisableAIDataAnalysis=1` (HKCU) | User scope of the Recall snapshot policy (MS-AI). | Win11Debloat does the same. | None. | **KEEP**. | MS-AI, W11D |
| `Explorer\Advanced\ShowCopilotButton=0` | 23H2 Copilot taskbar button. | Win11Debloat still writes it for older builds. | **NO-OP** on 24H2+ (Copilot became an app). | **REMOVE**. | MS-AI, W11D |
| `Policies\...\CloudContent\DisableWindowsSpotlightFeatures=1` | "Turn off all Windows spotlight features". User scope, **Enterprise/Education only** (MS-EXP). | — | **NO-OP on Home/Pro**. | **KEEP** (harmless, works on Education). Flag. | MS-EXP |
| `Policies\...\CloudContent\DisableTailoredExperiencesWithDiagnosticData=1` | User policy, **Pro supported** (MS-EXP). | tiny11/Win11Debloat set the non-policy `Privacy\TailoredExperiencesWithDiagnosticDataEnabled=0` instead. | None. | **KEEP**. | MS-EXP, T11, W11D |
| `Policies\...\Explorer\DisableSearchBoxSuggestions=1` | "Turn off display of recent search entries in the File Explorer search box". User scope, Pro supported (MS-WEXP). On Windows 11 this also removes Bing web results from Start search. | Win11Debloat ("Disable Bing in search"), tiny11, Schneegans and ReviOS all use it. | Explorer no longer remembers recent searches. | **KEEP**. | MS-WEXP, W11D, T11, SCH, REVI |
| `UserProfileEngagement\ScoobeSystemSettingEnabled=0` | "Suggest ways I can finish setting up my device" nag off (W11D). | Win11Debloat Disable_Windows_Suggestions.reg. | None. | **KEEP**. | W11D |
| `Themes\Personalize\AppsUseLightTheme=0, SystemUsesLightTheme=0` | Dark mode for new profiles. | Schneegans applies dark mode per user at first logon (UserOnce script), not in the Default hive, because existing Default-hive values can be reset when the profile is created (MSQA-NTUSER, NTL-ACCENT). | Values may be overwritten by the default theme. FirstBoot re-applies them for the first user only. | **KEEP** (harmless), but see the CHANGE for extra users in the next row. | SCH, MSQA-NTUSER, NTL-ACCENT, W11D |
| `Control Panel\Desktop\Wallpaper=…LexOS\wallpaper.jpg, WallpaperStyle=10` | Default wallpaper for new profiles. | Default-hive wallpaper is often ignored or overwritten for new users (MSQA-NTUSER, TC-WALL). Schneegans sets the wallpaper through a per-user first-logon script calling `SystemParametersInfo` (SCH SetWallpaper.ps1). | Second and later user accounts likely get the stock wallpaper. **Silent NO-OP risk.** | **CHANGE**: keep the values, but add a Default-hive `Software\Microsoft\Windows\CurrentVersion\RunOnce` entry that runs a small per-user script (wallpaper via SPI, dark mode, accent, lock screen via WinRT) so every new account gets the Lex look, not just the first. | MSQA-NTUSER, TC-WALL, SCH |

## C. OEMInformation (builder)

| Setting | What it does | What people say | Risk | Verdict | Sources |
|---|---|---|---|---|---|
| `OEMInformation\Manufacturer="Lex OS"` | Shown in the Settings > About "Support" section (MSQA-OEM). Deprecated in the unattend schema in favour of `SupportProvider` for the Get Help app, but still used (MS-OEM). | Winaero and Microsoft Q&A confirm it displays on Windows 11. | Implies Lex OS is the support contact. Fine if Lex really offers support. | **KEEP**. | MS-OEM, WINAERO-OEM, MSQA-OEM |
| `OEMInformation\Model="Lex OS Gaming Edition"` | "Model appears at the top of the About screen, just under the device name" (MSQA-OEM). Deprecated in the unattend schema (MS-OEM). | — | **Hides the real hardware model** (e.g., the laptop SKU) where customers and support look for it. It can also be read as a Windows edition name. | **REMOVE**. | MS-OEM, MSQA-OEM |
| `OEMInformation\Logo=…oemlogo.bmp` | Deprecated. "Not used in the Settings app. In the Settings app, no logo displays" (MS-OEMLOGO). | TechSpot/elevenforum users report the logo is ignored on Windows 11 (search snippets). | **NO-OP**. | **REMOVE** (and stop copying oemlogo.bmp). | MS-OEMLOGO, WINAERO-OEM |
| `OEMInformation\SupportURL` (only if `-SupportUrl`) | Clickable link in About > Support (WINAERO-OEM). | — | None. | **CHANGE**: require `-SupportUrl` when Manufacturer is written, so the Support section is never a bare name. | WINAERO-OEM, MSQA-OEM |

## D. Optional `-DisableDefender` block (builder)

| Setting | What it does | What people say | Risk | Verdict | Sources |
|---|---|---|---|---|---|
| `Policies\Microsoft\Windows Defender\DisableAntiSpyware=1` | Legacy. "Microsoft has removed these registry keys ... setting DisableAntiSpyware ... is ignored". Protected by Tamper Protection, "enabled by default for consumers" (MS-DAS). | Schneegans does not use it. Its Defender option only sets service Start=4 from WinPE (SCH Disk.cs). | **NO-OP**, and adds "managed by your organization" to Windows Security. | **REMOVE**. | MS-DAS, MS-TP, SCH |
| `...\Real-Time Protection\DisableRealtimeMonitoring=1` | When Tamper Protection is on, "changes made through a management tool, including Group Policy, might appear to succeed, but tamper protection blocks the changes" (MS-TP). | "Tamper Protection prevents registry, GPO, and PowerShell changes" (TC-TP). | NO-OP on a consumer PC. | **REMOVE**. | MS-TP, TC-TP |
| `...\Spynet\SpynetReporting=0`, `SubmitSamplesConsent=2` | Cloud protection and sample submission off. Cloud protection is a tamper-protected setting (MS-TP). | Win11Debloat sets `SubmitSamplesConsent=2` in its telemetry file. | NO-OP while Defender runs with TP on. Moot if the services are disabled. | **REMOVE**. | MS-TP, W11D |
| `SYSTEM\ControlSet001\Services\{WinDefend,WdNisSvc,WdNisDrv,WdFilter,WdBoot,Sense}\Start=4` | Defender never starts, so Tamper Protection never engages. | Same list and method as Schneegans ("services will be disabled during the Windows PE stage and thus prevented from ever running") (SCH-SITE, SCH Disk.cs). Search snippets warn that feature updates may restore parts of Defender. | **Customer data/security risk:** no AV at all on a sold product. No anti-cheat requires Defender, but some games and Windows Security will nag. | **KEEP only as explicit opt-in.** Print a warning and put the undo in the toolkit. Never make it default. | SCH, SCH-SITE, MS-TP |

## E. Capability removals (builder, `Remove-WindowsCapability` offline)

Microsoft's OEM guidance lists IE, MathRecognizer, OpenSSH client, PowerShell ISE, Print Management, Steps Recorder, WordPad and Wallpapers.Extended as *preinstalled FODs: "Don't remove these FODs from the Windows image"* (MS-FOD). tiny11 and Schneegans remove most of them without reported breakage, so the risk is low but not zero.

| Capability prefix | What it does | What people say | Risk | Verdict | Sources |
|---|---|---|---|---|---|
| `Browser.InternetExplorer` | IE11 optional package (1.66 MB) (MS-FOD). | Schneegans/tiny11 remove it. NTLite users warn that removing IE breaks "some programs" (NTL-WMP thread). | Low. Edge IE mode is gone, but the MSHTML engine stays. | **KEEP** removal. | MS-FOD, SCH, NTL-WMP |
| `MathRecognizer` | Math Input Control/Recognizer (32 MB) (MS-FOD). | Removed by Schneegans. | Pen math input only. | **KEEP**. | MS-FOD, SCH |
| `Microsoft.Windows.WordPad` | WordPad (MS-FOD). It is no longer in 24H2+ images. | — | **NO-OP** on current ISOs (skipped by the "Installed" filter). | **KEEP** (harmless). | MS-FOD |
| `App.StepsRecorder` | Steps Recorder (MS-FOD). | Schneegans removes it. | Low. Support staff sometimes ask for PSR recordings. | **KEEP**. | MS-FOD, SCH |
| `Media.WindowsMediaPlayer` | Legacy WMP. Media Foundation/"Media Features" stay installed. | NTLite: WMP isn't used in-game. "Some games rely on WMP's bundled codecs"/ActiveX. Keep Media Features (NTL-WMP). Games use WMV, Media Foundation and the WMP control (WALB). | Low. A few old games that embed the WMP control lose cutscenes. Re-addable in Optional features. | **KEEP** (document the re-add). Never touch `MediaPlayback`. | NTL-WMP, WALB, SCH |
| `Microsoft.Windows.PowerShell.ISE` | ISE editor (MS-FOD). | Schneegans removes it. | None. | **KEEP**. | MS-FOD, SCH |
| `App.Support.QuickAssist` | Quick Assist became a Store app in build 22572. The capability "is no longer available" (MS-FOD). | — | **NO-OP** (the Store app is removed by the appx loop). | **KEEP** (harmless) or drop from the list. | MS-FOD |
| `Print.Fax.Scan` | "After Windows 11, version 22H2, Windows Fax and Scan is not preinstalled" (MS-FOD). | — | **NO-OP**. | **KEEP** (harmless). | MS-FOD |
| `Language.Handwriting` | Pen handwriting recognition. | Schneegans offers it as "Handwriting (all languages)". | 2-in-1/pen users lose handwriting input. | **KEEP** for desktop. Mention it in the README. | SCH |
| `Language.OCR` | Windows OCR language data. "Text Extractor can only recognize languages that have the OCR language pack installed" (MS-PT-TE). | PowerToys issue: Text Extractor dead after a reset, maintainer asks for the `Language.OCR*` state (PT-ISSUE). | Breaks the `Windows.Media.Ocr` API for OCR tools (PowerToys, translators, accessibility). Tiny size gain. | **CHANGE**: remove `'Language.OCR'` from `$capPrefixes`. | MS-PT-TE, PT-ISSUE |
| `Hello.Face` | Windows Hello face recognition. | Schneegans makes it an opt-in ("Facial recognition (Windows Hello)"). NTLite threads: removed Hello components break face (and once fingerprint) sign-in. The fix is to re-add the Optional feature (NTL-HELLO, search snippets). | **Breaks Hello face sign-in on IR-camera laptops**. Recall/ESS depend on Hello (MS-RECALL). | **CHANGE**: remove `'Hello.Face'` from the default list (make it opt-in). | NTL-HELLO, SCH, MS-RECALL |
| `Microsoft.Wallpapers.Extended` | Extra theme assets, **0.1 KB** (MS-FOD). | tiny11 "legacy-capabilities". | No benefit. Microsoft says don't remove it. | **REMOVE** from the list (no effect). | MS-FOD |
| Experimental: `Language.Speech`, `Language.TextToSpeech` | Speech recognition/TTS voices. | Schneegans offers "Speech (all languages)". | Narrator, voice typing and accessibility break. Xbox speech/TTS overlays lose voices. For a sold product this is an accessibility risk. | **KEEP experimental-only**, with a warning. | SCH |
| Experimental: `OpenSSH.Client`, `Print.Management.Console` | CLI ssh, print MMC (MS-FOD). | Schneegans offers OpenSSH removal. | Low. | **KEEP** (experimental). | MS-FOD, SCH |
| Experimental: `Microsoft.Windows.MSPaint` | Classic Paint FOD, Windows 10 2004 only. Not available where the Paint app is preinstalled (MS-FOD). | — | **NO-OP** on Windows 11. | **REMOVE** from the list. | MS-FOD |
| Never removed: `DirectX.Configuration.Database`, `OneCoreUAP.OneSync`, Notepad, NIC drivers | DX DB configures multi-GPU/eGPU games (MS-FOD). | — | — | **KEEP** (correct). | MS-FOD |

## F. Optional-feature disables (builder)

| Feature | What it does | What people say | Risk | Verdict | Sources |
|---|---|---|---|---|---|
| `Recall` | Microsoft documents `Disable-WindowsOptionalFeature -FeatureName "Recall"` (MS-RECALL). | Removing (not disabling) Recall broke the new Explorer in Oct 2024 (NBC-RECALL, IFS-RECALL). Schneegans removes it on 24H2. | Lex only *disables* it (no `-Remove`). Low risk. | **KEEP**. Verify Explorer tabs on the test VM. | MS-RECALL, NBC-RECALL, IFS-RECALL, SCH |
| `MicrosoftWindowsPowerShellV2Root/V2` | PS 2.0, removed from 24H2+ images in Aug 2025 (prior research). | Schneegans offers it. | **NO-OP** on current ISOs. | **KEEP** (harmless). | SCH |
| `WorkFolders-Client`, `Printing-XPSServices-Features` | Work Folders, XPS Document Writer. | — | Low. | **KEEP**. | — |
| Experimental `Printing-PrintToPDFServices-Features` | "Microsoft Print to PDF". | — | Customers lose PDF printing (receipts, tickets), for no performance gain. | **CHANGE**: keep Print to PDF even in Experimental. | — |
| Experimental `SmbDirect`, `MSRDC-Infrastructure` | SMB over RDMA, Remote Differential Compression API. | — | Low. | **KEEP** (experimental). | — |
| Never disabled: Hyper-V, VirtualMachinePlatform, HypervisorPlatform, Containers | Needed for VBS/HVCI (FACEIT, Vanguard). | NTLite gaming builds broke when these were removed (prior research). | — | **KEEP** (correct). | prior research |

## G. Provisioned-app keep list (builder)

| Item | Assessment | Risk | Verdict | Sources |
|---|---|---|---|---|
| Store, StorePurchaseApp, DesktopAppInstaller (winget) | Required for Store purchases and Gaming Services install. | — | **KEEP** | SCH Bloatware.json |
| GamingApp, XboxGamingOverlay, XboxGameOverlay, XboxIdentityProvider, XboxSpeechToTextOverlay, Xbox.TCUI, GamingServices | The Xbox stack. **tiny11 removes `Microsoft.GamingApp`** (T11 `$packagePrefixes`). Lex is right to keep it. Schneegans groups these as "Xbox Apps". | — | **KEEP** | T11, SCH |
| SecHealthUI | The Windows Security UI, where players toggle Memory Integrity for Vanguard/FACEIT. | — | **KEEP** | — |
| Notepad, Calculator, Terminal, Photos, Paint, ScreenSketch, ZuneMusic, GetHelp, AppCompatEnhancements, Edge.Stable, DolbyAudioExtensions, codec extensions | Basic utilities and codecs. Win11Debloat rates GetHelp "unsafe" to remove (prior research). | — | **KEEP** | SCH, W11D |
| `MicrosoftWindows.Client.CBS/Core/FileExp` + prefix `MicrosoftWindows.Client.` | These are system apps, never provisioned, so the entries are harmless. WebExperience is force-removed. | — | **KEEP** | prior research |
| Frameworks prefixes (VCLibs, UI.Xaml, NET.Native, WindowsAppRuntime, Services.Store, Winget) | Required by Store/Xbox apps. | Windows App SDK runtime packages named `MicrosoftCorporationII.WinAppRuntime.*`/`Microsoft.WinAppRuntime.DDLM.*` do not match `Microsoft.WindowsAppRuntime`. If an ISO provisions them, they are removed and Store re-downloads them. | **CHANGE** (precautionary, unverified): add prefixes `'MicrosoftCorporationII.WinAppRuntime'`, `'Microsoft.WinAppRuntime'`. On a localized ISO, check whether `Microsoft.LanguageExperiencePack*` is provisioned. If it is, keep it. | — |
| forceRemove `MicrosoftWindows.Client.WebExperience` | Widgets, plus the Dsh policy. | — | **KEEP** | MS-NI |
| Removed by the loop: Copilot, Outlook, MSTeams, BingSearch, YourPhone, CrossDevice, DevHome, Clipchamp, Todos, OfficeHub, Edge.GameAssist… | Fine. Edge Game Assist (Game Bar browser overlay) is gaming-adjacent. Some buyers may want it from the Store. | Low | **KEEP** | SCH Bloatware.json |

## H. autounattend.xml (builder)

| Setting | What it does | What people say | Risk | Verdict | Sources |
|---|---|---|---|---|---|
| windowsPE `UserData/AcceptEula=true`, oobe `HideEULAPage=true` | Skips the EULA pages. | Standard in Rufus/Schneegans. | None. | **KEEP** | RUFUS, SCH |
| **No `<ProductKey>`** with a single-edition install.wim | Setup asks for a key, or uses the firmware (MSDM) key. "An answer file takes precedence over [EI.cfg and PID.txt]" (MS-EICFG). | NTLite: "No images are available" when the key type matches none of the kept editions. A blank key fixed it (NTL-NOIMG). Schneegans offers "firmware key" mode (`WillShowUI=Never`, no key) or a generic edition key with `OnError` (SCH ProductKey.cs). | **Activation:** Pro on a Home-licensed laptop is unactivated. **OOBE:** possible "No images available" or a key prompt. | **CHANGE**: detect the firmware licence on the host and default `-Edition` to it. Warn if it differs. Optionally write `<ProductKey><Key>{generic key for edition}</Key><WillShowUI>OnError</WillShowUI></ProductKey>`. | MS-EICFG, SCH, NTL-NOIMG |
| `HideOnlineAccountScreens=true` | "Hides the sign-in page during OOBE". Microsoft frames it as an enterprise setting (MS-HOAS). | Rufus adds it only for silent installs. It is unreliable alone on 25H2+ (NTL-NRO, THR). | OOBE: without `-LocalUser`, an online 25H2/26H2 install may still force an MSA. | **KEEP**, but have the builder prompt for a local user name instead of leaving it optional. | MS-HOAS, RUFUS, NTL-NRO, THR |
| `ProtectYourPC=3` | "Turns off Express settings". Without a value the "Get going fast" page opens (MS-PYP). | Rufus: "really only about data collection". | None. | **KEEP** | MS-PYP, RUFUS |
| `UserAccounts/LocalAccounts` (Administrators) | Creates the local admin, which skips the MSA page even online (MS-LA). | Rufus: "If we create a local account in unattend.xml ... skip MSA even if the network is connected" (RUFUS). | Account must be in Administrators so FirstLogonCommands run elevated (MS-FLC). Lex does this. | **KEEP** | MS-LA, MS-FLC, RUFUS |
| Blank password when `-LocalPassword` is omitted | An empty obscured password (`Base64("Password")`). | Rufus does the same, then runs `net user "<name>" /logonpasswordchg:yes` (and maxpwage unlimited) (RUFUS). | **Customer data:** a passwordless admin forever. | **CHANGE**: add `net user "<name>" /logonpasswordchg:yes` to LexOS-FirstLogon.cmd when no password was given. | RUFUS |
| `AutoLogon` `LogonCount=1` | One automatic logon to run FirstBoot. Microsoft known issue: Windows adds 1 to LogonCount. Workaround: `AutoLogonCount=0` via FirstLogonCommands (MS-LC). | Schneegans resets AutoLogonCount the same way. | Without the reset there would be a second auto-logon. FirstBoot handles it. | **KEEP** | MS-LC, SCH |
| `FirstLogonCommands` (one SynchronousCommand) | Runs elevated for admins. Commands "are now started at the same time", so a single wrapper is right (MS-FLC). | Rufus: multiple FirstLogonCommands sections break setup. | None. | **KEEP** | MS-FLC, RUFUS |
| `processorArchitecture` from the image, ISO-root `autounattend.xml`, Panther cleanup at first boot | Correct per prior research (Windows Setup search order; cached answer-file deletion). | — | — | **KEEP** | prior research |

## I. FirstBoot.ps1 values

| Setting | What it does | What people say | Risk | Verdict | Sources |
|---|---|---|---|---|---|
| `Winlogon\AutoLogonCount=0`, `AutoAdminLogon="0"`, delete `DefaultPassword`, delete Panther unattend*.xml | Ends autologon and removes the cached password. This matches Microsoft's documented LogonCount workaround (MS-LC). | Schneegans does the same. | None. | **KEEP** | MS-LC, SCH |
| `HKCU\Control Panel\Desktop\Wallpaper/WallpaperStyle=10/TileWallpaper=0` + `SystemParametersInfo(SPI_SETDESKWALLPAPER, SPIF_UPDATEINIFILE|SPIF_SENDCHANGE)` | Per-user wallpaper, Fill. | This is Schneegans' method (SetWallpaper.ps1). | None. First user only (see B). | **KEEP** | SCH |
| `HKLM\...\PersonalizationCSP\LockScreenImagePath/Url/Status=1` | MDM Personalization CSP. "Supported in Windows Enterprise and Education SKUs. It works in Windows Professional only when SetEduPolicies..." "Setting these policies also prevents the user from changing the image." `LockScreenImageStatus` is a read-only status node (MS-PCSP). | Works on Pro in practice. It locks the Lock-screen settings until the key is deleted. Home does not honour it (NTL-LOCK). Microsoft Q&A: unsupported on Pro (MSQA-LOCK). Schneegans writes only `LockScreenImagePath`. | Customer cannot change their lock screen. NO-OP on Home. | **CHANGE**: replace with per-user `[Windows.System.UserProfile.LockScreen]::SetImageFileAsync(<StorageFile>)` from 64-bit PowerShell (MS-LSAPI: not supported from x86 console on x64). If the CSP is kept, write only `LockScreenImagePath` and fix the comment. | MS-PCSP, NTL-LOCK, MSQA-LOCK, MS-LSAPI, SCH |
| `Personalize\AppsUseLightTheme=0, SystemUsesLightTheme=0, ColorPrevalence=0` | Dark mode. No accent on Start/taskbar. | Schneegans SetColorTheme.ps1 and Win11Debloat Enable_Dark_Mode.reg use the same values. | None. | **KEEP** | SCH, W11D |
| `DWM\AccentColor=$abgr` | Accent in 0xAABBGGRR. The byte order in the code (R,G,B,FF little-endian) is correct. | Schneegans uses the same packing. | None. | **KEEP** | SCH |
| `DWM\ColorizationAfterglow=$abgr` | DWM colorization colours are **0xAARRGGBB** (MS-DWMCOLOR). Writing the ABGR value gives 0xFFFFE500, an amber glow. | Schneegans does not write it. The NTLite accent recipe writes Afterglow/ColorizationColor separately (NTL-ACCENT). | Cosmetic mismatch; Windows can rewrite it. | **CHANGE**: delete the line, or write ARGB `0xC400E5FF` (and `ColorizationColor` with the same value). | MS-DWMCOLOR, NTL-ACCENT, SCH |
| `DWM\ColorPrevalence=0` | No accent on title bars. | Schneegans writes it per user. | None. | **KEEP** | SCH |
| `Explorer\Accent\AccentColorMenu, StartColorMenu = $abgr` | Accent for menus/Start. Without `AccentPalette`, Windows can recompute it, revert it, or override it for contrast (NTL-ACCENT, MSQA-ACCENT). | Schneegans also patches `AccentPalette` bytes 20–23 with the accent, then restarts Explorer (SCH SetColorTheme.ps1). | Accent may silently revert to blue. | **CHANGE**: also write `AccentPalette` (REG_BINARY, 32 bytes). Easiest is to read the existing palette and patch index 20–23 with R,G,B,0xFF as Schneegans does, or generate 8 shades. Keep the reboot that already follows. | SCH, NTL-ACCENT, MSQA-ACCENT |
| `Search\SearchboxTaskbarMode=0` | Hides taskbar search (per-user: 0 hide, 1 icon, 2 box, 3 icon+label) (W11D). Not UCPD-protected. UCPD covers TaskbarDa/feeds/UserChoice only (NTL-UCPD, BN-UCPD). | Schneegans sets it per user at first logon. | None. The policy alternative `ConfigureSearchOnTaskbarMode` would lock it (MS-SRCH), so per-user is better. | **KEEP** | W11D, SCH, NTL-UCPD, BN-UCPD, MS-SRCH |
| `Explorer\Advanced\ShowTaskViewButton=0` | Hides Task View. | Schneegans and Win11Debloat use it. | None. | **KEEP** | SCH, W11D |
| `Explorer\Advanced\TaskbarMn=0` | Hid the 22H2 Chat button. | Chat was replaced by a pinned Teams app in 23H2 (WIB-23481). | **NO-OP** on 24H2+. | **REMOVE** | WIB-23481, W11D |
| `Explorer\Advanced\HideFileExt=0` | Shows file extensions (a safety plus against `invoice.pdf.exe`). | Schneegans and Win11Debloat use it. | None. | **KEEP** | SCH, W11D |
| `Explorer\Advanced\LaunchTo=1` | Explorer opens "This PC" (2 Home, 3 Downloads, 4 OneDrive) (W11D). | Schneegans uses it. | None. | **KEEP** | W11D, SCH |

Out of scope but noticed: FirstBoot runs `net accounts /maxpwage:unlimited` for every account (Rufus does the same). This is fine for consumers.

---

## Exact change list

1. Delete `Set-OfflineRegSafe ...Communications ConfigureChatAutoInstall`.
2. Delete `...Windows Chat ChatIcon 3`.
3. Delete the HKLM `...WindowsCopilot TurnOffWindowsCopilot` (keep the LEX_DEFAULT one).
4. Delete `...PushToInstall DisablePushToInstall 1`.
5. Delete `...Microsoft\Teams DisableInstallation 1`.
6. Delete `...Windows Mail PreventRun 1`.
7. Delete `...Microsoft\Edge HideFirstRunExperience 1`.
8. Delete `...Windows\OneDrive DisableFileSyncNGSC 1` (or put it behind a new opt-in switch).
9. Change `...DataCollection AllowTelemetry` from `0` to `1`.
10. Delete LEX_DEFAULT `Explorer\Advanced ShowCopilotButton`.
11. OEMInformation: delete `Model` and `Logo` (and the oemlogo.bmp copy). Make `Manufacturer` conditional on `-SupportUrl`.
12. `-DisableDefender`: delete the four `Policies\Microsoft\Windows Defender*` values. Keep the service `Start=4` loop and print a security warning.
13. `$capPrefixes`: remove `'Language.OCR'`, `'Hello.Face'`, `'Microsoft.Wallpapers.Extended'`. In the Experimental list, remove `'Microsoft.Windows.MSPaint'`.
14. Experimental `$features`: remove `'Printing-PrintToPDFServices-Features'`.
15. `$keepPrefixes`: add `'MicrosoftCorporationII.WinAppRuntime'`, `'Microsoft.WinAppRuntime'` (precautionary).
16. autounattend: choose the edition from the firmware licence (or warn). Optionally add the generic install key with `WillShowUI=OnError`. If `-LocalUser` is given with no password, add `net user "<name>" /logonpasswordchg:yes` to LexOS-FirstLogon.cmd.
17. Add a LEX_DEFAULT `Software\Microsoft\Windows\CurrentVersion\RunOnce` per-user look script, so second and later accounts get the wallpaper, dark mode, accent and lock screen.
18. FirstBoot: replace the PersonalizationCSP block with `LockScreen.SetImageFileAsync`. Delete the `ColorizationAfterglow` line (or write ARGB `0xC400E5FF`). Write `Explorer\Accent\AccentPalette`. Delete `TaskbarMn`.

Keep and flag as NO-OP on Home/Pro (harmless; effective on Education): `DisableWindowsConsumerFeatures`, `DisableCloudOptimizedContent`, `DisableConsumerAccountStateContent`, `DisableWindowsSpotlightFeatures`. Also harmless NO-OPs on current ISOs: `WordPad`, `QuickAssist`, `Print.Fax.Scan` capabilities, and the `PowerShellV2` features.

---

## Source keys (full URLs in C-sources.txt)

| Key | URL |
|---|---|
| MS-EXP | learn.microsoft.com/…/mdm/policy-csp-experience |
| MS-AI | learn.microsoft.com/…/mdm/policy-csp-windowsai |
| MS-SYS | learn.microsoft.com/…/mdm/policy-csp-system |
| MS-DIAG | learn.microsoft.com/…/privacy/configure-windows-diagnostic-data-in-your-organization |
| MS-SRCH | learn.microsoft.com/…/mdm/policy-csp-search |
| MS-NI | learn.microsoft.com/…/mdm/policy-csp-newsandinterests |
| MS-PRIV | learn.microsoft.com/…/mdm/policy-csp-privacy |
| MS-WEXP | learn.microsoft.com/…/mdm/policy-csp-admx-windowsexplorer |
| MS-P2I | learn.microsoft.com/…/mdm/policy-csp-admx-pushtoinstall |
| MS-PUSH-SUP | support.microsoft.com/…/trouble-pushing-an-app-or-game-to-a-device |
| WL-P2I | windowslatest.com/2018/08/01/microsoft-launches-push-to-install… |
| MS-EDGE | learn.microsoft.com/…/microsoft-edge-browser-policies/hidefirstrunexperience |
| WOS-EDGE | woshub.com/hide-first-run-experience-edge/ |
| MSQA-EDGE | learn.microsoft.com/en-us/answers/questions/5863774/… |
| CIS-OD | tenable.com CIS Windows 11 Stand-alone 18.10.50.1 |
| MS-BL | learn.microsoft.com/…/data-protection/bitlocker/ |
| MS-PDE | learn.microsoft.com/…/unattend/microsoft-windows-securestartup-filterdriver-preventdeviceencryption |
| MS-HOAS / MS-PYP / MS-LC / MS-FLC / MS-LA | learn.microsoft.com unattend pages: HideOnlineAccountScreens, ProtectYourPC, AutoLogon-LogonCount, FirstLogonCommands, LocalAccounts |
| MS-EICFG | learn.microsoft.com/…/windows-setup-edition-configuration-and-product-id-files--eicfg-and-pidtxt |
| NTL-NRO | ntlite.com/community/threads/windows-11-25h2-bypassnro-not-working-uup-dump.5753/ |
| NTL-NOIMG | ntlite.com/community/threads/no-images-are-available-w11-25h2.5764/ |
| THR | thurrott.com/…/tip-install-windows-11-version-25h2-with-a-local-account |
| MS-DISM-RS / MS-RS-BLOG / WINAERO-RS | DISM storage-reserve doc; techcommunity "Managing reserved storage"; winaero disable-reserved-storage |
| MS-CHAT / WIB-23481 / APARKER / OOF | Managing the Teams Chat icon (MS Learn); Insider build 23481 blog; aaronparker/defaults release note; oofhours "getting rid of Teams consumer revisited" |
| MS-TEAMS-O365 / MS-TEAMS-TS | Deploy Teams with Microsoft 365 Apps; Resolve new Teams installation issues |
| MS-OUTLOOK / MS-VISTA-MAIL / STIG-MAIL | Control installing new Outlook; Windows Mail in Vista (archived); DISA STIG Vista Windows Mail |
| MS-TP / MS-DAS / TC-TP | Tamper protection overview; DisableAntiSpyware unattend page; techcommunity tamper thread |
| MS-OEM / MS-OEMLOGO / WINAERO-OEM / MSQA-OEM | OEMInformation + Logo unattend pages; winaero add OEM info; MS Q&A 2225531 |
| MSQA-NTUSER / TC-WALL | MS Q&A 2223729; techcommunity default-profile background |
| MS-PCSP / NTL-LOCK / MSQA-LOCK / MS-LSAPI | Personalization CSP; ntlite lock screen thread; MS Q&A 1390256; LockScreen.SetImageFileAsync |
| MS-DWMCOLOR / MSQA-ACCENT / NTL-ACCENT | DwmGetColorizationColor; MS Q&A 2045412; ntlite accent thread 4256 |
| NTL-UCPD / BN-UCPD | ntlite TaskbarDa access denied thread 4852; binary.ninja UCPD dynamic rules |
| MS-FOD | learn.microsoft.com/…/features-on-demand-non-language-fod |
| NTL-HELLO | ntlite thread 5811 (Windows Hello camera) |
| NTL-WMP / WALB | ntlite WMP gaming thread; walbourn "who moved my Windows Media cheese" |
| MS-PT-TE / PT-ISSUE | PowerToys Text Extractor doc; PowerToys issue 33242 |
| MS-RECALL / NBC-RECALL / IFS-RECALL | Manage Recall; notebookcheck; itsfoss |
| MS-26H2 | techcommunity "An IT pro's guide to Windows 11, version 26H2" |
| T11 | github.com/ntdevlabs/tiny11builder winui-preview tiny11maker.ps1 |
| SCH / SCH-SITE | github.com/cschneegans/unattend-generator (clone); schneegans.de/windows/unattend-generator/ |
| W11D | github.com/Raphire/Win11Debloat Regfiles |
| RUFUS | github.com/pbatard/rufus src/wue.c |
| REVI | github.com/meetrevision/playbook |
| ATLAS | github.com/Atlas-OS/Atlas |
