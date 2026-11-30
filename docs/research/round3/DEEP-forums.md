# Round 4 DEEP: forums, non-English communities, GitHub, measured reviews

**PC:** Ryzen 7 9850X3D · GIGABYTE B850M GAMING X WIFI6E · ZOTAC RTX 5080 SOLID CORE OC 16 GB · v-color Manta
XFinity 2x16 GB DDR5-6000 CL30-38-38-76 (SK hynix, die unknown) · Windows 11 25H2/26H2 · CS2, Valorant, Fortnite,
Apex, CoD. Date of research: 2026-11-30.

**Goal:** measured ways to raise average FPS, 1% lows and lower input latency **beyond what Lex OS already does**
(PLAYBOOK-9850X3D, BIOS-GUIDE, GAME-SETTINGS, REGISTRY-AUDIT, research rounds 1-3 were read first; nothing below
repeats a finding already there unless it corrects or extends it).

**Hard rule kept:** VBS/HVCI, Secure Boot, fTPM, IOMMU, SVM stay on. Nothing below needs them off.

**Sources:** `DEEP-sources.txt` lists 105 URLs as `[D#]`; **103 are new** (not in any `docs/research/**/*sources*.txt`),
D32 and D82 are the same documents as earlier rounds. Places marked "[seen before]" without a number point to pages already in
earlier source lists (GN 9850X3D review, Microsoft KB4073119, Bitsum anti-cheat page, Microsoft 26H2 IT-pro guide).
About 30 pages were read in full; the rest are search extracts of blocked pages, marked "snippet" in the sources file.

**How to read the labels**
- **Measured** = numbers from a test (who, what hardware). **Vendor** = maker's own claim. **Anecdote** = one owner.
- **(snippet)** = the page blocked automated reading (overclock.net, TechPowerUp, Blur Busters, Quasarzone, ROG
  forum, zod.kr, eTeknix returned 402/403/Cloudflare). The number comes from a search-engine extract of that page,
  not from reading it. Treat as **UNVERIFIED** until someone opens it in a browser.
- **Where:** BIOS = BIOS playbook · GPU = GPU tuning section · LEX = Lex OS tweak or compatibility check ·
  GAME = GAME-SETTINGS · BENCH = LexBench/LexTune.

---

## 0. Ranked list (highest expected gain on THIS PC first)

| # | Change | Exact setting | Measured gain (source) | Risk | Anti-cheat (Vanguard/FACEIT) | Where | Status |
|---|---|---|---|---|---|---|---|
| 1 | **Make memory tuning refresh-mode aware** (AGESA 1.2.8.0+ "Mixed" refresh) | Check mode in ZenTimings ≥1.36; keep **Mixed**; set tRFC1 → tRFC2 = tRFC1 → tune tRFCsb separately; then tREFI 65535 | Tuned subtimings on 9850X3D + RTX 5090, 18 games FHD: **+9.1% avg, +16.7% 1% lows** vs stock [D40 snippet]; CS2 1% lows 281 → 321 (+14%) from 4800C38 → 6000C26 [D34]; PCGH: P1 gaps up to ~20% between memory configs on 9850X3D [D36] | M (stability; silent errors) | None (BIOS memory timings) | BIOS | Gain: Mixed evidence. Mode facts: Measured/vendor |
| 2 | **FCLK: pick the fastest, not the highest** | Test 2100 / 2133 / 2167 / 2200 one by one with LexBench in a CPU-bound game; keep the best FPS. VSOC 1.20-1.25 V | All 13 binned 9850X3D held 2200, top 3 hit 2233 [D31]; but eTeknix measured up to **−10% FPS and −35 fps 1% lows at 2200** on a 9850X3D [D37 snippet]; Quasarzone owner: 6400 1:1 + FCLK 2133 best across 16 games [D41 snippet]; Hardwareluxx: 2200 → 2167 "no change" [D38] | M | None | BIOS | Measured but conflicting → test per chip |
| 3 | **RTX 5080 OC: core first, memory only to +1000-1500** | Power limit max; core +300 to +425 (≈3.0-3.2 GHz); memory +1000 → +1500, stop when FPS stops rising; or curve 0.95-0.98 V | TPU (MSI Expert): **+11% real-game, +12% with max PL** [D51 snippet]; FPS Review FE: +350 core, 31 Gbps, PL +8% = **+7-9% avg** [D55]; OcUK owner +400/+2000 Cyberpunk 1440p **86 → 96 fps (+12%)** [D54]; two owners: memory gains flat past +1000-1500 [D54] | M (crashes; GDDR7 hides errors) | OK with current Afterburner (RTCore64 blocklist issue already in Lex docs) | GPU | Measured |
| 4 | **CS2 stays on DX11** (not Vulkan) | No `-vulkan` | Ryzen 7 9700X + RTX 5070 Ti, 610.47: DX11 **907.6 / 255.8** vs Vulkan **812.9 / 238.4** avg / 1% low (−10.4% / −6.8% on Vulkan) [D66]; a Nov 2025 community sheet (9700X + 5070 Ti) found Vulkan lows sometimes higher, with big run-to-run spread [D115] | L | FACEIT reportedly disallows `-vulkan` (round 2) | GAME | Measured (one tester) |
| 5 | **CS2 only: keep the game off core 0 and SMT siblings (CPU Sets)** | Process Lasso **CPU Sets** (soft) for `cs2.exe`: logical CPUs 2,4,6,8,10,12,14 (core 0 and all SMT siblings excluded). Never hard affinity, never Valorant | 7800X3D + RX 9070 XT, 3 runs each, CapFrameX: stock **827 / 255 / 221** → **897 / 284 / 241** avg / 1% / 0.1% (**+8.4% / +11.2% / +8.7%**). SMT-only exclusion was +1-2%: the gain is from leaving core 0 free [D46] | M | **Valorant: NO** (Vanguard errors reported with a Process Lasso CPU rule, Mar 2026 [D84]). FACEIT: anecdote only [D85] | LEX Experimental / GAME | Measured (one tester, other CPU) |
| 6 | **Validate every BIOS step with p99 / 0.1% lows, not averages** | LexBench keep-rule: require 1% and 0.1% lows (or p99 frametime) not worse; add "spike rate" = % frames > 2x median | Peer-reviewed CS2 study: a typical "optimized" profile (High Performance plan, services off, NVIDIA max perf + HQ→HP filtering + Low Latency **Ultra** + threaded opt) gave **+3.3% avg FPS but p99 +1.78 ms and spike rate 0.09% → 11.75%** [D70] | L | None | BENCH | Measured (10 runs/profile) |
| 7 | **Valorant: Raw Input Buffer ON when polling > 1000 Hz** | Settings > General > Mouse > Raw Input Buffer = On | Riot patch 3.07: "**major performance improvement** with 8000 Hz polling rate mice", identical input latency [D82, seen before for network]; community guide: 4-8 kHz without it causes drops on flicks [D83] | L | Riot setting | GAME | Vendor |
| 8 | **NVIDIA driver hygiene (late-2026 branch)** | Avoid **621.14 / 621.24** (idle SSD writes); use **621.40** (reported fix) or **621.01**; avoid **610.47** (G-SYNC pacing, use 610.52+); after any driver: LexBench | 621.14/621.24: `NVDisplay.Container.exe` rewrites `C:\ProgramData\NVIDIA Corporation\nvtopps\nct\nvlog.nvlgstg` at **515 MB / 5 min idle, up to 30 GB/h**; 621.01 **< 2 MB / 5 min** [D22][D23][D24]; 610.47 broke G-SYNC pacing (fps swinging 60-240), fixed in 610.52 [D19]; 595.59/595.71 voltage cap cost **up to 16%** on OC'd cards, later hotfixed [D57][D58] | L | None | LEX (compat check) + docs | Measured (users) / vendor |
| 9 | **PBO +200 on the 9850X3D is mostly a 1%-low tweak** | Already in playbook; keep it; judge by 1% lows | Tom's: **+0.9% avg** but **CS2 1% lows ≈ +21%** with PBO on 9850X3D [D45 snippet] | L | None | BIOS (keep) | Measured (snippet) |
| 10 | **Close RGB / vendor control software while gaming** (GPU MCU polling) | Set RGB static in firmware or uninstall; don't run GIGABYTE Control Center/RGB Fusion, FireStorm/Spectra, OpenRGB, iCUE, Armoury during games | GCC lighting commands to RTX 50 cards' lighting MCU caused frametime hitches "in lockstep" with LED changes after driver 595.71 (Bilibili 51972 investigation, Nov 2026); newer GCC reportedly fixed [D88][D89]. Older Level1Techs X3D thread: MSI Afterburner monitoring also causes dips on X3D [D108] | L | None | LEX (compat WARN) | Anecdote + vendor follow-up |
| 11 | **Use PawnIO-based tuning tools, never WinRing0** | ZenTimings ≥1.39, CurveSmith, PboStudio, ZenMaster (PawnIO); don't install WinRing0 tools | Defender flags `VulnerableDriver:WinNT/Winring0` (Microsoft lists ZenTimings, LHM etc.) [D78]; PawnIO tools for per-core CO/SMU work exist on GitHub [D72][D73][D74]; Windows 11 24H2+ drops trust for cross-signed kernel drivers from April 2026 [D80][D81] | L | Vanguard blocks vulnerable drivers (VAN: INCOMPATIBLE SOFTWARE) | LEX (compat check) + docs | Vendor |
| 12 | **Turn on AMD error reporting before CO/FCLK tuning** | AMD CBS > NBIO Common Options > Advanced Error Reporting = Enabled/Supported (path from an ASUS-board owner; **UNVERIFIED** on GIGABYTE) | AM5 ships with WHEA reporting off by default per one owner, so unstable FCLK/CO can be silent [D38] | L | None | BIOS | Anecdote |
| 13 | **Add AIDA64 SHA3 loop to the CO test list** | Run after CoreCycler; treat any freeze as fail | A 9800X3D at CO −30 froze in AIDA64 SHA3 while Cinebench passed; −25 passed 10 loops [D38]; Black Ops reported sensitive to too-deep CO [D38] | L | None | BIOS | Anecdote |
| 14 | **PresentMon 2.6 in LexBench** | Update bundled PresentMon to 2.6.0; log D3D12 PSO-compile columns | 2.6: **78% less capture CPU under load**, per-frame PSO compile count/time (separates shader stutter from tweak effects) [D47] | L | None | BENCH | Vendor |
| 15 | **Watch: KB5132061 on Zen 5** | No action in product; re-run LexBench after every Patch Tuesday; record KB in LexBench log | 9850X3D: CB R23 MT **23,109 → 20,915**, uninstall 22,865, reinstall 20,791 (−9%); CPU-bound Cyberpunk 720p median **215.6 → 201.7 fps (−6.4%)**, same clocks/power [D59]. Hypothesis (unconfirmed): AMD-SB-7073 Zen 5 TSA mitigation (10 Nov 2026) [D60] | — | Don't uninstall security updates on an anti-cheat PC | docs / BENCH | Measured (n=1, A/B/A) |

Smaller or "no change" items are in section 3; rejected items in section 4.

---

## 1. Details for the top items

### 1.1 DDR5 refresh mode (the "Rowhammer mixed mode") — what it is and what to do

**What changed (vendor + measured):**
- AMD's answer to the ETH Zürich **Phoenix** DDR5 Rowhammer attack (which flipped bits on **all 15 SK hynix DDR5
  DIMMs** tested [D3]) is "Mixed Refresh Mode", described in AMD-SB-7048 as "an existing DRAM workaround" OEMs can
  enable [D2].
- Three modes now exist on AM5 boards (ASUS names; GIGABYTE calls it the "mixed mode option" in F9/F10a notes) [D1][D8]:

  | Mode | Underlying value | Refresh commands | Timings that are actually used |
  |---|---|---|---|
  | Normal | NORM | all-bank (REFab) | **tRFC1** only |
  | Fine Granularity | STRICT | fine-granularity all-bank | **tRFC2** |
  | Mixed | RELAXED | all-bank + same-bank (REFsb) | **tRFC2 and tRFCsb** |

- ASUS says AMD changed the **default to Mixed from AGESA 1.2.8.0**; ASRock switched with 1.3.0.0a [D12]. A quick
  test by UNIKO's Hardware on a GIGABYTE B850M (F6, AGESA 1.2.8.0) found GIGABYTE's default was still **Normal**
  (only tRFC1 effective) [D9]. **So on this board the default on F11e is UNVERIFIED: read it in ZenTimings.**
- **ZenTimings 1.36** (16 Feb 2026) added "Display Bank Refresh Mode"; 1.39 moved to the PawnIO driver [D16][D17].
- **Why it matters:** old manual profiles assumed tRFC2/tRFCsb were ignored. In Mixed mode they are live, so a
  formerly stable tune can now fail training, throw WHEA or crash games [D12]. PCGH's advice: load defaults, test
  without EXPO, check mode with ZenTimings ≥1.36, re-test the old profile, relax tRFC2/tRFCsb if needed [D12].

**Performance (measured):**
- NoobFeed (Crosshair X870E Hero, AGESA 1.3.0.0, G.Skill 6000 CL28 **SK hynix 16 Gb M-die**): with EXPO, Auto ≈
  Mixed; **Normal and FGR were both slower than a dialed-in Mixed**; FGR worst on bandwidth tests; Mixed's advantage
  needs **tRFCsb well below tRFC2**; at tREFI 65000 the gaps shrink [D13].
- ROG-forum / OCN users: gaming differences between modes "super small"; AIDA64 latency is not a good predictor [D9 snippet][D10 snippet].
- PCGH editor: no measurable change from tRFCsb in his test [D12]. Buildzoid tested the modes on dual-rank 24 Gb
  M-die (Feb 2026 video, results not machine-readable here) [D14].
- The only "cost" number in circulation (−8.4% SPEC) is the Phoenix authors' **3x refresh-rate** proposal, which is
  **not** what AMD shipped [D11]. PCGH notes AMD's approach targets heavily used rows, and that raising tREFI by
  hand does not undo it [D11].

**Exact procedure for this kit (BIOS):**
1. After the F11e flash and EXPO, open ZenTimings ≥1.36 and write down: refresh mode, tRFC, tRFC2, tRFCsb, tREFI.
2. Set the refresh mode **explicitly to Mixed** (the security default; there is no measured gaming reason to run
   Normal, and PCGH advises against Normal permanently [D12]).
3. Start points (test, don't trust): Buildzoid's 2023 "low effort" Hynix 16 Gb A/M-die list at 6000:
   **tRAS 30, tRC 68, tWR 48, tREFI 50000, tRFC 500, tRFC2 400, tRFC4/tRFCsb 300, tRTP 12, tRRD_L 8**, primaries at
   EXPO, VSOC 1.25 V, VDD/VDDQ/VDDIO 1.35 V [D18 snippet]. It was written for Normal-mode-era Ryzen 7000; in Mixed
   mode the tRFCsb number now matters, so if training fails set **tRFC2 = tRFC1** (ASUS advice [D12]) and raise tRFCsb.
   One stable Mixed-mode example from PCGH's forum (Kingston CL30/CL36, EXPO): tRFC 884 / tRFC2 480 / tRFCsb 390 [D12].
4. M-die vs A-die: an OCN rule of thumb is that tRFC 440 at 6400 boots on A-die and not on M-die [D102];
   M-die owners report a floor around **tRFC 460-484** [D103]. Both are anecdotes. One ASUS engineer also warned that some Chinese-vendor kits (Kingbank) ship SPD tRFC2/tRFCsb that are too tight for Mixed mode [D107].
5. tREFI: 65535 (most of the gain per an Overclockers.ua tuner "tREFI=65535 is 3/4 of the whole OC" [D43]); keep
   DIMMs < 50 °C or fall back to 50000 (already in Lex playbook).
6. Test: TestMem5 anta777 Extreme 3+ cycles, then y-cruncher VT3, then **cold boots**. A Level1Techs case shows Auto
   tRFC that was too short passed light use and per-kit tests but **silently corrupted memory** (60 processes crashed
   under stressapptest, a corrupted inode on disk); Memtest86+ older than 9.00 hangs on Zen 5 [D93]. That is mixed
   kits, not this one, but it is the failure mode to fear.
7. Re-read ZenTimings after **every** BIOS update: AGESA updates can silently re-enable Mixed with tighter auto values.

**Measured value of the whole memory step on a 9850X3D:**
- zod.kr summary of a Quasarzone owner: 18 games, 9850X3D + RTX 5090, FHD built-in benchmarks: manual RAM OC
  **+9.1% avg, +16.7% 1% lows** vs stock, mostly from tRC/tREFI/tRFC [D40 snippet, one person].
- smzdm (ROG X870E Dark Hero, CS2 at 1440p high): **6000 C26: 542 avg / 321 1%**; 4800 C38 dual: 281 1%;
  4800 single stick: 531 / 281 [D34]. → +14% 1% lows from memory alone in CS2.
- PCGH, 16 games, 9850X3D, DDR5-4800 vs 5600 vs 6000 XMP: **P1 differences up to nearly 20%**, averages up to ~14%
  in single titles; AMD's slide claimed ≤1.6% [D36][D50][D106].
- TechPowerUp, 9800X3D + RTX 4090, 8 kits 4800-8000: **~2% average** spread, but **1% low +13% and 0.1% low +16%**
  in Forza Horizon 6, 0.1% low +24% in Elden Ring [D48][D49].
- GN (9850X3D, DDR5-4800 vs 6000): −8.3% Outer Worlds 2, −5.5% Dragon's Dogma 2, most others within 1% [seen before].
- **Bottom line:** averages barely move; **1% and 0.1% lows move 5-17%**. This confirms Lex's existing step 15 and
  is the strongest BIOS lever left; what is new is the refresh-mode trap.

### 1.2 FCLK on the 9850X3D

- **Silicon:** sugi0lover (Overclock.net) binned 13 retail 9850X3D: **all 13 stable at FCLK 2200, best three 2233**,
  memory 8200-8600 MT/s, ~1.31 V average Vcore for 5.625 GHz; worst chip 1.355 V for 5.6 GHz [D31] (Chinese
  report of the OCN post). OCN Zen 5 X3D club: one 9850X3D at 2200 with **1.21 V SoC**; "some samples dislike high SoC
  with high FCLK; back off to 2133 with 6400" [D4 snippet]; another owner: 2 of 10 chips at 2233, rest 2200 [D5 snippet];
  a Samsung-kit 9850X3D at 2133 1:1 with 1.25 V SoC [D6 snippet].
- **But higher was not faster for everyone:** eTeknix 9850X3D memory scaling: 6400 CL32 208 fps → 6800 CL32 205 →
  raising FCLK cost up to **10% (188 fps)**, and at 1440p 1% lows **up to 35 fps lower** with 2200 [D37 snippet via
  Korean/Russian summaries]. Hardwareluxx: 2200 → 2167 changed nothing for one owner [D38]. i2hard: both X3D chips
  topped out at **2166** with 8000 MT/s 2:1 [D42]. Chiphell's Hynix DDR5 guide stresses keeping MCLK:UCLK 1:1 and tuning ODT/timings over chasing clocks [D112].
- **Why it can be slower without crashing** is not documented by AMD; one AnandTech poster notes Zen 4/5 error
  reporting may be disabled, so instability is invisible [snippet, D38 context]. **UNVERIFIED mechanism.**
- **Change to playbook step 12:** keep "2000 → 2100 → 2133/2167", but add 2200 as optional and change the keep-rule
  from "stop at first error" to "**keep the setting with the best LexBench 1% lows, with AER on (item 12)**".
  VSOC target ~1.20-1.25 V, never above 1.30 V.

### 1.3 RTX 5080 tuning refinements (extends playbook 3b)

| Data point | Settings | Result | Src |
|---|---|---|---|
| TPU, MSI RTX 5080 Expert | manual OC on top of factory OC | **+11% real-game, +12% with max PL** | [D51 snippet] |
| TPU, all 2025 5080 reviews | memory slider | driver/tool limit then; +3000 needs Afterburner 4.6.6 β5 build 16555 + patched DB, up to 36 Gbps | [D51][D52][D53] |
| FPS Review, 5080 FE | +350 core (3124 MHz avg), 31 Gbps, PL +8% | **+7-9% avg** | [D55] |
| OcUK, ZOTAC AMP Infinity | +400 core, +2000 mem, **80% PL**, 288 W peak | Cyberpunk 1440p max no FG **86 → 96 fps** | [D54] |
| OcUK, MSI Gaming Trio | UV 0.97 V / 0.94 V / 0.91 V | Time Spy GPU 35,140 @ 350 W / ≈ same @ 315 W / 34,109 @ 295 W | [D54] |
| OcUK, Gigabyte Gaming OC | +470 @ 0.970 V, mem +1000 (+1500 no effect) | 88-89 fps Steel Nomad, ~300 W, 60 °C; **+500 passed Steel Nomad but crashed games** | [D54] |
| LTT owner | 69% PL + OC | Steel Nomad 86.6 → 81.4 fps (−6%) at ~250 W | [D56] |

**New guidance for the playbook (GPU):**
- Memory: step +500 → +1000 → +1500; stop when the FPS gain is < 1%. Two owners saw no gain past +1000-1500; a
  third gained 1-2 fps at +3000 only on a static screen [D54]. GDDR7 has on-die error handling, so "no artifacts"
  is not "stable": judge by FPS (Lex already says this; now with data).
- Core: +300 is near-universal, +400-470 common; validate **in games**, because a Steel Nomad pass is not enough [D54].
- Undervolt sweet spot **0.94-0.98 V**; below ~0.94 V expect single-digit FPS loss [D54].
- **Driver check before blaming the OC:** 595.59/595.71 capped voltage (RTX 5090 at +300 dropped to 0.990 V and
  < 3 GHz; up to 16% loss on OC'd cards), later hotfixed [D7][D57][D58].
- **Where it helps:** Fortnite DX12, CoD, Apex at higher settings or 1440p+. In CS2/Valorant at low settings the 5080
  is not the limit (Valorant 1% lows > 360 fps on 9800X3D + 5080 per ProSettings), so GPU OC gives ~0 there.
- ZOTAC SOLID CORE OC power-limit headroom is still **UNVERIFIED** (no review found). A Medium write-up on a 5080 saw Steel Nomad power 345 → 300 W with an undervolt and no meaningful speed change [D114].

### 1.4 CS2: two measured wins and two measured costs (one tester, 7800X3D) [D46]

All runs: 3 passes on the CS2 FPS Benchmark workshop map, CapFrameX, Windows 11 Pro, HAGS + Game Mode on.

| Change | Avg | 1% | 0.1% |
|---|---|---|---|
| Stock | 827.4 | 255.2 | 221.3 |
| CPU Sets: core 0 off | 863.0 | 276.3 | 237.8 |
| CPU Sets: SMT off | 846.5 | 261.4 | 228.4 |
| CPU Sets: SMT off + core 0 off | **897.2** | **283.7** | **240.6** |
| Memory Integrity **on** (vs off) | 874.6 vs 900.1 (−2.8%) | 273.6 vs 287.8 (−4.9%) | 234.3 vs 248.2 |
| FACEIT AC running (vs none) | 855.9 vs 900.1 (−4.9%) | 270.0 vs 287.8 (−6.2%) | 232.4 vs 248.2 |
| Anti-Lag 2 on | −3.9% | ≈ | ≈ |
| `-high` launch option | +0.2% | — | — |
| `+r_drawparticles 0` | +2.6% | — | — (restricted on official servers) |

- **CPU Sets** (soft scheduler hint) vs **affinity** (hard): same gain; the author claims hard affinity can upset
  kernel anti-cheat. **Pinning or excluding the FACEIT AC process gave nothing.**
- Lex OS proposal: **LexTune Experimental "cs2-cpusets"**: test with Process Lasso CPU Sets on `cs2.exe` only
  (logical CPUs 2,4,...,14 on the 9850X3D; confirm SMT sibling numbering in Task Manager). Keep only if LexBench
  1% lows improve ≥ 3%. **Never** for `VALORANT-Win64-Shipping.exe` (Vanguard error report [D84]); Bitsum's own
  anti-cheat page suggests applying rules to the launcher if the game process is protected [seen before].
- HVCI and FACEIT costs are **not optional** (anti-cheat) but explain why this PC's CS2 numbers will sit 5-10% under
  reviewers who test without them; LexBench notes should record HVCI state.

### 1.5 LexBench keep-rule: lows and spike rate (from a peer-reviewed study)

Rigoli & Padoin (ERAD-RS 2026), CS2, 10 deterministic runs per profile, PresentMon + FrameView + LatencyMon [D70]:

| Profile | FPS | Mean ms | p95 ms | p99 ms | Spike rate (> 2x median) |
|---|---|---|---|---|---|
| Out of the box | 272.64 | 3.670 | 5.520 | 6.017 | 0.09% |
| "Optimized" (High Perf plan, Search/SysMain/telemetry off, NVIDIA max perf, HP texture filtering, **LLM Ultra**, threaded opt on) | 281.61 | 3.553 | **6.987** | **7.795** | **11.75%** |

- Old hardware (i7-10700K + GTX 1060, driver 581.80), but it is the cleanest A/B on "tweak packs" found. It
  supports Lex OS's choices (no LLM Ultra, no global max-perf, no HP filtering) and shows why the keep-rule must
  include tail metrics. **Add spike rate and p99 to LexBench output; reject any tweak that raises them.**

### 1.6 NVIDIA driver state, late 2026 (for the Compat check and docs)

| Driver | Date | Issue | Src |
|---|---|---|---|
| 595.59 → 595.71 | Mar 2026 | Voltage cap; OC'd cards up to −16%; hotfix later | [D7][D57][D58] |
| 595.97 | late Mar | community "last good G-SYNC" before 610 | [D19] |
| 610.47 | 26 May | G-SYNC frame pacing broken (mostly Ada), Smooth Motion crashes; Horizon ReBAR −30-50% | [D19][D20] |
| 610.52 | 8 Jun | hotfix for the above | [D19] |
| 621.01 | 21 Oct | Advanced Shader Delivery; clean on SSD writes | [D24] |
| 621.12 hotfix | late Oct | fixes RTX 50 video/black screen, **loses ASD support** | [D94] |
| 621.14 / 621.24 | 4 / 12 Nov | NVDisplay.Container log rewrite 515 MB/5 min to 30 GB/h idle | [D22][D23][D24][D25] |
| 621.40 | 24 Nov | reportedly fixes SSD writes; new black-screen/flicker reports (multi-monitor) | [D21 snippet] |

- **Lex OS Compat check (new, Basic):** if `nvlog.nvlgstg` grows > 50 MB in 60 s while idle, WARN "this NVIDIA
  driver has the idle-write bug: update to 621.40+ or roll back to 621.01". Not an FPS item, but it is constant
  background disk I/O during play.
- Note for the playbook's "NVIDIA 595.97+" line: bump to "**621.40, or 621.01 if 621.40 gives black screens**".
- Lex's `nvidia-profile` turns on **Automatic Shader Compilation**; one Guru3D commenter stopped the log growth by
  disabling ASC at idle, but the cause is **unconfirmed** and other sources say it is unrelated [D25]. Don't change
  the tweak; mention it in the WARN text.
- NVIDIA Profile Inspector issue tracker (Oct-Nov 2026): import failures across driver branches (#502 on 620.02),
  `NVAPI_ACCESS_DENIED` saves (#504), "Driver 621.07 issues?" (#515) [D65]. **Lex's NPI import must verify the
  values after import** (read back) rather than trust the exit code.

---

## 2. Watch items and corrections (no FPS gain, but they change numbers on this PC)

1. **KB5132061 (10 Nov 2026) on Zen 5.** The same 9850X3D owner whose report is already in Lex docs (Level1Techs)
   also posted a fuller A/B/A on Microsoft Q&A: CB R23 MT −9%, CPU-bound Cyberpunk −6.4%, single-core unchanged,
   identical clocks/power/temps, idle CPU with a monitor 5% → 9-13%; ruled out memory, BIOS, Memory Integrity,
   drivers [D59]. **AMD-SB-7073 (10 Nov 2026):** Zen 5 is affected by TSA "differently from previously characterized
   AMD processors"; full mitigation needs **firmware + OS** updates [D60]. Microsoft's mitigation page has no TSA
   registry switch [seen before]. Implication: **the next GIGABYTE BIOS with the TSA firmware may cost performance
   too.** Product rule: never uninstall/block security updates; LexBench re-baseline after every CU and BIOS.
2. **Memory Integrity auto-enable.** KB5127936 (28 Oct preview) and KB5132061 turn on HVCI (and VBS) on eligible PCs
   (Zen 2+), respecting a prior manual opt-out [D61][D62][D63]; Japanese summary of KB5132061 issues (install errors, Sandbox, HVCI) [D64]. Lex OS keeps it on anyway (anti-cheat). Measured cost
   elsewhere: Ryzen 5 7600X + 4070 Ti Super, Cyberpunk 1080p low: avg 186.5 → 183.1, **1% low 124.5 → 116.8** [D61];
   CS2 7800X3D −2.8% / −4.9% [D46]. Microsoft says GMET on AMD reduces the hit [D63].
3. **Windows 11 26H2 brings no scheduler/gaming change.** Microsoft's IT-pro guide lists administrator protection,
   Smart App Control toggling, Sysmon, PQC, Task Manager NPU column, and **cross-signed driver trust removal**; no
   gaming/scheduler items [seen before][D80]. TechSpot (25H2 vs Win10, 9800X3D): +4% at 1080p/1440p, 0 at 4K [D26].
   Techdows: 26H2 = 25H2 files [D27]. ixbt's "26H2 faster" claim is already in Lex docs.
4. **Cross-signed kernel drivers lose default trust (April 2026 CU, 24H2/25H2/26H1)**, evaluation mode first, with
   an allow-list [D80][D81]. Old OC/monitoring tools with cross-signed drivers may stop loading. Prefer PawnIO tools.
5. **BIOS version correction.** GIGABYTE's own support page (rev 1.1) lists **F11e = AGESA 1.3.0.1e** (19 Oct 2026)
   with EXPO performance optimisation and security mitigations [D95 snippet]. Round 3 had "1.3.0.1d (two mirrors)".
   Read the BIOS screen after flashing; the playbook should say "1.3.0.1d or e".
6. **GIGABYTE "Ultra Low Latency" (AGESA 1.3.0.1) needs EXPO-ULL certified DIMMs**; its "5-7 ns" claim does not
   apply to this v-color kit [D91][D92]. TechSpot measured a ULL kit at only **+2%** over plain EXPO [D90]; Igor's
   simulated ULL at +4.2% (synthetics) [D97]. Nothing to do for this kit beyond manual subtimings (1.1).
7. **Reflex 2 / Frame Warp:** still not publicly shipped in Valorant or The Finals as of the latest coverage (~mid
   2026) [D15]. No action.
8. **Apex:** Respawn's May 2026 patch fixed "buggy physics calculations caused by high single-threaded performance"
   (X3D stutter) and an fps dip above 240 fps [D69]. Keep the game updated; no setting needed.
9. **Advanced Shader Delivery** is already in Lex docs; new fact: the 621.12 hotfix dropped ASD support [D94], so the
   Compat INFO "621.01+ for ASD" should exclude 621.12.
10. **NVIDIA App 11.0.9+ has a per-game Resizable BAR toggle** (no Profile Inspector needed) [D96]; no esports
    measurements found → keep driver default (Lex already says this).

---

## 3. Smaller or neutral items (checked, low or no gain)

| Item | Finding | Verdict |
|---|---|---|
| **9850X3D Curve Optimizer depth** | i2hard: **−30 all-core** on their 9850X3D (vs −10 on their 9800X3D) [D42]; FPSHUB owner: −20 stable, −25 froze at Cinebench start [D67]; Hardwareluxx 9800X3D owners: −20 to −30 typical, −40 only on golden chips [D38]; HardForum: −15 start, OCCT to −30 [D98]; Hardwareluxx 9850X3D review thread: −30 stable for one owner [D113]; Guru3D CS2 thread: 9800X3D at CO −20 + FCLK 2167 [D111] | Keeps Lex's "−15 → per-core −15 to −30". No change |
| **CO gains in games** | i2hard (RTX 5090, 12 games, ~8000 MT/s): Ryzen OC +12-13% in Hogwarts, +9-10% Spider-Man 2; 9850X3D only ~2% over 9800X3D stock; 400 MHz paper gap is ~250 MHz in games [D42]. GN: 9850X3D at best +4% vs 9800X3D [seen before] | Confirms memory+CO is where gains are |
| **SMT off / X3D Turbo** | No 9850X3D test found. CS2 SMT-only exclusion +1-2% [D46]; Blur Busters thread calls SMT-off for latency a myth [D30] | Keep SMT on (unchanged) |
| **Mouse on CPU vs chipset USB** | This board: CPU-attached rear = **USB-C 3.2 Gen2, red USB 3.2 Gen2 Type-A (also the Q-Flash Plus port)**, and the USB 2.0 ports through a CPU-side hub; chipset rear = 2x USB 3.2 Gen1 [D32 snippet of GIGABYTE spec/manual]. Only measurement found: Reflex analyzer on a Ryzen board, **no difference, not even 1 ms**, slightly cleaner polling graph on the CPU controller [D28 snippet]; another Blur Busters thread on 8 kHz devices and rear ports [D29]. Identify the CPU xHCI controller in HWiNFO's PCIe bus tree (PC-Tuning method) [D110]; spec details also in [D104] | Advice only: mouse/dongle on a rear USB 2.0 or the USB-C port; keyboard on chipset. 0 ms expected. **Port map UNVERIFIED** (manual PDF too large to parse; spec page says 3 or 4 USB 2.0 ports) |
| **8 kHz polling CPU cost** | Vendors: +1-3% CPU (Razer), "+2-3%" (Attack Shark); "−15% 1% lows" claims are on Zen 3 six-cores and model-based (vendor blogs, not counted as sources). No controlled 9800X3D/9850X3D test found | Keep Lex's existing advice; add Valorant Raw Input Buffer (item 7) |
| **Audio DPC (Realtek)** | Nothing new for 2026/B850. One TUF B850 owner: vendor UAD package + GPU MSI mode reduced LatencyMon spikes [D99] | No change. LatencyMon is in Lex already |
| **nvlddmkm DPC on RTX 50** | Reports across 591-621 drivers, no confirmed regression [D100]; a 9800X3D Fortnite DX12 3-7 s freeze traced to dxgkrnl/nvlddmkm DPC, unresolved [D109] | No change |
| **DLSS 4.5 presets** | Tom's Guide: Model M (Performance) on 5080 Cyberpunk 4K 86.6 → 84.5 fps (−2.4%) vs DLSS 4 [D105] | Lex's "preset K per game" stays; M costs little on Blackwell, so either is fine |
| **Fortnite DX12 vs Performance mode** | Only data is a 9950X3D + 5080 single-run blog: Legacy (DX11) Perf 1206 vs DX12 Perf 1054 fps, but DX11 was removed in v40.10 [D68] | No change (Performance mode on DX12 already in GAME-SETTINGS) |
| **CoD BO7** | Guides only: VRAM scale target 60-70%, Reflex On+Boost, test ReBAR per game [D71] | Already in GAME-SETTINGS (70-80%). No change |
| **CS2 `engine_low_latency_sleep_after_client_tick`** | No test exists; default disputed (0 vs true) [snippets] | Keep [L] label |
| **Valorant engine** | Some guides still say UE4; Lex says UE5 since July 2025 | No change |

---

## 4. Rejected (checked, not for this PC or not safe)

| Idea | Why not |
|---|---|
| Refresh mode **Normal** for speed | No measured gaming gain; drops the Rowhammer mitigation for SK hynix DIMMs that Phoenix flipped [D3][D12][D13] |
| FCLK "as high as it boots" | Measured FPS losses at 2200 on some chips [D37]; pick by benchmark (1.2) |
| CPU Sets / affinity for **Valorant** | Vanguard error report with a Process Lasso CPU rule [D84] |
| CS2 `-vulkan` | −10% avg, −7% 1% low [D66]; FACEIT reportedly disallows it |
| Afterburner patched DB for +3000 memory | Unofficial file, one old beta build only [D52][D53]; owners saw no gain past +1000-1500 [D54] |
| Uninstalling KB5132061 | Security update on an anti-cheat PC; n=1 evidence [D59] |
| WinRing0-based tuners/monitors | Defender-flagged, Vanguard blocks vulnerable drivers [D78] |
| EXPO-ULL profile on this kit | Needs certified DIMMs [D91][D92] |
| Low Latency Mode Ultra globally | Worse tails in the controlled CS2 study [D70] |

---

## 5. What to add to Lex OS (implementation list)

**BIOS playbook (docs/PLAYBOOK-9850X3D.md section 3, docs/BIOS-GUIDE.md):**
1. New step after EXPO: "ZenTimings ≥1.36: record refresh mode, tRFC/tRFC2/tRFCsb; set **Mixed** explicitly;
   tune tRFC2/tRFCsb before tRFC1 work" (1.1).
2. Step 12 FCLK keep-rule → "best LexBench 1% lows" (1.2); add AER = Enabled (item 12, UNVERIFIED path).
3. Step 18 add AIDA64 SHA3 loop after CoreCycler (item 13).
4. F11e: "AGESA 1.3.0.1d/e" (2.5); re-check ZenTimings after every flash.
5. GPU 3b: memory sweet spot +1000-1500, game-validate core, UV 0.94-0.98 V, driver check (1.3).

**Lex OS Compat check (read-only, Basic):**
6. NVIDIA idle-write bug detector (`nvlog.nvlgstg` growth) + driver advice table (1.6).
7. WARN if RGB/vendor control apps run during play: GigabyteControlCenter/RGB Fusion, FireStorm, OpenRGB,
   iCUE, Armoury Crate (item 10).
8. WARN if `WinRing0x64.sys` / `WinRing0.sys` is loaded or present in a running tool's folder (item 11).
9. INFO: Windows build + latest CU KB + "Memory Integrity on (required by FACEIT/Vanguard)" + "if Zen 5 and
   KB5132061 present: known open report, re-run LexBench" (2.1, 2.2).

**LexBench / LexTune:**
10. Bundle PresentMon 2.6.0; output p99 frametime, 0.1% low and **spike rate**; log PSO-compile time; keep-rule
    requires 1%/0.1%/p99 not worse (1.5, item 14).
11. LexTune Experimental `cs2-cpusets` (CS2 only, Process Lasso CPU Sets, auto-skip Riot games) (1.4).

**GAME-SETTINGS.md:**
12. Valorant: Raw Input Buffer **On** for > 1000 Hz mice (item 7).
13. CS2: DX11 numbers vs Vulkan; HVCI/FACEIT cost table so users don't chase reviewer numbers (1.4).
14. Apex: May 2026 X3D physics fix (2.8).

**Nothing in this list touches VBS/HVCI, Secure Boot, TPM, IOMMU, SVM, Exploit Protection, game files or Riot
processes.**

---

## 6. Could not verify (open in a browser on the real PC)

- Overclock.net (402), TechPowerUp reviews/forums, Blur Busters, ROG forum, Quasarzone, zod.kr, eTeknix and
  GIGABYTE pages blocked automated reading; their numbers above are **(snippet)**.
- GIGABYTE B850M F11e: default refresh mode, the exact menu name/location of the refresh-mode option, whether
  "Advanced Error Reporting" exists in Settings > AMD CBS > NBIO.
- The v-color kit's die (M or A): no Thaiphoon/teardown found for TMXFL1660830 [D101]; read SPD with HWiNFO or the
  H5CG part code on the chips.
- Which rear USB ports are CPU-attached on this exact revision (spec page lists 3 vs 4 USB 2.0 ports).
- ZOTAC RTX 5080 SOLID CORE OC power-limit slider range.
- Whether KB5132061 enables a Zen 5 TSA mitigation, and its real gaming cost on more than one PC.
- Buildzoid's Feb 2026 refresh-mode video results (video only).
