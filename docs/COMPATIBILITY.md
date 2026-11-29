# Game, Store and Xbox compatibility

Run **menu 7** (or `.\LexOS.ps1 -Action Check`) after applying Lex OS. It checks everything below.

## What anti-cheats need (Lex OS never turns these off)

| Requirement | Who needs it | Where it's set |
|---|---|---|
| Secure Boot on | Valorant (Win 11), FACEIT, Battlefield 6, some CoD | BIOS |
| TPM 2.0 ready | Valorant (Win 11), FACEIT | BIOS (fTPM / PTT) |
| Test signing and kernel debugging off | All kernel anti-cheats | Default |
| DEP on | All games | Default |
| Vanguard services enabled | Valorant | Riot installer |

## The one known conflict: Memory Integrity / Hyper-V

Extreme turns off Memory Integrity and the hypervisor because it's one of the biggest FPS wins.
Riot can require them for **some accounts** (`VAN:Restriction`), and FACEIT may ask for them on some
PCs. If that happens: **menu 7 > F** (or `.\LexOS.ps1 -Action FixAntiCheat`), restart, play.
Everything else in Extreme stays on.

## Tested-for list

| Game | Anti-cheat | Expected status with Extreme |
|---|---|---|
| Valorant | Vanguard | Works (use Fix if VAN:Restriction) |
| Fortnite | EAC / BattlEye | Works |
| CS2 | VAC | Works |
| CS2 on FACEIT | FACEIT AC | Works (use Fix if asked for Memory Integrity) |
| Apex Legends | EAC | Works |
| Call of Duty | Ricochet | Works (needs Secure Boot + TPM on newer titles) |
| Rainbow Six Siege | BattlEye | Works |
| PUBG | BattlEye / Wellbia | Works |
| Marvel Rivals, Overwatch 2, Deadlock, Rocket League, LoL | various | Works |

"Expected" means: nothing Lex OS changes is on the anti-cheat's known block list. Confirm each game on
real hardware before advertising it.

## Microsoft Store and Xbox

Never removed or disabled: Microsoft Store, Store purchase app, App Installer (winget), Xbox app,
Game Bar, Xbox identity/TCUI, Gaming Services, and the services they need (Xbox Live auth, game saves,
networking, controllers, Windows Update, BITS, Delivery Optimization, licensing, Microsoft account
sign-in, IP Helper for party chat). The "Store apps can't run in the background" tweak exempts the
Xbox app, Game Bar and the Store.

## Before selling the Image Builder

Test one full install from the **newest** official Windows 11 ISO in a VM or on a spare SSD:
Microsoft keeps changing how setup handles local accounts. If setup insists on a Microsoft account,
the local-account bypass in the builder needs updating for that build.
