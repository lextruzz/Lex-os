# Lex OS registry/setting audit, part A (gaming, power, CPU/GPU, NVIDIA)

Scope: 21 tweaks. Values are taken from `src/Tweaks.ps1` as it is now. Numbers in [brackets] are line numbers in `A-sources.txt`; only pages that actually loaded are counted (98 unique URLs). "Prior" means `docs/research/` (round 1 / round2), which this audit builds on and does not repeat.

Risk key: **VG** Valorant/Vanguard, **FC** FACEIT (VBS+IOMMU+TPM+Secure Boot), **EB** EAC/BattlEye, **X** Store/Xbox/Game Bar/party chat, **S** stability, **L** laptops.

None of the settings below touch VBS, HVCI, IOMMU, TPM, Secure Boot or the hypervisor. I found no anti-cheat conflict for any of them.

---

## game-mode (Basic)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `HKCU\Software\Microsoft\GameBar\AutoGameModeEnabled = 1` (DWORD) | This is the value behind Settings > Gaming > Game Mode. A missing value already counts as on. It holds back Windows Update and notifications during play, and the AMD X3D optimizer relies on it. | PC-Tuning says it "can interfere with … priority boosts", so benchmark it. winutil toggles it. Mainstream guides say leave it on. | MakeUseOf (via WindowsForum): i7-13700H/4060L, CapFrameX, 2 weeks on vs 2 weeks off. Averages moved +0.5 to 1.7 fps. 1% lows: CS2 142→155, FH5 with Edge and Discord open 48→72. Another MakeUseOf test reports regressions in some CPU-bound games (snippet only). | none for VG/FC/EB/X | **KEEP** | [27][7][26][31] |
| `HKCU\Software\Microsoft\GameBar\AllowAutoGameMode = 1` | A legacy value from Windows 10 before 1903/1909. Current Settings does not write it, though OBS still reads it. | OBS forum: Windows reads `AutoGameModeEnabled`, and a leftover `AllowAutoGameMode` can mislead apps. winutil writes both. | none | It can make OBS and other apps report Game Mode as "on" after the user turns it off. | **REMOVE** (stop writing it) | [28][31][27] |

## game-dvr-off (Basic)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `HKCU\System\GameConfigStore\GameDVR_Enabled = 0` | Turns off the Game DVR capture path. PC-Tuning and Atlas list it together with AppCaptureEnabled under **"Disable Game Bar"**. | PC-Tuning: Game Bar is needed to register games in GameConfigStore and "ensures that Game Mode functions properly". Atlas only sets it in its full FSO/Game Bar disable. | None for performance. "Record what happened" (background recording) is **off by default** on Windows 11. | X: it disables capture. It may weaken Game Bar game detection, which Game Mode and the dual-CCD X3D optimizer depend on (Lex's own notes say so). | **CHANGE**: stop writing this value | [8][19][29][90] |
| `HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR\AppCaptureEnabled = 0` | Master switch for Game Bar capture. With 0, Game Bar **cannot record or screenshot at all**, so the problem is wider than background recording. | EaseUS: "If the system registry has disabled GameDVR, Game Bar will not record video" (fix: set it to 1). Overwolf checks this value. | none | X: Win+Alt+R and screenshots stop working. The Lex note "Game Bar keeps working" is misleading. | **CHANGE**: replace both values with `HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR\HistoricalCaptureEnabled = 0` (DWORD). That turns off background recording only, and is mostly a guard because it is the default. | [91][29][8][19] |

## hags-on (Basic)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers\HwSchMode = 2` | Hardware-accelerated GPU scheduling. Needs WDDM 2.7+ and driver support. Microsoft: lower scheduling overhead, no numbers. On by default on Windows 11 with supported drivers (prior). | NVIDIA Streamline: "HWS must be enabled" for DLSS Frame Generation. OBS warns that it can cause encoder problems. Forums are mixed. | PCGH, 2080 Ti: up to +4% (RDR2), better frame pacing in Doom Eternal and RDR2. Crashes in Control RT and SotTR in 2020 (early drivers). | S: rare game or OBS issues. VG/FC/EB none. | **KEEP** | [22][54][52][53] |

## mouse-accel-off (Basic)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `HKCU\Control Panel\Mouse\MouseSpeed = "0"` (REG_SZ) | Acceleration level 0, which is "Enhance pointer precision" off. The default is 1. | PC-Tuning: 1:1 desktop input; "modern games use raw input". Blizzard forum: raw input ignores EPP. winutil uses 1/6/10 for "on". | Mechanism documented: with acceleration not 0, the system doubles or quadruples motion past the thresholds. | none; takes effect at next sign-in | **KEEP** | [50][46][8][51][31] |
| `…\MouseThreshold1 = "0"`, `…\MouseThreshold2 = "0"` | Acceleration thresholds (defaults 6/10). They do nothing once MouseSpeed = 0. | same | same | none | **KEEP** | [50][31] |

## mmcss-games (Performance)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\SystemResponsiveness = 10` | Share of CPU guaranteed to low-priority work against MMCSS-boosted threads. Default 20. Values below 10 are clamped to 20, and 100 disables MMCSS. | Atlas sets exactly 10. AnandTech experts: does nothing unless the CPU is saturated. | djdallmann (xperf): MMCSS clients are mainly audio threads (audiodg, games' audio threads, Chromium "Pro Audio"). No game uses the "Games" task. No frame-time data. | none | **KEEP** (Lex already says "small effect"; add "no measured FPS effect") | [1][17][55][56] |

## power-throttling-off (Performance, desktops only)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling\PowerThrottlingOff = 1` | The documented ADMX policy "Turn off Power Throttling" (Win10 2004+, Win11 21H2+). It turns off QoS/EcoQoS throttling system-wide. | Atlas **stopped** changing it. WindowsForum: Power Mode "Best performance" is the supported route. | Microsoft QoS table: on **AC**, Low/Utility QoS work gets **no** efficiency treatment. Only explicit Eco-tagged processes (Edge efficiency mode, Task Manager "Efficiency mode") always do. The 2017 version did not apply on mains power at all. No game measurements exist. | L (already skipped). Desktops: Eco-tagged background apps run hotter. | **MOVE → Experimental** (no measurable effect on a desktop on AC power) | [57][61][58][60][14] |

## fso-off (Experimental)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `HKCU\System\GameConfigStore\GameDVR_FSEBehaviorMode = 2` | Already the Windows default. Atlas's "Enable" state writes 2 and notes that Game Bar rewrites it. | n/a | none | none (no-op) | **REMOVE** (no-op) | [19] |
| `…\GameDVR_HonorUserFSEBehaviorMode = 1`, `…\GameDVR_FSEBehavior = 2`, `…\GameDVR_DXGIHonorFSEWindowsCompatible = 1` | Undocumented. Together they force exclusive fullscreen ("Hardware: Legacy Flip") for every game. | Microsoft: "almost all users … equal performance" to FSE; disable FSO **per game** if there is a problem. PC-Tuning: try the per-exe checkbox first, then these values. **winutil removed its global FSO-disable (PR #5000): "causes more issues than it solves."** The Microsoft Q&A descriptions are an unsourced advisor post. | none measured | X: Game Bar overlay, volume/notification flyouts, and X3D Game Bar detection. S: alt-tab and multi-monitor. | **REMOVE** from presets. Offer a per-game option instead (`HKCU\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers\<exe> = "~ DISABLEDXMAXIMIZEDWINDOWEDMODE"`). | [23][8][32][19][45] |

## flip-model (Performance)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `HKCU\Software\Microsoft\DirectX\UserGpuPreferences\DirectXUserGlobalSettings` += `SwapEffectUpgradeEnable=1;` (merged, REG_SZ) | "Optimizations for windowed games". It moves DX10/11 blt-model windowed and borderless games to flip model: lower latency, VRR and Auto HDR. Turning Auto HDR on forces it on. | Microsoft support and the DirectX blog recommend it. Apps with known problems get it disabled automatically. One TechCommunity post blamed it for 24H2 stutter; the only reply contradicted it. | Microsoft: "generally results in lower latency". No independent numbers. | Tearing without V-Sync/VRR (Microsoft). VG/FC/EB none. | **KEEP** | [24][25][94][96][8] |

## fth-off (Performance)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `HKLM\SOFTWARE\Microsoft\FTH\Enabled = 0` | Stops Fault Tolerant Heap shims being added to apps that crash repeatedly. Documented by Microsoft. Takes effect after a reboot. | Atlas default = Disable. PC-Tuning disables it. Raymond Chen: disable it when developing. | ParaView and Dlubal: FTH heap is "much slower", a "big hit" (no numbers). | S: an app that was only stable because of FTH may crash again (Microsoft caution). | **KEEP** | [2][18][8][67][68][69] |
| Command: `rundll32 fthsvc.dll,FthSysprepSpecialize` | Clears the list of apps FTH already shimmed (Microsoft-documented reset). | same | same | same | **KEEP** | [2][69] |

## dwm-overlay-fix (Performance)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `HKLM\SOFTWARE\Microsoft\Windows\Dwm\OverlayMinFPS = 0` | **Undocumented**: Microsoft's DWM registry page lists nothing. Community claim: it removes DWM's minimum-FPS gate for MPO plane assignment, so low-FPS Chromium/Electron windows stop switching between Composed and Independent Flip (a 24H2+ bug). | Winhance added it as an option; Sage and RTS docs suggest it for MPO flicker. Prior research was split (round2 A: SKIP, B: ADD). | PresentMon oscillation is described, but there are **no logs, frame times or latency data**. Anecdotal only. | Unknown side effects. More surfaces held on overlay planes could expose MPO driver bugs (flicker). VG/FC/EB none. | **MOVE → Experimental** (or offer it only as a symptom fix in the repair menu). Remove the confident claim from the Summary. | [70][71][72][73] |

## sticky-keys-off (Basic)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `HKCU\Control Panel\Accessibility\StickyKeys\Flags = "506"` | 0x1FA = default 510 (0x1FE) minus SKF_HOTKEYACTIVE (0x4). Only the 5×Shift shortcut is removed. | PC-Tuning: the prompt is "severely intrusive" in games. winutil uses 506. | Bit math checked against the Microsoft struct docs. | none | **KEEP** | [47][8][31] |
| `HKCU\Control Panel\Accessibility\Keyboard Response\Flags = "122"` | 0x7A = default 126 minus FKF_HOTKEYACTIVE (hold right Shift for 8 s). | same | same | none | **KEEP** | [48] |
| `HKCU\Control Panel\Accessibility\ToggleKeys\Flags = "58"` | 0x3A = default 62 minus TKF_HOTKEYACTIVE (hold Num Lock for 5 s). | same | same | none; takes effect at next sign-in | **KEEP** | [49] |

## timer-global (Extreme, desktops only)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel\GlobalTimerResolutionRequests = 1` | Windows 11 / Server 2022+ only (`KiGlobalTimerResolutionRequests`). One process's timer request becomes system-wide again, as before Windows 10 2004. It also gets past the Windows 11 rule that ignores requests from minimized processes. | **Bruce Dawson: "I wouldn't recommend setting that (except for test purposes), and software definitely shouldn't set it on user machines."** valleyofdoom: "should only be used for debugging purposes". PC-Tuning prefers per-process + RTSS, then benchmark. Atlas: opt-in toggle, **default Disable**. | valleyofdoom: Sleep(1) = 1.495 ms at a 0.5 ms request and 1.012 ms at 0.507 ms on one PC. This is a microbenchmark; **no game frame-time data**. Microsoft: a high resolution can reduce overall performance and block power saving. | Idle power and heat. VG/FC/EB: no reports. | **MOVE → Experimental**, and only together with timer-service (it does nothing without a requester) | [5][59][81][6][82][8][16] |

## timer-service (Extreme, desktops only, skipped when Smart App Control is on)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| Task `\LexOS\Timer Resolution` (SYSTEM, at startup) → `%ProgramData%\LexOS\bin\LexTimer.exe 5070` (NtSetTimerResolution 0.507 ms, plus ProcessPowerThrottling ControlMask = 4, StateMask = 0) | Holds the timer at about 0.507 ms. **Without GlobalTimerResolutionRequests = 1 this only affects LexTimer's own process (Windows 10 2004+ rule), so it does nothing for games.** The throttling call matches Microsoft's documentation. | Same as above. Atlas ships the same idea as an opt-in task (default off). | Same microbenchmark; no game data. | Unsigned binary compiled locally and run as SYSTEM. Smart App Control is handled by the Condition. Possible AV heuristics. VG/FC/EB: no reports. | **MOVE → Experimental**, and make it **require timer-global** (one combined tweak) | [5][59][82][16][81] |

## msi-mode (Extreme)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `HKLM\SYSTEM\CurrentControlSet\Enum\<PCI Display/Net>\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties\MSISupported = 1` | Microsoft: the **driver INF** is meant to set this. It only changes something where the INF left MSI off; devices already on MSI keep 1. | PC-Tuning: MSI avoids IRQ sharing, but "it may be in the developer's intention to not enable MSIs"; NVIDIA enables it per architecture; benchmark it; enabling it on the stock Windows 7 SATA driver gave a BSOD. A driver reinstall resets it. | No modern measurements. Dell KB: MSI on some AHCI SSDs caused 100% disk use and controller resets (fix: MSISupported 0). | S: a device whose INF turned MSI off on purpose can fail (Code 10, resets). Only those devices are changed. VG/FC/EB none. | **MOVE → Experimental** (it only acts in exactly the risky case) | [4][8][78][77] |

## irq-affinity (Experimental, 8+ logical CPUs)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `…\Enum\<PCI Display>\Device Parameters\Interrupt Management\Affinity Policy\DevicePolicy = 4` | IrqPolicySpecifiedProcessors. Microsoft: "recommends using the default policy if applicable." | PC-Tuning: map DPC/ISR with xperf first; tools like GoInterruptPolicy. wccftech: an advanced fix for a confirmed problem, not a default. | No measurements (prior: AutoGpuAffinity shows the best core differs per PC). | S low. Lost on driver reinstall. VG/FC/EB none. | **KEEP (Experimental)** | [3][79][8][76][77] |
| `…\Affinity Policy\AssignmentSetOverride = EAAAAAAAAAA=` (REG_BINARY 0x10 = CPU 4) | KAFFINITY mask, little-endian, so CPU 4. Format checked against Microsoft's documentation. | same | same | same | **KEEP (Experimental)** | [3] |

## svchost-grouping (Extreme)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `HKLM\SYSTEM\CurrentControlSet\Services\<every svchost service except ^(Xbl\|Xbox\|GamingServices\|BcastDVR\|GameInput)>\SvcHostSplitDisable = 1` | Puts services back into shared hosts (Windows splits them on PCs with more than 3.5 GB RAM). Microsoft lists reliability, security, diagnosability and per-service resource management as the reasons for splitting. Memory: about 17-21 vs 67-74 host processes. | Atlas does the same per service, excluding Xbl/Xbox. **winutil moved its version to "Advanced - CAUTION" (PR #5170): "recommended for ≤12 GB RAM", "can interfere with Xbox services".** | No FPS or latency data. Breakage: XboxGipSvc stuck "Start Pending", Xbox wireless adapter won't sync, friend invites blocked (winutil #5115, #1733). | X (Lex's exclusions cover the known XboxGipSvc case, but grouping still removes fault isolation). S: one crash takes down its group. | **REMOVE** (memory-only gain). If kept, Experimental with RAM ≤ 12 GB as a condition. | [21][74][20][35][36][37][31] |

## devices-off (Extreme)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| Disable `ROOT\KDNIC` (Microsoft Kernel Debug Network Adapter) | Idle virtual NIC used for kernel debugging. | Atlas disables it. | none measured | none | **KEEP** | [75][8] |
| Disable `ACPI\PNP0800` (System Speaker) | Legacy beeper. | Atlas disables it. | none | none | **KEEP** | [75] |
| Disable `ROOT\RDPBUS` (Remote Desktop Device Redirector Bus) | Device redirection for RDP and Quick Assist sessions. | Not in Atlas's list. wccftech: disabling devices is an isolation test, not a fix. | none | Breaks RDP device redirection. | **REMOVE** from list | [75][76] |
| Disable `ROOT\NDISVIRTUALBUS` (NDIS Virtual Network Adapter Enumerator) | Enumerates virtual NICs. | Not in Atlas's list. | none | Some VPNs and virtual adapters break (Lex notes this already). | **REMOVE** from list | [75][76] |

## cpu-idle-off (Extreme; skipped on dual-CCD X3D and laptops)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| powercfg `SUB_PROCESSOR 0cc5b647-c1df-4637-891a-dec35c318583` (CPMINCORES) AC = 100 | Microsoft: 100% disables core parking (class-0 cores only; CPMINCORES1/E-cores not touched). The same as the High Performance plan behaviour. | Microsoft Server tuning gives exactly this command for low latency. Corsair-type guides recommend it. AMD needs parking on dual-CCD X3D (Lex skips those). | No game benchmark found; prior research estimated "0 ± noise". | Idle power. VG/FC/EB none. | **KEEP** | [10][11][83] |
| powercfg `SUB_PROCESSOR 5d76a2ca-e8c0-402f-a133-2158492d58ad` (IdleDisable) AC = 1, only AMD non-X3D with SMT off | Forces C0. Microsoft: "**severe negative energy efficiency and thermal consequences** … only in consultation with the system or processor vendor." Recommended only for IoT soft real-time. | PC-Tuning: avoid with SMT on or with PBO/Turbo. Atlas only applies it as a recorded opt-in. Prior: Level1Techs says the single-core boost budget drops without C6. | Prior: about 0 to −2% in lightly threaded games. A Reddit C1 cap cost about +20 W idle. | S/thermal. VG/FC/EB none. | **MOVE → Experimental** | [11][80][8][14] |

## power-plan (Basic; duplicate of Balanced, AC values only; skipped on dual-CCD X3D)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `powercfg /duplicatescheme 381b4222-f694-41f0-9685-ff5bb260df2e` (Balanced; fallback 8c5e7fda… High perf) | Keeps vendor PPM tuning (AMD/Intel). | Atlas made the same move to a Balanced copy in 2026. | prior | none | **KEEP** | [14][15] |
| `2a737441-1930-4402-8d77-b2bebba308a3 / 48e6b7a6-50f5-4782-a5d4-53bb8f07e226` (USB selective suspend) AC = 0 | Stops idle USB devices being suspended. | Plugable recommends it (AC) for docks. Atlas leaves it alone (no exact rollback). | No latency data. | none on AC | **KEEP** | [86][14] |
| `501a4d13-42af-4429-9fd1-a8218c268e20 / ee12f906-d277-404b-b6da-e5fa1a576df5` (PCIe ASPM) AC = 0 (Off) | Keeps PCIe links out of L0s/L1 (Microsoft's NVMe page lists 0 Off, 1 Moderate, 2 Max). | Plugable: Off on AC. | No latency data. | none on AC | **KEEP** | [12][13][86] |
| `54533251-82be-4824-96c1-47b60b740d00 / 36687f9e-e3a5-4dbf-b1dc-15eb381c6863` (PERFEPP) AC = 0 | EPP register = 0, "favor performance" (CPPC v2 autonomous / HWP only). | Microsoft Server tuning shows `PERFEPP 0`. Prior round 2: keep. | Docs only. | Idle power and heat. | **KEEP** | [9][83] |
| `… / 36687f9e-e3a5-4dbf-b1dc-15eb381c6864` (PERFEPP1, class-1 = Intel E-cores) AC = 0 | Puts E-cores on max-performance EPP. | none specific | none | Spends shared package power on background threads; may cost P-core boost under the power limit (unmeasured). | **REMOVE** (leave the Balanced value) | [9] |
| `… / 3b04d4fd-1cc7-4f23-ab1c-d1337819c4bb` (Allow Throttle States) AC = 0 | Bans ACPI T-states (clock modulation). Not used with HWP/CPPC, so likely a no-op. | Atlas sets 0 (AC). | none | none | **KEEP** (harmless) | [11][14] |
| `2a737441… / d4e98f31-5ffe-4ce1-be31-1b38b384c009` (USB 3 Link Power Management) AC = 0 | Disables U1/U2. Exit time ranges from µs to a few ms. | Microsoft documents buggy U1/U2 hardware causing re-enumeration and transfers that never complete. Atlas leaves it alone. | Docs only. | none on AC | **KEEP** | [87][88][14] |
| `0012ee47-9041-4b5d-9b77-535fba8b1442 / fc7372b6-ab2d-43ee-8797-15e9841f2cca` (NVMe NOPPME) AC = 0 | NVMe "Non-Operational Power State **Permissive Mode** Enable": whether the controller may exceed the power of a non-operational state while it does background work. It is **not** a "stay awake" switch. The Lex comment "NVMe NOPPME: off" (listed as removing NVMe power saving) is wrong. | Atlas sets 0 without stating a benefit. | none | Unclear; it may limit SSD background maintenance while idle. | **REMOVE** | [89][13][14] |
| `19cbb8fa-5279-450e-9fac-8a3d5fedd0c1 / 12bbebe6-58d6-4636-95bb-3217ef867c1a` (Wi-Fi power saving) AC = 0 (Maximum Performance) | 802.11 power save off. Windows already uses Maximum Performance on AC (KB928152, search snippet), so this is likely a no-op. | Intel: Max Performance "optimize performance over power saving". | none | none on AC | **KEEP** (harmless guard) | [85][84] |

## game-priority (Performance)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\<19 game exes>\PerfOptions\CpuPriorityClass = 3` (High) | Barely documented IFEO option. The process starts at High priority class. Children inherit only Idle/BelowNormal. | Bitsum: "benign … not known to cause any alerts within anti-cheat systems"; but its guidance is to **lower background processes rather than raise the important one**. Forums mix "smoother" anecdotes with stutter and sensitivity complaints. Riot's VAN 9002 fix: remove Riot entries (Lex already leaves Riot out). | No controlled benchmark. One informal test: 1% lows 22→31 on an old quad-core, nothing on a fast PC. HUB (prior): priority made no difference. | S: High-priority game threads can starve normal-priority helpers (launchers, overlays, capture). EB/FC: no reports (registry-only, applied before the anti-cheat hooks in). | **MOVE → Experimental** | [63][66][62][65][64] |

## nvidia-profile (Extreme; NPI merge import into Base Profile)

| Setting | What it does | What people say | Evidence | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|
| `Power Management - Mode` 274197361 = 1 (Prefer maximum performance) | Keeps the GPU at its highest P-state while any 3D app runs (applied globally). | NVIDIA's default is Normal/Optimal. TheFPSReview and BGR: use it per game, not globally. Calypto (prior) recommends it. | TheFPSReview, 2080S and 2060S: FPS differences within noise, **idle power substantially higher**, and the 2080S dropped 1920→1905 MHz (power limit). | Idle power, heat, multi-monitor clocks. | **CHANGE**: do not set it globally (leave driver default). Per-game profile only. | [39][40] |
| `Maximum Pre-Rendered Frames` 8102046 = 1 (Low Latency Mode On) | Render queue capped at 1 frame. DX9/DX11 only; DX12/Vulkan games control their own queue. Reflex overrides it in-game (prior, citing NVIDIA). | NVIDIA: most impact when GPU-bound at 60-100 fps. PC-Tuning/prior: On, not Ultra. | NVIDIA: Ultra cuts latency by up to 33% (On is a smaller step). | Slightly lower FPS when CPU-bound in old APIs. | **KEEP** | [38][8] |
| `Texture Filtering - Quality` 13510289 = 20 (High performance) | Turns on trilinear/anisotropic sample optimizations (lower image quality). | Old reviews: visible mip-transition shimmer. | Beyond3D (GeForce FX era): 0-35% gain depending on resolution. No modern data; modern texture units make the cost near zero (one 2080 Ti anecdote in a search snippet). | Visible image-quality loss for no shown gain. | **REMOVE** (keep driver default Quality = 0) | [97][98] |
| `Shader Cache - Cache Size` 11306135 = 4294967295 (Unlimited) | Lets the driver shader cache grow without pruning. | Players raise the cap to fix stutter (PC Gamer: Borderlands 4 fixed by 100 GB). Others saw no change. | Anecdotal. | Disk use. | **KEEP** | [92][93] |
| `Prefered Refreshrate` 6600001 = 1 (Highest available) | Only matters for exclusive-fullscreen games. NVIDIA: with G-SYNC on the setting is disabled and the highest rate is used anyway. | Blur Busters (search snippet): this is the G-SYNC default. | none needed | none | **KEEP** (harmless) | [41] |
| `CUDA - Force P2 State` 1343646814 = 0 (Off) | Stops the memory clock dropping to P2 when a CUDA context is active. NVIDIA (per reviewer, via search snippet) forces P2 to avoid memory errors on huge CUDA datasets. | PC-Tuning: off only "while stress-testing". One RTX 50 report: turning it off fixed an MFG 170 W power lock (unconfirmed by NVIDIA). | Babeltech, 15 games on a 3080: no significant change (search snippet; page blocked). | Memory errors in CUDA/AI work on overclocked VRAM. | **MOVE → Experimental** | [8][42][43] |

---

## Cross-cutting notes

- Inconsistency between tweaks: `game-dvr-off` (Basic) writes the same two values PC-Tuning and Atlas call "Disable Game Bar". That works against `game-mode` and the X3D advice to keep Game Bar detection working. The CHANGE above fixes it.
- `timer-global` and `timer-service` must ship as one unit. Either one alone does nothing useful.
- Dropping `AllowAutoGameMode` and `GameDVR_FSEBehaviorMode` removes writes that change nothing.
- No setting in scope affects VBS, HVCI, IOMMU, TPM or Secure Boot. The FACEIT and Vanguard status is unchanged by every tweak here.

## Reference numbers
`[n]` = line n of `A-sources.txt`.
