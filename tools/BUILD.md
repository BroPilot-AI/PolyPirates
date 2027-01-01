# Packaging a release

Use a private staging copy with the complete licensed runtime assets and Godot 4.8 export templates installed. Keep licensed source packs out of Git. Both presets must embed the Godot pack. Run these commands from the project root with Python 3.9 or newer.

```sh
mkdir -p build
godot --headless --path . --import
godot --headless --path . --export-release "Windows Desktop" build/PolyPirates.exe
godot --headless --path . --export-release Linux build/PolyPirates.x86_64
python tools/package_release.py --out build/packages
```

Use a fresh output directory for each run. The packaging script uses Deflate level 9 for Windows and gzip level 9 for Linux. It reads the exported binaries and four distribution documents, checks each archived file against its source with SHA-256, and verifies Linux executable permissions. It prints a JSON receipt with archive sizes and checksums. It never publishes files.

Verify game startup, New Game, Skip, Continue and the menu on a clean user profile before publishing. Check the exported resource list against the previous build. The packaging check covers only the files supplied to it.
