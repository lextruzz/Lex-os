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
