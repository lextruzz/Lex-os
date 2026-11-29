# Testing Lex OS with Fortnite

The goal: numbers you can trust, so every claim you sell is real. Same PC, same scene, same settings
every time; the only thing that changes is Lex OS.

## One-time setup (5 minutes)

1. Put PresentMon in `bench\tools\` (console version `PresentMon-2.x.x-x64.exe` from
   https://github.com/GameTechDev/PresentMon/releases).
2. Fortnite settings, the same for every test:
   - Rendering mode: **Performance** (lowest input delay, highest FPS) or DX12, but never switch between tests.
   - Frame rate limit: **Unlimited**. V-Sync: **Off**. NVIDIA Reflex: **On** (not "On + Boost").
   - DLSS Frame Generation: **Off** (PresentMon can't separate generated frames).
   - Resolution: your normal one (1080p shows CPU/OS differences best).
3. Make a test scene: play one match, then **Career > Replays**, open that replay, and pick a busy
   moment (the bus drop or a fight). Note the timestamp; you'll use the same spot every run.
4. Restart the PC before each test set and wait 2 minutes after signing in.
5. Close every monitoring overlay while capturing (MSI Afterburner/RTSS OSD, NVIDIA performance
   overlay, Discord overlay). Overlays cause microstutter and ruin 0.1% lows; LexBench reads frame
   times directly and doesn't need them. Ignore LatencyMon numbers on Windows 11 (unreliable).

## Test 1: stock Windows (do this BEFORE applying Lex OS)

On a PC installed from the Lex OS ISO, the preset was already applied at first boot. For a stock
baseline either benchmark your current Windows before installing Lex OS, or use Toolkit **6** (Undo
everything), restart, benchmark, then apply your preset again.

1. Start Fortnite, open the replay, go to your timestamp, press play.
2. `Start-LexOS.cmd` > **5** (Benchmark) > game `FortniteClient-Win64-Shipping` > label `stock`.
3. Between runs, jump the replay back to the same timestamp when LexBench asks.

## Test 2: each preset

Apply a preset, restart, repeat the benchmark with its own label:

| Preset | Label |
|---|---|
| Performance (menu 2) | `performance` |
| Extreme (menu 1) | `extreme` |
| Experimental (menu X) | `experimental` |
| Max (menu 8, test PC only) | `max` |

LexBench offers to compare each result with an earlier one (pick `stock`).

## Test 3: LexTune (finds the winners on your PC)

1. Start from **Performance**: on an ISO install that means Toolkit **6** (Undo everything), restart, then
   **2** (Performance), restart. LexTune only tests tweaks that aren't on yet.
2. `Start-LexOS.cmd` > **T** > game `FortniteClient-Win64-Shipping`.
3. Follow the prompts: start the replay at your timestamp each time it asks. It restarts the PC
   for some tweaks and continues by itself after you sign in.
4. At the end it shows KEEP/UNDO for every tweak and saves a report in `bench\results\`.

## After Max: get Valorant/FACEIT back

Menu 7 > **F** (Fix anti-cheat), restart, run menu 7 again and check VBS shows **Running**.

## What to send back

The `.json` files from `bench\results\` (and the LexTune report). They contain only performance
numbers and hardware names. With those I can tell you which tweaks win on a 9850X3D + 5080 and
what to put on the sales page.
