# How to benchmark Lex OS honestly

You're going to sell Lex OS on its numbers, so the numbers must hold up when a customer
or a YouTuber re-tests them. This is the method.

## The rules

1. **Same PC, same everything.** Same BIOS settings, same RAM profile (EXPO on or off, the same
   both times), same GPU driver, same game version, same in-game settings, same resolution.
   The *only* thing that changes between "stock" and "lexos" is Lex OS.
2. **Same scene every run.** Use a replay or benchmark mode where the game has one:
   - Fortnite: a saved replay (Career > Replays), same timestamp, same camera.
   - CS2: a workshop benchmark map (e.g. "CS2 FPS Benchmark") or a demo file.
   - Call of Duty: the built-in benchmark.
   - Valorant: no replay system; use the Range, same route, same timing.
3. **3 runs minimum, 60 seconds each.** LexBench shows the run-to-run spread. If it's above 3%,
   your scene isn't consistent enough and the result means nothing.
4. **Reboot before each set**, wait 2 minutes after logging in (Windows does startup work), close
   Discord/browser/overlays, or keep them open both times. Just be consistent.
5. **Uncapped FPS** (no V-Sync, no FPS cap, Reflex "On" not "On + Boost" unless both runs use it).
   A cap hides the difference.

## The procedure

1. Fresh, updated Windows 11 with your drivers installed. No tweaks.
2. Run `Start-LexOS.cmd`, choose **5 Benchmark**, label it `stock`. Do this for each game.
3. Apply Lex OS (EXTREME). Restart.
4. Benchmark again, label it `lexos`. LexBench offers to compare with the `stock` result.
5. Then undo Extreme tweaks one at a time (menu 4 toggles them) and benchmark each, so you know
   which ones actually help on your hardware. Keep the winners; that tuned set is what you sell.

## What to publish

For every claim on your site, list: CPU, GPU, RAM (speed and timings), Windows build, GPU driver,
game, resolution, settings, capture tool (PresentMon via LexBench), number of runs.
Publish the result JSON files too. SYNEZ publishes CapFrameX files for this reason; it builds trust.

**Keep OS-only numbers separate from BIOS/overclock numbers.** If you also tune RAM or overclock
for customers, show "Lex OS" and "Lex OS + tuning" as two different bars. Mixing them makes the
OS look better than it is, and that's the kind of claim that gets refund requests.

## What the numbers mean

| Metric | Meaning |
|---|---|
| Avg FPS | Frames rendered / time. The headline number. |
| 1% low | Average FPS of the slowest 1% of frames. Shows stutter. |
| 0.1% low | Average FPS of the slowest 0.1% of frames. Shows the worst hitches. |
| P1 / P0.1 | FPS at the 99th / 99.9th percentile frame time (another way to measure lows). |
| Render latency | PresentMon's estimate of time from the game starting a frame to it reaching the display. Not full click-to-photon latency (that needs NVIDIA Reflex Analyzer or an LDAT). |

Expect the biggest OS-level gains in the **lows**, not the average. SYNEZ's own OS-only table
shows about +10% average FPS but about +114% on 0.1% lows versus stock Windows 11.
