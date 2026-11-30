# What SYNEZ's own benchmark data shows (round 3)

Source: Synez, "I Tested EVERY Custom Windows for Gaming — Here's The Best (FPS + Latency Results)",
https://www.youtube.com/watch?v=5c-Kb-EPQ5c (May 2026). The description links the raw CapFrameX files
(Google Drive folder `1hxnkO5zgq7F_4Z2EYUDwZm4G_4Ok1Pr2`, "Gaming OS Benchmarks.zip", 10.9 GB). Lex OS read only
the 40 CapFrameX JSON recordings out of the zip (HTTP range requests, no video files) and analysed every frame
with its own maths: average FPS, 1%/0.1% low average (slowest 1%/0.1% of frames), frame-time spikes over
10 ms, median CPU-busy / GPU-busy time per frame, median PC latency, and the CPU/GPU clocks, power and temperature
CapFrameX logged during each run. Per-file results: `synez-capframex-analysis.jsonl`.

Bench (from the video): Ryzen 7 9800X3D, RTX 5070, 32 GB DDR5-6000 CL26 (CapFrameX logged 6200 MT/s for every OS),
ASUS ROG STRIX X870E-E. Ten operating systems: SynezOS, FoxOS, XillyOS, KernelOS, FrameSyncOS, ReviOS, AtlasOS,
SapphireOS, stock Windows 11 25H2, stock Windows 10 22H2.

## The runs were not like-for-like

| What differs | SynezOS runs | Every other OS |
|---|---|---|
| GPU core clock (sensor mean) | **3134-3234 MHz** | 2804-2874 MHz |
| GPU power, Overwatch 4K max | **278 W** | 237-243 W |
| CPU clock (sensor) | **5540 MHz** | 5425 MHz |
| NVIDIA driver | 595.97 | 595.97 (Fox, Xilly, Kernel, FrameSync, Sapphire) or **576.88** (stock Win 11, Win 10, Atlas, Revi) |
| Valorant runs aggregated | **17** | 2-5 |

- **GPU:** about +350 MHz (+12%) on the SynezOS runs only, at higher power: a GPU overclock (core offset plus
  power limit), not something an OS can do.
- **CPU:** a 9800X3D's ceiling with the +200 MHz boost override is 5425 MHz, which every other OS shows.
  5540 MHz is 2.1% higher, the signature of a base clock (BCLK/eCLK) of about 102 MHz on the ASUS board.
- **Driver:** every OS on the old 576.88 driver shows the same CS2 stutter (about 100 frame-time spikes over 10 ms,
  0.1% low 13-15 fps), and every OS on 595.97 shows 5-24 spikes. The stutter follows the driver, not the OS.
  (Lex OS's compatibility check already warns about the 576.02/576.15 stutter drivers and requires 581.94+.)
- **AtlasOS Fortnite** ran with the GPU at 1444 MHz (downclocked), so that result is invalid.
- Overwatch "RAM Game Used" was 3.6 GB on SynezOS and 7.1-7.8 GB on the others, which suggests different game
  settings or state on that run.

## Results with that in mind

| Game | SynezOS (OC'd) | Best OS without the OC, same 595.97 driver | Stock Win 11 (576.88 driver) |
|---|---|---|---|
| CS2 1080p low (avg / 1% low) | 845.3 / 246.7 | FrameSyncOS 793.8 / 243.8; FoxOS 787.3 / 266.9 | 751.6 / 90.9 |
| Valorant 1080p low | 1680.4 / 1186.2 | SapphireOS 1593.3 / 992.3; FoxOS 1581.6 / 986.3 | 1554.9 / 838.6 |
| Fortnite 1080p low | 703.6 / 464.2 | FoxOS 649.5 / 385.6 | 615.7 / 393.0 |
| Overwatch 4K max (GPU-bound) | 255.3 / 207.5 | FoxOS 231.1 / 121.8 | 237.1 / 173.5 |

- In the only fully GPU-bound test (Overwatch 4K max), SynezOS's +7.7% over stock tracks its +11.8% GPU clock;
  the non-overclocked custom OSes are at or below stock there.
- Among the OSes that ran the same driver at the same clocks, the spread is about ±4-8% on average FPS, and the
  1% lows are close. That is the realistic size of an OS-only gain, and it matches SYNEZ's own published
  OS-only table (about +10% average).

## What this means for Lex OS

1. **The biggest gap to SYNEZ's numbers is GPU and CPU tuning, not more registry tweaks.** The playbook now has a
   GPU tuning step (NVIDIA App automatic tuning or a manual offset with stability testing) and keeps base-clock
   overclocking as an Experimental BIOS note.
2. **Driver version matters more than most OS tweaks** for stutter. Lex OS checks it (menu 7) and the kit installs
   the current driver at first sign-in.
3. **Publish like-for-like numbers.** Same driver, same clocks, same game settings, same run count, with the
   sensor logs. Separate "Lex OS" (OS only) from "Lex OS + tuning", as docs/BENCHMARKING.md already says. A buyer
   who re-tests a SYNEZ-style chart on stock clocks will not see those numbers.
