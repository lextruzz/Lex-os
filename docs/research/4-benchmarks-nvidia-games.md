# Lex OS research 4: benchmark correctness, NVIDIA profile, per-game configs, timer resolution

Researched 2026-11-29. 79 sources opened (see `4-bench-nvidia-sources.txt`). Confidence tags: **[H]** = read in source code or official docs; **[M]** = one reputable or secondary source, or inferred from code; **[L]** = community claims, unverified.

Files reviewed (not edited): `bench/LexBench.ps1`, `src/Tweaks.ps1` (gpu-max-clocks, timer-global, timer-service, tasks-trim).

---

## 1. LexBench corrections

### 1.1 PresentMon versions and release files [H]
- Current release is **v2.6.0** (Sep 2026). Before that: 2.5.1, 2.4.1, 2.4.0, 2.3.1, 2.3.0, 2.2.0, 2.1.x. v2.5.0 was pulled; 2.5.1 replaces it. https://github.com/GameTechDev/PresentMon/releases
- Release files: `PresentMon-2.6.0-x64.exe` (console app), `PresentMon-2.6.0.msi` (service + overlay GUI), `ReleaseSymbols.zip`, plus the source zips. In 2.3.1 the MSI was named `PresentMon-v2.3.1.msi`. https://github.com/GameTechDev/PresentMon/releases/expanded_assets/v2.6.0 , .../v2.3.1
- `Find-PresentMon` is correct: the console exe is the `PresentMon-<ver>-x64.exe` file. Version sorting is fine. Add `.msi` users to the help text: the MSI installs the GUI, not the console exe LexBench needs.

### 1.2 CLI flags: all of LexBench's flags exist and are spelled correctly [H]
Source: `PresentMon/CommandLine.cpp` and README-ConsoleApplication.md (main).
- `--process_name name` (exe name; can be repeated), `--output_file path`, `--delay seconds`, `--timed seconds`, `--terminate_after_timed`, `--stop_existing_session`. All are valid.
- Flags match case-insensitively and accept `-`, `--` or `/` as the prefix (`ParseArgPrefix`, `_wcsicmp`).
- Other useful flags:
  - `--no_console_stats`: quieter console.
  - `--v1_metrics`: 1.x columns (msBetweenPresents, msUntilDisplayed, ...).
  - `--v2_metrics`: forces the 2.0–2.3.0 schema (FrameTime, CPUBusy, DisplayLatency...). Added after 2.3.1. If both are given, `--v1_metrics` is ignored.
  - `--track_frame_type` (beta): adds the FrameType column.
  - `--track_pc_latency` (beta): adds MsPCLatency. Needs a game that emits Reflex/PCL markers.
  - `--terminate_on_proc_exit`, `--session_name`, `--restart_as_admin`.
- Needs admin, or membership in "Performance Log Users", or the trace fails with access denied. https://raw.githubusercontent.com/GameTechDev/PresentMon/main/README.md

### 1.3 CSV columns change by version. This is the main correctness risk [H]
Read from `CsvOutput.cpp` at tags v2.3.0 and v2.3.1, and on main:

| PresentMon | Default frame-time column | Latency columns present by default |
|---|---|---|
| 1.x / `--v1_metrics` | `msBetweenPresents` (lowercase m) | `msUntilDisplayed`, `msBetweenDisplayChange` |
| 2.0 – 2.3.0 (and `--v2_metrics` on newer builds) | **`FrameTime`** = CPU start of this frame to CPU start of next. **No MsBetweenPresents** | `DisplayLatency` (frame start to scan-out), `DisplayedTime`, `ClickToPhotonLatency`, `AllInputToPhotonLatency` |
| 2.3.1 – 2.6.0 default | **`MsBetweenPresents`** plus `MsBetweenAppStart` (= old FrameTime), `MsCPUBusy`, `MsCPUWait`, `MsGPU*` | `MsUntilDisplayed` (Present() to display), `MsBetweenDisplayChange`, `MsAllInputToPhotonLatency`, `MsClickToPhotonLatency`, `MsPCLatency` (only with `--track_pc_latency`). **`DisplayLatency` and `DisplayedTime` are not in the default header** (only with `--v2_metrics`), even though the README still lists them. |

What this means for LexBench:
1. **Frame-time column (`MsBetweenPresents`, else `FrameTime`)**: works on every version, and PowerShell `-contains` and property access are case-insensitive, so v1 output also works. But **`FrameTime` (2.0–2.3.0) is CPU-start-to-CPU-start, not present-to-present.** Results captured with different PresentMon versions are therefore not strictly comparable.
   **Fix:** store `Column` (already returned by `Get-FrameTimes` but dropped by `New-Result`) and the PresentMon version in the result JSON. In `Compare-Results`, warn when `Column` differs. Recommend PresentMon ≥ 2.3.1.
2. **Latency (`DisplayLatency`, else `MsUntilDisplayed`)**: on 2.3.1+ this falls back to `MsUntilDisplayed`, which measures Present() to display, not input or frame start. Labelling it "Render latency" is misleading.
   **Fix:** pass `--track_pc_latency` and use the first of these that has values:
   - `MsPCLatency`: Reflex PC Latency, matches NVIDIA FrameView's "PC Latency" [H, FrameView 1.7 guide].
   - `DisplayLatency`: 2.0–2.3.0 only.
   - `MsUntilDisplayed`: label it "Present-to-display".

   Skip `NA` values. The current TryParse already drops them.
3. Optional: add `--no_console_stats`. Keep `--stop_existing_session`.

### 1.4 Frame generation [H for code facts, M for interpretation]
- `FrameTypeToString` values (main): `Application`, `Intel XeSS-FG`, `AMD AFMF`, `AMD FSR-FG` (`NotSet` and `Repeated` print as "Application"). **There is no NVIDIA DLSS-FG frame type**, so PresentMon cannot tag DLSS FG/MFG frames.
- With `--track_frame_type`, LexBench should report **base (app) FPS** from rows where `FrameType -eq 'Application'`, and also display FPS. Otherwise, with FSR-FG or XeFG on, MsBetweenPresents-based 1% lows mix real and generated frames.
- For DLSS FG/MFG: tell users to turn FG off for A/B tests, or use NVIDIA FrameView. FrameView 1.7 states "All metrics compatible with DLSS 4 Frame Generation & Multi Frame Generation". It recommends **MsBetweenDisplayChange (Displayed FPS)** for charting what the user sees, and MsBetweenPresents (Rendered FPS) for comparison with other tools. Igor's Lab also uses the display-based metric for P1 lows.
- Add a guard: if `FrameType` contains anything other than `Application`, print a warning that frame generation is active.

### 1.5 Statistics: matching CapFrameX exactly [H]
Source: CapFrameX `FrametimeStatisticProvider.cs` (master) and Math.NET `ArrayStatistics.QuantileInplace`.

- **Average FPS** = `n*1000/sum(ft)`. LexBench already matches.
- **"1% low" in CapFrameX (`OnePercentLowAverage`)**:
  - Threshold: `q = Quantile_R8(frametimes, 0.99)`.
  - Average **all** frame times `>= q`, then `1000/avg`.
  - LexBench averages the slowest `floor(n*0.01)` frames. The two differ by at most one frame: R8 includes `n - floor(0.99n + 0.663)` frames, e.g. n=1270 gives 13 vs 12. To match exactly, use the R8 threshold.
  - 0.1% low is the same with 0.999.
- **P1 in CapFrameX** = `Quantile_R8(fps_values, 0.01)` computed on **per-frame FPS** (1000/ft), with linear interpolation.
  - LexBench uses nearest rank on frame times: `sorted[ceil(0.99n)-1]`. This can differ noticeably near a stutter cliff (synthetic test, n=3000: LexBench 124.4 vs CapFrameX 119.8).
  - **Fix:** compute fps = 1000/ft, sort ascending, and apply R8 at 0.01 (P0.1 at 0.001).
- **Math.NET R8** (the default for `Statistics.Quantile`), for sorted `x[0..n-1]`:
  ```
  if tau==0 -> x[0]; if tau==1 -> x[n-1]
  h  = (n + 1/3)*tau + 1/3 ; hf = floor(h)
  if hf < 1 -> x[0] ; if hf >= n -> x[n-1]
  q  = x[hf-1] + (h - hf) * (x[hf] - x[hf-1])
  ```
- CapFrameX also has **"1% low integral"** (`OnePercentLowIntegral`, the MSI Afterburner-style time-based version):
  - Sort frame times in descending order and accumulate until the sum reaches 1% of total time.
  - Return 1000 divided by that frame's frame time.
  - Optional third metric.
- **Rounding**: CapFrameX uses `Math.Round(v, digits, MidpointRounding.AwayFromZero)`. PowerShell `[Math]::Round(v,1)` uses banker's rounding. Use `[Math]::Round($v, 1, [MidpointRounding]::AwayFromZero)`.
- FrameView's "1% Low FPS" is also "slowest 1% frames averaged", and "1% FPS" is the percentile. LexBench's naming (1% low = average, P1 = percentile) is consistent with both [H].

PowerShell drop-in (R8):
```powershell
function Get-QuantileR8([double[]]$Sorted, [double]$Tau) {
    $n = $Sorted.Count
    if ($Tau -le 0 -or $n -eq 1) { return $Sorted[0] }
    if ($Tau -ge 1) { return $Sorted[$n-1] }
    $h = ($n + 1.0/3.0) * $Tau + 1.0/3.0; $hf = [int][Math]::Floor($h)
    if ($hf -lt 1) { return $Sorted[0] }; if ($hf -ge $n) { return $Sorted[$n-1] }
    return $Sorted[$hf-1] + ($h - $hf) * ($Sorted[$hf] - $Sorted[$hf-1])
}
# 1% low:  $q = Get-QuantileR8 $sortedFt 0.99; $low = $sortedFt | ? { $_ -ge $q }; Low1 = 1000/avg($low)
# P1:      $fps = $Frames | % { 1000/$_ } | sort; P1 = Get-QuantileR8 $fps 0.01
```

### 1.6 Other LexBench notes
- Swap-chain filter (busiest SwapChainAddress): good. CapFrameX and FrameView do the same in effect.
- Pooled "Total" across runs is reasonable. Also keep per-run values (already done).
- The HAGS caveat from the PresentMon README (GPU busy metrics ~0.5 ms high with HAGS on) only affects MsGPU* columns, which LexBench doesn't use.

---

## 2. NVIDIA driver profile spec

### 2.1 NVIDIA Profile Inspector command line [H]
Source: NPI README, `App.xaml.cs` (3.0.x), legacy `nspector/Program.cs` (2.4.0.4).
- `nvidiaProfileInspector.exe -silentImport "C:\path\LexOS.nip"` imports with no dialog. `-silent` is an alias. Several .nip files are accepted; the last file wins.
- **Danger: silent import defaults to `Replace` mode.** Replace resets each target profile and writes only the imported settings. Legacy 2.4.0.4 also called `ResetProfile` before import. A .nip that targets `Base Profile` with Replace wipes every other global customisation.
  - 3.0.2.1+ (and the NVPI-Revamped fork) accept `-mergeImport` / `-replaceImport`.
  - **Use:** `nvidiaProfileInspector.exe -silentImport -mergeImport "LexOS.nip"`.
  - On older builds, back up first with `-exportCustomized`. That writes `CustomProfiles_<timestamp>.nip` next to the exe, then exits.
- Must run elevated. Needs .NET Framework 4.8. Releases: v3.0.2.1 (latest stable), 3.0.2.3 (pre-release). https://github.com/Orbmu2k/nvidiaProfileInspector/releases
- Revert: export before import, then `-silentImport -replaceImport backup.nip`. Or use NVCP's "Restore" on the global profile.

### 2.2 .nip format [H]
- XmlSerializer of `Profiles : List<Profile>`, written as UTF-16 ("Encoding.Unicode") with namespaces removed. Root element `ArrayOfProfile`.
- `SettingID` is a **decimal** uint. For DWORD settings, `SettingValue` is a **decimal** string (`uint.Parse`).
- `ValueType` is one of `Dword | AnsiString | String | Binary | Qword`.

```xml
<?xml version="1.0" encoding="utf-16"?>
<ArrayOfProfile>
  <Profile>
    <ProfileName>Base Profile</ProfileName>
    <Executeables />
    <Settings>
      <ProfileSetting>
        <SettingNameInfo>Power Management - Mode</SettingNameInfo>
        <SettingID>274197361</SettingID>
        <SettingValue>1</SettingValue>
        <ValueType>Dword</ValueType>
      </ProfileSetting>
      <!-- more ProfileSetting -->
    </Settings>
  </Profile>
</ArrayOfProfile>
```
- `Executeables` (sic) holds `<string>cs2.exe</string>` entries for per-game profiles. The optional `<ExecutableFindFiles>` element is new in 3.x.
- The global profile name is `Base Profile` [M].

### 2.3 Setting IDs and values (from `CustomSettingNames.xml`, master) [H]

| NVCP name | NPI name | ID hex | ID dec | Value (hex / dec) |
|---|---|---|---|---|
| Low Latency Mode = **On** | Maximum Pre-Rendered Frames | 0x007BA09E | 8102046 | 1 / 1 |
| Low Latency Mode = **Ultra** | Ultra Low Latency - Enabled | 0x10835000 | 277041152 | 1 / 1 |
| (NVCP UI state for Ultra) | Ultra Low Latency - CPL State | 0x0005F543 | 390467 | Off=0, On=1, **Ultra=2** |
| Power management mode = Prefer max perf | Power Management - Mode | 0x1057EB71 | 274197361 | **1** (Adaptive 0, Optimal 5) |
| Texture filtering - Quality = High performance | Texture Filtering - Quality | 0x00CE2691 | 13510289 | **0x14 / 20** (Quality 0, Performance 10, HQ 0xFFFFFFF6) |
| Texture filtering - Trilinear optimization | Texture Filtering - Trilinear Optimization | 0x002ECAF2 | 3066610 | On=0, Off=1 |
| Texture filtering - Aniso sample optimization | Anisotropic Filter - Sample Optimization | 0x00E73211 | 15151633 | On=1 |
| Texture filtering - Negative LOD bias | Texture Filtering - Negative LOD bias | 0x0019BB68 | 1686376 | Allow=0, Clamp=1 |
| Threaded optimization | Threaded Optimization | 0x20C1221E | 549528094 | Auto=0, **On=1**, Off=2 |
| Shader Cache Size = Unlimited | Shader Cache - Cache Size | 0x00AC8497 | 11306135 | **0xFFFFFFFF / 4294967295** |
| Vertical sync = Off | Vertical Sync | 0x00A879CF | 11041231 | **Force off 0x08416747 / 138504007** (App 0x60925292, Force on 0x47814940, Fast 0x18888888) |
| Preferred refresh rate = Highest available | Prefered Refreshrate | 0x0064B541 | 6600001 | Highest=1, App=0 |
| rBAR | rBAR - Enable | 0x000F00BA | 983226 | 1 (plus rBAR - Options 0x000F00BB, rBAR - Size Limit 0x000F00FF, QWORD). There is also "rBAR - Enable v2" 0x000BFA21 (0/1 Auto/2 Enabled) on newer drivers |
| CUDA - Force P2 State | CUDA - Force P2 State | 0x50166C5E | 1343646814 | Off=0 (stops memory downclock under CUDA; PC-Tuning recommends) |
| Background app max frame rate | Frame Rate Limiter - Background Application | 0x10835005 | | Off=0 |
| Max frame rate | Frame Rate Limiter V3 | 0x10835002 | | FPS value |

Low Latency Mode semantics (NVIDIA, driver 436.02):
- Off = the engine queues 1–3 frames.
- On = "same as Max_Prerendered_Frames = 1".
- Ultra = just-in-time submission.
- **DX9/DX11 only.** In DX12 and Vulkan the game controls the queue.
- In-game **Reflex overrides the driver LLM** when both are on (PC-Tuning, citing NVIDIA) [H/M].
- Recommendation: global **On** (MPRF=1), not Ultra. Ultra also caps FPS just below refresh when G-SYNC is on, and Reflex replaces it in most esports titles. Low Latency On is what PC-Tuning recommends [M].

**Recommended Lex OS global .nip (Base Profile, imported with `-mergeImport`):**
- Power mode = 1
- Max Pre-Rendered Frames = 1
- Texture filtering quality = 20 (High performance)
- Shader cache size = 4294967295
- Threaded optimization = 1. Many guides prefer Auto (0), so keep Auto unless benchmarked [M].
- VSync = 138504007 (force off). Note: for G-SYNC users NVIDIA/BlurBusters advice is VSync ON in NVCP plus an FPS cap, so make "force off" an Extreme-only choice [M].
- Preferred refresh = 1
- CUDA Force P2 = 0
- Leave rBAR at the driver default. ReBAR can regress some games (PC-Tuning, TechSpot) [M].
- Ultra-Low-Latency left off.

### 2.4 Driver-only install [H for PC-Tuning steps, M for NVCleanstall]
- PC-Tuning (`docs/configure-nvidia.md`):
  1. Extract the driver exe with 7-Zip.
  2. Keep only `Display.Driver`, `NVI2`, `EULA.txt`, `ListDevices.txt`, `setup.cfg`, `setup.exe`.
  3. Remove `<file name="${{EulaHtmlFile}}"/>`, `<file name="${{FunctionalConsentFile}}"/>` and `<file name="${{PrivacyPolicyFile}}"/>` from `setup.cfg`.
  4. Run `setup.exe`.

  This drops HD Audio, PhysX, NVIDIA App/GFE, FrameView SDK, ShadowPlay, USB-C and telemetry packages.
  - Silent flags (community, NTLite forum): `setup.exe -s -noreboot -clean` [L/M].
  - Keep `HDAudio` if users use monitor speakers over HDMI/DP. Keep `PhysX` for older PhysX games.
- NVCleanstall: the "Recommended" preset is Display Driver + PhysX + HDMI Audio, with "Disable Installer Telemetry & Advertising". Removable components: HD Audio, NVIDIA Control Panel, Telemetry, GeForce Experience, NVIDIA App, Notebook Optimizations, USB-C, PhysX, 3D Vision, VR Pre-Driver.
  - **Do not use the "Disable Driver Telemetry" expert tweak.** It produces a modified driver, which anti-cheats may flag (hardforum PSA) [M].
  - Note: removing `NVI2`'s Control Panel package doesn't matter on DCH drivers; NVCP comes from the Microsoft Store.
- `DisableDynamicPstate=1` (already in Tweaks.ps1 `gpu-max-clocks`) is validated by djdallmann (P0 held, verified with nvidia-smi). Caveats: may cause instability; the `0000` key index changes on driver reinstall or slot change, so re-apply after driver updates. Tweaks.ps1's ProviderName match handles this [H].

### 2.5 NVIDIA telemetry [M/L]
- Historic scheduled tasks: `NvTmMon_{GUID}`, `NvTmRep_{GUID}`, `NvTmRepOnLogon_{GUID}`, `NvTmRepCR1/2/3_{GUID}` (crash reporter), `NvDriverUpdateCheckDaily_{GUID}`, `NvProfileUpdaterDaily/OnLogon_{GUID}`, `NVIDIA GeForce Experience SelfUpdate_{GUID}`. Executables: NvTmMon.exe, NvTmRep.exe, NvSHIM (PCPer 2016).
- Service `NvTelemetryContainer` existed in older drivers and is no longer installed on recent drivers. Telemetry is now inside `NVDisplay.ContainerLocalSystem`.
  - Do not disable that service: NVCP needs it.
- **Recommendation:** in `tasks-trim`, disable tasks matching `\NvTmRep*`, `\NvTmMon*`, `\NvDriverUpdateCheckDaily*`, `\NvProfileUpdater*` with a wildcard scan (`Get-ScheduledTask -TaskName 'NvTm*','NvDriverUpdateCheck*','NvProfileUpdater*'`). Treat a missing task as a no-op. The driver-only install avoids most of these anyway [L for exact current names].

---

## 3. Per-game config specs

### 3.1 Fortnite [M]
- Path: `%LOCALAPPDATA%\FortniteGame\Saved\Config\WindowsClient\GameUserSettings.ini` (Epic help, esportstales).
- Epic's position: only GameUserSettings.ini is meant to be user-editable. Editing other INIs was blocked in patch 1.7.2 (Michael Noland, via esportstales). **GameUserSettings.ini edits = anti-cheat safe; Engine.ini edits = no.**
- If set read-only, the game can't save changes, and Epic help warns this traps users in or out of Performance Mode. **Never set it read-only.**
- **DX11 was removed** from Rendering Mode (Epic help, "Has the DirectX 11 option been permanently removed", tied to the v40.10 notes; seen in search only, Epic pages are Cloudflare-blocked) [M].
  - Performance mode now runs on D3D12 with feature level ES3.1.
  - Launch args (Epic help, search snippet): Performance = `-d3d12 -FeatureLevelEs31`, DX12 = `-d3d12 -sm6`.
- Keys, from a real Feb-2024 file (wispurn repo) and the N0madical key list:
  ```ini
  [/Script/FortniteGame.FortGameUserSettings]
  FrameRateLimit=0.000000        ; or e.g. 237.000000 (refresh-3 if G-SYNC); 0 = uncapped
  FrontendFrameRateLimit=60.000000   ; lobby cap (optional)
  bUseVSync=False
  bMotionBlur=False
  bShowGrass=False               ; only effective in Performance mode
  LatencyTweak2=2                ; NVIDIA Reflex: 0 Off, 1 On, 2 On+Boost  [M - inferred, matches in-game options]
  bUseNanite=False
  bRayTracing=False
  bUseDynamicResolution=False
  FullscreenMode=0               ; 0 = fullscreen
  PreferredFullscreenMode=0
  LastConfirmedFullscreenMode=0
  bDisableMouseAcceleration=True
  FortAntiAliasingMethod=Disabled
  [RayTracing]
  r.RayTracing.EnableInGame=False
  [ScalabilityGroups]
  sg.ResolutionQuality=100
  sg.ViewDistanceQuality=2       ; keep >=Medium/Far for visibility
  sg.ShadowQuality=0 / sg.GlobalIlluminationQuality=0 / sg.ReflectionQuality=0
  sg.PostProcessQuality=0 / sg.EffectsQuality=0 / sg.FoliageQuality=0 / sg.ShadingQuality=0
  sg.TextureQuality=0..2 (VRAM)  ; sg.AntiAliasingQuality=0
  [D3DRHIPreference]
  PreferredRHI=dx12              ; dx11 no longer offered
  PreferredFeatureLevel=es31     ; = Performance mode (sm6 = full DX12)
  [PerformanceMode]
  MeshQuality=0                  ; low meshes in Performance mode
  ```
- Edit with the game closed. Back up the file. Change only existing keys and don't add unknown ones (the file is regenerated) [M].

### 3.2 Counter-Strike 2 [H for Valve patch-note items, L/M otherwise]
Official facts (Steam news API, CS2 patch notes):
- `fps_max` and `fps_max_ui` are set by the "Maximum FPS In Game / In Menus" sliders (2024-06-25). **`fps_max` can no longer be changed while connected to a server** (2025-08-14), so set it in autoexec or the launch line.
- Joystick input is ignored by default since 2024-05-29 (`-joy` restores it), so **`-nojoy` is obsolete**.
- "Removed support for command line options that were intended for development purposes only" (2024-10-02).
- G-SYNC recommended with a popup (2024-06-25). AMD Anti-Lag 2 supported (2024-05-23). Vulkan renderer stability work continues (2026-10-14).
- `cl_ticktiming` prints a latency breakdown (2024-02-07). Useful for LexBench notes.

Recommended:
- **Launch options:** `+exec autoexec.cfg` plus optionally `-fullscreen`.
  - `-novid` does nothing (refrag, totalcsgo). `-nojoy` is obsolete.
  - `-threads` is discouraged (totalcsgo: instability).
  - `-high` is harmless or redundant; Lex OS already sets High priority via IFEO `game-priority`.
  - `-allow_third_party_software` only for OBS game-capture. It may lower Trust Factor.
- **Autoexec path:** `<Steam library>\steamapps\common\Counter-Strike Global Offensive\game\csgo\cfg\autoexec.cfg`. Use `+exec autoexec.cfg` because auto-run is unreliable.
- **Cvars that matter:**
  - `fps_max 0` (or a cap ~3 below refresh with G-SYNC + Reflex). Use Reflex "Enabled" in video settings.
  - `engine_low_latency_sleep_after_client_tick 1` (community-reported smoother frame pacing with a cap; default 0 per totalcsgo, no Valve doc) [L].
  - `cl_net_buffer_ticks 0` [L].

  Everything else (rates, interp) is server-controlled or removed in CS2.
- Anti-cheat (VAC): config/autoexec/launch options are safe. No file patching.

### 3.3 Valorant [H for path, M for keys]
- Path: `%LOCALAPPDATA%\VALORANT\Saved\Config\<account-UUID>\Windows\GameUserSettings.ini` (Riot support gives `...\VALORANT\Saved\Config\`; per-account subfolder per the ValorantForceLowSettings README).
- **Most settings sync to Riot's servers** (the Riot support article on "Error retrieving server settings, changes to settings will not be saved on the server"). Local edits can be overwritten by the cloud copy.
  - Lex OS should **not** write Valorant settings. At most, document the in-game recommendations:
    - Fullscreen
    - Limit FPS Always on (~refresh+), VSync off
    - Material/Texture/Detail/UI quality Low
    - Improve Clarity off, Bloom off, Distortion off, First-Person Shadows off
    - NVIDIA Reflex On+Boost
    - Multithreaded Rendering On
- Keys that exist in the file: `sg.ViewDistanceQuality`, `sg.AntiAliasingQuality`, `sg.ShadowQuality`, `sg.PostProcessQuality`, `sg.TextureQuality`, `sg.EffectsQuality`, `sg.FoliageQuality`, `sg.ShadingQuality` (0 = low), `FrameRateLimit`, `bUseVSync`, `bUseDynamicResolution`.
- Engine.ini `[SystemSettings]` tweaks (r.* cvars) are widely claimed but unverified, and most are likely ignored in shipping. Vanguard monitors game files. **Do not ship Engine.ini edits** [L].

---

## 4. Timer resolution recommendation [H]
Sources: MS timeBeginPeriod and SetProcessInformation docs, valleyofdoom PC-Tuning research.md, TimerResolution repo, randomascii.
- Since Windows 10 2004, timer requests are per-process. On Windows 11, a minimized or occluded window-owning process may have its request ignored (MS docs).
- `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel\GlobalTimerResolutionRequests=1` exists only in Windows 11 and Server 2022+ kernels (`KiGlobalTimerResolutionRequests`; absent in Win10 2004–22H2, valleyofdoom IDA/WinDbg analysis). It restores the global behaviour after a reboot.
  - **Tweaks.ps1 `timer-global` should add a Condition: build >= 22000**, otherwise report "not supported on Windows 10". Bruce Dawson (randomascii) and valleyofdoom both call it a debugging aid, so keep it Extreme-only. That is already the case.
- LexTimer's power-throttling call matches the reference SetTimerResolution.cpp and the MS doc exactly: `ProcessPowerThrottling` = enum index 4, `ControlMask = IGNORE_TIMER_RESOLUTION (0x4)`, `StateMask = 0`, `Version = 1`. **It is correct.**
- **0.5 vs 0.507 ms:**
  - valleyofdoom's tests (30+ users, under load): requesting **0.5 ms often gives *worse* Sleep(1) precision** (~1.497 ms, delta ~0.497) than requesting **~0.507 ms** (~1.012 ms, delta ~0.012).
  - A few users did better at 0.500. One laptop needed 0.600.
  - The sweet spot is system-specific.
- **Recommendation for Lex OS:**
  1. Change the `timer-service` default from `5000` to `5070` (0.507 ms). This is the better default for most systems per the research [M].
  2. Optionally add a calibrate step that sweeps 5000–5200 in steps of 10, using a built-in Sleep(1) measurer modelled on MeasureSleep (`--samples`) and run under load. Pick the lowest mean delta with low STDEV, as `micro-adjust-benchmark.ps1` does (0.500–0.800 ms, step 0.002, 20 samples).
  3. Store the chosen value in state.json, and pass it as the scheduled-task argument (LexTimer already reads `args[0]`).
- Note: a higher timer resolution costs idle power and can prevent deep C-states (MS docs). Keep it as an opt-in Extreme tweak, and re-run LexBench to verify, since gains are not guaranteed.
