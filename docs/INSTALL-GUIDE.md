# Lex OS: build and install, step by step

Time: about 1 hour (download 15 min, build 20-40 min, install 15 min). You need a Windows 11 PC to
build on, a USB stick of 16 GB or more, and ideally a **spare SSD** for the first test install.

## 1. Get Lex OS
1. Open the Lex OS repository on GitHub, switch to the branch you were given, then **Code > Download ZIP**.
2. Right-click the ZIP > **Properties** > tick **Unblock** > OK (stops Windows security prompts), then
   right-click > **Extract All** to a simple folder, e.g. `C:\LexOS-src`.

## 2. Get the official Windows 11 ISO
1. Go to https://www.microsoft.com/software-download/windows11
2. Under **Download Windows 11 Disk Image (ISO) for x64 devices**, choose *Windows 11 (multi-edition ISO)*,
   click Download, pick your language, then **64-bit Download**.
3. Save it in `Downloads` (about 5-7 GB).

## 3. (Optional) tools for the extras
- **NVIDIA tweak:** download NVIDIA Profile Inspector 3.0.2.1+ (github.com/Orbmu2k/nvidiaProfileInspector/releases)
  and extract it into `C:\LexOS-src\tools\`. Without it, that one tweak is skipped.
- **Benchmarks:** download the PresentMon console exe (github.com/GameTechDev/PresentMon/releases) into
  `C:\LexOS-src\bench\tools\`. You can also do this later on the installed Lex OS (`C:\LexOS\bench\tools\`).
- **Your branding:** replace the files in `C:\LexOS-src\assets\branding\` (see the README there).

## 4. Build the ISO
1. Double-click **`C:\LexOS-src\Build-LexOS.cmd`** and click **Yes** on the admin prompt.
2. Answer **y** (you have the ISO), pick the Windows ISO in the window that opens.
3. Choose **1** (Lex OS), **2** (Experimental) or **3** (Lite).
4. Pick **home** or **pro**: the edition the target PC's Windows licence is for (the builder suggests the
   one this PC has). The wrong edition won't activate.
5. Type an account name (e.g. `Lex`), or press Enter to choose it during setup.
6. Type **y** to build. If it asks to download Microsoft's `oscdimg.exe` (ISO tool), type **y**.
7. Wait 20-40 minutes. Don't close the window. At the end the **ISO check** runs: every line should say PASS.
8. Your installer is on the desktop: `LexOS-<date>.iso`.

If anything fails, the window shows the error: send it to me as-is.

## 5. Make the USB stick
1. Download **Rufus** (rufus.ie).
2. Select the USB stick, click **SELECT**, choose `LexOS-<date>.iso`.
3. Partition scheme **GPT**, target **UEFI**. Click **START**.
4. If Rufus offers "Windows User Experience" options (remove requirements, local account...), **untick all of
   them**: Lex OS already handles setup, and Rufus' extra answer file would replace Lex OS's.

## 6. Install
1. Plug the USB into the PC, restart, open the boot menu (F8/F11/F12/Esc depending on the board), pick the
   **UEFI** USB entry. "Press any key to boot from CD/DVD" appears: press a key.
2. Setup asks for language/keyboard and (maybe) a product key: choose **I don't have a product key** if you
   reinstall on a PC that already had Windows 11 (it activates by itself).
3. **Pick the disk carefully** (the spare SSD). Delete its partitions, select the unallocated space, Next.
4. Setup finishes, signs in to your local account, and the **Lex OS setup screen** appears: let it run. The PC
   restarts by itself.

## 7. Install your drivers, then finish Lex OS
1. Connect to the internet and install your **GPU driver** (NVIDIA app / AMD Software / Intel Arc), then your
   motherboard's **chipset** driver (AMD or Intel). Windows Update installs the rest (Wi-Fi, Bluetooth).
2. Open **Lex OS Toolkit** on the desktop (Yes on the admin prompt) and press **1** (or your preset) again.
   Tweaks that had to wait for drivers (for example the NVIDIA profile and the driver block) apply now.
3. Open the **Xbox app** once while online: it installs Gaming Services (needed for Game Pass games).

## 8. Check it
1. Open **Lex OS Toolkit** on the desktop (click Yes on the admin prompt).
2. Press **7** (compatibility check). Everything under *Anti-cheat* and *Store & Xbox* should be OK. If VBS or
   IOMMU shows FAIL, enable SVM and IOMMU in the BIOS (needed for FACEIT/Valorant).
3. Open the **Microsoft Store**, sign in, install something. Open the **Xbox app** (it installs Gaming Services).
4. Launch Fortnite, Valorant and CS2/FACEIT once.
5. Then benchmark: follow `docs\TESTING-FORTNITE.md`.

## If something goes wrong
- Game won't start with an anti-cheat error: Toolkit > 7 > **F**, restart.
- Store/Xbox problems: Toolkit > **9**, restart.
- Undo everything Lex OS changed: Toolkit > **6**.
- Logs: `C:\LexOS\first-boot.log` and `C:\ProgramData\LexOS\logs\`.
