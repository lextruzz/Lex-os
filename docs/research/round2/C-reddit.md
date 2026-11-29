# C. Reddit and competitive-game communities: findings

Scope: r/OptimizedGaming, r/FortniteCompetitive (+ r/FortNiteBR crosspost), r/GlobalOffensive, r/cs2, r/VALORANT, r/ValorantTechSupport, r/FACEITcom, r/Amd, r/AMDHelp, r/overclocking, r/nvidia, r/MouseReview, r/CODWarzone, r/apexlegends, r/Rainbow6, plus prosettings.net, turbosmurfs, steamdb, wccftech, igorslab, Windows Latest and two GitHub config repos.
Sources: 68 Reddit threads with usable content and 11 non-Reddit pages (79 in total). A further 12 threads opened were removed or empty and are not counted. None of these URLs appear in `docs/research/*-sources.txt`. The full list is in `C-reddit-sources.txt`.

**How Reddit was read:** Reddit refuses this environment: old.reddit, `.json` and WebFetch all failed. Every thread was read in full, post and comment tree, through the Arctic Shift archive API, and is cited by its canonical reddit.com URL. Searches on r/CompetitiveApex, r/ApexUncovered and r/Rainbow6 kept timing out on the archive, so coverage of those three subreddits is thin.

**Classification keys**
- MEASURED: numbers plus a stated method.
- CLAIMED: assertion, anecdote or single uncontrolled run.
- PLACEBO: measured or argued to do nothing.
- HARMFUL: breaks something or makes things worse.

**Compatibility columns:**
- V = Valorant/Vanguard
- F = FACEIT (needs VBS + IOMMU, can force HVCI)
- E = EAC
- B = BattlEye
- S = Microsoft Store
- X = Xbox

"ok" means no interaction found.

---

## 1. Frame limiting, sync and NVIDIA driver settings

### 1.1 G-SYNC + driver V-Sync ON + in-game Reflex ON. Lex OS conflict.
- **Setting:**
  - G-SYNC on and V-Sync **On** in NVCP or the NVIDIA app; V-Sync off in game; Reflex On in game. Reflex then auto-caps below refresh.
  - Without Reflex: cap with NVCP Max Frame Rate, the in-game limiter, or the RTSS "NVIDIA Reflex" limiter.
- **Classification: MEASURED.**
  - OW2, 4080S + 7800X3D, NVIDIA overlay PC latency. At 100% render scale:
    - Reflex + G-SYNC + V-Sync: ~7.5 ms (158 fps)
    - In-game cap: 8.5 ms
    - NVCP cap: 8.5 ms
    - RTSS async cap: **13.7 ms**
    - At 150% render scale, RTSS async: 15 ms vs 9 ms.
    - Source: https://www.reddit.com/r/OptimizedGaming/comments/1i2de1p/psa_dont_use_rtsschange_your_rtss_framerate/
  - wccftech, CapFrameX 1.8.1, Cyberpunk, 14700K/4090, 120 Hz, 3 runs: Reflex + V-Sync/G-SYNC gave the **lowest PC latency at 17.6 ms**, against 19–21 ms for the other limiters and 52.1 ms for plain V-Sync. https://wccftech.com/how-fps-limiters-impact-gameplay-a-guide/
  - Corroborated in https://www.reddit.com/r/nvidia/comments/1rhmqsh/ ("LLM does nothing if Reflex is enabled; Reflex wins") and https://www.reddit.com/r/nvidia/comments/1tfv78i/.
- **Lex OS:** `nvidia-profile` forces **Vertical Sync = Force off** (`11041231 = 138504007`) in the global profile. On a G-SYNC/FreeSync display that removes the setup with the lowest latency and no tearing; the Notes only say users "can turn V-Sync back on".
- **Risk:** V/F/E/B/S/X ok (driver setting).
- **Verdict: ADD (change).** In `nvidia-profile`, stop forcing V-Sync off; leave it at "Use the 3D application setting", or set it On when a VRR display is detected. Put the VRR recipe in GAME-SETTINGS.

### 1.2 Reflex-style FPS cap formula
- **Value:** `cap = Refresh − Refresh²/4096`. Examples: 480→424, 360→328, 240→226, 165→158, 144→139, 120→116.
  - A variant with /3600 gives 240→224 and 144→138.
- **Classification: CLAIMED** (community formula), but it matches Reflex's observed auto-caps: 138 at 144 Hz, 157 at 165 Hz and 224 at 240 Hz in the measured OW2 post above.
  - https://www.reddit.com/r/OptimizedGaming/comments/1vwcjkb/
  - https://www.reddit.com/r/nvidia/comments/1tfv78i/
- **Risk:** none.
- **Verdict: ADD-TO-GAME-SETTINGS.** GAME-SETTINGS currently says "~3 below refresh"; replace that with the formula.

### 1.3 RTSS async limiter adds about one frame of latency; use the RTSS "NVIDIA Reflex" limiter mode instead (RTSS 7.3.5+)
- **Classification: MEASURED** (1.1: about +5 ms at 157 fps; scales to +16.7 ms at 60 fps).
  - Thread replies note the RTSS Reflex limiter mode is only lower-latency in Reflex-capable DX11/DX12 games on NVIDIA; otherwise it falls back to async.
  - https://www.reddit.com/r/OptimizedGaming/comments/1wj429m/
- **AMD:** no equivalent. Radeon Chill behaves like RTSS async (comments in 1i2de1p).
- **Risk:** ok. Special K limiters may be flagged by anti-cheat (wccftech), so treat Special K as risky for V/F/E/B.
- **Verdict: ADD-TO-GAME-SETTINGS.**

### 1.4 Which limiter for smoothness vs latency (wccftech table)

| Limiter | 1% low | 0.1% low | PC latency | STDDEV |
|---|---|---|---|---|
| In-game | 102.7 | 89.1 | 20 ms | 5.3 |
| NVCP Max Frame Rate | 92.3 | 77.4 | 19 ms | 9.7 |
| RTSS async | 101.8 | — | 20.1 ms | 5.7 |
| RTSS Front Edge | — | — | 20.6 ms | 4.6 |
| V-Sync | — | — | 52.1 ms | 0.3 |

- **Classification: MEASURED** (3-run aggregate, display-time based).
- A Valorant player claims NVCP capping has steadier frametimes than Valorant's in-game cap: https://www.reddit.com/r/VALORANT/comments/1rg2gvg/ (CLAIMED).
- **Verdict: ADD-TO-GAME-SETTINGS** (pick in-game or NVCP; avoid V-Sync without VRR; avoid Special K online).

### 1.5 Competitive: uncapped with Reflex On+Boost when FPS is far above refresh
- OW2 at 100% render scale:
  - On+Boost uncapped: **~5 ms at ~430 fps**
  - Reflex On uncapped: 6.5 ms
  - Reflex + G-SYNC + V-Sync capped: 7.5 ms
- **Classification: MEASURED** (1i2de1p). GPU headroom below ~98% load is what cuts latency: at 150% scale, uncapping gave +100 fps but no latency gain.
- **Verdict: ADD-TO-GAME-SETTINGS** (Valorant/CS2/Fortnite on 240 Hz+ with FPS well above refresh: uncapped + Reflex On+Boost; otherwise use 1.1).

### 1.6 Capped G-SYNC microstutter when GPU time approaches the cap budget
- **What was measured:**
  - Present pacing stays flat (SD 0.007 ms) while `MsBetweenDisplayChange` wanders 14–19 ms at a 60 fps cap with ~15 ms GPU time.
  - Caps of 50 fps were clean, 55 started to deteriorate, 58–60 were bad.
  - Reproduced on a 5090 and a 4090, two CPUs, two displays, driver 610.88, build 26200.
  - HAGS, MPO, SMT, LLM, CRU and ReBAR changes did not fix it.
- **Classification: MEASURED** (PresentMon/CapFrameX, 2 systems). https://www.reddit.com/r/OptimizedGaming/comments/1vwcjkb/
- **Implication:**
  - Leave roughly 15–20% GPU headroom under a VRR cap.
  - Benchmarks should look at display-change intervals, not just present intervals.
- **Lex OS:** checked `bench/LexBench.ps1` (`Get-FrameTimes`, lines 43–46). It computes lows only from `MsBetweenPresents` (or `FrameTime`) and never reads `MsBetweenDisplayChange` / `MsBetweenDisplayed`, so this G-SYNC problem is invisible to it.
- **Verdict: ADD (LexBench).** Report display-change P1/P99 alongside present-based numbers. Also ADD-TO-GAME-SETTINGS (headroom rule).

### 1.7 NVIDIA Low Latency Mode Ultra in non-Reflex CPU-bound games
- **Claim:** +50% 1% lows in The Callisto Protocol and flatter graphs (9800X3D/5080). Others say Ultra (pre-rendered frames 0) causes stutter, and Reflex overrides LLM in Reflex games.
- **Classification: CLAIMED.**
  - https://www.reddit.com/r/nvidia/comments/1qivhcp/
  - https://www.reddit.com/r/apexlegends/comments/1w4ljsh/
- **Lex OS:** sets LLM **On** (pre-rendered frames 1), the safer choice.
- **Verdict: SKIP** (keep On).

### 1.8 NVIDIA app "Game Filters and Photo Mode" overlay costs FPS
- **User test, Cyberpunk built-in benchmark:**
  - App + overlay/filters: 72.43 fps
  - App, filters off: 78.66 fps
  - App removed: 82.98 fps
- **Classification: MEASURED** (user, single benchmark). It corroborates the Tom's Hardware "up to 15%" test the thread links (that article's body was not readable here).
  - NVIDIA's response, per search results: Game Filters off by default from app 11.0.1/11.0.2. The 11.0.2 notes page that was opened did not say so.
  - https://www.reddit.com/r/nvidia/comments/1hfqufu/
- **Lex OS:** none.
- **Risk:** ok.
- **Verdict: ADD-TO-GAME-SETTINGS** ("NVIDIA app: Settings > Features > Overlay > Game Filters and Photo Mode = Off; the app does not need to run in the background"). No documented registry key was found, so do not automate.

### 1.9 MSI Afterburner "GPU power monitoring" causes stutter (9800X3D + NVIDIA)
- **Result:** Wukong benchmark, 3440x1440, DLSS 75%:
  - High no-RT: **104 → 153 fps**
  - Cinematic: 72 → 89 fps
  - The fix was turning off GPU power monitoring in Afterburner.
  - Several 9800X3D/4090 and 5950X owners confirmed in comments.
- **Classification: MEASURED** (user before/after, multiple confirmations). https://www.reddit.com/r/overclocking/comments/1hloa7u/
- **Related evidence:** the AMDHelp DPC guide (LatencyMon, 70-min runs) found the same "spike every few seconds" pattern from polling apps: HWiNFO's 2 s sensor poll, AMD `AMDRSSrcExt.exe` every ~2 s, iCUE, Armoury Crate, Mystic Light, L-Connect, MSI Center, and anything respawning `wmiprvse.exe`. https://www.reddit.com/r/AMDHelp/comments/1x4qeph/
- **Lex OS:** none.
- **Risk:** ok.
- **Verdict: ADD.** New Compat "Performance" row: WARN when MSIAfterburner, HWiNFO64, iCUE, ArmouryCrate, LightingService/MysticLight, L-Connect, MSI Center or AMDRSSrcExt are running. Text: "close while gaming, or turn off GPU power/voltage monitoring". Detect only; never kill.

### 1.10 NVIDIA driver raises DPC latency 6–10× and costs 2–5% CPU vs the basic display driver
- **Classification: CLAIMED/MEASURED** (one user, Cinebench + LatencyMon, clean 24H2). Nothing actionable. https://www.reddit.com/r/nvidia/comments/1kinyik/
- **Verdict: SKIP.**

### 1.11 DLSS (M)FG latency has dropped with newer FG models
- **Claim:** BF6 shows almost no PC-latency change at 4× MFG; Cyberpunk PT 4× is under 50 ms on a 5070 Ti.
- **Classification: CLAIMED** (overlay screenshots). FG needs HAGS (r/OptimizedGaming 1w33sl7). FG can lower latency when CPU-bound because it moves load back to the GPU (CLAIMED, 1upgcp9).
  - https://www.reddit.com/r/nvidia/comments/1sck3kx/
  - https://www.reddit.com/r/OptimizedGaming/comments/1upgcp9/
- **Verdict: SKIP** for competitive titles (FG off). Lex already keeps HAGS on.

### 1.12 HAGS on or off
- **Consensus:** keep it on. It is needed for DLSS FG and is unrelated to Reflex.
- Dissent:
  - CPU-bound MW4 users say it "tanks" performance.
  - A removed post claimed HAGS off cost ~6% in Wukong.
- **Classification: CLAIMED** (mixed).
  - https://www.reddit.com/r/OptimizedGaming/comments/1w33sl7/
  - https://www.reddit.com/r/OptimizedGaming/comments/1xwexoi/
- **Lex OS:** `hags-on` (Basic) plus a Compat row.
- **Verdict: SKIP** (already). Note it as "A/B in CPU-bound CoD".

### 1.13 GPU vs display scaling / "No scaling"
- **Classification: PLACEBO** on modern displays. Old monitor scalers can add lag. https://www.reddit.com/r/nvidia/comments/1q0t63x/
- **Verdict: SKIP.**

---

## 2. Windows, display path, power, interrupts

### 2.1 MPO kill switch moved in 24H2/25H2. Compat gap.
- **What changed:**
  - `HKLM\SOFTWARE\Microsoft\Windows\Dwm\OverlayTestMode=5` **no longer disables MPO** on 25H2.
  - The value that works now is `HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers\DisableOverlays` (DWORD) = 1.
  - Verify in dxdiag: "MPO MaxPlanes: 1" means disabled; 3–4 means enabled.
  - Disabling it on 25H2 **breaks FreeSync** and causes desync/microstutter or black flashes.
- **Classification:** MEASURED as a state change (dxdiag verified); stability effects CLAIMED.
  - https://www.reddit.com/r/AMDHelp/comments/1pqj155/
  - https://www.reddit.com/r/AMDHelp/comments/1rkqx7w/
  - https://www.reddit.com/r/AMDHelp/comments/1x4qeph/ (Tier 3)
- **Lex OS:** Compat only checks `OverlayTestMode=5`, and `dwm-overlay-fix` keeps MPO on.
- **Risk:** V/F/E/B ok. Indirect harm to VRR.
- **Verdict: ADD.** Extend the Compat "Multi-plane overlay" row: WARN when `GraphicsDrivers\DisableOverlays=1` is present ("left by another tweak tool; breaks FreeSync/G-SYNC and independent flip in borderless; delete and restart").

### 2.2 FSO / FSE / "Optimizations for windowed games"
- **Expert view** (Kaldaien, the Special K author, and Elliove):
  - FSE is not possible in most modern games and brings no benefit in old ones.
  - Don't disable FSO/MPO unless there's a problem.
  - Aim for "Hardware: Independent Flip", checked with the PresentMon GUI.
  - A second-monitor window can knock the game off MPO; Special K's "Multitasking on-Top" fixes this.
- **Classification: CLAIMED** (expert).
  - https://www.reddit.com/r/OptimizedGaming/comments/1vm8cr1/
  - https://www.reddit.com/r/OptimizedGaming/comments/1n6g8ii/
- **Lex OS:** `fso-off` is in **Extreme** (Extreme otherwise "keeps every anti-cheat working").
- **Risk:** none for anti-cheat. It breaks Game Bar overlays in FSE.
- **Verdict:** keep, but consider **moving `fso-off` to Max** (no proven gain on flip-model games). Low priority.

### 2.3 Power plan choice
- **Consensus:** Ultimate gives no gaming gain over Balanced on desktops and adds idle heat; AMD recommends Balanced.
- **Classification: CLAIMED** (consensus, no numbers). https://www.reddit.com/r/OptimizedGaming/comments/1dr35y0/
- **Lex OS:** already builds on Balanced. **Verdict: SKIP (already).**

### 2.4 Cap CPU idle at C1 instead of disabling idle
- **Values** (powercfg, processor subgroup):
  - Processor idle state maximum = 1 (`IdleStateMax`)
  - Idle promote = 100, idle demote = 100
  - Plus min state 100%, EPP 0, throttle states off
- **Cost:** about +20 W idle (30 → 50 W). C1 residency ~94%.
- **Classification: CLAIMED.** The author says he did not measure it in isolation. https://www.reddit.com/r/AMDHelp/comments/1x4qeph/
- **Lex OS:** `cpu-idle-off` disables idle only when SMT is off, because full idle-disable hurts boost with SMT on. A C1 cap is the SMT-on-friendly middle ground.
- **Risk:** ok.
- **Verdict: ADD-AS-MAX** (experimental: "C1 cap when SMT is on"; benchmark first).

### 2.5 Interrupt affinity: each busy device on its own non-zero core, USB controllers included
- **LatencyMon worst interrupt-to-process:**

| Configuration | Worst latency | DPCs on CPU 0 |
|---|---|---|
| Nothing pinned | 515 µs | 67,015 |
| GPU pinned to a CCD1 core | 215 µs | 710 |
| Every busy device on its own CCD1 core | 20.9 µs (9.5 min) | quiet |
| Plus USB controllers on their own cores, device power saving off, GPU keys | 11.6 µs (70 min) | — |

- **Method:** registry `...\Interrupt Management\Affinity Policy`: `DevicePolicy=4`, `AssignmentSetOverride=<mask>`.
- **Gotchas:**
  - A **GPU driver reinstall, or any AutoGpuAffinity run, silently resets the pin.**
  - Never pin NVMe.
- **Classification: MEASURED** (idle LatencyMon, 9950X3D + 9070 XT). It is not an FPS measurement; the in-game effect is unquantified. https://www.reddit.com/r/AMDHelp/comments/1x4qeph/
- **Lex OS:** `irq-affinity` (Experimental/Max) pins the GPU only.
- **Risk:** ok.
- **Verdicts:**
  - **ADD-AS-MAX:** optional USB-controller pinning.
  - **ADD:** a Compat INFO row "GPU interrupt pin lost (driver was reinstalled): re-run Lex OS" when `irq-affinity` was applied but the GPU's `AssignmentSetOverride` is gone.

### 2.6 NIC RSS steering / Realtek RTL8125D hidden NetAdapterCx values
- **RSS steering:** `Set-NetAdapterRss -BaseProcessorNumber 20 -MaxProcessorNumber 22 -MaxProcessors 2` (DPC guide, CLAIMED).
- **RTL8125D hidden values:**
  - `TxDesFetchNum8125=4`, `RxProcMax/TxProcMax=64`, `Tx/RxOptimizeThreshold=500`, interrupt moderation off, LSO/RSC off.
  - Loaded latency 31.7 → 25.3 ms, measured through Cloudflare WARP, n=3 per setting.
  - **Classification: CLAIMED.**
- Sources:
  - https://www.reddit.com/r/OptimizedGaming/comments/1w754jb/
  - https://www.reddit.com/r/AMDHelp/comments/1x4qeph/
- **Lex OS:** round 1 removed NIC interrupt pinning and interrupt-moderation-off as harmful; `net-defaults-repair` restores RSS defaults.
- **Verdict: SKIP.**

### 2.7 AMD GPU driver power keys (in the `{4d36e968-...}\000X` key whose DriverDesc is the Radeon)
- **Values:**
  - `EnableUlps=0` (and `EnableUlps_NA="0"`)
  - `EnableAspmL0s=0`, `EnableAspmL1=0`
  - `PP_GPUPowerDownEnabled=0`
  - `KMD_EnableContextBasedPowerManagement=0`
  - `KMD_EnableVcnRTPM=0`
- **Claim:**
  - amdkmdag DPC peak 350–530 → 338 µs.
  - Steadier 1% lows in frame-capped light games (MK1 at 60 fps: GPU power steady at 100–120 W instead of jumping).
  - Every driver install resets the keys.
- **Classification: CLAIMED** (one user, plausible mechanism). https://www.reddit.com/r/AMDHelp/comments/1x4qeph/
- **Risk:** ok for anti-cheat. More idle power. ULPS is known to cause multi-monitor wake issues when on.
- **Verdict: ADD-AS-MAX** (AMD only, experimental, re-apply after driver installs). Otherwise SKIP.

### 2.8 Timer-resolution, HPET, dynamic tick, C0-forever, Global C-state off
- The DPC guide lists all of these as "skip".
- **Classification:** CLAIMED for 0.5 ms timer resolution ("doubles timer interrupts; RTSS/Reflex limiters don't depend on it"); PLACEBO for the bcdedit timer flags.
- **Lex OS:**
  - Bcdedit flags were already removed, and the Compat check flags them.
  - `timer-service` (0.507 ms, Extreme) has its own round-1 evidence.
- **Verdict: SKIP** (no change). The disagreement over timer resolution is noted.

### 2.9 Windows 11 KB5127648 (Oct 13 2026) mouse-stutter fix
- **Microsoft's note:** "This update fixes an issue that could cause mouse input to stutter in some games." Builds 26100.9711 (24H2), 26200.9711 (25H2), 26300.9711 (26H2).
- **Classification:** official fix (cause not disclosed). https://www.windowslatest.com/2026/10/14/microsoft-admits-a-windows-11-bug-is-causing-stutter-in-games-and-its-not-your-mouse-or-drivers-fault/
- **Lex OS:** the Compat "Windows build" row exists.
- **Risk:** none.
- **Verdict: ADD.** Compat WARN when the UBR is below 9711 on 26100/26200/26300: "install the October 2026 update (fixes in-game mouse stutter)".
- **Unverified:** a forum claim that Windows throttles raw input to 125 Hz for "background" games, with a registry workaround. It could not be verified (EA forum blocked, no Microsoft doc). **SKIP.**

### 2.10 Unused devices / Vanguard VAN 1067
- **VAN 1067 fix** reported by several users: remove an SD card or card reader.
- **VAN 185:** ISP-related (Jio fiber).
- **Classification: CLAIMED.**
  - https://www.reddit.com/r/ValorantTechSupport/comments/1l7arlj/
  - https://www.reddit.com/r/ValorantTechSupport/comments/1guv56o/
- **Verdict: ADD-TO-GAME-SETTINGS** (Valorant troubleshooting note). No tweak.

---

## 3. Anti-cheat (FACEIT, Vanguard) findings

### 3.1 FACEIT forcing Memory Integrity: performance cost
- **Measured test:** 9850X3D/4070 Ti, CapFrameX + Dust2 benchmark map, HVCI on vs off showed "minimal difference"; uncapped, the 1% lows stayed in the same band. https://www.reddit.com/r/FACEITcom/comments/1wf30rw/
- **Counter-claims (CLAIMED):**
  - 14700K: 300–400 fps down to 180–200 after FACEIT forced HVCI. https://www.reddit.com/r/FACEITcom/comments/1xkucsf/
  - Stutter / −200 fps. https://www.reddit.com/r/FACEITcom/comments/1uyfgw3/
  - "Input lag": https://www.reddit.com/r/FACEITcom/comments/1xfpgpr/
  - "IOMMU costs 150 fps": https://www.reddit.com/r/FACEITcom/comments/1v5wlim/
- **Facts from threads:**
  - FACEIT can **require HVCI per account** (flagged accounts). It reportedly stops asking after ~20 unreported games (CLAIMED).
  - The toggle can silently revert to off even on a clean install. https://www.reddit.com/r/FACEITcom/comments/1ulgdna/
  - Users reported a ~20% FPS drop with FACEIT AC *installed* on AM5 X3D + NVIDIA after the June 2026 Windows security update. Builds conflict: 26100.8457 was worse, 25H2 26200.6899 better. CLAIMED. https://www.reddit.com/r/FACEITcom/comments/1v5wlim/
- **Lex OS:** `memory-integrity-off` and `hypervisor-off` are Max with automatic FACEIT skips; Compat checks VBS/IOMMU. This matches.
- **Verdict: SKIP** (no change). **ADD-TO-GAME-SETTINGS:**
  - "FACEIT may demand Memory Integrity for your account; benchmark with the CS2 Dust2 benchmark map before and after."
  - "If HVCI keeps reverting, check Compat for incompatible drivers."

### 3.2 Memory Integrity off does not turn VBS off
- **Value:** `HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\EnableVirtualizationBasedSecurity=0`, or SVM off in BIOS. Verify that msinfo32 shows VBS "Not enabled".
- **Classification:** CLAIMED but correct (matches Microsoft docs used in round 1). https://www.reddit.com/r/Amd/comments/1fums7b/
- **Lex OS:** `hypervisor-off` (Max). **Verdict: SKIP (already).**
- **Risk:** blocks FACEIT and can block Vanguard.

### 3.3 CS2 `-vulkan` and SDL env-var launch tricks under FACEIT
- **Claims:**
  - `-vulkan` cannot be used on FACEIT (user statement). https://www.reddit.com/r/cs2/comments/1sz99f8/
  - `SDL_MOUSE_RELATIVE_SYSTEM_SCALE=1` (restores "rawinput 0" behaviour; `SDL_MOUSE_RELATIVE_MODE_WARP` was removed in the 2025-07-28 update) "does not work with FACEIT". https://www.reddit.com/r/GlobalOffensive/comments/1n0f4gq/
- **Classification: CLAIMED.** No performance value: PLACEBO for FPS.
- **Verdict: ADD-TO-GAME-SETTINGS** (a one-line warning). Otherwise SKIP.

### 3.4 Special K
- Anti-cheat may flag Special K injection (wccftech). https://wccftech.com/how-fps-limiters-impact-gameplay-a-guide/
- **Verdict: ADD-TO-GAME-SETTINGS:** "don't use Special K in V/F/E/B games".

---

## 4. Peripherals and polling

### 4.1 8K vs 1K polling: real but small; debounce matters more
- **igorslab LDAT end-to-end, n=25 per configuration:**

| Mouse | Configuration | Latency |
|---|---|---|
| Mouse 1 | 1K | 21.0 ms |
| Mouse 1 | 8K | 18.5 ms |
| Mouse 2 | 1K, factory debounce | 19.1 ms |
| Mouse 2 | 8K, factory debounce | 18.8 ms (noise) |
| Mouse 2 | 1K, 0 ms debounce | **11.4 ms** |
| Mouse 2 | 8K, 0 ms debounce | 9.7 ms |

- Theoretical USB gain from 8K: 0.44 ms average.
- **Classification: MEASURED**, but the method was criticised: n=25 gives ~11% relative standard error (pzogel).
  - https://www.igorslab.de/en/latencies-and-marketing-why-in-the-end-only-end-to-end-matters-and-why-8k-polling-is-often-smaller-in-practice-than-advertised/
  - https://www.reddit.com/r/MouseReview/comments/1se1pva/
- **Community:**
  - 8K "nukes CPU frames in poorly optimised games"; 2K–4K is the practical ceiling.
  - CLAIMED: high polling costs more on AMD because USB runs through the I/O die.
  - https://www.reddit.com/r/MouseReview/comments/1rqm3cj/
  - https://www.reddit.com/r/MouseReview/comments/1s4suaq/
- **Pros:**
  - CS2 (prosettings, 100 rows): 1000 Hz 65%, 2000 Hz 16%, 4000 Hz 17%, 8000 Hz 2%; 1280x960 65%; 4:3 77%; stretched 84%; 800 DPI 48% and 400 DPI 45%.
  - Valorant: 1000 Hz 53%, 4000 Hz 24%, 2000 Hz 14%, 8000 Hz 3%; 1920x1080 69%.
  - Fortnite: 1920x1080 89%.
  - turbosmurfs (60 top-team CS2 pros, Oct 2026): 1K 55%, 4K 21.7%, 2K 18.3%, 8K 3.3%.
  - https://prosettings.net/lists/cs2/
  - https://prosettings.net/lists/valorant/
  - https://prosettings.net/lists/fortnite/
  - https://turbosmurfs.gg/article/best-cs2-mouse-settings
- **Testing:** browser polling testers are inaccurate; use a desktop tool. DPI of about 1600 is needed to saturate high rates. https://www.reddit.com/r/MouseReview/comments/1rkmwxb/
- **Lex OS:** none (no peripheral guidance).
- **Verdict: ADD-TO-GAME-SETTINGS** (peripheral section: 1–2K polling default, 4K if the game handles it, lowest stable debounce, test with a desktop tool). No OS tweak.

### 4.2 CS2 always reads raw input
- Windows pointer speed and Enhance Pointer Precision don't affect in-game aim; `m_customaccel 0` (turbosmurfs, citing Microsoft's "WM_INPUT has no ballistics"). https://www.reddit.com/r/GlobalOffensive/comments/1icvaqk/
- **Classification:** CLAIMED/consistent.
- **Lex OS:** `mouse-accel-off` (desktop only). **Verdict: SKIP.**

---

## 5. Game-specific config and launch options (2025–2026)

### 5.1 CS2
- **Dead launch flags:**
  - `-novid`, `-tickrate 128`, `-d3d9ex`, `-disable_d3d9ex`, `-limitvsconst`.
  - `-insecure` disables VAC and blocks matchmaking.
  - `-vulkan` is a troubleshooting option only.
  - Sources: https://steamdb.com/en/articles/cs2-best-settings-for-competitive ; https://www.reddit.com/r/GlobalOffensive/comments/1r2k09r/ (CLAIMED/consistent).
- **Autoexec:** users say `autoexec.cfg` in `game\csgo\cfg` now auto-loads without `+exec`. CLAIMED; GAME-SETTINGS says auto-run is unreliable, so keep `+exec`, which is harmless.
- **Repeatable benchmark:** Steam Workshop map **de_dust2_benchmark (id 3240880604)** prints a VProf summary (`FPS: Avg=…, P1=…`, FrameTotal P99/P95).
  - One user used it to compare Reflex / V-Sync / G-SYNC / `-noreflex` combinations; the best P1 was ~250.
  - **Classification:** MEASURED tool (single-user results CLAIMED).
  - https://www.reddit.com/r/cs2/comments/1qt5sw8/
  - Also used in https://www.reddit.com/r/FACEITcom/comments/1wf30rw/ and https://www.reddit.com/r/FACEITcom/comments/1v5wlim/
- **Performance history:** average FPS fell ~29% from Dec 2024 to Mar 2025 (Angel's benchmark). Users say to check the 1% lows. https://www.reddit.com/r/GlobalOffensive/comments/1jnibn5/
- **Shader cache after patches:** "Higher perf on `-vulkan` is a sign you need to clear shader cache." AveYo's script empties:
  - `<game>\csgo\shadercache` and `steamapps\shadercache\730`
  - `%LOCALAPPDATA%\D3DSCache`, `NVIDIA\DXCache`, `NVIDIA\GLCache`, `AMD\DxCache`, `AMD\DxcCache`, `AMD\VkCache`
  - `%ProgramData%\NVIDIA Corporation\NV_Cache`
  - `LocalLow\NVIDIA\PerDriverVersion\DXCache`
  - **Classification: CLAIMED.**
  - https://raw.githubusercontent.com/AveYo/Gaming/main/clear_shader_cache.bat
  - https://www.reddit.com/r/cs2/comments/1sz99f8/
  - https://www.reddit.com/r/cs2/comments/1fp82r0/ (Vulkan is usually ~50 fps lower on NVIDIA in the benchmark map)
- **Risk:** VAC/FACEIT ok.
- **Verdicts:**
  - **ADD-TO-GAME-SETTINGS:** the dead-flags list, the benchmark map ID, the `-vulkan` + FACEIT warning.
  - **ADD:** an optional, non-preset Lex OS action "Clear shader caches (run after a GPU driver update)" using the paths above. Lex already excludes these paths from Defender. Expect a one-time recompile stutter afterwards.

### 5.2 Valorant (UE5 since the July 2025 engine change)
- **Reports after UE5:**
  - Many users report equal or higher FPS (+20 to +50 fps; 1% lows close to average).
  - Others report FPS drops on the first enemy sightings (shader compilation), random half-second freezes, and new crashes.
  - GPU vendors shipped Valorant UE5 driver updates.
  - **Classification: CLAIMED.**
  - https://www.reddit.com/r/VALORANT/comments/1mj4vrv/
  - https://www.reddit.com/r/VALORANT/comments/1mghrhm/
- **Crosshair style:** reportedly changes FPS by up to 100–300 on some maps (video, CLAIMED). https://www.reddit.com/r/VALORANT/comments/1mxgdv6/
- **Risk:** Vanguard; config edits are still discouraged (GAME-SETTINGS).
- **Verdict: ADD-TO-GAME-SETTINGS:**
  - "After a driver or game update, play one Deathmatch to build the shader cache before ranked."
  - "Don't clear shader cache right before a match."
  - "Update the GPU driver after major patches."
  - The VAN 1067 SD-card note (2.10).
  - The GAME-SETTINGS text is still UE4-era; the key names should be re-verified under UE5 (not verified here).

### 5.3 Fortnite
- **DX12 Performance mode:** replaced DX11 Performance in Aug 2025. AMD users report better 1% lows and fewer freezes (CLAIMED). One user gets more FPS on DX12 all-low than Performance mode on a 7800X3D.
  - https://www.reddit.com/r/FortniteCompetitive/comments/1mj6ikw/
  - https://www.reddit.com/r/FortniteCompetitive/comments/1n942ok/
- **Claimed "DX12 stutter fix"** (contradictory, single user): driver 561.09; delete DXCache with shader cache temporarily off; NVCP Multi-threaded optimization off; "uninstall NVIDIA app". The author later reversed part of it. CLAIMED/PLACEBO. https://www.reddit.com/r/FortNiteBR/comments/1j1pv56/
- **Lex OS:** GAME-SETTINGS already covers DX12 Performance mode. **Verdict: SKIP** (already). The rest is too inconsistent to add.

### 5.4 Call of Duty (MW4 / Warzone 2026)
- **`RendererWorkerCount`** in the CoD player config (Documents\Call of Duty\players\...): set to physical cores minus about 2. Example: 8-core went from 9 to 6, and extreme stutters were gone (combined with a BIOS change). CLAIMED.
  - https://www.reddit.com/r/CODWarzone/comments/1y26a24/
  - https://www.reddit.com/r/OptimizedGaming/comments/1xwexoi/ ("test ReBAR on/off and RendererWorkerCount")
- **VRAM Scale Target** 70–80% on cards with under 16 GB. CLAIMED.
- **hosts block** `0.0.0.0 cod-assets.cdn.callofduty.com` (texture streaming CDN): "big difference" for FPS drops (CLAIMED). Risk: texture pop-in and hosts-file edits; Lex Compat already flags hosts blocks. https://www.reddit.com/r/CODWarzone/comments/1xrgka5/
- **Launcher:** the Xbox app install was smoother than Steam; the Steam voice/proximity chat bug causes stutter. CLAIMED. This needs a working Store/Xbox/Gaming Services, which Lex keeps. https://www.reddit.com/r/CODWarzone/comments/1xswu3o/
- **Risk:** Ricochet requires TPM 2.0 + Secure Boot (already in Compat). Config-file edits are user-side and allowed.
- **Verdicts:**
  - **ADD-TO-GAME-SETTINGS:** `RendererWorkerCount` (A/B), VRAM target, Steam voice chat off.
  - **SKIP:** the hosts block.

### 5.5 Apex Legends
- **Launch options** (Steam): `-dev -high +exec autoexec`. Validated 2026-09-03 by the repo author; `-novid` reportedly changed, `-dev` skips intros.
- **Paths:** `videoconfig.txt` at `%USERPROFILE%\Saved Games\Respawn\Apex\local`; `autoexec.cfg` in `<install>\cfg`.
- **Cap:** 141–143 at 144 Hz, 239 at 240 Hz.
- **NVIDIA:** LLM "On" (not Ultra), since Reflex overrides it.
- **Classification: CLAIMED.**
  - https://www.reddit.com/r/apexlegends/comments/1w4ljsh/
  - https://raw.githubusercontent.com/DominicKlmNL/apex-legends-config/main/README.md
  - https://raw.githubusercontent.com/DominicKlmNL/apex-legends-config/main/launchoptions-steam.md
- **Risk:** EAC; autoexec/videoconfig are user configs, no file patching.
- **Verdict: ADD-TO-GAME-SETTINGS** (short Apex section: paths and launch line; `-high` is redundant with Lex `game-priority`).

### 5.6 Rainbow Six Siege
- Random 1 s freezes this season; claimed fix is V-Sync off plus an in-game cap at refresh. https://www.reddit.com/r/Rainbow6/comments/1rouoj1/
- **Classification: CLAIMED.** **Verdict: SKIP.**

---

## 6. CPU / RAM / BIOS (9800X3D / 9850X3D)

### 6.1 All 8 cores on 9800X3D/9850X3D have V-Cache
- No parking or affinity tricks. Forcing 7950X3D-style "V-Cache core" steps broke a Windows install (cores parked that should not be). https://www.reddit.com/r/AMDHelp/comments/1hkt1ul/
- **Classification: CLAIMED/correct.**
- Process Lasso helps only on dual-CCD chips (claimed +9% on a 9950X3D in CS2, video only): https://www.reddit.com/r/GlobalOffensive/comments/1n0sjsy/ (removed/empty, not counted).
- **Lex OS:** the Compat X3D steering rows apply to dual-CCD chips only. **Verdict: SKIP.**

### 6.2 Game Bar no longer required for dual-CCD X3D core parking
- **Claim:** driver-only since about mid-2025 (BIOS "driver" mode).
- **Counter-claim:** it must be installed, not active.
- **Classification: CLAIMED** (conflicting). https://www.reddit.com/r/AMDHelp/comments/1o93sj0/
- **Lex OS:** Compat "Game Bar (X3D steering)" row.
- **Verdict:** keep the row but soften it to INFO until verified (follow-up research item).

### 6.3 RAM on X3D
- **AMD claim:** DDR5-4800 is within 1% of 6000 on the 9850X3D.
  - A 7950X3D/4090 test (7 games, 1080p) found 4800 CL40 vs 6000 CL30: **−6% average, −10% 1% lows**.
  - https://www.reddit.com/r/Amd/comments/1qkxznk/
- **Tuned memory in a CPU-bound UE5 RT game** (Outer Worlds 2):
  - 9850X3D at 8400/2100, SMT off, tuned Curve Optimizer: **+25% vs 9800X3D at 6000C30 XMP**, +35% vs JEDEC 5600.
  - JEDEC → XMP: +9%.
  - SMT off: **+8%** in UE5.
  - https://www.reddit.com/r/overclocking/comments/1v8wu48/
  - https://www.reddit.com/r/overclocking/comments/1t3jpgu/ (4400 CL24 1:1:1 competes with 6000 tweaked)
- **Classification: MEASURED** (user benchmarks with configs listed).
- **Verdict: ADD-TO-GAME-SETTINGS** (BIOS/hardware checklist: enable EXPO; tuning matters only when CPU-bound; SMT off is an A/B for UE5 titles). Lex `cpu-idle-off` already keys off SMT.

### 6.4 9800X3D failures on ASUS/ASRock 800-series boards; 95 °C issue fixed by BIOS
- **Advice:** update BIOS; don't raise VSOC; default IMC/VDDIO 1.3 V is "high" (CLAIMED).
  - https://www.reddit.com/r/Amd/comments/1qfwu2q/
  - https://www.reddit.com/r/AMDHelp/comments/1xftkl4/
- **Verdict: ADD-TO-GAME-SETTINGS** (BIOS checklist: "update BIOS first").

### 6.5 All-core 5.5 GHz OC instead of PBO (claimed +50 fps lows) / −45 CO undervolts "stable" in Cinebench
- Commenters say these fail AIDA, y-cruncher and Prime95.
- **Classification: CLAIMED/HARMFUL** (instability).
  - https://www.reddit.com/r/overclocking/comments/1mzuhib/
  - https://www.reddit.com/r/overclocking/comments/1px7x3t/
- **Verdict: SKIP.**

### 6.6 Windows 24H2 Ryzen gains
- Gains are real and partly confounded by Memory Integrity being off in the preview builds (Hardware Canucks), but users with HVCI off still saw more than 10% improvement.
  - https://www.reddit.com/r/Amd/comments/1f4wxun/
  - https://www.reddit.com/r/Amd/comments/1f71cid/
- **Lex OS:** Compat Windows-build row. **Verdict: SKIP (already).**

---

## 7. Things that broke anti-cheat, Store or Xbox in these threads
- **FACEIT:** HVCI forced per account; `-vulkan` and SDL env vars reportedly not allowed (3.1, 3.3).
- **Vanguard:** SD card reader linked to VAN 1067 (2.10). Engine.ini edits are still discouraged.
- **Special K:** anti-cheat flag risk (3.4).
- **MPO `DisableOverlays=1`:** breaks FreeSync/VRR (2.1).
- **CoD:** the hosts-file CDN block risks texture streaming. The smoother Xbox-app install needs Gaming Services intact (5.4).
- No thread reported a Store/Xbox break caused by the kinds of tweaks Lex OS ships.

## 8. Summary of verdicts

**ADD (Lex OS code or Compat)**
1. `nvidia-profile`: stop forcing V-Sync off; leave it app-controlled, or On for VRR displays (1.1).
2. Compat: WARN when `GraphicsDrivers\DisableOverlays=1` (2.1).
3. Compat: WARN when hardware-polling apps are running: Afterburner (power monitoring), HWiNFO, iCUE, Armoury Crate, Mystic Light, L-Connect, MSI Center, AMDRSSrcExt (1.9).
4. Compat: WARN when the build is below .9711 (KB5127648 mouse-stutter fix) on 26100/26200/26300 (2.9).
5. Compat: INFO when the GPU interrupt pin was lost after a driver reinstall (2.5).
6. Optional action: "Clear shader caches after a GPU driver update" (5.1).
7. LexBench: report display-change-based P1/P99 alongside present-based numbers (1.6).

**ADD-AS-MAX**
1. C1 idle cap (`IdleStateMax=1`, promote/demote 100) for SMT-on systems (2.4).
2. USB-controller interrupt pinning alongside the GPU pin (2.5).
3. AMD GPU driver power keys (`EnableUlps=0`, `EnableAspmL0s/L1=0`, `PP_GPUPowerDownEnabled=0`), re-applied after driver installs (2.7).

**ADD-TO-GAME-SETTINGS**
- VRR recipe and cap formula (1.1, 1.2)
- Limiter choice, including RTSS Reflex mode and no Special K online (1.3, 1.4, 3.4)
- Competitive uncapped Reflex Boost (1.5)
- VRR headroom rule (1.6)
- NVIDIA app Game Filters off (1.8)
- Peripherals: polling and debounce, with pro stats (4.1)
- CS2: dead flags, Dust2 benchmark map 3240880604, `-vulkan`/FACEIT warning (5.1)
- Valorant: UE5 shader warm-up and VAN 1067 (5.2, 2.10)
- CoD: `RendererWorkerCount`, VRAM target, Steam voice chat (5.4)
- Apex: paths and launch line (5.5)
- FACEIT HVCI benchmarking note (3.1)
- BIOS/RAM checklist (6.3, 6.4)

**Change, low priority:** move `fso-off` from Extreme to Max (2.2). Soften the Game Bar X3D row to INFO pending verification (6.2).
