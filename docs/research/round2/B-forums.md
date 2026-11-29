# Research B: enthusiast forums, real testing on Windows and driver tweaks

61 new sources opened (listed in `B-forums-sources.txt`; none are in the round-1 `*-sources.txt` lists).

## How readable each site was

- **Blocked to automated reading (HTTP 403, bot check or paid-crawler redirect):** overclock.net (redirects to tollbit), Guru3D forums, Blur Busters forums and blurbusters.com, TechPowerUp forums (slider captcha), ElevenForum, TenForums, Sysnative, MyDigitalLife, Neowin (forum and news), Linus Tech Tips, Tom's Hardware forums, ROG forum, Quasarzone, NVIDIA GeForce forums (load with JavaScript only), Reddit.
  - I used search-result snippets from these sites only as **leads**. They are not counted as opened, and no verdict below rests on a snippet alone.
- **Readable:** Level1Techs, AnandTech forums, HardForum, Overclockers UK (OcUK), NTLite, KVR Audio, the MSFS forums, the NVIDIA developer forums, Blizzard forums, Steam, Microsoft Q&A and Tech Community, GitHub, Bitsum docs, Framework forums and the PC Gamer forums.

**Classification key**
- **MEASURED:** numbers plus a stated method.
- **CLAIMED:** a report with no numbers, or numbers with no method.
- **PLACEBO:** tested, with no effect found.
- **HARMFUL:** documented breakage or a net loss.

**Compatibility key**
- **V:** Valorant/Vanguard
- **F:** FACEIT (needs VBS and IOMMU)
- **E:** EAC
- **B:** BattlEye
- **S:** Microsoft Store
- **X:** Xbox app, Game Bar, Gaming Services and party chat

---

## A. Items to ADD or change

### A1. Skip core unparking on dual-CCD X3D CPUs (change to the existing `cpu-idle-off`)
- **What Lex OS has now:** `cpu-idle-off` (Extreme) sets core-parking min cores = 100% (`0cc5b647-c1df-4637-891a-dec35c318583`).
- **Why it conflicts:** On a 7900X3D, 7950X3D, 9900X3D or 9950X3D, AMD's 3D V-Cache Performance Optimizer parks the frequency CCD while a game runs. It depends on:
  - Game Mode and Game Bar
  - the Balanced plan
  - the AMD chipset driver
  - BIOS "CPPC Dynamic Preferred Cores" set to Auto or Driver
  - Forcing 100% unparked cores defeats this.
- **Evidence (CLAIMED, but every source agrees):**
  - HardForum 9950X3D thread: about a **10% loss** in Arma 3, KCD1 and BG3 when a thread lands on the wrong CCD.
  - HardForum and OcUK: "chipset driver + Balanced + Game Bar, never touch the registry"; Lasso gave lower results than Game Bar in LtMatt's testing.
  - vcache-tray README: the optimizer device fails unless CPPC Dynamic Preferred Cores is Auto/Driver.
  - Sources: https://hardforum.com/threads/amd-ryzen-9-9950x3d-performance-overclocking-and-cooling-thread.2040343/page-3, https://hardforum.com/threads/9950x-core-parking.2037923/, https://forums.overclockers.co.uk/threads/7950x3d-best-setup.18977318/, https://www.github.com/cocafe/vcache-tray
- **Risk:** none for V/F/E/B/S/X. It only removes a tweak on these CPUs.
- **Verdict: ADD** as a condition. Skip `cpu-idle-off` when the CPU name matches `Ryzen 9 (7900|7950|9900|9950)X3D`.
- **Has Lex OS it:** No. Today the tweak applies whenever SMT is off.

### A2. Dual-CCD X3D readiness check (new compatibility-check line)
- **Detect:** the CPU is a dual-CCD X3D.
- **Then check, and warn on each failure:**
  1. Service `amd3dvcacheSvc` exists and is Running (it comes with the AMD chipset driver).
  2. Game Bar (`Microsoft.XboxGamingOverlay`) is installed.
  3. Game Mode is on (`HKCU\Software\Microsoft\GameBar\AutoGameModeEnabled=1`).
  4. The active plan is based on Balanced.
- **Why:**
  - Same sources as A1.
  - OcUK: games Game Bar doesn't recognise go to the frequency CCD; Win+G "remember this is a game" fixes it.
  - HardForum: AMD says to reinstall the chipset driver (or Windows) after moving between CPUs.
- **Classification:** CLAIMED, but AMD-documented behaviour.
- **Risk:** none. It is a check only.
- **Verdict: ADD.**
- **Has Lex OS it:** No.
- **Also:** make sure `debloat` never removes `Microsoft.XboxGamingOverlay` on these CPUs.

### A3. NVIDIA driver vs Windows update regression check (compatibility check)
- **Rule:** if KB5066835 (October 2025 cumulative update) or any later update is installed on 24H2/25H2 and the NVIDIA driver is older than **581.94**, warn "update NVIDIA driver".
- **Evidence (MEASURED):**
  - Digital Foundry, via Notebookcheck: Assassin's Creed Shadows at 4K max with DLSS-Q ran **34 fps before vs 72 fps after** the 581.94 hotfix, and at least a 50% drop in some scenes.
  - Source: https://www.notebookcheck.net/Benchmark-shows-Windows-11-update-dropped-frame-rates-by-50-before-Nvidia-hotfix-driver.1170810.0.html
- **Risk:** none.
- **Verdict: ADD.**
- **Has Lex OS it:** No. `wu-no-drivers` blocks Windows Update drivers, which makes a manual-update reminder more important.
- **Optional extra warning:** on 576.02 or 576.15, warn "stutter reports; 572.83 or a newer driver recommended".
  - Evidence is CLAIMED: many RTX 30/40/50 users in the MSFS 576.02 thread rolled back to 572.83 and became smooth.
  - Sources: https://forums.flightsimulator.com/t/nvidia-geforce-game-ready-driver-576-02-discussion/717031?page=5, https://forums.overclockers.co.uk/threads/the-nvidia-drivers-thread.18512812/page-661, https://hardforum.com/threads/nvidia-driver-issues.2040770/
  - 566.36 was the common stable fallback for 40-series and older, but it does not support RTX 50.

### A4. DWM overlay minimum-FPS gate off: `OverlayMinFPS = 0`
- **Value:** `HKLM\SOFTWARE\Microsoft\Windows\Dwm` `OverlayMinFPS` REG_DWORD `0`. Restart dwm.exe or reboot. Undo by deleting the value.
- **What it fixes:** since 24H2, DWM keeps switching low-FPS Chromium/Electron swap chains (Discord, Edge, VS Code, the Steam overlay) between Composed Flip and Hardware Independent Flip. This causes:
  - partial-window freezes
  - stutter after alt-tab out of a game
  - overlay-related game stutter
  - It keeps MPO on, unlike `OverlayTestMode=5`.
- **Evidence (CLAIMED):**
  - PresentMon present-mode oscillation was observed and became stable after the change. No frametime numbers.
  - Microsoft lists `OverlayMinFPS` as a DWM registry value but documents little about it.
  - Sources: https://mr-kayz.github.io/RTS-Extra-Docs/docs/issues/DWM-lag-on-Chromium-bug.html, https://github.com/memstechtips/Winhance/issues/494, https://sageinfinity.github.io/docs/FAQ/mpo, https://steamcommunity.com/app/3017860/discussions/0/560246171171300732, https://learn.microsoft.com/en-us/windows/win32/dwm/registry-values, https://learn.microsoft.com/en-us/answers/questions/3881462/how-can-i-disable-windows-mpo-in-2025-(24h2-window
- **Risk:** none for V/F/E/B/S/X. It is a DWM policy only.
- **Verdict: ADD** at the Performance level, labelled as a fix for desktop and overlay stutter.
- **Has Lex OS it:** No.

### A5. Page file must stay system-managed (compatibility check, plus a guard)
- **Evidence:**
  - MEASURED: a 32 GB gaming PC showed **39.2 GB committed** (limit 54.4 GB), so with the page file off the commit limit is about RAM size and allocations fail. Microsoft's advice is system-managed.
  - CLAIMED, but repeatable: MSFS on 32 GB crashed to desktop *every time* in VR with the page file off and was fixed by turning it back on. Rust and EFT are known to crash without one.
  - Sources: https://www.windowslatest.com/2026/10/23/should-you-turn-off-the-page-file-on-a-32gb-pc-heres-what-microsoft-actually-recommends-k4l9/, https://forums.flightsimulator.com/t/crash-to-desktop-cause-by-no-virtual-memory/401663
- **Classification:** disabling the page file is HARMFUL.
- **Check:** warn when `Win32_ComputerSystem.AutomaticManagedPagefile` is false and there is no page file, or the page file is smaller than RAM.
- **Verdict: ADD** (check only; never disable the page file).
- **Has Lex OS it:** No.

### A6. High report-rate mouse advisory (LexBench note or tip; no registry change)
- **Evidence (MEASURED):**
  - Godot on a 9950X3D, RTX 5090 and 24H2 with a captured mouse moving fast: average fps by polling rate was 1 kHz **2583**, 2 kHz **1979**, 4 kHz **1778**, 8 kHz **<1 fps** (frametime spikes over 500 ms).
  - Windows sends both `WM_MOUSEMOVE` and `WM_INPUT`, so engines that handle every message choke.
  - Framework forum: a 1000 Hz dongle mouse dropped TestUFO from 60 to 55 fps; 125 Hz fixed it.
  - KB5028185 (July 2023) throttles *background* raw-input listeners, but it cannot fix the game's own handling.
  - Sources: https://godotengine.org/article/fixing-high-polling-rate-mice-on-windows/, https://community.frame.work/t/1000-hz-wireless-mouse-movement-causes-screen-stuttering-windows-11/49595, https://www.windowslatest.com/2023/07/16/windows-11-july-2023-update-delivers-big-gaming-boost-with-reduced-stutter/
- **Advice:** if a game stutters only while the mouse moves, drop the polling rate to 1000 Hz (or 2000 Hz) in the mouse software.
- **Risk:** none.
- **Verdict: ADD** as an advisory text or LexBench tip.
- **Has Lex OS it:** No.

### A7. SysMain off only with 16 GB of RAM or more (change to the existing `services-extreme`)
- **Evidence (MEASURED, single test):**
  - 16 GB PC: no measurable change in boot or app launch; cached memory about 100 MB lower.
  - 4 GB VM: restart 42.8 s to 35.2 s, but **app launch 3.14 s to 8.48 s**.
  - No game load test was done. ElevenForum and NTLite opinions also report "no difference on NVMe".
  - Sources: https://www.windowslatest.com/2026/10/26/everyone-says-disabling-sysmain-speeds-up-windows-11-so-i-benchmarked-it-on-two-pcs-k4l9/, https://ntlite.com/community/threads/casual-gamer-and-windows-11.4245/
- **Classification:** PLACEBO at 16 GB or more; HARMFUL below that.
- **Verdict: ADD** as a condition. Skip disabling SysMain when RAM is under 16 GB.
- **Has Lex OS it:** SysMain is disabled at Extreme for everyone.

---

## B. Items that are ADD-AS-MAX

### B1. Full VBS off, including Credential Guard / LSA isolation
- **What already exists:** Lex OS `hypervisor-off` (Max).
- **Evidence (MEASURED, inside a VM only):**
  - Level1Techs, Witcher 3 under VFIO: Memory Integrity off with VBS still on gave **40-50% of native**. Fully off (VBS off plus `bcdedit /set {current} loadoptions DISABLE-LSA-ISO`) gave **93%+ of native**.
  - Native (non-VM) gains are much smaller:
    - OcUK 9800X3D: about 2% (CLAIMED)
    - HardForum: Time Spy "a little faster"
    - MSFS VR: smoother, average fps unclear
  - Sources: https://forum.level1techs.com/t/rtx-5090-1-2-game-performance-on-vfio-compared-to-native-low-gpu-utilization-other-titles-seem-to-run-fine/240150, https://forums.flightsimulator.com/t/the-fix-that-saved-my-vr-experience/706322, https://hardforum.com/threads/options-to-optimize-gaming-performance-in-windows-11.2039349/, https://forum.level1techs.com/t/psa-zen-branch-prediction-patch-on-win-11-vm/215845
- **Risk:**
  - F breaks: FACEIT needs VBS.
  - V may refuse to start on Windows 11 with VBS off (it needs TPM; VBS rules depend on the build).
  - E, B, S and X are fine.
- **Verdict: ADD-AS-MAX.**
  - The existing Max tweak is correct.
  - Consider adding the `DISABLE-LSA-ISO` load option only for users who run games inside VMs, and verify the result through `Win32_DeviceGuard.VirtualizationBasedSecurityStatus = 0`.
- **Has Lex OS it:** Partly. It has `hypervisor-off` without the LSA-ISO load option.

### B2. Full MPO disable: `OverlayTestMode=5` plus `DisableOverlays=1`
- **Values:**
  - `HKLM\SOFTWARE\Microsoft\Windows\Dwm` `OverlayTestMode` DWORD `5`
  - On 25H2 and later, also `HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers` `DisableOverlays` DWORD `1`
- **Evidence (CLAIMED and conflicting):**
  - TechPowerUp, via snippet: "the old key hasn't worked for about 12 months on W11".
  - Microsoft Q&A: "still works on 24H2".
  - Winhance and winutil use `DisableOverlays` on 25H2 and later.
  - Downsides:
    - It forces Composed Flip, so windowed games lose Independent Flip (higher latency).
    - Resident Evil Requiem crashed with MPO off.
    - Blur Busters reports, via snippet: permanent flicker, and higher input lag that went away when `DisableOverlays` was removed.
  - Sources: https://winutil.christitus.com/code-reference/tweaks/customize-preferences/multiplaneoverlay/, https://github.com/memstechtips/Winhance/issues/494, https://sageinfinity.github.io/docs/FAQ/mpo, https://learn.microsoft.com/en-us/answers/questions/3881462/how-can-i-disable-windows-mpo-in-2025-(24h2-window
- **Risk:** none for V/F/E/B/S/X. The cost is display and latency side effects.
- **Verdict: ADD-AS-MAX at most**, and only as a troubleshooting toggle for flicker or black-screen systems.
  - Prefer A4 first.
  - Never put it in a performance preset.
- **Has Lex OS it:** No. Round 1 documented it but did not ship it.

---

## C. Checked and SKIPPED (or already handled)

| Tweak / feature | Exact value | Class | Evidence | Risk | Verdict | In Lex OS? |
|---|---|---|---|---|---|---|
| Memory compression off | `Disable-MMAgent -mc` (reboot) | PLACEBO | MSFS: one user "seemed less stuttery", another no difference; AnandTech "20 ms less lag" was unmeasured; TPU via snippet "leave it on". No frametime data anywhere. https://forums.flightsimulator.com/t/memory-compression/362259 | Low; costs RAM headroom at 16 GB or less | SKIP | No |
| Prefetcher off | `...\PrefetchParameters\EnablePrefetcher=0` | CLAIMED / PLACEBO | No benchmark found; Windows already tunes for SSD | Low | SKIP | No |
| Page file off | page file disabled | HARMFUL | See A5 | Crashes | SKIP (check added) | No |
| HAGS on | `GraphicsDrivers\HwSchMode=2` | MEASURED but mixed | MSFS: +3-5 fps on a low-end PC; one VR user saw **+40-100% fps with HAGS off** (5800X3D/4090); 24H2 stutter improved with HAGS off for some, but frame generation needs HAGS on. https://forums.flightsimulator.com/t/latest-on-hags/601325, https://forums.flightsimulator.com/t/what-is-the-current-consensus-on-hags/645546, https://forums.flightsimulator.com/t/windows-11-25h2-24h2-and-msfs-observations-insights-issues-and-tips/657704?page=8 | None | Keep as is; add note "turn off if stutter and no frame gen" | Yes (Basic) |
| Optimizations for windowed games | `DirectXUserGlobalSettings SwapEffectUpgradeEnable=1` | CLAIMED | One Tech Community post said turning it *off* fixed 24H2 stutter, and a reply refuted it; Blur Busters (snippet) recommends it on with PresentMon showing Hardware: Independent Flip. https://techcommunity.microsoft.com/discussions/windowsinsiderprogram/fix-for-random-system-stutters-on-windows-11-24h2/4389916 | None | Keep | Yes |
| Auto HDR | `DirectXUserGlobalSettings AutoHDREnable` | CLAIMED near zero cost (HDR on about 2-3% in SotTR) | 24H2 safeguard hold over game crashes (Microsoft confirmed); RTX HDR costs ~10-15% vs Auto HDR "essentially free". https://hardforum.com/threads/microsoft-confirms-auto-hdr-feature-in-windows-11-24h2-update-can-crash-games.2038657/, https://hardforum.com/threads/does-hdr-impact-fps.2018942/, https://forums.overclockers.co.uk/threads/rtx-hdr-for-games.18984090/page-4 | None | SKIP (don't touch; Lex OS already preserves the user's choice) | Preserved |
| VRR toggle | `DirectXUserGlobalSettings VRROptimizeEnable=0/1` | No evidence | Only a 60 fps-cap anecdote on Microsoft Answers (lead); research found nothing measured | None | SKIP | Preserved |
| Fractional VRR refresh vs fps cap | e.g. 71 fps cap at 71.91 Hz | CLAIMED | Once-per-second stutter on 25H2. https://learn.microsoft.com/en-us/answers/questions/5763296/stutter-exactly-every-second-when-cursor-is-used-b | None | SKIP (round 4 already covers the cap formula) | n/a |
| Game Mode | `AutoGameModeEnabled=1` | CLAIMED both ways | Needed for X3D parking and for the AMD optimizer (A1/A2); one LTT test (via snippet) got better CPU-set results with Game Mode off | None | Keep on | Yes |
| CPU Sets / Process Lasso on X3D | CPUSetSetter / Lasso CPU Sets | MEASURED, but conflicting | LTT (snippet): FC6 221/162 to 255/225 avg/min with Game Mode off. HardForum 9950X3D: Lasso slightly worse than Game Bar. OcUK: Lasso lower than Game Bar. https://hardforum.com/threads/amd-ryzen-9-9950x3d-performance-overclocking-and-cooling-thread.2040343/page-3, https://github.com/SimonvBez/CPUSetSetter | E: CPU Sets need fewer rights than affinity (the README claims anti-cheat-safe); Bitsum says anti-cheat blocks affinity/priority changes on protected processes | SKIP (document as an advanced option only) | No |
| Game priority via IFEO | `IFEO\<game>\PerfOptions\CpuPriorityClass=3` | CLAIMED | Bitsum: priority applied *at process creation* works on anti-cheat-protected processes. HUB (via AnandTech): priority made no difference to the Zen 5 admin uplift. https://bitsum.com/apps/process-lasso/docs/help/anti-cheat/, https://forums.anandtech.com/threads/zen-5-speculation-epyc-turin-and-strix-point-granite-ridge-ryzen-9000.2607350/page-778 | Compatible with V/E/B (no handle opened to the game) | Keep | Yes |
| Run games as administrator / built-in Administrator (Zen 5) | elevated launch | MEASURED by HUB (as cited on AnandTech) | Uplift seen on Win10 and Win11; unclear on 24H2 | Security; breaks UAC model; some launchers refuse | SKIP | No |
| Intel hybrid E-core misscheduling (24H2) | E-cores off / P-core affinity | CLAIMED | 14900K Time Spy CPU fell from ~24k to under 20k after KB5043080/KB5044030; fixes unclear. https://techcommunity.microsoft.com/discussions/windowsinsiderprogram/w11-24h2-task-scheduler-and-underutilization-of-p-cores-over-e-cores-in-critical/4261070, https://us.forums.blizzard.com/en/wow/t/intel-12th-13th-and-14th-gen-issuesolution/2082892 | Affinity changes are blocked by E/B/V | SKIP (update BIOS and Windows instead) | No |
| Native NVMe driver (nvmedisk.sys) | `HKLM\SYSTEM\CurrentControlSet\Policies\Microsoft\FeatureManagement\Overrides` `1176759950=1` (Server); client uses several unofficial IDs | MEASURED on Server only (+80% IOPS, −45% CPU/IO) | Microsoft: supported only on Server 2025; Acronis/Veeam/Samsung Magician break; blocked in Insider builds; mixed client results. https://techcommunity.microsoft.com/blog/windowsservernewsandbestpractices/announcing-native-nvme-in-windows-server-2025-ushering-in-a-new-era-of-storage-p/4477353 | Boot/safe-mode risk; backup tools | SKIP (HARMFUL risk) | No |
| Kernel-mode Hardware-enforced Stack Protection | Core isolation toggle | CLAIMED | Conflicts with some EAC drivers (Level1Techs user; Epic help page via snippet); no perf data. https://forum.level1techs.com/t/do-you-need-to-have-kernel-mode-hardware-enforced-stack-protection-enabled-to-get-24h2/218565 | E breaks if on | Keep the existing compatibility check | Check exists |
| GameBarPresenceWriter disable | `...\WindowsRuntime\ActivatableClassId\Windows.Gaming.GameBar.PresenceServer.Internal.PresenceWriter` `ActivationType=0` (take ownership from TrustedInstaller) | PLACEBO | Measured 300-900 KB RAM, 0% CPU; no fps data. https://forums.pcgamer.com/threads/does-gamebarpresencewriter-exe-have-any-performance-impact-in-gaming-under-windows-10.3129, https://forums.anandtech.com/threads/solved-w-instructions-i-need-to-nuke-this-fing-gamebarpresencewriter-exe-file.2589932/post-40418204 | X: breaks Game Bar presence; ACL change | SKIP | No (`game-dvr-off` already sets `AppCaptureEnabled=0`) |
| Fast Startup / hibernation off | `powercfg /hibernate off` | CLAIMED | 24H2 stutter on the first boot after Fast Startup; restart clears it. https://us.forums.blizzard.com/en/overwatch/t/stuttering-issues-after-the-24h2-windows-11-update/931259 | None | Keep | Yes (`hibernate-off`) |
| Balanced vs High Performance on Ryzen | power plan base | CLAIMED | MSFS VR: higher boost on Balanced; X3D parking needs Balanced; OcUK: Metro EE RT stutter needs High Performance | None | Keep Balanced base | Yes |
| Event-log / autologger disable | NTLite GamerOS preset | CLAIMED ("huge part of perf boost", no numbers) | https://ntlite.com/community/threads/gameros-windows-10-11-diy-preset.2350/page-28 | Diagnostics lost; WU disabled in that preset | SKIP | No |
| Win11 LTSC instead of Pro | edition | CLAIMED (~1-2% either way) | No Store, so Game Pass/Xbox need manual add. https://forum.level1techs.com/t/ltsc-version-of-windows-11-ive-been-trying-it-not-bad/250626 | S/X missing | SKIP | n/a |
| Rolling back to 23H2 / blocking KBs (KB5074109, KB5077181) | WU policy | CLAIMED | Single Q&A threads. https://learn.microsoft.com/en-us/answers/questions/5792117/the-update-25h2-windows-11-is-causing-huge-fps-dro | Security | SKIP | No |
| NVIDIA DPC latency "best driver" (441.41 / 456.71 / 512.95 / 536.67) | driver pinning | MEASURED, but anecdotal (441.41 spikes to 1100 µs vs 280 µs on 526; one user's 576.88 rollback cut spikes from every 5 min to every 30 min) | https://ntlite.com/community/threads/discussion-nvidia-display-driver-nvlddmkm-sys-dpc-latency.2924/page-8, https://forums.developer.nvidia.com/t/driver-version-516-94-introduces-high-dpc-latency-and-serious-audio-problems/238290?page=3 | Old drivers lack RTX 40/50 support and security fixes | SKIP (use A3 instead) | No |
| Monitoring overlays during benchmarks | PresentMon/HWiNFO/Afterburner sensors running | CLAIMED | Level1Techs: PresentMon apps cause microstutter on one AM5 system; OcUK: bad 0.1% lows traced to one Afterburner sensor. https://forum.level1techs.com/t/am4-vs-am5-stability-and-performance-with-win11-24h2/229964 | None | Note for LexBench: run with no overlays and minimal polling sensors | n/a |
| LatencyMon as the measurement tool | n/a | Method caveat | Several forums (KVR, Blur Busters/Guru3D leads) say LatencyMon on Win11 disagrees with xperf; Intel KB shows Arc B570/B580 high Wdf01000/dxgkrnl as a driver issue, not tunable. https://www.intel.com/content/www/us/en/support/articles/000101746/graphics.html | n/a | LexBench should use ETW/WPA for DPC, not LatencyMon numbers | n/a |
| Memory/FCLK tuning (FCLK 2200: +24 avg / +10 1% low in BO6) | BIOS | MEASURED (one user) | https://forums.overclockers.co.uk/threads/amd-ryzen-7-9800x3d.18994330/page-103 | Stability | Out of scope (BIOS guide only) | n/a |
| Disabling MMCSS / Threaded DPC / Win32PrioritySeparation 0x26 | various | Covered in round 1 / round 5 | KVR lists them with no numbers | Audio | No change | Round 1 removed the placebos |

---

## D. Notes for the Lex OS maintainer

1. **Three new compatibility-check rows** (all read-only):
   - NVIDIA driver at least 581.94 when KB5066835 or later is installed (A3)
   - dual-CCD X3D readiness (A2)
   - page file system-managed (A5)
2. **Two condition changes:**
   - `cpu-idle-off` skips dual-CCD X3D CPUs (A1)
   - `services-extreme` keeps SysMain on under 16 GB of RAM (A7)
3. **One new low-risk tweak:** `OverlayMinFPS=0` (A4). Optionally, a Max-only troubleshooting MPO disable (B2).
4. **Nothing here changes the FACEIT/Vanguard picture.**
   - The only VBS-touching item (B1) is already Max-only with automatic FACEIT skips.
   - None of the ADD items open game processes or change driver or boot policy. They are safe with EAC, BattlEye, the Store and Xbox.
