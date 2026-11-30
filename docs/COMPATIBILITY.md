# Game, Store and Xbox compatibility

Run **menu 7** (or `.\LexOS.ps1 -Action Check`, as admin) after applying Lex OS. It checks everything
below and tells you exactly what to fix. Full research with sources: [research/2-anti-cheat-store-xbox.md](research/2-anti-cheat-store-xbox.md).

## Presets and anti-cheat

| Preset | FACEIT | Valorant | Fortnite / CS2 / Apex / CoD / R6 / PUBG / BF6 |
|---|---|---|---|
| Basic, Performance, **Extreme**, Experimental | Works | Works | Works |
| **Max** | **Blocked** (needs VBS + IOMMU) | Works; some accounts may get VAN:Restriction 5 (menu 7 > F) | Works |
| **Overkill** | **Blocked** | Same as Max | Fortnite (EAC) works; Store/Xbox/Game Pass break |

Max turns off Memory Integrity and the hypervisor. That's worth about +3-4% average FPS on Zen 5
(up to +17% in one game), but FACEIT is rolling VBS + IOMMU out to all players (in waves; Memory Integrity when its anti-cheat asks) and
Riot can require Memory Integrity per account (RESTRICTION 5, and for Vanguard Pre-Check). TPM 2.0 + Secure Boot
are mandatory for FACEIT since 2025-11-25. On every sold preset, first boot makes sure Memory Integrity is on. Max tweaks skip themselves when FACEIT is installed.
**Menu 7 > F** (`-Action FixAntiCheat`) turns everything back on.

## What anti-cheats need (Lex OS never turns these off)

| Requirement | Who needs it | Fix if missing |
|---|---|---|
| Secure Boot on, UEFI boot, GPT disk | Valorant (Win 11), FACEIT, Battlefield 6, CoD BO7/Warzone, Fortnite tournaments | BIOS: Secure Boot on, CSM off; `mbr2gpt /convert` |
| TPM 2.0 ready | Valorant (Win 11), FACEIT, BF6 (enforced), CoD | BIOS: fTPM (AMD) / PTT (Intel) |
| VBS running + IOMMU | FACEIT (everyone), Riot for some accounts and On-Demand mode | BIOS: SVM + IOMMU (AMD) / VT-x + VT-d (Intel); menu 7 > F |
| Exploit Protection at defaults | Valorant (VAN 9002) | Windows Security > App & browser control > Exploit protection |
| Test signing, kernel debugging, `nointegritychecks` off | All kernel anti-cheats | bcdedit (menu 7 shows the command) |
| Kernel stack protection off | EAC / BattlEye games (error 1275) | Windows Security > Core isolation |
| Windows 11 24H2 (26100) or newer | Riot can require it | Windows Update |

Lex OS also leaves Riot's games (VALORANT, League) out of its "High priority" list, because Riot's
VAN 9002 fix says to keep their per-program settings clean.

## Microsoft Store and Xbox

Never removed or disabled: Microsoft Store, Store purchase app, App Installer (winget), Xbox app,
Game Bar and its overlays, Xbox identity/TCUI, speech-to-text overlay, Gaming Services, Edge WebView2,
and the services they need (Xbox Live auth, game saves, networking, controllers, Windows Update,
BITS, Delivery Optimization, licensing, Microsoft account sign-in, Windows Installer, WinHTTP,
IP Helper for party chat). Xbox and Gaming Services keep their own svchost processes. The "Store
apps can't run in the background" tweak exempts every Xbox and Store package.

If something broke anyway (often another tweak tool): **menu 9** (`-Action FixStore`) re-enables the
services, restarts IP Helper, resets Teredo for party chat, re-registers Gaming Services / Xbox
identity / Store, and reinstalls the Store if it's missing.

## Before selling

Confirm each game on real hardware with Extreme applied, and test one Image Builder install from the
newest Windows 11 ISO (Microsoft keeps changing local-account setup). FACEIT's own help pages blocked
automated reading, so its requirements come from news coverage; check them once by hand.
