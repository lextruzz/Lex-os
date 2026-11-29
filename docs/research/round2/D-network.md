# D. Network research for competitive gaming: findings

Research round 2, topic D. **90 new sources** opened and read (listed in `D-network-sources.txt`). None of the URLs in `docs/research/*-sources.txt` was reopened.

**Classification key**
- **MEASURED**: numbers plus a stated method.
- **CLAIMED**: a vendor or Microsoft describes the mechanism, but nobody published game-latency numbers.
- **PLACEBO**: no mechanism reaches game traffic, which is UDP and arrives at about 64–128 small packets per second.
- **HARMFUL**: a documented downside.

**Verdict key**
- **ADD**: put it in a normal preset.
- **ADD-AS-MAX**: opt-in Max preset only.
- **ROUTER-GUIDE**: belongs in user documentation, not in Lex.
- **SKIP**: leave it out.

---

## 0. The one idea that explains most of this

Game traffic is a small UDP stream. Riot's VALORANT servers work to a 7.8125 ms frame budget (128 tick); CS2 ticks every 15.6 ms (64 tick plus sub-tick timestamps).

- https://technology.riotgames.com/news/valorants-128-tick-servers
- https://dignitas.gg/articles/how-cs2-processes-your-shots-a-guide-to-sub-tick-and-server-refresh-rates

At that scale:

- **NIC and host settings move latency by microseconds.**
  - Intel's adaptive moderation already raises the interrupt rate to 20,000/s (at most 50 µs of delay) for "lowest latency" small-packet traffic: https://docs.kernel.org/networking/device_drivers/ethernet/intel/e1000e.html
  - Microsoft says host-side tuning is measured "in microseconds", while transit is "milliseconds (an order of magnitude larger)": https://learn.microsoft.com/en-us/windows-server/networking/technologies/network-subsystem/net-sub-performance-tuning-nics
- **What players feel is milliseconds of queueing and jitter.** The sources are bufferbloat in the router or modem when someone else uploads or downloads, Wi-Fi scans and power save, and the game's own jitter buffer.
  - Riot: skilled players notice changes of about 10 ms to peeker's advantage, and 20–50 ms decides duels: https://technology.riotgames.com/news/peeking-valorants-netcode
  - Riot's game-side buffer fix: after a ping spike, 5 extra queued moves used to take up to 5 s to drain; now under 1 s: https://playvalorant.com/en-us/news/game-updates/valorant-gameplay-consistency-update-2/
- **TCP tweaks do not touch the game's movement or shooting traffic.** CS2's input goes over UDP; TCP carries stats and banners (SpeedGuide's own comment thread: https://www.speedguide.net/articles/gaming-tweaks-5812).

So the biggest wins are a **router guide (SQM/cake)**, **DSCP marking**, **Wi-Fi power and scan settings**, and **not breaking defaults**. Micro-tuning RSS and buffers helps much less.

---

## 1. NIC advanced properties (Ethernet)

Lex's `nic-latency` already sets `*EEE`, `*FlowControl`, `EnableGreenEthernet`, `GigaLite`, `PowerSavingMode`, `EEELinkAdvertisement`, `DMACoalescing`, `SipsEnabled`, `ReduceSpeedOnPowerDown`, `AutoDisableGigabit` and `AdvancedEEE` to 0, and leaves interrupt moderation on.

| # | Tweak (exact keyword = value) | Class | Evidence | Risk | Verdict | Lex has? |
|---|---|---|---|---|---|---|
| 1.1 | `*EEE`=0 (Microsoft default 1), plus `EEELinkAdvertisement`/`AdvancedEEE`/`EnableGreenEthernet`/`GigaLite`/`PowerSavingMode`=0 | CLAIMED | Microsoft defines `*EEE` as IEEE 802.3az energy-efficient Ethernet, default Enabled (https://learn.microsoft.com/en-us/windows-hardware/drivers/network/standardized-inf-keywords-for-power-management). djdallmann: "Disable all power saving options" (https://github.com/djdallmann/GamingPCSetup/blob/master/CONTENT/DOCS/NETWORK/README.md). No game numbers. | None. Desktops use slightly more idle power. | KEEP (already ADD) | YES |
| 1.2 | `ReduceSpeedOnPowerDown`=0, `AutoDisableGigabit`=0 (Realtek "Auto Disable Gigabit: Re-Link, Battery/AC") | CLAIMED | Realtek FAQ: on re-link the driver drops gigabit to 10/100 to save power (https://oem.whyopencomputing.ch/Computers/Drivers%20Windows/All/03_LAN/FAQ/Realtek_Windows_Vista_Driver_Adv_Properties.htm). A real throughput trap. | None | KEEP | YES |
| 1.3 | `*FlowControl`=0 (Microsoft **client default 3** = Rx & Tx Enabled; server default 0) | CLAIMED | Microsoft enumeration keywords (https://learn.microsoft.com/en-us/windows-hardware/drivers/network/enumeration-keywords). Intel: pause frames "help prevent dropped packets" and need link-partner support (https://edc.intel.com/content/www/us/en/design/products/ethernet/adapters-and-devices-user-guide/flow-control). djdallmann: Disabled, "can cause dropped frames in some situations". | Low. Drops are possible if a slow switch or powerline adapter relies on pause frames. | KEEP | YES |
| 1.4 | `*InterruptModeration`=1 with Intel `ITR` (Interrupt Moderation Rate) left Adaptive, or Medium | MEASURED (djdallmann, xperf; round 1: Off = 2.65 M interrupts/s vs 180 k at Medium) | Linux e1000e documents the adaptive algorithm: "Lowest latency" class (small packets) goes stepwise to 20,000 interrupts/s; Off "may improve small packet latency" but costs CPU (https://docs.kernel.org/networking/device_drivers/ethernet/intel/e1000e.html). djdallmann: Medium kept DPC/ISR latency acceptable under 1 Gbps TCP load plus CS-like UDP iperf traffic; Off hurt perceived input under combined load. Microsoft: Off for lowest latency "is a tradeoff" (net-sub-performance-tuning-nics). Intel's "quick response" profile says minimize or disable it. | Off: CPU/DPC storm under downloads | KEEP Lex's choice (leave Adaptive); SKIP "Off" | YES (left on) |
| 1.5 | `EnableLLI` (Intel Low Latency Interrupts) | PLACEBO | Intel: triggers immediate interrupts only for **TCP** PSH-flag packets or up to 8 **TCP** ports (https://edc.intel.com/content/www/us/en/design/products/ethernet/adapters-and-devices-user-guide/low-latency-interrupts). Game traffic is UDP. | CPU up | SKIP | no |
| 1.6 | `*RSS`=1 (default 1) and `netsh int tcp set global rss=enabled` | CLAIMED (Microsoft default) | Microsoft: RSS spreads receive DPCs across CPUs, keeps each flow on one CPU, uses MSI-X so the ISR and DPC run on the same CPU, and **doesn't use hyper-threaded siblings** (https://learn.microsoft.com/en-us/windows-hardware/drivers/network/introduction-to-receive-side-scaling, https://learn.microsoft.com/en-us/windows-hardware/drivers/network/ndis-msi-x). Old "optimizers" disable it. | Restoring the default carries none | **ADD** as a "repair to default" inside `nic-latency` (set `*RSS`=1 if present and 0; `netsh int tcp set global rss=enabled`) | no |
| 1.7 | RSS off core 0: `Set-NetAdapterRss -Name <nic> -BaseProcessorNumber <first physical core ≠ 0> -MaxProcessors 2 -NumberOfReceiveQueues 2` (registry: `*RssBaseProcNumber`, `*MaxRssProcessors`, `*NumRssQueues`, REG_SZ) | CLAIMED (djdallmann: "notable NDIS DPC latency processing improvements observed (xperf isr/dpc latency analysis)", no numbers published) | djdallmann doc plus issue #23 ("move the affinity away from default cores such as core 0 … use xperf to check", https://github.com/djdallmann/GamingPCSetup/issues/23). Microsoft keyword semantics (https://learn.microsoft.com/en-us/windows-hardware/drivers/network/standardized-inf-keywords-for-rss, https://learn.microsoft.com/en-us/powershell/module/netadapter/set-netadapterrss). Intel: 1 queue = low CPU, 2 = good throughput with low CPU, 8+ needs a reboot (https://edc.intel.com/content/www/us/en/design/products/ethernet/adapters-and-devices-user-guide/receive-side-scaling). **Caveats:** Intel **NetAdapterCx** drivers ignore RSS registry settings (use the NDIS68 driver; check xperf for ndis.sys vs Wdf01000.sys); Realtek multi-queue RSS is unreliable on some systems (https://github.com/Duckleeng/TweakCollection/blob/main/Research/RSS/README.md). On I226-V a queue count above the maximum silently resets to 1 (https://github.com/djdallmann/GamingPCSetup/issues/17). `*RSSProfile`=6 (Balanced) is the default on hybrid CPUs and **blocks** `*RssBaseProcNumber` (only `*MaxRssProcessors`/`*NumRSSQueues` can be set). With SMT on, base processor 2 means physical core 1. | Low; revertable. No anti-cheat interaction (driver setting). | **ADD-AS-MAX** (skip when `Get-NetAdapterRss` is disabled, `*RSSProfile` is 6, the adapter is Realtek with more than 1 queue, or there are 2 or fewer cores; read `NumericParameterMaxValue` before setting queues; log before/after) | no |
| 1.8 | `*ReceiveBuffers` raised to 1024 (or the driver maximum if lower); Intel range 128–4096 in steps of 64, 2 KB each | CLAIMED | Microsoft: low receive buffers mean "dropped packets and decreased performance … increase the receive buffer value to the maximum" for receive-heavy work (net-sub-performance-tuning-nics). Microsoft keyword: too small means running out of buffers under load (https://learn.microsoft.com/en-us/windows-hardware/drivers/network/keywords-that-can-be-edited). Intel: increase if receive performance drops (https://edc.intel.com/content/www/us/en/design/products/ethernet/adapters-and-devices-user-guide/receive-buffers). djdallmann: 1024 or higher, monitor drops. Intel's low-latency profile: "Increase receive descriptors" (https://edc.intel.com/content/www/us/en/design/products/ethernet/adapters-and-devices-user-guide/optimizing-performance). Protects game packets from ring overflow while Steam or Store downloads run. | Costs about 2 MB RAM | **ADD** to `nic-latency` (only raise, never lower; respect ValidRegistryValues/max) | no |
| 1.9 | `*TransmitBuffers` raised | CLAIMED | Intel: raise only if transmit performance is a problem; it consumes memory (https://edc.intel.com/content/www/us/en/design/products/ethernet/adapters-and-devices-user-guide/transmit-buffers). A bigger transmit ring is a bigger **host-side upload queue**. Windows has no BQL, and bufferbloat research shows large device queues hurt latency (https://www.bufferbloat.net/projects/codel/wiki/Best_practices_for_benchmarking_Codel_and_FQ_Codel/). | Possible extra upload queueing | SKIP (leave default) | no |
| 1.10 | `*LsoV2IPv4`/`*LsoV2IPv6`=0 (LSO off) | PLACEBO for UDP games / conflicting advice | LSO is **TCP** segmentation only (https://edc.intel.com/content/www/us/en/design/products/ethernet/adapters-and-devices-user-guide/large-send-offload-ipv4-and-ipv6). djdallmann and Intel's low-latency profile say disable it; Microsoft's low-latency list says **enable** static offloads including LSO (net-sub-performance-tuning-nics). Realtek prefers LSO over jumbo frames. | Higher CPU and lower upload speed on uploads | SKIP | no |
| 1.11 | Checksum offloads `*IPChecksumOffloadIPv4`, `*TCPChecksumOffloadIPv4/6`, `*UDPChecksumOffloadIPv4/6` = 3 (default, Rx & Tx) | n/a (keep default) | Microsoft default 3 (https://learn.microsoft.com/en-us/windows-hardware/drivers/network/using-registry-values-to-enable-and-disable-task-offloading). Microsoft, Intel and djdallmann all say keep them enabled. URO needs receive checksum offload. | Disabling = CPU cost | SKIP (never disable) | n/a |
| 1.12 | `*WakeOnMagicPacket`, `*WakeOnPattern`, `*PMARPOffload`, `*PMNSOffload`, `*PMWiFiRekeyOffload` = 0 | PLACEBO | Microsoft: ARP and NS offload act "when the system enters a sleep state"; wake keywords only matter in sleep (standardized-inf-keywords-for-power-management, https://learn.microsoft.com/en-us/powershell/module/netadapter/set-netadapterpowermanagement). Realtek: Shutdown WOL only affects S5 power. | Breaks Wake-on-LAN for users who rely on it | SKIP | no |
| 1.13 | `*SelectiveSuspend`=0 (NDIS selective suspend of an idle adapter; matters mostly for USB NICs) | CLAIMED | Microsoft: lets NDIS suspend an **idle** adapter into a low-power state (set-netadapterpowermanagement). The keyword appears in djdallmann's NIC class trace. Wake-up from suspend adds delay on the first packet after idle. | None on desktops | **ADD** (append `'*SelectiveSuspend'='0'` to the `nic-latency` list) | no |
| 1.14 | D0 packet coalescing off (`Set-NetAdapterPowerManagement -D0PacketCoalescing Disabled`) | PLACEBO | Microsoft: coalesces "random broadcast or multi-cast packets" to save power. Game unicast is unaffected (set-netadapterpowermanagement). | None | SKIP | no |
| 1.15 | `*JumboPacket` > 1514 | HARMFUL for gaming | Internet MTU is 1500. Realtek: driver disables LSO when jumbo frames are on, and switches that don't support them drop the frames (Realtek FAQ). | Drops | SKIP | no |
| 1.16 | Forcing `*SpeedDuplex`, `WaitForLink`, Adaptive Inter-Frame Spacing, Gigabit Master/Slave | PLACEBO | Intel: Wait for Link only changes when the link state is reported (https://edc.intel.com/content/www/us/en/design/products/ethernet/adapters-and-devices-user-guide/wait-for-link). Forcing speed disables auto-negotiation. | Link problems | SKIP | no |
| 1.17 | `*RscIPv4/6`=0 or `netsh int tcp set global rsc=disabled` | PLACEBO for UDP | RSC coalesces **TCP** segments (https://learn.microsoft.com/en-us/windows-hardware/drivers/network/overview-of-receive-segment-coalescing, https://learn.microsoft.com/en-us/windows-hardware/drivers/network/standardized-inf-keywords-for-rsc) | Lower download efficiency | SKIP | no |
| 1.18 | URO/USO: `netsh int udp set global uro=disabled uso=disabled` | PLACEBO (unproven either way) | URO is new in Win11 24H2. The NIC coalesces UDP datagrams of the same flow; the TCP/IP stack enables it at bind; apps opt in to coalesced receives with `UDP_RECV_MAX_COALESCED_SIZE` (https://learn.microsoft.com/en-us/windows-hardware/drivers/network/udp-rsc-offload, https://learn.microsoft.com/en-us/windows/win32/winsock/ipproto-udp-socket-options). Game packets arrive about 7.8–15.6 ms apart, so there is little to coalesce. | Unknown driver bugs | SKIP (Compat could *report* `netsh int udp show global` for troubleshooting) | no |
| 1.19 | Killer Prioritization Engine / Auto Bandwidth / GameFast | CLAIMED | Killer guide: ranks Games first, per-app bandwidth sliders, Auto Bandwidth shaping, GameFast stops services and frees memory (https://cdrdv2-public.intel.com/851969/Intel%20Killer%20Intelligence%20Center%203.6%20-%20User%20Guide%20v1.5.pdf). Host-side shaping cannot fix bufferbloat at the modem when the downlink is saturated by other devices. Upload-speed problems with Killer E3100 are reported (forum only, not counted). | Third-party service | SKIP (do not touch; could be an informational line in Compat) | no |

**Implementation notes for `nic-latency` additions (1.6, 1.8, 1.13)**
- Match `RegistryKeyword` exactly, as the existing code does.
- For `*ReceiveBuffers`, read `NumericParameterMaxValue`/`ValidRegistryValues` from `Get-NetAdapterAdvancedProperty -AllProperties` and set `min(1024, max)` only if the current value is lower.
- All three are revertable with the existing `Changed` list.

---

## 2. Windows TCP/IP stack and registry "optimizer" tweaks

| # | Tweak | Class | Evidence | Risk | Verdict | Lex has? |
|---|---|---|---|---|---|---|
| 2.1 | `netsh int tcp set global autotuninglevel=disabled` (or highlyrestricted) | **HARMFUL** | Microsoft: without autotuning the receive window stays fixed. Example: 1 Gbps at 10 ms RTT reaches only **51 Mbps**. Default is **Normal**. Since WS2019 the registry `TcpWindowSize` is ignored (https://learn.microsoft.com/en-us/windows-server/networking/technologies/network-subsystem/net-sub-performance-tuning-nics). Slows Steam, Store and Game Pass downloads. | Store/Game Pass download speed | **ADD** as repair: if `Get-NetTCPSetting -SettingName Internet` shows AutoTuningLevelLocal ≠ Normal, set `netsh int tcp set global autotuninglevel=normal` (Basic, part of a "network defaults repair") | no |
| 2.2 | `TcpWindowSize`, `NumTcbTablePartitions`, `MaxHashTableSize` registry values | PLACEBO | Microsoft: "no longer supported, and are ignored" (same page) | none | SKIP | no |
| 2.3 | `netsh int tcp set global chimney=enabled` / `netdma` / `congestionprovider=ctcp` | PLACEBO (often errors) | Current `netsh int tcp set global` has no chimney, netdma or congestionprovider parameters (https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-interface). Microsoft: TCP Chimney/IPsec offload deprecated, "might adversely affect" performance. On Windows 10, `CongestionProvider`, `MinRtoMs`, `InitialCongestionWindowMss`, `CwndRestart` and `DelayedAckTimeoutMs` are **read-only** (https://learn.microsoft.com/en-us/powershell/module/nettcpip/set-nettcpsetting). SpeedGuide still recommends CTCP (https://www.speedguide.net/articles/windows-10-tcpip-registry-settings-5077). | none/errors | SKIP | no |
| 2.4 | `netsh int tcp set heuristics disabled` | PLACEBO | Microsoft: "wsh – This setting isn't used and has no effect" (netsh-interface) | none | SKIP | no |
| 2.5 | ECN, timestamps, `initialrto`, `maxsynretransmissions`, fastopen, hystart, prr, `pacingprofile` | PLACEBO for games | All are TCP connection behaviour (netsh-interface; https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/description-tcp-features) | Changing initialRto or SYN retries can slow connects | SKIP | no |
| 2.6 | Nagle: `TcpAckFrequency`=1, `TcpDelAckTicks`=0 (per interface `HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\{GUID}`), `TCPNoDelay`=1 | PLACEBO for UDP shooters; CLAIMED for TCP MMOs | `TcpAckFrequency` controls the **receiver's delayed ACK** (every second segment or a 200 ms timer), not Nagle (https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/registry-entry-control-tcp-acknowledgment-behavior). Nagle is turned off per socket by the app with `TCP_NODELAY` (https://learn.microsoft.com/en-us/windows/win32/winsock/ipproto-tcp-socket-options). djdallmann's trace of the values tcpip.sys reads includes `TcpAckFrequency`/`TcpDelAckTicks` but **not `TCPNoDelay`** (https://github.com/djdallmann/GamingPCSetup/blob/master/CONTENT/RESEARCH/FINDINGS/registrykeys_tcpip.txt). SpeedGuide's claim that it "reportedly" halves MMO latency has no method. | More ACK packets (trivial) | SKIP (keep Lex's documented exclusion). A possible future opt-in for TCP-based MMOs only. | excluded on purpose |
| 2.7 | `NetworkThrottlingIndex`=0xFFFFFFFF | HARMFUL (measured in round 1) | djdallmann's network doc now recommends keeping it **enabled at 10–20** (DOCS/NETWORK/README.md). SpeedGuide still pushes ffffffff (gaming-tweaks-5812). | NDIS DPC latency | SKIP (Lex already removed it) | removed |
| 2.8 | `Psched\NonBestEffortLimit`=0 / "Limit reservable bandwidth" 0% | PLACEBO | Microsoft KB 316666: the 20% is the most programs *may reserve*, and unused reservations go back to everyone (https://ftp.zx.net.nz/pub/archive/ftp.microsoft.com/MISC/KB/en-us/316/666.HTM). Raymond Chen: "A placebo setting… It doesn't set the amount of reserved bandwidth, just the maximum" (https://devblogs.microsoft.com/oldnewthing/20061123-14/?p=28923). | none | SKIP | no |
| 2.9 | **DSCP marking for games** (details below) | CLAIMED (mechanism documented end to end; no published game latency numbers) | See the evidence after this table. | Harmless if ignored. No anti-cheat interaction: OS QoS policy, no process injection, not IFEO, so Riot executables can be included. Ingress (download) is not marked. | **ADD** (Performance; reuse the `game-priority` exe list plus `VALORANT-Win64-Shipping.exe`; ActiveStore policies don't persist, so use the default persistent store; undo with `Remove-NetQosPolicy`) | **no** |
| 2.10 | Teredo off / `DisabledComponents`=0xFF | HARMFUL | Teredo provides NAT traversal for peer-to-peer IPv6 (https://learn.microsoft.com/en-us/windows/win32/teredo/about-teredo). Microsoft GDK: the preferred local UDP multiplayer port (historically 3074) is the only port that lets inbound peer-to-peer UDP through without firewall punching (https://learn.microsoft.com/en-us/gaming/gdk/docs/features/console/networking/game-mesh/preferred-local-udp-multiplayer-port-networking). Restore with `netsh interface teredo set state type=default` (https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-interface). Without a Teredo address there is no Xbox party chat or multiplayer (https://learn.microsoft.com/en-us/answers/a/4553681). Group Policy "Set Teredo State/Server Name" workaround: https://pham-andrew.github.io/2021/01/04/teredo-error.html. | Party chat, Xbox multiplayer | SKIP (Compat already checks) | Compat check |
| 2.11 | SpeedGuide "TCP Optimizer" presets (MTU, RWIN, TTL, autotuning, CTCP, Nagle, NTI) | Mix of PLACEBO and HARMFUL | Tool listing: https://www.speedguide.net/downloads.php. Its gaming article pushes NTI ffffffff, `SystemResponsiveness`=0, Nagle keys and CTCP (see 2.3, 2.6, 2.7). | Leftovers from it are what Lex should *repair* | SKIP; the repair items 2.1 and 1.6 undo its common changes | no |

**2.9 DSCP marking: commands**

```
New-NetQosPolicy -Name "LexOS <game>" -AppPathNameMatchCondition "<game>.exe" -IPProtocolMatchCondition UDP -DSCPAction 46 -NetworkProfile All
```

plus `HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\QoS` `Do not use NLA` = "1" (PC-Tuning documents REG_SZ; Cisco describes a DWORD, seen only in a search snippet). Verify with `pktmon` or Wireshark that outgoing packets carry DSCP 46 (https://learn.microsoft.com/en-us/windows-server/networking/technologies/pktmon/pktmon).

**2.9 DSCP marking: evidence**
- Policy-based QoS writes DSCP 0–63 into the IPv4 TOS byte or IPv6 Traffic Class; routers queue by it. No policies exist by default (https://learn.microsoft.com/en-us/windows-server/networking/technologies/qos/qos-policy-top).
- `New-NetQosPolicy` supports `-AppPathNameMatchCondition` and `-DSCPAction`. A Domain-profile policy works only on domain-joined adapters, so use `-NetworkProfile All` (https://learn.microsoft.com/en-us/powershell/module/netqos/new-netqospolicy).
- Microsoft marks its own real-time traffic this way: Teams audio EF 46, video 34 (https://learn.microsoft.com/en-us/microsoftteams/qos-in-teams-clients).
- Where it pays off:
  - **cake `diffserv4`** puts EF in the **Voice tin** (https://man7.org/linux/man-pages/man8/tc-cake.8.html).
  - On **Wi-Fi uplink**, EF maps to UP 5 (AC_VI) by default, or UP 6 (AC_VO) per RFC 8325, both above best effort (https://www.rfc-editor.org/rfc/rfc8325.html).
- Many ISPs wash or ignore DSCP, so the useful hop is the user's own router or AP.

---

## 3. Wi-Fi

| # | Tweak | Class | Evidence | Risk | Verdict | Lex has? |
|---|---|---|---|---|---|---|
| 3.1 | Wireless adapter power saving to **Maximum Performance** on AC: `powercfg /setacvalueindex <scheme> 19cbb8fa-5279-450e-9fac-8a3d5fedd0c1 12bbebe6-58d6-4636-95bb-3217ef867c1a 0` | CLAIMED | 802.11 power-save makes the AP buffer frames until the client wakes. Intel describes the four modes. Community sources disagree on whether 0 or 3 means Maximum Performance (search snippets only), so **read the possible-setting index names with `powercfg /q <scheme> 19cbb8fa-… 12bbebe6-…` and pick "Maximum Performance" by name**. | Battery on laptops (AC only) | **ADD** to `power-plan` (AC value only) | no |
| 3.2 | Intel Wi-Fi: **Roaming Aggressiveness = Lowest** (default Medium), **Global BG Scan Blocking = Always** (default Never), **MIMO Power Save = No SMPS** (default Auto SMPS), **Preferred Band = 5 GHz** (default No Preference) | CLAIMED | Intel describes each. BG scan blocking "can be helpful when using application software" sensitive to brief interruptions, not for mobile users. Roaming aggressiveness sets the signal threshold that triggers scanning for another AP. No SMPS works around some legacy APs (https://www.intel.com/content/www/us/en/support/articles/000005585/wireless.html). Periodic Windows Wi-Fi scans cause regular ping spikes (https://curiosalon.github.io/blog/wireless-ping-spikes). Registry keywords are vendor-specific and not verified here: match by `DisplayName` and pick values from `ValidDisplayValues`, English drivers only. | Roaming worse on laptops that move; no SMPS costs battery | **ADD-AS-MAX** ("stationary Wi-Fi PC": desktops, or laptops on AC) | no |
| 3.3 | Intel Throughput Booster on | HARMFUL to others / PLACEBO for latency | Intel: packet bursting, "only improves the upload throughput", other clients may be affected (same article) | Fairness | SKIP | no |
| 3.4 | Intel Transmit Power Highest (default), U-APSD off (default), Packet Coalescing (broadcast/multicast only) | PLACEBO | Already defaults or no effect on unicast (Intel article; Microsoft D0 coalescing description) | none | SKIP | no |
| 3.5 | `netsh wlan set autoconfig enabled=no interface="Wi-Fi"` | HARMFUL (workaround) | Stops scan spikes, but the PC can no longer find or rejoin networks until it is re-enabled (https://curiosalon.github.io/blog/wireless-ping-spikes) | Lost connectivity after a drop | SKIP (guide: diagnostic only) | no |
| 3.6 | 6 GHz / Wi-Fi 7 | ROUTER-GUIDE | Needs a router and adapter with Wi-Fi 6E/7 **and WPA3**. Wi-Fi 7 needs Windows 11 24H2. Check with `netsh wlan show drivers` (radio types 802.11ax/802.11be, WPA3). MLO shows two bands under network properties (https://support.microsoft.com/windows/faster-and-more-secure-wi-fi-in-windows-26177a28-38ed-1a8e-7eca-66f24dc63f09). | — | ROUTER-GUIDE (optional read-only Compat line) | no |

---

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

## 7. Summary for Lex OS

**ADD**
1. `nic-latency`: raise `*ReceiveBuffers` to 1024 (or the driver maximum), never lowering it.
2. `nic-latency`: add `*SelectiveSuspend`=0.
3. `nic-latency`: repair `*RSS`=1 and `netsh int tcp set global rss=enabled` if disabled.
4. New Basic "network defaults repair": `autotuninglevel=normal` if changed; Teredo state default (Compat already detects this).
5. New Performance tweak "Game traffic priority (DSCP 46)": `New-NetQosPolicy` per game exe (UDP, `-NetworkProfile All`) plus `Tcpip\QoS\Do not use NLA`. Verify with pktmon.
6. `power-plan`: wireless adapter power saving set to Maximum Performance on AC (pick the index by name from `powercfg /q`).

**ADD-AS-MAX**
1. RSS off core 0 (`Set-NetAdapterRss -BaseProcessorNumber <first physical core after 0> -MaxProcessors 2 -NumberOfReceiveQueues 2`), with skips for NetAdapterCx Intel drivers, RSSProfile 6 (Balanced), Realtek multi-queue, and adapters without MSI-X/RSS.
2. Intel Wi-Fi "stationary" profile: Roaming Aggressiveness Lowest, Global BG Scan Blocking Always, MIMO Power Save No SMPS, Preferred Band 5 GHz.

**SKIP (with reasons in the tables)**
- Interrupt moderation Off
- LLI
- LSO off
- Transmit buffers up
- Checksum offload off
- WoL/ARP/NS offload changes
- Jumbo frames
- Forced speed
- RSC/URO/USO changes
- Chimney/NetDMA/CTCP/heuristics
- ECN/RTO tweaks
- Nagle/TcpAckFrequency/TCPNoDelay
- NetworkThrottlingIndex
- NonBestEffortLimit
- Teredo/IPv6 off
- Throughput Booster
- WLAN autoconfig off
- Killer software changes

**Open question (not verified):** Lex's `devices-off` disables `ROOT\NDISVIRTUALBUS`. Nothing here ties it to Teredo, but test Xbox party chat and the Xbox app's NAT check after applying it.

**Not counted** (blocked or empty, so not read):
- waveform.com bufferbloat page (403)
- openwrt.org SQM pages (Anubis)
- help.ui.com Smart Queues (403)
- dslreports FAQ (503)
- Epic Fortnite help (403)
- Intel support articles via curl (403; the Wi-Fi one was read via WebFetch)
- the Intel EEE/ULP/interrupt-moderation guide URLs (they returned the guide's welcome page)
- Cisco DSCP guide (403)
- Valve developer wiki (bot check)
- bo3.gg (empty)
- support.xbox.com (empty shell)
- Intel community threads (empty shell)
- Dell EEE KB (403)
- Intel 28.2 readme (403)
- kiwix ServerFault mirror (401)
- thewindowsclub (403)
- noping.com (403)
- libreqos.io (opened, not relevant, not used)
