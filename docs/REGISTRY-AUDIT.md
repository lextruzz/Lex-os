# Registry audit (round 3)

Every registry value, service, task and driver setting Lex OS changes was checked one by one: what it
actually does on Windows 11 24H2/25H2, what Microsoft documents, what the big tweak packs (winutil, Atlas,
ReviOS, PC-Tuning, Win11Debloat, privacy.sexy, Sophia, optimizer and others) do with it today, and whether
anyone has measured it. Then Lex OS decided: keep, change, move to Experimental, or remove.

Sources: 491 unique URLs opened in this round (plus 735 in rounds 1 and 2). The full tables with every
source are in [research/round3](research/round3):

| File | Scope |
|---|---|
| `A-audit.md` | Gaming, CPU, GPU, power, timer, NVIDIA (21 tweaks, 98 sources) |
| `B-audit.md` | Privacy, background, services, tasks, debloat, storage, network (25 tweaks, 93 sources) |
| `C-audit.md` | ISO builder offline registry, capabilities, answer file, first boot (76 sources) |
| `D-audit.md` | 68 popular settings Lex OS does NOT use, and why (78 sources) |
| `H-hardware.md` | 9850X3D + B850M GAMING X WIFI6E BIOS, RAM kit, edition choice (57 sources) |
| `I-drivers-runtimes.md` | Drivers, VC++/DirectX/.NET, NVIDIA silent install, India locale (45 sources) |
| `SYNEZ-DATA-ANALYSIS.md` | Frame-by-frame analysis of SYNEZ's own published CapFrameX files (10 OSes, 4 games): his runs had a GPU overclock, a CPU base-clock overclock and a newer driver |
| `OS-teardown.md` | What 10+ gaming OSes (Sapphire, Fox, FrameSync, Kernel, Atlas, Revi, XOS, Chamber, DomainOS...) change, and what they later took back |
| `AC-audit.md` | Riot Vanguard + FACEIT 2026 requirements, checked against every Lex OS setting (75 sources) |
| `DEEP-forums.md` | Round 4: tuning forums and non-English communities, measured gains for this PC (105 sources) |
| `SKILL-SWEEP.md` | Claude skills/MCP servers for PC optimization: what's worth adopting, what's unsafe (150 sources) |
| `F-github-fps.md` | GitHub sweep for FPS methods not yet covered, with measurements (44 sources) |

Rules used: no invented keys; a value is only kept in Basic/Performance/Extreme if Microsoft documents it
or it has measurements; undocumented or unmeasured values go to Experimental (verify per PC with
LexTune); anything that breaks Valorant, FACEIT, the Store or Xbox is Max-only.

## What changed

### Removed (did nothing on Windows 11, or hurt)

| Tweak | Value | Why |
|---|---|---|
| game-mode | `AllowAutoGameMode` | Legacy value current Settings never reads |
| game-dvr-off | `GameDVR_Enabled=0`, `AppCaptureEnabled=0` | Blocked ALL Game Bar recording and screenshots; replaced by `HistoricalCaptureEnabled=0` (background recording only) |
| telemetry-min | dmwappushservice Manual | Already Manual by default |
| ads-off | `ContentDeliveryAllowed=0` | Also killed Windows Spotlight; the other switches already stop the ads |
| wu-no-drivers | `SearchOrderConfig=0` | Left newly plugged devices (controllers, headsets, Xbox adapter) with no driver at all. The quality-update driver exclusion still protects the GPU driver |
| services-trim | Fax, WerSvc, WMPNetworkSvc, diagnosticshub | Already Manual by default |
| services-extreme | 18 services | 11 already Manual; StiSvc, lfsvc, wisvc only start on demand (disabling broke scanners, auto time zone, Find My Device); Microsoft says not to disable DPS and Edge Update (it also updates WebView2) |
| tasks-trim | PcaPatchDbTask, SdbinstMergeDbTask | These install compatibility fixes for old games |
| debloat | Microsoft.GetHelp | Windows troubleshooters need it |
| ntfs-lean | `NtfsDisableLastAccessUpdate` | Windows 11 already turns last-access off on the system drive |
| power-plan | E-core EPP, NVMe NOPPME | No hybrid cores on Ryzen; NOPPME doesn't keep the SSD awake (old comment was wrong) |
| nvidia-profile | Power "Prefer maximum performance", texture filtering High performance, CUDA Force P2 off | FPS within noise, much higher idle power; quality loss with gains only measured on 2003-era GPUs; P2 only matters for CUDA stress tests |
| devices-off | RDP bus, NDIS virtual bus | VPNs and remote tools need them |
| fso-off | all four values (whole tweak retired) | Forcing exclusive fullscreen for every game broke Game Bar, X3D game detection and alt-tab; winutil removed it. Do it per game instead (exe Properties > Compatibility) |
| timer-global | (merged) | Does nothing without a timer requester; now part of timer-service |

### Fixed

| Tweak | Change |
|---|---|
| maintenance-no-wake | The policy `WakeUp=0` means "use the Control Panel setting", so it did nothing. Now writes the Control Panel value `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\Maintenance\WakeUp=0` |
| defender-game-exclusions | Only GPU shader caches. Microsoft advises against excluding program folders |
| background-apps-off | Phone Link and Windows Security added to the allow-list |
| nic-latency | Skipped on laptops |
| timer-service | Now includes `GlobalTimerResolutionRequests=1` (without it the 0.507 ms request only applied to its own process) |
| Notes | Honest text for AllowTelemetry on Home/Pro, Enterprise-only consumer-features policy, deprecated Copilot policy, Edge "managed by your organization" |

### Moved to Experimental (no measured gain, or a known side effect)

power-throttling-off, CPU idle states off (split from core unparking, which stays Extreme), msi-mode,
timer-service, game-priority, svchost-grouping (now only on 12 GB RAM or less), background-apps-off
(Store/Game Pass games can disconnect on alt-tab), search indexing + printing off, sysmain-off,
ntfs-lean (8.3 names), dwm-overlay-fix (undocumented), defender-realtime-off.

Upgrade appraiser tasks moved from Performance to their own Extreme tweak (`tasks-appraiser`): turning
them off can hold back a yearly feature update, so undo before upgrading Windows.

### Added

| Tweak | Level | Value |
|---|---|---|
| audio-ducking-off | Basic | `HKCU\Software\Microsoft\Multimedia\Audio\UserDuckingPreference=3` (game audio isn't cut 80% when voice chat opens) |
| visual-snappy | Basic | + `HKCU\Control Panel\Desktop\MenuShowDelay="0"` (menus only, no FPS effect) |
| services-trim | Performance | + TrkWks, CDPSvc, WSAIFabricSvc to Manual (they auto-start; triggers kept) |
| sleepstudy-off | Performance | SleepStudy diagnostic event log off (desktops) |
| wpbt-off | Performance | `DisableWpbtExecution=1` (firmware can't force-install vendor apps) |
| appcompat-lean | Performance | `AppCompat` policies DisablePCA, DisableInventory, AITEnable=0, DisableUAR (not DisableEngine) |

### Not changed on purpose

- **Max is unchanged** (Memory Integrity off, hypervisor off, Spectre off). The audit suggested splitting
  `bcdedit hypervisorlaunchtype off` into its own toggle and limiting Spectre-off to CPUs that need
  Meltdown shadowing; that is left for the owner to decide, since Max is for personal testing.
- `AllowTelemetry` stays 0 (Home/Pro treat it as 1 = Required; Enterprise/Education honour 0).

### ISO builder (round 3)

Removed from the offline image: Chat auto-install and Chat icon (gone since 23H2), the machine-wide
Copilot policy (it's per-user), PushToInstall block (it stopped buying a game on the phone and installing
it on the PC), the undocumented Teams policy, Vista-era Windows Mail policy, Edge first-run policy (it made
Edge say "managed by your organization"), the OneDrive sync block, `ShowCopilotButton`, OEM `Logo` and
`Model` (Model hid the real PC model), and the Defender policy values Windows ignores. Language.OCR,
Hello.Face and Print to PDF are no longer removed. First boot now sets the lock screen the way Settings
does, and no longer writes a wrongly coloured `ColorizationAfterglow` or the dead `TaskbarMn`.

### From the GitHub FPS sweep (F-github-fps.md)

- `nvidia-profile` turns on NVIDIA Auto Shader Compilation (Low) on driver 595.97+: shader caches of games you
  already played are rebuilt in the background after a driver update. Menu C now warns that clearing caches
  throws that work away.
- Compatibility check warns when Steam background recording is on.
- GAME-SETTINGS: Apex on DX12, DLSS override preset K per game (not "Recommended"), frame-generation and
  Smooth Motion latency, Dynamic MFG vs limiters, Vulkan/OpenGL present method per game, re-bench after updates.
- Skipped with numbers: Xbox mode (0 FPS on desktops), native NVMe driver, large pages, Dev Drive, GIGABYTE
  X3D Turbo Mode (unstable, +40% power), DLSS DLL swapping (anti-cheat risk).

## Undo after an update

Values an older Lex OS version wrote are listed in each tweak's `Legacy` field, and retired tweaks are kept
in the catalog (hidden), so **Undo** on a PC set up with an older version still restores everything.

## Still to verify on real hardware

- The REG_MULTI_SZ type for `LetAppsRunInBackground_ForceAllowTheseApps` (compare with gpedit on Pro).
- Whether Home honours the Delivery Optimization, DataCollection and Windows Update policies.
- File Explorer tabs/new UI still present with Recall disabled in the image.
