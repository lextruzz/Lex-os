# Lex OS vs. the best open-source gaming/debloat projects

Research pass 1. I read 91 sources: valleyofdoom PC-Tuning, djdallmann GamingPCSetup, the Atlas playbook (current `package/` layout, 2026), ReviOS playbook, winutil `config/tweaks.json`, Win11Debloat, Sophia Script, hellzerg optimizer, privacy.sexy, tiny11builder, Duckleeng TweakCollection, BoringBoredom PC-Optimization-Hub, valleyofdoom TimerResolution/ReservedCpuSets/AutoGpuAffinity, spddl GoInterruptPolicy, AlchemyTweaks, LeDragoX Win-Debloat-Tools, plus Microsoft, Riot, FACEIT-related and other web pages. The full list is in `1-playbooks-sources.txt`.

Baseline: Lex OS `src/Tweaks.ps1` (v0.3) has 41 tweaks. They are Game Mode, DVR off, HAGS, mouse acceleration off, MMCSS "Games" task, Win32PrioritySeparation=38, the power plan (Ultimate/High, with USB selective suspend and PCIe ASPM off), hibernation off, telemetry, ads/CDM, widgets/Copilot, activity history, WU drivers off, background apps policy (with Xbox/Store exemptions), services-trim, debloat, visual effects, power throttling off, C-states off plus core parking off, NVIDIA DisableDynamicPstate, MSI mode, IRQ affinity, GlobalTimerResolutionRequests, disabledynamictick, NIC (IM/EEE/flow control/green), mouclass/kbdclass queue=20, FSO off, NTFS lastaccess/8dot3, Defender game-folder exclusions, services-extreme, HVCI off, hypervisor/VBS off, Spectre/Meltdown off, Defender RT off, IFEO CpuPriorityClass=High, svchost split threshold, devices-off, the 0.5 ms LexTimer task, and tasks-trim.

Verdict key: **ADD** means it is safe under the constraints (Vanguard, FACEIT, Fortnite/EAC, CS2, Apex, CoD, R6, PUBG, Store, Xbox app/Game Bar/Gaming Services/sign-in/party chat) and has a real effect. **RISKY** means it has a real effect but can break a constraint or depends on hardware, so offer it only behind a condition or warning. **SKIP** means placebo, harmful, or it breaks a constraint.

---

## Part A: things Lex OS already does that these sources call harmful, placebo or risky (fix first)

### A1. `mmcss-games`: `NetworkThrottlingIndex = 0xFFFFFFFF` is harmful. Revert to the default (10) or delete the value
- **Evidence:** djdallmann measured NDIS.sys DPC latency with xperf. With throttling disabled (0xFFFFFFFF), DPC latency got "increased quite notably". It may raise throughput above about 15 Mbps but does not improve latency. https://raw.githubusercontent.com/djdallmann/GamingPCSetup/master/CONTENT/RESEARCH/NETWORK/README.md
- ReviOS explicitly sets it back to `10` and cites that research. https://github.com/meetrevision/playbook/blob/main/src/Configuration/Tasks/registry/system/multimedia.yml
- Atlas's `config-mmcss.psd1` sets only SystemResponsiveness=10 and leaves NetworkThrottlingIndex alone.
- **Fix:** drop the value from `mmcss-games` (let undo delete it), or set `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\NetworkThrottlingIndex = 10` (DWORD).

### A2. `mmcss-games`: the "Games" task values are placebo
- Microsoft's MMCSS doc says GPU Priority is "not yet used", SFIO Priority "is not used", and for Scheduling Category=High "Priority … is always treated as 2". https://learn.microsoft.com/en-us/windows/win32/procthread/multimedia-class-scheduler-service
- djdallmann traced MMCSS with ETW: "No threads or process have been observed using this MMCSS task [Games] in both old or new games". SFIO "does not influence IO Priority". https://raw.githubusercontent.com/djdallmann/GamingPCSetup/master/CONTENT/RESEARCH/WINSERVICES/README.md
- SystemResponsiveness=10 is valid (Atlas uses it). The same doc says values below 10 are clamped to 20. That means optimizer's `SystemResponsiveness=1` and Win-Debloat-Tools' `0` are worse than the default. optimizer's `AlwaysOn` value does not exist (djdallmann).
- **Fix:** keep SystemResponsiveness=10. Delete the four `Tasks\Games` writes, or relabel them honestly as "no measured effect".

### A3. `foreground-boost`: `Win32PrioritySeparation=38` (0x26) is a no-op
- Atlas: "This matches the Programs setting in Performance Options and the Windows default". https://github.com/Atlas-OS/Atlas/blob/main/package/Executables/AtlasModules/Scripts/Tweaks/performance/system/win32-priority-separation.psd1
- PC-Tuning's kernel-debugger research shows the default value 2 gives the same short/variable/3:1 quantum as 0x26. https://raw.githubusercontent.com/valleyofdoom/PC-Tuning/main/docs/research.md
- **Fix:** harmless, but relabel it ("restores the default if something changed it"). Do not claim a gain.

### A4. `svchost-grouping`: a global `SvcHostSplitThresholdInKB` can break Xbox and Game Bar (constraint violation)
- winutil's own description: "Can interfere with Xbox services." https://github.com/ChrisTitusTech/winutil/blob/main/config/tweaks.json
- Atlas switched to a per-service `SvcHostSplitDisable=1` stamp that **excludes services matching `Xbl|Xbox`**, "because Game Bar and related services can fail when forced back into shared hosts". https://github.com/Atlas-OS/Atlas/blob/main/package/Executables/AtlasModules/Scripts/Tweaks/performance/system/disable-service-host-split.ps1
- Microsoft: grouping only gives "a modest reduction" in memory, and isolation is lost. https://learn.microsoft.com/en-us/windows/application-management/svchost-service-refactoring
- **Fix (RISKY to keep as is):** replace it with Atlas's method. For every `HKLM\SYSTEM\CurrentControlSet\Services\<svc>` whose ImagePath contains `svchost.exe` and whose name doesn't match `Xbl|Xbox|GamingServices`, set `SvcHostSplitDisable` = 1 (DWORD), and record the stamped services for undo. Alternatively drop the tweak: the gain is memory only, not FPS.

### A5. `hypervisor-off` and `memory-integrity-off` break Vanguard and FACEIT (constraint violation)
- Riot: Vanguard "may require … Memory Integrity (HVCI / VBS) … IOMMU" depending on the system. VAN:RESTRICTION 5 means Vanguard couldn't verify that HVCI/VBS "is enabled and running". https://support.riotgames.com/en-us/riot/performance/vanguard-security-requirements and https://support.riotgames.com/riot/penalties/error-van-restriction-5
- FACEIT: VBS/IOMMU are already required above 3000 Elo and are rolling out in waves. TPM and Secure Boot have been mandatory since 25 Nov 2025, and Windows 11 becomes mandatory in Oct 2026. https://refrag.gg/blog/cs2-secure-boot-tpm-guide
- The FACEIT error guide says "VBS is required" is fixed by re-enabling VBS, and explicitly advises **not** turning off Hyper-V or Virtual Machine Platform, because VBS needs the Windows hypervisor. https://digital-razor.ru/media/articles/game/faceit-anticheat-iommu-vbs-errors-fix/
- PC-Tuning: "a minority of anticheats (Vanguard, FACEIT) require HVCI to be enabled". https://raw.githubusercontent.com/valleyofdoom/PC-Tuning/main/README.md
- `hypervisorlaunchtype off` plus `EnableVirtualizationBasedSecurity=0` kills VBS outright. That is the exact state FACEIT rejects.
- **Fix:** add a `Condition` that skips both tweaks when `vgk`/`vgc` (Riot) or FACEIT (`FACEIT` service / `faceit.sys`) is installed. If the user forces them anyway, show "Valorant/FACEIT will refuse to start". Keep the existing "Fix anti-cheat" path.

### A6. `spectre-off`: `FeatureSettingsOverride=3` also disables the Meltdown mitigation, which FACEIT needs on Intel, and it can be slower on new CPUs
- PC-Tuning: Meltdown "is required for a minority of anticheats (FACEIT)". Disabling Spectre on newer platforms can cause "a performance regression" (Phoronix, Zen 4). https://raw.githubusercontent.com/valleyofdoom/PC-Tuning/main/README.md
- Atlas documents 3/3 as disabling both Spectre v2 and Meltdown. https://github.com/Atlas-OS/Atlas/blob/main/package/Executables/AtlasModules/Toggles/Security/Mitigations.psd1
- I found no FACEIT page naming a Meltdown/KVA error (FACEIT support returned 403). The Denuvo write-up confirms that anti-cheats have to account for the kernel mitigation patches. https://denuvosoftwaresolutions.github.io/DVRT/haunted
- **Fix (RISKY):** skip on Intel when FACEIT is installed, and skip on Zen 4/Zen 5, where gains are about 0 and regressions are possible. Optionally offer Spectre v2 only (`FeatureSettingsOverride=1`, `Mask=3`, per Microsoft KB4073119, unverified in this pass) and keep KVA shadow on.

### A7. `cpu-idle-off`: no Hyper-Threading/SMT guard, and it silently breaks core-parking-based scheduling
- Atlas refuses Disable Idle when `NumberOfLogicalProcessors > NumberOfCores`: "disabling idle states would make overall CPU performance much worse … consider disabling C-states in the BIOS instead." https://github.com/Atlas-OS/Atlas/blob/main/package/Executables/AtlasModules/Toggles/General/CpuIdle.ps1
- PC-Tuning: "Avoid disabling idle states with Hyper-Threading/Simultaneous Multithreading enabled as single-threaded performance is usually negatively impacted". Also avoid it when relying on PBO or Turbo Boost.
- Duckleeng: "core parking does not function when CPU idle states are disabled". This affects Intel hybrid P/E scheduling, not only dual-CCD X3D. https://github.com/Duckleeng/TweakCollection/blob/main/README.md
- **Fix:** add `if ((Get-CimInstance Win32_Processor).NumberOfLogicalProcessors -gt NumberOfCores) { return 'SMT/HT on: idle-disable lowers single-thread boost' }`, plus an Intel hybrid (12th gen and later) skip. In practice this makes the tweak apply almost nowhere, which is the honest outcome.

### A8. `nic-latency`: `*InterruptModeration=0` is not better on the evidence
- djdallmann's xperf on an Intel NIC: interrupts went from 180k (Medium) to 2.65M (Off) per 30 s. "Overall **Medium** seemed to have the least impact on user experience/gaming while still providing low DPC latency … 90% ≤1 µs". https://raw.githubusercontent.com/djdallmann/GamingPCSetup/master/CONTENT/RESEARCH/NETWORK/README.md
- Game traffic is about 300 kbps (PC-Tuning research.md), so moderation rarely delays a game packet.
- **Fix (RISKY to keep):** leave `*InterruptModeration` enabled. Where the driver exposes `*InterruptModerationRate` / "ITR", set it to Medium or Adaptive. Keep the EEE, green and flow-control changes.

### A9. `input-queue`: `MouseDataQueueSize/KeyboardDataQueueSize = 20` is placebo with a small loss risk
- djdallmann: the value is only the size of a nonpaged buffer (100 × 24 bytes by default). There is no latency mechanism. https://raw.githubusercontent.com/djdallmann/GamingPCSetup/master/CONTENT/RESEARCH/WINDRIVERS/README.md
- An overclock.net user measured dropped data at 11, with none at 16 or above (search result only, not opened). High-polling (4k/8k) mice fill a small queue faster.
- **Fix:** SKIP, or raise to at least 30. Better to remove it from Extreme.

### A10. `timer-global` + `timer-service`: valid, but contested, and 0.5 ms is not the most precise request
- valleyofdoom's TimerResolution README now says GlobalTimerResolutionRequests "should only be used for debugging purposes". PC-Tuning prefers the per-process default plus an RTSS limiter, and says to benchmark. https://github.com/valleyofdoom/TimerResolution/blob/main/README.md
- Without `timer-global`, LexTimer only changes its own process's timer since Windows 10 2004 ("processes are no longer affected by other processes calling timeBeginPeriod"). https://randomascii.wordpress.com/2020/10/04/windows-timer-resolution-the-great-rule-change/
- Lex correctly ties the two together. See ADD #15 for the micro-adjust improvement.

### A11. `services-extreme`: SysMain is disabled unconditionally, and TrkWks is disabled
- PC-Tuning: disable Superfetch/Prefetch only "If a HDD isn't present". https://raw.githubusercontent.com/valleyofdoom/PC-Tuning/main/README.md
- Atlas keeps TrkWks at the default. Microsoft recommends disabling it "only for fixed-function IoT". It also keeps WerSvc and diagnosticshub at the default and uses policies instead. https://github.com/Atlas-OS/Atlas/blob/main/docs/services-startup-policy.md
- **Fix:** add a `Get-PhysicalDisk | ? MediaType -eq 'HDD'` condition for SysMain, and drop TrkWks. Both are low impact.

### A12. `irq-affinity`: blind pinning; the sources say measure first
- PC-Tuning and AutoGpuAffinity: benchmark which CPU serves the GPU best, because it varies. For NICs, "RSS base CPU is enough … which eliminates the need for an interrupt affinity policy". RSS needs MSI-X. https://raw.githubusercontent.com/valleyofdoom/PC-Tuning/main/README.md, https://github.com/valleyofdoom/AutoGpuAffinity/blob/main/README.md, https://github.com/Duckleeng/TweakCollection/blob/main/README.md
- **RISKY:** keep it in Extreme with an explicit "benchmark with LexBench" note. Avoid CPU 0, and avoid pinning a non-MSI-X NIC across cores.

### A13. Minor notes
- **Game Mode:** PC-Tuning notes Game Mode "can interfere with process and thread priority boosts", so benchmark it. It is a Windows default anyway, so keep it.
- **`fso-off`:** Atlas's full FSO disable also sets `GameDVR_DSEBehavior=2` and `GameDVR_EFSEFeatureFlags=0` (HKCU\System\GameConfigStore). Lex lacks these two. Their benefit is unproven. Optional.

---

## Part B: ADD (missing from Lex OS, safe under the constraints)

Format for each item: **path / value / type** (or command), what it does, sources, evidence, compatibility, verdict.

### 1. Delivery Optimization: HTTP only (no P2P upload)
- `HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization` `DODownloadMode` = `0` (DWORD)
- **What:** stops the PC seeding update and Store content to LAN or Internet peers in the background (bandwidth and CPU spikes mid-game). It still downloads over HTTP from Microsoft.
- **Sources:** Atlas `disable-delivery-optimization.psd1`, winutil `WPFTweaksDeliveryOptimization`, Microsoft DO reference: "HTTP Only (0) … disables peer-to-peer caching but still allows … download content over HTTP". https://learn.microsoft.com/en-us/windows/deployment/do/waas-delivery-optimization-reference
- **Evidence:** documented behaviour. The real gain is no background upload traffic.
- **Compatibility:** Store, Xbox and Game Pass downloads keep working. Do **not** use `100` (Bypass): Microsoft says it's deprecated and "can cause some content to fail to download". Do not disable the DoSvc service (privacy.sexy: "breaks Microsoft Store downloads").
- **Verdict: ADD** (Basic).

### 2. Device power saving off for all devices (USB hubs, HID, NIC)
- Command: `Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable | % { $_.Enable = $false; Set-CimInstance -InputObject $_ }` (record the previous `Enable` per `InstanceName` for undo)
- **What:** clears "Allow the computer to turn off this device to save power". This prevents USB and NIC idle power-downs that cause input dropouts and reconnect hitches.
- **Sources:** PC-Tuning §11.37; Atlas PowerSaving toggle (`Set-AtlasDevicePowerSaving`, power-saving-policy.md); djdallmann POSTINSTALL step 1 (NIC); Sophia `NetworkAdaptersSavePower`.
- **Evidence:** functional. It prevents device D-state transitions. Atlas notes the setting resets when a device is re-plugged or its driver reinstalled. PC-Tuning suggests re-running it at startup.
- **Compatibility:** none for the constraints. The Xbox wireless adapter or controller stays awake.
- **Verdict: ADD** (Performance). Consider re-applying from the existing `\LexOS\` task.

### 3. Power-plan additions (into `power-plan`)
Add these `/setacvalueindex` entries to the Lex plan (AC values):
| Setting | Subgroup GUID | Setting GUID | AC |
|---|---|---|---|
| Processor Energy Performance Preference (P-cores) | `54533251-82be-4824-96c1-47b60b740d00` | `36687f9e-e3a5-4dbf-b1dc-15eb381c6863` (PERFEPP) | `0` |
| EPP, E-cores (hybrid) | same | `36687f9e-e3a5-4dbf-b1dc-15eb381c6864` (PERFEPP1) | `0` |
| Allow Throttle States | same | `3b04d4fd-1cc7-4f23-ab1c-d1337819c4bb` | `0` |
| USB 3 Link Power Management | `2a737441-1930-4402-8d77-b2bebba308a3` | `d4e98f31-5ffe-4ce1-be31-1b38b384c009` | `0` (off) |
| NVMe NOPPME | `0012ee47-9041-4b5d-9b77-535fba8b1442` | `fc7372b6-ab2d-43ee-8797-15e9841f2cca` | `0` |
- **Sources:** Duckleeng `generate-power-plan.bat` (USB3 LPM, PERFEPP/PERFEPP1=0, THROTTLING=0, VIDEOIDLE=0); Atlas `Power.ps1` and power-saving-policy.md (NOPPME, Throttle States, display never); djdallmann POSTINSTALL (Ultimate plan; CPMINCORES and CPMINCORES1).
- **Evidence:** EPP 0 tells HWP/CPPC to favour maximum frequency (documented power-plan semantics). USB3 LPM U1/U2 exit latency is a known input-jitter source on xHCI. Atlas's 2026 rework keeps every other processor value at Balanced, on purpose, so that AMD and Intel driver tuning survives. Lex's X3D condition already matches that thinking.
- **Compatibility:** none. Desktop-only wording; the existing laptop/X3D skips apply. Verify the GUIDs with `powercfg /qh` on the target build. PERFEPP1 only exists on hybrid CPUs, so ignore it when missing.
- Also: if `cpu-idle-off`'s core parking stays, add CPMINCORES1 (`0cc5b647-c1df-4637-891a-dec35c318584`) = 100 so E-cores aren't parked on hybrid Intel (djdallmann step 14).
- **Verdict: ADD** (in Basic `power-plan`, except CPMINCORES1, which belongs to Extreme).

### 4. Fault Tolerant Heap off
- `HKLM\SOFTWARE\Microsoft\FTH` `Enabled` = `0` (DWORD), then `rundll32.exe fthsvc.dll,FthSysprepSpecialize` to clear the list of already-shimmed apps
- **What:** FTH silently applies heap mitigations to any app that crashed a few times. A game that crashed during a driver update can stay slowed permanently.
- **Sources:** PC-Tuning ("can lead to issues", MAK link); Atlas `disable-fth.psd1` (runs both); Microsoft FTH doc (documents both the key and the reset command). https://learn.microsoft.com/en-us/windows/win32/win7appqual/fault-tolerant-heap
- **Evidence:** documented mechanism. The perf hit only happens on affected apps, but there it is real.
- **Compatibility:** none known for anti-cheats.
- **Verdict: ADD** (Performance).

### 5. Optimizations for windowed games (flip-model upgrade for DX10/11)
- `HKCU\Software\Microsoft\DirectX\UserGpuPreferences` `DirectXUserGlobalSettings` = append `SwapEffectUpgradeEnable=1;` (REG_SZ). Merge with the existing string, which may already hold `VRROptimizeEnable=…;AutoHDREnable=…;`. Don't overwrite it.
- **What:** moves windowed and borderless DX10/11 games from blt to flip model. That cuts present latency and enables VRR and Auto HDR in borderless. Valorant, CS2 (DX11), Fortnite (DX11 mode), Apex, PUBG and R6 (DX11) commonly run borderless.
- **Sources:** Microsoft support "reduced frame latency … enables Auto HDR and VRR" https://support.microsoft.com/en-us/topic/3f006843-2c7e-4ed0-9a5e-f9389e535952; DirectX blog: "Flip model generally lowers latency"; apps with known issues are disabled by default. https://devblogs.microsoft.com/directx/updates-in-graphics-and-gaming/
- **Evidence:** first-party, a documented latency reduction.
- **Compatibility:** Microsoft keeps a per-app block list. No anti-cheat interaction (OS presentation path). It complements `fso-off`, which only affects exclusive fullscreen.
- **Verdict: ADD** (Basic).

### 6. Defender exclusions for shader caches (extend `defender-game-exclusions`)
- `Add-MpPreference -ExclusionPath` for `%LOCALAPPDATA%\NVIDIA\DXCache`, `%LOCALAPPDATA%\NVIDIA\GLCache`, `%LOCALAPPDATA%\AMD\DxCache`, `%LOCALAPPDATA%\AMD\DxcCache`, `%LOCALAPPDATA%\AMD\DX9Cache`, `%LOCALAPPDATA%\AMD\OglCache`. My addition, not in the sources: `%LOCALAPPDATA%\D3DSCache` (the DX12 shader cache).
- **What:** shader-cache files are written and read during gameplay and on first map loads. Scanning them adds hitching.
- **Sources:** djdallmann POSTINSTALL step 4 (exact list, plus Microsoft's recommended SoftwareDistribution and EDB exclusions). https://raw.githubusercontent.com/djdallmann/GamingPCSetup/master/CONTENT/DOCS/POSTINSTALL/README.md
- **Evidence:** reasoned, not benchmarked. The cost is near zero.
- **Compatibility:** none. Only add paths that exist.
- **Verdict: ADD** (Performance, same Condition as the existing tweak).

### 7. Block driver companion-app and metadata auto-install (strengthen `wu-no-drivers`)
- `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching` `SearchOrderConfig` = `0` (DWORD)
- `HKLM\SOFTWARE\Policies\Microsoft\Windows\Device Metadata` `PreventDeviceMetadataFromNetwork` = `1` (DWORD). Also the non-policy `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Device Metadata` `PreventDeviceMetadataFromNetwork` = `1`.
- **What:** stops Windows pulling Razer Synapse, Logitech or OEM "companion" apps and installers when a device is plugged in. These apps then run in the background.
- **Sources:** PC-Tuning registry-opts ("disable driver installation via windows update" set); djdallmann POSTINSTALL step 16; winutil `WPFTweaksPreventDeviceMetadataFromNetwork` and `WPFTweaksRazerBlock`.
- **Compatibility:** none. Inbox drivers (Xbox controller and others) still install. Skip `DisableCoInstallers=1` (djdallmann says it can break printer and audio device setup).
- **Verdict: ADD** (Performance, merged into `wu-no-drivers`).

### 8. Consumer-features and cloud-content policies (strengthen `ads-off`)
- `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent`: `DisableWindowsConsumerFeatures`=1, `DisableCloudOptimizedContent`=1, `DisableConsumerAccountStateContent`=1, `DisableSoftLanding`=1 (all DWORD)
- `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`: `ContentDeliveryAllowed`=0, `PreInstalledAppsEnabled`=0, `PreInstalledAppsEverEnabled`=0, `OemPreInstalledAppsEnabled`=0, `FeatureManagementEnabled`=0, `SubscribedContentEnabled`=0, `SubscribedContent-310093Enabled`=0, `SubscribedContent-338387Enabled`=0, `SubscribedContent-338393Enabled`=0
- `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Orchestrator\UScheduler\DevHomeUpdate` `workCompleted`=1 (DWORD). This stops Dev Home, which Lex removes, from being reinstalled. Do **not** add OutlookUpdate, because Lex keeps Outlook.
- **What:** stops promoted apps and games (Candy Crush and similar) being re-provisioned after `debloat`, along with taskbar cloud pins.
- **Sources:** winutil `WPFTweaksConsumerFeatures`; Atlas `config-content-delivery.psd1`; tiny11maker.ps1 (all of the above, including UScheduler); PC-Tuning "disable cloud content"; privacyguides group policies.
- **Compatibility:** Store and Xbox are unaffected. The consumer-features policy is honoured on Pro and above; on Home the CDM HKCU values do the job.
- **Verdict: ADD** (Basic).

### 9. Edge startup boost and background mode off
- `HKLM\SOFTWARE\Policies\Microsoft\Edge` `StartupBoostEnabled` = `0`, `BackgroundModeEnabled` = `0` (DWORD)
- **What:** Microsoft: startup boost "Allows Microsoft Edge processes to start at OS sign-in and restart in background after the last browser window is closed". Disabling it removes idle msedge processes.
- **Sources:** Microsoft Edge policy doc https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/startupboostenabled; LeDragoX Optimize-Performance.ps1; PC-Tuning (disable startup boost and background extensions).
- **Compatibility:** WebView2 (used by the Xbox app, Riot Client and others) is a separate runtime and is unaffected.
- **Verdict: ADD** (Basic).

### 10. Automatic Maintenance can't wake the PC (keep maintenance itself)
- `HKLM\SOFTWARE\Policies\Microsoft\Windows\Task Scheduler\Maintenance` `WakeUp` = `0` (DWORD)
- **Sources:** Atlas `config-automatic-maintenance.psd1`: "Maintenance itself stays on, because it runs drive optimisation (defragmentation and TRIM)". PC-Tuning and ReviOS instead set `MaintenanceDisabled=1`, which kills TRIM; djdallmann wants TRIM to run daily.
- **Verdict: ADD** WakeUp=0 (Basic). **SKIP** `MaintenanceDisabled=1`.

### 11. More telemetry and diagnostic scheduled tasks (extend `tasks-trim`)
- `\Microsoft\Windows\Application Experience\StartupAppTask` (privacy.sexy "strict": Microsoft's VDI guide suggests disabling it; Sophia)
- `\Microsoft\Windows\Application Experience\SdbinstMergeDbTask` (privacy.sexy)
- `\Microsoft\Windows\Flighting\FeatureConfig\UsageDataReporting`, plus delete the value `HKLM\SYSTEM\CurrentControlSet\Control\Ubpm\CriticalMaintenance_UsageDataReporting` (Atlas `disable-scheduled-tasks.psd1`)
- `\Microsoft\Windows\Power Efficiency Diagnostics\AnalyzeSystem` (Atlas `disable-sleep-study.psd1`)
- NVIDIA telemetry tasks `\NvTmRep_*` and `\NvTmMon_*` (privacy.sexy "standard"), when present
- **Compatibility:** none. Keep the Defrag, WU, Xbox (`\Microsoft\XblGameSave\*`) and `\Microsoft\Windows\WindowsUpdate\*` tasks.
- **Verdict: ADD** (Performance).

### 12. Error reporting and diagnostic logs via policy (extend `telemetry-min`)
- `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting` `Disabled` = 1
- `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection` `LimitDiagnosticLogCollection` = 1, `LimitDumpCollection` = 1, `DisableTelemetryOptInChangeNotification` = 1
- `HKLM\SYSTEM\CurrentControlSet\Control\WMI\Autologger\Diagtrack-Listener` `Start` = 0 (ReviOS)
- `HKLM\SYSTEM\CurrentControlSet\Control\Diagnostics\Performance` `DisableDiagnosticTracing` = 1 (Atlas)
- **Why:** Atlas uses the documented WER *policy* rather than a service change ("Service guidance says not to disable Windows Error Reporting"). Microsoft notes `AllowTelemetry=0` is "only available on Windows Server, Windows Enterprise, and Windows Education". On Home and Pro, Lex's value acts as 1 (Required), so the Limit* policies are what actually reduce collection on consumer editions. https://learn.microsoft.com/en-us/windows/privacy/configure-windows-diagnostic-data-in-your-organization
- **Sources:** PC-Tuning registry-opts (WER, telemetry), ReviOS telemetry.yml, Atlas services-startup-policy.md and disable-diagnostic-tracing, privacyguides.
- **Verdict: ADD** (Basic). Low perf value, zero risk.

### 13. Sticky Keys hotkey prompt off
- `HKCU\Control Panel\Accessibility\StickyKeys` `Flags` = `506` (REG_SZ)
- **What:** pressing Shift 5 times (crouch or walk spam) pops the Sticky Keys dialog and alt-tabs out of fullscreen games.
- **Sources:** PC-Tuning ("severely intrusive in applications that utilize the Shift key … such as games"), Win11Debloat `Disable_Sticky_Keys_Shortcut.reg`, Sophia `StickyShift`, winutil `WPFToggleStickyKeys`.
- **Verdict: ADD** (Basic).

### 14. More NIC power properties (extend `nic-latency`)
- Add the keywords `DMACoalescing`, `SipsEnabled` (Intel System Idle Power Saver), `ReduceSpeedOnPowerDown`, `AutoDisableGigabit`, `ApCompatMode`, each = `0`. Also consider `*SelectiveSuspend`=0 and `ULPMode`=0 where present.
- **Sources:** Atlas `Atlas.Network/Domain/Defaults.ps1` (exact managed set) and power-saving-policy.md; PC-Tuning §11.36 ("disable any power-saving features").
- **Evidence:** these are idle power-down features that add wake latency. DMA coalescing explicitly batches DMA. Atlas: "for steadier latency".
- **Verdict: ADD** (Performance). Lex already restarts the adapter.

### 15. Timer resolution micro-adjust: LexTimer should not hard-code 5000
- Change LexTimer's argument from `5000` to a calibrated value, roughly 5040–5070 (100 ns units). Better: have LexTimer try 5000..5100 at startup, measure `Sleep(1)` deltas with QueryPerformanceCounter under load, and pick the lowest-delta value.
- **Evidence (measured):** PC-Tuning research: at 0.5000 ms, `Sleep(1)` slept about 1.495 ms (delta 0.495). At 0.5068 ms it slept about 1.012 ms (delta 0.012). That is about 40x more precise for sleep-based frame limiters. https://raw.githubusercontent.com/valleyofdoom/PC-Tuning/main/docs/research.md; the tool and benchmark script are in https://github.com/valleyofdoom/TimerResolution/blob/main/README.md. djdallmann also confirms micro-increments are possible but "isn't always consistent".
- **Compatibility:** none (same API Lex already uses; nothing touches game processes).
- **Verdict: ADD** (Extreme, alongside timer-global).

### Other ADD items (lower priority)
- **Windows AI Fabric service to Manual:** `HKLM\SYSTEM\CurrentControlSet\Services\WSAIFabricSvc` `Start` = `3` (Win11Debloat `Disable_AI_Service_Auto_Start.reg`). This is a 24H2+ AI service that auto-starts. **ADD** (Performance).
- **WPBT off:** `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager` `DisableWpbtExecution` = `1` (DWORD). This stops firmware-injected OEM installers (Armoury Crate, Lenovo and similar) from reinstalling background bloat. Sources: ReviOS fixes.yml, winutil `WPFTweaksWPBT`, Atlas `qol/system/disable-wpbt`. **ADD** (Performance). No anti-cheat interaction is known.
- **PCA via policy (complements `services-trim`):** `HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat` `DisablePCA`=1, `DisableInventory`=1, `AITEnable`=0, `DisableUAR`=1 (Atlas `disable-pca.psd1`; privacy.sexy "Inventory Collector … standard"). **ADD**. Do **not** set `DisableEngine=1`; see the RISKY section.
- **SleepStudy off (desktops):** `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power` `SleepStudyDisabled` = 1 (Duckleeng), or `wevtutil set-log Microsoft-Windows-SleepStudy/Diagnostic /e:false` (Atlas). **ADD** (Performance; skip on laptops with Modern Standby).
- **DSCP 46 QoS for games:** `New-NetQosPolicy -Name "LexOS <game>" -AppPathNameMatchCondition "<exe>" -DSCPAction 46 -NetworkProfile All`, plus `HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\QoS` `Do not use NLA` = `"1"` (REG_SZ) so it works outside a domain. Source: PC-Tuning §11.42.7 (Microsoft-recommended key, with a verification method in research.md). It only helps if the router honours DSCP, and it is harmless otherwise. **ADD** (Performance; reuse the `game-priority` exe list).
- **Audio ducking off:** `HKCU\Software\Microsoft\Multimedia\Audio` `UserDuckingPreference` = `3` (DWORD), meaning Communications "Do nothing". Without it Windows lowers game audio when Discord or party chat opens a comms stream. Source: PC-Tuning §11.35 (ReviOS has an `enable-audio-communications-do-nothing.yml` task too, not opened). **ADD** (Basic).
- **NetBIOS over TCP/IP off per interface:** `HKLM\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces\Tcpip_*` `NetbiosOptions` = `2`. Sources: PC-Tuning §11.34, djdallmann POSTINSTALL, Atlas File Sharing toggle (Microsoft's documented per-interface control). It closes ports 137–139 and removes the listening service. The gain is negligible; it is mostly security. It breaks legacy LAN name browsing. **ADD (optional)**.

---

## Part C: RISKY (real effect, but conditional or can hit a constraint)

| Item | Path / command | Why risky | Sources |
|---|---|---|---|
| Disable MPO | `HKLM\SOFTWARE\Microsoft\Windows\Dwm` `OverlayTestMode`=5 (and `HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers` `DisableOverlays`=1 for "full") | It fixes flicker or stutter on some NVIDIA multi-monitor setups and lets you leave Independent Flip, but MPO lowers power and latency when it works. Offer it as a troubleshooting toggle only. | PC-Tuning §11.42.4, winutil `WPFMultiplaneOverlay`, NVIDIA KB 5157 |
| DwmEnableMMCSS | Call `DwmEnableMMCSS(TRUE)` from the persistent LexTimer process | Boosts DWM and CSRSS (input) threads into the MMCSS priority range. On 24H2, Duckleeng found AutoBoost then lifts GUI and game threads to priority 21 (real-time range) during mouse movement. The effect is unclear, so benchmark it. | Duckleeng README and AutoBoost research, djdallmann WINSERVICES, Microsoft DwmEnableMMCSS doc |
| `AppCompat DisableEngine=1` | Policies\...\AppCompat | Disables all shims, which older games and some launchers rely on. | Atlas disable-pca |
| ReservedCpuSets | `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel` `ReservedCpuSets` (REG_BINARY bitmask) | Can degrade performance badly if the game uses the reserved cores. Needs per-PC benchmarking. | PC-Tuning §11.45, ReservedCpuSets README, Microsoft soft-real-time doc |
| RSS base CPU / queues | NIC class key `*RSSProfile`=4, `*RssBaseProcNumber`, `*NumRssQueues` (REG_SZ) | Needs MSI-X, depends on the driver, and is buggy on Realtek. Game traffic uses at most 2 queues. | PC-Tuning research.md, Duckleeng RSS |
| Memory compression off | `Disable-MMAgent -MemoryCompression` | Benchmark-dependent; raises paging on low-RAM PCs. | PC-Tuning §11.33 |
| Game Bar PresenceWriter off | `HKLM\SOFTWARE\Microsoft\WindowsRuntime\ActivatableClassId\Windows.Gaming.GameBar.PresenceServer.Internal.PresenceWriter` `ActivationType`=0 | PC-Tuning says Game Bar still works, but Xbox "now playing" presence for friends and party is likely lost. That touches the Xbox constraint. | PC-Tuning registry-opts, Atlas FSOGameBar |
| Disable the `dam` driver / `GpuEnergyDrv` | Services Start=4 | ReviOS does this. Atlas: "No Microsoft documentation supports Start=4". `dam` matters on Modern Standby laptops. | ReviOS services.yml, Atlas services-startup-policy.md |
| PnP devices: HPET, System Timer, CMOS/RTC, Composite Bus Enumerator, Intel ME, SMBus | `Disable-PnpDevice` | Atlas disables these. Composite Bus Enumerator is used by some wireless and Xbox devices, and RTC/ME have firmware dependencies. Lex's `devices-off` list (KDNIC, RDPBUS, NdisVirtualBus, speaker) is the safer subset. | Atlas disable-pnp.ps1, PC-Tuning §11.36/11.38 |

---

## Part D: SKIP (breaks a constraint, placebo, or no gain)

| Item | Sources doing it | Why skip |
|---|---|---|
| Remove Xbox apps, Gaming Services, XboxIdentityProvider | tiny11builder | Breaks Game Pass, sign-in and party. privacy.sexy sets `recommend: null` ("Breaks Xbox gaming"). |
| `AllowGameDVR=0` policy, `ms-gamebar` protocol hijack, `UseNexusForGameBarEnabled=0`, removing the Game Bar overlay package | Win11Debloat, Atlas FSOGameBar/disable-game-bar, PC-Tuning | Breaks Game Bar (a constraint). Lex's per-user DVR-off is enough. |
| Teredo off / `DisabledComponents` (IPv6) | winutil `WPFTweaksTeredo`, `WPFTweaksDisableIPv6` | Xbox party chat and Xbox networking NAT rely on Teredo and IPv6. |
| Store auto-updates off (`AutoDownload=2/4`) | PC-Tuning, Atlas, ReviOS | Gaming Services, Xbox app and anti-cheat-dependent Store titles must stay updated. |
| Windows Update off / WUServer=" " | PC-Tuning, djdallmann, Microsoft soft-RT doc | Lex already excludes it correctly (Store, Game Pass and anti-cheat updates). |
| `DoSvc` disabled / DODownloadMode=100 | privacy.sexy, Microsoft DO doc | Breaks Store downloads; use mode 0 (ADD #1). |
| `wlidsvc` disabled | privacy.sexy ("breaks Microsoft Store and Microsoft Account sign-in") | Constraint. |
| System-wide process mitigations off (CFG, DEP, SEHOP) | Atlas Mitigations toggle, PC-Tuning §11.6 | ReviOS has to re-enable CFG for `vgc.exe` to keep Valorant working (fixes.yml), so system-wide CFG off breaks Vanguard. |
| Vulnerable Driver Blocklist off + RWEverything XHCI IMOD | PC-Tuning §11.39, BoringBoredom, djdallmann | PC-Tuning: "some in-game anticheats do not adhere to disabling the blocklist". RWEverything loads a raw-memory kernel driver that anti-cheats block. |
| Event trace sessions / Autologger deletion, mass service disable (service-list-builder) | Duckleeng | Breaks the Event Log and many services; Duckleeng says to do it only while gaming. |
| `MaintenanceDisabled=1` | PC-Tuning, ReviOS | Stops TRIM (see ADD #10). |
| `TcpAckFrequency=1` / Nagle | Duckleeng (says it's TCP-only), optimizer | Games use UDP. Lex already documents this. |
| `NonBestEffortLimit=0` (Psched) | optimizer, LeDragoX | Placebo: there is no 20% QoS reservation unless a QoS policy exists. |
| `SystemResponsiveness` 0 or 1, MMCSS `AlwaysOn`, `NoLazyMode` | optimizer, LeDragoX | Microsoft: values below 10 are clamped to 20. AlwaysOn doesn't exist. NoLazyMode only changes MMCSS idle-sleep cycles and is unproven (djdallmann). |
| Kernel "IoQueueWorkItem/ExQueueWorkItem/BufferSize/MaximumSharedReadyQueueSize/XMMIZeroingEnable…" | AlchemyTweaks | These are kernel function names, not registry settings. Placebo. The same repo's own folder says "Max Pending Interrupts: 99% doesn't exist". |
| IFEO lower priority for lsass/sihost/fontdrvhost/ctfmon, IFEO `Debugger=taskkill` for CompatTelRunner, DeviceCensus and others | ReviOS ifeo.yml | Lowering lsass priority is risky. Debugger hijacks look like tampering and may confuse anti-cheat heuristics. The tasks route (tasks-trim) is cleaner. |
| `DisableCoInstallers=1` | djdallmann, winutil RazerBlock | djdallmann: can break printers and audio devices. Use ADD #7 instead. |
| Reserved storage off, Storage Sense, startup delay, AutoEndTasks/HungAppTimeout | Atlas, winutil, optimizer, Sophia | Disk or QoL only; AutoEndTasks can lose unsaved work. No gaming effect. |
| BootExecute autochk skip, `bootmenupolicy legacy`, UTC RTC | ReviOS, Atlas | Not gaming-related; skipping disk checks risks corruption. |
| `RawMouseThrottleDuration` lower | PC-Tuning §11.52 | Only affects *background* raw-input listeners. Microsoft added the throttle to *fix* game stutter from background listeners at 1 kHz or more. Lowering it reverts that fix. |
| Intel TSX enable | ReviOS kernel.yml | Database workloads only; security-disabled by default. |

---

## Part E: cross-cutting observations
1. The most evidence-based projects (PC-Tuning, djdallmann, the 2026 Atlas rework) have **moved away** from blanket "max performance" changes. Atlas now builds its plan from **Balanced** with three AC changes, keeps processor values for AMD and Intel driver tuning, and refuses idle-disable on SMT CPUs. It also leaves services at their defaults unless a documented policy exists, and protects Xbox services from svchost grouping. Lex should mirror that: condition every Extreme tweak on CPU topology and installed anti-cheat.
2. **Anti-cheat requirements tightened in 2025–26:** Vanguard (HVCI/VBS/IOMMU, and an on-demand mode that needs Windows 11 25H2 with the full security stack) and FACEIT (TPM and Secure Boot mandatory; VBS/IOMMU rolling out; Windows 11 from Oct 2026). Lex's Security trade-off tweaks are now on a collision course with two of the eight constraint games. They need install-detection guards (A5/A6) rather than only a confirmation screen.
3. Lex's compatibility module (`Compat.ps1`) already checks Secure Boot, TPM, test signing, debug and DEP. Add checks for VBS running (`Win32_DeviceGuard.VirtualizationBasedSecurityStatus -eq 2`), HVCI, `hypervisorlaunchtype`, Teredo state and svchost grouping of Xbl* services, so regressions from A4/A5 are visible.
