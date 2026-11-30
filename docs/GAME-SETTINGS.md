# Per-game settings (Fortnite, CS2, Valorant)

From the Lex OS research round. Citation details are in [research/4-benchmarks-nvidia-games.md](research/4-benchmarks-nvidia-games.md). Lex OS does not edit game files automatically: Valorant syncs settings to Riot's servers and Vanguard watches game files, and Epic overwrites Fortnite configs. Use these as a checklist.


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
- **Stay on DirectX 11** (the default): `-vulkan` measured -10.4% average and -6.8% 1% lows on an X3D system (round 4).
- **Optional, CS2 only:** keeping `cs2.exe` off core 0 and the SMT sibling threads (Process Lasso "CPU Sets") measured
  +8.4% average / +11.2% 1% lows on a 7800X3D. Never do this for Valorant: a Process Lasso CPU rule caused Vanguard
  errors (March 2026 report). Benchmark it with LexBench on your PC.
- For context: Memory Integrity costs CS2 about -2.8% average / -4.9% 1% lows and FACEIT's anti-cheat about
  -4.9% / -6.2% in the same tester's data; both are required for FACEIT, so don't chase reviewer numbers made without them.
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
    - **Raw Input Buffer On** if your mouse polls above 1000 Hz (Riot: "major performance improvement" with 8000 Hz mice)
- Keys that exist in the file: `sg.ViewDistanceQuality`, `sg.AntiAliasingQuality`, `sg.ShadowQuality`, `sg.PostProcessQuality`, `sg.TextureQuality`, `sg.EffectsQuality`, `sg.FoliageQuality`, `sg.ShadingQuality` (0 = low), `FrameRateLimit`, `bUseVSync`, `bUseDynamicResolution`.
- Engine.ini `[SystemSettings]` tweaks (r.* cvars) are widely claimed but unverified, and most are likely ignored in shipping. Vanguard monitors game files. **Do not ship Engine.ini edits** [L].

---


## Mouse polling rate (all games)

If a game stutters **only while you move the mouse**, lower the polling rate to 1000-2000 Hz in your mouse
software. Some engines process every mouse event on the game thread; one engine test measured 2583 fps
at 1000 Hz versus under 1 fps at 8000 Hz. Most competitive titles handle 4000-8000 Hz fine, so only lower
it if you see that symptom. (Research round 2, forums.)

## Latency settings that matter in every game (research round 2)

**NVIDIA Reflex**
- **On** in every game that has it. Use **On + Boost** only when you're GPU-bound (GPU near 99%); Reflex
  does nothing when you're CPU-bound.
- With G-SYNC: V-Sync **On** in the NVIDIA Control Panel + Reflex On gives the lowest latency without
  tearing (NVIDIA's guidance). Lex OS leaves V-Sync to you for this reason.

**Frame generation (DLSS FG / Multi Frame Generation)**
- **Off in competitive games.** On an RTX 5080, Cyberpunk at 4X MFG added just under 16 ms of latency;
  NVIDIA LDAT measured MFG 2X going from 22 to 39 ms. NVIDIA Smooth Motion (driver-level frame generation)
  also adds latency (about 10 ms reported).
- For single-player: 2X with a base frame rate of at least 50-60 FPS before frame generation.
- Dynamic Multi Frame Generation does not work together with a frame limiter or V-Sync (NVIDIA), so it
  doesn't fit the G-SYNC + V-Sync + Reflex recipe above. Pick one or the other per game.

**DLSS override in the NVIDIA app** (round 3)
- Don't leave the global DLSS model override on "Recommended" for competitive games: in Performance mode it
  picks the newest, heavier preset M, measured at -7% in Battlefield 6, -5% in Cyberpunk and 175 -> 97 fps
  in Doom: The Dark Ages on an RTX 5090. Set preset K per game in the NVIDIA app instead.
- Use the driver override only. Never swap DLSS DLL files inside an anti-cheat game's folder.

**Recording in the background costs FPS** (LTT Labs, while recording): NVIDIA app about 3 fps, OBS 5, Game Bar 1,
Streamlabs 12. Steam's background recording cost CS2 about 6% in one test; Lex OS's compatibility check
(menu 7) warns when it is on. Turn it off in Steam > Settings > Game Recording.

**After every Windows update, re-run LexBench.** One owner of a 9850X3D measured CPU-bound Cyberpunk at
215.6 -> 201.7 fps after the 26H2 update KB5132061 (same clocks, power and temperatures). Nobody has
reproduced it yet, so don't block updates; just compare your numbers.

**Windowed Vulkan/OpenGL games (e.g. Minecraft Java):** in NVIDIA Control Panel > Manage 3D settings >
Program Settings, set "Vulkan/OpenGL present method" to "Prefer layered on DXGI Swapchain" **for that game
only**. It gives them the low-latency flip path; set globally it has caused crashes on exit with two monitors.

**Frame limiters** (measured PC latency, 120 Hz, CapFrameX): Reflex + V-Sync/G-SYNC 17.6 ms; NVIDIA
driver cap 19 ms; in-game cap 20 ms; RTSS 20.1 ms; plain V-Sync without G-SYNC 52.1 ms.
Use Reflex first, otherwise the in-game or NVIDIA cap. Avoid plain V-Sync without G-SYNC/FreeSync.
Don't use injection tools (Special K) in anti-cheat games.

**Mouse polling and debounce** (Igor's Lab, NVIDIA LDAT): 1000 Hz minimum (125 Hz adds up to 3 ms);
2000-4000 Hz only if the CPU has headroom; lowest stable debounce (going from 0 to 1 ms debounce cost
0.9 ms at 1 kHz and 2.0 ms at 8 kHz). Plug the mouse straight into a motherboard USB port, not a hub.

## More from the competitive communities (research round 2, Reddit; details in research/round2/C-reddit.md)

**G-SYNC / FreeSync recipe** (measured lowest latency without tearing): G-SYNC on, V-Sync **On in the NVIDIA
Control Panel** (off in game), Reflex On, and an FPS cap of `refresh - refresh^2 / 4096`
(240 Hz -> 226, 165 Hz -> 158, 144 Hz -> 139). In Overwatch 2 that measured 7.5 ms vs 13.7 ms with an RTSS cap.
Leave the GPU ~15-20% headroom under the cap. Competitive players far above the refresh rate can instead run
uncapped with Reflex On + Boost.

**Limiters:** in-game cap or NVIDIA driver cap; if you use RTSS, set it to its "NVIDIA Reflex" limiter mode,
not the default. Never Special K in online games.

**NVIDIA app:** turn off Game Filters and Photo Mode (measured 72 vs 79 vs 83 fps).

**Background apps:** close hardware-monitoring software while playing. MSI Afterburner with GPU power monitoring
cost a 9800X3D 104 vs 153 fps in one game. Lex OS menu 7 warns when these are running.

**After a GPU driver update:** Lex OS menu **C** clears shader caches; play a minute before benchmarking so they rebuild.

**CS2:** repeatable test map: workshop `de_dust2_benchmark` (ID 3240880604). Most old launch options do nothing
now. `-vulkan` is reportedly not allowed on FACEIT.

**Valorant (Unreal Engine 5 since July 2025):** after each update, play one Deathmatch to build the shader cache
before judging performance. VAN 1067 has been fixed for some players by removing an SD card / card reader.

**Call of Duty:** `RendererWorkerCount` around physical cores minus 2, VRAM target 70-80%, Steam voice chat off.

**Apex:** use **DirectX 12**: Respawn's data from over 10,000 players who tried both shows 80% got higher
FPS on DX12 and over 99% got better CPU performance. Launch options `-dev -high +exec autoexec`; video settings
live in `videoconfig.txt`.

**FACEIT:** can force Memory Integrity on per account. Measured cost was small in one CapFrameX test; benchmark
your own games before and after.
