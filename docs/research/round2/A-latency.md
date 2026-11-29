# Lex OS research round 2, pass A: the hardcore input-latency and frame-pacing community

64 new sources opened (list: `A-latency-sources.txt`). None of them is in `docs/research/*-sources.txt`. Two pages
opened in this pass turned out to be round-1 sources: the PCGH HAGS test and the 2023 Windows Developer blog. They were
left out of the count and the list; where they are cited below they are marked "(round-1 source)".
Nothing under `/home/user/Lex-os` was changed.

**Classification key.** MEASURED = numbers plus a stated method. CLAIMED = asserted without data.
PLACEBO = tested, no effect. HARMFUL = tested, worse. Verdicts: **ADD** (default or Basic/Performance preset, or a
check or report that changes nothing), **ADD-AS-MAX** (opt-in Max preset only), **SKIP**.

**Access limits.** The proxy returned 403 for Blur Busters forum and static pages, Guru3D (MSI utility v3 thread,
RTSS notes), TechPowerUp (reviews and forums), NVIDIA custhelp (MPO article 5157), wagnardsoft (ISLC), TweakTown,
Linus Tech Tips, ElevenForum and Stack Overflow. GitHub API calls were refused in this session, so GitHub issues were
read as HTML. valleyofdoom/PC-Tuning has no issue tracker and no Discussions tab (0 issues, discussions 404), so the
"issues and discussions" ask was covered through GoInterruptPolicy and TimerResolution issues plus the repo's `bin/`
scripts. "Fuoro" could not be found on GitHub or the web under that spelling. FR33THY's original repo now returns 404.
The copy at `Couwthy/Ultimate-Windows-Optimization-Guide` was read instead and is marked as a copy.

---

## 0. TL;DR

- **Most "hardcore" tweaks still have no published numbers.** xHCI IMOD=0, MPO off, memory compression off, ISLC,
  useplatformtick, tscsyncpolicy, interrupt affinity and USB affinity are all CLAIMED. The only MEASURED results in
  this round are: HPET forced as the QPC source (HARMFUL on some CPUs), 125 Hz vs 1000 Hz polling, 1K vs 8K polling
  and debounce under LDAT, frame limiters (PC latency), HAGS (FPS only), and timer-resolution sleep precision.
- **Best new ADDs are checks, not tweaks.** Warn on leftover bcdedit timer overrides, a left-over MPO kill switch, the
  RWEverything driver (anti-cheat risk), Windows builds that lack the October 2026 mouse-stutter fix, and a mouse on
  a hub or third-party controller. Add an optional xperf DPC/ISR report to LexBench.
- **Lex OS changes suggested:** remove or demote `gpu-max-clocks`, because its own community source, Calypto, now
  says "no longer recommended" and Lex already sets "Prefer maximum performance" in `nvidia-profile`. Keep MSI
  detection, because NVIDIA reportedly turned MSI on by default for older GeForce cards in 580.88.

---

## 1. Per-tweak findings

### 1.1 xHCI interrupt moderation (IMOD) = 0
- **What:** Writes the IMOD interval register (IMODI, bits 15:0, 250 ns units) of every xHCI interrupter to 0 with
  RWEverything. Script: `valleyofdoom/PC-Tuning/bin/XHCI-IMOD-Interval.ps1`, with `$globalInterval = 0x0`,
  `HCSPARAMS` offset `0x4`, `RTSOFF` `0x18`, interrupter address `runtime + 0x24 + 0x20*i`, command
  `Rw.exe /Min /NoLogo /Stdout /Command="W32 <addr> 0x0"`. It does not persist, so it must run at every boot (BoringBoredom
  uses a startup .bat).
- **Evidence:** djdallmann documents the Windows defaults as 1 ms on Win7 and 50 µs on Win8/10. The register reset value
  is 4000 (0xFA0) = 1 ms, and 0 disables moderation. His only "result" is that defaults differ between Windows versions,
  with no latency numbers. The Linux xHCI default is IMOD=160 = 40 µs. The xHCI spec caps a controller at 8,000 IRQ/s.
  Calypto says the Z390/Z490 Win7 backport drivers "require IMOD change for 2KHz+" polling. That is a Win7-driver
  claim and does not apply to Win11's inbox `USBXHCI.SYS`, which already runs at 50 µs (enough for 8 kHz = 125 µs).
- **Class:** CLAIMED. No before/after latency or polling-variance data was published anywhere.
- **Compat:** **High risk.** RWEverything loads `RwDrv.sys`, a raw physical-memory driver. Microsoft's vulnerable driver
  blocklist and HVCI block it. Blur Busters users report "no legitimate way without bypassing HVCI". FACEIT says it
  manually blocks drivers with known vulnerabilities. Vanguard has blocked hardware-utility drivers before (CPU-Z).
  Incompatible with FACEIT (needs VBS+HVCI). Valorant, EAC and BattlEye risk blocks or flags. No Store or Xbox impact.
- **Verdict: SKIP.** Lex does not have it.
- Sources: https://raw.githubusercontent.com/valleyofdoom/PC-Tuning/main/bin/XHCI-IMOD-Interval.ps1 ,
  https://djdallmann.github.io/GamingPCSetup/CONTENT/RESEARCH/PERIPHERALS ,
  https://lists.infradead.org/pipermail/linux-arm-kernel/2017-November/544263.html ,
  https://docs.google.com/document/d/1c2-lUJq74wuYK1WrA_bIvgb89dUN0sj8-hO3vqmrau4/mobilebasic

### 1.2 NEW CHECK: RWEverything / RwDrv driver present
- **What:** In `Compat.ps1`, WARN if `HKLM\SYSTEM\CurrentControlSet\Services\RwDrv` exists or `Rw.exe` is running,
  or if a startup task calls `Rw.exe`. Message: "IMOD/RWEverything driver found; FACEIT/Vanguard may block it."
- **Class:** n/a (diagnostic). Built on the anti-cheat facts in 1.1.
- **Verdict: ADD** (check only).

### 1.3 Disable MPO (multi-plane overlay)
- **What:** `HKLM\SOFTWARE\Microsoft\Windows\Dwm`, `OverlayTestMode` REG_DWORD **5**. Revert by deleting the value.
  Reboot or restart dwm.exe.
- **Evidence:** Microsoft says MPO and direct scanout are "more performant" than composition, and iflip is better
  still. DirectFlip with MPO lets a windowed or overlapped app keep Independent Flip, with about 1 frame latency on the
  waitable-object path. Disabling MPO therefore pushes borderless games that have overlays back to "Composed: Flip".
  Forum reports of that penalty are about 3 ms. SageInfinity: keep MPO "for lower latency"; disable only as a last
  resort. It "may not work on 24H2+". A Microsoft Q&A thread reports the key both failing and working on 24H2.
- **Class:** CLAIMED as a flicker/freeze fix. For latency it is likely HARMFUL in borderless or overlay play (mechanism
  documented by Microsoft; the ~3 ms is anecdotal).
- **Compat:** No anti-cheat impact. Can break Game Bar or overlay presentation modes; no Store impact.
- **Verdict: SKIP** as a performance tweak. Lex does not have it.
- Sources: https://devblogs.microsoft.com/directx/dxgi-flip-model/ ,
  https://learn.microsoft.com/en-us/Windows/Win32/comp_swapchain/comp-swapchain ,
  https://learn.microsoft.com/en-us/windows-hardware/drivers/display/multiplane-overlay-support ,
  https://sageinfinity.github.io/docs/FAQ/mpo ,
  https://learn.microsoft.com/en-us/answers/questions/3881462/how-can-i-disable-windows-mpo-in-2025-(24h2-window

### 1.4 `OverlayMinFPS` = 0 (24H2 DWM partial-redraw fix that keeps MPO)
- **What:** `HKLM\SOFTWARE\Microsoft\Windows\Dwm`, `OverlayMinFPS` REG_DWORD **0**. Revert by deleting the value.
- **Evidence:** A community write-up (PresentMon traces) blames Chromium/Discord partial redraws after alt-tab on
  24H2/25H2/26H2 on DWM moving low-FPS swapchains between "Composed: Flip" and "Hardware Composed: Independent Flip".
  This value disables the minimum-FPS gate. There is no latency data, and Microsoft does not document the value.
- **Class:** CLAIMED (bug fix, not a speed-up).
- **Compat:** None known.
- **Verdict: SKIP** for presets. Possible future item in the "Store & Xbox repair"-style fix menu, offered only when the
  user reports the symptom. Lex does not have it.
- Sources: https://mr-kayz.github.io/RTS-Extra-Docs/docs/issues/DWM-lag-on-Chromium-bug.html ,
  https://sageinfinity.github.io/docs/FAQ/mpo

### 1.5 NEW CHECK: leftover MPO kill switch
- **What:** In `Compat.ps1`, INFO/WARN if `OverlayTestMode` = 5 exists. Message: "MPO disabled by an earlier tweak;
  borderless games lose independent flip. Delete the value unless you need it for flicker."
- **Verdict: ADD** (check only).

### 1.6 HPET / QPC timer source (bcdedit)
- **What the community does:** (a) `bcdedit /deletevalue useplatformclock` (stop forcing HPET), (b) disable the HPET
  device or turn HPET off in BIOS, (c) `bcdedit /set useplatformtick yes`, (d) `disabledynamictick yes`,
  (e) `tscsyncpolicy legacy/enhanced`.
- **Evidence (MEASURED, TimerBench, overclockers.at):** HPET queries cost about 1.4 M calls/s on Broadwell-E vs about
  200 k calls/s on Skylake-X ("~7x slower on X299"). Core i9-10980XE 99th-percentile frame time: **HPET 8.80 ms vs TSC
  1.78 ms**. Another system: HPET 5.16-5.57 ms vs TSC 5.36-5.55 ms (no difference). The author: turning HPET off in BIOS
  or `useplatformclock no` both stop the OS using it. Dynamic tick: "no measurable benefit" from a fixed tick, and more
  idle power. Couwthy/FR33THY copy: "Do not touch useplatformclock, useplatformtick, disabledynamictick, tscsyncpolicy",
  yet the same file goes on to list them, plus a CLAIMED "tscsyncpolicy legacy = less input lag but -10-20 fps".
- **Class:** Forcing HPET (`useplatformclock yes`) = **HARMFUL** on some platforms. HPET off in BIOS or Device Manager
  when Windows is not forcing it = **PLACEBO**. useplatformtick / tscsyncpolicy = CLAIMED. disabledynamictick = PLACEBO
  for latency (already dropped by Lex in round 1).
- **Compat:** None for anti-cheat or Store.
- **Verdict:** Do not add any of these as tweaks (**SKIP**). **ADD a check**: in `Compat.ps1`, parse
  `bcdedit /enum {current}` and WARN if `useplatformclock Yes`, `useplatformtick`, `disabledynamictick` or
  `tscsyncpolicy` is present. Offer the fix `bcdedit /deletevalue <name>`. Lex has neither the tweaks nor the check.
- Sources: https://overclockers.at/articles/the-hpet-bug-what-it-is-and-what-it-isnt ,
  https://www.overclockers.at/printable/number-crunching/the-hpet-bug-what-it-is-and-what-it-isnt_251222/page_2 ,
  https://www.overclockers.at/printable/number-crunching/the-hpet-bug-what-it-is-and-what-it-isnt_251222/page_3 ,
  https://www.overclockers.at/number-crunching/the-hpet-bug-what-it-is-and-what-it-isnt_251222 ,
  https://raw.githubusercontent.com/Couwthy/Ultimate-Windows-Optimization-Guide/main/CONTENT/bcdedit.md ,
  https://github.com/SwiftyPop/TimerResBenchmark (its method says "disable HPET": CLAIMED)

### 1.7 Timer resolution 0.5 ms vs micro-adjusted (0.507 / per-system)
- **Evidence:** tcantenot measured precise-sleep loops. At a 1.0 ms target, the share of time spent spinning was
  **~79% with timeBeginPeriod(1) vs ~18% with NtSetTimerResolution(0.5 ms)**. At 1.1 ms it was 41% vs 19%. This is
  MEASURED for sleep precision only, not latency. Bitsum: since 2004 the setting is per-process unless "apply globally";
  on Win11 minimized/occluded windows aren't guaranteed it; "can't speak to general efficacy". SwiftyPop's
  TimerResBenchmark automates the MeasureSleep sweep (lowest Sleep(1) delta and STDEV); no published table.
  The TimerResolution issue tracker shows only crash/AV false-positive reports (#2, #3, #5, #6) and no regressions.
- **Class:** MEASURED (sleep precision); latency effect CLAIMED.
- **Compat:** None.
- **Verdict:** Lex already has `timer-service` (0.507 ms, Extreme) and `timer-global`. **No change.** Optional later
  idea: a LexBench micro-adjust sweep (ADD-AS-MAX tool), not a preset change.
- Sources: https://tcantenot.github.io/posts/precise_sleep_on_windows/ ,
  https://bitsum.com/apps/process-lasso/docs/rules/timer-resolution/ , https://github.com/SwiftyPop/TimerResBenchmark ,
  https://github.com/valleyofdoom/TimerResolution/issues?q=is%3Aissue

### 1.8 MSI mode (MSI utility v3 / GoInterruptPolicy)
- **What:** `HKLM\SYSTEM\CurrentControlSet\Enum\<id>\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties`
  `MSISupported` = 1 (DWORD).
- **Evidence:** A forum user reports NVIDIA 580.88 enabled MSI by default for GeForce 900/10/16/20/30/40, and that the 50
  series has used MSI since launch (CLAIMED, no release-note proof). GoInterruptPolicy maintainer (#11): MSI-X cannot
  be forced on a device or driver that does not support it, and a commenter says current dGPUs expose only MSI. Calypto:
  on Win7, never enable MSI on inbox EHCI/SATA, because the system won't boot. No latency numbers anywhere.
- **Class:** CLAIMED.
- **Compat:** None for anti-cheat.
- **Verdict:** Lex `msi-mode` (Extreme, skips devices already on MSI) is correct. **No change**; the detection matters more
  now that recent drivers default to MSI.
- Sources: https://forums.flightsimulator.com/t/nvidia-geforce-game-ready-driver-580-88-discussion-thread/731811/17 ,
  https://github.com/spddl/GoInterruptPolicy/issues/11 , https://github.com/spddl/GoInterruptPolicy/issues/12 ,
  https://github.com/spddl/GoInterruptPolicy/issues?q=is%3Aissue

### 1.9 Interrupt affinity (GPU, xHCI, audio to a dedicated core)
- **What:** `...\Interrupt Management\Affinity Policy` `DevicePolicy`=4 + `AssignmentSetOverride` (binary mask), set with the
  MS Interrupt-Affinity Policy Tool or GoInterruptPolicy.
- **Evidence:** Calypto: GPU on a single non-busy core, "usually the last core", found by benchmark. Couwthy: run
  AutoGpuAffinity 3-5 times and pick the CPU that wins 1%/0.1% lows; USB affinity judged by MouseTester spread. No
  numbers published. Calypto: re-apply after every driver update.
- **Class:** CLAIMED (per-system benchmarking required).
- **Compat:** None for anti-cheat. Driver updates reset it.
- **Verdict:** Lex `irq-affinity` is already Max-only. **No change.**
- Sources: Calypto doc; https://raw.githubusercontent.com/Couwthy/Ultimate-Windows-Optimization-Guide/main/CONTENT/affinity.md

### 1.10 Mouse polling rate and debounce (advice, not a registry tweak)
- **Evidence (MEASURED):**
  - NVIDIA: 125 Hz adds **up to 3 ms** on average vs 1000 Hz; DPI does not change latency.
  - Igor's Lab LDAT, n=25: Mouse 1 at 1K **21.0 ms** vs 8K **18.5 ms**; Mouse 2 at 1K 19.1 vs 8K 18.8 ms. With debounce at
    0 ms: 1K **11.4 ms** vs 8K **9.7 ms**. Going from 0 to 1 ms debounce costs 0.9 ms at 1K and 2.0 ms at 8K, so debounce
    can matter more than polling rate. The theoretical average USB gain of 8K is 0.4375 ms.
  - Igor's Lab: Razer Viper 8K wired at 8000 Hz 9.5 ms vs XM1R at 1000 Hz 9.7 ms. Dongle vs cable: 0-1 ms.
  - Igor's Lab part 2: polling should be about 2-4x the refresh rate, so 2-4 kHz for 720 Hz panels. High rates can
    hurt frame times when CPU-bound.
  - Razer: 8 kHz may be too much for CPU-bound PCs; use 4K/2K if there are problems; plug into a native port.
- **Class:** MEASURED.
- **Compat:** None.
- **Verdict: ADD** as guidance in the input section, LexBench or the README: "1000 Hz minimum; 2-4 kHz only with CPU
  headroom; set debounce to the lowest value without double-clicks." Not a registry change.
- Sources: https://www.nvidia.com/en-us/geforce/guides/system-latency-optimization-guide/ ,
  https://www.igorslab.de/latenzen-und-marketing-warum-am-ende-nur-end-to-end-zaehlt-und-warum-8k-polling-in-der-praxis-oft-kleiner-ist-als-die-verpackung/ ,
  https://www.igorslab.de/datenbank-und-charts-fuer-die-latenzen-von-eingabegeraeten/3/ ,
  https://www.igorslab.de/en/pollingrate-latenz-und-die-zukunft-der-eingabe-zwischen-marketingversprechen-und-messbarer-realitaet-fortsetzung-teil-2-2/ ,
  https://www.igorslab.de/kabellose-vs-kabelgebundene-maeuse-latenzunterschiede-messen-nvidia-ldat-v2-im-praxistest/3/ ,
  https://www.razer.com/mena-en/technology/razer-hyperpolling

### 1.11 NEW CHECK: Windows build has the mouse-input fixes
- **Evidence:** In 2023 (KB5027303 preview, then KB5028185) Microsoft began "throttling and coalescing background raw mouse
  listeners and capping their message rate" after measuring "significant stutter" with a 1000 Hz mouse plus background
  listeners. That is vendor-stated with no numbers. In October 2026, **KB5127648** fixed "an issue that could cause mouse
  input to stutter in some games" on 24H2/25H2/26H2 (builds **26100.9711 / 26200.9711 / 26300.9711**).
- **Class:** CLAIMED (vendor-acknowledged bug fix).
- **Compat:** Improves all games.
- **Verdict: ADD** a WARN row in `Compat.ps1` when the UBR is below .9711 on builds 26100/26200/26300: "Install the
  October 2026 update (KB5127648): fixes in-game mouse stutter." Lex has a build check, but not a UBR check.
- Sources: https://www.pcworld.com/article/3260666/microsoft-admits-a-windows-11-bug-caused-mouse-stutter-in-games.html ,
  https://www.thefpsreview.com/2023/07/14/windows-11-update-reduces-game-stutter-with-high-report-rate-mice/ ,
  https://blogs.windows.com/windowsdeveloper/2023/05/26/delivering-delightful-performance-for-more-than-one-billion-users-worldwide/ (round-1 source)

### 1.12 USB controller placement
- **Claims:** Calypto: use the CPU's or chipset's native xHCI (on Ryzen, the on-die CPU controller); avoid ASMedia or other
  third-party controllers and hubs; check in HWiNFO under Bus; MouseTester grouping is "much tighter" on the CPU
  controller. Igor's Lab: "A heavily loaded USB hub can introduce additional jitter". Razer: connect directly to a native
  port and keep dongles away from USB 3 hubs. No numbers anywhere.
- **Class:** CLAIMED.
- **Compat:** None.
- **Verdict: ADD** as a read-only check: walk the PnP parent chain of HID mice (`Get-PnpDeviceProperty
  DEVPKEY_Device_Parent`). INFO if the mouse sits behind a USB hub or on a non-AMD/Intel xHCI (e.g. ASMedia `VEN_1B21`).
  Nothing is changed. Lex does not have it.
- Sources: Calypto doc; https://www.razer.com/mena-en/technology/razer-hyperpolling ;
  https://www.igorslab.de/en/pollingrate-latenz-und-die-zukunft-der-eingabe-zwischen-marketingversprechen-und-messbarer-realitaet-fortsetzung-teil-2-2/

### 1.13 Standby list purging (ISLC / EmptyStandbyList)
- **Evidence:** No frame-time data found in any source. Stories of the Windows 10 1803-era "standby memory" stutter conflict
  on whether it was fixed. RAMMap (Microsoft) is the diagnostic for whether standby memory is actually under pressure.
  Calypto does not recommend it. ISLC also sets a timer resolution, which would fight Lex's `timer-service`.
- **Class:** CLAIMED.
- **Compat:** None for anti-cheat.
- **Verdict: SKIP.** Lex does not have it.
- Sources: https://learn.microsoft.com/en-us/sysinternals/downloads/rammap ; search-level only for wagnardsoft and ghacks
  (403 or not opened).

### 1.14 Memory compression off
- **What:** `Disable-MMAgent -MemoryCompression` (alias `-mc`). The parameter is real but missing from Microsoft's
  description section; revert with `Enable-MMAgent -mc`; reboot.
- **Evidence:** No benchmark found. The TweakTown "numbers told a different story" article was blocked.
- **Class:** CLAIMED.
- **Compat:** None. It raises paging on 16 GB machines.
- **Verdict: SKIP.** Lex does not have it.
- Source: https://learn.microsoft.com/en-us/powershell/module/mmagent/disable-mmagent

### 1.15 NVIDIA "lock clocks" (`DisableDynamicPstate` = 1)
- **What:** `HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\000X`
  `DisableDynamicPstate` DWORD 1.
- **Evidence:** Calypto, the community source of this tweak: **"No longer recommended; use 'Prefer maximum performance' in
  Nvidia Control Panel which works properly and still allows the GPU to downclock when idle."** Since the 10 series the
  core clock cannot be fully locked anyway. valleyofdoom's `limit-nvpstate` goes the other way (limits P-states except for
  listed games) for power. No latency data.
- **Class:** CLAIMED, and deprecated by its own originator.
- **Compat:** None for anti-cheat. Higher idle power and heat.
- **Verdict: SKIP**, and **remove or demote Lex `gpu-max-clocks` (Max)**. `nvidia-profile` already sets Power
  Management Mode = Prefer maximum performance (274197361 = 1), which is the recommended way.
- Sources: Calypto doc; https://raw.githubusercontent.com/valleyofdoom/limit-nvpstate/main/README.md

### 1.16 Frame limiter choice (guidance)
- **Evidence (MEASURED, CapFrameX, 14700K + 4090, 120 Hz, 120 FPS cap, 3 runs):** PC latency was **Reflex+VSync/G-Sync
  17.6 ms**, NVCP Max Frame Rate 19 ms, in-game 20 ms, RTSS Async 20.1 ms, RTSS Front Edge 20.6 ms, Special K Latent Sync
  20.8 ms, **plain VSync 52.1 ms**. Smoothest (STDDEV) was Special K Latent Sync at 2.4, then RTSS Front Edge at 4.6.
  Special K may trip anti-cheat. Reflex Boost made no meaningful difference. Igor's Lab: in a CPU limit (Overwatch, ~325
  FPS) Reflex "can't improve anything". NVIDIA: with G-SYNC, use V-Sync on in NVCP plus Reflex; Reflex overrides Ultra Low
  Latency.
- **Class:** MEASURED.
- **Compat:** Special K and RTSS injection can upset anti-cheat (Special K was named in the test).
- **Verdict: ADD** to LexBench and README guidance: "Reflex on; otherwise in-game cap; NVCP cap is next best; avoid plain
  V-Sync without VRR." Lex `nvidia-profile` forces V-Sync off globally. Keep that, but keep the note that G-SYNC users
  should turn V-Sync back on.
- Sources: https://wccftech.com/how-fps-limiters-impact-gameplay-a-guide/ ,
  https://www.igorslab.de/en/nvidia-reflex-and-boost-vs-frame-limiter-windowed-mode-vs-full-screen-practice/ ,
  https://www.nvidia.com/en-us/geforce/guides/system-latency-optimization-guide/

### 1.17 HAGS (Hardware-accelerated GPU scheduling)
- **Evidence:** PCGH, RTX 2080 Ti, WQHD, driver 451.48: avg FPS up to +4% (RDR2 Vulkan), others within tolerance; more even
  frame times in RDR2 and Doom Eternal. **Crashes/BSOD in Control (RT) and SotTR (DX12) with HAGS on, reproduced on a
  second system.** That was the 2020 driver; no latency measured.
- **Class:** MEASURED (FPS only); latency CLAIMED.
- **Compat:** Needed for DLSS Frame Generation (round 1). No anti-cheat impact.
- **Verdict:** Lex `hags-on` (Basic) stays. **No change.**
- Source (round-1 source): https://www.pcgameshardware.de/Windows-Software-277633/Specials/HAGS-Benchmark-Test-1352947/

### 1.18 Present path: exclusive fullscreen vs flip model
- **Evidence:** Microsoft: Independent Flip plus the waitable object gives about 1 frame of latency (2 frames before the Fall
  Creators Update); ALLOW_TEARING is lower still, even windowed, with MPO. NVIDIA still prefers exclusive fullscreen,
  because composition "adds latency". Igor's Lab LDAT chain: DWM composition adds latency in windowed/borderless mode.
- **Class:** Mechanism documented by the vendors; no new numbers.
- **Verdict:** Lex `flip-model` (Performance) and `fso-off` (Extreme) are consistent with this. **No change.** Reinforces
  the SKIP on MPO-off (1.3).
- Sources: https://devblogs.microsoft.com/directx/dxgi-flip-model/ ,
  https://www.igorslab.de/nvidia-ldat-latency-display-analysis-tool-vorgestellt-und-getestet/2/

### 1.19 NIC interrupt moderation
- **Evidence:** Microsoft: miniport drivers "should turn on this capability by default"; moderation raises per-packet RTT.
- **Verdict:** Confirms Lex keeps it ON in `nic-latency` (round 1 also measured it). **No change.**
- Source: https://learn.microsoft.com/en-us/windows-hardware/drivers/network/interrupt-moderation

### 1.20 NIC driver model for RSS (Duckleeng)
- **Claim:** Intel NetAdapterCx ("Win11") drivers ignore the RSS registry settings, so use the NDIS68 driver to control
  DPC/ISR cores (shown with xperf: `ndis.sys` vs `Wdf01000.sys`). Realtek multi-queue RSS is "unreliable". Microsoft
  says NetAdapterCx polling cuts latency.
- **Class:** CLAIMED (screenshot evidence, no latency numbers).
- **Verdict: SKIP** (driver choice is out of scope; Lex does not pin NIC interrupts after round 1).
- Source: https://raw.githubusercontent.com/Duckleeng/TweakCollection/main/Research/RSS/README.md

### 1.21 DPC/ISR measurement (ETW/xperf, LatencyMon)
- **Method:** valleyofdoom `xperf-dpcisr.bat`: `xperf -on PROC_THREAD+LOADER+INTERRUPT+DPC`, wait 10 s, `xperf -stop`,
  `xperf -i C:\kernel.etl -o C:\report.txt -a dpcisr`. Requires the WPT from the ADK. Microsoft guidance: **DPC < 100 µs,
  ISR < 25 µs** (Example 15; `tracelog -dpcisr -UsePerfCounter`); WPA "DPC/ISR Duration by Module". valleyofdoom `xtw`
  adds per-CPU ISR/DPC totals, intervals and PresentMon metrics. LatencyMon thresholds are for audio (<2000 µs OK, >4000
  unsuitable), so they are the wrong scale for gaming. Calypto's "interrupt-to-DPC average under 0.4 µs" target is
  hardware-dependent ("impossible on Ryzen") and says nothing about frame latency.
- **Class:** Methodology.
- **Verdict: ADD** an optional LexBench "DPC/ISR report" that runs only when `xperf.exe` is on PATH. It changes nothing and
  flags modules with a DPC p99 above 100 µs or an ISR above 25 µs. Lex does not have it.
- Sources: https://raw.githubusercontent.com/valleyofdoom/PC-Tuning/main/bin/xperf-dpcisr.bat ,
  https://learn.microsoft.com/en-sg/WINDOWS-HARDWARE/DRIVERS/devtest/example-15--measuring-dpc-isr-time ,
  https://learn.microsoft.com/en-us/windows-hardware/test/wpt/cpu-analysis ,
  https://raw.githubusercontent.com/valleyofdoom/xtw/main/README.md , https://www.resplendence.com/latencymon_using ,
  https://learn.microsoft.com/de-de/archive/blogs/pigscanfly/isrs-and-dpcs-the-silent-killers

### 1.22 Calypto's guide: other items (all CLAIMED unless noted)

| Item | Exact step | Class | Compat / risk | Verdict | In Lex? |
|---|---|---|---|---|---|
| Processor idle disable | `powercfg -setacvalueindex scheme_current sub_processor 5d76a2ca-e8c0-402f-a133-2158492d58ad 1` | CLAIMED | heat | already Lex (`cpu-idle-off`, only with SMT off) | yes |
| SMT off with 8+ cores; every-other-thread affinity at 6 cores | BIOS | CLAIMED | none | SKIP (BIOS guide only) | no |
| Rename `StartMenuExperienceHost.exe`, `SearchApp.exe` to .old | file rename in SystemApps | CLAIMED | **breaks Start/Search, Store servicing** | SKIP | no |
| Disable DHCP Client, NLA, NSI, Network List, Network Connections after a static IP | `Services\<svc>\Start`=4 | CLAIMED | **breaks Store, Xbox, Teredo/party chat, Apex** | SKIP | no |
| Disable all Exploit Protection mitigations | Windows Security UI | CLAIMED | Vanguard/FACEIT/EAC check mitigations (round 1 compat) | SKIP | no (Lex checks it) |
| Spectre/Meltdown + Downfall off | InSpectre / FeatureSettingsOverride | MEASURED in round 1 | FACEIT on Intel | already Lex (Extreme, skips on AMD) | yes |
| Defender off via PowerRun reg | `DisableDefender.reg` | CLAIMED | Store/Smart App Control | Lex has its own Extreme version | yes |
| NoSteamWebHelper | third-party DLL | CLAIMED | Steam overlay | SKIP | no |
| Reserved CPU sets (12+ cores only) | ReservedCpuSets tool | CLAIMED | anti-cheat threads can starve | SKIP | no |
| Process Lasso: affinity every other thread, ProBalance/IdleSaver/SmartTrim off | app | CLAIMED | Vanguard has flagged injectors before | SKIP | no |
| Remove AMD Crash Defender | rename `amdfender.sys` | CLAIMED | driver integrity | SKIP | no |
| Disable unused PCIe root ports, AHCI channels, USB controllers, GPU HD Audio | Device Manager | CLAIMED | fragile; GPU HDA is needed for HDMI/DP audio | SKIP (Lex `devices-off` stays narrow) | partial |
| FPS cap at the refresh rate or an integer multiple/divisor without VRR (beat-frequency stutter) | game setting | CLAIMED (math is sound) | none | ADD to guidance | no |
| Avoid DSC monitors (slow alt-tab, broken MPO) | hardware | CLAIMED | none | ADD as a note | no |

Source: https://docs.google.com/document/d/1c2-lUJq74wuYK1WrA_bIvgb89dUN0sj8-hO3vqmrau4/mobilebasic

### 1.23 FR33THY guide copy (Couwthy): extra items
- `bcdedit /set nolowmem Yes`, `bootlog no`, `/event off`, `/bootdebug off`, `vsmlaunchtype Off`, `quietboot yes`: PLACEBO
  for latency, or harmful (vsmlaunchtype affects VBS, which FACEIT needs). **SKIP.**
- `Win32PrioritySeparation` = 2 and `SystemResponsiveness` = 10: round 1 already settled these (SystemResponsiveness 10 is
  in Lex). **No change.**
- "Isolate XHCI and audio modules to an underutilized CPU": CLAIMED. Same as 1.9.
- Source: https://raw.githubusercontent.com/Couwthy/Ultimate-Windows-Optimization-Guide/main/CONTENT/post-install.md

### 1.24 GPU idle-clock oddities (context only)
- In 2026 a Win11 Insider build was reported to lock dGPUs at base clock (workaround: Prefer maximum performance), and an
  RTX 5060 was reported stuck in P0 at 145 W idle on 24H2. Both are single reports. No Lex action.
- Sources: https://techcommunity.microsoft.com/t5/windows-insider-program/windows-11-causes-discrete-graphics-cards-to-be-locked-at-their/m-p/4517797 ,
  https://forums.developer.nvidia.com/t/rtx-5060-p0-state-bug-dxgi-reconciliation-failure-bug-4207201/356140

---

## 2. Summary table

| # | Tweak | Exact value / step | Class | AC/Store risk | Verdict | Lex has? |
|---|---|---|---|---|---|---|
| 1.1 | xHCI IMOD 0 | RWE `W32 runtime+0x24+0x20*i 0x0` at each boot | CLAIMED | **High** (FACEIT, Vanguard, HVCI) | SKIP | no |
| 1.2 | RwDrv check | WARN if `Services\RwDrv` exists | n/a | none | **ADD** | no |
| 1.3 | MPO off | `Dwm\OverlayTestMode`=5 | CLAIMED fix, latency HARMFUL (mechanism) | none | SKIP | no |
| 1.4 | DWM min-FPS gate | `Dwm\OverlayMinFPS`=0 | CLAIMED fix | none | SKIP (repair menu at most) | no |
| 1.5 | MPO leftover check | INFO if `OverlayTestMode`=5 | n/a | none | **ADD** | no |
| 1.6 | Forced HPET / bcdedit timer overrides | WARN; fix `bcdedit /deletevalue useplatformclock|useplatformtick|disabledynamictick|tscsyncpolicy` | HPET forced = HARMFUL (8.80 vs 1.78 ms p99) | none | **ADD (check)** | no |
| 1.7 | Timer 0.5/0.507 ms | existing service | MEASURED (sleep) | none | keep | yes |
| 1.8 | MSI mode | `MSISupported`=1 on line-based only | CLAIMED | none | keep | yes |
| 1.9 | IRQ affinity | DevicePolicy 4 | CLAIMED | none | keep Max | yes |
| 1.10 | Polling/debounce guidance | 1 kHz min, 2-4 kHz with headroom, min debounce | MEASURED (LDAT) | none | **ADD (guidance)** | no |
| 1.11 | Mouse-stutter fix check | WARN if UBR < 9711 on 26100/26200/26300 (KB5127648) | vendor fix | none | **ADD (check)** | no |
| 1.12 | Mouse on hub/3rd-party xHCI | INFO from PnP parent chain | CLAIMED | none | **ADD (check)** | no |
| 1.13 | ISLC / standby purge | - | CLAIMED | none | SKIP | no |
| 1.14 | Memory compression off | `Disable-MMAgent -mc` | CLAIMED | none | SKIP | no |
| 1.15 | DisableDynamicPstate | =1 | deprecated by Calypto | none | SKIP; demote/remove `gpu-max-clocks` | yes (Max) |
| 1.16 | Frame limiter guidance | Reflex > in-game ≈ NVCP; no plain V-Sync | MEASURED | Special K = AC risk | **ADD (guidance)** | partial |
| 1.17 | HAGS | HwSchMode 2 | MEASURED (FPS) | none | keep | yes |
| 1.21 | xperf DPC/ISR report | `xperf -on PROC_THREAD+LOADER+INTERRUPT+DPC` … `-a dpcisr` | method | none | **ADD (LexBench, optional)** | no |

**ADD-AS-MAX items this round:** none clear the bar. Every Max-worthy candidate (IMOD, MPO off, memory compression,
ISLC, useplatformtick) either lacks data or carries anti-cheat or compositor risk. The closest is an optional
timer-resolution micro-adjust sweep (1.7) as a LexBench tool.
