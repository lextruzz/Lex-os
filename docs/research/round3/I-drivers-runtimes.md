# I. Drivers, runtimes and unattend for the target PC (research, 2026-11-30)

Target: AMD Ryzen 7 9850X3D, GIGABYTE B850M GAMING X WIFI6E (AM5), ZOTAC RTX 5080 SOLID CORE OC, user in India.
Context read: `builder/Build-LexISO.ps1` (keeps `Microsoft.DesktopAppInstaller`/Store; one FirstLogonCommand → `LexOS-FirstLogon.cmd`; disk left manual; no locale/time-zone settings yet), `docs/research/4-benchmarks-nvidia-games.md` §2.4.
All URLs opened are in `I-sources.txt`.

Labels:
- **CONFIRMED**: read on an official page or the official document.
- **CONFIRMED (3rd-party)**: read on a non-vendor page I opened.
- **UNVERIFIED**: from search-engine snippets of pages that were blocked here, or inferred.

Access note: gigabyte.com, aorus.com and amd.com returned 403/503 to this sandbox. GIGABYTE's official manual PDF on download.gigabyte.com was readable. So the device list is CONFIRMED from the manual, but GIGABYTE's download-page version numbers are UNVERIFIED (search snippets). I did not try a Composio page scraper, because it may cost credits and needs the user's OK.

---

## 1. Onboard devices (B850M GAMING X WIFI6E)

Source: GIGABYTE User's Manual Rev. 1004, `mb_manual_b850m-gx-wf6e-ds3h_1004_e.pdf`, spec table pp. 8-10 and ch. 4.

| Device | What the manual says | Exact chip | Status |
|---|---|---|---|
| Chipset | AMD B850 | Promontory-class B850 | CONFIRMED (manual) |
| LAN | "Realtek® 2.5GbE LAN chip (2.5 Gbps/1 Gbps/100 Mbps)" | **RTL8125BG** (most likely). The manual does not name the chip. Station-Drivers lists RTL8125BG for the sister ATX board B850 GAMING X WIFI6E. | Vendor + speed CONFIRMED; exact chip UNVERIFIED |
| Wi-Fi 6E + BT | "Realtek® Wi-Fi 6E RTL8852CE … BLUETOOTH 5.3 … 11ax 160MHz", 2T2R antenna connectors | **Realtek RTL8852CE** (PCIe Wi-Fi + USB Bluetooth combo) | CONFIRMED (manual; also Geeknetic) |
| Audio | "Realtek® Audio CODEC, High Definition Audio, 2/4/5.1/7.1-channel"; the manual's audio-config link is `gigabyte.com/WebPage/697/realtek897-audio.html` | **ALC897** per the manual's link. Geeknetic's review says ALC1220. | Vendor CONFIRMED; codec model CONFLICTING/UNVERIFIED. It doesn't affect the plan: GIGABYTE's single Realtek UAD package covers both. Check on the PC: Device Manager → HD Audio → Hardware IDs `HDAUDIO\FUNC_01&VEN_10EC&DEV_0897` vs `DEV_1220`. |
| USB | CPU: 1× USB-C 3.2 Gen2 and 1× Type-A 3.2 Gen2 (red, Q-Flash Plus). "CPU+USB 2.0 Hub": 4× USB 2.0. Chipset: 1× USB-C 3.2 Gen2 header, 4× USB 3.2 Gen1, 4× USB 2.0. | AMD CPU/chipset xHCI controllers plus an onboard USB 2.0 hub. No third-party USB controller is listed. | CONFIRMED (manual). That they use Windows' inbox xHCI driver (no vendor USB driver needed) is UNVERIFIED but standard for AMD 600/800-series. |
| Super I/O | "iTE® I/O Controller Chip" (HW monitor) | iTE (model not given) | CONFIRMED. No Windows driver needed. |
| iGPU | Radeon graphics via CPU (HDMI + 2× DP on the back panel) | 9850X3D integrated Radeon | CONFIRMED (manual). It is unused with the RTX 5080. Recommendation: disable the iGPU in BIOS so Windows doesn't install a second display driver. |
| Revisions | GIGABYTE has separate support pages for **Rev 1.0 and Rev 1.1** with different driver lists | — | UNVERIFIED (search snippets). Read "REV: x.x" on the PCB. |

Manual ch. 4 says to install drivers via **GIGABYTE Control Center (GCC)**, which auto-prompts after install when BIOS `Settings\IO Ports\Gigabyte Utilities Downloader Configuration\Gigabyte Utilities Downloader` is **Enabled** (CONFIRMED, manual p. 35). For a debloated ISO, **set it to Disabled in BIOS**, or Windows will offer and push GCC on first boot.

---

## 2. Driver packages and how to install each

### 2.1 Known versions

| Package | Version and source | Status |
|---|---|---|
| Realtek LAN (GIGABYTE) | 11.29.50.0202 (Win11), 10.079.50.1003 (Win10), dated Jun 24 2026 on the Rev 1.1 page | UNVERIFIED (snippet) |
| Realtek LAN (Realtek direct, RTL8125 family) | "Win11 Auto Installation Program (NetAdapterCx)" **11.031.50** (2026/10/05); NDIS 10.80.50; "Not Support Power Saving" variants 11.031.20 / 10.80.20 | CONFIRMED (realtek.com) |
| Realtek HD Audio / UAD (GIGABYTE) | 6.0.9927.1 (Jan 16 2026) on the Rev 1.0/1.1 pages; Station-Drivers lists GIGABYTE UAD 6.0.10010.1 (03/10/26) for the ATX sister board | UNVERIFIED / 3rd-party |
| Realtek Audio Console | Microsoft Store app "Realtek Audio Control", Store ID **9P2B8MCSVPLN** | CONFIRMED (Store page title) |
| Realtek ACX LE-Audio | 2.0.11.0 (Feb 13 2026), Win11, GIGABYTE AU page. This is Bluetooth LE Audio, not the main audio driver. | UNVERIFIED |
| Realtek 8852 Wi-Fi (GIGABYTE) | 6001.16.172.0 (Nov 5 2025) on the Rev 1.0 page; Softpedia mirror lists 6102.24.126.1 | UNVERIFIED |
| Realtek Bluetooth (GIGABYTE) | Listed on the support pages, version not captured | UNVERIFIED |
| AMD chipset (AMD direct) | **8.09.28.1124**, released 21 Oct 2026. URL `https://drivers.amd.com/drivers/amd_chipset_software_8.09.28.1124.exe`. Includes PPM Provisioning File Driver 8.0.0.65 per release-notes snippet. | Version, URL and switch CONFIRMED (3rd-party: Chocolatey); AMD pages 503 here |
| AMD chipset (GIGABYTE) | 8.09.10.2141 (Nov 24 2026) and 8.03.25.247 on the AORUS Rev 1.1 page. GIGABYTE Rev 1.0 page: "update to 7.01.08.129 or later for 2CCD Ryzen 7000/9000" | UNVERIFIED |
| AMD 3D V-Cache Performance Optimizer | Built for **dual-CCD** X3D. The 9850X3D is single-CCD (HotHardware review snippet), so it gives no scheduling benefit; harmless if the package installs it. | UNVERIFIED (inference) |

### 2.2 Offline injection vs installer

DISM facts (CONFIRMED, MS Learn "Add and Remove Driver packages to an Offline Windows Image"):
- `Dism /Image:C:\mount /Add-Driver /Driver:C:\drivers /Recurse` adds every `.inf` package under the folder to the **driver store**. PnP binds them on first boot.
- Only INF packages can be added. EXE/MSI installers can't be passed to `/Add-Driver`; extract them first.
- `/Recurse` can bloat the image when one package ships many INFs that share payload files.
- `/ForceUnsigned` exists. **Don't use it.** Any edited INF breaks the signature: "even a single-byte change … invalidates the digital signature" (MS Learn, Catalog Files).

Software that a driver pulls in (CONFIRMED, MS Learn INF AddSoftware):
- A driver's INF can queue an `AddSoftware` item: Type 1 (EXE/MSI, desktop only) or Type 2 (a Microsoft Store app by PFN, which is how a Hardware Support App such as Realtek Audio Console arrives).
- "There is no guarantee when or if the software will be installed."

| Device | Recommended approach | Exact method |
|---|---|---|
| **Realtek 2.5GbE LAN** | **Inject offline (strongly recommended).** The PC then has wired network at first logon, which winget, the NVIDIA download and the Store all need. | Extract Realtek's "Win11 Auto Installation Program (NetAdapterCx)" zip, or GIGABYTE's LAN zip. Point `/Add-Driver /Recurse` at the Win11 x64 INF folder only (the NetAdapterCx INF, typically `rt25cx21x64.inf`; exact filename UNVERIFIED), not the whole zip. Fallback at first logon: `setup.exe -s`. Realtek's switches are UNVERIFIED, so prefer `pnputil /add-driver <inf> /install`. |
| **RTL8852CE Wi-Fi** | Inject offline | Extract the GIGABYTE "Realtek 8852 WIFI Driver" package and `/Add-Driver /Recurse` the Win11 x64 INF folder. |
| **RTL8852CE Bluetooth** | Inject offline | Same, with the GIGABYTE Realtek Bluetooth package INF folder. |
| **Realtek audio (UAD)** | **Inject offline**, then Audio Console from the Store at first logon | UAD/DCH packages are INF-based: a base HDAudio INF plus extension INF plus component INFs (APO, HSA link). Extract GIGABYTE's audio package (its `setup.exe`/`Install.cmd` wraps INFs) and `/Add-Driver /Recurse` its INF folders. At first logon, if you want the jack-retasking UI: `winget install --id 9P2B8MCSVPLN -s msstore --accept-package-agreements --accept-source-agreements --silent`. That the GIGABYTE zip contains plain INFs is UNVERIFIED for this exact release; check after extraction. |
| **AMD chipset** | **Install at first logon** with AMD's installer. You can't reproduce the PPM provisioning, power-plan PPKG and AddSoftware logic reliably by INF-only injection. AMD's 8.08.12.551 known issue says "Ryzen PPKG may not install or upgrade". | `START /WAIT AMD_Chipset_Software.exe /S` (CONFIRMED in AMD release notes per search snippet, and in the Chocolatey script `-ArgumentList "/S"`). Uninstall: `/S /EXPRESSUNINSTALL=1`. Run it **after** network and NVIDIA, **before** the final reboot; accept exit codes 0/3010/1641. **Download:** `drivers.amd.com` is commonly referer-protected (UNVERIFIED here; amd.com refused this sandbox), so the kit should require the user to drop `amd_chipset_software_*.exe` into the kit folder rather than downloading it. |
| USB, SATA/AHCI, NVMe, iTE, SMBus/GPIO basics | Nothing to do | Windows inbox drivers (UNVERIFIED for this exact board but standard). The AMD chipset package refreshes GPIO/I2C/PSP/SMBus. |
| AMD RAID | Only if building RAID | The manual says to load "AMD-RAID Bottom Device / Controller / Config Device" during Setup. Not needed for AHCI/NVMe. |
| GIGABYTE Control Center | Skip | Disable "Gigabyte Utilities Downloader" in BIOS (see §1). |

Pipeline suggestion for `Build-LexISO.ps1`: add an optional `-DriverDir` parameter, then run `Add-WindowsDriver -Path $MountDir -Driver $DriverDir -Recurse` (PowerShell equivalent of the DISM command) before step 8 (`/StartComponentCleanup /ResetBase`). Ship a `Drivers\` folder layout `LAN\`, `WiFi\`, `BT\`, `Audio\`, each containing only extracted INF trees.

---

## 3. NVIDIA driver automation (RTX 5080) at first logon

### (a) NVCleanstall unattended mode — not suitable for hands-off automation (UNVERIFIED)
techpowerup.com was 403 here. From search snippets and the hardforum page I opened:
- v1.8.0 added `/install`, which installs the NVCleanstall *app* (Inno Setup; `/install /VERYSILENT` per a third-party listing). It doesn't build or install a driver unattended.
- An "Unattended Express Installation" option builds a packaged installer, but forum users say it still asks for confirmation and "unattended isn't silent". A 2025 TPU thread asks W1zzard for "true silent options".
- **Conclusion: don't depend on NVCleanstall in the first-logon script.** If the user wants it, they run it by hand.

### (b) Documented driver-only method

| Item | Detail | Status |
|---|---|---|
| Official NVIDIA switches | `setup.exe -s -n Display.Driver` ("suppresses the installer UI and installs only the display driver"; `-n` suppresses the reboot prompt). Logging: `-log:C:\logs -loglevel:6`. Exit codes: **0** = success, **1** = success with reboot required, anything else = failure. | CONFIRMED, but documented in NVIDIA's *datacenter* driver guide. That GeForce `setup.exe` honours the same NVI2 switches is consistent with forum reports. |
| Community switches | `-clean` (clean install, resets profiles), `-noreboot`, `-noeula`, `-nofinish`, `-passive` (NVIDIA forums / NTLite). One report says the `-passive -noeula -nofinish` form stopped behaving after 419.17. In PowerShell, pass lowercase `-s` ("capital S → silent extraction, loud install"). | UNVERIFIED (community) |
| Strip method (PC-Tuning `configure-nvidia.md`) | Extract the driver .exe with 7-Zip. Delete everything except `Display.Driver`, `NVI2`, `EULA.txt`, `ListDevices.txt`, `setup.cfg`, `setup.exe`. Remove `<file name="${{EulaHtmlFile}}"/>`, `<file name="${{FunctionalConsentFile}}"/>`, `<file name="${{PrivacyPolicyFile}}"/>` from `setup.cfg`. Run `setup.exe`. | CONFIRMED (3rd-party, opened) |
| Is the strip method still WHQL-signed? | Yes. `setup.cfg` is installer config, not part of the Display.Driver catalog, and the INF/.sys/.cat files are untouched. Contrast: NVCleanstall's "Disable Driver Telemetry" edits the driver package and re-signs it. | Reasoned from the MS catalog-file rule (CONFIRMED rule) |
| Optional components | Keep `HDAudio` if using monitor speakers over HDMI/DP. Keep `PhysX` for old PhysX titles. Add each as an extra component argument, e.g. `setup.exe -s -n Display.Driver HDAudio.Driver PhysX` (component folder names: check the extracted package). | UNVERIFIED |

Recommended first-logon command (runs as the elevated admin user):
```
7z.exe x "<kit>\NVIDIA\*-dch-whql.exe" -o"%TEMP%\nv" -y
:: keep Display.Driver, NVI2, EULA.txt, ListDevices.txt, setup.cfg, setup.exe (+HDAudio optionally); strip 3 setup.cfg lines
"%TEMP%\nv\setup.exe" -s -n -clean Display.Driver -log:"%SystemDrive%\LexOS\logs\nv" -loglevel:6
:: exit 0 or 1 = OK (1 = reboot needed)
```
Alternative without 7-Zip: run the downloaded .exe itself with `-s` (it self-extracts silently). That installs the full package, then you remove extras afterwards. Worse.

### (c) Getting the latest driver URL

**CONFIRMED, live-tested 2026-11-30.** NVIDIA's public lookup endpoints work without a key:
- `https://www.nvidia.com/Download/API/lookupValueSearch.aspx?TypeID=3` gives **GeForce RTX 5080 = pfid 1065**, parent series **psid 131** ("GeForce RTX 50 Series").
- `TypeID=4` gives **Windows 11 = osID 135**.
- Query:
  ```
  https://gfwsl.geforce.com/services_toolkit/services/com/nvidia/services/AjaxDriverService.php?func=DriverManualLookup&psid=131&pfid=1065&osID=135&languageCode=1033&beta=0&isWHQL=1&dltype=-1&dch=1&upCRD=0&qnf=0&sort1=0&numberOfResults=1
  ```
- Today it returned `Version 621.40`, `ReleaseDateTime "Tue Nov 24, 2026"`, `Name "GeForce Game Ready Driver"`, `DownloadURL https://us.download.nvidia.com/Windows/621.40/621.40-desktop-win10-win11-64bit-international-dch-whql.exe`, size 1.04 GB, IsWHQL 1, IsCRD 0 (Game Ready, not Studio).
- PowerShell: `(Invoke-RestMethod $u).IDS[0].downloadInfo.DownloadURL`. Then URL-decode `Name`.
- The endpoint is undocumented. Treat it as best-effort.

**Recommended design:**
1. If `<kit>\NVIDIA\*-desktop-win10-win11-64bit-international-dch-whql.exe` exists, use it (works offline). The user places it next to the kit.
2. Otherwise query the endpoint above and download from `us.download.nvidia.com`.
3. If both fail, open `https://www.nvidia.com/Download/index.aspx` for the user.
4. Check the Authenticode signature (`Get-AuthenticodeSignature` → Status Valid, signer NVIDIA Corporation) before running.

### (d) Anti-cheat
- Riot Vanguard: "Test Signing Mode and Driver Signature Enforcement settings help prove your PC can be trusted… If either has been changed, Vanguard may not start." Fix: `bcdedit /set TESTSIGNING off`, `bcdedit /set nointegritychecks OFF` (CONFIRMED, Riot support). **The kit must never enable test-signing or use `/ForceUnsigned`.**
- NVCleanstall "Disable Driver Telemetry" "creates a modified driver … which some anti-cheats don't like" (CONFIRMED 3rd-party, hardforum PSA). TPU forum snippets mention EAC flags and an "EAC-compatible signature mode" (UNVERIFIED).
- The 7-Zip strip method above leaves NVIDIA's signed driver files untouched, so it is anti-cheat-safe (reasoned).

---

## 4. Runtimes

| Runtime | Official source | Silent install | winget ID | Status |
|---|---|---|---|---|
| VC++ v14 (2015-2022/2026) x64 | **`https://aka.ms/vc14/vc_redist.x64.exe`** (new permalink; the doc covers VS 2017-2026) | `vc_redist.x64.exe /install /quiet /norestart` (`/passive` = progress only, `/log file.txt`) | `Microsoft.VCRedist.2015+.x64` (latest manifest 14.52.37029.0, 2026-11-06, burn installer, success code 3010) | CONFIRMED |
| VC++ v14 x86 | **`https://aka.ms/vc14/vc_redist.x86.exe`** | same switches | `Microsoft.VCRedist.2015+.x86` | CONFIRMED |
| DirectX End-User Runtime (June 2010) offline | `https://download.microsoft.com/download/8/4/a/84a35bf1-dafe-4ae8-82af-ad2ae20b6b14/directx_Jun2010_redist.exe` (9.29.1974.1, 95.6 MB, published 7/15/2024) | `directx_Jun2010_redist.exe /Q /C /T:"%TEMP%\dx"` then `"%TEMP%\dx\DXSETUP.exe" /silent` | — | URL CONFIRMED (MS Download). `dxsetup.exe /silent` CONFIRMED (MS Learn). `/Q /C /T:` (IExpress) CONFIRMED (3rd-party) |
| DirectX web installer | `https://download.microsoft.com/download/1/7/1/1718ccc4-6315-4d8e-9543-8e28a4e18c4c/dxwebsetup.exe` | `dxwebsetup.exe /Q` (success code 2852126720 per winget manifest) | `Microsoft.DirectX` | CONFIRMED (winget manifest) |
| .NET Desktop Runtime | dotnet.microsoft.com/download | `windowsdesktop-runtime-<ver>-win-x64.exe /install /quiet /norestart` (exit 0, or 3010 = reboot) | `Microsoft.DotNet.DesktopRuntime.10` (also `.9`, `.8`) | CONFIRMED |

Notes:
- **VC++:** If a newer version is already installed, the package "isn't installed" and returns an error (silent with `/quiet`). Treat 1638 and 3010 as OK, or pre-check `HKLM\SOFTWARE\Wow6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes\{x64|x86}\Version` (CONFIRMED). Install **both x64 and x86**, because many games and launchers are 32-bit.
- **.NET (today is 2026-11-30):** .NET 8 (LTS) and .NET 9 (STS) **reached end of support on Nov 10, 2026**. Only .NET 10 (LTS, to Nov 14 2028) and .NET 11 are supported (CONFIRMED). Install **Desktop Runtime 10**. Add 8 only if a specific app needs it, because apps don't roll forward across major versions by default (general .NET behaviour, UNVERIFIED here).
- **DirectX caveat:** The winget manifest for `Microsoft.DirectX` contains **both** an MSIX installer (the `Microsoft.DirectXRuntime` Desktop-Bridge framework appx) and the exe web installer. To get the system-wide legacy D3DX/XInput/XAudio2.7 DLLs, force the exe: `winget install --id Microsoft.DirectX -e --installer-type exe --silent --accept-package-agreements --accept-source-agreements`. Which one winget picks by default is UNVERIFIED. Simpler: ship the offline redist.
- **winget at first logon:** Microsoft: "WinGet will not be available until you have logged into Windows as a user for the first time, triggering Microsoft Store to register the Windows Package Manager as part of an asynchronous process." Fix: `Add-AppxPackage -RegisterByFamilyName -MainPackage Microsoft.DesktopAppInstaller_8wekyb3d8bbwe` (CONFIRMED). FirstLogonCommands run *during* that first logon, so winget may not exist yet. The script should:
  1. Run the RegisterByFamilyName command.
  2. Poll for `winget.exe` (for example 10 × 15 s).
  3. Fall back to the direct-download/offline installers above.
  4. Require network (hence the offline LAN driver).

  The builder keeps `Microsoft.DesktopAppInstaller`, so this is possible. **Recommendation: don't depend on winget for runtimes; use the direct Microsoft URLs or offline files and keep winget as optional.**

Suggested first-logon runtime block:
```
vc_redist.x64.exe /install /quiet /norestart
vc_redist.x86.exe /install /quiet /norestart
directx_Jun2010_redist.exe /Q /C /T:"%TEMP%\dx" && "%TEMP%\dx\DXSETUP.exe" /silent
windowsdesktop-runtime-10.0.x-win-x64.exe /install /quiet /norestart
```

---

## 5. autounattend.xml for India

Recommended values. The UI language must match the language of the user's ISO:
- Microsoft's Indian download is normally English (United States) or "English International" (en-GB).
- **Windows has no en-IN display language**, so `UILanguage` stays `en-US` (or `en-GB` if the ISO is English International).

| Setting | Component / pass | Value | Status |
|---|---|---|---|
| InputLocale | Microsoft-Windows-International-Core, oobeSystem (also valid in specialize) | **`4009:00004009`** = MS default input profile for English (India) (language 4009 + "English (India) keyboard", a US layout plus a ₹ AltGr key). Alternatives: `0409:00000409` (plain US, what most Indian keyboards are) or a pair `4009:00004009;0409:00000409`. The caller's `0409:00004009` is syntactically valid but is **not** the MS default. | CONFIRMED (MS default input profiles table; InputLocale doc) |
| SystemLocale | same | `en-IN` (non-Unicode/legacy code page; same Latin code page as en-US) | Format CONFIRMED; choice is a recommendation |
| UILanguage | same (and International-Core-**WinPE** in windowsPE: `SetupUILanguage/UILanguage`) | `en-US` (or `en-GB` to match the ISO) | CONFIRMED (format) |
| UserLocale | same | **`en-IN`** (dates dd-MM-yyyy, ₹, lakh/crore grouping) | CONFIRMED (format) |
| TimeZone | Microsoft-Windows-Shell-Setup, oobeSystem/specialize/auditSystem | **`India Standard Time`** (UTC+05:30). If omitted, Windows derives it from the UserLocale. Offline alternative: `Dism /Image:<mount> /Set-TimeZone:"India Standard Time"`. | CONFIRMED (MS Default Time Zones; TimeZone doc) |
| Home location (GeoID) | **No unattend setting** in International-Core (child settings are InputLocale/SystemLocale/UILanguage/UILanguageFallback/UserLocale) | At first logon: `Set-WinHomeLocation -GeoId 113`, then optionally `Copy-UserInternationalSettingsToSystem -WelcomeScreen $true -NewUser $true` (Win11 only, admin, applies after restart; copies display language, input, format and GeoID). | GeoID 113 (0x71) = India CONFIRMED (MS GEOID table); cmdlets CONFIRMED. That unattend can't set GeoID is CONFIRMED by the component's child list. Whether OOBE infers GeoID from UserLocale is UNVERIFIED, so set it explicitly. |

XML snippet:
```xml
<settings pass="windowsPE">
  <component name="Microsoft-Windows-International-Core-WinPE" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
    <SetupUILanguage><UILanguage>en-US</UILanguage></SetupUILanguage>
    <InputLocale>4009:00004009</InputLocale><SystemLocale>en-IN</SystemLocale>
    <UILanguage>en-US</UILanguage><UserLocale>en-IN</UserLocale>
  </component>
</settings>
<settings pass="oobeSystem">
  <component name="Microsoft-Windows-International-Core" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
    <InputLocale>4009:00004009</InputLocale><SystemLocale>en-IN</SystemLocale>
    <UILanguage>en-US</UILanguage><UserLocale>en-IN</UserLocale>
  </component>
  <!-- inside the existing Microsoft-Windows-Shell-Setup component: -->
  <TimeZone>India Standard Time</TimeZone>
</settings>
```
(`Microsoft-Windows-International-Core-WinPE` is the standard windowsPE counterpart. I didn't open its page in this session.)

---

## 6. Disk setup in autounattend

What Microsoft documents (CONFIRMED):
- `DiskConfiguration` (windowsPE) either partitions automatically via `Disk` elements or shows Setup's disk UI. `<WillShowUI>Always</WillShowUI>` = manual. With no `Disk` element and `WillShowUI=Never`, "Windows logs an error, and the installation terminates."
- `WillWipeDisk=true` "erase[s] all partitions and data on the hard disk". MS's own example targets `<DiskID>0</DiskID>`.
- Disk numbers aren't stable. Microsoft's multi-disk guidance says to identify drives by **location path** (`SELECT DISK=<location path>` in diskpart) and warns that `SELECT DISK=SYSTEM` on UEFI "may select the wrong drive". Unattend's `DiskID` is only a number and has no size, model or location selector.

**Recommendation for this kit:**
1. **Keep disk selection manual.** Omit `DiskConfiguration`/`ImageInstall`, as `Build-LexISO.ps1` already does ("Disk selection stays manual on purpose"). With NVMe, SATA and the USB installer present, "disk 0" isn't guaranteed to be the intended SSD, and a wrong guess destroys data with no prompt.
2. If automation is ever wanted, don't hard-code `DiskID 0`. Use a windowsPE `RunSynchronousCommand` script that:
   - picks the disk by model/serial/size (`Get-PhysicalDisk` isn't in WinPE by default; use `diskpart detail disk` or WMI, which needs WinPE optional components);
   - **refuses to continue** unless exactly one disk matches;
   - shows a confirmation.

   This adds a lot of complexity for one PC. Manual selection is safer. Tell the user to unplug other drives during install.

---

## 7. SetupComplete.cmd vs FirstLogonCommands

| | SetupComplete.cmd | FirstLogonCommands (Shell-Setup, oobeSystem) |
|---|---|---|
| Location | `%WINDIR%\Setup\Scripts\SetupComplete.cmd` in the image | `<FirstLogonCommands><SynchronousCommand>` in autounattend.xml |
| Runs as | **LocalSystem** ("runs with local system permissions") | **The first user who logs on.** "When a user with administrative privileges logs in for the first time, these commands are run with elevated access privileges." A standard user gets a UAC prompt to allow an admin, and if UAC is off the commands don't run. |
| Timing | "After Windows is installed but before the logon screen appears" (the same page also says "starts immediately after the user sees the desktop", which is inconsistent). Logged to `C:\Windows\Panther\UnattendGC\Setupact.log`. | "after logon, prior to showing the desktop"; once only |
| Limits | **"Disabled when using OEM product keys, except on Enterprise editions and Windows Server."** Exit codes aren't checked. **Don't reboot inside it** ("will put the system in a bad state"). No user profile or HKCU of the real user. | `CommandLine` max **1024 chars**. **Commands now start concurrently**: "all commands … are now started at the same time, and no longer wait for the previous command to finish". Use a single command that runs a sequential script, as the builder already does. Not supported in S mode. Also fires on the next boot if you enter audit mode (use `Reseal Mode=Audit` to avoid). |
| Best for | Machine-wide silent installs that need no network and no user: VC++/DirectX/.NET from local files, AMD chipset `/S`, `pnputil /add-driver`. But it's unreliable if the PC uses an OEM firmware key (the user's retail/OEM activation is unknown), so don't make it the only path. | Per-user settings (HKCU, `Set-WinHomeLocation`, Store/winget installs, which need a user session and network), and the current `LexOS-FirstLogon.cmd` flow |
| Docs | MS Learn "Add a Custom Script to Windows Setup" | MS Learn "FirstLogonCommands" and "…SynchronousCommand-CommandLine" |

**Recommendation:** keep everything in the existing single FirstLogonCommand script, which runs elevated as the autologon admin. Order inside it:
1. Wait for network.
2. Register winget (optional).
3. VC++ x64/x86, DirectX, .NET 10 (local files first).
4. AMD chipset `/S`.
5. NVIDIA driver-only (`-s -n -clean Display.Driver`).
6. `Set-WinHomeLocation -GeoId 113` plus `Copy-UserInternationalSettingsToSystem`.
7. One reboot at the end.

Use SetupComplete.cmd only for optional non-critical SYSTEM tasks, because OEM-key PCs skip it.
