# Lex OS research 5: low-level latency tweaks and BIOS/RAM tuning
Target rig: Ryzen 7 9800X3D / 9850X3D (single CCD, 96 MB L3 under the CCD) + RTX 5080, Windows 11 24H2/25H2.

Sources: 71 distinct pages opened, numbered in `5-latency-bios-sources.txt` and cited here as **[S#]**.
Confidence: **H** = several independent measured sources agree; **M** = one good measurement or consistent vendor docs; **L** = anecdotal, extrapolated, or forum-only.

Blocked pages: Phoronix, TechSpot/HUB, TechPowerUp, Blur Busters, Neowin, overclock.net, the MSI blog and the ASUS ROG forum all returned 403/402/Cloudflare. Their numbers appear only where a page I *did* open quotes them (for example PCGH/Tom's quoting Hardware Unboxed, or pipedot quoting Phoronix).

---

## 0. TL;DR

1. **The big lever for this rig is the BIOS, not the registry**, and even the BIOS gains are modest because the 96 MB L3 hides memory latency. Typical gains at CPU-bound 1080p:
   - EXPO 6000 over JEDEC 5600: about +2%.
   - PBO + Curve Optimizer: about +2-3%.
   - Tuned 1:1 memory: about +0-3% average and +3-7% on 1% lows.
   - At 4K on an RTX 5080, most of these shrink to 0-2%. [S16][S19][S22-25][S63][S71]
2. **The only Windows tweak with solid, repeatable FPS evidence on Zen 5 is turning VBS/HVCI off**: about +4% average and +3% on 1% lows on 24H2, and up to +17% in single games. Clean 24H2 installs often already have HVCI off. FACEIT and Vanguard can now *require* VBS. [S4][S66][S67]
3. **Several Extreme tweaks are no-ops or slightly harmful on this rig:**
   - `spectre-off`: near no-op on AMD.
   - `foreground-boost`: 0x26 is the client default.
   - `mmcss-games`: the Games task values are unused, and NetworkThrottlingIndex=FFFFFFFF *raises* NDIS DPC latency.
   - `cpu-idle-off`: lowers Precision Boost headroom. Its own source guide says not to use it with PBO or SMT.
   - `dynamic-tick-off` and `timer-global`: Microsoft and the timer researchers say these are for debugging only.

---

## 1. Per-tweak verdicts (Lex OS ids from `src/Tweaks.ps1`)

### Security trade-offs

#### `memory-integrity-off` (HVCI off): **KEEP (Extreme, Security)**. Add an anti-cheat warning and a "probably already off" check. Confidence **H**.
- **ComputerBase, Sep 2024** [S4] (R7 9700X, RTX 4090, 720p, 7 games):
  - Turning HVCI off on **24H2** gave **+3.9% average and +3.2% on 1% lows**.
  - On 23H2 it gave +5.0% / +6.9%.
  - The per-game range on 23H2 ran from -0.2% (Outcast) to **+17.3% (Horizon Forbidden West)**, with Cyberpunk 2077 at +11%.
  - The **clean 24H2 ISO did not enable HVCI by default**. Upgraded or OEM installs often do.
- **ComputerBase 2023** [S2] (R7 5800X, 720p, 14 games): HVCI cost **-6.0% average and -7.7% on 1% lows** (Diablo II R: -12% average, -26% lows).
- **Tom's Hardware 2021** [S11]:
  - R7 5800X: VBS cost -4% and HVCI -3.3% geomean.
  - MBEC (Zen 2 and later) makes HVCI cost almost the same as VBS alone.
  - Microsoft itself says gaming PCs may ship with HVCI off.
- **Tom's Hardware** [S3] (i9-13900K, RTX 4090, 15 games): turning VBS off gave up to +5% at 1080p and +2% at 4K ultra. Flight Simulator gained about 10% average and up to 15% on 1% lows.
- **Tech YES City via The FPS Review** [S5]: 9800X3D and 9950X3D on Windows 11 still trail Windows 10 even with VBS off, so VBS is not the whole Windows 11 gap.
- **Anti-cheat:**
  - Vanguard flags hardware without virtualization as non-compliant, and its VAN:RESTRICTION fix is to turn on Memory Integrity/VBS [S66].
  - FACEIT (2025-2026) requires **IOMMU + VBS + TPM 2.0 + Secure Boot** for a growing share of players (high Elo first) and asks for HVCI when needed [S67].
  - valleyofdoom says the same about Vanguard and FACEIT [S1].
  - Recommended Notes text: "Turn back on if Valorant/FACEIT complain."
- **Expected on 9850X3D + RTX 5080:** +2-5% average and +2-4% on 1% lows at 1080p. About 0-2% at 1440p/4K.

#### `hypervisor-off` (hypervisorlaunchtype off + EnableVirtualizationBasedSecurity=0): **CHANGE**. Split it in two:
- Keep "VBS off" as the gain (registry part).
- Make `bcdedit hypervisorlaunchtype off` a separate optional step with low expected gain.
- Confidence **M**.
- **Evidence that the bare hypervisor costs almost nothing:**
  - With Hyper-V on and Windows running in the root partition, compute benchmarks land within about 0-3% of bare metal ("no discernible impact") [S69].
  - Enabling VirtualMachinePlatform/WSL2 (Windows becomes VM-0) moved Puget's app suite by -2.5% to +0.5%, which is within noise [S68].
- The measured gaming cost comes from **VBS/HVCI** [S2][S3][S4][S11], not from the hypervisor being present.
- Turning the hypervisor off breaks WSL2, Docker and Sandbox. It also *fails* FACEIT's VBS requirement and Vanguard's VBS fix [S66][S67].
- Microsoft's bcdedit docs list `hypervisorlaunchtype Off|Auto` with no performance claim [S42].
- **Expected gain from the bcdedit step on its own:** about 0-1% (**L**: no direct gaming A/B was found).

#### `spectre-off` (FeatureSettingsOverride=3 / Mask=3): **DROP on AMD.** Optional at most on old Intel. Confidence **M-H**.
- **Microsoft KB4072698** [S10]:
  - Override bit 0 is the Spectre v2 (CVE-2017-5715) mitigation and bit 1 is Meltdown.
  - On AMD, **"user-to-kernel protection for CVE-2017-5715 is disabled by default"**. It needs Override 64 or 72 to turn on.
  - Meltdown does not affect AMD [S1].
  - So value 3 changes almost nothing on Zen 5.
- **Phoronix via pipedot** [S7]: Zen 5 is not affected by SRSO/Inception, and **mitigations=off "yields no benefit on Ryzen 9000"** (Linux, about 140 tests).
- valleyofdoom notes that on newer platforms, disabling mitigations can *regress* performance [S1].
- The current Notes text ("often 0-3%") overstates the gain for Zen 4/5. The realistic figure is about 0%.

#### `defender-realtime-off`: not in scope for this pass (no latency/FPS sources gathered).

### Power and CPU

#### `cpu-idle-off` (IDLEDISABLE=1 + CPMINCORES=100): **CHANGE.**
- Remove the idle-disable part, or make it a separate opt-in with a strong warning.
- Keep "cores unparked" as low-risk.
- Confidence **M**.
- **valleyofdoom PC-Tuning** [S1]:
  - Disabling idle states forces C0. It recommends keeping idle states **enabled for most people**.
  - "Avoid disabling idle states with Hyper-Threading/SMT enabled" because single-thread performance usually suffers.
  - "You certainly wouldn't want to disable idle states when relying on Precision Boost Overdrive."
- **Level1Techs** [S13]: Precision Boost sizes the boost budget by how deep the *other* cores can sleep. With no C6, the single-core boost drops. Multi-threaded loads are unaffected.
- **Global C-State Control** should be set to Enabled, not Auto or Disabled, on X3D so that CPPC preferred-core scheduling works [S14] (qualitative).
- **Core parking:**
  - CPMINCORES (GUID 0cc5b647-...) set to 100% disables parking [S56]. That is low risk on a single-CCD chip.
  - Microsoft notes that PPM profiles are tuned by the silicon vendor [S57].
- The 9800X3D/9850X3D is thermally and boost-limited: the 9850X3D runs 7-9 °C hotter than the 9800X3D at stock [S63]. Extra idle heat and a lost C6 budget both work against boost.
- **Expected:** idle disable is about 0 to -2% in lightly-threaded games (**L-M**). Unparking is 0 ± noise.

#### `power-plan` (duplicate of Ultimate/High Performance, USB selective suspend off, PCIe ASPM off): **CHANGE.** Base it on Balanced for Ryzen (keeps AMD PPM tuning) and keep the USB/PCIe tweaks. Confidence **L-M**.
- No controlled single-CCD X3D study comparing Balanced, High Performance and Ultimate exists in the sources I could open.
- Reviewers who post the best X3D numbers test on default plans with the AMD chipset driver installed [S17][S71].
- AMD's chipset package lists the **9800X3D** as supported for the PPM Provisioning File Driver (8.0.0.61), the Ryzen Power Plan and the 3D V-Cache Optimizer [S58][S59]. AMD tunes the Windows PPM for these chips, so overriding with Ultimate removes that tuning for no proven gain.
- Microsoft: "PPM profiles are tuned by Silicon vendors… reach out to your silicon vendor before modifying" [S57].
- The USB selective suspend and PCIe link-state parts are harmless on a desktop. Keep them.
- **Expected difference between plans:** about 0-1% (**L**).

#### `power-throttling-off`: KEEP (harmless). Not researched in depth. Power throttling targets EcoQoS background work [S36].

### GPU and interrupts

#### `hags-on`: **KEEP (Basic).** Confidence **H** for the requirement, **M** for performance.
- **DLSS Frame Generation and Multi Frame Generation require HAGS.** CD Projekt RED: "requires an RTX 40 series card and Hardware-Accelerated GPU Scheduling enabled" [S39]. Windows 11 turns HAGS on by default [S38].
- **PCGH** [S37] (RTX 2080 Ti): up to +4%, otherwise within tolerance. Early drivers had DX12 crashes.
- Lows-related complaints in comments are unmeasured [S38].

#### `gpu-max-clocks` (NVIDIA DisableDynamicPstate=1): **CHANGE.** Make it a per-game "Prefer maximum performance" and Reflex Boost recommendation instead of a global registry lock. If kept, MAKE OPTIONAL. Confidence **M**.
- **djdallmann** [S29]: DisableDynamicPstate=1 holds the card in **P0 regardless of NVCP**, and the author warns it "may cause instability". The registry index (0000) can change after driver installs.
- **NVIDIA's own options:**
  - Power management mode can be set per app ("Prefer maximum performance") [S48].
  - **Reflex Boost** keeps GPU clocks high only when the game is CPU-bound and "reduces latency slightly", at significant power cost [S49].
- On an RTX 5080 (360 W board power class [Tom's 5080 review, power section not readable]), a global P0 lock costs idle power, heat and fan noise all day for a benefit that only shows when the GPU is under-utilized.
- **Expected:** frametime consistency improves slightly in esports titles at very high fps. No measured FPS number exists (**L**).

#### `msi-mode` (MSISupported=1 for display, net and NVMe): **CHANGE.** Detect the current mode first and only write where the device is on line-based interrupts. Skip NVMe, since stornvme uses MSI-X natively. Confidence **M**.
- **valleyofdoom** [S1]: MSIs are faster than line-based interrupts and avoid IRQ sharing. Drivers may disable MSI on purpose, and NVIDIA enables it selectively by architecture. Verify with MSI Utility (negative IRQ) and benchmark.
- MSI-X is required for NIC RSS [S1][S30].
- On RTX 30/40/50 the driver typically already runs MSI (forum claims in the search results only, **L**). The tweak is mostly a no-op that has to be redone after every driver reinstall.
- **Expected:** 0 on this rig unless a device was on INTx.

#### `irq-affinity` (GPU interrupts to CPU 4, NIC interrupts to CPU 6): **MAKE OPTIONAL (off by default)** and change how it works. Confidence **M**.
- Microsoft: DevicePolicy 4 plus an AssignmentSetOverride mask. **"Microsoft recommends using the default policy if applicable"** [S40].
- valleyofdoom [S1]:
  - "You can not manage affinities if you do not know what is running and which CPU(s) they are running on."
  - The ISR and its DPC must stay on the same CPU.
  - For NICs, the RSS base CPU is usually enough, so a separate affinity policy is usually unnecessary.
- **AutoGpuAffinity** [S41] exists precisely because the best core differs per system: it benchmarks each core.
- **Problems with the current code:**
  1. It pins every MSI-X vector of an RSS NIC to one logical CPU (CPU 6), which **defeats RSS**.
  2. Hard-coded logical CPUs 4 and 6 are physical cores 2 and 3 with SMT on, but cores 4 and 6 with SMT off. Game worker threads also land there.
- **Better approach:** GPU only, chosen by AutoGpuAffinity-style measurement. Leave the NIC alone if RSS is available.
- **Expected:** ±1% on 1% lows, system-dependent (**L**).

### Timers

#### `timer-global` (GlobalTimerResolutionRequests=1) and `timer-service` (LexTimer, 0.5 ms): **MAKE OPTIONAL**, merge the two into one tweak, and leave it off by default. Confidence **M**.
- **Microsoft** [S35]:
  - Since 2004, timeBeginPeriod is per-process.
  - On Windows 11, occluded or minimized windowed processes are not guaranteed the resolution.
  - A higher resolution "can reduce overall system performance… prevent power-saving modes".
- **Bruce Dawson** [S33]: the global key is "only suitable for testing" and should not be set on user machines. Programs that need a fast timer should call timeBeginPeriod themselves, and games already do.
- **valleyofdoom** [S1][S34]:
  - The global key is "should only be used for debugging purposes".
  - Favor per-process requests.
  - 0.5 ms is *less precise* than about 0.507 ms; measure with MeasureSleep under load.
  - Restoring global behavior gives up the per-process overhead savings.
- **Code note:** the LexTimer process-throttling call (class 4, ControlMask 4, StateMask 0) correctly opts out of IGNORE_TIMER_RESOLUTION [S36]. But **without `timer-global` the service only speeds up its own process**, so it does nothing for games by itself. The two tweaks must be coupled.
- **Expected:** no measured FPS gain was found. It may tighten frame limiters/Sleep() pacing in old titles. Idle power goes up (**L**).

#### `dynamic-tick-off` (bcdedit disabledynamictick yes): **DROP.** Confidence **M**.
- Microsoft's bcdedit reference: "This option should only be used for debugging" [S42].
- djdallmann tested the useplatformclock/useplatformtick/disabledynamictick family and reached no performance conclusion [S32].
- The forum evidence is anecdotal and conflicting.
- Lex already blocks it when BitLocker is on, which is good, but the expected benefit is about 0.

### Scheduler and MMCSS

#### `mmcss-games` (SystemResponsiveness 10, NetworkThrottlingIndex FFFFFFFF, Games task GPU Priority 8 / Priority 6 / High / SFIO High): **CHANGE.** Confidence **M-H**.
- **Microsoft MMCSS docs** [S45]:
  - **"GPU Priority… This priority is not yet used."**
  - **"SFIO Priority… This value is not used."**
  - With Scheduling Category = High, Priority "is always treated as 2".
  - Only threads that call AvSetMmThreadCharacteristics("Games") are affected.
- **djdallmann** [S31]: "**No threads or process have been observed using this MMCSS task in both old or new games.**"
- **djdallmann** [S30]: setting NetworkThrottlingIndex to FFFFFFFF ("disabled") **notably increased NDIS.sys DPC latency**. The default of 10 gave lower DPC latency.
- **Action:**
  - Remove NetworkThrottlingIndex, or restore it to 10.
  - Drop the Games task edits (dead values).
  - SystemResponsiveness 10 is valid but only affects MMCSS clients such as audio. Keep it optional.
- **Expected:** 0 for games.

#### `foreground-boost` (Win32PrioritySeparation = 0x26/38): **DROP (no-op).** Confidence **M**.
- Microsoft's "Master your quantum" [S43]: the client default 0x02 means default Short + Variable, which is "the same as… 0x26". 0x26 gives 18/6 quanta (3:1), the "Programs" setting [S44].
- It applies live with no reboot [S32][S43].
- The Lex notes promise an effect on 1% lows, but there is nothing to change from the default.

#### `game-priority`, `game-mode`: not researched here. Microsoft has a GameMode PPM profile hook [S57]. valleyofdoom says Game Mode can interfere with priority boosts, so test both [S1].

### Input, network and presentation

#### `input-queue` (MouseDataQueueSize/KeyboardDataQueueSize = 20): **DROP**, or MAKE OPTIONAL with value ≥ 50. Confidence **M**.
- **djdallmann** [S29]: the default is 100 entries (2400 B for the mouse). The value sets a nonpaged buffer size and no latency effect was documented.
- No controlled measurement of a latency gain was found in any source. The opened forum sources are opinions only.
- **Risk:** 20 entries at 8 kHz polling is a 2.5 ms buffer, so inputs can drop when the consumer thread stalls (the Lex Notes already admit this).

#### `nic-latency` (interrupt moderation off, EEE/Green off, flow control off): **CHANGE.** Keep EEE, Green and flow control off. Set interrupt moderation to Low/Medium, or leave Adaptive, instead of Off. Confidence **M**.
- **djdallmann** [S30]:
  - Interrupt moderation Off produced **2.65 M interrupts/s versus 180 k at Medium**.
  - Medium had "the least impact on user experience/gaming while still providing low DPC latency".
- **Intel**:
  - A lower ITR gives lower latency but more CPU load. The default is optimal; don't change it unless verified [S46].
  - "Low latency environments benefit from having Interrupt Moderation disabled" [S47].
- **Magnitude:** these are microsecond-scale effects, irrelevant next to 10-50 ms internet RTT. EEE wake time is ≤16.5 µs (802.3az, from search context).
- **Expected:** 0 measurable FPS change, less than 0.1 ms network latency.

#### `fso-off`: **KEEP (Extreme, already caveated).** Confidence **M**.
- Microsoft: "almost all users who use Fullscreen Optimizations have equal performance to Full Screen Exclusive". Disable per game if you see input lag or a regression [S55].
- Prefer per-exe compatibility flags over a global change.

#### Out of scope this pass (no new evidence gathered)
- `services-extreme`, `svchost-grouping`, `devices-off`, `defender-*`, `ntfs-lean`, `tasks-trim`, `debloat`, `telemetry-*`, `visual-snappy`, `mouse-accel-off`, `game-dvr-off`, `hibernate-off`.

### Summary table

| id | Verdict | Expected effect on 9850X3D + 5080 | Conf. |
|---|---|---|---|
| memory-integrity-off | KEEP (warn anti-cheat, check if already off) | +2-5% avg / +2-4% lows at 1080p, ~0-2% at 4K | H |
| hypervisor-off | CHANGE (VBS-off part only; bcdedit part optional) | VBS off ≈ HVCI result; bcdedit adds ~0-1% | M |
| spectre-off | DROP (AMD) | ~0% on Zen 5 | M-H |
| cpu-idle-off | CHANGE (drop IDLEDISABLE, keep unpark) | idle-disable 0 to -2%; unpark ~0 | M |
| power-plan | CHANGE (Balanced base + USB/PCIe tweaks) | ~0-1% | L-M |
| hags-on | KEEP | required for DLSS FG/MFG | H |
| gpu-max-clocks | CHANGE → per-game Prefer Max Perf / Reflex Boost, or OPTIONAL | small consistency gain, big idle power cost | M |
| msi-mode | CHANGE (detect first, skip NVMe) | ~0 on modern drivers | M |
| irq-affinity | MAKE OPTIONAL (GPU only, measured; never pin RSS NIC) | ±1% lows | M |
| timer-global + timer-service | MAKE OPTIONAL, merge | no measured FPS gain; power cost | M |
| dynamic-tick-off | DROP | ~0 | M |
| mmcss-games | CHANGE (remove NTI=FFFFFFFF and dead Games keys) | ~0; NTI change avoids a DPC-latency regression | M-H |
| foreground-boost | DROP (equals default) | 0 | M |
| input-queue | DROP / OPTIONAL ≥50 | 0, risk of drops | M |
| nic-latency | CHANGE (IM Low/Medium, keep EEE off) | <0.1 ms | M |
| fso-off | KEEP (Extreme, per-game) | old DX9/11 only | M |
| power-throttling-off | KEEP | ~0 on desktop | L |

---

## 2. Windows-level context for Zen 5 (no Lex tweak needed)

- **24H2 branch-prediction fix**:
  - AMD's own testing ran in an admin account, which had optimized branch-prediction code. Normal users got it in 24H2 and in the 23H2 optional update KB5041587 [S8].
  - Hardware Unboxed measured +11% for the 9700X over 40 games at 1080p (Gears 5 +35%, Fortnite +30%) and +10% for the 7700X [S9][S12].
  - KitGuru: 7800X3D +5%, 9950X +13% [S9].
  - ComputerBase: KB5041587 alone gave +5% [S4].
  - **Action for Lex:** require 24H2 or newer, or check that the build is at least 26100. Tom's found no notable difference between 25H2 and 24H2 [S17]. **H**
- **AMD chipset driver**: install it even on a single CCD. The package explicitly lists the 9800X3D for the PPM Provisioning driver and the Ryzen Power Plan [S58]. **M**
- **Methodology**: reviewers' best numbers use EXPO, VBS **off**, ReBAR **on** and 24H2 [S17][S71]. AMD's own claims are with VBS on [S8][S71].

---

## 3. BIOS / RAM guide: Ryzen 7 9850X3D (or 9800X3D) + RTX 5080

Baseline facts:
- The 9850X3D is a 9800X3D binned 400 MHz higher: 5.6 GHz, same 120 W TDP, single CCD, fully multiplier-unlocked [S15].
- It averages +3.3% in games, uses about 31% more power in games [S16], runs 7-9 °C hotter all-core, and sits at about 1.31 V on one thread versus 1.11 V for the 9800X3D [S63].
- **Implication:** the 9850X3D has *less* undervolt/thermal headroom than a 9800X3D. Expect smaller stable Curve Optimizer offsets and treat cooling as part of the tune.

### Step 0: Prep (expected: enables everything below)
1. Flash the latest BIOS (newest AGESA 1.2.0.x).
2. Clear CMOS and load optimized defaults.
3. Windows 11 24H2/25H2 fully updated, AMD chipset driver, current NVIDIA driver.
4. Tools:
   - HWiNFO64 (watch "effective clock" and DIMM temperatures).
   - OCCT.
   - y-cruncher.
   - TestMem5 with the anta777 Absolut/Extreme config, and/or Karhu.
   - CapFrameX or PresentMon/FrameView for game A/B.
5. Record a baseline: three runs each of two or three CPU-bound games at 1080p, plus a 4K run.

### Step 1: EXPO and ReBAR (expected +1.8% vs DDR5-5600 [S71], up to +5-8% vs DDR5-4800 in some titles [S63]). Conf. **H**
1. Buy and use **2×16 GB or 2×32 GB DDR5-6000 CL30 (Hynix A-die/M-die), one DIMM per channel** [S22][S53]. Single-rank beats dual-rank at the same timings [S24].
2. Turn on EXPO I.
3. Check **UCLK = MCLK** (UCLK DIV1 mode = "UCLK=MEMCLK"). Auto keeps 1:1 only up to 6000. A 6400 EXPO kit loads at 1:2 unless you set this by hand [S53].
4. FCLK: leave Auto (2000) for now. Some ASUS EXPO profiles set 2100; drop it to 2000 if unstable [S64].
5. **Above 4G Decoding = On, Re-Size BAR = On, CSM = Off** (ReBAR needs UEFI/GPT) [S1].
   - NVIDIA only uses ReBAR in validated games.
   - Forcing it globally with Profile Inspector gave +8.9% in Port Royal on an RTX 5090, but "can reduce performance in some games" [S52][S1]. Leave the driver default.
6. Run a quick memory test (OCCT Memory 30 min). EXPO is an overclock, so test it too [S53].

### Step 2: PBO + Curve Optimizer (expected +2-3% in games, +4-7% geomean apps). Conf. **H** for magnitude, **M** for the values
- **Measured results:**
  - Tom's: PBO gave **+2.6%** in games on the 9800X3D [S71].
  - SkatterBencher 9800X3D: PBO+EXPO +2.4% geomean, tuned PBO/CO +4.8%, but games only **+0.9 to +2.3%** in those GPU-heavier titles [S19].
  - SkatterBencher 9850X3D: PBO+EXPO +4.5%, tuned about +7% geomean [S18].
- **Settings:**
  1. PBO = Advanced. PPT/TDC/EDC = Motherboard.
  2. **Max CPU Boost Clock Override = +200 MHz.** That is the cap, giving a 5.8 GHz target on the 9850X3D [S18][S64].
  3. PBO Scalar: Auto or 1X to start. Scalar 10X raised all-core voltage by about 35 mV in SkatterBencher's runs [S18][S19]. Only raise it if all-core clocks matter.
  4. **Curve Optimizer, All Core, Negative:**
     - Start at **-15** [S64], then step -5 at a time.
     - Stable values from opened sources: 9800X3D -40 (SkatterBencher, golden-ish chip), -18 and -28 (owners); 9850X3D **-25** [S18][S19].
     - Plan for **-15 to -30 on a 9850X3D**. The 9850X3D's CO is limited by its weakest core (core 7 sat about 125 MHz behind core 1 in SkatterBencher's sample [S18]), so per-core CO can gain a few more steps.
  5. Optional Curve Shaper: SkatterBencher found only "little real-world benefit" on the 9850X3D [S18].
  6. **Avoid fixed-multiplier overclocking** for gaming. It loses single-thread performance (5075 MHz fixed lost up to -9.7% in CPU-Z 1T) and 5450 MHz failed AVX-512 and y-cruncher [S18]. Tom's also recommends PBO over multiplier OC [S70].
- **Stability for CO** (instability shows first in light, bursty loads, not heavy ones):
  - y-cruncher **BKT** and the "all tests" stress (includes VT3), 30-60 min. It found CO instability earliest [S19].
  - **7-Zip benchmark** loop: the earliest failure indicator in SkatterBencher's 9850X3D run [S18].
  - OCCT CPU **SSE and AVX2/AVX-512, small data, variable load**, 30-60 min each [S18][S19].
  - A per-core idle/boost cycler such as CoreCycler (not in the opened sources, community standard) overnight.
  - **Clock stretching:** if HWiNFO effective clock is well below the reported clock, the CO is too aggressive. Back off [S19].
  - Check Event Viewer for WHEA-Logger events, then play real games for several days. Owners report CO instability that synthetic tests miss [S64 search context].

### Step 3: FCLK (expected small: about +0.5-1%). Conf. **M**
- FCLK-UCLK sync matters much less on AM5 than on AM4. Higher FCLK is simply better [S53].
- **Test order:**
  1. **2100**: near-universal [S19].
  2. **2133 / 2167**: most chips; ocinside suggests 2167 at VSOC 1.3 V [S62].
  3. **2200**: some chips (SkatterBencher 9800X3D and igorslab ran 2200 [S19][S22]); hwbusters warns above 2000 may be unstable [S64].
- **VSOC ≤ 1.30 V daily** (BIOS caps after the 7800X3D burn-outs) [S53]. The FCLK sweet spot is around 1.2 V VSOC [S53].
- Stress the fabric with Prime95 Large FFT and y-cruncher VT3 [S60][S62]. Fabric errors can show as WHEA events or audio crackle, not just crashes.

### Step 4: Memory tuning, 1:1 (expected: +0-3% average, **+3-7% 1% lows** in CPU-bound games). Conf. **M-H**
- **Measured results on a 9800X3D + RTX 4090 at 1440p:**
  - Tuned 6400 1:1 vs EXPO: Shadow of the Tomb Raider average about equal with 1% lows **+6%**; CS2 **+3% average / +7% 1% lows** [S24].
  - JEDEC to fully tuned: Cyberpunk 2077 +3% average / +6% lows [S25].
  - TPU-quoted: DDR5-4800 to DDR5-8000 is about +2% average [search context].
  - The thesis on a 9800X3D: **tRFC/tREFI give the largest single gain**, raw data rate the least, and 0.2% lows improve more than averages [S26].
- **Order of work:**
  1. **tREFI** up to about 50000-65535. This is the biggest latency step: ocinside measured 79.5 ns to 68 ns [S62]. It is temperature-sensitive, so keep DIMMs below about 50 °C (heavy airflow over the DIMMs) [S61].
  2. **tRFC** down to about 120-160 ns for Hynix A-die/M-die. Examples: SkatterBencher tRFC1 470 at 8000 [S54]; igorslab notes about 100 ticks of tRFC headroom in their 1:1 profiles [S22].
  3. **tWR 48**, tRTP 12, tFAW 16-32, tRRDS/L 8/12 (tRRDL 12 in [S54]).
  4. Primaries **28-36-36** at 6000/6200. igorslab's daily 6400 1:1 ran 28-37-35-48 at 1.55 V VDD / 1.40 V VDDQ [S22].
- **Data rate:** try **6200 or 6400 at 1:1** only if UCLK 3100/3200 is stable at VSOC ≤1.3 V (most Zen 5 IMCs do 3100, many 3200 [S53]). Otherwise stay at 6000 and tighten timings.
- **2:1 at 8000 or more** only shows isolated gains and is not worth it on X3D [S23].
- **Shortcut:** motherboard presets (ASUS "Hynix 6400" etc.) did most of the work in SkatterBencher's runs [S19][S54]. Find instability by reverting timings in groups [S54].
- **Safe daily voltages:**

  | Rail | Daily range | Notes |
  |---|---|---|
  | VSOC | ≤ 1.30 V | |
  | VDDIO/MC | 1.35-1.40 V | |
  | VDD/VDDQ | 1.35-1.45 V | 1.55 V possible for A-die with good cooling |

  Sources: [S22][S53][S61].
- **Stability tests for RAM** (run CPU at stock or reduced CO first, so CPU errors don't masquerade as RAM errors [S60]):
  1. **TestMem5 anta777 Absolut/Extreme** for at least 3 cycles quick, 10 for daily [S61].
  2. **Karhu** to about 10,000% coverage, or 3-6 h [S54][S61]. Alternatively **OCCT Memory**, 1 h minimum [S54].
  3. **y-cruncher VT3** for about 2 h (IMC/fabric) [S61].
  4. Optional: run FurMark alongside to heat-soak the case and DIMMs, since GPU heat raises DIMM temperature [S61].
  5. Run a few **cold boots** (full power off). Some settings pass warm reboots but fail cold training [S61].

### Step 5: Remaining BIOS switches
| Setting | Recommendation | Evidence / gain | Conf. |
|---|---|---|---|
| Global C-State Control | **Enabled** (not Auto, not Disabled) | Keeps CPPC preferred-core scheduling and C6 boost budget working [S14][S13]; disabling lowers 1T boost | M |
| DF C-states | Auto/Enabled. Disable only to troubleshoot fabric/USB issues | No gain data | L |
| Power Supply Idle Control | Typical Current Idle only if idle crashes | - | L |
| Memory Context Restore | **Disabled while tuning** (it can mask instability [S61]). Afterwards enable *with* Power Down Enable for faster boot (users report 36 s down to 12 s), or keep both off if boots get flaky [S23] | Boot time only, 0 FPS | M |
| SMT | **Leave On by default.** Optionally A/B "X3D Gaming Mode"/"Turbo Game Mode" (= SMT off): Gigabyte measured +3-5% on a 9800X3D [S50]; MSI vendor best case +2% (Metro) to +20% (Far Cry 6) at 1080p on an RTX 4090 [S51]; some games lose; streaming/recording loses badly; valleyofdoom says benchmark per game [S1] | 0-5% typical | M |
| SVM / IOMMU (AMD-Vi) | **Leave On** if you play Valorant/FACEIT or use WSL/VMs (VBS needs SVM; FACEIT needs IOMMU) [S66][S67]. Turn off only on an offline/single-player rig; valleyofdoom notes virtualization can affect memory latency [S1] | ~0-1% beyond VBS-off | M |
| ReBAR / Above 4G / CSM off | On / On / Off | Per-game NVIDIA profile; +0-5% in titles that use it, Port Royal +9% forced [S52] | M |
| PCIe slot speed | Gen5 x16 (Auto), force Gen5/Gen4 only if training issues | - | L |
| ECO / 105 W modes | Not for gaming on X3D. One owner ran PBO +200 with ECO 105 W and FCLK 2067 [S65] | - | L |
| BCLK / eCLK | Skip. Async eCLK + Curve Shaper added about +0.1-0.7% geomean, mostly single-thread synthetics [S18][S19] | ~0 in games | M |

### Step 6: Validate in games
- Use CapFrameX/PresentMon: three runs × two to three CPU-bound titles at 1080p, plus one 4K run. Compare average and **1% / 0.1% lows** against the Step 0 baseline.
- Keep a change only if it beats run-to-run variance (about ±1%) [S1].

### Expected cumulative result (vs stock + EXPO 6000, Windows 11 24H2, VBS on)
| Layer | 1080p CPU-bound | 4K (RTX 5080 GPU-bound) | Conf. |
|---|---|---|---|
| VBS/HVCI off | +3-5% avg, +3% lows | 0-2% | H |
| PBO + CO | +2-3% | 0-1% | H |
| FCLK 2100-2200 | +0.5-1% | ~0 | M |
| Tuned 1:1 memory (tREFI/tRFC/primaries, 6000-6400) | +0-3% avg, **+3-7% 1% lows** | 0-2% lows | M-H |
| SMT off (optional, per game) | -2% to +5% (outliers +20%) | ~0 | M |
| **Total, realistic** | **about +6-12% average, +8-15% 1% lows** | **about 0-4%** | M |

The registry/timer/IRQ "Extreme" tweaks add about 0 on top of this and carry measurable risk (input drops, power, anti-cheat, instability). Lex OS should lead with the BIOS guide, keep VBS/HVCI off as the one strong Windows-side option, and move the rest behind "Experimental (measure with LexBench)".
