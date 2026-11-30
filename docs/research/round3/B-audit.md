# Lex OS registry/setting audit B: privacy, services, tasks, debloat, storage, security, network

Scope: 25 tweaks from `src/Tweaks.ps1` (telemetry-min through device-power-saving-off), checked value by value.
Sources: `[n]` = numbered URL in `B-sources.txt` (93 opened in this pass). `R1-n` / `R2-X` = earlier reports in `docs/research/` (round 1 file n, round 2 file X). Those were not re-fetched; this pass builds on them.

Verdict key: **KEEP** = as is. **CHANGE** = exact new value or condition. **MOVE** = different preset. **REMOVE** = drop the entry.
Default rule applied: if there's no benefit evidence and any risk, the verdict is REMOVE or Experimental. A setting that's already the Windows default is a **no-op** and gets REMOVE, because a sold product shouldn't list changes that do nothing.

Edition note: Microsoft's Policy CSP tables only list Pro/Enterprise/Education/IoT. They never list Home, so the docs don't say whether Home reads a policy. Below, "Ent/Edu only" means Microsoft explicitly marks Pro as unsupported.

## Headline findings

1. **About 20 service entries are no-ops.** Windows 11 already sets those services to Manual (Fax, WerSvc, WMPNetworkSvc, diagnosticshub, dmwappushservice, SEMgrSvc, WalletService, PhoneSvc, MessagingService, WdiServiceHost, WdiSystemHost, diagsvc, TroubleshootingSvc, InventorySvc, edgeupdatem, MicrosoftEdgeElevationService) [35][32][19]. Several of the rest are trigger-start services that only run on demand anyway (StiSvc, lfsvc, wisvc), so disabling them breaks scanners, auto time zone and Find My Device and gains nothing. winutil has cut its own services list down to five [20].
2. **`maintenance-no-wake` does nothing.** In the ADMX, `WakeUp=0` means policy *Disabled*, and Disabled is defined as "the wake setting as specified in … Automatic Maintenance Control Panel will apply" [51]. The value that actually stops the wake is the Control Panel one.
3. **`background-apps-off` breaks Store and Game Pass games when you alt-tab.** Sea of Thieves' own support article blames "Copperbeard" disconnects on background permission being denied [41]. The Atlas docs warn about the same game and about Phone Link [34]. Lex also keeps Phone Link installed while denying it background access.
4. **`ntfs-lean` changes nothing measurable.** Since 2004, Windows 11 already turns off last-access updates on the boot volume (system-managed) [27]. Disabling 8.3 names only helps folders with huge file counts on file servers [79], and it breaks some legacy installers and build tools [80][81].
5. **`defender-game-exclusions` goes against Microsoft's exclusion guidance.** Microsoft says not to exclude "program folders for installed apps" such as `C:\Program Files\<app>` [11]. Lex excludes Epic, EA and Battle.net under Program Files, plus Steam libraries. No controlled benchmark shows a gain [55][54]. The shader-cache exclusions are lower risk.
6. **`defender-realtime-off` has no FPS evidence.** In a vendor-commissioned test, Defender showed no FPS drop in 4 of 5 games [83]. The measured hits come from full scans, not real-time protection [82].
7. **`sysmain-off` showed no gain on a 16 GB PC** [39], and Microsoft's IoT services guidance says "Don't disable" [32].
8. **`debloat` removes Get Help.** Win11Debloat marks `Microsoft.GetHelp` as **unsafe** ("Required for some Windows 11 Troubleshooters") and doesn't remove it by default [58][60].
9. **Policies that Microsoft says Home/Pro ignore or that are deprecated:** `AllowTelemetry=0` is treated as 1 (Required) everywhere except Enterprise/Education/Server [1][7]. `DisableWindowsConsumerFeatures` is Ent/Edu only [2]. `TurnOffWindowsCopilot` is deprecated and doesn't cover the new Copilot app [4][93].
10. **`spectre-off` only matters on Intel CPUs that need KVA shadowing (pre-2019).** On modern Intel the Meltdown half is a no-op: InSpectre can't toggle it on Core Ultra [65][64]. The remaining Spectre v2 cost is small on eIBRS parts.

---

## telemetry-min (Basic)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `DataCollection\AllowTelemetry=0` | Diagnostic data level. 0 (Off/Security) is honoured **only on Enterprise/Education/Server**. Elsewhere 0 is treated as 1 (Required), which also greys out the "Optional" toggle. CSP lists Pro (enforces Required). | Universal in winutil, Win11Debloat, Atlas [20][75]. PC-Tuning notes 0 only works on Ent/Edu/Server [22]. tiny11 writes 1 (R1-3). | None for performance | None. On Ent/Edu, 0 loses WU failure telemetry [7]. | **KEEP**, but fix the Notes: on Home/Pro this means "Required only", not off | [1][7][20][22][75] |
| `DoNotShowFeedbackNotifications=1` | Hides Feedback Hub prompts. CSP Pro/Ent/Edu. | Standard | n/a | None | **KEEP** | [2] |
| `LimitDiagnosticLogCollection=1` | Stops diagnostic log upload. Only matters when *optional* data is on. | Standard | n/a | None. Redundant while the AllowTelemetry policy locks the level to Required. | **KEEP** (harmless; redundant) | [1][7] |
| `LimitDumpCollection=1` | Only kernel mini and user triage dumps are sent. Only matters with optional data. | Standard | n/a | None | **KEEP** (harmless; redundant) | [1][7] |
| `Windows Error Reporting\Disabled=1` | Turns WER reporting off (0 enabled / 1 disabled). Atlas uses this policy instead of disabling the service. | Microsoft's server guidance says don't disable WerSvc, so the policy is the cleaner route (R1-1). | n/a | Game crashes are no longer reported to Microsoft or ISVs through WER. Most games have their own crash reporters. | **KEEP** | [90][19][32] |
| Service `DiagTrack` → Disabled | Connected User Experiences and Telemetry. Default Automatic. | Microsoft's IoT guidance: "OK to disable". winutil and Win11Debloat disable it. No Store or Xbox breakage found (R1-2). | None for performance | Low | **KEEP** | [32][35][20][75] |
| Service `dmwappushservice` → Manual | WAP push routing (MDM). Default is **already Manual (Trigger)**. | Microsoft: "No guidance" | n/a | None | **REMOVE** (no-op) | [35][32] |

## ads-off (Basic)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `AdvertisingInfo\Enabled=0` (HKCU) | Settings toggle "Let apps show personalised ads" (advertising ID) | Win11Debloat and winutil both set it [75][20] | n/a | None | **KEEP** | [75][20] |
| `CDM\SilentInstalledAppsEnabled=0` | Stops promoted Store apps installing silently. This is the important one. | Win11Debloat default [76] | Dedoimedo reports apps coming back after a reset without the related values [77] | None | **KEEP** | [76][77] |
| `SystemPaneSuggestionsEnabled=0`, `SoftLandingEnabled=0`, `SubscribedContent-338388/338389/353694/353696Enabled=0` | Start and Settings suggestions, tips | Same values in Win11Debloat's suggestions .reg (it also sets 310093, 338393, 353698) [76] | n/a | None | **KEEP** | [76] |
| `ContentDeliveryAllowed=0` | Master switch for Content Delivery Manager. Also stops **Windows Spotlight** wallpapers on the lock screen and desktop. | Win11Debloat does *not* set it [76]. Repair guides for broken Spotlight tell users to set these CDM values back to 1, which suggests debloaters cause the problem (search lead). | n/a | Users who like Spotlight lose it with no explanation | **REMOVE** (the individual toggles above already stop the ads), or move to Extreme with a note | [76] |
| `OemPreInstalledAppsEnabled=0`, `PreInstalledAppsEnabled=0` | Stops OEM and promoted app provisioning for the user | Common in debloat lists | n/a | None | **KEEP** | [76] |
| `CloudContent\DisableWindowsConsumerFeatures=1` (HKLM policy) | "Turn off Microsoft consumer experiences". **CSP: Pro unsupported, Ent/Edu only.** | Widely used anyway; reports on whether Pro honours it are mixed [77][78] | n/a | None | **KEEP**, but say in the Notes that it's officially Ent/Edu only and Home/Pro rely on the HKCU values | [2][20][77][78] |

## widgets-copilot-off (Basic)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `Dsh\AllowNewsAndInterests=0` | Widgets policy. CSP Pro/Ent/Edu, Win11 21H2+. | Atlas default, Win11Debloat default [34][59] | Widgets WebView processes idle in the background | None. Store/Xbox don't depend on Widgets. | **KEEP** | [45][34][59] |
| `HKCU Policies\WindowsCopilot\TurnOffWindowsCopilot=1` | **Deprecated.** "Isn't for the new Copilot experience" (the standalone app). It does still block the Copilot install during upgrades from an image that had the old pane. | Microsoft says it plans to remove the old policies [93] | n/a | None | **KEEP** (harmless), but drop the "Copilot off" claim. The app removal in `debloat` is what actually does it. | [4][93] |
| `HKCU Policies\Explorer\DisableSearchBoxSuggestions=1` | Removes web/Bing results from Start search. Side effect: also removes **File Explorer search-box suggestions and recent searches**. | Win11Debloat uses the same value [74]. Microsoft Q&A users report the Explorer side effect. Atlas warns web search has a display problem when indexing is off. | n/a | Cosmetic. Local search still works. | **KEEP**; add the Explorer side effect to the Notes | [26][74][34][49] |

## activity-history-off (Basic)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `System\PublishUserActivities=0` | Apps and the OS can't publish user activities (local history). CSP Pro+. | winutil, Win11Debloat [20][75] | Timeline is gone in Win11, so the benefit is privacy only | Low. winutil's *EnableActivityFeed=0* broke clipboard history [36]. Lex doesn't set that value, which is correct. | **KEEP** | [3][89][20][36] |
| `System\UploadUserActivities=0` | Activities aren't uploaded | Same | n/a | None | **KEEP** | [3] |

## wu-no-drivers (Performance)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `WindowsUpdate\ExcludeWUDriversInQualityUpdate=1` | WU stops offering any Driver-classification update. CSP Pro/Ent/Edu; Home not listed (community says the registry value works on Home). | Atlas asks during install ("Install drivers myself") rather than defaulting [34] | Real GPU-driver-overwrite reports exist (R1) | Bluetooth, Wi-Fi, chipset and Xbox-peripheral fixes stop arriving from WU | **KEEP** (the Condition that waits for a real GPU driver is good) | [5][34] |
| `DriverSearching\SearchOrderConfig=0` | Device-install driver search: 0 = never, 1 = always (default), and "only if needed" = search WU only when no driver is present locally. | Atlas "Disable Drivers from Windows Update.reg" [34] | n/a | **A newly plugged device (Xbox wireless adapter, headset, controller) gets no driver at all** | **CHANGE** to the "only if needed" option (the Win7-era value 2; confirm it on a test PC). New devices still get drivers; the GPU driver already installed is never replaced. | [44][34] |
| `Device Metadata\PreventDeviceMetadataFromNetwork=1` | Stops metadata downloads and auto-installed companion apps | winutil has the same tweak and describes companion-app installs (e.g. monitor ads) [20] | n/a | Device icons may be generic | **KEEP** | [20][46] |

## background-apps-off (Performance)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `AppPrivacy\LetAppsRunInBackground=2` | Force deny for every packaged (Store/UWP) app. CSP Pro+. Microsoft warns that messaging/mail/voicemail notifications stop. | Atlas does this by default but tells users to re-enable it for **Sea of Thieves** and Phone Link [34]. winutil uses the per-user GlobalUserDisabled instead [20]. PC-Tuning sets it via policy [22]. | No performance measurement anywhere | **Store and Game Pass games are UWP packages that aren't on the allow-list.** Sea of Thieves: alt-tab, then "Copperbeard" disconnect [41]. Lex keeps Phone Link but this breaks it. Older Win10 versions saw Start search break with background apps off (search lead). | **MOVE → Experimental** (opt-in). Never default for a gaming product. | [3][41][34][43][22][20] |
| `…_ForceAllowTheseApps` (MultiString): GamingApp, XboxGamingOverlay, XboxIdentityProvider, Xbox.TCUI, WindowsStore, StorePurchaseApp, GamingServices, XboxGameOverlay, DesktopAppInstaller, XboxSpeechToTextOverlay | Per-app override. CSP format is a list "Delimiter: `;`". The registry type isn't stated in the docs (the ADMX mirror only shows the path) [42]. | n/a | The list is correct for Xbox/Store infrastructure | **Can't contain games** (their PFNs aren't known in advance). Missing Phone Link (`Microsoft.YourPhone`) and Windows Security. | If kept as Experimental: **CHANGE** to add `Microsoft.YourPhone_8wekyb3d8bbwe` and `Microsoft.SecHealthUI_8wekyb3d8bbwe`, plus every installed package under the Gaming Services `XboxGames` root. Verify REG_MULTI_SZ against `gpedit` output on a Pro test box. | [3][42] |

## services-trim (Performance)

Windows 11 default start types come from [35], and match Microsoft's own tables [32][19].

| Service → Lex | Default | What it does | What people say | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| MapsBroker → Manual | Automatic (Delayed) | Offline maps broker | Microsoft: OK to disable. winutil sets Manual. | None | **KEEP** | [32][35][20] |
| RetailDemo → Disabled | Manual | Retail demo mode | Microsoft: OK to disable | None | **KEEP** | [32][35] |
| Fax → Manual | **Manual** | Fax (optional feature) | n/a | None | **REMOVE** (no-op) | [35][32] |
| WerSvc → Manual | **Manual (Trigger)** | Error reporting | Microsoft: "Do not disable" / "Don't disable" | None | **REMOVE** (no-op; the WER policy in telemetry-min already covers it) | [19][32][35] |
| WMPNetworkSvc → Manual | **Manual** | WMP sharing | n/a | None | **REMOVE** (no-op) | [35][32] |
| diagnosticshub.standardcollector.service → Manual | **Manual** | ETW collector (VS diagnostics) | Microsoft: "Reconfiguring this service isn't recommended" | None | **REMOVE** (no-op) | [19][32][35] |
| PcaSvc → Manual | Automatic (Delayed, Trigger) | Program Compatibility Assistant | Microsoft: OK to disable | Low (old-game compatibility prompts). Triggers stay, so it still starts when needed. | **KEEP** | [19][32][35] |

## services-extreme (Extreme)

| Service → Lex | Default | What it does | What people say | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| WSearch → Disabled | Automatic (Delayed) | Search indexer | Microsoft: OK to disable. PC-Tuning disables it [22]. **Atlas defaults to "Minimal Search Indexing", not disabled** [34]. winutil makes it optional and warns that search becomes much slower [20]. | Start/Explorer/Settings search slow or incomplete; Outlook search breaks [40]. Atlas: web search display problem. | **MOVE → Experimental** (or replace with a reduced index scope like Atlas) | [32][22][34][20][40][91] |
| Spooler → Disabled | Automatic | Printing | Microsoft: OK to disable [32][19]. Atlas offers it opt-in only: "Printers, Microsoft Print to PDF … stop working" [34]. | Print to PDF and all printing gone; support tickets | **MOVE → opt-in** ("I never print") | [19][32][34] |
| PrintNotify → Disabled | Manual | Printer extensions | Microsoft: OK to disable | Same as Spooler | **MOVE** with Spooler | [19][32] |
| StiSvc → Disabled | **Manual (Trigger)** | WIA: scanners/cameras | Microsoft: OK to disable. Users report "PC won't receive images from scanner or camera" [33]. | Breaks scanners/webcam import. **Zero gain: it's trigger-start and idle.** | **REMOVE** | [19][32][33][35] |
| TrkWks → Disabled | Automatic | Distributed Link Tracking | Microsoft: OK to disable. R1 suggested dropping it (low impact). | Shortcut repair across volumes | **KEEP** (harmless) | [32][19] |
| lfsvc → Disabled | **Manual (Trigger)** | Geolocation | Microsoft: OK to disable. Auto time zone depends on location [31]. Atlas disables location as an explicit choice that also turns off Find My Device [34]. | Breaks auto time zone, Find My Device, weather. Zero gain (trigger-start). | **REMOVE** | [31][32][34][35] |
| wisvc → Disabled | Manual (Trigger) | Insider service | Microsoft: OK to disable | Insider enrolment fails. No gain. | **REMOVE** | [32][35] |
| SEMgrSvc / WalletService / PhoneSvc / MessagingService → Manual | **Manual (Trigger)** for all | NFC/Wallet/telephony/SMS | Microsoft: OK to disable | None | **REMOVE** (no-ops) | [35][32] |
| CDPSvc → Manual | Automatic (Delayed, Trigger) | Connected Devices Platform (Phone Link, Nearby Share, clipboard sync) | Microsoft: OK to disable. Community lists say it's needed for Night Light and the Settings home status; the privacy.sexy Night Light bug turned out to be a different cause [37]. | Low (triggers are kept) | **KEEP** | [32][35][37][30] |
| DPS → Manual | Automatic (no trigger) | Diagnostic Policy Service | **Microsoft: "Don't disable"**. Manual with no trigger means it never starts. | Troubleshooters/diagnostics dead. Third-party articles say DPS writes SRUM usage data (unconfirmed). | **REMOVE** | [32][19][35] |
| WdiServiceHost / WdiSystemHost → Manual | **Manual** | DPS hosts | Microsoft: "Don't disable" | None | **REMOVE** (no-ops) | [32][35] |
| diagsvc / TroubleshootingSvc → Manual | **Manual** | Troubleshooting | Microsoft: diagsvc "Don't disable" | None | **REMOVE** (no-ops) | [32][35] |
| InventorySvc → Manual | Starts on API call, stops after 5 minutes (on demand) | Schedules Appraiser runs | Microsoft Q&A: not the Appraiser itself; short-lived | None | **REMOVE** (no-op or near no-op) | [38] |
| edgeupdate → Manual | Automatic (Delayed, Trigger) | Edge **and WebView2** updater | **Microsoft: "Don't disable"** | WebView2 (used by the Store and Xbox app) can fall behind if the tasks fail. No gain: it's stopped when idle. | **REMOVE** | [32][35] |
| edgeupdatem / MicrosoftEdgeElevationService → Manual | **Manual** | Edge | n/a | None | **REMOVE** (no-ops) | [35] |

Net result: `services-extreme` shrinks to TrkWks + CDPSvc. Spooler/PrintNotify become an opt-in "no printing" switch, and WSearch moves to Experimental. Fold what's left into `services-trim` and delete `services-extreme`.

## sysmain-off (Extreme, ≥16 GB)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| SysMain → Disabled (Automatic by default) | Superfetch: preloads frequently used apps into the standby list | Microsoft IoT services guidance: **"Don't disable"** [32]. Microsoft soft-real-time guide disables it [29]. PC-Tuning: only if no HDD [22]. | Windows Latest: "little to no change" on a 16 GB PC. On a 4 GB VM, app launch went from 3.1 s to 8.5 s [39]. XDA reports no difference on a 64 GB system (cited in [39]). | Slower app launch on low RAM/HDD (already gated). No anti-cheat or Store impact. | **MOVE → Experimental** (no benefit evidence even at 16 GB+) | [32][29][22][39][35] |

## tasks-trim (Performance)

privacy.sexy tiers: "standard" = recommended; "strict" = more breakage risk [24].

| Task | What it does | What people say | Risk | Verdict | Sources |
|---|---|---|---|---|---|
| `…\Microsoft Compatibility Appraiser` | CompatTelRunner upgrade-compatibility scan | privacy.sexy standard. Classic high-CPU/disk complaint. | **A user's 24H2 upgrade was held for months until the task was re-enabled and run** (forum, search lead). Microsoft calls it "part of the Windows Update process" [57]. | **MOVE → Extreme**, and re-enable it before a feature update | [24][57][38] |
| `…\Microsoft Compatibility Appraiser Exp` | 24H2 appraiser variant | Not in privacy.sexy | Same as above | **MOVE → Extreme** with the Appraiser | [24] |
| `…\ProgramDataUpdater` | Program inventory telemetry (absent on new builds) | privacy.sexy standard | None | **KEEP** | [24] |
| `…\MareBackup` | Runs CompatTelRunner for "app backup" data | privacy.sexy **strict**, with a "supports data recovery" caution | Low | **KEEP** (runs the same CompatTelRunner binary) | [24] |
| `…\PcaPatchDbTask` | Updates the System Application Compatibility Database (shims for old programs) | privacy.sexy **strict**. Reported to be re-enabled by updates. | Old games lose new compatibility fixes | **REMOVE** | [24] |
| `…\SdbinstMergeDbTask` | Merges pending shim databases (sdbinst) | privacy.sexy **strict** | Same: application-compatibility shims | **REMOVE** | [24] |
| `…\StartupAppTask` | Measures startup-app impact for Task Manager | privacy.sexy **strict** | Task Manager "Startup impact" shows Not measured (cosmetic) | **KEEP** (harmless) | [24] |
| `CEIP\Consolidator`, `CEIP\UsbCeip`, `Autochk\Proxy` (SQM), `DiskDiagnostic\…DataCollector`, `WER\QueueReporting` | CEIP/SQM/disk-diagnostic/WER upload | privacy.sexy **standard** for all | None found | **KEEP** | [24] |
| `Feedback\Siuf\DmClient`, `DmClientOnScenarioDownload` | Feedback Hub data | Not in privacy.sexy; common in Atlas/winutil | None | **KEEP** | [24] |
| `Maps\MapsUpdateTask`, `MapsToastTask` | Offline-maps updates | Not in privacy.sexy | None (Maps app removed by `debloat`) | **KEEP** | [24] |
| `Flighting\FeatureConfig\UsageDataReporting` | Feature-rollout usage reporting | No documentation found | Unknown (low) | **KEEP**, low confidence; drop it if any feature-flag bug is reported | — |
| `Power Efficiency Diagnostics\AnalyzeSystem` | Periodic energy report | Atlas disables it by default ("Sleep Study") [34] | None | **KEEP** | [34] |
| NVIDIA `NvTm*` tasks | NVIDIA telemetry report/monitor | privacy.sexy disables NvTmRep | None | **KEEP** | [24] |
| (Notes text) | "These tasks cause the random CPU and disk spikes mid-game" | Maintenance-style tasks run at idle on AC [8] | n/a | **CHANGE** the text: "mostly idle-time telemetry; low gaming impact" | [8] |

## debloat (Performance)

Win11Debloat defaults [60] are the baseline.

| Package | Win11Debloat | Risk | Verdict | Sources |
|---|---|---|---|---|
| Microsoft.BingNews, BingWeather, Getstarted, MicrosoftSolitaireCollection, MicrosoftOfficeHub (now "Microsoft 365 Copilot"), PowerAutomateDesktop, Todos, WindowsFeedbackHub, WindowsMaps, ZuneVideo, 549981C3F5F10 (Cortana), WindowsAlarms (Clock), Windows.DevHome, MicrosoftTeams (old), Clipchamp.Clipchamp | Removed by default, rated **safe** | Clock also holds alarms/Focus sessions. All reinstallable from the Store. | **KEEP** | [58][60] |
| Microsoft.Copilot | Removed by default (via winget ID XP9CXNGPPJ97XX) | None | **KEEP**. Check that the Appx name still matches on 25H2; fall back to `winget uninstall --id XP9CXNGPPJ97XX` | [58][60] |
| Microsoft.BingSearch | **Optional** (not default) | Low. Web search is already off via policy. | **KEEP** | [60] |
| Microsoft.People | Not default (discontinued; usually absent) | None | **KEEP** (no-op on most PCs) | [60] |
| **Microsoft.GetHelp** | **Not default, rated "unsafe"**: "Required for some Windows 11 Troubleshooters and support interactions" | Broken troubleshooter links, which become support tickets for a sold product | **REMOVE from the list** (keep the app) | [58][60] |
| Kept list (Xbox, GamingApp, Game Bar, Store …) | Win11Debloat: GamingApp "required to install some PC games"; Game Bar removal "may reduce game performance on PCs with certain modern processors" | n/a | **KEEP** these exclusions | [58] |

## edge-background-off (Basic)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `Edge\StartupBoostEnabled=0` | No Edge processes at sign-in or after closing (Edge ≥88) | R1: Microsoft doc plus PC-Tuning | n/a | Edge shows **"Managed by your organization"** whenever any policy is set [52] | **KEEP**; add the banner to the Notes | [9][52] |
| `Edge\BackgroundModeEnabled=0` | Edge doesn't keep running background apps after close. Default if unset: "initially off". | Same | n/a | Same banner | **KEEP** | [10][52] |

## no-p2p-updates (Basic)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `DeliveryOptimization\DODownloadMode=0` | HTTP only: no peer-to-peer, but still uses DO's downloader and metadata. 100 (Bypass) is deprecated and "can cause some content to fail". CSP Pro+. | Atlas and winutil use mode 0 [34][20]. Tom's Guide: upload during gaming can add lag [56]. | Microsoft: **the Windows client default is LAN (1) only**, so peers are limited to the same NAT and there's no internet upload by default [6][53] | None. Store downloads keep working (mode 0 ≠ 100). | **KEEP**; **CHANGE the Summary**: the default already doesn't upload to internet PCs, so this stops LAN sharing too | [6][48][53][92][34][20][56] |

## maintenance-no-wake (Basic)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `Policies\…\Task Scheduler\Maintenance\WakeUp=0` | WakeUp=0 is policy **Disabled**. ADMX: "If you **disable** or do not configure this policy setting, the wake setting as specified in … Automatic Maintenance Control Panel will apply." **So it does nothing.** | — | Task Scheduler doc: maintenance needs "Allow wake timers" and the wake checkbox [8] | None | **CHANGE** to the non-policy value the Control Panel checkbox writes: `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\Maintenance` `WakeUp` = DWORD **0**. Or set the power-plan "Allow wake timers" to Disable / Important only. | [51][8][47] |

## visual-snappy (Basic)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `WindowMetrics\MinAnimate="0"` | No minimise/maximise animation | winutil's "Display for performance" sets the same value [20] | Perceived responsiveness only [22] | None | **KEEP** | [20][22] |
| `Personalize\EnableTransparency=0` | No acrylic/transparency | PC-Tuning: "reducing minor CPU overhead" (benchmark image) | Small | None | **KEEP** | [22] |
| `Explorer\Advanced\TaskbarAnimations=0` | No taskbar animations | winutil sets the same [20] | n/a | None | **KEEP** (Notes already say "no effect on in-game FPS") | [20] |

## ntfs-lean (Performance)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `NtfsDisableLastAccessUpdate=0x80000001` | User-managed, last access off. **On Win10 2004+ the system-managed default already disables last-access on client boot volumes** (unless a size threshold is configured) [27]. | PC-Tuning recommends it [22]. Citrix expects 0x80000001 [28]. Winaero's "enabled by default" describes 1803 behaviour [25]. | None on Win11: same state as the default | Breaks backup/HSM tools that rely on atime [14] (same as the default) | **REMOVE** (no-op on Win11) | [27][14][25][28][22] |
| `NtfsDisable8dot3NameCreation=1` | No 8.3 short names on any volume (existing ones stay) | PC-Tuning strips them [22]. Microsoft recommends it only for SMB file servers with huge directories, "unless short file names are required by legacy applications" [79]. | No gaming measurement | Legacy installers and build tools fail ("short file name support required" [80]; the Firefox build needs 8.3 [81]) | **REMOVE**, or **MOVE → Experimental** | [14][22][79][80][81] |

## defender-game-exclusions (Performance)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| Steam `steamapps\common`, Epic manifest paths, Riot, Program Files\Epic Games, Battle.net, EA Games | Real-time scanning skips game installs | Gaming guides recommend it with **no numbers** [55]. MSFS users: "feels better" [54]. **Microsoft: don't exclude "Program folders for installed apps"** [11]. | No controlled benchmark found | Malware or cheats dropped into a library (user-writable) aren't scanned. Undermines the product's security story. | **CHANGE**: drop the game-install folders (or **MOVE** them to Experimental) | [11][55][54] |
| GPU shader caches (NVIDIA DXCache/GLCache, AMD DxCache/DxcCache, D3DSCache, NV_Cache) | Skips scanning the compiled shader blobs | djdallmann's exact list (R1-1) | Plausible: high churn during compilation. No numbers. | Low (data caches, not executables) | **KEEP** | R1-1, [11] |

## defender-realtime-off (Extreme, Security)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `Real-Time Protection\DisableRealtimeMonitoring/DisableBehaviorMonitoring/DisableOnAccessProtection/DisableScanOnRealtimeEnable=1` plus `Set-MpPreference` | Turns off live AV. Only applies with Tamper Protection off ("changes … might appear to succeed, but tamper protection blocks"). CSP Pro+. | PC-Tuning offers it with a 🔒 warning [22]. No anti-cheat needs it (R1-2). | Kaspersky-commissioned test: Defender showed **no FPS drop in 4/5 games** [83]. Tom's Guide's FPS hits come from **full scans**, not real time [82]. The 2022 Intel-counter bug was fixed (R1). | No live protection on a PC that downloads mods and cheats-adjacent tools | **MOVE → Experimental** (out of every preset) | [17][50][22][82][83] |

## memory-integrity-off (Max, Security)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `…\Scenarios\HypervisorEnforcedCodeIntegrity\Enabled=0` | HVCI off. Microsoft is auto-enabling HVCI on eligible existing Win11 PCs; MBEC/GMET CPUs (Kaby Lake+/Zen 2+) have low overhead. | PC-Tuning: hurts performance; "a minority of anticheats (Vanguard, FACEIT) require HVCI" [22]. Riot lists Memory Integrity as a requirement [69]. | Tom's: HVCI −5.6%/−3.3% avg (R1/R2 had −3 to −6%) [70] | FACEIT (skipped when installed), Vanguard RESTRICTION 5 (warns) | **KEEP** in Max with the existing conditions; undo should restore the previous state (R1-2) | [15][22][69][70] |

## hypervisor-off (Max, Security)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `DeviceGuard\EnableVirtualizationBasedSecurity=0` | VBS off (documented key) | Same as above | VBS −4.9%/−4% [70] | FACEIT (needs VBS+IOMMU), Vanguard On-Demand | **KEEP** (Max, FACEIT skip) | [15][70] |
| `bcdedit /set hypervisorlaunchtype off` | Hypervisor not launched (Off/Auto; no performance claim in the docs) | R1-5: measured cost is from VBS/HVCI, not the hypervisor (~0–1%) | ≈0 extra | Breaks WSL2, Docker, Sandbox, Android apps, Hyper-V. FACEIT/Vanguard check it. Third-party "fixes" cause a VAN 9005 ↔ RESTRICTION loop (R1-2). | **CHANGE**: split it into a separate Experimental toggle; Max keeps only the VBS registry value | [67][68] |

## spectre-off (Max, Security; Intel only)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `FeatureSettingsOverride=3`, `Mask=3` | Microsoft's documented "disable mitigations for CVE-2017-5715 (Spectre v2) and CVE-2017-5754 (Meltdown)" | PC-Tuning: newer platforms may *regress*, test first [22] | Tom's 2018 test: the gaming impact was small even then [66]. On Core Ultra, InSpectre shows "Meltdown protected = No" and can't toggle it (hardware isn't vulnerable, so KVA shadow isn't needed) [65][64]. | FACEIT on Intel needs the Meltdown fix (skipped when installed) | **CHANGE** the Condition: apply only when KVA shadowing is required (pre-2019 Intel: `KVAShadowRequired=True` via NtQuerySystemInformation/SpeculationControl). Otherwise skip with "CPU not affected: no gain". | [16][64][65][66][22] |

## nic-latency (Performance)

Per keyword. R2-D already covered the evidence; this pass adds Microsoft, Intel and Realtek semantics.

| Keyword = value | What it does | Evidence / people | Risk | Verdict | Sources |
|---|---|---|---|---|---|
| `*EEE`=0 | IEEE 802.3az EEE; Microsoft default **1** | Microsoft keyword doc; djdallmann (R2-D). µs-scale wake. | Desktops: tiny extra idle power | **KEEP** | [13] |
| `*FlowControl`=0 | Pause frames; Microsoft client default Rx+Tx on | Intel: flow control "helps prevent dropped packets" [61]. djdallmann: off. | Drops with slow switches or powerline adapters | **KEEP** (low) | [85][61] |
| `EnableGreenEthernet`, `AdvancedEEE`, `EEELinkAdvertisement`, `PowerSavingMode`=0 | Vendor EEE/green variants | Same as EEE | Same | **KEEP** | [13][63] |
| `GigaLite`=0 | Realtek "Giga Lite" (500 Mb/s low-power link mode) | Realtek datasheet lead | None (disabling keeps full gigabit) | **KEEP** | [63] |
| `AutoDisableGigabit`=0, `ReduceSpeedOnPowerDown`=0 | Realtek: drops to 10/100 on re-link to save power | Realtek FAQ: "auto disabled gigabit when re-link" | None | **KEEP** | [63] |
| `DMACoalescing`=0 | Intel: batches DMA to save power; "may increase network latency" | Intel user guide | None | **KEEP** | [62] |
| `SipsEnabled`=0 | Intel System Idle Power Saver | Intel pages didn't render (not counted) | None | **KEEP** | — |
| `*SelectiveSuspend`=0 | NDIS suspends an idle adapter (default 1) | Microsoft keyword doc | Laptops: battery | **KEEP** | [12] |
| `*RSS`=1 (repair only) | Microsoft default; spreads receive DPCs | Microsoft RSS doc | None | **KEEP** | [84] |
| `*ReceiveBuffers` → 1024 (or driver max) | Bigger receive ring | Microsoft: low buffers mean "dropped packets"; raise them for receive-heavy workloads | Memory only | **KEEP** | [86] |
| Whole tweak | — | — | **No laptop condition.** It turns off EEE/selective suspend/green on battery machines too. | **CHANGE**: add the same chassis/battery Condition as `device-power-saving-off`, or on laptops skip only the power keywords | [13][12] |

## net-defaults-repair (Basic)

| Setting | What it does | People / evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|
| `autotuninglevel=normal` (only if not Normal) | Restores the TCP receive window autotuning default. Microsoft: with a fixed 64 KB window, "a 1 Gbps connection with 10 ms latency" only reaches **51 Mbps**. | Microsoft troubleshooting uses the same command | None | **KEEP** | [86][87][88] |
| `rss=enabled` (only if Disabled) | Restores the RSS default | Microsoft RSS doc | None | **KEEP** | [84] |

## game-qos (Performance)

| Setting | What it does | People / evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|
| `New-NetQosPolicy … -IPProtocolMatchCondition UDP -DSCPAction 46 -NetworkProfile All` per game exe | Marks game UDP as EF. `-NetworkProfile All` is needed off-domain. | **Xbox consoles use DSCP 46 (and WMM AC_VO) on their multiplayer port** [72]. PC-Tuning documents it [22]. Many ISPs zero DSCP, so it only helps at the user's own router/AP [73]. | Microsoft: tagging "on managed networks … may result in unexpected connectivity issues" [72]. No game latency numbers exist. | **KEEP** | [18][72][73][22] |
| `Tcpip\QoS\"Do not use NLA"="1"` (REG_SZ) | Applies QoS policies on every interface regardless of domain/network category (event 16512 text) | PC-Tuning: REG_SZ. Cisco documents a DWORD (Cisco page 403'd, snippet only). | None | **KEEP** | [71][22] |

## device-power-saving-off (Performance; laptops skipped)

| Setting | What it does | People / evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|
| `MSPower_DeviceEnable.Enable=$false` on every device | Unticks "Allow the computer to turn off this device to save power" | PC-Tuning uses the same WMI loop [22]. Atlas does the same in "Turn off power saving" [34]. Forum reports of Bluetooth/USB mouse lag fixed by it (search leads; HP/Dell pages 403'd). | Desktops: tiny idle power. Laptops skipped. | **KEEP** | [22][34] |

---

## All CHANGE / MOVE / REMOVE verdicts

| Tweak | Item | Verdict | Exact change |
|---|---|---|---|
| telemetry-min | dmwappushservice | REMOVE | Already Manual (Trigger) |
| telemetry-min | AllowTelemetry note | CHANGE (text) | Say "Required only" on Home/Pro |
| ads-off | ContentDeliveryAllowed=0 | REMOVE | Kills Spotlight; individual toggles suffice |
| wu-no-drivers | SearchOrderConfig=0 | CHANGE | Use "only if needed" (value 2, verify) instead of never |
| background-apps-off | whole tweak | MOVE → Experimental | Breaks Store/Game Pass games on alt-tab (Sea of Thieves), Phone Link |
| background-apps-off | allow-list | CHANGE | Add YourPhone, SecHealthUI and installed XboxGames packages |
| services-trim | Fax, WerSvc, WMPNetworkSvc, diagnosticshub | REMOVE | No-ops |
| services-extreme | WSearch | MOVE → Experimental | Or a minimal index like Atlas |
| services-extreme | Spooler, PrintNotify | MOVE → opt-in | "No printing" switch |
| services-extreme | StiSvc, lfsvc, wisvc | REMOVE | Trigger-start; break scanners, time zone, Find My Device |
| services-extreme | DPS, edgeupdate | REMOVE | Microsoft "Don't disable" |
| services-extreme | SEMgrSvc, WalletService, PhoneSvc, MessagingService, WdiServiceHost, WdiSystemHost, diagsvc, TroubleshootingSvc, InventorySvc, edgeupdatem, MicrosoftEdgeElevationService | REMOVE | No-ops |
| services-extreme | TrkWks, CDPSvc | MOVE → services-trim | Delete the services-extreme tweak |
| sysmain-off | SysMain | MOVE → Experimental | No gain at 16 GB |
| tasks-trim | Appraiser, Appraiser Exp | MOVE → Extreme | Can hold feature updates |
| tasks-trim | PcaPatchDbTask, SdbinstMergeDbTask | REMOVE | Compatibility shims for old games |
| tasks-trim | Notes | CHANGE (text) | Drop the "mid-game spikes" claim |
| debloat | Microsoft.GetHelp | REMOVE from list | Win11Debloat: unsafe |
| no-p2p-updates | Summary | CHANGE (text) | The default is already LAN-only |
| maintenance-no-wake | WakeUp policy | CHANGE | `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\Maintenance\WakeUp`=0 |
| ntfs-lean | both values | REMOVE (8dot3 → Experimental at most) | Last-access is already off on Win11 |
| defender-game-exclusions | game install folders | CHANGE | Keep only the shader caches |
| defender-realtime-off | whole tweak | MOVE → Experimental | No FPS evidence |
| hypervisor-off | bcdedit part | CHANGE | Separate Experimental toggle; Max keeps only VBS=0 |
| spectre-off | Condition | CHANGE | Only if KVAShadowRequired (pre-2019 Intel) |
| nic-latency | Condition | CHANGE | Add the laptop/battery skip |
| widgets-copilot-off / edge-background-off | Notes | CHANGE (text) | Copilot policy deprecated; Edge "managed by organization" banner; Explorer search suggestions gone |

Open items to verify on hardware: SearchOrderConfig value 2 semantics on Win11; the REG_MULTI_SZ type for `LetAppsRunInBackground_ForceAllowTheseApps`; whether Home reads the DO, DataCollection and WU policies (Microsoft doesn't document Home).
