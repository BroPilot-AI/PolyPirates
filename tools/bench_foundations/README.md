# Building foundations

The v2.0 benchmark placed 51 buildings on 13 islands. The native library took a median of **174.5 ms** per pass against **448.3 ms** with optimized GDScript. That saved **273.8 ms (61.1%)**. The [24 measurements](foundations-v20.csv) cover 12 rounds per backend. The timed work includes terrain sampling, outline tracing, placement, mesh construction and collision creation.

## Checking a build

Install the licensed assets and [build the native library](../BUILD.md). From the project root in a fresh PowerShell window, run the following commands with Godot 4.8.

```powershell
$env:APPDATA = (New-Item -ItemType Directory -Path "build/check-$([guid]::NewGuid())").FullName
$env:LOCALAPPDATA = $env:APPDATA
$null | Godot_console.exe --headless --audio-driver Dummy --path . -s res://tools/bench_foundations/run.gd -- with-rust check-only
```

The first GDScript pass supplies the reference. The script resets the buildings between passes and checks transforms, floor samples, outline order, mesh arrays and all 315,954 collision vertices. It also compares terrain heights and shoreline depths. Look for `FOUNDATION_DONE failures=0`. Remove `check-only` to time 12 rounds with alternating order after the comparison. The timer excludes setup, verification and resets.
