# Audit D: registry values that popular packs recommend and Lex OS lacks

Date: 2026-11-30. Sources: `D-sources.txt` (78 opened and used, plus 11 failed or not counted). `[n]` refers to its numbered list.

## How this list was built

- **Packs read in full (git clone and ripgrep for about 150 value names):**
  - winutil: current version plus the 24.06.11 snapshot.
  - hellzerg optimizer.
  - Atlas (2026-11-28) and ReviOS (2026-11-23).
  - Sophia Script, Win11Debloat and privacy.sexy.
  - PC-Tuning, djdallmann GamingPCSetup and Duckleeng.
  - FR33THY's guide (Couwthy copy), Ancel's Performance Batch, QuickBoost, QuakedK Oneclick, AlchemyTweaks, LeDragoX and HoneCtrl.
  - HoneCtrl's repo now ships only config files; its batch script is no longer in the tree.
- **Text guides:** MakeTechEasier, MakeUseOf, Tier1Settings, TweakHound and TechRadar.
- **Measured by:** each value's frequency across those packs, then Lex's `inventory.json` and `src/*.ps1`.
- **Values already decided in round 1 or 2:** marked "Prior: …". They were not re-researched, only re-checked against the current packs.

### What changed in the packs

The packs with the most evidence have dropped the classic "FPS registry" values.

- **winutil:** shipped SystemResponsiveness=0, NTI=0xFFFFFFFF, MenuShowDelay=1, AutoEndTasks, ClearPageFileAtShutdown and IRPStackSize as late as 24.06 [2]. The 2026 tweaks.json has none of them [1].
- **Atlas:** its 2026 performance set is only six items: SR 10, FTH off, SleepStudy off, NTFS tweaks, svchost split and W32PS [35].
- **PC-Tuning:** its registry options contain none of these values [43].
- **FR33THY's guide (successor copy):** now writes the *defaults*: NTI 10, SR 10 and W32PS 2 [30].
- **Where the values live on now:** the "ultimate FPS" batch packs (Ancel, QuickBoost, Oneclick) and copy-paste articles [31][32][65][66].

Risk columns use these abbreviations:

- **AC:** anti-cheat (Vanguard, FACEIT, EAC, BattlEye).
- **Store/Xbox:** Microsoft Store, the Xbox app and Game Bar.

## Table

| # | Setting (path\name = value) | What it actually does | Recommended by | Debunked by / tests | Risk | Verdict | Sources |
|---|---|---|---|---|---|---|---|
| 1 | `HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl\Win32PrioritySeparation` = 0x2A (42) "FPS" | Short, **fixed** quantum of 18/18. It removes the foreground quantum stretch; the foreground priority boost remains. Applies live. | Oneclick ("FPS", default) [33]; MakeTechEasier (fallback) [65] | No frametime test found for any variant. Microsoft table [27]. PC-Tuning: the quantum table changed in 24H2 and values above 0x3F are masked [44]. Oneclick itself says "results will vary". | Low (live, reversible). AC: none | **SKIP** (placebo/unmeasured) | [27][33][44][65] |
| 2 | `…\PriorityControl\Win32PrioritySeparation` = 0x24 (36) "latency" | Short, fixed 6/6. More context switches, no foreground stretch. | Oneclick "recommended" [33]; AlchemyTweaks "recommended" [34] | Same as #1: no published data, and AlchemyTweaks' "test" is a video with no numbers. | Low | **SKIP** (placebo/unmeasured) | [27][33][34][44] |
| 3 | W32PS other variants: 0x16 / 0x1A / 0x28 / 0x14 / 0x18 | 0x16 = 36/6 variable; 0x18–0x1A = long fixed 36/36 (the "Background services" setting); 0x28 = 18/18 | Oneclick 0x1A "balanced" [33]; forum lore | Microsoft: only 7 functionally unique settings exist [27]. Round 1 already dropped 0x26 because it is the default (2). | Low; 0x18/0x1A favour background work | **SKIP** (placebo) | [27][33] |
| 4 | `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\SystemResponsiveness` = 0 (or 1) | Microsoft: values **below 10 are clamped to 20** | winutil 24.06 [2]; optimizer =1 [4]; MakeTechEasier "0 if you don't multitask" [65] | Microsoft MMCSS doc [54]; Tier1Settings "no measurable effect" [64]; Prior: round 1 §A2 | Worse than Lex's 10 | **SKIP** (Prior: harmful, Lex keeps 10) | [2][4][54][64] |
| 5 | `…\SystemProfile\NetworkThrottlingIndex` = 0xFFFFFFFF | Disables NDIS receive throttling for multimedia | winutil 24.06, optimizer, Ancel, MakeTechEasier, MakeUseOf [2][4][31][65][66] | Prior: round 1 §A1 (djdallmann xperf: higher NDIS DPC latency). FR33THY copy and QuickBoost now set 10 [30][32]. | Higher DPC latency | **SKIP** (Prior: harmful) | [2][30][32][65] |
| 6 | `…\SystemProfile\Tasks\Games`: GPU Priority=8 (QuickBoost 18), Priority=6, Scheduling Category=High, SFIO Priority=High | Microsoft: GPU Priority "not yet used", SFIO "not used", and High category treats Priority as 2. No game registers with the Games task. | optimizer [4], QuickBoost [32], Ancel [31], MakeTechEasier [65], MakeUseOf [66] | Microsoft doc [54]; djdallmann ETW [47]; Prior: round 1 §A2 | None (placebo) | **SKIP** (Prior: placebo) | [4][47][54] |
| 7 | `…\SystemProfile\NoLazyMode` = 1 | Real mmcss.sys value; removes the MMCSS idle-detection states | optimizer, QuickBoost, Ancel [4][31][32] | djdallmann: real but "no conclusive evidence or measurement" [47]; Prior: round 1 | More CPU wakeups | **SKIP** (Prior) | [47] |
| 8 | `…\SystemProfile\AlwaysOn` = 1 | Existed in Windows 7/8 only; **absent in Windows 10+** | optimizer [4], AlchemyTweaks [20] | djdallmann [47]; Prior: round 1 | None (does nothing) | **SKIP** (Prior: legacy) | [4][47] |
| 9 | `…\SystemProfile\LazyModeTimeout` (e.g. 10000) | Hidden mmcss timer (default 100 ms) | AlchemyTweaks (3 presets) [20] | djdallmann: unmeasured [47] | Low | **SKIP** (placebo/unmeasured) | [20][47] |
| 10 | `…\SystemProfile\Tasks\Low Latency` task (optimizer: Priority 8, Medium, SFIO High) | Creates a **custom task**. Only threads that call `AvSetMmThreadCharacteristics("Low Latency")` would use it, and nothing does. | optimizer [4] | Microsoft: tasks apply only to threads that join them [54] | None | **SKIP** (placebo) | [4][54] |
| 11 | `…\Tasks\<task>\Clock Rate` changed | Microsoft: the guarantee was removed in Windows 7 | forum packs | djdallmann: no effect, and out-of-range values **stop the task working** (the "felt difference") [47] | Breaks audio MMCSS if wrong | **SKIP** (placebo/harmful) | [47][54] |
| 12 | `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\LargeSystemCache` = 1 | Lets the file-cache working set grow to almost all RAM. This is the server ("programs vs system cache") setting; the client default is 0 and the GUI was removed in Vista. | Ancel [31], QuickBoost [32] | TechRadar quoting Microsoft: "not designed for everyday desktop use" [25]. TweakHound: driver, storage and app problems [48]. Microsoft AskPerf: an oversized cache **starves process working sets** and causes hangs [49]. Atlas and PC-Tuning do not set it [35][43]. | Stutter or paging under memory pressure; stability | **SKIP** (harmful) | [25][48][49][50][51] |
| 13 | `…\Memory Management\DisablePagingExecutive` = 1 | Keeps kernel and driver pageable code resident. Microsoft frames it as a debugging aid that "depends on applications". | Ancel, QuickBoost [31][32]; MakeTechEasier ("reduces DPC latency") [65] | No modern measurement anywhere. TweakHound: "does nothing except in extreme cases" [48]. The claim that it lowers DPC latency has no mechanism: DPC code is nonpaged anyway. | Low (small RAM cost) | **SKIP** (placebo) | [26][48][52][65] |
| 14 | `…\Memory Management\ClearPageFileAtShutdown` = 0 | 0 is **already the default**; 1 wipes the page file and adds minutes to shutdown | winutil 24.06 [2] | Microsoft policy doc: client default Disabled [53] | None (no-op) | **SKIP** (no-op) | [2][53] |
| 15 | `…\Memory Management\DisablePagingCombining` = 1 | Turns off memory page combining (deduplication of identical pages) | QuickBoost [32] | No benchmark. Atlas and PC-Tuning do not set it. Round 1 rated memory compression off RISKY for the same RAM trade-off. | More RAM use | **SKIP** (placebo/unmeasured) | [32][35][43] |
| 16 | `…\PrefetchParameters\EnablePrefetcher` = 0, `EnableSuperfetch` = 0 | Disables prefetching | optimizer [4], QuickBoost [32] | TweakHound: hurts [48]. PC-Tuning: only without an HDD. Prior: round 2 B (SKIP). Lex already handles SysMain in Extreme. | Slower app launch | **SKIP** (Prior) | [4][32][48] |
| 17 | `…\Memory Management\MoveImages` = 0 | Pre-Windows 8 system-wide ASLR switch; Windows 8+ uses `kernel\MitigationOptions` | Ancel [31] | Microsoft: "no legitimate way to disable ASLR… no one should try" [61] | Security loss; tampering-looking state for AC | **SKIP** (harmful/legacy) | [31][61] |
| 18 | `…\Memory Management\EnableCfg` = 0 | System-wide Control Flow Guard off | Ancel [31] | Prior: round 1 Part D (ReviOS must re-enable CFG for vgc.exe, so Vanguard breaks) | **Breaks Vanguard** | **SKIP** (Prior: harmful) | [31] |
| 19 | `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\HeapDeCommitFreeBlockThreshold` | Heap decommit threshold | old ReviOS | ReviOS now **rolls it back** to 0 as an "outdated change" [42] | Memory growth | **SKIP** (legacy) | [42] |
| 20 | `…\Memory Management\IoPageLockLimit` / `SecondLevelDataCache` | NT4/XP-era values | XP guides | TweakHound: registry monitoring never saw them read [48] | None | **SKIP** (legacy) | [48] |
| 21 | `…\Session Manager\kernel\DistributeTimers` = 1 | Undocumented; no Microsoft text | Ancel [31], QuickBoost [22], AlchemyTweaks [20] | No measurement. AlchemyTweaks ships the .reg with no data [78]. | Unknown kernel behaviour | **SKIP** (undocumented) | [20][31] |
| 22 | `…\Session Manager\kernel\SerializeTimerExpiration` | Undocumented | Oneclick [17] | none found | Unknown | **SKIP** (undocumented) | [17] |
| 23 | `CoalescingTimerInterval` = 0 written under 7 keys (Session Manager, `\Power`, `\kernel`, `\Executive`, `\ModernSleep`…) | Microsoft documents no registry switch. Coalescing is a **per-timer** API choice (TIMERV_NO_COALESCING). | Ancel [31], QuickBoost [32] | Microsoft API doc [57] and AskPerf [58]: no registry knob | None (does nothing) | **SKIP** (placebo) | [31][57][58] |
| 24 | `…\Session Manager\kernel\ThreadDpcEnable` = 0 | Disables threaded DPCs | AlchemyTweaks [20] | Prior: round 1/round 5 (no numbers; audio risk) | Audio/DPC | **SKIP** (Prior) | [20] |
| 25 | `HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl\IRQ8Priority` = 1 (also IRQ16Priority etc.) | **Not read by Windows.** The string is absent from the binaries and procmon never sees it accessed. It is Win9x/NT lore. | old guides, "FPS .reg" packs | TechRadar: Passmark 756.0 before vs 748.1 after (within noise) [25]. TweakHound: never accessed [48]. | None | **SKIP** (legacy/myth) | [25][48] |
| 26 | `HKLM\SYSTEM\CurrentControlSet\Control\Power\EventProcessorEnabled` = 0, `EnergyEstimationEnabled` = 0 | Undocumented power-event / energy-estimation (SRUM) switches | Ancel [31], Oneclick [17], AlchemyTweaks [20] | No measurement. Energy estimation only feeds SRUM and battery reports. | Possible power-policy side effects | **SKIP** (undocumented) | [17][20][31] |
| 27 | `…\Control\Power\ExitLatency`=1, `ExitLatencyCheckEnabled`=1, `Services\DXGKrnl\MonitorLatencyTolerance`=1, `GraphicsDrivers\Power\MonitorLatencyTolerance`=1 | Undocumented | Ancel [31] | none found | Unknown | **SKIP** (undocumented) | [31] |
| 28 | Core parking `…\PowerSettings\54533251…\0cc5b647…\Attributes` = 0 | **Only unhides** the setting in Power Options (the same as `powercfg -attributes … -ATTRIB_HIDE`). It changes no value. | MakeTechEasier ("disables core parking") [65] | djdallmann describes Attributes as the hide/unhide switch [47] | None (no-op) | **SKIP** (no-op) | [47][65] |
| 29 | PowerThrottling per-process exclusions | Per-app EcoQoS opt-out | guides | Lex already sets the global `PowerThrottlingOff`. Oneclick removed even the global value [75], and Atlas leaves it alone [71]. | n/a | **SKIP** (redundant with Lex) | [71][75] |
| 30 | `HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers\HwSchMode` = 1 (HAGS off) | Disables hardware GPU scheduling | optimizer toggle [4] | Prior: round 2 (Lex keeps HAGS on; DLSS frame generation needs it) | Loses frame generation | **SKIP** (Prior) | [4] |
| 31 | `…\GraphicsDrivers\TdrLevel` = 0 and `TdrDelay` = 0 | TdrLevel 0 = **timeout detection disabled**: a GPU hang freezes the PC instead of the driver resetting | Ancel [31] | Microsoft: "End users shouldn't manipulate these registry keys" [5]. dxgkrnl reads them, so they do take effect [46]. | **Hard freezes** | **SKIP** (harmful) | [5][31][46] |
| 32 | `…\GraphicsDrivers\TdrDelay` = 8–10 | Lets the GPU ignore preemption for longer before a reset | stability "fix" guides | Microsoft: debugging/development only [5]; it masks driver or overclock faults | Longer freezes | **SKIP** (troubleshooting only) | [5] |
| 33 | `…\GraphicsDrivers\Scheduler\EnablePreemption` = 0 (and `GraphicsDrivers\EnablePreemption`, `…\Power\*Preemption*`, `nvlddmkm\DisablePreemption`=1) | Disables GPU scheduler preemption requests. Microsoft lists it as a scheduler **debugging** option. | FR33THY copy [76], QuickBoost [32] | No benchmark. Preemption is what keeps desktop and DWM responsive and TDR recovery working [5]. The Microsoft debugging page returned 404; only its snippet was seen. | Desktop hitches, TDRs | **SKIP** (harmful) | [5][32][76] |
| 34 | `…\GraphicsDrivers\Scheduler\DisableWriteCombining` = 1 / `nvlddmkm\DisableWriteCombining` = 1 | Turns off write-combining, which Microsoft calls an "improved performance" mode for frame-buffer writes | FR33THY copy [76], Ancel [31] | Microsoft doc [62]; forum reports say it is ignored on drivers newer than about 451.48 (Blur Busters blocked, so leads only) | Slower CPU-to-GPU writes | **SKIP** (harmful/ineffective) | [31][62][76] |
| 35 | `…\Class\{4d36e968…}\000X\RMHdcpKeyglobZero` = 1 | **Disables HDCP** on NVIDIA | Ancel [31], AlchemyTweaks [20] | djdallmann: confirmed it works and has no performance claim; driver updates revert it [77] | Breaks Netflix and other protected playback; looks like tampering | **SKIP** (harmful, no FPS) | [31][77] |
| 36 | NVIDIA class values `D3PCLatency`, `F1TransitionLatency`, `RMDeepL1EntryLatencyUsec`, `LOWLATENCY`, `Node3DLowLatency`, `PciLatencyTimerControl` = 1 | Undocumented driver values; djdallmann only shows that the driver *reads* some of them | Ancel [31] | No measurement anywhere | Unknown driver behaviour | **SKIP** (undocumented) | [31][46] |
| 37 | `…\GraphicsDrivers\PlatformSupportMiracast` = 0 | Hides Miracast support | packs (via djdallmann key list) | Read by dxgkrnl [46], but there is no performance mechanism | Breaks wireless display | **SKIP** (placebo) | [46] |
| 38 | `HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR\AllowGameDVR` = 0 | Policy that disables Game Bar recording | winutil 24.06, optimizer, FR33THY, Win11Debloat, privacy.sexy, QuickBoost [2][4][11][24][32][76] | Prior: round 1 Part D (breaks Game Bar; Lex's per-user DVR off is enough) | Store/Xbox: Game Bar | **SKIP** (Prior) | [2][4] |
| 39 | `HKCU\System\GameConfigStore\GameDVR_EFSEFeatureFlags` = 0 | Undocumented FSE flag | winutil 24.06, FR33THY [2][76] | PC-Tuning's FSE recipe does not use it; Lex's `fso-off` is Experimental already | Low | **SKIP** (undocumented) | [2][43][76] |
| 40 | `GraphicsDrivers\DisableOverlays`=1 / `Dwm\OverlayTestMode`=5 | Turns off MPO | FR33THY copy [76], winutil toggle [1] | Prior: rounds 1 and 2 (latency harmful; Lex has OverlayMinFPS=0 instead) | Higher windowed latency | **SKIP** (Prior) | [1][76] |
| 41 | `mouclass\Parameters\MouseDataQueueSize` = 16/20 | Size of the input buffer | Ancel 16, QuickBoost 20 [31][32] | Prior: round 1 §A9 (buffer size only; risk of drops) | Dropped input at 4–8 kHz | **SKIP** (Prior) | [31][32] |
| 42 | `HKCU\Control Panel\Desktop\MenuShowDelay` = "0" | Delay before a **submenu** opens (default 400 ms). UI only, with no effect on games. | Atlas [38], ReviOS [40], optimizer [4], QuickBoost [32], winutil (200) [1] | Microsoft SPI doc confirms scope [6]. No downside beyond submenus opening on mouse-over. | None (AC/Store/stability) | **ADD (Basic, inside `visual-snappy`)**. Label it honestly as "snappier menus, no FPS effect"; 200 is a conservative alternative. | [1][6][38][40] |
| 43 | `HKCU\Control Panel\Mouse\MouseHoverTime` = 10/20/0 | Hover time for `TrackMouseEvent(HOVER_DEFAULT)`: tooltips, taskbar previews, auto-expand | Atlas 20 [39], optimizer 0 [4] | Microsoft SPI doc [6]; no gaming effect | Accidental hovers and previews | **SKIP** (QoL only) | [4][6][39] |
| 44 | `HKCU\Control Panel\Keyboard\KeyboardDelay` = 0 | Key-repeat delay (typing) | winutil Display tweak [1], Ancel [31], Oneclick [17] | Not used by raw-input games; a preference | Accidental repeats in chat | **SKIP** (preference) | [1][31] |
| 45 | `HKCU\Control Panel\Desktop\ForegroundLockTimeout` = 0 | Default 200000 ms. During that window after user input, apps **can't** steal the foreground. 0 removes the lock. | old XP "speed" guides | Microsoft ref [55]; Microsoft Q&A shows confusion and "doesn't work" [56] | **Lets pop-ups steal focus from a fullscreen game** | **SKIP** (harmful) | [55][56] |
| 46 | `HKCU\Control Panel\Desktop\LowLevelHooksTimeout` = 1000 | Timeout for low-level mouse/keyboard hooks. On 1709+ the system **caps it at 1000 anyway**, and a hook that times out is **silently removed**. | ReviOS [40], optimizer [4], LeDragoX [19] | Microsoft LowLevelMouseProc doc [7] | Can silently kill Discord push-to-talk or macro-software hooks; otherwise a no-op | **SKIP** (no-op/harmful) | [4][7][40] |
| 47 | `HKCU\Control Panel\Desktop\AutoEndTasks` = 1 | Kills apps at shutdown without a save prompt | winutil 24.06, optimizer, ReviOS, Oneclick [2][4][40][17] | Atlas **disabled** it: "Closing apps without a prompt can lose unsaved work" [35]. Prior: round 1. | Data loss | **SKIP** (harmful) | [2][35][40] |
| 48 | `HKCU\Control Panel\Desktop\HungAppTimeout` = 1000–2000 | How long a thread can go without pumping messages before Windows calls it "Not Responding" (default 5 s) | Atlas 2000 [36], ReviOS 2000 [40], optimizer 1000 [4] | Microsoft: after the timeout DWM replaces the window with a **ghost "Not Responding"** copy [59][6]. Games that block 2–5 s while loading or compiling shaders get ghosted sooner. | Ghosting and "close program" prompts during loads | **SKIP** (harmful for games) | [4][6][36][59] |
| 49 | `HKCU\Control Panel\Desktop\WaitToKillAppTimeout` = 2000 | Shutdown wait for apps that don't respond (default 20 s) | Atlas [36], ReviOS [40], optimizer [4] | Shutdown speed only; no gaming effect | Launchers or cloud sync cut off at shutdown | **SKIP** (QoL, out of scope) | [36][40] |
| 50 | `HKLM\SYSTEM\CurrentControlSet\Control\WaitToKillServiceTimeout` = 1500–2000 | Shutdown wait for services | ReviOS 1500 [41], optimizer 2000 [4] | Atlas deliberately keeps 5000: "services… get killed mid-flush" [36]. TweakHound: already 5000 on Windows 8+ [48]. | Corruption risk | **SKIP** (harmful) | [36][41][48] |
| 51 | `HKCU\Software\Microsoft\Multimedia\Audio\UserDuckingPreference` = 3 | Communications tab "Do nothing". By default Windows **attenuates other audio by 80%** when a comms stream opens (Discord, party chat). | Atlas [68], ReviOS, PC-Tuning | Microsoft documents the 80% default ducking [67]. Round 1 decided **ADD (Basic)**, but it is **still missing** from `src/`. | None | **ADD (Basic)**: decided in round 1, still not implemented | [67][68] |
| 52 | `HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\{GUID}\TcpAckFrequency`=1, `TCPNoDelay`=1, `TcpDelAckTicks`=0 | Receiver delayed-ACK only. `TCPNoDelay` is **not read by tcpip.sys** at all. | MakeUseOf, MakeTechEasier, Ancel [65][66][31] | Prior: round 2 D 2.6 (UDP games are unaffected). djdallmann procmon shows TcpAckFrequency read per interface but no TCPNoDelay [45]. Ancel writes them to the **Interfaces root key**, where nothing reads them [31]. | None / more ACKs | **SKIP** (Prior: placebo for UDP) | [31][45][65] |
| 53 | `…\Tcpip\Parameters\DisableTaskOffload` = 1 | Disables all TCP/IP offloads (checksum, LSO, RSC) | old guides; djdallmann lists it as a read key | Microsoft: offloads are "usually beneficial" [28]. TechRadar: 0 is already the default [25]. | More CPU per packet | **SKIP** (harmful) | [25][28][45] |
| 54 | `HKLM\SYSTEM\CurrentControlSet\Services\AFD\Parameters\EnableDynamicBacklog`=1 (+ Min/Max/GrowthDelta) | Winsock SYN-flood backlog scheme for Windows 2000/2003 servers | old TCP optimizer packs | Microsoft: "not needed anymore and has been removed" since Vista [63] | None | **SKIP** (legacy) | [63] |
| 55 | `…\Tcpip\Parameters\MaxUserPort`=65534, `TcpTimedWaitDelay`=30 | Ephemeral-port exhaustion tuning for busy servers | Ancel [31] | Microsoft: since Vista the range is already 49152–65535 and is set with netsh [60]. A game client uses a handful of ports. | None | **SKIP** (legacy/server) | [31][60] |
| 56 | `…\Tcpip\Parameters\DefaultTTL` = 64 | IP hop limit (default 128) | Ancel [31] | A TTL only limits hops and does not change latency; no test | None | **SKIP** (placebo) | [31] |
| 57 | `…\Tcpip\Parameters\Tcp1323Opts` = 1 | Window scaling on, timestamps off. This matches the Windows 10/11 default (autotuning plus timestamps disabled). | Ancel [31] | Microsoft autotuning doc [28] | None | **SKIP** (placebo) | [28][31] |
| 58 | `…\Tcpip\ServiceProvider\LocalPriority/HostsPriority/DnsPriority/NetbtPriority` = 4/5/6/7 | Order of name-resolution providers | Ancel [31] | It affects DNS-lookup ordering only, never game packets | None | **SKIP** (placebo) | [31] |
| 59 | `HKLM\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters\IRPStackSize` = 20–30 | **SMB server** IRP stack depth | winutil 24.06 [2], Ancel [31], Oneclick [17] | The value is server-side file sharing; a game client never hits it | None | **SKIP** (placebo) | [2][31] |
| 60 | `…\LanmanWorkstation\Parameters\DisableBandwidthThrottling` = 1 | SMB client throttling over **high-latency** links | Atlas [37] | Microsoft file-server tuning doc [29]. Atlas itself: "little effect on a local network". | None | **SKIP** (out of scope; harmless) | [29][37] |
| 61 | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Psched\NonBestEffortLimit` = 0 | The 20% QoS "reservation" | optimizer [4], LeDragoX [19] | Prior: round 1 and round 2 D 2.8 (myth) | None | **SKIP** (Prior) | [4] |
| 62 | `…\Tcpip\Parameters\TcpWindowSize` / `GlobalMaxTcpWindowSize` | Fixed receive window | old TCP Optimizer presets | Microsoft: "no longer supported, and are ignored" [28]; Prior: round 2 | None | **SKIP** (Prior: legacy) | [28] |
| 63 | `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power\SleepStudyDisabled` = 1 (Atlas now: `wevtutil set-log Microsoft-Windows-SleepStudy/Diagnostic /e:false` plus the AnalyzeSystem task off) | Stops Modern Standby diagnostic logging | Atlas performance set [35][69], Duckleeng | Round 1 decided **ADD (Performance, desktops)**, but it is **still missing**. Atlas switched to the event-log method. | Low; skip on Modern Standby laptops | **ADD (Performance)**: round-1 decision not yet implemented; prefer Atlas's wevtutil method | [35][69] |
| 64 | `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\DisableWpbtExecution` = 1 | Blocks firmware-injected OEM installers (Armoury Crate and similar) that re-add background bloat | winutil Essential [1], ReviOS [72], Atlas | Round 1 decided **ADD (Performance)**, but it is **still missing** | None known for AC/Store | **ADD (Performance)**: round 1, not yet implemented | [1][72] |
| 65 | `HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat`: `DisablePCA`=1, `DisableInventory`=1, `AITEnable`=0, `DisableUAR`=1 (**not** `DisableEngine`) | Program Compatibility Assistant and inventory off (complements Lex's PcaSvc=Manual) | Atlas [70], ReviOS [73], optimizer [4], privacy.sexy [24] | Round 1 decided **ADD**, but it is **still missing**. Atlas warns that DisableEngine breaks old installers. | Low (without DisableEngine) | **ADD (Performance)**: round 1, not yet implemented | [4][70][73] |
| 66 | `HKLM\SYSTEM\CurrentControlSet\Services\WSAIFabricSvc\Start` = 3 | Stops the 24H2+ AI Fabric service auto-starting | Win11Debloat [74]; winutil (Disabled) [1] | Round 1 decided **ADD**, but it is **still missing** | None | **ADD (Performance)**: round 1, not yet implemented | [1][74] |
| 67 | `HKLM\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces\Tcpip_*\NetbiosOptions` = 2 | NetBIOS over TCP/IP off per interface (security; the gain is negligible) | privacy.sexy [24], PC-Tuning, Atlas toggle | Round 1: "ADD (optional)"; still missing. It breaks legacy LAN browsing. | LAN name browsing | **ADD (optional, Performance)**: round 1, not yet implemented | [24] |
| 68 | "PerfEnhancement" / "PerfEnhance" | **No such value was found** in any of the 18 packs or in a web search | n/a | n/a | n/a | **SKIP** (does not exist) | search only |

## Verdict counts

- **ADD: 7.**
  - New: **#42 MenuShowDelay** (Basic).
  - Decided in round 1 but never implemented: **#51 UserDuckingPreference** (Basic), **#63 SleepStudy** (Performance), **#64 DisableWpbtExecution** (Performance), **#65 AppCompat PCA policies** (Performance), **#66 WSAIFabricSvc Manual** (Performance) and **#67 NetbiosOptions** (optional).
- **SKIP: 61.** The reasons are below. Some rows fit more than one reason; each is counted under its main one.

| Reason | Count |
|---|---|
| Prior decision (round 1 or 2), re-confirmed | 15 |
| Placebo, unmeasured or no-op | 16 |
| Harmful | 13 |
| Undocumented | 6 |
| Legacy, ignored on Windows 10/11 | 5 |
| QoL or out of scope | 4 |
| Redundant with Lex | 1 |
| Does not exist | 1 |

The placebo/no-op group includes #14, #28 and #57, which only restate a default or unhide a setting. The legacy group includes #25 IRQ8Priority and #54 AFD.

## Notes for implementation

1. **#42 MenuShowDelay:**
   - Write it as `String '0'` in `HKCU:\Control Panel\Desktop`. Undo restores `'400'`.
   - Microsoft's text limits it to submenus [6]. Lex's description must not claim FPS.
2. **#51 and #63–#67:** these were approved in research round 1 (`docs/research/1-gaming-os-playbooks.md`, "Other ADD items") but are absent from `src/Tweaks.ps1`, `Compat.ps1`, `FirstBoot.ps1` and `LexOS.Core.psm1`.
   - **#63:** follow Atlas's current method (event-log disable plus the AnalyzeSystem task) rather than the `SleepStudyDisabled` value, which Atlas no longer uses.
3. **Marketing claim:** "Lex OS does not ship 0xFFFFFFFF/SystemResponsiveness 0/LargeSystemCache/TdrLevel 0" is a defensible selling point.
   - Microsoft's own documents show these values are clamped, ignored, server-only or debug-only [5][28][49][54].
   - Several sold packs (Ancel, QuickBoost) still ship them [31][32].
4. **Anti-cheat exposure** sits only in SKIPped rows:
   - #17 MoveImages (ASLR) and #18 EnableCfg (Vanguard).
   - #35 HDCP off and #31/#33 TDR and preemption changes, which leave a tampered-looking driver state.
   - No ADD touches AC, Store or Xbox.
