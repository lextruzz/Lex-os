# Round 4: Riot Vanguard and FACEIT compatibility audit of Lex OS (2026-11-30)

Scope: does every sold preset (Basic, Performance, Extreme, Experimental) and the ISO builder keep Valorant/League
(Vanguard) and CS2 on FACEIT working? Max and Retired are exempt and are not judged here.
Sources are in `AC-sources.txt` next to this file: [R#] Riot, [F#] FACEIT, [M#] Microsoft, [C#] community.
Nothing was run on Windows; everything below comes from reading the code and the sources.

FACEIT's help pages return 403 to normal fetches. This round read them through FACEIT's public Zendesk API
(`support.faceit.com/api/v2/help_center/en-us/articles/<id>.json`), so FACEIT is now covered from primary sources
(31 articles, most updated in November 2026).

---

## 0. Summary

**Verdict:** no sold preset turns off anything that Riot or FACEIT documents as required. VBS, HVCI, the hypervisor,
Secure Boot, TPM, DEP, Exploit Protection, test signing, IOMMU, Windows Update and the Riot/FACEIT services are all
left alone below Max. The real risks are elsewhere:

1. **Nothing makes sure HVCI is actually on.** Windows turns HVCI on by default only at a clean install with virtualization
   already enabled in BIOS [M13]. Compat reports HVCI as INFO only. A Lex PC can ship with HVCI off and hit
   `VAN: RESTRICTION 5`, fail Vanguard Pre-Check, or fail FACEIT "Please enable Memory Integrity", and Lex would not flag it.
   (High, §2 A1/A2)
2. **`-DisableDefender` (builder)** disables `WdBoot`, the ELAM driver. Microsoft's measured-boot attestation reports
   `ELAMDriverLoaded=false` when wdboot.sys is absent [M8]. FACEIT verifies TPM boot measurements [F1], and Riot 9101 cites
   "required Windows security features that aren't enabled" [R1]. No source says either anti-cheat rejects a missing ELAM.
   It remains the largest untested change to the boot chain in the project. (Medium, unverified, §2 B1)
3. **`defender-realtime-off` is in the sold Experimental preset.** It is a Security tweak. Riot does not require Defender
   [R9], so it is not a known breaker. It still doesn't belong below Max, and FirstBoot applies it with `-Force`, which skips
   the security warning screen. (Medium, §2 B2)
4. **`timer-service` (Experimental)** runs an unsigned, locally compiled `LexTimer.exe` as SYSTEM from
   `%ProgramData%\LexOS\bin`. FACEIT explicitly lists timer-resolution tools as safe [F21], and no Vanguard source objects.
   Under default ProgramData permissions, though, a standard user can likely plant `LexTimer.exe.config` beside it and get
   code running as SYSTEM (a .NET AppDomainManager hijack). That is a security bug and the kind of "background software"
   Riot 9101 asks users to remove. (Low anti-cheat / Medium security, §2 B3)
5. **Compat.ps1 has gaps:** HVCI not escalated; BCD keys not checked (vsmlaunchtype, hypervisoriommupolicy, bootdebug,
   disableelamdrivers); TPM attestation readiness not checked; spec version and AMD fTPM 3.x not checked; Secure Boot 2023
   certificate status not checked; FACEIT's incompatible-driver list incomplete; Riot program-level Exploit Protection
   overrides not checked; vgc on Manual and FACEITService disabled not checked; Windows Update staleness not checked; game
   on non-Windows drive not checked. It also has one false positive: FACEIT's own HPET fix leaves `useplatformclock No` in
   BCD, and Compat flags any `useplatformclock` entry. (§3)
6. **Docs overstate FACEIT.** COMPATIBILITY.md and Tweaks.ps1 say FACEIT has required VBS and IOMMU "for every player since
   Aug 2026". FACEIT's own FAQ (updated 2026-11-18) says IOMMU is enforced "in waves ... nobody in the Anti-Cheat industry
   is enforcing it on all players currently" [F1]. It also says HVCI is needed only when the anti-cheat asks for it [F20].
   Keeping VBS and IOMMU on for all sold presets is still the right design; only the wording is wrong. (Low, §4)

**For your PC:** the 9850X3D has an iGPU. FACEIT documents boot freezes with IOMMU plus Above 4G Decoding on
iGPU + dGPU systems [F12]. If that happens, disable the iGPU in BIOS rather than IOMMU or Above 4G/ReBAR (§5).

---

## 1. Requirements (current as of 2026-11-30)

### 1.1 Riot Vanguard (VALORANT, League of Legends)

| Requirement | When | Error if missing | Source |
|---|---|---|---|
| Windows 10 20H1+ / Windows 11, 64-bit, not a VM | always | VAN 9004 / 9006 (build), VAN 9100 (VM) | [R25] |
| TPM 2.0 | Windows 11 always; any restricted account | VAN 9001, VAN 9005, RESTRICTION | [R5][R17] |
| Secure Boot on, UEFI, valid policy/keys, current firmware | Windows 11 always; restricted accounts | VAN 9003, RESTRICTION 1 (SB off / not UEFI / old firmware), RESTRICTION 4 (config not verified), STATUS_SB_POLICY (reset keys even if SB is on) | [R16][R20][R22][R21] |
| VBS + HVCI (Memory Integrity) running | restricted accounts / HWIDs; always for Pre-Check | RESTRICTION 5, VAN 9005 (needs TPM 2.0 + UEFI for VBS) | [R13][R17][R3] |
| IOMMU (AMD-Vi) on in BIOS. **Kernel DMA Protection NOT required.** BIOS update for the pre-boot DMA gap (Gigabyte CVE-2025-14302) | restricted accounts; Pre-Check | RESTRICTION, "update motherboard firmware" | [R23][R24] |
| Build 19045+, or 26100+ (Windows 11 only) | restricted accounts | RESTRICTION | [R5] |
| **Pre-Check (on-demand Vanguard): Win 11 25H2+, Secure Boot, TPM 2.0, IOMMU, VBS, HVCI.** 25H2 because "the driver attestation report was only initially added in this version" | optional mode | VGTray lists what is missing | [R3][C4] |
| Exploit Protection system settings at "Use default": CFG, DEP, Mandatory ASLR, Bottom-up ASLR, High-entropy ASLR, SEHOP, heap integrity. **No Riot/Vanguard entries in Program settings** | always | VAN 9002 ("requires Control Flow Guard") | [R4] |
| `vgc` service Automatic (not needed with Pre-Check); Vanguard installed and running | always | VAN 57, VAN 1067, VAN -81, VAN 68 | [R7][R12][R18][R19] |
| Correct date / time / time zone | always | VAN -81, VAN 68 | [R18][R19] |
| No incompatible drivers: iastorvd.sys (old Intel RST), secnvme.sys, solidnvm.sys, asstahci64.sys, MediaTek mtkwl6ex.sys < 3.5 (RZ616), RZ608 < 3.6.0.1434; any driver named in the error | always | Incompatible OEM Driver, Incompatible Software, STATUS_VMD_9001 | [R10][R11][R2] |
| "System state verifiable": updated drivers, no interfering devices or background software, **unmodified Windows, required security features on, all Windows updates installed** | always | VAN 9101 (Attestation failure ... untrusted machines) | [R1] |
| Game installed on the Windows drive | restricted accounts | RESTRICTION 3 | [R14] |
| AV allowed to load vgc.exe / vgk.sys. **Defender itself is not required** | always | (blocked install) | [R9] |
| HWID ban | n/a | VAN 152 (no technical fix) | [R15] |

Notes:
- The code index has no positive "VAN 81"; only VAN -81 exists [R2].
- Riot names no Windows editions. Home and Pro are mainstream. LTSC/IoT (build 26100) can never meet Pre-Check's 25H2 floor,
  and Riot does not mention them (UNVERIFIED).
- Riot names no OC or monitoring tool specifically. The Incompatible Software error shows the offending `.sys` path [R10].
  Community reports point at old Afterburner/RTSS `RTCore64.sys` [C7]. FACEIT says the current Afterburner is compatible [F15].
- Riot says nothing about debloated or custom Windows beyond 9101's "modified Windows installation" [R1]. No first-hand
  reports of tiny11, Atlas, Revi or Ghost Spectre with 9101 were found. Atlas keeps a "Disable Core Isolation" option
  despite reports that it breaks Valorant/FACEIT [C1].
- A Microsoft Q&A volunteer told a Vanguard IOMMU user to turn HVCI and the hypervisor *off* [M14]. That is the opposite
  of Riot's requirement; Lex must never repeat it.

### 1.2 FACEIT Anti-Cheat (CS2)

| Requirement | Status (2026-11) | Error / article | Source |
|---|---|---|---|
| TPM 2.0, ready, **Attestation and Storage "Ready"** in Windows Security > Security processor details | mandatory for all since 2025-11-25 | "TPM attestation is not ready" (AMD fTPM firmware 3.*.0.* -> BIOS update; Gigabyte released one), "TPM attestation failed" (dTPM -> fTPM, old GRUB, self-signed or DBX-revoked boot loaders) | [F8][F9][F6][F25] |
| Secure Boot on (UEFI + GPT, CSM off; Gigabyte: Secure Boot Mode "Standard") | mandatory for all since 2025-11-25 | MSI "Maximum Security" preset error; "Secure Boot Violation" = missing 2023 certificates -> BIOS update or `SecureBootRecovery.efi` | [F24][F4] |
| VBS ("required to support IOMMU reliably") + virtualization (SVM) | rolled out in waves | "enable Intel VT-x/AMD SVM" | [F1][F7] |
| IOMMU / DMA remapping | **staged; "nobody ... enforcing it on all players currently"**; >3000 Elo since Aug 2025; ~97% coverage estimate | IOMMU error; "Incompatible driver detected" | [F1][F5][C3] |
| Memory Integrity (HVCI) | **only when the AC asks** | "Please enable Memory Integrity" | [F20] |
| DEP on (`nx` not AlwaysOff), NX bit in BIOS, test signing off, original kernel | always | DEP / testsigning / NX / "kernel has been modified" | [F27][F28][F29][F13] |
| Current Windows security updates. Win10 needs 22H2 + ESU from 2026-10-14; Win11 required from Oct 2027; **no Insider builds** | always | "Your system is missing important Windows security updates" ("modified or cracked Windows that prevents updates" unsupported) | [F17][F1][F18] |
| No DMA-remapping-incompatible storage/Wi-Fi drivers: secnvme, solidnvm, **mtinvme**, asstahci64, **mvs91xx**, **amd_sata**, old Intel VMD/RST, old MediaTek RZ616 | always | "Incompatible driver detected" | [F11] |
| No blocklisted vulnerable drivers (navagio, Fastboot.sys, old ESET, ambakdrv, EPMVolFl, fusbhub, spbus, old PawnIO, pixel-clock-patched GPU drivers) | always | "Forbidden driver" | [F15] |
| FACEITService not Disabled (Manual is correct) | always | "The service cannot be started" | [F26] |
| Intact Windows components and certificates | always | Fatal error 126, "Error verifying digital signature" -> SFC | [F22][F30] |
| Allowed tools | — | "Timer Resolution", "Intelligent standby list cleaner", VibranceGUI; current MSI Afterburner | [F21][F15] |
| AMD performance | — | HPET forced on -> `bcdedit /set useplatformclock false` | [F3] |
| Boot freezes with IOMMU | — | iGPU + dGPU (or RX 6600) with Above 4G Decoding | [F12] |

The rollout blog [F32] could not be read (403 plus a Cloudflare page on the Wayback copy). Its dates come from [F1][F8][C3].

### 1.3 Microsoft background facts used below

- HVCI default-on happens only at clean install, only if virtualization is enabled in BIOS then; it does not apply on
  upgrades. Recommended OEM keys: `Enabled=1`, `WasEnabledBy=1`, `EnabledBootId=<BootId>`, which turn on an automatic
  disable after boot crashes. Volatile state is in `HKLM\SYSTEM\CurrentControlSet\Control\CI\State\HVCIEnabled`; the setup
  log line is `SYSPRP HVCI` in setupact.log [M13].
- `Win32_DeviceGuard` values: AvailableSecurityProperties 3 = DMA protection available; SecurityServicesRunning 2 = HVCI;
  VirtualizationBasedSecurityStatus 1 = enabled but not running, 2 = running [M1].
- Vulnerable-driver blocklist is on by default since 22H2 and also enforced by HVCI [M2][M1].
- Secure Boot 2011 CAs expire in 2026 (Windows Production PCA 2011 on 2026-10-19). Status is in
  `HKLM\SYSTEM\CurrentControlSet\Control\SecureBoot\Servicing\UEFICA2023Status` (NotStarted / InProgress / Updated) [M3][M4].
- Measured-boot claim "ELAMDriverLoaded" is derived from `wdboot.sys` in the TCG log [M8].
- Exploit Protection: NOTSET = default; Program settings override System settings [M5].

---

## 2. Every Lex OS setting / removal, checked against the requirements

### 2.1 Findings that need a change

| # | Where (preset) | What it does | Risk to Vanguard / FACEIT | Sev. | Fix (file + change) |
|---|---|---|---|---|---|
| **A1** | `src/FirstBoot.ps1`, `builder/Build-LexISO.ps1` (all ISO presets) | Never makes sure VBS/HVCI are on for sold presets. HVCI is on only if Windows auto-enabled it at setup, which needs SVM on in BIOS at install time [M13]. Some GIGABYTE boards reportedly ship with SVM off [C8, UNVERIFIED for B850M] | RESTRICTION 5, Pre-Check ineligible, FACEIT "enable Memory Integrity" [R13][R3][F20] | **High** | In `FirstBoot.ps1`, after step 3 and only when `$Preset -ne 'Max'`: read `Win32_DeviceGuard`. If `SecurityServicesConfigured` lacks 2 and the user never set HVCI `Enabled=0` themselves, write Microsoft's OEM keys under `HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity`: `Enabled=1`, `WasEnabledBy=1`, `EnabledBootId` = `(Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters').BootId`, which keeps Windows' auto-disable safeguard. Log a warning when `AvailableSecurityProperties` lacks 1 (hypervisor) because SVM is off in BIOS. Also print a BIOS reminder (SVM, IOMMU) in the builder summary. |
| **A2** | `src/Compat.ps1` lines 249-263 | Memory Integrity is always INFO, even with Vanguard or FACEIT installed | The checker misses the most common 2026 Vanguard restriction | **High** | Make it `WARN` when HVCI is not running and `vgk` or FACEIT is installed. Detail: "Riot RESTRICTION 5 / Pre-Check and FACEIT (on request) need it: menu 7 > F". Keep INFO otherwise. (Details in §3.) |
| **B1** | `builder/Build-LexISO.ps1` lines 401-412 (`-DisableDefender`, any preset) | Offline `Start=4` for WinDefend, WdNisSvc, WdNisDrv, **WdFilter, WdBoot**, Sense | WdBoot is the ELAM driver. Without it the TPM boot log has no ELAM load, so Microsoft's attestation reports `ELAMDriverLoaded=false` [M8]. FACEIT verifies boot measurements [F1]; Vanguard Pre-Check uses a 25H2 "driver attestation report" [C4]. No source confirms either rejects it, but it is the riskiest boot-chain change Lex makes. It also leaves the PC with no AV at all | **Medium (unverified)** | (a) Drop `WdBoot` and `WdFilter` from the list (keep ELAM loading), or (b) refuse `-DisableDefender` unless `-FirstBootPreset Max`, and print "may break FACEIT/Vanguard attestation; untested". Document in COMPATIBILITY.md. Add a Compat row (§3 item 14). |
| **B2** | `src/Tweaks.ps1` lines 700-720, `defender-realtime-off` (**Experimental**, `Security=$true`) | Real-time AV off via policy + `Set-MpPreference` | Not a documented breaker: Riot doesn't require Defender [R9]; FACEIT doesn't mention it. But it is a security trade-off inside a sold preset. `FirstBoot.ps1` line 126 applies presets with `-Force`, which skips the "turns OFF security features" screen (`LexOS.ps1` line 141). Usually it skips itself anyway because Tamper Protection is on after a clean install | **Medium** | Move it to `Level = 'Max'` (the header comment on line 11 already says Max holds the tweaks that turn security off). If it stays, at least make `Invoke-TweakSet` show the security list even with `-Force` when called from FirstBoot, or exclude Security tweaks from `-Force`. Update builder line 190-192 text. |
| **B3** | `src/Tweaks.ps1` lines 789-864, `timer-service` (**Experimental**) | Compiles `LexTimer.exe` (unsigned) into `%ProgramData%\LexOS\bin`, runs it as a SYSTEM scheduled task at startup, sets `GlobalTimerResolutionRequests=1` | Anti-cheat: low. FACEIT allows timer-resolution tools [F21]; no Vanguard source. Security: the folder inherits ProgramData's ACL, which lets Users create files in subfolders (UNVERIFIED on the real PC: check with `icacls`). A planted `LexTimer.exe.config` can load an attacker assembly into a SYSTEM process (.NET AppDomainManager hijack). Smart App Control in Evaluation can later flip to On and silently block the exe [M7]; the check only runs at apply time | **Low AC / Medium security** | In Apply, right after `New-Item`, lock the folder: `icacls $bin /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX'`, or build into `%ProgramFiles%\LexOS\bin`. Optionally write a minimal `LexTimer.exe.config` yourself so none can be planted. In Compat, WARN when `timer-service` is applied and SAC state is 1. |
| **B4** | `LexOS.ps1` lines 191-215, `Repair-AntiCheat` | Undoes the Max tweaks, sets VBS/HVCI keys, `hypervisorlaunchtype auto` | Doesn't fix the other documented causes: `vsmlaunchtype Off` / `hypervisoriommupolicy disable` left by other tools; vgc not Automatic (VAN 57); Exploit Protection off (VAN 9002); Riot program overrides; `defender-realtime-off` / `-DisableDefender`; FACEITService Disabled | **Medium** | Add: `bcdedit /deletevalue vsmlaunchtype` and `bcdedit /deletevalue hypervisoriommupolicy` when present. Set `vgc` `Start=2` when it is 3 or 4, after asking "Do you use Vanguard Pre-Check? (y/n)". Set FACEITService `Start=3` when 4 [F26]. For each of `VALORANT.exe`, `VALORANT-Win64-Shipping.exe`, `vgc.exe`, `RiotClientServices.exe`, `LeagueClient.exe`, `League of Legends.exe`, run `Set-ProcessMitigation -Name <exe> -Remove` (or report them) [R4][M5]. Report (don't auto-change) any system mitigation that is OFF. Undo `defender-realtime-off` if applied. |
| **B5** | `docs/COMPATIBILITY.md` table + `src/Tweaks.ps1` lines 642-643, 656-659; `src/Compat.ps1` lines 64, 74, 76 | Say FACEIT requires VBS + IOMMU for every player since Aug 2026 | Wrong per FACEIT [F1][F20]; leads users to the wrong conclusions | Low | Reword: "FACEIT: TPM 2.0 + Secure Boot mandatory for all (since 2025-11-25); VBS + IOMMU being enforced in waves (most players); HVCI only when the AC asks." Add Experimental to the COMPATIBILITY.md table (it works). |
| **B6** | `builder/Build-LexISO.ps1` lines 328-332 | `takeown` + delete `System32\OneDriveSetup.exe` and `SysWOW64\OneDriveSetup.exe` | Deleting component-store files makes `sfc /verifyonly` report integrity violations. Riot 9101 asks for an unmodified Windows [R1]; FACEIT's fixes for "Fatal error 126" and "Error verifying digital signature" start with SFC [F22][F30]. Unlikely to trip anything directly, but it is the one place Lex modifies protected files | Low | Keep the files. The Run-key removal on line 385 already stops OneDrive installing, and the `.lnk` removal can stay. |
| **B7** | `src/Tweaks.ps1` `wu-no-drivers` (**Performance**) | `ExcludeWUDriversInQualityUpdate=1` | Riot's and FACEIT's fixes for the MediaTek RZ616 driver use **Windows Update optional updates** [R11][F11]; this policy hides them. 9101 says "update drivers" [R1]. Not relevant to your Realtek RTL8852CE, but relevant to customers | Low | Add to Notes: "If Riot/FACEIT asks for a newer Wi-Fi/storage driver, get it from the vendor or Microsoft Update Catalog, or undo this tweak." In Compat, when an incompatible-driver row fires and this tweak is applied, mention it. |
| **B8** | `src/Tweaks.ps1` `tasks-appraiser` (**Extreme**) | Disables the Compatibility Appraiser | Can hold back the 24H2 -> 25H2/26H2 feature update (the tweak's own Notes say so). Pre-Check needs 25H2+ [R3]; FACEIT wants current security updates [F17] | Low | Notes already warn. Add a Compat row: Vanguard installed + build < 26200 -> INFO "Pre-Check needs 25H2; undo 'Upgrade compatibility scan off' before upgrading". |
| **B9** | `builder/Build-LexISO.ps1` lines 580-586 | Boot files come from the customer's ISO (`efisys.bin`, `bootx64.efi`) | An old ISO whose boot manager is signed only by Windows Production PCA 2011 (expired 2026-10-19) [M3] may stop booting with Secure Boot on once firmware/DBX updates revoke it. FACEIT documents "Secure Boot Violation" from old certificates [F24] | Low-Medium | Before building, warn when the ISO's `efi\boot\bootx64.efi` (`Get-AuthenticodeSignature`) chain doesn't include "Windows UEFI CA 2023" (UNVERIFIED that Get-AuthenticodeSignature reads the EFI signature; test once). Recommend a current (2026) ISO in the docs. |
| **B10** | `src/Compat.ps1` lines 47-49 | Flags any `useplatformclock` BCD entry as "set by a tweak tool, remove it" | FACEIT's AMD fix is `bcdedit /set useplatformclock false` [F3], which leaves `useplatformclock No`. That gives a contradictory WARN | Low | Warn only on `useplatformclock\s+Yes` (and `useplatformtick Yes`, `disabledynamictick Yes`). Microsoft says these are "debugging only" [M12]. |

### 2.2 Everything else (checked, no change needed)

| Preset | Tweak / builder step | Anti-cheat assessment |
|---|---|---|
| Basic | game-mode, game-dvr-off, hags-on, mouse-accel-off, power-plan, hibernate-off, ads-off, widgets-copilot-off, activity-history-off, visual-snappy, sticky-keys-off, edge-background-off, maintenance-no-wake, audio-ducking-off, net-defaults-repair | No interaction with any requirement in §1. `hibernate-off` helps (real reboots load Vanguard cleanly). |
| Basic | telemetry-min (DiagTrack Disabled, WER policy off, AllowTelemetry 0) | No Riot or FACEIT dependency found. |
| Basic | no-p2p-updates (DODownloadMode 0) | Windows Update still downloads over HTTP, so FACEIT's security-update check [F17] still passes. |
| Performance | services-trim (MapsBroker, PcaSvc, TrkWks, CDPSvc, WSAIFabricSvc Manual; RetailDemo Disabled) | None are Vanguard/FACEIT dependencies; vgc, vgk and FACEITService are never touched. |
| Performance | debloat (Store apps) | Riot Client and FACEIT are Win32; Windows Security app (SecHealthUI) is kept, and it holds the Core isolation and Exploit Protection UI. |
| Performance | defender-game-exclusions (shader caches only) | No issue. Game folders are not excluded. |
| Performance | nic-latency | No AC interaction. If FACEIT IOMMU network issues appear [F10], first update the Realtek driver. |
| Performance | tasks-trim, fth-off, flip-model, device-power-saving-off, sleepstudy-off, appcompat-lean, mmcss-games | No interaction. |
| Performance | wpbt-off | Positive: fewer vendor drivers (FACEIT Fatal 95 names Armoury Crate [F22]). |
| Performance | game-qos (Windows QoS DSCP 46 for VALORANT-Win64-Shipping.exe, League of Legends.exe, cs2.exe...) | Windows policy-based QoS, not a filter driver. Riot's VAN 68 names Killer Network Service prioritization [R19], which is a different mechanism. If VAN 68 appears, undo it as a test. |
| Extreme | cpu-idle-off, devices-off (KDNIC + PC speaker) | No interaction. Disabling the kernel-debug NIC does not enable or disable debugging. |
| Extreme | nvidia-profile (NVIDIA Profile Inspector, merge import) | User-mode NVAPI tool, no driver, never runs during play. No Riot/FACEIT statement either way (searched). |
| Experimental | game-priority (IFEO `PerfOptions\CpuPriorityClass`) | Riot executables are already excluded (VAN 9002 asks for clean Riot entries [R4]). cs2.exe is included; FACEIT documents nothing about priority. OK. |
| Experimental | services-extreme (WSearch, Spooler, PrintNotify Disabled) | No Riot or FACEIT dependency on Spooler or Search found. |
| Experimental | msi-mode, irq-affinity | Interrupt mode and affinity in the Enum registry; no AC interaction found. |
| Experimental | background-apps-off, power-throttling-off, cpu-idle-states-off (skips X3D), ntfs-lean, svchost-grouping (skips >12 GB; vgc and FACEITService are not svchost), sysmain-off, dwm-overlay-fix | No interaction. |
| Builder | provisioned apps, capabilities (IE, WordPad, Steps Recorder, Media Player, ISE, Quick Assist, Fax, handwriting; Experimental: speech, OpenSSH, PrintMgmt), features (Recall, PSv2, Work Folders, XPS; Experimental: SMB Direct, RDC) | None are security features. Hyper-V, VirtualMachinePlatform, HypervisorPlatform and Device Guard are never removed. |
| Builder | offline registry (BypassNRO, reserved storage, consumer features, telemetry, Recall policy, widgets, search, privacy OOBE, PreventDeviceEncryption, OEM info, theme) | None touch Secure Boot, TPM, VBS, CI, Defender or Windows Update. `ProtectYourPC=3` only turns off the privacy Express settings [M6]. |
| Builder | `/ResetBase` | Component store stays serviceable (SFC and DISM still work); updates install normally. |
| Builder | `-DriverDir` uses signed INFs only, never `/ForceUnsigned` | Good: keeps DSE intact (FACEIT/Vanguard). |
| Kit FirstLogon.ps1 | NVIDIA "driver only": extracts Display.Driver + NVI2, edits only `setup.cfg` consent lines, runs NVIDIA setup | Driver files and catalogs are untouched (WHQL-signed, HVCI-compatible). FACEIT only objects to modded or pixel-clock-patched drivers [F15][F16]. Signature is checked before running. OK. |
| Kit FirstLogon.ps1 | AMD chipset software `/S` | AMD doesn't install amd_sata on Windows 10+ desktops [C6]; still verify with the driver check in §5. |

---

## 3. Compat.ps1: checks to add or correct

Code is PowerShell 5.1, to slot into `Get-LexCompatibility`. "(UNVERIFIED)" means the key or value is widely used but not
on an official page read this round. Test it on the real PC before trusting it.

1. **HVCI escalation** (replace lines 249-263 logic):
   ```powershell
   $vg = $null -ne (Get-SvcStart 'vgk')
   $fc = (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\FACEITService') -or (Test-Path "$env:ProgramFiles\FACEIT AC\FACEIT_AC.sys")
   # $dg = Win32_DeviceGuard (root\Microsoft\Windows\DeviceGuard) [M1]
   $hvciRunning = @($dg.SecurityServicesRunning) -contains 2
   if (-not $hvciRunning -and ($vg -or $fc)) { Add-Row 'Anti-cheat' 'Memory Integrity' 'WARN' 'Off. Riot RESTRICTION 5 / Vanguard Pre-Check and FACEIT (when asked) need it: menu 7 > F, then restart.' }
   ```
   Cross-check with the volatile `HKLM:\SYSTEM\CurrentControlSet\Control\CI\State` value `HVCIEnabled` [M13].
   **Fix FACEIT detection everywhere** (`Compat.ps1` line 65, `Tweaks.ps1` lines 647, 659, 693). FACEIT documents
   `FACEITService` [F26] and `C:\Program Files\FACEIT AC\FACEIT_AC.sys` [F14]; the `Services\FACEIT` key Lex checks today
   is UNVERIFIED. Test all three.
2. **VBS status detail:** `VirtualizationBasedSecurityStatus -eq 1` should say "enabled but not running: turn on SVM in
   BIOS; if still not running, enable 'Windows Hypervisor Platform'" [R8][M1]. If `RequiredSecurityProperties -contains 3`
   (policy requires DMA protection, i.e. `RequirePlatformSecurityFeatures=3`) and `AvailableSecurityProperties` lacks 3,
   say "VBS needs IOMMU on in BIOS" [M1].
3. **More BCD keys** (same `bcdedit /enum '{current}'` text, [M12]):
   - `vsmlaunchtype\s+Off`: FAIL (VBS can't start).
   - `hypervisoriommupolicy\s+disable`: WARN (IOMMU unused by the hypervisor).
   - `(?m)^bootdebug\s+Yes` and `hypervisordebug\s+Yes`: FAIL (attestation "bootDebuggingDisabled" [M8]).
   - `disableelamdrivers\s+Yes`: FAIL.
   - `loadoptions\s+.*DISABLE_INTEGRITY_CHECKS`: FAIL.
   - Change line 47 to match only `Yes`, or `tscsyncpolicy` with any value (B10).
4. **TPM detail** ([M10][M11][F8][F9]):
   ```powershell
   $wt = Get-CimInstance -Namespace 'root\cimv2\Security\MicrosoftTpm' -ClassName Win32_Tpm -ErrorAction SilentlyContinue
   if ($wt -and "$($wt.SpecVersion)" -notmatch '^2\.0') { Add-Row 'Anti-cheat' 'TPM version' 'FAIL' "Spec $($wt.SpecVersion): Valorant and FACEIT need TPM 2.0." }
   $r = Invoke-CimMethod -InputObject $wt -MethodName IsReadyInformation -ErrorAction SilentlyContinue
   if ($r -and ($r.Information -band 0x01080000)) { Add-Row 'Anti-cheat' 'TPM attestation' 'WARN' 'TPM boot log unreadable or attestation vulnerability: update BIOS; check Windows Security > Device security > Security processor details (Attestation: Ready).' }
   $t = Get-Tpm
   if ("$($t.ManufacturerIdTxt)" -eq 'AMD' -and "$($t.ManufacturerVersion)" -match '^3\.') { Add-Row 'Anti-cheat' 'AMD fTPM firmware' 'WARN' "fTPM $($t.ManufacturerVersion): FACEIT reports 'TPM attestation is not ready' on 3.x; update the BIOS." }
   if ("$($t.ManufacturerIdTxt)" -notin @('AMD','INTC','MSFT')) { Add-Row 'Anti-cheat' 'TPM type' 'INFO' 'Discrete TPM: if FACEIT says "TPM attestation failed", switch to fTPM/PTT in BIOS.' }
   ```
   `ManufacturerIdTxt` / `ManufacturerVersion` are `Get-Tpm` output fields (UNVERIFIED property names; confirm with
   `Get-Tpm | fl *`). Bit 0x00080000 = TCG log, 0x01000000 = attestation vulnerability [M11].
5. **Secure Boot 2023 certificates** [M4][F24]:
   ```powershell
   $sbs = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\Servicing' -ErrorAction SilentlyContinue
   if ($sbs -and $sbs.UEFICA2023Status -and $sbs.UEFICA2023Status -ne 'Updated') { Add-Row 'Anti-cheat' 'Secure Boot certificates' 'WARN' "2023 certificate update: $($sbs.UEFICA2023Status). Update the BIOS and Windows; old keys cause 'Secure Boot Violation' and SB-policy errors." }
   ```
   Optional extra (UNVERIFIED but common): `[Text.Encoding]::ASCII.GetString((Get-SecureBootUEFI db).bytes) -match 'Windows UEFI CA 2023'`.
6. **Incompatible drivers: check what is loaded, and use FACEIT's full list** [R11][F11]. Replace lines 225-228:
   ```powershell
   $bad = 'secnvme|solidnvm|mtinvme|asstahci64|mvs91xx|amd_sata|iaStorVD'
   foreach ($d in @(Get-CimInstance Win32_SystemDriver -ErrorAction SilentlyContinue | Where-Object { $_.State -eq 'Running' -and "$($_.PathName)" -match "\\($bad)\.sys$" })) {
       Add-Row 'Anti-cheat' "Driver $($d.Name)" 'WARN' 'Riot/FACEIT list this storage driver as incompatible with DMA remapping: switch to the Microsoft driver (Device Manager > Update driver > Standard NVM Express / SATA AHCI), or update Intel RST.'
   }
   ```
   For MediaTek, query `Win32_PnPSignedDriver` where `InfName`/`DeviceName` matches `RZ616|RZ608|MT7922|MT7921` and compare
   `DriverVersion` with 3.5 / 3.6.0.1434 (UNVERIFIED mapping of version strings). Keep the existing RwDrv row. Also add
   INFO rows for FACEIT's "Forbidden driver" names when found running: `navagio`, `Fastboot`, `ambakdrv`, `EPMVolFl`,
   `fusbhub`, `spbus`, and `RTCore64` [F15][C7].
7. **Vulnerable-driver blocklist state** (UNVERIFIED value name; the toggle is documented in Windows Security [M2]):
   `HKLM:\SYSTEM\CurrentControlSet\Control\CI\Config` `VulnerableDriverBlocklistEnable -eq 0` -> WARN "turn the Microsoft
   vulnerable driver blocklist back on (Windows Security > Device security > Core isolation)".
8. **Exploit Protection: add Mandatory ASLR and Riot program overrides** [R4][M5]:
   ```powershell
   if ("$($m.ASLR.ForceRelocateImages)" -eq 'OFF') { $off += 'Mandatory ASLR (set to Use default)' }
   foreach ($exe in 'VALORANT.exe','VALORANT-Win64-Shipping.exe','vgc.exe','RiotClientServices.exe','LeagueClient.exe','League of Legends.exe') {
       $pm = Get-ProcessMitigation -Name $exe -ErrorAction SilentlyContinue
       # Any app-level setting that isn't NOTSET is a Program-settings override Riot asks to remove
       if ($pm -and ($pm | ConvertTo-Json -Depth 4) -match '"(ON|OFF)"') { $riotOverrides += $exe }
   }
   ```
   FAIL with "Windows Security > Exploit protection > Program settings: Remove every Riot entry (VAN 9002)". Also FAIL if
   any `IFEO\<riot exe>` key has a `Debugger` value.
9. **Vanguard services** (extend lines 244-247 [R7][R12]):
   - vgc Start 3: WARN "Manual: fine only with Vanguard Pre-Check; otherwise set Automatic (VAN 57/1067/-81/68)".
   - vgc present but no `vgk` key: FAIL "reinstall Vanguard".
   - Add `Test-Path "$env:ProgramFiles\Riot Vanguard\vgk.sys"` [R9].
   - The real start value of vgc and vgk with Pre-Check enabled is UNVERIFIED; record it in the smoke test.
10. **FACEITService**: Start 4 -> FAIL "set FACEITService to Manual" [F26].
11. **Windows build, edition and update age** [R3][R5][F17][F18]:
    - Vanguard installed and build < 26200: INFO "Pre-Check needs 25H2+".
    - `EditionID` (from `HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion`) in `EnterpriseS`, `IoTEnterpriseS`: WARN "LTSC
      can't use Pre-Check; Riot/FACEIT don't list it".
    - Last successful update install older than about 45 days: WARN "FACEIT: missing security updates; Riot 9101: install all
      updates". Read it with `(New-Object -ComObject Microsoft.Update.AutoUpdate).Results.LastInstallationSuccessDate`
      (Windows Update Agent API; UNVERIFIED on 25H2).
    - Insider: WARN when `HKLM:\SOFTWARE\Microsoft\WindowsSelfHost\Applicability\BranchName` exists (UNVERIFIED key).
12. **Riot game on the Windows drive** (RESTRICTION 3 [R14]): read the VALORANT install path. Candidates:
    `C:\ProgramData\Riot Games\Metadata\valorant.live\valorant.live.product_settings.yaml` (`product_install_full_path`)
    and the Uninstall key `HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Riot Game valorant.live`
    (`InstallLocation`). Both UNVERIFIED. WARN when the path isn't on `$env:SystemDrive`.
13. **Time service**: `W32Time` Start 4 -> WARN "VAN -81/68: Windows time must be correct" [R18][R19].
14. **Defender boot chain**: `WdBoot` or `WdFilter` Start 4 -> WARN "Defender's early-launch driver is off (-DisableDefender
    build). Untested with Vanguard/FACEIT attestation." When `Get-CimInstance -Namespace root\SecurityCenter2 -ClassName
    AntiVirusProduct` returns nothing (UNVERIFIED class, widely used), add "no antivirus is active".
15. **Kernel DMA Protection**: don't FAIL on it. Riot says it is not required [R23]. Keep the IOMMU row on
    `AvailableSecurityProperties -contains 3`.
16. **Hosts file pattern** (line 298): add `vanguard|riotcdn|pvp\.net|faceit\.com|faceit-cdn` (Lex never edits hosts;
    this catches other tools).
17. **Wording**: lines 64, 74, 76. "FACEIT requires it" should become "FACEIT is rolling it out to all players (IOMMU in
    waves)". Line 30: add "FACEIT (Gigabyte: Secure Boot Mode = Standard, CSM Disabled)" [F24].

---

## 4. Docs to correct

- `docs/COMPATIBILITY.md`:
  - Add Experimental to the preset table (works; with the B2/B3 caveats until fixed).
  - Replace "FACEIT has required VBS + IOMMU for every player since August 2026" with FACEIT's wording [F1][F20].
  - Add rows: Pre-Check (25H2 + HVCI + IOMMU) [R3]; game on Windows drive [R14]; vgc Automatic unless Pre-Check [R7];
    FACEIT incompatible-driver list [F11]; Secure Boot 2023 certificates / BIOS update [F24][M3]; iGPU + Above 4G boot
    freeze with IOMMU [F12]; "never disable the hypervisor to fix a Vanguard/FACEIT error" [M14][R8].
- `src/Tweaks.ps1` line 643: "FACEIT requires it for everyone since Aug 2026" should become "FACEIT asks for it on some
  accounts; Riot RESTRICTION 5 and Pre-Check need it" [F20][R13].
- `docs/research/round3/H-hardware.md` §5:
  - The "RESTRICTION needs firmware TPM" line [H38] isn't in Riot's current RESTRICTION article [R5]. FACEIT separately
    recommends fTPM over dTPM for attestation failures [F6]; keep fTPM, but cite FACEIT.
  - Add: STATUS_SB_POLICY = reset Secure Boot keys [R21]; RESTRICTION 4 [R22]; VAN 68 / -81 time and Killer notes [R19][R18].

---

## 5. Smoke test for your PC (Ryzen 7 9850X3D, GIGABYTE B850M GAMING X WIFI6E, RTX 5080, Win 11 Pro 25H2/26H2)

Run after a fresh Lex ISO install, after each preset change, after every BIOS flash, and after each Windows feature update.

**A. BIOS (before installing Windows, so HVCI auto-enables [M13])**
1. Latest BIOS. It closes Gigabyte CVE-2025-14302 [R24] and carries the 2023 Secure Boot keys [F24]. Afterwards, re-check that every item below survived the flash.
2. CSM Disabled; Secure Boot Enabled, Secure Boot Mode **Standard** (if Secure Boot Violation or STATUS_SB_POLICY appears: "Restore Factory Keys") [F24][R21].
3. AMD fTPM Enabled (not a discrete module) [F6].
4. SVM Mode Enabled (Tweaker > Advanced CPU Settings) [F7]; NX on [F29].
5. IOMMU **Enabled** (not Auto) [R23][F5]. Above 4G Decoding + Re-Size BAR On.
6. If the PC freezes at boot after enabling IOMMU: set **Integrated Graphics = Disabled** (9850X3D iGPU + RTX 5080 is the dual-GPU case) [F12]. Keep Above 4G/ReBAR on.
7. For the first anti-cheat test: EXPO on, PBO/Curve Optimizer at stock. If 9101 or FACEIT Fatal 78/79 appears, retest at full stock [R1][F22].

**B. Windows: read-only checks (admin PowerShell), expected values**
| Check | Command | Expected |
|---|---|---|
| Edition/build | `Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' \| select EditionID,CurrentBuild,UBR` | Professional, 26200+ |
| UEFI + Secure Boot | `Confirm-SecureBootUEFI`; msinfo32 "BIOS Mode" | True; UEFI |
| SB certificates | `Get-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\Servicing` | UEFICA2023Status = Updated [M4] |
| TPM | `Get-Tpm`; `Get-CimInstance -Namespace root\cimv2\Security\MicrosoftTpm Win32_Tpm \| select SpecVersion,ManufacturerVersion` | Ready; spec 2.0; fTPM version not 3.x [F8] |
| TPM attestation | Windows Security > Device security > Security processor details | Attestation **Ready**, Storage **Ready** [F9] |
| VBS / HVCI / IOMMU | `Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard Win32_DeviceGuard \| fl VirtualizationBasedSecurityStatus,SecurityServicesRunning,AvailableSecurityProperties` | 2; contains 2; contains 1, 2, 3 [M1] |
| HVCI enable log | `Select-String -Path $env:WINDIR\Panther\setupact.log -Pattern 'SYSPRP HVCI'` | "Enabling HVCI" [M13] |
| BCD | `bcdedit /enum '{current}'` | no testsigning, debug, bootdebug, nointegritychecks, `nx AlwaysOff`, `hypervisorlaunchtype Off`, vsmlaunchtype, `useplatformclock Yes` |
| Exploit Protection | `Get-ProcessMitigation -System`; `Get-ProcessMitigation -Name VALORANT-Win64-Shipping.exe` | system: NOTSET/ON, nothing OFF; app: all NOTSET [R4][M5] |
| Drivers | `Get-CimInstance Win32_SystemDriver \| ? State -eq Running \| ? PathName -match 'secnvme\|solidnvm\|mtinvme\|asstahci64\|mvs91xx\|amd_sata\|iaStorVD\|RTCore64\|RwDrv'` | nothing [R11][F11] |
| HVCI-blocked drivers | Event Viewer > Microsoft > Windows > CodeIntegrity > Operational, event 3087 | none [M13] |
| Services | `sc.exe qc vgc`, `sc.exe qc vgk`, `sc.exe qc FACEITService` | vgc AUTO_START (unless Pre-Check); FACEITService DEMAND_START [R7][F26]. **Record vgc/vgk start types before and after enabling Pre-Check** (open question) |
| Defender | `Get-MpComputerStatus \| fl AMServiceEnabled,RealTimeProtectionEnabled,IsTamperProtected` | all True on Basic to Extreme |
| Lex | `.\LexOS.ps1 -Action Check` | no FAIL rows |

**C. Game tests (in order; Practice/custom modes so no penalties [R1])**
1. Riot Client: install VALORANT and League on **C:** [R14]. Restart. Tray icon present; VALORANT Range, then a Deathmatch; League Practice Tool.
2. VGTray: open "Pre-Check" and confirm it says the PC is eligible (25H2+, SB, TPM, IOMMU, VBS, HVCI) [R3]. Enable it, restart, play again, then record the vgc start type.
3. FACEIT: install the AC, restart, start it. No security-requirement pop-up. Join a CS2 FACEIT server or the FACEIT test match, then play 10 minutes of Deathmatch with the AC running and watch for HPET-style stutter [F3].
4. Repeat 1-3 after: Performance preset; Extreme (default ISO); Experimental (watch `timer-service`: `Get-ScheduledTask -TaskPath \LexOS\`, `Get-Process LexTimer`); after `nvidia-profile`; after a GPU driver update (CompatTelRunner off: confirm Windows Update still offers the monthly cumulative update).
5. Negative control, optional and only once: Max on a spare install. Confirm Lex's own warnings fire, then menu 7 > F restores a passing state after a restart.

**D. If something fails, map the error to the fix**
- VAN 9001/9003/9005, RESTRICTION 1/4/5, STATUS_SB_POLICY: §5A items 2-5, then menu 7 > F.
- VAN 9002: Exploit Protection Program settings, remove Riot entries.
- VAN 57/1067/-81/68: vgc Automatic, then time sync, then reinstall Vanguard; undo `game-qos` as a test for 68.
- VAN 9101 / Incompatible Software: unplug extra USB devices; clean boot; read the `.sys` path; on a `-DisableDefender` build, rebuild without it.
- FACEIT "TPM attestation is not ready" / "failed": BIOS update; fTPM.
- FACEIT "Incompatible driver": switch to the Microsoft storage driver.
- FACEIT "Forbidden driver": restart, then remove the named software.
- FACEIT "missing security updates": Windows Update; undo `tasks-appraiser` before a feature update.

---

## 6. Open questions (verify on hardware; no source found)

- Do Vanguard or FACEIT reject a boot without Defender's ELAM driver (`-DisableDefender`)? Test once on a spare install before shipping that switch.
- vgc/vgk start values with Pre-Check enabled.
- FACEIT's kernel service name (`FACEIT`?) versus `FACEITService`.
- SVM default on the B850M F-series BIOS.
- Riot's position on LTSC/IoT, NVIDIA Profile Inspector, and timer-resolution holders (FACEIT allows timer tools [F21]).
- Whether `Get-AuthenticodeSignature` reads the 2023-CA signature on `bootx64.efi` (B9).
