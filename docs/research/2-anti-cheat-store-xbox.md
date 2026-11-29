# Lex OS compatibility research: anti-cheat, Microsoft Store, Xbox (as of 2026-11-29)

Source numbers like [24] refer to `2-compat-sources.txt`. Confidence: **H** = official vendor page, **M** = several consistent secondary sources or one official page plus inference, **L** = community reports or inference only.

## TL;DR

1. **`hypervisor-off` now breaks FACEIT for every player.** FACEIT has required VBS and IOMMU for all players since Season 9 (5 Aug 2026) [39][41] (M). It also triggers Vanguard `VAN: RESTRICTION`/`RESTRICTION: 5` on flagged accounts [3][15] (H), rules out Vanguard On-Demand [4] (H), and Battlefield 6 lists VBS/HVCI as requirements it may start enforcing [43] (H). The docs' "Works (use Fix if asked)" line for FACEIT is now wrong.
2. **`memory-integrity-off`**: Vanguard RESTRICTION 5 and On-Demand need HVCI [3][4] (H). FACEIT asks for HVCI only on request [39] (M). BF6 has HVCI on its list but doesn't enforce it yet [43] (H).
3. **The image builder defaults to `-FirstBootPreset Extreme`**, so a fresh Lex OS install ships with VBS and HVCI off. On FACEIT that fails out of the box, and Valorant can fail as soon as an account gets a restriction.
4. **`timer-service` builds an unsigned exe locally.** Smart App Control in enforcement mode blocks unknown unsigned code [55] (H). I found no anti-cheat conflict (L).
5. **Compat check gaps:** it doesn't check VBS running, IOMMU/DMA, `hypervisorlaunchtype`, UEFI+GPT, Windows build, Exploit Protection (VAN 9002), vgc set to Manual, game drive (RESTRICTION 3), incompatible OEM storage/Wi-Fi drivers, Kernel-mode Hardware-enforced Stack Protection (EAC/BattlEye error 1275), Windows Installer, the WinHTTP Auto-Proxy service (IP Helper depends on it), Teredo state, Xbox TCUI/Gaming Services/StorePurchaseApp packages, or WebView2.
6. The Store and Xbox side of Lex OS is mostly right. Nothing Lex disables shows up in any Store/Xbox failure report I read. The small gap: the `background-apps-off` allow-list is missing the Xbox speech-to-text overlay (party chat).

---

## 1. Requirements by anti-cheat

### Riot Vanguard (VALORANT, League of Legends, 2XKO)

| Requirement | When enforced | Error codes | Conf. |
|---|---|---|---|
| TPM 2.0 enabled | Windows 11 (and when a restriction is placed) | VAN 9001, VAN 9005, RESTRICTION | H [11][12][15] |
| Secure Boot on, UEFI mode, keys in a valid state | Windows 11; RESTRICTION 1/4; STATUS_SB_POLICY (reset keys even when SB is on) | VAN 9003, RESTRICTION 1, RESTRICTION 4, STATUS_SB_POLICY | H [5][10][16][17] |
| VBS + HVCI (Memory Integrity) running | Per account/HWID restriction; always for On-Demand. Riot is "investigating extending" it to Ascendant+ | RESTRICTION 5, RESTRICTION, VAN 9005 (VBS needs TPM+UEFI) | H [3][12][15][19] |
| IOMMU (VT-d / AMD-Vi) on in BIOS. Kernel DMA Protection **not** required. Some boards need a BIOS update for the pre-boot DMA flaw (CVE-2025-11901/14302/14303/14304) | Restriction / On-Demand | RESTRICTION; "Incompatible OEM Driver" | H [6][19] |
| Windows build: 10 20H1+ (9004/9006); restriction can demand 19045+, or 26100+ (Win11 only) | always / restriction | VAN 9004, 9006, RESTRICTION | H [15][20][22] |
| On-Demand mode: Win11 **25H2+**, Secure Boot, TPM 2.0, IOMMU, VBS, HVCI (uses the 25H2 Runtime Driver Attestation Report) | opt-in since 24 Jun 2026; about 35% of players eligible | n/a (VGTray shows what's missing) | H [4][29][30] |
| Exploit Protection system settings at default (CFG, DEP, mandatory/bottom-up/high-entropy ASLR, SEHOP, heap integrity) and **no Riot program overrides** | always | VAN 9002 | H [7] |
| `vgc` service **Automatic** (unless On-Demand); `vgk` driver installed | always | VAN 57 (vgc not running), VAN 1067, -81 | H [24], M [32] |
| Game installed on the Windows drive | restriction | RESTRICTION 3 | H [18] |
| No incompatible drivers. Riot names third-party NVMe/SATA drivers (secnvme.sys, solidnvm.sys, asstahci64.sys), old Intel RST/VMD iastorvd.sys, MediaTek mtkwl6ex.sys < 3.5. OC/monitoring/RGB tools also get flagged | always | Incompatible Software, Incompatible OEM Driver, VAN 9101 | H [9][21][25], M [33][35] |
| Not a VM | always | VAN 9100 | H [23] |
| HWID ban (no fix) | n/a | VAN 152 | H [8] |
| Windows Defender: **not required**. Only allow vgc.exe/vgk.sys if a third-party AV blocks them | n/a | n/a | H [26] |

Third-party "fixes" for VAN 1067 tell people to turn off Hyper-V/VMP [32]. That conflicts with Riot's own HVCI requirement, and a user report shows it causes a loop between VAN 9005 and RESTRICTION [34] (L/M). Lex OS must never suggest it.

### FACEIT AC (CS2)

| Requirement | Status | Conf. |
|---|---|---|
| TPM 2.0 + Secure Boot (UEFI + GPT) | mandatory for all since 25 Nov 2025 | M [36][37][38] |
| IOMMU + VBS (hypervisor running) | >3000 Elo since Aug 2025; **all players from Season 9, 5 Aug 2026**. Without it you can't start a match | M [39][41] |
| HVCI (Memory Integrity) | only when the client shows "Please enable Memory Integrity to continue" | M [39][40] |
| SVM/VT-x enabled | needed for VBS; checked for high Elo | M [38][39] |
| Windows 11 | announced as mandatory from 14 Oct 2026 [36]; a later report says Win10 22H2 **with ESU** is accepted until Oct 2027 [40] (sources conflict) | L/M |
| Do not disable Hyper-V/VMP to fix VBS errors | FACEIT-oriented guide | M [39] |

FACEIT's own help center (support.faceit.com) returned 403 to every fetch. Before shipping, confirm the "all players" VBS rule on their Windows Security Requirements FAQ (article 23117181142556).

### EA Javelin (Battlefield 6, other EA FPS)

| Requirement | Status | Conf. |
|---|---|---|
| Secure Boot | mandatory (Win10/11) | H [42] |
| TPM 2.0 | strict enforcement from Season 3 (Jun 2026) | H [43] |
| VBS + HVCI | "requirements since launch", **not enforced yet**. EA is considering Ranked, tournaments or suspicious accounts | H [43] |

### Activision Ricochet (Call of Duty)

| Requirement | Applies to | Conf. |
|---|---|---|
| TPM 2.0 + Secure Boot + UEFI (not Legacy) + GPT system disk | Black Ops 7 (ranked/modes restricted), MW4 and Warzone (all online modes) | H [44] |
| Windows 10 22H2+ or Windows 11 | same | H [44] |
| VBS/HVCI | not mentioned | H [44] |

### Easy Anti-Cheat / Fortnite

| Requirement | Applies to | Conf. |
|---|---|---|
| Secure Boot + TPM + IOMMU | Fortnite **tournaments** from 19 Feb 2026 (not casual play) | M [48] |
| Driver Signature Enforcement + PatchGuard intact (no test signing / kernel debugging), pagefile on, VC++ runtimes, EAC servers not blocked in hosts/firewall | all EAC games | M [50] |
| Kernel-mode Hardware-enforced Stack Protection **off** (or updated EAC driver) | older EAC drivers: error 1275 (Fortnite, Rocket League) | M [51], search snippets of Epic help |

### BattlEye

| Requirement | Conf. |
|---|---|
| No test signing, no kernel debugging, no modified kernel, no Insider builds, no Driver Verifier | H [49] |
| Kernel-mode Hardware-enforced Stack Protection **off** (error 1275, BEDaisy.sys) | H [49] |
| BEService must be installable and startable; AV must not block it | H [49] |
| Vulnerable kernel-driver tools (e.g. SpeedFan) get blocked | H [49] |

### Common to all kernel anti-cheats

Test signing off, kernel debug off, `nointegritychecks` off, DEP not AlwaysOff, no VM, no vulnerable OC/monitoring drivers (WinRing0-class) [35][49][50]. Lex OS installs no drivers, so this is fine.

---

## 2. Microsoft Store, Xbox app, Game Pass, Game Bar, party chat

| Component | Needs | Conf. |
|---|---|---|
| Gaming Services / Game Pass installs | ClipSVC, AppXSvc, **Windows Installer (msiserver)**, Windows Update (wuauserv), BITS, Gaming Services package | M [62] |
| Store and Game Pass downloads | Delivery Optimization (DoSvc) enabled. When it's disabled you get 0x800700e9 / installs stuck at "Preparing 0%" | M [65] |
| Xbox and Store sign-in | wlidsvc (Microsoft Account Sign-in Assistant) at least Manual. Disabled gives 0x80070426; Xbox Live Auth Manager; Xbox Identity Provider package | M (search snippets: winhelponline, appuals) |
| Controllers / wireless adapter | XboxGipSvc. Optimizer tweaks have left it stuck "Starting", and undo didn't help [63] | M [63] |
| Party chat (Teredo) | IP Helper (iphlpsvc) Automatic, its dependency **WinHttpAutoProxySvc**, IPv6 `DisabledComponents` not disabling tunnels, no hosts entry for the Teredo server, Teredo state "qualified". Windows 11 has no Xbox Networking page anymore | M [67][68] |
| Packages that must stay installed | Store, StorePurchaseApp, DesktopAppInstaller, GamingApp, GamingServices, XboxIdentityProvider, Xbox.TCUI, XboxGamingOverlay, XboxSpeechToTextOverlay. Win11Debloat marks Identity Provider, TCUI, SpeechToText, Store and Edge "unsafe" to remove | H/M [71] |
| Store app updates | AtlasOS disables Store auto-updates, so users must update by hand [64]. Lex OS doesn't do this. Keep it that way | M |
| Windows version | Win10 22H2+ for some Xbox app/Game Bar features (search snippet of support.xbox.com) | M |

support.xbox.com pages are rendered by JavaScript and came back empty [59-61]. The facts above come from Microsoft Q&A and secondary sources.

---

## 3. Conflicts with Lex OS tweaks (by tweak id)

| Tweak id | Conflict | Who breaks | Conf. |
|---|---|---|---|
| `hypervisor-off` | Turns off VBS entirely | **FACEIT: all players since Aug 2026** [39][41]; Vanguard RESTRICTION/RESTRICTION 5 accounts and On-Demand [3][4]; BF6 if EA enforces VBS [43]; Riot may extend it to Ascendant+ [19] | M-H |
| `memory-integrity-off` | HVCI off | Vanguard RESTRICTION 5 / On-Demand [3][4]; FACEIT when prompted [39]; BF6 possible future enforcement [43]. Also turns off HVCI's enforcement of the vulnerable-driver blocklist (the blocklist itself stays on by default since 22H2) [53] | H |
| builder `-FirstBootPreset Extreme` (default) | Applies both tweaks above on the first boot of a new install | Same as above, out of the box | H (code), M (impact) |
| `Repair-AntiCheat` (`-Action FixAntiCheat`) | Only undoes Lex's own two tweaks. If another tool turned VBS off, or the BCD has `hypervisorlaunchtype off`, or BIOS virtualization/IOMMU is off, it does nothing and gives no diagnosis | Users who hit RESTRICTION 5 / FACEIT VBS | H (code) |
| `timer-service` | Locally compiled, unsigned `LexTimer.exe` run as SYSTEM. Smart App Control in enforcement mode blocks unknown unsigned binaries | Any PC with SAC "On" (clean Win11 installs start in Evaluation and can switch to On) | H [55] |
| `timer-service`, `timer-global` | No evidence that either one triggers Vanguard/FACEIT/EAC. Vanguard targets drivers and memory readers, and this is a user-mode timer request | none found | L |
| `game-priority` | Writes `IFEO\VALORANT-Win64-Shipping.exe\PerfOptions` and `IFEO\League of Legends.exe\PerfOptions`. Riot's VAN 9002 fix says to remove all Riot entries from Exploit Protection program settings, which live under the same IFEO keys. No report of PerfOptions alone causing an error | possible VAN 9002 confusion | L |
| `background-apps-off` | Value 2 = Force deny is correct [58]. The allow-list is missing `Microsoft.XboxSpeechToTextOverlay_8wekyb3d8bbwe` (party chat transcription). Lex writes REG_MULTI_SZ while the CSP describes a `;`-delimited list; check that the GP-written type matches on a real PC | party chat accessibility | M |
| `telemetry-min` | `dmwappushservice` set to **Disabled** logs MDM PushRouter Event 406 (Intune/MDM push). No Store/Xbox break reported. DiagTrack disabled: no Store/Xbox break found [69] | MDM-managed PCs | L |
| `services-extreme` | SysMain, WSearch, Spooler, CDPSvc→Manual etc.: no anti-cheat or Store/Xbox report found. Lex correctly leaves vgc, DoSvc, wuauserv, BITS, iphlpsvc, wlidsvc, XboxGipSvc, msiserver, WinHttpAutoProxySvc alone | none found | L/M |
| `svchost-grouping` | No breakage reports. Microsoft splits services for reliability: when one grouped service crashes, its neighbours restart too (e.g. IP Helper next to others) [56] | none found | L |
| `msi-mode`, `irq-affinity` | No anti-cheat conflict found. MSI is meant to be set by the driver INF, and GPU driver updates reset it [57] | none found | L |
| `devices-off` | Disabling KDNIC/RDPBUS/NDISVIRTUALBUS/beep: no anti-cheat or Xbox report. NDIS virtual bus can host VPN/virtual adapters (Lex already notes this) | none found | L |
| `defender-realtime-off`, `defender-game-exclusions` | No anti-cheat requires Defender. Riot only asks to allow vgc.exe/vgk.sys if AV blocks them [26] | none | H |
| `spectre-off` | No anti-cheat requirement found | none | L |
| `debloat` | Keeps Identity Provider, TCUI, Store, Gaming Services, SpeechToText overlay. Matches Win11Debloat's "unsafe" list [71] | none | H |

---

## 4. Recommended changes

### 4.1 Tweak changes

1. **Take `hypervisor-off` (and by default `memory-integrity-off`) out of the default Extreme preset.** Move them to an opt-in "No-anti-cheat mode" with an explicit warning naming FACEIT, Valorant/LoL restrictions, Vanguard On-Demand and BF6.
2. **Add Conditions to `hypervisor-off`:** skip when FACEIT AC is installed (service `FACEIT` / `faceit` folder under Program Files) and say why. Also skip, or warn, when Vanguard (`vgk`) is installed and `vgc` Start = 3, which likely means On-Demand is in use. That vgc mapping is my inference and needs verification on a real PC.
3. **Add Conditions to `memory-integrity-off`:** warn when Vanguard is installed (RESTRICTION 5 and On-Demand both need HVCI). Skip when HVCI is locked (`Locked=1` / UEFI lock) [52].
4. **Change the builder default** from `-FirstBootPreset Extreme` to `Performance`, or to an Extreme without the security trade-offs.
5. **`timer-service`:** add a Condition that skips when Smart App Control is On. I believe the state is `HKLM\SYSTEM\CurrentControlSet\Control\CI\Policy\VerifiedAndReputablePolicyState` = 1 (needs checking). Otherwise ship a signed binary, or keep the timer request inside a signed host such as powershell.exe.
6. **`game-priority`:** leave Riot executables out of the IFEO list (`VALORANT-Win64-Shipping.exe`, `League of Legends.exe`) as a precaution against VAN 9002 [7] (L). At minimum, revert them in FixAntiCheat.
7. **`background-apps-off`:** add `Microsoft.XboxSpeechToTextOverlay_8wekyb3d8bbwe` to the ForceAllow list and confirm the value type on hardware.
8. **`telemetry-min`:** set `dmwappushservice` to Manual instead of Disabled (L).

### 4.2 New checks in Compat.ps1

All the device facts below come from `Win32_DeviceGuard` [52] unless noted.

- **VBS running:** `VirtualizationBasedSecurityStatus -eq 2`. FAIL if the FACEIT client is installed and VBS isn't running. WARN if Vanguard is installed.
- **Hypervisor in BCD:** FAIL/WARN if `bcdedit` shows `hypervisorlaunchtype Off` (FACEIT, Vanguard).
- **IOMMU / DMA:** `AvailableSecurityProperties -contains 3`. WARN with "enable VT-d / AMD-Vi in BIOS; update BIOS (2025 pre-boot DMA CVEs)" [6][19]. Needed by FACEIT, Vanguard restriction and On-Demand, and Fortnite tournaments.
- **Firmware virtualization:** `Win32_Processor.VirtualizationFirmwareEnabled`, or `HypervisorPresent`. Needed for VBS [13].
- **UEFI and GPT:** UEFI boot mode, plus `Get-Disk` (system disk) `PartitionStyle -eq 'GPT'`. Required by CoD, BF6, FACEIT [38][44].
- **Windows build:**
  - FAIL below 19045.
  - WARN on Windows 10, since FACEIT is moving to Win11 / ESU [36][40] and Vanguard restrictions can require 26100.
  - INFO "Vanguard On-Demand needs 25H2 (build 26200+)" [4][15].
- **Exploit Protection (VAN 9002):** `Get-ProcessMitigation -System` should report DEP, CFG, BottomUp/HighEntropy ASLR, SEHOP and heap termination not OFF. No `MitigationOptions` on Riot executables [7].
- **Vanguard services:** `vgc` Start 2 = OK. 3 = WARN ("set to Automatic unless you use On-Demand", VAN 57). 4 = FAIL (already checked). `vgk` missing while vgc is present = FAIL [24].
- **Game drive:** Riot game folder on a drive other than `$env:SystemDrive` = WARN (RESTRICTION 3) [18].
- **Incompatible OEM drivers:** WARN if `secnvme.sys`, `solidnvm.sys`, `asstahci64.sys`, an old `iastorvd.sys`, or `mtkwl6ex.sys` is loaded [25].
- **Kernel-mode Hardware-enforced Stack Protection:** `SecurityServicesRunning -contains 5` while EAC (`C:\Program Files (x86)\EasyAntiCheat*`) or BattlEye (`BEService`) is installed = WARN about error 1275 [49][51].
- **Boot integrity:** add `nointegritychecks Yes` to the bcdedit FAIL list, next to testsigning/debug [50].
- **Smart App Control state:** INFO line, plus it gates `timer-service`.
- **Store & Xbox additions:**
  - Services: add `msiserver` [62], `WinHttpAutoProxySvc` (IP Helper dependency) [68], `XblGameSave` (already present), `XboxGipSvc` stuck/disabled.
  - Packages: add `Microsoft.Xbox.TCUI`, `Microsoft.GamingServices`, `Microsoft.StorePurchaseApp`, `Microsoft.DesktopAppInstaller`, `Microsoft.XboxSpeechToTextOverlay` [71].
  - Teredo: `Get-NetTeredoState` qualified/offline. `HKLM\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters\DisabledComponents` must not disable tunnels (bits 0x01/0xFF). No hosts-file entries for `*.ipv6.microsoft.com` / Xbox / EAC domains [68][50].
  - WebView2 runtime present (EdgeUpdate client GUID `{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}`, as I recall it): Xbox app and Store sign-in panes depend on it (L/M).
  - Treat Manual (3) as OK for Store services. Only 4 is a FAIL; the current logic already does this.

### 4.3 Fix actions

1. **Expand `FixAntiCheat`.** Beyond undoing Lex's tweaks, it should:
   - Write the documented HVCI/VBS keys: `EnableVirtualizationBasedSecurity=1`, `RequirePlatformSecurityFeatures=1`, HVCI `Enabled=1`, `Locked=0`, `WasEnabledBy=2` [52].
   - Run `bcdedit /set hypervisorlaunchtype auto`.
   - Report BIOS items it can't fix (VT-x/SVM, IOMMU, TPM, Secure Boot, CSM off) with Riot's guides [6][13].
   - Remove Lex's Riot IFEO entries.
   - Never suggest disabling Hyper-V/VMP.
   - After the reboot, verify with `VirtualizationBasedSecurityStatus = 2` and `SecurityServicesRunning` containing 2.
2. **New "Fix Store & Xbox" action:**
   - Set Store/Xbox services back to Windows defaults.
   - Start IP Helper and WinHTTP Auto-Proxy.
   - Run `netsh interface teredo set state default` / `servername=default` [67][68].
   - Run `wsreset -i`.
   - Re-register `Microsoft.GamingServices` and `XboxIdentityProvider`, or open the Store page.
   - Point to the Gaming Services Repair Tool.
3. **New "Fix Exploit Protection" guidance (VAN 9002):** show what's off. Optionally run `Set-ProcessMitigation -System -Enable DEP,CFG,BottomUp,HighEntropy,SEHOP,TerminateOnError`. Untested, so make it guidance-only at first.

### 4.4 Docs (docs/COMPATIBILITY.md)

- **Requirements table:**
  - Add IOMMU (FACEIT, Vanguard, Fortnite tournaments).
  - Add VBS (FACEIT for everyone; Vanguard per account; BF6 planned).
  - Add UEFI+GPT (CoD, BF6, FACEIT).
  - Add Windows build (Vanguard 19045/26100/25H2; FACEIT Win11 or Win10+ESU; CoD 22H2+).
  - Add Exploit Protection defaults (Vanguard).
- **"The one known conflict" section:** rewrite it. There are now two Extreme tweaks that break FACEIT outright, and they no longer affect only "some accounts".
- **Tested-for table:**
  - FACEIT → "Breaks with Extreme security trade-offs; needs VBS + IOMMU".
  - Valorant/LoL → "Works unless account restricted; On-Demand needs VBS+HVCI+IOMMU+25H2".
  - Add BF6 (SB+TPM; VBS/HVCI may be enforced).
  - Add Warzone/BO7/MW4 (TPM+SB+UEFI+GPT).
  - Fortnite → "tournaments need SB+TPM+IOMMU".
- **Note the Microsoft change:** from October 2026, Microsoft auto-enables Memory Integrity on eligible PCs but respects explicit disables [54]. Lex's undo should therefore restore the user's previous HVCI state rather than "on".

### 4.5 Open questions to verify on hardware

- The vgc/vgk Start values when Vanguard On-Demand is active.
- FACEIT's current official wording, since its help center blocked fetches.
- Whether the IFEO `PerfOptions` key on Riot executables shows up in Exploit Protection "Program settings".
- The SAC registry value name.
- The REG_MULTI_SZ vs `;`-string type for `LetAppsRunInBackground_ForceAllowTheseApps`.
