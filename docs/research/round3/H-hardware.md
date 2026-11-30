# H. Hardware facts for ONE PC (as of 2026-11-30)

Ryzen 7 9850X3D · GIGABYTE B850M GAMING X WIFI6E · ZOTAC RTX 5080 SOLID CORE OC 16 GB · v-color Manta XFinity 2x16 GB DDR5-6000 CL30 · 360 mm AIO · FSP VITA GM 850 W · Valorant (Vanguard).

This builds on `docs/BIOS-GUIDE.md`, `5-latency-evidence-bios.md`, `round2/E-platform.md` and `2-anti-cheat-store-xbox.md`. It does not repeat their tuning evidence. Citations: [H#] is in `H-sources.txt` (57 pages opened). "(snippet)" means the fact comes from a search result only and the page wasn't readable. A snippet is never the sole basis for a recommendation.

**Labels used for menu paths**
- **CONFIRMED**: stated for this board (its own manual [H1]), or stated by Riot specifically for GIGABYTE AMD boards [H35][H38].
- **UNVERIFIED (sibling)**: from GIGABYTE's own official AM5 BIOS guide for X670/B650 [H2] (PDF dated 2026-10-19), or from GIGABYTE 800-series reviews. GIGABYTE uses one UEFI layout across AM5 ([H12]; Tom's says the X670 refresh layout carried to X870/B850 (snippet)). The guide itself warns that "menu options... depend on the motherboard you have and the BIOS version".
- **UNVERIFIED**: no GIGABYTE source. Either AMD's generic CBS tree, taken from ASUS's AMD 800 manual [H57] (same AGESA CBS code), or not found at all.

gigabyte.com (support page, CPU support list, QVL, and the AMD 800 BIOS web guide) returned 403 to every request, and the AMD 800 BIOS PDF has been removed from download.gigabyte.com. This is the main reason so many paths are "sibling".

---

## 1. GIGABYTE B850M GAMING X WIFI6E: BIOS

### 1.1 Board revision matters
- GIGABYTE runs separate support pages and BIOS files for **rev 1.0** and **rev 1.1** [H5][H6]. Q-Flash Plus needs the exact file for the exact revision (forum report, snippet).
- Read the revision off the PCB silkscreen or sticker (usually near the PCIe slot or bottom edge) before downloading anything.

### 1.2 BIOS and AGESA versions

| Version | Date | AGESA | Notes (GIGABYTE release-note text) | Src |
|---|---|---|---|---|
| **F11e (latest)** | **2026-10-19** | **1.3.0.1d** | "Update AMD AGESA 1.3.0.1d", "mitigate security vulnerabilities"; EXPO lower-latency optimisation; CXMT memory compatibility | [H5][H6][H7] |
| F11d | 2026-09-22 | 1.3.0.1d | security | [H7] |
| F11c | 2026-07-20 | 1.3.0.1c | CXMT memory compatibility | [H7] |
| F11b | 2026-06-29 | 1.3.0.1b Patch A | TSME support on Ryzen 9000 | [H7] |
| F11a | 2026-06-09 | 1.3.0.1b | "Optimized performance for AMD EXPO: Featuring Ultra Low Latency" | [H7] |
| **F10** (last release without a letter suffix) | 2026-05-20 | 1.3.0.1 | "AMD EXPO Technology: Featuring Ultra Low Latency support" | [H7] |
| F10b / F10a | 2026-04-19 / 03-10 | 1.3.0.1 / 1.3.0.0a | next-gen memory specs; 9950X3D2; **CVE-2025-6202 (SK hynix DDR5 Rowhammer) fix with "mixed mode" option** | [H7] |
| F9 | 2026-02-04 | n/a | BitLocker compatibility with a dGPU; "mixed mode" vulnerability option | [H7] |
| **F8** | **2026-01-15** | **1.2.8.0** | "for next gen Ryzen processors support"; Hynix Rowhammer (CVE-2025-6202) mitigation | [H5][H7] |
| F7 | 2025-12-17 | n/a | compatibility | [H7] |
| F6 | 2025-11-24 | 1.2.0.3g | Secure Boot made the default | [H5][H7] |
| F2e | 2024-12-20 | 1.2.0.2b | added "Zen5 Gaming Optimizations" option | [H7] |

- **Date caveat:** the dates come from the identical sibling ATX board's list [H7]. For the B850M, flashmyboard confirms the same version, AGESA and date for F11e on both revisions [H5][H6]. One search summary of GIGABYTE's own page said "AGESA 1.3.0.1e" for F11e. That is **UNVERIFIED**; two mirrors say 1.3.0.1d.
- **Stable vs beta:**
  - GIGABYTE historically used letter-suffixed versions (F3a, F3b) as betas; flashmyboard labels those two as beta [H6].
  - F11a to F11e carry no beta label on any mirror.
  - If the support page shows a "beta" tag on F11e, use **F10** (AGESA 1.3.0.1). Otherwise use **F11e**.
- **Minimum for a 9850X3D:**
  - F8 / AGESA 1.2.8.0, which GIGABYTE released as its "9850X3D BIOS" on 2026-01-29/30 [H9].
  - AMD recommended AGESA 1.2.7.1 (PCGH, round 2; [H8]).
  - AMD's launch date for the chip is 2026-01-29 [H52].
  - Which older B850M BIOS can boot the chip far enough to flash is **UNVERIFIED** (the CPU support list was blocked). Q-Flash Plus works without a CPU, so flash first [H1].
- **Why update even when stable:**
  - Riot now requires a BIOS update on boards with the pre-boot DMA/IOMMU gap ("Vanguard says to update motherboard firmware") [H35].
  - F8 and F10a carry the SK hynix DDR5 Rowhammer mitigation, and **this RAM kit uses SK hynix ICs** [H17].

### 1.3 Flashing (official method, [H1] unless marked)
1. **Q-Flash Plus** (preferred: works with the PC off, even without a CPU):
   1. Put the BIOS file on a **FAT32** USB stick, renamed to **`gigabyte.bin`** (GIGABYTE AM5 page, snippet).
   2. Leave the PSU on with the 24-pin and 8-pin connected, and the system in S5 (off).
   3. Plug the stick into the **red USB 3.2 Gen 2 Type-A port (Q-Flash Plus port)** on the rear I/O.
   4. Press the **Q-Flash Plus button (QF_PLUS)**. The **QFLED** flashes while it matches and flashes, and stops when done.
   5. Forum reports recommend a small USB 2.0 stick (snippet).
2. **Q-Flash** (from inside the BIOS): press **End** at POST, or **F8**, or go to System Info > Q-Flash ([H1] for the End key; [H2] for F8 and the System Info entry).
3. **After any flash** [H2]:
   1. Save & Exit > **Load Optimized Defaults**.
   2. Re-apply settings, or reload a **Save Profiles** profile (F3/F4). Profiles usually don't carry across BIOS versions; re-check each item.
   3. Before flashing, **suspend BitLocker**. A flash can reset fTPM, and you then need the recovery key.
   4. Afterwards, confirm in `msinfo32`: Secure Boot State **On**, BIOS Mode **UEFI**, TPM 2.0 present.

### 1.4 Menu-path table

| Setting | GIGABYTE path | Status | Src | Note |
|---|---|---|---|---|
| Enter BIOS / Q-Flash / one-time boot menu | **Del** / **End** / **F12** at POST | CONFIRMED | [H1] | F2 toggles Easy/Advanced mode [H2] |
| Q-Flash Plus | Rear button QF_PLUS + red USB 3.2 Gen2 port + QFLED | CONFIRMED | [H1] | |
| GCC auto-installer (turn off for a clean OS) | **Settings > IO Ports > Gigabyte Utilities Downloader Configuration > Gigabyte Utilities Downloader** | CONFIRMED | [H1] | Disable it to stop GCC bloat installing itself |
| EXPO | **Tweaker > XMP/EXPO Profile** | UNVERIFIED (sibling) | [H2] | GIGABYTE AM5 label is "XMP/EXPO Profile", not "Extreme Memory Profile (X.M.P.)" |
| Memory multiplier / DDR5 Auto Booster | Tweaker > System Memory Multiplier; Tweaker > DDR5 Auto Booster | UNVERIFIED (sibling) | [H2] | Leave Auto Booster off when using EXPO |
| FCLK | **Tweaker > Infinity Fabric Frequency and Dividers** | UNVERIFIED (sibling) | [H2] | Also in AMD CBS > SMU Common Options [H57] |
| UCLK = MCLK | **Tweaker > UCLK DIV1 MODE** | UNVERIFIED (sibling) | [H2] | Should already be 1:1 at 6000 |
| Subtimings | **Tweaker > Advanced Memory Settings > Memory Subtimings** (Standard / Advanced Timing Control) | UNVERIFIED (sibling) | [H2] | |
| Memory Context Restore | **Tweaker > Advanced Memory Settings > Memory Context Restore** | UNVERIFIED (sibling) | [H2] | Also AMD CBS > UMC Common Options [H57] |
| Power Down Enable | **Tweaker > Advanced Memory Settings > Power Down Enable** | UNVERIFIED (sibling) | [H2] | |
| High Bandwidth / Low Latency | Item names "**XMP/EXPO High Bandwidth Support**" and "**Low Latency Support**" exist on GIGABYTE AM5 | UNVERIFIED (location) | TPU forum title (snippet) | Probably next to XMP/EXPO Profile in Tweaker. GIGABYTE describes "High Bandwidth" as auto-tightened subtimings and IMC parameters (snippet). Treat it as a memory OC: test it |
| DRAM / SoC voltages | Tweaker > CPU Vcore / VCORE SOC / CPU_VDDIO_MEM / DDR_VDD / DDR_VDDQ / DDR_VPP | UNVERIFIED (sibling) | [H2] | VSOC ≤ 1.30 V [H55] |
| LLC | Tweaker > Advanced Voltage Settings > CPU/VRM Settings | UNVERIFIED (sibling) | [H2] | |
| PBO | **Tweaker > Precision Boost Overdrive** (+ "Precision Boost Overdrive (PBO) Enhancement" presets) | UNVERIFIED (sibling) | [H2]; TPU X870 review says PBO is in both Tweaker and Settings (snippet) | Enhancement = GIGABYTE presets with 90/80/70 °C targets. Prefer manual Advanced |
| Curve Optimizer / Boost Override / Curve Shaper | Inside the PBO submenu (Advanced), or **Settings > AMD Overclocking > Precision Boost Overdrive** | UNVERIFIED | [H2] lists "AMD Overclocking" under Settings; CO items per [H55][H57] | |
| Core Performance Boost | Tweaker > Advanced CPU Settings > Core Performance Boost | UNVERIFIED (sibling) | [H2] | Keep Auto/Enabled. No item called "AMD Ryzen Performance Boost" was found anywhere |
| SVM (virtualization) | **Tweaker > Advanced CPU Settings > SVM Mode** | UNVERIFIED (sibling) | [H2] | **Not** under Settings > Miscellaneous. Must be **Enabled** for VBS/HVCI [H36] |
| SMT | Tweaker > Advanced CPU Settings > SMT Mode | UNVERIFIED (sibling) | [H2] | |
| Global C-state Control | **Tweaker > Advanced CPU Settings > Global C-state Control** | UNVERIFIED (sibling) | [H2]; also AMD CBS top level [H57] | Enabled |
| Power Supply Idle Control | **Tweaker > Advanced CPU Settings > Power Supply Idle Control** (Typical / Low Current Idle / Auto) | UNVERIFIED (sibling) | [H2]; AMD CBS > CPU Common Options [H57] | Auto |
| ECO 65 W / 105 W modes | Settings (CPU power mode) | UNVERIFIED | TPU snippet | Not for X3D gaming |
| X3D Turbo Mode (GIGABYTE) | One-click in BIOS (Easy Mode / Tweaker); AMD equivalent in **Settings > AMD Overclocking** | UNVERIFIED | [H9][H10][H11] | Gen 1 ≈ SMT off on a single-CCD chip. GIGABYTE says Turbo Mode 2.0 is "exclusive to GIGABYTE X3D-series motherboards" (snippet), so this board probably gets gen 1 only |
| "Zen5 Gaming Optimizations" | added in F2e; location not documented | UNVERIFIED | [H7] | |
| Above 4G Decoding | **Settings > IO Ports > Above 4G Decoding** | UNVERIFIED (sibling); IO Ports menu CONFIRMED | [H2][H1] | Enabled |
| Re-Size BAR | **Settings > IO Ports > Re-Size BAR Support** | UNVERIFIED (sibling) | [H2] | Enabled |
| PCIe x16 speed | Settings > Miscellaneous > PCIEX16 Slot Link Speed | UNVERIFIED (sibling) | [H2] | Auto (Gen5) |
| ASPM | **Settings > Miscellaneous > PCIe ASPM Mode** | UNVERIFIED (sibling) | [H2] | |
| IOMMU | **Settings > Miscellaneous > IOMMU > Enabled** | **CONFIRMED** (Riot, GIGABYTE AMD) | [H35][H2] | Required by Vanguard restriction and Pre-Check |
| fTPM | **Settings > Miscellaneous > AMD CPU fTPM > Enabled**; GIGABYTE guide shows "Trusted Computing 2.0" and "Trust Platform Module" items there | **CONFIRMED** (Riot) | [H38][H2] | A RESTRICTION needs **fTPM, not a discrete TPM module** [H38] |
| TSME | Settings > Miscellaneous > TSME | UNVERIFIED (sibling) | [H2]; F11b added Ryzen 9000 support [H7] | Leave default |
| Board LEDs | **Settings > Miscellaneous > LEDs in System Power On State** (On/Off) | UNVERIFIED (sibling) | [H2] | |
| ErP | **Settings > Platform Power > ErP** | UNVERIFIED (sibling) | [H2] | Disables Resume by Alarm |
| AC Back / Power Loading | Settings > Platform Power > AC BACK / Power Loading | UNVERIFIED (sibling) | [H2] | |
| AMD CBS / AMD Overclocking | **Settings > AMD CBS**; **Settings > AMD Overclocking** | UNVERIFIED (sibling) | [H2][H12] | |
| CPPC / CPPC Preferred Cores | Settings > AMD CBS > NBIO Common Options > SMU Common Options (ASUS shows "CPPC Dynamic Preferred Cores" there) | UNVERIFIED | [H57] | Leave Auto. Irrelevant on a single CCD (E-platform) |
| DF C-states | Settings > AMD CBS > DF Common Options | UNVERIFIED | [H57] | Auto |
| Spread Spectrum | AMD CBS (FCH) or Tweaker; exact item not found | UNVERIFIED | E-platform | Leave Auto/Enabled (black-screen bug when disabled on RTX 50) |
| CSM | **Boot > CSM Support > Disabled** | UNVERIFIED (sibling) | [H2] | |
| Secure Boot | **Boot > Secure Boot** (only configurable when CSM = Disabled) | UNVERIFIED (sibling) | [H2]; F6 made Secure Boot the default [H5] | If Riot shows STATUS_SB_POLICY, restore the factory keys there |
| Fast Boot | Boot > Fast Boot | UNVERIFIED (sibling) | [H2] | |
| Smart Fan 6 | **F6**, or the Quick Access Bar (bottom of Advanced Mode) | UNVERIFIED (sibling) | [H2] | Per header: curve, temperature input, interval, PWM/Voltage, fan stop; plus "Tune All". Put the AIO pump on **FAN2_PUMP** [H1] |
| Save / load profiles | F3 / F4; Save & Exit > Save Profiles (8 slots) / Load Profiles | UNVERIFIED (sibling) | [H2] | |

Board facts from [H1]:
- 1x 256 Mbit AMI BIOS chip (no dual BIOS).
- Headers: CPU_FAN, CPU_OPT, FAN2_PUMP, one system fan header (4 fan headers in total).
- 4 DIMM slots: **use A2 + B2** for a 2-DIMM kit (GIGABYTE standard; the manual's slot table wasn't extracted, **UNVERIFIED**).
- PCIEX16 slot at Gen5 x16 from the CPU. M2A_CPU slot is Gen5 x4.
- Realtek 2.5GbE LAN; Realtek RTL8852CE Wi-Fi 6E.

---

## 2. v-color Manta XFinity RGB DDR5-6000 CL30 2x16 GB

| Fact | Value | Src |
|---|---|---|
| Part numbers | **TMXFL1660830KWK** (black), **TMXFL1660830WWK** (white). 64 GB sibling: TMXFL3260830xWK. A CL36 6000 variant is TMXFL1660836xWK, so check the label | [H17][H18] |
| Rated profile | **DDR5-6000 CL30-38-38-76 at 1.35 V** | [H17] |
| Profiles | Variant title says "Intel XMP / AMD E.X.P.O". The spec table row says "INTEL XMP". The compatibility table lists "INTEL XMP + AMD EXPO" with "AMD Ryzen 9800X3D" and "AMD X870 Series" | [H17] |
| JEDEC base | 4800 MT/s (retailer listings) | snippet |
| DRAM IC | **SK hynix** ("Every DDR5 memory module is equipped with SK hynix DRAM ICs and on-board PMIC") | [H17] |
| Die revision | **UNVERIFIED.** 16 GB single-rank modules use 16 Gb dies, so this is SK hynix **M-die or A-die**; v-color doesn't say. Check with HWiNFO SPD or Thaiphoon Burner | n/a |
| Size / warranty | 133 x **43 mm** x 7.7 mm; limited lifetime warranty | [H17] |
| AMD official memory spec for 9850X3D | 2x1R **DDR5-5600**, so 6000 EXPO is an overclock and must be stability-tested | [H52] |
| GIGABYTE QVL listing for this kit | **UNVERIFIED** (QVL page blocked) | n/a |

**Tuning starting points.** These are community and research values, not specific to this kit. They come from round 1 / BIOS-GUIDE, plus SkatterBencher's 9850X3D sample [H55].
- **FCLK:**
  - SkatterBencher's 9850X3D held 2167 MHz; higher would not boot reliably [H55].
  - Plan 2000 → 2100 → 2133/2167.
  - **VSOC ≤ 1.30 V** (the ambient-mode BIOS limit) [H55].
- **1:1 at 6000 first.** Try 6200 or 6400 only if UCLK holds 1:1.
- **Order of work:**
  1. **tREFI** (biggest gain; keep DIMMs below about 50 °C).
  2. **tRFC** at about 160 ns = **480 clocks at 6000**. About 120 ns (360) is typical only for A-die.
  3. tWR 48, tRTP 12, tRRDS/L 8/12, tFAW 32.
  4. Primaries 28-36-36 at **1.40-1.45 V VDD/VDDQ**.
- **Rowhammer caution:** BIOS F8 and later carries a fix for SK hynix DDR5 Rowhammer (CVE-2025-6202), and F9/F10a add a "mixed mode" option [H7]. Whether that option changes refresh behaviour, or caps tREFI, is **UNVERIFIED**. Record ZenTimings at EXPO before and after each BIOS update.

---

## 3. ZOTAC GAMING RTX 5080 SOLID CORE OC

| Fact | Value | Src |
|---|---|---|
| SKU | **ZT-B50800J2-10A** (brochure). Retail MPNs ZT-B50800J2-10P / ZT-B50800J-10P | [H20]; Newegg (snippet) |
| Boost clock | **2640 MHz**. Memory 16 GB GDDR7, 30 Gbps, 256-bit; 10752 CUDA cores | [H20] |
| Power | **360 W max power consumption**; **850 W PSU recommended**; 1x 12V-2x6 input; 3x 8-pin-to-16-pin adapter in the box | [H20] |
| Power-limit slider range | **UNVERIFIED.** No VBIOS database entry was readable. For reference, another ZOTAC 5080 (AMP Extreme Infinity) is 360/400 W (TPU, snippet) | n/a |
| Cooler | IceStorm 3.0, **vapor chamber**, 3x 90 mm BladeLink fans, FREEZE fan stop, metal backplate, all-metal mid-frame, **2.5-slot (55.7 mm)**, 303.5 x 115.8 mm | [H20] |
| Dual BIOS | **Not listed** for the SOLID CORE OC (UNVERIFIED absence). The bigger SOLID OC has a dual VBIOS switch (default/silent), which GN measured at only +3-4 °C GPU on silent [H21]. Don't transfer the SOLID OC's cooler and noise results to the SOLID CORE | [H20][H21] |
| Undervolt data for this exact card | None found. Generic RTX 5080 data (round 2): 965 mV ≈ 3068 MHz, −20 W, −5 °C versus 985 mV. Judge by score/FPS, not clock | E-platform |
| PSU check | FSP 850 W meets ZOTAC's 850 W recommendation. 360 W GPU plus about 120-160 W CPU at PBO leaves margin | [H20][H55] |

**Is FireStorm needed?**
- No. FireStorm is listed as a feature [H20] (current build FireStorm_V5.0.0.015E for RTX 50, snippet).
- The NVIDIA driver controls clocks and fans by default.
- FireStorm is only needed for SPECTRA RGB control or ZOTAC-specific fan curves.
- Keep the 0 dB FREEZE default unless the card runs hot.

**Anti-cheat and tools**
- Riot doesn't publish a list of allowed tools. Vanguard blocks drivers with known vulnerabilities and names the exact `.sys` file in "VAN: INCOMPATIBLE SOFTWARE" [H40].
- **MSI Afterburner's RTCore64.sys** (version 4.6.2 era) is on Microsoft's vulnerable-driver blocklist, which is enforced when HVCI is on [H22]. A PT-SWARM advisory also lists 4.6.6 Beta 3's RTCore64 as vulnerable (snippet).
- In practice: use the **latest Afterburner** and watch for a VAN: INCOMPATIBLE SOFTWARE message naming RTCore64.sys.
- No Riot statement on FireStorm was found; treat it the same way.
- The round-2 claim "Afterburner is fine with anti-cheat" should be softened to "generally works; vulnerable-driver versions can be blocked".

---

## 4. Ryzen 7 9850X3D specifics

| Fact | Value | Src |
|---|---|---|
| Cores, clocks, cache | 8C/16T, base **4.7 GHz**, boost **up to 5.6 GHz**, **96 MB L3**, TSMC 4 nm CCD / 6 nm IOD | [H52] |
| TDP / Tjmax | **120 W / 95 °C**; no cooler in box | [H52] |
| OC features (AMD) | **Unlocked for overclocking: yes. Precision Boost Overdrive: yes. Curve Optimizer voltage offsets: yes**; Ryzen Master supported | [H52] |
| Launch | **2026-01-29** | [H52] |
| What the BIOS exposes (measured) | PBO2 (stock board limits PPT 162 W); **Boost Override up to +200 MHz** in 25 MHz steps; CO all-core / per-CCD / per-core; **Curve Shaper** (5 bands x 3 temperatures); Scalar 1-10X (10X: all-core max V from 1.325 to 1.360 V); fixed-ratio OC mode; VSOC up to 1.30 V at ambient | [H55] |
| Stock voltage limits | 1.325 V all-core, 1.375 V single-thread (the article also cites 1.4 V; inconsistent) | [H55] |
| Reported stable CO | SkatterBencher **−25 all-core** (it still couldn't reach +200 Fmax; core 7 was the weakest, needing about 139 mV more for 5.6 GHz). A reader reported −27 to −36 on good cores and **−6 on the weakest core**. MSI (vendor) tested −20 and −30 at −2.6 / −5.3 °C (snippet). TPU's 9800X3D settled at −20 (snippet) | [H55] |
| Temperatures | SkatterBencher, OCCT, 420 mm AIO: stock 78 °C (AVX-512) / 84 °C (SSE); with tuned PBO 79 / 84 °C. ComputerBase Handbrake 87 °C stock (round 2). HotHardware: PBO peaks in the low 80s °C (snippet) | [H55] |
| Plan for this rig (360 mm AIO) | Start CO at −15 all-core, then go per-core. Expect roughly −15 to −30 with 1-2 weak cores far shallower; validate with CoreCycler. Keep PPT/TDC/EDC at stock | [H55] + BIOS-GUIDE |
| AGESA that added support | GIGABYTE: **1.2.8.0** (F8 on this board, 2026-01-15; press release 2026-01-29/30) [H5][H7][H9]. AMD recommended 1.2.7.1 [H8] (PCGH, round 2). Boot minimum 1.2.0.0 per PCGH (round 2) | |

---

## 5. Valorant / Vanguard requirements (Riot help center, 2026 revisions)

| Requirement | When | Error | Src |
|---|---|---|---|
| Windows 10 build 19041+ (64-bit) or Windows 11 64-bit; no VMs or cloud | always | VAN 9100 (VM) | [H42] |
| **Windows 11: TPM 2.0 + UEFI Secure Boot** | always on Win11 | **VAN 9001** (TPM 2.0), **VAN 9003** (Secure Boot) | [H42][H24][H26] |
| Windows 10 20H1+ | always | VAN 9004 / 9006 | [H27][H29] |
| Exploit Protection system defaults (CFG, DEP, Mandatory/Bottom-up/High-entropy ASLR, SEHOP, heap integrity) and **no Riot program overrides** | always | **VAN 9002** | [H25] |
| TPM 2.0 + UEFI firmware + Secure Boot + Memory Integrity for VBS | when VBS is required | VAN 9005 | [H28] |
| Account/PC-specific: build **19045+**, or **26100+ (Win11 only)**; TPM 2.0; Secure Boot; **HVCI/VBS**; **IOMMU** | "VAN: RESTRICTION" (not a ban) | RESTRICTION, :1, :3, :4, :5 | [H30][H31] |
| RESTRICTION needs **firmware TPM** (AMD fTPM); a discrete TPM only satisfies VAN 9001 | restriction | | [H38] |
| IOMMU on in BIOS. **Kernel DMA Protection is not required.** Some boards need a BIOS update for the pre-boot DMA gap | restriction / Pre-Check | "update motherboard firmware" | [H35] |
| SVM enabled in BIOS for VBS; Hyper-V / Windows Hypervisor Platform present | for HVCI | RESTRICTION 5 | [H36] |
| `vgc` service **Automatic** unless using Pre-Check | always | **VAN 57**, **VAN 1067** | [H33][H32] |
| Untrusted or **modified Windows install** / interfering drivers | always | **VAN 9101** | [H39] |
| Vulnerable driver present (file path shown) | always | VAN: INCOMPATIBLE SOFTWARE | [H40] |
| **Vanguard Pre-Check (on-demand Vanguard): Windows 11 25H2+, Secure Boot, TPM 2.0, IOMMU, VBS, HVCI** | optional | VGTray shows what's missing | [H34][H41][H43] |

**BIOS checklist for this board:**
- CSM Disabled, plus GPT disk; Secure Boot Enabled [H37].
- AMD CPU fTPM Enabled [H38].
- IOMMU Enabled [H35].
- SVM Mode Enabled [H36].
- Latest BIOS [H35].

**Fix order for the errors:**
- **9001:** fTPM.
- **9003:** Secure Boot; if it says Legacy, run `mbr2gpt` first [H37].
- **9002:** Exploit Protection defaults.
- **57 / 1067:** vgc Automatic, then reinstall Vanguard. Never "turn off Hyper-V" (round-1 note).
- **RESTRICTION 5:** Memory Integrity, plus SVM.

**Windows editions:**
- Riot's specs page lists Windows 10/11 64-bit and does not mention editions [H42].
- **Windows 11 Pro and Home:** fully supported.
- **Windows 11 IoT Enterprise LTSC 2024 / Enterprise LTSC 2024** (build 26100 [H45]):
  - It meets the 9004/9006 build floor and the RESTRICTION "26100+" rule.
  - It **can never qualify for Pre-Check**, which needs 25H2 = build 26200+, while LTSC 2024 stays on 26100 for its life [H44][H46].
  - Riot neither supports nor bans LTSC explicitly: **UNVERIFIED**.
  - Heavily modified or debloated images risk VAN 9101 [H39].

---

## 6. Windows edition for this PC: recommendation

| | Win 11 Home | **Win 11 Pro** | Enterprise / IoT Enterprise LTSC 2024 |
|---|---|---|---|
| Base / updates | GA channel (24H2 → 25H2 → 26H2 via enablement packages; identical system files [H48][H49]) | same | Frozen at 24H2 / 26100; quality updates only; features only in a new LTSC release [H44][H46] |
| Lifecycle | rolling | rolling | Enterprise LTSC **5 years**; IoT LTSC **10 years (to 2034-10-10)** [H45][H46] |
| Microsoft Store / Xbox app / Game Pass / Gaming Services | inbox, supported | inbox, supported | Microsoft: support for "in-box apps and Microsoft Store... might be limited" [H46]. Not shipped; reinstalling is an unsupported workaround (`wsreset -i`, snippet) |
| Vanguard | yes; Pre-Check on 25H2+ | yes; Pre-Check on 25H2+ | probably runs (build OK); **no Pre-Check**; not officially listed (UNVERIFIED) |
| DirectStorage / Auto HDR | yes | yes | DirectStorage is an OS API in 24H2. The Auto HDR per-game toggle relies on Game Bar (a Store app). **UNVERIFIED** on LTSC |
| Update control | pause up to 35 days; no Group Policy | **Group Policy: defer feature updates up to 365 days, quality up to 30; pause 35** [H47] | n/a (no feature updates) |
| Licensing for an individual | retail | retail | Enterprise LTSC = volume licensing. IoT LTSC = OEM distributors or volume licensing, "intended for special purpose, fixed function devices" [H45][H44]. **A home-built general gaming PC isn't a legitimate fit** (licensing interpretation; not legal advice) |

**Recommendation: Windows 11 Pro on the current GA release (25H2 or 26H2).**
1. Store, Xbox, Game Pass and Gaming Services are first-class only on GA editions.
2. Vanguard Pre-Check, and any future Riot build floors above 26100, need GA builds.
3. Pro adds Group Policy update control. You can defer feature updates (up to 365 days) so a new release doesn't land before ranked play, plus BitLocker and gpedit for the playbook's policy tweaks.
4. Gaming performance is the same as Home. 25H2 vs 24H2 measured within ±1.3% (round 2).
5. LTSC/IoT gives none of this for gaming and is a licensing problem for an individual.
6. Home is an acceptable cheaper fallback; it is functionally the same for Valorant.

---

## 7. AMD chipset driver (B850)

| Fact | Value | Src |
|---|---|---|
| Latest | **8.09.28.1124**, released **2026-10-21**, Windows 10/11 64-bit. Release highlight: "Bug fixes included" | [H50][H53] |
| B850 supported | yes (Win10 and Win11) | [H50] |
| Processor list | names "AMD Ryzen 7 9800X3D" and "AMD Ryzen 9000 Series processors". The 9850X3D isn't named separately; it is a Ryzen 9000 part | [H50] |
| Component versions | **PPM Provisioning File Driver 8.0.0.65** (8.0.0.62 in 8.07.16.1035); **3D V-Cache Performance Optimizer 1.0.0.12**; **Application Compatibility Database 1.0.0.3**; Ryzen Power Plan / PPM Support 8.0.1.13; PSP 5.46.0.0 | [H50][H51] |
| Previous 2026 releases | 8.07.16.1035 (07-30), 8.05.04.516 (05-18), 8.02.18.557 (03-09) | [H54][H51] |

**What matters on a single-CCD 9850X3D:**
- **Install the package.** The PPM provisioning file is AMD's tuned Windows power-management profile for the CPU. Microsoft says PPM profiles are vendor-tuned (round 1).
- **The 3D V-Cache Performance Optimizer and the Application Compatibility Database don't matter here.** They steer games to the V-Cache CCD or shrink thread pools on **multi-CCD** parts (round 2, PCGH). One CCD gives them nothing to do. They install harmlessly, so don't spend effort on them.
- GIGABYTE's F3 note asking for chipset ≥ 7.01.08.129 applies only to 2-CCD Ryzen [H5][H7].

---

## 8. Could not verify
- Every GIGABYTE menu path except IO Ports, Q-Flash, IOMMU and fTPM. The board's own BIOS guide (gigabyte.com WebPage 1081 / amd800-bios PDF) was unreachable. Mitigation: photograph each screen with **F12** (screenshot to USB [H2]) on F11e, and replace the "sibling" labels.
- Whether F11e is marked beta on GIGABYTE's page, and whether its AGESA is 1.3.0.1d (two mirrors) or 1.3.0.1e (one snippet).
- The first B850M BIOS that boots a 9850X3D; the GIGABYTE QVL entry for TMXFL1660830.
- The RAM die (M-die vs A-die), and whether the EXPO profile equals the XMP timings.
- The RTX 5080 SOLID CORE OC power-limit slider range and dual-BIOS absence; any undervolt data for this card.
- Exact paths for CPPC, Spread Spectrum, High Bandwidth / Low Latency, X3D Turbo Mode and "Zen5 Gaming Optimizations" on this board.
- Riot's official position on LTSC/IoT editions, and on FireStorm/Afterburner by name.
- Auto HDR and DirectStorage behaviour on LTSC.
