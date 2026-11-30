# BIOS and RAM tuning: Ryzen 7 9850X3D / 9800X3D + RTX 5080

From the Lex OS research round (71 sources). Citation tags like [S71] point to the source list in [research/5-latency-evidence-bios.md](research/5-latency-evidence-bios.md). Lex OS can't change BIOS settings from Windows; this is the hardware half of the tuning, and what a premium tier would do for customers.

> **Round 3 updates (57 more sources; these override rounds 1-2):** for the GIGABYTE B850M GAMING X WIFI6E,
> use BIOS **F11e (AGESA 1.3.0.1d)**, or F10 if F11e is marked beta (F8 / AGESA 1.2.8.0 is the minimum for the
> 9850X3D), flashed with Q-Flash Plus. Step-by-step order with menu paths: [PLAYBOOK-9850X3D.md](PLAYBOOK-9850X3D.md).
> MSI Afterburner: use the latest version; older ones ship RTCore64.sys, which Microsoft's vulnerable-driver
> list blocks with Memory Integrity on (Vanguard shows "VAN: INCOMPATIBLE SOFTWARE"). Leave GIGABYTE "X3D Turbo
> Mode" off (unstable, +40% gaming power, mixed results). Sources: [research/round3/H-hardware.md](research/round3/H-hardware.md).
>
> **Round 2 updates (research round 2, 60 more sources) - these override anything below:**
> - **BIOS version:** update to the BIOS with **AGESA 1.2.7.1** (AMD's recommendation for the 9850X3D) before
>   tuning; ASRock boards especially, given the voltage/PBO failures. Re-check Secure Boot and fTPM after flashing.
> - **PBO limits:** keep PPT/TDC/EDC at **stock** (162 W) and use only **Boost Override +200 MHz + Curve Optimizer**.
>   Games draw 108-117 W, so higher limits only add heat (and X3D boost drops as temperature rises).
> - **CoreCycler is required** after Curve Optimizer: test one core at a time (Prime95 SSE, then AVX2). Negative CO
>   often passes all-core tests but crashes in games; one chip stable at -30 all-core needed -9 on one core.
> - **Judge every change by benchmark score or FPS, not the clock reading** (clock stretching: a 9800X3D lost up to
>   35% in one y-cruncher test at the same reported clock).
> - **FCH Spread Spectrum and CPPC Preferred Cores: leave on Auto.**
> - **EXPO "Ultra Low Latency" kits** measured only 1-3% over plain EXPO on X3D: not worth paying extra for.
> - **Curve Shaper** (optional, after CO is stable): undervolt only the high band at the 50 and 90 C points.
> - **RTX 5080 undervolt (optional):** one card held 3068 MHz at 965 mV (317 W, 74 C) vs 985 mV (337 W, 79 C).
>   Keep it only if real-game FPS holds. MSI Afterburner generally works with anti-cheat (use the latest version; see round 3).
> - **Resizable BAR:** leave to the driver's per-game profiles; forcing it globally hurt some games' 1% lows.
> - Sources: [research/round2/E-platform.md](research/round2/E-platform.md).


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

Research note (round 1): the single biggest Windows-side gain is VBS/HVCI off, but FACEIT and some Valorant accounts require it on, so Lex OS only offers it in Max (not for sale builds). The Windows tweaks in Extreme mostly improve consistency (1% lows, background spikes) rather than average FPS; the BIOS steps above are where the big average-FPS gains are. Verify each tweak on your hardware with LexTune.
