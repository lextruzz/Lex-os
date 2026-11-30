# Gaming OS teardown (round 4)

Date: 2026-11-30. Sources: `OS-sources.txt`; `[S12]` refers to its numbered list.

- **Downloads.** Everything downloaded went into `scratchpad/round4/dl/`, and nothing was executed:
  - eight cloned GitHub repos;
  - one AME playbook (FSOS-X), checked against its published SHA-256;
  - one Google Doc export.
- **What was not downloaded.** No ISOs, torrents or warez. The FoxOS ISOs on archive.org are modified Windows images, so they were left alone.
- **Rules applied.**
  - Anything that breaks Valorant (Vanguard) or FACEIT is out, even if it helps.
  - Items Lex already removed in round 3 (REGISTRY-AUDIT.md, D-audit.md) are not re-proposed unless new measured evidence turned up.

## 0. Bottom line

1. **No public FoxOS 25H2 or XillyOS config exists.**
   - **FoxOS:** the 25H2 build SYNEZ tested is distributed through Discord only. Its public 2024 post-install script (FoxOS v3, [S4]) and the developer's guide [S5] were read instead.
   - **XillyOS** is sold as a live install session [S28].
   - **SapphireOS** publishes its full source, including the 25H2 post-script deleted in May 2026 [S1–S3].
2. **The common factor in the OSes with good lows is security, not a secret tweak.**
   - SapphireOS, FoxOS, KernelOS and XOS by default:
     - turn off VBS/HVCI and the hypervisor;
     - turn off process mitigations;
     - remove Defender;
     - stop Windows Update.
   - KernelOS itself says it "does not support FACEIT" [S12]. Its Valorant fix is "turn HVCI back on" [S14].
   - **None of this is allowed for Lex** below Max, and Max already has it.
3. **The measured cost of that lever is smaller on this hardware than the marketing implies.**
   - On a Zen 4 CPU, which has GMET, Memory Integrity off gave:
     - +1.7% average FPS in CS2;
     - a worse 1% low in CS2 (167.3 on, 158.6 off);
     - +6.6% 1% low in Cyberpunk [S50].
   - Microsoft says HVCI is only expensive on CPUs without MBEC/GMET [S43]. That means pre-Kaby Lake Intel and pre-Zen 2 AMD.
4. **SYNEZ's own data cannot single out FoxOS or SapphireOS.** Re-tabulated from the CapFrameX files ([L1], same 595.97 driver, 2 runs each):

| Game | FoxOS | SapphireOS | FrameSyncOS | KernelOS | XillyOS | Stock Win 11 (576.88 driver) |
|---|---|---|---|---|---|---|
| CS2 1% / 0.1% low | **266.9** / 148.7 | 218.0 / **149.6** | 243.8 / 96.9 | 207.0 / 68.7 | 200.5 / 80.2 | 90.9 / 13.2 |
| Valorant 1% / 0.1% | 986 / 672 | 992 / 883 | **1012 / 845** | 956 / 724 | n/a | 839 / 378 |
| Fortnite 1% / 0.1% | 386 / 208 | 390 / **295** | 378 / 283 | **394** / 272 | 390 / 254 | 393 / 251 |
| Overwatch 4K 1% low (spikes >10 ms per min) | 122 (15) | 128 (11) | **79 (270)** | **69 (307)** | n/a | 174 (2.75) |

   - **The ranking changes with every game.** In Fortnite the five same-driver OSes sit within 4% of each other, and stock Windows is in the middle of them.
   - **Every same-driver "gaming OS" lost to stock, Atlas and Revi in GPU-bound Overwatch.** It lost by 26–60% on 1% lows.
   - **FoxOS and SapphireOS were simply the only two without a collapse.** KernelOS and FrameSync had 270–307 frame-time spikes per minute there, against 2.75 on stock, with run spreads of 16–18%.
   - This fits the round-3 conclusion: driver and overclock dominate, and OS-only differences are about ±4–8% and inconsistent.
5. **The best new evidence is about what these projects removed.**
   - Chamber, KernelOS, FSOS-X, Atlas, DomainOS, ReviOS and FoxOS's own script all document reversals.
   - Almost every reversal confirms a choice Lex already made (section 4).
   - Only a handful of new, anti-cheat-safe items remain (section 5). All are small and unmeasured except the Compat checks, which are read-only.

## 1. What each OS is and what could be read

| OS | Public config? | Base (SYNEZ run) | VBS/HVCI | Defender | Windows Update | Valorant / FACEIT |
|---|---|---|---|---|---|---|
| **SapphireOS** (HickerDicker) [S1–S3] | Yes: full ISO source, the 25H2 post-script and an AME playbook | 11 Pro 25H2 (26200) | Off: `hypervisorlaunchtype off`, `vsmlaunchtype Off`, `integrityservices disable`, `isolatedcontext No`, `vm no` | Removed (`NoDefender.cab`) | Paused to 2050; WaaSMedic and UsoSvc disabled | FACEIT: no (VBS off; ships "Enable DEP (needed for faceit)" toggles). Valorant ran in SYNEZ's test |
| **FoxOS** (CatGamerOP) [S4–S6] | Partly: the v3 2024 script and the post-install guide; the 25H2 build is Discord-only | 11 Pro 25H2 (26200) | Off: `hypervisorlaunchtype Off`, `vsmlaunchtype Off`; guide says "hyperV is stripped" | n/a in the script | n/a | Guide: process mitigations "might break Valorant"; v3 also sets `nx alwaysoff`, `EnableCfg=0` |
| **KernelOS** (K3rnelPan1c) [S9–S22] | Docs, changelog and toolbox docs only | 11 IoT Enterprise LTSC 25H2 | HVCI off by default; the Toolbox can re-enable it [S14][S15] | Removed (AiO) [S13] | Paused indefinitely | "Does not support FACEIT" [S12] |
| **XillyOS** [S27–S28] | No (paid session) | 11 IoT Ent 23H2 (22631) | unknown | unknown | unknown | "anti-cheat keeps working" (claim only) |
| **FrameSyncOS / FSOS-X** [S23–S26] | Yes: `.apbx`, password `malte` | 11 Home 24H2 (26100) ISO | Opt-in only (`disable-mitigations`, `remove-hyperv`, both unchecked) | Option | Kept | Fine with the defaults |
| **XOS** (imribiy, credited by SapphireOS) [S32] | Yes (AME playbook) | n/a | Off by default (tied to the default "Disable Defender") | Off by default | Configured | Breaks FACEIT by default. Also sets `FeatureSettingsOverride=3` and all process mitigations off, always |
| **EXM OS** [S29–S31] | No (Discord) | 23H2–26H2 | not stated | "recommended to keep" | user choice | not stated |
| **G-Lite** [S40], **Ghost Spectre** [S41] | No: video only, or closed ISOs | – | – | Spectre has Defender and no-Defender variants | – | – |
| Atlas [S33], ReviOS [S34] | Yes (covered in round 1/3; updates below) | 25H2 | Atlas: opt-in "Disable VBS" | kept/opt | kept | ReviOS re-enables CFG for `vgc.exe` |
| 2026 "honest" playbooks: DomainOS [S36], Chamber [S37], UltraOS [S35] | Yes | 25H2/26H2 | Kept (Chamber/UltraOS: opt-in, with an anti-cheat warning) | Kept | Kept | Safe by design |

## 2. Why FoxOS and SapphireOS may have had better lows

What the two share in their readable configs:

- **Security off.**
  - VBS/HVCI and hypervisor off.
  - Process mitigations off (system mask plus IFEO on dwm, csrss, svchost and others).
  - DMA remapping opted out.
  - FoxOS v3 also has Spectre/Meltdown off, CFG off and `nx alwaysoff`.
  - SapphireOS 25H2 dropped `nx AlwaysOff`, `useplatformtick` and `loadoptions DISABLE-VBS` from its 25H2 script. It kept the rest.
- **Timer.** `bcdedit /set disabledynamictick yes`.
- **Storage idle.**
  - StorPort `EnableIdlePowerManagement=0`.
  - `EnableHIPM/EnableDIPM/EnableHDDParking=0`.
  - Disk `CacheIsPowerProtected=1`.
  - FoxOS: `IoLatencyCap=0` on every storage driver.
- **USB/HID idle.** Every `Enum` value named `EnhancedPowerManagementEnabled`, `AllowIdleIrpInD3`, `SelectiveSuspendEnabled`, `D3ColdSupported`, `IdleInWorkingState` and so on is set to 0.
- **Priorities.**
  - `csrss.exe` IFEO `CpuPriorityClass=3` (High).
  - SapphireOS also puts lsass, sihost, sppsvc and fontdrvhost at Idle (1), and launcher web helpers at BelowNormal (5).
- **Scheduler.**
  - FoxOS: `Win32PrioritySeparation=0x18` (long, fixed, no foreground boost).
  - SapphireOS: `0x2A`.
- **Power plan.**
  - SapphireOS `.pow`, parsed:
    - CPMINCORES 100 (cores never parked);
    - idle promote/demote 100/100;
    - boost mode 2 (aggressive);
    - IDLECHECK 200000 µs;
    - PERFCHECK **5000 ms**.
  - FoxOS ships two plans: "IdleOn" and "IdleOff" (C-states disabled).
- **Memory.** `Disable-MMAgent -MemoryCompression` (SapphireOS).
- **Services.** SapphireOS disables about 250 services and drivers. Among them: Themes, FontCache, EventSystem, W32Time, BAM, Tcpip6, NetBT, VSS, WaaSMedicSvc and all Hyper-V parts.
- **Devices.** SapphireOS disables HPET, System Timer, PIC, Numeric Data Processor, AMD PSP, Intel ME and the WAN miniports.

What can and cannot be concluded:

- **Most of those items are unmeasured or harmful.** Section 3 has the evidence for each.
- **The only lever with real published numbers is VBS/HVCI.**
  - Tom's Hardware: up to about 10% average and 15% on 1% lows, on an older test [S51].
  - XDA, Zen 4 with GMET: +1.7–2.5% average, with mixed 1% lows [S50].
  - KernelOS and XOS share this lever, and they did *not* match FoxOS and SapphireOS in Overwatch. So it does not explain the gap between the "custom" OSes.
- **One SapphireOS pattern stands out, but the cause is unproven.** SapphireOS had the lowest CS2 average (674 against 770–794), the best 0.1% low, the fewest spikes, and +16 W CPU power.
  - That fits a plan that keeps cores out of deep idle: idle promote/demote at 100, boost mode aggressive.
  - With 2 runs and no isolation test, this is a hypothesis, not evidence.
- **SYNEZ did not log VBS state, the power plan or services.** Nothing in his files can attribute the lows to a single setting.

## 3. Diff table: setting → who uses it → Lex status → evidence → anti-cheat

Abbreviations for the OSes:

- **Sap** = SapphireOS
- **Fox** = FoxOS v3 / guide
- **Ker** = KernelOS
- **XOS** = imribiy XOS
- **FS** = FSOS-X (FrameSync)
- **Atl** = Atlas
- **Rev** = ReviOS
- **Dom** = DomainOS
- **Cha** = Chamber
- **Ult** = UltraOS

| # | Setting (exact) | Used by | Lex today | Evidence (numbers where they exist) | Anti-cheat | Verdict |
|---|---|---|---|---|---|---|
| 1 | VBS/HVCI off: `DeviceGuard\EnableVirtualizationBasedSecurity=0`, `Scenarios\HypervisorEnforcedCodeIntegrity\Enabled=0` | Sap, Fox, Ker, XOS (default); FS, Atl, Cha, Ult (opt-in) | Max (`memory-integrity-off`, `hypervisor-off`) | XDA Zen 4: CS2 398→405 avg, 1% low 167→159 (worse with it off); CP2077 1% low 116.8→124.5 [S50]. Tom's: ~10% avg, up to 15% 1% low (older test) [S51] | **Breaks FACEIT**; Valorant on some accounts [S48][S49] | Keep at Max. Add Compat check #R2 |
| 2 | `bcdedit hypervisorlaunchtype off`, `vsmlaunchtype Off`, `integrityservices disable`, `isolatedcontext No`, `vm no` | Sap, Fox; FS (opt) | Max; Compat FAILs `vsmlaunchtype Off` | same lever as #1 | Breaks FACEIT | Out |
| 3 | All process mitigations off (kernel `MitigationOptions` mask of 2s, plus IFEO on dwm/csrss/svchost/lsass…) | Sap, XOS (always), Fox guide (opt "might break Valorant"), Atl (opt) | No; Compat FAILs Exploit Protection | No game numbers | VAN 9002 / Vanguard needs CFG (Rev re-enables CFG for `vgc.exe`) | Out |
| 4 | `FeatureSettingsOverride=3/Mask=3` (Spectre/Meltdown) | XOS (always), Fox v3 (`33554435`), FS (opt), Sap (InSpectre) | Max (Intel only) | none new | FACEIT needs Meltdown fix on Intel | Out |
| 5 | `bcdedit nx AlwaysOff` | Fox v3, Sap Win10 script (dropped from the 25H2 script) | Compat FAIL | – | Riot lists NX off as a cause of VAN RESTRICTION [S48]; Sap ships "Enable DEP (needed for faceit)" | Out |
| 6 | `EnableCfg=0`, `DisableExceptionChainValidation=1`, `KernelSEHOPEnabled=0`, `DisableTsx=1` | Fox v3, Sap (SEHOP chain); Ker removed `KernelSEHOPEnabled` in v1.4 | No | – | CFG needed by Vanguard | Out |
| 7 | `HKLM\SYSTEM\CurrentControlSet\Control\CI\Config\VulnerableDriverBlocklistEnable=0` | Sap ("RW Fix", also in the 25H2 script), FS (opt); Fox v3 left it commented out ("breaks the Finals"); Ker re-applied it in v1.5 | **Not checked by Compat** | Fox developer's own note: breaks THE FINALS | Weakens a protection that anti-cheats rely on | **Add a Compat check (R1)** |
| 8 | DMA remapping opt-out: `Services\<drv>\Parameters\DmaRemappingCompatible=0`; `PolicyManager\default\DmaGuard\DeviceEnumerationPolicy\value` | Sap (all drivers), XOS (all except NIC drivers, with backup), Fox v3 (pci, storahci, stornvme, USBXHCI) | Compat only checks hardware DMA availability | none | FACEIT: "VBS to support IOMMU"; Riot checks BIOS IOMMU only [S48][S49] | Out; **add a Compat check (R1)** |
| 9 | Rename `System32\mcupdate_AuthenticAMD.dll` / `mcupdate_GenuineIntel.dll` | Sap (Win10 script only); Fox v3 left it out ("NOT APPLIED") | No | – | Security/stability | Out; Compat check (R1) |
| 10 | Defender removed; Windows Update paused/removed | Sap, Ker, XOS (default) | Experimental RT-off only; WU kept | Cha removed its Defender-off option: Tamper Protection makes it a no-op, and the cost is in load times [S37] | Ker: FACEIT needs updates [S12] | Out |
| 11 | `bcdedit /set disabledynamictick yes` | Sap, Fox v3, XOS (desktops). **Removed** by Cha 1.2.2 ("known regressions on modern hardware") and Rev ("breaks ROG Ally sleep, #167") | Compat WARN; removed round 2 | CS2: 1% low 307.9 vs 310.6, avg 825→831 (noise) [S57]; vendor "20–30%" claim has no data [S58] | none | Keep Lex as is |
| 12 | `useplatformtick yes` | Sap Win10 (dropped in 25H2); Fox v3 (commented out); Cha (removed) | Compat WARN | – | none | Keep |
| 13 | `tscsyncpolicy legacy` / `Enhanced` | Fox v3 commented out Legacy: "Makes polling rate worse"; Cha sets Enhanced (the default) | Compat WARNs on any value | Fox developer note | none | **Small Compat refinement (R8)** |
| 14 | Timer resolution task + `kernel\GlobalTimerResolutionRequests=1` | FS (fresh installs), Atl (toggle, default off). **Removed** by Cha: no CS2/Fortnite win recorded | Experimental `timer-service` | none new | none | Keep Experimental |
| 15 | `kernel\SerializeTimerExpiration=1` | FS, Sap (toggle) | Skip (D-audit #22, undocumented) | none | none | Skip |
| 16 | `Win32PrioritySeparation` | Fox 0x18, Dom 0x18, Sap 0x2A, XOS/Atl/Rev/Ult 0x26, FS 2 (default), Ker Toolbox | Removed (default) | **Dom's own A/B (CS2, 19.11.2026): 0x18 vs 0x26 within run-to-run spread** [S36] | none | Skip (re-confirmed) |
| 17 | `Disable-MMAgent -MemoryCompression` | Sap, Rev (`final.yml`), XOS (desktops), Ult (opt, ≥16 GB, "only sensible with 16 GB+") | Via Experimental `sysmain-off` | No frametime data found [S59]; round 3: MW2 Server-vs-client case, since patched | none | No change |
| 18 | `DisablePageCombining=1`, `DisablePagingExecutive=1` | XOS (PC), FS (PE), Cha (PE ≥8 GB). **Ker reverted both to default in v1.5.1**; Ult calls them placebo | Skip | none | none | Skip (re-confirmed) |
| 19 | `Control\SvcHostSplitThresholdInKB=0xFFFFFFFF` | Sap, FS, Ker ProLite; XOS 3670016; Sap/Atl playbooks use per-service `SvcHostSplitDisable` excluding Xbl/Xbox services | Experimental, 12 GB or less | memory only | Xbox breakage when global | Keep |
| 20 | Mass service/driver disable (~250 on Sap) | Sap; Fox "Bare services" **removed for breaking the OS** [S5]; Ker: printer removal broke EAC, Magnifier removal broke Fortnite [S10]; Dom 1.5–1.6 reverted | 6 services to Manual | none | EAC/Fortnite breakage documented | Keep Lex |
| 21 | Device Manager disables: HPET, System Timer, PIC, NDP, AMD PSP, Intel ME/SMBus, ACPI Processor Aggregator, ACPI Wake Alarm | Sap; XOS (desktops: HPET, ACPI Processor Aggregator, ACPI Wake Alarm, AMD Crash Defender, Intel PMT) | `devices-off`: kernel debug NIC + beep | none. Atl keeps ACPI Processor Aggregator on purpose ("Windows uses it to idle logical processors as a thermal mitigation") [S33] | AMD PSP/fTPM interaction unverified | Skip; Compat INFO (R1) |
| 22 | `Enum\…\Device Parameters` power values = 0 (`EnhancedPowerManagementEnabled`, `AllowIdleIrpInD3`, `SelectiveSuspendEnabled`, `DeviceSelectiveSuspended`, `D3ColdSupported`, `WdfDirectedPowerTransitionEnable`, `IdleInWorkingState`…) | Sap, Fox v3, XOS (desktops, with backup). **FS recalled it**: it left "some mice and keyboards dropping out until they were replugged", plus ping-spike reports [S24]. **Atl refuses** ("the driver framework owns" them) [S33] | Lex uses `MSPower_DeviceEnable` only | none | none | **Do not add**; Compat INFO (R1) |
| 23 | MSI mode for USB, SATA/IDE, GPU, NIC | Sap (all four), XOS (IDE, GPU, NIC), Fox guide (MSI utility) | Experimental (GPU + NIC) | none new | none | Keep |
| 24 | NIC interrupt moderation off / `ITR=0` | Sap; Ker "Low Latency" profile (its "Gaming" profile keeps Adaptive) | Kept on (djdallmann xperf) | none new | none | Keep |
| 25 | NIC power keywords (`*EEE`, `EnableGreenEthernet`, `ULPMode`, `PowerDownPll`, `PnPCapabilities=24`…) | Sap, XOS, FS | `nic-latency` + `device-power-saving-off` | – | none | Parity |
| 26 | TCP: `TcpAckFrequency`/`TCPNoDelay`, autotuning disabled, `initialRto=2000`, timestamps off | Fox, XOS (ACK/NoDelay); Fox guide (autotuning off: "will drastically reduce your download and upload speed"); Sap (netsh). **Cha removed** `TcpNoDelay`/AFD windows ("game netcode is UDP") | Skip + `net-defaults-repair` | – | none | Keep |
| 27 | Per-game DSCP 46 policy | Sap ("Auto DSCP & FSE.bat"), Ker Toolbox | `game-qos` Performance | – | none | Parity |
| 28 | Storage: StorPort `EnableIdlePowerManagement=0`, `EnableHIPM/DIPM=0`, `IoLatencyCap=0`, disk `CacheIsPowerProtected=1`, NVMe idle timeouts 0 in plan | Fox (all), Sap (all but IoLatencyCap), XOS (NVMe timeouts). **Atl removed** the NVMe idle-timeout zeros | None | No game numbers; write-cache flag risks data loss on power cut | none | Skip |
| 29 | Processor plan: CPMINCORES 100; **idle promote/demote 98–100**; PERFCHECK 5000 ms / 20 ms | Sap (100, 100/100, 5000 ms), XOS (100, 100/100), FS AMD plan (98/98, 20 ms). **Atl removed its 200 ms PERFCHECK** ("CPU slower to respond… Balanced uses 15 ms") [S33] | Balanced base + EPP 0 + throttle off; CPMINCORES in Extreme | none | none | Idle thresholds → Experimental candidate (R6). Never touch PERFCHECK |
| 30 | IFEO `PerfOptions\CpuPriorityClass`: csrss 3, lsass/sihost/sppsvc/fontdrvhost 1, launcher web helpers 5 | Fox, Sap, Ker option (csrss); Sap, FS (Idle list); Sap (helpers). **Cha removed** sihost/RuntimeBroker Idle ("overlay and desktop hitching") [S37] | Experimental `game-priority` (games High) | none | IFEO on Riot binaries = VAN 9002 | Web helpers only → R5; never shell or system processes |
| 31 | `HKCU\Control Panel\Mouse\RawMouseThrottleDuration` = 20 (0x14) | Sap (in the reg file), Ker ("background app mouse throttling adjusted", v1.4.3), Dom (old versions; **removed in Toolbox 1.12** as background-only); FS **deletes** all `RawMouseThrottle*` (back to default) | None | Microsoft's July 2023 fix: "throttling and coalescing background raw mouse listeners and capping their message rate" stopped stutter with 1 kHz+ mice [S52]. MouseTester: background interval 7–8 ms → 19–21 ms at 20 [S55]. No frametime data | none (HKCU, user input setting) | Experimental candidate (R3) |
| 32 | Event-log channels off | XOS (every `WINEVT\Channels\*\Enabled=0`, with backup), Ker ProLite ("Disabled all event logs"), Sap (`SleepStudy/Diagnostic`, `Kernel-Processor-Power/Diagnostic`, `UserModePowerService/Diagnostic` via wevtutil), FS (`Superfetch/Main`, `StoreLog`, `PfApLog`; but it writes `Enable`, not `Enabled`, so probably a no-op), Fox v3 (`Kernel-EventTracing/Admin`) | `sleepstudy-off` only | none | none known | Experimental subset (R4); never all channels |
| 33 | MPO off: `Dwm\OverlayTestMode=5` / `GraphicsDrivers\DisableOverlays=1` | Sap (toggle), XOS (default). **FS deletes** `DisableOverlays`, `OverlayTestMode` and `OverlayMinFPS`: DisableOverlays "broke RTSS, Lossless Scaling and frame generation" [S24] | Compat WARN on both; `OverlayMinFPS=0` Experimental | – | none | Keep. FS dropping OverlayMinFPS is a reason to keep `dwm-overlay-fix` Experimental only |
| 34 | TDR: `TdrLevel=0`, `TdrDelay=10–12` | Fox v3 (TdrLevel 0); Ker, FS on AMD, XOS (TdrDelay) | Skip (D-audit #31/#32) | – | none | Keep skip |
| 35 | NVIDIA: max pre-rendered 1, power "max performance", texture "high performance", unlimited shader cache, G-SYNC off; `RMHdcpKeyglobZero=1`, `DisableDynamicPstate=1`, `nvidia-smi -acp 0` | Sap NIP and opt-in scripts; Ker NIP profiles | LLM On, unlimited cache, ASC, highest refresh | round 3: max-perf/texture HP within noise | HDCP-off looks like tampering | Parity |
| 36 | Runtime game session: game High priority, background EcoQoS, C-states off while playing, DWM in MMCSS, GPU priority high; game thread placement | Ker (KRNLGame) [S16]; Dom (DomainScheduler) [S36] | None | No public numbers (Ker's chart is for its "Frame Latency" feature, which it **blocks for anti-cheat games**) | Touching game threads in protected games is risky | Experimental idea, background-only (R7) |
| 37 | HAGS on | XOS, Dom, Ker (incl. "Force"), Lex | Basic | – | none | Parity |
| 38 | FTH off, 8.3 names off, last-access off, hibernate/Fast Startup off, SleepStudy off, WPBT off | most | Lex has all | – | none | Parity |

## 4. What they removed or reverted, and why

| Project | Removed / reverted | Their stated reason | Lex status |
|---|---|---|---|
| Chamber 1.2.2 [S37] | `useplatformtick yes` + `disabledynamictick yes` | "known regressions on modern hardware… popularity in other playbooks is not evidence" | Lex WARNs: confirmed |
| Chamber 1.3.x | `GlobalTimerResolutionRequests=1` | no CS2/Fortnite 1% low win recorded | Lex: Experimental only |
| Chamber | IFEO Idle priority for `sihost.exe`, `RuntimeBroker.exe` | "starving them under game load causes overlay and desktop hitching" | Lex never did it |
| Chamber | `MaintenanceDisabled=1` | stopped SSD retrim | Lex keeps maintenance: confirmed |
| Chamber | `Tcpip\Parameters\TcpNoDelay`, AFD send/receive windows | UDP games unaffected | Lex skips: confirmed |
| Chamber 1.2.1 | `SystemResponsiveness=0` | clamped to 20 | Lex uses 10: confirmed |
| Chamber | Defender-off option | no-op under Tamper Protection; cost only in load times | Lex: Experimental RT-off |
| KernelOS v1.5.1 [S10] | `DisablePagingExecutive`, `DisablePageCombining`, `QueuedPresentLimit`, `SystemResponsiveness` back to defaults; MMCSS profile edits partly removed (v1.4.3) | (not stated) | Lex never set them |
| KernelOS v1.4.1 | timer "set back to TSC" | – | Lex WARNs on HPET/platform clock |
| KernelOS v1.4 / v1.3 | Firewall-disable script; `KernelSEHOPEnabled` | – | – |
| KernelOS v1.5 | HVCI/VBS and vulnerable-driver blocklist re-applied | anti-cheat | – |
| KernelOS (component notes) | Magnifier removal broke **Fortnite**; printer component removal broke **Easy Anti-Cheat** | – | Lex keeps components |
| FoxOS (guide) [S5] | "Bare services/drivers" step | "removed due to being the cause of breaking the OS" | Lex trims 6 services only |
| FoxOS v3 script [S4] | `VulnerableDriverBlocklistEnable=0` | "breaks the Finals" | → Compat R1 |
| FoxOS v3 script | `tscsyncpolicy legacy` | "Makes polling rate worse" | → Compat R8 |
| FoxOS v3 script | microcode DLL deletion; `useplatformtick`; `UserWriteCacheSetting`; services Themes/WSearch/iphlpsvc/QWAVE | commented out / "NOT APPLIED" | – |
| SapphireOS 25H2 script [S1] | `nx AlwaysOff`, `useplatformtick yes`, `loadoptions DISABLE-LSA-ISO,DISABLE-VBS`, microcode rename | dropped compared with the Win10 script (no reason given) | – |
| FSOS-X [S24] | `DisableOverlays`, `OverlayTestMode`, `OverlayMinFPS` deleted on upgrade | DisableOverlays broke RTSS, Lossless Scaling, frame generation | Lex: WARN + Experimental |
| FSOS-X | HID/USB `Enum` power keys created on devices | mouse/keyboard dropouts, ping-spike reports | Lex never did it |
| FSOS-X | audio enhancements disabled on every endpoint | "no way to find or undo it" | Lex never did it |
| FSOS-X | `RawMouseThrottle*` values deleted; `Win32PrioritySeparation` back to 2 | (cleanup to defaults) | – |
| Atlas [S33] | PERFCHECK 200 ms; zeroing NVMe idle timeouts, USB hub/USB3 LPM and display-dim timeouts; per-device `Enum` values | slower CPU response on a Balanced copy; no exact rollback; driver owns the values | Lex: Balanced base, no `Enum` edits: confirmed |
| DomainOS [S36] | `RawMouseThrottleDuration=20`; storage-controller MSI/IRQ edits; `hypervisorlaunchtype off` when virtualization is off in BIOS; mass service disables (1.5–1.6) | background-only effect; boot risk; VBS silently not starting later | – |
| ReviOS [S34] | `disabledynamictick` (deletes it) | "breaks ROG Ally sleep, see #167" | Lex WARNs: confirmed |

## 5. Ranked candidate additions for Lex (anti-cheat-safe only)

Ranked by expected value to a Lex user (safety × likely effect × evidence). Only R1 and R2 have strong grounding; R3–R7 are unmeasured and belong in Experimental with a LexTune A/B.

### R1. Compat: "Leftovers from another gaming OS" rows (read-only, plus a fix hint)

- **Level:** Basic (Compat, menu 7).
- **What to check:**
  - **Vulnerable-driver blocklist off.** `HKLM\SYSTEM\CurrentControlSet\Control\CI\Config\VulnerableDriverBlocklistEnable` = 0 → **WARN**. Fix: set 1 or delete.
    - Who sets it: SapphireOS 25H2, FSOS-X (opt-in).
    - Evidence: the FoxOS developer's note says it "breaks the Finals". KernelOS re-applied it for anti-cheat.
  - **DMA remapping opted out.** Any `HKLM\SYSTEM\CurrentControlSet\Services\*\Parameters\DmaRemappingCompatible` = 0, or `HKLM\SOFTWARE\Microsoft\PolicyManager\default\DmaGuard\DeviceEnumerationPolicy\value` present → **WARN** for FACEIT users.
    - Who sets it: SapphireOS, XOS, FoxOS.
    - FACEIT requires VBS with IOMMU. Riot only checks BIOS IOMMU, so this is INFO when FACEIT is absent.
    - Fix: delete the values; Windows' defaults are absent.
  - **Microcode update DLLs.** `C:\Windows\System32\mcupdate_AuthenticAMD.dll` (or `…GenuineIntel.dll`) missing while a `.old` file exists → **FAIL** (security and stability).
  - **Update and Defender services disabled.** `wuauserv`, `UsoSvc` or `WaaSMedicSvc` Start=4, or the `WinDefend` service missing → **WARN**. KernelOS says FACEIT needs Windows Update.
  - **System devices disabled.** HPET, System Timer, Programmable Interrupt Controller, AMD PSP or ACPI Processor Aggregator disabled in Device Manager (Problem code 22) → **INFO**.
  - **Shell or system processes reprioritised.** IFEO `PerfOptions\CpuPriorityClass` set on `csrss.exe`, `lsass.exe`, `sihost.exe`, `RuntimeBroker.exe`, `fontdrvhost.exe` or `sppsvc.exe` → **WARN**.
    - Chamber: starving sihost/RuntimeBroker causes overlay and desktop hitching.
    - csrss priority is unmeasured.
  - **USB/HID power overrides.** `Enum\HID\*` or `Enum\USB\*\Device Parameters` with `EnhancedPowerManagementEnabled`, `SelectiveSuspendEnabled`, `AllowIdleIrpInD3` or `DeviceSelectiveSuspended` = 0, where the driver didn't create them → **INFO**. FSOS-X documented mouse and keyboard dropouts from these.
- **Risk:** none (reads only).
- **Why it ranks first:** Lex markets itself to people coming from these OSes, and Compat already covers part of this (Exploit Protection, vsmlaunchtype, nx, HPET boot flags, W32Time, RwDrv). These are the remaining gaps.

### R2. Compat: HVCI hardware-assist check, and honest numbers in the Max text

- **Level:** Basic (Compat).
- **Method:** `Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard`.
  - `AvailableSecurityProperties` contains **7** means MBEC/GMET is available [S43].
  - If `SecurityServicesRunning` contains 2 (memory integrity running) and property 7 is absent → **WARN**: "Memory integrity is running in software-emulated mode (Restricted User Mode); this costs more FPS on older CPUs."
  - Otherwise → OK: "hardware-assisted, low cost."
- **Text change in Max:** quote the XDA Zen 4 numbers [S50]. Turning HVCI off gained about 2% average, and 1% lows went both ways. Many users will then keep Valorant/FACEIT working instead of chasing this.
- **Microsoft's October 2026 auto-enable [S44]:**
  - Lex's `memory-integrity-off` sets HVCI `Enabled=0`, which counts as an explicit setting, so it should be respected.
  - Lex should not rely on "default off" anywhere.
- **Anti-cheat:** improves.

### R3. `RawMouseThrottleDuration` (background raw-mouse throttle)

- **Level:** Experimental.
- **Method:** `HKCU\Control Panel\Mouse` `RawMouseThrottleDuration` DWORD **20**. Undo deletes the value.
  - The range 3–20 and the default of about 8 ms come from community sources [S56]. **Microsoft does not document the value: unverified.**
- **Who uses it:** SapphireOS; KernelOS ("adjusted"). DomainOS used it, then removed it. FSOS-X resets it.
- **Evidence:**
  - Microsoft's 2023 fix proves that background raw-input listeners can cause in-game stutter with 1 kHz+ mice [S52].
  - MouseTester shows background apps drop from about 125 Hz to about 50 Hz [S55].
  - No frametime data exists.
- **Risk:**
  - Background tools that read the mouse (input overlays, mouse-button push-to-talk in a background app) get coarser input.
  - The foreground game is not throttled.
- **Anti-cheat:** none.
- **Condition:** suggest it only for 2–8 kHz mice, and say "no measured FPS gain".

### R4. Turn off a few high-rate diagnostic event channels

- **Level:** Experimental.
- **Method:** per channel, read the state first, then disable and record it for undo:
  - read: `wevtutil gl "<channel>"`;
  - disable: `wevtutil sl "<channel>" /e:false`;
  - undo: `/e:true`.
- **Candidate channels** (from SapphireOS and FSOS-X):
  - `Microsoft-Windows-Kernel-Processor-Power/Diagnostic`
  - `Microsoft-Windows-UserModePowerService/Diagnostic`
  - `Microsoft-Windows-Superfetch/Main`, `/StoreLog`, `/PfApLog`
- **Unverified:** whether each channel is enabled by default on 25H2/26H2. Lex must skip any that is already off.
- **Do not copy** XOS's "all channels off": diagnosability, and a gain that was never measured.
- **Same pattern as** Lex's `sleepstudy-off`, which follows Atlas's method.
- **Evidence:** none measured.
- **Risk:** less diagnostic data for troubleshooting.
- **Anti-cheat:** none known.

### R5. Launcher web helpers at BelowNormal priority

- **Level:** Experimental.
- **Method:** IFEO `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\<exe>\PerfOptions` `CpuPriorityClass` DWORD **5**, using the same mechanism as Lex `game-priority`.
  - `<exe>` is one of: `steamwebhelper.exe`, `EpicWebHelper.exe`, `UplayWebCore.exe`, `SocialClubHelper.exe`, `OriginWebHelperService.exe` (SapphireOS's list).
  - The value meaning (5 = BelowNormal, 1 = Idle, 3 = High) is the community-documented IFEO convention.
- **Never apply it to:**
  - Riot binaries (VAN 9002);
  - shell or system processes (Chamber's hitching finding);
  - the game.
- **Evidence:** none measured. Helps only when the CPU is saturated (KernelOS and DomainOS do a dynamic version of this).
- **Risk:** sluggish launcher UI or Steam overlay while a game loads.

### R6. Idle promote/demote thresholds instead of disabling C-states

- **Level:** Experimental.
- **Method:**
  - `powercfg /setacvalueindex <scheme> SUB_PROCESSOR IDLEPROMOTE 100`
  - `powercfg /setacvalueindex <scheme> SUB_PROCESSOR IDLEDEMOTE 100`
  - The aliases are on Microsoft's power-settings pages [S46]. The GUIDs `7b224883-b3cc-4d79-819f-8374152cbe7c` / `4b92d758-5a24-4851-a470-815d78aee119` come from the playbooks: **verify with `powercfg /qh`.** Save the old AC values for undo, as `cpu-idle-off` does.
- **Who uses it:** XOS (100/100), SapphireOS (100/100), FSOS-X AMD plan (98/98).
- **Why it's interesting:** a softer version of `cpu-idle-states-off` that keeps idle states available. It may explain SapphireOS's higher CPU power and best 0.1% low in CS2, but that is not proven.
- **Condition:** skip on laptops and dual-CCD X3D (the same conditions as `cpu-idle-off`).
  - Single-CCD X3D such as the 9850X3D: allowed but flagged, because heat lowers X3D boost. LexTune A/B is mandatory.
- **Never also change:** PERFCHECK (`4d2b0152-…`). Atlas removed its 200 ms value, and SapphireOS's 5000 ms is worse.
- **Anti-cheat:** none.

### R7. Background-only EcoQoS while a game runs

- **Level:** Experimental, a future feature.
- **Idea:** the KRNLGame/DomainScheduler idea, cut down to the safe part.
  - Lex's existing scheduled-task program (LexTimer) or a new one would watch for a known game exe.
  - It would then apply `SetProcessInformation(…, ProcessPowerThrottling, PROCESS_POWER_THROTTLING_EXECUTION_SPEED)` (EcoQoS) to a fixed list of background apps: browsers, Discord when not in voice, launchers' helpers.
  - It would restore them on exit.
  - It must **never** touch the game process, its threads, or anti-cheat processes.
- **Evidence:** none public.
- **Risk:** background apps slower during play.
- **Anti-cheat:** low if game processes are untouched; KernelOS itself refuses its frame-queue feature on anti-cheat games.
- Implementation details are **unverified** and should be prototyped first.

### R8. Compat refinement for `tscsyncpolicy`

- **Level:** Basic.
- **Change:** `Enhanced` is the Windows default (Chamber sets it explicitly), so report it as **INFO**. Keep **WARN** for `Legacy` (the FoxOS developer: "Makes polling rate worse").

### R9. Docs and marketing: "What the other gaming OSes took back"

- **Level:** docs.
- **Content:**
  - the reversal table in section 4;
  - the SYNEZ Overwatch re-tabulation, where KernelOS and FrameSync had 270–307 spikes per minute against stock's 2.75;
  - Chamber's own estimate of realistic OS-only headroom ("roughly 0–3%, almost entirely in 1% lows").
- **Why:** it supports Lex's "no placebo" position with third-party admissions.

### Explicitly not recommended

Each was re-checked this round:

- disabledynamictick
- useplatformtick
- Win32PrioritySeparation 0x18 or 0x2A
- DisablePagingExecutive and DisablePageCombining
- memory compression as a standalone tweak
- per-device `Enum` power values
- NVMe/AHCI idle zeros
- write-cache power-protected
- `IoLatencyCap=0`
- the HPET/PIC/System Timer/AMD PSP device disables
- NIC interrupt moderation off
- TCP ACK/NoDelay
- autotuning off
- TDR changes
- HDCP off
- mass service removal
- SvcHostSplitThreshold max on more than 12 GB of RAM

Also everything that weakens VBS, CFG, DEP, mitigations, the driver blocklist or DMA remapping. Reasons and sources are in sections 3–4.

## 6. What Lex does that none (or almost none) of them do

1. **Anti-cheat health checks in a read-only Compat report.**
   - Lex checks: Secure Boot, TPM, test signing, debug, DEP, VBS running, IOMMU, vsmlaunchtype, Exploit Protection, Riot IFEO overrides, the Vanguard/FACEIT services, W32Time, the RWEverything driver, incompatible DMA drivers, Secure Boot 2023 certificates, and the KSHSP/EAC 1275 error.
   - None of the ten studied OSes ship anything comparable. DomainOS and Chamber verify only their own changes.
2. **Driver-version awareness.**
   - Lex WARNs on the 576.02/576.15 stutter drivers, requires 581.94+ on new builds, and tracks the 595.97 Auto Shader Compilation and 621.01 Advanced Shader Delivery features.
   - SYNEZ's data shows the driver, not the OS, explained CS2 stutter. No gaming OS checks this.
3. **Hardware-conditional tweaks.**
   - Lex keeps Balanced on dual-CCD X3D, skips core unparking there, skips C-state disable on SMT/X3D/Intel, and skips laptops.
   - XOS and SapphireOS branch on desktop vs laptop, but none branch on X3D topology.
4. **Shader-cache care.**
   - Lex excludes the GPU shader caches from Defender, turns on NVIDIA Auto Shader Compilation, and warns before clearing the cache.
   - No studied OS does this; most remove Defender instead.
5. **Measured network defaults.**
   - Lex keeps interrupt moderation on and NetworkThrottlingIndex at its default, and repairs TCP autotuning if another tool turned it off.
   - SapphireOS, FoxOS and XOS ship exactly the items measured as harmful or placebo.
6. **Like-for-like benchmarking guidance and LexBench/LexTune.**
   - None of the gaming OSes publish frame-time evidence.
   - Chamber has a methodology document but no results. DomainOS has one A/B.
7. **Exact per-tweak undo including retired values (`Legacy` fields).**
   - DomainOS (state.json) and Chamber (manifest restore) also do this. The other OSes do not; Atlas and XOS restore Windows defaults, not your previous state.
8. **An offline ISO builder that never removes Hyper-V, VirtualMachinePlatform or HypervisorPlatform**, so VBS stays possible for FACEIT and Vanguard. KernelOS and SapphireOS strip them.

## 7. Limits of this round

- FoxOS 25H2 and XillyOS configs are not public. The FoxOS analysis rests on the 2024 v3 script and the current guide.
- KernelOS and EXM were read from their documentation only.
- G-Lite and Ghost Spectre: nothing technical was public.
- Power-plan GUID names beyond those Microsoft or Atlas document are marked unverified.
- No candidate in section 5 except R1, R2 and R8 has frame-time evidence. All of R3–R7 need LexTune A/B on the 9850X3D before leaving Experimental.
