# Lex OS build kit: Ryzen 7 9850X3D + GIGABYTE B850M GAMING X WIFI6E + RTX 5080 (India)

A stripped, pre-tuned Windows 11 installer for this exact PC. After installing, the only manual work left is the
BIOS ([docs/PLAYBOOK-9850X3D.md](../../docs/PLAYBOOK-9850X3D.md) section 3). Valorant, FACEIT, Microsoft Store
and Xbox keep working.

Legal note: the kit never ships Windows. You build the ISO from Microsoft's own download on your own PC.

## What the kit does

| Stage | What happens | File |
|---|---|---|
| Build (your PC, ~30-40 min, first-boot preset Experimental by default; `-Preset Extreme` for the measured-only set) | One edition (Pro), apps allow-list, optional components and features removed, offline settings, drivers added, Lex OS + kit copied in, India answer file, ISO written | `Build-Kit.cmd` → `Build-Kit.ps1` → `builder\Build-LexISO.ps1` |
| Setup (new PC) | Language/region/keyboard/time zone screens skipped; local account created; you pick the disk yourself | answer file (example: `reference\autounattend-example.xml`) |
| Before first sign-in (SYSTEM) | VC++ x64/x86, DirectX, .NET 10, AMD chipset from local files | `firstlogon\SetupComplete.cmd` |
| First sign-in | Network wait; anything still missing above; NVIDIA driver (driver only); home location India; then Lex OS (Experimental by default) + branding; restart | `firstlogon\FirstLogon.ps1`, then `src\FirstBoot.ps1` |
| Undo | Every Lex OS tweak, optional features, removed apps via the Store | `firstlogon\Revert.ps1` (on the PC: `C:\LexOS\kit\Revert.ps1`) |

Reference copies (for reading or NTLite/manual builds; the builder is the source of truth):
`reference\removal-list.md` (removal list + DISM commands), `reference\offline-settings.reg` (offline registry,
machine + default user), `reference\autounattend-example.xml`.

## Step by step

### 1. What you need
- A Windows 11 PC to build on (admin account, 25 GB free on C:, the build uses about 30-40 minutes).
- A USB stick of 16 GB or more (it will be wiped).
- The Windows 11 ISO from https://www.microsoft.com/software-download/windows11
  ("Download Windows 11 Disk Image (ISO) for x64 devices", English or English International).
- [Rufus](https://rufus.ie) 4.x.

### 2. Drivers (recommended)
Follow `drivers\README.md`: extract the Realtek LAN, Wi-Fi, Bluetooth and audio drivers from GIGABYTE's page for
your board revision into `drivers\LAN`, `drivers\WiFi`, `drivers\BT`, `drivers\Audio` (INF folders only).
The LAN driver matters most: it gives the PC internet at the first sign-in.

### 3. Installers (optional, makes first sign-in offline-proof)
Follow `firstlogon\installers\README.md`: VC++ x64/x86, DirectX June 2010, .NET Desktop Runtime 10, AMD chipset
software 8.09.28.1124+, the NVIDIA Game Ready driver (595.97+) and optionally `7z.exe` + `7z.dll` for a
driver-only NVIDIA install. Missing VC++/DirectX/NVIDIA files are downloaded at first sign-in instead.

### 4. Build
Double-click **`Build-Kit.cmd`** (it asks for admin rights). Pick the ISO, type the account name, confirm.
The ISO lands on your desktop as `LexOS-9850X3D-<date>.iso`, and the built-in checker then verifies it
(boot files, one edition, Store/Xbox kept, bloat removed, Lex OS inside, VBS features intact). All checks must PASS.

PowerShell instead: `powershell -ExecutionPolicy Bypass -File .\Build-Kit.ps1 -LocalUser Lex`
(add `-Edition 'Windows 11 Home'` if this PC's licence is Home).

### 5. USB stick (Rufus)
1. Device: your USB stick. Boot selection: the Lex OS ISO.
2. Partition scheme **GPT**, target system **UEFI (non CSM)**. Leave the file system as Rufus picks.
3. Start. In the **Windows User Experience** box, **untick every option** (Lex OS already handles setup, and Rufus'
   own answer file would replace the Lex OS one). Confirm.

### 6. BIOS before installing
Playbook section 3, steps 1-8 at least: latest BIOS, CSM off, Secure Boot on, fTPM on, IOMMU on, SVM on,
Gigabyte Utilities Downloader off. Unplug every other drive (only the target SSD and the USB stick).

### 7. Install
1. Boot the stick (F12 at power-on > the UEFI: USB entry).
2. Setup skips language and region. Pick the target SSD yourself (delete its partitions only if you mean to wipe it).
3. Setup finishes, signs in once automatically, installs drivers/runtimes, applies Lex OS, and restarts.
4. Sign in. Set a password in Settings > Accounts if you didn't give one.
5. Open **Lex OS Toolkit** on the desktop > **7** (compatibility check): no FAIL rows.

### 8. Validate (VM first, then the real PC)
- **VM (Hyper-V, Generation 2, Secure Boot + TPM on, 4+ cores, 8 GB, 80 GB disk):** setup runs without prompts
  except the disk; first sign-in completes; Lex OS log `C:\LexOS\first-boot.log` ends with "ready"; Store installs an
  app; Windows Update completes a scan. (Valorant and FACEIT refuse VMs by design: VAN 9100; test them on hardware.)
- **Real PC:** the smoke test in playbook section 8: compatibility check, Valorant deathmatch, FACEIT client, Store
  install, Xbox app sign-in + a Game Pass game + party invite, Windows Update scan. Then benchmark (LexBench).

### 9. Rollback
- A tweak problem: Lex OS Toolkit > undo (or `C:\LexOS\kit\Revert.ps1`), or menu 7 > F (anti-cheat) / 9 (Store/Xbox).
- Everything: `C:\LexOS\kit\Revert.ps1 -RestoreFeatures`, and the Store for removed apps.
- Fully stock Windows: reinstall from Microsoft's ISO (the image-level removals can't be rolled back in place).

## Security trade-offs (Vanguard-safe default)

| Setting | Lex OS default | Why |
|---|---|---|
| Memory Integrity (HVCI), VBS, hypervisor | **On** | FACEIT requires VBS + IOMMU; Valorant can require HVCI (RESTRICTION 5) |
| Secure Boot, TPM 2.0 (fTPM) | **On** | VAN 9003 / 9001 |
| Exploit Protection | **Windows defaults** | VAN 9002 |
| Microsoft Defender | **On** (game shader caches excluded) | Real-time off is Experimental only |
| Spectre/Meltdown mitigations | **On** | No gain on Zen 5; Max only |
| BitLocker auto-encryption | Off by default (local account = no key backup) | Use `-AllowDeviceEncryption` on the builder to keep it |
| Test signing, unsigned drivers | **Never** | VAN 9101 |

## High-risk items kept out of the kit
See playbook section 6. Max (Memory Integrity/hypervisor off) is never used by the kit.
