# E. Platform internals: Zen 5 X3D (9850X3D) + RTX 5080 on Windows 11 24H2/25H2

Research round 2, pass E. **60 new sources opened**, listed in `E-platform-sources.txt`. None of them appears in `docs/research/*-sources.txt`. One URL from round 1 (the DirectX "demystifying full-screen optimizations" post, round-1 [S55]) was opened by mistake. It is not counted and is cited below only as round-1 evidence.

Several sites blocked automated reading and are **not counted**: amd.com (all release notes and KB pages returned 503), TechPowerUp, TechSpot, Guru3D, HotHardware, MSI blog, Blur Busters, LTT Labs, Nexus Mods, EA forums, VRChat wiki, Bitsum forum, igorslab EN 9850X3D page, nvidia.custhelp. Overclock.net is behind a paywall. Tom's Hardware pages loaded without their article body (three are listed as opened, with no data used). Where a fact appears only in a search snippet from a blocked page, it is labelled *(snippet, not opened)* and is never the sole basis for a verdict.

Classification: **MEASURED** (numbers plus method) / **CLAIMED** (vendor or doc statement, or reasoning without an A/B) / **PLACEBO** / **HARMFUL**.

Anti-cheat legend: **AC-safe** means no effect on Vanguard, FACEIT (needs VBS + IOMMU + Secure Boot + TPM), EAC, BattlEye, or Store/Xbox.

---

## 0. Platform facts that drive the verdicts

| Fact | Numbers | Source | Class |
|---|---|---|---|
| The 9850X3D buys about 5% FPS with much more power and voltage | ComputerBase, 720p on an RTX 5090, Windows 11 25H2, DDR5-5600 CL26: 191 vs 182 FPS average (+5%), 1% lows 136 vs 127 (+7%). Gaming clock +188 MHz on average (up to +330). Gaming package power 117 W vs 98 W (+20%). FPS/W 1.63 vs 1.85. Handbrake Tdie 87.1 °C max vs 85.6 °C | computerbase.de …seite-2, seite-4 | MEASURED |
| | PCGH: +2.35% performance, about +46% gaming power. Load voltage 1.25-1.34 V vs 1.14 V on the 9800X3D (AMD agreed the samples were opposite extremes) | pcgameshardware.de 9850X3D p3 | MEASURED |
| | PCGH: boot needs AGESA 1.2.0.0; **AMD recommends AGESA 1.2.7.1** | pcgameshardware.de 9850X3D p1 | CLAIMED (AMD) |
| Single-CCD Zen 5 X3D has almost no core-to-core boost spread | About 10 MHz on the 9800X3D (vs about 70 MHz on the 7950X3D V-Cache CCD). The V-Cache adds 4 cycles to an L3 hit. The 9800X3D held 4.7 GHz base at 95 °C in y-cruncher on an NH-D15 | chipsandcheese 9800X3D | MEASURED |
| Zen 5 clocks ramp in under 1 ms. DDR5-6000 memory latency is just over 70 ns. SMT mode transitions are costly when the OS puts background work on the sibling thread | | chipsandcheese 9950X | MEASURED / CLAIMED |
| Games on Zen 5 are frontend- and latency-bound, not width-bound | L3 hit rates 55-68% in three games. Most L3 misses go to DRAM. Forcing a game across two CCXs cost about 7% | chipsandcheese gaming workloads (9900X) | MEASURED |
| Boost depends on temperature | Reviewers hold inlet air at 21 °C because single-core boost falls in warm rooms | hwcooling 9800X3D p4 | CLAIMED (methodology) |
| 9800X3D holds 5225 MHz all-core and in BG3. Gaming power 54-99 W | Gamers Nexus, Liquid Freezer II 360, Tdie 77 °C in Blender | gamersnexus 9800X3D | MEASURED |
| RTX 50 clocks switch "1000x faster". Idle gaps are used to "burst to higher clocks" within the power budget | | NVIDIA Blackwell whitepaper pp. 31-33 | CLAIMED (vendor) |
| Windows 11 25H2 = 24H2 for gaming | 9800X3D + RTX 5090, 10 games: all within ±1.3% (e.g. Cyberpunk 159.8 vs 158.5, CS2 669.9 vs 667.8) | ichip.ru | MEASURED (no 1% lows) |

**Implication:** on a single-CCD X3D the Windows scheduler has nothing to steer: there is no second CCD, and the preferred-core spread is about 10 MHz. Rig-specific gains come from BIOS (CO, memory, cooling) and from not breaking the NVIDIA present path (VRR, Independent Flip, Reflex). They do not come from scheduler or registry tweaks.

---

## 1. Things in Lex OS that are wrong or sub-optimal for this rig

### 1.1 NVIDIA profile forces V-Sync **off** globally — **HARMFUL for G-SYNC/VRR and frame-generation users**
- **Lex OS has it:** yes. The `nvidia-profile` (Extreme) setting is `Vertical Sync = 138504007` (Force off). The note tells G-SYNC users to undo it by hand.
- **Evidence:**
  - NVIDIA's Streamline DLSS-G guide says the NVCPL V-Sync setting overrides the game. "Forcing OFF overrides an app request for ON."
  - Low-latency V-Sync with frame generation needs Independent Flip.
  - The Reflex guide says Reflex lowers latency "with VSync On when VRR is On". The NVIDIA-recommended G-SYNC setup (V-Sync on + Reflex auto-cap) is therefore exactly what a global force-off breaks.
  - The 576.02 release notes fixed "VSYNC in NVCP + frame generation causes issues in DLSS 4 games" [5124816] and two "Stutter when using VSYNC" bugs on RTX 50. Driver-level V-Sync overrides are a known fragile path.
- **Class:** CLAIMED (vendor docs). There is no measured gain from force-off on a VRR display.
- **Risk:** AC-safe.
- **Verdict: ADD (fix).** Remove `Vertical Sync` from the global import, so V-Sync goes back to "Use the 3D application setting". Optionally offer "Force off" only in Max for players without VRR who cap FPS.
- Sources: raw.githubusercontent.com/NVIDIA-RTX/Streamline/main/docs/ProgrammingGuideDLSS_G.md, …/ProgrammingGuideReflex.md, us.download.nvidia.com/Windows/576.02/…release-notes.pdf

### 1.2 `gpu-max-clocks` (DisableDynamicPstate, Max) — **likely HARMFUL / PLACEBO on RTX 50**
- **Evidence:**
  - Blackwell's "accelerated frequency switching" changes clocks within a frame. NVIDIA says saving power in idle gaps "frees up the GPU to burst to higher clocks". Locking the P-state removes that headroom inside the same power limit.
  - Undervolt data shows reported clocks can stay high while real work drops. On an RTX 5080 at 960 mV the clock "stayed high" but the FurMark score fell from 5537 to 5257 (-5%).
- **Class:** CLAIMED (vendor). There is no measured gain anywhere.
- **Risk:** AC-safe. It costs idle power and heat.
- **Verdict: SKIP.** Add a `Condition` that skips it on RTX 50 (Blackwell), or drop it.
- Sources: nvidia-rtx-blackwell-gpu-architecture.pdf, en.gamegpu.com RTX 5080 undervolt

### 1.3 `fso-off` (global fullscreen-optimizations off, Extreme) — **PLACEBO for modern games, HARMFUL on dual-CCD X3D**
- **Evidence:**
  - Flip-model windows that get DirectFlip/Independent Flip reach the screen "with efficiency similar to fullscreen exclusive" (DirectX flip-model post).
  - Round-1 [S55]: Microsoft telemetry says FSO is "as good or better than FSE" on average.
  - DLSS-G low-latency V-Sync needs Independent Flip.
  - Global FSE forcing disables Game Bar overlays. Dual-CCD X3D game detection relies on Game Bar (multiple secondary sources; AMD's pages were unreachable).
- **Class:** PLACEBO on flip/DX12 titles; CLAIMED small gain only in some old DX9/DX11 FSE titles.
- **Risk:** AC-safe. It breaks the Game Bar overlay.
- **Verdict:** move it to **Max**, or make it per-game (exe compatibility flag), and skip it on dual-CCD X3D. Irrelevant to the 9850X3D's scheduling, but it gives this rig no benefit either.
- Sources: devblogs.microsoft.com/directx/dxgi-flip-model/, Streamline DLSS-G guide

### 1.4 `cpu-idle-off` idle-disable branch (SMT off) — **risky on a 9850X3D**
- **Evidence:**
  - The 9850X3D already runs 85.9-87.1 °C under all-core load at stock (ComputerBase) and needs 1.25-1.34 V (PCGH).
  - Boost depends on temperature (hwcooling).
  - Disabling idle states keeps every core hot, which shrinks the thermal and electrical budget the single-thread boost uses.
  - Zen 5 clocks ramp in under 1 ms (C&C), so idle-exit latency is already tiny.
- **Class:** CLAIMED (reasoned from measured temperatures). There is no A/B on X3D.
- **Risk:** AC-safe.
- **Verdict: ADD (fix).** Skip the idle-disable branch on X3D CPUs (match `X3D` in the CPU name) and keep only the unpark part. The unpark part is harmless on a single CCD.

### 1.5 `power-throttling-off` note overstates the effect — **PLACEBO for the game on a desktop**
- **Evidence:** Microsoft's QoS table:
  - A focused window is High QoS.
  - Low and Utility QoS throttle only "on battery".
  - On AC power only explicitly tagged Eco and Media threads throttle.
  - The new user-inactivity demotion (`DisableUserPresenceQos`) applies "on battery only".
- **Class:** PLACEBO for the foreground game on AC. It mainly un-throttles apps that opted into EcoQoS (Edge tabs, Efficiency mode).
- **Risk:** AC-safe.
- **Verdict:** keep it (harmless), but fix the text: it does not change how the focused game is scheduled on a desktop. **SKIP** adding `DisableUserPresenceQos` (battery only). Useful only for laptop benchmarking.
- Source: learn.microsoft.com/…/quality-of-service

### 1.6 Power plan EPP = 0 / boost mode — **fine, minor**
- **Evidence:**
  - `PERFEPP` acts only when CPPC v2 autonomous mode is enabled (EPP 0 → register 0 = favour performance).
  - `PERFBOOSTMODE` Aggressive (2) equals Enabled on autonomous CPPC.
  - The heterogeneous `SCHEDPOLICY` / `HeteroClass1InitialPerf` settings apply only to class-1 (hybrid) cores. They do nothing on a 9850X3D.
- **Class:** CLAIMED (docs).
- **Verdict:** keep EPP 0. **SKIP** PERFBOOSTMODE and the hetero settings.
- Sources: learn.microsoft.com perfautonomousmode, perfenergypreference, perfboostmode, schedulingpolicy, static hetero options

### 1.7 Things Lex OS already gets right for this rig (keep)
| Lex OS item | Evidence this round | Class |
|---|---|---|
| `hags-on` (Basic) | Streamline: "HWS must be enabled", otherwise DLSS-G is unavailable. The DirectX HAGS post claims lower scheduling overhead but gives no numbers | Documented requirement |
| `flip-model` (windowed games) | Microsoft Support: moves DX10/11 windowed/borderless games from blt to flip and lowers latency. Turning Auto HDR on turns it on too | CLAIMED (MS) |
| `game-mode` | Game Mode grants foreground apps exclusive CPU sets (Game Mode API) | CLAIMED (MS) |
| Power plan Condition for dual-CCD X3D | The regex `9950X3D` also matches the new 9950X3D2 (substring), so it is covered. A 9850X3D correctly gets the Lex plan | n/a |
| Game Bar / Xbox app kept | Also needed for **Advanced Shader Delivery** (install the Xbox PC app before downloading the game) | CLAIMED (MS) |
| NVIDIA "Prefer maximum performance" | Probably PLACEBO on Blackwell given accelerated switching. Harmless, keep | CLAIMED |

---

## 2. New Windows-side items (Lex OS)

### 2.1 Compatibility check: NVIDIA driver version — **ADD**
- **Exact rule:** read the driver version from `Win32_VideoController.DriverVersion` (the last 5 digits give e.g. 621.01).
  - WARN below **581.94**. The Windows October 2025 update KB5066835 cut FPS by at least 50% in some scenes. Digital Foundry on a 9800X3D + RTX 5090: Assassin's Creed Shadows 34 → 72 FPS after hotfix 581.94.
  - INFO below **621.01**: that is the minimum for Advanced Shader Delivery, along with Windows 11 24H2+ and the Xbox PC app. Microsoft says first-launch shader compilation drops from "several minutes" to "a few seconds" in CoD MW4.
  - INFO below **595.41**: needed for Dynamic MFG.
- **Class:** MEASURED (the KB5066835 regression, DF numbers via Notebookcheck); CLAIMED (ASD).
- **Risk:** none (read-only).
- Sources: notebookcheck.net KB5066835 article, devblogs.microsoft.com/directx/advanced-shader-delivery-is-available-now-across-hardware, Streamline DLSS-G guide

### 2.2 Compatibility check: HAGS on if an RTX 40/50 is present — **ADD**
- **Rule:** read `HwSchMode=2` under `HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers`. Report FAIL "DLSS Frame Generation unavailable" when it is off.
- **Class:** documented requirement.
- **Risk:** none.

### 2.3 Compatibility check: AMD chipset driver / PPM provisioning present — **ADD**
- **Rule:** look for the PnP devices "AMD PPM Provisioning File Driver" and, on dual-CCD parts, "AMD 3D V-Cache Performance Optimizer". WARN if they are missing.
- Chipset 7.02.13.148 shipped PPM 8.0.0.48, V-Cache optimizer 1.0.0.10, and a new "Application Compatibility Database" driver. That driver detects listed games and shrinks their thread pool on multi-CCD CPUs.
- On dual-CCD X3D, also WARN if Game Bar is missing or `fso-off` is applied.
- **Class:** CLAIMED (PCGH summary of AMD notes; AMD pages unreachable).
- **Risk:** none.
- Source: pcgameshardware.de chipset-driver article

### 2.4 LexBench: log the present mode — **ADD**
- Flag runs whose PresentMon/FrameView `PresentMode` is "Composed" instead of "Hardware: Independent Flip". Streamline says to disable V-Sync when composed. The flip-model post says Independent Flip matches FSE efficiency.
- **Class:** diagnostic.
- **Risk:** none.

### 2.5 GAME-SETTINGS: Reflex and frame generation rules for an RTX 5080 — **ADD (documentation)**
- **Reflex On** in every supported game. Use **On + Boost** only when GPU-bound; Streamline QA says Boost is "expect[ed] to have some FPS hit for lowest latency". Reflex gives **no** benefit when CPU-bound (Streamline Reflex guide). That is often the case at 1080p on a 9850X3D, so don't expect Reflex to fix CPU-limited lows.
- **G-SYNC users:** V-Sync on (NVCP or in-game) + Reflex. Reflex lowers latency with V-Sync on when VRR is on.
- **Multi Frame Generation:**
  - KitGuru RTX 5080: Cyberpunk path tracing 54 → 169 FPS at 4X, latency up "just under 16 ms". Hogwarts latency about 40% higher at 4X than with Super Resolution alone.
  - FPS Review RTX 5090: Alan Wake 2 4K maximum latency 78 ms at 4X vs 61.8 ms native maximum. 2X stays below native average; 3X and 4X exceed it.
  - HWCooling: start from a base of at least 40-50 FPS.
  - Streamline: with V-Sync at 60 Hz, latency grows above 4X.
  - **Rule:** MFG off in competitive games. In single-player use 2X (3X/4X only on high-refresh displays) with a base of at least 50-60 FPS.
- **Class:** MEASURED (KitGuru, FPS Review); CLAIMED (NVIDIA docs).
- **Risk:** AC-safe.
- Sources: kitguru RTX 5080 p27, thefpsreview 5090 p5, hwcooling 5080 p9, Streamline guides, NVIDIA DLSS 4 article (flip metering on RTX 50; "latency halved" claim has no baseline, so it is CLAIMED only)

### 2.6 Resizable BAR forced globally — **SKIP**
- **Evidence:**
  - RedGamingTech, RTX 5090 + 9950X3D: Port Royal +10%, Doom TDA 0%, Ratchet & Clank and Silent Hill 2 "modest/decent" gains, God of War Ragnarök average slightly up but **1% lows and frame times worse**.
  - FPS Review: stutter in Hogwarts with ReBAR forced.
  - The NVIDIA App, GPU-Z and the BIOS can say "on" while the driver profile keeps it off per game. That is by design: whitelist.
- **Class:** MEASURED (mixed, single systems).
- **Risk:** AC-safe. Instability or stutter in some titles.
- **Verdict:** keep **SKIP** as a Lex OS tweak. The BIOS-GUIDE already says ReBAR on in BIOS with the driver default.

### 2.7 CPU affinity / CPU sets / Process Lasso for games — **SKIP on this rig**
- A single CCD has no cross-CCD penalty to avoid.
- CPU-set "soft" affinity yields to hard masks.
- Game Mode already reserves exclusive CPU sets for API users.
- The cross-CCX cost exists only on dual-CCD parts (about 7% when forced across).
- **Class:** CLAIMED/MEASURED (C&C).
- **Risk:** AC-safe, but anti-cheats dislike third-party affinity injectors.
- Sources: learn.microsoft.com cpu-sets, expandedresources, chipsandcheese gaming workloads

### 2.8 Windows 11 25H2 vs 24H2 — **no action**
- Measured equal (±1.3%) on a 9800X3D + RTX 5090. The Image Builder can target either. Riot's 24H2 minimum is already checked.

---

## 3. BIOS-GUIDE updates (this rig)

### 3.1 BIOS version — **BIOS-GUIDE (fix)**
- The guide says "newest AGESA 1.2.0.x". This is wrong for a 9850X3D: AGESA 1.2.0.0 is only the boot minimum, and **AMD recommends AGESA 1.2.7.1** (PCGH).
- heise reports AMD blaming board vendors' excessive voltages and PBO defaults for Ryzen 9000 / 9800X3D deaths, mostly on ASRock boards. ASRock needed several BIOS rounds; the last cross-AM5 fix was in May 2025.
- **Step:** flash the newest BIOS (AGESA 1.2.7.1 or newer) before EXPO/PBO. ASRock owners especially.
- **Class:** CLAIMED (AMD via PCGH/heise).
- **Risk:** AC-safe. A BIOS flash can reset Secure Boot/fTPM, so recheck them with the Lex OS compatibility check afterwards. FACEIT and Vanguard need both.

### 3.2 PBO power limits: keep stock PPT/TDC/EDC on a 9850X3D — **BIOS-GUIDE (change)**
- The guide currently says PPT/TDC/EDC = Motherboard.
- Gaming package power is 108 W (PCGH) / 117 W (ComputerBase) against a 162 W PPT, so games never hit the limit. Raising it only adds all-core heat on a chip already at 86-87 °C in Handbrake at stock, and boost falls with temperature.
- **Step:** PBO = Advanced, **PBO Limits = Disabled/Auto (stock 162 W PPT)**, Boost Override +200 MHz, Curve Optimizer negative per core. Scalar Auto.
- **Class:** MEASURED (power, temperatures) → reasoned verdict.
- **Risk:** AC-safe.

### 3.3 Curve Optimizer validation: make CoreCycler mandatory — **BIOS-GUIDE (change)**
- **Evidence:**
  - CoreCycler README: one core at a time, Prime95 **SSE** (lightest load, highest boost), then AVX/AVX2.
  - Its example: a 5900X passed 24 h of all-core Prime95 at CO -30 with +75 MHz, but per-core testing at +0 needed -9 on one core.
  - Start per core at -15/-20 and move in steps of 2-3.
  - PCGH: negative CO often passes Cinebench and long stress tests yet crashes or freezes in games, because of light, fluctuating high-boost loads. Diagnose by disabling CO with EXPO/PBO limits unchanged, then go per core.
- **Step:** after the guide's y-cruncher/OCCT runs, run CoreCycler (default config) at least 10-15 min per core for a first pass and overnight for final, then a few days of real games. Watch for WHEA-Logger events and silent freezes.
- Replace the guide's "CoreCycler (not in the opened sources)" note with this.
- **Class:** MEASURED (CoreCycler example, single chip) / CLAIMED.
- **Risk:** AC-safe. An unstable CO can corrupt files, so test before ranked play.
- Sources: github.com/sp00n/corecycler, pcgameshardware.de CO-crash article

### 3.4 Judge tuning by work done, not by the clock reading — **BIOS-GUIDE (add)**
- igorslab: a 9800X3D lost "up to 35%" in y-cruncher AVX-512 at the same reported clock. Only page 1 was readable; the cause was not settled.
- Chips and Cheese: Zen 5 AVX-512 dips are transient (about 22 ms, roughly -150 MHz steady state).
- The RTX 5080 shows the same effect: score -5% at 960 mV while the clock "stayed high".
- **Step:** for CPU CO and GPU undervolts, accept a setting only if benchmark score / FPS holds. Also watch HWiNFO "effective clock".
- **Class:** MEASURED (partial).
- **Risk:** none.

### 3.5 FCH Spread Spectrum: leave Auto/Enabled — **BIOS-GUIDE (add)**
- NVIDIA 576.02 fixed "Multiple users reporting black screen issue when disable the 'FCH Spread Spectrum' settings" [5204493] on RTX 50. There is no FPS benefit from disabling it.
- **Class:** CLAIMED (vendor bug list).
- **Risk:** AC-safe.

### 3.6 CPPC / CPPC Preferred Cores: leave Auto/Enabled — **BIOS-GUIDE (add)**
- The 9800X3D's core-to-core boost spread is about 10 MHz (C&C). SkatterBencher's 9850X3D showed about 125 MHz (round 1). Toggling preferred cores therefore barely changes which frequency a game gets.
- Forum reports of jitter fixes are dual-CCD and anecdotal (snippets).
- Keep Global C-State Control Enabled, as the guide already says.
- **Class:** PLACEBO to toggle.
- **Risk:** AC-safe.

### 3.7 EXPO 1.2 "Ultra Low Latency" kits/profiles — **BIOS-GUIDE (add)**
- PCGH, 9600X + RTX 5090: ULL kits about 1 point over a plain EXPO kit in Death Stranding 2. F1 25 137.9 vs 134.4. "Cannot recommend at current prices".
- Noobfeed: ULL helps the 9700X more than the 9800X3D. AMD's +13% / +15% lows is vs JEDEC on a 9700X.
- *(snippet, not opened)* TechSpot: about +3 FPS on a 9800X3D in Marvel Rivals.
- **Step:** don't buy ULL kits for X3D. If the board offers an EXPO 1.2 ULL profile for an existing kit, treat it as a memory OC and test it (TM5/Karhu/OCCT).
- **Class:** MEASURED (small).
- **Risk:** AC-safe.

### 3.8 Curve Shaper — **BIOS-GUIDE (clarify)**
- SkatterBencher: five frequency bands (Min/Low/Med/**High = gaming**/Max) × three temperature points (-5 / 50 / 90 °C). It stacks on CO, which has the bigger effect. The usual approach is to undervolt only the High band at the 50 °C and 90 °C points. No measured gains are published.
- **Step:** optional after per-core CO is stable. Expect little gain (as the guide already says).
- **Class:** CLAIMED.
- **Risk:** AC-safe.

### 3.9 SMT: keep the optional per-game A/B — **BIOS-GUIDE (no change)**
- C&C: SMT mode transitions are costly when the OS schedules background work onto the busy core's sibling. That is a plausible mechanism for the measured +3-5% SMT-off gains in round 1. Keep "On by default, test per game".

### 3.10 RTX 5080 undervolt (outside Lex OS, appendix) — **BIOS-GUIDE (GPU appendix, optional)**
- GameGPU, Zotac 5080 AMP Extreme, FurMark 2:
  - 985 mV: 336.7 W, 79 °C.
  - **965 mV: 3068 MHz average, 317.3 W, 74 °C, best score (5537).**
  - 950 mV: 289.4 W, 70 °C, but score -12.5%.
- Single source, synthetic. Silicon varies.
- **Step:** use Afterburner's curve editor, flatten at about 950-1000 mV, validate in real games (not FurMark), and keep it only if FPS holds.
- **Class:** MEASURED (one card).
- **Risk:** AC-safe. Afterburner is allowed by Vanguard, FACEIT, EAC and BattlEye. Avoid kernel tools that anti-cheats block.

---

## 4. Items reviewed and rejected

| Item | Why | Class | Verdict |
|---|---|---|---|
| `DisableUserPresenceQos=1` | Battery-only demotion | PLACEBO on desktop | SKIP |
| `SCHEDPOLICY` / hetero power settings | Hybrid (class-1) cores only | PLACEBO on 9850X3D | SKIP |
| `PERFBOOSTMODE=2` | Same as Enabled on autonomous CPPC; X3D boost is firmware-managed | PLACEBO | SKIP |
| Force ReBAR globally (NPI) | Mixed; God of War 1% lows worse, Hogwarts stutter | MEASURED mixed | SKIP |
| Lock GPU P-state | Fights Blackwell clock switching | CLAIMED harmful | SKIP (remove from Max on RTX 50) |
| Raise PPT/TDC/EDC for gaming | Gaming power ≈ 108-117 W < 162 W | MEASURED no headroom use | SKIP |
| EXPO ULL kits | ~1-3% on X3D | MEASURED small | SKIP (buying) |
| Process affinity / CCD pinning | Single CCD | n/a | SKIP |
| Windows 25H2 upgrade for FPS | ±1% | MEASURED | no action |

## 5. Gaps
- AMD release notes and KB pages (chipset 8.x notes, 9850X3D support, Game Bar requirement) returned 503 every time, so AMD-specific claims rely on PCGH and secondary sources.
- No opened source has an A/B of C-state/idle-disable or FSO-off on a 9850X3D. Those verdicts are reasoned from measured temperatures and voltages.
- No written Buildzoid timing sheet was reachable (Overclock.net paywall). Round-1 memory guidance stands.
