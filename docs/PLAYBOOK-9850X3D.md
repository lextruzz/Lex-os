# Lex OS playbook: Ryzen 7 9850X3D + GIGABYTE B850M GAMING X WIFI6E + RTX 5080

One PC, one plan: BIOS first, then Windows, then measure. Valorant (Vanguard) and FACEIT keep working,
and so do the Microsoft Store and Xbox. Everything in the Apply script is undoable.

**Hardware:** Ryzen 7 9850X3D (8C/16T, single CCD, 96 MB L3, 120 W) · GIGABYTE B850M GAMING X WIFI6E
(rev 1.0 or 1.1) · ZOTAC RTX 5080 SOLID CORE OC 16 GB (360 W max) · v-color Manta XFinity 2x16 GB
DDR5-6000 CL30-38-38-76 1.35 V (SK hynix) · 360 mm AIO · FSP VITA GM 850 W · India.

**Evidence labels.** Strong = Microsoft/vendor documentation or repeatable measurements. Mixed = some
measurements, some disagreement. Weak = anecdotes or microbenchmarks only. MYTH = measured to do nothing or
to hurt. **Sources** are listed per category in section 9; full tables (with every URL) are in
[research/round3](research/round3), [research/round2](research/round2) and [research](research).

**Files:**
- `playbook/Apply-Playbook.ps1`: restore point, full registry backup, applies the Lex OS **Extreme** preset
  (only Low/Med risk, Strong/Mixed evidence), logs everything.
- `playbook/Revert-Playbook.ps1`: undoes everything, with the registry backup as a second safety net.

---

## 1. Checklist (in order)

| # | Step | Where | Done when |
|---|---|---|---|
| 1 | Read the board revision (1.0 / 1.1) off the PCB | Hardware | You know which BIOS file to download |
| 2 | Suspend BitLocker if it is on (`manage-bde -protectors -disable C:`) | Windows | A BIOS flash won't ask for the recovery key |
| 3 | Flash the latest BIOS (F11e, AGESA 1.3.0.1d; F10 if F11e is marked beta) with Q-Flash Plus | BIOS | `msinfo32` shows the new BIOS version |
| 4 | Load Optimized Defaults, then the security block (section 3, steps 3-8) | BIOS | Secure Boot On, fTPM On, IOMMU On, SVM On |
| 5 | EXPO, then memory and CPU tuning one change at a time (section 3, steps 9-20) | BIOS | Each change passes its stress test |
| 6 | Install Windows 11 Pro 25H2/26H2 from the Lex OS ISO, or apply on the current install | Windows | Signed in, online |
| 7 | Drivers: AMD chipset 8.09.28.1124+, Realtek LAN/Wi-Fi/BT/audio, NVIDIA 621.40 (or 621.01 if 621.40 gives black screens; avoid 621.14/621.24) | Windows | Device Manager has no unknown devices |
| 8 | Baseline benchmark: `bench\LexBench.ps1` in 2-3 games, 3 runs each | Windows | Baseline saved |
| 9 | `playbook\Apply-Playbook.ps1` | Windows | Log ends with "done", PC restarted |
| 10 | Compatibility check: `LexOS.ps1 -Action Check` (menu 7) | Windows | No FAIL rows |
| 11 | Valorant + FACEIT + Store/Xbox smoke test (section 8) | Windows | All launch and play a match |
| 12 | Benchmark again with the same settings; LexTune for Experimental tweaks | Windows | Gains are above the noise floor |
| 13 | NVIDIA per-game settings and frame cap (docs/GAME-SETTINGS.md) | Windows | Reflex On, cap set |

---

## 2. Master table: every Windows change

Risk: L = low, M = medium, H = high. VG/FC = Valorant (Vanguard) / FACEIT safe. Exact registry paths,
values and the per-PC logic live in `src/Tweaks.ps1` (the single source of truth); the table gives the key
value or command. Src letters: A/B/D/F/H = research/round3 files (section 9).

### 2.1 Applied by the Apply script (Extreme preset = Basic + Performance + Extreme)

| Name (id) | Category | What it does | Exact method | Windows default | Revert | Risk | Evidence | VG/FC | Src |
|---|---|---|---|---|---|---|---|---|---|
| Game Mode on (game-mode) | Gaming | Prioritises the game, holds back updates while playing; AMD X3D detection uses it | `HKCU\Software\Microsoft\GameBar\AutoGameModeEnabled=1` | 1 (missing = on) | restore value | L | Mixed (CS2 1% low 142→155) | Yes | A |
| Background recording off (game-dvr-off) | Gaming | Stops "record what happened" encoding | `HKCU\...\GameDVR\HistoricalCaptureEnabled=0` | 0 | restore | L | Strong (guard) | Yes | A |
| Hardware GPU scheduling (hags-on) | Gaming | Needed for DLSS Frame Generation | `HKLM\SYSTEM\CCS\Control\GraphicsDrivers\HwSchMode=2` | 2 on supported drivers | restore + reboot | L | Strong | Yes | A |
| Mouse acceleration off (mouse-accel-off) | Input | 1:1 mouse movement | `HKCU\Control Panel\Mouse` MouseSpeed/Threshold1/Threshold2 = 0 | 1/6/10 | restore | L | Strong (aim consistency, not FPS) | Yes | A |
| Sticky Keys popup off (sticky-keys-off) | Input | Shift x5 no longer leaves the game | StickyKeys/Keyboard Response/ToggleKeys `Flags` = 506/122/58 | 510/126/62 | restore | L | Strong | Yes | A |
| Less CPU reserved for media (mmcss-games) | Gaming | MMCSS reserve 20% → 10% | `...\Multimedia\SystemProfile\SystemResponsiveness=10` | 20 | restore | L | Weak (no FPS data) | Yes | A |
| Lex OS power plan (power-plan) | Power | Balanced copy: EPP max perf, no throttle states, USB/PCIe/USB3/Wi-Fi power saving off | `powercfg /duplicatescheme` Balanced + `/setacvalueindex` | Balanced | previous plan restored, Lex plan deleted | L | Mixed | Yes | A |
| Hibernation + Fast Startup off (hibernate-off) | Power | Real shutdowns, frees disk | `powercfg /hibernate off` (skipped on laptops) | on | `/hibernate on` | L | Strong | Yes | A |
| Game audio not ducked (audio-ducking-off) | Gaming | Windows no longer cuts game audio 80% in voice chat | `HKCU\Software\Microsoft\Multimedia\Audio\UserDuckingPreference=3` | 0 (reduce 80%) | restore | L | Strong (MS doc) | Yes | D |
| Telemetry minimised (telemetry-min) | Background | Required diagnostic level, DiagTrack off | `Policies\...\DataCollection\AllowTelemetry=0` + 3 limits; WER policy; DiagTrack Disabled | 3 / Automatic | restore | L | Strong | Yes | B |
| Ads/tips off (ads-off) | Background | No silent promoted-app installs | ContentDeliveryManager `SilentInstalledAppsEnabled` etc. = 0 | 1 | restore | L | Strong | Yes | B |
| Widgets + web search off (widgets-copilot-off) | Background | No Widgets board, no Bing in Start | `Policies\Microsoft\Dsh\AllowNewsAndInterests=0`, `DisableSearchBoxSuggestions=1` | allowed | restore | L | Strong | Yes | B |
| Activity history off | Background | No activity logging/upload | `Policies\...\System\PublishUserActivities=0, UploadUserActivities=0` | allowed | restore | L | Strong | Yes | B |
| Edge not in background | Background | No Startup Boost / background Edge | `Policies\Microsoft\Edge\StartupBoostEnabled=0, BackgroundModeEnabled=0` | on | restore | L | Strong | Yes | B |
| No P2P update uploads | Background | Delivery Optimization HTTP only | `Policies\...\DeliveryOptimization\DODownloadMode=0` | LAN peers | restore | L | Strong | Yes | B |
| Maintenance can't wake PC | Background | Same as the Control Panel checkbox | `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\Maintenance\WakeUp=0` | 1 | restore | L | Strong | Yes | B |
| Network settings repaired | Network | Restores auto-tuning + RSS if another tool broke them | `netsh int tcp set global autotuninglevel=normal`, `rss=enabled` (only if changed) | normal / enabled | old values re-set | L | Strong | Yes | B |
| Animations/transparency off, MenuShowDelay 0 (visual-snappy) | Visual | Snappier desktop (no FPS effect) | `MinAnimate=0`, `EnableTransparency=0`, `TaskbarAnimations=0`, `MenuShowDelay=0` | on / 400 ms | restore | L | Strong (UI only) | Yes | D |
| Windows Update keeps your drivers (wu-no-drivers) | Background | WU won't replace the GPU driver; new devices still get drivers | `Policies\...\WindowsUpdate\ExcludeWUDriversInQualityUpdate=1`, `PreventDeviceMetadataFromNetwork=1` | 0 | restore | L | Strong | Yes | B |
| Unneeded services on demand (services-trim) | Background | MapsBroker, PcaSvc, TrkWks, CDPSvc, WSAIFabricSvc → Manual; RetailDemo → Disabled | service `Start` value | Automatic | restore Start | L | Strong | Yes | B, D |
| Debloat (debloat) | Background | Removes News, Weather, Solitaire, Clipchamp, Copilot, Teams (consumer)… | `Remove-AppxPackage -AllUsers` + deprovision | installed | reinstall from Store | M | Strong | Yes | B |
| Telemetry tasks off (tasks-trim) | Background | CEIP, feedback, WER upload, maps, inventory tasks | `Disable-ScheduledTask` | enabled | re-enabled | L | Mixed | Yes | B |
| Compatibility assistant/inventory off (appcompat-lean) | Background | PCA pop-ups, inventory, AIT off (engine stays) | `Policies\...\AppCompat` DisablePCA=1, DisableInventory=1, AITEnable=0, DisableUAR=1 | on | restore | L | Mixed | Yes | D |
| Sleep diagnostics off (sleepstudy-off) | Background | SleepStudy event log off (desktops) | `wevtutil sl Microsoft-Windows-SleepStudy/Diagnostic /e:false` | enabled | `/e:true` | L | Mixed | Yes | D |
| Firmware can't install vendor apps (wpbt-off) | Background | Blocks WPBT (GIGABYTE Control Center auto-install) | `HKLM\...\Session Manager\DisableWpbtExecution=1` | 0 | restore | L | Strong | Yes | D, H |
| Defender skips shader caches | Storage | No scan hitches during shader compile | `Add-MpPreference -ExclusionPath` NVIDIA/AMD/D3D shader caches only | none | `Remove-MpPreference` | L | Mixed | Yes | B |
| Network card tuned for latency (nic-latency) | Network | EEE/Green/flow control/selective suspend off, RX buffers up, RSS repaired | `Set-NetAdapterAdvancedProperty` per keyword (skipped on laptops) | driver defaults | old values re-set | L | Mixed | Yes | B |
| Game traffic DSCP 46 (game-qos) | Network | Router QoS can prioritise game UDP | `New-NetQosPolicy` per game exe + `Tcpip\QoS\Do not use NLA=1` | none | policies removed | L | Mixed (needs a QoS router) | Yes | B |
| Fault Tolerant Heap off (fth-off) | Gaming | Stops permanent slow-mode after crashes | `HKLM\SOFTWARE\Microsoft\FTH\Enabled=0` + clear list | 1 | restore | L | Strong (MS doc) | Yes | A |
| Flip model for windowed games (flip-model) | Gaming | DX10/11 borderless games get flip-model latency | `HKCU\...\DirectX\UserGpuPreferences` `SwapEffectUpgradeEnable=1` (merged) | off | old string restored | L | Strong | Yes | A |
| Devices never power down | Power | USB/NIC "allow turn off" unticked | `MSPower_DeviceEnable.Enable=false` (skipped on laptops) | true | re-enabled | L | Mixed | Yes | B |
| CPU cores unparked (cpu-idle-off) | Power | No core parking on the active plan | powercfg `CPMINCORES` 0cc5b647… = 100 | plan default | old value | L | Mixed | Yes | A |
| Upgrade compatibility scan off (tasks-appraiser) | Background | No CompatTelRunner CPU/disk bursts | Disable the 2 Appraiser tasks | enabled | re-enabled (do this before a feature update) | M | Mixed | Yes | B |
| Unused devices off (devices-off) | CPU & GPU | Kernel debug NIC + PC speaker disabled | `Disable-PnpDevice` ROOT\KDNIC, ACPI\PNP0800 | enabled | `Enable-PnpDevice` | L | Weak | Yes | A |
| NVIDIA profile (nvidia-profile) | CPU & GPU | Low Latency Mode On, unlimited shader cache, highest refresh, Auto Shader Compilation Low (595.97+) | NVIDIA Profile Inspector merge import (needs `tools\nvidiaProfileInspector.exe`) | driver defaults | backup re-imported | L | Mixed | Yes | A, F |

### 2.2 Not in the Apply script (Experimental: verify per PC with LexTune)

| Name (id) | What it does | Exact method | Risk | Evidence | VG/FC | Why not default |
|---|---|---|---|---|---|---|
| System timer 0.507 ms (timer-service) | Global timer requests + SYSTEM task holding 0.507 ms | `kernel\GlobalTimerResolutionRequests=1` + LexTimer.exe | M | Weak (microbenchmarks only) | Yes | Microsoft engineer: test-only; idle power |
| MSI mode (msi-mode) | MSISupported=1 for GPU/NIC | `Enum\PCI\...\MessageSignaledInterruptProperties\MSISupported=1` | M | Weak | Yes | Only changes devices whose driver chose line IRQs |
| GPU IRQ pinned (irq-affinity) | GPU interrupts on CPU 4 | `Affinity Policy\DevicePolicy=4`, mask 0x10 | M | Weak | Yes | Best core differs per PC |
| CPU idle states off (cpu-idle-states-off) | IdleDisable=1 | powercfg 5d76a2ca… = 1 | M | Mixed | Yes | **Skipped on X3D** (hotter = lower boost) |
| Power throttling off | PowerThrottlingOff=1 | `Control\Power\PowerThrottling` | L | Weak | Yes | No effect on the focused game on mains power |
| Games at High priority (game-priority) | IFEO CpuPriorityClass=3 (not Riot games) | `IFEO\<exe>\PerfOptions\CpuPriorityClass=3` | L | Weak | Yes (Riot excluded, VAN 9002) | No benchmark shows a gain |
| Search indexing + printing off (services-extreme) | WSearch, Spooler, PrintNotify Disabled | service Start=4 | M | Mixed | Yes | Breaks file search and printing |
| SysMain off | SysMain Disabled (16 GB+) | service Start=4 | L | Weak | Yes | No change measured at 16 GB |
| Store apps not in background | LetAppsRunInBackground=2 + allow-list | AppPrivacy policy | M | Weak | Yes | Game Pass games can disconnect on alt-tab |
| No 8.3 names (ntfs-lean) | NtfsDisable8dot3NameCreation=1 | FileSystem | L | Weak | Yes | Old installers |
| Overlay stutter fix (dwm-overlay-fix) | OverlayMinFPS=0 | `HKLM\SOFTWARE\Microsoft\Windows\Dwm` | M | Weak (undocumented) | Yes | No measurements; flicker risk |
| Defender real-time off (Max) | Policy + Set-MpPreference | Defender policies (Tamper Protection must be off) | H | Weak | Yes | No antivirus; no FPS data |
| svchost grouping | SvcHostSplitDisable=1 (≤12 GB RAM only) | per-service | M | Weak | Yes | Skipped on this 32 GB PC |

---

## 3. BIOS checklist, in order (GIGABYTE paths)

Paths marked † are from GIGABYTE's AM5 BIOS guide for sibling boards (gigabyte.com blocked automated
reading of the B850M page); press **F12** in the BIOS to screenshot each screen to a USB stick and confirm.
Change **one thing at a time**, test, then move on. Save a profile (F3) after every stable step.

| # | Setting | Path | Value | Why | Risk |
|---|---|---|---|---|---|
| 1 | BIOS update | Q-Flash Plus: FAT32 stick, file renamed `gigabyte.bin`, red USB port, QF_PLUS button (PC off, PSU on) | **F11e** (AGESA 1.3.0.1d/e); F10 if F11e shows "beta"; F8 minimum. Re-check ZenTimings after every flash | 9850X3D support, Riot pre-boot DMA fix, SK hynix Rowhammer fix | M (never cut power) |
| 2 | Optimized defaults | Save & Exit > Load Optimized Defaults | — | Clean start after a flash | L |
| 3 | CSM off | Boot > CSM Support † | Disabled | Needed for Secure Boot (VAN 9003) | L (GPT disk required) |
| 4 | Secure Boot | Boot > Secure Boot † | Enabled (Standard; restore factory keys if Riot says STATUS_SB_POLICY) | VAN 9003 | L |
| 5 | fTPM | Settings > Miscellaneous > AMD CPU fTPM | Enabled (firmware TPM, not a plug-in module) | VAN 9001 and RESTRICTION | L |
| 6 | IOMMU | Settings > Miscellaneous > IOMMU | Enabled | Vanguard RESTRICTION/Pre-Check, FACEIT | L |
| 7 | SVM | Tweaker > Advanced CPU Settings > SVM Mode † | Enabled | VBS/HVCI (RESTRICTION 5, FACEIT) | L |
| 8 | Vendor auto-installer off | Settings > IO Ports > Gigabyte Utilities Downloader Configuration > Gigabyte Utilities Downloader | Disabled | Stops GIGABYTE Control Center installing itself | L |
| 9 | Above 4G + Re-Size BAR | Settings > IO Ports † | Enabled / Enabled | Needed for ReBAR; driver decides per game | L |
| 10 | EXPO | Tweaker > XMP/EXPO Profile † | EXPO I (6000 CL30) | Rated profile (AMD spec is 5600: it's an overclock, test it) | M |
| 11 | Memory test | — | TestMem5 (anta777 extreme) or OCCT memory 1 h, then y-cruncher VST | Proves EXPO stable before anything else | — |
| 11b | **DDR5 refresh mode** (new since AGESA 1.2.8.0) | Read it in **ZenTimings 1.39+** ("Bank Refresh Mode"); the BIOS item is the Rowhammer "mixed mode" option (exact GIGABYTE menu unverified) | Set **Mixed** explicitly (the SK hynix Rowhammer fix). In Mixed mode tRFC2 and tRFCsb are live: if training fails, set tRFC2 = tRFC1 and raise tRFCsb | Old tunes assumed only tRFC1 mattered and now crash; Normal mode showed no gaming gain | M |
| 11c | AMD error reporting | Settings > AMD CBS > NBIO > Advanced Error Reporting † (unverified on this board) | Enabled while tuning | FCLK/CO instability then shows up as WHEA errors in Event Viewer instead of silent crashes | L |
| 12 | FCLK | Tweaker > Infinity Fabric Frequency and Dividers † | Test 2100, 2133, 2167, 2200; keep the one with the **best LexBench 1% lows**, not the highest that boots (VSOC 1.20-1.25 V). UCLK DIV1 = on (1:1) | Binned 9850X3Ds held 2200, but one review measured up to -10% FPS at 2200: the fastest setting is the one that measures best | M |
| 13 | VSOC | Tweaker > VCORE SOC † | ≤ 1.30 V | Above 1.30 V risks the CPU | H if exceeded |
| 14 | Memory Context Restore / Power Down | Tweaker > Advanced Memory Settings † | Enabled / Enabled (once stable) | Fast boots; no gaming cost | L |
| 15 | Subtimings | Tweaker > Advanced Memory Settings > Memory Subtimings † | tREFI first (65535, or 50000 if DIMMs pass 50 °C), tRFC ≈ 480-500 clk, tRFC2 ≈ 400, tRFCsb ≈ 300 (Mixed mode), tWR 48, tRTP 12, tRRDS/L 8/12, tFAW 32, tRAS 30, tRC 68. Then TestMem5 3+ cycles, y-cruncher VT3 and **cold boots** | Biggest remaining lever: on a 9850X3D one owner measured +9.1% average and +16.7% 1% lows over 18 games; CS2 1% lows +14% from memory alone | M (stability, heat) |
| 16 | PBO | Tweaker > Precision Boost Overdrive † (Advanced) | Limits: **Motherboard/stock (PPT 162 W)**; Boost Override **+200 MHz** | Games draw 108-117 W; more limit = only heat | M |
| 17 | Curve Optimizer | inside PBO (or Settings > AMD Overclocking) † | Start **−15 all-core**, then per-core (expect −15 to −30, weak cores shallower) | Lower voltage = more boost at the same temperature | M |
| 18 | CoreCycler | Windows | Prime95 SSE then AVX2, every core, 6 min/core/iteration, 3+ iterations; then an AIDA64 SHA3 loop | Negative CO passes all-core tests but crashes games (SHA3 froze at -30 where Cinebench passed) | — |
| 19 | Global C-state / Power Supply Idle | Tweaker > Advanced CPU Settings † | Enabled / Auto | X3D boosts higher with idle states on | L |
| 20 | Fans | F6 Smart Fan 6 | AIO pump on FAN2_PUMP at full; radiator fans by CPU temp | Cooler = higher X3D boost | L |
| — | Leave alone | CPPC Preferred Cores, Spread Spectrum, DF C-states, TSME, "X3D Turbo Mode", "High Bandwidth/Low Latency Support" | Auto / Off | No gain data, or unstable (X3D Turbo: +40% power, mixed games) | — |

### 3b. GPU tuning (RTX 5080), the biggest gap to SYNEZ's numbers

SYNEZ's own published CapFrameX data shows his OS runs with the GPU about +350 MHz (+12%) above every OS he
compared against, and the CPU on a ~102 MHz base clock ([analysis](research/round3/SYNEZ-DATA-ANALYSIS.md)). In
GPU-bound games that is worth more than any Windows tweak. Anti-cheat safe as long as the tool's driver is current.

| # | Step | How | Keep it if |
|---|---|---|---|
| G1 | Current driver | 621.40, or 621.01 if 621.40 gives black screens (the kit installs the latest) | — |
| G2 | Automatic tuning (easiest) | NVIDIA App > System > Performance > Automatic tuning (NVIDIA's own scanner, no third-party driver). Verify the menu on your app version | Games stay stable for a week of play |
| G3 | Manual instead (more headroom) | MSI Afterburner (latest version only; older RTCore64.sys versions are blocked with Memory Integrity on): power limit to the card's maximum, core clock +150 MHz, then +25-50 MHz steps (RTX 5080s typically land around +300-400); memory +1000 MHz, then +250 MHz steps (gains stopped at +1000-1500 on two tested cards) | Each step passes 3DMark Steel Nomad stress test (20 loops, ≥97% frame-rate stability) **and** 30 min of your games (+500 core passed Steel Nomad but crashed games on one card). Measured: +7-12% FPS. GDDR7 corrects its own errors: if FPS **drops** when memory goes up, step back |
| G4 | Or undervolt (cooler, same FPS) | Afterburner curve editor: flatten the curve at about 2900-3050 MHz / 0.950-0.985 V (one RTX 5080 held 3068 MHz at 965 mV, -20 W) | Same FPS or better in LexBench, no crashes |
| G5 | Check the gain | LexBench in a GPU-bound game (high settings, 1440p/4K) before and after | ≥3% average FPS, no new stutter |

Base clock (BCLK) above 100 MHz: **Experimental, not in the plan.** On boards without an external clock
generator it also overclocks PCIe (GPU, NVMe), which can corrupt data; GIGABYTE's B850M menu for it is unverified.

After the last step: `msinfo32` must show **Secure Boot State On, BIOS Mode UEFI**, `tpm.msc` TPM 2.0 ready,
and Windows Security > Device security > Core isolation **Memory Integrity On**.

---

## 4. Apply script

`playbook/Apply-Playbook.ps1` (run as administrator):
1. Checks admin rights and Full Language Mode.
2. Creates a System Restore point ("Lex OS playbook").
3. Exports **every registry key** the Extreme preset will touch to `%ProgramData%\LexOS\playbook-backup\<time>\*.reg`
   (services included) and lists them in `keys.txt`.
4. Runs `LexOS.ps1 -Action Apply -Preset Extreme -Force -NoRestorePoint` (Lex OS also records every original
   value in `state.json` for its own undo).
5. Writes a full transcript to `%ProgramData%\LexOS\playbook-backup\<time>\apply.log`, then asks to restart.

Only section 2.1 is applied: all Low/Medium risk, Strong/Mixed evidence (the three Weak rows are kept
because they're harmless and documented). Nothing from 2.2 or section 6.

## 5. Revert script

`playbook/Revert-Playbook.ps1`:
1. Runs `LexOS.ps1 -Action Revert` (exact per-value undo from `state.json`, including services, tasks,
   power plan, NVIDIA profile, devices and NIC settings).
2. Optional `-ImportBackup <folder>`: re-imports the `.reg` files from the Apply backup as a second net
   (use only if the Lex OS undo reported errors).
3. Logs to `%ProgramData%\LexOS\playbook-backup\revert-<time>.log` and reminds you of the restore point (`rstrui.exe`) as the last resort.

---

## 6. High-risk list (kept OUT of the scripts)

| Change | Why it's out | Where it lives |
|---|---|---|
| Memory Integrity (HVCI) off | Breaks FACEIT; Valorant VAN RESTRICTION 5 | Lex OS **Max** (personal testing only) |
| Hypervisor / VBS off (`bcdedit hypervisorlaunchtype off`) | Breaks FACEIT and Vanguard Pre-Check, WSL2, Sandbox | Max |
| Spectre/Meltdown mitigations off | Security; no gain on Zen 5 (skipped on AMD anyway) | Max |
| Defender real-time off | No antivirus; no FPS data | Max |
| Exploit Protection changes (CFG, ASLR, DEP) | VAN 9002 | Never |
| Test signing / nointegritychecks / debug boot | VAN 9101, anti-cheat refuses | Never |
| Disabling Windows Update | Breaks Store, Game Pass, anti-cheat updates | Never |
| Removing Store, Xbox, Gaming Services, WebView2 | Breaks Store/Game Pass/Xbox | Never |
| Global FSO off, global V-Sync off, GPU clock lock | No gain or worse latency (rounds 1-3) | Retired |
| Win32PrioritySeparation, NetworkThrottlingIndex, interrupt moderation off, dynamic tick, LargeSystemCache, TdrLevel 0 | MYTH or harmful (rounds 1-3, D-audit) | Never |
| PBO limits above stock, VSOC > 1.30 V, X3D Turbo Mode | Heat/instability, no gaming gain | BIOS section says no |
| DLSS DLL swaps inside anti-cheat games | Anti-cheat risk | Use the NVIDIA app override |

---

## 7. MYTH list (measured: no gain or harmful)

Win32PrioritySeparation tweaks (already the right default), tiny mouse/keyboard input queues, disabling
dynamic tick, NetworkThrottlingIndex=FFFFFFFF (raises network DPC latency), interrupt moderation off (CPU
interrupt storm), NIC IRQ pinning (breaks RSS), GPU clock locking, IRQ8Priority (Passmark 756.0 vs 748.1),
LargeSystemCache=1, DisableWriteCombining, AutoEndTasks, HungAppTimeout, EnableDynamicBacklog (removed in
Vista), "PerfEnhancement" (doesn't exist), Xbox mode on desktops (0 FPS), large pages (≤2%, games don't use
them), native NVMe driver swap (synthetic only), Dev Drive for games (loses BypassIO). Details: D-audit.md,
F-github-fps.md, research rounds 1-2.

---

## 8. Testing plan

**Tools:** LexBench (PresentMon, CapFrameX math), CoreCycler, TestMem5/OCCT, y-cruncher, HWiNFO (closed
while benchmarking: sensor polling costs FPS).

1. **Before anything:** same driver, same game build, same settings, same scene; GPU at stock; close
   overlays and monitoring apps. Run each game 3 times (60-90 s), discard the first run (shader warm-up).
2. **BIOS stage:** after each BIOS step, a stress test (section 3) and one LexBench run of a CPU-bound game
   (CS2 or Valorant at low settings). Keep a step only if it's stable and not slower.
3. **Windows stage:** baseline → Apply-Playbook → restart → wait 5 minutes → same 3x runs.
   Keep the result if average FPS improves by ≥1.5% **and** 1% lows by ≥3% (Lex OS noise floors), with no
   metric worse beyond noise.
4. **Experimental tweaks:** `bench\LexTune.ps1 -Game <name>` tests each one on its own, keeps or undoes it
   by the same rule, and re-measures to confirm.
5. **Anti-cheat smoke test (every time the BIOS or Lex OS changes):**
   - `LexOS.ps1 -Action Check`: no FAIL rows (Secure Boot, TPM, VBS/HVCI, IOMMU, Exploit Protection, vgc).
   - Valorant: launch, play a deathmatch. FACEIT: launch the client, join a server or the FACEIT test.
   - Microsoft Store: install a free app. Xbox app: sign in, start a Game Pass game, invite to a party.
   - Windows Update: "Check for updates" completes.
6. **Rollback:** a failed smoke test = `Revert-Playbook.ps1` (or `LexOS.ps1 -Action FixAntiCheat` /
   `-Action FixStore` for the specific problem), restart, retest. BIOS problem = load the last good profile
   (F4) or Optimized Defaults.

---

## 9. Sources (per category, at least 3 each)

**Gaming / CPU / GPU / power (A):**
- https://learn.microsoft.com/en-us/windows-hardware/customize/power-settings/options-for-core-parking-cpmincores
- https://learn.microsoft.com/en-us/windows-hardware/customize/power-settings/options-for-perf-state-engine-perfenergypreference
- https://learn.microsoft.com/en-us/windows-hardware/customize/power-settings/pci-express-settings-link-state-power-management
- https://learn.microsoft.com/en-us/windows-hardware/drivers/kernel/enabling-message-signaled-interrupts-in-the-registry
- https://developer.nvidia.com/rtx/streamline/get-started
- https://github.com/valleyofdoom/PC-Tuning
- https://github.com/ChrisTitusTech/winutil/pull/5000 (global FSO-off removed)
- Full list: research/round3/A-sources.txt (98)

**Background / privacy / services / network (B):**
- https://learn.microsoft.com/en-us/defender-endpoint/common-exclusion-mistakes-microsoft-defender-antivirus
- https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/startupboostenabled
- https://learn.microsoft.com/en-us/archive/blogs/netgeeks/a-word-about-autotuninglevel-tcp-receive-auto-tuning-level-explained
- https://learn.microsoft.com/en-us/powershell/module/netqos/new-netqospolicy
- https://github.com/Raphire/Win11Debloat/wiki/App-Removal
- Full list: research/round3/B-sources.txt (93)

**Settings Lex OS adds or rejects (D):**
- https://github.com/Atlas-OS/Atlas/blob/main/package/Executables/AtlasModules/Scripts/Tweaks/qol/do-not-reduce-sounds.psd1
- https://github.com/Atlas-OS/Atlas/blob/main/package/Executables/AtlasModules/Scripts/Tweaks/performance/disable-sleep-study.psd1
- https://github.com/valleyofdoom/PC-Tuning/blob/main/docs/research.md
- https://learn.microsoft.com/archive/blogs/nettracer/where-have-those-afd-driver-related-registry-dynamicbackloggrowthdelta-enabledynamicbacklog-keys-gone
- Full list: research/round3/D-sources.txt (78)

**New FPS methods (F):** research/round3/F-sources.txt (44)

**BIOS / hardware / anti-cheat (H):**
- https://download.gigabyte.com/FileList/Manual/mb_manual_b850m-gx-wf6e-ds3h_1004_e.pdf
- https://download.gigabyte.com/FileList/Manual/mb_manual_amd600series-bios_e_261019.pdf
- https://skatterbencher.com/2026/01/28/skatterbencher-97-ryzen-7-9850x3d-overclocked-to-5860-mhz/
- https://support.riotgames.com/riot/penalties/error-van-restriction
- https://support.riotgames.com/riot/client/error-van-9002
- https://support.riotgames.com/riot/client/secure-boot-guide
- Full list: research/round3/H-sources.txt (57)

## What still needs checking on the real PC

- The † BIOS paths (screenshot them with F12 on F11e).
- Whether F11e is labelled beta on GIGABYTE's page; the RAM die (M or A) with HWiNFO SPD.
- That the PC's Windows licence is Pro (Home works too; build the matching edition).
