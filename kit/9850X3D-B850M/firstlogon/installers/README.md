# installers

Put these files here before building. All are optional: anything missing is downloaded at first sign-in
(VC++, DirectX, NVIDIA) or skipped with a message (.NET, AMD chipset). Each file's digital signature is
checked before it runs (Microsoft, AMD, NVIDIA).

| File | Where to get it |
|---|---|
| `vc_redist.x64.exe`, `vc_redist.x86.exe` | https://aka.ms/vc14/vc_redist.x64.exe and https://aka.ms/vc14/vc_redist.x86.exe |
| `directx_Jun2010_redist.exe` | https://www.microsoft.com/download/details.aspx?id=8109 |
| `windowsdesktop-runtime-10.*-win-x64.exe` | https://dotnet.microsoft.com/download/dotnet/10.0 (".NET Desktop Runtime", x64) |
| `amd_chipset_software_*.exe` | https://www.amd.com/en/support/download/drivers.html > Chipsets > AMD Socket AM5 > B850 (8.09.28.1124 or newer) |
| `*-desktop-win10-win11-64bit-international-dch-whql.exe` | https://www.nvidia.com/Download/index.aspx (GeForce RTX 50 Series, RTX 5080, Windows 11, Game Ready). 595.97 or newer |
| `7z.exe` + `7z.dll` (optional) | From an installed 7-Zip (https://www.7-zip.org). With it, only the NVIDIA display driver is installed (no NVIDIA app, no NVIDIA HDMI/DP audio: Windows' own audio driver covers monitor speakers); without it, NVIDIA's full package installs silently |

These files are copied into the ISO (about 1.5 GB with the NVIDIA driver). Rufus handles the size.
