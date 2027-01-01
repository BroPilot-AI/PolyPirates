# Packaging a local release

Close Godot and use a checkout with the required licensed assets installed. Keep the licensed source assets out of public commits. Use Windows x86-64, the Godot 4.8 console and templates, Python 3.9+, the Rust toolchain and Docker with Linux containers. Both export presets embed the game data. The native library ships beside each executable.

In a fresh PowerShell session start with an unused `build/release-staging`. The commands isolate editor settings and copy only the release templates needed by the exporters.

```powershell
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$stage = (New-Item -ItemType Directory -Path build/release-staging).FullName
$templates = 'Godot/export_templates/4.8.stable'
$local = (New-Item -ItemType Directory -Path "$stage/profile/$templates").FullName
Copy-Item -Path "$env:APPDATA/$templates/windows_release_x86_64*.exe","$env:APPDATA/$templates/linux_release.x86_64" -Destination $local
python tools/build_foundations.py --with-linux
$env:APPDATA = "$stage/profile"
$env:LOCALAPPDATA = $env:APPDATA
$null | Godot_console.exe --headless --audio-driver Dummy --path . --import
$null | Godot_console.exe --headless --audio-driver Dummy --path . --export-release 'Windows Desktop' "$stage/PolyPirates.exe"
$null | Godot_console.exe --headless --audio-driver Dummy --path . --export-release Linux "$stage/PolyPirates.x86_64"
python tools/package_release.py --build $stage --out "$stage/packages"
```

The packager checks the embedded packs, native library hashes, archive members and Linux executable permissions. It prints SHA-256 checksums for the two archives and each file inside them. It never publishes files.

Before replacing `build/Current`, verify the checksums, start both executables and test the [gameplay route](GAMEPLAY_PERFORMANCE.md) and [opening](../test/integration/test_wreckage_smoke.gd) against the extracted packs with fresh profiles. Use the matching Godot engine to run external scripts against the packaged game data. Keep the two final archives and their `SHA256SUMS.txt` in `build/Current`. Remove the temporary staging files once verified.
