# Lex OS research round 1

Five research passes, each logging every source it actually opened:

| # | Topic | Sources opened | Report |
|---|---|---|---|
| 1 | Gaming OS projects: AtlasOS, ReviOS, winutil, valleyofdoom PC-Tuning, djdallmann GamingPCSetup, Win11Debloat, Sophia, privacy.sexy, tiny11 | 91 | [1-gaming-os-playbooks.md](1-gaming-os-playbooks.md) |
| 2 | Anti-cheat (Vanguard, FACEIT, EAC, BattlEye, Ricochet, Javelin) and Store/Xbox dependencies | 71 | [2-anti-cheat-store-xbox.md](2-anti-cheat-store-xbox.md) |
| 3 | Image builder: tiny11, Schneegans unattend generator, Microsoft Learn, 24H2/25H2 setup | 69 | [3-image-builder.md](3-image-builder.md) |
| 4 | PresentMon, CapFrameX math, NVIDIA Profile Inspector, game configs, timer resolution | 79 | [4-benchmarks-nvidia-games.md](4-benchmarks-nvidia-games.md) |
| 5 | Measured FPS/latency evidence (VBS, mitigations, C-states, interrupts, timers) and BIOS tuning | 71 | [5-latency-evidence-bios.md](5-latency-evidence-bios.md) |
| | **Total** | **381** (362 unique URLs) | |

Each `*-sources.txt` lists the URLs. Sites that blocked automated reading (FACEIT help center,
Phoronix, TechPowerUp, Epic help, Valve wiki and others) are not counted; where a claim relies on a
secondary source, the report says so and marks its confidence.

## What changed in Lex OS because of it

- **FACEIT/Valorant**: Memory Integrity off and hypervisor off moved from Extreme to the new opt-in Max preset, with automatic skips when FACEIT is installed. Fix anti-cheat now writes Microsoft's documented VBS/HVCI keys.
- **Removed as placebo or harmful**: Win32PrioritySeparation 0x26 (Windows default), mouse/keyboard queue 20, dynamic tick off, NetworkThrottlingIndex FFFFFFFF and the MMCSS "Games" values, network interrupt moderation off, NIC interrupt pinning.
- **Changed**: power plan built on Balanced with EPP/throttling/USB3/NVMe changes; CPU idle-disable only with SMT off; Spectre-off skipped on AMD; MSI mode skips devices already on MSI and NVMe; svchost grouping per service with Xbox/Gaming Services excluded; timer service at 0.507 ms.
- **Added**: NVIDIA low-latency profile (merge import with backup), Fault Tolerant Heap off, flip model for windowed games, device power saving off, no peer-to-peer update uploads, maintenance wake-ups off, Edge background off, Sticky Keys popup off, shader-cache Defender exclusions, more telemetry tasks, OEM companion-app auto-install off.
- **Compatibility check**: VBS, IOMMU, hypervisor, UEFI + GPT, Windows build, Exploit Protection, Vanguard-incompatible drivers, kernel stack protection, Smart App Control, Teredo/IPv6, hosts-file blocks, WebView2. New Store & Xbox repair.
- **Image Builder**: answer-file local account, non-fatal component cleanup, edition by EditionId, Widgets/Copilot/Recall/AI policies, device encryption off by default, hash-verified oscdimg download, Windows 11 host check.
- **LexBench**: CapFrameX-exact 1%/0.1% lows and P1, PresentMon 2.3.1+ columns, Reflex PC latency, frame-generation filtering.

# Research round 2 (deep communities)

| # | Topic | New sources | Report |
|---|---|---|---|
| A | Hardcore latency community (Calypto, BoringBoredom, FR33THY, Duckleeng, PC-Tuning scripts, GoInterruptPolicy/TimerResolution issues, LDAT measurements) | 64 | [round2/A-latency.md](round2/A-latency.md) |
| B | Enthusiast forums (Level1Techs, AnandTech, HardForum, Overclockers UK, NTLite, NVIDIA dev forums, Microsoft Q&A, Bitsum...) | 61 | [round2/B-forums.md](round2/B-forums.md) |
| C | Reddit and competitive communities (read through the Arctic Shift Reddit archive) | 79 | [round2/C-reddit.md](round2/C-reddit.md) |
| D | Network stack, NIC drivers, bufferbloat, netcode | 90 | [round2/D-network.md](round2/D-network.md) |
| E | Zen 5 X3D + RTX 50 platform internals, BIOS | 60 | [round2/E-platform.md](round2/E-platform.md) |
| | **Round 2 total** | **354** | |

Many big forums (overclock.net, Guru3D, Blur Busters, TechPowerUp, ElevenForum) block automated reading and
are not counted; snippets from them were only used as leads.

## What changed in Lex OS because of it

- **Removed**: NVIDIA GPU clock lock (`DisableDynamicPstate`; its source guide no longer recommends it, and RTX 50 manages clocks better itself).
- **Changed**: NVIDIA profile leaves V-Sync to the game (Reflex + V-Sync + G-SYNC is lowest latency); CPU idle states never disabled on X3D; fullscreen-optimizations-off moved to Experimental; SysMain only disabled with 16 GB+ RAM; power throttling note made honest.
- **Added**: overlay stutter fix for Discord/Chromium (`OverlayMinFPS=0`), network defaults repair (auto-tuning, RSS), game traffic QoS (DSCP 46), Wi-Fi Maximum Performance in the power plan, NIC selective suspend off and receive buffers raised.
- **New checks**: NVIDIA driver vs Windows update (34 vs 72 FPS measured below 581.94), page file off, dual-CCD X3D readiness, HAGS, leftover MPO kill switch, Windows mouse-stutter update, leftover boot timer overrides (forced HPET measured ~5x worse 99th-percentile frame times), RWEverything driver (anti-cheat block risk).
- **LexBench**: flags captures that went through the desktop compositor instead of independent flip.
- **From Reddit**: monitoring-app warning (Afterburner power monitoring 104 vs 153 fps), 25H2 MPO kill-switch check, lost GPU interrupt pin check, shader cache cleaner (menu C), LexBench displayed-frame pacing, G-SYNC cap formula and more game settings.
- **Docs**: BIOS guide round-2 corrections (AGESA 1.2.7.1, stock PBO limits + CoreCycler, judge by score not clock), Reflex / frame generation / frame limiter / mouse polling guidance, network and router guide.
