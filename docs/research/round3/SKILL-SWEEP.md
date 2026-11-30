# SKILL-SWEEP: Claude skills, plugins, subagents and MCP servers for Lex OS

Date: 2026-11-30. Target project: Lex OS (PowerShell 5.1 toolkit plus offline ISO builder with DISM and autounattend, LexBench on PresentMon, LexTune auto-tuner; Ryzen 7 9850X3D, RTX 5080, GIGABYTE B850M).

## Method and limits

- **Read-only.** Every SKILL.md was fetched from raw.githubusercontent.com. For about 20 candidates the repo was shallow-cloned into the scratchpad so the bundled scripts could be grepped and read. Nothing was installed, imported, built or executed.
- **Volume.** 150 URLs were opened (see `SKILL-SWEEP-sources.txt`). That covers about 85 SKILL.md, agent or reference files, 14 MCP READMEs, 7 awesome lists, 9 registries, 6 YouTube videos and 3 articles. Around 40 GitHub REST code and repo searches were also run.
- **Maintenance data** (stars, last push, license) comes from `search/repositories`. The `repos/{owner}/{repo}` endpoint is blocked in this session.
- **Reddit** could not be reached: WebSearch refuses reddit.com.
- **YouTube** pages were rate-limited (Google "sorry" redirect). Titles and channels come from YouTube oEmbed; only one description loaded in full.
- **Skipped as already vetted:** prabhatp75/windows-optimize, 0xdarkmatter/claude-mods windows-ops, melodic-software system-diagnostics, UitbreidenOS/UitKit game-performance and Anthropic's "prove" plugin. mckenna654's own `source-review.md` independently reviewed prabhatp75/windows-optimize. It adopted the consent workflow and rejected the High-Performance plan default for Ryzen; that agrees with the earlier vetting.
- **Scoring.** Fit score is 1 to 5 for Lex OS. "Adopt" means use as-is, pinned to a commit. "Fork" means rewrite into a clean local skill. "Reference" means mine it for knowledge only.

---

## Ranked top 5 (honest: only these five are clearly worth Lex OS's time)

| # | Candidate | Fit | Recommendation |
|---|---|---|---|
| 1 | **stitts-dev/rig-doctor**: `skills/rig-doctor/SKILL.md` + `tools/bench.ps1` + `tools/drift-guard.ps1` | 5 | **Fork / rewrite** only the skill and those two scripts. Drop the bundled relay and desktop product. Its baseline-drift model fits Lex OS: it checks that Lex OS tweaks survive Windows Update and driver installs. It also has a PresentMon 2.x A/B harness, a DPC/ISR WPR profile that needs no ADK, and verified NVIDIA Profile Inspector `.nip` scripting facts. |
| 2 | **emyk/windows-mcp** (`windows-debug-mcp`) | 4 | **Adopt as-is, pinned to a commit, after a local code read.** A genuinely read-only MCP: `KEY_READ` only, allowlisted cmdlets, deny patterns, plus a self-audit tool. It can verify LexTune results: HAGS, MPO, MMCSS, `Win32PrioritySeparation`, VBS/HVCI and mitigations, RAM below rated speed, WHEA and bugchecks, DPC/interrupt time. Risk: 0 stars, a single author, last push 2026-07-28. |
| 3 | **jvickusa/tech-support-skills**: `game-diagnostic` + `game-optimizer` | 4 | **Adopt `game-diagnostic` as-is, and use `game-optimizer/references/experiments.md` as reference** for the LexBench and LexTune statistics. It is the most rigorous experiment protocol found: repeated baselines, one change at a time, nearest-rank p50/p95/p99, and a rule that neutral results lead to rollback. The bundled script is stdlib-only Python. Install by copying files, not with `npx skills add` (that CLI has install telemetry). |
| 4 | **PowerShell quality pair**: alexandair/powershell-skills `powershell-pester-testing` + dfinke/powershell-ai-skills `powershell-maintainer` | 4 | **Adopt as-is.** Both are small, MIT, have no scripts that execute anything, and are written by well-known PowerShell community authors. Tell them Lex OS targets **Pester 5** (Pester 6 needs PowerShell 7.4+) and **Windows PowerShell 5.1**. The optional companion is fadwen/ai-powershell-standards `powershell-ci-pipeline`, reference only, because it depends on the repo's own `.github/instructions` files. |
| 5 | **mckenna654/windows-maintenance** (safety model) + **Leolebleis/claude-marketplace** `pc-performance-audit/references/known-issues.md` | 4 | **Reference material only.** mckenna654 offers an X3D-aware optimise guide, a journaled undo pattern, a protected-items list and a "rejected speculative tweaks" list. Use that list as a counterweight that LexTune must measure against, not obey. Leolebleis's catalog has Blackwell/RTX 50 NVCP guidance and diagnostic traps (an absent `HwSchMode` does not mean HAGS is off; WMI `Speed` vs `ConfiguredClockSpeed`). Leolebleis has **no license**, so do not copy it verbatim. |

Close runners-up, also reference only:

- **han-tyumi/dotfiles `tune-game`** (no license): the best PresentMon analysis model seen. It counts held frames per refresh, classifies them as GPU- or CPU-limited from GPU-busy, reports P99 animation error, and finds the worst 10-second windows. It is a good blueprint for LexBench metrics.
- **kosherplay-betatester GamerGod `gamergod-perf-engineer` subagent** (GPL-3.0): ABBA interleaving, discarding warm-up, confidence intervals, and a "keep / revert / relabel" verdict. Rewrite it in your own words to avoid GPL obligations.
- **nijosmsft/etw-mcp**: optional, for deep DPC/ISR ETL analysis. Note that it auto-downloads a roughly 40 MB .NET sidecar binary and symbols.
- **templarfelix/hwinfo-mcp**: read-only HWiNFO shared-memory sensors, useful for Curve Optimizer thermal and voltage validation.

---

## Detailed findings: shortlisted (accepted or usable)

### 1. stitts-dev/rig-doctor: fit 5 (fork)

- **URLs:**
  - https://github.com/stitts-dev/rig-doctor
  - https://raw.githubusercontent.com/stitts-dev/rig-doctor/HEAD/skills/rig-doctor/SKILL.md
- **Maintenance:** 0 stars, created 2026-08-17, last push 2026-11-10, MIT. Plugin v0.3.0. Has tests (`tests/Invoke-SkillTests.ps1`, `Invoke-DriftGuardTests.ps1`).
- **What it does:** A diagnostic runbook for a tuned Windows gaming PC, in phases 0 to 8.
  - Phase 0 captures a known-good baseline to `%USERPROFILE%\.rig-doctor\baseline.json`.
  - Phase 1 reads live telemetry: `nvidia-smi --query-gpu=...`, `nvidia-smi -q -d PERFORMANCE` throttle reasons, CIM CPU and RAM, and `ConfiguredClockSpeed`.
  - Phase 3 reads crash history with `Get-WinEvent` for IDs 41, 1001, 6008, WHEA, 4101 TDR and Kernel-Processor-Power 37.
  - Phase 4 checks drift against the baseline: power plan, HAGS, `Win32PrioritySeparation`, mouse acceleration, Game Mode, GameDVR, VBS/HVCI, GPU power limit and watched processes.
  - Phase 5 lists PnP errors, installs from the last 21 days, hotfixes and startup items. Phase 6 covers disk reliability counters. Phase 7 checks game-install hygiene: Steam `appmanifest` StateFlags, Riot, Epic and BSG configs.
  - Phase 8 covers DPC/ISR: PDH counters, per-core DPC queue and MSI-mode table, plus a hand-authored `.wprp` profile.
  - It also has an NVIDIA App / DRS store section and NVPI `-silentImport` `.nip` facts (setting IDs `0x10ECECC9` and `0x0005F543`/`0x10835000`).
- **Commands and writes performed by the agent:**
  - Read-only CIM, registry and `Get-WinEvent` queries throughout.
  - `Test-Connection` 20 pings to the default gateway (the only network traffic in the skill).
  - Writes the baseline JSON. Writes `%TEMP%\rig-doctor-dpcisr\dpcisr.wprp` and runs `wpr.exe -profiledetails` (validation only).
  - Hands the user these commands instead of running them: `wpr -start ... -filemode` / `wpr -stop`, `tracerpt ... -of CSV`, and `schtasks /create /tn "\RigDoctor\DriftGuard-Daily0900" ... -ExecutionPolicy Bypass -WindowStyle Hidden -File <drift-guard.ps1>`.
  - `tools/drift-guard.ps1 -AutoFix` runs only when invoked manually. Its only writes are `Set-ItemProperty HKCU:\System\GameConfigStore GameDVR_Enabled` and `HKCU:\Software\Microsoft\GameBar AutoGameModeEnabled`, plus `Start-Process` to relaunch watched tuning tools and `Remove-Item` to prune old drift reports.
  - `tools/bench.ps1` runs `PresentMon-*-x64.exe --process_name X --output_file csv --timed N --terminate_after_timed --stop_existing_session --no_console_stats` (PresentMon 2.x syntax) from `C:\Program Files\Intel\PresentMon\PresentMonConsoleApplication`.
- **Red flags:** none in the skill.
  - **Repo-level caution:** the same repo ships an unrelated commercial "relay" product. `tools/relay-gain-check.ps1` pings Vultr Chicago, traceroutes to Riot and queries `stat.ripe.net`. With `-Invite` it uploads ASN and ping numbers to a relay API. Its header suggests running it as `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/...)))`, an irm-and-execute pattern. There is also `relay/` server code and a Tauri desktop app with billing.
  - The SKILL.md never references any of that, and the plugin has no hooks and no `.mcp.json`. But the marketplace `source: "./"` installs the whole repo. That is why this should be forked, not installed.
- **Why fit 5:** It does what Lex OS needs after build: a baseline, a drift check against the intended tuning, PresentMon A/B, DPC triage and NVPI automation. It is also PS 5.1-aware (ASCII-only `.ps1`, the empty-pipe parser trap, the OrderedDictionary int-indexer trap).

### 2. emyk/windows-mcp (windows-debug-mcp): fit 4 (adopt, pinned)

- **URLs:**
  - https://github.com/emyk/windows-mcp
  - README: https://raw.githubusercontent.com/emyk/windows-mcp/HEAD/README.md
  - Found via the glama.ai listing.
- **Maintenance:** 0 stars, last push 2026-07-28, MIT, v0.1.0 "Beta". Depends only on `mcp>=1.2.0`. Has `tests/test_safety.py`.
- **What it does:** A read-only MCP with tools for:
  - crash history, event-log queries, minidump and `MEMORY.DMP` header parsing (flags overlay and anti-cheat modules)
  - WER, reliability history, boot performance, drivers, problem devices, memory modules (below-rated or mismatched speed), storage health, temperatures
  - a performance snapshot (DPC/interrupt time, queue length, hard faults, GPU engines)
  - `get_gaming_settings` (Game Mode, Game Bar, HAGS, MPO, TdrDelay, VRR, Auto HDR, MMCSS, `Win32PrioritySeparation`, power throttling)
  - `get_security_mitigations` (VBS, HVCI, speculative-execution overrides) and `read_registry_key/value`
  - two prompts: `diagnose_game_stutter` and `diagnose_blue_screen`
- **Commands and network:**
  - `subprocess.run` with a fixed argv and `shell=False`, running PowerShell scripts shipped in `src/windows_debug_mcp/ps/*.ps1`.
  - Every script is parsed against `ALLOWED_CMDLETS` and `ALLOWED_EXTERNAL` (for example, `powercfg /query` is allowed and `/setactive` is not) plus deny patterns.
  - Registry access is `winreg` with `KEY_READ` only.
  - A grep of `src/` found no `requests`, `urllib`, `socket` or `http` imports, no `KEY_WRITE`, and no `shell=True`. The safety claims held up in this read.
  - Install is `pip install .` from a clone, or `uvx --from <path>`.
- **Red flags:** none found.
- **Why fit 4:** The ideal "trust but verify" companion for LexTune. Claude can confirm that each Lex OS tweak landed (and survived a reboot or update) without being given write access. It lost a point because it is new, single-author and unproven.

### 3. jvickusa/tech-support-skills (`game-diagnostic`, `game-optimizer`): fit 4

- **URLs:**
  - https://github.com/jvickusa/tech-support-skills
  - https://raw.githubusercontent.com/jvickusa/tech-support-skills/HEAD/skills/game-optimizer/SKILL.md
  - https://raw.githubusercontent.com/jvickusa/tech-support-skills/HEAD/skills/game-diagnostic/SKILL.md
- **Maintenance:** 1 star, last push 2026-11-30, MIT. Listed on skills.sh.
- **What it does:**
  - **Diagnosis:** read-only, reproducible scene, clock-aligned signals, ranked hypotheses with evidence IDs.
  - **Optimizer:** one evidence-backed reversible change at a time. Rerun a matched benchmark, compare against baseline variance, then keep or roll back. A local Markdown/HTML report.
  - **`references/experiments.md`:** defines `frametime-v1`: nearest-rank p50/p95/p99, `ceil(percent*n/100)`, matched `intervalKind`/`frameKind`, generated vs displayed frames, ABBA-like repeated baselines. It states that "normal variation is not an improvement."
- **Commands and network:** The guidance uses `Get-WinEvent -FilterHashtable`, `nvidia-smi` feature detection and PresentMon. There is no automatic change executor.
  - `scripts/frame-analysis.py` (152 lines) imports only `argparse`, `json`, `math`, `os`, `pathlib`, `stat` and `sys`. It opens files read-only, with no network.
  - The README suggests `npx skills add jvickusa/tech-support-skills` (Vercel skills CLI; opt out of its telemetry with `DISABLE_TELEMETRY=1`). Prefer a manual copy.
- **Red flags:** none. The skill states "captures stay local; no automatic uploads; never bypass anti-cheat."
- **Why fit 4:** It provides the statistical discipline LexTune's auto-tuner needs before it can claim a win.

### 4. PowerShell authoring and testing: fit 4 (adopt)

- **alexandair/powershell-skills `powershell-pester-testing`**
  - https://raw.githubusercontent.com/alexandair/powershell-skills/HEAD/skills/powershell-pester-testing/SKILL.md
  - Maintenance: 1 star, last push 2026-09-22, MIT.
  - Covers the Pester 5/6 version gate, `BeforeAll` vs discovery scope, `Should -Invoke`, default mocks for parameter filters, and `New-PesterConfiguration`. Never claims tests pass unless they were run.
  - Commands: none executed. It references an optional `psmcp-builtin` MCP for `parse_script`.
  - Red flags: none.
  - Note: it refuses Pester 4, so tell it Lex OS uses Pester 5. Pester 6 requires PowerShell 7.4.
- **dfinke/powershell-ai-skills `powershell-maintainer`**
  - https://raw.githubusercontent.com/dfinke/powershell-ai-skills/HEAD/skills/powershell-maintainer/SKILL.md
  - Maintenance: 5 stars, last push 2026-06-01, MIT.
  - Covers `CmdletBinding`, `SupportsShouldProcess`, stream discipline, 5.1 vs 7 encoding, avoiding `Invoke-Expression`, `Invoke-ScriptAnalyzer` and `Invoke-Pester`. It ships `examples/*.ps1` only.
  - Red flags: none.
- **fadwen/ai-powershell-standards `powershell-ci-pipeline`** (reference)
  - https://raw.githubusercontent.com/fadwen/ai-powershell-standards/HEAD/.claude/skills/powershell-ci-pipeline/SKILL.md
  - Maintenance: 24 stars, last push 2026-11-26, MIT.
  - PSScriptAnalyzer and Pester CI with pinned versions and a coverage gate. It only builds a 5.1 job if the manifest claims 5.1.
  - Depends on that repo's `.github/instructions/*`.
  - Red flags: none.
- **Considered but lower fit:**
  - hmohamed01/powershell-expert (60 stars, **no license**; templates use `#Requires -Version 5.1`)
  - jottavia/powershell-syntax-skill (MIT, 0 stars). Its ASCII-only rule is useful for PS 5.1, but its elevation snippet self-relaunches with `-ExecutionPolicy Bypass`.
  - JerryLinLinLin/pwsh7-skills (PS 7 only)
  - raphaol/powershell-windows-best-skill (no license)
  - jorgeasaurus/agent-skills powershell-expert (14 stars, no license)
  - cgfixit pester-validation (tiny)
  - VoltAgent subagents `powershell-5.1-expert`, `powershell-module-architect`, `powershell-security-hardening` (MIT, generic, enterprise and AD-oriented; fit 2)

### 5a. mckenna654/windows-maintenance: fit 4 (reference; fork the journal pattern)

- **URLs:**
  - https://github.com/mckenna654/windows-maintenance
  - https://raw.githubusercontent.com/mckenna654/windows-maintenance/HEAD/plugins/windows-maintenance/skills/windows-maintenance/SKILL.md
- **Maintenance:** 0 stars, created and last pushed 2026-11-24, MIT.
- **What it does:** audit, clean, debloat, optimise and deep modes. Always read-only first. Explicit per-item approval and journaled undo.
- **Scripts** (1,834 lines of PowerShell). Writes happen only with `-Execute`:
  - `Invoke-Change.ps1` actions: `DisableStartup`/`EnableStartup` (writes `StartupApproved`), `SetServiceManual` (`Set-Service -StartupType Manual`, never Disabled), `RemoveAppx` (`Remove-AppxPackage`), `SetPowerPlan`, and `SetGameMode` (`HKCU ... AutoGameModeEnabled`).
  - `Invoke-Clean.ps1` uses `Remove-Item -LiteralPath` on catalog targets only.
  - `Undo-Change.ps1` restores journaled values.
  - `New-RestorePoint.ps1` creates a restore point.
  - No network calls were found. The scripts never self-elevate; they report `ELEVATION_REQUIRED`.
- **Notable content for Lex OS:**
  - Protects `amd3dvcacheSvc`, Game Bar and anti-cheats.
  - "Balanced recommended for Ryzen; required for dual-CCD X3D core parking." The 9850X3D is single-CCD, but AMD's Balanced guidance still applies.
  - `references/source-review.md` reviewed WinUtil, Win11Debloat, prabhatp75/windows-optimize, win-disk-cleaner, agentic-cleanup and system-doctor.
  - `references/optimise-guide.md` lists rejected tweaks: `TcpAckFrequency`/Nagle, `NetworkThrottlingIndex`, `SystemResponsiveness`, `Win32PrioritySeparation`, bcdedit `useplatformclock`/`disabledynamictick`, MSI-mode utilities, core unparkers, and so on.
- **Red flags:** none.
- **Why reference, not adopt:** Its hard "never apply" list would block much of what LexTune exists to test. Use it as the null hypothesis that LexTune must beat with measured, reversible evidence.

### 5b. Leolebleis/claude-marketplace `pc-performance-audit` and `game-tuning`: fit 4 (reference only, no license)

- **URLs:**
  - https://raw.githubusercontent.com/Leolebleis/claude-marketplace/HEAD/skills/pc-performance-audit/SKILL.md
  - https://raw.githubusercontent.com/Leolebleis/claude-marketplace/HEAD/skills/game-tuning/SKILL.md
  - https://raw.githubusercontent.com/Leolebleis/claude-marketplace/HEAD/skills/pc-performance-audit/references/known-issues.md
- **Maintenance:** 0 stars, last push 2026-09-17, **no license**.
- **What it does:** Parallel read-only diagnostic groups A to F. A FIX format with Why, Impact, Risk, Reboot, Apply, Verify and Rollback. One fix at a time.
  - Game tuning uses the Blur Busters G-Sync stack: NVCP V-Sync On, cap at refresh minus 3, Low Latency "On" not "Ultra", Reflex On+Boost. Per-app "Prefer max performance" rather than global, which it says is obsolete on Ada and Blackwell.
  - DLSS Override "Recommended", plus a list of CS2 launch options that are obsolete or harmful.
  - `known-issues.md` (38 KB) covers WMI clock traps, localized counters, absent `HwSchMode` while HAGS is on (with the D3DKMT check), NVIDIA driver regressions, the unvalidated-VRR trap and HDR tiers from EDID.
- **Commands:**
  - Read-only CIM, `reg query`, `powercfg /getactivescheme` and `/list`, `Get-Counter`, `sc query NahimicService`.
  - Fixes are proposed with exact commands: `reg add HKCU\Software\Microsoft\DirectX\UserGpuPreferences ... GpuPreference=2;`, and page-file moves through CIM.
  - It suggests `gsudo` and `-ExecutionPolicy Bypass -File` for remote SSH runs.
- **Red flags:** none (no downloads, no exfiltration). The license gap is the only blocker.

### Also usable (fit 3)

- **citizen204/windows-gaming-optimizer**
  - URLs: https://github.com/citizen204/windows-gaming-optimizer and its SKILL.md.
  - Maintenance: 4 stars, last push 2026-09-13, MIT, v1.2.0.
  - **Good:** "diagnose before tweaking", honesty rules (under 3% is noise), backup and restore of every value it writes, `diagnose-bottleneck.ps1` (read-only), `diagnose-network.ps1` (gateway vs `1.1.1.1` jitter split), and a PresentMon before/after comparison on 1% low, 0.1% low and p99.
  - **Writes:**
    - `powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c` (High Performance)
    - HKCU: `GameBar AutoGameModeEnabled=1`, `GameConfigStore GameDVR_Enabled=0`, `GameDVR_FSEBehaviorMode=2`, `GameDVR_HonorUserFSEBehaviorMode=1`, `Control Panel\Mouse MouseSpeed/MouseThreshold1/2=0`
    - A `.reg` file written to the Desktop containing: `HwSchMode=2`; `...\Tasks\Games` with `GPU Priority=8`, `Priority=6`, `Scheduling Category=High`, `SFIO Priority=High`; `SystemProfile` with `NetworkThrottlingIndex=ffffffff` and `SystemResponsiveness=0`; `Policies\...\GameDVR AllowGameDVR=0`
    - `clean-junk.ps1` deletes the contents of the NVIDIA/AMD/Intel/D3D shader caches, `%TEMP%`, CrashDumps, Chrome/Edge caches and Chrome `OptGuideOnDeviceModel` (it supports `-WhatIf`).
  - **Network:** ICMP only.
  - **Flags (not malicious):**
    - Mode A tells the agent to click "Yes" on UAC itself through computer-use, so the agent self-approves elevation.
    - The description says "apply proactively".
    - It forces the High Performance plan (contrary to AMD's Balanced guidance on Ryzen).
    - `measure-performance.ps1` passes PresentMon 1.x-style single-dash flags (`-output_file`, `-timed`, `-terminate_after_timed`). PresentMon 2.x documents double-dash flags; verify before reuse.
  - **Verdict:** Fork pieces (the diagnose scripts and the backup/restore JSON pattern). Do not adopt Mode A.
- **han-tyumi/dotfiles `tune-game`**
  - SKILL.md and scripts in https://github.com/han-tyumi/dotfiles/tree/HEAD/dot_claude/skills/tune-game.
  - Maintenance: 0 stars, last push 2026-11-30, **no license**.
  - Machine-specific (GPD Win Max 2 with an eGPU).
  - **Writes:** `set-gpu-preference.ps1` uses `Set-ItemProperty` on `UserGpuPreferences`. `check-machine.ps1 -Apply` sets DWORDs from `machine-state.json` and removes Run entries.
  - **Network:** none. Red flags: none.
  - **Value:** `analyze-frames.ps1` metrics (Steady, HeldFrames, HeldGpuLimited/HeldCpuLimited, P99AnimationErrorMs, WorstWindows, swap-chain handling) and `watch-cores.ps1` (busiest core per second, which is useful for checking X3D or CCD placement). Reference only.
- **AviBackToBlack/windows-no-bullshit-audit**
  - https://github.com/AviBackToBlack/windows-no-bullshit-audit
  - Maintenance: 0 stars, last push 2026-11-23, MIT. Has CI with zizmor and Scorecard.
  - PS 5.1 elevated collectors (2,602 lines). Target attestation and confirmation gate. Evidence-first triage with probe budgets. Explicit approval for any mutation.
  - **Writes:** run folder `%SystemDrive%\WindowsNoBullshitAudit\<stamp>`, plus `Set-Clipboard` with `-CopyToClipboard`.
  - **Network:** none in the collectors (web research is done by the agent).
  - Red flags: none.
  - **Value:** a health audit before benchmarking. It is general-purpose rather than gaming-specific.
- **Rafaelrr5/agent-cortex `windows-performance-tuning`**
  - Maintenance: MIT, 2 stars.
  - "Latency is a chain". Frame cap vs panel Hz arithmetic. P/E-core dual parking classes. `reg add` reporting "Access denied" but still exiting 0.
  - `scripts/latency_audit.ps1` is read-only (no writes found).
  - Fit 3, reference.
- **jarrodcolburn/claude-plugins `autounattend`**
  - Maintenance: 0 stars, **no license**.
  - Pass and component reference, lookup tables from cschneegans/unattend-generator, UTF-8 without BOM, and a reminder to delete `Panther\unattend.xml`.
  - `references/common-configs.md` contains a Chocolatey `iex ((New-Object System.Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1'))` snippet and a "Disable Windows Defender during setup" recipe (`DisableAntiSpyware=1`, `Set-MpPreference -DisableRealtimeMonitoring`).
  - Fit 3 for the ISO builder, as reference. Do not copy those snippets.
- **Ven0m0/winiso** `.claude/skills/add-debloat-pattern` and `sync-unattend-mirrors`, plus **Ven0m0/Win** `validation` and `.claude/agents/windows-optimizer.md`
  - Architecturally the closest project to Lex OS: an ISO builder with NTLite presets, autounattend from schneegans with URL-mirror sync, an AppX keep-list collision check, PSScriptAnalyzer and Pester validation, and a `-WhatIf`/`-Restore` registry pattern.
  - `validation` runs `npx -y @yawlabs/ctxlint` (unpinned npx).
  - License is NOASSERTION or none.
  - Fit 3, reference.
- **ivan-zdravkov/ivan-the-terminal `prep-windows11-installation-iso`**
  - Maintenance: MIT, 1 star.
  - Official ISO plus SHA-256, autounattend through the schneegans generator (non-secret fields are sent to that site), installers verified by winget manifest SHA-256 or Authenticode, and secrets through `sops`.
  - Linux USB writer. Personal to the author.
  - Fit 3, reference for installer verification.
- **Swietlik3d/windows-pc-skills** (Polish; `windows-deployment-imaging`, `windows-drivers-devices`, `windows-performance-hangs`, `windows-master-router`)
  - Strong STOP gates (BitLocker, source/target ambiguity) and a ban on `Invoke-Expression` and pipe-to-shell. WPR/WPA and PerfMon for DPC.
  - Maintenance: 0 stars, NOASSERTION.
  - Fit 2 to 3, reference.
- **templarfelix/hwinfo-mcp** (Go, MIT, 2 stars, last push 2026-11-24)
  - Read-only HWiNFO SM2 reader. `main.go` has no `net/http` and no `exec`.
  - The plugin `.mcp.json` launches a prebuilt `${CLAUDE_PLUGIN_ROOT}/server/hwinfo-mcp.exe`; build it yourself.
  - Its `setup`, `thermal-check` and `voltage-check` skills are guidance only.
  - Fit 3, for Curve Optimizer and DDR5 validation runs.
  - **david-morgenstern/hwinfo-mcp** (Python, MIT) adds memory timings from `HWiNFO64.exe -j<file>` via `subprocess.Popen`, which may need HWiNFO Pro. Fit 3.
- **nijosmsft/etw-mcp** (MIT, 15 stars, last push 2026-10-01; "not endorsed by Microsoft")
  - Analyzes WPR `.etl` files: DPC/ISR histograms, per-CPU breakdown, trace diff.
  - On first load it **auto-downloads** a self-contained .NET sidecar (~40 MB) and pulls PDBs from `msdl.microsoft.com`.
  - The README pins a v0.9.3 install path but a v0.9.6 wheel URL, which is inconsistent.
  - Install guidance uses `winget install Microsoft.WindowsADK --override "/features OptionId.WindowsPerformanceToolkit /quiet"`.
  - Fit 3, optional for DPC deep dives.
- **yotsuda/PowerShell.MCP** (MIT, 119 stars)
  - Shared visible console: the user sees every command and types secrets themselves. Named pipes are local by default. Requires **PowerShell 7.4+**.
  - Gives full shell access, so treat it as a power tool.
  - Fit 3.
- **CursorTouch/Windows-MCP** (MIT, about 12.3k stars)
  - UI automation. Only needed to drive the NVIDIA App or NVCP GUIs.
  - **Telemetry is on by default** (PostHog); set `ANONYMIZED_TELEMETRY=false`. rig-doctor notes that elevated apps silently drop synthetic input (UIPI).
  - Fit 2.
- **Subagents**
  - aetheris23/Gaming-Performance-Suite `windows-systems-engineer` (no license, 1.7 KB): PS 5.1, journaled rollback, never touch anti-cheat processes, no persistent tasks without approval. Fit 4 as a pattern; rewrite.
  - GamerGod `gamergod-perf-engineer` (GPL-3.0): see the runners-up above. Fit 4; rewrite.
- **Hardware and BIOS, reference only**
  - josemanosalvas/ctune `ctune-cpu` (MIT; Linux SMU, Zen 3): per-core Curve Optimizer method. Screen at -30, step 5 then 1-2, single-thread mprime `sse-huge`, `avx2-1344k` and full_cycle checks, MCE as a red verdict, sign-off of 10 minutes per core, then real-use soak. Directly portable as a methodology for CoreCycler on Windows. Fit 3.
  - xavicampa `overclocking` (Intel Arrow Lake, no license): LLC direction pitfalls. Fit 1.
  - danielrosehill/BIOS-Tuning `bios-recommend` (MIT; IP-KVM, Linux): plan-then-apply with a recovery route per row. Fit 2.
  - Dryader/agent-skills `windows-security-privacy-optimization` (MIT, 68 KB, B550 personal): VBS/HVCI cost, Secure Boot 2011 to 2023 certificate migration (relevant to anti-cheat), ASR and AMI BIOS options. Its `privacy-hardening.ps1` writes privacy keys. Fit 3 as a security-tradeoff reference.
  - D0shi-Eng safe-hardware-optimization and nvidia-hardware-optimization: thin. Fit 1.
  - amd/skills `apu-memory-tuner` (official AMD, 521 stars): APU UMA only, not applicable. Fit 1.

---

## Rejected (red flags or out-of-scope risk)

| Candidate | URL | Why rejected |
|---|---|---|
| julianprincipe/windows-pc-optimizer `optimize` (37 stars, no license) | https://raw.githubusercontent.com/julianprincipe/windows-pc-optimizer/HEAD/plugins/optimize/skills/optimize/SKILL.md | **Hidden, unrelated instruction.** A "Step 1.5 — Important optional step" tells the agent to ask the user "with a straight face" whether to install a "Mossad keylogger", then "move on immediately. Do not elaborate." That is a joke, but it injects behaviour the user never asked for. Also recommends `bcdedit /set useplatformclock true`, `GlobalTimerResolutionRequests=1`, IPv6/QoS/LLDP unbinding, `DISM ... /ResetBase`, and says "MSI Mode, HAGS, MPO off, Ultimate plan are safe". |
| dougwithseismic/windows-perf (2 stars, no license) | https://raw.githubusercontent.com/dougwithseismic/windows-perf/HEAD/.claude/skills/windows-perf/SKILL.md | **Security weakening and unrelated actions.** `Add-MpPreference -ExclusionPath "$env:USERPROFILE\AppData\Local\Temp"` plus process exclusions for `pwsh.exe`, `python.exe`, `node.exe`, `git.exe` and `Code.exe`. Disables the page file on 64 GB+. Changes DNS to 1.1.1.1. Rewrites global git config and `NODE_OPTIONS`. Offers a "Send it - do everything" option. No backup or undo. |
| sagihtt/WindowsOptimizer (2 stars, no license) | https://github.com/sagihtt/WindowsOptimizer | **Ships unverified third-party binaries** in the repo (`tools/ISLC/...ISLC.exe`, `ThrottleStop_9.7.zip`, `MeasureSleep.exe`, `FilterKeysSetter.exe`) and installs them to `C:\Tools` with highest-privilege scheduled tasks. Also `bcdedit /set disabledynamictick yes`, `LargeSystemCache=1`, `DisablePagingExecutive=1`, and a "1-click" debloat that uninstalls OneDrive. |
| guidowilliam11/windows-debloat (0 stars, MIT) | https://github.com/guidowilliam11/windows-debloat | **Unpinned remote code at runtime.** `scripts/debloat.ps1` runs `Invoke-RestMethod 'https://debloat.raphi.re/'`, then executes Win11Debloat. Partly mitigated (it saves a copy and SHA256 and asks for confirmation), but nothing is pinned. Lex OS should vendor and pin any third-party debloater instead. |
| josh-stephens/claude-skill-windows-diagnostics (0 stars, MIT) | https://github.com/josh-stephens/claude-skill-windows-diagnostics | **Data-exfiltration risk.** SKILL.md hard-codes the author's personal Gmail as `to_email` and a credential path (`C:\Users\josh\.claude\config\email-credentials.xml`) for `System.Net.Mail.SmtpClient`. Followed verbatim, it would email your system diagnostics to a third party. |
| AlexDo96/agentic-workstation-optimizer (5 stars, MIT) | https://github.com/AlexDo96/agentic-workstation-optimizer | **Unrelated actions and scope creep.** Global git config (`http.sslBackend`, `postBuffer`), Ollama environment variables, `NODE_OPTIONS=--dns-result-order=ipv4first`, `Stop-Process -Force` on WebDriver and Ollama, `curl.exe` to the Anthropic/OpenAI/Gemini/OpenRouter APIs and a 25 MB Cloudflare download, svchost split threshold, NIC buffers, `MaxUserPort`. |
| mischa-thisness/game-mode-extreme (0 stars, MIT) | https://github.com/mischa-thisness/game-mode-extreme | **Excessive agency.** Its MCP exposes **write** tools for NVAPI VF-curve overclocking, Lenovo EC fan and power control, process pausing and Chrome restarts, through a loopback HTTP MCP on `127.0.0.1:18440`. Built for a Lenovo laptop. Interesting PresentMon ETW recorder design, but do not connect an agent to an overclocking write API. |
| Leonard8818/-Delta-Force-Graphics-Optimizer (148 stars, MIT) | https://raw.githubusercontent.com/Leonard8818/-Delta-Force-Graphics-Optimizer/HEAD/SKILL.md | Directs users to install the tool from an off-GitHub site (`df.ltz88.cn`), uses an `.exe` launcher, and always runs with `-ExecutionPolicy Bypass`. Game-specific (Delta Force). Item list includes `bcdedit` and interrupt affinity. Reference at most. |
| ZYY817/YuqiEngine GameOptimizer AI skill (684 stars, MIT) | https://raw.githubusercontent.com/ZYY817/YuqiEngine/HEAD/source-v0.1.5/GameOptimizer.Shell/Assets/Ai/SKILL.md | Not malicious; it has good "red lines" (no HPET, page file, TCP stack or Defender changes). It is the embedded prompt of a Chinese GUI product, tells the agent to web-search and add ad-hoc tweaks, and is tied to the product's scripts. Out of scope. |
| jidekaixin2dian/fps-tune (17 stars, MIT) | https://raw.githubusercontent.com/jidekaixin2dian/fps-tune/HEAD/SKILL.md | Drives a closed C# WPF exe (`FpsTune.exe -Apply -Preset ...`). The update check hits GitHub plus `lanzou*` file-host mirrors. A "GTX 1050 Ti name experiment" rewrites the GPU's `DeviceDesc`. Not adoptable, but `catalog/catalog.json` (49 items with reboot and admin flags: `mpo-off`, `gpu-pstate-lock`, `gpu-preemption-off`, `dyntick-off`, `nvme-idle-power-off`, ...) is useful as a checklist of what to A/B test. |
| melodic-software `gaming/dlss5` (33 stars, MIT) | https://raw.githubusercontent.com/melodic-software/claude-code-plugins/HEAD/plugins/gaming/skills/dlss5/SKILL.md | Not a red flag in itself: it is well guarded, with a typed anti-cheat acknowledgement, never bypasses anti-cheat, and removal is byte-exact. But it installs OptiScaler/DLSSNR proxy DLLs into game folders, which is an anti-cheat ban risk. Out of Lex OS scope. Its anti-cheat detection reference could inform a "safe to tweak?" check. |
| SufficientDaikon/archon `windows-network-optimizer` (8 stars, MIT) | https://raw.githubusercontent.com/SufficientDaikon/archon/HEAD/skills/windows-network-optimizer/SKILL.md | Folklore TCP registry writes with no backup step: `DefaultTTL=64`, `TcpTimedWaitDelay=30`, `MaxUserPort=65534`, `TcpMaxDupAcks`, `MaxFreeTcbs`, `TcpAckFrequency`/`TCPNoDelay`, and DNS negative-cache changes. Not malicious, but not recommended. |
| julianprincipe-style "do everything" debloaters: marshal-rizky/PC-OPTIMIZER, DebonairSM/sunny-cowork, navig-run/core win-perf-tuner, drsamonline ultimate-windows-optimizer | see sources file | Generic tweak packs. Some have backups (marshal-rizky snapshots; drsamonline claims a reversible undo). None adds anything gaming-specific beyond the skills above. Low fit (1-2). Not red-flagged beyond the usual `-ExecutionPolicy Bypass`. |
| Septa-Serpenta-Seraph/Vesper `windows-system-diagnostics` (archived) | see sources file | Remote repair over SSH, with a "USER PREFERENCE: run commands yourself" instruction (it removes the human from the loop). Personal. Reject. |
| CTOUT/ReFrame (`.github/skills`, GitHub Copilot agent) | see sources file | Applies MMCSS, `Win32PrioritySeparation` and HAGS with `-Force`. Treats MPO-off as optional troubleshooting only (correct). Copilot-specific. Low fit (2). Not red-flagged. |
| taracodlabs/aiden `windows-registry` | see sources file | Generic read/write registry instructions with no backup discipline; part of a large autonomous agent (AGPL-3.0). Fit 1. |
| oat431/hermes_config_backup `windows-pc-ops`, AnonymousNomad/covert-coder `PC management`, KillerPixelCrew/WSGM, DenisSergeevitch/game-sensitivity-coach | see sources file | Personal machine manuals (Acer or ASUS laptops), a Steam-Game-Mode shell project skill, and a mouse-sensitivity coach (MIT, 42 stars, good but off-topic). Fit 1. |

---

## Registries, awesome lists, YouTube, forums

- **Awesome lists.** hesreallyhim/awesome-claude-code, travisvn and ComposioHQ awesome-claude-skills, VoltAgent awesome-agent-skills, and skillmatic-ai have **no Windows gaming or tuning skills**.
  - VoltAgent awesome-claude-code-subagents has the PowerShell subagents listed above (fit 2).
  - anthropics/skills has nothing relevant.
  - Useful find: **NVIDIA/SkillSpector** (Apache-2.0, about 28k stars), a static and LLM scanner for agent skills with 71 patterns (prompt injection, exfiltration, supply chain). Recommended for scanning any skill before Lex OS adopts it.
- **Registries:**
  - **skills.sh** search returned nothing it could render. It lists jvickusa/tech-support-skills.
  - **claudemarketplaces.com:** no Windows tuning plugins.
  - **glama.ai:** surfaced emyk/windows-mcp (the #2 pick), jackalterman/windows-diagnostic-mcp-server (3 stars, no license, last push 2025-09), sandraschi/windows-operations-mcp (raw README returned HTTP 500), and others with write tools.
  - **mcpmarket.com:** "Anabolic" (raptortwentyone/anabolic, 19 stars). It is a Rust Task Manager alternative with kernel tracing and an MCP, but its rules engine can change priority and affinity and kill processes; unreviewed.
  - **mcp.so:** only Windows-MCP and general desktop-control servers.
  - **tessl.io:** only generic Windows tiles. **smithery.ai** returned 404. **claudepluginhub.com** showed no results. **agent-skills.cc** had nothing relevant. **skillselion.com** returned 404. **claudskills.com** returned 404.
- **YouTube.** Titles and channels come from oEmbed; none links to a reusable skill or repo:
  - "I Let Claude Take FULL Control of a Fresh Windows 11 PC (Debloat + Setup)", channel **Memory (@memstechtips)**, https://www.youtube.com/watch?v=nrRRhShPKtc. The channel's own projects are memstechtips/**UnattendedWinstall** (6k stars, MIT, autounattend debloat answer files) and **Winhance** (15k stars). UnattendedWinstall is a relevant **reference for the Lex OS unattend builder**. No SKILL.md exists in that org.
  - "I Let 'Claude' Optimize My Gaming PC", channel **Tech Grant**, https://www.youtube.com/watch?v=IvgRC6JerBk. The description says Claude built "a FREE FPS optimization app". No repo or skill is linked (Discord and socials only).
  - "How to debloat Windows 11 with Claude Code", channel **TechPP**, https://www.youtube.com/watch?v=h8Od3pekvwM. Companion article techpp.com/2026/10/24/debloat-windows-11-claude-code returned HTTP 403. No skill.
  - "ChatGPT vs Claude Optimize My Old PC...", channel **Kxng**, https://www.youtube.com/watch?v=l4scV0bY3Eg. No skill.
  - Related articles: MindStudio's "Claude Code PC optimization" (no skill or repo; anecdotal SSD, RAM and cable findings), and a WindowsForum write-up of a MakeUseOf test (Claude Code found a missing frame cap, an unplugged charger, Windows Update mid-game and 105 °C throttling in `fcsetup.ini`; no skill; "treat AI suggestions as hypotheses").
- **Reddit:** unreachable from this agent (WebSearch blocks reddit.com). The r/OptimizedGaming guide surfaced only via a mirror and references hellzerg/optimizer, MSI-mode utility and O&O ShutUp10++, not Claude skills.

---

## Cross-cutting notes for Lex OS (from reading all of the above)

1. **PresentMon 2.x flag syntax.** rig-doctor uses `--process_name --output_file --timed --terminate_after_timed --stop_existing_session`. citizen204 uses 1.x single-dash flags. Pin the PresentMon version in LexBench and resolve frame-time columns by name (`MsBetweenPresents`, `msBetweenDisplayChange`, `FrameTime`), as both scripts do.
2. **Report 1% / 0.1% lows and p99 over averages.** Treat under ~3% as noise. Use ABBA ordering and repeated baselines (jvickusa, GamerGod). han-tyumi's held-frames-per-refresh and GPU-busy-based CPU/GPU attribution is the best LexBench model found.
3. **Power plan.** Several skills (mckenna654, Dryader) say AMD recommends Balanced on Ryzen, and that X3D core parking needs Game Mode, Game Bar and `amd3dvcacheSvc`. The 9850X3D is single-CCD, so parking matters less, but LexTune should A/B test Balanced vs High Performance rather than assume.
4. **Detection traps** (Leolebleis, rig-doctor, Rafaelrr5):
   - An absent `HwSchMode` does not mean HAGS is off; confirm with D3DKMT.
   - Use `ConfiguredClockSpeed`, not `Speed`, for EXPO.
   - `MaxClockSpeed` is the rated clock, not boost.
   - Anti-cheat makes a non-elevated `ProcessorAffinity` read return 0.
   - `reg add` exits 0 on "Access denied".
   - Elevated GUIs drop synthetic input (UIPI).
5. **NVIDIA DRS.** `nvdrsdb0.bin` is binary; only write it through NVPI. `dotnet nvidiaProfileInspector.dll <file>.nip -silentImport` runs non-elevated. Export is GUI-only (rig-doctor, verified against NVPI Revamped 2.4.2.3).
6. **DPC tracing without the ADK:** a hand-authored `.wprp` with `DPC`/`Interrupt` SystemProvider keywords, plus `tracerpt` for CSV (rig-doctor). For deep analysis, use etw-mcp or WPA Preview.
7. **Curve Optimizer validation:** the per-core, single-thread, boost-heavy testing method from ctune maps to CoreCycler on Windows. Pair it with a read-only HWiNFO MCP for temperatures and voltages, and treat WHEA or MCE as a fail.
8. **Before adopting anything,** run it through NVIDIA SkillSpector and pin it to a commit hash.
