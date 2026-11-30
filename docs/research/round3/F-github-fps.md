# F. GitHub and benchmark sweep: FPS and latency gains Lex OS doesn't cover yet

Date: 2026-11-30.
Target PC: Ryzen 7 9850X3D (one CCD), GIGABYTE B850M GAMING X WIFI6E, RTX 5080, 32 GB DDR5-6000 CL30, Windows 11 24H2/25H2.
Hard rules: Vanguard and FACEIT keep working, so VBS/HVCI/IOMMU, Secure Boot, TPM and Exploit Protection stay at their defaults. Store and Xbox keep working.

Sources: `[n]` points to `F-sources.txt` (44 new URLs, none already listed in `docs/research` or `regaudit`). "Snippet" means the number came from a search snippet because the page itself was blocked. Snippets are never the only evidence for an ADD.

Lex state checked against: `src/Tweaks.ps1` as of commit 9b6d7ae (54 entries; `nvidia-profile` is Extreme and now sets only Low Latency Mode On, shader cache Unlimited and Preferred refresh rate Highest), `src/Compat.ps1`, `LexOS.ps1`, round 1, round 2 and audits B and D.

Grades:
- **Strong:** controlled measurement or vendor telemetry with a large n.
- **Mixed:** real measurements that disagree, or a single good test.
- **Weak:** mechanism only, or anecdotes.
- **MYTH:** measured as no effect, or the feature doesn't exist.

---

## 0. Headline findings

1. **One of Lex's own features conflicts with a new NVIDIA feature.** NVIDIA Auto Shader Compilation (driver 595.97+) rebuilds *existing* DX12 shader caches in the background after a driver update [28][29][44]. Lex menu C (`Clear-ShaderCache` in `LexOS.ps1`) deletes `NVIDIA\DXCache`, `NV_Cache` and `D3DSCache`, which is exactly what ASC needs to work from. Fix both together (item A3).
2. **The biggest single FPS lever found here is in the game, not Windows.** Respawn's telemetry on Apex DX12 vs DX11: 80% of more than 10,000 players who played both were faster on DX12, and more than 99% had better CPU performance [19]. Lex's game guide doesn't mention the API choice.
3. **DLSS 4.5's "Recommended" override can quietly cost competitive players frame rate.** In Performance mode it forces preset M, which cost 7% (BF6), 5% (CP2077) and 44.5% (Doom TDA, 175 to 97 fps) against preset K on an RTX 5090 [4][5][6]. Many players turn the global override on in the NVIDIA app.
4. **Steam's background recording is a measurable background cost.** One CS2 test went 372 to 350 fps average (snippet). LTT Labs measured the comparable NVIDIA recorder at about 3 fps [25]. The setting is a plain key in `localconfig.vdf` [26], so Lex can at least detect it.
5. **A possible regression on exactly this CPU, from one user.** On a 9850X3D, 26H2's KB5132061 measured -9.1% in Cinebench R23 MT and 215.6 to 201.7 fps in CPU-bound CP2077, A/B tested by uninstalling and reinstalling the update [20]. Nobody has reproduced it yet. Watch it; don't block updates.
6. **New evidence on MMAgent, but it doesn't overturn the prior SKIP.** FR33THY's FrameView CSVs (re-analysed here) show MW2 1080p CPU-bound at 449.6/354.5 fps (avg/1% low) on Server 2025 against 383.9/302.1 on Windows 11, about +17%. In 2026 the author attributed this to MMAgent defaults differing between Server and client, and says the game later patched it [37]. Lex's Experimental `sysmain-off` already stops MMAgent features. No new tweak needed (item S7).
7. **Many 2025-2026 "new" features give 0 FPS on this desktop.**
   - Xbox mode: LTT got identical FH5 results, 123 avg / 108-109 1% low [12].
   - Reflex 2 Frame Warp: still not shipped [32].
   - Native NVMe (nvmedisk.sys): synthetic gains only [24].
   - Large pages: at most 2% even in y-cruncher [27].
   - Dev Drive: no gain on NVMe, and it loses BypassIO, which is NTFS-only [23][31].
   - GIGABYTE X3D Turbo Mode: unstable in PCGH's test, +40% power, games mixed [10][11].

---

## 1. ADD candidates, ranked by expected gain on this PC

Expected gain assumes CPU-bound esports at 1080p/1440p with Reflex on. GPU-bound single-player is noted where it differs.

### A1. Apex Legends: use DX12 (game-settings guidance)
- **Method:** Steam launch options → `-eac_launcher_settings SettingsDX12.json`. If the game no longer offers DX11, it's already on DX12. The flag spelling comes from Respawn's DX12 beta notes and wasn't re-verified on the 2026 client, so treat it as **unverified**. Add it to `docs/GAME-SETTINGS.md` alongside the existing Apex line (`-dev -high +exec autoexec`).
- **What it does:** DX12 spreads rendering-command generation across threads, and all shaders are precompiled, which removes DX11 compile microstutter.
- **Evidence:**
  - Respawn telemetry: of more than 10,000 players who used both APIs, 80% were faster on DX12 and another 10% were within 5%.
  - More than 99% had better CPU performance on DX12, the bottleneck on a 9850X3D in BR matches.
  - Some GPUs were up to 30% faster and others up to 15% slower; Respawn measured 10th and 1st percentile fps, not averages [19].
- **Grade:** Strong (vendor telemetry, large n), though not an independent test.
- **Safety:** EAC-supported official option. Vanguard, FACEIT, Store and Xbox are not involved.
- **Risk:** Some GPU/driver combinations are slower. The Firing Range is GPU-heavier and can mislead, so test in BR.
- **Revert:** remove the launch option.
- **Verdict:** **ADD (GAME-SETTINGS, all presets).** Expected gain: largest of everything here for Apex players (CPU-bound 1% lows).

### A2. Detect Steam background recording (Compat WARN), with an optional switch-off
- **Method (verified key name):** `Steam\userdata\<id>\config\localconfig.vdf` → `UserLocalConfigStore\GameRecording\BackgroundRecordMode`, where `"0"` = off [26]. Steam must be closed before editing, because it rewrites the file on exit [26]. Non-zero values (always / per-game) are **unverified** beyond "not 0".
- **Implementation:**
  - Compat: WARN "Steam background recording is on" when the value is not 0.
  - Optional Experimental tweak: write 0 to every `localconfig.vdf` with Steam closed, keeping a `.bak` (the Noverse script does the same [26]).
- **What it does:** a continuous hardware encode plus disk writes while the game runs.
- **Evidence:**
  - CS2: 372 → 350 fps average (-6%), frame time 2.7 → 2.9 ms (ThourCS2, snippet).
  - LTT Labs (7800X3D, RTX 5060): NVIDIA's recorder cost 3 fps, OBS 5, Game Bar 1, Streamlabs 12 while recording [25].
  - Anecdotes of Witcher 3 dropping from 101-120 to 60-65 fps (snippet).
- **Grade:** Mixed.
- **Safety:** a Steam client setting; no game files touched. VAC, Vanguard, FACEIT, Store and Xbox are not affected.
- **Risk:** the user loses Steam's replay feature. Editing VDF has a corruption risk, mitigated by the backup and only writing when Steam isn't running.
- **Revert:** restore `.bak`, or Steam → Settings → Game Recording.
- **Verdict:** **ADD: Compat WARN (Basic). The write is Experimental.** Expected gain: 0-6% average on this rig when recording is on, 0 when it's already off.

### A3. NVIDIA Auto Shader Compilation on, and stop menu C from wiping what it rebuilds
- **Method:** in `nvidia-profile`, add `@('Shader Cache - Pre-compile Shader Options', 15389065, 1)`.
  - That's NPI ID 0x00EAD189 (decimal 15389065); 0 = Disabled, 1 = Low, 2 = Medium, 3 = High utilization [1].
  - Condition it on NVIDIA driver ≥ 595.97. NPI only shows the setting from 595.97 [2], and NVIDIA's minimum is 595.97 WHQL [29].
  - The NVIDIA app equivalent: Graphics → Global → Shader Cache → Precompile Shaders [28][44].
- **Change menu C (`Clear-ShaderCache`):** warn that clearing removes what ASC rebuilds, and that ASC only rebuilds caches of games already played [28][29]. Better still, stop recommending a clear after every driver update.
- **What it does:** after a driver update or game patch, rebuilds the DX12 shader caches of already-played games while the PC is idle. The first launch then skips the compile screen and most of the post-update hitching.
- **Evidence:**
  - Vendor feature description [28][29][44]. No independent frametime numbers found.
  - PCGH readers note it doesn't help traversal stutter or first-ever compiles [29].
- **Grade:** Mixed (mechanism Strong, no measurement).
- **Safety:** a driver setting. No anti-cheat interaction found; it's a first-party driver/NVIDIA app feature.
- **Risk:**
  - CPU load and fan noise while idle (use Low).
  - Beta feature.
  - On drivers older than 595.97 the setting is unknown, so skip it there.
- **Revert:** the NPI backup the tweak already makes (setting back to 0).
- **Verdict:** **ADD to `nvidia-profile` (Extreme, same as the tweak), plus a menu C note (all presets).** Expected gain: fewer post-update hitches; average FPS ±0.

### A4. Competitive DLSS preset guidance (GAME-SETTINGS), and optionally detect a forced global preset
- **Method:** guidance only. For esports titles with DLSS (Fortnite, CoD, Marvel Rivals and others):
  - Leave the NVIDIA app "DLSS Override - Model Preset" at the game default, or set it to **Preset K** per game.
  - Don't use global "Recommended", which maps Performance mode to preset M [4].
  - NPI IDs if Lex ever reads or writes this:
    - `DLSS - Forced Preset Letter` 0x10E41DF3: K = 0x0B, M = 0x0D, L = 0x0C, recommended = 0x00FFFFFF.
    - `DLSS - Enable DLL Override` 0x10E41E01 [1].
- **Evidence:**
  - RTX 5090: preset M vs K cost -7% (BF6), -44.5% (Doom TDA, 175 → 97 fps) and -5% (CP2077) [4].
  - GameGPU Doom TDA: K 54 fps vs L/M 50-51 at Balanced, and 45 vs 40-41 at Quality [6].
  - Blackwell's cost is similar to Ada's, and lower than on Turing/Ampere [5].
- **Grade:** Strong for "M costs FPS". It's game-dependent, and M looks better.
- **Safety:** the driver override is safe with anti-cheat because no game files change [43]. **Never** swap `nvngx_dlss.dll` (DLSS Swapper file mode) in Vanguard, FACEIT or EAC games; the tool's own warning says so [42].
- **Risk:** none for guidance.
- **Revert:** n/a.
- **Verdict:** **ADD (GAME-SETTINGS, all presets).** Don't force a global preset from Lex: it would override single-player games where M is the better choice. Expected gain: 5-45% FPS in DLSS esports titles for anyone who turned on global "Recommended".

### A5. Frame-generation guidance update: Dynamic MFG and Smooth Motion
- **Method (guidance):**
  - Dynamic MFG ("DLSS Override - Frame Generation Mode = Dynamic") is "not compatible with frame rate limiters and V-Sync" [44]. That clashes with Lex's G-SYNC recipe (driver V-Sync on, Reflex, cap at `refresh - refresh^2/4096`). Users must pick one of the two.
  - Smooth Motion (`Smooth Motion - Enable` 0xB0D384C0 [1]): driver-level frame generation that adds latency. Use it off in competitive games [34].
  - With Smooth Motion, cap the frame rate *before* frame generation (about half the refresh). An after-the-fact limiter adds large latency, per NVIDIA staff [33].
- **Evidence:**
  - LDAT on an RTX 5070 Ti: Reflex + DLSS Performance 22 ms → MFGx2 39 ms (CP2077); 34 → 47 ms with FGx2 (Doom TDA) [8].
  - Tom's: 4X MFG on an RTX 5080 sits around 55 ms PC latency [7].
  - Smooth Motion is about +10 ms over DLSS SR (DSOGaming, snippet).
- **Grade:** Strong for the frame-generation latency cost. Weak for the exact Smooth Motion figure.
- **Safety:** driver feature; no anti-cheat issue.
- **Risk/Revert:** n/a.
- **Verdict:** **ADD (GAME-SETTINGS).** Optional: a Compat INFO line if the NPI global profile has Smooth Motion = 1. Expected gain: avoids +10-17 ms of self-inflicted latency.

### A6. Keep the DirectX shader cache out of automatic cleanups
- **Method:** `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches\D3D Shader Cache` → `Autorun` (DWORD) = 0.
  - **Partly unverified:** Microsoft's Disk Cleanup handler documentation doesn't list an `Autorun` value [15].
  - The value is used by several 2026 tools: TrayTrigger, which says Windows ships it as 1 [14]; Coreloom [17]; and TairikuOokami on another handler [16].
  - Apply only if the value already exists (Optional = $true), and record the old value.
- **What it does:** stops scheduled or low-disk automatic cleanup (cleanmgr autoclean / Storage Sense) from emptying `%LOCALAPPDATA%\D3DSCache`. Disk Cleanup still lists the handler when run by hand.
- **Evidence:**
  - Mechanism only. No measurement that Windows actually purges the cache on a schedule on a PC with free space.
  - Searches found the claim disputed [web search; no primary source].
- **Grade:** Weak.
- **Safety:** none for anti-cheat, Store or Xbox.
- **Risk:** a few GB of disk. A corrupt cache must be cleared by hand.
- **Revert:** restore the old value (1).
- **Verdict:** **ADD (Performance), labelled honestly** as "prevents rare shader-cache wipes; no FPS effect". Expected gain: avoids an occasional full re-compile session; 0 FPS.

### A7. BypassIO / DirectStorage readiness (Compat INFO)
- **Method:** `fsutil bypassIo state /v <game drive>:\`. Report "supported", "partially supported" (BitLocker, fvevol.sys) or the first blocking filter driver [23].
- **What it does:** DirectStorage games read through a shortcut I/O path only when every minifilter on the volume opts in. Otherwise Microsoft says reads fall back, "resulting in degraded game performance" [23]. BypassIO is NVMe + NTFS only [23].
- **Evidence:** Microsoft documentation only. No game load-time A/B found. Forum reports name Acronis, McAfee, EaseUS, Avira, Intel RST RAID and EAC's EOSSys.sys as blockers (search snippets).
- **Grade:** Weak (no numbers).
- **Safety:** read-only; safe for everything.
- **Risk:** none.
- **Revert:** n/a.
- **Verdict:** **ADD (Compat, INFO, Basic).** WARN only when a third-party non-anti-cheat filter is named. Don't advise removing an anti-cheat driver. Expected gain: load-time and asset-streaming only, in DirectStorage titles.

### A8. Energy Saver set to "always on" (Compat WARN)
- **Method:** detect Energy Saver forced on while plugged in. Microsoft: when it's on, users can't change the power mode, and it can be set to always run on AC [18].
  - The detection method is **unverified**: candidate `powercfg /qh SCHEME_CURRENT SUB_ENERGYSAVER`. The GUID/value for "always on" on a desktop wasn't found.
  - Fallback: tell the user to check Settings → System → Power → Energy saver.
- **Evidence:** Microsoft documentation of the behaviour [18]. No FPS measurement found.
- **Grade:** Weak.
- **Safety:** read-only.
- **Risk:** none.
- **Verdict:** **ADD (Compat, Basic) only once detection is verified**; otherwise a line in the troubleshooting docs. Expected gain: large if it was on, otherwise 0.

### A9. Watch item: KB5132061 (26H2) on Zen 5 (docs/Compat INFO, not a tweak)
- **Evidence:**
  - One owner of this exact CPU A/B-tested by uninstalling and reinstalling the update: R23 MT 22,865 → 20,791 (-9.1%); CP2077 720p 215.6 → 201.7 fps (-6.9%).
  - Same clocks, power and temperatures; idle package power 30.7 W → 43-57 W.
  - VBS was ruled out [20]. The poster suspects the Zen 5 TSA mitigation (AMD-SB-7073), unconfirmed.
- **Grade:** Weak (n = 1, unreproduced).
- **Safety:** blocking a security update is not acceptable for a product.
- **Verdict:** **ADD as an INFO note** in BENCHMARKING.md: "after Windows updates, re-run LexBench; known open report KB5132061 on Zen 5". **SKIP** any blocking or uninstall action. Prior round 2 said "25H2 upgrade ±1%". This one is specifically 26H2 plus this KB on Zen 5.

### A10. Vulkan/OpenGL games in windowed mode: NVIDIA present method (Experimental, per game)
- **Method:** NPI `Vulkan/OpenGL Present Method` 0x20D690F8 = 1 ("Prefer layered on DXGI Swapchain"); 2 = Auto [1]. Per-game profile only, never global.
- **What it does:**
  - Native OpenGL/Vulkan windows otherwise show up as composed Copy/GDI in PresentMon.
  - Layered DXGI lets them reach Independent Flip.
- **Evidence:**
  - Ryujinx PR self-reported present latency of 12.7 ms native vs 2.58 ms layered (snippet).
  - An NVIDIA forum report that layered fixed a ~1 s Vulkan FIFO lag, until driver 556.12 broke the workaround [9].
- **Grade:** Weak/Mixed.
- **Safety:** driver setting. But Vanguard/FACEIT games here are DX11/DX12 (CS2 `-vulkan` is reportedly not allowed on FACEIT), so it's irrelevant to them.
- **Risk:** exit freezes and crashes with a second monitor (2 crashes and 2 freezes in 6 sessions vs 4/4 clean on Auto) [3].
- **Revert:** Auto.
- **Verdict:** **ADD to docs only (Experimental, Minecraft Java and other OpenGL/Vulkan windowed games)**, verified with LexBench's present-mode column. Expected gain: one composition frame of latency in those games only.

---

## 2. SKIP candidates (checked, with reasons)

| # | Candidate | Exact method | Evidence (numbers) | Grade | AC/Store/Xbox | Verdict and reason |
|---|---|---|---|---|---|---|
| S1 | Xbox mode (full-screen experience) on a desktop | Xbox app → Xbox mode, or Win+G → Enter Xbox mode [13] | LTT: FH5 123 avg / 108-109 1% low in and out; CP2077, F1 24 and Doom same; RAM 4,493 vs 5,101 MB [12]. Gains appear only on RAM-starved handhelds | MYTH (for 32 GB desktops) | Safe; uses Xbox | **SKIP.** 0 FPS. Mention in docs as optional |
| S2 | Reflex 2 / Frame Warp | none: not shipped | NVIDIA claims 56→27→14 ms (THE FINALS, RTX 5070) but no game ships it as of Jul 2026 [32] | n/a | n/a | **SKIP.** Not available. Revisit when Valorant or THE FINALS ship it |
| S3 | Native NVMe driver (nvmedisk.sys) on client | FeatureManagement override IDs (unofficial; prior round listed them) | AS SSD +13%, T705 random write +85%, 4K read +6% in comments; Magician/WD Dashboard break; no game load data [24]. Prior B: SKIP | Weak for games | Boot/backup tool risk | **SKIP** (re-confirmed) |
| S4 | Large pages / Lock Pages in Memory | secpol SeLockMemoryPrivilege | Only apps that call `VirtualAlloc(MEM_LARGE_PAGES)` benefit. y-cruncher "negligible to 2% at most"; flaky [27]. No game uses it | MYTH for games | Security policy change | **SKIP** |
| S5 | Dev Drive (ReFS) for game libraries | Settings → Disks → Create Dev Drive | 5-16% first-load gain on a SATA SSD; "negligible" on NVMe [31]. Loses BypassIO (NTFS-only) [23]; Defender scans async (security cost); anti-cheat on ReFS unknown | Weak | AC unknown | **SKIP** |
| S6 | GIGABYTE X3D Turbo Mode / 2.0 (BIOS) | BIOS: X3D Turbo Mode (SMT off on one CCD; v2 adds ECLK 106 MHz, CO +20, PBO x10) [11] | PCGH 9800X3D: games mixed, crashes in HandBrake/V-Ray, +40% gaming power, efficiency 1.897 → 1.715 fps/W; Gigabyte's +25% was a 9950X3D figure [10][11]. The B850M probably lacks the ECLK of v2.0 (**unverified**) | Mixed → negative | Safe | **SKIP.** BIOS-GUIDE note: leave X3D Turbo Mode off; SMT A/B already covered; PBO + CO per the guide |
| S7 | Memory compression and page combining off (`Disable-MMAgent -MemoryCompression -PageCombining`, or `Memory Management\DisablePageCombining=1`) | as stated; DisablePageCombining is read by `MiCombineIdenticalPages` [40] | MW2 1080p: Server 2025 449.6/354.5 vs W11 383.9/302.1 (+17%), attributed by the author to MMAgent defaults; game since patched [37]. Memory compression stays idle when RAM is plentiful [40]. Prior rounds: SKIP | Mixed (one engine, since fixed) | Safe | **SKIP as a new tweak.** Lex's Experimental `sysmain-off` already stops MMAgent features (they run through SysMain) [40]. Optional: a LexBench A/B note |
| S8 | Steam / NVIDIA / Game Bar recording in general | n/a | Game Bar 1 fps, NVIDIA 3, OBS 5 while recording [25] | Mixed | Safe | Covered by `game-dvr-off` plus A2. NVIDIA Instant Replay has no verified registry key, so it stays guidance only |
| S9 | Advanced Shader Delivery | Xbox PC app + driver 621.01 WHQL [30] | Vendor claims | n/a | Needs Xbox app (kept) | **Already in Lex** (Compat NVIDIA driver row, E-platform). No change |
| S10 | DLSS DLL swapping (DLSS Swapper file mode, DLSSTweaks) | replaces `nvngx_dlss.dll` or hooks | Tool warns of anti-cheat triggers [42]; anti-cheat checks file checksums [43] | n/a | **Vanguard/FACEIT/EAC risk** | **SKIP.** Use the driver/NVIDIA app override only (A4) |
| S11 | Dynamic Lighting off | `HKCU\Software\Microsoft\Lighting\AmbientLightingEnabled=0` [40] | No FPS or CPU data; RGB-app conflicts reported (search) | Weak | Safe | **SKIP** (troubleshooting note only) |
| S12 | Audio enhancements off / exclusive mode | `MMDevices\Audio\Render\{ep}\FxProperties\{1da5d803-...},5 = 1` [40] | Win10+ audio engine 1.3 ms; APO latency "varies"; the game picks the buffer size [35]. No game measurement | Weak | Safe | **SKIP** as a tweak. Docs: turn off vendor "enhancements" if audio crackles or DPC spikes |
| S13 | Windows 11 26H2 upgrade / Low Latency Profile | n/a | 26H2 vs 25H2 under 5% [22]; Low Latency Profile already on 25H2 via KB5121003 (Aug 2026), helps app launch, not games [21] | Mixed | Safe | **SKIP** (no action; see A9) |
| S14 | Auto SR (Automatic Super Resolution) | Settings → Display → Graphics | Copilot+ (Snapdragon NPU) only. The 9850X3D has no NPU (prior knowledge; no source opened) | n/a | n/a | **SKIP.** Not applicable |
| S15 | GIGABYTE "High Bandwidth / Low Latency Support" (BIOS) | BIOS Tweaker toggles (subtiming auto-tune) | Vendor claim only (EXPO ULL 5-7 ns, snippet). Prior E: ULL kits 1-3% on X3D | Weak | Safe | **SKIP** (BIOS-GUIDE may mention "try on, verify with TM5") |
| S16 | Stuttometer (ETW stutter flight recorder) | third-party unsigned tool [41] | No published validation; 41 stars | Weak | Kernel ETW session; AC behaviour unknown | **SKIP** bundling. LexBench can use PresentMon 2.6.0 PSO-compile metrics instead (already-known release; LexBench doesn't read them yet) |
| S17 | CS2 Animgraph 2 / 2026 patches | game update | +5% avg and 1% low on 9800X3D + 5070 [36] | Mixed | n/a | Nothing to configure; update the game |

---

## 3. Notes for the implementer

- **nvidia-profile:**
  - Adding ASC is one more `$settings` row: `@('Shader Cache - Pre-compile Shader Options', 15389065, 1)`.
  - Gate it on driver ≥ 595.97 (Compat already parses `$nvVer`) and on NPI 3.0.2.1+, which is already required.
  - Merge import keeps everything else.
- **Menu C:** add one line before clearing: "NVIDIA Auto Shader Compilation can rebuild your caches after a driver update; clearing them stops that. Only clear if a game crashes or stutters after an update."
- **Steam VDF:** follow the Noverse approach [26]:
  - Stop if `steam*` is running (ask the user to close Steam; don't kill it).
  - Parse and write UTF-8 without BOM, and keep a `.bak`.
  - Read-only Compat first.
- **Nothing in section 1 touches VBS, HVCI, IOMMU, Secure Boot, TPM, Exploit Protection, game files, game processes, Store, Xbox or Gaming Services.**

---

## 4. Top 10 (ranked by expected gain on this PC)

1. **Apex: DX12** (A1). More than 99% of players had better CPU performance and 80% were faster overall [19]. GAME-SETTINGS.
2. **Don't run global DLSS "Recommended" (preset M) in competitive titles; use K** (A4). 5-45% FPS [4][6]. GAME-SETTINGS.
3. **Steam background recording detection, optional off** (A2). About 6% in CS2 when it's on. Compat WARN Basic, write Experimental.
4. **Frame-generation rules: no Smooth Motion or MFG in competitive play; Dynamic MFG clashes with the V-Sync + cap recipe** (A5). Avoids +10-17 ms [8][44]. GAME-SETTINGS.
5. **NVIDIA Auto Shader Compilation = Low, plus a menu C warning** (A3). Fewer post-update hitches. `nvidia-profile` (Extreme).
6. **Energy Saver forced-on check** (A8). Big when it's on, otherwise 0. Compat, once detection is verified.
7. **BypassIO readiness check** (A7). DirectStorage titles only. Compat INFO Basic.
8. **D3D Shader Cache Autorun=0** (A6). Rare re-compile sessions avoided. Performance; value is partly unverified.
9. **KB5132061 Zen 5 watch note** (A9). Possible -7% CPU-bound; re-run LexBench after updates. Docs INFO.
10. **Vulkan/OpenGL present method per game** (A10). Windowed OpenGL/Vulkan games only. Docs, Experimental.

Biggest "don't bother" list for marketing honesty:
- Xbox mode (0 FPS) [12]
- Reflex 2 (not shipped) [32]
- nvmedisk (synthetic only) [24]
- Large pages [27]
- Dev Drive [31]
- GIGABYTE X3D Turbo Mode [10]
