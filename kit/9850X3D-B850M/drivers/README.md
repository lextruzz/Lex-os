# drivers

Extracted, signed **INF** drivers go here. The builder adds every `.inf` package under this folder to the
image (`Add-WindowsDriver -Recurse`), so the PC has wired network, Wi-Fi, Bluetooth and sound at the first
sign-in. Unsigned drivers are never added (`/ForceUnsigned` would break Vanguard and FACEIT).

Download from GIGABYTE's support page for **B850M GAMING X WIFI6E** and pick your board revision (1.0 or 1.1,
printed on the board), or from Realtek directly. Extract each ZIP/EXE (7-Zip opens the EXEs) and copy only
the Windows 11 x64 INF folder:

| Folder | Package | Notes |
|---|---|---|
| `LAN\` | Realtek 2.5GbE LAN ("Win11 Auto Installation Program (NetAdapterCx)", 11.031.50 or newer, realtek.com; or GIGABYTE's LAN driver) | **Most important**: without it there is no network at first sign-in |
| `WiFi\` | Realtek RTL8852CE Wi-Fi 6E (GIGABYTE "Realtek 8852 WIFI Driver") | |
| `BT\` | Realtek Bluetooth (GIGABYTE) | |
| `Audio\` | Realtek HD Audio / UAD (GIGABYTE, 6.0.9927.1 or newer) | The Realtek Audio Console app comes from the Microsoft Store afterwards |

Not needed: USB, NVMe/SATA, Super I/O (Windows has them), AMD chipset (installed by its own installer at
first sign-in, see `firstlogon\installers`), GIGABYTE Control Center (skip it; also turn off
"Gigabyte Utilities Downloader" in the BIOS).

Empty folder = no drivers added; Windows Update installs them later (slower first boot, and no network
until it does if the LAN driver is missing from Windows).
