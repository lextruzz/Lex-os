# Lex OS tests

Run before every release. They need PowerShell 7 (`pwsh`), so they also run on Linux or macOS.

```
$env:ProgramData = "$PWD\tests\work"; New-Item -ItemType Directory -Force tests\work | Out-Null
pwsh -NoProfile -File tests\Catalog.Tests.ps1   -Root .
pwsh -NoProfile -File tests\ApplyUndo.Tests.ps1 -Root . -Work tests\work
```

- **Catalog.Tests.ps1**: every tweak is well-formed, and no preset disables a service Valorant (Vanguard), Fortnite
  (Easy Anti-Cheat), the camera, sign-in, audio, network or Lex OS itself needs.
- **ApplyUndo.Tests.ps1**: applies and undoes presets against an in-memory registry (`FakeRegistry.ps1`) seeded like a
  PC other tweak packs already changed, and checks the registry ends exactly as it started: Experimental then Overkill,
  re-applying, tweaks applied in a different order than the catalog, undoing one by one in random order, an apply
  interrupted half-way (Ctrl+C / crash), and a service Windows refuses to change. Tweaks that run Windows-only
  commands fail and roll back on Linux, which also exercises the rollback path.
