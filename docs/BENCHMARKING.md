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

## Experiment rules (round 3)

Adapted in our own words from the experiment protocol in
[jvickusa/tech-support-skills](https://github.com/jvickusa/tech-support-skills) (`game-optimizer/references/experiments.md`, MIT).

1. **Write down the question first:** the metric you care about (1% low, average, frame-time p99), the size of change
   that would matter, and what you won't trade for it (image quality, stability, power).
2. **Measure the noise before the change.** Run the baseline 3+ times. The spread between those runs is your noise;
   a result inside it is "no change", not a win. LexTune's floors (average ≥1.5%, 1% low ≥3%) come from this.
3. **One variable per test.** Never bundle a preset, a frame cap and a power change in one run.
4. **Same conditions every run:** game build, scene or replay, warm-up time, resolution, cap/V-Sync/VRR, upscaler and
   frame generation, power plan, background apps, capture tool and version. A game patch, driver update or a changed
   shader cache ends the comparison; start a new baseline.
5. **Same maths every run.** Rendered frames and frame-generated/displayed frames are different streams; FPS is not
   input latency. LexBench always uses the same columns and formulas, and says which latency column it used.
6. **A/B/A when it's close:** baseline, change, baseline again. If the second baseline moved, the PC drifted
   (heat, background work), not the tweak.
7. **Report neutral results plainly.** "No measurable change" is a valid outcome, and it's most of what the
   registry audit found.

## Settings that quietly change back

Windows feature updates and driver installs can reset tweaks. **Menu 7 (compatibility check)** now lists any applied
Lex OS tweak whose value is no longer what Lex OS set ("Tweaks changed back"; idea from
[rig-doctor](https://github.com/stitts-dev/rig-doctor)'s drift guard, MIT). Re-check after every Windows feature
update before trusting a new benchmark.
