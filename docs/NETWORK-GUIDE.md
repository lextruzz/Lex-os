# Network and router guide

From Lex OS research round 2 (90 network sources; full report: [research/round2/D-network.md](research/round2/D-network.md)). Game traffic is a small UDP stream, so Windows network settings change latency by microseconds; the milliseconds you feel come from the router (bufferbloat), Wi-Fi, and the game's own buffering. Fix those first.

## 4. Game netcode settings (guide text; no OS change)

| Game | Setting | Recommendation | Evidence |
|---|---|---|---|
| VALORANT | Network Buffering: Minimum / Moderate / Maximum | Minimum on a stable wired connection. Raise it only if the "Network RTT Jitter" graph is spiky. Enable the "Network RTT + Processing Delays" graph: healthy is about 20–30 ms above RTT. | Riot patch 4.10 post (playvalorant.com consistency update 2). Riot netcode: client buffers 1 frame, server 0.5 frame; higher FPS cuts buffering (technology.riotgames.com peeking). Secondary source for per-level frame counts: beebom (unverified). |
| CS2 | "Buffering to smooth over packet loss / jitter" (`cl_net_buffer_ticks` 0/1/2; it sets `cl_interp_ratio`, which should not be edited directly) | None (0) on stable links. 1–2 only if the telemetry HUD shows loss or jitter. Turn on the detailed network-quality display (raw loss and jitter) and jitter graphs; `net_connections_status` shows jitter on SDR and direct UDP. | CS2 Steam news feed (Nov 2024: lag compensation now respects the buffering setting; the quality readout counts ticks missed to loss or jitter). https://totalcsgo.com/commands/clnetbufferticks |
| Fortnite | Net Debug Stats (Game UI) | Watch packet loss in/out and ping. No netcode knobs. | Epic help pages blocked (403), so this comes from search snippets only (not counted) |
| All | Prefer wired; play on the nearest region | Routing distance dominates. Riot measured a BGP detour turning 14 ms into 70 ms (SF to Portland). Riot Direct took players under 80 ms from 31% to 50%. | https://technology.riotgames.com/news/fixing-internet-real-time-applications-part-i, …-part-ii |

---

## 5. Ping and jitter measurement methodology (for LexBench or docs)

- **Measure idle and under load.** Loaded latency is what you feel.
  - Cloudflare separates idle from loaded latency, and calls packet loss "important for gaming" (https://blog.cloudflare.com/aim-database-for-internet-quality/).
  - The IETF responsiveness draft reports working latency as RPM, round trips per minute under load (https://datatracker.ietf.org/doc/html/draft-ietf-ippm-responsiveness).
- **Grading:** bufferbloat.net calls an increase under load below 15–25 ms OK and above 50 ms bufferbloat (https://www.bufferbloat.net/projects/bloat/wiki/What_can_I_do_about_Bufferbloat/, https://www.bufferbloat.net/projects/bloat/wiki/Tests_for_Bufferbloat/). The Waveform test refused automated access, so its own grading wasn't read.
- **ICMP ping is a weak proxy.** ICMP "is often de-prioritized or lost, first, under load" (RRUL spec, https://www.bufferbloat.net/projects/bloat/wiki/RRUL_Spec/). Prefer:
  - in-game graphs: VALORANT RTT jitter, CS2 telemetry;
  - WebRTC/UDP loss tests (https://packetlosstest.com/);
  - TCP latency histograms with PsPing (`psping -l 0 -n 1000 -h 20 host:port`, https://learn.microsoft.com/en-us/sysinternals/downloads/psping).
- **Isolate the hop.**
  - Ping the router's LAN IP to separate Wi-Fi problems from ISP problems (Curio blog method).
  - Use `pathping` for per-hop loss over time (https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/pathping).
- **Report jitter as variation, not just the average.** Cloudflare defines jitter as the difference between consecutive pings (https://speed.cloudflare.com/about). RRUL's VoIP target is under 30 ms jitter with zero loss.
- **Microsecond-level host tweaks need xperf/WPA ISR/DPC traces, not ping** (djdallmann issue #23). Treat them as unproven for game outcomes: djdallmann concedes his guide was not the best performer in third-party comparisons, and no controlled game benchmarks exist (https://github.com/djdallmann/GamingPCSetup/issues/40).

---

## 6. Router and bufferbloat guide (ROUTER-GUIDE)

1. **Test first.** Run a loaded-latency test (Waveform bufferbloat test, Cloudflare speed test, or ping your router and 1.1.1.1 while a big download and upload run). An increase over about 25 ms means you have bufferbloat; over 50 ms is bad (bufferbloat.net).
2. **Fix it at the bottleneck with SQM using cake** (or fq_codel). A faster plan or a "gaming router" doesn't fix it by itself (bufferbloat.net "What can I do").
   - OpenWrt: install `sqm-scripts` and `luci-app-sqm` (https://raw.githubusercontent.com/tohojo/sqm-scripts/master/README.md).
   - GL.iNet firmware 4.9+: SQM page, cake recommended, optional Cake Autorate. It disables Network Acceleration and can't run alongside QoS (https://docs.gl-inet.com/router/en/4/interface_guide/sqm/).
   - OPNsense: FQ_CoDel shaper (https://docs.opnsense.org/manual/how-tos/shaper_bufferbloat.html).
   - pfSense: CoDel limiters (https://docs.netgate.com/pfsense/en/latest/trafficshaper/limiters.html).
   - MikroTik: CAKE queue type (https://help.mikrotik.com/docs/spaces/ROS/pages/196345874/CAKE).
   - UniFi: "Smart Queues" (the vendor page refused automated access).
3. **Shaper rates.** Start at about **85% of the measured or advertised speed** in each direction (OPNsense: 100 Mbit/s down becomes 85, 40 up becomes 34). Raise in small steps while loaded latency stays low (OPNsense, bufferbloat.net).
4. **cake options** (tc-cake man page):
   - Cable: `docsis` (= overhead 18, mpu 64). DSL: `ptm` or `atm` with matching overhead.
   - `nat` on the router for fair sharing between devices behind NAT.
   - **`diffserv4` on egress** so Lex's DSCP 46 game packets land in the Voice tin.
   - On ingress, if the ISP mis-marks traffic (Comcast is cited): `besteffort wash`.
   - `split-gso` stays on (default) below 10 Gbps.
5. **Trade-offs.** SQM and QoS usually **disable hardware NAT acceleration**:
   - ASUS: Adaptive QoS / Bandwidth Limiter and NAT Acceleration can't run together, and the limiter doesn't support IPv6 (https://www.asus.com/support/faq/1013333/).
   - GL.iNet: the same conflict.
   - On fast links (500 Mbps+), the router CPU caps throughput. Pick hardware that can shape at your line rate.
6. **Wi-Fi.** Wired beats wireless for jitter.
   - On Wi-Fi: 5 or 6 GHz, WPA3 for 6E/7, the AP close by.
   - Keep the router's WMM on so DSCP-marked uplink traffic gets AC_VI/AC_VO.
   - Mesh systems run their own speed tests that can cause spikes (Cloudflare AIM blog).
7. **Port forwarding / UPnP / NAT type.** Xbox titles prefer UDP 3074 (or the dynamic preferred port). Keep UPnP on, or forward it, for an Open NAT (GDK doc). Don't block Teredo.

---

